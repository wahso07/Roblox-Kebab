--[[
	KebabEggStand  (ModuleScript)
	Ort: StarterPlayer > StarterPlayerScripts > KebabEggStand
	(liegt neben KebabClient, der es startet)

	Ei-Staende am Brunnen (Idee wie in Pet-Simulatoren):
	  * Ueber jedem Ei schwebt eine Karte mit den 5 Pets, Seltenheit und Chance.
	    Pets, die man noch nie gezogen hat, sind eine schwarze Silhouette mit
	    "???" – erst nach dem ersten Ziehen sieht man sie richtig. Auch die
	    Vorschau-Figuren am Stand sind bis dahin schwarz (nur fuer diesen Spieler).
	  * Steht man am Stand, erscheint unten eine Leiste:
	      E = 1 Ei oeffnen, R = 3 Eier, T = Auto (oeffnet weiter, bis man
	      weggeht, das Geld nicht reicht oder T erneut drueckt),
	      Auto-Delete = bekannte Pets bestimmter Seltenheiten nicht behalten.
	    Am Handy/Tablet tippt man auf die runden Knoepfe.
	Gezogen wird nur auf dem Server (KebabPets prueft auch, ob man am Stand ist).
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Kit = require(script.Parent:WaitForChild("KebabUIKit"))
local Hatch = require(script.Parent:WaitForChild("KebabHatch"))
local Config = require(ReplicatedStorage:WaitForChild("KebabConfig"))
local PetConfig = require(ReplicatedStorage:WaitForChild("KebabPetConfig"))
local PetModels = require(ReplicatedStorage:WaitForChild("KebabPetModels"))

local EggStand = {}

local T = Kit.Theme
local new, label = Kit.new, Kit.label
local player = Players.LocalPlayer

local ctx
local bar, priceLabel, autoButton, deletePopup
local cards = {} -- [eggId] = { gui, tiles = { [petId] = { view, name } } }
local previews = {} -- [Model] = { petId, colors = { [BasePart] = { Color, Material } }, dark }
local activeEgg = nil -- Ei-Konfiguration des Stands, an dem man gerade steht
local auto = false
local busy = false
local requestCounter = 0

local NEAR = PetConfig.StandRange - 2 -- etwas enger als die Server-Pruefung

local function discoveredSet(): { [string]: boolean }
	local set = {}
	local state = ctx.getState()
	for _, id in (state and state.pets and state.pets.discovered) or {} do
		set[id] = true
	end
	return set
end

local function autoDeleteSet(): { [string]: boolean }
	local set = {}
	local state = ctx.getState()
	for _, rarity in (state and state.pets and state.pets.autoDelete) or {} do
		set[rarity] = true
	end
	return set
end

local function stations(): { Model }
	local list = {}
	local world = Workspace:FindFirstChild("KebabWorld")
	local plaza = world and world:FindFirstChild("PetPlaza")
	if plaza then
		for _, child in plaza:GetChildren() do
			if child:IsA("Model") and child:GetAttribute("EggId") then
				table.insert(list, child)
			end
		end
	end
	return list
end

-------------------------------------------------------------------------------
-- Karte ueber dem Ei (pro Spieler, unbekannte Pets schwarz)
-------------------------------------------------------------------------------
local function petView(parent: Instance, petId: string, size: number)
	local view = new("ViewportFrame", {
		Name = "View",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 18),
		Size = UDim2.fromOffset(size, size),
		BackgroundTransparency = 1,
		Ambient = Color3.fromRGB(200, 200, 200),
		LightColor = Color3.fromRGB(255, 255, 255),
		Parent = parent,
	})
	local model = PetModels.build(petId, { effects = false })
	if model then
		model:PivotTo(CFrame.new())
		model.Parent = view
		local camera = new("Camera", { FieldOfView = 40, Parent = view })
		local cf, extent = model:GetBoundingBox()
		local radius = math.max(extent.X, extent.Y, extent.Z) * 0.5
		local distance = radius / math.tan(math.rad(20)) / 0.8 + radius
		camera.CFrame = CFrame.lookAt(cf.Position + Vector3.new(distance * 0.35, radius * 0.3, -distance), cf.Position)
		view.CurrentCamera = camera
	end
	return view
end

local function buildCard(station: Model)
	local egg = PetConfig.EggsById[station:GetAttribute("EggId")]
	local anchor = station:FindFirstChild("Pedestal")
	if not egg or not anchor or cards[egg.id] then
		return
	end
	local gui = new("BillboardGui", {
		Name = "EggCard_" .. egg.id,
		Adornee = anchor,
		Size = UDim2.fromOffset(330, 270),
		StudsOffset = Vector3.new(0, 11.5, 0),
		MaxDistance = 75,
		LightInfluence = 0,
		ResetOnSpawn = false,
		Parent = player:WaitForChild("PlayerGui"),
	})
	local card = new("Frame", { Name = "Card", Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromRGB(250, 250, 255), Parent = gui }, {
		Kit.corner(18), Kit.stroke(Color3.fromRGB(40, 90, 200), 4),
	})
	label({ Name = "Title", Text = "🥚 " .. egg.name, Font = Kit.TitleFont, TextSize = 22, TextColor3 = Kit.lighten(egg.accent, 0.1), Outline = 2.5, TextXAlignment = Enum.TextXAlignment.Center, Size = UDim2.new(1, 0, 0, 28), Position = UDim2.fromOffset(0, 4), Parent = card })
	local grid = new("Frame", { Name = "Pets", Position = UDim2.fromOffset(8, 34), Size = UDim2.new(1, -16, 1, -40), BackgroundTransparency = 1, Parent = card }, {
		new("UIGridLayout", { CellSize = UDim2.fromOffset(100, 112), CellPadding = UDim2.fromOffset(6, 4), SortOrder = Enum.SortOrder.LayoutOrder, HorizontalAlignment = Enum.HorizontalAlignment.Center }),
	})
	local tiles = {}
	for i, petId in egg.pets do
		local pet = PetConfig.PetsById[petId]
		local rarity = PetConfig.Rarities[pet.rarity]
		local tile = new("Frame", { Name = "Pet_" .. petId, BackgroundTransparency = 1, LayoutOrder = i, Parent = grid })
		label({ Name = "Chance", Text = PetConfig.chanceText(petId), Font = Kit.TitleFont, TextSize = 16, TextColor3 = Color3.fromRGB(40, 40, 50), Outline = false, TextXAlignment = Enum.TextXAlignment.Center, Size = UDim2.new(1, 0, 0, 18), Parent = tile })
		local view = petView(tile, petId, 70)
		local name = label({ Name = "PetName", Text = "???", Font = Kit.TitleFont, TextScaled = true, TextColor3 = rarity.color, Outline = 2, TextXAlignment = Enum.TextXAlignment.Center, Size = UDim2.new(1, 0, 0, 20), Position = UDim2.fromOffset(0, 90), Parent = tile })
		tiles[petId] = { view = view, name = name, pet = pet, rarity = rarity }
	end
	cards[egg.id] = { gui = gui, tiles = tiles }
end

-- Vorschau-Figuren am Stand: unbekannte Pets schwarz (nur lokal)
local function trackPreview(model: Instance)
	local petId = model:GetAttribute("PetId")
	if not model:IsA("Model") or type(petId) ~= "string" or previews[model] then
		return
	end
	local colors = {}
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			-- 3D-Modelle aus der Bibliothek haben Texturen: fuer die Silhouette
			-- wird die Textur ausgeblendet (und spaeter wiederhergestellt)
			colors[part] = { part.Color, part.Material, if part:IsA("MeshPart") then part.TextureID else nil }
		elseif part:IsA("Decal") or part:IsA("Texture") or part:IsA("SurfaceAppearance") then
			colors[part] = { part.Parent }
		end
	end
	previews[model] = { petId = petId, colors = colors, dark = false }
end

function EggStand.refresh()
	local discovered = discoveredSet()
	for _, card in cards do
		for petId, tile in card.tiles do
			local known = discovered[petId] == true
			tile.view.ImageColor3 = if known then Color3.new(1, 1, 1) else Color3.new(0, 0, 0)
			tile.name.Text = if known then tile.pet.name else "???"
		end
	end
	for model, info in previews do
		local dark = not discovered[info.petId]
		if dark ~= info.dark then
			info.dark = dark
			for part, original in info.colors do
				if part:IsA("BasePart") then
					if part.Parent then
						part.Color = if dark then Color3.fromRGB(12, 12, 16) else original[1]
						part.Material = if dark then Enum.Material.SmoothPlastic else original[2]
						if original[3] ~= nil then
							(part :: MeshPart).TextureID = if dark then "" else original[3]
						end
					end
				else
					-- Decals/Texturen/SurfaceAppearance: ab- und wieder anhaengen
					part.Parent = if dark then nil else original[1]
				end
			end
		end
	end
	-- Leiste: Preis und Auto-Delete-Stand
	if bar and activeEgg then
		local price = activeEgg.price
		priceLabel.Text = Config.formatMoney(price)
		priceLabel.TextColor3 = if ctx.money() >= price then T.Money else Color3.fromRGB(255, 120, 110)
	end
	if deletePopup and deletePopup.Visible then
		local set = autoDeleteSet()
		for _, rarity in PetConfig.AutoDeletable do
			local row = deletePopup:FindFirstChild("Row_" .. rarity)
			local box = row and row:FindFirstChild("Check", true)
			if box and box:IsA("TextLabel") then
				box.Text = if set[rarity] then "✔" else ""
			end
		end
	end
end

-------------------------------------------------------------------------------
-- Leiste mit E / R / T und Auto-Delete
-------------------------------------------------------------------------------
-- Runder weisser Knopf mit Buchstabe/Symbol und Beschriftung darunter
local function roundButton(name: string, order: number, symbol: string, caption: string, onClick: () -> ())
	local holder = new("Frame", { Name = name, Size = UDim2.fromOffset(92, 112), BackgroundTransparency = 1, LayoutOrder = order, Parent = bar })
	local face = new("TextButton", {
		Name = "Face",
		Text = "",
		AutoButtonColor = false,
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 0),
		Size = UDim2.fromOffset(78, 78),
		BackgroundColor3 = Color3.fromRGB(255, 255, 255),
		Parent = holder,
	}, { new("UICorner", { CornerRadius = UDim.new(0.5, 0) }), Kit.stroke(Color3.fromRGB(30, 110, 230), 5) })
	label({ Name = "Symbol", Text = symbol, Font = Kit.TitleFont, TextSize = 40, TextColor3 = Color3.fromRGB(30, 110, 230), Outline = false, TextXAlignment = Enum.TextXAlignment.Center, Size = UDim2.fromScale(1, 1), Parent = face })
	label({ Name = "Caption", Text = caption, Font = Kit.TitleFont, TextSize = 17, Outline = 2.5, TextXAlignment = Enum.TextXAlignment.Center, Size = UDim2.new(1, 10, 0, 22), Position = UDim2.new(0, -5, 0, 84), Parent = holder })
	local scale = new("UIScale", { Scale = 1, Parent = face })
	face.Activated:Connect(function()
		scale.Scale = 0.88
		Kit.tween(scale, 0.18, { Scale = 1 }, Enum.EasingStyle.Back)
		onClick()
	end)
	return holder
end

local function setAuto(on: boolean)
	auto = on
	if autoButton then
		local face = autoButton:FindFirstChild("Face")
		if face then
			face.BackgroundColor3 = if on then Color3.fromRGB(120, 230, 110) else Color3.fromRGB(255, 255, 255)
		end
		local caption = autoButton:FindFirstChild("Caption")
		if caption then
			caption.Text = if on then "Auto: AN" else "Auto"
		end
	end
end

local open -- vorwaerts deklariert

local function buildBar()
	bar = new("Frame", {
		Name = "EggBar",
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -100),
		Size = UDim2.fromOffset(560, 112),
		BackgroundTransparency = 1,
		Visible = false,
		Parent = ctx.gui,
	}, { new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Center, Padding = UDim.new(0, 10), SortOrder = Enum.SortOrder.LayoutOrder }) })
	Kit.addScale(bar)
	roundButton("AutoDelete", 1, "⚙", "Auto-Delete", function()
		deletePopup.Visible = not deletePopup.Visible
		EggStand.refresh()
	end)
	autoButton = roundButton("Auto", 2, "T", "Auto", function()
		EggStand.toggleAuto()
	end)
	roundButton("Open3", 3, "R", "3 öffnen", function()
		open(3)
	end)
	roundButton("Open1", 4, "E", "1 öffnen", function()
		open(1)
	end)
	-- Preis (wie im Beispiel rechts neben den Knoepfen)
	local pricePill = new("Frame", { Name = "Price", Size = UDim2.fromOffset(150, 46), BackgroundColor3 = Color3.fromRGB(255, 255, 255), LayoutOrder = 5, Parent = bar }, {
		Kit.corner(14), Kit.stroke(Color3.fromRGB(30, 110, 230), 4),
	})
	Kit.iconCircle(pricePill, "💰", Color3.fromRGB(255, 200, 40), 34, UDim2.fromOffset(6, 6))
	priceLabel = label({ Name = "Amount", Text = "", Font = Kit.TitleFont, TextSize = 22, TextColor3 = T.Money, Outline = 2.5, Size = UDim2.new(1, -48, 1, 0), Position = UDim2.fromOffset(44, 0), Parent = pricePill })

	-- Auto-Delete-Auswahl (ueber der Leiste)
	deletePopup = new("Frame", {
		Name = "AutoDeletePopup",
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -222),
		Size = UDim2.fromOffset(330, 196),
		BackgroundColor3 = T.Panel,
		Visible = false,
		Parent = ctx.gui,
	}, { Kit.corner(18), Kit.outline(4), Kit.gradient(T.PanelTop, T.Panel) })
	Kit.addScale(deletePopup)
	label({ Text = "🗑️ Auto-Delete", Font = Kit.TitleFont, TextSize = 22, TextXAlignment = Enum.TextXAlignment.Center, Size = UDim2.new(1, 0, 0, 30), Position = UDim2.fromOffset(0, 8), Parent = deletePopup })
	for i, rarity in PetConfig.AutoDeletable do
		local info = PetConfig.Rarities[rarity]
		local row = new("TextButton", { Name = "Row_" .. rarity, Text = "", AutoButtonColor = false, Position = UDim2.fromOffset(16, 6 + i * 38), Size = UDim2.new(1, -32, 0, 32), BackgroundColor3 = T.Card, Parent = deletePopup }, {
			Kit.corner(10),
		})
		local check = new("Frame", { Position = UDim2.fromOffset(6, 4), Size = UDim2.fromOffset(24, 24), BackgroundColor3 = Color3.fromRGB(255, 255, 255), Parent = row }, { Kit.corner(6), Kit.stroke(info.color, 3) })
		label({ Name = "Check", Text = "", Font = Kit.TitleFont, TextSize = 18, TextColor3 = Color3.fromRGB(40, 160, 60), Outline = false, TextXAlignment = Enum.TextXAlignment.Center, Size = UDim2.fromScale(1, 1), Parent = check })
		label({ Text = info.name, Font = Kit.TitleFont, TextSize = 18, TextColor3 = info.color, Size = UDim2.new(1, -44, 1, 0), Position = UDim2.fromOffset(40, 0), Parent = row })
		row.Activated:Connect(function()
			local enabled = not autoDeleteSet()[rarity]
			local result = ctx.request("PetAutoDelete", { rarity = rarity, enabled = enabled })
			if not result.ok then
				ctx.toast(result.message or "Nicht möglich.", "warning")
			end
		end)
	end
	label({ Text = "Neue Pets werden immer behalten. Episch und Legendär nie löschen.", TextSize = 13, TextWrapped = true, TextColor3 = T.SubText, TextXAlignment = Enum.TextXAlignment.Center, Size = UDim2.new(1, -24, 0, 34), Position = UDim2.new(0, 12, 1, -40), Parent = deletePopup })
end

-------------------------------------------------------------------------------
-- Oeffnen
-------------------------------------------------------------------------------
open = function(count: number)
	local egg = activeEgg
	if not egg or busy or Hatch.isOpen() or ctx.windowOpen() then
		return
	end
	if ctx.money() < egg.price * count then
		ctx.toast(string.format("Nicht genug Geld: %d× %s kostet %s.", count, egg.name, Config.formatMoney(egg.price * count)), "warning")
		setAuto(false)
		return
	end
	busy = true
	deletePopup.Visible = false
	requestCounter += 1
	local result = ctx.request("EggHatch", { egg = egg.id, count = count, requestId = string.format("%d-%d-%d", player.UserId, os.time(), requestCounter) })
	busy = false
	if not result.ok then
		ctx.toast(result.message or "Das Ei konnte nicht geöffnet werden.", "warning")
		setAuto(false)
		return
	end
	Hatch.play(egg.id, result.pets or {}, function()
		EggStand.refresh()
		if auto and activeEgg == egg then
			task.delay(0.2, function()
				if auto and activeEgg == egg then
					open(if ctx.money() >= egg.price * 3 then 3 else 1)
				end
			end)
		end
	end, auto)
end

function EggStand.open(count: number)
	open(count)
end

function EggStand.toggleAuto()
	if auto then
		setAuto(false)
		return
	end
	if not activeEgg then
		return
	end
	setAuto(true)
	if not Hatch.isOpen() and not busy then
		open(if ctx.money() >= activeEgg.price * 3 then 3 else 1)
	end
end

function EggStand.activeEgg(): string?
	return activeEgg and activeEgg.id or nil
end

-- Naechsten Stand in Reichweite suchen, Leiste zeigen/verstecken
local function updateProximity()
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local found = nil
	if root and root:IsA("BasePart") then
		local best = NEAR
		for _, station in stations() do
			local pedestal = station:FindFirstChild("Pedestal")
			if pedestal and pedestal:IsA("BasePart") then
				local offset = root.Position - pedestal.Position
				local distance = Vector3.new(offset.X, 0, offset.Z).Magnitude
				if distance < best then
					best = distance
					found = PetConfig.EggsById[station:GetAttribute("EggId")]
				end
			end
		end
	end
	if found ~= activeEgg then
		activeEgg = found
		if not found then
			setAuto(false)
			deletePopup.Visible = false
		end
		EggStand.refresh()
	end
	bar.Visible = activeEgg ~= nil and not ctx.windowOpen() and not Hatch.isOpen()
	if not bar.Visible then
		deletePopup.Visible = false
	end
end

function EggStand.init(context)
	ctx = context
	buildBar()
	for _, station in stations() do
		buildCard(station)
	end
	for _, model in CollectionService:GetTagged("KebabPetDisplay") do
		trackPreview(model)
	end
	CollectionService:GetInstanceAddedSignal("KebabPetDisplay"):Connect(function(model)
		trackPreview(model)
		EggStand.refresh()
	end)
	EggStand.refresh()
	-- Tasten E / R / T (nur am Stand, nicht beim Tippen in Textfeldern)
	UserInputService.InputBegan:Connect(function(input, processed)
		if processed or not activeEgg or ctx.windowOpen() then
			return
		end
		if input.KeyCode == Enum.KeyCode.E then
			open(1)
		elseif input.KeyCode == Enum.KeyCode.R then
			open(3)
		elseif input.KeyCode == Enum.KeyCode.T then
			EggStand.toggleAuto()
		end
	end)
	task.spawn(function()
		while true do
			task.wait(0.15)
			if #stations() > 0 and next(cards) == nil then
				for _, station in stations() do
					buildCard(station)
				end
				EggStand.refresh()
			end
			updateProximity()
		end
	end)
end

return EggStand
