--[[
	KebabStandBoard  (ModuleScript)
	Ort: StarterPlayer > StarterPlayerScripts > KebabStandBoard
	(liegt neben KebabClient, der es startet)

	Anzeige direkt ueber der eigenen Verkaufstheke – nur fuer den Besitzer und
	nur, wenn er in der Naehe steht:
	  * Verkaufswert pro Doener (huepft bei jedem Verkauf, Muenzen steigen auf)
	  * Zubereitungszeit und Kundenandrang
	  * zwei Knoepfe fuer die wichtigsten Verbesserungen: Preis (Geheimrezept)
	    und Tempo (schnellere Zubereitung), mit Preis bzw. "Fehlt $X"
	Gekauft wird genau wie im Menue ueber den Server (Anfrage "BuyUpgrade");
	der Server prueft Geld, Voraussetzungen und Hoechststufe.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Kit = require(script.Parent:WaitForChild("KebabUIKit"))
local FX = require(script.Parent:WaitForChild("KebabFX"))
local Config = require(ReplicatedStorage:WaitForChild("KebabConfig"))

local StandBoard = {}

local T = Kit.Theme
local new = Kit.new
local player = Players.LocalPlayer

local SHOW_DISTANCE = 55 -- so nah muss man an der Theke stehen
local BUTTONS = {
	{ id = "price", text = "Preis ⬆" },
	{ id = "speed", text = "Tempo ⬆" },
}

local ctx
local board: BillboardGui? = nil
local anchor: Part? = nil
local refs: { [string]: any } = { buttons = {} }
local busy = false
local lastPop = 0
local rng = Random.new()

-- Mitte der Bestellschalter des eigenen Grundstuecks (dort steht man zum Verkaufen)
local function counterCenter(): Vector3?
	local index = player:GetAttribute("PlotIndex")
	local plots = Workspace:FindFirstChild("KebabPlots")
	local plot = index and plots and plots:FindFirstChild("Plot" .. tostring(index))
	local buildings = plot and plot:FindFirstChild("Buildings")
	local service = plot and plot:FindFirstChild("Service")
	if not buildings or not buildings:FindFirstChild("sales") or not service then
		return nil
	end
	local sum, count = Vector3.zero, 0
	for _, part in service:GetChildren() do
		if part:IsA("BasePart") then
			sum += part.Position
			count += 1
		end
	end
	return if count > 0 then sum / count else nil
end

local function textLabel(props: { [string]: any }): TextLabel
	props.BackgroundTransparency = 1
	props.TextScaled = true
	props.Font = props.Font or Kit.BoldFont
	props.TextColor3 = props.TextColor3 or T.Text
	return new("TextLabel", props)
end

local function build()
	local part = Instance.new("Part")
	part.Name = "StandBoardAnchor"
	part.Size = Vector3.new(1, 1, 1)
	part.Transparency = 1
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Parent = FX.folder()
	anchor = part

	local gui = new("BillboardGui", {
		Name = "StandBoard",
		Adornee = part,
		Size = UDim2.fromScale(12, 6.4),
		MaxDistance = 90,
		LightInfluence = 0,
		AlwaysOnTop = false,
		Enabled = false,
		ResetOnSpawn = false,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		Parent = player:WaitForChild("PlayerGui"),
	})
	board = gui
	local card = new("Frame", {
		Name = "Card",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = T.Panel,
		BackgroundTransparency = 0.06,
		Parent = gui,
	}, { new("UICorner", { CornerRadius = UDim.new(0.12, 0) }), Kit.stroke(T.Gold, 3), Kit.gradient(T.PanelTop, T.Panel) })
	refs.title = textLabel({ Name = "Title", Text = "🥙 Dein Dönerstand", Font = Kit.TitleFont, TextColor3 = T.Gold, Size = UDim2.fromScale(0.9, 0.16), Position = UDim2.fromScale(0.05, 0.04), Parent = card })
	local earn = textLabel({ Name = "Earn", Text = "$0 pro Döner", Font = Kit.TitleFont, TextColor3 = T.Money, Size = UDim2.fromScale(0.9, 0.24), Position = UDim2.fromScale(0.05, 0.2), Parent = card })
	new("UIStroke", { Color = Color3.fromRGB(10, 40, 10), Thickness = 2, Parent = earn })
	refs.earn = earn
	refs.pop = new("UIScale", { Parent = earn })
	refs.info = textLabel({ Name = "Info", Text = "", Font = Kit.BodyFont, TextColor3 = T.SubText, Size = UDim2.fromScale(0.9, 0.12), Position = UDim2.fromScale(0.05, 0.45), Parent = card })
	refs.coins = new("Frame", { Name = "Coins", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 5, Parent = card })

	for i, def in BUTTONS do
		local button = new("TextButton", {
			Name = "Upgrade_" .. def.id,
			Text = "",
			AutoButtonColor = true,
			BackgroundColor3 = T.Gray,
			Size = UDim2.fromScale(0.43, 0.33),
			Position = UDim2.fromScale(if i == 1 then 0.05 else 0.52, 0.61),
			Parent = card,
		}, { new("UICorner", { CornerRadius = UDim.new(0.22, 0) }), Kit.stroke(Color3.new(1, 1, 1), 2, 0.3) })
		local title = textLabel({ Name = "Title", Text = def.text, Font = Kit.TitleFont, Size = UDim2.fromScale(0.9, 0.48), Position = UDim2.fromScale(0.05, 0.06), Parent = button })
		local cost = textLabel({ Name = "Cost", Text = "", Font = Kit.BoldFont, Size = UDim2.fromScale(0.9, 0.38), Position = UDim2.fromScale(0.05, 0.56), Parent = button })
		local entry = { button = button, title = title, cost = cost, enabled = false }
		refs.buttons[def.id] = entry
		button.Activated:Connect(function()
			if busy or not entry.enabled then
				return
			end
			busy = true
			local result = ctx.request("BuyUpgrade", { id = def.id })
			busy = false
			if result.ok then
				FX.pulse(button, 0.2)
			elseif result.message then
				ctx.toast(result.message, "warning")
			end
			StandBoard.refresh()
		end)
	end
end

-- Texte und Knoepfe auf den aktuellen Stand bringen (nur wenn sichtbar)
function StandBoard.refresh()
	if not board or not board.Enabled or not ctx then
		return
	end
	local state = ctx.getState()
	if not state or not state.stats then
		return
	end
	local stats = state.stats
	local owned = ctx.ownedSet()
	refs.title.Text = if owned.restaurant then "🍽️ Dein Restaurant" elseif owned.shop then "🏪 Dein Dönerladen" else "🥙 Dein Dönerstand"
	refs.earn.Text = Config.formatMoney(Config.saleValue(stats)) .. " pro Döner"
	local perMinute = if stats.spawnInterval == math.huge then 0 else 60 / stats.spawnInterval * stats.orderMultiplier
	refs.info.Text = string.format("⏱ %.1fs Zubereitung  ·  👥 %.1f Kunden/min", stats.prepTime, perMinute)
	local money = ctx.money()
	for _, def in BUTTONS do
		local entry = refs.buttons[def.id]
		local upgrade = Config.UpgradesById[def.id]
		local level = (state.upgrades and state.upgrades[def.id]) or 0
		local cost = Config.upgradeCost(def.id, level)
		local locked = #Config.missingRequirements(upgrade.requires, owned) > 0
		local text, color
		entry.enabled = false
		if locked then
			text, color = "🔒 gesperrt", T.Gray
		elseif not cost then
			text, color = "MAX", T.Gray
		elseif money >= cost then
			text, color = Config.formatMoney(cost), T.Green
			entry.enabled = true
		else
			text, color = "Fehlt " .. Config.formatMoney(cost - money), T.Orange
		end
		entry.title.Text = string.format("%s %s  %d/%d", upgrade.icon, def.text, level, upgrade.maxLevel)
		entry.cost.Text = text
		entry.button.BackgroundColor3 = color
		entry.button.AutoButtonColor = entry.enabled
	end
end

-- Verkauf: Wert huepft, ein paar Muenzen steigen auf
local function pop()
	if not board or not board.Enabled or os.clock() - lastPop < 0.25 then
		return
	end
	lastPop = os.clock()
	refs.pop.Scale = 1.35
	FX.tween(refs.pop, 0.35, { Scale = 1 }, Enum.EasingStyle.Back)
	if FX.reduced() then
		return
	end
	for _ = 1, 3 do
		local x = rng:NextNumber(0.2, 0.8)
		local coin = new("TextLabel", {
			Name = "Coin",
			Text = "💰",
			TextScaled = true,
			BackgroundTransparency = 1,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Size = UDim2.fromScale(0.09, 0.16),
			Position = UDim2.fromScale(x, 0.36),
			ZIndex = 6,
			Parent = refs.coins,
		})
		FX.tween(coin, 0.7, { Position = UDim2.fromScale(x + rng:NextNumber(-0.08, 0.08), -0.05), TextTransparency = 1 })
		task.delay(0.75, function()
			coin:Destroy()
		end)
	end
end

function StandBoard.init(context)
	ctx = context
	build()
	local remotes = ReplicatedStorage:WaitForChild("KebabRemotes")
	remotes:WaitForChild("SaleFx").OnClientEvent:Connect(pop)
	-- sichtbar nur in der Naehe der eigenen Theke (und nicht ganz am Anfang des Tutorials)
	task.spawn(function()
		while board and board.Parent do
			task.wait(0.25)
			local center = counterCenter()
			local step = ctx.tutorialStep()
			local character = player.Character
			local root = character and character:FindFirstChild("HumanoidRootPart")
			local show = false
			if center and root and root:IsA("BasePart") and (step == nil or step >= 4) and anchor then
				local position = center + Vector3.new(0, 9, 0)
				if (anchor.Position - position).Magnitude > 0.01 then
					anchor.CFrame = CFrame.new(position)
				end
				show = (root.Position - position).Magnitude < SHOW_DISTANCE
			end
			if show ~= board.Enabled then
				board.Enabled = show
				StandBoard.refresh()
			end
		end
	end)
end

return StandBoard
