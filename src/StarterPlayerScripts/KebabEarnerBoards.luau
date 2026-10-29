--[[
	KebabEarnerBoards  (ModuleScript)
	Ort: StarterPlayer > StarterPlayerScripts > KebabEarnerBoards
	(liegt neben KebabClient, der es startet)

	Anzeige ueber jeder Geschaefts-Station (Idle-Tycoon-Stil):
	  * Name und Stufe, Verdienst pro Durchlauf (gross)
	  * Fortschrittsbalken des laufenden Durchlaufs (laeuft fluessig im Client,
	    Start/Ende kommen als Attribute vom Server)
	  * eigene Stationen: "▶ E: Verkaufen" bzw. "⚙ Automatisch"; der Preis der
	    naechsten Stufe steht nur im Tutorial auf der grossen Anzeige, sonst
	    klein direkt ueber dem Feld (nur aus der Naehe sichtbar)
	  * bei jeder Auszahlung huepft der Betrag, "+$X" steigt auf
	Gezeigt wird nur, was der Server in die Attribute schreibt – gekauft und
	bezahlt wird ausschliesslich auf dem Server.
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Kit = require(script.Parent:WaitForChild("KebabUIKit"))
local FX = require(script.Parent:WaitForChild("KebabFX"))
local Config = require(ReplicatedStorage:WaitForChild("KebabConfig"))

local EarnerBoards = {}

local T = Kit.Theme
local new = Kit.new
local player = Players.LocalPlayer

local boards = {} -- [Model] = { gui, refs ... }
local ctx

local function text(props: { [string]: any }): TextLabel
	props.BackgroundTransparency = 1
	props.TextScaled = true
	props.Font = props.Font or Kit.TitleFont
	props.TextColor3 = props.TextColor3 or T.Text
	local outline = props.Outline or 3
	props.Outline = nil
	local label = new("TextLabel", props)
	Kit.textOutline(label, outline)
	return label
end

local function build(model: Model)
	local earner = Config.EarnersById[model:GetAttribute("EarnerId") or ""]
	local base = model:WaitForChild("Base", 5)
	if not earner or not base or boards[model] then
		return
	end
	local mine = model:GetAttribute("OwnerUserId") == player.UserId
	local gui = new("BillboardGui", {
		Name = "EarnerBoard_" .. earner.id,
		Adornee = base,
		Size = UDim2.fromScale(10, 6.2),
		StudsOffset = Vector3.new(0, 8.5, 0),
		MaxDistance = if mine then 140 else 70,
		LightInfluence = 0,
		ResetOnSpawn = false,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		Parent = player:WaitForChild("PlayerGui"),
	})
	local card = new("Frame", {
		Name = "Card",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = T.Panel,
		BackgroundTransparency = 0.05,
		Parent = gui,
	}, { new("UICorner", { CornerRadius = UDim.new(0.14, 0) }), Kit.outline(3), Kit.gradient(Kit.lighten(earner.color, 0.1), Kit.darken(earner.color, 0.35)) })
	local title = text({ Name = "Title", Text = earner.icon .. " " .. earner.name, Size = UDim2.fromScale(0.62, 0.2), Position = UDim2.fromScale(0.04, 0.04), TextXAlignment = Enum.TextXAlignment.Left, Parent = card })
	local level = text({ Name = "Level", Text = "Lv 1", TextColor3 = Color3.fromRGB(255, 240, 150), Size = UDim2.fromScale(0.26, 0.2), Position = UDim2.fromScale(0.7, 0.04), TextXAlignment = Enum.TextXAlignment.Right, Parent = card })
	local value = text({ Name = "Value", Text = "$0", TextColor3 = T.Money, Size = UDim2.fromScale(0.92, 0.3), Position = UDim2.fromScale(0.04, 0.24), Outline = 3.5, Parent = card })
	local pop = new("UIScale", { Scale = 1, Parent = value })
	local barBack = new("Frame", { Name = "Bar", Size = UDim2.fromScale(0.92, 0.13), Position = UDim2.fromScale(0.04, 0.56), BackgroundColor3 = T.Inset, Parent = card }, {
		new("UICorner", { CornerRadius = UDim.new(0.5, 0) }), Kit.outline(2),
	})
	local barFill = new("Frame", { Name = "Fill", Size = UDim2.fromScale(0, 1), BackgroundColor3 = T.Money, Parent = barBack }, {
		new("UICorner", { CornerRadius = UDim.new(0.5, 0) }), Kit.gradient(Color3.fromRGB(190, 255, 160), Color3.fromRGB(60, 210, 70)),
	})
	local status = text({ Name = "Status", Text = "", Size = UDim2.fromScale(0.92, 0.13), Position = UDim2.fromScale(0.04, 0.71), Outline = 2.5, Parent = card })
	local cost = text({ Name = "Cost", Text = "", TextColor3 = Color3.fromRGB(255, 225, 70), Size = UDim2.fromScale(0.92, 0.13), Position = UDim2.fromScale(0.04, 0.85), Outline = 2.5, Parent = card })
	local floats = new("Frame", { Name = "Floats", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 5, Parent = card })
	-- Preis der naechsten Stufe klein direkt ueber dem Feld (nur eigene Stationen, nur aus der Naehe)
	local fieldPrice = nil
	local button = model:FindFirstChild("Button")
	if mine and button then
		local fieldGui = new("BillboardGui", {
			Name = "FieldPrice_" .. earner.id,
			Adornee = button,
			Size = UDim2.fromScale(5, 1.1),
			StudsOffset = Vector3.new(0, 1.6, 0),
			MaxDistance = 24,
			LightInfluence = 0,
			ResetOnSpawn = false,
			Parent = player:WaitForChild("PlayerGui"),
		})
		fieldPrice = text({ Name = "Price", Text = "", Size = UDim2.fromScale(1, 1), Outline = 2.5, Parent = fieldGui })
		model.AncestryChanged:Connect(function()
			if not model:IsDescendantOf(Workspace) then
				fieldGui:Destroy()
			end
		end)
	end
	local entry = { model = model, gui = gui, earner = earner, mine = mine, title = title, level = level, value = value, pop = pop, fill = barFill, status = status, cost = cost, floats = floats, fieldPrice = fieldPrice }
	boards[model] = entry
	EarnerBoards.refresh(entry)
	for _, name in { "Level", "Value", "Auto", "NextCost", "Running" } do
		model:GetAttributeChangedSignal(name):Connect(function()
			EarnerBoards.refresh(entry)
		end)
	end
	model.AncestryChanged:Connect(function()
		if not model:IsDescendantOf(Workspace) then
			gui:Destroy()
			boards[model] = nil
		end
	end)
end

-- Texte aus den Attributen der Station
function EarnerBoards.refresh(entry)
	local model = entry.model
	local level = model:GetAttribute("Level") or 0
	local value = model:GetAttribute("Value") or 0
	local interval = model:GetAttribute("Interval") or 1
	local auto = model:GetAttribute("Auto") == true
	entry.level.Text = "Lv " .. level
	entry.value.Text = Config.formatMoney(value)
	if not entry.mine then
		entry.status.Text = if auto then "⚙ Automatisch" else ""
		entry.cost.Text = ""
		return
	end
	if auto then
		entry.status.Text = string.format("⚙ Automatisch · %s/s", Config.formatMoney(value / math.max(interval, 0.05)))
		entry.status.TextColor3 = Color3.fromRGB(190, 255, 170)
	else
		entry.status.Text = if model:GetAttribute("Running") then "⏳ Wird zubereitet …" else "▶ E drücken: Verkaufen"
		entry.status.TextColor3 = T.Text
	end
	local nextCost = model:GetAttribute("NextCost") or -1
	local money = ctx and ctx.money() or 0
	-- Stufen-Hinweis auf der grossen Anzeige nur im Tutorial
	local tutorial = ctx ~= nil and ctx.tutorialStep() ~= nil and ctx.tutorialStep() < 5
	if not tutorial then
		entry.cost.Text = ""
	elseif nextCost < 0 then
		entry.cost.Text = "⭐ Höchststufe"
	elseif money >= nextCost then
		entry.cost.Text = "⬆ Aufs Feld: " .. Config.formatMoney(nextCost)
		entry.cost.TextColor3 = Color3.fromRGB(150, 255, 120)
	else
		entry.cost.Text = "⬆ Stufe " .. (level + 1) .. ": " .. Config.formatMoney(nextCost)
		entry.cost.TextColor3 = Color3.fromRGB(255, 225, 70)
	end
	-- dezenter Preis direkt am Feld (nur aus der Naehe sichtbar)
	if entry.fieldPrice then
		entry.fieldPrice.Text = if nextCost < 0 then "⭐ MAX" else "⬆ " .. Config.formatMoney(nextCost)
		entry.fieldPrice.TextColor3 = if nextCost >= 0 and money >= nextCost then Color3.fromRGB(150, 255, 120) else Color3.fromRGB(255, 255, 255)
	end
end

-- Auszahlung: Betrag huepft, "+$X" steigt auf
local function onPayout(payload)
	if type(payload) ~= "table" or type(payload.earnerId) ~= "string" then
		return
	end
	for model, entry in boards do
		if entry.mine and model:GetAttribute("EarnerId") == payload.earnerId then
			entry.pop.Scale = 1.25
			FX.tween(entry.pop, 0.3, { Scale = 1 }, Enum.EasingStyle.Back)
			if not FX.reduced() and (ctx == nil or ctx.settings.Popups ~= false) then
				local float = text({
					Name = "Plus",
					Text = "+" .. Config.formatMoney(tonumber(payload.amount) or 0),
					TextColor3 = T.Money,
					AnchorPoint = Vector2.new(0.5, 0.5),
					Size = UDim2.fromScale(0.6, 0.18),
					Position = UDim2.fromScale(0.5, 0.3),
					ZIndex = 6,
					Parent = entry.floats,
				})
				FX.tween(float, 0.8, { Position = UDim2.fromScale(0.5, -0.15), TextTransparency = 1 })
				task.delay(0.85, function()
					float:Destroy()
				end)
			end
		end
	end
end

function EarnerBoards.refreshAll()
	for _, entry in boards do
		EarnerBoards.refresh(entry)
	end
end

function EarnerBoards.init(context)
	ctx = context
	for _, model in CollectionService:GetTagged("KebabStation") do
		task.spawn(build, model)
	end
	CollectionService:GetInstanceAddedSignal("KebabStation"):Connect(function(model)
		task.spawn(build, model)
	end)
	local remotes = ReplicatedStorage:WaitForChild("KebabRemotes")
	remotes:WaitForChild("SaleFx").OnClientEvent:Connect(onPayout)
	-- Fortschrittsbalken fluessig im Client
	RunService.RenderStepped:Connect(function()
		local t = Workspace:GetServerTimeNow()
		for model, entry in boards do
			local running = model:GetAttribute("Running") == true
			local start = model:GetAttribute("CycleStart") or 0
			local finish = model:GetAttribute("CycleEnd") or 0
			local fraction = 0
			if running and finish > start then
				fraction = math.clamp((t - start) / (finish - start), 0, 1)
			end
			-- sehr schnelle Durchlaeufe: voller Balken statt Flackern
			if running and (finish - start) < 0.35 then
				fraction = 1
			end
			entry.fill.Size = UDim2.fromScale(fraction, 1)
			entry.fill.Visible = fraction > 0.001
		end
	end)
	-- Geld aendert sich -> Preisfarben aktualisieren
	player:GetAttributeChangedSignal("Money"):Connect(function()
		EarnerBoards.refreshAll()
	end)
end

return EarnerBoards
