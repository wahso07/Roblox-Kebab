--[[
	KebabWorldFX  (LocalScript)
	Ort: StarterPlayer > StarterPlayerScripts > KebabWorldFX
	(Alternative, falls StarterPlayerScripts in Studio Lite fehlt: StarterGui)

	Rein optische Effekte, nur auf diesem Geraet (kein Netzwerkverkehr):
	  * drehende Doenerspiesse, Foerderbaender, Hubschrauber-Rotor
	  * Tag-/Nacht-Wechsel, Laternen gehen nachts an
	  * Autos fahren durch die Stadt und um den Kreisverkehr
	  * "+$" Anzeige bei Verkaeufen, Feuerwerk, Stufen-Konfetti
	  * Bau-Animation neuer Gebaeudeteile, Pad-Rueckmeldungen, Upgrade-Funken
	  * Mitarbeiter-Bewegungen, automatische Tueren, Produktionsanzeige
	  * Kauf-Knoepfe: eigene Pads/Schalter sichtbar, fremde ausgeblendet
	  * Status der Pads (gekauft / gesperrt / zu teuer / "Dir fehlen ...")

	Funktioniert auch mit StreamingEnabled (Objekte werden per Tag erfasst).
]]

local CollectionService = game:GetService("CollectionService")
local Debris = game:GetService("Debris")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local player = Players.LocalPlayer
local Config = require(ReplicatedStorage:WaitForChild("KebabConfig"))
local PetConfig = require(ReplicatedStorage:WaitForChild("KebabPetConfig"))
local remotes = ReplicatedStorage:WaitForChild("KebabRemotes")
local FX = require(script.Parent:WaitForChild("KebabFX"))

local ownedSet = {}

-------------------------------------------------------------------------------
-- Getaggte Objekte verfolgen
-------------------------------------------------------------------------------
local function track(tag: string, onAdded: (Instance) -> (), onRemoved: ((Instance) -> ())?)
	for _, instance in CollectionService:GetTagged(tag) do
		task.spawn(onAdded, instance)
	end
	CollectionService:GetInstanceAddedSignal(tag):Connect(onAdded)
	if onRemoved then
		CollectionService:GetInstanceRemovedSignal(tag):Connect(onRemoved)
	end
end

local spits = {} -- [Model] = Basis-Pivot
local rotors = {}
local beltItems = {} -- [BasePart] = { from, to, phase }
local lampLights = {}
local petDisplays = {} -- [Model] = { base, phase }
local eggDisplays = {} -- [Model] = { base, phase }

track("KebabEggDisplay", function(model)
	local base = model:GetAttribute("BaseCFrame")
	if model:IsA("Model") and typeof(base) == "CFrame" then
		eggDisplays[model] = { base = base, phase = math.random() * math.pi * 2 }
	end
end, function(model)
	eggDisplays[model] = nil
end)

track("KebabPetDisplay", function(model)
	local base = model:GetAttribute("BaseCFrame")
	if model:IsA("Model") and typeof(base) == "CFrame" then
		petDisplays[model] = { base = base, phase = math.random() * math.pi * 2 }
	end
end, function(model)
	petDisplays[model] = nil
end)

track("KebabSpit", function(model)
	if model:IsA("Model") then
		spits[model] = model:GetPivot()
	end
end, function(model)
	spits[model] = nil
end)

track("KebabRotor", function(model)
	if model:IsA("Model") then
		rotors[model] = model:GetPivot()
	end
end, function(model)
	rotors[model] = nil
end)

track("KebabBeltItem", function(part)
	if part:IsA("BasePart") then
		local from = part:GetAttribute("From")
		local to = part:GetAttribute("To")
		if typeof(from) == "Vector3" and typeof(to) == "Vector3" then
			beltItems[part] = { from = from, to = to, phase = part:GetAttribute("Phase") or 0, rotation = part.CFrame.Rotation }
		end
	end
end, function(part)
	beltItems[part] = nil
end)

track("KebabLampLight", function(light)
	lampLights[light] = true
end, function(light)
	lampLights[light] = nil
end)

-------------------------------------------------------------------------------
-- Animationen (Spiesse, Rotoren, Foerderbaender)
-------------------------------------------------------------------------------
local MAX_ANIM_DISTANCE = 260
local spinAngle = 0
local beltTime = 0

RunService.RenderStepped:Connect(function(dt)
	local camera = Workspace.CurrentCamera
	if not camera then
		return
	end
	local cameraPosition = camera.CFrame.Position
	spinAngle += dt * 0.8
	beltTime += dt

	for model, basePivot in spits do
		if model.Parent and (basePivot.Position - cameraPosition).Magnitude < MAX_ANIM_DISTANCE then
			model:PivotTo(basePivot * CFrame.Angles(0, spinAngle, 0))
		end
	end
	for model, basePivot in rotors do
		if model.Parent and (basePivot.Position - cameraPosition).Magnitude < MAX_ANIM_DISTANCE * 1.5 then
			local speed = model:GetAttribute("Speed") or 1
			model:PivotTo(basePivot * CFrame.Angles(0, spinAngle * 12 * speed, 0))
		end
	end
	-- Ausstellungs-Pets drehen sich langsam und schweben leicht
	for model, info in petDisplays do
		if model.Parent and (info.base.Position - cameraPosition).Magnitude < 140 then
			local t = beltTime + info.phase
			model:PivotTo(info.base * CFrame.new(0, 0.25 + math.sin(t * 2) * 0.25, 0) * CFrame.Angles(0, t * 0.6, 0))
		end
	end
	-- Eier schweben und drehen sich langsam, mit leichtem Wackeln
	for model, info in eggDisplays do
		if model.Parent and (info.base.Position - cameraPosition).Magnitude < 180 then
			local t = beltTime + info.phase
			model:PivotTo(info.base * CFrame.new(0, 0.6 + math.sin(t * 1.4) * 0.5, 0) * CFrame.Angles(0, t * 0.5, math.sin(t * 2.3) * 0.05))
		end
	end
	for part, info in beltItems do
		if part.Parent and (info.from - cameraPosition).Magnitude < MAX_ANIM_DISTANCE then
			local length = (info.to - info.from).Magnitude
			if length > 0.1 then
				local f = (info.phase + beltTime * 5 / length) % 1
				part.CFrame = CFrame.new(info.from:Lerp(info.to, f)) * info.rotation
			end
		end
	end
end)

-------------------------------------------------------------------------------
-- Tag / Nacht
-------------------------------------------------------------------------------
local DAY_LENGTH = 12 * 60 -- Sekunden fuer 24 Spielstunden
local clock = 9
local lightsOn = nil

RunService.Heartbeat:Connect(function(dt)
	local dayNight = player:GetAttribute("KS_DayNight")
	if dayNight == false then
		clock = 14
	else
		clock = (clock + dt * 24 / DAY_LENGTH) % 24
	end
	Lighting.ClockTime = clock
	local night = clock < 6.4 or clock > 17.8
	if night ~= lightsOn then
		lightsOn = night
		for light in lampLights do
			if light.Parent then
				(light :: Light).Enabled = night
			end
		end
	end
end)
-- neu gestreamte Lampen sofort richtig schalten
CollectionService:GetInstanceAddedSignal("KebabLampLight"):Connect(function(light)
	if lightsOn ~= nil then
		(light :: Light).Enabled = lightsOn
	end
end)

-------------------------------------------------------------------------------
-- Kauf-Knoepfe: nur eigene anzeigen
-------------------------------------------------------------------------------
local prompts = {}

local function updatePrompt(prompt: ProximityPrompt)
	local owner = prompt:GetAttribute("OwnerUserId")
	if owner == nil then
		return -- gemeinsame Pads im Kaufzentrum: immer sichtbar
	end
	local mine = owner == player.UserId
	if prompt:GetAttribute("ServePrompt") then
		prompt.Enabled = mine and prompt:GetAttribute("HasCustomer") == true
	else
		prompt.Enabled = mine
	end
end

local function watchPrompt(instance: Instance)
	if not instance:IsA("ProximityPrompt") or prompts[instance] then
		return
	end
	prompts[instance] = true
	updatePrompt(instance)
	instance.AttributeChanged:Connect(function()
		updatePrompt(instance)
	end)
	instance.Destroying:Connect(function()
		prompts[instance] = nil
	end)
end

for _, folderName in { "KebabPlots", "KebabWorld" } do
	task.spawn(function()
		local folder = Workspace:WaitForChild(folderName, 60)
		if not folder then
			return
		end
		for _, descendant in folder:GetDescendants() do
			watchPrompt(descendant)
		end
		folder.DescendantAdded:Connect(watchPrompt)
	end)
end

-------------------------------------------------------------------------------
-- Status der Pads im Kaufzentrum und auf dem eigenen Grundstueck (pro Spieler)
-------------------------------------------------------------------------------
-- Knopf-Farben der Pads: gruen = kaufbar, rot = Geld fehlt, dunkel = gesperrt/gekauft
local PAD_READY = Color3.fromRGB(60, 230, 80)
local PAD_SHORT = Color3.fromRGB(255, 70, 60)
local PAD_LOCKED = Color3.fromRGB(120, 40, 40)
local PAD_DONE = Color3.fromRGB(120, 120, 130)

local function updatePadModel(model: Model, money: number)
	local base = model:FindFirstChild("Base")
	local info = base and base:FindFirstChild("PadInfo")
	local status = info and info:FindFirstChild("Status", true)
	local button = model:FindFirstChild("Button")
	if not status then
		return
	end
	local text, color, buttonColor
	local upgradeCost = model:GetAttribute("Cost")
	if model:GetAttribute("UpgradeId") and type(upgradeCost) == "number" then
		if money >= upgradeCost then
			text, color, buttonColor = "⬆ Drauftreten!", Color3.fromRGB(255, 230, 70), PAD_READY
		else
			text, color, buttonColor = "Fehlt " .. Config.formatMoney(upgradeCost - money), Color3.fromRGB(255, 150, 120), PAD_SHORT
		end
	else
		local item = Config.ItemsById[model:GetAttribute("ItemId")]
		if not item then
			return
		end
		local itemStatus, missing = Config.itemStatus(item, ownedSet)
		if itemStatus == "owned" then
			text, color, buttonColor = "✓ Gekauft", Color3.fromRGB(120, 255, 110), PAD_DONE
		elseif itemStatus == "locked" then
			text, color, buttonColor = "🔒 " .. Config.requirementText(missing), Color3.fromRGB(255, 150, 120), PAD_LOCKED
		elseif money >= item.price then
			text, color, buttonColor = if item.id == "stand" then "Jetzt bauen!" else "Jetzt kaufbar!", Color3.fromRGB(255, 230, 70), PAD_READY
		else
			text, color, buttonColor = "Dir fehlen " .. Config.formatMoney(item.price - money), Color3.fromRGB(255, 150, 120), PAD_SHORT
		end
	end
	(status :: TextLabel).Text = text;
	(status :: TextLabel).TextColor3 = color
	if button and button:IsA("BasePart") then
		button.Color = buttonColor
	end
end

local function updateCenterPads()
	local money = (player:GetAttribute("Money") :: number?) or 0
	local world = Workspace:FindFirstChild("KebabWorld")
	local shopPads = world and world:FindFirstChild("ShopPads")
	if shopPads then
		for _, model in shopPads:GetDescendants() do
			if model:IsA("Model") and model:GetAttribute("ItemId") then
				updatePadModel(model, money)
			end
		end
	end
	-- eigene Pads auf dem Grundstueck
	local index = player:GetAttribute("PlotIndex")
	local plots = Workspace:FindFirstChild("KebabPlots")
	local plot = index and plots and plots:FindFirstChild("Plot" .. tostring(index))
	local ownPads = plot and plot:FindFirstChild("Pads")
	if ownPads then
		for _, model in ownPads:GetChildren() do
			if model:IsA("Model") and (model:GetAttribute("ItemId") or model:GetAttribute("UpgradeId")) then
				updatePadModel(model, money)
			end
		end
	end
end

-- Ei-Stationen: Statuszeile pro Spieler (gesperrt / Preis, bezahlbar oder nicht)
local lastState = nil
local function updatePetStalls(state)
	lastState = state
	local world = Workspace:FindFirstChild("KebabWorld")
	local plaza = world and world:FindFirstChild("PetPlaza")
	if not plaza then
		return
	end
	local stage = state.stats and state.stats.stage or 0
	local money = player:GetAttribute("Money")
	money = type(money) == "number" and money or (state.money or 0)
	for _, prompt in plaza:GetDescendants() do
		local eggId = prompt:IsA("ProximityPrompt") and prompt:GetAttribute("OpenEgg")
		local egg = eggId and PetConfig.EggsById[eggId]
		local info = egg and prompt.Parent and prompt.Parent:FindFirstChild("EggInfo")
		local label = info and info:FindFirstChild("Status")
		if label and label:IsA("TextLabel") then
			if PetConfig.eggStatus(egg, stage) == "locked" then
				label.Text = string.format("🔒 ab Unternehmensstufe %d", egg.requiresStage)
				label.TextColor3 = Color3.fromRGB(255, 150, 150)
				prompt.ActionText = "Ei ansehen"
			else
				local affordable = money >= egg.price
				label.Text = Config.formatMoney(egg.price) .. (affordable and "  ✔" or "")
				label.TextColor3 = affordable and Color3.fromRGB(120, 235, 120) or Color3.fromRGB(255, 225, 90)
				prompt.ActionText = "Ei öffnen"
			end
		end
	end
end

remotes:WaitForChild("State").OnClientEvent:Connect(function(state)
	if type(state) == "table" and state.ready then
		ownedSet = {}
		for _, id in state.owned do
			ownedSet[id] = true
		end
		updateCenterPads()
		updatePetStalls(state)
	end
end)
local lastPadUpdate = 0
local padUpdateQueued = false
local function refreshPadsNow()
	lastPadUpdate = os.clock()
	updateCenterPads()
	if lastState then
		updatePetStalls(lastState)
	end
end
-- hoechstens einmal pro Sekunde, aber die letzte Aenderung wird immer nachgezogen
player:GetAttributeChangedSignal("Money"):Connect(function()
	if os.clock() - lastPadUpdate > 1 then
		refreshPadsNow()
	elseif not padUpdateQueued then
		padUpdateQueued = true
		task.delay(1, function()
			padUpdateQueued = false
			refreshPadsNow()
		end)
	end
end)
task.spawn(function()
	while true do
		task.wait(5)
		updateCenterPads() -- auch nachgeladene (gestreamte) Pads erfassen
		if lastState then
			updatePetStalls(lastState)
		end
	end
end)

-------------------------------------------------------------------------------
-- "+$" Anzeige bei Verkaeufen
-------------------------------------------------------------------------------
local fxFolder = Instance.new("Folder")
fxFolder.Name = "KebabLocalFX"
fxFolder.Parent = Workspace

local function anchorPart(position: Vector3): Part
	local part = Instance.new("Part")
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Transparency = 1
	part.Size = Vector3.new(0.2, 0.2, 0.2)
	part.CFrame = CFrame.new(position)
	part.Parent = fxFolder
	return part
end

remotes:WaitForChild("SaleFx").OnClientEvent:Connect(function(payload)
	if player:GetAttribute("KS_Popups") == false or type(payload) ~= "table" then
		return
	end
	local position = typeof(payload.position) == "Vector3" and payload.position
	if not position then
		return
	end
	local part = anchorPart(position)
	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.fromOffset(160, 50)
	gui.AlwaysOnTop = true
	gui.LightInfluence = 0
	gui.Parent = part
	local text = Instance.new("TextLabel")
	text.Size = UDim2.fromScale(1, 1)
	text.BackgroundTransparency = 1
	text.Font = Enum.Font.FredokaOne
	text.TextScaled = true
	text.TextColor3 = Color3.fromRGB(120, 240, 110)
	text.TextStrokeTransparency = 0.2
	text.Text = "+" .. Config.formatMoney(tonumber(payload.amount) or 0)
	text.Parent = gui
	TweenService:Create(part, TweenInfo.new(1.4, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { CFrame = CFrame.new(position + Vector3.new(0, 6, 0)) }):Play()
	TweenService:Create(text, TweenInfo.new(1.4, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
	Debris:AddItem(part, 1.5)
end)

-------------------------------------------------------------------------------
-- Feuerwerk und Stufen-Konfetti
-------------------------------------------------------------------------------
local function plotCenter(plotIndex: number): Vector3?
	local plots = Workspace:FindFirstChild("KebabPlots")
	local plot = plots and plots:FindFirstChild("Plot" .. plotIndex)
	local base = plot and plot:FindFirstChild("Base")
	local lawn = base and base:FindFirstChild("Lawn")
	return lawn and (lawn :: BasePart).Position or nil
end

-- Mitte des Tors eines Grundstuecks (Boden)
local function plotGate(plotIndex: number): Vector3?
	local plots = Workspace:FindFirstChild("KebabPlots")
	local plot = plots and plots:FindFirstChild("Plot" .. plotIndex)
	local base = plot and plot:FindFirstChild("Base")
	local gate = base and base:FindFirstChild("Gate")
	local sign = gate and gate:FindFirstChild("GateSign")
	if sign and sign:IsA("BasePart") then
		return Vector3.new(sign.Position.X, 0.5, sign.Position.Z)
	end
	return nil
end

local function burst(position: Vector3, color: Color3, count: number, speed: number)
	local part = anchorPart(position)
	local emitter = Instance.new("ParticleEmitter")
	emitter.Rate = 0
	emitter.Lifetime = NumberRange.new(1.2, 2)
	emitter.Speed = NumberRange.new(speed * 0.6, speed)
	emitter.SpreadAngle = Vector2.new(180, 180)
	emitter.Acceleration = Vector3.new(0, -20, 0)
	emitter.Drag = 1.5
	emitter.LightEmission = 1
	emitter.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.2), NumberSequenceKeypoint.new(1, 0.2) })
	emitter.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(1, 1) })
	emitter.Color = ColorSequence.new(color)
	emitter.Parent = part
	emitter:Emit(count)
	Debris:AddItem(part, 3)
end

local FIREWORK_COLORS = {
	Color3.fromRGB(255, 80, 80),
	Color3.fromRGB(255, 210, 60),
	Color3.fromRGB(80, 200, 255),
	Color3.fromRGB(160, 255, 120),
	Color3.fromRGB(230, 120, 255),
}

remotes:WaitForChild("Effect").OnClientEvent:Connect(function(payload)
	if type(payload) ~= "table" then
		return
	end
	local rng = Random.new()
	if payload.kind == "padDenied" then
		-- Kauf abgelehnt: Pad wackelt und leuchtet rot (nur beim Kaeufer)
		local itemId = payload.itemId
		local model: Model? = nil
		if payload.center then
			local world = Workspace:FindFirstChild("KebabWorld")
			local shopPads = world and world:FindFirstChild("ShopPads")
			if shopPads then
				for _, d in shopPads:GetDescendants() do
					if d:IsA("Model") and d:GetAttribute("ItemId") == itemId then
						model = d
						break
					end
				end
			end
		elseif type(payload.plotIndex) == "number" then
			local plots = Workspace:FindFirstChild("KebabPlots")
			local plot = plots and plots:FindFirstChild("Plot" .. payload.plotIndex)
			local pads = plot and plot:FindFirstChild("Pads")
			local found = pads and pads:FindFirstChild(if payload.upgradeId then "UpPad_" .. tostring(payload.upgradeId) else "Pad_" .. tostring(itemId))
			if found and found:IsA("Model") then
				model = found
			end
		end
		if model then
			FX.padDenied(model)
		end
		return
	end
	if type(payload.plotIndex) ~= "number" then
		return
	end
	local center = plotCenter(payload.plotIndex)
	if not center then
		return
	end
	if payload.kind == "fireworks" then
		for i = 1, 14 do
			task.delay(i * 0.4, function()
				local position = center + Vector3.new(rng:NextNumber(-150, 150), rng:NextNumber(70, 120), rng:NextNumber(-120, 120))
				burst(position, FIREWORK_COLORS[rng:NextInteger(1, #FIREWORK_COLORS)], 120, 45)
			end)
		end
	elseif payload.kind == "stage" then
		-- Feuerwerk ueber dem Grundstueck + goldene Lichtsaeule am Tor
		for i = 1, (if FX.reduced() then 2 else 6) do
			task.delay(i * 0.25, function()
				local position = center + Vector3.new(rng:NextNumber(-60, 60), rng:NextNumber(30, 50), rng:NextNumber(-150, -60))
				burst(position, FIREWORK_COLORS[rng:NextInteger(1, #FIREWORK_COLORS)], 80, 30)
			end)
		end
		local gate = plotGate(payload.plotIndex)
		if gate then
			FX.beam(gate, Color3.fromRGB(255, 220, 90), 60, 1.6)
			FX.ring(gate + Vector3.new(0, 0.5, 0), Color3.fromRGB(255, 220, 90), 30, 1)
		end
	elseif payload.kind == "build" then
		-- Bauplan ausblenden, Ring + Lichtsaeule am Pad (die Gebaeudeteile
		-- animiert onBuildingAdded, sobald sie ankommen)
		local plots = Workspace:FindFirstChild("KebabPlots")
		local plot = plots and plots:FindFirstChild("Plot" .. payload.plotIndex)
		if plot then
			for _, child in plot:GetChildren() do
				if child.Name == "Blueprint" and child:GetAttribute("Fading") then
					for _, p in child:GetDescendants() do
						if p:IsA("BasePart") then
							FX.tween(p, 1.2, { Transparency = 1 })
						end
					end
				end
			end
		end
		if typeof(payload.padPosition) == "Vector3" then
			FX.ring(payload.padPosition + Vector3.new(0, 0.6, 0), Color3.fromRGB(255, 220, 90), 9, 0.6)
			FX.beam(payload.padPosition, Color3.fromRGB(255, 235, 150), 30, 0.9)
		end
	elseif payload.kind == "upgrade" then
		-- Upgrade: Funken und Ringwelle am Verkaufsgebaeude, schwebender Text
		local plots = Workspace:FindFirstChild("KebabPlots")
		local plot = plots and plots:FindFirstChild("Plot" .. payload.plotIndex)
		local buildings = plot and plot:FindFirstChild("Buildings")
		local sales = buildings and buildings:FindFirstChild("sales")
		if sales and sales:IsA("Model") then
			local cf, size = sales:GetBoundingBox()
			local top = cf.Position + Vector3.new(0, size.Y / 2 + 2, 0)
			local ground = cf.Position - Vector3.new(0, size.Y / 2 - 0.5, 0)
			FX.burst(top, Color3.fromRGB(130, 255, 150), 40, 16)
			FX.ring(ground, Color3.fromRGB(130, 255, 150), math.max(size.X, size.Z) * 0.75, 0.8)
			local upgrade = Config.UpgradesById[payload.upgradeId]
			if upgrade then
				FX.floatText(top, string.format("⬆ %s %s · Stufe %d", upgrade.icon or "", upgrade.name, tonumber(payload.level) or 1), Color3.fromRGB(160, 255, 160), 9)
			end
		end
	end
end)

-------------------------------------------------------------------------------
-- Bau-Animation: neue Gebaeudeteile bauen sich auf, sobald sie ankommen
-------------------------------------------------------------------------------
local GROUP_STYLE = {
	staff = "worker",
	decor_sign = "decor",
	decor_garden = "decor",
	decor_flags = "decor",
	decor_lights = "decor",
	stagelights = "decor",
}

-- Von hier fliegen die Bauteile los: Position des Grundstuecksbesitzers
local function ownerOrigin(model: Instance): Vector3?
	local buildings = model.Parent
	local plot = buildings and buildings.Parent
	local ownerId = plot and plot:GetAttribute("OwnerUserId")
	local owner = if type(ownerId) == "number" then Players:GetPlayerByUserId(ownerId) else nil
	local character = owner and owner.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if root and root:IsA("BasePart") then
		return root.Position
	end
	return nil
end

local function onBuildingAdded(model: Instance)
	if not model:IsA("Model") then
		return
	end
	local seq = model:GetAttribute("BuildSeq")
	if seq == nil then
		-- der Server setzt die Markierung im selben Moment; falls sie einen
		-- Augenblick nach dem Modell ankommt, kurz darauf warten
		local deadline = os.clock() + 0.5
		while model.Parent and model:GetAttribute("BuildSeq") == nil and os.clock() < deadline do
			task.wait(0.05)
		end
		seq = model:GetAttribute("BuildSeq")
	end
	local builtAt = model:GetAttribute("BuildTime")
	if type(seq) ~= "number" or type(builtAt) ~= "number" or not model.Parent then
		return
	end
	-- nur frische Kaeufe (nicht beim Beitreten oder spaeterem Nachladen)
	if Workspace:GetServerTimeNow() - builtAt > 4 then
		return
	end
	FX.animateBuild(model, seq, GROUP_STYLE[model.Name] or "building", ownerOrigin(model))
end

task.spawn(function()
	local plots = Workspace:WaitForChild("KebabPlots", 60)
	if not plots then
		return
	end
	local function watchPlot(plot: Instance)
		local buildings = plot:WaitForChild("Buildings", 30)
		if buildings then
			buildings.ChildAdded:Connect(onBuildingAdded)
		end
	end
	for _, plot in plots:GetChildren() do
		task.spawn(watchPlot, plot)
	end
	plots.ChildAdded:Connect(watchPlot)
end)

-------------------------------------------------------------------------------
-- Kauf-Pads: sofortige Rueckmeldung beim Betreten/Druecken, neue Pads
-------------------------------------------------------------------------------
local startedAt = os.clock()

local function padOwner(button: Instance): number?
	local model = button.Parent
	return model and model:GetAttribute("OwnerUserId") or nil
end

track("KebabPadButton", function(button)
	if not button:IsA("BasePart") then
		return
	end
	local owner = padOwner(button)
	if owner ~= player.UserId then
		return -- nur eigene Grundstueck-Pads reagieren auf Betreten
	end
	-- neu erschienenes Pad (nicht beim ersten Laden)
	if os.clock() - startedAt > 4 and button.Parent and button.Parent:IsA("Model") then
		FX.padAppear(button.Parent)
	end
	button.Touched:Connect(function(hit)
		local character = player.Character
		if character and hit:IsDescendantOf(character) then
			FX.padPress(button)
		end
	end)
end)

ProximityPromptService.PromptTriggered:Connect(function(prompt)
	if prompt.Name ~= "BuyPrompt" then
		return
	end
	local model = prompt.Parent and prompt.Parent.Parent
	local button = model and model:FindFirstChild("Button")
	if button and button:IsA("BasePart") then
		FX.padPress(button)
	end
end)

-------------------------------------------------------------------------------
-- Mitarbeiter: erkennbare Arbeitsbewegungen (rein lokal, Arme/Kopf/Koerper)
-------------------------------------------------------------------------------
local workers = {} -- [Model] = { base, task, phase, parts }
local SHOULDER = { [-1] = CFrame.new(-1.5, 3.9, -0.3), [1] = CFrame.new(1.5, 3.9, -0.3) }
local NECK = CFrame.new(0, 4.05, 0)

track("KebabWorker", function(model)
	local base = model:GetAttribute("BaseCFrame")
	if not model:IsA("Model") or typeof(base) ~= "CFrame" then
		return
	end
	local entry = { base = base, task = model:GetAttribute("Task") or "break", phase = math.random() * 20, parts = {} }
	for _, p in model:GetChildren() do
		if p:IsA("BasePart") then
			-- Ruhelage (nicht die verschobene Lage waehrend der Bau-Animation)
			local rel = base:ToObjectSpace(FX.restCFrame(p))
			local kind = "body"
			if p.Name == "LeftArm" then
				kind = "left"
				rel = SHOULDER[-1]:ToObjectSpace(rel)
			elseif p.Name == "RightArm" then
				kind = "right"
				rel = SHOULDER[1]:ToObjectSpace(rel)
			elseif p.Name == "Head" or p.Name == "Eye" or p.Name == "Hat" or p.Name == "HatTop" then
				kind = "head"
				rel = NECK:ToObjectSpace(rel)
			end
			table.insert(entry.parts, { part = p, rel = rel, kind = kind })
		end
	end
	workers[model] = entry
end, function(model)
	workers[model] = nil
end)

-- Winkel (Bogenmass) fuer Arme (vorwaerts = positiv), Kopf (Nicken, Drehen), Koerper
local function pose(task: string, t: number)
	local right, left, nod, turn, bob, sway = 0.05, 0.05, 0, 0, 0, 0
	bob = math.sin(t * 2) * 0.04
	if task == "counter" then
		-- bedienen: alle 4 s reicht er einen Doener ueber die Theke
		local cycle = t % 4
		local serve = if cycle < 0.9 then math.sin(cycle / 0.9 * math.pi) else 0
		right = 0.25 + serve * 1.25
		left = 0.15 + math.sin(t * 1.3) * 0.05
		turn = math.sin(t * 0.5) * 0.25
		sway = math.sin(t * 0.7) * 0.05
	elseif task == "cook" then
		-- schneiden / wenden
		right = 0.75 + math.sin(t * 9) * 0.35
		left = 0.6 + math.sin(t * 9 + math.pi) * 0.25
		nod = 0.3
	elseif task == "machine" then
		right = 1.1 + math.sin(t * 5) * 0.55
		left = 0.7
		nod = 0.2
		bob += math.abs(math.sin(t * 5)) * 0.06
	elseif task == "pack" then
		right = 0.95 + math.sin(t * 3) * 0.2
		left = 0.95 + math.sin(t * 3 + 1.5) * 0.2
		sway = math.sin(t * 1.5) * 0.25
		nod = 0.25
	elseif task == "carry" then
		right, left = 0.95, 0.95
		sway = math.sin(t * 0.8) * 0.6
		bob += math.abs(math.sin(t * 4)) * 0.08
	elseif task == "office" then
		right = 0.9 + math.sin(t * 14) * 0.07
		left = 0.9 + math.sin(t * 14 + 2) * 0.07
		nod = 0.15 + math.sin(t * 0.6) * 0.05
	else -- Pause: entspannt, gelegentlich strecken und umschauen
		local cycle = t % 12
		local stretch = if cycle < 1.2 then math.sin(cycle / 1.2 * math.pi) else 0
		right = 0.05 + stretch * 2.7
		left = 0.05 + stretch * 2.7
		turn = math.sin(t * 0.4) * 0.6
		sway = math.sin(t * 0.3) * 0.15
	end
	return right, left, nod, turn, bob, sway
end

local workerFrame = 0
RunService.RenderStepped:Connect(function()
	local camera = Workspace.CurrentCamera
	if not camera or next(workers) == nil then
		return
	end
	workerFrame += 1
	local reduced = FX.reduced()
	if reduced and workerFrame % 3 ~= 0 then
		return
	end
	local cameraPosition = camera.CFrame.Position
	local now = os.clock()
	for model, entry in workers do
		if model.Parent and (entry.base.Position - cameraPosition).Magnitude < 130 and not FX.isBuilding(model.Parent) then
			local right, left, nod, turn, bob, sway = pose(entry.task, now + entry.phase)
			local body = entry.base * CFrame.new(0, bob, 0) * CFrame.Angles(0, sway, 0)
			for _, info in entry.parts do
				local p = info.part
				if p.Parent then
					if info.kind == "right" then
						p.CFrame = body * SHOULDER[1] * CFrame.Angles(right, 0, 0) * info.rel
					elseif info.kind == "left" then
						p.CFrame = body * SHOULDER[-1] * CFrame.Angles(left, 0, 0) * info.rel
					elseif info.kind == "head" then
						p.CFrame = body * NECK * CFrame.Angles(-nod, turn, 0) * info.rel
					else
						p.CFrame = body * info.rel
					end
				end
			end
		end
	end
end)

-------------------------------------------------------------------------------
-- Automatische Schiebetueren (oeffnen sich, wenn jemand davor steht)
-------------------------------------------------------------------------------
local doors = {} -- [BasePart] = { closed, axis, distance, open }

track("KebabAutoDoor", function(part)
	local axis = part:GetAttribute("SlideAxis")
	local distance = part:GetAttribute("SlideDistance")
	if part:IsA("BasePart") and typeof(axis) == "Vector3" and type(distance) == "number" then
		local closed = part:GetAttribute("ClosedCFrame")
		doors[part] = { closed = if typeof(closed) == "CFrame" then closed else part.CFrame, axis = axis, distance = distance, open = false }
	end
end, function(part)
	doors[part] = nil
end)

local function characterPositions(): { Vector3 }
	local list = {}
	for _, p in Players:GetPlayers() do
		local character = p.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		if root and root:IsA("BasePart") then
			table.insert(list, root.Position)
		end
	end
	for _, npc in CollectionService:GetTagged("KebabNPC") do
		local root = npc:FindFirstChild("HumanoidRootPart")
		if root and root:IsA("BasePart") then
			table.insert(list, root.Position)
		end
	end
	return list
end

task.spawn(function()
	while true do
		task.wait(0.2)
		local camera = Workspace.CurrentCamera
		if camera and next(doors) ~= nil then
			local cameraPosition = camera.CFrame.Position
			local positions = characterPositions()
			for door, info in doors do
				if door.Parent and (info.closed.Position - cameraPosition).Magnitude < 220 then
					local center = info.closed.Position
					local near = false
					for _, position in positions do
						local flat = Vector3.new(position.X - center.X, 0, position.Z - center.Z)
						if flat.Magnitude < 9 and math.abs(position.Y - center.Y) < 9 then
							near = true
							break
						end
					end
					if near ~= info.open then
						info.open = near
						local goal = if near then info.closed + info.axis * info.distance else info.closed
						FX.tween(door, if near then 0.35 else 0.5, { CFrame = goal }, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
					end
				end
			end
		end
	end
end)

-------------------------------------------------------------------------------
-- Produktionsanzeige ueber dem eigenen Produktionsgebaeude
-------------------------------------------------------------------------------
local PRODUCTION_GROUPS = { "megafactory", "factory", "production", "coldstorage", "packaging", "warehouse", "hub", "branch1", "branch2" }
local PRODUCTION_CYCLE = 5
local production = { gui = nil :: BillboardGui?, anchor = nil :: Part?, fill = nil :: Frame?, rate = nil :: TextLabel?, perSec = 0, group = nil :: string? }

local function productionModel(): Model?
	local index = player:GetAttribute("PlotIndex")
	local plots = Workspace:FindFirstChild("KebabPlots")
	local plot = index and plots and plots:FindFirstChild("Plot" .. tostring(index))
	local buildings = plot and plot:FindFirstChild("Buildings")
	if not buildings then
		return nil
	end
	for _, name in PRODUCTION_GROUPS do
		local model = buildings:FindFirstChild(name)
		if model and model:IsA("Model") then
			return model
		end
	end
	return nil
end

local function ensureProductionGui()
	local model = productionModel()
	if not model or production.perSec <= 0 then
		if production.anchor then
			production.anchor:Destroy()
			production.anchor = nil
			production.gui = nil
		end
		return
	end
	local cf, size = model:GetBoundingBox()
	local top = cf.Position + Vector3.new(0, size.Y / 2 + 6, 0)
	if not production.anchor or production.group ~= model.Name then
		if production.anchor then
			production.anchor:Destroy()
		end
		local anchor = anchorPart(top)
		anchor.Name = "ProductionAnchor"
		local gui = Instance.new("BillboardGui")
		gui.Name = "ProductionGui"
		gui.Size = UDim2.fromOffset(230, 70)
		gui.MaxDistance = 260
		gui.LightInfluence = 0
		gui.Parent = anchor
		local card = Instance.new("Frame")
		card.Size = UDim2.fromScale(1, 1)
		card.BackgroundColor3 = Color3.fromRGB(30, 26, 24)
		card.BackgroundTransparency = 0.2
		card.Parent = gui
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0.25, 0)
		corner.Parent = card
		local title = Instance.new("TextLabel")
		title.Name = "Title"
		title.BackgroundTransparency = 1
		title.Position = UDim2.fromScale(0.05, 0.05)
		title.Size = UDim2.fromScale(0.9, 0.4)
		title.Font = Enum.Font.FredokaOne
		title.TextScaled = true
		title.TextColor3 = Color3.fromRGB(255, 225, 120)
		title.Text = "⚙️ Produktion läuft"
		title.Parent = card
		local rate = Instance.new("TextLabel")
		rate.Name = "Rate"
		rate.BackgroundTransparency = 1
		rate.Position = UDim2.fromScale(0.05, 0.45)
		rate.Size = UDim2.fromScale(0.9, 0.25)
		rate.Font = Enum.Font.GothamBold
		rate.TextScaled = true
		rate.TextColor3 = Color3.fromRGB(130, 240, 120)
		rate.Parent = card
		local bar = Instance.new("Frame")
		bar.Name = "Bar"
		bar.Position = UDim2.fromScale(0.08, 0.76)
		bar.Size = UDim2.fromScale(0.84, 0.14)
		bar.BackgroundColor3 = Color3.fromRGB(60, 54, 50)
		bar.Parent = card
		local fill = Instance.new("Frame")
		fill.Name = "Fill"
		fill.Size = UDim2.fromScale(0, 1)
		fill.BackgroundColor3 = Color3.fromRGB(120, 230, 110)
		fill.BorderSizePixel = 0
		fill.Parent = bar
		production.anchor = anchor
		production.gui = gui
		production.fill = fill
		production.rate = rate
		production.group = model.Name
	else
		production.anchor.CFrame = CFrame.new(top)
	end
	if production.rate then
		production.rate.Text = "+" .. Config.formatMoney(production.perSec) .. "/s"
	end
end

remotes:WaitForChild("State").OnClientEvent:Connect(function(state)
	if type(state) == "table" and state.ready and state.stats then
		production.perSec = tonumber(state.stats.passivePerSec) or 0
		ensureProductionGui()
	end
end)

task.spawn(function()
	local elapsed = 0
	while true do
		task.wait(0.25)
		elapsed += 0.25
		if production.fill and production.anchor and production.perSec > 0 then
			local f = (elapsed % PRODUCTION_CYCLE) / PRODUCTION_CYCLE
			production.fill.Size = UDim2.fromScale(f, 1)
			if elapsed % PRODUCTION_CYCLE < 0.25 then
				-- Zyklus fertig: Ware ausgeliefert (entspricht dem passiven Einkommen)
				local position = production.anchor.Position
				FX.floatText(position + Vector3.new(0, 2, 0), "+" .. Config.formatMoney(production.perSec * PRODUCTION_CYCLE), Color3.fromRGB(140, 255, 130), 6)
				FX.burst(position, Color3.fromRGB(255, 220, 90), 10, 8)
			end
		end
		if elapsed % 5 < 0.25 then
			ensureProductionGui() -- Gebaeude koennen sich geaendert haben
		end
	end
end)

-------------------------------------------------------------------------------
-- Verkehr: Autos fahren auf der Hauptstrasse und durch den Kreisverkehr
-------------------------------------------------------------------------------
-- Diese Werte entsprechen KebabLayout (Kreisverkehr r=74..120, Tunnel bei x=+-960)
local LANE = 6 -- innere Spur (Durchgangsverkehr)
local RING_LANE = 100
local TUNNEL_X = 960 + 66
local ROAD_Y = 0.4

local function ringArc(fromAngle: number, toAngle: number, steps: number): { Vector3 }
	local points = {}
	for i = 0, steps do
		local a = fromAngle + (toAngle - fromAngle) * i / steps
		table.insert(points, Vector3.new(math.cos(a) * RING_LANE, ROAD_Y, math.sin(a) * RING_LANE))
	end
	return points
end

-- Rechtsverkehr: Richtung Westen auf z = +12, Richtung Osten auf z = -12,
-- im Kreisverkehr gegen den Uhrzeigersinn (von oben gesehen)
local entryAngle = math.asin(LANE / RING_LANE)
local ROUTES = {
	-- Ost -> West ueber die Nordseite des Rings
	(function()
		local points = { Vector3.new(TUNNEL_X, ROAD_Y, LANE), Vector3.new(140, ROAD_Y, LANE) }
		for _, p in ringArc(entryAngle, math.pi - entryAngle, 16) do
			table.insert(points, p)
		end
		table.insert(points, Vector3.new(-140, ROAD_Y, LANE))
		table.insert(points, Vector3.new(-TUNNEL_X, ROAD_Y, LANE))
		return points
	end)(),
	-- West -> Ost ueber die Suedseite des Rings
	(function()
		local points = { Vector3.new(-TUNNEL_X, ROAD_Y, -LANE), Vector3.new(-140, ROAD_Y, -LANE) }
		for _, p in ringArc(math.pi + entryAngle, 2 * math.pi - entryAngle, 16) do
			table.insert(points, p)
		end
		table.insert(points, Vector3.new(140, ROAD_Y, -LANE))
		table.insert(points, Vector3.new(TUNNEL_X, ROAD_Y, -LANE))
		return points
	end)(),
}

local function routeLength(points: { Vector3 }): number
	local total = 0
	for i = 1, #points - 1 do
		total += (points[i + 1] - points[i]).Magnitude
	end
	return total
end

local function pointAt(points: { Vector3 }, distance: number): (Vector3, Vector3)
	for i = 1, #points - 1 do
		local a, b = points[i], points[i + 1]
		local length = (b - a).Magnitude
		if distance <= length then
			local direction = (b - a).Unit
			return a + direction * distance, direction
		end
		distance -= length
	end
	local last = points[#points]
	return last, (last - points[#points - 1]).Unit
end

local CAR_COLORS = {
	Color3.fromRGB(200, 40, 40),
	Color3.fromRGB(40, 90, 200),
	Color3.fromRGB(240, 240, 240),
	Color3.fromRGB(240, 190, 40),
	Color3.fromRGB(60, 160, 90),
	Color3.fromRGB(40, 40, 46),
}

local VehicleModels = require(ReplicatedStorage:WaitForChild("KebabVehicleModels"))

local function buildCar(kind: string, color: Color3): Model
	local model = VehicleModels.build(kind, color, { collide = false })
	model.Name = "TrafficCar"
	for _, p in model:GetDescendants() do
		if p:IsA("BasePart") then
			p.CastShadow = false -- spart Leistung bei bewegten Autos
		end
	end
	model.Parent = fxFolder
	return model
end

local cars = {}
for routeIndex, route in ROUTES do
	local length = routeLength(route)
	for i = 1, 3 do
		table.insert(cars, {
			model = buildCar(VehicleModels.Kinds[(routeIndex * 2 + i) % #VehicleModels.Kinds + 1], CAR_COLORS[(routeIndex * 3 + i) % #CAR_COLORS + 1]),
			route = route,
			length = length,
			distance = length * (i - 1) / 3,
			speed = 30 + i * 4,
		})
	end
end

RunService.Heartbeat:Connect(function(dt)
	for _, car in cars do
		car.distance = (car.distance + car.speed * dt) % car.length
		local position, direction = pointAt(car.route, car.distance)
		car.model:PivotTo(CFrame.lookAt(position, position + direction))
	end
end)
