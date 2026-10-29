--[[
	KebabClient  (LocalScript)
	Ort: StarterPlayer > StarterPlayerScripts > KebabClient
	Benoetigt im selben Ordner: KebabUIKit, KebabPanels, KebabHatch, KebabFX (ModuleScripts)

	Hauptoberflaeche:
	  * HUD: Geld (Zaehl-Animation, fliegende Muenzen), Einnahmen/s, Level mit
	    XP-Balken, Unternehmensstufe, Mitarbeiter
	  * Ziel-Karte: naechster Meilenstein (mit "Abholen") und naechster Kauf
	    (Geld-Fortschritt, Wegweiser-Pfeil zum Pad)
	  * Menueleisten links (Shop, Upgrades, Team, Pets, Aufgaben) und rechts
	    (Quiz, Robux, Uebersicht, Heim, Markt, Optionen)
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
local StandBoard = require(script.Parent:WaitForChild("KebabStandBoard"))
local Config = require(ReplicatedStorage:WaitForChild("KebabConfig"))
local QuestConfig = require(ReplicatedStorage:WaitForChild("KebabQuestConfig"))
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
	toastHolder.Position = UDim2.new(0.5, 0, 0, 10 + 196 * s)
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
-- HUD
-------------------------------------------------------------------------------
local hud = new("Frame", { Name = "HUD", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 6), Size = UDim2.fromOffset(470, 190), BackgroundTransparency = 1, Parent = gui })
Kit.addScale(hud)

local moneyPill = new("Frame", { Name = "MoneyPill", Size = UDim2.fromOffset(470, 64), BackgroundColor3 = T.Panel, Parent = hud }, {
	Kit.corner(22), Kit.outline(4), Kit.gradient(T.PanelTop, T.Panel),
})
Kit.shadow(moneyPill, 5, 22, 0.45)
local coin = Kit.iconCircle(moneyPill, "💰", Color3.fromRGB(255, 200, 40), 50, UDim2.fromOffset(8, 7))
local moneyLabel = label({ Name = "Money", Text = "$0", Font = Kit.TitleFont, TextSize = 42, TextColor3 = T.Money, Outline = 3.5, Size = UDim2.new(1, -210, 1, 0), Position = UDim2.fromOffset(68, 0), Parent = moneyPill })
local incomeLabel = label({ Text = "+$0/s", Font = Kit.BoldFont, TextSize = 20, TextColor3 = Color3.fromRGB(255, 240, 140), TextXAlignment = Enum.TextXAlignment.Right, Size = UDim2.fromOffset(140, 64), Position = UDim2.new(1, -152, 0, 0), Parent = moneyPill })
local floatHolder = new("Frame", { Size = UDim2.fromOffset(200, 40), Position = UDim2.new(0, 68, 1, -8), BackgroundTransparency = 1, Parent = moneyPill })

local infoRow = new("Frame", { Position = UDim2.fromOffset(0, 72), Size = UDim2.fromOffset(470, 38), BackgroundTransparency = 1, Parent = hud })
local levelPill = new("Frame", { Name = "LevelPill", Size = UDim2.fromOffset(150, 38), BackgroundColor3 = T.Purple, Parent = infoRow }, { Kit.corner(14), Kit.outline(3), Kit.gradient(Kit.lighten(T.Purple, 0.15), Kit.darken(T.Purple, 0.2)) })
local levelLabel = label({ Text = "⭐ Lv 1", Font = Kit.TitleFont, TextSize = 17, Size = UDim2.fromOffset(64, 38), Position = UDim2.fromOffset(10, 0), Parent = levelPill })
local _, setXP = Kit.progressBar(levelPill, UDim2.fromOffset(72, 11), UDim2.fromOffset(68, 16), T.Purple)
local stagePill = new("Frame", { Position = UDim2.fromOffset(158, 0), Size = UDim2.fromOffset(234, 38), BackgroundColor3 = T.Orange, Parent = infoRow }, { Kit.corner(14), Kit.outline(3), Kit.gradient(Kit.lighten(T.Orange, 0.15), Kit.darken(T.Orange, 0.2)) })
local stageLabel = label({ Text = "🏢 Stufe 0", Font = Kit.BoldFont, TextSize = 15, TextTruncate = Enum.TextTruncate.AtEnd, Size = UDim2.new(1, -16, 1, 0), Position = UDim2.fromOffset(10, 0), Parent = stagePill })
local staffPill = new("Frame", { Position = UDim2.fromOffset(400, 0), Size = UDim2.fromOffset(70, 38), BackgroundColor3 = T.Teal, Parent = infoRow }, { Kit.corner(14), Kit.outline(3), Kit.gradient(Kit.lighten(T.Teal, 0.15), Kit.darken(T.Teal, 0.2)) })
local staffLabel = label({ Text = "👨‍🍳 0", Font = Kit.BoldFont, TextSize = 16, TextXAlignment = Enum.TextXAlignment.Center, Size = UDim2.fromScale(1, 1), Parent = staffPill })

-- Ziel-Karte: Zeile 1 = Meilenstein, Zeile 2 = naechster Kauf
local goalCard = new("Frame", { Name = "GoalCard", Position = UDim2.fromOffset(0, 116), Size = UDim2.fromOffset(470, 74), BackgroundColor3 = T.Panel, Visible = false, Parent = hud }, {
	Kit.corner(16), Kit.outline(3), Kit.gradient(T.PanelTop, T.Panel),
})
local goalIcon = Kit.iconCircle(goalCard, "🎯", T.Orange, 34, UDim2.fromOffset(6, 4))
local goalIconLabel = goalIcon:FindFirstChildOfClass("TextLabel") :: TextLabel
local goalButton = new("TextButton", { Name = "GoalRow", Text = "", AutoButtonColor = false, BackgroundTransparency = 1, Size = UDim2.new(1, -10, 0, 42), Position = UDim2.fromOffset(0, 0), ZIndex = 2, Parent = goalCard })
local goalTitle = label({ Name = "GoalTitle", Text = "", Font = Kit.BoldFont, TextSize = 14, TextTruncate = Enum.TextTruncate.AtEnd, Size = UDim2.new(1, -150, 0, 18), Position = UDim2.fromOffset(46, 3), ZIndex = 3, Parent = goalCard })
local _, setGoalProgress = Kit.progressBar(goalCard, UDim2.fromOffset(46, 23), UDim2.new(1, -160, 0, 14), T.Gold, 3)
local goalReward = label({ Name = "GoalReward", Text = "", Font = Kit.BoldFont, TextSize = 13, TextColor3 = T.Money, TextXAlignment = Enum.TextXAlignment.Right, Size = UDim2.fromOffset(100, 18), Position = UDim2.new(1, -108, 0, 3), ZIndex = 3, Parent = goalCard })
local claimFace, claimControl = Kit.button({ Name = "ClaimGoal", Text = "🎁 Abholen", TextSize = 15, Color = T.Green, Size = UDim2.fromOffset(104, 32), Position = UDim2.new(1, -110, 0, 6), ZIndex = 4, Parent = goalCard }, function() end)
claimControl.Holder.Visible = false
local buyRow = new("TextButton", { Name = "BuyRow", Text = "", AutoButtonColor = false, BackgroundTransparency = 1, Size = UDim2.new(1, -56, 0, 30), Position = UDim2.fromOffset(0, 42), ZIndex = 2, Parent = goalCard })
local buyLabel = label({ Name = "BuyLabel", Text = "", Font = Kit.BoldFont, TextSize = 13, TextColor3 = T.SubText, TextTruncate = Enum.TextTruncate.AtEnd, Size = UDim2.new(1, -230, 0, 24), Position = UDim2.fromOffset(12, 45), ZIndex = 3, Parent = goalCard })
local _, setBuyProgress = Kit.progressBar(goalCard, UDim2.new(1, -214, 0, 50), UDim2.fromOffset(160, 14), T.Green, 3)
local navFace, navControl = Kit.button({ Name = "NavButton", Text = "📍", TextSize = 18, Color = T.Blue, Size = UDim2.fromOffset(42, 30), Position = UDim2.new(1, -48, 0, 42), ZIndex = 4, Parent = goalCard }, function() end)

-------------------------------------------------------------------------------
-- Panels
-------------------------------------------------------------------------------
local panels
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

-- Vorher/Nachher-Text fuer Upgrades (nutzt dieselben Formeln wie der Server)
local function upgradeEffect(upgradeId: string): string
	if not state then
		return ""
	end
	local mods = { incomePct = state.bonus.levelPct, petMultiplier = state.bonus.petMultiplier, counterStaff = state.staffCounter >= 0 and state.staffCounter or nil }
	local levels = state.upgrades
	local before = Config.computeStats(owned, levels, passSet, mods)
	local nextLevels = table.clone(levels)
	nextLevels[upgradeId] = (nextLevels[upgradeId] or 0) + 1
	local after = Config.computeStats(owned, nextLevels, passSet, mods)
	local function sec(v)
		return string.format("%.1fs", v)
	end
	if upgradeId == "price" then
		return string.format("Verkaufswert %s → %s", Config.formatMoney(Config.saleValue(before)), Config.formatMoney(Config.saleValue(after)))
	elseif upgradeId == "speed" then
		return string.format("Zubereitung %s → %s", sec(before.prepTime), sec(after.prepTime))
	elseif upgradeId == "marketing" then
		local function rate(s)
			return s.spawnInterval == math.huge and "–" or string.format("%.1f Kunden/min", 60 / s.spawnInterval * s.orderMultiplier)
		end
		return string.format("Andrang %s → %s", rate(before), rate(after))
	elseif upgradeId == "queue" then
		return string.format("Kunden gleichzeitig %d → %d", before.customerCap, after.customerCap)
	elseif upgradeId == "training" then
		return string.format("Bedienzeit Mitarbeiter %s → %s", sec(before.staffServeTime), sec(after.staffServeTime))
	elseif upgradeId == "production" then
		return string.format("Produktion %s/s → %s/s", Config.formatMoney(before.passivePerSec), Config.formatMoney(after.passivePerSec))
	end
	return ""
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
	upgradeEffect = upgradeEffect,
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
	-- Ei-Menue (Phase 1) oeffnen; die Ziehung macht der Server
	hatchConfirm = function(eggId: string)
		closePanels()
		Hatch.confirm(eggId)
	end,
}
panels = Panels.build(ctx)
Hatch.init({
	gui = gui,
	request = request,
	toast = toast,
	money = money,
	getState = function()
		return state
	end,
	settings = function()
		return settings
	end,
	onLegendary = function(pet)
		toast("🌟 LEGENDÄR! Du hast " .. pet.name .. " gezogen – eine Chance von 0,1 %!", "legendary")
	end,
})
FX.attachGui(gui, { money = moneyPill, level = levelPill })
-- Anzeige mit Verbesserungen direkt an der eigenen Theke
StandBoard.init(ctx)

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

-------------------------------------------------------------------------------
-- Menueleisten
-------------------------------------------------------------------------------
local function menuColumn(name: string, anchorX: number, positionX: UDim, count: number)
	local column = new("Frame", {
		Name = name,
		AnchorPoint = Vector2.new(anchorX, 0.5),
		Position = UDim2.new(positionX, UDim.new(0.47, 0)),
		Size = UDim2.fromOffset(92, count * 92),
		BackgroundTransparency = 1,
		Parent = gui,
	}, { new("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder, HorizontalAlignment = Enum.HorizontalAlignment.Center }) })
	Kit.addScale(column)
	return column
end
local leftMenu = menuColumn("MenuLeft", 0, UDim.new(0, 10), 6)
local rightMenu = menuColumn("MenuRight", 1, UDim.new(1, -10), 6)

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
		badgeText.Text = tostring(count)
	end
	menuFaces[caption] = button
	return button
end
menuButton(leftMenu, 1, "🛒", "Shop", T.Red, function()
	-- im Tutorial direkt beim empfohlenen Kauf oeffnen
	local recommended = recommendedItem()
	local item = recommended and Config.ItemsById[recommended]
	if item then
		openPanel("Shop", { tab = item.category })
	else
		openPanel("Shop")
	end
end)
menuButton(leftMenu, 2, "⬆️", "Upgrades", T.Green, function()
	openPanel("Shop", { tab = "Upgrades" })
end)
menuButton(leftMenu, 3, "👨‍🍳", "Team", T.Teal, function()
	openPanel("Team")
end)
menuButton(leftMenu, 4, "🐾", "Pets", T.Pink, function()
	openPanel("Pets", { tab = "eggs" })
end)
menuButton(leftMenu, 5, "📜", "Aufgaben", T.Orange, function()
	openPanel("Quests")
end)
menuButton(leftMenu, 6, "🎁", "Bonus", T.Pink, function()
	openPanel("Daily")
end)
menuButton(rightMenu, 1, "❓", "Quiz", T.Purple, function()
	openPanel("Quiz")
end)
menuButton(rightMenu, 2, "💎", "Robux", T.Blue, function()
	openPanel("Robux")
end)
menuButton(rightMenu, 3, "📊", "Übersicht", Color3.fromRGB(70, 110, 190), function()
	openPanel("Overview")
end)
menuButton(rightMenu, 4, "🏠", "Heim", Color3.fromRGB(200, 120, 60), function()
	teleport("TeleportHome")
end)
menuButton(rightMenu, 5, "🎪", "Markt", Color3.fromRGB(60, 150, 120), function()
	teleport("TeleportMarket")
end)
menuButton(rightMenu, 6, "⚙️", "Optionen", T.Gray, function()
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
	if tutorialActive() and tutorialTarget and (tutorialStep == 2 or tutorialStep == 3) then
		return tutorialTarget, if tutorialStep == 2 then "⬇ HIER BAUEN ⬇" else "⬇ THEKE ⬇"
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
local affordableAt = 0
local affordHinted: { [string]: boolean } = {}
local customerWaitingSince: number? = nil

local function counterHasCustomer(): boolean
	local index = player:GetAttribute("PlotIndex")
	local plots = Workspace:FindFirstChild("KebabPlots")
	local plot = index and plots and plots:FindFirstChild("Plot" .. tostring(index))
	local service = plot and plot:FindFirstChild("Service")
	if not service then
		return false
	end
	for _, part in service:GetChildren() do
		local prompt = part:FindFirstChild("ServePrompt")
		if prompt and prompt:GetAttribute("HasCustomer") then
			return true
		end
	end
	return false
end

local function tutorialText(step: number): string
	if step == 2 then
		return "Bau deinen ersten Dönerstand: Stell dich auf das leuchtende Feld."
	elseif step == 3 then
		if counterHasCustomer() then
			return "Jetzt verkaufen! Halte „Döner verkaufen“ an der Theke gedrückt (Taste F)."
		end
		return "Gleich kommt dein erster Kunde. Stell dich an die Theke."
	elseif step == 4 then
		local upgrade = Config.UpgradesById.price
		local cost = Config.upgradeCost("price", (state and state.upgrades and state.upgrades.price) or 0) or 0
		if money() < cost then
			return string.format("Verkaufe weiter! Mit %s kannst du auf das grüne Feld „%s %s“ treten.", Config.formatMoney(cost), upgrade.icon, upgrade.name)
		end
		return string.format("Verbessere deinen Stand: Stell dich auf das grüne Feld „%s %s“.", upgrade.icon, upgrade.name)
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
	goalCard.Visible = not tutorialActive() or step == 4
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
		local step = tutorialStep
		if step and step >= 2 and step <= 4 then
			local waited = os.clock() - stepStarted
			if step == 2 and waited > 25 then
				showHint("build", "Tipp: Folge dem goldenen Pfeil zum leuchtenden Feld – oder tippe auf „📍 Hinbringen“.")
			elseif step == 3 then
				if counterHasCustomer() then
					customerWaitingSince = customerWaitingSince or os.clock()
					if os.clock() - customerWaitingSince > 12 then
						showHint("sell", "Tipp: Geh nah an die Theke. Dann erscheint „Döner verkaufen“ – Taste F gedrückt halten (am Handy: Knopf gedrückt halten).")
					end
				else
					customerWaitingSince = nil
				end
				bannerText.Text = tutorialText(3)
			elseif step == 4 and waited > 30 then
				showHint("upgrade", "Tipp: Gekauft wird auf den runden Feldern am Boden – drauftreten genügt. Im 🛒 Shop siehst du, wo sie sind.")
			end
		elseif not tutorialActive() then
			-- naechster Kauf ist schon laenger bezahlbar -> einmal freundlich erinnern
			local item = Config.nextGoal(owned)
			if item and affordableGoal == item.id and os.clock() - affordableAt > 12 and not affordHinted[item.id] and money() >= item.price then
				affordHinted[item.id] = true
				toast(string.format("Du kannst dir jetzt „%s“ leisten! Tippe in der Ziel-Karte auf 📍 – ein Pfeil zeigt dir den Weg.", item.name), "hint")
				FX.pulse(navFace, 0.25)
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
		gotoControl.Holder.Visible = distance > 40 and (tutorialStep == 2 or tutorialStep == 3)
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
-- Ziel-Karte (Meilenstein + naechster Kauf)
-------------------------------------------------------------------------------
local MONEY_KEYS = { TotalEarned = true, Produced = true }
local currentGoal = nil -- { claim = bool, id = string }

local function formatProgress(questId: string, value: number): string
	local def = QuestConfig.MilestonesById[questId]
	if def and def.key and MONEY_KEYS[def.key] then
		return Config.formatMoney(value)
	end
	return tostring(math.floor(value))
end

-- naechstes Ziel aus dem Quest-System (Quiz-Ziele werden hier bewusst nicht gezeigt)
local function pickGoal()
	if not quests then
		return nil
	end
	local stage = state and state.stats and state.stats.stage or 0
	for _, m in quests.milestones do
		if m.done and not m.claimed then
			return { claim = true, quest = m }
		end
	end
	for _, r in quests.rounds do
		if r.available and r.done and not r.claimed then
			return { claim = true, quest = r, round = true }
		end
	end
	for _, m in quests.milestones do
		if not m.done and not m.claimed then
			local def = QuestConfig.MilestonesById[m.id]
			local skip = def ~= nil and def.key == "QuizCorrect"
			if def and (def.kind == "hatched" or def.kind == "pets") and stage < 3 then
				skip = true
			end
			if not skip then
				return { claim = false, quest = m }
			end
		end
	end
	return nil
end

-- Wo steht das Pad eines Items? (eigenes Grundstueck oder Kaufzentrum)
local function findPadModel(itemId: string): Model?
	local item = Config.ItemsById[itemId]
	if not item then
		return nil
	end
	if item.location == "plot" then
		local index = player:GetAttribute("PlotIndex")
		local plots = Workspace:FindFirstChild("KebabPlots")
		local plot = index and plots and plots:FindFirstChild("Plot" .. tostring(index))
		local pads = plot and plot:FindFirstChild("Pads")
		local pad = pads and pads:FindFirstChild("Pad_" .. itemId)
		return if pad and pad:IsA("Model") then pad else nil
	end
	local world = Workspace:FindFirstChild("KebabWorld")
	local shopPads = world and world:FindFirstChild("ShopPads")
	if shopPads then
		for _, d in shopPads:GetDescendants() do
			if d:IsA("Model") and d:GetAttribute("ItemId") == itemId then
				return d
			end
		end
	end
	return nil
end

-- Upgrade-Pad (rundes Feld neben der Theke) des eigenen Grundstuecks
local function findUpgradePad(upgradeId: string): Model?
	local index = player:GetAttribute("PlotIndex")
	local plots = Workspace:FindFirstChild("KebabPlots")
	local plot = index and plots and plots:FindFirstChild("Plot" .. tostring(index))
	local pads = plot and plot:FindFirstChild("Pads")
	local pad = pads and pads:FindFirstChild("UpPad_" .. upgradeId)
	return if pad and pad:IsA("Model") then pad else nil
end

-- Wegweiser zu einem Pad (aus den Menues: "📍 Zum Pad")
function ctx.navigate(kind: string, id: string): boolean
	local pad = if kind == "upgrade" then findUpgradePad(id) else findPadModel(id)
	local base = pad and pad:FindFirstChild("Base")
	if not base or not base:IsA("BasePart") then
		toast("Dieses Feld ist gerade nicht da – erst freischalten.", "warning")
		return false
	end
	local name = if kind == "upgrade" then (Config.UpgradesById[id] and Config.UpgradesById[id].name or id) else (Config.ItemsById[id] and Config.ItemsById[id].name or id)
	navTarget = { position = base.Position, itemId = if kind == "upgrade" then nil else id, started = os.clock() }
	closePanels()
	refreshArrow()
	toast(string.format("📍 Folge dem Pfeil zu „%s“ und stell dich aufs Feld.", name), "info")
	return true
end

local function padPosition(itemId: string): Vector3?
	local pad = findPadModel(itemId)
	local base = pad and pad:FindFirstChild("Base")
	return if base and base:IsA("BasePart") then base.Position else nil
end

-- Neu freigeschalteter Kauf: Umriss am Pad + "NEU!"-Zeiger (nach dem Tutorial)
local function showNewHint(itemId: string)
	local item = Config.ItemsById[itemId]
	if not item or settings.Arrow == false or tutorialActive() then
		return
	end
	task.spawn(function()
		-- das Pad entsteht auf dem Server im selben Moment; kurz darauf warten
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

local function updateGoalCard()
	-- Zeile 1: Meilenstein
	local goal = pickGoal()
	currentGoal = goal
	if goal then
		local q = goal.quest
		goalTitle.Text = if goal.claim then "🎁 " .. q.name .. " – geschafft!" else (q.desc or q.name)
		goalIconLabel.Text = if goal.claim then "🎁" else "🎯"
		goalReward.Text = if goal.claim then "" else ("+" .. Config.formatMoney(q.money or 0))
		claimControl.Holder.Visible = goal.claim
		if goal.claim then
			setGoalProgress(1, "Belohnung: +" .. Config.formatMoney(q.money or 0))
		else
			local target = math.max(1, q.target or 1)
			local progress = math.min(q.progress or 0, target)
			setGoalProgress(progress / target, formatProgress(q.id, progress) .. " / " .. formatProgress(q.id, target))
		end
	else
		goalTitle.Text = "🏆 Alle Meilensteine geschafft!"
		goalIconLabel.Text = "🏆"
		goalReward.Text = ""
		claimControl.Holder.Visible = false
		setGoalProgress(1, "")
	end
	-- Zeile 2: naechster Kauf
	local item = Config.nextGoal(owned)
	if item then
		local current = money()
		local affordable = current >= item.price
		buyLabel.Text = string.format("%s Nächster Kauf: %s %s", if affordable then "✅" else "🛒", Panels.ItemIcons[item.id] or "", item.name)
		buyLabel.TextColor3 = if affordable then T.Money else T.SubText
		setBuyProgress(current / item.price, if affordable then "Jetzt kaufbar!" else Config.formatMoney(math.min(current, item.price)) .. " / " .. Config.formatMoney(item.price))
		if affordable then
			if affordableGoal ~= item.id then
				affordableGoal = item.id
				affordableAt = os.clock()
				FX.pulse(goalCard, 0.06)
			end
		else
			affordableGoal = nil
		end
		navControl.Holder.Visible = true
	else
		affordableGoal = nil
		buyLabel.Text = "🏆 Alles gebaut! Verbessere deine Upgrades."
		setBuyProgress(1, "")
		navControl.Holder.Visible = false
	end
end

claimFace.Activated:Connect(function()
	if currentGoal and currentGoal.claim then
		local result = request("ClaimQuest", { id = currentGoal.quest.id })
		if result.ok then
			ctx.onReward(goalCard)
		elseif result.message then
			toast(result.message, "warning")
		end
	end
end)
goalButton.Activated:Connect(function()
	openPanel("Quests")
end)
buyRow.Activated:Connect(function()
	local item = Config.nextGoal(owned)
	if item then
		navTarget = { position = Vector3.zero, itemId = item.id, started = os.clock() }
		openPanel("Shop", { tab = item.category })
		navTarget = nil
	end
end)
navFace.Activated:Connect(function()
	local item = Config.nextGoal(owned)
	local position = item and padPosition(item.id)
	if item and position then
		navTarget = { position = position, itemId = item.id, started = os.clock() }
		refreshArrow()
		toast(string.format("📍 Folge dem Pfeil zu „%s“.", item.name), "info")
	elseif item then
		openPanel("Shop", { tab = item.category })
	end
end)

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
		local coinScale = coin:FindFirstChildOfClass("UIScale") or new("UIScale", { Parent = coin })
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
		updateGoalCard()
		StandBoard.refresh()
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
		customerWaitingSince = nil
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
	local stage = Config.Stages[s.stage]
	stageLabel.Text = string.format("🏢 Stufe %d · %s", s.stage, stage and stage.name or "")
	staffLabel.Text = "👨‍🍳 " .. s.staff
	incomeLabel.Text = "+" .. Config.formatMoney(s.estimatedIncome) .. "/s"
	updateMoney(newState.money)
	updateXP()
	if tutorialStep == nil then
		setTutorial(newState.tutorialStep, typeof(newState.tutorialTarget) == "Vector3" and newState.tutorialTarget or nil)
	elseif tutorialStep == 4 then
		bannerText.Text = tutorialText(4)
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
	updateGoalCard()
	refreshOpenPanel(true)
	StandBoard.refresh()
end

remotes:WaitForChild("State").OnClientEvent:Connect(applyState)
remotes:WaitForChild("Quests").OnClientEvent:Connect(function(snapshot)
	if type(snapshot) == "table" then
		quests = snapshot
		badges.Aufgaben(snapshot.claimable or 0)
		updateGoalCard()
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
		FX.pulse(goalCard, 0.08)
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
			subtitle = if bonus > 0 then string.format("Dein erster Verkauf + %s Startbonus. Jetzt verbesserst du deinen Stand!", Config.formatMoney(bonus)) else "Jetzt verbesserst du deinen Stand!",
			icon = "💰",
			color = T.Gold,
			sound = "reward",
		})
	end
	if payload.finished or (previous and previous < 5 and payload.step == 5 and previous >= 2) then
		FX.banner({
			title = "🎉 Du bist startklar!",
			subtitle = "Oben siehst du jederzeit dein nächstes Ziel. Viel Erfolg mit deinem Imperium!",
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
	if payload.kind == "build" and mine then
		local item = Config.ItemsById[payload.itemId]
		if item then
			local verb = if item.category == "Mitarbeiter" then "eingestellt" elseif item.category == "Gebäude" then "gebaut" else "gekauft"
			local important = item.category == "Gebäude" or item.category == "Mitarbeiter" or item.category == "Fahrzeuge"
			-- Kauf-Serie: jeder weitere Kauf kurz danach klingt etwas hoeher
			FX.comboSound("purchase")
			FX.banner({
				title = string.format("%s %s %s!", Panels.ItemIcons[item.id] or "🏗️", item.name, verb),
				subtitle = item.desc,
				icon = Panels.ItemIcons[item.id] or "🏗️",
				color = CATEGORY_COLORS[item.category] or T.Gold,
				duration = if important then nil else 1.8,
			})
		end
	elseif payload.kind == "upgrade" and mine then
		FX.comboSound("purchase")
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
		FX.pulse(stagePill, 0.2)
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

-- Selbst bedient: ein paar Muenzen fliegen vom Kunden zur Geldanzeige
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

-- Knoepfe in der Welt: Ei-Stationen, Quiz-Stand, Shop-Terminals
ProximityPromptService.PromptTriggered:Connect(function(prompt)
	local eggId = prompt:GetAttribute("OpenEgg")
	if type(eggId) == "string" then
		if not Hatch.isOpen() then
			openPanel("Pets", { egg = eggId })
		end
		return
	end
	if prompt:GetAttribute("OpenQuiz") then
		openPanel("Quiz", {})
		return
	end
	local tab = prompt:GetAttribute("OpenShopTab")
	if type(tab) == "string" then
		openPanel("Shop", { tab = tab })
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
		updateGoalCard()
	end
end)

-- CollectionService wird fuer kuenftige Erweiterungen bereitgehalten (getaggte Ziele)
local _ = CollectionService
