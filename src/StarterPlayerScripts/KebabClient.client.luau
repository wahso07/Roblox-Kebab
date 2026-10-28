--[[
	KebabClient  (LocalScript)
	Ort: StarterPlayer > StarterPlayerScripts > KebabClient
	(Alternative, falls StarterPlayerScripts in Studio Lite fehlt: StarterGui)

	Die komplette Benutzeroberflaeche:
	  * HUD: Geld, Einnahmen/s, Stufe, Mitarbeiter, naechstes Ziel
	  * Menue-Knoepfe: Shop, Upgrades, Uebersicht, Heim, Optionen
	  * Shop mit Kategorien (Gebaeude, Maschinen, Mitarbeiter, Fahrzeuge,
	    Dekoration, Premium)
	  * Upgrade-Menue mit Vorher/Nachher-Werten
	  * Uebersicht: Kennzahlen + Entwicklungsfortschritt aller 9 Stufen
	  * Tutorial: Begruessung, Hinweisleiste, 3D-Pfeil, Zielmarkierung
	  * Meldungen (Toasts)

	Alles skaliert automatisch (iPad, Handy, PC). Die UI zeigt nur an –
	jeder Kauf wird vom Server geprueft.
]]

local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")
local Config = require(ReplicatedStorage:WaitForChild("KebabConfig"))
local remotes = ReplicatedStorage:WaitForChild("KebabRemotes")
local Request = remotes:WaitForChild("Request") :: RemoteFunction
local StateEvent = remotes:WaitForChild("State") :: RemoteEvent
local NotifyEvent = remotes:WaitForChild("Notify") :: RemoteEvent
local TutorialEvent = remotes:WaitForChild("Tutorial") :: RemoteEvent

-------------------------------------------------------------------------------
-- Farben und Schriften
-------------------------------------------------------------------------------
local THEME = {
	Panel = Color3.fromRGB(34, 28, 26),
	PanelLight = Color3.fromRGB(52, 44, 40),
	Card = Color3.fromRGB(46, 39, 36),
	Gold = Color3.fromRGB(255, 205, 60),
	Red = Color3.fromRGB(205, 50, 45),
	Green = Color3.fromRGB(46, 160, 80),
	Orange = Color3.fromRGB(230, 130, 40),
	Blue = Color3.fromRGB(50, 120, 210),
	Purple = Color3.fromRGB(140, 80, 210),
	Gray = Color3.fromRGB(110, 106, 104),
	DarkRed = Color3.fromRGB(150, 32, 30),
	Text = Color3.fromRGB(250, 246, 240),
	SubText = Color3.fromRGB(200, 192, 184),
	Money = Color3.fromRGB(120, 230, 110),
}
local TITLE_FONT = Enum.Font.FredokaOne
local BODY_FONT = Enum.Font.Gotham
local BOLD_FONT = Enum.Font.GothamBold

local ITEM_ICONS = {
	stand = "🥙", sign_pylon = "💡", second_spit = "🍖", sauce_bar = "🧄", employee_1 = "👨‍🍳",
	shop = "🏪", drinks_fridge = "🥤", seating = "☀️", employee_2 = "👩‍🍳", flower_beds = "🌷", flags = "🚩",
	kitchen = "🍳", fryer = "🍟", veggie_station = "🥗", employee_3 = "👨‍🍳", string_lights = "✨",
	restaurant = "🍽️", parking = "🅿️", drive_thru = "🚗", employee_4 = "👩‍🍳",
	cold_storage = "❄️", meat_line = "🥩", bread_oven = "🫓", employee_5 = "👷",
	factory = "🏭", conveyor = "⚙️", packaging = "📦", warehouse = "🏬", employee_6 = "👷",
	loading_dock = "🏗️", truck_1 = "🚚", truck_2 = "🚛", delivery_hub = "🛵",
	hq = "🏢", helipad = "🚁", branch_1 = "🏪", employee_7 = "🤵",
	branch_2 = "🏪", mega_factory = "🏭", empire_monument = "👑",
}
local CATEGORY_ICONS = {
	["Gebäude"] = "🏗️", ["Maschinen"] = "⚙️", ["Mitarbeiter"] = "👨‍🍳",
	["Fahrzeuge"] = "🚚", ["Dekoration"] = "🌷", ["Premium"] = "⭐",
}

-------------------------------------------------------------------------------
-- Zustand
-------------------------------------------------------------------------------
local state = nil -- letztes Statuspaket vom Server
local ownedSet = {}
local passSet = {}
local settings = { Popups = true, Arrow = true, DayNight = true, UIScale = 1 }
local tutorialStep = nil
local tutorialTarget: Vector3? = nil

-------------------------------------------------------------------------------
-- UI-Hilfsfunktionen
-------------------------------------------------------------------------------
local function new(className: string, props: { [string]: any }?, children: { Instance }?): any
	local instance = Instance.new(className)
	if props then
		for key, value in props do
			if key ~= "Parent" then
				(instance :: any)[key] = value
			end
		end
	end
	if children then
		for _, child in children do
			child.Parent = instance
		end
	end
	if props and props.Parent then
		instance.Parent = props.Parent
	end
	return instance
end

local function corner(radius: number): UICorner
	return new("UICorner", { CornerRadius = UDim.new(0, radius) })
end

local function stroke(color: Color3, thickness: number): UIStroke
	return new("UIStroke", { Color = color, Thickness = thickness, ApplyStrokeMode = Enum.ApplyStrokeMode.Border })
end

local function pad(px: number): UIPadding
	return new("UIPadding", {
		PaddingTop = UDim.new(0, px),
		PaddingBottom = UDim.new(0, px),
		PaddingLeft = UDim.new(0, px),
		PaddingRight = UDim.new(0, px),
	})
end

local function label(props: { [string]: any }): TextLabel
	local defaults = {
		BackgroundTransparency = 1,
		Font = BODY_FONT,
		TextColor3 = THEME.Text,
		TextSize = 18,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Center,
	}
	for key, value in props do
		defaults[key] = value
	end
	return new("TextLabel", defaults)
end

local function tween(instance: Instance, time: number, goal: { [string]: any }, style: Enum.EasingStyle?)
	local t = TweenService:Create(instance, TweenInfo.new(time, style or Enum.EasingStyle.Quad, Enum.EasingDirection.Out), goal)
	t:Play()
	return t
end

-- Knopf mit Druck-Animation
local function makeButton(props: { [string]: any }, onClick: () -> ()): TextButton
	local defaults = {
		AutoButtonColor = true,
		BackgroundColor3 = THEME.Green,
		Font = TITLE_FONT,
		TextColor3 = THEME.Text,
		TextSize = 20,
		Text = "",
	}
	for key, value in props do
		defaults[key] = value
	end
	local button = new("TextButton", defaults, { corner(12) })
	local scale = new("UIScale", { Parent = button })
	button.MouseButton1Down:Connect(function()
		tween(scale, 0.08, { Scale = 0.94 })
	end)
	button.MouseButton1Up:Connect(function()
		tween(scale, 0.12, { Scale = 1 })
	end)
	button.MouseLeave:Connect(function()
		tween(scale, 0.12, { Scale = 1 })
	end)
	button.Activated:Connect(onClick)
	return button
end

local function request(action: string, payload: { [string]: any }?)
	local ok, result = pcall(function()
		return Request:InvokeServer(action, payload)
	end)
	if not ok or type(result) ~= "table" then
		return { ok = false, message = "Keine Verbindung zum Server." }
	end
	return result
end

-------------------------------------------------------------------------------
-- ScreenGui und Skalierung
-------------------------------------------------------------------------------
local gui = new("ScreenGui", {
	Name = "KebabUI",
	ResetOnSpawn = false,
	ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets,
	Parent = playerGui,
})

local scaled = {} -- { UIScale }
local function addScale(container: GuiObject)
	local uiScale = new("UIScale", { Parent = container })
	table.insert(scaled, uiScale)
	return uiScale
end

local currentScale = 1
local layoutCallbacks = {}
local function updateScale()
	local camera = Workspace.CurrentCamera
	if not camera then
		return
	end
	local viewport = camera.ViewportSize
	local base = math.min(viewport.X / 1100, viewport.Y / 720)
	currentScale = math.clamp(base, 0.55, 1.25) * (settings.UIScale or 1)
	for _, uiScale in scaled do
		uiScale.Scale = currentScale
	end
	for _, callback in layoutCallbacks do
		callback(currentScale)
	end
end

-------------------------------------------------------------------------------
-- HUD (oben mittig)
-------------------------------------------------------------------------------
local hud = new("Frame", {
	Name = "HUD",
	AnchorPoint = Vector2.new(0.5, 0),
	Position = UDim2.new(0.5, 0, 0, 6),
	Size = UDim2.fromOffset(440, 146),
	BackgroundTransparency = 1,
	Parent = gui,
})
addScale(hud)

local moneyPill = new("Frame", {
	Size = UDim2.fromOffset(440, 58),
	BackgroundColor3 = THEME.Panel,
	BackgroundTransparency = 0.08,
	Parent = hud,
}, { corner(18), stroke(THEME.Gold, 2) })
label({ Text = "💰", TextSize = 32, Size = UDim2.fromOffset(52, 58), Position = UDim2.fromOffset(10, 0), TextXAlignment = Enum.TextXAlignment.Center, Parent = moneyPill })
local moneyLabel = label({ Text = "$0", Font = TITLE_FONT, TextSize = 36, TextColor3 = THEME.Money, Size = UDim2.new(1, -200, 1, 0), Position = UDim2.fromOffset(62, 0), Parent = moneyPill })
local incomeLabel = label({ Text = "+$0/s", Font = BOLD_FONT, TextSize = 17, TextColor3 = THEME.SubText, TextXAlignment = Enum.TextXAlignment.Right, Size = UDim2.fromOffset(130, 58), Position = UDim2.new(1, -144, 0, 0), Parent = moneyPill })

local stageRow = new("Frame", {
	Position = UDim2.fromOffset(0, 64),
	Size = UDim2.fromOffset(440, 34),
	BackgroundColor3 = THEME.Panel,
	BackgroundTransparency = 0.12,
	Parent = hud,
}, { corner(12) })
local stageLabel = label({ Text = "⭐ Stufe 0 · Leeres Grundstück", Font = BOLD_FONT, TextSize = 16, Size = UDim2.new(1, -120, 1, 0), Position = UDim2.fromOffset(12, 0), Parent = stageRow })
local staffLabel = label({ Text = "👨‍🍳 0", Font = BOLD_FONT, TextSize = 16, TextXAlignment = Enum.TextXAlignment.Right, Size = UDim2.fromOffset(100, 34), Position = UDim2.new(1, -112, 0, 0), Parent = stageRow })

local goalRow = new("Frame", {
	Position = UDim2.fromOffset(0, 102),
	Size = UDim2.fromOffset(440, 42),
	BackgroundColor3 = THEME.Panel,
	BackgroundTransparency = 0.12,
	Parent = hud,
}, { corner(12) })
local goalLabel = label({ Text = "Nächstes Ziel: –", TextSize = 14, Size = UDim2.new(1, -24, 0, 20), Position = UDim2.fromOffset(12, 2), Parent = goalRow })
local goalBarBack = new("Frame", { Position = UDim2.fromOffset(12, 25), Size = UDim2.new(1, -24, 0, 10), BackgroundColor3 = Color3.fromRGB(70, 62, 58), Parent = goalRow }, { corner(5) })
local goalBar = new("Frame", { Size = UDim2.fromScale(0, 1), BackgroundColor3 = THEME.Gold, Parent = goalBarBack }, { corner(5) })

-------------------------------------------------------------------------------
-- Meldungen (Toasts)
-------------------------------------------------------------------------------
local toastHolder = new("Frame", {
	Name = "Toasts",
	AnchorPoint = Vector2.new(0.5, 0),
	Position = UDim2.new(0.5, 0, 0, 160),
	Size = UDim2.fromOffset(480, 260),
	BackgroundTransparency = 1,
	Parent = gui,
}, {
	new("UIListLayout", { Padding = UDim.new(0, 6), HorizontalAlignment = Enum.HorizontalAlignment.Center, SortOrder = Enum.SortOrder.LayoutOrder }),
})
addScale(toastHolder)
table.insert(layoutCallbacks, function(s)
	toastHolder.Position = UDim2.new(0.5, 0, 0, 6 + 152 * s)
end)

local KIND_COLORS = {
	success = THEME.Green,
	error = THEME.Red,
	warning = THEME.Orange,
	money = Color3.fromRGB(190, 150, 30),
	stage = THEME.Purple,
	info = THEME.Blue,
}
local toastOrder = 0
local function toast(text: string, kind: string?)
	toastOrder += 1
	local color = KIND_COLORS[kind or "info"] or THEME.Blue
	local frame = new("Frame", {
		Size = UDim2.fromOffset(480, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundColor3 = color,
		BackgroundTransparency = 0.05,
		LayoutOrder = toastOrder,
		Parent = toastHolder,
	}, { corner(12), pad(10) })
	local text_ = label({
		Text = text,
		Font = BOLD_FONT,
		TextSize = 17,
		TextWrapped = true,
		AutomaticSize = Enum.AutomaticSize.Y,
		Size = UDim2.new(1, 0, 0, 20),
		TextXAlignment = Enum.TextXAlignment.Center,
		Parent = frame,
	})
	local children = toastHolder:GetChildren()
	local frames = {}
	for _, child in children do
		if child:IsA("Frame") then
			table.insert(frames, child)
		end
	end
	if #frames > 4 then
		table.sort(frames, function(a, b)
			return a.LayoutOrder < b.LayoutOrder
		end)
		frames[1]:Destroy()
	end
	local duration = kind == "warning" and 9 or 3.5
	task.delay(duration, function()
		if frame.Parent then
			tween(frame, 0.3, { BackgroundTransparency = 1 })
			tween(text_, 0.3, { TextTransparency = 1 })
			task.wait(0.32)
			frame:Destroy()
		end
	end)
end

-------------------------------------------------------------------------------
-- Panels (Shop, Upgrades, Uebersicht, Optionen)
-------------------------------------------------------------------------------
local panels = {}
local openPanelName = nil

local function closePanels()
	for _, panel in panels do
		panel.root.Visible = false
	end
	openPanelName = nil
end

local function createPanel(name: string, title: string)
	local root = new("Frame", {
		Name = name .. "Panel",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.52),
		Size = UDim2.fromOffset(780, 540),
		BackgroundColor3 = THEME.Panel,
		Visible = false,
		ZIndex = 5,
		Parent = gui,
	}, { corner(20), stroke(THEME.Gold, 3) })
	addScale(root)
	local header = new("Frame", { Size = UDim2.new(1, 0, 0, 60), BackgroundColor3 = THEME.Red, ZIndex = 5, Parent = root }, { corner(20) })
	-- untere Ecken des Kopfes eckig machen
	new("Frame", { Position = UDim2.new(0, 0, 1, -20), Size = UDim2.new(1, 0, 0, 20), BackgroundColor3 = THEME.Red, BorderSizePixel = 0, ZIndex = 5, Parent = header })
	label({ Text = title, Font = TITLE_FONT, TextSize = 28, Size = UDim2.new(1, -90, 1, 0), Position = UDim2.fromOffset(20, 0), ZIndex = 6, Parent = header })
	makeButton({
		Text = "✕",
		TextSize = 26,
		BackgroundColor3 = THEME.DarkRed,
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -10, 0.5, 0),
		Size = UDim2.fromOffset(48, 48),
		ZIndex = 7,
		Parent = header,
	}, closePanels)
	local body = new("Frame", {
		Name = "Body",
		Position = UDim2.fromOffset(16, 72),
		Size = UDim2.new(1, -32, 1, -88),
		BackgroundTransparency = 1,
		ZIndex = 5,
		Parent = root,
	})
	local panel = { root = root, body = body, refresh = nil }
	panels[name] = panel
	return panel
end

local function openPanel(name: string)
	if openPanelName == name then
		closePanels()
		return
	end
	closePanels()
	local panel = panels[name]
	if not panel then
		return
	end
	panel.root.Visible = true
	openPanelName = name
	if panel.refresh then
		panel.refresh()
	end
	local uiScale = panel.root:FindFirstChildOfClass("UIScale")
	if uiScale then
		uiScale.Scale = currentScale * 0.9
		tween(uiScale, 0.18, { Scale = currentScale }, Enum.EasingStyle.Back)
	end
end

local function scrollList(parent: Instance, position: UDim2, size: UDim2): ScrollingFrame
	local list = new("ScrollingFrame", {
		Position = position,
		Size = size,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ScrollBarThickness = 8,
		ScrollBarImageColor3 = THEME.Gold,
		CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollingDirection = Enum.ScrollingDirection.Y,
		ZIndex = 5,
		Parent = parent,
	}, {
		new("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }),
		new("UIPadding", { PaddingRight = UDim.new(0, 12), PaddingBottom = UDim.new(0, 8) }),
	})
	return list
end

local function clearList(list: Instance)
	for _, child in list:GetChildren() do
		if child:IsA("GuiObject") then
			child:Destroy()
		end
	end
end

-- Karte: Symbol links, Text in der Mitte, Preis + Knopf rechts
local function card(parent: Instance, order: number, icon: string, title: string, desc: string, info: string, infoColor: Color3?)
	local frame = new("Frame", {
		Size = UDim2.new(1, 0, 0, 108),
		BackgroundColor3 = THEME.Card,
		LayoutOrder = order,
		ZIndex = 5,
		Parent = parent,
	}, { corner(14) })
	label({ Text = icon, TextSize = 40, TextXAlignment = Enum.TextXAlignment.Center, Size = UDim2.fromOffset(70, 108), ZIndex = 6, Parent = frame })
	label({ Text = title, Font = TITLE_FONT, TextSize = 22, Size = UDim2.new(1, -270, 0, 28), Position = UDim2.fromOffset(74, 8), ZIndex = 6, TextTruncate = Enum.TextTruncate.AtEnd, Parent = frame })
	label({ Text = desc, TextSize = 15, TextColor3 = THEME.SubText, TextWrapped = true, TextYAlignment = Enum.TextYAlignment.Top, Size = UDim2.new(1, -270, 0, 40), Position = UDim2.fromOffset(74, 38), ZIndex = 6, Parent = frame })
	label({ Text = info, Font = BOLD_FONT, TextSize = 14, TextColor3 = infoColor or THEME.Gold, TextWrapped = true, Size = UDim2.new(1, -270, 0, 22), Position = UDim2.fromOffset(74, 80), ZIndex = 6, TextTruncate = Enum.TextTruncate.AtEnd, Parent = frame })
	return frame
end

local function cardAction(frame: Frame, priceText: string, buttonText: string, buttonColor: Color3, enabled: boolean, onClick: (() -> ())?)
	label({ Text = priceText, Font = TITLE_FONT, TextSize = 22, TextColor3 = THEME.Money, TextXAlignment = Enum.TextXAlignment.Right, Size = UDim2.fromOffset(170, 30), Position = UDim2.new(1, -184, 0, 10), ZIndex = 6, Parent = frame })
	local button = makeButton({
		Text = buttonText,
		TextSize = 19,
		BackgroundColor3 = buttonColor,
		AutoButtonColor = enabled,
		Size = UDim2.fromOffset(170, 50),
		Position = UDim2.new(1, -184, 1, -60),
		ZIndex = 6,
		Parent = frame,
	}, function()
		if enabled and onClick then
			onClick()
		end
	end)
	if not enabled then
		button.BackgroundTransparency = 0.25
	end
	return button
end

-------------------------------------------------------------------------------
-- SHOP
-------------------------------------------------------------------------------
local shopPanel = createPanel("Shop", "🛒 Shop")
local shopTab = "Gebäude"
local tabBar = new("Frame", { Size = UDim2.new(1, 0, 0, 46), BackgroundTransparency = 1, ZIndex = 5, Parent = shopPanel.body }, {
	new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }),
})
local shopList = scrollList(shopPanel.body, UDim2.fromOffset(0, 56), UDim2.new(1, 0, 1, -56))
local tabButtons = {}

local function moneyNow(): number
	return (player:GetAttribute("Money") :: number?) or (state and state.money) or 0
end

local function buyItem(item, button: TextButton)
	button.Text = "…"
	local result = request("BuyItem", { id = item.id })
	if not result.ok and result.message then
		toast(result.message, "error")
	end
	if shopPanel.refresh and openPanelName == "Shop" then
		shopPanel.refresh()
	end
end

local function promptRobux(kind: string, id: number)
	if id == 0 then
		toast("Dieses Angebot ist noch nicht eingerichtet.", "warning")
		return
	end
	if kind == "pass" then
		MarketplaceService:PromptGamePassPurchase(player, id)
	else
		MarketplaceService:PromptProductPurchase(player, id)
	end
end

local function renderPremium(order: number)
	local notice = new("Frame", { Size = UDim2.new(1, 0, 0, 62), BackgroundColor3 = THEME.PanelLight, LayoutOrder = order, ZIndex = 5, Parent = shopList }, { corner(12), pad(8) })
	label({
		Text = "⭐ Premium ist komplett OPTIONAL. Alles im Spiel ist auch ohne Robux erreichbar. Optische Extras unterstützen die Entwicklung.",
		TextWrapped = true, TextSize = 15, Size = UDim2.fromScale(1, 1), ZIndex = 6, Parent = notice,
	})
	for _, pass in Config.GamePasses do
		order += 1
		local owned = passSet[pass.key] == true
		local configured = pass.id ~= 0
		local frame = card(shopList, order, "⭐", pass.name, pass.desc, configured and "Game Pass (dauerhaft)" or "Noch nicht eingerichtet (ID fehlt)", configured and THEME.Gold or THEME.SubText)
		if owned then
			cardAction(frame, "", "✓ Besitzt du", THEME.Gray, false)
		else
			cardAction(frame, configured and "Robux" or "–", configured and "Mit Robux kaufen" or "Nicht verfügbar", configured and THEME.Purple or THEME.Gray, configured, function()
				promptRobux("pass", pass.id)
			end)
		end
	end
	for _, product in Config.DevProducts do
		order += 1
		local configured = product.id ~= 0
		local frame = card(shopList, order, product.key == "Fireworks" and "🎆" or "💰", product.name, product.desc, configured and "Wiederholbarer Kauf" or "Noch nicht eingerichtet (ID fehlt)", configured and THEME.Gold or THEME.SubText)
		cardAction(frame, configured and "Robux" or "–", configured and "Mit Robux kaufen" or "Nicht verfügbar", configured and THEME.Purple or THEME.Gray, configured, function()
			promptRobux("product", product.id)
		end)
	end
end

function shopPanel.refresh()
	for category, button in tabButtons do
		button.BackgroundColor3 = category == shopTab and THEME.Red or THEME.PanelLight
	end
	clearList(shopList)
	if shopTab == "Premium" then
		renderPremium(0)
		return
	end
	local money = moneyNow()
	local order = 0
	local items = {}
	for _, item in Config.Items do
		if item.category == shopTab then
			table.insert(items, item)
		end
	end
	-- Kaufbare zuerst, dann gesperrte, gekaufte zuletzt
	local rank = { available = 0, locked = 1, owned = 2 }
	table.sort(items, function(a, b)
		local sa = Config.itemStatus(a, ownedSet)
		local sb = Config.itemStatus(b, ownedSet)
		if sa ~= sb then
			return rank[sa] < rank[sb]
		end
		return a.order < b.order
	end)
	for _, item in items do
		order += 1
		local status, missing = Config.itemStatus(item, ownedSet)
		local where = item.location == "center" and "📍 Pad im Kaufzentrum (Kreisverkehr)" or "📍 Pad auf deinem Grundstück"
		local info = where
		local infoColor = THEME.Gold
		if status == "locked" then
			info = "🔒 " .. Config.requirementText(missing)
			infoColor = Color3.fromRGB(240, 140, 120)
		elseif status == "owned" then
			info = "✓ Bereits gebaut"
			infoColor = THEME.Money
		end
		local frame = card(shopList, order, ITEM_ICONS[item.id] or CATEGORY_ICONS[item.category] or "🥙", item.name .. "  ·  Stufe " .. item.stage, item.desc, info, infoColor)
		local price = Config.formatMoney(item.price)
		if status == "owned" then
			cardAction(frame, price, "✓ Gekauft", THEME.Gray, false)
		elseif status == "locked" then
			cardAction(frame, price, "🔒 Gesperrt", THEME.Gray, false)
		elseif money >= item.price then
			local button
			button = cardAction(frame, price, "Kaufen", THEME.Green, true, function()
				buyItem(item, button)
			end)
		else
			cardAction(frame, price, "Fehlt " .. Config.formatMoney(item.price - money), THEME.Orange, false)
		end
	end
end

for index, category in Config.Categories do
	local button = makeButton({
		Text = (CATEGORY_ICONS[category] or "") .. " " .. category,
		TextSize = 15,
		Font = BOLD_FONT,
		BackgroundColor3 = THEME.PanelLight,
		Size = UDim2.fromOffset(118, 44),
		LayoutOrder = index,
		ZIndex = 6,
		Parent = tabBar,
	}, function()
		shopTab = category
		shopPanel.refresh()
	end)
	tabButtons[category] = button
end

-------------------------------------------------------------------------------
-- UPGRADES
-------------------------------------------------------------------------------
local upgradePanel = createPanel("Upgrades", "⬆ Upgrades")
local upgradeList = scrollList(upgradePanel.body, UDim2.fromOffset(0, 0), UDim2.fromScale(1, 1))

local function fmtSeconds(value: number): string
	return string.format("%.1fs", value)
end

-- Text "vorher -> nachher" fuer ein Upgrade
local function upgradeEffect(upgradeId: string, levels: { [string]: number }): string
	local current = Config.computeStats(ownedSet, levels, passSet)
	local nextLevels = table.clone(levels)
	nextLevels[upgradeId] = (nextLevels[upgradeId] or 0) + 1
	local after = Config.computeStats(ownedSet, nextLevels, passSet)
	if upgradeId == "price" then
		return string.format("Verkaufswert %s → %s", Config.formatMoney(Config.saleValue(current)), Config.formatMoney(Config.saleValue(after)))
	elseif upgradeId == "speed" then
		return string.format("Zubereitung %s → %s", fmtSeconds(current.prepTime), fmtSeconds(after.prepTime))
	elseif upgradeId == "marketing" then
		local function rate(s)
			return s.spawnInterval == math.huge and "–" or string.format("%.1f Kunden/min", 60 / s.spawnInterval * s.orderMultiplier)
		end
		return string.format("Andrang %s → %s", rate(current), rate(after))
	elseif upgradeId == "queue" then
		return string.format("Kunden gleichzeitig %d → %d", current.customerCap, after.customerCap)
	elseif upgradeId == "training" then
		return string.format("Mitarbeiter bedienen in %s → %s", fmtSeconds(current.staffServeTime), fmtSeconds(after.staffServeTime))
	elseif upgradeId == "production" then
		return string.format("Passiv %s/s → %s/s", Config.formatMoney(current.passivePerSec), Config.formatMoney(after.passivePerSec))
	end
	return ""
end

function upgradePanel.refresh()
	clearList(upgradeList)
	local levels = state and state.upgrades or {}
	local money = moneyNow()
	for order, upgrade in Config.Upgrades do
		local level = levels[upgrade.id] or 0
		local cost = Config.upgradeCost(upgrade.id, level)
		local missing = Config.missingRequirements(upgrade.requires, ownedSet)
		local info, infoColor
		if #missing > 0 then
			info, infoColor = "🔒 " .. Config.requirementText(missing), Color3.fromRGB(240, 140, 120)
		elseif not cost then
			info, infoColor = "Maximalstufe erreicht", THEME.Money
		else
			info, infoColor = upgradeEffect(upgrade.id, levels), THEME.Gold
		end
		local frame = card(upgradeList, order, upgrade.icon, string.format("%s  ·  Stufe %d/%d", upgrade.name, level, upgrade.maxLevel), upgrade.desc, info, infoColor)
		if #missing > 0 then
			cardAction(frame, cost and Config.formatMoney(cost) or "", "🔒 Gesperrt", THEME.Gray, false)
		elseif not cost then
			cardAction(frame, "", "MAX", THEME.Gray, false)
		elseif money >= cost then
			cardAction(frame, Config.formatMoney(cost), "Verbessern", THEME.Green, true, function()
				local result = request("BuyUpgrade", { id = upgrade.id })
				if not result.ok and result.message then
					toast(result.message, "error")
				end
			end)
		else
			cardAction(frame, Config.formatMoney(cost), "Fehlt " .. Config.formatMoney(cost - money), THEME.Orange, false)
		end
	end
end

-------------------------------------------------------------------------------
-- UEBERSICHT (Kennzahlen + Entwicklungsfortschritt)
-------------------------------------------------------------------------------
local overviewPanel = createPanel("Overview", "📊 Dein Unternehmen")
local overviewList = scrollList(overviewPanel.body, UDim2.fromOffset(0, 0), UDim2.fromScale(1, 1))

function overviewPanel.refresh()
	clearList(overviewList)
	if not state or not state.ready then
		return
	end
	local s = state.stats
	local grid = new("Frame", { Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1, LayoutOrder = 1, ZIndex = 5, Parent = overviewList }, {
		new("UIGridLayout", { CellSize = UDim2.new(0.333, -8, 0, 74), CellPadding = UDim2.fromOffset(8, 8), SortOrder = Enum.SortOrder.LayoutOrder }),
	})
	local tiles = {
		{ "⭐ Stufe", string.format("%d · %s", s.stage, Config.Stages[s.stage].name) },
		{ "💵 Einnahmen (geschätzt)", Config.formatMoney(s.estimatedIncome) .. "/s" },
		{ "🥙 Wert pro Verkauf", Config.formatMoney(s.saleValue) },
		{ "⏱ Zubereitung", s.tier > 0 and fmtSeconds(s.prepTime) or "–" },
		{ "🧍 Neuer Kunde alle", s.spawnInterval > 0 and fmtSeconds(s.spawnInterval) or "–" },
		{ "👥 Kunden gleichzeitig", tostring(s.customerCap) },
		{ "👨‍🍳 Mitarbeiter", string.format("%d (Theke %d · Produktion %d)", s.staff, s.servingStaff, s.extraStaff) },
		{ "🏭 Passives Einkommen", Config.formatMoney(s.passivePerSec) .. "/s" },
		{ "🧾 Verkäufe gesamt", tostring(state.sales) },
		{ "💰 Insgesamt verdient", Config.formatMoney(state.totalEarned) },
		{ "🏡 Grundstück", state.plotIndex and ("Nr. " .. state.plotIndex) or "–" },
		{ "💾 Speichern", state.saveEnabled and "aktiv" or "AUS (siehe Optionen)" },
	}
	for i, tile in tiles do
		local frame = new("Frame", { BackgroundColor3 = THEME.Card, LayoutOrder = i, ZIndex = 5, Parent = grid }, { corner(12), pad(8) })
		label({ Text = tile[1], TextSize = 14, TextColor3 = THEME.SubText, Size = UDim2.new(1, 0, 0, 20), ZIndex = 6, Parent = frame })
		label({ Text = tile[2], Font = TITLE_FONT, TextSize = 19, TextWrapped = true, Size = UDim2.new(1, 0, 1, -22), Position = UDim2.fromOffset(0, 22), ZIndex = 6, Parent = frame })
	end
	label({ Text = "Entwicklungsstufen", Font = TITLE_FONT, TextSize = 22, Size = UDim2.new(1, 0, 0, 34), LayoutOrder = 2, ZIndex = 5, Parent = overviewList })
	for stage = 1, 9 do
		local info = Config.Stages[stage]
		local have, total = 0, 0
		for _, item in Config.Items do
			if item.stage == stage then
				total += 1
				if ownedSet[item.id] then
					have += 1
				end
			end
		end
		local reached = s.stage >= stage
		local current = s.stage + 1 == stage
		local row = new("Frame", {
			Size = UDim2.new(1, 0, 0, 48),
			BackgroundColor3 = current and THEME.PanelLight or THEME.Card,
			LayoutOrder = 2 + stage,
			ZIndex = 5,
			Parent = overviewList,
		}, { corner(10) })
		if current then
			stroke(THEME.Gold, 2).Parent = row
		end
		label({ Text = (reached and "✅ " or (current and "➡ " or "⬜ ")) .. stage .. ". " .. info.name, Font = BOLD_FONT, TextSize = 17, Size = UDim2.new(0.6, 0, 1, 0), Position = UDim2.fromOffset(12, 0), ZIndex = 6, Parent = row })
		label({ Text = string.format("%d/%d gebaut", have, total), TextSize = 15, TextColor3 = THEME.SubText, TextXAlignment = Enum.TextXAlignment.Right, Size = UDim2.new(0.4, -24, 1, 0), Position = UDim2.new(0.6, 0, 0, 0), ZIndex = 6, Parent = row })
	end
end

-------------------------------------------------------------------------------
-- OPTIONEN
-------------------------------------------------------------------------------
local settingsPanel = createPanel("Settings", "⚙ Optionen")
local settingsList = scrollList(settingsPanel.body, UDim2.fromOffset(0, 0), UDim2.fromScale(1, 1))
local saveSettingsQueued = false

local function pushSettingsLocal()
	player:SetAttribute("KS_Popups", settings.Popups)
	player:SetAttribute("KS_DayNight", settings.DayNight)
	player:SetAttribute("KS_Arrow", settings.Arrow)
end

local function saveSettings()
	pushSettingsLocal()
	updateScale()
	if saveSettingsQueued then
		return
	end
	saveSettingsQueued = true
	task.delay(1, function()
		saveSettingsQueued = false
		request("SaveSettings", settings)
	end)
end

local function settingRow(order: number, text: string, build: (Frame) -> ())
	local row = new("Frame", { Size = UDim2.new(1, 0, 0, 64), BackgroundColor3 = THEME.Card, LayoutOrder = order, ZIndex = 5, Parent = settingsList }, { corner(12) })
	label({ Text = text, Font = BOLD_FONT, TextSize = 17, TextWrapped = true, Size = UDim2.new(1, -230, 1, 0), Position = UDim2.fromOffset(14, 0), ZIndex = 6, Parent = row })
	build(row)
end

function settingsPanel.refresh()
	clearList(settingsList)
	local order = 0
	local function toggle(key: string, text: string)
		order += 1
		settingRow(order, text, function(row)
			local on = settings[key] == true
			makeButton({
				Text = on and "AN" or "AUS",
				BackgroundColor3 = on and THEME.Green or THEME.Gray,
				Size = UDim2.fromOffset(120, 46),
				AnchorPoint = Vector2.new(1, 0.5),
				Position = UDim2.new(1, -12, 0.5, 0),
				ZIndex = 6,
				Parent = row,
			}, function()
				settings[key] = not settings[key]
				saveSettings()
				settingsPanel.refresh()
			end)
		end)
	end
	toggle("Popups", "💵 Geld-Anzeige bei Verkäufen")
	toggle("Arrow", "➡ Tutorial-Pfeil anzeigen")
	toggle("DayNight", "🌙 Tag-/Nacht-Wechsel")

	order += 1
	settingRow(order, string.format("🔎 UI-Größe (%d%%)", math.floor((settings.UIScale or 1) * 100 + 0.5)), function(row)
		for i, delta in { -0.1, 0.1 } do
			makeButton({
				Text = delta < 0 and "−" or "+",
				TextSize = 28,
				BackgroundColor3 = THEME.Blue,
				Size = UDim2.fromOffset(56, 46),
				AnchorPoint = Vector2.new(1, 0.5),
				Position = UDim2.new(1, -12 - (2 - i) * 64, 0.5, 0),
				ZIndex = 6,
				Parent = row,
			}, function()
				settings.UIScale = math.clamp((settings.UIScale or 1) + delta, 0.7, 1.4)
				saveSettings()
				settingsPanel.refresh()
			end)
		end
	end)

	order += 1
	settingRow(order, "🏠 Zu meinem Grundstück teleportieren", function(row)
		makeButton({ Text = "Los", BackgroundColor3 = THEME.Blue, Size = UDim2.fromOffset(120, 46), AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -12, 0.5, 0), ZIndex = 6, Parent = row }, function()
			local result = request("TeleportHome")
			if not result.ok and result.message then
				toast(result.message, "warning")
			end
		end)
	end)

	if tutorialStep and tutorialStep < 5 then
		order += 1
		settingRow(order, "🎓 Tutorial überspringen", function(row)
			makeButton({ Text = "Überspringen", TextSize = 16, BackgroundColor3 = THEME.Orange, Size = UDim2.fromOffset(150, 46), AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -12, 0.5, 0), ZIndex = 6, Parent = row }, function()
				request("Tutorial", { action = "skip" })
				closePanels()
			end)
		end)
	end

	order += 1
	local saveText
	if not state then
		saveText = "💾 Status wird geladen …"
	elseif state.saveEnabled then
		saveText = "💾 Speichern aktiv (automatisch alle 2 Minuten und beim Verlassen)"
	else
		saveText = "⚠ Speichern ist in dieser Sitzung AUS (" .. tostring(state.saveStatus) .. "). Dein Fortschritt geht beim Verlassen verloren."
	end
	local info = new("Frame", { Size = UDim2.new(1, 0, 0, 70), BackgroundColor3 = THEME.PanelLight, LayoutOrder = order, ZIndex = 5, Parent = settingsList }, { corner(12), pad(10) })
	label({ Text = saveText, TextWrapped = true, TextSize = 15, Size = UDim2.fromScale(1, 1), ZIndex = 6, Parent = info })
end

-------------------------------------------------------------------------------
-- Menue-Knoepfe (links)
-------------------------------------------------------------------------------
local menu = new("Frame", {
	Name = "Menu",
	AnchorPoint = Vector2.new(0, 0.5),
	Position = UDim2.new(0, 10, 0.45, 0),
	Size = UDim2.fromOffset(84, 5 * 84),
	BackgroundTransparency = 1,
	Parent = gui,
}, {
	new("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }),
})
addScale(menu)

local menuButtons = {}
local function menuButton(order: number, icon: string, caption: string, color: Color3, onClick: () -> ())
	local button = makeButton({ BackgroundColor3 = color, Size = UDim2.fromOffset(84, 76), LayoutOrder = order, Parent = menu }, onClick)
	stroke(Color3.fromRGB(255, 255, 255), 2).Parent = button
	label({ Text = icon, TextSize = 32, TextXAlignment = Enum.TextXAlignment.Center, Size = UDim2.new(1, 0, 0, 46), Position = UDim2.fromOffset(0, 4), Parent = button })
	label({ Text = caption, Font = BOLD_FONT, TextSize = 13, TextXAlignment = Enum.TextXAlignment.Center, Size = UDim2.new(1, 0, 0, 20), Position = UDim2.fromOffset(0, 50), Parent = button })
	menuButtons[caption] = button
	return button
end
menuButton(1, "🛒", "Shop", THEME.Red, function()
	openPanel("Shop")
end)
menuButton(2, "⬆️", "Upgrades", THEME.Green, function()
	openPanel("Upgrades")
end)
menuButton(3, "📊", "Übersicht", THEME.Blue, function()
	openPanel("Overview")
end)
menuButton(4, "🏠", "Heim", THEME.Orange, function()
	local result = request("TeleportHome")
	if not result.ok and result.message then
		toast(result.message, "warning")
	end
end)
menuButton(5, "⚙️", "Optionen", THEME.Gray, function()
	openPanel("Settings")
end)

-------------------------------------------------------------------------------
-- TUTORIAL
-------------------------------------------------------------------------------
local TUTORIAL_TEXT = {
	[1] = "Folge dem Pfeil zu deinem eigenen Grundstück!",
	[2] = "Stell dich auf den grünen Baupunkt oder halte „Bauen“ gedrückt, um deinen ersten Dönerstand zu bauen.",
	[3] = "Ein Kunde kommt! Halte an der Theke „Döner verkaufen“ gedrückt, sobald er bestellt.",
	[4] = "Super! Kaufe jetzt dein erstes Upgrade: im 🛒 Shop oder im ⬆ Upgrade-Menü.",
}

local banner = new("Frame", {
	Name = "TutorialBanner",
	AnchorPoint = Vector2.new(0.5, 1),
	Position = UDim2.new(0.5, 0, 1, -16),
	Size = UDim2.fromOffset(560, 86),
	BackgroundColor3 = THEME.Panel,
	BackgroundTransparency = 0.05,
	Visible = false,
	Parent = gui,
}, { corner(16), stroke(THEME.Gold, 3) })
addScale(banner)
local bannerStep = label({ Text = "1/4", Font = TITLE_FONT, TextSize = 22, TextColor3 = THEME.Gold, TextXAlignment = Enum.TextXAlignment.Center, Size = UDim2.fromOffset(70, 86), Parent = banner })
local bannerText = label({ Text = "", Font = BOLD_FONT, TextSize = 17, TextWrapped = true, Size = UDim2.new(1, -90, 0, 56), Position = UDim2.fromOffset(74, 4), Parent = banner })
local bannerDistance = label({ Text = "", TextSize = 14, TextColor3 = THEME.SubText, Size = UDim2.new(1, -90, 0, 22), Position = UDim2.fromOffset(74, 60), Parent = banner })

local function modal(title: string, text: string, buttons: { { text: string, color: Color3, onClick: () -> () } })
	local root = new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(560, 300),
		BackgroundColor3 = THEME.Panel,
		ZIndex = 20,
		Parent = gui,
	}, { corner(22), stroke(THEME.Gold, 4) })
	addScale(root).Scale = currentScale
	label({ Text = title, Font = TITLE_FONT, TextSize = 30, TextColor3 = THEME.Gold, TextXAlignment = Enum.TextXAlignment.Center, TextWrapped = true, Size = UDim2.new(1, -40, 0, 70), Position = UDim2.fromOffset(20, 14), ZIndex = 21, Parent = root })
	label({ Text = text, TextSize = 19, TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Center, TextYAlignment = Enum.TextYAlignment.Top, Size = UDim2.new(1, -60, 0, 120), Position = UDim2.fromOffset(30, 86), ZIndex = 21, Parent = root })
	local count = #buttons
	for i, spec in buttons do
		local width = count == 1 and 260 or 220
		local x = count == 1 and 0.5 or (i == 1 and 0.28 or 0.72)
		makeButton({
			Text = spec.text,
			TextSize = 22,
			BackgroundColor3 = spec.color,
			AnchorPoint = Vector2.new(0.5, 1),
			Position = UDim2.new(x, 0, 1, -20),
			Size = UDim2.fromOffset(width, 60),
			ZIndex = 21,
			Parent = root,
		}, function()
			root:Destroy()
			spec.onClick()
		end)
	end
	return root
end

local welcomeShown = false
local completionShown = false
local previousStep = nil
local arrowModel: Model? = nil
local marker: Model? = nil

local function destroyArrow()
	if arrowModel then
		arrowModel:Destroy()
		arrowModel = nil
	end
	if marker then
		marker:Destroy()
		marker = nil
	end
end

-- 3D-Pfeil aus drei Winkeln ("Chevrons"), nur lokal sichtbar
local function buildArrow(): Model
	local model = Instance.new("Model")
	model.Name = "KebabTutorialArrow"
	for i = 0, 2 do
		for _, side in { -1, 1 } do
			local part = Instance.new("Part")
			part.Name = "Chevron"
			part.Anchored = true
			part.CanCollide = false
			part.CanQuery = false
			part.CanTouch = false
			part.CastShadow = false
			part.Material = Enum.Material.Neon
			part.Color = THEME.Gold
			part.Size = Vector3.new(0.45, 0.3, 2.2)
			part:SetAttribute("Index", i)
			part:SetAttribute("Side", side)
			part.Parent = model
		end
	end
	model.Parent = Workspace
	return model
end

local function buildMarker(position: Vector3): Model
	local model = Instance.new("Model")
	model.Name = "KebabTutorialMarker"
	local ring = Instance.new("Part")
	ring.Name = "Ring"
	ring.Shape = Enum.PartType.Cylinder
	ring.Anchored = true
	ring.CanCollide = false
	ring.CanQuery = false
	ring.CanTouch = false
	ring.Material = Enum.Material.Neon
	ring.Color = THEME.Gold
	ring.Transparency = 0.45
	ring.Size = Vector3.new(0.3, 12, 12)
	ring.CFrame = CFrame.new(position - Vector3.new(0, 0.6, 0)) * CFrame.Angles(0, 0, math.rad(90))
	ring.Parent = model
	local beamPart = Instance.new("Part")
	beamPart.Name = "Beacon"
	beamPart.Anchored = true
	beamPart.CanCollide = false
	beamPart.CanQuery = false
	beamPart.CanTouch = false
	beamPart.Material = Enum.Material.Neon
	beamPart.Color = THEME.Gold
	beamPart.Transparency = 0.6
	beamPart.Size = Vector3.new(1.2, 60, 1.2)
	beamPart.CFrame = CFrame.new(position + Vector3.new(0, 30, 0))
	beamPart.Parent = model
	local billboard = new("BillboardGui", {
		Size = UDim2.fromOffset(220, 60),
		StudsOffset = Vector3.new(0, 7, 0),
		AlwaysOnTop = true,
		LightInfluence = 0,
		Parent = ring,
	})
	label({ Text = "⬇ HIER ⬇", Font = TITLE_FONT, TextSize = 30, TextColor3 = THEME.Gold, TextStrokeTransparency = 0.3, TextXAlignment = Enum.TextXAlignment.Center, Size = UDim2.fromScale(1, 1), Parent = billboard })
	model.Parent = Workspace
	return model
end

local function updateTutorialUI()
	local step = tutorialStep
	if step == nil then
		return
	end
	if step == 0 and not welcomeShown then
		welcomeShown = true
		modal("Willkommen bei Build a Kebab Empire! 🥙", "Hier baust du dein eigenes Dönerimperium auf – vom kleinen Stand bis zur riesigen Fabrik. Lass uns mit deinem ersten Dönerstand beginnen!", {
			{ text = "Überspringen", color = THEME.Gray, onClick = function()
				request("Tutorial", { action = "skip" })
			end },
			{ text = "Los geht's!", color = THEME.Green, onClick = function()
				request("Tutorial", { action = "continue" })
			end },
		})
	end
	if step >= 1 and step <= 4 then
		banner.Visible = true
		bannerStep.Text = step .. "/4"
		bannerText.Text = TUTORIAL_TEXT[step]
	else
		banner.Visible = false
	end
	if step == 5 and previousStep == 4 and not completionShown then
		completionShown = true
		modal("🎉 Tutorial abgeschlossen!", "Du kennst jetzt die Grundlagen. Verdiene Geld, kaufe neue Gebäude und Maschinen, stelle Mitarbeiter ein – und baue dein Dönerimperium bis zur Fabrik und Unternehmenszentrale aus!", {
			{ text = "Weiter", color = THEME.Green, onClick = function() end },
		})
	end
	previousStep = step
	destroyArrow()
	if tutorialTarget and settings.Arrow ~= false and step >= 1 and step <= 3 then
		arrowModel = buildArrow()
		marker = buildMarker(tutorialTarget)
	end
end

-- Pfeil jede Frame zum Ziel ausrichten
RunService.RenderStepped:Connect(function()
	local target = tutorialTarget
	if not arrowModel or not target then
		return
	end
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then
		return
	end
	local flat = Vector3.new(target.X - root.Position.X, 0, target.Z - root.Position.Z)
	local distance = flat.Magnitude
	bannerDistance.Text = distance > 8 and string.format("Noch %d m", math.floor(distance / 3.5 + 0.5)) or "Du bist da!"
	local visible = distance > 14
	local direction = distance > 0.1 and flat.Unit or Vector3.new(0, 0, -1)
	local bob = math.sin(os.clock() * 4) * 0.35
	local base = root.Position + direction * 6 + Vector3.new(0, 1.2 + bob, 0)
	local facing = CFrame.lookAt(base, base + direction)
	for _, part in arrowModel:GetChildren() do
		if part:IsA("BasePart") then
			local i = part:GetAttribute("Index") :: number
			local side = part:GetAttribute("Side") :: number
			-- Ein Chevron ">" zeigt nach vorne (lokal -Z)
			local tip = Vector3.new(0, 0, -1.0 - i * 1.4)
			local back = Vector3.new(side * 1.1, 0, -i * 1.4 + 0.2)
			local mid = (tip + back) / 2
			local cf = facing * CFrame.lookAt(mid, tip)
			part.CFrame = cf
			part.Transparency = visible and (0.05 + 0.25 * ((os.clock() * 2 + i * 0.33) % 1)) or 1
		end
	end
	if marker then
		local ring = marker:FindFirstChild("Ring") :: BasePart?
		if ring then
			ring.CFrame = CFrame.new(target - Vector3.new(0, 0.6, 0)) * CFrame.Angles(0, os.clock() * 1.5, math.rad(90))
		end
	end
end)

-------------------------------------------------------------------------------
-- Status vom Server anwenden
-------------------------------------------------------------------------------
local displayedMoney = 0
local moneyTweenValue = new("NumberValue", { Value = 0 })
moneyTweenValue:GetPropertyChangedSignal("Value"):Connect(function()
	moneyLabel.Text = Config.formatMoney(moneyTweenValue.Value)
end)

local function updateMoney(newMoney: number)
	local diff = newMoney - displayedMoney
	displayedMoney = newMoney
	if math.abs(diff) < 1 then
		moneyTweenValue.Value = newMoney
		return
	end
	tween(moneyTweenValue, 0.35, { Value = newMoney })
	if diff > 0 then
		moneyLabel.TextColor3 = Color3.fromRGB(190, 255, 170)
		tween(moneyLabel, 0.5, { TextColor3 = THEME.Money })
	end
	-- Anzeigen, die vom Geld abhaengen, aktualisieren
	if state and state.ready then
		local goal = Config.nextGoal(ownedSet)
		if goal then
			goalBar.Size = UDim2.fromScale(math.clamp(newMoney / goal.price, 0, 1), 1)
		end
	end
end

local lastPanelRefresh = 0
local function refreshOpenPanelSoon()
	if not openPanelName then
		return
	end
	if os.clock() - lastPanelRefresh < 0.6 then
		return
	end
	lastPanelRefresh = os.clock()
	local panel = panels[openPanelName]
	if panel and panel.refresh and openPanelName ~= "Settings" then
		panel.refresh()
	end
end

local function applyState(newState)
	if type(newState) ~= "table" or not newState.ready then
		return
	end
	state = newState
	ownedSet = {}
	for _, id in newState.owned do
		ownedSet[id] = true
	end
	passSet = {}
	for _, key in newState.passes do
		passSet[key] = true
	end
	if type(newState.settings) == "table" then
		for key, value in newState.settings do
			settings[key] = value
		end
		pushSettingsLocal()
		updateScale()
	end
	local s = newState.stats
	local stage = Config.Stages[s.stage]
	stageLabel.Text = string.format("⭐ Stufe %d · %s", s.stage, stage and stage.name or "")
	staffLabel.Text = "👨‍🍳 " .. s.staff
	incomeLabel.Text = "+" .. Config.formatMoney(s.estimatedIncome) .. "/s"
	local goal = Config.nextGoal(ownedSet)
	if goal then
		goalLabel.Text = string.format("Nächstes Ziel: %s %s (%s)", ITEM_ICONS[goal.id] or "", goal.name, Config.formatMoney(goal.price))
	else
		goalLabel.Text = "🏆 Alles gebaut! Verbessere deine Upgrades."
	end
	updateMoney(newState.money)
	if goal then
		goalBar.Size = UDim2.fromScale(math.clamp(newState.money / goal.price, 0, 1), 1)
	else
		goalBar.Size = UDim2.fromScale(1, 1)
	end
	if tutorialStep == nil then
		-- Falls das Tutorial-Event vor dem Start dieses Scripts kam
		tutorialStep = newState.tutorialStep
		tutorialTarget = typeof(newState.tutorialTarget) == "Vector3" and newState.tutorialTarget or nil
		updateTutorialUI()
	end
	lastPanelRefresh = 0
	refreshOpenPanelSoon()
end

StateEvent.OnClientEvent:Connect(applyState)

NotifyEvent.OnClientEvent:Connect(function(payload)
	if type(payload) == "table" and type(payload.text) == "string" then
		toast(payload.text, payload.kind)
	end
end)

TutorialEvent.OnClientEvent:Connect(function(payload)
	if type(payload) ~= "table" then
		return
	end
	tutorialStep = payload.step
	tutorialTarget = typeof(payload.target) == "Vector3" and payload.target or nil
	updateTutorialUI()
	if openPanelName == "Settings" then
		settingsPanel.refresh()
	end
end)

player:GetAttributeChangedSignal("Money"):Connect(function()
	local money = player:GetAttribute("Money")
	if type(money) == "number" then
		updateMoney(money)
		refreshOpenPanelSoon()
	end
end)

-- Shop-Terminals im Kaufzentrum oeffnen das Shop-Menue mit der passenden Kategorie
game:GetService("ProximityPromptService").PromptTriggered:Connect(function(prompt)
	local tab = prompt:GetAttribute("OpenShopTab")
	if type(tab) == "string" then
		shopTab = tab
		openPanelName = nil
		openPanel("Shop")
	end
end)

-- Skalierung bei Bildschirmaenderung (Drehen, Fenstergroesse)
local function watchCamera()
	local camera = Workspace.CurrentCamera
	if camera then
		camera:GetPropertyChangedSignal("ViewportSize"):Connect(updateScale)
	end
	updateScale()
end
Workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(watchCamera)
watchCamera()

-- Erster Status (falls das Event vor dem Start dieses Scripts kam)
task.spawn(function()
	for _ = 1, 30 do
		local result = request("GetState")
		if result.ok and result.state and result.state.ready then
			applyState(result.state)
			break
		end
		task.wait(1)
	end
end)
