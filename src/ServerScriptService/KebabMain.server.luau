--[[
	KebabMain  (Script – serverseitig)
	Ort: ServerScriptService > KebabMain

	Startpunkt des Spiels. Verbindet alle Module:
	  Welt bauen -> Systeme starten -> Spieler verwalten.

	Erzeugt selbst alle RemoteEvents in ReplicatedStorage > KebabRemotes,
	man muss sie also NICHT von Hand anlegen.

	Jede Anfrage vom Client wird hier geprueft (Typ, Rate-Limit) und an das
	zustaendige Modul weitergegeben. Kein Client kann Geld oder Kaeufe festlegen.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")

local modules = script.Parent
local Config = require(ReplicatedStorage:WaitForChild("KebabConfig"))
local Layout = require(modules:WaitForChild("KebabLayout"))
local World = require(modules:WaitForChild("KebabWorld"))
local Data = require(modules:WaitForChild("KebabData"))
local Economy = require(modules:WaitForChild("KebabEconomy"))
local Plots = require(modules:WaitForChild("KebabPlots"))
local Customers = require(modules:WaitForChild("KebabCustomers"))
local Tutorial = require(modules:WaitForChild("KebabTutorial"))
local Monetization = require(modules:WaitForChild("KebabMonetization"))
local Quests = require(modules:WaitForChild("KebabQuests"))
local Quiz = require(modules:WaitForChild("KebabQuiz"))
local Pets = require(modules:WaitForChild("KebabPets"))
local Ambient = require(modules:WaitForChild("KebabAmbient"))
local Daily = require(modules:WaitForChild("KebabDaily"))
local Earners = require(modules:WaitForChild("KebabEarners"))
local Rebirth = require(modules:WaitForChild("KebabRebirth"))
local Materials = require(modules:WaitForChild("KebabMaterials"))

-------------------------------------------------------------------------------
-- RemoteEvents (werden automatisch erzeugt)
-------------------------------------------------------------------------------
local remotesFolder = ReplicatedStorage:FindFirstChild("KebabRemotes") or Instance.new("Folder")
remotesFolder.Name = "KebabRemotes"

local function remote(className: string, name: string)
	local existing = remotesFolder:FindFirstChild(name)
	if existing then
		return existing
	end
	local instance = Instance.new(className)
	instance.Name = name
	instance.Parent = remotesFolder
	return instance
end

local Remotes = {
	State = remote("RemoteEvent", "State"), -- Server -> Client: kompletter Status
	Notify = remote("RemoteEvent", "Notify"), -- Server -> Client: Meldungen
	SaleFx = remote("RemoteEvent", "SaleFx"), -- Server -> Client: "+$" Anzeige
	Tutorial = remote("RemoteEvent", "Tutorial"), -- Server -> Client: Tutorial-Schritt
	Effect = remote("RemoteEvent", "Effect"), -- Server -> alle: Feuerwerk, Stufenaufstieg
	Quests = remote("RemoteEvent", "Quests"), -- Server -> Client: Quest-Status
	Request = remote("RemoteFunction", "Request"), -- Client -> Server: Aktionen
}
remotesFolder.Parent = ReplicatedStorage

-------------------------------------------------------------------------------
-- Module verbinden
-------------------------------------------------------------------------------
local dependencies = {
	World = World,
	Data = Data,
	Economy = Economy,
	Plots = Plots,
	Customers = Customers,
	Tutorial = Tutorial,
	Monetization = Monetization,
	Quests = Quests,
	Quiz = Quiz,
	Pets = Pets,
	Ambient = Ambient,
	Daily = Daily,
	Earners = Earners,
	Rebirth = Rebirth,
	Remotes = Remotes,
}
for _, module in { Economy, Plots, Customers, Tutorial, Monetization, Quests, Quiz, Pets, Ambient, Daily, Earners, Rebirth } do
	module.init(dependencies)
end

-- Kamera: weit genug zum Ueberblicken, aber nicht hinter die Berge
StarterPlayer.CameraMaxZoomDistance = 260

World.build()
Materials.apply() -- optionale PBR-Texturen (nur wenn in MaterialService vorhanden)
Data.start()
Economy.start()
Customers.start()
Earners.start()
Ambient.start() -- Besucher am Brunnen (braucht die NPC-Vorlagen der Kunden)
Tutorial.startWatcher()
Monetization.start()
Quests.start()

-------------------------------------------------------------------------------
-- Spieler
-------------------------------------------------------------------------------
local function teleportHome(player: Player)
	local index = Plots.getIndex(player)
	local character = player.Character
	if index and character and character:FindFirstChild("HumanoidRootPart") then
		character:PivotTo(Plots.spawnCFrame(index))
	end
end

local function onCharacterAdded(player: Player, character: Model)
	Customers.tagCharacter(character)
	-- Wer die Begruessung schon gesehen hat, startet direkt auf dem eigenen
	-- Grundstueck (im Tutorial vor dem aktuellen Ziel). Neue Spieler sehen
	-- zuerst die Begruessung am Brunnen; "Los geht's" bringt sie hin.
	task.defer(function()
		character:WaitForChild("HumanoidRootPart", 10)
		local target = Tutorial.spawnFor(player)
		if target and character.Parent then
			task.wait(0.1)
			character:PivotTo(target)
		end
	end)
end

local function onPlayerAdded(player: Player)
	-- 1) Grundstueck vergeben (synchron, nie doppelt)
	local index = Plots.assign(player)
	if not index then
		player:Kick("Dieser Server ist voll: Alle 4 Grundstücke sind vergeben. Bitte tritt einem anderen Server bei.")
		return
	end
	player.CharacterAdded:Connect(function(character)
		onCharacterAdded(player, character)
	end)
	if player.Character then
		onCharacterAdded(player, player.Character)
	end

	-- 2) Spielstand laden (kann einige Sekunden dauern)
	Economy.setup(player)
	local profile = Data.load(player)
	if not player.Parent then
		-- Hat das Spiel waehrend des Ladens verlassen: Sitzungssperre wieder freigeben
		Data.release(player)
		return
	end

	-- 3) Werte berechnen, Game Passes pruefen, Grundstueck wiederherstellen
	Economy.recompute(player)
	Monetization.checkPasses(player)
	Plots.restore(player)
	Customers.setupPlot(player, index)
	Tutorial.start(player)
	Pets.setup(player)
	Earners.setup(player) -- Stationen, Offline-Einnahmen
	Economy.recompute(player)
	Quests.setup(player)
	player:SetAttribute("XP", Data.get(player).XP)
	player:SetAttribute("Ready", true)
	Economy.pushState(player)

	if profile.status == "loaded" then
		Economy.notify(player, "💾 Willkommen zurück! Spielstand geladen.", "success")
	elseif profile.status == "new" then
		Economy.notify(player, "Willkommen bei " .. Config.GameName .. "!", "info")
	else
		Economy.notify(player, "⚠ " .. profile.message, "warning")
	end

	if player.Character and (Tutorial.isDone(player) or Data.get(player).Owned.stand) then
		teleportHome(player)
	end
end

local function onPlayerRemoving(player: Player)
	local index = Plots.getIndex(player)
	if index then
		Customers.clearPlot(index)
	end
	Earners.cleanup(player) -- merkt sich den Zeitpunkt fuer Offline-Einnahmen
	Data.release(player) -- speichert und gibt die Sitzungssperre frei
	Plots.release(player)
	Economy.cleanup(player)
	Quests.cleanup(player)
	Quiz.cleanup(player)
	Pets.cleanup(player)
end

Players.PlayerAdded:Connect(onPlayerAdded)
Players.PlayerRemoving:Connect(onPlayerRemoving)
for _, player in Players:GetPlayers() do
	task.spawn(onPlayerAdded, player)
end

-------------------------------------------------------------------------------
-- Anfragen vom Client (RemoteFunction "Request")
-------------------------------------------------------------------------------
local RATE_LIMIT = 8 -- Anfragen pro Sekunde
local requestBuckets = {} -- [Player] = { tokens, last }

local function allowRequest(player: Player): boolean
	local now = os.clock()
	local bucket = requestBuckets[player]
	if not bucket then
		bucket = { tokens = RATE_LIMIT, last = now }
		requestBuckets[player] = bucket
	end
	bucket.tokens = math.min(RATE_LIMIT, bucket.tokens + (now - bucket.last) * RATE_LIMIT)
	bucket.last = now
	if bucket.tokens < 1 then
		return false
	end
	bucket.tokens -= 1
	return true
end
Players.PlayerRemoving:Connect(function(player)
	requestBuckets[player] = nil
end)

local lastTeleport = {}

local handlers = {}

handlers.GetState = function(player: Player)
	return { ok = true, state = Economy.snapshot(player) }
end

handlers.BuyItem = function(player: Player, payload)
	local ok, message = Economy.purchaseItem(player, payload and payload.id, "menu")
	return { ok = ok, message = message }
end

handlers.Rebirth = function(player: Player)
	local ok, message = Rebirth.rebirth(player)
	if ok then
		teleportHome(player)
	end
	return { ok = ok, message = message }
end

handlers.Tutorial = function(player: Player, payload)
	local ok = Tutorial.handleClient(player, payload and payload.action)
	return { ok = ok }
end

handlers.SaveSettings = function(player: Player, payload)
	local data = Data.get(player)
	if not data or type(payload) ~= "table" then
		return { ok = false }
	end
	for _, key in { "Popups", "Arrow", "DayNight", "ShowPets", "ReduceFX", "Sounds", "RareAnnounce" } do
		if type(payload[key]) == "boolean" then
			data.Settings[key] = payload[key]
		end
	end
	if type(payload.UIScale) == "number" and payload.UIScale == payload.UIScale then
		data.Settings.UIScale = math.clamp(payload.UIScale, 0.7, 1.4)
	end
	return { ok = true }
end

handlers.GetQuests = function(player: Player)
	return { ok = true, quests = Quests.snapshot(player) }
end

handlers.ClaimQuest = function(player: Player, payload)
	local ok, message = Quests.claim(player, payload and payload.id)
	return { ok = ok, message = message }
end

handlers.QuizStart = function(player: Player, payload)
	return Quiz.start(player, payload and payload.difficulty)
end

handlers.QuizAnswer = function(player: Player, payload)
	return Quiz.answer(player, payload and payload.choice)
end

-- Egg-System: Ziehung, Abbuchung und Pruefung komplett in KebabPets
handlers.EggHatch = function(player: Player, payload)
	return Pets.hatch(player, payload and payload.egg, payload and payload.requestId, payload and payload.count)
end

handlers.PetFuse = function(player: Player, payload)
	return Pets.fuse(player, payload and payload.pet, payload and payload.tier, payload and payload.requestId)
end

handlers.PetAutoDelete = function(player: Player, payload)
	local ok, message = Pets.setAutoDelete(player, payload and payload.rarity, payload and payload.enabled)
	return { ok = ok, message = message }
end

handlers.PetEquip = function(player: Player, payload)
	local ok, message = Pets.equip(player, payload and payload.uid)
	return { ok = ok, message = message }
end

handlers.PetUnequip = function(player: Player, payload)
	local ok, message = Pets.unequip(player, payload and payload.uid)
	return { ok = ok, message = message }
end

handlers.PetRelease = function(player: Player, payload)
	local ok, message = Pets.release(player, payload and payload.uid)
	return { ok = ok, message = message }
end

handlers.PetEquipBest = function(player: Player)
	local ok, message = Pets.equipBest(player)
	return { ok = ok, message = message }
end

handlers.PetBuySlot = function(player: Player)
	local ok, message = Pets.buySlot(player)
	return { ok = ok, message = message }
end

handlers.DailyClaim = function(player: Player)
	local ok, message, reward = Daily.claim(player)
	return { ok = ok, message = message, reward = reward }
end

handlers.SetStaffCounter = function(player: Player, payload)
	local ok, message = Economy.setStaffCounter(player, payload and payload.value)
	return { ok = ok, message = message }
end

handlers.TeleportHome = function(player: Player)
	if os.clock() - (lastTeleport[player] or 0) < 3 then
		return { ok = false, message = "Bitte warte kurz." }
	end
	lastTeleport[player] = os.clock()
	teleportHome(player)
	return { ok = true }
end

-- Zum Markt in der Stadtmitte (Brunnen mit Ei-Stationen, Quiz und Kaufzentrum)
handlers.TeleportMarket = function(player: Player)
	if os.clock() - (lastTeleport[player] or 0) < 3 then
		return { ok = false, message = "Bitte warte kurz." }
	end
	local character = player.Character
	if not character or not character:FindFirstChild("HumanoidRootPart") then
		return { ok = false, message = "Deine Figur ist gerade nicht da." }
	end
	lastTeleport[player] = os.clock()
	local position = Layout.SPAWN_POSITION
	character:PivotTo(CFrame.lookAt(position, Vector3.new(0, position.Y, 0)))
	return { ok = true }
end
Players.PlayerRemoving:Connect(function(player)
	lastTeleport[player] = nil
end)

Remotes.Request.OnServerInvoke = function(player: Player, action: any, payload: any)
	if type(action) ~= "string" or not handlers[action] then
		return { ok = false, message = "Unbekannte Aktion." }
	end
	if payload ~= nil and type(payload) ~= "table" then
		return { ok = false, message = "Ungültige Daten." }
	end
	if not allowRequest(player) then
		return { ok = false, message = "Zu viele Anfragen – bitte langsamer." }
	end
	local ok, result = pcall(handlers[action], player, payload)
	if not ok then
		warn("[KebabMain] Fehler bei " .. action .. ": " .. tostring(result))
		return { ok = false, message = "Serverfehler." }
	end
	return result
end
