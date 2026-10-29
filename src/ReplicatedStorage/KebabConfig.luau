--[[
	KebabConfig  (ModuleScript)
	Ort: ReplicatedStorage > KebabConfig

	Gemeinsame Spieldaten fuer Server UND Client:
	  * Entwicklungsstufen, Kaufobjekte (Items) und ihre Rolle im Idle-Tycoon
	    (Geschaeft freischalten, Multiplikator, Manager), Geschaefte (Earners),
	    Reihenfolge der Kauf-Felder, Rebirth und Offline-Einnahmen
	  * Robux-Produkte (IDs muessen im Creator Dashboard erstellt und hier eingetragen werden)
	  * Formeln fuer alle Spielwerte (computeStats) – der Server rechnet damit verbindlich,
	    der Client nur zur Anzeige.

	Wichtig: Der Client darf diese Werte LESEN. Ueber Geld und Kaeufe entscheidet
	ausschliesslich der Server.
]]

local Config = {}

Config.GameName = "Build a Kebab Empire"
Config.DataVersion = 1
Config.StartMoney = 25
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
	[9] = { name = "Dönerimperium", goal = "Bring alle Geschäfte hoch oder mach einen Rebirth" },
}

Config.Categories = { "Gebäude", "Maschinen", "Mitarbeiter", "Fahrzeuge", "Dekoration", "Premium" }

--[[
	Item-Felder:
	  id        eindeutige ID (wird gespeichert – NIE umbenennen!)
	  stage     Entwicklungsstufe, zu der das Item gehoert
	  stageKey  true = Kauf hebt den Spieler auf diese Stufe
	  location  wird unten auf "plot" gesetzt (alle Kauf-Felder liegen auf dem Grundstueck)
	  requires  wird unten geleert – die Reihenfolge bestimmt Config.PurchaseOrder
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
		desc = "Ein Mitarbeiter für die Produktion.",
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
		desc = "Ein Bürohochhaus für dein Management.",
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
		desc = "Leitet die Zentrale.",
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
		desc = "Das Wahrzeichen deines Imperiums.",
		effects = { passive = 5000, salePct = 100 },
	},
}

-------------------------------------------------------------------------------
-- Geschaefte ("Earner") – Idle-Tycoon-Prinzip
-------------------------------------------------------------------------------
--[[
	Jedes Geschaeft verdient in Durchlaeufen (interval Sekunden) Geld:
	  Wert pro Durchlauf = value x Stufe x 2^(Stufe // 25) x Multiplikatoren x Boni
	Jede 25. Stufe verdoppelt den Wert. Eine Stufe kostet costBase x growth^(Stufe-1).
	Ohne Manager startet der Spieler jeden Durchlauf selbst (Taste E an der
	Station), mit Manager laeuft das Geschaeft automatisch.
	Die Zahlen sind mit einer Bot-Simulation abgestimmt (siehe README).
]]
Config.Earners = {
	{ id = "stand", name = "Dönerstand", icon = "🥙", interval = 1, value = 1, costBase = 3, growth = 1.12, color = Color3.fromRGB(255, 120, 60) },
	{ id = "terrace", name = "Sitzterrasse", icon = "☀️", interval = 2, value = 24, costBase = 90, growth = 1.12, color = Color3.fromRGB(255, 200, 40) },
	{ id = "kitchen", name = "Profiküche", icon = "🍳", interval = 3, value = 450, costBase = 2800, growth = 1.12, color = Color3.fromRGB(255, 90, 90) },
	{ id = "drive", name = "Drive-In", icon = "🚗", interval = 4, value = 8000, costBase = 93600, growth = 1.12, color = Color3.fromRGB(80, 170, 255) },
	{ id = "production", name = "Fleischproduktion", icon = "🥩", interval = 6, value = 156000, costBase = 3042000, growth = 1.12, color = Color3.fromRGB(240, 80, 140) },
	{ id = "factory", name = "Dönerfabrik", icon = "🏭", interval = 8, value = 2720000, costBase = 99960000, growth = 1.12, color = Color3.fromRGB(150, 90, 255) },
	{ id = "delivery", name = "Lieferdienst", icon = "🚚", interval = 12, value = 54000000, costBase = 3294000000, growth = 1.12, color = Color3.fromRGB(40, 200, 120) },
	{ id = "empire", name = "Döner-Konzern", icon = "🏢", interval = 16, value = 960000000, costBase = 109800000000, growth = 1.12, color = Color3.fromRGB(255, 215, 40) },
}
Config.EarnerMaxLevel = 500

-- Rolle jedes Kaufobjekts im Idle-System und sein Preis
--   unlock     schaltet ein Geschaeft frei (Stufe 1)
--   manager    das Geschaeft laeuft danach automatisch
--   multiplier Wert des Geschaefts x factor
--   global     alle Geschaefte x factor
Config.ItemRoles = {
	stand = { role = "unlock", earner = "stand", price = 10 },
	sign_pylon = { role = "multiplier", earner = "stand", factor = 2, price = 84 },
	second_spit = { role = "multiplier", earner = "stand", factor = 2, price = 340 },
	employee_1 = { role = "manager", earner = "stand", price = 2300 },
	sauce_bar = { role = "multiplier", earner = "stand", factor = 3, price = 5500 },
	seating = { role = "unlock", earner = "terrace", price = 44000 },
	shop = { role = "multiplier", earner = "stand", factor = 3, price = 58000 },
	drinks_fridge = { role = "multiplier", earner = "stand", factor = 2, price = 400000 },
	employee_2 = { role = "manager", earner = "terrace", price = 940000 },
	flower_beds = { role = "multiplier", earner = "terrace", factor = 2, price = 1.1e6 },
	flags = { role = "multiplier", earner = "terrace", factor = 2, price = 2.2e6 },
	kitchen = { role = "unlock", earner = "kitchen", price = 2.8e6 },
	fryer = { role = "multiplier", earner = "kitchen", factor = 2, price = 3e6 },
	employee_3 = { role = "manager", earner = "kitchen", price = 3.6e6 },
	veggie_station = { role = "multiplier", earner = "kitchen", factor = 3, price = 4.6e6 },
	string_lights = { role = "multiplier", earner = "terrace", factor = 2, price = 7.2e6 },
	restaurant = { role = "multiplier", earner = "stand", factor = 3, price = 8.8e6 },
	drive_thru = { role = "unlock", earner = "drive", price = 1.5e7 },
	parking = { role = "multiplier", earner = "drive", factor = 2, price = 2.8e7 },
	employee_4 = { role = "manager", earner = "drive", price = 3.8e7 },
	cold_storage = { role = "unlock", earner = "production", price = 5.2e7 },
	meat_line = { role = "multiplier", earner = "production", factor = 2, price = 6e7 },
	employee_5 = { role = "manager", earner = "production", price = 7e7 },
	bread_oven = { role = "multiplier", earner = "production", factor = 3, price = 1e8 },
	factory = { role = "unlock", earner = "factory", price = 2.7e8 },
	conveyor = { role = "multiplier", earner = "factory", factor = 3, price = 3.4e8 },
	employee_6 = { role = "manager", earner = "factory", price = 4e8 },
	packaging = { role = "multiplier", earner = "factory", factor = 2, price = 6.5e8 },
	warehouse = { role = "multiplier", earner = "factory", factor = 2, price = 9.4e8 },
	loading_dock = { role = "unlock", earner = "delivery", price = 1.9e9 },
	truck_1 = { role = "manager", earner = "delivery", price = 3.3e9 },
	truck_2 = { role = "multiplier", earner = "delivery", factor = 2, price = 6.6e9 },
	delivery_hub = { role = "multiplier", earner = "delivery", factor = 3, price = 9.2e9 },
	hq = { role = "unlock", earner = "empire", price = 1.4e10 },
	employee_7 = { role = "manager", earner = "empire", price = 2e10 },
	helipad = { role = "multiplier", earner = "empire", factor = 2, price = 2.9e10 },
	branch_1 = { role = "multiplier", earner = "empire", factor = 3, price = 4.1e10 },
	branch_2 = { role = "multiplier", earner = "empire", factor = 3, price = 6.3e10 },
	mega_factory = { role = "multiplier", earner = "empire", factor = 5, price = 1.1e11 },
	empire_monument = { role = "global", factor = 2, price = 2.3e11 },
}

-- Reihenfolge der Kauf-Felder: kaufbar ist immer nur das naechste, die zwei
-- danach sind als gesperrte Vorschau sichtbar (Config.itemStatus)
Config.PurchaseOrder = { "stand", "sign_pylon", "second_spit", "employee_1", "sauce_bar", "seating", "shop", "drinks_fridge", "employee_2", "flower_beds", "flags", "kitchen", "fryer", "employee_3", "veggie_station", "string_lights", "restaurant", "drive_thru", "parking", "employee_4", "cold_storage", "meat_line", "employee_5", "bread_oven", "factory", "conveyor", "employee_6", "packaging", "warehouse", "loading_dock", "truck_1", "truck_2", "delivery_hub", "hq", "employee_7", "helipad", "branch_1", "branch_2", "mega_factory", "empire_monument" }
Config.VisiblePads = 3 -- 1 kaufbares Feld + 2 gesperrte Vorschau-Felder

-- Rebirth: jeder Rebirth verdoppelt den Verdienst aller Geschaefte (x2, x4, x8 ...).
-- Voraussetzung: in diesem Durchgang mit Geschaeften verdient (baseCost x costGrowth^Rebirths).
Config.Rebirth = { multiplier = 2, baseCost = 2e9, costGrowth = 60 }
-- Offline-Einnahmen: Anteil des automatischen Einkommens, hoechstens 4 Stunden
Config.Offline = { rate = 0.5, maxSeconds = 4 * 3600, minSeconds = 60 }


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
for _, item in Config.Items do
	assert(Config.ItemsById[item.id] == nil, "Doppelte Item-ID: " .. item.id)
	Config.ItemsById[item.id] = item
end
-- Idle-System: Rolle, Preis und Reihenfolge kommen aus ItemRoles/PurchaseOrder.
-- Alle Kauf-Felder liegen auf dem eigenen Grundstueck.
local position = {}
for index, id in Config.PurchaseOrder do
	assert(Config.ItemsById[id], "Unbekanntes Item in PurchaseOrder: " .. id)
	position[id] = index
end
for _, item in Config.Items do
	local role = Config.ItemRoles[item.id]
	assert(role and position[item.id], "Item ohne Rolle/Reihenfolge: " .. item.id)
	item.role = role.role
	item.earner = role.earner
	item.factor = role.factor or 1
	item.price = role.price
	item.location = "plot"
	item.requires = {}
	item.order = position[item.id]
end
table.sort(Config.Items, function(a, b)
	return a.order < b.order
end)

Config.EarnersById = {}
for index, earner in Config.Earners do
	earner.order = index
	Config.EarnersById[earner.id] = earner
end
for _, item in Config.Items do
	if item.earner then
		local earner = Config.EarnersById[item.earner]
		assert(earner, "Unbekanntes Geschaeft " .. item.earner .. " bei " .. item.id)
		if item.role == "unlock" then
			earner.unlockItem = item.id
		elseif item.role == "manager" then
			earner.managerItem = item.id
		end
	end
end
for _, earner in Config.Earners do
	assert(earner.unlockItem and earner.managerItem, "Geschaeft ohne Freischaltung/Manager: " .. earner.id)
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
-- Kurzformen fuer grosse Zahlen (wie in Idle-Spielen ueblich)
local SUFFIXES = { "K", "M", "B", "T", "Qa", "Qi", "Sx", "Sp", "Oc", "No", "Dc", "Ud", "Dd", "Td" }

function Config.formatNumber(amount: number): string
	if amount ~= amount then
		return "0"
	end
	local absolute = math.abs(amount)
	local sign = amount < 0 and "-" or ""
	if absolute == math.huge then
		return sign .. "∞"
	end
	if absolute >= 1e4 then
		local tier = math.floor(math.log10(absolute) / 3)
		tier = math.min(tier, #SUFFIXES)
		local scaled = absolute / 10 ^ (tier * 3)
		local text = if scaled >= 100 then string.format("%.0f", scaled) elseif scaled >= 10 then string.format("%.1f", scaled) else string.format("%.2f", scaled)
		return sign .. text .. SUFFIXES[tier]
	end
	absolute = math.floor(absolute + 0.5)
	-- Tausenderpunkte: 1.234
	local text = tostring(absolute)
	local formatted = text:reverse():gsub("(%d%d%d)", "%1."):reverse()
	if formatted:sub(1, 1) == "." then
		formatted = formatted:sub(2)
	end
	return sign .. formatted
end

function Config.formatMoney(amount: number): string
	local text = Config.formatNumber(amount)
	if string.sub(text, 1, 1) == "-" then
		return "-$" .. string.sub(text, 2)
	end
	return "$" .. text
end

-------------------------------------------------------------------------------
-- Geschaefte: Werte und Preise
-------------------------------------------------------------------------------
-- Faktor der Stufe: Stufe x 2^(Stufe // 25)
function Config.levelFactor(level: number): number
	if level <= 0 then
		return 0
	end
	return level * 2 ^ (level // 25)
end

-- Preis der naechsten Stufe (von level auf level + 1); nil = Maximalstufe
function Config.earnerLevelCost(earnerId: string, level: number): number?
	local earner = Config.EarnersById[earnerId]
	if not earner or level < 1 or level >= Config.EarnerMaxLevel then
		return nil
	end
	return earner.costBase * earner.growth ^ (level - 1)
end

-- Gesamtpreis fuer count Stufen ab level
function Config.earnerLevelsCost(earnerId: string, level: number, count: number): number?
	local total = 0
	for i = 0, count - 1 do
		local cost = Config.earnerLevelCost(earnerId, level + i)
		if not cost then
			return nil
		end
		total += cost
	end
	return total
end

-- Multiplikator eines Geschaefts aus den gekauften Objekten (ohne Boni)
function Config.earnerItemMultiplier(earnerId: string, owned: { [string]: boolean }): number
	local multiplier = 1
	for id in owned do
		local item = Config.ItemsById[id]
		if item and ((item.role == "multiplier" and item.earner == earnerId) or item.role == "global") then
			multiplier *= item.factor
		end
	end
	return multiplier
end

-- Kurzer Wirkungstext eines Kaufobjekts (Schild ueber dem Feld, Hinweise)
function Config.itemRoleText(item): string
	local earner = item.earner and Config.EarnersById[item.earner]
	if item.role == "unlock" and earner then
		return "Neues Geschäft: " .. earner.icon .. " " .. earner.name
	elseif item.role == "manager" and earner then
		return "🤵 Manager: " .. earner.name .. " läuft automatisch"
	elseif item.role == "multiplier" and earner then
		return string.format("×%d Verdienst %s", item.factor, earner.name)
	elseif item.role == "global" then
		return string.format("×%d alle Geschäfte", item.factor)
	end
	return item.desc or ""
end

-- Kurzform fuer knappe Anzeigen (z. B. "Naechster Kauf" im HUD)
function Config.itemRoleShort(item): string
	local earner = item.earner and Config.EarnersById[item.earner]
	if item.role == "unlock" and earner then
		return "🆕 Geschäft"
	elseif item.role == "manager" and earner then
		return "🤵 Automatik " .. earner.icon
	elseif item.role == "multiplier" and earner then
		return string.format("×%d %s", item.factor, earner.icon)
	elseif item.role == "global" then
		return string.format("×%d alles", item.factor)
	end
	return ""
end

-- Multiplikator nach so vielen Rebirths (x2 je Rebirth)
function Config.rebirthMultiplier(rebirths: number?): number
	local n = math.max(0, math.floor(tonumber(rebirths) or 0))
	return Config.Rebirth.multiplier ^ n
end

-- So viel muss man im aktuellen Durchgang verdienen, um den naechsten Rebirth zu machen
function Config.rebirthCost(rebirths: number?): number
	local n = math.max(0, math.floor(tonumber(rebirths) or 0))
	return Config.Rebirth.baseCost * Config.Rebirth.costGrowth ^ n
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

--[[
	Status eines Kaufobjekts – streng der Reihe nach:
	  "owned"      schon gekauft (kann nie ein zweites Mal gekauft werden)
	  "available"  das NAECHSTE Objekt der Kaufreihenfolge – nur das ist kaufbar
	  "preview"    eines der folgenden (Config.VisiblePads - 1) Objekte: als graues,
	               gesperrtes Feld sichtbar, damit man sieht, was als Naechstes kommt
	  "locked"     spaeter; noch nicht sichtbar
	missing = noch offene Objekte davor (das erste davon muss zuerst gekauft werden)
]]
function Config.itemStatus(item, owned: { [string]: boolean }): (string, { string })
	if owned[item.id] then
		return "owned", {}
	end
	local before = {}
	local open = 0
	for _, other in Config.Items do
		if other == item then
			break
		end
		if not owned[other.id] then
			open += 1
			table.insert(before, other.id)
		end
	end
	if open >= Config.VisiblePads then
		return "locked", { before[1] }
	elseif open > 0 then
		return "preview", { before[1] }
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
		if Config.itemStatus(item, owned) == "available" then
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
