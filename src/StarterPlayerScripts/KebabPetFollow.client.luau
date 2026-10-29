--[[
	KebabPetFollow  (LocalScript)
	Ort: StarterPlayer > StarterPlayerScripts > KebabPetFollow

	Zeigt die ausgeruesteten Pets ALLER Spieler an und laesst sie ihrem
	Besitzer folgen. Der Server legt nur fest, WELCHE Pets ausgeruestet sind
	(Attribut "EquippedPets" am Spieler, z.B. "dog,cat:1" – ":1" = Gold-Stufe
	aus der Pet-Schmiede, ":2" = Diamant); die Bewegung laeuft
	rein lokal auf jedem Client. Dadurch:
	  * kein Netzwerkverkehr pro Frame, kein Ruckeln durch Replikation
	  * Pets sind verankert und ohne Kollision -> sie blockieren niemanden
	  * Bodenhoehe per Raycast -> sie versinken nicht im Boden

	Einstellung "Pets anderer Spieler anzeigen" (Attribut KS_ShowPets am
	lokalen Spieler, gesetzt vom KebabClient) blendet fremde Pets aus.

	Animationen (rein lokal):
	  * Ausruesten: Pet "ploppt" mit Funken auf (Skalierung 0,15 -> 1)
	  * Ablegen: Pet schrumpft, steigt kurz auf und verschwindet mit Funken
	  * Verkauf (Attribut KS_PetCheer, gesetzt vom KebabClient): Freudensprung
	  * Steht der Besitzer still, setzen sich Pets hin und schauen sich um
	Namensschild: klein, erscheint erst aus der Naehe (eigene Pets ab
	TAG_NEAR_OWN, fremde ab TAG_NEAR_OTHER Studs) und blendet weich ein/aus.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local PetModels = require(ReplicatedStorage:WaitForChild("KebabPetModels"))
local PetConfig = require(ReplicatedStorage:WaitForChild("KebabPetConfig"))
local FX = require(script.Parent:WaitForChild("KebabFX"))

local localPlayer = Players.LocalPlayer

local FOLLOW_SPEED = 9 -- je hoeher, desto direkter folgt das Pet
local TURN_SPEED = 8
local MAX_DISTANCE = 220 -- weiter entfernte Pets werden nicht animiert
local TELEPORT_DISTANCE = 60 -- springt der Spieler weit (Teleport), springt das Pet mit
local POP_START = 0.15 -- Startgroesse beim Ausruesten
local POP_TIME = 0.4
local LEAVE_TIME = 0.32
local CHEER_TIME = 0.55
local IDLE_AFTER = 4 -- Sekunden Stillstand, bis sich die Pets hinsetzen
local TAG_NEAR_OWN = 16 -- Namensschild eigener Pets ab dieser Kamera-Entfernung voll sichtbar …
local TAG_NEAR_OTHER = 10 -- … bei Pets anderer Spieler naeher (weniger Gedraenge)
local TAG_FADE = 5 -- Studs zum Ein-/Ausblenden
-- Formation hinter dem Spieler (bis zu 5 Plaetze) relativ zum Root
local SLOT_OFFSETS = {
	Vector3.new(3.2, 0, 3.2),
	Vector3.new(-3.2, 0, 3.2),
	Vector3.new(0, 0, 5.6),
	Vector3.new(5.8, 0, 6.2),
	Vector3.new(-5.8, 0, 6.2),
}

local folder = Instance.new("Folder")
folder.Name = "KebabPets_Local"
folder.Parent = Workspace

local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude
rayParams.IgnoreWater = true

-- [Player] = { pets = { { id, model, position, yaw, height, phase } }, leaving = {}, key = "dog,cat" }
local owners: { [Player]: any } = {}
local clock = 0

local function showOthers(): boolean
	return localPlayer:GetAttribute("KS_ShowPets") ~= false
end

local function refreshFilter()
	local list: { Instance } = { folder }
	for _, p in Players:GetPlayers() do
		if p.Character then
			table.insert(list, p.Character)
		end
	end
	rayParams.FilterDescendantsInstances = list
end

local function clearPets(entry)
	for _, pet in entry.pets do
		if pet.model then
			pet.model:Destroy()
		end
	end
	for _, pet in entry.leaving do
		if pet.model then
			pet.model:Destroy()
		end
	end
	entry.pets = {}
	entry.leaving = {}
end

local function rootOf(player: Player): BasePart?
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if root and root:IsA("BasePart") then
		return root
	end
	return nil
end

local function groundY(position: Vector3, fallback: number): number
	local hit = Workspace:Raycast(position + Vector3.new(0, 6, 0), Vector3.new(0, -24, 0), rayParams)
	if hit then
		return hit.Position.Y
	end
	return fallback
end

-- "Effekte reduzieren": Partikel und Lichter der Pets aus
local function applyEffects(model: Model)
	local enabled = localPlayer:GetAttribute("KS_ReduceFX") ~= true
	for _, x in model:GetDescendants() do
		if x:IsA("ParticleEmitter") or x:IsA("PointLight") then
			x.Enabled = enabled
		end
	end
end

local function isNear(position: Vector3): boolean
	local camera = Workspace.CurrentCamera
	return camera ~= nil and (camera.CFrame.Position - position).Magnitude < MAX_DISTANCE
end

local function setScale(model: Model, scale: number): boolean
	local ok = pcall(function()
		model:ScaleTo(scale)
	end)
	return ok
end

local function rarityColor(id: string): Color3
	local pet = PetConfig.PetsById[id]
	local rarity = pet and PetConfig.Rarities[pet.rarity]
	return rarity and rarity.color or Color3.fromRGB(255, 230, 120)
end

-- Ueberschwingen am Ende ("Plopp")
local function backOut(t: number): number
	local c1 = 1.70158
	local c3 = c1 + 1
	return 1 + c3 * (t - 1) ^ 3 + c1 * (t - 1) ^ 2
end

-- kleines Namensschild ueber dem Pet (Groesse in Studs, wird mit Abstand kleiner)
local function makeTag(model: Model, id: string, tier: number, height: number): (BillboardGui?, TextLabel?)
	local root = model.PrimaryPart
	local pet = PetConfig.PetsById[id]
	if not root or not pet then
		return nil, nil
	end
	local gui = Instance.new("BillboardGui")
	gui.Name = "PetTag"
	gui.Size = UDim2.fromScale(4.2, 0.62)
	gui.StudsOffsetWorldSpace = Vector3.new(0, height + (if tier >= 2 then 1.5 elseif tier == 1 then 1.05 else 0.7), 0)
	gui.LightInfluence = 0
	gui.MaxDistance = TAG_NEAR_OWN + TAG_FADE
	gui.Enabled = false
	local text = Instance.new("TextLabel")
	text.Name = "Name"
	text.BackgroundTransparency = 1
	text.Size = UDim2.fromScale(1, 1)
	text.Font = Enum.Font.FredokaOne
	text.TextScaled = true
	text.Text = PetConfig.displayName(id, tier)
	text.TextColor3 = if tier > 0 then PetConfig.Tiers[tier].color else PetConfig.Rarities[pet.rarity].color
	text.TextStrokeColor3 = Color3.fromRGB(20, 18, 28)
	text.TextStrokeTransparency = 0.2
	text.Parent = gui
	gui.Parent = root
	return gui, text
end

local function createPet(player: Player, id: string, tier: number, slot: number, animate: boolean)
	local model = PetModels.build(id, { tier = tier })
	if not model then
		return nil
	end
	model.Name = player.Name .. "_" .. id
	local root = rootOf(player)
	local start = root and (root.CFrame * CFrame.new(SLOT_OFFSETS[slot])).Position or Vector3.zero
	local height = model:GetAttribute("Height")
	local fx = {}
	for _, x in model:GetChildren() do
		if x:IsA("BasePart") and x:GetAttribute("FX") then
			table.insert(fx, { part = x, base = x.Transparency })
		end
	end
	applyEffects(model)
	model:PivotTo(CFrame.new(start))
	local tag, tagText = makeTag(model, id, tier, type(height) == "number" and height or 2)
	local pet = {
		id = id,
		tier = tier,
		key = id .. ":" .. tier,
		tag = tag,
		tagText = tagText,
		tagNear = if player == localPlayer then TAG_NEAR_OWN else TAG_NEAR_OTHER,
		model = model,
		slot = slot,
		position = start,
		yaw = 0,
		height = type(height) == "number" and height or 2,
		phase = math.random() * math.pi * 2,
		placed = root ~= nil,
		fly = PetConfig.PetsById[id].fly == true,
		fx = fx,
	}
	if animate and setScale(model, POP_START) then
		pet.spawnAt = clock
	end
	model.Parent = folder
	if animate then
		local color = rarityColor(id)
		FX.burst(start + Vector3.new(0, 1.5, 0), color, 18, 9)
		FX.ring(start + Vector3.new(0, 0.3, 0), color, 3.5, 0.4)
	end
	return pet
end

-- Pet verabschieden: schrumpft und verschwindet (oder sofort, wenn weit weg)
local function dismiss(entry, pet, animate: boolean)
	if not pet.model then
		return
	end
	if animate and pet.model.Parent then
		pet.leaveAt = clock
		pet.spawnAt = nil
		table.insert(entry.leaving, pet)
	else
		pet.model:Destroy()
		pet.model = nil
	end
end

--[[
	Gleicht die angezeigten Pets mit dem Attribut ab. Pets, die bleiben,
	werden NICHT neu erzeugt (kein Flackern beim Ausruesten eines weiteren).
	animate = true nur bei echten Ausruest-Aenderungen (nicht beim Beitreten
	oder beim Umschalten der Sichtbarkeit).
]]
local function rebuild(player: Player, animate: boolean?)
	local entry = owners[player]
	if not entry then
		return
	end
	local raw = player:GetAttribute("EquippedPets")
	local key = type(raw) == "string" and raw or ""
	local visible = player == localPlayer or showOthers()
	local wanted = visible and key or ""
	if entry.key == wanted then
		return
	end
	entry.key = wanted
	local ids = PetConfig.decodeEquipped(wanted)
	while #ids > #SLOT_OFFSETS do
		table.remove(ids)
	end
	local root = rootOf(player)
	local show = animate == true and root ~= nil and isNear(root.Position)
	-- vorhandene Pets mit gleicher Art und Stufe weiterverwenden
	local pool = {}
	for _, pet in entry.pets do
		pool[pet.key] = pool[pet.key] or {}
		table.insert(pool[pet.key], pet)
	end
	local nextPets = {}
	local added, removed = 0, 0
	for slot, info in ids do
		local petKey = info.id .. ":" .. info.tier
		local reuse = pool[petKey] and table.remove(pool[petKey], 1)
		if reuse then
			reuse.slot = slot
			table.insert(nextPets, reuse)
		else
			local pet = createPet(player, info.id, info.tier, slot, show)
			if pet then
				table.insert(nextPets, pet)
				added += 1
			end
		end
	end
	for _, list in pool do
		for _, pet in list do
			dismiss(entry, pet, show)
			removed += 1
		end
	end
	entry.pets = nextPets
	if show and player == localPlayer then
		if added > 0 then
			FX.sound("equip")
		elseif removed > 0 then
			FX.sound("unequip")
		end
	end
end

local function track(player: Player)
	if owners[player] then
		return
	end
	local entry = { pets = {}, leaving = {}, key = "", connections = {}, lastMove = 0 }
	owners[player] = entry
	table.insert(entry.connections, player:GetAttributeChangedSignal("EquippedPets"):Connect(function()
		rebuild(player, true)
	end))
	table.insert(entry.connections, player.CharacterAdded:Connect(function()
		refreshFilter()
		for _, pet in entry.pets do
			pet.placed = false -- nach Respawn direkt neben den Spieler setzen
		end
	end))
	refreshFilter()
	rebuild(player)
end

local function untrack(player: Player)
	local entry = owners[player]
	if not entry then
		return
	end
	owners[player] = nil
	for _, connection in entry.connections do
		connection:Disconnect()
	end
	clearPets(entry)
	refreshFilter()
end

for _, player in Players:GetPlayers() do
	track(player)
end
Players.PlayerAdded:Connect(track)
Players.PlayerRemoving:Connect(untrack)
localPlayer:GetAttributeChangedSignal("KS_ReduceFX"):Connect(function()
	for _, entry in owners do
		for _, pet in entry.pets do
			if pet.model then
				applyEffects(pet.model)
			end
		end
	end
end)
localPlayer:GetAttributeChangedSignal("KS_ShowPets"):Connect(function()
	for player in owners do
		rebuild(player)
	end
end)
-- Verkauf: eigene Pets machen einen Freudensprung (leicht versetzt)
localPlayer:GetAttributeChangedSignal("KS_PetCheer"):Connect(function()
	local entry = owners[localPlayer]
	if not entry then
		return
	end
	for _, pet in entry.pets do
		if not pet.cheerAt or clock - pet.cheerAt > CHEER_TIME then
			pet.cheerAt = clock + (pet.slot - 1) * 0.07
		end
	end
end)

RunService.RenderStepped:Connect(function(dt)
	dt = math.min(dt, 0.1)
	clock += dt
	local camera = Workspace.CurrentCamera
	local cameraPosition = camera and camera.CFrame.Position or Vector3.zero
	local followAlpha = 1 - math.exp(-FOLLOW_SPEED * dt)
	local turnAlpha = 1 - math.exp(-TURN_SPEED * dt)

	for player, entry in owners do
		-- abgelegte Pets: schrumpfen, steigen auf, verschwinden mit Funken
		for i = #entry.leaving, 1, -1 do
			local pet = entry.leaving[i]
			local model = pet.model
			local t = (clock - pet.leaveAt) / LEAVE_TIME
			-- dort weitermachen, wo das Pet zuletzt gezeichnet wurde (Boden, nicht Hueft-Hoehe)
			local base = pet.drawn or pet.position
			if not model or not model.Parent or t >= 1 then
				if model then
					if model.Parent then
						FX.burst(base + Vector3.new(0, 1.2, 0), rarityColor(pet.id), 12, 7)
					end
					model:Destroy()
				end
				pet.model = nil
				table.remove(entry.leaving, i)
			else
				setScale(model, math.max(1 - t * t, 0.08))
				model:PivotTo(CFrame.new(base + Vector3.new(0, t * 1.6, 0)) * CFrame.Angles(0, pet.yaw + t * 4, 0))
			end
		end

		local root = rootOf(player)
		if root and #entry.pets > 0 then
			local rootCf = root.CFrame
			local near = (rootCf.Position - cameraPosition).Magnitude < MAX_DISTANCE
			-- steht der Besitzer still? (dann setzen sich die Pets)
			if entry.lastRoot == nil or (rootCf.Position - entry.lastRoot).Magnitude > 0.05 then
				entry.lastMove = clock
			end
			entry.lastRoot = rootCf.Position
			local idle = clock - entry.lastMove > IDLE_AFTER
			-- Blickrichtung des Spielers nur um die Hochachse
			local look = rootCf.LookVector
			local flat = Vector3.new(look.X, 0, look.Z)
			local facing = flat.Magnitude > 0.01 and CFrame.lookAt(rootCf.Position, rootCf.Position + flat) or CFrame.new(rootCf.Position)
			for _, pet in entry.pets do
				local model = pet.model
				-- Auftauchen beim Ausruesten ("Plopp")
				if model and pet.spawnAt then
					local t = (clock - pet.spawnAt) / POP_TIME
					if t >= 1 or not near then
						setScale(model, 1)
						pet.spawnAt = nil
					else
						setScale(model, POP_START + (1 - POP_START) * backOut(t))
					end
				end
				if model and model.Parent then
					local target = (facing * CFrame.new(SLOT_OFFSETS[pet.slot])).Position
					if not pet.placed or (pet.position - target).Magnitude > TELEPORT_DISTANCE then
						pet.position = target
						pet.placed = true
					elseif near then
						pet.position = pet.position:Lerp(target, followAlpha)
					else
						pet.position = target
					end
					if not near then
						-- weit weg: ohne Raycast/Animation, nur 2x pro Sekunde mitziehen
						if pet.tag then
							pet.tag.Enabled = false
						end
						if clock - (pet.farUpdate or 0) > 0.5 then
							pet.farUpdate = clock
							pet.drawn = Vector3.new(pet.position.X, rootCf.Position.Y - 3, pet.position.Z)
							model:PivotTo(CFrame.new(pet.drawn) * CFrame.Angles(0, pet.yaw, 0))
						end
					else
						local floor = groundY(pet.position, rootCf.Position.Y - 3)
						local moving = (target - pet.position).Magnitude > 0.6
						local hover
						local tilt = 0
						if pet.fly then
							hover = 3.5 + math.sin(clock * (idle and 1.4 or 2.2) + pet.phase) * 0.6
						elseif moving then
							hover = math.abs(math.sin(clock * 9 + pet.phase)) * 0.6 -- kleine Huepfer beim Laufen
						elseif idle then
							hover = 0 -- hingesetzt, leicht nach hinten gelehnt
							tilt = math.rad(-7)
						else
							hover = math.sin(clock * 2 + pet.phase) * 0.12 + 0.12
						end
						-- in Laufrichtung drehen, im Stand in Blickrichtung des Spielers
						local direction = target - pet.position
						local wantYaw
						if Vector3.new(direction.X, 0, direction.Z).Magnitude > 0.3 then
							wantYaw = math.atan2(-direction.X, -direction.Z)
						else
							wantYaw = math.atan2(-flat.X, -flat.Z)
							if idle then
								-- schaut sich in Ruhe um
								wantYaw += math.sin(clock * 0.6 + pet.phase) * 0.6
							end
						end
						local diff = (wantYaw - pet.yaw + math.pi) % (2 * math.pi) - math.pi
						pet.yaw += diff * turnAlpha
						-- Freudensprung mit Drehung nach einem Verkauf
						local spin = 0
						if pet.cheerAt and clock >= pet.cheerAt then
							local t = (clock - pet.cheerAt) / CHEER_TIME
							if t >= 1 then
								pet.cheerAt = nil
							else
								hover += math.sin(t * math.pi) * 1.8
								spin = t * math.pi * 2
								tilt = 0
							end
						end
						pet.drawn = Vector3.new(pet.position.X, floor + hover, pet.position.Z)
						model:PivotTo(CFrame.new(pet.drawn) * CFrame.Angles(0, pet.yaw + spin, 0) * CFrame.Angles(tilt, 0, 0))
						-- Aura pulsiert (Epic/Legendary)
						for _, fx in pet.fx do
							fx.part.Transparency = math.clamp(fx.base + math.sin(clock * 3 + pet.phase) * 0.15, 0, 1)
						end
						-- Namensschild nur aus der Naehe, weich ein- und ausgeblendet
						if pet.tag then
							local distance = (pet.drawn - cameraPosition).Magnitude
							local fade = math.clamp((distance - pet.tagNear) / TAG_FADE, 0, 1)
							pet.tag.Enabled = fade < 1 and pet.spawnAt == nil
							if pet.tag.Enabled then
								pet.tagText.TextTransparency = fade
								pet.tagText.TextStrokeTransparency = 0.2 + fade * 0.8
							end
						end
					end
				end
			end
		end
	end
end)

-- Filterliste gelegentlich auffrischen (neue Charaktere, Accessoires)
task.spawn(function()
	while true do
		task.wait(5)
		refreshFilter()
	end
end)
