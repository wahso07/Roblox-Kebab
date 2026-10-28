--[[
	KebabPetConfig  (ModuleScript)
	Ort: ReplicatedStorage > KebabPetConfig

	Alle Haustiere (Pets). Server UND Client lesen diese Daten; ueber Kauf,
	Besitz und Boni entscheidet ausschliesslich der Server (KebabPets).

	Felder:
	  id            gespeicherte ID (NIE umbenennen)
	  rarity        Common | Uncommon | Rare | Epic | Legendary
	  price         Preis in Spielgeld
	  requiresStage Unternehmensstufe, ab der das Pet kaufbar ist
	  incomePct     +% auf alle Einnahmen
	  xpPct         +% auf erhaltene Erfahrungspunkte
	  questPct      +% auf Quest-Belohnungen
	  stall         an welchem Stand am Brunnen das Pet steht
]]

local PetConfig = {}

PetConfig.MaxEquipped = 3

PetConfig.Rarities = {
	Common = { order = 1, name = "Gewöhnlich", color = Color3.fromRGB(180, 186, 196) },
	Uncommon = { order = 2, name = "Ungewöhnlich", color = Color3.fromRGB(90, 200, 100) },
	Rare = { order = 3, name = "Selten", color = Color3.fromRGB(70, 150, 255) },
	Epic = { order = 4, name = "Episch", color = Color3.fromRGB(180, 90, 240) },
	Legendary = { order = 5, name = "Legendär", color = Color3.fromRGB(255, 190, 40) },
}

PetConfig.Stalls = {
	{ id = "tiere", name = "Tierfreunde", angle = 45, color = Color3.fromRGB(80, 170, 230) },
	{ id = "wild", name = "Wilde Gefährten", angle = 135, color = Color3.fromRGB(110, 180, 80) },
	{ id = "food", name = "Food-Pets", angle = 225, color = Color3.fromRGB(240, 140, 50) },
	{ id = "legend", name = "Legenden", angle = 315, color = Color3.fromRGB(240, 190, 40) },
}

PetConfig.Pets = {
	{
		id = "dog", name = "Bello der Hund", rarity = "Common", price = 750, requiresStage = 1,
		incomePct = 2, xpPct = 0, questPct = 0, stall = "tiere",
		desc = "Treuer Begleiter, der jeden Kunden freundlich begrüßt.",
	},
	{
		id = "cat", name = "Mimi die Katze", rarity = "Common", price = 900, requiresStage = 1,
		incomePct = 2, xpPct = 3, questPct = 0, stall = "tiere",
		desc = "Neugierig und clever – du lernst schneller dazu.",
	},
	{
		id = "bunny", name = "Hoppel der Hase", rarity = "Uncommon", price = 3500, requiresStage = 2,
		incomePct = 3, xpPct = 5, questPct = 0, stall = "tiere",
		desc = "Flink wie der Wind. Bringt Glück beim Lernen.",
	},
	{
		id = "fries", name = "Pommi die Pommes", rarity = "Uncommon", price = 4500, requiresStage = 2,
		incomePct = 4, xpPct = 0, questPct = 5, stall = "food",
		desc = "Eine knusprige Pommes-Tüte mit Persönlichkeit.",
	},
	{
		id = "fox", name = "Fuchsi der Fuchs", rarity = "Rare", price = 20000, requiresStage = 3,
		incomePct = 5, xpPct = 5, questPct = 0, stall = "wild",
		desc = "Schlau und geschäftstüchtig.",
	},
	{
		id = "kebab", name = "Döni der Spieß", rarity = "Rare", price = 30000, requiresStage = 4,
		incomePct = 6, xpPct = 0, questPct = 10, stall = "food",
		desc = "Ein kleiner, drehender Dönerspieß – das Maskottchen jedes Imperiums.",
	},
	{
		id = "panda", name = "Bambus der Panda", rarity = "Epic", price = 250000, requiresStage = 5,
		incomePct = 8, xpPct = 10, questPct = 0, stall = "wild",
		desc = "Gemütlich, aber erstaunlich produktiv.",
	},
	{
		id = "ayran", name = "Ayri die Ayran-Flasche", rarity = "Epic", price = 600000, requiresStage = 6,
		incomePct = 9, xpPct = 0, questPct = 15, stall = "food",
		desc = "Erfrischt dein ganzes Team.",
	},
	{
		id = "dragon", name = "Goldener Döner-Drache", rarity = "Legendary", price = 8000000, requiresStage = 8,
		incomePct = 12, xpPct = 15, questPct = 20, stall = "legend",
		desc = "Ein legendärer Drache aus purem Gold. Hütet dein Imperium.",
	},
	{
		id = "luckycat", name = "Goldene Glückskatze", rarity = "Legendary", price = 15000000, requiresStage = 9,
		incomePct = 12, xpPct = 10, questPct = 25, stall = "legend",
		desc = "Winkt dir Reichtum herbei. Nur für echte Dönerkaiser.",
	},
}

PetConfig.PetsById = {}
for index, pet in PetConfig.Pets do
	assert(PetConfig.PetsById[pet.id] == nil, "Doppelte Pet-ID " .. pet.id)
	assert(PetConfig.Rarities[pet.rarity], "Unbekannte Seltenheit " .. pet.rarity)
	pet.order = index
	PetConfig.PetsById[pet.id] = pet
end

-- Summe der Boni der ausgeruesteten Pets (Einnahmen gedeckelt)
function PetConfig.bonusFor(equipped: { string }, maxIncomePct: number)
	local income, xp, quest = 0, 0, 0
	local seen = {}
	for _, id in equipped do
		local pet = PetConfig.PetsById[id]
		if pet and not seen[id] then
			seen[id] = true
			income += pet.incomePct
			xp += pet.xpPct
			quest += pet.questPct
		end
	end
	return {
		incomePct = math.min(income, maxIncomePct),
		xpPct = math.min(xp, 40),
		questPct = math.min(quest, 50),
	}
end

-- "locked" (Stufe fehlt) | "owned" | "available"
function PetConfig.status(pet, stage: number, owned: { [string]: boolean }): string
	if owned[pet.id] then
		return "owned"
	elseif stage < pet.requiresStage then
		return "locked"
	end
	return "available"
end

return PetConfig
