--[[
	KebabConfig  (ModuleScript)
	Ort: ReplicatedStorage > KebabConfig

	Gemeinsame Spieldaten fuer Server UND Client:
	  * Entwicklungsstufen, Kaufobjekte (Items), Stufen-Upgrades
	  * Robux-Produkte (IDs muessen im Creator Dashboard erstellt und hier eingetragen werden)
	  * Formeln fuer alle Spielwerte (computeStats) – der Server rechnet damit verbindlich,
	    der Client nur zur Anzeige.

	Wichtig: Der Client darf diese Werte LESEN. Ueber Geld und Kaeufe entscheidet
	ausschliesslich der Server.
]]

local Config = {}

Config.GameName = "Build a Kebab Empire"
Config.DataVersion = 1
Config.StartMoney = 150
Config.MaxPlayers = 4

-- Zeiten (Sekunden)
Config.AutosaveInterval = 120
Config.PassiveTickInterval = 1
Config.BasePrepTime = 3.0 -- Zubereitungszeit eines Doeners (Spieler haelt die Taste)
Config.BaseSpawnInterval = 4.5 -- Abstand zwischen zwei Kunden am Anfang
Config.MinSpawnInterval = { [1] = 2.4, [2] = 1.9, [3] = 1.5 } -- je Verkaufsstufe
Config.ManualSaleCooldownFactor = 0.75 -- Server-Cooldown = Zubereitungszeit * Faktor
Config.StaffServeFactor = 1.35 -- Mitarbeiter sind etwas langsamer als der Spieler
Config.MaxCustomersGlobal = 28 -- Obergrenze aller Kunden-NPCs im Server
Config.CustomerWalkSpeed = 12
Config.CustomerPatience = 90 -- Sekunden, danach geht ein Kunde unbedient

-- Verkaufsstufen (Stand -> Laden -> Restaurant)
Config.SalesTiers = {
	[1] = { name = "Dönerstand", basePrice = 15, slots = 1, queue = 3 },
	[2] = { name = "Dönerladen", basePrice = 34, slots = 2, queue = 4 },
	[3] = { name = "Restaurant", basePrice = 80, slots = 3, queue = 5 },
}

Config.Stages = {
	[0] = { name = "Leeres Grundstück", goal = "Baue deinen ersten Dönerstand" },
	[1] = { name = "Kleiner Dönerstand", goal = "Erweitere deinen Stand und stelle jemanden ein" },
	[2] = { name = "Dönerladen", goal = "Eröffne eine Profiküche" },
	[3] = { name = "Profiküche", goal = "Baue ein großes Restaurant" },
	[4] = { name = "Restaurant", goal = "Starte die eigene Produktion" },
	[5] = { name = "Produktion", goal = "Baue eine Dönerfabrik" },
	[6] = { name = "Dönerfabrik", goal = "Gründe einen Lieferdienst" },
	[7] = { name = "Lieferunternehmen", goal = "Errichte die Unternehmenszentrale" },
	[8] = { name = "Unternehmenszentrale", goal = "Werde zum Dönerimperium" },
	[9] = { name = "Dönerimperium", goal = "Maximiere alle Upgrades" },
}

Config.Categories = { "Gebäude", "Maschinen", "Mitarbeiter", "Fahrzeuge", "Dekoration", "Premium" }

--[[
	Item-Felder:
	  id        eindeutige ID (wird gespeichert – NIE umbenennen!)
	  stage     Entwicklungsstufe, zu der das Item gehoert
	  stageKey  true = Kauf hebt den Spieler auf diese Stufe
	  location  "plot"  -> Kauf-Pad auf dem eigenen Grundstueck
	            "center"-> Kauf-Pad im zentralen Kaufzentrum
	            (zusaetzlich immer ueber das Shop-Menue kaufbar)
	  requires  Liste von Item-IDs, die vorher gekauft sein muessen
	  effects   salePct  +% Verkaufspreis
	            ratePct  +% Kundenandrang
	            prepPct  -% Zubereitungszeit
	            passive  $/Sekunde passives Einkommen
	            staff    Anzahl Mitarbeiter
	            tier     Verkaufsstufe (1 Stand, 2 Laden, 3 Restaurant)
	  group     welcher sichtbare Gebaeudeteil neu aufgebaut wird
]]
Config.Items = {
	-- STUFE 1 – Kleiner Doenerstand -------------------------------------------
	{
		id = "stand", name = "Erster Dönerstand", category = "Gebäude", stage = 1, stageKey = true,
		price = 100, location = "plot", requires = {}, group = "sales",
		desc = "Ein kleiner Stand mit Theke und Dönerspieß. Hier beginnt dein Imperium!",
		effects = { tier = 1 },
	},
	{
		id = "sign_pylon", name = "Leuchtreklame", category = "Dekoration", stage = 1,
		price = 120, location = "center", requires = { "stand" }, group = "decor_sign",
		desc = "Ein leuchtendes Schild an der Einfahrt lockt mehr Kunden an.",
		effects = { ratePct = 15 },
	},
	{
		id = "second_spit", name = "Zweiter Dönerspieß", category = "Maschinen", stage = 1,
		price = 250, location = "center", requires = { "stand" }, group = "sales",
		desc = "Zwei Spieße – das Fleisch ist schneller fertig.",
		effects = { prepPct = 15 },
	},
	{
		id = "sauce_bar", name = "Soßen-Bar", category = "Maschinen", stage = 1,
		price = 350, location = "center", requires = { "stand" }, group = "sales",
		desc = "Knoblauch, Kräuter, scharf: Kunden zahlen mehr für gute Soßen.",
		effects = { salePct = 20 },
	},
	{
		id = "employee_1", name = "Erster Mitarbeiter", category = "Mitarbeiter", stage = 1,
		price = 400, location = "center", requires = { "stand" }, group = "staff",
		desc = "Bedient Kunden automatisch an der Theke – auch wenn du unterwegs bist.",
		effects = { staff = 1 },
	},

	-- STUFE 2 – Doenerladen ---------------------------------------------------
	{
		id = "shop", name = "Dönerladen", category = "Gebäude", stage = 2, stageKey = true,
		price = 900, location = "plot", requires = { "sign_pylon", "second_spit", "employee_1" }, group = "sales",
		desc = "Ein richtiger Laden mit zwei Bestellschaltern und größerer Küche.",
		effects = { tier = 2 },
	},
	{
		id = "drinks_fridge", name = "Getränkekühlschrank", category = "Maschinen", stage = 2,
		price = 1200, location = "center", requires = { "shop" }, group = "sales",
		desc = "Kalte Getränke zum Döner erhöhen den Umsatz pro Kunde.",
		effects = { salePct = 20 },
	},
	{
		id = "seating", name = "Sitzterrasse", category = "Gebäude", stage = 2,
		price = 1800, location = "plot", requires = { "shop" }, group = "seating",
		desc = "Tische und Sonnenschirme – mehr Gäste kommen vorbei.",
		effects = { ratePct = 20 },
	},
	{
		id = "employee_2", name = "Zweiter Mitarbeiter", category = "Mitarbeiter", stage = 2,
		price = 1800, location = "center", requires = { "shop" }, group = "staff",
		desc = "Bedient den zweiten Schalter.",
		effects = { staff = 1 },
	},
	{
		id = "flower_beds", name = "Blumenbeete", category = "Dekoration", stage = 2,
		price = 900, location = "center", requires = { "shop" }, group = "decor_garden",
		desc = "Bunte Beete entlang des Zauns machen dein Grundstück einladender.",
		effects = { ratePct = 5 },
	},
	{
		id = "flags", name = "Firmenflaggen", category = "Dekoration", stage = 2,
		price = 3000, location = "center", requires = { "shop" }, group = "decor_flags",
		desc = "Fahnenmasten entlang der Einfahrt zeigen, wer hier das Sagen hat.",
		effects = { ratePct = 5 },
	},

	-- STUFE 3 – Profikueche ---------------------------------------------------
	{
		id = "kitchen", name = "Profiküche", category = "Gebäude", stage = 3, stageKey = true,
		price = 5000, location = "plot", requires = { "shop", "employee_2" }, group = "kitchen",
		desc = "Mehrere Arbeitsstationen: Döner werden deutlich schneller zubereitet.",
		effects = { prepPct = 20 },
	},
	{
		id = "fryer", name = "Pommes-Fritteuse", category = "Maschinen", stage = 3,
		price = 3000, location = "center", requires = { "kitchen" }, group = "kitchen",
		desc = "Döner-Menü mit Pommes: höherer Verkaufspreis.",
		effects = { salePct = 25 },
	},
	{
		id = "veggie_station", name = "Salat- & Soßenstation", category = "Maschinen", stage = 3,
		price = 4000, location = "center", requires = { "kitchen" }, group = "kitchen",
		desc = "Frisches Gemüse und Soßen im Akkord.",
		effects = { salePct = 25 },
	},
	{
		id = "employee_3", name = "Dritter Mitarbeiter", category = "Mitarbeiter", stage = 3,
		price = 4500, location = "center", requires = { "kitchen" }, group = "staff",
		desc = "Ein Koch für die Profiküche.",
		effects = { staff = 1 },
	},
	{
		id = "string_lights", name = "Lichterketten", category = "Dekoration", stage = 3,
		price = 8000, location = "center", requires = { "kitchen", "seating" }, group = "decor_lights",
		desc = "Warme Lichterketten über der Terrasse – abends besonders schön.",
		effects = { ratePct = 5 },
	},

	-- STUFE 4 – Restaurant ----------------------------------------------------
	{
		id = "restaurant", name = "Großes Restaurant", category = "Gebäude", stage = 4, stageKey = true,
		price = 18000, location = "plot", requires = { "kitchen", "fryer", "employee_3" }, group = "sales",
		desc = "Drei Bestellschalter, großer Gastraum und viel mehr Kunden.",
		effects = { tier = 3 },
	},
	{
		id = "parking", name = "Kundenparkplatz", category = "Gebäude", stage = 4,
		price = 12000, location = "plot", requires = { "restaurant" }, group = "parking",
		desc = "Parkplätze für Autofahrer – der Kundenandrang steigt stark.",
		effects = { ratePct = 25 },
	},
	{
		id = "drive_thru", name = "Drive-In-Schalter", category = "Gebäude", stage = 4,
		price = 18000, location = "plot", requires = { "restaurant" }, group = "drivethru",
		desc = "Verkauft Döner direkt ins Auto. Bringt dauerhaft passives Einkommen.",
		effects = { passive = 25 },
	},
	{
		id = "employee_4", name = "Vierter Mitarbeiter", category = "Mitarbeiter", stage = 4,
		price = 15000, location = "center", requires = { "restaurant" }, group = "staff",
		desc = "Bedient den dritten Schalter im Restaurant.",
		effects = { staff = 1 },
	},

	-- STUFE 5 – Produktion ----------------------------------------------------
	{
		id = "cold_storage", name = "Kühlhaus & Zutatenlager", category = "Gebäude", stage = 5, stageKey = true,
		price = 90000, location = "plot", requires = { "restaurant", "drive_thru" }, group = "coldstorage",
		desc = "Lagert Zutaten in großen Mengen – Grundlage jeder Produktion.",
		effects = { passive = 30 },
	},
	{
		id = "meat_line", name = "Fleisch-Produktionslinie", category = "Maschinen", stage = 5,
		price = 100000, location = "plot", requires = { "cold_storage" }, group = "production",
		desc = "Industrielle Spießproduktion für deine Läden.",
		effects = { passive = 70 },
	},
	{
		id = "bread_oven", name = "Fladenbrot-Bäckerei", category = "Maschinen", stage = 5,
		price = 90000, location = "plot", requires = { "cold_storage" }, group = "production",
		desc = "Backt frisches Brot am laufenden Band.",
		effects = { passive = 60 },
	},
	{
		id = "employee_5", name = "Produktionsleiter", category = "Mitarbeiter", stage = 5,
		price = 75000, location = "center", requires = { "cold_storage" }, group = "staff",
		desc = "Ein Mitarbeiter für die Produktion (+8% Produktion je zusätzlichem Mitarbeiter).",
		effects = { staff = 1 },
	},

	-- STUFE 6 – Fabrik --------------------------------------------------------
	{
		id = "factory", name = "Dönerfabrik", category = "Gebäude", stage = 6, stageKey = true,
		price = 600000, location = "plot", requires = { "meat_line", "bread_oven" }, group = "factory",
		desc = "Eine große Produktionshalle mit Schornsteinen.",
		effects = { passive = 200 },
	},
	{
		id = "conveyor", name = "Förderbänder", category = "Maschinen", stage = 6,
		price = 540000, location = "center", requires = { "factory" }, group = "factory",
		desc = "Automatische Förderbänder in der Fabrikhalle.",
		effects = { passive = 120 },
	},
	{
		id = "packaging", name = "Verpackungsstation", category = "Gebäude", stage = 6,
		price = 660000, location = "plot", requires = { "factory" }, group = "packaging",
		desc = "Verpackt Döner für den Versand.",
		effects = { passive = 150 },
	},
	{
		id = "warehouse", name = "Lagerhalle", category = "Gebäude", stage = 6,
		price = 780000, location = "plot", requires = { "factory" }, group = "warehouse",
		desc = "Hochregallager für fertige Ware.",
		effects = { passive = 120 },
	},
	{
		id = "employee_6", name = "Fabrikarbeiter", category = "Mitarbeiter", stage = 6,
		price = 450000, location = "center", requires = { "factory" }, group = "staff",
		desc = "Bedient die Fabrikmaschinen.",
		effects = { staff = 1 },
	},

	-- STUFE 7 – Lieferunternehmen --------------------------------------------
	{
		id = "loading_dock", name = "Laderampe", category = "Gebäude", stage = 7, stageKey = true,
		price = 2000000, location = "plot", requires = { "packaging", "warehouse" }, group = "dock",
		desc = "Logistikzentrum mit Laderampe für Lieferwagen.",
		effects = { passive = 250 },
	},
	{
		id = "truck_1", name = "Lieferwagen", category = "Fahrzeuge", stage = 7,
		price = 1600000, location = "center", requires = { "loading_dock" }, group = "dock",
		desc = "Fährt Lieferaufträge aus. Jede Tour bringt einen Bonus.",
		effects = { passive = 300 },
	},
	{
		id = "truck_2", name = "Zweiter Lieferwagen", category = "Fahrzeuge", stage = 7,
		price = 2600000, location = "center", requires = { "truck_1" }, group = "dock",
		desc = "Doppelte Lieferkapazität.",
		effects = { passive = 400 },
	},
	{
		id = "delivery_hub", name = "Roller-Lieferzentrale", category = "Gebäude", stage = 7,
		price = 3000000, location = "plot", requires = { "loading_dock" }, group = "hub",
		desc = "Lieferroller bringen Döner in die ganze Stadt.",
		effects = { passive = 450 },
	},

	-- STUFE 8 – Unternehmenszentrale -----------------------------------------
	{
		id = "hq", name = "Unternehmenszentrale", category = "Gebäude", stage = 8, stageKey = true,
		price = 12000000, location = "plot", requires = { "truck_2", "delivery_hub" }, group = "hq",
		desc = "Ein Bürohochhaus für dein Management. +50% Verkaufspreis durch bessere Planung.",
		effects = { passive = 800, salePct = 50 },
	},
	{
		id = "helipad", name = "Hubschrauberlandeplatz", category = "Gebäude", stage = 8,
		price = 7200000, location = "plot", requires = { "hq" }, group = "helipad",
		desc = "Prestige pur – lockt viele neugierige Kunden an.",
		effects = { passive = 300, ratePct = 30 },
	},
	{
		id = "branch_1", name = "Filiale Nord", category = "Gebäude", stage = 8,
		price = 9000000, location = "plot", requires = { "hq" }, group = "branch1",
		desc = "Eine zweite Verkaufsstelle auf deinem Gelände.",
		effects = { passive = 1000 },
	},
	{
		id = "employee_7", name = "Geschäftsführer", category = "Mitarbeiter", stage = 8,
		price = 4800000, location = "center", requires = { "hq" }, group = "staff",
		desc = "Leitet die Zentrale (+8% Produktion).",
		effects = { staff = 1 },
	},

	-- STUFE 9 – Doenerimperium ------------------------------------------------
	{
		id = "branch_2", name = "Filiale Süd", category = "Gebäude", stage = 9,
		price = 31500000, location = "plot", requires = { "branch_1" }, group = "branch2",
		desc = "Noch eine Verkaufsstelle – dein Name ist überall.",
		effects = { passive = 2000 },
	},
	{
		id = "mega_factory", name = "Großfabrik", category = "Gebäude", stage = 9,
		price = 54000000, location = "plot", requires = { "branch_2", "employee_7" }, group = "megafactory",
		desc = "Eine riesige Fabrikhalle für das ganze Land.",
		effects = { passive = 4000 },
	},
	{
		id = "empire_monument", name = "Goldenes Döner-Monument", category = "Dekoration", stage = 9, stageKey = true,
		price = 108000000, location = "plot", requires = { "mega_factory", "helipad" }, group = "monument",
		desc = "Das Wahrzeichen deines Imperiums. +100% Verkaufspreis.",
		effects = { passive = 5000, salePct = 100 },
	},
}

-- Stufen-Upgrades (Upgrade-Menue), beliebig oft bis zur Maximalstufe
Config.Upgrades = {
	{
		id = "price", name = "Geheimrezept", icon = "💰", maxLevel = 25, baseCost = 250, growth = 1.5,
		desc = "+10% Verkaufspreis pro Stufe.", requires = { "stand" },
	},
	{
		id = "speed", name = "Schnellere Zubereitung", icon = "⚡", maxLevel = 12, baseCost = 400, growth = 1.7,
		desc = "-6% Zubereitungszeit pro Stufe.", requires = { "stand" },
	},
	{
		id = "marketing", name = "Werbekampagne", icon = "📣", maxLevel = 20, baseCost = 300, growth = 1.6,
		desc = "+10% Kundenandrang pro Stufe.", requires = { "stand" },
	},
	{
		id = "queue", name = "Größerer Wartebereich", icon = "🧍", maxLevel = 3, baseCost = 3000, growth = 4,
		desc = "+1 Kunde gleichzeitig pro Stufe.", requires = { "shop" },
	},
	{
		id = "training", name = "Mitarbeiterschulung", icon = "🎓", maxLevel = 10, baseCost = 1500, growth = 1.75,
		desc = "Mitarbeiter bedienen 8% schneller pro Stufe.", requires = { "employee_1" },
	},
	{
		id = "production", name = "Produktionseffizienz", icon = "🏭", maxLevel = 25, baseCost = 25000, growth = 1.45,
		desc = "+12% passives Einkommen pro Stufe.", requires = { "cold_storage" },
	},
}

-- Leuchtfarbe je Kategorie (Pad-Rand, Menues)
Config.CategoryColors = {
	["Gebäude"] = Color3.fromRGB(255, 150, 30),
	["Maschinen"] = Color3.fromRGB(40, 150, 255),
	["Mitarbeiter"] = Color3.fromRGB(20, 200, 190),
	["Fahrzeuge"] = Color3.fromRGB(170, 80, 255),
	["Dekoration"] = Color3.fromRGB(255, 80, 160),
	["Upgrades"] = Color3.fromRGB(60, 210, 70),
}

-- Symbol je Kaufobjekt (Menues, Pads, Hinweise)
Config.ItemIcons = {
	stand = "🥙", sign_pylon = "💡", second_spit = "🍖", sauce_bar = "🧄", employee_1 = "👨‍🍳",
	shop = "🏪", drinks_fridge = "🥤", seating = "☀️", employee_2 = "👩‍🍳", flower_beds = "🌷", flags = "🚩",
	kitchen = "🍳", fryer = "🍟", veggie_station = "🥗", employee_3 = "👨‍🍳", string_lights = "✨",
	restaurant = "🍽️", parking = "🅿️", drive_thru = "🚗", employee_4 = "👩‍🍳",
	cold_storage = "❄️", meat_line = "🥩", bread_oven = "🫓", employee_5 = "👷",
	factory = "🏭", conveyor = "⚙️", packaging = "📦", warehouse = "🏬", employee_6 = "👷",
	loading_dock = "🏗️", truck_1 = "🚚", truck_2 = "🚛", delivery_hub = "🛵",
	hq = "🏢", helipad = "🚁", branch_1 = "🏪", employee_7 = "🤵",
	branch_2 = "🏪", mega_factory = "🏭", empire_monument = "👑",
}

--[[
	Robux-Produkte
	------------------------------------------------------------------
	id = 0 bedeutet: NOCH NICHT EINGERICHTET. Das Spiel zeigt das Angebot dann als
	"nicht verfuegbar" an und es kann nichts gekauft werden.
	Echte IDs bekommst du erst, nachdem du die Experience veroeffentlicht und im
	Creator Dashboard (create.roblox.com) unter Monetization Game Passes bzw.
	Developer Products angelegt hast. Trage die Zahlen dann hier ein.
]]
Config.GamePasses = {
	{
		key = "GoldenStand", id = 0, name = "Goldener Dönerstand",
		desc = "Goldene Verzierungen an Stand, Laden und Restaurant (rein optisch).",
	},
	{
		key = "PremiumFleet", id = 0, name = "Premium-Fuhrpark",
		desc = "Edles Design für deine Lieferwagen und Roller (rein optisch).",
	},
	{
		key = "TurboGrill", id = 0, name = "Turbo-Grill",
		desc = "Komfort: 15% schnellere Zubereitung. Nicht nötig, um das Spiel zu schaffen.",
	},
}

Config.DevProducts = {
	{
		key = "CashSmall", id = 0, name = "Kleines Geldpaket",
		desc = "Sofort Geld im Wert von ca. 5 Minuten Einnahmen (mind. $500).",
		incomeSeconds = 300, minimum = 500,
	},
	{
		key = "CashLarge", id = 0, name = "Großes Geldpaket",
		desc = "Sofort Geld im Wert von ca. 30 Minuten Einnahmen (mind. $3.000).",
		incomeSeconds = 1800, minimum = 3000,
	},
	{
		key = "Fireworks", id = 0, name = "Feuerwerk",
		desc = "Ein Feuerwerk über deinem Grundstück (rein optisch, wiederholbar).",
	},
}

-------------------------------------------------------------------------------
-- Nachschlagetabellen
-------------------------------------------------------------------------------
Config.ItemsById = {}
for index, item in Config.Items do
	assert(Config.ItemsById[item.id] == nil, "Doppelte Item-ID: " .. item.id)
	item.order = index
	Config.ItemsById[item.id] = item
end
for _, item in Config.Items do
	for _, req in item.requires do
		assert(Config.ItemsById[req], "Unbekannte Voraussetzung " .. req .. " bei " .. item.id)
	end
end

Config.UpgradesById = {}
for _, upgrade in Config.Upgrades do
	Config.UpgradesById[upgrade.id] = upgrade
end

Config.GamePassesByKey = {}
for _, pass in Config.GamePasses do
	Config.GamePassesByKey[pass.key] = pass
end

Config.DevProductsByKey = {}
for _, product in Config.DevProducts do
	Config.DevProductsByKey[product.key] = product
end

-------------------------------------------------------------------------------
-- Hilfsfunktionen
-------------------------------------------------------------------------------
function Config.formatMoney(amount: number): string
	amount = math.floor(amount + 0.5)
	local absolute = math.abs(amount)
	local sign = amount < 0 and "-" or ""
	if absolute >= 1e9 then
		return string.format("%s$%.2fB", sign, absolute / 1e9)
	elseif absolute >= 1e6 then
		return string.format("%s$%.2fM", sign, absolute / 1e6)
	elseif absolute >= 1e4 then
		return string.format("%s$%.1fK", sign, absolute / 1e3)
	end
	-- Tausenderpunkte: 1.234
	local text = tostring(absolute)
	local formatted = text:reverse():gsub("(%d%d%d)", "%1."):reverse()
	if formatted:sub(1, 1) == "." then
		formatted = formatted:sub(2)
	end
	return sign .. "$" .. formatted
end

function Config.upgradeCost(upgradeId: string, level: number): number?
	local upgrade = Config.UpgradesById[upgradeId]
	if not upgrade or level >= upgrade.maxLevel then
		return nil
	end
	return math.floor(upgrade.baseCost * upgrade.growth ^ level)
end

-- Liefert die IDs der fehlenden Voraussetzungen (leere Liste = alles erfuellt)
function Config.missingRequirements(requires: { string }, owned: { [string]: boolean }): { string }
	local missing = {}
	for _, req in requires do
		if not owned[req] then
			table.insert(missing, req)
		end
	end
	return missing
end

function Config.requirementText(missing: { string }): string
	local names = {}
	for _, id in missing do
		local item = Config.ItemsById[id]
		table.insert(names, item and item.name or id)
	end
	return "Benötigt: " .. table.concat(names, ", ")
end

-- Status eines Items fuer die Anzeige: "owned" | "locked" | "available"
function Config.itemStatus(item, owned: { [string]: boolean }): (string, { string })
	if owned[item.id] then
		return "owned", {}
	end
	local missing = Config.missingRequirements(item.requires, owned)
	if #missing > 0 then
		return "locked", missing
	end
	return "available", {}
end

--[[
	Berechnet alle Spielwerte aus dem Spielstand.
	owned    = { [itemId] = true }
	upgrades = { [upgradeId] = level }
	passes   = { [passKey] = true }
	mods     = optionale Zusatzwerte (vom Server berechnet):
	           incomePct    +% auf alle Einnahmen (Level-Bonus, gedeckelt)
	           petMultiplier Pet-Multiplikator (additiv berechnet und gedeckelt in
	                        KebabPetConfig.totalMultiplier), wirkt einmal zusaetzlich
	           counterStaff wie viele Mitarbeiter an der Theke arbeiten sollen
	                        (Rest arbeitet in der Produktion), nil = automatisch
]]
function Config.computeStats(owned: { [string]: boolean }, upgrades: { [string]: number }, passes: { [string]: boolean }?, mods: { [string]: any }?)
	passes = passes or {}
	mods = mods or {}
	local petMultiplier = math.clamp(tonumber(mods.petMultiplier) or 1, 1, 50)
	local incomeMultiplier = (1 + math.clamp(tonumber(mods.incomePct) or 0, 0, Config.MaxIncomeBonusPct) / 100) * petMultiplier
	local tier, stage = 0, 0
	local salePct, ratePct, prepPct, passive, staff = 0, 0, 0, 0, 0

	for id in owned do
		local item = Config.ItemsById[id]
		if item then
			local e = item.effects
			tier = math.max(tier, e.tier or 0)
			salePct += e.salePct or 0
			ratePct += e.ratePct or 0
			prepPct += e.prepPct or 0
			passive += e.passive or 0
			staff += e.staff or 0
			if item.stageKey then
				stage = math.max(stage, item.stage)
			end
		end
	end

	local function level(id: string): number
		return upgrades[id] or 0
	end

	local stats = {
		tier = tier,
		stage = stage,
		staff = staff,
		slots = 0,
		salePrice = 0,
		prepTime = Config.BasePrepTime,
		staffServeTime = Config.BasePrepTime * Config.StaffServeFactor,
		spawnInterval = math.huge,
		orderMultiplier = 1,
		customerCap = 0,
		passivePerSec = 0,
		servingStaff = 0,
		extraStaff = 0,
		estimatedIncome = 0,
		incomeBonusPct = (incomeMultiplier - 1) * 100,
		petMultiplier = petMultiplier,
	}

	local tierInfo = Config.SalesTiers[tier]
	local turbo = passes.TurboGrill and 0.85 or 1
	stats.prepTime = math.max(
		0.6,
		Config.BasePrepTime * (1 - math.min(prepPct, 70) / 100) * (0.94 ^ level("speed")) * turbo
	)
	stats.staffServeTime = stats.prepTime * Config.StaffServeFactor * (0.92 ^ level("training"))

	if tierInfo then
		stats.slots = tierInfo.slots
		stats.salePrice = tierInfo.basePrice * (1 + salePct / 100) * (1 + 0.10 * level("price")) * incomeMultiplier
		local rateMultiplier = (1 + ratePct / 100) * (1 + 0.10 * level("marketing"))
		local rawInterval = Config.BaseSpawnInterval / rateMultiplier
		local minInterval = Config.MinSpawnInterval[tier]
		if rawInterval < minInterval then
			-- Mehr Andrang als NPCs moeglich -> Kunden bestellen fuer mehrere Personen
			stats.orderMultiplier = minInterval / rawInterval
			stats.spawnInterval = minInterval
		else
			stats.spawnInterval = rawInterval
		end
		stats.customerCap = tierInfo.slots + tierInfo.queue + level("queue")
		local wanted = mods.counterStaff
		if type(wanted) ~= "number" then
			wanted = math.huge
		end
		stats.servingStaff = math.clamp(math.floor(math.min(staff, tierInfo.slots, wanted)), 0, tierInfo.slots)
	end
	stats.extraStaff = math.max(0, staff - stats.servingStaff)

	stats.passivePerSec = passive * (1 + 0.12 * level("production")) * (1 + 0.08 * stats.extraStaff) * incomeMultiplier

	-- Geschaetztes Einkommen (nur Anzeige): Kundenstrom begrenzt durch Bedienkapazitaet
	if tierInfo then
		local arrivals = 1 / stats.spawnInterval
		local capacity = stats.servingStaff / stats.staffServeTime
		if stats.servingStaff < stats.slots then
			capacity += 1 / stats.prepTime -- der Spieler selbst bedient einen Schalter
		end
		local sales = math.min(arrivals, capacity)
		stats.estimatedIncome = sales * stats.salePrice * stats.orderMultiplier + stats.passivePerSec
	else
		stats.estimatedIncome = stats.passivePerSec
	end

	return stats
end

-------------------------------------------------------------------------------
-- Erfahrung (XP) und Level
-------------------------------------------------------------------------------
Config.MaxIncomeBonusPct = 20 -- Obergrenze des prozentualen Einnahmen-Bonus (Level)
Config.LevelBonusPct = 1 -- +1% Einnahmen pro Level ab Level 2 ...
Config.MaxLevelBonusPct = 20 -- ... hoechstens +20%
Config.XP = { sale = 1, quizEasy = 15, quizMedium = 25, quizHard = 40 }

-- XP, die man fuer den Schritt von Level L auf L+1 braucht
function Config.xpForLevel(level: number): number
	return 50 + level * 35 + math.floor(level ^ 1.6 * 6)
end

-- Level und Fortschritt aus Gesamt-XP
function Config.levelFromXP(xp: number): (number, number, number)
	local level = 1
	local rest = math.max(0, math.floor(xp))
	while level < 200 do
		local need = Config.xpForLevel(level)
		if rest < need then
			return level, rest, need
		end
		rest -= need
		level += 1
	end
	return level, 0, 1
end

function Config.levelBonusPct(level: number): number
	return math.min(Config.MaxLevelBonusPct, math.max(0, level - 1) * Config.LevelBonusPct)
end

-- Wert eines einzelnen Verkaufs (immer serverseitig verwendet)
function Config.saleValue(stats): number
	return math.max(1, math.floor(stats.salePrice * stats.orderMultiplier + 0.5))
end

-- Naechstes sinnvolles Ziel fuer die Fortschrittsanzeige (guenstigstes verfuegbares Item)
function Config.nextGoal(owned: { [string]: boolean })
	local best = nil
	for _, item in Config.Items do
		if not owned[item.id] and #Config.missingRequirements(item.requires, owned) == 0 then
			if best == nil or item.price < best.price then
				best = item
			end
		end
	end
	return best
end

-- Fortschritt innerhalb der aktuellen Stufe (0..1) fuer die Stufenanzeige
function Config.stageProgress(owned: { [string]: boolean }, stage: number): (number, number)
	local total, have = 0, 0
	local target = math.min(stage + 1, 9)
	for _, item in Config.Items do
		if item.stage == target then
			total += 1
			if owned[item.id] then
				have += 1
			end
		end
	end
	return have, total
end

-------------------------------------------------------------------------------
-- Taeglicher Bonus (KebabDaily): 7-Tage-Reihe
-- money = max(min, Einkommen pro Sekunde x 60 x minutes), auf runde Werte
-------------------------------------------------------------------------------
Config.DailyRewards = {
	{ minutes = 2, min = 150, xp = 20 },
	{ minutes = 3, min = 250, xp = 25 },
	{ minutes = 4, min = 400, xp = 30 },
	{ minutes = 5, min = 600, xp = 40 },
	{ minutes = 6, min = 800, xp = 50 },
	{ minutes = 8, min = 1200, xp = 60 },
	{ minutes = 15, min = 2500, xp = 120 },
}

function Config.dailyReward(day: number, incomePerSec: number): (number, number)
	local entry = Config.DailyRewards[day] or Config.DailyRewards[1]
	local income = if type(incomePerSec) == "number" and incomePerSec == incomePerSec and incomePerSec < math.huge then math.max(0, incomePerSec) else 0
	local money = math.max(entry.min, income * 60 * entry.minutes)
	-- auf zwei fuehrende Stellen runden (12.345 -> 12.000)
	local step = 10 ^ math.max(0, math.floor(math.log10(money)) - 1)
	return math.floor(money / step) * step, entry.xp
end

return Config
