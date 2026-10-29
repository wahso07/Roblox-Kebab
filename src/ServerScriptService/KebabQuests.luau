--[[
	KebabQuests  (ModuleScript)
	Ort: ServerScriptService > KebabQuests

	Quest-System (serverseitig):
	  * Dauerhafte Meilensteine: Fortschritt aus vom Server gezaehlten Werten,
	    Belohnung genau einmal fuer immer (data.Quests.Claimed, gespeichert).
	  * Sitzungsaufgaben: nur im Speicher des Servers (session[player]), nie
	    gespeichert. Der Server zaehlt Ereignisse ab dem Beitritt; jede Aufgabe
	    kann pro Sitzung genau einmal abgeholt werden. Beim naechsten Beitritt
	    beginnt alles neu.
	Der Client kann nur "abholen" anfragen – ob das erlaubt ist, prueft der Server.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("KebabConfig"))
local QuestConfig = require(ReplicatedStorage:WaitForChild("KebabQuestConfig"))
local PetConfig = require(ReplicatedStorage:WaitForChild("KebabPetConfig"))

local Quests = {}

local deps -- { Data, Economy, Remotes }
local dirty = {} -- [Player] = true -> Status wird beim naechsten Takt gesendet
local announced = {} -- [Player] = { [questId] = true } (nur Meldungen)
-- Sitzungsaufgaben: [Player] = { [taskId] = { Progress, Target, Reward, Claimed } }
local session = {}

function Quests.init(dependencies)
	deps = dependencies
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
	elseif kind == "items" then
		local count = 0
		for id in data.Owned do
			if Config.ItemsById[id] then
				count += 1
			end
		end
		return count
	elseif kind == "complete" then
		-- Geschaefte, deren Kauf-Felder alle gekauft sind
		local open = {}
		for _, item in Config.Items do
			local earnerId = item.earner
			if earnerId and not data.Owned[item.id] then
				open[earnerId] = true
			end
		end
		local count = 0
		for _, earner in Config.Earners do
			if data.Owned[earner.unlockItem] and not open[earner.id] then
				count += 1
			end
		end
		return count
	elseif kind == "level" then
		local best = 0
		for _, level in data.Earners do
			best = math.max(best, level)
		end
		return best
	elseif kind == "rarity" then
		local need = PetConfig.Rarities[quest.key].order
		for petId in data.Pets.Discovered do
			local pet = PetConfig.PetsById[petId]
			if pet and PetConfig.Rarities[pet.rarity].order >= need then
				return 1
			end
		end
		return 0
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
-- Sitzungsaufgaben
-------------------------------------------------------------------------------
local function itemsLeft(data): number
	local left = 0
	for _, item in Config.Items do
		if not data.Owned[item.id] then
			left += 1
		end
	end
	return left
end

local function requirementMet(quest, data): boolean
	local need = quest.requires
	if need == "manager" then
		for _, earner in Config.Earners do
			if data.Owned[earner.managerItem] then
				return true
			end
		end
		return false
	elseif need == "items" then
		return itemsLeft(data) > 0
	elseif need == "eggs" then
		local cheapest = PetConfig.Eggs[1].price
		return data.Pets.Hatched > 0 or data.Money >= cheapest * 3
	end
	return true
end

-- Aufgaben erscheinen, sobald ihre Voraussetzung erfuellt ist; Ziel und
-- Belohnung werden dann fuer den Rest der Sitzung festgelegt.
local function ensureSession(player: Player)
	local tasks = session[player]
	local data = deps.Data.get(player)
	local stats = deps.Economy.getStats(player)
	if not tasks or not data or not stats then
		return
	end
	for _, quest in QuestConfig.SessionTasks do
		if not tasks[quest.id] and requirementMet(quest, data) then
			local saleValue = stats.tier > 0 and Config.saleValue(stats) or 10
			local target, reward = QuestConfig.sessionGoal(quest, stats.stage, stats.estimatedIncome or 0, saleValue, stats.passivePerSec or 0, itemsLeft(data))
			tasks[quest.id] = { Progress = 0, Target = target, Reward = reward, Claimed = false }
			dirty[player] = true
		end
	end
end

-- Server-Ereignis (Verkauf, Einnahmen, Kauf, Ei ...). Wird nur von Server-Modulen aufgerufen.
function Quests.onEvent(player: Player, event: string, amount: number)
	local tasks = session[player]
	if not tasks or type(amount) ~= "number" or amount <= 0 or amount ~= amount then
		return
	end
	for _, quest in QuestConfig.SessionTasks do
		if quest.event == event then
			local task = tasks[quest.id]
			if task and not task.Claimed and task.Progress < task.Target then
				task.Progress = math.min(task.Target, task.Progress + math.floor(amount))
				dirty[player] = true
				if task.Progress >= task.Target then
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
	ensureSession(player)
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

	local sessionTask = QuestConfig.SessionTasksById[questId]
	if sessionTask then
		local task = session[player] and session[player][questId]
		if not task then
			return false, "Diese Aufgabe ist in dieser Sitzung noch nicht verfügbar."
		end
		if task.Claimed then
			return false, "Diese Aufgabe hast du in dieser Sitzung schon abgeholt."
		end
		if task.Progress < task.Target then
			return false, "Diese Aufgabe ist noch nicht erledigt."
		end
		task.Claimed = true -- zuerst markieren, dann belohnen
		deps.Economy.reward(player, math.floor(task.Reward * multiplier), sessionTask.xp, sessionTask.name)
		dirty[player] = true
		deps.Data.requestSave(player)
		return true, "Belohnung erhalten!"
	end
	return false, "Unbekannte Aufgabe."
end

-------------------------------------------------------------------------------
-- Status fuer den Client
-------------------------------------------------------------------------------
local function describe(quest, task): string
	local value = task.Target
	if quest.event == "earn" or quest.event == "produce" then
		return string.format(quest.desc, Config.formatMoney(value))
	end
	return string.format(quest.desc, tostring(value))
end

function Quests.snapshot(player: Player)
	local data = deps.Data.get(player)
	local stats = deps.Economy.getStats(player)
	if not data then
		return { milestones = {}, session = {}, claimable = 0 }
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
	local sessionList = {}
	local tasks = session[player] or {}
	for index, quest in QuestConfig.SessionTasks do
		local task = tasks[quest.id]
		local entry = {
			id = quest.id,
			order = index,
			name = quest.name,
			xp = quest.xp,
			available = task ~= nil,
		}
		if task then
			entry.desc = describe(quest, task)
			entry.progress = task.Progress
			entry.target = task.Target
			entry.money = math.floor(task.Reward * multiplier)
			entry.claimed = task.Claimed
			entry.done = task.Progress >= task.Target
			if entry.done and not task.Claimed then
				claimable += 1
			end
		else
			entry.desc = QuestConfig.RequirementText[quest.requires] or ""
		end
		table.insert(sessionList, entry)
	end
	player:SetAttribute("QuestsClaimable", claimable)
	return { milestones = milestones, session = sessionList, claimable = claimable }
end

function Quests.push(player: Player)
	dirty[player] = nil
	if player.Parent then
		deps.Remotes.Quests:FireClient(player, Quests.snapshot(player))
	end
end

function Quests.setup(player: Player)
	announced[player] = {}
	session[player] = {} -- neue Sitzung: alle Sitzungsaufgaben beginnen von vorne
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
	ensureSession(player)
	Quests.push(player)
end

function Quests.cleanup(player: Player)
	dirty[player] = nil
	announced[player] = nil
	session[player] = nil
end

-- Takt: Status hoechstens einmal pro Sekunde senden, neue Aufgaben freischalten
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
