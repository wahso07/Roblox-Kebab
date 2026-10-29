--[[
	KebabLayout  (ModuleScript)
	Ort: ServerScriptService > KebabLayout

	EIN zentrales Koordinatensystem fuer die ganze Welt. Alle anderen Module
	berechnen ihre Positionen aus diesen Werten – es gibt keine verstreuten
	"Zauberzahlen".

	Weltachsen:
	  +X = Osten, -X = Westen, +Z = Norden, -Z = Sueden, Y = Hoehe
	  Die Hauptstrasse verlaeuft entlang der X-Achse (z = 0).
	  Der Kreisverkehr liegt im Ursprung (0, 0, 0).

	Hoehen (Oberkanten, in Studs) – jede Flaeche hat eine EIGENE Hoehe,
	damit sich nichts ueberlagert und nichts flimmert:
	  0.0  Landschaftsboden (Gras)
	  0.2  Rasen der Grundstuecke
	  0.4  Strasse / Einfahrten (Asphalt)
	  0.6  Fahrbahn des Kreisverkehrs
	  0.8  Pflasterflaechen auf den Grundstuecken
	  1.0  Gehwege und Plaetze
	  1.8  Mittelinsel (Gras)

	Grundstueck-Koordinaten (lokal):
	  Ursprung = Mitte der Toreinfahrt auf der Zaunlinie
	  lokale +Z zeigt IN das Grundstueck hinein (weg von der Strasse)
	  lokale  X von -300 bis +300, lokale Z von 0 bis 500
	  Die suedlichen Grundstuecke sind um 180 Grad gedreht – dadurch zeigt
	  JEDES Tor automatisch zur Hauptstrasse.
]]

local Layout = {}

-- Hoehen ---------------------------------------------------------------------
Layout.GROUND_TOP = 0
Layout.LAWN_TOP = 0.2
Layout.ROAD_TOP = 0.4
Layout.RING_TOP = 0.6
Layout.PAVE_TOP = 0.8
Layout.WALK_TOP = 1.0
Layout.ISLAND_TOP = 1.8

-- Strassenquerschnitt (Hauptstrasse entlang X) ---------------------------------
Layout.ROAD_HALF = 24 -- Fahrbahn z = -24 .. 24 (48 breit, 2 Spuren je Richtung)
Layout.WALK_WIDTH = 16 -- Gehweg z = 24 .. 40
Layout.WALK_OUTER = Layout.ROAD_HALF + Layout.WALK_WIDTH -- 40
Layout.LANE_DIVIDER = 12 -- gestrichelte Linie zwischen den zwei Spuren einer Richtung
Layout.OUTER_LANE = 18 -- Mitte der rechten (aeusseren) Spur, dort fahren Lieferwagen

-- Kreisverkehr -----------------------------------------------------------------
Layout.RING_OUTER = 120 -- Aussenkante der Kreisfahrbahn
Layout.ISLAND_RADIUS = 74 -- Mittelinsel inkl. Bordstein
Layout.RING_WALK_OUTER = 136 -- Aussenkante des Ring-Gehwegs

-- Grundstuecke -----------------------------------------------------------------
Layout.PLOT_WIDTH = 600
Layout.PLOT_DEPTH = 500
Layout.PLOT_FRONT = 70 -- Abstand Zaunlinie zur Strassenmitte (z)
Layout.PLOT_CENTER_X = 560 -- Grundstuecke liegen bei x = +-260 .. +-860
Layout.GATE_OPENING = 60 -- lichte Weite der Toreinfahrt
Layout.DRIVE_HALF = 18 -- Einfahrt 36 Studs breit
Layout.DRIVE_END = 440 -- Einfahrt reicht bis lokal z = 440

-- Kartengrenzen (hier beginnen die Berge) -------------------------------------
Layout.INNER_X = 960
Layout.INNER_Z = 680
Layout.GROUND_HALF_X = 1500
Layout.GROUND_HALF_Z = 1250

-- Kaufzentrum: L-foermige Plaetze in den vier Ecken um den Kreisverkehr
-- (lokal fuer den Nordost-Quadranten, wird gespiegelt)
Layout.PLAZA_RECTS = {
	{ x1 = 136, x2 = 220, z1 = 40, z2 = 220 },
	{ x1 = 40, x2 = 136, z1 = 136, z2 = 220 },
}
Layout.SHOP_QUADRANTS = {
	{ sx = 1, sz = 1, category = "Maschinen" },
	{ sx = -1, sz = 1, category = "Mitarbeiter" },
	{ sx = -1, sz = -1, category = "Fahrzeuge" },
	{ sx = 1, sz = -1, category = "Dekoration" },
}

Layout.SPAWN_POSITION = Vector3.new(0, Layout.ISLAND_TOP + 3, -60)

-------------------------------------------------------------------------------
-- Grundstuecke
-------------------------------------------------------------------------------
-- index: 1 = Nordwest, 2 = Nordost, 3 = Suedwest, 4 = Suedost
Layout.PLOTS = {
	{ index = 1, side = 1, cx = -Layout.PLOT_CENTER_X },
	{ index = 2, side = 1, cx = Layout.PLOT_CENTER_X },
	{ index = 3, side = -1, cx = -Layout.PLOT_CENTER_X },
	{ index = 4, side = -1, cx = Layout.PLOT_CENTER_X },
}

-- CFrame des Grundstueck-Ursprungs (Torachse auf der Zaunlinie)
function Layout.plotFrame(index: number): CFrame
	local plot = Layout.PLOTS[index]
	local position = Vector3.new(plot.cx, 0, plot.side * Layout.PLOT_FRONT)
	if plot.side == 1 then
		return CFrame.new(position)
	end
	return CFrame.new(position) * CFrame.Angles(0, math.pi, 0)
end

-- lokale Grundstuecksposition -> Weltposition
function Layout.plotPoint(index: number, x: number, y: number, z: number): Vector3
	return Layout.plotFrame(index):PointToWorldSpace(Vector3.new(x, y, z))
end

-- Gehweg-Linie vor einem Grundstueck (lokal z), dort laufen Kunden entlang
Layout.SIDEWALK_LOCAL_Z = -(Layout.PLOT_FRONT - (Layout.ROAD_HALF + Layout.WALK_WIDTH / 2)) -- -38
Layout.ROAD_EDGE_LOCAL_Z = -(Layout.PLOT_FRONT - Layout.ROAD_HALF) -- -46

-------------------------------------------------------------------------------
-- Bereiche auf jedem Grundstueck (lokale Rechtecke x1..x2, z1..z2)
-- Jede Gruppe hat ihren eigenen Platz -> spaeter geht nie der Platz aus.
-------------------------------------------------------------------------------
Layout.Zones = {
	-- linke Seite (lokal x < 0)
	sales = { x1 = -150, x2 = -60, z1 = 20, z2 = 150 }, -- Stand / Laden / Restaurant
	orderPlaza = { x1 = -60, x2 = -18, z1 = 20, z2 = 150 }, -- Kundenbereich vor der Theke
	signPylon = { x1 = -54, x2 = -42, z1 = 6, z2 = 16 },
	seating = { x1 = -290, x2 = -170, z1 = 20, z2 = 120 },
	kitchen = { x1 = -150, x2 = -60, z1 = 165, z2 = 235 },
	coldstorage = { x1 = -290, x2 = -170, z1 = 140, z2 = 230 },
	production = { x1 = -290, x2 = -60, z1 = 255, z2 = 335 },
	hq = { x1 = -290, x2 = -170, z1 = 355, z2 = 495 },
	helipad = { x1 = -155, x2 = -90, z1 = 355, z2 = 420 },
	branch2 = { x1 = -155, x2 = -50, z1 = 432, z2 = 495 },
	-- rechte Seite (lokal x > 0)
	parking = { x1 = 30, x2 = 150, z1 = 20, z2 = 130 },
	drivethru = { x1 = 165, x2 = 290, z1 = 20, z2 = 130 },
	factory = { x1 = 30, x2 = 190, z1 = 150, z2 = 300 },
	packaging = { x1 = 205, x2 = 290, z1 = 150, z2 = 220 },
	warehouse = { x1 = 205, x2 = 290, z1 = 235, z2 = 320 },
	dock = { x1 = 30, x2 = 130, z1 = 315, z2 = 420 },
	hub = { x1 = 145, x2 = 230, z1 = 335, z2 = 420 },
	branch1 = { x1 = 242, x2 = 292, z1 = 335, z2 = 420 },
	megafactory = { x1 = 52, x2 = 292, z1 = 435, z2 = 495 },
	-- Ende der Einfahrt
	endPlaza = { x1 = -40, x2 = 40, z1 = 440, z2 = 495 },
}

-- Bereich des Fahrwegs (darf von nichts blockiert werden)
Layout.DriveZone = { x1 = -Layout.DRIVE_HALF, x2 = Layout.DRIVE_HALF, z1 = 0, z2 = Layout.DRIVE_END }

-- Welche Zone belegt eine Gebaeudegruppe
Layout.GroupZones = {
	sales = "sales",
	decor_sign = "signPylon",
	seating = "seating",
	kitchen = "kitchen",
	parking = "parking",
	drivethru = "drivethru",
	coldstorage = "coldstorage",
	production = "production",
	factory = "factory",
	packaging = "packaging",
	warehouse = "warehouse",
	dock = "dock",
	hub = "hub",
	hq = "hq",
	helipad = "helipad",
	branch1 = "branch1",
	branch2 = "branch2",
	megafactory = "megafactory",
	monument = "endPlaza",
}

-- Position der Kauf-Pads fuer Items mit location = "plot" (lokal x, z)
-- Ein Pad liegt im Bereich des Gebaeudes, das es baut, aber nie dort,
-- wo zu diesem Zeitpunkt schon etwas steht.
Layout.PadPositions = {
	stand = Vector2.new(-70, 70),
	shop = Vector2.new(-95, 100),
	restaurant = Vector2.new(-130, 135),
	seating = Vector2.new(-230, 70),
	kitchen = Vector2.new(-105, 200),
	parking = Vector2.new(90, 75),
	drive_thru = Vector2.new(228, 75),
	cold_storage = Vector2.new(-230, 185),
	meat_line = Vector2.new(-235, 295),
	bread_oven = Vector2.new(-180, 245),
	factory = Vector2.new(110, 225),
	packaging = Vector2.new(248, 185),
	warehouse = Vector2.new(248, 278),
	loading_dock = Vector2.new(80, 368),
	delivery_hub = Vector2.new(188, 378),
	hq = Vector2.new(-230, 425),
	helipad = Vector2.new(-122, 388),
	branch_1 = Vector2.new(267, 378),
	branch_2 = Vector2.new(-102, 464),
	mega_factory = Vector2.new(160, 465),
	empire_monument = Vector2.new(0, 468),
}

-- Kauf-Felder ohne eigenes Gebaeude (Maschinen, Mitarbeiter, Deko, Fahrzeuge):
-- in den freien Streifen zwischen den Gebaeudezonen, nahe ihrem Geschaeft
for id, p in {
	-- Dönerstand: hinterer Kundenplatz (hinter allen Kundenwegen z <= 115)
	sign_pylon = Vector2.new(-50, 127),
	second_spit = Vector2.new(-37, 127),
	employee_1 = Vector2.new(-24, 127),
	sauce_bar = Vector2.new(-50, 141),
	drinks_fridge = Vector2.new(-24, 141),
	-- Sitzterrasse: Streifen zwischen Terrasse und Laden (x -170 .. -150)
	employee_2 = Vector2.new(-160, 30),
	flower_beds = Vector2.new(-160, 50),
	flags = Vector2.new(-160, 90),
	string_lights = Vector2.new(-160, 110),
	-- Profikueche: Streifen z 150 .. 165
	fryer = Vector2.new(-135, 157.5),
	employee_3 = Vector2.new(-80, 157.5),
	veggie_station = Vector2.new(-65, 157.5),
	-- Drive-In: Streifen x 150 .. 165
	employee_4 = Vector2.new(157.5, 100),
	-- Fleischproduktion: Streifen z 235 .. 255
	employee_5 = Vector2.new(-205, 245),
	-- Doenerfabrik: Streifen z 130 .. 150
	conveyor = Vector2.new(85, 140),
	employee_6 = Vector2.new(135, 140),
	-- Lieferdienst: Streifen x 130 .. 145
	truck_1 = Vector2.new(137.5, 350),
	truck_2 = Vector2.new(137.5, 392),
	-- Doener-Konzern: Streifen x -170 .. -155
	employee_7 = Vector2.new(-162.5, 448),
} do
	Layout.PadPositions[id] = p
end

-- Stationen der Geschaefte (rundes Upgrade-Feld + Anzeige), jeweils neben dem Gebaeude
Layout.StationPositions = {
	stand = Vector2.new(-37, 141),
	terrace = Vector2.new(-160, 70),
	kitchen = Vector2.new(-105, 157.5),
	drive = Vector2.new(157.5, 75),
	production = Vector2.new(-230, 245),
	factory = Vector2.new(110, 140),
	delivery = Vector2.new(137.5, 371),
	empire = Vector2.new(-162.5, 425),
}

-------------------------------------------------------------------------------
-- Verkauf: Theke, Bestellschalter und Warteschlange (lokal)
-------------------------------------------------------------------------------
Layout.COUNTER_FRONT_X = -60 -- Vorderkante aller Verkaufsgebaeude
Layout.SLOT_X = -54 -- hier steht der Kunde beim Bestellen
Layout.SlotZ = {
	[1] = { 70 },
	[2] = { 64, 96 },
	[3] = { 55, 85, 115 },
}
-- Warteplaetze auf dem Kundenplatz (in Reihenfolge)
Layout.QueueSpots = {}
for i = 0, 7 do
	table.insert(Layout.QueueSpots, Vector2.new(-30, 30 + i * 8))
end
Layout.CUSTOMER_IN_X = -10 -- Kunden laufen links auf der Einfahrt hinein
Layout.CUSTOMER_OUT_X = -4 -- und etwas weiter rechts wieder hinaus
Layout.CUSTOMER_SPAWN_OFFSET = 100 -- Abstand des Spawnpunkts auf dem Gehweg

-- Spawnpunkt von Spielern, die ihr Grundstueck schon kennen
Layout.PLOT_SPAWN = Vector3.new(26, 4, 16)

-- Ziel des Tutorial-Pfeils fuer den ersten Bau
Layout.TUTORIAL_PAD = Layout.PadPositions.stand

return Layout
