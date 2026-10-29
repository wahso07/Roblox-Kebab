--[[
	KebabEconomy  (ModuleScript)
	Ort: ServerScriptService > KebabEconomy

	Geld- und Kaufsystem. NUR hier wird Geld veraendert.
	  * Geld gutschreiben (Geschaefte, Belohnungen, Robux-Pakete)
	  * Kauf-Felder kaufen – mit Pruefung von Grundstueck, Reihenfolge
	    (nur die naechsten Felder sind kaufbar), Preis und Doppelkauf
	  * Statuspaket an den Client senden
	Die Geschaefte selbst (Durchlaeufe, Stufen) stecken in KebabEarners.

	Der Client schickt hoechstens eine Item-ID. Preis, Voraussetzungen und
	Wirkung kommen ausschliesslich aus der Server-Konfiguration.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("KebabConfig"))

local Economy = {}

local states = {} -- [Player] = { stats, passes, passiveCarry, lastManualSale, lastFailNotice }
local deps -- wird in init gesetzt: { Data, Plots, Tutorial, Customers, Remotes }

function Economy.init(dependencies)
	deps = dependencies
end

-------------------------------------------------------------------------------
-- Zustand
-------------------------------------------------------------------------------
function Economy.setup(player: Player)
	states[player] = {
		stats = nil,
		passes = {},
		passiveCarry = 0,
		lastManualSale = 0,
		lastFailNotice = 0,
		sessionEarned = 0,
	}
	local leaderstats = Instance.new("Folder")
	leaderstats.Name = "leaderstats"
	local money = Instance.new("NumberValue")
	money.Name = "Geld"
	money.Parent = leaderstats
	local stage = Instance.new("IntValue")
	stage.Name = "Stufe"
	stage.Parent = leaderstats
	leaderstats.Parent = player
end

function Economy.cleanup(player: Player)
	states[player] = nil
end

function Economy.getState(player: Player)
	return states[player]
end

function Economy.getStats(player: Player)
	local state = states[player]
	return state and state.stats or nil
end

function Economy.setPass(player: Player, key: string, owned: boolean)
	local state = states[player]
	if state then
		state.passes[key] = owned or nil
		Economy.recompute(player)
	end
end

local function syncMoneyDisplay(player: Player, data)
	player:SetAttribute("Money", data.Money)
	local leaderstats = player:FindFirstChild("leaderstats")
	local money = leaderstats and leaderstats:FindFirstChild("Geld")
	if money then
		(money :: NumberValue).Value = data.Money
	end
end

-- Berechnet alle Werte neu (nach Kauf, Upgrade, Gamepass)
function Economy.recompute(player: Player)
	local state = states[player]
	local data = deps.Data.get(player)
	if not state or not data then
		return nil
	end
	state.bonus = Economy.bonusFor(player)
	local stats = Config.computeStats(data.Owned, {}, state.passes, state.bonus.mods)
	-- Einkommen kommt aus den Geschaeften (KebabEarners)
	local auto, total = deps.Earners.income(player)
	stats.passivePerSec = auto
	stats.estimatedIncome = total
	state.stats = stats
	local level = Config.levelFromXP(data.XP)
	player:SetAttribute("Level", level)
	player:SetAttribute("Stage", stats.stage)
	player:SetAttribute("Staff", stats.staff)
	player:SetAttribute("IncomeRate", auto)
	local leaderstats = player:FindFirstChild("leaderstats")
	local stageValue = leaderstats and leaderstats:FindFirstChild("Stufe")
	if stageValue then
		(stageValue :: IntValue).Value = stats.stage
	end
	syncMoneyDisplay(player, data)
	return stats
end

-- Alle Boni eines Spielers (Pets + Level), serverseitig aus dem Spielstand.
-- Einnahmen = Basis x (1 + Level-Bonus) x Pet-Multiplikator
function Economy.bonusFor(player: Player)
	local data = deps.Data.get(player)
	if not data then
		return { mods = {}, petMultiplier = 1, levelPct = 0, xpPct = 0, questPct = 0 }
	end
	local petMultiplier = deps.Pets.multiplierFor(player)
	local level = Config.levelFromXP(data.XP)
	local levelPct = Config.levelBonusPct(level)
	return {
		mods = {
			incomePct = levelPct,
			petMultiplier = petMultiplier,
			counterStaff = data.StaffCounter >= 0 and data.StaffCounter or nil,
		},
		petMultiplier = petMultiplier,
		levelPct = levelPct,
		xpPct = 0,
		questPct = 0,
	}
end

-------------------------------------------------------------------------------
-- Erfahrung (XP)
-------------------------------------------------------------------------------
function Economy.addXP(player: Player, amount: number, _reason: string?)
	local data = deps.Data.get(player)
	local state = states[player]
	if not data or not state or type(amount) ~= "number" or amount ~= amount or amount <= 0 then
		return 0
	end
	local bonus = state.bonus or Economy.bonusFor(player)
	state.xpCarry = (state.xpCarry or 0) + amount * (1 + bonus.xpPct / 100)
	local whole = math.floor(state.xpCarry)
	if whole < 1 then
		return 0
	end
	state.xpCarry -= whole
	local before = Config.levelFromXP(data.XP)
	data.XP += whole
	local after = Config.levelFromXP(data.XP)
	player:SetAttribute("XP", data.XP)
	if after > before then
		player:SetAttribute("Level", after)
		Economy.notify(player, string.format("⭐ Level %d erreicht! Einnahmen-Bonus jetzt +%d%%", after, Config.levelBonusPct(after)), "level")
		Economy.recompute(player)
		deps.Earners.recompute(player)
		Economy.pushState(player)
	end
	return whole
end

-------------------------------------------------------------------------------
-- Geld
-------------------------------------------------------------------------------
-- Schreibt Geld gut. amount muss eine positive, endliche Zahl sein.
function Economy.addMoney(player: Player, amount: number, _reason: string?): boolean
	local data = deps.Data.get(player)
	local state = states[player]
	if not data or not state then
		return false
	end
	if type(amount) ~= "number" or amount ~= amount or amount <= 0 or amount == math.huge then
		return false
	end
	amount = math.floor(amount)
	if amount <= 0 then
		return false
	end
	data.Money += amount
	data.TotalEarned += amount
	state.sessionEarned += amount
	syncMoneyDisplay(player, data)
	-- Geld-Meilensteine (1.000, 10.000, ... insgesamt verdient): einmalig feiern
	local mark = data.Stats.MoneyMark
	local nextMark = if mark <= 0 then 1000 else mark * 10
	if data.TotalEarned >= nextMark then
		while data.TotalEarned >= nextMark * 10 do
			nextMark *= 10
		end
		data.Stats.MoneyMark = nextMark
		deps.Remotes.Effect:FireClient(player, { kind = "moneyGoal", amount = nextMark })
	end
	-- Quest-Ereignisse: nur echtes Geschaeftseinkommen zaehlt (keine Belohnungen, kein Robux)
	if _reason == "sale" or _reason == "passive" or _reason == "delivery" then
		deps.Quests.onEvent(player, "earn", amount)
	end
	if _reason == "passive" then
		data.Stats.Produced += amount
		deps.Quests.onEvent(player, "produce", amount)
	end
	return true
end

-- Zieht Geld ab, wenn genug vorhanden ist. Nie negativ.
local function trySpend(player: Player, amount: number): boolean
	local data = deps.Data.get(player)
	if not data or type(amount) ~= "number" or amount < 0 or amount ~= amount then
		return false
	end
	if data.Money < amount then
		return false
	end
	data.Money -= amount
	syncMoneyDisplay(player, data)
	return true
end

-- Fuer andere Server-Module (Pets): bucht ab, wenn genug Geld da ist
function Economy.spend(player: Player, amount: number): boolean
	return trySpend(player, amount)
end

function Economy.notify(player: Player, text: string, kind: string?)
	deps.Remotes.Notify:FireClient(player, { text = text, kind = kind or "info" })
end

-------------------------------------------------------------------------------
-- Statuspaket fuer den Client
-------------------------------------------------------------------------------
function Economy.snapshot(player: Player)
	local data = deps.Data.get(player)
	local state = states[player]
	local profile = deps.Data.getProfile(player)
	if not data or not state then
		return { ready = false }
	end
	local stats = state.stats or Economy.recompute(player)
	local owned = {}
	for id in data.Owned do
		table.insert(owned, id)
	end
	local passes = {}
	for key in state.passes do
		table.insert(passes, key)
	end
	return {
		ready = true,
		money = data.Money,
		totalEarned = data.TotalEarned,
		owned = owned,
		passes = passes,
		tutorialStep = data.Tutorial.Step,
		tutorialTarget = deps.Tutorial.getTarget(player),
		settings = data.Settings,
		sales = data.Stats.Sales,
		plotIndex = deps.Plots.getIndex(player),
		saveStatus = profile and profile.status or "failed",
		saveEnabled = profile ~= nil and profile.saveEnabled == true,
		xp = data.XP,
		staffCounter = data.StaffCounter,
		bonus = {
			petMultiplier = state.bonus and state.bonus.petMultiplier or 1,
			levelPct = state.bonus and state.bonus.levelPct or 0,
			xpPct = state.bonus and state.bonus.xpPct or 0,
			questPct = state.bonus and state.bonus.questPct or 0,
			incomePct = stats.incomeBonusPct,
		},
		pets = deps.Pets.snapshot(player),
		earners = deps.Earners.snapshot(player),
		rebirth = deps.Rebirth and deps.Rebirth.snapshot(player) or nil,
		quiz = deps.Quiz.snapshot(player),
		daily = deps.Daily and deps.Daily.snapshot(player) or nil,
		stats = {
			stage = stats.stage,
			tier = stats.tier,
			staff = stats.staff,
			slots = stats.slots,
			salePrice = stats.salePrice,
			saleValue = stats.tier > 0 and Config.saleValue(stats) or 0,
			prepTime = stats.prepTime,
			staffServeTime = stats.staffServeTime,
			spawnInterval = stats.spawnInterval ~= math.huge and stats.spawnInterval or 0,
			orderMultiplier = stats.orderMultiplier,
			customerCap = stats.customerCap,
			passivePerSec = stats.passivePerSec,
			servingStaff = stats.servingStaff,
			extraStaff = stats.extraStaff,
			estimatedIncome = stats.estimatedIncome,
			petMultiplier = stats.petMultiplier,
		},
	}
end

function Economy.pushState(player: Player)
	if player.Parent then
		deps.Remotes.State:FireClient(player, Economy.snapshot(player))
	end
end

-------------------------------------------------------------------------------
-- Kaeufe
-------------------------------------------------------------------------------
local function failNotice(player: Player, text: string)
	local state = states[player]
	if state and os.clock() - state.lastFailNotice > 1.5 then
		state.lastFailNotice = os.clock()
		Economy.notify(player, text, "error")
	end
end

--[[
	Kauft ein Item. source: "pad" | "center" | "menu"
	Gibt (ok, message) zurueck. Alle Pruefungen passieren hier auf dem Server.
	Es gibt zwischen Pruefung und Abbuchung KEIN yield -> keine Doppelkaeufe.
]]
function Economy.purchaseItem(player: Player, itemId: any, source: string?): (boolean, string)
	-- Kaeufe ueber das Menue bekommen ihre Fehlermeldung als Rueckgabewert,
	-- Kaeufe ueber Pads als Einblendung.
	local notifyFailures = source ~= "menu"
	if type(itemId) ~= "string" then
		return false, "Ungültige Anfrage."
	end
	local item = Config.ItemsById[itemId]
	if not item then
		return false, "Unbekanntes Objekt."
	end
	local data = deps.Data.get(player)
	local state = states[player]
	if not data or not state then
		return false, "Dein Spielstand wird noch geladen."
	end
	if not deps.Plots.getIndex(player) then
		return false, "Du besitzt kein Grundstück."
	end
	if data.Owned[itemId] then
		return false, item.name .. " gehört dir bereits."
	end
	local status, missing = Config.itemStatus(item, data.Owned)
	if status ~= "available" then
		local first = missing[1] and Config.ItemsById[missing[1]]
		local text = if first then "Erst „" .. first.name .. "“ kaufen – die Felder kommen der Reihe nach." else "Noch nicht verfügbar."
		if notifyFailures then
			failNotice(player, text)
		end
		return false, text
	end
	if not trySpend(player, item.price) then
		local text = string.format("Nicht genug Geld: %s kostet %s (dir fehlen %s).", item.name, Config.formatMoney(item.price), Config.formatMoney(item.price - data.Money))
		if notifyFailures then
			failNotice(player, text)
		end
		return false, text
	end

	data.Owned[itemId] = true
	local before = state.stats and state.stats.stage or 0
	deps.Earners.onItemPurchased(player, item)
	local stats = Economy.recompute(player)
	Economy.addXP(player, 5 * math.max(1, item.stage), "purchase")

	-- Sichtbare Auswirkungen
	deps.Plots.onItemPurchased(player, item)
	deps.Customers.refreshPlot(player)
	deps.Tutorial.onPurchase(player, itemId)
	-- Gebaeude bekommen im Client ein grosses Banner, alles andere eine Meldung
	deps.Remotes.Notify:FireClient(player, { text = "✅ " .. item.name .. " – " .. Config.itemRoleText(item), kind = "purchase", itemId = itemId })
	if stats and stats.stage > before then
		local stage = Config.Stages[stats.stage]
		-- Was ist mit der neuen Stufe neu kaufbar?
		local unlocked = {}
		for _, other in Config.Items do
			if other.stage == stats.stage and not data.Owned[other.id] then
				table.insert(unlocked, other.name)
			end
		end
		Economy.notify(player, "🎉 Neue Stufe " .. stats.stage .. ": " .. stage.name .. "!", "stage")
		deps.Remotes.Effect:FireAllClients({
			kind = "stage",
			plotIndex = deps.Plots.getIndex(player),
			ownerUserId = player.UserId,
			stage = stats.stage,
			stageName = stage.name,
			unlocked = unlocked,
		})
		deps.Pets.onProgress(player)
	end
	deps.Quests.onEvent(player, "purchase", 1)
	deps.Quests.refresh(player)
	Economy.pushState(player)
	deps.Data.requestSave(player)
	return true, item.name .. " gekauft!"
end

-- Mitarbeiter-Menue: wie viele Mitarbeiter an der Theke stehen (-1 = automatisch)
function Economy.setStaffCounter(player: Player, value: any): (boolean, string)
	local data = deps.Data.get(player)
	local state = states[player]
	if not data or not state or not state.stats then
		return false, "Dein Spielstand wird noch geladen."
	end
	if type(value) ~= "number" or value ~= value then
		return false, "Ungültiger Wert."
	end
	value = math.floor(value)
	local maxCounter = math.min(state.stats.staff, state.stats.slots)
	if value < -1 or value > maxCounter then
		return false, "Ungültige Anzahl."
	end
	data.StaffCounter = value
	Economy.recompute(player)
	deps.Customers.refreshPlot(player)
	deps.Plots.rebuildGroup(player, "staff")
	Economy.pushState(player)
	return true, value < 0 and "Mitarbeiter werden automatisch eingeteilt." or "Mitarbeiter neu eingeteilt."
end

-- Geld fuer Belohnungen (Quests, Quiz). Zaehlt NICHT als Geschaeftseinnahme.
function Economy.reward(player: Player, money: number, xp: number, label: string)
	local gotMoney = money > 0 and Economy.addMoney(player, money, "reward") or false
	local gotXP = xp > 0 and Economy.addXP(player, xp, "reward") or 0
	local parts = {}
	if gotMoney then
		table.insert(parts, "+" .. Config.formatMoney(money))
	end
	if gotXP > 0 then
		table.insert(parts, "+" .. gotXP .. " XP")
	end
	Economy.notify(player, "🎁 " .. label .. ": " .. table.concat(parts, " · "), "money")
end

-------------------------------------------------------------------------------
-- Spielzeit (das Einkommen selbst kommt aus KebabEarners)
-------------------------------------------------------------------------------
function Economy.start()
	task.spawn(function()
		local last = os.clock()
		while true do
			task.wait(1)
			local t = os.clock()
			local dt = math.min(t - last, 5)
			last = t
			for player in states do
				local data = deps.Data.get(player)
				if data then
					data.Stats.PlayTime += dt
				end
			end
		end
	end)
end

return Economy
