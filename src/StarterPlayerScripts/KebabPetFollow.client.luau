--[[
	KebabPetFollow  (LocalScript)
	Ort: StarterPlayer > StarterPlayerScripts > KebabPetFollow

	Zeigt die ausgeruesteten Pets ALLER Spieler an und laesst sie ihrem
	Besitzer folgen. Der Server legt nur fest, WELCHE Pets ausgeruestet sind
	(Attribut "EquippedPets" am Spieler, z.B. "dog,cat"); die Bewegung laeuft
	rein lokal auf jedem Client. Dadurch:
	  * kein Netzwerkverkehr pro Frame, kein Ruckeln durch Replikation
	  * Pets sind verankert und ohne Kollision -> sie blockieren niemanden
	  * Bodenhoehe per Raycast -> sie versinken nicht im Boden

	Einstellung "Pets anderer Spieler anzeigen" (Attribut KS_ShowPets am
	lokalen Spieler, gesetzt vom KebabClient) blendet fremde Pets aus.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local PetModels = require(ReplicatedStorage:WaitForChild("KebabPetModels"))
local PetConfig = require(ReplicatedStorage:WaitForChild("KebabPetConfig"))

local localPlayer = Players.LocalPlayer

local FOLLOW_SPEED = 9 -- je hoeher, desto direkter folgt das Pet
local TURN_SPEED = 8
local MAX_DISTANCE = 220 -- weiter entfernte Pets werden nicht animiert
local TELEPORT_DISTANCE = 60 -- springt der Spieler weit (Teleport), springt das Pet mit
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

-- [Player] = { pets = { { id, model, position, yaw, height, phase } }, key = "dog,cat" }
local owners: { [Player]: any } = {}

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
	entry.pets = {}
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

local function rebuild(player: Player)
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
	clearPets(entry)
	local count = 0
	for id in string.gmatch(wanted, "[^,]+") do
		if PetConfig.PetsById[id] and count < #SLOT_OFFSETS then
			local model = PetModels.build(id)
			if model then
				count += 1
				model.Name = player.Name .. "_" .. id
				local root = rootOf(player)
				local start = root and (root.CFrame * CFrame.new(SLOT_OFFSETS[count])).Position or Vector3.zero
				local height = model:GetAttribute("Height")
				local fx = {}
				for _, x in model:GetChildren() do
					if x:IsA("BasePart") and x:GetAttribute("FX") then
						table.insert(fx, { part = x, base = x.Transparency })
					end
				end
				applyEffects(model)
				model:PivotTo(CFrame.new(start))
				model.Parent = folder
				table.insert(entry.pets, {
					id = id,
					model = model,
					slot = count,
					position = start,
					yaw = 0,
					height = type(height) == "number" and height or 2,
					phase = math.random() * math.pi * 2,
					placed = root ~= nil,
					fly = PetConfig.PetsById[id].fly == true,
					fx = fx,
				})
			end
		end
	end
end

local function track(player: Player)
	if owners[player] then
		return
	end
	local entry = { pets = {}, key = "", connections = {} }
	owners[player] = entry
	table.insert(entry.connections, player:GetAttributeChangedSignal("EquippedPets"):Connect(function()
		rebuild(player)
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

local clock = 0
RunService.RenderStepped:Connect(function(dt)
	dt = math.min(dt, 0.1)
	clock += dt
	local camera = Workspace.CurrentCamera
	local cameraPosition = camera and camera.CFrame.Position or Vector3.zero
	local followAlpha = 1 - math.exp(-FOLLOW_SPEED * dt)
	local turnAlpha = 1 - math.exp(-TURN_SPEED * dt)

	for player, entry in owners do
		local root = rootOf(player)
		if root and #entry.pets > 0 then
			local rootCf = root.CFrame
			local near = (rootCf.Position - cameraPosition).Magnitude < MAX_DISTANCE
			-- Blickrichtung des Spielers nur um die Hochachse
			local look = rootCf.LookVector
			local flat = Vector3.new(look.X, 0, look.Z)
			local facing = flat.Magnitude > 0.01 and CFrame.lookAt(rootCf.Position, rootCf.Position + flat) or CFrame.new(rootCf.Position)
			for _, pet in entry.pets do
				local model = pet.model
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
						if clock - (pet.farUpdate or 0) > 0.5 then
							pet.farUpdate = clock
							model:PivotTo(CFrame.new(pet.position.X, rootCf.Position.Y - 3, pet.position.Z) * CFrame.Angles(0, pet.yaw, 0))
						end
					else
						local floor = groundY(pet.position, rootCf.Position.Y - 3)
						local moving = (target - pet.position).Magnitude > 0.6
						local hover
						if pet.fly then
							hover = 3.5 + math.sin(clock * 2.2 + pet.phase) * 0.6
						elseif moving then
							hover = math.abs(math.sin(clock * 9 + pet.phase)) * 0.6 -- kleine Huepfer beim Laufen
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
						end
						local diff = (wantYaw - pet.yaw + math.pi) % (2 * math.pi) - math.pi
						pet.yaw += diff * turnAlpha
						model:PivotTo(CFrame.new(pet.position.X, floor + hover, pet.position.Z) * CFrame.Angles(0, pet.yaw, 0))
						-- Aura pulsiert (Epic/Legendary)
						for _, fx in pet.fx do
							fx.part.Transparency = math.clamp(fx.base + math.sin(clock * 3 + pet.phase) * 0.15, 0, 1)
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
