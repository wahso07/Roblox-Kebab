--[[
	KebabClient  (LocalScript)
	Ort: StarterPlayer > StarterPlayerScripts > KebabClient
	Benoetigt im selben Ordner: KebabUIKit, KebabPanels (ModuleScripts)

	Hauptoberflaeche:
	  * HUD: Geld (mit Zaehl-Animation und "+$"-Einblendung), Einnahmen/s,
	    Level mit XP-Balken, Unternehmensstufe, Mitarbeiter, naechstes Ziel
	  * Menueleisten links (Shop, Upgrades, Team, Pets, Aufgaben) und rechts
	    (Quiz, Robux, Uebersicht, Heim, Optionen) – Aufgaben mit Zaehler-Badge
	  * Meldungen (Kaeufe, Einnahmen, Freischaltungen, Belohnungen)
	  * Tutorial: Begruessung, Hinweisleiste, 3D-Pfeil, Zielmarkierung
	  * Weltknoepfe: Pet-Staende, Quiz-Stand und Shop-Terminals oeffnen Menues
	Alles skaliert fuer iPad, Handy und PC. Jede Aktion prueft der Server.
]]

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
local tutorialTarget: Vector3? = nil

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
	Position = UDim2.new(0.5, 0, 0, 170),
	Size = UDim2.fromOffset(500, 300),
	BackgroundTransparency = 1,
	ZIndex = 30,
	Parent = gui,
}, { new("UIListLayout", { Padding = UDim.new(0, 8), HorizontalAlignment = Enum.HorizontalAlignment.Center, SortOrder = Enum.SortOrder.LayoutOrder }) })
Kit.addScale(toastHolder)
Kit.onScale(function(s)
	toastHolder.Position = UDim2.new(0.5, 0, 0, 10 + 160 * s)
end)

local KIND = {
	success = { color = T.Green, icon = "✅" },
	error = { color = T.Red, icon = "⛔" },
	warning = { color = T.Orange, icon = "⚠️" },
	money = { color = Color3.fromRGB(205, 160, 30), icon = "💰" },
	stage = { color = T.Purple, icon = "🎉" },
	info = { color = T.Blue, icon = "ℹ️" },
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
		BackgroundColor3 = T.Panel,
		BackgroundTransparency = 0.04,
		LayoutOrder = toastOrder,
		Parent = toastHolder,
	}, { Kit.corner(14), Kit.stroke(style.color, 2.5), new("UIPadding", { PaddingTop = UDim.new(0, 10), PaddingBottom = UDim.new(0, 10), PaddingLeft = UDim.new(0, 58), PaddingRight = UDim.new(0, 14) }) })
	local icon = Kit.iconCircle(frame, style.icon, style.color, 36, UDim2.new(0, -48, 0, -2))
	local text = label({ Text = text, Font = Kit.BoldFont, TextSize = 17, TextWrapped = true, AutomaticSize = Enum.AutomaticSize.Y, Size = UDim2.new(1, 0, 0, 20), Parent = frame })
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
	task.delay(kind == "warning" and 9 or 4, function()
		if frame.Parent then
			Kit.tween(frame, 0.3, { BackgroundTransparency = 1 })
			Kit.tween(text, 0.3, { TextTransparency = 1 })
			Kit.tween(icon, 0.3, { BackgroundTransparency = 1 })
			task.wait(0.32)
			frame:Destroy()
		end
	end)
end

-------------------------------------------------------------------------------
-- HUD
-------------------------------------------------------------------------------
local hud = new("Frame", { Name = "HUD", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 6), Size = UDim2.fromOffset(470, 156), BackgroundTransparency = 1, Parent = gui })
Kit.addScale(hud)

local moneyPill = new("Frame", { Size = UDim2.fromOffset(470, 64), BackgroundColor3 = T.Panel, Parent = hud }, {
	Kit.corner(22), Kit.stroke(T.Gold, 3), Kit.gradient(T.PanelTop, T.Panel),
})
Kit.shadow(moneyPill, 4, 22, 0.55)
local coin = Kit.iconCircle(moneyPill, "💰", Color3.fromRGB(230, 170, 30), 50, UDim2.fromOffset(8, 7))
local moneyLabel = label({ Text = "$0", Font = Kit.TitleFont, TextSize = 38, TextColor3 = T.Money, TextStrokeTransparency = 0.45, Size = UDim2.new(1, -210, 1, 0), Position = UDim2.fromOffset(68, 0), Parent = moneyPill })
local incomeLabel = label({ Text = "+$0/s", Font = Kit.BoldFont, TextSize = 17, TextColor3 = T.SubText, TextXAlignment = Enum.TextXAlignment.Right, Size = UDim2.fromOffset(140, 64), Position = UDim2.new(1, -152, 0, 0), Parent = moneyPill })
local floatHolder = new("Frame", { Size = UDim2.fromOffset(200, 40), Position = UDim2.new(0, 68, 1, -8), BackgroundTransparency = 1, Parent = moneyPill })

local infoRow = new("Frame", { Position = UDim2.fromOffset(0, 72), Size = UDim2.fromOffset(470, 38), BackgroundTransparency = 1, Parent = hud })
local levelPill = new("Frame", { Size = UDim2.fromOffset(150, 38), BackgroundColor3 = T.Panel, Parent = infoRow }, { Kit.corner(14), Kit.stroke(T.Purple, 2) })
local levelLabel = label({ Text = "⭐ Lv 1", Font = Kit.TitleFont, TextSize = 17, Size = UDim2.fromOffset(64, 38), Position = UDim2.fromOffset(10, 0), Parent = levelPill })
local _, setXP = Kit.progressBar(levelPill, UDim2.fromOffset(72, 11), UDim2.fromOffset(68, 16), T.Purple)
local stagePill = new("Frame", { Position = UDim2.fromOffset(158, 0), Size = UDim2.fromOffset(234, 38), BackgroundColor3 = T.Panel, Parent = infoRow }, { Kit.corner(14), Kit.stroke(T.Orange, 2) })
local stageLabel = label({ Text = "🏢 Stufe 0", Font = Kit.BoldFont, TextSize = 15, TextTruncate = Enum.TextTruncate.AtEnd, Size = UDim2.new(1, -16, 1, 0), Position = UDim2.fromOffset(10, 0), Parent = stagePill })
local staffPill = new("Frame", { Position = UDim2.fromOffset(400, 0), Size = UDim2.fromOffset(70, 38), BackgroundColor3 = T.Panel, Parent = infoRow }, { Kit.corner(14), Kit.stroke(T.Teal, 2) })
local staffLabel = label({ Text = "👨‍🍳 0", Font = Kit.BoldFont, TextSize = 16, TextXAlignment = Enum.TextXAlignment.Center, Size = UDim2.fromScale(1, 1), Parent = staffPill })

local goalPill = new("Frame", { Position = UDim2.fromOffset(0, 116), Size = UDim2.fromOffset(470, 38), BackgroundColor3 = T.Panel, Parent = hud }, { Kit.corner(14), Kit.stroke(Color3.new(0, 0, 0), 1, 0.5) })
local goalLabel = label({ Text = "Nächstes Ziel: –", Font = Kit.BoldFont, TextSize = 13, TextTruncate = Enum.TextTruncate.AtEnd, Size = UDim2.new(1, -20, 0, 18), Position = UDim2.fromOffset(10, 2), Parent = goalPill })
local _, setGoal = Kit.progressBar(goalPill, UDim2.fromOffset(10, 21), UDim2.new(1, -20, 0, 12), T.Gold)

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

-------------------------------------------------------------------------------
-- Menueleisten
-------------------------------------------------------------------------------
local function menuColumn(name: string, anchorX: number, positionX: UDim)
	local column = new("Frame", {
		Name = name,
		AnchorPoint = Vector2.new(anchorX, 0.5),
		Position = UDim2.new(positionX, UDim.new(0.45, 0)),
		Size = UDim2.fromOffset(86, 5 * 88),
		BackgroundTransparency = 1,
		Parent = gui,
	}, { new("UIListLayout", { Padding = UDim.new(0, 10), SortOrder = Enum.SortOrder.LayoutOrder, HorizontalAlignment = Enum.HorizontalAlignment.Center }) })
	Kit.addScale(column)
	return column
end
local leftMenu = menuColumn("MenuLeft", 0, UDim.new(0, 10))
local rightMenu = menuColumn("MenuRight", 1, UDim.new(1, -10))

local badges = {}
local function menuButton(parent: Instance, order: number, icon: string, caption: string, color: Color3, onClick: () -> ())
	local button = Kit.button({ Name = caption, Color = color, Size = UDim2.fromOffset(84, 78), Radius = 18, LayoutOrder = order, Parent = parent }, onClick)
	label({ Text = icon, TextSize = 32, TextXAlignment = Enum.TextXAlignment.Center, Size = UDim2.new(1, 0, 0, 44), Position = UDim2.fromOffset(0, 4), Parent = button })
	label({ Text = caption, Font = Kit.BoldFont, TextSize = 13, TextStrokeTransparency = 0.5, TextXAlignment = Enum.TextXAlignment.Center, Size = UDim2.new(1, 0, 0, 20), Position = UDim2.fromOffset(0, 48), Parent = button })
	local badge = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(1, -6, 0, 6), Size = UDim2.fromOffset(28, 28), BackgroundColor3 = T.Red, Visible = false, ZIndex = 5, Parent = button }, {
		Kit.corner(14), Kit.stroke(Color3.new(1, 1, 1), 2),
	})
	local badgeText = label({ Text = "0", Font = Kit.TitleFont, TextSize = 16, TextXAlignment = Enum.TextXAlignment.Center, Size = UDim2.fromScale(1, 1), ZIndex = 6, Parent = badge })
	badges[caption] = function(count: number)
		badge.Visible = count > 0
		badgeText.Text = tostring(count)
	end
	return button
end
menuButton(leftMenu, 1, "🛒", "Shop", T.Red, function()
	openPanel("Shop")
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
	local result = request("TeleportHome")
	if not result.ok and result.message then
		toast(result.message, "warning")
	end
end)
menuButton(rightMenu, 5, "⚙️", "Optionen", T.Gray, function()
	openPanel("Settings")
end)

-------------------------------------------------------------------------------
-- Tutorial
-------------------------------------------------------------------------------
local TUTORIAL_TEXT = {
	[1] = "Folge dem goldenen Pfeil zu deinem eigenen Grundstück!",
	[2] = "Stell dich auf den grünen Baupunkt oder halte „Bauen“ gedrückt, um deinen ersten Dönerstand zu bauen.",
	[3] = "Ein Kunde kommt! Halte an der Theke „Döner verkaufen“ gedrückt, sobald er bestellt.",
	[4] = "Super! Kaufe jetzt dein erstes Upgrade – im 🛒 Shop oder unter ⬆️ Upgrades.",
}
local banner = new("Frame", {
	Name = "TutorialBanner",
	AnchorPoint = Vector2.new(0.5, 1),
	Position = UDim2.new(0.5, 0, 1, -16),
	Size = UDim2.fromOffset(580, 92),
	BackgroundColor3 = T.Panel,
	Visible = false,
	Parent = gui,
}, { Kit.corner(18), Kit.stroke(T.Gold, 3), Kit.gradient(T.PanelTop, T.Panel) })
Kit.addScale(banner)
Kit.shadow(banner, 5, 18, 0.55)
local bannerStepCircle = Kit.iconCircle(banner, "1", T.Gold, 58, UDim2.new(0, 14, 0.5, -29))
local bannerStepLabel = bannerStepCircle:FindFirstChildOfClass("TextLabel") :: TextLabel
local bannerText = label({ Text = "", Font = Kit.BoldFont, TextSize = 17, TextWrapped = true, Size = UDim2.new(1, -96, 0, 58), Position = UDim2.fromOffset(84, 6), Parent = banner })
local bannerDistance = label({ Text = "", TextSize = 14, TextColor3 = T.Gold, Size = UDim2.new(1, -96, 0, 22), Position = UDim2.fromOffset(84, 64), Parent = banner })

local function modal(title: string, text: string, buttons: { { text: string, color: Color3, onClick: () -> () } })
	local root = new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(580, 320),
		BackgroundColor3 = T.Panel,
		ZIndex = 40,
		Parent = gui,
	}, { Kit.corner(24), Kit.stroke(T.Gold, 4), Kit.gradient(T.PanelTop, T.Panel) })
	Kit.addScale(root)
	local shade = Kit.shadow(root, 8, 24, 0.5)
	Kit.iconCircle(root, "🥙", T.Red, 70, UDim2.new(0.5, -35, 0, -35))
	label({ Text = title, Font = Kit.TitleFont, TextSize = 30, TextColor3 = T.Gold, TextStrokeTransparency = 0.5, TextXAlignment = Enum.TextXAlignment.Center, TextWrapped = true, Size = UDim2.new(1, -40, 0, 64), Position = UDim2.fromOffset(20, 40), Parent = root })
	label({ Text = text, TextSize = 19, TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Center, TextYAlignment = Enum.TextYAlignment.Top, Size = UDim2.new(1, -60, 0, 110), Position = UDim2.fromOffset(30, 106), Parent = root })
	for i, spec in buttons do
		local width = #buttons == 1 and 260 or 220
		local x = #buttons == 1 and 0.5 or (i == 1 and 0.28 or 0.72)
		Kit.button({ Text = spec.text, TextSize = 22, Color = spec.color, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(x, 0, 1, -18), Size = UDim2.fromOffset(width, 62), Parent = root }, function()
			root:Destroy()
			shade:Destroy()
			spec.onClick()
		end)
	end
	return root
end

local welcomeShown, completionShown = false, false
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

-- 3D-Pfeil aus drei Winkeln (">"), nur auf diesem Geraet sichtbar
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

local function buildMarker(position: Vector3): Model
	local model = Instance.new("Model")
	model.Name = "KebabTutorialMarker"
	local ring = localPart("Ring", Vector3.new(0.3, 12, 12), T.Gold, 0.45)
	ring.Shape = Enum.PartType.Cylinder
	ring.CFrame = CFrame.new(position - Vector3.new(0, 0.6, 0)) * CFrame.Angles(0, 0, math.rad(90))
	ring.Parent = model
	local beacon = localPart("Beacon", Vector3.new(1.2, 60, 1.2), T.Gold, 0.6)
	beacon.CFrame = CFrame.new(position + Vector3.new(0, 30, 0))
	beacon.Parent = model
	local billboard = new("BillboardGui", { Size = UDim2.fromOffset(220, 60), StudsOffset = Vector3.new(0, 7, 0), AlwaysOnTop = true, LightInfluence = 0, Parent = ring })
	label({ Text = "⬇ HIER ⬇", Font = Kit.TitleFont, TextSize = 30, TextColor3 = T.Gold, TextStrokeTransparency = 0.3, TextXAlignment = Enum.TextXAlignment.Center, Size = UDim2.fromScale(1, 1), Parent = billboard })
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
		modal("Willkommen bei Build a Kebab Empire!", "Hier baust du dein eigenes Dönerimperium auf – vom kleinen Stand bis zur riesigen Fabrik. Lass uns mit deinem ersten Dönerstand beginnen!", {
			{ text = "Überspringen", color = T.Gray, onClick = function()
				request("Tutorial", { action = "skip" })
			end },
			{ text = "Los geht's!", color = T.Green, onClick = function()
				request("Tutorial", { action = "continue" })
			end },
		})
	end
	if step >= 1 and step <= 4 then
		banner.Visible = true
		bannerStepLabel.Text = tostring(step)
		bannerText.Text = TUTORIAL_TEXT[step]
	else
		banner.Visible = false
	end
	if step == 5 and previousStep == 4 and not completionShown then
		completionShown = true
		modal("🎉 Tutorial abgeschlossen!", "Verdiene Geld, erledige Aufgaben, löse das Döner-Quiz, hol dir Pets am Brunnen und baue dein Imperium bis zur Fabrik und Zentrale aus!", {
			{ text = "Weiter", color = T.Green, onClick = function() end },
		})
	end
	previousStep = step
	destroyArrow()
	if tutorialTarget and settings.Arrow ~= false and step >= 1 and step <= 3 then
		arrowModel = buildArrow()
		marker = buildMarker(tutorialTarget)
	end
end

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
	bannerDistance.Text = distance > 8 and string.format("📍 Noch %d m", math.floor(distance / 3.5 + 0.5)) or "📍 Du bist da!"
	local visible = distance > 14
	local direction = distance > 0.1 and flat.Unit or Vector3.new(0, 0, -1)
	local base = root.Position + direction * 6 + Vector3.new(0, 1.2 + math.sin(os.clock() * 4) * 0.35, 0)
	local facing = CFrame.lookAt(base, base + direction)
	for _, part in arrowModel:GetChildren() do
		if part:IsA("BasePart") then
			local i = part:GetAttribute("Index") :: number
			local side = part:GetAttribute("Side") :: number
			local tip = Vector3.new(0, 0, -1.0 - i * 1.4)
			local back = Vector3.new(side * 1.1, 0, -i * 1.4 + 0.2)
			part.CFrame = facing * CFrame.lookAt((tip + back) / 2, tip)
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
	local goal = Config.nextGoal(owned)
	if goal then
		setGoal(newMoney / goal.price, Config.formatMoney(math.min(newMoney, goal.price)) .. " / " .. Config.formatMoney(goal.price))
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
	local goal = Config.nextGoal(owned)
	goalLabel.Text = goal and string.format("🎯 Nächstes Ziel: %s %s", Panels.ItemIcons[goal.id] or "", goal.name) or "🏆 Alles gebaut! Verbessere deine Upgrades."
	updateMoney(newState.money)
	if not goal then
		setGoal(1, "Maximal")
	end
	updateXP()
	if tutorialStep == nil then
		tutorialStep = newState.tutorialStep
		tutorialTarget = typeof(newState.tutorialTarget) == "Vector3" and newState.tutorialTarget or nil
		updateTutorialUI()
	end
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
	if type(payload) == "table" and type(payload.text) == "string" then
		-- Servermeldungen ueber seltene Pets anderer Spieler sind abschaltbar
		if payload.announce and settings.RareAnnounce == false then
			return
		end
		toast(payload.text, payload.kind)
	end
end)
remotes:WaitForChild("Tutorial").OnClientEvent:Connect(function(payload)
	if type(payload) ~= "table" then
		return
	end
	tutorialStep = payload.step
	tutorialTarget = typeof(payload.target) == "Vector3" and payload.target or nil
	updateTutorialUI()
end)

player:GetAttributeChangedSignal("Money"):Connect(function()
	local value = player:GetAttribute("Money")
	if type(value) == "number" then
		updateMoney(value)
		refreshOpenPanel(false)
	end
end)
player:GetAttributeChangedSignal("XP"):Connect(updateXP)

-- Knoepfe in der Welt: Pet-Staende, Quiz-Stand, Shop-Terminals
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
	end
end)
