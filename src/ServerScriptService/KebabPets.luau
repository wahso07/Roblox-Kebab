--[[
	KebabPets  (ModuleScript)
	Ort: ServerScriptService > KebabPets

	Egg-/Pet-System – ALLES serverseitig:
	  * Ei kaufen & oeffnen (hatch) – nur direkt am Ei-Stand, 1 oder 3 Eier:
	    Ei gueltig? nah genug am Stand? Platz im Inventar? genug Geld? ->
	    Preis abbuchen -> je Ei gewichtete Zufallsziehung mit den Gewichten aus
	    KebabPetConfig (Summe 10000 = 100 %) -> neue Pet-Exemplare ins Inventar
	    (ausser Seltenheiten, die der Spieler automatisch loeschen laesst)
	    -> Ergebnis an den Client, der nur noch die Animation dafuer zeigt.
	  * Schutz: pro Spieler immer nur eine Ziehung gleichzeitig, Anfrage-ID
	    (requestId) wird gemerkt -> ein wiederholt gesendeter Kauf wird nicht
	    doppelt abgebucht/ausgezahlt, sondern liefert dasselbe Ergebnis.
	  * Ausruesten / Ablegen / Freilassen per Exemplar-ID (uid), nur eigene.
	  * Pet-Plaetze (3, kaufbar bis 5).
	  * Multiplikator: additiv, gedeckelt (PetConfig.totalMultiplier); wird in
	    KebabEconomy.bonusFor auf alle Geschaeftseinnahmen angewendet.
	  * Darstellung: Attribut "EquippedPets" (z.B. "dog,fox") am Spieler; jeder
	    Client baut die Modelle selbst und laesst sie folgen (KebabPetFollow).

	Spielstand (data.Pets):
	  Inventory = { [uid] = { Id, Egg, Rarity, Multiplier, At } }
	    (Rarity/Multiplier werden mitgespeichert; massgeblich fuer die Boni ist
	     die aktuelle Konfiguration, damit Balancing-Aenderungen alle Pets
	     gleich betreffen)
	  Equipped = { uid, ... }, NextId, SlotUpgrades, Hatched,
	  Opened = { [eggId] = Anzahl }, Unlocked = { [eggId] = true } (schon geoeffnet),
	  Discovered = { [petId] = true }, AutoDelete = { [Seltenheit] = true }
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage:WaitForChild("KebabConfig"))
local PetConfig = require(ReplicatedStorage:WaitForChild("KebabPetConfig"))

local Pets = {}

local deps -- { Data, Economy, Quests, Remotes }
local rng = Random.new()
local busy: { [Player]: boolean } = {}
local recentRequests: { [Player]: { [string]: any } } = {} -- requestId -> Ergebnis
local REQUEST_MEMORY = 20

function Pets.init(dependencies)
	deps = dependencies
end

-------------------------------------------------------------------------------
-- Ziehung
-------------------------------------------------------------------------------
-- Gewichtete Ziehung: Zahl 1..10000, Gewichte der 5 Pets aufaddieren.
-- randomSource nur fuer Tests (gleiche Schnittstelle wie Random).
function Pets.roll(eggId: string, randomSource: any?): string?
	local egg = PetConfig.EggsById[eggId]
	if not egg then
		return nil
	end
	local source = randomSource or rng
	local ticket = source:NextInteger(1, PetConfig.TotalWeight)
	local acc = 0
	for _, petId in egg.pets do
		acc += PetConfig.Rarities[PetConfig.PetsById[petId].rarity].weight
		if ticket <= acc then
			return petId
		end
	end
	return egg.pets[#egg.pets] -- nicht erreichbar (Summe = TotalWeight)
end

-- Nur fuer automatische Tests (serverseitig, fuer Clients nicht erreichbar):
-- erlaubt eine vorhersagbare Zufallsquelle, nil stellt den echten Zufall wieder her.
function Pets.setRandomForTests(source: any?)
	rng = source or Random.new()
end

-------------------------------------------------------------------------------
-- Hilfsfunktionen
-------------------------------------------------------------------------------
local function countInventory(data): number
	local n = 0
	for _ in data.Pets.Inventory do
		n += 1
	end
	return n
end

local function equippedIds(data): { string }
	local ids = {}
	for _, uid in data.Pets.Equipped do
		local entry = data.Pets.Inventory[uid]
		if entry then
			table.insert(ids, entry.Id)
		end
	end
	return ids
end

function Pets.slots(data): number
	return PetConfig.slotsFor(data.Pets.SlotUpgrades)
end

-- Pet-Multiplikator eines Spielers (fuer KebabEconomy)
function Pets.multiplierFor(player: Player): number
	local data = deps.Data.get(player)
	if not data then
		return 1
	end
	return PetConfig.totalMultiplier(equippedIds(data))
end

-- Mitte des Ei-Stands (Sockel) in der Welt
local function standPosition(eggId: string): Vector3?
	local world = Workspace:FindFirstChild("KebabWorld")
	local plaza = world and world:FindFirstChild("PetPlaza")
	local station = plaza and plaza:FindFirstChild("EggStation_" .. eggId)
	local pedestal = station and station:FindFirstChild("Pedestal")
	return if pedestal and pedestal:IsA("BasePart") then pedestal.Position else nil
end

local function nearStand(player: Player, eggId: string): boolean
	local position = standPosition(eggId)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not position or not root or not root:IsA("BasePart") then
		return false
	end
	local offset = root.Position - position
	return Vector3.new(offset.X, 0, offset.Z).Magnitude <= PetConfig.StandRange and math.abs(offset.Y) < 20
end
Pets.nearStand = nearStand

-- Attribut fuer die Darstellung setzen und Boni neu berechnen
function Pets.apply(player: Player)
	local data = deps.Data.get(player)
	if not data then
		return
	end
	player:SetAttribute("EquippedPets", table.concat(equippedIds(data), ","))
	deps.Economy.recompute(player)
	deps.Customers.refreshPlot(player)
	deps.Economy.pushState(player)
end

function Pets.snapshot(player: Player)
	local data = deps.Data.get(player)
	if not data then
		return { inventory = {}, equipped = {}, slots = PetConfig.BaseSlots, multiplier = 1, unlocked = {}, discovered = {}, hatched = 0, count = 0, max = PetConfig.MaxInventory, slotUpgrades = 0 }
	end
	local inventory = {}
	for uid, entry in data.Pets.Inventory do
		local pet = PetConfig.PetsById[entry.Id]
		if pet then
			table.insert(inventory, {
				uid = uid,
				id = entry.Id,
				egg = pet.egg,
				rarity = pet.rarity,
				multiplier = pet.multiplier,
				equipped = table.find(data.Pets.Equipped, uid) ~= nil,
				at = entry.At,
			})
		end
	end
	local unlocked, discovered, autoDelete = {}, {}, {}
	for id in data.Pets.Unlocked do
		table.insert(unlocked, id)
	end
	for id in data.Pets.Discovered do
		table.insert(discovered, id)
	end
	for rarity in data.Pets.AutoDelete do
		table.insert(autoDelete, rarity)
	end
	return {
		inventory = inventory,
		equipped = table.clone(data.Pets.Equipped),
		slots = Pets.slots(data),
		slotUpgrades = data.Pets.SlotUpgrades,
		multiplier = PetConfig.totalMultiplier(equippedIds(data)),
		unlocked = unlocked,
		discovered = discovered,
		autoDelete = autoDelete,
		hatched = data.Pets.Hatched,
		opened = table.clone(data.Pets.Opened),
		count = #inventory,
		max = PetConfig.MaxInventory,
	}
end

-------------------------------------------------------------------------------
-- Ei kaufen und oeffnen
-------------------------------------------------------------------------------
local function remember(player: Player, requestId: string?, result)
	if not requestId then
		return result
	end
	local memory = recentRequests[player]
	if not memory then
		memory = { order = {} }
		recentRequests[player] = memory
	end
	memory[requestId] = result
	table.insert(memory.order, requestId)
	if #memory.order > REQUEST_MEMORY then
		memory[table.remove(memory.order, 1)] = nil
	end
	return result
end

-- count = 1 oder 3 (PetConfig.OpenCounts). Ergebnis: { ok, egg, count, pets = { ... }, money }
function Pets.hatch(player: Player, eggId: any, requestId: any, count: any)
	if type(requestId) ~= "string" or #requestId == 0 or #requestId > 40 then
		requestId = nil
	end
	-- dieselbe Anfrage noch einmal (z. B. Netzwerk-Wiederholung): altes Ergebnis
	local memory = recentRequests[player]
	if requestId and memory and memory[requestId] then
		return memory[requestId]
	end
	local egg = type(eggId) == "string" and PetConfig.EggsById[eggId] or nil
	if not egg then
		return { ok = false, message = "Unbekanntes Ei." }
	end
	local n = if count == nil then 1 else count
	if type(n) ~= "number" or not table.find(PetConfig.OpenCounts, n) then
		return { ok = false, message = "Ungültige Anzahl." }
	end
	local data = deps.Data.get(player)
	if not data then
		return { ok = false, message = "Dein Spielstand wird noch geladen." }
	end
	if busy[player] then
		return { ok = false, message = "Ein Ei wird gerade geöffnet." }
	end
	if not nearStand(player, egg.id) then
		return { ok = false, message = "Geh zum Ei-Stand am Brunnen, um das " .. egg.name .. " zu öffnen." }
	end
	if countInventory(data) + n > PetConfig.MaxInventory then
		return { ok = false, message = string.format("Dein Pet-Inventar ist voll (%d). Lass Pets frei oder stelle Auto-Delete ein.", PetConfig.MaxInventory) }
	end
	local price = egg.price * n
	busy[player] = true
	-- Abbuchen und Ziehen ohne Unterbrechung (kein yield dazwischen)
	if not deps.Economy.spend(player, price) then
		busy[player] = nil
		return { ok = false, message = string.format("Nicht genug Geld: %d× %s kostet %s.", n, egg.name, Config.formatMoney(price)) }
	end
	local results = {}
	local equippedAny = false
	for _ = 1, n do
		local petId = Pets.roll(egg.id) :: string
		local pet = PetConfig.PetsById[petId]
		local isNew = not data.Pets.Discovered[petId]
		data.Pets.Discovered[petId] = true
		data.Pets.Hatched += 1
		data.Pets.Opened[egg.id] = (data.Pets.Opened[egg.id] or 0) + 1
		local entry = { id = petId, rarity = pet.rarity, multiplier = pet.multiplier, isNew = isNew, deleted = false, equipped = false }
		-- Auto-Delete: nur bereits bekannte Pets (ein neues Pet wird immer behalten)
		if data.Pets.AutoDelete[pet.rarity] and PetConfig.canAutoDelete(pet.rarity) and not isNew then
			entry.deleted = true
		else
			data.Pets.NextId += 1
			local uid = "p" .. data.Pets.NextId
			data.Pets.Inventory[uid] = { Id = petId, Egg = egg.id, Rarity = pet.rarity, Multiplier = pet.multiplier, At = os.time() }
			entry.uid = uid
			-- automatisch ausruesten, wenn ein Platz frei ist
			if #data.Pets.Equipped < Pets.slots(data) then
				table.insert(data.Pets.Equipped, uid)
				entry.equipped = true
				equippedAny = true
			end
		end
		table.insert(results, entry)
	end
	data.Pets.Unlocked[egg.id] = true
	busy[player] = nil

	if equippedAny then
		Pets.apply(player) -- Boni + Darstellung neu
	else
		deps.Economy.pushState(player)
	end
	deps.Quests.refresh(player)
	deps.Data.requestSave(player)
	-- Servermeldung nur fuer Legendary
	for _, entry in results do
		local pet = PetConfig.PetsById[entry.id]
		if pet.rarity == "Legendary" then
			for _, other in Players:GetPlayers() do
				if other ~= player then
					deps.Remotes.Notify:FireClient(other, {
						text = string.format("🌟 %s hat %s (%s, 0,1 %%) aus dem %s gezogen!", player.DisplayName, pet.name, PetConfig.multiplierText(pet.multiplier), egg.name),
						kind = "legendary",
						announce = true,
					})
				end
			end
		end
	end
	return remember(player, requestId, {
		ok = true,
		egg = egg.id,
		count = n,
		pets = results,
		money = data.Money,
	})
end

-- Auto-Delete einer Seltenheit ein- oder ausschalten
function Pets.setAutoDelete(player: Player, rarity: any, enabled: any): (boolean, string)
	local data = deps.Data.get(player)
	if not data then
		return false, "Dein Spielstand wird noch geladen."
	end
	if type(rarity) ~= "string" or not PetConfig.canAutoDelete(rarity) or type(enabled) ~= "boolean" then
		return false, "Ungültige Einstellung."
	end
	data.Pets.AutoDelete[rarity] = if enabled then true else nil
	deps.Economy.pushState(player)
	deps.Data.requestSave(player)
	local name = PetConfig.Rarities[rarity].name
	return true, if enabled then string.format("Bekannte Pets (%s) werden automatisch gelöscht.", name) else string.format("Pets (%s) werden wieder behalten.", name)
end

-------------------------------------------------------------------------------
-- Ausruesten / Ablegen / Freilassen / Plaetze
-------------------------------------------------------------------------------
local function ownedEntry(player: Player, uid: any)
	local data = deps.Data.get(player)
	if not data or type(uid) ~= "string" then
		return nil, nil
	end
	return data, data.Pets.Inventory[uid]
end

function Pets.equip(player: Player, uid: any): (boolean, string)
	local data, entry = ownedEntry(player, uid)
	if not data or not entry then
		return false, "Dieses Pet gehört dir nicht."
	end
	if table.find(data.Pets.Equipped, uid) then
		return false, "Dieses Pet ist schon ausgerüstet."
	end
	if #data.Pets.Equipped >= Pets.slots(data) then
		return false, string.format("Alle %d Pet-Plätze sind belegt. Lege zuerst ein Pet ab.", Pets.slots(data))
	end
	table.insert(data.Pets.Equipped, uid)
	Pets.apply(player)
	deps.Data.requestSave(player)
	return true, PetConfig.PetsById[entry.Id].name .. " ausgerüstet."
end

function Pets.unequip(player: Player, uid: any): (boolean, string)
	local data, entry = ownedEntry(player, uid)
	if not data or not entry then
		return false, "Dieses Pet gehört dir nicht."
	end
	local index = table.find(data.Pets.Equipped, uid)
	if not index then
		return false, "Dieses Pet ist nicht ausgerüstet."
	end
	table.remove(data.Pets.Equipped, index)
	Pets.apply(player)
	deps.Data.requestSave(player)
	return true, PetConfig.PetsById[entry.Id].name .. " abgelegt."
end

-- Freilassen (Inventarplatz schaffen). Ausgeruestete Pets muessen erst abgelegt werden.
function Pets.release(player: Player, uid: any): (boolean, string)
	local data, entry = ownedEntry(player, uid)
	if not data or not entry then
		return false, "Dieses Pet gehört dir nicht."
	end
	if table.find(data.Pets.Equipped, uid) then
		return false, "Lege das Pet zuerst ab."
	end
	data.Pets.Inventory[uid] = nil
	deps.Data.requestSave(player)
	deps.Economy.pushState(player)
	return true, PetConfig.PetsById[entry.Id].name .. " wurde freigelassen."
end

-- Die staerksten Pets automatisch ausruesten
function Pets.equipBest(player: Player): (boolean, string)
	local data = deps.Data.get(player)
	if not data then
		return false, "Dein Spielstand wird noch geladen."
	end
	local list = {}
	for uid, entry in data.Pets.Inventory do
		local pet = PetConfig.PetsById[entry.Id]
		if pet then
			table.insert(list, { uid = uid, multiplier = pet.multiplier })
		end
	end
	table.sort(list, function(a, b)
		if a.multiplier ~= b.multiplier then
			return a.multiplier > b.multiplier
		end
		return a.uid < b.uid
	end)
	data.Pets.Equipped = {}
	for i = 1, math.min(#list, Pets.slots(data)) do
		table.insert(data.Pets.Equipped, list[i].uid)
	end
	Pets.apply(player)
	deps.Data.requestSave(player)
	return true, "Stärkste Pets ausgerüstet."
end

function Pets.buySlot(player: Player): (boolean, string)
	local data = deps.Data.get(player)
	if not data then
		return false, "Dein Spielstand wird noch geladen."
	end
	local nextUpgrade = PetConfig.SlotUpgrades[data.Pets.SlotUpgrades + 1]
	if not nextUpgrade then
		return false, "Du hast schon die maximale Anzahl an Pet-Plätzen."
	end
	if not deps.Economy.spend(player, nextUpgrade.price) then
		return false, "Nicht genug Geld: " .. Config.formatMoney(nextUpgrade.price)
	end
	data.Pets.SlotUpgrades += 1
	Pets.apply(player)
	deps.Data.requestSave(player)
	return true, string.format("Jetzt hast du %d Pet-Plätze!", Pets.slots(data))
end

-------------------------------------------------------------------------------
-- Lebenszyklus
-------------------------------------------------------------------------------
function Pets.setup(player: Player)
	local data = deps.Data.get(player)
	if data then
		player:SetAttribute("EquippedPets", table.concat(equippedIds(data), ","))
	end
end

-- Nach Kaeufen aufrufen (Eier haben keine Stufen-Sperre mehr – nichts zu tun)
function Pets.onProgress(_player: Player) end

function Pets.cleanup(player: Player)
	busy[player] = nil
	recentRequests[player] = nil
end

return Pets
