--[[
	KebabClient  (LocalScript)
	Ort: StarterPlayer > StarterPlayerScripts > KebabClient
	Benoetigt im selben Ordner: KebabUIKit, KebabPanels, KebabHatch, KebabFX, KebabEarnerBoards (ModuleScripts)

	Hauptoberflaeche (bewusst aufgeraeumt):
	  * HUD oben: Geld (Zaehl-Animation), Einkommen pro Sekunde, Level
	  * Kacheln links (Shop, Pets, Rebirth, Bonus) und rechts (Aufgaben, Optionen)
	  * unten: naechster Kauf mit Fortschritt und Wegweiser zum Feld
	  * Anzeigen ueber den Geschaefts-Stationen (KebabEarnerBoards)
	  * Meldungen und grosse Banner (Bau, Stufe, Geldziele) mit Konfetti
	  * Tutorial: kompakte Begruessung, Schritt-Leiste mit Fortschrittspunkten,
	    3D-Pfeil + Markierung, "Hinbringen", Hilfe-Hinweise bei Stillstand
	  * Teleport mit Bildschirm-Blende (Heim / Markt)
	Alles skaliert fuer iPad, Handy und PC. Jede Aktion prueft der Server.
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")
local Kit = require(script.Parent:WaitForChild("KebabUIKit"))
local Panels = require(script.Parent:WaitForChild("KebabPanels"))
local Hatch = require(script.Parent:WaitForChild("KebabHatch"))
local FX = require(script.Parent:WaitForChild("KebabFX"))
local EarnerBoards = require(script.Parent:WaitForChild("KebabEarnerBoards"))
local EggStand = require(script.Parent:WaitForChild("KebabEggStand"))
local Config = require(ReplicatedStorage:WaitForChild("KebabConfig"))
local remotes = ReplicatedStorage:WaitForChild("KebabRemotes")
local Request = remotes:WaitForChild("Request") :: RemoteFunction

local T = Kit.Theme
local new, label = Kit.new, Kit.label

-------------------------------------------------------------------------------
-- Zustand
-------------------------------------------------------------------------------
local state = nil
local quests = nil
local owned = {}
local passSet = {}
local settings = { Popups = true, Arrow = true, DayNight = true, ShowPets = true, ReduceFX = false, Sounds = true, RareAnnounce = true, UIScale = 1 }
local tutorialStep: number? = nil
local dailyReadyAt = math.huge -- os.clock(), ab dem der naechste Tagesbonus frei ist
local dailyReminded = false
local tutorialTarget: Vector3? = nil
local lastTutorialTarget: Vector3? = nil
local navTarget: { position: Vector3, itemId: string?, started: number }? = nil

local function request(action: string, payload: { [string]: any }?)
	local ok, result = pcall(function()
		return Request:InvokeServer(action, payload)
	end)
	if not ok or type(result) ~= "table" then
		return { ok = false, message = "Keine Verbindung zum Server." }
	end
	return result
end

local function money(): number
	return (player:GetAttribute("Money") :: number?) or (state and state.money) or 0
end

local function tutorialActive(): boolean
	return tutorialStep ~= nil and tutorialStep < 5
end

-------------------------------------------------------------------------------
-- ScreenGui
-------------------------------------------------------------------------------
local gui = new("ScreenGui", {
	Name = "KebabUI",
	ResetOnSpawn = false,
	ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets,
	Parent = playerGui,
})

-------------------------------------------------------------------------------
-- Meldungen (Toasts)
-------------------------------------------------------------------------------
local toastHolder = new("Frame", {
	Name = "Toasts",
	AnchorPoint = Vector2.new(0.5, 0),
	Position = UDim2.new(0.5, 0, 0, 200),
	Size = UDim2.fromOffset(500, 300),
	BackgroundTransparency = 1,
	ZIndex = 30,
	Parent = gui,
}, { new("UIListLayout", { Padding = UDim.new(0, 8), HorizontalAlignment = Enum.HorizontalAlignment.Center, SortOrder = Enum.SortOrder.LayoutOrder }) })
Kit.addScale(toastHolder)
Kit.onScale(function(s)
	toastHolder.Position = UDim2.new(0.5, 0, 0, 10 + 84 * s)
end)

local KIND = {
	success = { color = T.Green, icon = "✅" },
	purchase = { color = T.Green, icon = "✅" },
	error = { color = T.Red, icon = "⛔" },
	warning = { color = T.Orange, icon = "⚠️" },
	money = { color = Color3.fromRGB(205, 160, 30), icon = "💰" },
	stage = { color = T.Purple, icon = "🎉" },
	level = { color = T.Purple, icon = "⭐" },
	quest = { color = T.Gold, icon = "📜" },
	info = { color = T.Blue, icon = "ℹ️" },
	hint = { color = T.Teal, icon = "💡" },
	legendary = { color = Color3.fromRGB(255, 195, 40), icon = "🌟" },
	epic = { color = Color3.fromRGB(185, 90, 245), icon = "💜" },
}
local toastOrder = 0
local function toast(text: string, kind: string?)
	toastOrder += 1
	local style = KIND[kind or "info"] or KIND.info
	local frame = new("Frame", {
		Name = if kind == "hint" then "Hint" else "Toast",
		Size = UDim2.fromOffset(500, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundColor3 = style.color,
		LayoutOrder = toastOrder,
		Parent = toastHolder,
	}, { Kit.corner(16), Kit.outline(3), Kit.gradient(Kit.lighten(style.color, 0.1), Kit.darken(style.color, 0.25)), new("UIPadding", { PaddingTop = UDim.new(0, 10), PaddingBottom = UDim.new(0, 10), PaddingLeft = UDim.new(0, 58), PaddingRight = UDim.new(0, 14) }) })
	local icon = Kit.iconCircle(frame, style.icon, Kit.lighten(style.color, 0.35), 38, UDim2.new(0, -48, 0, -3))
	local textLabel = label({ Text = text, Font = Kit.BoldFont, TextSize = 19, TextWrapped = true, AutomaticSize = Enum.AutomaticSize.Y, Size = UDim2.new(1, 0, 0, 20), Parent = frame })
	local frames = {}
	for _, child in toastHolder:GetChildren() do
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
	task.delay(if kind == "warning" or kind == "hint" then 8 else 4, function()
		if frame.Parent then
			Kit.tween(frame, 0.3, { BackgroundTransparency = 1 })
			Kit.tween(textLabel, 0.3, { TextTransparency = 1 })
			Kit.tween(icon, 0.3, { BackgroundTransparency = 1 })
			task.wait(0.32)
			frame:Destroy()
		end
	end)
end

-------------------------------------------------------------------------------
-- HUD: eine kompakte Leiste ganz oben – Heim | Geld + Einkommen | Level | Markt.
-- Bewusst schlicht; Heim und Markt sind immer mit einem Tipp erreichbar.
-------------------------------------------------------------------------------
local HUD_HEIGHT = 54
local hud = new("Frame", { Name = "HUD", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 4), Size = UDim2.fromOffset(590, HUD_HEIGHT + 6), BackgroundTransparency = 1, Parent = gui }, {
	new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Center, VerticalAlignment = Enum.VerticalAlignment.Top, Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }),
})
Kit.addScale(hud)

local moneyPill = new("Frame", { Name = "MoneyPill", Size = UDim2.fromOffset(300, HUD_HEIGHT), BackgroundColor3 = T.Panel, LayoutOrder = 2, Parent = hud }, {
	Kit.corner(20), Kit.outline(4), Kit.gradient(T.PanelTop, T.Panel),
})
local coin = Kit.iconCircle(moneyPill, "💰", Color3.fromRGB(255, 200, 40), 42, UDim2.fromOffset(6, 6))
local moneyLabel = label({ Name = "Money", Text = "$0", Font = Kit.TitleFont, TextSize = 34, TextColor3 = T.Money, Outline = 3, Size = UDim2.new(1, -150, 1, 0), Position = UDim2.fromOffset(54, 0), Parent = moneyPill })
local incomeLabel = label({ Name = "Income", Text = "+$0/s", Font = Kit.BoldFont, TextSize = 17, TextColor3 = Color3.fromRGB(255, 240, 140), TextXAlignment = Enum.TextXAlignment.Right, Size = UDim2.fromOffset(92, HUD_HEIGHT), Position = UDim2.new(1, -100, 0, 0), Parent = moneyPill })
local floatHolder = new("Frame", { Size = UDim2.fromOffset(200, 40), Position = UDim2.new(0, 54, 1, -6), BackgroundTransparency = 1, Parent = moneyPill })

local levelPill = new("Frame", { Name = "LevelPill", Size = UDim2.fromOffset(150, HUD_HEIGHT), BackgroundColor3 = T.Purple, LayoutOrder = 3, Parent = hud }, { Kit.corner(20), Kit.outline(4), Kit.gradient(Kit.lighten(T.Purple, 0.15), Kit.darken(T.Purple, 0.2)) })
local levelLabel = label({ Text = "⭐ Lv 1", Font = Kit.TitleFont, TextSize = 19, TextXAlignment = Enum.TextXAlignment.Center, Size = UDim2.new(1, 0, 0, 28), Position = UDim2.fromOffset(0, 3), Parent = levelPill })
local _, setXP = Kit.progressBar(levelPill, UDim2.fromOffset(14, 32), UDim2.new(1, -28, 0, 13), T.Gold)

-- Naechster Kauf (unten in der Mitte): Symbol, Name, Preis-Fortschritt, Wegweiser
local nextPill = new("Frame", { Name = "NextPurchase", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -14), Size = UDim2.fromOffset(440, 70), BackgroundColor3 = T.Panel, Visible = false, Parent = gui }, {
	Kit.corner(18), Kit.outline(4), Kit.gradient(T.PanelTop, T.Panel),
})
Kit.addScale(nextPill)
local nextIcon = Kit.iconCircle(nextPill, "🛒", Color3.fromRGB(235, 238, 248), 50, UDim2.fromOffset(10, 10))
local nextIconLabel = nextIcon:FindFirstChildOfClass("TextLabel") :: TextLabel
local nextTitle = label({ Name = "NextTitle", Text = "", Font = Kit.TitleFont, TextSize = 19, TextTruncate = Enum.TextTruncate.AtEnd, Size = UDim2.new(1, -140, 0, 26), Position = UDim2.fromOffset(70, 6), Parent = nextPill })
local _, setNextProgress = Kit.progressBar(nextPill, UDim2.fromOffset(70, 38), UDim2.new(1, -140, 0, 20), T.Green)
local navFace, navControl = Kit.button({ Name = "NavButton", Text = "📍", TextSize = 24, Color = T.Blue, AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -10, 0.5, -2), Size = UDim2.fromOffset(54, 52), Parent = nextPill }, function() end)

-------------------------------------------------------------------------------
-- Panels
-------------------------------------------------------------------------------
local panels

-- Ist gerade ein Fenster offen (Menue, Ei-Oeffnung, Offline-Fenster)?
-- Dann warten Banner und Hinweise, damit nichts das Fenster verdeckt.
local function windowOpen(): boolean
	if gui:FindFirstChild("OfflinePopup") or Hatch.isOpen() then
		return true
	end
	for _, panel in panels or {} do
		if panel.root.Visible then
			return true
		end
	end
	return false
end
local openName: string? = nil

local function closePanels()
	if panels then
		for _, panel in panels do
			if panel.root.Visible and panel.onClose then
				panel.onClose()
			end
			panel.root.Visible = false
		end
	end
	openName = nil
end

local function openPanel(name: string, opts: { [string]: any }?)
	-- Tipps verschwinden, wenn ein Fenster aufgeht (sie wuerden es verdecken)
	for _, child in toastHolder:GetChildren() do
		if child.Name == "Hint" then
			child:Destroy()
		end
	end
	if openName == name and not opts then
		closePanels()
		return
	end
	closePanels()
	local panel = panels[name]
	if not panel then
		return
	end
	panel.root.Visible = true
	openName = name
	panel.refresh(opts)
	local uiScale = panel.root:FindFirstChildOfClass("UIScale")
	if uiScale then
		uiScale.Scale = Kit.scale * 0.9
		Kit.tween(uiScale, 0.2, { Scale = Kit.scale }, Enum.EasingStyle.Back)
	end
	FX.sound("click")
end

local function ownedSet()
	return owned
end

local saveQueued = false
local function pushSettingsLocal()
	player:SetAttribute("KS_Popups", settings.Popups ~= false)
	player:SetAttribute("KS_DayNight", settings.DayNight ~= false)
	player:SetAttribute("KS_Arrow", settings.Arrow ~= false)
	player:SetAttribute("KS_ShowPets", settings.ShowPets ~= false)
	player:SetAttribute("KS_ReduceFX", settings.ReduceFX == true)
	player:SetAttribute("KS_Sounds", settings.Sounds ~= false)
	Kit.userScale = settings.UIScale or 1
	Kit.updateScale()
end
local function saveSettings()
	pushSettingsLocal()
	if saveQueued then
		return
	end
	saveQueued = true
	task.delay(1, function()
		saveQueued = false
		request("SaveSettings", settings)
	end)
end

-- Empfohlener Kauf (Tutorial-Schritt 4 bzw. Wegweiser): wird im Shop hervorgehoben
local function recommendedItem(): string?
	if tutorialStep == 4 then
		local goal = Config.nextGoal(owned)
		return goal and goal.id or nil
	end
	return navTarget and navTarget.itemId or nil
end

local ctx = {
	gui = gui,
	player = player,
	Config = Config,
	request = request,
	toast = toast,
	openPanel = openPanel,
	closePanels = closePanels,
	getState = function()
		return state
	end,
	getQuests = function()
		return quests
	end,
	ownedSet = ownedSet,
	money = money,
	settings = settings,
	saveSettings = saveSettings,
	tutorialStep = function()
		return tutorialStep
	end,
	-- Tagesbonus: verfuegbar laut Server oder Countdown abgelaufen (Server prueft beim Abholen)
	dailyAvailable = function()
		local daily = state and state.daily
		return daily ~= nil and (daily.available or os.clock() >= dailyReadyAt)
	end,
	dailyNextIn = function()
		return math.max(0, dailyReadyAt - os.clock())
	end,
	recommended = recommendedItem,
	-- Belohnung abgeholt: Muenzen fliegen von der Karte zur Geldanzeige
	onReward = function(fromObject: GuiObject?)
		local from = fromObject and FX.guiCenter(fromObject) or nil
		FX.flyCoins(from, 8)
		FX.confetti(24)
		FX.sound("reward")
	end,
	windowOpen = windowOpen,
}
panels = Panels.build(ctx)
Hatch.init({
	gui = gui,
	settings = function()
		return settings
	end,
	onLegendary = function(pet)
		toast("🌟 LEGENDÄR! Du hast " .. pet.name .. " gezogen – eine Chance von 0,1 %!", "legendary")
	end,
})
FX.attachGui(gui, { money = moneyPill, level = levelPill })
-- Anzeigen ueber den Geschaefts-Stationen
EarnerBoards.init(ctx)
-- Ei-Staende am Brunnen: Karte mit Pets (unbekannte schwarz), E/R/T, Auto-Delete
EggStand.init(ctx)

-------------------------------------------------------------------------------
-- Teleport mit Blende (Heim / Markt / Tutorial-Ziel)
-------------------------------------------------------------------------------
local teleporting = false
local function teleport(action: string, payload: { [string]: any }?): boolean
	if teleporting then
		return false
	end
	teleporting = true
	closePanels()
	FX.fade(true, 0.22)
	local result = request(action, payload)
	task.wait(0.12)
	FX.fade(false, 0.35)
	teleporting = false
	if not result.ok then
		if result.message then
			toast(result.message, "warning")
		end
		return false
	end
	FX.sound("teleport")
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if root and root:IsA("BasePart") then
		FX.beam(root.Position - Vector3.new(0, 3, 0), Color3.fromRGB(150, 220, 255), 18, 0.8)
		FX.ring(root.Position - Vector3.new(0, 2.8, 0), Color3.fromRGB(150, 220, 255), 6, 0.5)
	end
	return true
end

ctx.teleport = teleport

-- Heim / Markt direkt in der oberen Leiste (links und rechts vom Geld)
local function travelButton(name: string, order: number, icon: string, caption: string, color: Color3, action: string)
	local face = Kit.button({ Name = name, Color = color, Size = UDim2.fromOffset(58, HUD_HEIGHT), Radius = 18, LayoutOrder = order, Parent = hud }, function()
		teleport(action)
	end)
	label({ Text = icon, TextSize = 24, TextXAlignment = Enum.TextXAlignment.Center, Size = UDim2.new(1, 0, 0, 28), Position = UDim2.fromOffset(0, 1), Outline = false, Parent = face })
	label({ Text = caption, Font = Kit.TitleFont, TextSize = 12, Outline = 2, TextXAlignment = Enum.TextXAlignment.Center, Size = UDim2.new(1, 0, 0, 14), Position = UDim2.fromOffset(0, 29), Parent = face })
	face.Text = ""
	return face
end
travelButton("HomeButton", 1, "🏠", "Heim", T.Green, "TeleportHome")
travelButton("MarketButton", 4, "🎪", "Markt", T.Pink, "TeleportMarket")

-------------------------------------------------------------------------------
-- Menue-Kacheln: links 2 x 2 (Shop, Pets, Rebirth, Bonus), rechts 2 kleine
-------------------------------------------------------------------------------
local function menuGrid(name: string, anchor: Vector2, position: UDim2, columns: number, rows: number)
	local frame = new("Frame", {
		Name = name,
		AnchorPoint = anchor,
		Position = position,
		Size = UDim2.fromOffset(columns * 86 + (columns - 1) * 8, rows * 84 + (rows - 1) * 8),
		BackgroundTransparency = 1,
		Parent = gui,
	}, { new("UIGridLayout", { CellSize = UDim2.fromOffset(86, 84), CellPadding = UDim2.fromOffset(8, 8), SortOrder = Enum.SortOrder.LayoutOrder }) })
	Kit.addScale(frame)
	return frame
end
local leftMenu = menuGrid("MenuLeft", Vector2.new(0, 0.5), UDim2.new(0, 10, 0.5, 0), 2, 2)
local rightMenu = menuGrid("MenuRight", Vector2.new(1, 0.5), UDim2.new(1, -10, 0.5, 0), 1, 2)

local badges = {}
local menuFaces = {}
local function menuButton(parent: Instance, order: number, icon: string, caption: string, color: Color3, onClick: () -> ())
	-- quadratische Kachel: grosses Symbol, Name mit dicker Kontur darunter
	local button = Kit.button({ Name = caption, Color = color, Size = UDim2.fromOffset(86, 84), Radius = 16, LayoutOrder = order, Parent = parent }, onClick)
	label({ Text = icon, TextSize = 38, TextXAlignment = Enum.TextXAlignment.Center, Size = UDim2.new(1, 0, 0, 48), Position = UDim2.fromOffset(0, 2), Outline = false, Parent = button })
	label({ Text = caption, Font = Kit.TitleFont, TextSize = 17, Outline = 2.5, TextXAlignment = Enum.TextXAlignment.Center, Size = UDim2.new(1, 0, 0, 22), Position = UDim2.fromOffset(0, 50), Parent = button })
	local badge = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(1, -6, 0, 6), Size = UDim2.fromOffset(28, 28), BackgroundColor3 = T.Red, Visible = false, ZIndex = 5, Parent = button }, {
		Kit.corner(14), Kit.outline(2.5),
	})
	local badgeText = label({ Text = "0", Font = Kit.TitleFont, TextSize = 16, TextXAlignment = Enum.TextXAlignment.Center, Size = UDim2.fromScale(1, 1), ZIndex = 6, Parent = badge })
	badges[caption] = function(count: number)
		badge.Visible = count > 0
		badgeText.Text = if count > 0 then tostring(count) else ""
	end
	menuFaces[caption] = button
	return button
end
menuButton(leftMenu, 1, "🛒", "Shop", T.Red, function()
	openPanel("Robux")
end)
menuButton(leftMenu, 2, "🐾", "Pets", T.Blue, function()
	openPanel("Pets")
end)
menuButton(leftMenu, 3, "🔁", "Rebirth", T.Purple, function()
	openPanel("Rebirth")
end)
menuButton(leftMenu, 4, "🎁", "Bonus", T.Orange, function()
	openPanel("Daily")
end)
menuButton(rightMenu, 1, "📜", "Aufgaben", T.Teal, function()
	openPanel("Quests")
end)
menuButton(rightMenu, 2, "⚙️", "Optionen", T.Gray, function()
	openPanel("Settings")
end)

-------------------------------------------------------------------------------
-- 3D-Pfeil + Zielmarkierung (Tutorial und Wegweiser), nur lokal sichtbar
-------------------------------------------------------------------------------
local arrowModel: Model? = nil
local marker: Model? = nil
local markerFor: Vector3? = nil

local function destroyArrow()
	if arrowModel then
		arrowModel:Destroy()
		arrowModel = nil
	end
	if marker then
		marker:Destroy()
		marker = nil
	end
	markerFor = nil
end

local function localPart(name: string, size: Vector3, color: Color3, transparency: number): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Material = Enum.Material.Neon
	p.Color = color
	p.Transparency = transparency
	p.Size = size
	return p
end

-- Pfeil aus drei Winkeln (">"), schwebt vor dem Spieler in Zielrichtung
local function buildArrow(): Model
	local model = Instance.new("Model")
	model.Name = "KebabTutorialArrow"
	for i = 0, 2 do
		for _, side in { -1, 1 } do
			local p = localPart("Chevron", Vector3.new(0.45, 0.3, 2.2), T.Gold, 0)
			p:SetAttribute("Index", i)
			p:SetAttribute("Side", side)
			p.Parent = model
		end
	end
	model.Parent = Workspace
	return model
end

local function buildMarker(position: Vector3, text: string): Model
	local model = Instance.new("Model")
	model.Name = "KebabTutorialMarker"
	local ring = localPart("Ring", Vector3.new(0.3, 12, 12), T.Gold, 0.45)
	ring.Shape = Enum.PartType.Cylinder
	ring.CFrame = CFrame.new(position - Vector3.new(0, 0.6, 0)) * CFrame.Angles(0, 0, math.rad(90))
	ring.Parent = model
	local beacon = localPart("Beacon", Vector3.new(1.2, 60, 1.2), T.Gold, 0.6)
	beacon.CFrame = CFrame.new(position + Vector3.new(0, 30, 0))
	beacon.Parent = model
	local billboard = new("BillboardGui", { Size = UDim2.fromOffset(240, 60), StudsOffset = Vector3.new(0, 7, 0), AlwaysOnTop = true, LightInfluence = 0, Parent = ring })
	label({ Name = "MarkerText", Text = text, Font = Kit.TitleFont, TextSize = 28, TextColor3 = T.Gold, TextStrokeTransparency = 0.3, TextXAlignment = Enum.TextXAlignment.Center, Size = UDim2.fromScale(1, 1), Parent = billboard })
	model.Parent = Workspace
	return model
end

local function currentArrowTarget(): (Vector3?, string)
	if tutorialActive() and tutorialTarget and tutorialStep and tutorialStep >= 2 then
		return tutorialTarget, if tutorialStep == 2 then "⬇ HIER BAUEN ⬇" elseif tutorialStep == 3 then "⬇ E: VERKAUFEN ⬇" else "⬇ AUFS FELD ⬇"
	end
	if navTarget then
		return navTarget.position, "⬇ HIER ⬇"
	end
	return nil, ""
end

local function refreshArrow()
	local target, text = currentArrowTarget()
	if not target or settings.Arrow == false then
		destroyArrow()
		return
	end
	if not arrowModel then
		arrowModel = buildArrow()
	end
	if not marker or markerFor ~= target then
		if marker then
			marker:Destroy()
		end
		marker = buildMarker(target, text)
		markerFor = target
	end
end

-------------------------------------------------------------------------------
-- Tutorial: Begruessung, Schritt-Leiste, Hinweise
-------------------------------------------------------------------------------
local TUTORIAL_INDEX = { [2] = 1, [3] = 2, [4] = 3 }

local banner = new("Frame", {
	Name = "TutorialBanner",
	AnchorPoint = Vector2.new(0.5, 1),
	Position = UDim2.new(0.5, 0, 1, -16),
	Size = UDim2.fromOffset(600, 104),
	BackgroundColor3 = T.Panel,
	Visible = false,
	Parent = gui,
}, { Kit.corner(18), Kit.outline(4), Kit.gradient(T.PanelTop, T.Panel) })
Kit.addScale(banner)
Kit.shadow(banner, 5, 18, 0.55)
local bannerStepCircle = Kit.iconCircle(banner, "1", T.Gold, 56, UDim2.new(0, 14, 0, 12))
local bannerStepLabel = bannerStepCircle:FindFirstChildOfClass("TextLabel") :: TextLabel
local bannerText = label({ Name = "BannerText", Text = "", Font = Kit.BoldFont, TextSize = 17, TextWrapped = true, TextYAlignment = Enum.TextYAlignment.Top, Size = UDim2.new(1, -220, 0, 54), Position = UDim2.fromOffset(82, 10), Parent = banner })
local bannerDistance = label({ Text = "", TextSize = 14, TextColor3 = T.Gold, Size = UDim2.new(1, -330, 0, 22), Position = UDim2.fromOffset(82, 70), Parent = banner })
local dots = new("Frame", { Name = "Dots", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -16, 0, 12), Size = UDim2.fromOffset(110, 16), BackgroundTransparency = 1, Parent = banner }, {
	new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Right, Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }),
})
local dotFrames = {}
for i = 1, 3 do
	dotFrames[i] = new("Frame", { Size = UDim2.fromOffset(16, 16), BackgroundColor3 = T.Inset, LayoutOrder = i, Parent = dots }, { Kit.corner(8), Kit.outline(2) })
end
local _, gotoControl = Kit.button({ Name = "Goto", Text = "📍 Hinbringen", TextSize = 15, Color = T.Blue, AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -112, 1, -10), Size = UDim2.fromOffset(140, 40), Parent = banner }, function()
	teleport("Tutorial", { action = "goto" })
end)
Kit.button({ Name = "SkipTutorial", Text = "Überspringen", TextSize = 13, Color = T.Gray, AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -12, 1, -10), Size = UDim2.fromOffset(94, 40), Parent = banner }, function()
	request("Tutorial", { action = "skip" })
end)

local welcome: Frame? = nil
local function showWelcome()
	if welcome then
		return
	end
	local dim = new("Frame", { Name = "Welcome", Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromRGB(10, 8, 14), BackgroundTransparency = 0.45, ZIndex = 50, Active = true, Parent = gui })
	welcome = dim
	local card = new("Frame", {
		Name = "Card",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(540, 270),
		BackgroundColor3 = T.Panel,
		ZIndex = 51,
		Parent = dim,
	}, { Kit.corner(26), Kit.outline(4), Kit.gradient(T.PanelTop, T.Panel) })
	local scale = Kit.addScale(card)
	Kit.iconCircle(card, "🥙", T.Red, 74, UDim2.new(0.5, -37, 0, -37), 52)
	label({ Name = "Title", Text = "Dein eigenes Dönerimperium beginnt jetzt!", Font = Kit.TitleFont, TextSize = 31, TextColor3 = T.Gold, TextStrokeTransparency = 0.5, TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Center, Size = UDim2.new(1, -40, 0, 80), Position = UDim2.fromOffset(20, 44), ZIndex = 52, Parent = card })
	label({ Text = "Bau deinen ersten Stand und verdiene dein erstes Geld.", TextSize = 17, TextColor3 = T.SubText, TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Center, Size = UDim2.new(1, -40, 0, 24), Position = UDim2.fromOffset(20, 124), ZIndex = 52, Parent = card })
	local function close()
		if welcome then
			welcome:Destroy()
			welcome = nil
		end
	end
	Kit.button({ Name = "Start", Text = "Los geht's!", TextSize = 26, Color = T.Green, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -46), Size = UDim2.fromOffset(280, 64), ZIndex = 53, Parent = card }, function()
		close()
		-- klappt die Anfrage nicht (z. B. Figur noch nicht da), bleibt die Begruessung
		if not teleport("Tutorial", { action = "continue" }) and tutorialStep == 0 then
			showWelcome()
		end
	end)
	local skip = new("TextButton", { Name = "SkipLink", Text = "Tutorial überspringen", Font = Kit.BodyFont, TextSize = 14, TextColor3 = T.SubText, BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -12), Size = UDim2.fromOffset(220, 26), ZIndex = 53, Parent = card })
	skip.Activated:Connect(function()
		close()
		if not teleport("Tutorial", { action = "skip" }) and tutorialStep == 0 then
			showWelcome()
		end
	end)
	scale.Scale = Kit.scale * 0.6
	Kit.tween(scale, 0.4, { Scale = Kit.scale }, Enum.EasingStyle.Back)
end

-- Was der Spieler im aktuellen Schritt tun soll (kurz, 1–2 Saetze)
local stepStarted = os.clock()
local hintShown: { [string]: boolean } = {}
-- seit wann ist der naechste Kauf bezahlbar? (fuer die Kaufkraft-Erinnerung)
local affordableGoal: string? = nil
local affordHinted: { [string]: boolean } = {}

local function standLevel(): number
	for _, e in (state and state.earners or {}) do
		if e.id == "stand" then
			return e.level
		end
	end
	return 1
end

local function tutorialText(step: number): string
	if step == 2 then
		return "Bau deinen ersten Dönerstand: Stell dich auf das leuchtende Feld."
	elseif step == 3 then
		return "Verkaufe deinen ersten Döner: Geh zur Station „🥙 Dönerstand“ und drück E (am Handy: Knopf antippen)."
	elseif step == 4 then
		local cost = Config.earnerLevelCost("stand", standLevel()) or 0
		return string.format("Stell dich auf das runde Feld der Station – das kauft Stufe %d für %s.", standLevel() + 1, Config.formatMoney(cost))
	end
	return ""
end

local function updateTutorialUI()
	local step = tutorialStep
	if step == nil then
		return
	end
	if step == 0 then
		showWelcome()
	elseif welcome then
		welcome:Destroy()
		welcome = nil
	end
	local active = step >= 2 and step <= 4
	banner.Visible = active
	if active then
		local index = TUTORIAL_INDEX[step] or 1
		bannerStepLabel.Text = tostring(index)
		bannerText.Text = tutorialText(step)
		for i, dot in dotFrames do
			dot.BackgroundColor3 = if i < index then T.Green elseif i == index then T.Gold else T.Inset
		end
	end
	nextPill.Visible = state ~= nil and not tutorialActive() and EggStand.activeEgg() == nil
	refreshArrow()
end

-- Hinweise, falls der Spieler nicht weiterkommt (je Schritt nur einmal)
local function showHint(key: string, text: string)
	if hintShown[key] then
		return
	end
	hintShown[key] = true
	toast(text, "hint")
end

task.spawn(function()
	while true do
		task.wait(1)
		-- gekaufte Gebaeude vergessen (nach einem Rebirth kommt die Meldung wieder);
		-- ebenso, wenn das Geld inzwischen deutlich unter dem Preis liegt
		for id in affordHinted do
			local item = Config.ItemsById[id]
			if owned[id] or (item and money() < item.price * 0.5) then
				affordHinted[id] = nil
			end
		end
		local step = tutorialStep
		if step and step >= 2 and step <= 4 then
			local waited = os.clock() - stepStarted
			if step == 2 and waited > 25 then
				showHint("build", "Tipp: Folge dem goldenen Pfeil zum leuchtenden Feld – oder tippe auf „📍 Hinbringen“.")
			elseif step == 3 and waited > 15 then
				showHint("sell", "Tipp: Geh direkt neben das runde Feld mit ⬆. Dann erscheint „Verkaufen“ – Taste E (am Handy: Knopf antippen).")
			elseif step == 4 and waited > 20 then
				showHint("upgrade", "Tipp: Einfach draufstellen – solange du stehen bleibst, kauft das Feld Stufe um Stufe.")
			end
		elseif not tutorialActive() and not windowOpen() and not Hatch.isOpen() then
			-- Nur fuer NEUE GEBAEUDE (Geschaeft freischalten) eine kleine Meldung,
			-- sobald man es bezahlen kann – einmal je Gebaeude, kein Stufen-Hinweis.
			for _, item in Config.Items do
				if item.role == "unlock" and not affordHinted[item.id] and Config.itemStatus(item, owned) == "available" and money() >= item.price then
					affordHinted[item.id] = true
					local earner = Config.EarnersById[item.earner]
					toast(string.format("🏗️ Neues Gebäude freischaltbar: %s %s – tippe unten auf 📍.", earner and earner.icon or "", item.name), "info")
					FX.pulse(navFace, 0.25)
					break
				end
			end
		end
	end
end)

RunService.RenderStepped:Connect(function()
	local target = currentArrowTarget()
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
	if banner.Visible then
		bannerDistance.Text = if distance > 8 then string.format("📍 Noch %d m", math.floor(distance / 3.5 + 0.5)) else "📍 Du bist da!"
		gotoControl.Holder.Visible = distance > 40
	end
	-- Wegweiser erreicht -> ausblenden
	if navTarget and not tutorialActive() and distance < 10 then
		navTarget = nil
		refreshArrow()
		return
	end
	local visible = distance > 14
	local direction = if distance > 0.1 then flat.Unit else Vector3.new(0, 0, -1)
	local base = root.Position + direction * 6 + Vector3.new(0, 1.2 + math.sin(os.clock() * 4) * 0.35, 0)
	local facing = CFrame.lookAt(base, base + direction)
	for _, part in arrowModel:GetChildren() do
		if part:IsA("BasePart") then
			local i = part:GetAttribute("Index") :: number
			local side = part:GetAttribute("Side") :: number
			local tip = Vector3.new(0, 0, -1.0 - i * 1.4)
			local back = Vector3.new(side * 1.1, 0, -i * 1.4 + 0.2)
			part.CFrame = facing * CFrame.lookAt((tip + back) / 2, tip)
			part.Transparency = if visible then 0.05 + 0.25 * ((os.clock() * 2 + i * 0.33) % 1) else 1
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
-- Naechster Kauf (unten) + Wegweiser zu Feldern und Stationen
-------------------------------------------------------------------------------
local function myPlot(): Instance?
	local index = player:GetAttribute("PlotIndex")
	local plots = Workspace:FindFirstChild("KebabPlots")
	return index and plots and plots:FindFirstChild("Plot" .. tostring(index)) or nil
end

-- Kauf-Feld eines Items auf dem eigenen Grundstueck
local function findPadModel(itemId: string): Model?
	local plot = myPlot()
	local pads = plot and plot:FindFirstChild("Pads")
	local pad = pads and pads:FindFirstChild("Pad_" .. itemId)
	return if pad and pad:IsA("Model") then pad else nil
end

-- Station eines Geschaefts auf dem eigenen Grundstueck
local function findStation(earnerId: string): Model?
	local plot = myPlot()
	local stations = plot and plot:FindFirstChild("Stations")
	local model = stations and stations:FindFirstChild("Station_" .. earnerId)
	return if model and model:IsA("Model") then model else nil
end

-- Wegweiser zu einem Feld (kind = "item") oder einer Station (kind = "station")
function ctx.navigate(kind: string, id: string): boolean
	local model = if kind == "station" then findStation(id) else findPadModel(id)
	local base = model and model:FindFirstChild("Base")
	if not base or not base:IsA("BasePart") then
		toast("Dieses Feld ist gerade nicht da.", "warning")
		return false
	end
	local name = if kind == "station" then (Config.EarnersById[id] and Config.EarnersById[id].name or id) else (Config.ItemsById[id] and Config.ItemsById[id].name or id)
	navTarget = { position = base.Position, itemId = if kind == "item" then id else nil, started = os.clock() }
	closePanels()
	refreshArrow()
	toast(string.format("📍 Folge dem Pfeil zu „%s“.", name), "info")
	return true
end

-- Neu erschienenes Kauf-Feld: Umriss + "NEU!"-Zeiger (nach dem Tutorial)
local function showNewHint(itemId: string)
	local item = Config.ItemsById[itemId]
	if not item or settings.Arrow == false or tutorialActive() then
		return
	end
	task.spawn(function()
		-- das Feld entsteht auf dem Server im selben Moment; kurz darauf warten
		for _ = 1, 25 do
			local pad = findPadModel(itemId)
			if pad then
				FX.newHint(pad, item.name, Panels.ItemIcons[itemId], function()
					return owned[itemId] == true
				end)
				return
			end
			task.wait(0.2)
		end
	end)
end

local function updateNextPill()
	local item = Config.nextGoal(owned)
	nextPill.Visible = state ~= nil and not tutorialActive() and EggStand.activeEgg() == nil
	if item then
		local current = money()
		local affordable = current >= item.price
		nextIconLabel.Text = Panels.ItemIcons[item.id] or "🛒"
		nextTitle.Text = item.name .. "  " .. Config.itemRoleShort(item)
		setNextProgress(current / item.price, if affordable then "✅ Jetzt kaufbar – " .. Config.formatMoney(item.price) else Config.formatMoney(math.min(current, item.price)) .. " / " .. Config.formatMoney(item.price))
		if affordable then
			if affordableGoal ~= item.id then
				affordableGoal = item.id
				FX.pulse(nextPill, 0.06)
			end
		else
			affordableGoal = nil
		end
		navControl.Holder.Visible = true
	else
		affordableGoal = nil
		nextIconLabel.Text = "🏆"
		nextTitle.Text = "Alles gebaut!"
		setNextProgress(1, "Stufen kaufen oder Rebirth")
		navControl.Holder.Visible = false
	end
end

-- Aufgeraeumt: am Ei-Stand kein "Naechster Kauf", waehrend des Schluepfens keine Meldungen
local wasAtStand = false
RunService.Heartbeat:Connect(function()
	local atStand = EggStand.activeEgg() ~= nil
	if atStand ~= wasAtStand then
		wasAtStand = atStand
		updateNextPill()
	end
	toastHolder.Visible = not Hatch.isOpen()
end)

navFace.Activated:Connect(function()
	local item = Config.nextGoal(owned)
	if item then
		ctx.navigate("item", item.id)
	end
end)

-------------------------------------------------------------------------------
-- Offline-Einnahmen: kleines Fenster beim Beitreten
-------------------------------------------------------------------------------
FX.setBannerBlocker(windowOpen)

-- liegt ueber allem (auch ueber einem gerade laufenden Banner)
local function showOffline(amount: number, seconds: number)
	local dim = new("Frame", { Name = "OfflinePopup", Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromRGB(10, 8, 14), BackgroundTransparency = 0.45, ZIndex = 80, Active = true, Parent = gui })
	local card = new("Frame", {
		Name = "Card",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(440, 250),
		BackgroundColor3 = T.Panel,
		ZIndex = 81,
		Parent = dim,
	}, { Kit.corner(24), Kit.outline(4), Kit.gradient(T.PanelTop, T.Panel) })
	local scale = Kit.addScale(card)
	Kit.iconCircle(card, "🌙", T.Purple, 70, UDim2.new(0.5, -35, 0, -35), 82)
	label({ Text = "Während du weg warst …", Font = Kit.TitleFont, TextSize = 28, TextXAlignment = Enum.TextXAlignment.Center, Size = UDim2.new(1, -30, 0, 36), Position = UDim2.fromOffset(15, 44), ZIndex = 82, Parent = card })
	label({ Name = "Amount", Text = "+" .. Config.formatMoney(amount), Font = Kit.TitleFont, TextSize = 44, TextColor3 = T.Money, Outline = 4, TextXAlignment = Enum.TextXAlignment.Center, Size = UDim2.new(1, -30, 0, 52), Position = UDim2.fromOffset(15, 84), ZIndex = 82, Parent = card })
	local hours, minutes = math.floor(seconds / 3600), math.floor(seconds % 3600 / 60)
	label({ Text = string.format("haben deine Manager verdient (%s)", if hours > 0 then string.format("%d h %d min", hours, minutes) else string.format("%d min", minutes)), TextSize = 16, TextXAlignment = Enum.TextXAlignment.Center, Size = UDim2.new(1, -30, 0, 22), Position = UDim2.fromOffset(15, 140), ZIndex = 82, Parent = card })
	Kit.button({ Name = "Collect", Text = "Super!", TextSize = 24, Color = T.Green, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -18), Size = UDim2.fromOffset(220, 58), ZIndex = 83, Parent = card }, function()
		ctx.onReward(card)
		dim:Destroy()
	end)
	scale.Scale = Kit.scale * 0.6
	Kit.tween(scale, 0.4, { Scale = Kit.scale }, Enum.EasingStyle.Back)
end

-------------------------------------------------------------------------------
-- Geldanzeige mit Animation
-------------------------------------------------------------------------------
local displayedMoney = 0
local moneyValue = new("NumberValue", { Value = 0 })
moneyValue:GetPropertyChangedSignal("Value"):Connect(function()
	moneyLabel.Text = Config.formatMoney(moneyValue.Value)
end)

local function floatText(text: string, color: Color3)
	local float = label({ Text = text, Font = Kit.TitleFont, TextSize = 22, TextColor3 = color, TextStrokeTransparency = 0.3, Size = UDim2.fromOffset(200, 30), Position = UDim2.fromOffset(0, 0), Parent = floatHolder })
	Kit.tween(float, 1.1, { Position = UDim2.fromOffset(0, 34), TextTransparency = 1, TextStrokeTransparency = 1 })
	task.delay(1.15, function()
		float:Destroy()
	end)
end

local lastFloat = 0
local function updateMoney(newMoney: number)
	local diff = newMoney - displayedMoney
	displayedMoney = newMoney
	if math.abs(diff) < 1 then
		moneyValue.Value = newMoney
		return
	end
	Kit.tween(moneyValue, 0.4, { Value = newMoney })
	if diff > 0 then
		moneyLabel.TextColor3 = Color3.fromRGB(205, 255, 185)
		Kit.tween(moneyLabel, 0.5, { TextColor3 = T.Money })
		local coinScale = coin:FindFirstChildOfClass("UIScale") or new("UIScale", { Scale = 1, Parent = coin })
		coinScale.Scale = 1.18
		Kit.tween(coinScale, 0.3, { Scale = 1 }, Enum.EasingStyle.Back)
		-- "+$" nur fuer groessere Betraege und nicht oefter als alle 0,4 s
		if os.clock() - lastFloat > 0.4 and diff >= 5 then
			lastFloat = os.clock()
			floatText("+" .. Config.formatMoney(diff), T.Money)
		end
	elseif diff < 0 then
		floatText("-" .. Config.formatMoney(-diff), Color3.fromRGB(255, 130, 120))
	end
	if state then
		updateNextPill()
	end
end

-------------------------------------------------------------------------------
-- Status vom Server
-------------------------------------------------------------------------------
local lastRefresh = 0
local function refreshOpenPanel(force: boolean?)
	if not openName or openName == "Settings" or openName == "Quiz" then
		return
	end
	if not force and os.clock() - lastRefresh < 0.7 then
		return
	end
	lastRefresh = os.clock()
	panels[openName].refresh()
end

local function updateXP()
	local xp = (player:GetAttribute("XP") :: number?) or (state and state.xp) or 0
	local level, into, need = Config.levelFromXP(xp)
	levelLabel.Text = "⭐ Lv " .. level
	setXP(into / need)
end

local function setTutorial(step: number?, target: Vector3?)
	if step ~= tutorialStep then
		stepStarted = os.clock()
	end
	tutorialStep = step
	tutorialTarget = target
	if target then
		lastTutorialTarget = target
	end
	updateTutorialUI()
end

local availableBefore: { [string]: boolean }? = nil

local function updateDailyBadge()
	badges.Bonus(if ctx.dailyAvailable() then 1 else 0)
end
-- Countdown abgelaufen -> Abzeichen zeigen (abholen prueft trotzdem der Server)
task.spawn(function()
	while gui.Parent do
		task.wait(2)
		updateDailyBadge()
	end
end)

local function applyState(newState)
	task.defer(EggStand.refresh)
	if type(newState) ~= "table" or not newState.ready then
		return
	end
	state = newState
	owned = {}
	for _, id in newState.owned do
		owned[id] = true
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
	end
	local s = newState.stats
	incomeLabel.Text = "+" .. Config.formatMoney(s.estimatedIncome) .. "/s"
	badges.Rebirth(if newState.rebirth and newState.rebirth.ready then 1 else 0)
	updateMoney(newState.money)
	updateXP()
	if tutorialStep == nil then
		setTutorial(newState.tutorialStep, typeof(newState.tutorialTarget) == "Vector3" and newState.tutorialTarget or nil)
	elseif tutorialStep == 3 or tutorialStep == 4 then
		bannerText.Text = tutorialText(tutorialStep)
	end
	-- Wegweiser-Ziel gekauft -> Pfeil weg
	if navTarget and navTarget.itemId and owned[navTarget.itemId] then
		navTarget = nil
		refreshArrow()
	end
	-- neu freigeschaltete Kaeufe bekommen einen "NEU!"-Hinweis (nicht beim Beitreten)
	local availableNow = {}
	for _, item in Config.Items do
		if Config.itemStatus(item, owned) == "available" then
			availableNow[item.id] = true
		end
	end
	if availableBefore then
		for id in availableNow do
			if not availableBefore[id] then
				showNewHint(id)
			end
		end
	end
	availableBefore = availableNow
	-- Tagesbonus: Countdown, Abzeichen und einmal pro Sitzung ein kurzer Hinweis
	if newState.daily then
		dailyReadyAt = if newState.daily.available then 0 else os.clock() + newState.daily.nextIn
		updateDailyBadge()
		if newState.daily.available and not dailyReminded and (tutorialStep == nil or tutorialStep >= 5) then
			dailyReminded = true
			task.delay(4, function()
				if ctx.dailyAvailable() then
					toast("🎁 Dein Tagesbonus wartet – links auf „Bonus“ tippen!", "info")
				end
			end)
		end
	end
	updateNextPill()
	refreshOpenPanel(true)
end

remotes:WaitForChild("State").OnClientEvent:Connect(applyState)
remotes:WaitForChild("Quests").OnClientEvent:Connect(function(snapshot)
	if type(snapshot) == "table" then
		quests = snapshot
		badges.Aufgaben(snapshot.claimable or 0)
		if openName == "Quests" then
			refreshOpenPanel(true)
		end
	end
end)
remotes:WaitForChild("Notify").OnClientEvent:Connect(function(payload)
	if type(payload) ~= "table" or type(payload.text) ~= "string" then
		return
	end
	-- Servermeldungen ueber seltene Pets anderer Spieler sind abschaltbar
	if payload.announce and settings.RareAnnounce == false then
		return
	end
	if payload.kind == "purchase" then
		return -- Kaeufe bekommen ein Banner (Effekt "build")
	end
	toast(payload.text, payload.kind)
	if payload.kind == "quest" then
		FX.sound("questDone")
		FX.pulse(menuFaces.Aufgaben, 0.2)
	elseif payload.kind == "level" then
		FX.sound("levelUp")
		FX.pulse(levelPill, 0.2)
	end
end)
remotes:WaitForChild("Tutorial").OnClientEvent:Connect(function(payload)
	if type(payload) ~= "table" then
		return
	end
	local previous = tutorialStep
	setTutorial(payload.step, typeof(payload.target) == "Vector3" and payload.target or nil)
	if payload.firstSale then
		-- erstes Geld: Muenzen fliegen von der Theke zur Geldanzeige
		local from = lastTutorialTarget and FX.worldToGui(lastTutorialTarget + Vector3.new(0, 3, 0)) or nil
		FX.flyCoins(from, 10)
		FX.confetti(30)
		local bonus = tonumber(payload.bonus) or 0
		FX.banner({
			title = "💰 Dein erstes Geld!",
			subtitle = if bonus > 0 then string.format("Dein erster Verkauf + %s Startbonus. Jetzt stell dich aufs Feld und verbessere den Stand!", Config.formatMoney(bonus)) else "Jetzt stell dich aufs Feld und verbessere den Stand!",
			icon = "💰",
			color = T.Gold,
			sound = "reward",
		})
	end
	if payload.finished or (previous and previous < 5 and payload.step == 5 and previous >= 2) then
		FX.banner({
			title = "🎉 Du bist startklar!",
			subtitle = "Unten siehst du jederzeit deinen nächsten Kauf. Viel Erfolg mit deinem Imperium!",
			icon = "🚀",
			color = T.Green,
			sound = "stageUp",
		})
		FX.confetti(40)
	end
end)

-- Gross gefeierte Ereignisse des eigenen Imperiums
local CATEGORY_COLORS = {
	["Gebäude"] = T.Orange,
	["Maschinen"] = T.Blue,
	["Mitarbeiter"] = T.Teal,
	["Fahrzeuge"] = T.Purple,
	["Dekoration"] = T.Pink,
}
remotes:WaitForChild("Effect").OnClientEvent:Connect(function(payload)
	if type(payload) ~= "table" then
		return
	end
	local mine = payload.ownerUserId == player.UserId
	-- Pets freuen sich mit: bei Kauf, Stufe, Unternehmensstufe und Rebirth
	if (mine and (payload.kind == "build" or payload.kind == "stage" or payload.kind == "rebirth"))
		or (payload.kind == "earnerLevel" and payload.plotIndex == player:GetAttribute("PlotIndex"))
	then
		player:SetAttribute("KS_PetCheer", os.clock())
	end
	if payload.kind == "build" and mine then
		local item = Config.ItemsById[payload.itemId]
		if item then
			local verb = if item.category == "Mitarbeiter" then "eingestellt" elseif item.category == "Gebäude" then "gebaut" else "gekauft"
			local important = item.category == "Gebäude" or item.category == "Mitarbeiter" or item.category == "Fahrzeuge"
			-- Kauf-Serie: jeder weitere Kauf kurz danach klingt etwas hoeher
			FX.comboSound("purchase")
			FX.banner({
				title = string.format("%s %s %s!", Panels.ItemIcons[item.id] or "🏗️", item.name, verb),
				subtitle = Config.itemRoleText(item),
				icon = Panels.ItemIcons[item.id] or "🏗️",
				color = CATEGORY_COLORS[item.category] or T.Gold,
				duration = if important then nil else 1.8,
			})
		end
	elseif payload.kind == "earnerLevel" and payload.plotIndex == player:GetAttribute("PlotIndex") then
		FX.comboSound("purchase")
	elseif payload.kind == "offline" then
		showOffline(tonumber(payload.amount) or 0, tonumber(payload.seconds) or 0)
	elseif payload.kind == "rebirth" and mine then
		FX.banner({
			big = true,
			title = "🔁 REBIRTH!",
			subtitle = string.format("Alle Geschäfte verdienen jetzt ×%s!", Config.formatNumber(tonumber(payload.multiplier) or 2)),
			icon = "🔁",
			color = T.Purple,
			duration = 3.4,
			sound = "stageUp",
		})
		FX.confetti(80)
	elseif payload.kind == "stage" and mine then
		local unlocked = type(payload.unlocked) == "table" and payload.unlocked or {}
		local list = {}
		for i = 1, math.min(3, #unlocked) do
			table.insert(list, tostring(unlocked[i]))
		end
		FX.banner({
			big = true,
			title = string.format("STUFE %d · %s", tonumber(payload.stage) or 0, string.upper(tostring(payload.stageName or ""))),
			subtitle = if #list > 0 then "Neu freigeschaltet: " .. table.concat(list, ", ") .. (if #unlocked > 3 then " …" else "") else "Dein Imperium wächst!",
			icon = "🏆",
			color = T.Purple,
			duration = 3.4,
			sound = "stageUp",
		})
		FX.confetti(70)
		FX.pulse(levelPill, 0.2)
	elseif payload.kind == "moneyGoal" then
		local amount = tonumber(payload.amount) or 0
		FX.banner({
			title = "💰 " .. Config.formatMoney(amount) .. " verdient!",
			subtitle = "So viel hat dein Imperium insgesamt eingenommen – weiter so!",
			icon = "💰",
			color = T.Gold,
			sound = "reward",
		})
		FX.flyCoins(nil, 8)
	end
end)

-- Selbst verkauft (Taste E): ein paar Muenzen fliegen von der Station zur Geldanzeige
local lastSaleCoins = 0
remotes:WaitForChild("SaleFx").OnClientEvent:Connect(function(payload)
	if type(payload) ~= "table" or not payload.manual or settings.Popups == false then
		return
	end
	if os.clock() - lastSaleCoins < 0.7 or typeof(payload.position) ~= "Vector3" then
		return
	end
	lastSaleCoins = os.clock()
	FX.flyCoins(FX.worldToGui(payload.position), 3)
	-- Pets freuen sich mit (KebabPetFollow hoert auf dieses Attribut)
	player:SetAttribute("KS_PetCheer", os.clock())
end)

player:GetAttributeChangedSignal("Money"):Connect(function()
	local value = player:GetAttribute("Money")
	if type(value) == "number" then
		updateMoney(value)
		refreshOpenPanel(false)
	end
end)
player:GetAttributeChangedSignal("XP"):Connect(updateXP)

-- Knoepfe in der Welt: Quiz-Stand, Shop-Terminal (Ei-Staende: KebabEggStand)
ProximityPromptService.PromptTriggered:Connect(function(prompt)
	if prompt:GetAttribute("OpenQuiz") then
		openPanel("Quiz", {})
	elseif prompt:GetAttribute("OpenShopTab") then
		openPanel("Robux", {})
	end
end)

-- Skalierung
local function watchCamera()
	local camera = Workspace.CurrentCamera
	if camera then
		camera:GetPropertyChangedSignal("ViewportSize"):Connect(Kit.updateScale)
	end
	Kit.updateScale()
end
Workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(watchCamera)
watchCamera()

-- Erster Status (falls Events vor dem Start dieses Scripts kamen)
task.spawn(function()
	for _ = 1, 30 do
		local result = request("GetState")
		if result.ok and result.state and result.state.ready then
			applyState(result.state)
			break
		end
		task.wait(1)
	end
	local result = request("GetQuests")
	if result.ok and result.quests then
		quests = result.quests
		badges.Aufgaben(result.quests.claimable or 0)
	end
end)

-- CollectionService wird fuer kuenftige Erweiterungen bereitgehalten (getaggte Ziele)
local _ = CollectionService
