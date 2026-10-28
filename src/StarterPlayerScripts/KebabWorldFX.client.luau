--[[
	KebabWorldFX  (LocalScript)
	Ort: StarterPlayer > StarterPlayerScripts > KebabWorldFX
	(Alternative, falls StarterPlayerScripts in Studio Lite fehlt: StarterGui)

	Rein optische Effekte, nur auf diesem Geraet (kein Netzwerkverkehr):
	  * drehende Doenerspiesse, Foerderbaender, Hubschrauber-Rotor
	  * Tag-/Nacht-Wechsel, Laternen gehen nachts an
	  * Autos fahren durch die Stadt und um den Kreisverkehr
	  * "+$" Anzeige bei Verkaeufen, Feuerwerk, Stufen-Konfetti
	  * Kauf-Knoepfe: eigene Pads/Schalter sichtbar, fremde ausgeblendet
	  * Status der Pads im Kaufzentrum (gekauft / gesperrt / zu teuer)

	Funktioniert auch mit StreamingEnabled (Objekte werden per Tag erfasst).
]]

local CollectionService = game:GetService("CollectionService")
local Debris = game:GetService("Debris")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local player = Players.LocalPlayer
local Config = require(ReplicatedStorage:WaitForChild("KebabConfig"))
local PetConfig = require(ReplicatedStorage:WaitForChild("KebabPetConfig"))
local remotes = ReplicatedStorage:WaitForChild("KebabRemotes")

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
-- Status der Pads im Kaufzentrum (pro Spieler)
-------------------------------------------------------------------------------
local function updateCenterPads()
	local world = Workspace:FindFirstChild("KebabWorld")
	local shopPads = world and world:FindFirstChild("ShopPads")
	if not shopPads then
		return
	end
	local money = (player:GetAttribute("Money") :: number?) or 0
	for _, model in shopPads:GetDescendants() do
		if model:IsA("Model") and model:GetAttribute("ItemId") then
			local item = Config.ItemsById[model:GetAttribute("ItemId")]
			local base = model:FindFirstChild("Base")
			local info = base and base:FindFirstChild("PadInfo")
			local status = info and info:FindFirstChild("Status", true)
			local button = model:FindFirstChild("Button")
			if item and status then
				local itemStatus, missing = Config.itemStatus(item, ownedSet)
				local text, color, buttonColor
				if itemStatus == "owned" then
					text, color, buttonColor = "✓ Gekauft", Color3.fromRGB(120, 230, 110), Color3.fromRGB(110, 106, 104)
				elseif itemStatus == "locked" then
					text, color, buttonColor = "🔒 " .. Config.requirementText(missing), Color3.fromRGB(240, 140, 120), Color3.fromRGB(150, 60, 50)
				elseif money >= item.price then
					text, color, buttonColor = "Jetzt kaufbar!", Color3.fromRGB(255, 220, 90), Color3.fromRGB(46, 160, 80)
				else
					text, color, buttonColor = "Dir fehlen " .. Config.formatMoney(item.price - money), Color3.fromRGB(240, 170, 80), Color3.fromRGB(200, 120, 40)
				end
				(status :: TextLabel).Text = text;
				(status :: TextLabel).TextColor3 = color
				if button and button:IsA("BasePart") then
					button.Color = buttonColor
				end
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
player:GetAttributeChangedSignal("Money"):Connect(function()
	if os.clock() - lastPadUpdate > 1 then
		lastPadUpdate = os.clock()
		updateCenterPads()
		if lastState then
			updatePetStalls(lastState)
		end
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
	if type(payload) ~= "table" or type(payload.plotIndex) ~= "number" then
		return
	end
	local center = plotCenter(payload.plotIndex)
	if not center then
		return
	end
	local rng = Random.new()
	if payload.kind == "fireworks" then
		for i = 1, 14 do
			task.delay(i * 0.4, function()
				local position = center + Vector3.new(rng:NextNumber(-150, 150), rng:NextNumber(70, 120), rng:NextNumber(-120, 120))
				burst(position, FIREWORK_COLORS[rng:NextInteger(1, #FIREWORK_COLORS)], 120, 45)
			end)
		end
	elseif payload.kind == "stage" then
		for i = 1, 5 do
			task.delay(i * 0.25, function()
				local position = center + Vector3.new(rng:NextNumber(-60, 60), rng:NextNumber(30, 50), rng:NextNumber(-150, -60))
				burst(position, FIREWORK_COLORS[rng:NextInteger(1, #FIREWORK_COLORS)], 80, 30)
			end)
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
