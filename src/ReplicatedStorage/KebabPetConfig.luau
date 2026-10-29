--[[
	KebabPetConfig  (ModuleScript)
	Ort: ReplicatedStorage > KebabPetConfig

	ZENTRALE Konfiguration des Egg-/Pet-Systems: Eier, Preise, Freischaltung,
	Drop-Tabellen, Pets, Multiplikatoren, Pet-Plaetze.

	Server UND Client lesen diese Daten (der Client nur zur Anzeige). Gezogen
	wird ausschliesslich auf dem Server (KebabPets) mit der Server-Kopie
	dieses Moduls – Aenderungen auf einem Client haben keine Wirkung.

	Drop-Chancen: Gewichte in Zehntausendsteln (exakt, keine Rundungsfehler)
	  Common 7000 = 70 %, Uncommon 2000 = 20 %, Rare 700 = 7 %,
	  Epic 290 = 2,9 %, Legendary 10 = 0,1 %   -> Summe 10000 = 100 %
	Jedes Ei enthaelt genau ein Pet pro Seltenheit (5 Pets).

	Multiplikatoren (Einnahmen):
	  Jedes Pet hat einen Multiplikator m (z.B. x1,35). Mehrere ausgeruestete
	  Pets werden ADDITIV verrechnet, nicht multipliziert:
	      Pet-Multiplikator = 1 + Summe(m - 1)   (gedeckelt auf MaxMultiplier)
	  Beispiel: x1,5 + x1,2 + x1,1  ->  1 + 0,5 + 0,2 + 0,1 = x1,8 (nicht x1,98)
	  Der Pet-Multiplikator wirkt einmal auf alle Geschaeftseinnahmen
	  (Verkaeufe + Produktion), zusaetzlich zum Level-Bonus:
	      Einnahmen = Basis x (1 + Level-Bonus) x Pet-Multiplikator
	  Belohnungen aus Quests/Quiz/Robux-Paketen werden NICHT multipliziert.

	IDs ("dog", "basic" ...) werden gespeichert: NIE umbenennen.
]]

local PetConfig = {}

PetConfig.TotalWeight = 10000
PetConfig.RarityOrder = { "Common", "Uncommon", "Rare", "Epic", "Legendary" }
PetConfig.Rarities = {
	Common = { order = 1, name = "Gewöhnlich", weight = 7000, color = Color3.fromRGB(190, 196, 206) },
	Uncommon = { order = 2, name = "Ungewöhnlich", weight = 2000, color = Color3.fromRGB(90, 210, 100) },
	Rare = { order = 3, name = "Selten", weight = 700, color = Color3.fromRGB(70, 150, 255) },
	Epic = { order = 4, name = "Episch", weight = 290, color = Color3.fromRGB(185, 90, 245) },
	Legendary = { order = 5, name = "Legendär", weight = 10, color = Color3.fromRGB(255, 195, 40) },
}

-- Pet-Plaetze: 3 frei, weitere fuer Spielgeld (serverseitig geprueft)
PetConfig.BaseSlots = 3
PetConfig.SlotUpgrades = {
	{ slots = 4, price = 2e10 },
	{ slots = 5, price = 1e12 },
}
PetConfig.MaxMultiplier = 12 -- Obergrenze des Pet-Multiplikators
PetConfig.MaxInventory = 150 -- Exemplare pro Spieler (DataStore-Groesse)

-- Am Ei-Stand: E = 1 Ei, R = 3 Eier (dreifacher Preis), T = automatisch weiter
PetConfig.OpenCounts = { 1, 3 }
PetConfig.StandRange = 16 -- so nah muss man am Ei-Stand stehen (Studs, serverseitig geprueft)
-- Seltenheiten, die man automatisch loeschen lassen kann (Episch/Legendaer nie)
PetConfig.AutoDeletable = { "Common", "Uncommon", "Rare" }

--[[
	Pet-Schmiede (bewusste Pet-Entwicklung, keine automatischen Upgrades):
	  FuseCount gleiche Pets (gleiche Art, gleiche Stufe) + Geld
	  -> 1 Pet derselben Art eine Stufe hoeher (Normal -> Gold -> Diamant).
	Art und Seltenheit bleiben erhalten; nur der Bonus-Anteil des
	Multiplikators waechst: Multiplikator = 1 + (Basis - 1) x factor.
	Hoechststufe Diamant. Alles wird serverseitig geprueft (KebabPets.fuse).
]]
PetConfig.FuseCount = 5
PetConfig.MaxTier = 2
PetConfig.Tiers = {
	[0] = { name = "Normal", factor = 1, icon = "", color = Color3.fromRGB(235, 238, 245) },
	[1] = { name = "Gold", factor = 1.75, icon = "⭐", color = Color3.fromRGB(255, 205, 50) },
	[2] = { name = "Diamant", factor = 3, icon = "💎", color = Color3.fromRGB(110, 230, 255) },
}

--[[
	Eier. angle = Platz am Brunnen (Grad). Keine Stufen-Sperre: geoeffnet werden
	kann jedes Ei, sobald man den Preis bezahlen kann (siehe README "Balancing").
]]
PetConfig.Eggs = {
	{
		id = "basic", name = "Basic Egg", subtitle = "Wiesen-Ei", price = 50000000, angle = 45,
		color = Color3.fromRGB(245, 245, 235), accent = Color3.fromRGB(110, 200, 90),
		pets = { "dog", "cat", "bunny", "fox", "luckycat" },
	},
	{
		id = "premium", name = "Premium Egg", subtitle = "Imbiss-Ei", price = 10000000000, angle = 135,
		color = Color3.fromRGB(60, 120, 230), accent = Color3.fromRGB(255, 200, 60),
		pets = { "fries", "ayran", "kebab", "panda", "octopus" },
	},
	{
		id = "elite", name = "Elite Egg", subtitle = "Kristall-Ei", price = 500000000000, angle = 225,
		color = Color3.fromRGB(150, 80, 230), accent = Color3.fromRGB(120, 240, 255),
		pets = { "hedgehog", "penguin", "owl", "unicorn", "whale" },
	},
	{
		id = "legendary", name = "Legendary Egg", subtitle = "Kosmos-Ei", price = 20000000000000, angle = 315,
		color = Color3.fromRGB(30, 26, 40), accent = Color3.fromRGB(255, 200, 50),
		pets = { "turtle", "robodog", "phoenix", "dragon", "lion" },
	},
}

--[[
	Pets. egg + rarity bestimmen die Drop-Chance, multiplier die Staerke.
	Innerhalb eines Eis ist das seltenste Pet immer das staerkste.
	fly = schwebt beim Folgen (statt zu laufen)
]]
PetConfig.Pets = {
	-- Basic Egg
	{ id = "dog", egg = "basic", rarity = "Common", multiplier = 1.05, name = "Bello der Welpe", desc = "Treuer Begleiter mit Schlappohren und rotem Halsband." },
	{ id = "cat", egg = "basic", rarity = "Uncommon", multiplier = 1.10, name = "Mimi die Halstuch-Katze", desc = "Neugierige Katze mit gestreiftem Halstuch." },
	{ id = "bunny", egg = "basic", rarity = "Rare", multiplier = 1.20, name = "Koch-Hoppel", desc = "Hase mit Kochmütze und Holzlöffel – probiert jede Soße." },
	{ id = "fox", egg = "basic", rarity = "Epic", multiplier = 1.35, name = "Flammenfuchs", desc = "Sein Schweif brennt wie der Dönergrill. Mit Feuer-Aura." },
	{ id = "luckycat", egg = "basic", rarity = "Legendary", multiplier = 1.60, name = "Goldene Glückskatze", desc = "Winkt das Glück herbei. Aus purem Gold mit Glücksmünze." },
	-- Premium Egg
	{ id = "fries", egg = "premium", rarity = "Common", multiplier = 1.15, name = "Pommi die Pommes", desc = "Knusprige Pommes-Tüte auf kleinen Füßen." },
	{ id = "ayran", egg = "premium", rarity = "Uncommon", multiplier = 1.25, name = "Ayri die Ayran-Flasche", desc = "Erfrischend, immer gut gekühlt." },
	{ id = "kebab", egg = "premium", rarity = "Rare", multiplier = 1.40, name = "Döni der Spieß", desc = "Ein kleiner Drehspieß mit großem Appetit." },
	{ id = "panda", egg = "premium", rarity = "Epic", multiplier = 1.70, name = "Wok-Meister Panda", desc = "Panda mit Kochmütze und flammendem Wok." },
	{ id = "octopus", egg = "premium", rarity = "Legendary", multiplier = 2.20, name = "Soßen-Krake Sultan", desc = "Acht Arme, acht Soßen und eine goldene Krone.", fly = true },
	-- Elite Egg
	{ id = "hedgehog", egg = "elite", rarity = "Common", multiplier = 1.30, name = "Kristall-Igel", desc = "Statt Stacheln trägt er leuchtende Kristalle." },
	{ id = "penguin", egg = "elite", rarity = "Uncommon", multiplier = 1.50, name = "Frost-Pinguin", desc = "Mit Schal und Eiskristall – immer cool." },
	{ id = "owl", egg = "elite", rarity = "Rare", multiplier = 1.80, name = "Eulen-Magier", desc = "Weise Eule mit Zauberhut und leuchtenden Augen.", fly = true },
	{ id = "unicorn", egg = "elite", rarity = "Epic", multiplier = 2.30, name = "Kristall-Einhorn", desc = "Glitzerndes Horn, Regenbogenmähne, Kristall-Aura." },
	{ id = "whale", egg = "elite", rarity = "Legendary", multiplier = 3.20, name = "Sternenwal", desc = "Schwimmt durch die Luft wie durch das Weltall.", fly = true },
	-- Legendary Egg
	{ id = "turtle", egg = "legendary", rarity = "Common", multiplier = 1.60, name = "Lava-Schildkröte", desc = "Ihr Panzer glüht wie ein Vulkan." },
	{ id = "robodog", egg = "legendary", rarity = "Uncommon", multiplier = 2.00, name = "Robo-Wachhund", desc = "Chrom, Neon-Visier und Antenne – Baujahr 3000." },
	{ id = "phoenix", egg = "legendary", rarity = "Rare", multiplier = 2.60, name = "Phönix", desc = "Ein Vogel aus Feuer, der niemals erlischt.", fly = true },
	{ id = "dragon", egg = "legendary", rarity = "Epic", multiplier = 3.50, name = "Goldener Döner-Drache", desc = "Hütet einen goldenen Dönerspieß.", fly = true },
	{ id = "lion", egg = "legendary", rarity = "Legendary", multiplier = 5.00, name = "Sonnenkaiser Leo", desc = "Löwe mit Sonnenmähne, Krone und Umhang – der Herrscher des Imperiums." },
}

PetConfig.PetsById = {}
PetConfig.EggsById = {}
for index, pet in PetConfig.Pets do
	assert(PetConfig.PetsById[pet.id] == nil, "Doppelte Pet-ID " .. pet.id)
	assert(PetConfig.Rarities[pet.rarity], "Unbekannte Seltenheit bei " .. pet.id)
	pet.order = index
	PetConfig.PetsById[pet.id] = pet
end
for index, egg in PetConfig.Eggs do
	assert(PetConfig.EggsById[egg.id] == nil, "Doppelte Ei-ID " .. egg.id)
	egg.order = index
	PetConfig.EggsById[egg.id] = egg
	-- Pruefung: genau 5 Pets, je eine Seltenheit, Summe 100 %, seltener = staerker
	assert(#egg.pets == 5, "Ei " .. egg.id .. " braucht genau 5 Pets")
	local total, lastMultiplier = 0, 0
	for i, petId in egg.pets do
		local pet = PetConfig.PetsById[petId]
		assert(pet and pet.egg == egg.id, "Pet " .. tostring(petId) .. " gehoert nicht zu Ei " .. egg.id)
		assert(pet.rarity == PetConfig.RarityOrder[i], "Seltenheiten im Ei " .. egg.id .. " in falscher Reihenfolge")
		assert(pet.multiplier > lastMultiplier, "Seltenere Pets muessen staerker sein (" .. pet.id .. ")")
		lastMultiplier = pet.multiplier
		total += PetConfig.Rarities[pet.rarity].weight
	end
	assert(total == PetConfig.TotalWeight, "Drop-Tabelle von " .. egg.id .. " ergibt nicht 100 %")
end

-- Drop-Chance eines Pets in Prozent (fuer die Anzeige)
function PetConfig.chancePct(petId: string): number
	local pet = PetConfig.PetsById[petId]
	return pet and PetConfig.Rarities[pet.rarity].weight / PetConfig.TotalWeight * 100 or 0
end

-- "70 %", "2,9 %", "0,1 %"
function PetConfig.chanceText(petId: string): string
	local pct = PetConfig.chancePct(petId)
	local text = pct == math.floor(pct) and string.format("%d", pct) or string.format("%.1f", pct)
	return (string.gsub(text, "%.", ",")) .. " %"
end

-- "x1,35"
function PetConfig.multiplierText(multiplier: number): string
	local text = string.format("%.2f", multiplier)
	text = string.gsub(text, "0$", "")
	text = string.gsub(text, "%.$", "")
	return "×" .. (string.gsub(text, "%.", ","))
end

-- Stufe aus beliebigem Wert (gespeichert/aus dem Netz) sicher lesen
function PetConfig.clampTier(tier: any): number
	if type(tier) ~= "number" or tier ~= tier then
		return 0
	end
	return math.clamp(math.floor(tier), 0, PetConfig.MaxTier)
end

-- Multiplikator eines Pets auf einer Stufe (0 = Normal, 1 = Gold, 2 = Diamant)
function PetConfig.petMultiplier(petId: string, tier: number?): number
	local pet = PetConfig.PetsById[petId]
	if not pet then
		return 1
	end
	local factor = PetConfig.Tiers[PetConfig.clampTier(tier)].factor
	return 1 + (pet.multiplier - 1) * factor
end

-- Kosten, um FuseCount Pets dieser Art und Stufe zu verbinden (nil = Hoechststufe)
function PetConfig.fuseCost(petId: string, tier: number): number?
	local pet = PetConfig.PetsById[petId]
	if not pet or tier >= PetConfig.MaxTier then
		return nil
	end
	return PetConfig.EggsById[pet.egg].price * 2 * (tier + 1)
end

-- Anzeigename mit Stufe ("⭐ Gold Bello der Welpe")
function PetConfig.displayName(petId: string, tier: number?): string
	local pet = PetConfig.PetsById[petId]
	local t = PetConfig.Tiers[PetConfig.clampTier(tier)]
	if not pet then
		return "?"
	end
	if t.icon == "" then
		return pet.name
	end
	return t.icon .. " " .. t.name .. " " .. pet.name
end

--[[
	Gesamt-Multiplikator (additiv, gedeckelt). Eintraege sind entweder Pet-IDs
	("dog") oder { id, tier } – so bleiben alte Aufrufe gueltig.
]]
function PetConfig.totalMultiplier(pets: { any }): number
	local sum = 0
	for _, entry in pets do
		local id, tier = entry, 0
		if type(entry) == "table" then
			id, tier = entry.id, entry.tier
		end
		if PetConfig.PetsById[id] then
			sum += PetConfig.petMultiplier(id, tier) - 1
		end
	end
	return math.min(PetConfig.MaxMultiplier, 1 + sum)
end

-- Attribut "EquippedPets": "dog,fox:1,lion:2" (Stufe nur, wenn > 0)
function PetConfig.encodeEquipped(list: { { id: string, tier: number } }): string
	local parts = {}
	for _, entry in list do
		table.insert(parts, if entry.tier > 0 then entry.id .. ":" .. entry.tier else entry.id)
	end
	return table.concat(parts, ",")
end

function PetConfig.decodeEquipped(text: string): { { id: string, tier: number } }
	local list = {}
	for token in string.gmatch(text, "[^,]+") do
		local id, tier = string.match(token, "^([%w_]+):?(%d*)$")
		if id and PetConfig.PetsById[id] then
			table.insert(list, { id = id, tier = PetConfig.clampTier(tonumber(tier) or 0) })
		end
	end
	return list
end

-- Anzahl Pet-Plaetze nach gekauften Upgrades
function PetConfig.slotsFor(boughtUpgrades: number): number
	local slots = PetConfig.BaseSlots
	for i = 1, math.min(boughtUpgrades, #PetConfig.SlotUpgrades) do
		slots = PetConfig.SlotUpgrades[i].slots
	end
	return slots
end

-- Darf diese Seltenheit automatisch geloescht werden?
function PetConfig.canAutoDelete(rarity: string): boolean
	return table.find(PetConfig.AutoDeletable, rarity) ~= nil
end

return PetConfig
