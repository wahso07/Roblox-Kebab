--[[
	KebabData  (ModuleScript)
	Ort: ServerScriptService > KebabData

	Speichern und Laden mit Roblox DataStores.

	Schutzmechanismen:
	  * Mehrere Ladeversuche mit Wartezeit (Backoff).
	  * Schlaegt das Laden endgueltig fehl, wird NIE gespeichert – ein
	    vorhandener Spielstand kann so nicht mit einem leeren ueberschrieben
	    werden. Der Spieler wird darueber ehrlich informiert.
	  * Sitzungssperre (Session-Lock) im Datensatz: Zwei Server koennen nicht
	    gleichzeitig denselben Spielstand schreiben.
	  * Pro Spieler immer nur EIN Speichervorgang gleichzeitig.
	  * Autosave, Speichern beim Verlassen und beim Herunterfahren (BindToClose).

	Voraussetzungen (siehe README):
	  * Die Experience muss veroeffentlicht sein.
	  * Fuer Tests in Studio: Game Settings > Security >
	    "Enable Studio Access to API Services" einschalten.
]]

local DataStoreService = game:GetService("DataStoreService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("KebabConfig"))
local PetConfig = require(ReplicatedStorage:WaitForChild("KebabPetConfig"))
local QuestConfig = require(ReplicatedStorage:WaitForChild("KebabQuestConfig"))

local Data = {}

local STORE_NAME = "KebabEmpire_PlayerData_v1"
local KEY_PREFIX = "player_"
local LOAD_ATTEMPTS = 5
local SAVE_ATTEMPTS = 3
local LOCK_TIMEOUT = 300 -- Sekunden: aelter = Server ist abgestuerzt, Sperre verfaellt
local MAX_RECEIPTS = 60
local SESSION_ID = (game.JobId ~= "" and game.JobId) or ("studio-" .. HttpService:GenerateGUID(false))

local store: DataStore? = nil
local storeError: string? = nil
local profiles = {} -- [Player] = profile

Data.TUTORIAL_DONE = 5

-------------------------------------------------------------------------------
-- Standard-Spielstand und Bereinigung
-------------------------------------------------------------------------------
function Data.defaultData()
	return {
		Version = Config.DataVersion,
		Money = Config.StartMoney,
		TotalEarned = 0,
		-- Tutorial: Step 0..5 (5 = fertig), Bonus = Startbonus nach dem ersten Verkauf erhalten
		Tutorial = { Step = 0, Bonus = false },
		Owned = {},
		-- Geschaefte: Stufe je Geschaeft (0 = noch nicht freigeschaltet)
		Earners = {},
		-- Rebirth: Anzahl Rebirths (je Rebirth x2 auf alle Geschaefte),
		-- Geschaeftseinkommen insgesamt / seit dem letzten Rebirth
		Rebirths = 0,
		LifetimeEarned = 0,
		RunEarned = 0,
		LastOnline = 0, -- os.time() des letzten Online-Moments (Offline-Einnahmen)
		Receipts = {},
		Stats = { Sales = 0, PlayTime = 0, Joins = 0, ManualServes = 0, Produced = 0, QuizCorrect = 0, QuizAnswered = 0, MoneyMark = 0 },
		Settings = { Popups = true, Arrow = true, DayNight = true, ShowPets = true, ReduceFX = false, Sounds = true, RareAnnounce = true, UIScale = 1 },
		XP = 0,
		StaffCounter = -1, -- -1 = automatisch (so viele Mitarbeiter an die Theke wie moeglich)
		-- Quests: Claimed = abgeholte Meilensteine, Rounds = laufende wiederholbare Aufgaben
		Quests = { Claimed = {}, Rounds = {} },
		-- Quiz: Rewarded = Fragen, fuer die es schon eine Belohnung gab; NextAt = Cooldown (os.time)
		Quiz = { Rewarded = {}, NextAt = 0 },
		-- Pets: Inventory = Exemplare { [uid] = { Id, Egg, Rarity, Multiplier, At } },
		-- Equipped = Liste ausgeruesteter uids (siehe KebabPets)
		-- AutoDelete = { [Seltenheit] = true } (am Ei-Stand einstellbar)
		Pets = { Inventory = {}, Equipped = {}, NextId = 0, SlotUpgrades = 0, Hatched = 0, Opened = {}, Unlocked = {}, Discovered = {}, AutoDelete = {} },
		-- Tagesbonus: LastDay = UTC-Tag (os.time() // 86400) des letzten Abholens, Streak = Tag 1..7
		Daily = { LastDay = -1, Streak = 0 },
	}
end

local function isFiniteNumber(value: any): boolean
	return type(value) == "number" and value == value and value ~= math.huge and value ~= -math.huge
end

-- Uebernimmt nur gueltige Werte aus einem gespeicherten Datensatz
function Data.sanitize(raw: any)
	local data = Data.defaultData()
	if type(raw) ~= "table" then
		return data
	end
	if isFiniteNumber(raw.Money) then
		data.Money = math.max(0, math.floor(raw.Money))
	end
	if isFiniteNumber(raw.TotalEarned) then
		data.TotalEarned = math.max(0, math.floor(raw.TotalEarned))
	end
	if type(raw.Tutorial) == "table" and isFiniteNumber(raw.Tutorial.Step) then
		data.Tutorial.Step = math.clamp(math.floor(raw.Tutorial.Step), 0, Data.TUTORIAL_DONE)
	end
	if type(raw.Tutorial) == "table" and raw.Tutorial.Bonus == true then
		data.Tutorial.Bonus = true
	end
	if type(raw.Owned) == "table" then
		for id, value in raw.Owned do
			if value == true and type(id) == "string" and Config.ItemsById[id] then
				data.Owned[id] = true
			end
		end
	end
	-- Geschaefte: nur bekannte, Stufe passend zum Besitz des Freischalt-Objekts
	-- (alte Spielstaende ohne Earners bekommen fuer jedes freigeschaltete Geschaeft Stufe 1)
	for _, earner in Config.Earners do
		local level = if type(raw.Earners) == "table" then raw.Earners[earner.id] else nil
		local value = if isFiniteNumber(level) then math.clamp(math.floor(level), 0, Config.EarnerMaxLevel) else 0
		if data.Owned[earner.unlockItem] then
			data.Earners[earner.id] = math.max(1, value)
		end
	end
	for _, key in { "Rebirths", "LifetimeEarned", "RunEarned", "LastOnline" } do
		if isFiniteNumber(raw[key]) then
			data[key] = math.max(0, math.floor(raw[key]))
		end
	end
	data.Rebirths = math.min(data.Rebirths, 300) -- 2^300 bleibt eine endliche Zahl
	if type(raw.Receipts) == "table" then
		for _, receipt in raw.Receipts do
			if type(receipt) == "string" and #data.Receipts < MAX_RECEIPTS then
				table.insert(data.Receipts, receipt)
			end
		end
	end
	if type(raw.Stats) == "table" then
		for key in data.Stats do
			if isFiniteNumber(raw.Stats[key]) then
				data.Stats[key] = math.max(0, math.floor(raw.Stats[key]))
			end
		end
	end
	-- Alte Spielstaende: bereits erreichte Geld-Meilensteine still uebernehmen
	-- (sonst wuerde nach dem Update ein alter Meilenstein gefeiert)
	if not (type(raw.Stats) == "table" and isFiniteNumber(raw.Stats.MoneyMark)) and data.TotalEarned >= 1000 then
		local mark = 1000
		while data.TotalEarned >= mark * 10 do
			mark *= 10
		end
		data.Stats.MoneyMark = mark
	end
	if type(raw.Settings) == "table" then
		for _, key in { "Popups", "Arrow", "DayNight", "ShowPets", "ReduceFX", "Sounds", "RareAnnounce" } do
			if type(raw.Settings[key]) == "boolean" then
				data.Settings[key] = raw.Settings[key]
			end
		end
		if isFiniteNumber(raw.Settings.UIScale) then
			data.Settings.UIScale = math.clamp(raw.Settings.UIScale, 0.7, 1.4)
		end
	end
	if isFiniteNumber(raw.XP) then
		data.XP = math.max(0, math.floor(raw.XP))
	end
	if isFiniteNumber(raw.StaffCounter) then
		data.StaffCounter = math.clamp(math.floor(raw.StaffCounter), -1, 3)
	end
	if type(raw.Quests) == "table" then
		if type(raw.Quests.Claimed) == "table" then
			for id, value in raw.Quests.Claimed do
				if value == true and QuestConfig.MilestonesById[id] then
					data.Quests.Claimed[id] = true
				end
			end
		end
		if type(raw.Quests.Rounds) == "table" then
			for id, round in raw.Quests.Rounds do
				if QuestConfig.RepeatablesById[id] and type(round) == "table"
					and isFiniteNumber(round.Progress) and isFiniteNumber(round.Target) and isFiniteNumber(round.Reward)
				then
					data.Quests.Rounds[id] = {
						Progress = math.max(0, math.floor(round.Progress)),
						Target = math.max(1, math.floor(round.Target)),
						Reward = math.max(0, math.floor(round.Reward)),
						ReadyAt = isFiniteNumber(round.ReadyAt) and math.floor(round.ReadyAt) or 0,
						Claimed = round.Claimed == true,
						Cycle = isFiniteNumber(round.Cycle) and math.floor(round.Cycle) or 1,
					}
				end
			end
		end
	end
	if type(raw.Quiz) == "table" then
		if type(raw.Quiz.Rewarded) == "table" then
			for id, value in raw.Quiz.Rewarded do
				if value == true and type(id) == "string" and #id <= 8 then
					data.Quiz.Rewarded[id] = true
				end
			end
		end
		if isFiniteNumber(raw.Quiz.NextAt) then
			data.Quiz.NextAt = math.floor(raw.Quiz.NextAt)
		end
	end
	if type(raw.Daily) == "table" then
		if isFiniteNumber(raw.Daily.LastDay) then
			data.Daily.LastDay = math.max(-1, math.floor(raw.Daily.LastDay))
		end
		if isFiniteNumber(raw.Daily.Streak) then
			data.Daily.Streak = math.clamp(math.floor(raw.Daily.Streak), 0, #Config.DailyRewards)
		end
	end
	if type(raw.Pets) == "table" then
		local pets = data.Pets
		local src = raw.Pets
		if isFiniteNumber(src.NextId) then
			pets.NextId = math.max(0, math.floor(src.NextId))
		end
		if isFiniteNumber(src.Hatched) then
			pets.Hatched = math.max(0, math.floor(src.Hatched))
		end
		if isFiniteNumber(src.SlotUpgrades) then
			pets.SlotUpgrades = math.clamp(math.floor(src.SlotUpgrades), 0, #PetConfig.SlotUpgrades)
		end
		local count = 0
		if type(src.Inventory) == "table" then
			for uid, entry in src.Inventory do
				if type(uid) == "string" and #uid <= 20 and type(entry) == "table" and PetConfig.PetsById[entry.Id] and count < PetConfig.MaxInventory then
					local pet = PetConfig.PetsById[entry.Id]
					pets.Inventory[uid] = {
						Id = pet.id,
						Egg = pet.egg,
						Rarity = pet.rarity,
						Multiplier = pet.multiplier,
						At = isFiniteNumber(entry.At) and math.floor(entry.At) or 0,
					}
					count += 1
					-- NextId muss groesser als jede vorhandene Nummer sein
					local n = tonumber(string.match(uid, "^p(%d+)$"))
					if n and n > pets.NextId then
						pets.NextId = n
					end
				end
			end
		end
		-- Alter Spielstand (Version mit Direktkauf): gekaufte Pets werden zu Exemplaren
		local legacyEquipped = {}
		if type(src.Owned) == "table" then
			for id, value in src.Owned do
				local pet = PetConfig.PetsById[id]
				if value == true and pet and count < PetConfig.MaxInventory then
					pets.NextId += 1
					local uid = "p" .. pets.NextId
					pets.Inventory[uid] = { Id = pet.id, Egg = pet.egg, Rarity = pet.rarity, Multiplier = pet.multiplier, At = 0 }
					legacyEquipped[id] = uid
					count += 1
				end
			end
		end
		for _, key in { "Opened" } do
			if type(src[key]) == "table" then
				for eggId, n in src[key] do
					if PetConfig.EggsById[eggId] and isFiniteNumber(n) then
						pets[key][eggId] = math.max(0, math.floor(n))
					end
				end
			end
		end
		if type(src.Unlocked) == "table" then
			for eggId, value in src.Unlocked do
				if value == true and PetConfig.EggsById[eggId] then
					pets.Unlocked[eggId] = true
				end
			end
		end
		if type(src.AutoDelete) == "table" then
			for rarity, value in src.AutoDelete do
				if value == true and type(rarity) == "string" and PetConfig.canAutoDelete(rarity) then
					pets.AutoDelete[rarity] = true
				end
			end
		end
		if type(src.Discovered) == "table" then
			for petId, value in src.Discovered do
				if value == true and PetConfig.PetsById[petId] then
					pets.Discovered[petId] = true
				end
			end
		end
		for _, entry in pets.Inventory do
			pets.Discovered[entry.Id] = true
		end
		if type(src.Equipped) == "table" then
			local slots = PetConfig.slotsFor(pets.SlotUpgrades)
			for _, value in src.Equipped do
				-- neue Form: uid; alte Form: Pet-ID
				local uid = (type(value) == "string" and pets.Inventory[value]) and value or legacyEquipped[value]
				if uid and not table.find(pets.Equipped, uid) and #pets.Equipped < slots then
					table.insert(pets.Equipped, uid)
				end
			end
		end
	end
	-- Gekaufte Items, deren Voraussetzungen fehlen, bleiben trotzdem erhalten
	-- (keine Rueckabwicklung von bezahlten Kaeufen).
	return data
end

local function deepCopy(value: any): any
	if type(value) ~= "table" then
		return value
	end
	local copy = {}
	for k, v in value do
		copy[k] = deepCopy(v)
	end
	return copy
end

-------------------------------------------------------------------------------
-- DataStore-Zugriff
-------------------------------------------------------------------------------
local function initStore()
	local ok, result = pcall(function()
		return DataStoreService:GetDataStore(STORE_NAME)
	end)
	if ok then
		store = result
	else
		storeError = tostring(result)
		warn("[KebabData] DataStore nicht verfuegbar: " .. storeError)
	end
end

-- Fehler, bei denen ein erneuter Versuch sinnlos ist (z. B. API-Zugriff in Studio aus)
local function isPermanentError(message: string): boolean
	message = string.lower(message)
	-- Nur echte Dauerfehler (Studio ohne API-Zugriff, nicht veroeffentlicht).
	-- Voruebergehende Fehler wie "502: API Services rejected request" werden wiederholt.
	return string.find(message, "studioaccesstoapisnotallowed", 1, true) ~= nil
		or string.find(message, "publish this place", 1, true) ~= nil
		or string.find(message, "api access is not enabled", 1, true) ~= nil
		or string.find(message, "access to api services", 1, true) ~= nil
end

local function waitForBudget(requestType: Enum.DataStoreRequestType)
	local waited = 0
	while waited < 10 do
		local ok, budget = pcall(function()
			return DataStoreService:GetRequestBudgetForRequestType(requestType)
		end)
		if not ok or budget > 0 then
			return
		end
		task.wait(0.5)
		waited += 0.5
	end
end

local function keyFor(userId: number): string
	return KEY_PREFIX .. tostring(userId)
end

--[[
	Laedt den Spielstand. Gibt ein Profil zurueck:
	  profile.data          Spielstand (immer vorhanden)
	  profile.saveEnabled   false = es wird NICHT gespeichert
	  profile.status        "loaded" | "new" | "failed" | "studio"
	  profile.message       Text fuer den Spieler
]]
function Data.load(player: Player)
	local profile = {
		player = player,
		data = Data.defaultData(),
		saveEnabled = false,
		status = "failed",
		message = "",
		saving = false,
		loadedAt = os.clock(),
	}

	if not store then
		profile.status = "studio"
		profile.message = "Speichern ist nicht verfügbar (" .. (storeError or "kein DataStore") .. "). Dein Fortschritt wird in dieser Sitzung nicht gespeichert."
		profiles[player] = profile
		return profile
	end

	local key = keyFor(player.UserId)
	local lastError = ""
	for attempt = 1, LOAD_ATTEMPTS do
		if not player.Parent then
			break
		end
		waitForBudget(Enum.DataStoreRequestType.UpdateAsync)
		local lockedByOther = false
		local loaded = nil
		local existed = false
		local stealLock = attempt >= LOAD_ATTEMPTS - 1
		local ok, err = pcall(function()
			store:UpdateAsync(key, function(old)
				existed = old ~= nil
				if type(old) == "table" and type(old.Session) == "table" then
					local other = old.Session.Id ~= SESSION_ID
					local fresh = type(old.Session.Time) == "number" and os.time() - old.Session.Time < LOCK_TIMEOUT
					if other and fresh and not stealLock then
						lockedByOther = true
						return nil -- nichts schreiben, spaeter erneut versuchen
					end
				end
				local data = Data.sanitize(old)
				data.Stats.Joins += 1
				data.Session = { Id = SESSION_ID, Time = os.time() }
				loaded = data
				return data
			end)
		end)
		if ok and loaded then
			loaded.Session = nil
			profile.data = loaded
			profile.saveEnabled = true
			profile.status = existed and "loaded" or "new"
			profile.message = existed and "Spielstand geladen." or "Neuer Spielstand erstellt."
			profiles[player] = profile
			return profile
		end
		if ok and lockedByOther then
			lastError = "Spielstand wird noch von einem anderen Server verwendet"
		else
			lastError = tostring(err)
			if isPermanentError(lastError) then
				profile.status = "studio"
				profile.message = "Speichern ist in dieser Umgebung nicht erlaubt (" .. lastError .. "). In Studio: Game Settings > Security > 'Enable Studio Access to API Services' aktivieren."
				profiles[player] = profile
				warn("[KebabData] " .. profile.message)
				return profile
			end
		end
		warn(string.format("[KebabData] Laden fehlgeschlagen (%d/%d) fuer %s: %s", attempt, LOAD_ATTEMPTS, player.Name, lastError))
		task.wait(math.min(2 ^ attempt, 12))
	end

	-- Endgueltig fehlgeschlagen: NICHT speichern, damit nichts ueberschrieben wird
	profile.status = "failed"
	profile.saveEnabled = false
	profile.message = "Dein Spielstand konnte nicht geladen werden (" .. lastError .. "). Damit nichts überschrieben wird, wird in dieser Sitzung NICHT gespeichert. Bitte tritt später erneut bei."
	profiles[player] = profile
	return profile
end

--[[
	Speichert den Spielstand. release = true gibt die Sitzungssperre frei
	(beim Verlassen / Herunterfahren). Gibt true zurueck, wenn gespeichert wurde.
]]
function Data.save(player: Player, release: boolean?): boolean
	local profile = profiles[player]
	if not profile or not profile.saveEnabled or not store then
		return false
	end
	-- Nur ein Speichervorgang pro Spieler gleichzeitig
	local waited = 0
	while profile.saving and waited < 30 do
		task.wait(0.1)
		waited += 0.1
	end
	if not profile.saveEnabled then
		return false
	end
	profile.saving = true

	local key = keyFor(player.UserId)
	local snapshot = deepCopy(profile.data)
	local success = false
	local lockLost = false
	for attempt = 1, SAVE_ATTEMPTS do
		waitForBudget(Enum.DataStoreRequestType.UpdateAsync)
		local ok, err = pcall(function()
			store:UpdateAsync(key, function(old)
				if type(old) == "table" and type(old.Session) == "table" and old.Session.Id ~= SESSION_ID then
					lockLost = true
					return nil -- ein anderer Server hat uebernommen: nicht ueberschreiben
				end
				local toWrite = deepCopy(snapshot)
				toWrite.SaveCount = ((type(old) == "table" and tonumber(old.SaveCount)) or 0) + 1
				toWrite.Session = (not release) and { Id = SESSION_ID, Time = os.time() } or nil
				return toWrite
			end)
		end)
		if ok and not lockLost then
			success = true
			break
		end
		if lockLost then
			break
		end
		warn(string.format("[KebabData] Speichern fehlgeschlagen (%d/%d) fuer %s: %s", attempt, SAVE_ATTEMPTS, player.Name, tostring(err)))
		task.wait(attempt * 2)
	end

	if lockLost then
		profile.saveEnabled = false
		warn("[KebabData] Sitzungssperre verloren fuer " .. player.Name .. " – weiteres Speichern deaktiviert.")
	end
	profile.lastSave = os.clock()
	profile.lastSaveOk = success
	profile.saving = false
	return success
end

-- Verzoegertes Speichern nach wichtigen Kaeufen (fasst mehrere Kaeufe zusammen)
function Data.requestSave(player: Player)
	local profile = profiles[player]
	if not profile or not profile.saveEnabled or profile.saveScheduled then
		return
	end
	profile.saveScheduled = true
	task.delay(12, function()
		profile.saveScheduled = false
		if profiles[player] == profile and player.Parent then
			Data.save(player, false)
		end
	end)
end

function Data.get(player: Player)
	local profile = profiles[player]
	return profile and profile.data or nil
end

function Data.getProfile(player: Player)
	return profiles[player]
end

-- Beim Verlassen: speichern, Sperre freigeben, Profil entfernen
function Data.release(player: Player)
	local profile = profiles[player]
	if not profile then
		return
	end
	if profile.saveEnabled then
		Data.save(player, true)
	end
	profiles[player] = nil
end

function Data.start()
	initStore()

	-- Autosave: Spieler nacheinander, damit das Budget nicht ausgereizt wird
	task.spawn(function()
		while true do
			task.wait(Config.AutosaveInterval)
			for player, profile in profiles do
				if player.Parent and profile.saveEnabled then
					Data.save(player, false)
					task.wait(1)
				end
			end
		end
	end)

	-- Herunterfahren: alle Spieler parallel speichern (max. ca. 25 Sekunden)
	game:BindToClose(function()
		if RunService:IsStudio() and not store then
			return
		end
		local pending = 0
		for _, player in Players:GetPlayers() do
			if profiles[player] and profiles[player].saveEnabled then
				pending += 1
				task.spawn(function()
					Data.save(player, true)
					pending -= 1
				end)
			end
		end
		local started = os.clock()
		while pending > 0 and os.clock() - started < 25 do
			task.wait(0.2)
		end
	end)
end

return Data
