--[[
	KebabPanels  (ModuleScript)
	Ort: StarterPlayer > StarterPlayerScripts > KebabPanels

	Alle Menues (Panels) des Spiels. Wird von KebabClient mit einem
	Kontext-Objekt (ctx) aufgerufen. Jede Aktion geht ueber ctx.request an den
	Server (RemoteFunction "Request") – der Server prueft alles.

	Panels: Shop (Gebaeude, Maschinen, Mitarbeiter, Fahrzeuge, Deko, Upgrades),
	        Team (Mitarbeiter + Aufgaben), Quests, Quiz, Pets, Robux,
	        Uebersicht, Optionen
]]

local MarketplaceService = game:GetService("MarketplaceService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Kit = require(script.Parent:WaitForChild("KebabUIKit"))
local Config = require(ReplicatedStorage:WaitForChild("KebabConfig"))
local PetConfig = require(ReplicatedStorage:WaitForChild("KebabPetConfig"))
local PetModels = require(ReplicatedStorage:WaitForChild("KebabPetModels"))

local T = Kit.Theme
local new, label = Kit.new, Kit.label

local Panels = {}

Panels.ItemIcons = {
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
local CATEGORY_STYLE = {
	["Gebäude"] = { icon = "🏗️", color = T.Orange },
	["Maschinen"] = { icon = "⚙️", color = T.Blue },
	["Mitarbeiter"] = { icon = "👨‍🍳", color = T.Teal },
	["Fahrzeuge"] = { icon = "🚚", color = T.Purple },
	["Dekoration"] = { icon = "🌷", color = T.Pink },
	["Upgrades"] = { icon = "⬆️", color = T.Green },
}
Panels.CategoryStyle = CATEGORY_STYLE

local function fmtSeconds(value: number): string
	return string.format("%.1fs", value)
end

local function fmtClock(seconds: number): string
	seconds = math.max(0, math.floor(seconds))
	return string.format("%d:%02d", seconds // 60, seconds % 60)
end

function Panels.build(ctx)
	local registry = {}

	---------------------------------------------------------------------------
	-- Panel-Geruest
	---------------------------------------------------------------------------
	local function createPanel(name: string, title: string, icon: string, color: Color3)
		local root = new("Frame", {
			Name = name .. "Panel",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.53),
			Size = UDim2.fromOffset(820, 560),
			BackgroundColor3 = T.Panel,
			Visible = false,
			ZIndex = 10,
			Parent = ctx.gui,
		}, { Kit.corner(22), Kit.stroke(Kit.lighten(color, 0.2), 3), Kit.gradient(T.PanelTop, T.Panel) })
		Kit.addScale(root)
		local header = new("Frame", {
			Name = "Header",
			Size = UDim2.new(1, 0, 0, 66),
			BackgroundColor3 = color,
			Parent = root,
		}, { Kit.corner(22), Kit.gradient(Kit.lighten(color, 0.2), Kit.darken(color, 0.1)) })
		new("Frame", { Position = UDim2.new(0, 0, 1, -22), Size = UDim2.new(1, 0, 0, 22), BackgroundColor3 = Kit.darken(color, 0.1), BorderSizePixel = 0, Parent = header })
		Kit.iconCircle(header, icon, Kit.darken(color, 0.25), 50, UDim2.fromOffset(12, 8))
		label({ Text = title, Font = Kit.TitleFont, TextSize = 30, TextStrokeTransparency = 0.55, Size = UDim2.new(1, -200, 1, 0), Position = UDim2.fromOffset(74, 0), Parent = header })
		Kit.button({
			Text = "✕",
			TextSize = 26,
			Color = T.DarkRed,
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, -12, 0.5, 0),
			Size = UDim2.fromOffset(52, 52),
			Parent = header,
		}, function()
			ctx.closePanels()
		end)
		local body = new("Frame", {
			Name = "Body",
			Position = UDim2.fromOffset(16, 78),
			Size = UDim2.new(1, -32, 1, -92),
			BackgroundTransparency = 1,
			Parent = root,
		})
		local panel = { root = root, body = body, refresh = function() end, name = name }
		registry[name] = panel
		return panel
	end

	local function scrollList(parent: Instance, position: UDim2, size: UDim2): ScrollingFrame
		return new("ScrollingFrame", {
			Position = position,
			Size = size,
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			ScrollBarThickness = 8,
			ScrollBarImageColor3 = T.Gold,
			CanvasSize = UDim2.new(),
			AutomaticCanvasSize = Enum.AutomaticSize.Y,
			ScrollingDirection = Enum.ScrollingDirection.Y,
			Parent = parent,
		}, {
			new("UIListLayout", { Padding = UDim.new(0, 10), SortOrder = Enum.SortOrder.LayoutOrder }),
			new("UIPadding", { PaddingRight = UDim.new(0, 12), PaddingBottom = UDim.new(0, 10), PaddingTop = UDim.new(0, 2) }),
		})
	end

	local function clear(container: Instance)
		for _, child in container:GetChildren() do
			if child:IsA("GuiObject") then
				child:Destroy()
			end
		end
	end

	-- Tab-Leiste; onSelect(tabName)
	local function tabBar(parent: Instance, tabs: { { name: string, text: string, color: Color3 } }, onSelect: (string) -> ())
		local bar = new("Frame", { Size = UDim2.new(1, 0, 0, 50), BackgroundTransparency = 1, Parent = parent }, {
			new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }),
		})
		local buttons = {}
		local width = math.floor((788 - (#tabs - 1) * 8) / #tabs)
		for i, tab in tabs do
			buttons[tab.name] = select(2, Kit.button({ Text = tab.text, TextSize = 16, Font = Kit.BoldFont, Color = T.CardTop, Size = UDim2.fromOffset(width, 46), LayoutOrder = i, Parent = bar }, function()
				onSelect(tab.name)
			end))
		end
		local function highlight(selected: string)
			for _, tab in tabs do
				buttons[tab.name].SetColor(tab.name == selected and tab.color or T.CardTop)
			end
		end
		return bar, highlight
	end

	-- Standard-Karte: Symbol links, Text Mitte, Preis + Knopf rechts
	local function card(parent: Instance, order: number, height: number, icon: string, iconColor: Color3, title: string, desc: string, info: string?, infoColor: Color3?)
		local frame = new("Frame", {
			Size = UDim2.new(1, 0, 0, height),
			BackgroundColor3 = T.Card,
			LayoutOrder = order,
			Parent = parent,
		}, { Kit.corner(16), Kit.gradient(T.CardTop, T.Card), Kit.stroke(Color3.new(0, 0, 0), 1.5, 0.6) })
		Kit.iconCircle(frame, icon, iconColor, 64, UDim2.new(0, 12, 0.5, -32))
		label({ Text = title, Font = Kit.TitleFont, TextSize = 22, TextTruncate = Enum.TextTruncate.AtEnd, Size = UDim2.new(1, -300, 0, 28), Position = UDim2.fromOffset(88, 8), Parent = frame })
		label({ Text = desc, TextSize = 15, TextColor3 = T.SubText, TextWrapped = true, TextYAlignment = Enum.TextYAlignment.Top, Size = UDim2.new(1, -300, 0, 38), Position = UDim2.fromOffset(88, 38), Parent = frame })
		if info then
			label({ Text = info, Font = Kit.BoldFont, TextSize = 14, TextColor3 = infoColor or T.Gold, TextTruncate = Enum.TextTruncate.AtEnd, Size = UDim2.new(1, -300, 0, 20), Position = UDim2.new(0, 88, 1, -28), Parent = frame })
		end
		return frame
	end

	local function cardAction(frame: Frame, price: string, text: string, color: Color3, enabled: boolean, onClick: (() -> ())?)
		if price ~= "" then
			label({ Text = price, Font = Kit.TitleFont, TextSize = 22, TextColor3 = T.Money, TextStrokeTransparency = 0.6, TextXAlignment = Enum.TextXAlignment.Right, Size = UDim2.fromOffset(180, 28), Position = UDim2.new(1, -196, 0, 10), Parent = frame })
		end
		return Kit.button({
			Text = text,
			TextSize = 18,
			Color = color,
			Enabled = enabled,
			Size = UDim2.fromOffset(180, 50),
			Position = UDim2.new(1, -196, 1, -62),
			Parent = frame,
		}, function()
			if onClick then
				onClick()
			end
		end)
	end

	local function act(action: string, payload: { [string]: any }?, after: (() -> ())?)
		local result = ctx.request(action, payload)
		if not result.ok and result.message then
			ctx.toast(result.message, "error")
		end
		if after then
			after()
		end
		return result
	end

	local function ownedSet(): { [string]: boolean }
		return ctx.ownedSet()
	end

	local function money(): number
		return ctx.money()
	end

	---------------------------------------------------------------------------
	-- SHOP (inkl. Upgrades)
	---------------------------------------------------------------------------
	do
		local panel = createPanel("Shop", "Shop", "🛒", T.Red)
		local current = "Gebäude"
		local tabs = {}
		for _, name in { "Gebäude", "Maschinen", "Mitarbeiter", "Fahrzeuge", "Dekoration", "Upgrades" } do
			local style = CATEGORY_STYLE[name]
			table.insert(tabs, { name = name, text = style.icon .. " " .. name, color = style.color })
		end
		local list
		local _, highlight = tabBar(panel.body, tabs, function(name)
			current = name
			panel.refresh()
		end)
		list = scrollList(panel.body, UDim2.fromOffset(0, 60), UDim2.new(1, 0, 1, -60))

		local function renderUpgrades()
			local state = ctx.getState()
			local levels = state and state.upgrades or {}
			for order, upgrade in Config.Upgrades do
				local level = levels[upgrade.id] or 0
				local cost = Config.upgradeCost(upgrade.id, level)
				local missing = Config.missingRequirements(upgrade.requires, ownedSet())
				local info, infoColor
				if #missing > 0 then
					info, infoColor = "🔒 " .. Config.requirementText(missing), Color3.fromRGB(245, 150, 130)
				elseif not cost then
					info, infoColor = "Maximalstufe erreicht", T.Money
				else
					info, infoColor = ctx.upgradeEffect(upgrade.id), T.Gold
				end
				local frame = card(list, order, 118, upgrade.icon, T.Green, string.format("%s  ·  %d/%d", upgrade.name, level, upgrade.maxLevel), upgrade.desc, info, infoColor)
				if #missing > 0 then
					cardAction(frame, cost and Config.formatMoney(cost) or "", "🔒 Gesperrt", T.Gray, false)
				elseif not cost then
					cardAction(frame, "", "MAX", T.Gray, false)
				elseif money() >= cost then
					cardAction(frame, Config.formatMoney(cost), "Verbessern", T.Green, true, function()
						act("BuyUpgrade", { id = upgrade.id })
					end)
				else
					cardAction(frame, Config.formatMoney(cost), "Fehlt " .. Config.formatMoney(cost - money()), T.Orange, false)
				end
			end
		end

		function panel.refresh(opts)
			if opts and opts.tab then
				current = opts.tab
			end
			highlight(current)
			clear(list)
			if current == "Upgrades" then
				renderUpgrades()
				return
			end
			local owned = ownedSet()
			local items = {}
			for _, item in Config.Items do
				if item.category == current then
					table.insert(items, item)
				end
			end
			local rank = { available = 0, locked = 1, owned = 2 }
			table.sort(items, function(a, b)
				local sa, sb = Config.itemStatus(a, owned), Config.itemStatus(b, owned)
				if sa ~= sb then
					return rank[sa] < rank[sb]
				end
				return a.order < b.order
			end)
			local style = CATEGORY_STYLE[current]
			for order, item in items do
				local status, missing = Config.itemStatus(item, owned)
				local info = item.location == "center" and "📍 Pad im Kaufzentrum am Kreisverkehr" or "📍 Pad auf deinem Grundstück"
				local infoColor = T.Gold
				if status == "locked" then
					info, infoColor = "🔒 " .. Config.requirementText(missing), Color3.fromRGB(245, 150, 130)
				elseif status == "owned" then
					info, infoColor = "✓ Bereits gebaut", T.Money
				end
				local frame = card(list, order, 118, Panels.ItemIcons[item.id] or style.icon, style.color, item.name, item.desc, info, infoColor)
				Kit.chip(frame, "Stufe " .. item.stage, Kit.darken(style.color, 0.2), UDim2.new(1, -290, 0, 12))
				local price = Config.formatMoney(item.price)
				if status == "owned" then
					cardAction(frame, price, "✓ Gekauft", T.Gray, false)
				elseif status == "locked" then
					cardAction(frame, price, "🔒 Gesperrt", T.Gray, false)
				elseif money() >= item.price then
					cardAction(frame, price, "Kaufen", T.Green, true, function()
						act("BuyItem", { id = item.id })
					end)
				else
					cardAction(frame, price, "Fehlt " .. Config.formatMoney(item.price - money()), T.Orange, false)
				end
			end
		end
	end

	---------------------------------------------------------------------------
	-- TEAM (Mitarbeiter und Aufgaben)
	---------------------------------------------------------------------------
	do
		local panel = createPanel("Team", "Mitarbeiter", "👨‍🍳", T.Teal)
		local list = scrollList(panel.body, UDim2.fromOffset(0, 0), UDim2.fromScale(1, 1))
		local TASKS = { "Küche", "Kühlhaus", "Produktion", "Fabrik", "Verpackung", "Logistik", "Zentrale" }

		function panel.refresh()
			clear(list)
			local state = ctx.getState()
			if not state then
				return
			end
			local s = state.stats
			-- Zuteilung Theke / Produktion
			local top = new("Frame", { Size = UDim2.new(1, 0, 0, 150), BackgroundColor3 = T.Card, LayoutOrder = 1, Parent = list }, { Kit.corner(16), Kit.gradient(T.CardTop, T.Card) })
			label({ Text = string.format("👥 Team: %d Mitarbeiter", s.staff), Font = Kit.TitleFont, TextSize = 24, Size = UDim2.new(1, -24, 0, 32), Position = UDim2.fromOffset(16, 10), Parent = top })
			label({
				Text = string.format("An der Theke: %d von %d Schaltern  ·  In der Produktion: %d (+%d%% Produktion)", s.servingStaff, s.slots, s.extraStaff, s.extraStaff * 8),
				TextSize = 15, TextColor3 = T.SubText, TextWrapped = true, Size = UDim2.new(1, -24, 0, 22), Position = UDim2.fromOffset(16, 44), Parent = top,
			})
			label({
				Text = state.staffCounter < 0 and "Einteilung: automatisch (alle Schalter zuerst)" or ("Einteilung: " .. state.staffCounter .. " an der Theke (manuell)"),
				Font = Kit.BoldFont, TextSize = 15, TextColor3 = T.Gold, Size = UDim2.new(1, -24, 0, 22), Position = UDim2.fromOffset(16, 68), Parent = top,
			})
			local maxCounter = math.min(s.staff, s.slots)
			local currentCounter = state.staffCounter < 0 and s.servingStaff or state.staffCounter
			local buttons = new("Frame", { Position = UDim2.fromOffset(16, 96), Size = UDim2.new(1, -32, 0, 48), BackgroundTransparency = 1, Parent = top }, {
				new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 10), SortOrder = Enum.SortOrder.LayoutOrder }),
			})
			Kit.button({ Text = "− Theke", TextSize = 17, Color = T.Orange, Enabled = s.staff > 0 and currentCounter > 0, Size = UDim2.fromOffset(170, 46), LayoutOrder = 1, Parent = buttons }, function()
				act("SetStaffCounter", { value = currentCounter - 1 })
			end)
			Kit.button({ Text = "+ Theke", TextSize = 17, Color = T.Blue, Enabled = currentCounter < maxCounter, Size = UDim2.fromOffset(170, 46), LayoutOrder = 2, Parent = buttons }, function()
				act("SetStaffCounter", { value = currentCounter + 1 })
			end)
			Kit.button({ Text = "Automatisch", TextSize = 17, Color = T.Green, Enabled = state.staffCounter >= 0, Size = UDim2.fromOffset(170, 46), LayoutOrder = 3, Parent = buttons }, function()
				act("SetStaffCounter", { value = -1 })
			end)

			-- einzelne Mitarbeiter mit Aufgabe
			local owned = ownedSet()
			local index, extraIndex = 0, 0
			local order = 2
			for _, item in Config.Items do
				if item.category == "Mitarbeiter" then
					order += 1
					local status, missing = Config.itemStatus(item, owned)
					if status == "owned" then
						index += 1
						local task
						if index <= s.servingStaff then
							task = "🧾 Aufgabe: Schalter " .. index .. " – bedient Kunden automatisch"
						else
							extraIndex += 1
							task = "🏭 Aufgabe: " .. (TASKS[extraIndex] or "Produktion") .. " – +8% Produktion"
						end
						local frame = card(list, order, 100, Panels.ItemIcons[item.id] or "👨‍🍳", T.Teal, item.name, item.desc, task, T.Money)
						Kit.chip(frame, "Angestellt", T.Green, UDim2.new(1, -140, 0.5, -11))
					else
						local frame = card(list, order, 118, Panels.ItemIcons[item.id] or "👨‍🍳", T.Gray, item.name, item.desc,
							status == "locked" and ("🔒 " .. Config.requirementText(missing)) or "📍 Einstellen im Kaufzentrum oder hier", status == "locked" and Color3.fromRGB(245, 150, 130) or T.Gold)
						if status == "available" then
							local affordable = money() >= item.price
							cardAction(frame, Config.formatMoney(item.price), affordable and "Einstellen" or ("Fehlt " .. Config.formatMoney(item.price - money())), affordable and T.Green or T.Orange, affordable, function()
								act("BuyItem", { id = item.id })
							end)
						else
							cardAction(frame, Config.formatMoney(item.price), "🔒 Gesperrt", T.Gray, false)
						end
					end
				end
			end
			-- Schulung
			local training = Config.UpgradesById.training
			local level = state.upgrades.training or 0
			local cost = Config.upgradeCost("training", level)
			local frame = card(list, 100, 118, "🎓", T.Purple, string.format("%s  ·  %d/%d", training.name, level, training.maxLevel), training.desc,
				string.format("Bedienzeit der Mitarbeiter: %s", fmtSeconds(s.staffServeTime)), T.Gold)
			local unlocked = #Config.missingRequirements(training.requires, owned) == 0
			if not unlocked then
				cardAction(frame, "", "🔒 Gesperrt", T.Gray, false)
			elseif not cost then
				cardAction(frame, "", "MAX", T.Gray, false)
			else
				cardAction(frame, Config.formatMoney(cost), "Schulen", T.Purple, money() >= cost, function()
					act("BuyUpgrade", { id = "training" })
				end)
			end
		end
	end

	---------------------------------------------------------------------------
	-- QUESTS
	---------------------------------------------------------------------------
	do
		local panel = createPanel("Quests", "Aufgaben", "📜", T.Orange)
		local current = "rounds"
		local _, highlight = tabBar(panel.body, {
			{ name = "rounds", text = "🔁 Aufgaben", color = T.Orange },
			{ name = "milestones", text = "🏆 Meilensteine", color = T.Gold },
		}, function(name)
			current = name
			panel.refresh()
		end)
		local list = scrollList(panel.body, UDim2.fromOffset(0, 60), UDim2.new(1, 0, 1, -60))

		local function questCard(order: number, quest, repeatable: boolean)
			local frame = new("Frame", { Size = UDim2.new(1, 0, 0, 120), BackgroundColor3 = T.Card, LayoutOrder = order, Parent = list }, {
				Kit.corner(16), Kit.gradient(T.CardTop, T.Card), Kit.stroke(quest.done and not quest.claimed and T.Gold or Color3.new(0, 0, 0), quest.done and not quest.claimed and 2.5 or 1.5, quest.done and not quest.claimed and 0 or 0.6),
			})
			local icon = quest.claimed and "✅" or (quest.done and "🎁" or (repeatable and "🔁" or "🏆"))
			Kit.iconCircle(frame, icon, quest.claimed and T.Gray or (repeatable and T.Orange or T.Gold), 60, UDim2.new(0, 12, 0, 12))
			label({ Text = quest.name, Font = Kit.TitleFont, TextSize = 21, Size = UDim2.new(1, -300, 0, 26), Position = UDim2.fromOffset(84, 8), Parent = frame })
			label({ Text = quest.desc or "", TextSize = 15, TextColor3 = T.SubText, TextWrapped = true, Size = UDim2.new(1, -300, 0, 22), Position = UDim2.fromOffset(84, 36), Parent = frame })
			if quest.available ~= false and quest.target then
				local _, set = Kit.progressBar(frame, UDim2.fromOffset(84, 64), UDim2.new(1, -300, 0, 18), quest.done and T.Green or T.Blue)
				local progressText
				if quest.target >= 1000 then
					progressText = Config.formatMoney(quest.progress):gsub("%$", "") .. " / " .. Config.formatMoney(quest.target):gsub("%$", "")
				else
					progressText = quest.progress .. " / " .. quest.target
				end
				set(quest.progress / quest.target, progressText)
				label({
					Text = string.format("Belohnung: 💰 %s  ·  ⭐ %d XP", Config.formatMoney(quest.money or 0), quest.xp or 0),
					Font = Kit.BoldFont, TextSize = 14, TextColor3 = T.Gold, Size = UDim2.new(1, -300, 0, 20), Position = UDim2.fromOffset(84, 90), Parent = frame,
				})
			end
			local text, color, enabled = "Läuft …", T.Gray, false
			if quest.available == false then
				text = "🔒 Gesperrt"
			elseif quest.claimed then
				if repeatable then
					text = "Neu in " .. fmtClock(quest.readyIn or 0)
				else
					text = "✓ Abgeholt"
				end
			elseif quest.done then
				text, color, enabled = "🎁 Abholen", T.Green, true
			end
			Kit.button({ Text = text, TextSize = 18, Color = color, Enabled = enabled, Size = UDim2.fromOffset(180, 52), AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -16, 0.5, 0), Parent = frame }, function()
				act("ClaimQuest", { id = quest.id })
			end)
		end

		function panel.refresh(opts)
			if opts and opts.tab then
				current = opts.tab
			end
			highlight(current)
			clear(list)
			local quests = ctx.getQuests()
			if not quests then
				return
			end
			if current == "rounds" then
				local hint = new("Frame", { Size = UDim2.new(1, 0, 0, 48), BackgroundColor3 = T.Inset, LayoutOrder = 0, Parent = list }, { Kit.corner(12), Kit.pad(8) })
				label({ Text = "🔁 Wiederholbare Aufgaben: Nach dem Abholen startet nach 5 Minuten eine neue Runde mit neuem Ziel.", TextWrapped = true, TextSize = 14, TextColor3 = T.SubText, Size = UDim2.fromScale(1, 1), Parent = hint })
				for _, quest in quests.rounds do
					questCard(quest.order, quest, true)
				end
			else
				local sorted = table.clone(quests.milestones)
				local function rank(q)
					if q.done and not q.claimed then
						return 0
					elseif not q.claimed then
						return 1
					end
					return 2
				end
				table.sort(sorted, function(a, b)
					if rank(a) ~= rank(b) then
						return rank(a) < rank(b)
					end
					return a.order < b.order
				end)
				for i, quest in sorted do
					questCard(i, quest, false)
				end
			end
		end
	end

	---------------------------------------------------------------------------
	-- QUIZ
	---------------------------------------------------------------------------
	do
		local panel = createPanel("Quiz", "Döner-Quiz", "❓", T.Purple)
		local view = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Parent = panel.body })
		local cooldownEnds = 0
		local question = nil -- aktuelle Frage vom Server
		local busy = false

		local function showMenu()
			clear(view)
			question = nil
			local state = ctx.getState()
			local quiz = state and state.quiz or { total = 0, rewarded = 0, correct = 0, nextIn = 0 }
			Kit.iconCircle(view, "🥙", T.Purple, 110, UDim2.new(0.5, -55, 0, 6))
			label({ Text = "Teste dein Döner- und Unternehmerwissen!", Font = Kit.TitleFont, TextSize = 26, TextXAlignment = Enum.TextXAlignment.Center, Size = UDim2.new(1, 0, 0, 34), Position = UDim2.fromOffset(0, 124), Parent = view })
			label({
				Text = string.format("Jede Frage bringt einmalig Geld und XP. Gelöst: %d von %d  ·  Richtig beantwortet insgesamt: %d", quiz.rewarded, quiz.total, quiz.correct or 0),
				TextSize = 16, TextColor3 = T.SubText, TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Center, Size = UDim2.new(1, -40, 0, 44), Position = UDim2.fromOffset(20, 160), Parent = view,
			})
			local _, setProgress = Kit.progressBar(view, UDim2.new(0.5, -220, 0, 210), UDim2.fromOffset(440, 22), T.Purple)
			setProgress(quiz.total > 0 and quiz.rewarded / quiz.total or 0, string.format("%d / %d belohnt", quiz.rewarded, quiz.total))
			local waitLabel = label({ Text = "", Font = Kit.BoldFont, TextSize = 17, TextColor3 = T.Gold, TextXAlignment = Enum.TextXAlignment.Center, Size = UDim2.new(1, 0, 0, 24), Position = UDim2.fromOffset(0, 246), Parent = view })
			local row = new("Frame", { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 282), Size = UDim2.fromOffset(4 * 178 + 3 * 12, 64), BackgroundTransparency = 1, Parent = view }, {
				new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 12), SortOrder = Enum.SortOrder.LayoutOrder }),
			})
			local buttons = {}
			local choices = {
				{ text = "🟢 Leicht", difficulty = 1, color = T.Green },
				{ text = "🟡 Mittel", difficulty = 2, color = T.Orange },
				{ text = "🔴 Schwer", difficulty = 3, color = T.Red },
				{ text = "🎲 Zufall", difficulty = nil, color = T.Blue },
			}
			for i, choice in choices do
				buttons[i] = select(2, Kit.button({ Text = choice.text, TextSize = 20, Color = choice.color, Size = UDim2.fromOffset(178, 60), LayoutOrder = i, Parent = row }, function()
					Panels.startQuestion(choice.difficulty)
				end))
			end
			label({ Text = "💡 Tipp: Der Quiz-Stand steht am Brunnen in der Mitte der Stadt.", TextSize = 14, TextColor3 = T.SubText, TextXAlignment = Enum.TextXAlignment.Center, Size = UDim2.new(1, 0, 0, 20), Position = UDim2.new(0, 0, 1, -26), Parent = view })
			-- Countdown bis zur naechsten Frage
			task.spawn(function()
				while waitLabel.Parent do
					local remaining = cooldownEnds - os.clock()
					for _, b in buttons do
						b.SetEnabled(remaining <= 0)
					end
					waitLabel.Text = remaining > 0 and string.format("⏳ Nächste Frage in %d Sekunden", math.ceil(remaining)) or "Wähle einen Schwierigkeitsgrad:"
					task.wait(0.25)
				end
			end)
		end

		local function showQuestion(q)
			clear(view)
			question = q
			busy = false
			Kit.chip(view, q.topic or "Quiz", T.Blue, UDim2.fromOffset(4, 4))
			Kit.chip(view, q.difficultyName or "", q.difficulty == 3 and T.Red or (q.difficulty == 2 and T.Orange or T.Green), UDim2.fromOffset(140, 4))
			label({
				Text = q.practice and "Übungsmodus: nur XP" or string.format("Belohnung: 💰 %s · ⭐ %d XP", Config.formatMoney(q.rewardMoney or 0), q.rewardXP or 0),
				Font = Kit.BoldFont, TextSize = 15, TextColor3 = T.Gold, TextXAlignment = Enum.TextXAlignment.Right, Size = UDim2.new(1, -8, 0, 22), Position = UDim2.fromOffset(0, 4), Parent = view,
			})
			local qBox = new("Frame", { Position = UDim2.fromOffset(0, 36), Size = UDim2.new(1, 0, 0, 110), BackgroundColor3 = T.Inset, Parent = view }, { Kit.corner(16), Kit.pad(14) })
			label({ Text = q.question, Font = Kit.TitleFont, TextSize = 24, TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Center, Size = UDim2.fromScale(1, 1), Parent = qBox })
			local grid = new("Frame", { Position = UDim2.fromOffset(0, 160), Size = UDim2.new(1, 0, 0, 200), BackgroundTransparency = 1, Parent = view }, {
				new("UIGridLayout", { CellSize = UDim2.new(0.5, -8, 0, 92), CellPadding = UDim2.fromOffset(16, 14), SortOrder = Enum.SortOrder.LayoutOrder }),
			})
			local feedback = new("Frame", { Position = UDim2.fromOffset(0, 370), Size = UDim2.new(1, 0, 0, 92), BackgroundColor3 = T.Inset, Visible = false, Parent = view }, { Kit.corner(14), Kit.pad(10) })
			local feedbackText = label({ Text = "", TextSize = 16, TextWrapped = true, TextYAlignment = Enum.TextYAlignment.Top, Size = UDim2.new(1, -200, 1, 0), Parent = feedback })
			local answerButtons = {}
			for i, answer in q.answers do
				local holder = new("Frame", { BackgroundTransparency = 1, LayoutOrder = i, Parent = grid })
				local _, control = Kit.button({ Text = string.char(64 + i) .. ")  " .. answer, TextSize = 18, Font = Kit.BoldFont, Color = T.Blue, Size = UDim2.fromScale(1, 1), Parent = holder }, function()
					if busy then
						return
					end
					busy = true
					local result = ctx.request("QuizAnswer", { choice = i })
					if not result.ok then
						busy = false
						ctx.toast(result.message or "Fehler", "warning")
						if result.nextIn then
							cooldownEnds = os.clock() + result.nextIn
							showMenu()
						end
						return
					end
					cooldownEnds = os.clock() + (result.nextIn or 20)
					for j, b in answerButtons do
						b.SetEnabled(false)
						if j == result.correctIndex then
							b.SetColor(T.Green)
							b.SetEnabled(true)
						elseif j == i and not result.correct then
							b.SetColor(T.Red)
							b.SetEnabled(true)
						end
					end
					feedback.Visible = true
					feedback.BackgroundColor3 = result.correct and Kit.darken(T.Green, 0.55) or Kit.darken(T.Red, 0.55)
					local reward = ""
					if result.correct and (result.rewardMoney or 0) > 0 then
						reward = string.format("\n🎁 +%s · +%d XP", Config.formatMoney(result.rewardMoney), result.rewardXP or 0)
					elseif result.correct and (result.rewardXP or 0) > 0 then
						reward = string.format("\n⭐ +%d XP (Übung)", result.rewardXP)
					end
					feedbackText.Text = (result.correct and "✅ Richtig! " or "❌ Leider falsch. ") .. (result.explanation or "") .. reward
					Kit.button({ Text = "Weiter ➜", TextSize = 20, Color = T.Purple, AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, 0, 0.5, 0), Size = UDim2.fromOffset(180, 56), Parent = feedback }, function()
						showMenu()
					end)
				end)
				answerButtons[i] = control
			end
		end

		function Panels.startQuestion(difficulty: number?)
			local result = ctx.request("QuizStart", { difficulty = difficulty })
			if not result.ok then
				ctx.toast(result.message or "Quiz nicht verfügbar.", "warning")
				if result.nextIn then
					cooldownEnds = os.clock() + result.nextIn
				end
				return
			end
			showQuestion(result)
		end

		function panel.refresh()
			if question then
				return -- laufende Frage nicht ueberschreiben
			end
			local state = ctx.getState()
			if state and state.quiz and state.quiz.nextIn > 0 then
				cooldownEnds = math.max(cooldownEnds, os.clock() + state.quiz.nextIn)
			end
			showMenu()
		end
		panel.onClose = function()
			question = nil
		end
	end

	---------------------------------------------------------------------------
	-- PETS
	---------------------------------------------------------------------------
	do
		local panel = createPanel("Pets", "Pets", "🐾", T.Pink)
		local current = "shop"
		local selected = nil
		local _, highlight = tabBar(panel.body, {
			{ name = "mine", text = "🐾 Meine Pets", color = T.Pink },
			{ name = "shop", text = "🏪 Pet-Shop", color = T.Purple },
		}, function(name)
			current = name
			panel.refresh()
		end)
		local summary = label({ Text = "", Font = Kit.BoldFont, TextSize = 15, TextColor3 = T.Gold, Size = UDim2.new(1, 0, 0, 22), Position = UDim2.fromOffset(4, 58), Parent = panel.body })
		local list = scrollList(panel.body, UDim2.fromOffset(0, 86), UDim2.new(1, 0, 1, -86))

		local function viewport(parent: Instance, petId: string, bg: Color3)
			local vp = new("ViewportFrame", {
				Size = UDim2.fromOffset(116, 116),
				Position = UDim2.new(0, 10, 0.5, -58),
				BackgroundColor3 = bg,
				Ambient = Color3.fromRGB(190, 190, 190),
				LightColor = Color3.fromRGB(255, 255, 255),
				Parent = parent,
			}, { Kit.corner(14), Kit.stroke(Color3.new(1, 1, 1), 2, 0.5) })
			local model = PetModels.build(petId)
			if model then
				model.Parent = vp
				local height = model:GetAttribute("Height") or 3
				local camera = new("Camera", { FieldOfView = 40, Parent = vp })
				camera.CFrame = CFrame.lookAt(Vector3.new(4.2, height * 0.85, -6.5), Vector3.new(0, height * 0.45, 0))
				vp.CurrentCamera = camera
			end
			return vp
		end

		local function petCard(order: number, pet, status: string, equipped: boolean)
			local rarity = PetConfig.Rarities[pet.rarity]
			local frame = new("Frame", { Size = UDim2.new(1, 0, 0, 136), BackgroundColor3 = T.Card, LayoutOrder = order, Parent = list }, {
				Kit.corner(16), Kit.gradient(T.CardTop, T.Card), Kit.stroke(pet.id == selected and T.Gold or rarity.color, pet.id == selected and 3 or 2, pet.id == selected and 0 or 0.35),
			})
			viewport(frame, pet.id, Kit.darken(rarity.color, 0.55))
			label({ Text = pet.name, Font = Kit.TitleFont, TextSize = 22, TextColor3 = Kit.lighten(rarity.color, 0.35), TextStrokeTransparency = 0.5, Size = UDim2.new(1, -340, 0, 28), Position = UDim2.fromOffset(140, 8), Parent = frame })
			Kit.chip(frame, rarity.name, rarity.color, UDim2.fromOffset(140, 40))
			if equipped then
				Kit.chip(frame, "Ausgerüstet", T.Green, UDim2.fromOffset(260, 40))
			end
			local bonus = {}
			if pet.incomePct > 0 then
				table.insert(bonus, "+" .. pet.incomePct .. "% Einnahmen")
			end
			if pet.xpPct > 0 then
				table.insert(bonus, "+" .. pet.xpPct .. "% XP")
			end
			if pet.questPct > 0 then
				table.insert(bonus, "+" .. pet.questPct .. "% Quest-Belohnung")
			end
			label({ Text = table.concat(bonus, " · "), Font = Kit.BoldFont, TextSize = 15, TextColor3 = T.Money, Size = UDim2.new(1, -340, 0, 20), Position = UDim2.fromOffset(140, 68), Parent = frame })
			label({ Text = pet.desc, TextSize = 14, TextColor3 = T.SubText, TextWrapped = true, Size = UDim2.new(1, -340, 0, 36), Position = UDim2.fromOffset(140, 92), Parent = frame })
			local stage = ctx.getState() and ctx.getState().stats.stage or 0
			if current == "shop" then
				if status == "owned" then
					cardAction(frame, "", "✓ Gekauft", T.Gray, false)
				elseif status == "locked" then
					cardAction(frame, Config.formatMoney(pet.price), "🔒 ab Stufe " .. pet.requiresStage, T.Gray, false)
				else
					local affordable = money() >= pet.price
					cardAction(frame, Config.formatMoney(pet.price), affordable and "Kaufen" or ("Fehlt " .. Config.formatMoney(pet.price - money())), affordable and T.Green or T.Orange, affordable, function()
						act("PetBuy", { id = pet.id })
					end)
				end
			else
				if equipped then
					cardAction(frame, "", "Ablegen", T.Orange, true, function()
						act("PetUnequip", { id = pet.id })
					end)
				else
					cardAction(frame, "", "Ausrüsten", T.Blue, true, function()
						act("PetEquip", { id = pet.id })
					end)
				end
			end
			return stage
		end

		function panel.refresh(opts)
			if opts and opts.pet then
				selected = opts.pet
				current = "shop"
			elseif opts and opts.tab then
				current = opts.tab
			end
			highlight(current)
			clear(list)
			local state = ctx.getState()
			if not state then
				return
			end
			local owned, equipped = {}, {}
			for _, id in state.pets.owned do
				owned[id] = true
			end
			for _, id in state.pets.equipped do
				equipped[id] = true
			end
			summary.Text = string.format("Ausgerüstet: %d/%d  ·  Pet-Bonus: +%d%% Einnahmen  ·  Kauf auch an den Ständen am Brunnen", #state.pets.equipped, state.pets.max, state.bonus.petIncomePct)
			local pets = table.clone(PetConfig.Pets)
			table.sort(pets, function(a, b)
				if a.id == selected then
					return true
				elseif b.id == selected then
					return false
				end
				return a.order < b.order
			end)
			local shown = 0
			for i, pet in pets do
				local status = PetConfig.status(pet, state.stats.stage, owned)
				if current == "shop" or owned[pet.id] then
					shown += 1
					petCard(i, pet, status, equipped[pet.id] == true)
				end
			end
			if shown == 0 then
				local empty = new("Frame", { Size = UDim2.new(1, 0, 0, 90), BackgroundColor3 = T.Inset, Parent = list }, { Kit.corner(14), Kit.pad(12) })
				label({ Text = "Du hast noch kein Pet. Besuche die Pet-Stände rund um den Brunnen oder öffne den Pet-Shop!", TextWrapped = true, TextSize = 17, TextXAlignment = Enum.TextXAlignment.Center, Size = UDim2.fromScale(1, 1), Parent = empty })
			end
		end
		panel.onClose = function()
			selected = nil
		end
	end

	---------------------------------------------------------------------------
	-- ROBUX
	---------------------------------------------------------------------------
	do
		local panel = createPanel("Robux", "Robux-Shop", "💎", T.Blue)
		local list = scrollList(panel.body, UDim2.fromOffset(0, 0), UDim2.fromScale(1, 1))
		local function prompt(kind: string, id: number)
			if id == 0 then
				ctx.toast("Dieses Angebot ist noch nicht eingerichtet.", "warning")
				return
			end
			if kind == "pass" then
				MarketplaceService:PromptGamePassPurchase(ctx.player, id)
			else
				MarketplaceService:PromptProductPurchase(ctx.player, id)
			end
		end
		function panel.refresh()
			clear(list)
			local state = ctx.getState()
			local passSet = {}
			for _, key in (state and state.passes or {}) do
				passSet[key] = true
			end
			local notice = new("Frame", { Size = UDim2.new(1, 0, 0, 62), BackgroundColor3 = T.Inset, LayoutOrder = 0, Parent = list }, { Kit.corner(12), Kit.pad(10) })
			label({ Text = "💎 Alles hier ist OPTIONAL. Das ganze Spiel ist auch ohne Robux schaffbar. Optische Extras unterstützen die Entwicklung.", TextWrapped = true, TextSize = 15, Size = UDim2.fromScale(1, 1), Parent = notice })
			local order = 0
			for _, pass in ctx.Config.GamePasses do
				order += 1
				local configured = pass.id ~= 0
				local frame = card(list, order, 118, "⭐", T.Gold, pass.name, pass.desc, configured and "Game Pass – dauerhaft" or "Noch nicht eingerichtet (ID fehlt in KebabConfig)", configured and T.Gold or T.SubText)
				if passSet[pass.key] then
					cardAction(frame, "", "✓ Besitzt du", T.Gray, false)
				else
					cardAction(frame, configured and "Robux" or "", configured and "Mit Robux kaufen" or "Nicht verfügbar", configured and T.Purple or T.Gray, configured, function()
						prompt("pass", pass.id)
					end)
				end
			end
			for _, product in ctx.Config.DevProducts do
				order += 1
				local configured = product.id ~= 0
				local frame = card(list, order, 118, product.key == "Fireworks" and "🎆" or "💰", T.Blue, product.name, product.desc, configured and "Wiederholbarer Kauf" or "Noch nicht eingerichtet (ID fehlt in KebabConfig)", configured and T.Gold or T.SubText)
				cardAction(frame, configured and "Robux" or "", configured and "Mit Robux kaufen" or "Nicht verfügbar", configured and T.Purple or T.Gray, configured, function()
					prompt("product", product.id)
				end)
			end
		end
	end

	---------------------------------------------------------------------------
	-- UEBERSICHT
	---------------------------------------------------------------------------
	do
		local panel = createPanel("Overview", "Dein Unternehmen", "📊", T.Blue)
		local list = scrollList(panel.body, UDim2.fromOffset(0, 0), UDim2.fromScale(1, 1))
		function panel.refresh()
			clear(list)
			local state = ctx.getState()
			if not state then
				return
			end
			local s = state.stats
			local level, xpInto, xpNeed = Config.levelFromXP(state.xp or 0)
			local grid = new("Frame", { Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1, LayoutOrder = 1, Parent = list }, {
				new("UIGridLayout", { CellSize = UDim2.new(0.333, -8, 0, 78), CellPadding = UDim2.fromOffset(10, 10), SortOrder = Enum.SortOrder.LayoutOrder }),
			})
			local tiles = {
				{ "⭐ Stufe", string.format("%d · %s", s.stage, Config.Stages[s.stage].name), T.Orange },
				{ "🎖 Level", string.format("%d  (%d/%d XP)", level, xpInto, xpNeed), T.Purple },
				{ "💵 Einnahmen", Config.formatMoney(s.estimatedIncome) .. "/s", T.Green },
				{ "🥙 Wert pro Verkauf", Config.formatMoney(s.saleValue), T.Red },
				{ "⏱ Zubereitung", s.tier > 0 and fmtSeconds(s.prepTime) or "–", T.Blue },
				{ "🧍 Kunde alle", s.spawnInterval > 0 and fmtSeconds(s.spawnInterval) or "–", T.Teal },
				{ "👨‍🍳 Mitarbeiter", string.format("%d (Theke %d · Prod. %d)", s.staff, s.servingStaff, s.extraStaff), T.Teal },
				{ "🏭 Produktion", Config.formatMoney(s.passivePerSec) .. "/s", T.Orange },
				{ "📈 Bonus gesamt", string.format("+%d%% (Level %d%% · Pets %d%%)", math.floor(state.bonus.incomePct + 0.5), state.bonus.levelPct, state.bonus.petIncomePct), T.Gold },
				{ "🧾 Verkäufe", tostring(state.sales), T.Red },
				{ "💰 Insgesamt verdient", Config.formatMoney(state.totalEarned), T.Green },
				{ "💾 Speichern", state.saveEnabled and "aktiv" or "AUS (siehe Optionen)", state.saveEnabled and T.Green or T.Red },
			}
			for i, tile in tiles do
				local frame = new("Frame", { BackgroundColor3 = T.Card, LayoutOrder = i, Parent = grid }, { Kit.corner(14), Kit.gradient(T.CardTop, T.Card), Kit.pad(10) })
				new("Frame", { Size = UDim2.new(0, 4, 1, 0), Position = UDim2.fromOffset(-6, 0), BackgroundColor3 = tile[3], Parent = frame }, { Kit.corner(2) })
				label({ Text = tile[1], TextSize = 14, TextColor3 = T.SubText, Size = UDim2.new(1, 0, 0, 20), Parent = frame })
				label({ Text = tile[2], Font = Kit.TitleFont, TextSize = 19, TextWrapped = true, Size = UDim2.new(1, 0, 1, -22), Position = UDim2.fromOffset(0, 22), Parent = frame })
			end
			label({ Text = "Entwicklungsstufen", Font = Kit.TitleFont, TextSize = 24, Size = UDim2.new(1, 0, 0, 34), LayoutOrder = 2, Parent = list })
			for stage = 1, 9 do
				local have, total = 0, 0
				for _, item in Config.Items do
					if item.stage == stage then
						total += 1
						if ownedSet()[item.id] then
							have += 1
						end
					end
				end
				local reached, nextStage = s.stage >= stage, s.stage + 1 == stage
				local row = new("Frame", { Size = UDim2.new(1, 0, 0, 52), BackgroundColor3 = nextStage and T.CardTop or T.Card, LayoutOrder = 2 + stage, Parent = list }, {
					Kit.corner(12), Kit.stroke(nextStage and T.Gold or Color3.new(0, 0, 0), nextStage and 2 or 1, nextStage and 0 or 0.6),
				})
				label({ Text = (reached and "✅ " or (nextStage and "➡ " or "⬜ ")) .. stage .. ". " .. Config.Stages[stage].name, Font = Kit.BoldFont, TextSize = 17, Size = UDim2.new(0.5, 0, 1, 0), Position = UDim2.fromOffset(14, 0), Parent = row })
				local _, set = Kit.progressBar(row, UDim2.new(0.5, 0, 0.5, -10), UDim2.new(0.5, -16, 0, 20), reached and T.Green or T.Blue)
				set(total > 0 and have / total or 0, string.format("%d / %d gebaut", have, total))
			end
		end
	end

	---------------------------------------------------------------------------
	-- OPTIONEN
	---------------------------------------------------------------------------
	do
		local panel = createPanel("Settings", "Optionen", "⚙️", T.Gray)
		local list = scrollList(panel.body, UDim2.fromOffset(0, 0), UDim2.fromScale(1, 1))
		local function row(order: number, text: string)
			local frame = new("Frame", { Size = UDim2.new(1, 0, 0, 68), BackgroundColor3 = T.Card, LayoutOrder = order, Parent = list }, { Kit.corner(14), Kit.gradient(T.CardTop, T.Card) })
			label({ Text = text, Font = Kit.BoldFont, TextSize = 17, TextWrapped = true, Size = UDim2.new(1, -260, 1, 0), Position = UDim2.fromOffset(16, 0), Parent = frame })
			return frame
		end
		function panel.refresh()
			clear(list)
			local settings = ctx.settings
			local order = 0
			for _, entry in { { "Popups", "💵 Geld-Anzeige bei Verkäufen" }, { "Arrow", "➡ Tutorial-Pfeil anzeigen" }, { "DayNight", "🌙 Tag-/Nacht-Wechsel" }, { "ShowPets", "🐾 Pets anderer Spieler anzeigen" } } do
				order += 1
				local key = entry[1]
				local on = settings[key] ~= false
				local frame = row(order, entry[2])
				Kit.button({ Text = on and "AN" or "AUS", Color = on and T.Green or T.Gray, Size = UDim2.fromOffset(130, 50), AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -14, 0.5, 0), Parent = frame }, function()
					settings[key] = not on
					ctx.saveSettings()
					panel.refresh()
				end)
			end
			order += 1
			local scaleRow = row(order, string.format("🔎 UI-Größe (%d%%)", math.floor((settings.UIScale or 1) * 100 + 0.5)))
			for i, delta in { -0.1, 0.1 } do
				Kit.button({ Text = delta < 0 and "−" or "+", TextSize = 28, Color = T.Blue, Size = UDim2.fromOffset(60, 50), AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -14 - (2 - i) * 70, 0.5, 0), Parent = scaleRow }, function()
					settings.UIScale = math.clamp((settings.UIScale or 1) + delta, 0.7, 1.4)
					ctx.saveSettings()
					panel.refresh()
				end)
			end
			order += 1
			local home = row(order, "🏠 Zu meinem Grundstück teleportieren")
			Kit.button({ Text = "Los", Color = T.Blue, Size = UDim2.fromOffset(130, 50), AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -14, 0.5, 0), Parent = home }, function()
				act("TeleportHome")
			end)
			local state = ctx.getState()
			if ctx.tutorialStep() and ctx.tutorialStep() < 5 then
				order += 1
				local skip = row(order, "🎓 Tutorial überspringen")
				Kit.button({ Text = "Überspringen", TextSize = 16, Color = T.Orange, Size = UDim2.fromOffset(160, 50), AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -14, 0.5, 0), Parent = skip }, function()
					act("Tutorial", { action = "skip" })
					ctx.closePanels()
				end)
			end
			order += 1
			local saveText
			if not state then
				saveText = "💾 Status wird geladen …"
			elseif state.saveEnabled then
				saveText = "💾 Speichern aktiv – automatisch alle 2 Minuten, nach Käufen und beim Verlassen."
			else
				saveText = "⚠ Speichern ist in dieser Sitzung AUS (" .. tostring(state.saveStatus) .. "). Dein Fortschritt geht beim Verlassen verloren."
			end
			local info = new("Frame", { Size = UDim2.new(1, 0, 0, 72), BackgroundColor3 = T.Inset, LayoutOrder = order, Parent = list }, { Kit.corner(12), Kit.pad(12) })
			label({ Text = saveText, TextWrapped = true, TextSize = 15, Size = UDim2.fromScale(1, 1), Parent = info })
		end
	end

	-- Schatten fuer alle Panels
	for _, panel in registry do
		Kit.shadow(panel.root, 8, 22, 0.5).ZIndex = 9
	end
	return registry
end

return Panels
