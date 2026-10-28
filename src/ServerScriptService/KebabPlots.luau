--[[
	KebabPlots  (ModuleScript)
	Ort: ServerScriptService > KebabPlots

	Grundstuecksverwaltung:
	  * Vergibt jedem Spieler genau EIN freies Grundstueck (max. 4)
	  * Gibt Grundstuecke beim Verlassen wieder frei und raeumt sie auf
	  * Kauf-Pads auf dem Grundstueck (nur der Besitzer kann sie benutzen)
	  * Stellt alle gekauften Gebaeude aus dem Spielstand wieder her
	  * Besitzer-Schilder am Tor
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")

local Config = require(ReplicatedStorage:WaitForChild("KebabConfig"))
local Layout = require(script.Parent:WaitForChild("KebabLayout"))
local Parts = require(script.Parent:WaitForChild("KebabParts"))
local Structures = require(script.Parent:WaitForChild("KebabStructures"))

local Plots = {}

local owners = {} -- [plotIndex] = Player
local playerPlot = {} -- [Player] = plotIndex
local deps -- { World, Economy, Data, Tutorial }

-- Items je sichtbarer Gruppe (aus der Config abgeleitet)
local itemsByGroup = {}
for _, item in Config.Items do
	itemsByGroup[item.group] = itemsByGroup[item.group] or {}
	table.insert(itemsByGroup[item.group], item.id)
end
itemsByGroup.staff = itemsByGroup.staff or {}

function Plots.init(dependencies)
	deps = dependencies
end

-------------------------------------------------------------------------------
-- Zuweisung
-------------------------------------------------------------------------------
-- Synchron (ohne yield) -> zwei Spieler koennen nie dasselbe Grundstueck bekommen
function Plots.assign(player: Player): number?
	if playerPlot[player] then
		return playerPlot[player]
	end
	for index = 1, #Layout.PLOTS do
		if owners[index] == nil then
			owners[index] = player
			playerPlot[player] = index
			player:SetAttribute("PlotIndex", index)
			local folder = Plots.getFolder(index)
			if folder then
				folder:SetAttribute("OwnerUserId", player.UserId)
				folder:SetAttribute("OwnerName", player.DisplayName)
			end
			Plots.setOwnerSign(index, player.DisplayName)
			return index
		end
	end
	return nil
end

function Plots.release(player: Player)
	local index = playerPlot[player]
	if not index then
		return
	end
	Plots.clear(index)
	owners[index] = nil
	playerPlot[player] = nil
	local folder = Plots.getFolder(index)
	if folder then
		folder:SetAttribute("OwnerUserId", nil)
		folder:SetAttribute("OwnerName", nil)
	end
	Plots.setOwnerSign(index, nil)
end

function Plots.getIndex(player: Player): number?
	return playerPlot[player]
end

function Plots.getOwner(index: number): Player?
	return owners[index]
end

function Plots.getFolder(index: number): Folder?
	return deps.World.PlotFolders[index]
end

function Plots.getFrame(index: number): CFrame
	return Layout.plotFrame(index)
end

function Plots.freeCount(): number
	local free = 0
	for index = 1, #Layout.PLOTS do
		if owners[index] == nil then
			free += 1
		end
	end
	return free
end

-------------------------------------------------------------------------------
-- Schilder
-------------------------------------------------------------------------------
function Plots.setOwnerSign(index: number, ownerName: string?)
	local folder = Plots.getFolder(index)
	local base = folder and folder:FindFirstChild("Base")
	local gate = base and base:FindFirstChild("Gate")
	if not gate then
		return
	end
	local text = ownerName and ("Dönerimperium von " .. ownerName) or ("Grundstück " .. index .. " – frei")
	for _, name in { "OwnerSign", "OwnerPlate" } do
		local sign = gate:FindFirstChild(name)
		local label = sign and sign:FindFirstChild("SignGui") and sign.SignGui:FindFirstChild("Text")
		if label then
			(label :: TextLabel).Text = text
		end
	end
end

-------------------------------------------------------------------------------
-- Aufraeumen
-------------------------------------------------------------------------------
function Plots.clear(index: number)
	local folder = Plots.getFolder(index)
	if not folder then
		return
	end
	for _, name in { "Buildings", "Pads", "NPCs", "Service" } do
		local child = folder:FindFirstChild(name)
		if child then
			child:ClearAllChildren()
		end
	end
end

-------------------------------------------------------------------------------
-- Gebaeude wiederherstellen / neu aufbauen
-------------------------------------------------------------------------------
local function buildContext(player: Player)
	local data = deps.Data.get(player)
	local state = deps.Economy.getState(player)
	return {
		owned = data and data.Owned or {},
		stats = (state and state.stats) or Config.computeStats({}, {}, {}),
		passes = (state and state.passes) or {},
		ownerName = player.DisplayName,
		plotIndex = playerPlot[player],
	}
end

function Plots.rebuildGroup(player: Player, group: string)
	local index = playerPlot[player]
	local folder = index and Plots.getFolder(index)
	if not folder then
		return
	end
	local container = Parts.folder(folder, "Buildings")
	local model = Structures.rebuildGroup(container, Plots.getFrame(index), group, buildContext(player), itemsByGroup[group] or {})
	if model and group == "dock" and deps.Customers then
		deps.Customers.onDockRebuilt(player, model)
	end
end

-- Baut ALLE Gruppen aus dem Spielstand (nach dem Laden oder Gamepass-Kauf)
function Plots.restore(player: Player)
	for group in Structures.Builders do
		Plots.rebuildGroup(player, group)
	end
	Plots.refreshPads(player)
end

function Plots.onItemPurchased(player: Player, item)
	Plots.rebuildGroup(player, item.group)
	if item.group ~= "staff" then
		Plots.rebuildGroup(player, "staff")
	end
	Plots.refreshPads(player)
end

-------------------------------------------------------------------------------
-- Kauf-Pads auf dem Grundstueck
-------------------------------------------------------------------------------
local PAD_COOLDOWN = 1.2

local function surfaceAt(x: number, z: number): number
	for _, zoneName in { "orderPlaza", "endPlaza" } do
		local zone = Layout.Zones[zoneName]
		if x >= zone.x1 and x <= zone.x2 and z >= zone.z1 and z <= zone.z2 then
			return Layout.PAVE_TOP
		end
	end
	return Layout.LAWN_TOP
end

-- Billboard ueber einem Pad (Name, Preis, Symbol)
function Plots.makePadBillboard(parent: BasePart, item, subtitle: string?)
	local gui = Instance.new("BillboardGui")
	gui.Name = "PadInfo"
	gui.Size = UDim2.fromScale(12, 4.6)
	gui.StudsOffset = Vector3.new(0, 5.2, 0)
	gui.MaxDistance = 140
	gui.LightInfluence = 0
	gui.Parent = parent

	local frame = Instance.new("Frame")
	frame.Size = UDim2.fromScale(1, 1)
	frame.BackgroundColor3 = Color3.fromRGB(30, 26, 24)
	frame.BackgroundTransparency = 0.15
	frame.Parent = gui
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.18, 0)
	corner.Parent = frame
	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.fromRGB(255, 205, 60)
	stroke.Thickness = 2
	stroke.Parent = frame

	local title = Instance.new("TextLabel")
	title.Name = "Title"
	title.BackgroundTransparency = 1
	title.Position = UDim2.fromScale(0.05, 0.04)
	title.Size = UDim2.fromScale(0.9, 0.42)
	title.Font = Enum.Font.FredokaOne
	title.TextScaled = true
	title.TextColor3 = Color3.new(1, 1, 1)
	title.Text = item.name
	title.Parent = frame

	local price = Instance.new("TextLabel")
	price.Name = "Price"
	price.BackgroundTransparency = 1
	price.Position = UDim2.fromScale(0.05, 0.48)
	price.Size = UDim2.fromScale(0.9, 0.3)
	price.Font = Enum.Font.GothamBold
	price.TextScaled = true
	price.TextColor3 = Color3.fromRGB(120, 230, 110)
	price.Text = Config.formatMoney(item.price)
	price.Parent = frame

	local status = Instance.new("TextLabel")
	status.Name = "Status"
	status.BackgroundTransparency = 1
	status.Position = UDim2.fromScale(0.05, 0.78)
	status.Size = UDim2.fromScale(0.9, 0.2)
	status.Font = Enum.Font.Gotham
	status.TextScaled = true
	status.TextColor3 = Color3.fromRGB(230, 230, 230)
	status.Text = subtitle or item.category
	status.Parent = frame
	return gui
end

-- Erzeugt ein Pad-Model (Sockel, Knopf, Ring, Schild, ProximityPrompt)
function Plots.makePad(parent: Instance, position: Vector3, item, ownerUserId: number?, actionText: string)
	local model = Instance.new("Model")
	model.Name = "Pad_" .. item.id
	model:SetAttribute("ItemId", item.id)
	if ownerUserId then
		model:SetAttribute("OwnerUserId", ownerUserId)
	end
	local base = Parts.cylinderV(model, "Base", CFrame.new(position + Vector3.new(0, 0.3, 0)), 0.6, 9, Color3.fromRGB(70, 66, 62), Enum.Material.Concrete)
	Parts.cylinderV(model, "Ring", CFrame.new(position + Vector3.new(0, 0.7, 0)), 0.2, 8, Color3.fromRGB(230, 180, 50), Enum.Material.Metal)
	local button = Parts.cylinderV(model, "Button", CFrame.new(position + Vector3.new(0, 0.85, 0)), 0.3, 6.6, Color3.fromRGB(46, 150, 80), Enum.Material.SmoothPlastic)
	button:AddTag("KebabPadButton")
	local icon = Parts.block(model, "Icon", CFrame.new(position + Vector3.new(0, 1.05, 0)), Vector3.new(4, 0.1, 4), Color3.new(1, 1, 1), nil, { Transparency = 1, CanCollide = false })
	local decal = Instance.new("SurfaceGui")
	decal.Face = Enum.NormalId.Top
	decal.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	decal.PixelsPerStud = 30
	decal.LightInfluence = 0
	decal.Parent = icon
	local glyph = Instance.new("TextLabel")
	glyph.Size = UDim2.fromScale(1, 1)
	glyph.BackgroundTransparency = 1
	glyph.TextScaled = true
	glyph.Text = "🛒"
	glyph.Parent = decal

	Plots.makePadBillboard(base, item, nil)

	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "BuyPrompt"
	prompt.ActionText = actionText
	prompt.ObjectText = item.name .. " – " .. Config.formatMoney(item.price)
	prompt.KeyboardKeyCode = Enum.KeyCode.E
	prompt.HoldDuration = 0.25
	prompt.MaxActivationDistance = 11
	prompt.RequiresLineOfSight = false
	prompt:SetAttribute("ItemId", item.id)
	if ownerUserId then
		prompt:SetAttribute("OwnerUserId", ownerUserId)
	end
	prompt.Parent = base
	model.PrimaryPart = base
	model.Parent = parent
	return model, prompt, button
end

-- Zeigt fuer den Besitzer genau die Pads, die jetzt kaufbar sind
function Plots.refreshPads(player: Player)
	local index = playerPlot[player]
	local folder = index and Plots.getFolder(index)
	local data = deps.Data.get(player)
	if not folder or not data then
		return
	end
	local padsFolder = Parts.folder(folder, "Pads")
	local frame = Plots.getFrame(index)

	for _, item in Config.Items do
		local existing = padsFolder:FindFirstChild("Pad_" .. item.id)
		local status = Config.itemStatus(item, data.Owned)
		local wanted = item.location == "plot" and status == "available" and Layout.PadPositions[item.id] ~= nil
		if not wanted then
			if existing then
				existing:Destroy()
			end
		elseif not existing then
			local p = Layout.PadPositions[item.id]
			local position = frame:PointToWorldSpace(Vector3.new(p.X, surfaceAt(p.X, p.Y), p.Y))
			local action = item.id == "stand" and "Bauen" or "Kaufen"
			local _, prompt, button = Plots.makePad(padsFolder, position, item, player.UserId, action)
			local itemId = item.id
			local lastUse = 0
			local function tryBuy(who: Player)
				if who ~= player or os.clock() - lastUse < PAD_COOLDOWN then
					return
				end
				lastUse = os.clock()
				deps.Economy.purchaseItem(player, itemId, "pad")
			end
			prompt.Triggered:Connect(tryBuy)
			-- Klassischer Tycoon: Draufsteigen kauft ebenfalls
			button.Touched:Connect(function(hit)
				local character = hit.Parent
				local who = character and Players:GetPlayerFromCharacter(character)
				if who then
					tryBuy(who)
				end
			end)
		end
	end
end

-- Weltposition des Tutorial-Pads (fuer den Pfeil)
function Plots.tutorialTarget(index: number): Vector3
	local p = Layout.TUTORIAL_PAD
	return Plots.getFrame(index):PointToWorldSpace(Vector3.new(p.X, Layout.LAWN_TOP + 1, p.Y))
end

function Plots.spawnCFrame(index: number): CFrame
	local p = Layout.PLOT_SPAWN
	local frame = Plots.getFrame(index)
	local position = frame:PointToWorldSpace(p)
	local lookAt = frame:PointToWorldSpace(Vector3.new(p.X, p.Y, p.Z + 50))
	return CFrame.lookAt(position, lookAt)
end

return Plots
