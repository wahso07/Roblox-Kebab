--[[
	KebabPlots  (ModuleScript)
	Ort: ServerScriptService > KebabPlots

	Grundstuecksverwaltung:
	  * Vergibt jedem Spieler genau EIN freies Grundstueck (max. 4)
	  * Gibt Grundstuecke beim Verlassen wieder frei und raeumt sie auf
	  * Kauf-Pads auf dem Grundstueck (nur der Besitzer kann sie benutzen),
	    jeweils mit Bauplan (Hologramm des kommenden Gebaeudes)
	  * Stellt alle gekauften Gebaeude aus dem Spielstand wieder her
	  * Besitzer-Schilder am Tor
	  * Bau-Animation: Nach einem Kauf werden NUR die wirklich neuen Teile einer
	    Gruppe mit dem Attribut "Built" (= laufende Nummer) markiert und allen
	    Clients per Effect {kind = "build"} gemeldet. Die Clients spielen damit die
	    Aufbau-Animation ab. Der Server sendet das erst NACH einem erfolgreichen
	    Kauf - ein abgelehnter Kauf loest nie eine Bau-Animation aus.
]]

local Debris = game:GetService("Debris")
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
-- Bodenhoehe an einer lokalen Stelle (gepflasterte Plaetze sind hoeher)
local function surfaceAt(x: number, z: number): number
	for _, zoneName in { "orderPlaza", "endPlaza" } do
		local zone = Layout.Zones[zoneName]
		if x >= zone.x1 and x <= zone.x2 and z >= zone.z1 and z <= zone.z2 then
			return Layout.PAVE_TOP
		end
	end
	return Layout.LAWN_TOP
end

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

-- Schluessel eines Teils: Name + Lage + Groesse (lokal, gerundet)
local function partKey(frame: CFrame, p: BasePart): string
	local lp = frame:PointToObjectSpace(p.Position)
	local size = p.Size
	return string.format("%s|%d|%d|%d|%d|%d|%d", p.Name, math.round(lp.X * 4), math.round(lp.Y * 4), math.round(lp.Z * 4), math.round(size.X * 4), math.round(size.Y * 4), math.round(size.Z * 4))
end

local buildSeq = 0

--[[
	Baut eine Gruppe neu auf. animate = true: neue Teile markieren.
	Rueckgabe: model, seq (oder nil, wenn nichts neu ist), Anzahl neuer Teile
]]
function Plots.rebuildGroup(player: Player, group: string, animate: boolean?): (Model?, number?, number?)
	local index = playerPlot[player]
	local folder = index and Plots.getFolder(index)
	if not folder then
		return nil, nil, nil
	end
	local container = Parts.folder(folder, "Buildings")
	local frame = Plots.getFrame(index)
	local oldKeys = nil
	if animate then
		oldKeys = {}
		local old = container:FindFirstChild(group)
		if old then
			for _, d in old:GetDescendants() do
				if d:IsA("BasePart") then
					local key = partKey(frame, d)
					oldKeys[key] = (oldKeys[key] or 0) + 1
				end
			end
		end
	end
	local model = Structures.rebuildGroup(container, frame, group, buildContext(player), itemsByGroup[group] or {})
	if model and group == "dock" and deps.Customers then
		deps.Customers.onDockRebuilt(player, model)
	end
	if model and oldKeys then
		buildSeq += 1
		local fresh = 0
		for _, d in model:GetDescendants() do
			if d:IsA("BasePart") then
				local key = partKey(frame, d)
				if (oldKeys[key] or 0) > 0 then
					oldKeys[key] -= 1
				else
					d:SetAttribute("Built", buildSeq)
					fresh += 1
				end
			end
		end
		if fresh > 0 then
			model:SetAttribute("BuildSeq", buildSeq)
			-- Zeitstempel: Clients animieren nur frische Bauten (nicht beim Beitritt)
			model:SetAttribute("BuildTime", workspace:GetServerTimeNow())
			return model, buildSeq, fresh
		end
	end
	return model, nil, nil
end

-- Baut ALLE Gruppen aus dem Spielstand (nach dem Laden oder Gamepass-Kauf)
function Plots.restore(player: Player)
	for group in Structures.Builders do
		Plots.rebuildGroup(player, group)
	end
	Plots.refreshPads(player)
end

-- Weltposition des Pads eines Items (nur Items auf dem Grundstueck)
function Plots.padWorldPosition(index: number, itemId: string): Vector3?
	local p = Layout.PadPositions[itemId]
	if not p then
		return nil
	end
	return Plots.getFrame(index):PointToWorldSpace(Vector3.new(p.X, surfaceAt(p.X, p.Y), p.Y))
end

-- Nach einem ERFOLGREICHEN Kauf (wird nur von Economy.purchaseItem aufgerufen)
function Plots.onItemPurchased(player: Player, item)
	local index = playerPlot[player]
	local groups = {}
	local function rebuild(group: string)
		local _, seq, fresh = Plots.rebuildGroup(player, group, true)
		if seq then
			table.insert(groups, { group = group, seq = seq, count = fresh })
		end
	end
	rebuild(item.group)
	if item.group ~= "staff" then
		rebuild("staff")
	end
	rebuild("stagelights")
	Plots.refreshPads(player)
	if index then
		deps.Remotes.Effect:FireAllClients({
			kind = "build",
			plotIndex = index,
			ownerUserId = player.UserId,
			itemId = item.id,
			groups = groups,
			padPosition = if item.location == "plot" then Plots.padWorldPosition(index, item.id) else nil,
		})
	end
end

-------------------------------------------------------------------------------
-- Kauf-Pads auf dem Grundstueck
-------------------------------------------------------------------------------
local PAD_COOLDOWN = 1.2

-- Text mit dicker schwarzer Kontur (Cartoon-Stil wie in den Beispielbildern)
local function outlinedText(parent: Instance, name: string, y: number, height: number, value: string, font: Enum.Font, color: Color3, outline: number)
	local label = Instance.new("TextLabel")
	label.Name = name
	label.BackgroundTransparency = 1
	label.Position = UDim2.fromScale(0.02, y)
	label.Size = UDim2.fromScale(0.96, height)
	label.Font = font
	label.TextScaled = true
	label.TextWrapped = true
	label.TextColor3 = color
	label.Text = value
	label.Parent = parent
	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.fromRGB(20, 18, 28)
	stroke.Thickness = outline
	stroke.LineJoinMode = Enum.LineJoinMode.Round
	stroke.Parent = label
	return label
end

-- Schild ueber einem Pad: Name, Preis, Wirkung, Status
-- (der Status wird pro Spieler im Client gefuellt: kaufbar / es fehlen ...)
function Plots.makePadBillboard(parent: BasePart, title: string, price: string, desc: string, status: string?, options: { [string]: any }?)
	local small = options and options.small
	local gui = Instance.new("BillboardGui")
	gui.Name = "PadInfo"
	gui.Size = if small then UDim2.fromScale(10, 5.4) else UDim2.fromScale(13, 7)
	gui.StudsOffset = Vector3.new(0, (options and options.height) or 6.4, 0)
	gui.MaxDistance = if small then 80 else 140
	gui.LightInfluence = 0
	gui.Parent = parent

	local frame = Instance.new("Frame")
	frame.Name = "Card"
	frame.Size = UDim2.fromScale(1, 1)
	frame.BackgroundTransparency = 1
	frame.Parent = gui
	outlinedText(frame, "Title", 0, 0.32, title, Enum.Font.FredokaOne, Color3.new(1, 1, 1), 3)
	outlinedText(frame, "Price", 0.32, 0.27, price, Enum.Font.FredokaOne, Color3.fromRGB(120, 255, 90), 3)
	outlinedText(frame, "Desc", 0.6, 0.2, desc, Enum.Font.GothamBold, Color3.new(1, 1, 1), 2)
	outlinedText(frame, "Status", 0.81, 0.19, status or "", Enum.Font.FredokaOne, Color3.fromRGB(255, 225, 70), 2.5)
	return gui
end

local PAD_OUTLINE = Color3.fromRGB(24, 22, 32)
local PAD_BUTTON = Color3.fromRGB(60, 230, 80)

-- Runde Bodenplatte im Cartoon-Stil: schwarze Kontur, farbiger Rand (Kategorie),
-- weisser Ring, leuchtender Knopf mit grossem Symbol
local function padBody(model: Model, position: Vector3, rimColor: Color3, icon: string, scale: number): (BasePart, BasePart)
	Parts.cylinderV(model, "Outline", CFrame.new(position + Vector3.new(0, 0.25, 0)), 0.5, 10.4 * scale, PAD_OUTLINE, Enum.Material.SmoothPlastic)
	local base = Parts.cylinderV(model, "Base", CFrame.new(position + Vector3.new(0, 0.4, 0)), 0.8, 9.6 * scale, rimColor, Enum.Material.SmoothPlastic)
	Parts.cylinderV(model, "Ring", CFrame.new(position + Vector3.new(0, 0.85, 0)), 0.1, 7.8 * scale, Color3.new(1, 1, 1), Enum.Material.SmoothPlastic, { CanCollide = false })
	local button = Parts.cylinderV(model, "Button", CFrame.new(position + Vector3.new(0, 0.95, 0)), 0.3, 7 * scale, PAD_BUTTON, Enum.Material.Neon)
	button:AddTag("KebabPadButton")
	local iconPart = Parts.block(model, "Icon", CFrame.new(position + Vector3.new(0, 1.12, 0)), Vector3.new(5 * scale, 0.05, 5 * scale), Color3.new(1, 1, 1), nil, { Transparency = 1, CanCollide = false, CanQuery = false, CanTouch = false })
	local surface = Instance.new("SurfaceGui")
	surface.Face = Enum.NormalId.Top
	surface.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	surface.PixelsPerStud = 30
	surface.LightInfluence = 0
	surface.Parent = iconPart
	local glyph = Instance.new("TextLabel")
	glyph.Name = "Glyph"
	glyph.Size = UDim2.fromScale(1, 1)
	glyph.BackgroundTransparency = 1
	glyph.TextScaled = true
	glyph.Text = icon
	glyph.Parent = surface
	return base, button
end

local function buyPrompt(base: BasePart, actionText: string, objectText: string, ownerUserId: number?): ProximityPrompt
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "BuyPrompt"
	prompt.ActionText = actionText
	prompt.ObjectText = objectText
	prompt.KeyboardKeyCode = Enum.KeyCode.E
	prompt.HoldDuration = 0.25
	prompt.MaxActivationDistance = 11
	prompt.RequiresLineOfSight = false
	if ownerUserId then
		prompt:SetAttribute("OwnerUserId", ownerUserId)
	end
	prompt.Parent = base
	return prompt
end

-- Erzeugt ein Kauf-Pad (Platte, Knopf, Schild, ProximityPrompt)
function Plots.makePad(parent: Instance, position: Vector3, item, ownerUserId: number?, actionText: string)
	local model = Instance.new("Model")
	model.Name = "Pad_" .. item.id
	model:SetAttribute("ItemId", item.id)
	if ownerUserId then
		model:SetAttribute("OwnerUserId", ownerUserId)
	end
	local rim = Config.CategoryColors[item.category] or Color3.fromRGB(255, 205, 60)
	local base, button = padBody(model, position, rim, Config.ItemIcons[item.id] or "🛒", 1)
	Plots.makePadBillboard(base, item.name, Config.formatMoney(item.price), item.desc or "", item.category)
	local prompt = buyPrompt(base, actionText, item.name .. " – " .. Config.formatMoney(item.price), ownerUserId)
	prompt:SetAttribute("ItemId", item.id)
	model.PrimaryPart = base
	model.Parent = parent
	return model, prompt, button
end

-- Texte eines Upgrade-Pads (Name, Preis, Stufe + Wirkung)
local function upgradeTexts(upgrade, level: number, cost: number): (string, string, string)
	return upgrade.icon .. " " .. upgrade.name,
		Config.formatMoney(cost),
		string.format("Stufe %d → %d  ·  %s", level, level + 1, upgrade.desc)
end

-- Erzeugt ein Upgrade-Pad (jedes Betreten kauft die naechste Stufe)
function Plots.makeUpgradePad(parent: Instance, position: Vector3, upgrade, level: number, cost: number, ownerUserId: number, backRow: boolean)
	local model = Instance.new("Model")
	model.Name = "UpPad_" .. upgrade.id
	model:SetAttribute("UpgradeId", upgrade.id)
	model:SetAttribute("OwnerUserId", ownerUserId)
	model:SetAttribute("Level", level)
	model:SetAttribute("Cost", cost)
	local base, button = padBody(model, position, Config.CategoryColors.Upgrades, upgrade.icon, 0.8)
	local title, price, desc = upgradeTexts(upgrade, level, cost)
	Plots.makePadBillboard(base, title, price, desc, "Upgrade", { small = true, height = if backRow then 8 else 5 })
	local prompt = buyPrompt(base, "Verbessern", upgrade.name .. " – " .. price, ownerUserId)
	prompt:SetAttribute("UpgradeId", upgrade.id)
	model.PrimaryPart = base
	model.Parent = parent
	return model, prompt, button
end

function Plots.upgradePadWorldPosition(index: number, upgradeId: string): Vector3?
	local p = Layout.UpgradePadPositions[upgradeId]
	if not p then
		return nil
	end
	return Plots.getFrame(index):PointToWorldSpace(Vector3.new(p.X, surfaceAt(p.X, p.Y), p.Y))
end

--[[
	Bauplan: halbtransparentes Hologramm (Material ForceField) des Gebaeudes,
	das nach dem Kauf entsteht. Gezeigt werden nur Teile, die NEU dazukommen,
	hoechstens BLUEPRINT_MAX_PARTS (die groessten zuerst) – gut fuer die Leistung.
]]
local BLUEPRINT_MAX_PARTS = 90
local BLUEPRINT_COLOR = Color3.fromRGB(110, 200, 255)

function Plots.addBlueprint(player: Player, item, padModel: Model)
	local index = playerPlot[player]
	local data = deps.Data.get(player)
	if item.location ~= "plot" or not index or not data then
		return
	end
	local state = deps.Economy.getState(player)
	local owned = table.clone(data.Owned)
	owned[item.id] = true
	local passes = (state and state.passes) or {}
	local mods = (state and state.bonus and state.bonus.mods) or {}
	local ctx = {
		owned = owned,
		stats = Config.computeStats(owned, data.Upgrades, passes, mods),
		passes = passes,
		ownerName = player.DisplayName,
		plotIndex = index,
	}
	local frame = Plots.getFrame(index)
	local temp = Instance.new("Folder")
	local ok, preview = pcall(Structures.rebuildGroup, temp, frame, item.group, ctx, itemsByGroup[item.group] or {})
	if not ok or not preview then
		temp:Destroy()
		return
	end
	-- was schon steht, nicht noch einmal als Plan zeigen
	local existingKeys = {}
	local folder = Plots.getFolder(index)
	local buildings = folder and folder:FindFirstChild("Buildings")
	local current = buildings and buildings:FindFirstChild(item.group)
	if current then
		for _, d in current:GetDescendants() do
			if d:IsA("BasePart") then
				local key = partKey(frame, d)
				existingKeys[key] = (existingKeys[key] or 0) + 1
			end
		end
	end
	local candidates = {}
	for _, d in preview:GetDescendants() do
		if d:IsA("BasePart") and d.Transparency < 0.9 then
			local key = partKey(frame, d)
			if (existingKeys[key] or 0) > 0 then
				existingKeys[key] -= 1
			else
				table.insert(candidates, d)
			end
		end
	end
	table.sort(candidates, function(a, b)
		return a.Size.X * a.Size.Y * a.Size.Z > b.Size.X * b.Size.Y * b.Size.Z
	end)
	local blueprint = Instance.new("Model")
	blueprint.Name = "Blueprint"
	for i = 1, math.min(#candidates, BLUEPRINT_MAX_PARTS) do
		local source = candidates[i]
		local p = Instance.new(if source:IsA("WedgePart") then "WedgePart" else "Part") :: BasePart
		if source:IsA("Part") and p:IsA("Part") then
			p.Shape = source.Shape
		end
		p.Name = "Plan"
		p.Size = source.Size
		p.CFrame = source.CFrame
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.CastShadow = false
		p.Material = Enum.Material.ForceField
		p.Color = BLUEPRINT_COLOR
		p.Transparency = 0.25
		p.Parent = blueprint
	end
	temp:Destroy()
	if #blueprint:GetChildren() > 0 then
		blueprint:AddTag("KebabBlueprint")
		blueprint.Parent = padModel
	else
		blueprint:Destroy()
	end
end

-- Upgrade-Pads: sichtbar, sobald das Upgrade freigeschaltet und nicht ausgereizt ist.
-- Draufsteigen kauft EINE Stufe; fuer die naechste muss man kurz heruntergehen
-- (kein versehentliches Mehrfachkaufen). Der Server prueft Geld und Stufe.
local REARM_DISTANCE = 6.5

local function refreshUpgradePads(player: Player, index: number, padsFolder: Folder, data)
	for _, upgrade in Config.Upgrades do
		local existing = padsFolder:FindFirstChild("UpPad_" .. upgrade.id)
		local level = data.Upgrades[upgrade.id] or 0
		local cost = Config.upgradeCost(upgrade.id, level)
		local unlocked = #Config.missingRequirements(upgrade.requires, data.Owned) == 0
		local wanted = unlocked and cost ~= nil and Layout.UpgradePadPositions[upgrade.id] ~= nil
		if not wanted then
			if existing then
				existing:Destroy()
			end
		elseif existing then
			-- neue Stufe: Schild und Prompt aktualisieren
			if existing:GetAttribute("Level") ~= level then
				existing:SetAttribute("Level", level)
				existing:SetAttribute("Cost", cost)
				local title, price, desc = upgradeTexts(upgrade, level, cost :: number)
				local info = existing:FindFirstChild("PadInfo", true)
				local card = info and info:FindFirstChild("Card")
				if card then
					(card:FindFirstChild("Title") :: TextLabel).Text = title;
					(card:FindFirstChild("Price") :: TextLabel).Text = price;
					(card:FindFirstChild("Desc") :: TextLabel).Text = desc
				end
				local prompt = existing:FindFirstChild("BuyPrompt", true)
				if prompt and prompt:IsA("ProximityPrompt") then
					prompt.ObjectText = upgrade.name .. " – " .. price
				end
			end
		else
			local position = Plots.upgradePadWorldPosition(index, upgrade.id) :: Vector3
			local backRow = (Layout.UpgradePadPositions[upgrade.id] :: Vector2).Y > 134
			local padModel, prompt, button = Plots.makeUpgradePad(padsFolder, position, upgrade, level, cost :: number, player.UserId, backRow)
			local upgradeId = upgrade.id
			local lastUse, lastDenied = 0, 0
			local armed = true
			local function rearmWhenLeft()
				task.spawn(function()
					while padModel.Parent do
						task.wait(0.25)
						local character = player.Character
						local root = character and character:FindFirstChild("HumanoidRootPart")
						if not root or not root:IsA("BasePart") then
							break
						end
						local offset = root.Position - button.Position
						if Vector3.new(offset.X, 0, offset.Z).Magnitude > REARM_DISTANCE then
							break
						end
					end
					armed = true
				end)
			end
			local function tryBuy(who: Player, viaPrompt: boolean)
				if who ~= player or os.clock() - lastUse < PAD_COOLDOWN or (not viaPrompt and not armed) then
					return
				end
				lastUse = os.clock()
				local ok, message = deps.Economy.purchaseUpgrade(player, upgradeId)
				if ok then
					if not viaPrompt then
						armed = false
						rearmWhenLeft()
					end
				elseif viaPrompt or os.clock() - lastDenied > 3 then
					lastDenied = os.clock()
					deps.Remotes.Effect:FireClient(player, { kind = "padDenied", upgradeId = upgradeId, plotIndex = index, message = message })
				end
			end
			prompt.Triggered:Connect(function(who)
				tryBuy(who, true)
			end)
			button.Touched:Connect(function(hit)
				local character = hit.Parent
				local who = character and Players:GetPlayerFromCharacter(character)
				if who then
					tryBuy(who, false)
				end
			end)
		end
	end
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

	for _, item in Config.Items do
		local existing = padsFolder:FindFirstChild("Pad_" .. item.id)
		local status = Config.itemStatus(item, data.Owned)
		local wanted = item.location == "plot" and status == "available" and Layout.PadPositions[item.id] ~= nil
		if not wanted then
			if existing then
				-- gekauft: Bauplan bleibt kurz stehen und wird im Client ausgeblendet
				local blueprint = existing:FindFirstChild("Blueprint")
				if blueprint and data.Owned[item.id] then
					blueprint.Parent = folder
					blueprint:SetAttribute("Fading", true)
					Debris:AddItem(blueprint, 3)
				end
				existing:Destroy()
			end
		elseif not existing then
			local position = Plots.padWorldPosition(index, item.id) :: Vector3
			local action = if item.id == "stand" then "Bauen" else "Kaufen"
			local padModel, prompt, button = Plots.makePad(padsFolder, position, item, player.UserId, action)
			Plots.addBlueprint(player, item, padModel)
			local itemId = item.id
			local lastUse, lastDenied = 0, 0
			local function tryBuy(who: Player, viaPrompt: boolean)
				if who ~= player or os.clock() - lastUse < PAD_COOLDOWN then
					return
				end
				lastUse = os.clock()
				local ok, message = deps.Economy.purchaseItem(player, itemId, "pad")
				-- Abgelehnt: kurze Rueckmeldung am Pad (beim Draufstehen hoechstens alle 3 s)
				if not ok and (viaPrompt or os.clock() - lastDenied > 3) then
					lastDenied = os.clock()
					deps.Remotes.Effect:FireClient(player, { kind = "padDenied", itemId = itemId, plotIndex = index, message = message })
				end
			end
			prompt.Triggered:Connect(function(who)
				tryBuy(who, true)
			end)
			-- Klassischer Tycoon: Draufsteigen kauft ebenfalls
			button.Touched:Connect(function(hit)
				local character = hit.Parent
				local who = character and Players:GetPlayerFromCharacter(character)
				if who then
					tryBuy(who, false)
				end
			end)
		end
	end
	refreshUpgradePads(player, index, padsFolder, data)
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

-- Tutorial: Startpunkt direkt vor dem ersten Baupunkt (Blick auf das Pad)
function Plots.tutorialSpawnCFrame(index: number): CFrame
	local pad = Layout.TUTORIAL_PAD
	local frame = Plots.getFrame(index)
	local position = frame:PointToWorldSpace(Vector3.new(pad.X + 24, Layout.PAVE_TOP + 3, pad.Y - 4))
	local lookAt = frame:PointToWorldSpace(Vector3.new(pad.X, Layout.PAVE_TOP + 3, pad.Y))
	return CFrame.lookAt(position, lookAt)
end

return Plots
