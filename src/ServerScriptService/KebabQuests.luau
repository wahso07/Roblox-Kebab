--[[
	KebabQuests  (ModuleScript)
	Ort: ServerScriptService > KebabQuests

	Quest-System (serverseitig):
	  * Meilensteine: Fortschritt aus vom Server gezaehlten Werten, Belohnung
	    genau einmal (data.Quests.Claimed).
	  * Wiederholbare Aufgaben: der Server zaehlt Ereignisse (Verkauf, Bedienen,
	    Einnahmen, Produktion, Quiz). Nach dem Abholen gibt es eine Wartezeit,
	    dann startet eine neue Runde mit neuem Ziel (data.Quests.Rounds).
	Der Client kann nur "abholen" anfragen – ob das erlaubt ist, prueft der Server.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("KebabConfig"))
local QuestConfig = require(ReplicatedStorage:WaitForChild("KebabQuestConfig"))

local Quests = {}

local deps -- { Data, Economy, Remotes }
local dirty = {} -- [Player] = true -> Status wird beim naechsten Takt gesendet
local announced = {} -- [Player] = { [questId .. cycle] = true } (nur Meldungen)

function Quests.init(dependencies)
	deps = dependencies
end

local function now(): number
	return os.time()
end

-------------------------------------------------------------------------------
-- Meilensteine
-------------------------------------------------------------------------------
local function milestoneProgress(quest, data, stats): number
	local kind = quest.kind
	if kind == "stat" then
		if quest.key == "TotalEarned" then
			return data.TotalEarned
		end
		return data.Stats[quest.key] or 0
	elseif kind == "owned" then
		return data.Owned[quest.key] and 1 or 0
	elseif kind == "stage" then
		return stats and stats.stage or 0
	elseif kind == "staff" then
		return stats and stats.staff or 0
	elseif kind == "category" then
		local count = 0
		for id in data.Owned do
			local item = Config.ItemsById[id]
			if item and item.category == quest.key then
				count += 1
			end
		end
		return count
	elseif kind == "pets" then
		-- verschiedene entdeckte Pet-Arten
		local count = 0
		for _ in data.Pets.Discovered do
			count += 1
		end
		return count
	elseif kind == "managers" then
		local count = 0
		for _, earner in Config.Earners do
			if data.Owned[earner.managerItem] then
				count += 1
			end
		end
		return count
	elseif kind == "rebirths" then
		return data.Rebirths or 0
	elseif kind == "hatched" then
		return data.Pets.Hatched
	elseif kind == "upgrades" then
		-- gekaufte Geschaeftsstufen (ueber Stufe 1 hinaus)
		local total = 0
		for _, level in data.Earners do
			total += math.max(0, level - 1)
		end
		return total
	end
	return 0
end

-- Geld-Belohnung eines Meilensteins: festgelegt, aber mindestens 1 Minute Einkommen
local function milestoneMoney(quest, stats): number
	local income = stats and stats.estimatedIncome or 0
	return math.max(quest.money, math.floor(income * 60))
end

-------------------------------------------------------------------------------
-- Wiederholbare Aufgaben: Runden anlegen / neu starten
-------------------------------------------------------------------------------
local function newRound(quest, stats, cycle: number)
	local saleValue = (stats and stats.tier > 0) and Config.saleValue(stats) or 10
	local target, reward = QuestConfig.roundFor(quest, stats and stats.stage or 1, stats and stats.estimatedIncome or 0, saleValue, stats and stats.passivePerSec or 0)
	return { Progress = 0, Target = target, Reward = reward, ReadyAt = 0, Claimed = false, Cycle = cycle }
end

local function ensureRounds(player: Player)
	local data = deps.Data.get(player)
	local stats = deps.Economy.getStats(player)
	if not data or not stats then
		return
	end
	for _, quest in QuestConfig.Repeatables do
		local round = data.Quests.Rounds[quest.id]
		if stats.stage >= quest.minStage then
			if not round then
				data.Quests.Rounds[quest.id] = newRound(quest, stats, 1)
				dirty[player] = true
			elseif round.Claimed and now() >= round.ReadyAt then
				-- gueltiger Neustart: erst nach Abholen UND Ablauf der Wartezeit
				data.Quests.Rounds[quest.id] = newRound(quest, stats, round.Cycle + 1)
				dirty[player] = true
			end
		end
	end
end

-- Server-Ereignis (Verkauf, Einnahmen, Quiz ...). Wird nur von Server-Modulen aufgerufen.
function Quests.onEvent(player: Player, event: string, amount: number)
	local data = deps.Data.get(player)
	if not data or type(amount) ~= "number" or amount <= 0 then
		return
	end
	for _, quest in QuestConfig.Repeatables do
		if quest.event == event then
			local round = data.Quests.Rounds[quest.id]
			if round and not round.Claimed and round.Progress < round.Target then
				round.Progress = math.min(round.Target, round.Progress + math.floor(amount))
				dirty[player] = true
				if round.Progress >= round.Target then
					deps.Economy.notify(player, "📜 Aufgabe erledigt: " .. quest.name .. " – hol dir deine Belohnung!", "quest")
				end
			end
		end
	end
end

-- Nach Kaeufen/Stufenwechsel: neue Meilensteine melden
function Quests.refresh(player: Player, quiet: boolean?)
	local data = deps.Data.get(player)
	local stats = deps.Economy.getStats(player)
	if not data then
		return
	end
	announced[player] = announced[player] or {}
	for _, quest in QuestConfig.Milestones do
		if not data.Quests.Claimed[quest.id] and not announced[player][quest.id] and milestoneProgress(quest, data, stats) >= quest.target then
			announced[player][quest.id] = true
			deps.Economy.notify(player, "🏆 Meilenstein erreicht: " .. quest.name .. " – Belohnung abholen!", "quest")
			dirty[player] = true
		end
	end
	ensureRounds(player)
	if not quiet then
		dirty[player] = true
	end
end

-------------------------------------------------------------------------------
-- Abholen (einzige Client-Aktion)
-------------------------------------------------------------------------------
function Quests.claim(player: Player, questId: any): (boolean, string)
	if type(questId) ~= "string" then
		return false, "Ungültige Anfrage."
	end
	local data = deps.Data.get(player)
	local stats = deps.Economy.getStats(player)
	if not data or not stats then
		return false, "Dein Spielstand wird noch geladen."
	end
	local bonus = deps.Economy.bonusFor(player)
	local multiplier = 1 + bonus.questPct / 100

	local milestone = QuestConfig.MilestonesById[questId]
	if milestone then
		if data.Quests.Claimed[questId] then
			return false, "Diese Belohnung hast du schon abgeholt."
		end
		if milestoneProgress(milestone, data, stats) < milestone.target then
			return false, "Diese Aufgabe ist noch nicht erledigt."
		end
		data.Quests.Claimed[questId] = true -- zuerst markieren, dann belohnen (kein Doppel-Abholen)
		deps.Economy.reward(player, math.floor(milestoneMoney(milestone, stats) * multiplier), milestone.xp, milestone.name)
		dirty[player] = true
		deps.Data.requestSave(player)
		return true, "Belohnung erhalten!"
	end

	local repeatable = QuestConfig.RepeatablesById[questId]
	if repeatable then
		local round = data.Quests.Rounds[questId]
		if not round then
			return false, "Diese Aufgabe ist noch nicht verfügbar."
		end
		if round.Claimed then
			return false, "Belohnung schon abgeholt – die nächste Runde startet bald."
		end
		if round.Progress < round.Target then
			return false, "Diese Aufgabe ist noch nicht erledigt."
		end
		round.Claimed = true
		round.ReadyAt = now() + QuestConfig.RepeatCooldown
		deps.Economy.reward(player, math.floor(round.Reward * multiplier), repeatable.xp, repeatable.name)
		dirty[player] = true
		deps.Data.requestSave(player)
		return true, "Belohnung erhalten!"
	end
	return false, "Unbekannte Aufgabe."
end

-------------------------------------------------------------------------------
-- Status fuer den Client
-------------------------------------------------------------------------------
local function describe(quest, round): string
	local value = round.Target
	if quest.event == "earn" or quest.event == "produce" then
		return string.format(quest.desc, Config.formatMoney(value))
	end
	return string.format(quest.desc, tostring(value))
end

function Quests.snapshot(player: Player)
	local data = deps.Data.get(player)
	local stats = deps.Economy.getStats(player)
	if not data then
		return { milestones = {}, rounds = {}, claimable = 0 }
	end
	local bonus = deps.Economy.bonusFor(player)
	local multiplier = 1 + bonus.questPct / 100
	local claimable = 0
	local milestones = {}
	for index, quest in QuestConfig.Milestones do
		local progress = milestoneProgress(quest, data, stats)
		local claimed = data.Quests.Claimed[quest.id] == true
		local done = progress >= quest.target
		if done and not claimed then
			claimable += 1
		end
		table.insert(milestones, {
			id = quest.id,
			order = index,
			name = quest.name,
			desc = quest.desc,
			progress = math.min(progress, quest.target),
			target = quest.target,
			money = math.floor(milestoneMoney(quest, stats) * multiplier),
			xp = quest.xp,
			claimed = claimed,
			done = done,
		})
	end
	local rounds = {}
	for index, quest in QuestConfig.Repeatables do
		local round = data.Quests.Rounds[quest.id]
		local entry = {
			id = quest.id,
			order = index,
			name = quest.name,
			xp = quest.xp,
			minStage = quest.minStage,
			available = round ~= nil,
		}
		if round then
			entry.desc = describe(quest, round)
			entry.progress = round.Progress
			entry.target = round.Target
			entry.money = math.floor(round.Reward * multiplier)
			entry.claimed = round.Claimed
			entry.done = round.Progress >= round.Target
			entry.readyIn = round.Claimed and math.max(0, round.ReadyAt - now()) or 0
			if entry.done and not round.Claimed then
				claimable += 1
			end
		else
			entry.desc = "Wird ab Stufe " .. quest.minStage .. " freigeschaltet."
		end
		table.insert(rounds, entry)
	end
	player:SetAttribute("QuestsClaimable", claimable)
	return { milestones = milestones, rounds = rounds, claimable = claimable }
end

function Quests.push(player: Player)
	dirty[player] = nil
	if player.Parent then
		deps.Remotes.Quests:FireClient(player, Quests.snapshot(player))
	end
end

function Quests.setup(player: Player)
	announced[player] = {}
	-- bereits erreichte, aber nicht abgeholte Meilensteine nicht erneut "melden"
	local data = deps.Data.get(player)
	local stats = deps.Economy.getStats(player)
	if data then
		for _, quest in QuestConfig.Milestones do
			if milestoneProgress(quest, data, stats) >= quest.target then
				announced[player][quest.id] = true
			end
		end
	end
	ensureRounds(player)
	Quests.push(player)
end

function Quests.cleanup(player: Player)
	dirty[player] = nil
	announced[player] = nil
end

-- Takt: Status hoechstens einmal pro Sekunde senden, Runden neu starten
function Quests.start()
	task.spawn(function()
		local tick = 0
		while true do
			task.wait(1)
			tick += 1
			for player in announced do
				if tick % 5 == 0 then
					Quests.refresh(player, true)
				end
				if dirty[player] then
					Quests.push(player)
				end
			end
		end
	end)
end

return Quests
