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
local Sounds = require(ReplicatedStorage:WaitForChild("KebabSounds"))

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

local function fmtHours(seconds: number): string
	seconds = math.max(0, math.floor(seconds))
	return string.format("%d:%02d:%02d", seconds // 3600, seconds % 3600 // 60, seconds % 60)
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
			-- empfohlener Kauf (Tutorial / Wegweiser) steht ganz oben
			local recommended = ctx.recommended and ctx.recommended() or nil
			local rank = { available = 0, locked = 1, owned = 2 }
			table.sort(items, function(a, b)
				if (a.id == recommended) ~= (b.id == recommended) then
					return a.id == recommended
				end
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
				if item.id == recommended and status ~= "owned" then
					frame.Name = "Recommended"
					local stroke = frame:FindFirstChildOfClass("UIStroke")
					if stroke then
						stroke.Color = T.Gold
						stroke.Thickness = 3
						stroke.Transparency = 0
					end
					Kit.chip(frame, "⭐ Empfohlen", T.Gold, UDim2.new(1, -400, 0, 12))
				end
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
				local result = act("ClaimQuest", { id = quest.id })
				-- Belohnung sichtbar machen: Muenzen fliegen von der Karte zur Geldanzeige
				if result.ok and ctx.onReward then
					ctx.onReward(frame)
				end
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
	-- TAGESBONUS (7-Tage-Reihe, Abholen und Pruefen macht der Server)
	---------------------------------------------------------------------------
	do
		local panel = createPanel("Daily", "Tagesbonus", "🎁", T.Pink)
		local view = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Parent = panel.body })
		local busy = false

		function panel.refresh()
			clear(view)
			local state = ctx.getState()
			local daily = state and state.daily
			if not daily then
				label({ Text = "Wird geladen …", TextXAlignment = Enum.TextXAlignment.Center, Size = UDim2.new(1, 0, 0, 40), Parent = view })
				return
			end
			local available = ctx.dailyAvailable()
			label({ Text = "Komm jeden Tag wieder – der Bonus wächst!", Font = Kit.TitleFont, TextSize = 24, TextXAlignment = Enum.TextXAlignment.Center, Size = UDim2.new(1, 0, 0, 32), Parent = view })
			local row = new("Frame", { Name = "Days", Position = UDim2.fromOffset(0, 46), Size = UDim2.new(1, 0, 0, 176), BackgroundTransparency = 1, Parent = view }, {
				new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder, HorizontalAlignment = Enum.HorizontalAlignment.Center }),
			})
			-- Tag "current" ist heute dran (verfuegbar) bzw. zuletzt abgeholt
			local current = daily.day
			for i, reward in daily.rewards do
				local claimed = if available then i < current else i <= current
				local isToday = i == current and available
				local color = if isToday then T.Gold elseif claimed then T.Green else T.CardTop
				local card = new("Frame", {
					Name = "Day" .. i,
					Size = UDim2.fromOffset(104, 170),
					BackgroundColor3 = T.Card,
					LayoutOrder = i,
					Parent = row,
				}, { Kit.corner(14), Kit.gradient(Kit.lighten(color, 0.05), T.Card), Kit.stroke(isToday and T.Gold or Color3.new(0, 0, 0), isToday and 3 or 1.5, isToday and 0 or 0.6) })
				label({ Text = "Tag " .. i, Font = Kit.TitleFont, TextSize = 19, TextXAlignment = Enum.TextXAlignment.Center, Size = UDim2.new(1, 0, 0, 26), Position = UDim2.fromOffset(0, 6), Parent = card })
				label({ Text = if claimed then "✅" elseif i == #daily.rewards then "👑" else "💰", TextSize = 38, TextXAlignment = Enum.TextXAlignment.Center, Size = UDim2.new(1, 0, 0, 52), Position = UDim2.fromOffset(0, 34), Parent = card })
				label({ Name = "Money", Text = Config.formatMoney(reward.money), Font = Kit.TitleFont, TextSize = 18, TextColor3 = T.Money, TextXAlignment = Enum.TextXAlignment.Center, Size = UDim2.new(1, -8, 0, 24), Position = UDim2.fromOffset(4, 94), Parent = card })
				label({ Text = "⭐ " .. reward.xp .. " XP", Font = Kit.BoldFont, TextSize = 14, TextColor3 = T.Gold, TextXAlignment = Enum.TextXAlignment.Center, Size = UDim2.new(1, 0, 0, 20), Position = UDim2.fromOffset(0, 122), Parent = card })
				if isToday then
					label({ Text = "HEUTE", Font = Kit.BoldFont, TextSize = 13, TextColor3 = T.Gold, TextXAlignment = Enum.TextXAlignment.Center, Size = UDim2.new(1, 0, 0, 18), Position = UDim2.fromOffset(0, 146), Parent = card })
				end
			end
			local status = label({ Name = "Status", Text = "", Font = Kit.BoldFont, TextSize = 18, TextColor3 = T.Gold, TextXAlignment = Enum.TextXAlignment.Center, Size = UDim2.new(1, 0, 0, 26), Position = UDim2.fromOffset(0, 236), Parent = view })
			local _, claimApi = Kit.button({
				Name = "Claim",
				Text = "🎁 Abholen",
				TextSize = 24,
				Color = T.Green,
				Enabled = available,
				AnchorPoint = Vector2.new(0.5, 0),
				Size = UDim2.fromOffset(280, 66),
				Position = UDim2.new(0.5, 0, 0, 274),
				Parent = view,
			}, function()
				if busy or not ctx.dailyAvailable() then
					return
				end
				busy = true
				local result = ctx.request("DailyClaim")
				busy = false
				if result.ok then
					ctx.toast(string.format("🎁 Tag %d: +%s · +%d XP", result.reward.day, Config.formatMoney(result.reward.money), result.reward.xp), "success")
					local dayCard = row:FindFirstChild("Day" .. result.reward.day)
					ctx.onReward(dayCard or view)
				elseif result.message then
					ctx.toast(result.message, "warning")
				end
			end)
			label({ Text = "Verpasst du einen Tag, beginnt die Reihe wieder bei Tag 1. Nach Tag 7 geht es von vorn los.", TextSize = 14, TextColor3 = T.SubText, TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Center, Size = UDim2.new(1, -40, 0, 40), Position = UDim2.new(0, 20, 1, -46), Parent = view })
			-- Status und Countdown bis zum naechsten Bonus (UTC-Mitternacht)
			task.spawn(function()
				while status.Parent do
					local ready = ctx.dailyAvailable()
					claimApi.SetEnabled(ready)
					claimApi.Holder.Visible = ready
					if ready then
						status.Text = string.format("Tag %d ist bereit – hol dir deinen Bonus!", if available then current else current % #daily.rewards + 1)
					else
						status.Text = "✅ Heute abgeholt · nächster Bonus in " .. fmtHours(ctx.dailyNextIn())
					end
					task.wait(0.5)
				end
			end)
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
	-- PETS: Eier (mit Drop-Chancen) und Sammlung
	---------------------------------------------------------------------------
	do
		local panel = createPanel("Pets", "Pets & Eier", "🐾", T.Pink)
		local current = "eggs"
		local selectedEgg = nil
		local confirmRelease = nil -- uid, die nach erstem Klick bestaetigt werden muss
		local _, highlight = tabBar(panel.body, {
			{ name = "eggs", text = "🥚 Eier öffnen", color = T.Purple },
			{ name = "mine", text = "🎒 Meine Pets", color = T.Pink },
		}, function(name)
			current = name
			panel.refresh()
		end)
		local summary = label({ Name = "Summary", Text = "", Font = Kit.BoldFont, TextSize = 15, TextColor3 = T.Gold, Size = UDim2.new(1, 0, 0, 22), Position = UDim2.fromOffset(4, 58), Parent = panel.body })
		local list = scrollList(panel.body, UDim2.fromOffset(0, 86), UDim2.new(1, 0, 1, -86))

		local function viewport(parent: Instance, model: Model?, size: number, position: UDim2, bg: Color3, distanceFactor: number?)
			local vp = new("ViewportFrame", {
				Size = UDim2.fromOffset(size, size),
				Position = position,
				BackgroundColor3 = bg,
				Ambient = Color3.fromRGB(190, 190, 190),
				LightColor = Color3.fromRGB(255, 255, 255),
				Parent = parent,
			}, { Kit.corner(12), Kit.stroke(Color3.new(1, 1, 1), 2, 0.5) })
			if model then
				model.Parent = vp
				local height = model:GetAttribute("Height") or 3
				local d = height * (distanceFactor or 1.6) + 2.5
				local camera = new("Camera", { FieldOfView = 40, Parent = vp })
				camera.CFrame = CFrame.lookAt(Vector3.new(d * 0.45, height * 0.8, -d), Vector3.new(0, height * 0.45, 0))
				vp.CurrentCamera = camera
			end
			return vp
		end

		-- Karte eines Eis: Vorschau, Preis, Freischaltung, alle 5 Pets mit Chance + Multiplikator
		local function eggCard(order: number, egg, state)
			local stage = state.stats.stage
			local locked = stage < egg.requiresStage
			local isSelected = egg.id == selectedEgg
			local discovered = {}
			for _, id in state.pets.discovered do
				discovered[id] = true
			end
			local frame = new("Frame", { Name = "Egg_" .. egg.id, Size = UDim2.new(1, 0, 0, 236), BackgroundColor3 = T.Card, LayoutOrder = order, Parent = list }, {
				Kit.corner(16), Kit.gradient(T.CardTop, T.Card), Kit.stroke(isSelected and T.Gold or egg.accent, isSelected and 3 or 2, isSelected and 0 or 0.3),
			})
			viewport(frame, PetModels.buildEgg(egg.id, 1), 150, UDim2.fromOffset(12, 12), Kit.darken(egg.color, 0.55), 1.3)
			label({ Text = "🥚 " .. egg.name, Font = Kit.TitleFont, TextSize = 24, TextColor3 = Kit.lighten(egg.accent, 0.2), TextStrokeTransparency = 0.5, Size = UDim2.new(1, -380, 0, 30), Position = UDim2.fromOffset(176, 8), Parent = frame })
			label({ Text = egg.subtitle .. (locked and ("  ·  🔒 ab Unternehmensstufe " .. egg.requiresStage) or "  ·  ✔ freigeschaltet") .. "  ·  geöffnet: " .. tostring((state.pets.opened and state.pets.opened[egg.id]) or 0), TextSize = 14, TextColor3 = locked and Color3.fromRGB(255, 160, 150) or T.SubText, Size = UDim2.new(1, -380, 0, 20), Position = UDim2.fromOffset(176, 38), Parent = frame })
			local row = new("Frame", { Position = UDim2.fromOffset(176, 64), Size = UDim2.new(1, -188, 0, 164), BackgroundTransparency = 1, Parent = frame }, {
				new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }),
			})
			for i, petId in egg.pets do
				local pet = PetConfig.PetsById[petId]
				local rarity = PetConfig.Rarities[pet.rarity]
				local cell = new("Frame", { Name = "Pet_" .. petId, Size = UDim2.new(0.2, -5, 1, 0), BackgroundColor3 = Kit.darken(rarity.color, 0.62), LayoutOrder = i, Parent = row }, { Kit.corner(12), Kit.stroke(rarity.color, 2, 0.25) })
				viewport(cell, PetModels.build(petId, { effects = false }), 70, UDim2.new(0.5, -35, 0, 4), Kit.darken(rarity.color, 0.4))
				label({ Text = pet.name, Font = Kit.BoldFont, TextSize = 12, TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Center, Size = UDim2.new(1, -6, 0, 30), Position = UDim2.fromOffset(3, 76), Parent = cell })
				label({ Name = "Chance", Text = PetConfig.chanceText(petId), Font = Kit.TitleFont, TextSize = 20, TextColor3 = rarity.color, TextStrokeTransparency = 0.4, TextXAlignment = Enum.TextXAlignment.Center, Size = UDim2.new(1, 0, 0, 22), Position = UDim2.fromOffset(0, 106), Parent = cell })
				label({ Text = PetConfig.multiplierText(pet.multiplier) .. (discovered[petId] and "  ✓" or ""), Font = Kit.BoldFont, TextSize = 13, TextColor3 = T.Money, TextXAlignment = Enum.TextXAlignment.Center, Size = UDim2.new(1, 0, 0, 18), Position = UDim2.fromOffset(0, 128), Parent = cell })
				label({ Text = rarity.name, TextSize = 11, TextColor3 = rarity.color, TextXAlignment = Enum.TextXAlignment.Center, Size = UDim2.new(1, 0, 0, 14), Position = UDim2.fromOffset(0, 146), Parent = cell })
			end
			label({ Text = Config.formatMoney(egg.price), Font = Kit.TitleFont, TextSize = 20, TextColor3 = T.Money, TextXAlignment = Enum.TextXAlignment.Center, Size = UDim2.fromOffset(150, 24), Position = UDim2.fromOffset(12, 166), Parent = frame })
			local affordable = money() >= egg.price
			Kit.button({
				Name = "Open",
				Text = locked and ("🔒 Stufe " .. egg.requiresStage) or (affordable and "Öffnen" or "Zu teuer"),
				TextSize = 18,
				Color = locked and T.Gray or (affordable and T.Green or T.Orange),
				Enabled = not locked,
				Size = UDim2.fromOffset(150, 44),
				Position = UDim2.fromOffset(12, 190),
				Parent = frame,
			}, function()
				ctx.hatchConfirm(egg.id)
			end)
		end

		-- Karte einer Pet-Art in der Sammlung (Duplikate zusammengefasst)
		local function collectionCard(order: number, group, state)
			local pet = PetConfig.PetsById[group.id]
			local rarity = PetConfig.Rarities[pet.rarity]
			local egg = PetConfig.EggsById[pet.egg]
			local frame = new("Frame", { Name = "Owned_" .. pet.id, Size = UDim2.new(1, 0, 0, 132), BackgroundColor3 = T.Card, LayoutOrder = order, Parent = list }, {
				Kit.corner(16), Kit.gradient(T.CardTop, T.Card), Kit.stroke(group.equipped > 0 and T.Green or rarity.color, group.equipped > 0 and 3 or 2, 0.2),
			})
			viewport(frame, PetModels.build(pet.id, { effects = false }), 108, UDim2.new(0, 10, 0.5, -54), Kit.darken(rarity.color, 0.55))
			label({ Text = pet.name, Font = Kit.TitleFont, TextSize = 21, TextColor3 = Kit.lighten(rarity.color, 0.35), TextStrokeTransparency = 0.5, TextTruncate = Enum.TextTruncate.AtEnd, Size = UDim2.new(1, -360, 0, 26), Position = UDim2.fromOffset(130, 8), Parent = frame })
			Kit.chip(frame, rarity.name, rarity.color, UDim2.fromOffset(130, 38))
			Kit.chip(frame, PetConfig.multiplierText(pet.multiplier) .. " Einnahmen", T.Green, UDim2.fromOffset(255, 38))
			label({ Text = string.format("Anzahl: %d  ·  ausgerüstet: %d  ·  aus dem %s", #group.uids, group.equipped, egg.name), Font = Kit.BoldFont, TextSize = 14, TextColor3 = T.Gold, Size = UDim2.new(1, -360, 0, 20), Position = UDim2.fromOffset(130, 70), Parent = frame })
			label({ Text = pet.desc, TextSize = 13, TextColor3 = T.SubText, TextWrapped = true, TextTruncate = Enum.TextTruncate.AtEnd, Size = UDim2.new(1, -360, 0, 32), Position = UDim2.fromOffset(130, 92), Parent = frame })
			-- Knoepfe rechts: Ausruesten / Ablegen / Freilassen
			local buttons = new("Frame", { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -12, 0.5, 0), Size = UDim2.fromOffset(210, 120), BackgroundTransparency = 1, Parent = frame }, {
				new("UIListLayout", { Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder }),
			})
			local free = group.free[1]
			local full = #state.pets.equipped >= state.pets.slots
			Kit.button({ Name = "Equip", Text = full and "Plätze voll" or "Ausrüsten", TextSize = 16, Color = T.Blue, Enabled = free ~= nil and not full, Size = UDim2.fromOffset(210, 36), LayoutOrder = 1, Parent = buttons }, function()
				act("PetEquip", { uid = free })
			end)
			Kit.button({ Name = "Unequip", Text = "Ablegen", TextSize = 16, Color = T.Orange, Enabled = group.equipped > 0, Size = UDim2.fromOffset(210, 36), LayoutOrder = 2, Parent = buttons }, function()
				act("PetUnequip", { uid = group.equippedUids[1] })
			end)
			local confirming = free ~= nil and confirmRelease == free
			Kit.button({ Name = "Release", Text = confirming and "Wirklich freilassen?" or "Freilassen", TextSize = 15, Color = confirming and T.Red or T.DarkRed, Enabled = free ~= nil, Size = UDim2.fromOffset(210, 36), LayoutOrder = 3, Parent = buttons }, function()
				if confirmRelease == free then
					confirmRelease = nil
					act("PetRelease", { uid = free })
				else
					confirmRelease = free
					panel.refresh()
				end
			end)
		end

		function panel.refresh(opts)
			if opts and opts.egg then
				selectedEgg = opts.egg
				current = "eggs"
			elseif opts and opts.tab then
				current = opts.tab
			end
			highlight(current)
			clear(list)
			local state = ctx.getState()
			if not state or not state.pets then
				return
			end
			local pets = state.pets
			local nextSlot = PetConfig.SlotUpgrades[(pets.slotUpgrades or 0) + 1]
			summary.Text = string.format("Pet-Multiplikator: %s  ·  Plätze: %d/%d  ·  Inventar: %d/%d  ·  Eier stehen am Brunnen",
				PetConfig.multiplierText(pets.multiplier or 1), #pets.equipped, pets.slots, pets.count or 0, pets.max or PetConfig.MaxInventory)
			if current == "eggs" then
				local eggs = table.clone(PetConfig.Eggs)
				table.sort(eggs, function(a, b)
					if a.id == selectedEgg then
						return true
					elseif b.id == selectedEgg then
						return false
					end
					return a.order < b.order
				end)
				for i, egg in eggs do
					eggCard(i, egg, state)
				end
				local note = new("Frame", { Size = UDim2.new(1, 0, 0, 64), BackgroundColor3 = T.Inset, LayoutOrder = 99, Parent = list }, { Kit.corner(12), Kit.pad(10) })
				label({ Text = "ℹ️ Jedes Ei enthält 5 Pets: Gewöhnlich 70 % · Ungewöhnlich 20 % · Selten 7 % · Episch 2,9 % · Legendär 0,1 %. Gezogen wird auf dem Server; die Chancen sind fest. Mehrere Pets werden addiert: 1 + Summe(Multiplikator − 1), höchstens " .. PetConfig.multiplierText(PetConfig.MaxMultiplier) .. ".", TextSize = 13, TextWrapped = true, Size = UDim2.fromScale(1, 1), Parent = note })
				return
			end
			-- Sammlung: Kopfzeile mit "Beste ausruesten" und Platz kaufen
			local top = new("Frame", { Size = UDim2.new(1, 0, 0, 56), BackgroundTransparency = 1, LayoutOrder = 0, Parent = list }, {
				new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 10), SortOrder = Enum.SortOrder.LayoutOrder }),
			})
			Kit.button({ Name = "EquipBest", Text = "⭐ Beste ausrüsten", TextSize = 17, Color = T.Green, Enabled = (pets.count or 0) > 0, Size = UDim2.fromOffset(230, 50), LayoutOrder = 1, Parent = top }, function()
				act("PetEquipBest")
			end)
			if nextSlot then
				local stageOk = state.stats.stage >= nextSlot.requiresStage
				Kit.button({
					Name = "BuySlot",
					Text = stageOk and string.format("➕ %d. Platz  %s", nextSlot.slots, Config.formatMoney(nextSlot.price)) or string.format("➕ %d. Platz ab Stufe %d", nextSlot.slots, nextSlot.requiresStage),
					TextSize = 16, Color = T.Blue, Enabled = stageOk and money() >= nextSlot.price, Size = UDim2.fromOffset(300, 50), LayoutOrder = 2, Parent = top,
				}, function()
					act("PetBuySlot")
				end)
			end
			-- nach Pet-Art gruppieren, staerkste zuerst
			local groups, byId = {}, {}
			local equippedSet = {}
			for _, uid in pets.equipped do
				equippedSet[uid] = true
			end
			for _, entry in pets.inventory do
				local group = byId[entry.id]
				if not group then
					group = { id = entry.id, uids = {}, free = {}, equippedUids = {}, equipped = 0 }
					byId[entry.id] = group
					table.insert(groups, group)
				end
				table.insert(group.uids, entry.uid)
				if equippedSet[entry.uid] then
					group.equipped += 1
					table.insert(group.equippedUids, entry.uid)
				else
					table.insert(group.free, entry.uid)
				end
			end
			for _, group in groups do
				table.sort(group.free)
				table.sort(group.equippedUids)
			end
			table.sort(groups, function(a, b)
				local pa, pb = PetConfig.PetsById[a.id], PetConfig.PetsById[b.id]
				if pa.multiplier ~= pb.multiplier then
					return pa.multiplier > pb.multiplier
				end
				return pa.order < pb.order
			end)
			for i, group in groups do
				collectionCard(i, group, state)
			end
			if #groups == 0 then
				local empty = new("Frame", { Size = UDim2.new(1, 0, 0, 90), BackgroundColor3 = T.Inset, LayoutOrder = 1, Parent = list }, { Kit.corner(14), Kit.pad(12) })
				label({ Text = "Du hast noch kein Pet. Öffne ein Ei am Brunnen in der Stadtmitte (Basic Egg ab Unternehmensstufe 3)!", TextWrapped = true, TextSize = 17, TextXAlignment = Enum.TextXAlignment.Center, Size = UDim2.fromScale(1, 1), Parent = empty })
			end
		end
		panel.onClose = function()
			selectedEgg = nil
			confirmRelease = nil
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
				{ "📈 Bonus gesamt", string.format("+%d%% (Level +%d%% · Pets %s)", math.floor(state.bonus.incomePct + 0.5), state.bonus.levelPct, PetConfig.multiplierText(state.bonus.petMultiplier or 1)), T.Gold },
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
			local soundText = "🔊 Soundeffekte"
			if Sounds.configured() == 0 then
				soundText ..= " (noch keine Sound-IDs in KebabSounds eingetragen)"
			end
			for _, entry in {
				{ "Popups", "💵 Geld-Anzeige bei Verkäufen" },
				{ "Arrow", "➡ Wegweiser-Pfeil und „NEU!“-Hinweise" },
				{ "DayNight", "🌙 Tag-/Nacht-Wechsel" },
				{ "ShowPets", "🐾 Pets anderer Spieler anzeigen" },
				{ "ReduceFX", "✨ Effekte reduzieren (kürzere Animationen, weniger Partikel)" },
				{ "Sounds", soundText },
				{ "RareAnnounce", "🌟 Meldungen über seltene Pets anderer" },
			} do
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
				if ctx.teleport then
					ctx.teleport("TeleportHome")
				else
					act("TeleportHome")
				end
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
