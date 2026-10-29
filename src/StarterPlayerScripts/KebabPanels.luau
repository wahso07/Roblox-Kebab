--[[
	KebabPanels  (ModuleScript)
	Ort: StarterPlayer > StarterPlayerScripts > KebabPanels

	Alle Menues (Panels) des Spiels. Wird von KebabClient mit einem
	Kontext-Objekt (ctx) aufgerufen. Jede Aktion geht ueber ctx.request an den
	Server (RemoteFunction "Request") – der Server prueft alles.

	Panels: Aufgaben, Tagesbonus, Quiz, Pets, Shop (Robux), Rebirth, Optionen.
	Gekauft wird NICHT im Menue, sondern auf den runden Feldern in der Welt.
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

Panels.ItemIcons = Config.ItemIcons
local CATEGORY_STYLE = {
	["Gebäude"] = { icon = "🏗️", color = T.Orange },
	["Maschinen"] = { icon = "⚙️", color = T.Blue },
	["Mitarbeiter"] = { icon = "👨‍🍳", color = T.Teal },
	["Fahrzeuge"] = { icon = "🚚", color = T.Purple },
	["Dekoration"] = { icon = "🌷", color = T.Pink },
	["Upgrades"] = { icon = "⬆️", color = T.Green },
}
Panels.CategoryStyle = CATEGORY_STYLE

local function fmtHours(seconds: number): string
	seconds = math.max(0, math.floor(seconds))
	return string.format("%d:%02d:%02d", seconds // 3600, seconds % 3600 // 60, seconds % 60)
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
		}, { Kit.corner(22), Kit.outline(4), Kit.gradient(T.PanelTop, T.Panel) })
		Kit.addScale(root)
		local header = new("Frame", {
			Name = "Header",
			Size = UDim2.new(1, 0, 0, 70),
			BackgroundColor3 = color,
			Parent = root,
		}, { Kit.corner(22), Kit.gradient(Kit.lighten(color, 0.25), color) })
		new("Frame", { Name = "HeaderFoot", Position = UDim2.new(0, 0, 1, -22), Size = UDim2.new(1, 0, 0, 22), BackgroundColor3 = color, BorderSizePixel = 0, Parent = header })
		new("Frame", { Name = "HeaderLine", Position = UDim2.new(0, 0, 1, 0), Size = UDim2.new(1, 0, 0, 4), BackgroundColor3 = Kit.Outline, BorderSizePixel = 0, Parent = header })
		Kit.iconCircle(header, icon, Kit.lighten(color, 0.15), 52, UDim2.fromOffset(12, 9))
		label({ Text = title, Font = Kit.TitleFont, TextSize = 36, Outline = 3.5, Size = UDim2.new(1, -200, 1, 0), Position = UDim2.fromOffset(76, 0), Parent = header })
		Kit.button({
			Text = "✕",
			TextSize = 28,
			Color = T.Red,
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, -12, 0.5, 0),
			Size = UDim2.fromOffset(52, 52),
			Parent = header,
		}, function()
			ctx.closePanels()
		end)
		local body = new("Frame", {
			Name = "Body",
			Position = UDim2.fromOffset(16, 86),
			Size = UDim2.new(1, -32, 1, -100),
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
			buttons[tab.name] = select(2, Kit.button({ Text = tab.text, TextSize = 17, Font = Kit.BoldFont, Color = T.CardTop, Size = UDim2.fromOffset(width, 46), LayoutOrder = i, Parent = bar }, function()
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
		-- kraeftige Karte in der Farbe der Kategorie (wie in den Beispielbildern)
		local frame = new("Frame", {
			Size = UDim2.new(1, 0, 0, height),
			BackgroundColor3 = iconColor,
			LayoutOrder = order,
			Parent = parent,
		}, { Kit.corner(16), Kit.gradient(Kit.lighten(iconColor, 0.08), Kit.darken(iconColor, 0.3)), Kit.outline(3) })
		Kit.iconCircle(frame, icon, Color3.fromRGB(235, 238, 248), 68, UDim2.new(0, 12, 0.5, -34))
		label({ Text = title, Font = Kit.TitleFont, TextSize = 24, TextTruncate = Enum.TextTruncate.AtEnd, Size = UDim2.new(1, -300, 0, 28), Position = UDim2.fromOffset(92, 8), Parent = frame })
		label({ Text = desc, TextSize = 15, TextWrapped = true, TextYAlignment = Enum.TextYAlignment.Top, Size = UDim2.new(1, -300, 0, 38), Position = UDim2.fromOffset(92, 38), Parent = frame })
		if info then
			label({ Text = info, Font = Kit.BoldFont, TextSize = 16, TextColor3 = if infoColor == nil or infoColor == T.Gold then Color3.fromRGB(255, 244, 150) else infoColor, TextTruncate = Enum.TextTruncate.AtEnd, Size = UDim2.new(1, -300, 0, 20), Position = UDim2.new(0, 92, 1, -28), Parent = frame })
		end
		return frame
	end

	local function cardAction(frame: Frame, price: string, text: string, color: Color3, enabled: boolean, onClick: (() -> ())?)
		if price ~= "" then
			label({ Name = "Price", Text = price, Font = Kit.TitleFont, TextSize = 26, TextColor3 = T.Money, TextXAlignment = Enum.TextXAlignment.Right, Size = UDim2.fromOffset(180, 30), Position = UDim2.new(1, -196, 0, 10), Parent = frame })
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

	local function money(): number
		return ctx.money()
	end

	---------------------------------------------------------------------------
	-- QUESTS
	---------------------------------------------------------------------------
	do
		local panel = createPanel("Quests", "Aufgaben", "📜", T.Orange)
		local current = "session"
		local _, highlight = tabBar(panel.body, {
			{ name = "session", text = "⏱️ Diese Sitzung", color = T.Orange },
			{ name = "milestones", text = "🏆 Meilensteine", color = T.Gold },
		}, function(name)
			current = name
			panel.refresh()
		end)
		local list = scrollList(panel.body, UDim2.fromOffset(0, 60), UDim2.new(1, 0, 1, -60))

		local function questCard(order: number, quest, repeatable: boolean)
			local frame = new("Frame", { Size = UDim2.new(1, 0, 0, 120), BackgroundColor3 = T.Card, LayoutOrder = order, Parent = list }, {
				Kit.corner(16), Kit.gradient(T.CardTop, T.Card), if quest.done and not quest.claimed then Kit.stroke(T.Gold, 4) else Kit.outline(3),
			})
			local icon = quest.claimed and "✅" or (quest.done and "🎁" or (repeatable and "⏱️" or "🏆"))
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
				text = "✓ Abgeholt"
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
			if current == "session" then
				local hint = new("Frame", { Size = UDim2.new(1, 0, 0, 48), BackgroundColor3 = T.Inset, LayoutOrder = 0, Parent = list }, { Kit.corner(12), Kit.pad(8) })
				label({ Text = "⏱️ Sitzungsaufgaben: jede einmal pro Spielsitzung. Wenn du das nächste Mal ins Spiel kommst, beginnen sie von vorne.", TextWrapped = true, TextSize = 14, TextColor3 = T.SubText, Size = UDim2.fromScale(1, 1), Parent = hint })
				for _, quest in quests.session do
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
				}, { Kit.corner(14), Kit.gradient(Kit.lighten(color, 0.05), T.Card), if isToday then Kit.stroke(T.Gold, 4) else Kit.outline(3) })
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
	-- PETS: Inventar (nur eigene Pets) und Pet-Schmiede (bewusste Verbesserung)
	-- Eier oeffnet man am Ei-Stand am Brunnen – hier gibt es nichts zu kaufen
	-- ausser zusaetzlichen Pet-Plaetzen.
	---------------------------------------------------------------------------
	local function petViewport(parent: Instance, petId: string, tier: number, size: number, position: UDim2, bg: Color3, name: string?)
		local vp = new("ViewportFrame", {
			Name = name or "View",
			Size = UDim2.fromOffset(size, size),
			Position = position,
			BackgroundColor3 = bg,
			Ambient = Color3.fromRGB(190, 190, 190),
			LightColor = Color3.fromRGB(255, 255, 255),
			Parent = parent,
		}, { Kit.corner(12), Kit.stroke(Color3.new(1, 1, 1), 2, 0.5) })
		local model = PetModels.build(petId, { effects = false })
		if model then
			model.Parent = vp
			local height = model:GetAttribute("Height") or 3
			local d = height * 1.6 + 2.5
			local camera = new("Camera", { FieldOfView = 40, Parent = vp })
			camera.CFrame = CFrame.lookAt(Vector3.new(d * 0.45, height * 0.8, -d), Vector3.new(0, height * 0.45, 0))
			vp.CurrentCamera = camera
		end
		if tier > 0 then
			-- Stufen-Abzeichen oben rechts
			local badge = new("Frame", { Name = "TierBadge", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 4, 0, -4), Size = UDim2.fromOffset(30, 30), BackgroundColor3 = PetConfig.Tiers[tier].color, ZIndex = 3, Parent = vp }, { Kit.corner(15), Kit.outline(2) })
			label({ Text = PetConfig.Tiers[tier].icon, TextSize = 16, TextXAlignment = Enum.TextXAlignment.Center, Size = UDim2.fromScale(1, 1), ZIndex = 4, Parent = badge })
		end
		return vp
	end

	-- Exemplare nach Art + Stufe gruppieren (staerkste zuerst)
	local function petGroups(pets)
		local groups, byKey = {}, {}
		local equippedSet = {}
		for _, uid in pets.equipped do
			equippedSet[uid] = true
		end
		for _, entry in pets.inventory do
			local tier = entry.tier or 0
			local key = entry.id .. ":" .. tier
			local group = byKey[key]
			if not group then
				group = { key = key, id = entry.id, tier = tier, multiplier = entry.multiplier, uids = {}, free = {}, equippedUids = {}, equipped = 0 }
				byKey[key] = group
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
			if a.multiplier ~= b.multiplier then
				return a.multiplier > b.multiplier
			end
			if a.id ~= b.id then
				return PetConfig.PetsById[a.id].order < PetConfig.PetsById[b.id].order
			end
			return a.tier > b.tier
		end)
		return groups, byKey
	end

	local function tileName(group): string
		return if group.tier > 0 then "Owned_" .. group.id .. "_" .. group.tier else "Owned_" .. group.id
	end

	do
		local panel = createPanel("Pets", "Meine Pets", "🐾", T.Pink)
		local confirmRelease = nil -- uid, die nach erstem Klick bestaetigt werden muss
		local selected: string? = nil -- "id:tier" der gewaehlten Gruppe
		local summary = label({ Name = "Summary", Text = "", Font = Kit.BoldFont, TextSize = 15, TextColor3 = T.Gold, TextWrapped = true, Size = UDim2.fromOffset(330, 44), Position = UDim2.fromOffset(4, 0), Parent = panel.body })
		local topButtons = new("Frame", { Name = "Top", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 0, 0, 0), Size = UDim2.fromOffset(440, 46), BackgroundTransparency = 1, Parent = panel.body }, {
			new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Right, Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }),
		})
		-- Raster links
		local grid = new("ScrollingFrame", {
			Name = "Grid",
			Position = UDim2.fromOffset(0, 56),
			Size = UDim2.new(0, 474, 1, -56),
			BackgroundColor3 = T.Inset,
			BackgroundTransparency = 0.3,
			BorderSizePixel = 0,
			ScrollBarThickness = 8,
			ScrollBarImageColor3 = T.Gold,
			CanvasSize = UDim2.new(),
			AutomaticCanvasSize = Enum.AutomaticSize.Y,
			ScrollingDirection = Enum.ScrollingDirection.Y,
			Parent = panel.body,
		}, {
			Kit.corner(14),
			new("UIGridLayout", { CellSize = UDim2.fromOffset(104, 128), CellPadding = UDim2.fromOffset(8, 8), SortOrder = Enum.SortOrder.LayoutOrder }),
			new("UIPadding", { PaddingLeft = UDim.new(0, 8), PaddingTop = UDim.new(0, 8), PaddingRight = UDim.new(0, 14), PaddingBottom = UDim.new(0, 8) }),
		})
		-- Details rechts
		local detail = new("Frame", {
			Name = "Detail",
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.new(1, 0, 0, 56),
			Size = UDim2.new(0, 302, 1, -56),
			BackgroundColor3 = T.Card,
			Parent = panel.body,
		}, { Kit.corner(16), Kit.gradient(T.CardTop, T.Card), Kit.outline(3) })

		local function tile(order: number, group)
			local pet = PetConfig.PetsById[group.id]
			local rarity = PetConfig.Rarities[pet.rarity]
			local isSelected = group.key == selected
			local frame = new("TextButton", {
				Name = tileName(group),
				Text = "",
				AutoButtonColor = false,
				BackgroundColor3 = Kit.darken(rarity.color, 0.5),
				LayoutOrder = order,
				Parent = grid,
			}, {
				Kit.corner(14),
				Kit.gradient(Kit.darken(rarity.color, 0.25), Kit.darken(rarity.color, 0.6)),
				Kit.stroke(if isSelected then Color3.new(1, 1, 1) elseif group.equipped > 0 then T.Green else Kit.Outline, if isSelected then 4 else 3),
			})
			local vp = petViewport(frame, group.id, group.tier, 84, UDim2.fromOffset(10, 6), Kit.darken(rarity.color, 0.7))
			vp.Active = false
			label({ Name = "PetName", Text = pet.name, Font = Kit.BoldFont, TextSize = 12, TextXAlignment = Enum.TextXAlignment.Center, TextTruncate = Enum.TextTruncate.AtEnd, Size = UDim2.new(1, -6, 0, 16), Position = UDim2.fromOffset(3, 92), Parent = frame })
			label({ Name = "Mult", Text = PetConfig.multiplierText(group.multiplier), Font = Kit.BoldFont, TextSize = 13, TextColor3 = T.Money, TextXAlignment = Enum.TextXAlignment.Center, Size = UDim2.new(1, 0, 0, 16), Position = UDim2.fromOffset(0, 108), Parent = frame })
			if #group.uids > 1 then
				local count = new("Frame", { Name = "Count", Position = UDim2.fromOffset(4, 4), Size = UDim2.fromOffset(34, 22), BackgroundColor3 = T.Inset, ZIndex = 3, Parent = frame }, { Kit.corner(11), Kit.outline(2) })
				label({ Text = "×" .. #group.uids, Font = Kit.BoldFont, TextSize = 13, TextXAlignment = Enum.TextXAlignment.Center, Size = UDim2.fromScale(1, 1), ZIndex = 4, Parent = count })
			end
			if group.equipped > 0 then
				local check = new("Frame", { Name = "EquippedMark", AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -4, 0, 90), Size = UDim2.fromOffset(26, 26), BackgroundColor3 = T.Green, ZIndex = 3, Parent = frame }, { Kit.corner(13), Kit.outline(2) })
				label({ Text = "✔", TextSize = 15, TextXAlignment = Enum.TextXAlignment.Center, Size = UDim2.fromScale(1, 1), ZIndex = 4, Parent = check })
			end
			frame.Activated:Connect(function()
				selected = group.key
				confirmRelease = nil
				panel.refresh()
			end)
		end

		local function showDetail(group, state)
			for _, child in detail:GetChildren() do
				if child:IsA("GuiObject") then
					child:Destroy()
				end
			end
			if not group then
				label({ Name = "Hint", Text = "Wähle ein Pet aus.", TextSize = 16, TextXAlignment = Enum.TextXAlignment.Center, Size = UDim2.fromScale(1, 1), Parent = detail })
				return
			end
			local pet = PetConfig.PetsById[group.id]
			local rarity = PetConfig.Rarities[pet.rarity]
			petViewport(detail, group.id, group.tier, 108, UDim2.new(0.5, -54, 0, 8), Kit.darken(rarity.color, 0.55), "BigView")
			label({ Name = "Title", Text = PetConfig.displayName(group.id, group.tier), Font = Kit.TitleFont, TextSize = 20, TextColor3 = if group.tier > 0 then PetConfig.Tiers[group.tier].color else Kit.lighten(rarity.color, 0.35), TextXAlignment = Enum.TextXAlignment.Center, TextWrapped = true, Size = UDim2.new(1, -16, 0, 40), Position = UDim2.fromOffset(8, 118), Parent = detail })
			local chips = new("Frame", { Size = UDim2.new(1, 0, 0, 26), Position = UDim2.fromOffset(0, 160), BackgroundTransparency = 1, Parent = detail }, {
				new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Center, Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }),
			})
			local c1 = Kit.chip(chips, rarity.name, rarity.color, UDim2.new())
			c1.LayoutOrder = 1
			local c2 = Kit.chip(chips, PetConfig.multiplierText(group.multiplier) .. " Einnahmen", T.Green, UDim2.new())
			c2.LayoutOrder = 2
			label({ Name = "Counts", Text = string.format("Besitz: %d  ·  ausgerüstet: %d", #group.uids, group.equipped), Font = Kit.BoldFont, TextSize = 14, TextColor3 = T.Gold, TextXAlignment = Enum.TextXAlignment.Center, Size = UDim2.new(1, 0, 0, 18), Position = UDim2.fromOffset(0, 192), Parent = detail })
			local buttons = new("Frame", { Name = "Buttons", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -10), Size = UDim2.new(1, -20, 0, 172), BackgroundTransparency = 1, Parent = detail }, {
				new("UIListLayout", { Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder, VerticalAlignment = Enum.VerticalAlignment.Bottom }),
			})
			local free = group.free[1]
			local full = #state.pets.equipped >= state.pets.slots
			Kit.button({ Name = "Equip", Text = free == nil and "Alle ausgerüstet" or full and "Plätze voll" or "Ausrüsten", TextSize = 16, Color = T.Blue, Enabled = free ~= nil and not full, Size = UDim2.new(1, 0, 0, 40), LayoutOrder = 1, Parent = buttons }, function()
				act("PetEquip", { uid = free })
			end)
			Kit.button({ Name = "Unequip", Text = "Ablegen", TextSize = 16, Color = T.Orange, Enabled = group.equipped > 0, Size = UDim2.new(1, 0, 0, 40), LayoutOrder = 2, Parent = buttons }, function()
				act("PetUnequip", { uid = group.equippedUids[1] })
			end)
			local canForge = group.tier < PetConfig.MaxTier
			Kit.button({ Name = "Forge", Text = if canForge then string.format("🔨 Schmiede (%d/%d)", math.min(#group.uids, PetConfig.FuseCount), PetConfig.FuseCount) else "💎 Höchste Stufe", TextSize = 15, Color = T.Purple, Enabled = canForge, Size = UDim2.new(1, 0, 0, 40), LayoutOrder = 3, Parent = buttons }, function()
				ctx.openPanel("Forge", { pet = group.id, tier = group.tier })
			end)
			local confirming = free ~= nil and confirmRelease == free
			Kit.button({ Name = "Release", Text = confirming and "Wirklich freilassen?" or "Freilassen", TextSize = 15, Color = confirming and T.Red or T.DarkRed, Enabled = free ~= nil, Size = UDim2.new(1, 0, 0, 40), LayoutOrder = 4, Parent = buttons }, function()
				if confirmRelease == free then
					confirmRelease = nil
					act("PetRelease", { uid = free })
				else
					confirmRelease = free
					panel.refresh()
				end
			end)
		end

		function panel.refresh()
			clear(grid)
			clear(topButtons)
			local state = ctx.getState()
			if not state or not state.pets then
				return
			end
			local pets = state.pets
			local nextSlot = PetConfig.SlotUpgrades[(pets.slotUpgrades or 0) + 1]
			summary.Text = string.format("Multiplikator %s  ·  Plätze %d/%d\nInventar %d/%d", PetConfig.multiplierText(pets.multiplier or 1), #pets.equipped, pets.slots, pets.count or 0, pets.max or PetConfig.MaxInventory)
			Kit.button({ Name = "EquipBest", Text = "⭐ Beste ausrüsten", TextSize = 16, Color = T.Green, Enabled = (pets.count or 0) > 0, Size = UDim2.fromOffset(200, 46), LayoutOrder = 1, Parent = topButtons }, function()
				act("PetEquipBest")
			end)
			if nextSlot then
				Kit.button({
					Name = "BuySlot",
					Text = string.format("➕ %d. Platz %s", nextSlot.slots, Config.formatMoney(nextSlot.price)),
					TextSize = 15, Color = T.Blue, Enabled = money() >= nextSlot.price, Size = UDim2.fromOffset(220, 46), LayoutOrder = 2, Parent = topButtons,
				}, function()
					act("PetBuySlot")
				end)
			end
			local groups, byKey = petGroups(pets)
			if selected == nil or byKey[selected] == nil then
				selected = groups[1] and groups[1].key or nil
			end
			for i, group in groups do
				tile(i, group)
			end
			showDetail(selected and byKey[selected], state)
			if #groups == 0 then
				local empty = new("Frame", { Name = "Empty", Size = UDim2.fromOffset(440, 110), BackgroundColor3 = T.Inset, LayoutOrder = 1, Parent = grid }, { Kit.corner(14), Kit.pad(12) })
				label({ Text = "Du hast noch kein Pet.\nEier öffnest du an den Ei-Ständen am Brunnen in der Stadtmitte (🎪 Markt).", TextWrapped = true, TextSize = 16, TextXAlignment = Enum.TextXAlignment.Center, Size = UDim2.fromScale(1, 1), Parent = empty })
			end
		end
		panel.onClose = function()
			confirmRelease = nil
		end
	end

	---------------------------------------------------------------------------
	-- PET-SCHMIEDE: 5 gleiche Pets + Geld -> 1 Pet eine Stufe hoeher.
	-- Vorher sichtbar: was verbraucht wird, Kosten, alter und neuer Wert.
	-- Erst der zweite Klick ("Wirklich schmieden?") schickt die Anfrage.
	---------------------------------------------------------------------------
	do
		local panel = createPanel("Forge", "Pet-Schmiede", "🔨", T.Purple)
		local confirmKey: string? = nil
		local focus: string? = nil -- aus dem Inventar gewaehlte Gruppe (oben anzeigen)
		local requestCounter = 0
		local info = new("Frame", { Name = "Info", Size = UDim2.new(1, 0, 0, 52), BackgroundColor3 = T.Inset, Parent = panel.body }, { Kit.corner(12), Kit.pad(8) })
		label({ Text = string.format("Verbinde %d gleiche Pets zu einem stärkeren: Normal → ⭐ Gold (×%s Bonus) → 💎 Diamant (×%s Bonus). Art und Seltenheit bleiben gleich.", PetConfig.FuseCount, (string.gsub(tostring(PetConfig.Tiers[1].factor), "%.", ",")), (string.gsub(tostring(PetConfig.Tiers[2].factor), "%.", ","))), TextWrapped = true, TextSize = 14, TextColor3 = T.SubText, Size = UDim2.fromScale(1, 1), Parent = info })
		local list = scrollList(panel.body, UDim2.fromOffset(0, 62), UDim2.new(1, 0, 1, -62))

		local function row(order: number, group, state)
			local pet = PetConfig.PetsById[group.id]
			local rarity = PetConfig.Rarities[pet.rarity]
			local have = #group.uids
			local cost = PetConfig.fuseCost(group.id, group.tier) :: number
			local newMult = PetConfig.petMultiplier(group.id, group.tier + 1)
			local ready = have >= PetConfig.FuseCount
			local affordable = money() >= cost
			local frame = new("Frame", { Name = "Fuse_" .. group.id .. "_" .. group.tier, Size = UDim2.new(1, 0, 0, 118), BackgroundColor3 = T.Card, LayoutOrder = order, Parent = list }, {
				Kit.corner(16), Kit.gradient(T.CardTop, T.Card), Kit.stroke(if group.key == focus then Color3.new(1, 1, 1) elseif ready then T.Gold else Kit.Outline, if ready or group.key == focus then 4 else 3),
			})
			petViewport(frame, group.id, group.tier, 92, UDim2.new(0, 10, 0.5, -46), Kit.darken(rarity.color, 0.55))
			label({ Text = PetConfig.displayName(group.id, group.tier), Font = Kit.TitleFont, TextSize = 19, TextTruncate = Enum.TextTruncate.AtEnd, Size = UDim2.new(1, -330, 0, 24), Position = UDim2.fromOffset(112, 8), Parent = frame })
			label({
				Name = "Values",
				Text = string.format("%s  →  %s %s", PetConfig.multiplierText(group.multiplier), PetConfig.Tiers[group.tier + 1].icon, PetConfig.multiplierText(newMult)),
				Font = Kit.BoldFont, TextSize = 17, TextColor3 = T.Money, Size = UDim2.new(1, -330, 0, 22), Position = UDim2.fromOffset(112, 36), Parent = frame,
			})
			local _, set = Kit.progressBar(frame, UDim2.fromOffset(112, 64), UDim2.new(1, -330, 0, 18), if ready then T.Gold else T.Blue)
			set(have / PetConfig.FuseCount, string.format("%d / %d Pets", math.min(have, PetConfig.FuseCount), PetConfig.FuseCount))
			label({ Name = "Cost", Text = "Kosten: " .. Config.formatMoney(cost), Font = Kit.BoldFont, TextSize = 14, TextColor3 = if affordable then T.Gold else Color3.fromRGB(255, 150, 120), Size = UDim2.new(1, -330, 0, 18), Position = UDim2.fromOffset(112, 88), Parent = frame })
			local confirming = confirmKey == group.key
			local text = if not ready then "Zu wenige Pets" elseif not affordable then "Zu wenig Geld" elseif confirming then "✔ Wirklich schmieden?" else "🔨 Schmieden"
			Kit.button({ Name = "Fuse", Text = text, TextSize = 16, Color = if confirming then T.Red else T.Purple, Enabled = ready and affordable, Size = UDim2.fromOffset(200, 52), AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -14, 0.5, 0), Parent = frame }, function()
				if confirmKey ~= group.key then
					confirmKey = group.key
					panel.refresh()
					return
				end
				confirmKey = nil
				requestCounter += 1
				local result = act("PetFuse", { pet = group.id, tier = group.tier, requestId = string.format("fuse-%d-%d", os.clock() * 1000 // 1, requestCounter) })
				if result.ok then
					ctx.toast("🔨 " .. tostring(result.message), "success")
					if ctx.onReward then
						ctx.onReward(frame)
					end
					focus = result.id .. ":" .. result.tier
				end
				panel.refresh()
			end)
			if confirming then
				label({ Name = "Warning", Text = string.format("%d Pets werden verbraucht", PetConfig.FuseCount), Font = Kit.BoldFont, TextSize = 12, TextColor3 = Color3.fromRGB(255, 170, 150), TextXAlignment = Enum.TextXAlignment.Center, Size = UDim2.fromOffset(200, 14), AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -14, 1, -20), Parent = frame })
			end
		end

		function panel.refresh(opts)
			if opts and opts.pet then
				focus = opts.pet .. ":" .. tostring(opts.tier or 0)
				confirmKey = nil
			end
			clear(list)
			local state = ctx.getState()
			if not state or not state.pets then
				return
			end
			local groups = petGroups(state.pets)
			local shown = {}
			for _, group in groups do
				if group.tier < PetConfig.MaxTier then
					table.insert(shown, group)
				end
			end
			-- gewaehlte Gruppe zuerst, dann bereite, dann nach Fortschritt
			table.sort(shown, function(a, b)
				local fa, fb = a.key == focus, b.key == focus
				if fa ~= fb then
					return fa
				end
				local ra, rb = #a.uids >= PetConfig.FuseCount, #b.uids >= PetConfig.FuseCount
				if ra ~= rb then
					return ra
				end
				if #a.uids ~= #b.uids then
					return #a.uids > #b.uids
				end
				return a.multiplier > b.multiplier
			end)
			for i, group in shown do
				row(i, group, state)
			end
			if #shown == 0 then
				local empty = new("Frame", { Name = "Empty", Size = UDim2.new(1, 0, 0, 90), BackgroundColor3 = T.Inset, LayoutOrder = 1, Parent = list }, { Kit.corner(14), Kit.pad(12) })
				label({ Text = "Noch keine Pets zum Schmieden. Sammle gleiche Pets an den Ei-Ständen.", TextWrapped = true, TextSize = 16, TextXAlignment = Enum.TextXAlignment.Center, Size = UDim2.fromScale(1, 1), Parent = empty })
			end
		end
		panel.onClose = function()
			confirmKey = nil
		end
	end

	---------------------------------------------------------------------------
	-- ROBUX
	---------------------------------------------------------------------------
	do
		local panel = createPanel("Robux", "Shop", "🛒", T.Red)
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
	-- REBIRTH (x2 je Rebirth) – geprueft und ausgefuehrt wird auf dem Server
	---------------------------------------------------------------------------
	do
		local panel = createPanel("Rebirth", "Rebirth", "🔁", T.Purple)
		local view = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Parent = panel.body })
		local confirming = false

		function panel.refresh()
			clear(view)
			local state = ctx.getState()
			local info = state and state.rebirth
			if not info then
				label({ Text = "Wird geladen …", TextXAlignment = Enum.TextXAlignment.Center, Size = UDim2.new(1, 0, 0, 40), Parent = view })
				return
			end
			-- Kopf: jetziger Multiplikator  ->  Multiplikator nach dem Rebirth
			local function multCard(name: string, x: number, title: string, value: number, color: Color3)
				local cardFrame = new("Frame", { Name = name, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, x, 0, 10), Size = UDim2.fromOffset(250, 130), BackgroundColor3 = color, Parent = view }, {
					Kit.corner(18), Kit.outline(3), Kit.gradient(Kit.lighten(color, 0.12), Kit.darken(color, 0.3)),
				})
				label({ Text = title, Font = Kit.BoldFont, TextSize = 18, TextColor3 = Color3.fromRGB(255, 240, 200), TextXAlignment = Enum.TextXAlignment.Center, Size = UDim2.new(1, 0, 0, 26), Position = UDim2.fromOffset(0, 10), Parent = cardFrame })
				label({ Name = "Value", Text = "×" .. Config.formatNumber(value), Font = Kit.TitleFont, TextSize = 64, Outline = 4, TextXAlignment = Enum.TextXAlignment.Center, Size = UDim2.new(1, 0, 0, 74), Position = UDim2.fromOffset(0, 40), Parent = cardFrame })
				return cardFrame
			end
			multCard("Now", -160, "Jetzt", info.multiplier, T.Blue)
			multCard("After", 160, "Nach dem Rebirth", info.nextMultiplier, T.Purple)
			label({ Text = "➜", Font = Kit.TitleFont, TextSize = 48, TextColor3 = T.Money, TextXAlignment = Enum.TextXAlignment.Center, AnchorPoint = Vector2.new(0.5, 0), Size = UDim2.fromOffset(60, 60), Position = UDim2.new(0.5, 0, 0, 45), Parent = view })
			-- Voraussetzung: in diesem Durchgang verdienen
			label({
				Name = "Gain",
				Text = if info.ready then "✅ Rebirth bereit – alle Geschäfte verdienen danach doppelt so viel!" else string.format("Verdiene %s in diesem Durchgang", Config.formatMoney(info.cost)),
				Font = Kit.TitleFont, TextSize = 21, TextColor3 = if info.ready then T.Money else T.Text,
				TextXAlignment = Enum.TextXAlignment.Center, Size = UDim2.new(1, 0, 0, 30), Position = UDim2.fromOffset(0, 154), Parent = view,
			})
			local _, setProgress = Kit.progressBar(view, UDim2.new(0.5, -260, 0, 192), UDim2.fromOffset(520, 26), T.Purple)
			setProgress(info.earned / math.max(1, info.cost), Config.formatMoney(math.min(info.earned, info.cost)) .. " / " .. Config.formatMoney(info.cost))
			label({
				Text = "Beim Rebirth startest du neu (Geld, Gebäude und Geschäftsstufen). Du behältst den Multiplikator, Pets, Level, Aufgaben und den Tagesbonus. Jeder weitere Rebirth braucht mehr Einnahmen.",
				TextSize = 15, TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Center, Size = UDim2.new(1, -40, 0, 44), Position = UDim2.fromOffset(20, 232), Parent = view,
			})
			Kit.button({
				Name = "DoRebirth",
				Text = if confirming then "Ja, Rebirth jetzt!" else "🔁 Rebirth",
				TextSize = 24,
				Color = if confirming then T.Red else T.Purple,
				Enabled = info.ready,
				AnchorPoint = Vector2.new(0.5, 0),
				Size = UDim2.fromOffset(320, 72),
				Position = UDim2.new(0.5, 0, 0, 312),
				Parent = view,
			}, function()
				if not confirming then
					confirming = true
					panel.refresh()
					task.delay(4, function()
						if confirming then
							confirming = false
							if panel.root.Visible then
								panel.refresh()
							end
						end
					end)
					return
				end
				confirming = false
				local result = act("Rebirth")
				if result.ok then
					ctx.closePanels()
				end
			end)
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
			local travel = row(order, "🧭 Reisen: zu deinem Grundstück oder zum Markt (Eier, Quiz)")
			for i, entry in { { "🏠 Heim", "TeleportHome", T.Orange }, { "🎪 Markt", "TeleportMarket", T.Teal } } do
				Kit.button({ Name = entry[2], Text = entry[1], TextSize = 17, Color = entry[3], Size = UDim2.fromOffset(120, 50), AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -14 - (2 - i) * 130, 0.5, 0), Parent = travel }, function()
					if ctx.teleport then
						ctx.teleport(entry[2])
					else
						act(entry[2])
					end
				end)
			end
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
