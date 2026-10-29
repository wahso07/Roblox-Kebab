--[[
	KebabWorld  (ModuleScript)
	Ort: ServerScriptService > KebabWorld

	Erzeugt die komplette Spielwelt per Script:
	  Boden, Hauptstrasse mit Markierungen, Kreisverkehr (echter Ring),
	  Brunnen, Gehwege, Kaufzentrum, vier Grundstuecke mit Zaun, Tor und
	  Einfahrt, Strassendeko (Laternen, Baenke, Muelleimer, Beete),
	  Baeume, Huegel, geschlossener Bergring (Terrain) mit Tunneln, Licht.

	Die Welt wird nur EINMAL gebaut. Existiert workspace.KebabWorld schon,
	wird nichts doppelt erzeugt.
]]

local Lighting = game:GetService("Lighting")
local Workspace = game:GetService("Workspace")

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Layout = require(script.Parent:WaitForChild("KebabLayout"))
local Config = require(ReplicatedStorage:WaitForChild("KebabConfig"))
local PetConfig = require(ReplicatedStorage:WaitForChild("KebabPetConfig"))
local PetModels = require(ReplicatedStorage:WaitForChild("KebabPetModels"))
local Parts = require(script.Parent:WaitForChild("KebabParts"))

local C = Parts.Colors
local World = {}

local SEED = 20240611 -- fester Seed: die Welt sieht bei jedem Start gleich aus

-------------------------------------------------------------------------------
-- Hilfen fuer Sperrflaechen (hier duerfen keine Baeume/Huegel stehen)
-------------------------------------------------------------------------------
local blockedRects = {} -- { x1, x2, z1, z2 } in Weltkoordinaten

local function block(x1: number, x2: number, z1: number, z2: number)
	table.insert(blockedRects, { math.min(x1, x2), math.max(x1, x2), math.min(z1, z2), math.max(z1, z2) })
end

local function isFree(x: number, z: number, radius: number): boolean
	if math.sqrt(x * x + z * z) < Layout.RING_WALK_OUTER + 20 + radius then
		return false
	end
	for _, r in blockedRects do
		if x + radius > r[1] and x - radius < r[2] and z + radius > r[3] and z - radius < r[4] then
			return false
		end
	end
	return true
end

-------------------------------------------------------------------------------
-- Licht und Atmosphaere
-------------------------------------------------------------------------------
local function buildLighting()
	Lighting.ClockTime = 14
	Lighting.Brightness = 2.6
	Lighting.Ambient = Color3.fromRGB(110, 108, 125)
	Lighting.OutdoorAmbient = Color3.fromRGB(165, 160, 178)
	Lighting.EnvironmentDiffuseScale = 0.6
	Lighting.EnvironmentSpecularScale = 0.4
	Lighting.GlobalShadows = true

	if not Lighting:FindFirstChildOfClass("Atmosphere") then
		local atmosphere = Instance.new("Atmosphere")
		-- klare Luft: Farben bleiben kraeftig, Berge leicht blau
		atmosphere.Density = 0.22
		atmosphere.Offset = 0.15
		atmosphere.Color = Color3.fromRGB(190, 225, 255)
		atmosphere.Decay = Color3.fromRGB(120, 160, 220)
		atmosphere.Glare = 0.25
		atmosphere.Haze = 0.6
		atmosphere.Parent = Lighting
	end
	if not Lighting:FindFirstChildOfClass("Sky") then
		local sky = Instance.new("Sky")
		sky.SunAngularSize = 14
		sky.Parent = Lighting
	end
	if not Lighting:FindFirstChild("KebabColor") then
		local color = Instance.new("ColorCorrectionEffect")
		color.Name = "KebabColor"
		-- kraeftige, bunte Cartoon-Farben
		color.Saturation = 0.28
		color.Contrast = 0.1
		color.Brightness = 0.02
		color.TintColor = Color3.fromRGB(255, 250, 242)
		color.Parent = Lighting
	end
	if not Lighting:FindFirstChild("KebabBloom") then
		local bloom = Instance.new("BloomEffect")
		bloom.Name = "KebabBloom"
		bloom.Intensity = 0.5
		bloom.Size = 22
		bloom.Threshold = 1.4
		bloom.Parent = Lighting
	end
end

-------------------------------------------------------------------------------
-- Boden
-------------------------------------------------------------------------------
local function buildGround(root: Instance)
	local folder = Parts.folder(root, "Ground")
	local hx, hz = Layout.GROUND_HALF_X, Layout.GROUND_HALF_Z
	-- vier gleich grosse Kacheln, die exakt aneinanderstossen (Parts duerfen max. 2048 lang sein)
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			Parts.slab(folder, "Landscape", CFrame.new(), 0, sx * hx, 0, sz * hz, Layout.GROUND_TOP, 12, C.Grass, Enum.Material.Grass)
		end
	end
end

-------------------------------------------------------------------------------
-- Strassen
-------------------------------------------------------------------------------
local function marking(parent: Instance, cf: CFrame, sx: number, sz: number, color: Color3, top: number)
	-- Markierung steckt leicht in der Fahrbahn und ragt 0.1 heraus -> kein Flimmern
	local position = cf.Position
	return Parts.block(parent, "Marking", CFrame.new(position.X, top - 0.1, position.Z) * cf.Rotation, Vector3.new(sx, 0.2, sz), color, nil, { CanCollide = false, CastShadow = false })
end

-- Eine gerade Strasse in Richtung "dir" (1/-1) entlang der Achse "axis" ("x" oder "z")
local function buildRoadArm(roads: Instance, axis: string, dir: number, startDist: number, endDist: number, driveways: { number })
	local half = Layout.ROAD_HALF
	local walkOuter = Layout.WALK_OUTER
	local top = Layout.ROAD_TOP
	local function rect(a1: number, a2: number, b1: number, b2: number): (number, number, number, number)
		-- a = Laengsachse, b = Querachse
		if axis == "x" then
			return dir * a1, dir * a2, b1, b2
		end
		return b1, b2, dir * a1, dir * a2
	end
	local function frameAt(a: number, b: number): CFrame
		if axis == "x" then
			return CFrame.new(dir * a, 0, b)
		end
		return CFrame.new(b, 0, dir * a) * CFrame.Angles(0, math.pi / 2, 0)
	end

	local arm = Parts.folder(roads, (axis == "x" and (dir > 0 and "East" or "West") or (dir > 0 and "North" or "South")) .. "Road")

	-- Fahrbahn
	local x1, x2, z1, z2 = rect(startDist, endDist, -half, half)
	Parts.slab(arm, "Asphalt", CFrame.new(), x1, x2, z1, z2, top, 2, C.Asphalt, Enum.Material.Asphalt)

	-- Markierungen: doppelte gelbe Mittellinie, weisse gestrichelte Spurlinien, weisse Randlinien
	local length = endDist - startDist
	local mid = (startDist + endDist) / 2
	for _, b in { -0.7, 0.7 } do
		marking(arm, frameAt(mid, b), length, 0.5, C.Yellow, top + 0.1)
	end
	local dash = 8
	local period = 24
	local a = startDist + 10
	while a + dash < endDist - 4 do
		for _, b in { -Layout.LANE_DIVIDER, Layout.LANE_DIVIDER } do
			marking(arm, frameAt(a + dash / 2, b), dash, 0.45, C.White, top + 0.1)
		end
		a += period
	end
	-- Randlinien, an den Einfahrten unterbrochen
	local cuts = {}
	for _, center in driveways do
		table.insert(cuts, { center - Layout.DRIVE_HALF - 2, center + Layout.DRIVE_HALF + 2 })
	end
	table.sort(cuts, function(p, q)
		return p[1] < q[1]
	end)
	for _, b in { -(half - 1.2), half - 1.2 } do
		local segStart = startDist + 4
		local pieces = {}
		for _, cut in cuts do
			table.insert(pieces, { segStart, cut[1] })
			segStart = cut[2]
		end
		table.insert(pieces, { segStart, endDist - 2 })
		for _, piece in pieces do
			if piece[2] - piece[1] > 1 then
				marking(arm, frameAt((piece[1] + piece[2]) / 2, b), piece[2] - piece[1], 0.45, C.White, top + 0.1)
			end
		end
	end
	-- Zebrastreifen kurz vor dem Kreisverkehr
	for i = -4, 4 do
		marking(arm, frameAt(startDist + 18, i * 5), 7, 2.6, C.White, top + 0.1)
	end

	-- Gehwege beidseitig (an Einfahrten unterbrochen), mit Bordstein
	for _, side in { -1, 1 } do
		local segStart = startDist
		local pieces = {}
		for _, center in driveways do
			table.insert(pieces, { segStart, center - Layout.DRIVE_HALF })
			segStart = center + Layout.DRIVE_HALF
		end
		table.insert(pieces, { segStart, axis == "x" and Layout.INNER_X or Layout.INNER_Z })
		for index, piece in pieces do
			local p1, p2 = piece[1], piece[2]
			if index == 1 then
				-- Anschluss an den runden Ring-Gehweg: gestufte Streifen folgen dem Kreis
				local strips = 4
				local stripWidth = (walkOuter - half) / strips
				for s = 0, strips - 1 do
					local bIn = half + s * stripWidth
					local aStart = math.sqrt(Layout.RING_OUTER ^ 2 - bIn ^ 2) + 0.2
					local ax1, ax2, bz1, bz2 = rect(aStart, p1 + 24, side * bIn, side * (bIn + stripWidth))
					Parts.slab(arm, "Sidewalk", CFrame.new(), ax1, ax2, bz1, bz2, Layout.WALK_TOP, 1.6, C.Sidewalk)
				end
				p1 = p1 + 20
			end
			if p2 - p1 > 1 then
				local wx1, wx2, wz1, wz2 = rect(p1, p2, side * (half + 1), side * walkOuter)
				Parts.slab(arm, "Sidewalk", CFrame.new(), wx1, wx2, wz1, wz2, Layout.WALK_TOP, 1.6, C.Sidewalk)
				local cx1, cx2, cz1, cz2 = rect(p1, p2, side * half, side * (half + 1))
				Parts.slab(arm, "Curb", CFrame.new(), cx1, cx2, cz1, cz2, Layout.WALK_TOP + 0.05, 1.6, C.Curb)
			end
		end
	end
	return arm
end

local function buildRoads(root: Instance)
	local roads = Parts.folder(root, "Roads")
	local startDist = Layout.RING_OUTER - 6
	local eastWestEnd = Layout.INNER_X + 70
	local northSouthEnd = Layout.INNER_Z + 70
	-- Einfahrten der Grundstuecke liegen an der Ost-/West-Strasse
	local drive = Layout.PLOT_CENTER_X
	buildRoadArm(roads, "x", 1, startDist, eastWestEnd, { drive })
	buildRoadArm(roads, "x", -1, startDist, eastWestEnd, { drive })
	buildRoadArm(roads, "z", 1, startDist, northSouthEnd, {})
	buildRoadArm(roads, "z", -1, startDist, northSouthEnd, {})

	-- Sperrflaechen fuer Baeume: Strassen + Gehwege + Gruenstreifen
	block(-eastWestEnd, eastWestEnd, -Layout.WALK_OUTER - 6, Layout.WALK_OUTER + 6)
	block(-Layout.WALK_OUTER - 6, Layout.WALK_OUTER + 6, -northSouthEnd, northSouthEnd)
end

-------------------------------------------------------------------------------
-- Kreisverkehr und Brunnen
-------------------------------------------------------------------------------
local function buildRoundabout(root: Instance)
	local folder = Parts.folder(root, "Roundabout")
	local center = Vector3.new(0, 0, 0)

	-- Fahrbahn: flache Asphaltscheibe auf Strassenniveau. Die Mittelinsel liegt
	-- darauf -> befahrbar ist nur der Ring zwischen Insel und Aussenkante.
	Parts.cylinderV(folder, "RingRoad", CFrame.new(0, Layout.RING_TOP - 1, 0), 2, Layout.RING_OUTER * 2, C.Asphalt, Enum.Material.Asphalt)

	-- Gestrichelte Spurtrennung im Ring
	local laneRadius = (Layout.ISLAND_RADIUS + Layout.RING_OUTER) / 2
	local dashes = 44
	for i = 0, dashes - 1 do
		local angle = (i + 0.5) * 2 * math.pi / dashes
		local position = Vector3.new(math.cos(angle) * laneRadius, 0, math.sin(angle) * laneRadius)
		local cf = CFrame.new(position) * CFrame.Angles(0, -angle, 0)
		marking(folder, cf, 0.45, 5, C.White, Layout.RING_TOP + 0.1)
	end

	-- Ring-Gehweg aussen, mit Oeffnungen fuer die vier Strassen
	local half = Layout.ROAD_HALF
	Parts.ring(folder, "RingSidewalk", center, Layout.RING_OUTER, Layout.RING_WALK_OUTER, Layout.WALK_TOP - 1.6, Layout.WALK_TOP, 96, C.Sidewalk, nil, function(angle)
		-- Segment weglassen, wenn eine seiner Ecken in einer Fahrbahn liegt
		local step = 2 * math.pi / 96
		for _, a in { angle - step / 2, angle + step / 2 } do
			for _, r in { Layout.RING_OUTER, Layout.RING_WALK_OUTER } do
				local x, z = math.cos(a) * r, math.sin(a) * r
				if math.abs(z) < half + 0.5 or math.abs(x) < half + 0.5 then
					return true
				end
			end
		end
		return false
	end)

	-- Mittelinsel: Bordsteinring + erhoehte Grasflaeche
	Parts.ring(folder, "IslandCurb", center, Layout.ISLAND_RADIUS - 2.5, Layout.ISLAND_RADIUS, Layout.RING_TOP - 0.2, Layout.ISLAND_TOP + 0.4, 72, C.Curb)
	Parts.cylinderV(folder, "IslandGrass", CFrame.new(0, Layout.ISLAND_TOP - 0.7, 0), 1.4, (Layout.ISLAND_RADIUS - 2) * 2, C.Lawn, Enum.Material.Grass)

	-- Gepflasterter Weg rund um den Brunnen
	Parts.cylinderV(folder, "FountainPlaza", CFrame.new(0, Layout.ISLAND_TOP + 0.1, 0), 0.4, 84, C.Pavement, Enum.Material.Cobblestone)

	-- Deko auf der Insel: Beete, Laternen, Baenke mit Blick zum Brunnen
	local rng = Random.new(SEED + 1)
	for i = 0, 7 do
		local angle = (i + 0.5) * math.pi / 4
		local r = 56
		local position = Vector3.new(math.cos(angle) * r, Layout.ISLAND_TOP, math.sin(angle) * r)
		local cf = CFrame.lookAt(position, Vector3.new(0, Layout.ISLAND_TOP, 0))
		Parts.flowerBed(folder, cf, 12, 4, rng)
	end
	for i = 0, 3 do
		local angle = i * math.pi / 2 + math.pi / 4
		local position = Vector3.new(math.cos(angle) * 46, Layout.ISLAND_TOP, math.sin(angle) * 46)
		Parts.lamp(folder, position, -position.Unit, true)
	end
	for i = 0, 3 do
		local angle = i * math.pi / 2
		-- Norden (i = 1) bleibt frei: dort steht der Quiz-Stand
		if i ~= 1 then
			local position = Vector3.new(math.cos(angle) * 47, Layout.ISLAND_TOP, math.sin(angle) * 47)
			Parts.bench(folder, position, Vector3.new(-math.cos(angle), 0, -math.sin(angle)))
		end
	end
end

-------------------------------------------------------------------------------
-- Pet-Staende und Quiz-Stand rund um den Brunnen (auf der Mittelinsel)
-------------------------------------------------------------------------------
Layout.PET_STALL_RADIUS = 60
Layout.QUIZ_RADIUS = 62

local function stallFrame(angleDeg: number, radius: number): CFrame
	local a = math.rad(angleDeg)
	local position = Vector3.new(math.cos(a) * radius, Layout.ISLAND_TOP, math.sin(a) * radius)
	-- Vorderseite (LookVector) zeigt zum Brunnen
	return CFrame.lookAt(position, Vector3.new(0, Layout.ISLAND_TOP, 0))
end

-- Infotafel einer Ei-Station: Name, Preis, Freischaltung, 5 Pets mit Chance und Multiplikator
local function eggBoard(parent: Instance, cf: CFrame, egg, theme)
	local board = Parts.block(parent, "InfoBoard", cf, Vector3.new(13, 6.5, 0.5), theme.board, theme.boardMaterial)
	for _, face in { Enum.NormalId.Front, Enum.NormalId.Back } do
		local gui = Instance.new("SurfaceGui")
		gui.Name = face == Enum.NormalId.Front and "BoardGui" or "BoardGuiBack"
		gui.Face = face
		gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		gui.PixelsPerStud = 30
		gui.LightInfluence = 0
		gui.MaxDistance = 160
		gui.Parent = board
		local layout = Instance.new("UIListLayout")
		layout.SortOrder = Enum.SortOrder.LayoutOrder
		layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
		layout.Parent = gui
		local function line(order: number, text: string, height: number, color: Color3, font: Enum.Font?)
			local label = Instance.new("TextLabel")
			label.Name = "Line" .. order
			label.LayoutOrder = order
			label.Size = UDim2.new(0.94, 0, height, 0)
			label.BackgroundTransparency = 1
			label.Text = text
			label.TextScaled = true
			label.Font = font or Enum.Font.GothamBold
			label.TextColor3 = color
			label.TextStrokeTransparency = 0.5
			label.Parent = gui
			return label
		end
		line(1, "🥚 " .. string.upper(egg.name) .. "  ·  " .. egg.subtitle, 0.17, theme.title, Enum.Font.FredokaOne)
		line(2, string.format("%s  ·  ab Stufe %d", Config.formatMoney(egg.price), egg.requiresStage), 0.11, Color3.fromRGB(255, 235, 140))
		for i, petId in egg.pets do
			local pet = PetConfig.PetsById[petId]
			local rarity = PetConfig.Rarities[pet.rarity]
			line(2 + i, string.format("%s  %s  ·  %s  ·  %s", rarity.name, pet.name, PetConfig.chanceText(petId), PetConfig.multiplierText(pet.multiplier)), 0.12, rarity.color)
		end
		line(9, "Drop-Chancen sind fest und werden vom Server gezogen.", 0.08, Color3.fromRGB(220, 220, 230), Enum.Font.Gotham)
	end
	return board
end

-- Stil je Ei: Plattform, Saeulen, Dekoration
local EGG_THEMES = {
	basic = {
		floor = Color3.fromRGB(170, 125, 80), floorMaterial = Enum.Material.WoodPlanks,
		trim = Color3.fromRGB(110, 200, 90), pillar = Color3.fromRGB(250, 248, 240), pillarMaterial = Enum.Material.Wood,
		board = Color3.fromRGB(60, 120, 60), title = Color3.fromRGB(255, 255, 255), light = Color3.fromRGB(255, 240, 200),
	},
	premium = {
		floor = Color3.fromRGB(235, 235, 245), floorMaterial = Enum.Material.Marble,
		trim = Color3.fromRGB(255, 200, 60), pillar = Color3.fromRGB(50, 105, 210), pillarMaterial = Enum.Material.SmoothPlastic,
		board = Color3.fromRGB(30, 60, 140), title = Color3.fromRGB(255, 215, 90), light = Color3.fromRGB(160, 200, 255),
	},
	elite = {
		floor = Color3.fromRGB(60, 40, 90), floorMaterial = Enum.Material.Slate,
		trim = Color3.fromRGB(120, 240, 255), pillar = Color3.fromRGB(150, 80, 230), pillarMaterial = Enum.Material.Glass,
		board = Color3.fromRGB(40, 25, 70), title = Color3.fromRGB(150, 240, 255), light = Color3.fromRGB(190, 120, 255),
	},
	legendary = {
		floor = Color3.fromRGB(28, 24, 34), floorMaterial = Enum.Material.Basalt,
		trim = Color3.fromRGB(255, 200, 50), pillar = Color3.fromRGB(255, 200, 50), pillarMaterial = Enum.Material.Metal,
		board = Color3.fromRGB(20, 16, 26), title = Color3.fromRGB(255, 210, 70), light = Color3.fromRGB(255, 210, 120),
	},
}

local function buildEggStations(root: Instance)
	local folder = Parts.folder(root, "PetPlaza")
	for _, egg in PetConfig.Eggs do
		local theme = EGG_THEMES[egg.id]
		local f = stallFrame(egg.angle, Layout.PET_STALL_RADIUS)
		local m = Parts.model(folder, "EggStation_" .. egg.id)
		m:SetAttribute("EggId", egg.id)
		-- runde Plattform mit leuchtendem Rand
		Parts.cylinderV(m, "Platform", f * CFrame.new(0, 0.3, 0), 0.6, 14, theme.floor, theme.floorMaterial)
		Parts.cylinderV(m, "PlatformTrim", f * CFrame.new(0, 0.35, 0), 0.5, 14.6, theme.trim, Enum.Material.Neon, { CanCollide = false })
		-- Sockel mit Ei (schwebt und dreht sich per KebabWorldFX)
		local pedestal = Parts.cylinderV(m, "Pedestal", f * CFrame.new(0, 1.8, 0), 2.4, 5, theme.pillar, theme.pillarMaterial)
		Parts.cylinderV(m, "PedestalTop", f * CFrame.new(0, 3.1, 0), 0.25, 5.6, theme.trim, Enum.Material.Neon, { CanCollide = false })
		local eggModel = PetModels.buildEgg(egg.id, 1.5)
		if eggModel then
			local baseCf = f * CFrame.new(0, 3.6, 0)
			eggModel.Name = "DisplayEgg"
			eggModel:PivotTo(baseCf)
			eggModel:SetAttribute("BaseCFrame", baseCf)
			eggModel:AddTag("KebabEggDisplay")
			for _, x in eggModel:GetDescendants() do
				if x:IsA("BasePart") then
					x.CanCollide = false
					x.CanQuery = false
				end
			end
			eggModel.Parent = m
		end
		local glow = Parts.block(m, "EggLight", f * CFrame.new(0, 3.3, 0), Vector3.new(1, 0.2, 1), theme.light, Enum.Material.Neon, { CanCollide = false, Transparency = 1 })
		Parts.light(glow, theme.light, 18, egg.id == "legendary" and 2.5 or 1.5)
		local sparkle = Instance.new("ParticleEmitter")
		sparkle.Name = "EggSparkles"
		sparkle.Rate = egg.order * 3
		sparkle.Lifetime = NumberRange.new(1, 2)
		sparkle.Speed = NumberRange.new(1, 3)
		sparkle.SpreadAngle = Vector2.new(180, 180)
		sparkle.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.4), NumberSequenceKeypoint.new(1, 0) })
		sparkle.Color = ColorSequence.new(theme.trim)
		sparkle.LightEmission = 0.8
		sparkle.Parent = glow

		-- Anzeige ueber dem Ei (wird pro Spieler vom Client gefuellt: Preis / gesperrt)
		local info = Instance.new("BillboardGui")
		info.Name = "EggInfo"
		info.Size = UDim2.fromScale(9, 2.6)
		info.StudsOffset = Vector3.new(0, 13.5, 0)
		info.MaxDistance = 90
		info.LightInfluence = 0
		info.Parent = pedestal
		local title = Instance.new("TextLabel")
		title.Name = "Title"
		title.Size = UDim2.fromScale(1, 0.55)
		title.BackgroundTransparency = 1
		title.Font = Enum.Font.FredokaOne
		title.TextScaled = true
		title.TextColor3 = theme.title
		title.TextStrokeTransparency = 0.2
		title.Text = egg.name
		title.Parent = info
		local status = Instance.new("TextLabel")
		status.Name = "Status"
		status.Position = UDim2.fromScale(0, 0.55)
		status.Size = UDim2.fromScale(1, 0.45)
		status.BackgroundTransparency = 1
		status.Font = Enum.Font.GothamBold
		status.TextScaled = true
		status.TextColor3 = Color3.fromRGB(255, 225, 90)
		status.TextStrokeTransparency = 0.3
		status.Text = string.format("%s · ab Stufe %d", Config.formatMoney(egg.price), egg.requiresStage)
		status.Parent = info

		-- Interaktion: oeffnet das Hatching-Menue fuer dieses Ei
		local prompt = Instance.new("ProximityPrompt")
		prompt.Name = "EggPrompt"
		prompt.ActionText = "Ei ansehen & öffnen"
		prompt.ObjectText = egg.name
		prompt.KeyboardKeyCode = Enum.KeyCode.E
		prompt.MaxActivationDistance = 12
		prompt.RequiresLineOfSight = false
		prompt:SetAttribute("OpenEgg", egg.id)
		prompt.Parent = pedestal

		-- Vorschau der 5 Pets im Halbkreis vor dem Ei, mit Chance darueber
		for i, petId in egg.pets do
			local angle = math.rad(-64 + (i - 1) * 32)
			local local_ = CFrame.new(math.sin(angle) * 5.4, 0, -math.cos(angle) * 5.4)
			local spotCf = f * local_
			local rarity = PetConfig.Rarities[PetConfig.PetsById[petId].rarity]
			local stand = Parts.cylinderV(m, "PreviewStand", spotCf * CFrame.new(0, 0.9, 0), 0.6, 2.4, theme.pillar, theme.pillarMaterial)
			Parts.cylinderV(m, "PreviewRing", spotCf * CFrame.new(0, 1.22, 0), 0.06, 2.5, rarity.color, Enum.Material.Neon, { CanCollide = false })
			local preview = PetModels.build(petId, { effects = false })
			if preview then
				local scale = 0.7
				preview:ScaleTo(scale)
				local baseCf = CFrame.lookAt((spotCf * CFrame.new(0, 1.25, 0)).Position, (f * CFrame.new(0, 1.25, -20)).Position)
				preview.Name = "Preview_" .. petId
				preview:PivotTo(baseCf)
				preview:SetAttribute("BaseCFrame", baseCf)
				preview:AddTag("KebabPetDisplay")
				preview.Parent = m
			end
			local chance = Instance.new("BillboardGui")
			chance.Name = "Chance"
			chance.Size = UDim2.fromScale(3.4, 1.1)
			chance.StudsOffset = Vector3.new(0, 3.6, 0)
			chance.MaxDistance = 40
			chance.LightInfluence = 0
			chance.Parent = stand
			local text = Instance.new("TextLabel")
			text.Size = UDim2.fromScale(1, 1)
			text.BackgroundTransparency = 1
			text.Font = Enum.Font.GothamBold
			text.TextScaled = true
			text.TextColor3 = rarity.color
			text.TextStrokeTransparency = 0.2
			text.Text = PetConfig.chanceText(petId) .. "  " .. PetConfig.multiplierText(PetConfig.PetsById[petId].multiplier)
			text.Parent = chance
		end

		-- Infotafel hinter dem Ei auf zwei Pfosten
		for _, x in { -6, 6 } do
			Parts.block(m, "BoardPost", f * CFrame.new(x, 7.2, 4.6), Vector3.new(0.6, 13.2, 0.6), theme.pillar, theme.pillarMaterial)
		end
		eggBoard(m, f * CFrame.new(0, 10.8, 4.6), egg, theme)

		-- Dekoration passend zum Preisniveau
		if egg.id == "basic" then
			for _, x in { -6.5, 6.5 } do
				local potCf = f * CFrame.new(x, 0.6, 1.5)
				Parts.column(m, "Pot", potCf, 0, 0, 0, 1.4, 1.8, Color3.fromRGB(176, 88, 62), Enum.Material.Brick)
				Parts.ball(m, "Flowers", (potCf * CFrame.new(0, 1.9, 0)).Position, 1.9, Color3.fromRGB(240, 120, 160), Enum.Material.Grass)
			end
		elseif egg.id == "premium" then
			for _, x in { -6.5, 6.5 } do
				local cf = f * CFrame.new(x, 0.6, 1.2)
				Parts.column(m, "Column", cf, 0, 0, 0, 6, 1.2, theme.pillar)
				Parts.ball(m, "ColumnOrb", (cf * CFrame.new(0, 6.5, 0)).Position, 1.3, theme.trim, Enum.Material.Neon, { CanCollide = false })
			end
		elseif egg.id == "elite" then
			for i = -2, 2 do
				if i ~= 0 then
					local cf = f * CFrame.new(i * 3.2, 0.6, 2.4 + math.abs(i) * -0.4)
					Parts.block(m, "Crystal", cf * CFrame.new(0, 1.6, 0) * CFrame.Angles(0, math.rad(45), math.rad(i * 6)), Vector3.new(0.9, 3.2 + math.abs(i) * 0.6, 0.9), theme.trim, Enum.Material.Neon, { CanCollide = false })
				end
			end
		else
			for _, x in { -6.5, 6.5 } do
				local cf = f * CFrame.new(x, 0.6, 1.2)
				Parts.column(m, "GoldColumn", cf, 0, 0, 0, 7, 1.1, theme.trim, Enum.Material.Metal)
				Parts.ball(m, "Flame", (cf * CFrame.new(0, 7.6, 0)).Position, 1.2, Color3.fromRGB(255, 160, 40), Enum.Material.Neon, { CanCollide = false })
			end
			local beamPart = Parts.block(m, "Beam", f * CFrame.new(0, 0.7, 0), Vector3.new(0.5, 0.2, 0.5), theme.trim, Enum.Material.Neon, { CanCollide = false, Transparency = 1 })
			local beam = Parts.light(beamPart, theme.light, 24, 3, "spot") :: SpotLight
			beam.Face = Enum.NormalId.Top -- Lichtkegel nach oben auf das Ei
		end
	end
	-- Quiz-Stand: grosse Tafel mit Pult (Nordseite der Insel)
	local f = stallFrame(90, Layout.QUIZ_RADIUS)
	local q = Parts.model(folder, "QuizBooth")
	local wood = Color3.fromRGB(120, 80, 50)
	Parts.block(q, "Floor", f * CFrame.new(0, 0.3, 0), Vector3.new(13, 0.6, 7), Color3.fromRGB(235, 225, 205), Enum.Material.Marble)
	for _, x in { -5.5, 5.5 } do
		Parts.block(q, "BoardPost", f * CFrame.new(x, 6, 2.5), Vector3.new(0.8, 11, 0.8), wood, Enum.Material.Wood)
	end
	Parts.sign(q, "QuizBoard", f * CFrame.new(0, 7.5, 2.5), Vector3.new(10.5, 6, 0.6), "❓ DÖNER-QUIZ\nBeantworte Fragen\n& gewinne Belohnungen!", {
		background = Color3.fromRGB(35, 80, 55),
		textColor = Color3.fromRGB(250, 250, 235),
		pixelsPerStud = 24,
		padding = 0.06,
		doubleSided = true,
	})
	Parts.block(q, "BoardFrame", f * CFrame.new(0, 10.7, 2.5), Vector3.new(11.5, 0.6, 0.9), wood, Enum.Material.Wood)
	Parts.block(q, "Podium", f * CFrame.new(0, 2.1, -1.2), Vector3.new(3.4, 3, 2), Color3.fromRGB(230, 60, 50))
	Parts.block(q, "PodiumTop", f * CFrame.new(0, 3.7, -1.2), Vector3.new(3.8, 0.3, 2.4), Color3.fromRGB(250, 248, 240))
	local buzzer = Parts.cylinderV(q, "Buzzer", f * CFrame.new(0, 4.0, -1.2), 0.4, 1.2, Color3.fromRGB(255, 200, 40), Enum.Material.Neon)
	local quizPrompt = Instance.new("ProximityPrompt")
	quizPrompt.Name = "QuizPrompt"
	quizPrompt.ActionText = "Quiz starten"
	quizPrompt.ObjectText = "Döner-Quiz"
	quizPrompt.KeyboardKeyCode = Enum.KeyCode.E
	quizPrompt.MaxActivationDistance = 10
	quizPrompt.RequiresLineOfSight = false
	quizPrompt:SetAttribute("OpenQuiz", true)
	quizPrompt.Parent = buzzer
end

local function buildFountain(root: Instance)
	local folder = Parts.folder(root, "Fountain")
	local base = Layout.ISLAND_TOP + 0.3
	local stone = Color3.fromRGB(222, 214, 200)
	local trim = Color3.fromRGB(190, 180, 165)
	local waterProps = { CanCollide = false, Transparency = 0.15, Reflectance = 0.15, CastShadow = false }

	-- Becken: Boden, runder Rand (Ring aus Segmenten), Wasser
	Parts.cylinderV(folder, "BasinFloor", CFrame.new(0, base + 0.5, 0), 1, 54, trim, Enum.Material.Concrete)
	Parts.ring(folder, "BasinWall", Vector3.zero, 24, 27, base, base + 3.6, 56, stone, Enum.Material.Marble)
	Parts.cylinderV(folder, "BasinWater", CFrame.new(0, base + 2.4, 0), 0.6, 48.6, C.Water, Enum.Material.Glass, waterProps)

	-- Mittelsaeule, untere Schale
	Parts.column(folder, "Pillar", CFrame.new(), 0, 0, base + 1, 12, 7, stone, Enum.Material.Marble)
	Parts.cylinderV(folder, "LowerBowl", CFrame.new(0, base + 12.6, 0), 1.6, 26, stone, Enum.Material.Marble)
	Parts.ring(folder, "LowerRim", Vector3.zero, 11.6, 13.4, base + 13, base + 14.8, 36, trim, Enum.Material.Marble)
	Parts.cylinderV(folder, "LowerWater", CFrame.new(0, base + 13.9, 0), 0.5, 23.4, C.Water, Enum.Material.Glass, waterProps)
	Parts.cylinderV(folder, "LowerCurtain", CFrame.new(0, base + 6.9, 0), 9.6, 26.6, Color3.fromRGB(170, 215, 245), Enum.Material.Glass, { CanCollide = false, Transparency = 0.72, CastShadow = false })

	-- obere Schale
	Parts.column(folder, "UpperPillar", CFrame.new(), 0, 0, base + 14, 8, 3.4, stone, Enum.Material.Marble)
	Parts.cylinderV(folder, "UpperBowl", CFrame.new(0, base + 22.4, 0), 1.2, 13, stone, Enum.Material.Marble)
	Parts.ring(folder, "UpperRim", Vector3.zero, 5.6, 6.6, base + 22.6, base + 24, 24, trim, Enum.Material.Marble)
	Parts.cylinderV(folder, "UpperWater", CFrame.new(0, base + 23.4, 0), 0.4, 11.4, C.Water, Enum.Material.Glass, waterProps)
	Parts.cylinderV(folder, "UpperCurtain", CFrame.new(0, base + 18, 0), 7.6, 13.4, Color3.fromRGB(170, 215, 245), Enum.Material.Glass, { CanCollide = false, Transparency = 0.72, CastShadow = false })

	-- Spitze mit goldener Kugel
	Parts.column(folder, "Spire", CFrame.new(), 0, 0, base + 23.6, 3, 1.4, stone, Enum.Material.Marble)
	Parts.ball(folder, "GoldBall", Vector3.new(0, base + 27.6, 0), 2.8, C.Gold, Enum.Material.Metal, { Reflectance = 0.2 })

	-- Wasserfontaene (Partikel) und Beleuchtung
	local nozzle = Parts.block(folder, "Nozzle", CFrame.new(0, base + 29.4, 0), Vector3.new(1, 0.2, 1), stone, nil, { Transparency = 1, CanCollide = false })
	local spray = Instance.new("ParticleEmitter")
	spray.Name = "Spray"
	spray.Rate = 70
	spray.Lifetime = NumberRange.new(1.4, 1.9)
	spray.Speed = NumberRange.new(16, 22)
	spray.SpreadAngle = Vector2.new(14, 14)
	spray.Acceleration = Vector3.new(0, -36, 0)
	spray.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.5), NumberSequenceKeypoint.new(1, 1.3) })
	spray.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.15), NumberSequenceKeypoint.new(1, 1) })
	spray.Color = ColorSequence.new(Color3.fromRGB(220, 240, 255), Color3.fromRGB(150, 200, 255))
	spray.LightEmission = 0.3
	spray.Parent = nozzle

	local ripple = Parts.block(folder, "RippleSource", CFrame.new(0, base + 15.2, 0), Vector3.new(22, 0.2, 22), stone, nil, { Transparency = 1, CanCollide = false })
	local drops = Instance.new("ParticleEmitter")
	drops.Name = "Drops"
	drops.Rate = 40
	drops.Lifetime = NumberRange.new(0.7, 1)
	drops.Speed = NumberRange.new(2, 4)
	drops.SpreadAngle = Vector2.new(60, 60)
	drops.Acceleration = Vector3.new(0, -30, 0)
	drops.Size = NumberSequence.new(0.5)
	drops.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.3), NumberSequenceKeypoint.new(1, 1) })
	drops.Color = ColorSequence.new(Color3.fromRGB(200, 230, 255))
	drops.Parent = ripple

	local glow = Parts.block(folder, "PoolLight", CFrame.new(0, base + 2, 0), Vector3.new(1, 1, 1), stone, nil, { Transparency = 1, CanCollide = false })
	Parts.light(glow, Color3.fromRGB(120, 190, 255), 40, 1.4)
end

-------------------------------------------------------------------------------
-- Kaufzentrum: vier Pavillons in den Ecken um den Kreisverkehr
-------------------------------------------------------------------------------
-- Liefert fuer jede Kategorie die Pad-Positionen (Weltkoordinaten)
World.ShopPadSlots = {}

local function buildShopCenter(root: Instance)
	local folder = Parts.folder(root, "ShopCenter")
	local rng = Random.new(SEED + 2)
	for _, quadrant in Layout.SHOP_QUADRANTS do
		local sx, sz = quadrant.sx, quadrant.sz
		local q = Parts.folder(folder, quadrant.category)
		local function W(x: number, z: number): Vector3
			return Vector3.new(sx * x, 0, sz * z)
		end
		-- Platzflaechen (L-Form, beruehren den Ring-Gehweg nicht die Fahrbahn)
		for _, rect in Layout.PLAZA_RECTS do
			Parts.slab(q, "Plaza", CFrame.new(), sx * rect.x1, sx * rect.x2, sz * rect.z1, sz * rect.z2, Layout.WALK_TOP, 1.6, C.Pavement, Enum.Material.Cobblestone)
			block(sx * rect.x1, sx * rect.x2, sz * rect.z1, sz * rect.z2)
		end

		-- Pavillon: Plattform, Saeulen, Dach mit roter Blende, Kategorieschild
		local top = Layout.WALK_TOP
		local px1, px2, pz1, pz2 = 144, 214, 92, 214
		Parts.slab(q, "PavilionFloor", CFrame.new(), sx * px1, sx * px2, sz * pz1, sz * pz2, top + 0.4, 1, C.Cream, Enum.Material.Marble)
		for _, x in { px1 + 2, px2 - 2 } do
			for _, z in { pz1 + 2, (pz1 + pz2) / 2, pz2 - 2 } do
				local p = W(x, z)
				Parts.column(q, "Column", CFrame.new(p), 0, 0, top + 0.4, 18, 2.4, C.White, Enum.Material.Marble)
			end
		end
		local roofY = top + 18.4
		Parts.slab(q, "Roof", CFrame.new(), sx * (px1 - 3), sx * (px2 + 3), sz * (pz1 - 3), sz * (pz2 + 3), roofY + 1.6, 1.6, Config.CategoryColors[quadrant.category] or C.Roof)
		-- rote Blende rundherum
		local fx1, fx2, fz1, fz2 = px1 - 3.5, px2 + 3.5, pz1 - 3.5, pz2 + 3.5
		Parts.slab(q, "Fascia", CFrame.new(), sx * fx1, sx * fx2, sz * fz1, sz * (fz1 + 1), roofY + 2.6, 3.2, C.Red)
		Parts.slab(q, "Fascia", CFrame.new(), sx * fx1, sx * fx2, sz * (fz2 - 1), sz * fz2, roofY + 2.6, 3.2, C.Red)
		Parts.slab(q, "Fascia", CFrame.new(), sx * fx1, sx * (fx1 + 1), sz * fz1, sz * fz2, roofY + 2.6, 3.2, C.Red)
		Parts.slab(q, "Fascia", CFrame.new(), sx * (fx2 - 1), sx * fx2, sz * fz1, sz * fz2, roofY + 2.6, 3.2, C.Red)

		-- Schild auf dem Dach, zeigt zum Kreisverkehr
		local signPos = W((px1 + px2) / 2, pz1 + 6) + Vector3.new(0, roofY + 7, 0)
		local signCf = CFrame.lookAt(signPos, Vector3.new(0, signPos.Y, 0))
		Parts.sign(q, "CategorySign", signCf, Vector3.new(46, 8, 1), "🛒 " .. string.upper(quadrant.category), {
			background = C.Red,
			pixelsPerStud = 12,
			doubleSided = true,
		})
		Parts.block(q, "SignPost", signCf * CFrame.new(-14, -3.5, 0.8), Vector3.new(1, 5, 1), C.DarkMetal, Enum.Material.Metal)
		Parts.block(q, "SignPost", signCf * CFrame.new(14, -3.5, 0.8), Vector3.new(1, 5, 1), C.DarkMetal, Enum.Material.Metal)
		local lampPart = Parts.block(q, "PavilionLight", CFrame.new(W((px1 + px2) / 2, (pz1 + pz2) / 2) + Vector3.new(0, roofY - 0.4, 0)), Vector3.new(8, 0.3, 8), Color3.fromRGB(255, 240, 210), Enum.Material.Neon, { CanCollide = false })
		Parts.light(lampPart, Color3.fromRGB(255, 230, 190), 40, 1.2, "spot")

		-- Pad-Plaetze: 2 Spalten x 4 Reihen unter dem Dach
		local slots = {}
		for row = 0, 3 do
			for _, x in { 162, 196 } do
				local z = 110 + row * 28
				table.insert(slots, W(x, z) + Vector3.new(0, top + 0.4, 0))
			end
		end
		World.ShopPadSlots[quadrant.category] = slots

		-- Info-Terminal: oeffnet den Shop (Game Passes, wird im Client ausgewertet)
		local terminalPos = W(179, 98) + Vector3.new(0, top + 0.4, 0)
		local terminalCf = CFrame.lookAt(terminalPos, Vector3.new(0, terminalPos.Y, 0))
		local terminal = Parts.block(q, "ShopTerminal", terminalCf * CFrame.new(0, 2.5, 0), Vector3.new(4, 5, 1.5), C.DarkMetal, Enum.Material.Metal)
		Parts.block(q, "Screen", terminalCf * CFrame.new(0, 3, -0.8), Vector3.new(3.2, 2.6, 0.2), Color3.fromRGB(60, 170, 255), Enum.Material.Neon, { CanCollide = false })
		local prompt = Instance.new("ProximityPrompt")
		prompt.ActionText = "Shop öffnen"
		prompt.ObjectText = quadrant.category
		prompt.KeyboardKeyCode = Enum.KeyCode.E
		prompt.MaxActivationDistance = 12
		prompt.RequiresLineOfSight = false
		prompt:SetAttribute("OpenShopTab", quadrant.category)
		prompt.Parent = terminal

		-- Deko auf dem kleineren Platzteil: Baenke, Baum, Beete
		local benchSpots = { { 70, 205 }, { 100, 205 } }
		for _, spot in benchSpots do
			local p = W(spot[1], spot[2]) + Vector3.new(0, top, 0)
			Parts.bench(q, p, Vector3.new(0, 0, -sz))
		end
		Parts.flowerBed(q, CFrame.new(W(88, 150) + Vector3.new(0, top, 0)), 30, 6, rng)
		Parts.tree(q, W(118, 175) + Vector3.new(0, top, 0), 1, rng)
		Parts.tree(q, W(56, 172) + Vector3.new(0, top, 0), 0.9, rng)
		Parts.lamp(q, W(140, 60) + Vector3.new(0, top, 0), Vector3.new(-sx, 0, 0), true)
	end
end

-------------------------------------------------------------------------------
-- Grundstuecke: Rasen, Einfahrt, Platz, Zaun, Tor mit Schild
-------------------------------------------------------------------------------
World.PlotFolders = {}

local function buildFence(parent: Instance, frame: CFrame, x1: number, z1: number, x2: number, z2: number)
	local dx, dz = x2 - x1, z2 - z1
	local length = math.sqrt(dx * dx + dz * dz)
	local mid = frame * CFrame.new((x1 + x2) / 2, 0, (z1 + z2) / 2)
	local direction = CFrame.lookAt(Vector3.zero, Vector3.new(dx, 0, dz)) -- lokale -Z entlang des Zauns
	local base = mid * direction
	local top = Layout.LAWN_TOP
	for _, y in { 2.2, 4.8 } do
		Parts.block(parent, "Rail", base * CFrame.new(0, top + y, 0), Vector3.new(0.5, 0.7, length), C.White, Enum.Material.Wood)
	end
	local posts = math.max(1, math.floor(length / 24))
	for i = 0, posts do
		local t = -length / 2 + i * (length / posts)
		Parts.block(parent, "Post", base * CFrame.new(0, top + 3, t), Vector3.new(1.2, 6, 1.2), C.White, Enum.Material.Wood)
		Parts.block(parent, "PostCap", base * CFrame.new(0, top + 6.2, t), Vector3.new(1.5, 0.4, 1.5), C.Red)
	end
end

local function buildPlotBase(plotsRoot: Instance, index: number)
	local frame = Layout.plotFrame(index)
	local plotFolder = Parts.folder(plotsRoot, "Plot" .. index)
	plotFolder:SetAttribute("PlotIndex", index)
	local base = Parts.model(plotFolder, "Base")
	local W, D = Layout.PLOT_WIDTH, Layout.PLOT_DEPTH
	local hw = W / 2

	-- Rasen (eigene Hoehe 0.2 -> klar vom Landschaftsgras 0.0 getrennt)
	Parts.slab(base, "Lawn", frame, -hw, hw, 0, D, Layout.LAWN_TOP, 1.4, C.Lawn, Enum.Material.Grass)
	-- Einfahrt: von der Strassenkante durch Gehweg, Tor und weit ins Grundstueck
	Parts.slab(base, "Driveway", frame, -Layout.DRIVE_HALF, Layout.DRIVE_HALF, Layout.ROAD_EDGE_LOCAL_Z, Layout.DRIVE_END, Layout.ROAD_TOP, 2, C.Asphalt, Enum.Material.Asphalt)
	-- Mittellinie der Einfahrt
	local z = 6
	while z < Layout.DRIVE_END - 10 do
		Parts.block(base, "DriveMarking", frame * CFrame.new(0, Layout.ROAD_TOP, z + 4), Vector3.new(0.5, 0.2, 8), C.White, nil, { CanCollide = false, CastShadow = false })
		z += 20
	end
	-- Kundenplatz vor der Theke und Platz am Ende der Einfahrt
	local plaza = Layout.Zones.orderPlaza
	Parts.slab(base, "OrderPlaza", frame, plaza.x1, plaza.x2, plaza.z1, plaza.z2, Layout.PAVE_TOP, 1.6, C.Pavement, Enum.Material.Cobblestone)
	local endPlaza = Layout.Zones.endPlaza
	Parts.slab(base, "EndPlaza", frame, endPlaza.x1, endPlaza.x2, endPlaza.z1, endPlaza.z2, Layout.PAVE_TOP, 1.6, C.Pavement, Enum.Material.Cobblestone)

	-- Zaun: rundherum, vorne mit Oeffnung fuer das Tor
	local fence = Parts.model(base, "Fence")
	local gateHalf = Layout.GATE_OPENING / 2 + 4
	buildFence(fence, frame, -hw, 0, -gateHalf, 0)
	buildFence(fence, frame, gateHalf, 0, hw, 0)
	buildFence(fence, frame, -hw, 0, -hw, D)
	buildFence(fence, frame, hw, 0, hw, D)
	buildFence(fence, frame, -hw, D, hw, D)

	-- Tor: zwei grosse Pfosten, Querbalken, Schild "KEBAB EMPIRE" zur Strasse
	local gate = Parts.model(base, "Gate")
	local pillarX = Layout.GATE_OPENING / 2 + 4
	for _, side in { -1, 1 } do
		local x = side * pillarX
		Parts.box(gate, "Pillar", frame, x, 0, 0, 8, 32, 8, C.Brick, Enum.Material.Brick)
		Parts.box(gate, "PillarBase", frame, x, 0, 0, 9.5, 3, 9.5, C.Stone, Enum.Material.Concrete)
		Parts.box(gate, "PillarCap", frame, x, 0, 32, 9.5, 1.5, 9.5, C.Stone, Enum.Material.Concrete)
		local lamp = Parts.ball(gate, "PillarLamp", (frame * CFrame.new(x, 35, 0)).Position, 3, Color3.fromRGB(255, 230, 170), Enum.Material.Neon, { CanCollide = false })
		lamp:AddTag("KebabLampBulb")
		local light = Parts.light(lamp, Color3.fromRGB(255, 220, 160), 30, 1.4)
		light.Enabled = false
		light:AddTag("KebabLampLight")
	end
	local beamLength = pillarX * 2 + 8
	Parts.box(gate, "CrossBeam", frame, 0, 0, 26, beamLength, 6, 5, C.DarkWood, Enum.Material.Wood)
	-- Vorderes Schild (Front-Flaeche zeigt zur Strasse = lokal -Z)
	local signWidth = Layout.GATE_OPENING - 1 -- passt genau zwischen die Pfosten
	Parts.sign(gate, "GateSign", frame * CFrame.new(0, 29, -3.1), Vector3.new(signWidth, 9, 1.2), "KEBAB EMPIRE", {
		background = C.Red,
		textColor = C.Yellow,
		pixelsPerStud = 14,
		padding = 0.1,
	})
	-- Rueckseitiges Schild (zeigt ins Grundstueck) mit dem Besitzer
	local ownerSign = Parts.sign(gate, "OwnerSign", frame * CFrame.new(0, 29, 3.1) * CFrame.Angles(0, math.pi, 0), Vector3.new(signWidth, 7, 1.2), "Grundstück " .. index .. " – frei", {
		background = C.DarkRed,
		pixelsPerStud = 14,
	})
	ownerSign:SetAttribute("PlotIndex", index)
	-- Kleines Besitzerschild vorne unter dem Balken (zur Strasse)
	Parts.sign(gate, "OwnerPlate", frame * CFrame.new(0, 22.8, -3.1), Vector3.new(30, 3.4, 0.6), "Grundstück " .. index .. " – frei", {
		background = C.DarkWood,
		pixelsPerStud = 20,
	})

	-- Sperrflaeche fuer Deko (Weltkoordinaten der Grundstuecksecken)
	local c1 = frame:PointToWorldSpace(Vector3.new(-hw - 12, 0, Layout.ROAD_EDGE_LOCAL_Z))
	local c2 = frame:PointToWorldSpace(Vector3.new(hw + 12, 0, D + 12))
	block(c1.X, c2.X, c1.Z, c2.Z)

	-- Ordner fuer spaetere Inhalte
	Parts.folder(plotFolder, "Buildings")
	Parts.folder(plotFolder, "Pads")
	Parts.folder(plotFolder, "NPCs")
	World.PlotFolders[index] = plotFolder
	return plotFolder
end

-------------------------------------------------------------------------------
-- Strassendeko: Laternen, Baenke (zur Fahrbahn gedreht), Muelleimer, Beete
-------------------------------------------------------------------------------
local function nearDriveway(a: number): boolean
	return math.abs(math.abs(a) - Layout.PLOT_CENTER_X) < Layout.DRIVE_HALF + 16
end

local function buildStreetDecor(root: Instance)
	local folder = Parts.folder(root, "StreetDecor")
	local rng = Random.new(SEED + 3)
	local walkTop = Layout.WALK_TOP
	local curbLine = Layout.ROAD_HALF + 1.5
	local benchLine = Layout.WALK_OUTER - 1.6

	-- Ost-/West-Strasse
	for _, dir in { -1, 1 } do
		for _, side in { -1, 1 } do
			-- Laternen alle 64 Studs, Arm zeigt zur Fahrbahn
			local a = 160
			while a < Layout.INNER_X - 20 do
				if not nearDriveway(a) then
					Parts.lamp(folder, Vector3.new(dir * a, walkTop, side * curbLine), Vector3.new(0, 0, -side), true)
				end
				a += 64
			end
			-- Baenke: Sitzende schauen zur Strasse (Blickrichtung -side)
			a = 200
			while a < Layout.INNER_X - 40 do
				if not nearDriveway(a) and not nearDriveway(a + 6) then
					Parts.bench(folder, Vector3.new(dir * a, walkTop, side * benchLine), Vector3.new(0, 0, -side))
					Parts.trashBin(folder, Vector3.new(dir * (a + 6), walkTop, side * (benchLine + 0.2)))
				end
				a += 128
			end
			-- Beete und Baeume auf dem Gruenstreifen zwischen Gehweg und Zaun
			a = 180
			while a < Layout.INNER_X - 30 do
				if math.abs(math.abs(a) - Layout.PLOT_CENTER_X) > 60 then
					local stripZ = side * (Layout.WALK_OUTER + (Layout.PLOT_FRONT - Layout.WALK_OUTER) / 2)
					Parts.flowerBed(folder, CFrame.new(dir * a, Layout.GROUND_TOP, stripZ), 18, 6, rng)
					Parts.tree(folder, Vector3.new(dir * (a + 32), Layout.GROUND_TOP, stripZ), 0.85, rng)
				end
				a += 96
			end
		end
	end
	-- Nord-/Sued-Strasse
	for _, dir in { -1, 1 } do
		for _, side in { -1, 1 } do
			local a = 180
			while a < Layout.INNER_Z - 20 do
				Parts.lamp(folder, Vector3.new(side * curbLine, walkTop, dir * a), Vector3.new(-side, 0, 0), true)
				a += 64
			end
			a = 260
			while a < Layout.INNER_Z - 40 do
				Parts.bench(folder, Vector3.new(side * benchLine, walkTop, dir * a), Vector3.new(-side, 0, 0))
				Parts.trashBin(folder, Vector3.new(side * (benchLine + 0.2), walkTop, dir * (a + 6)))
				a += 140
			end
		end
	end
end

-------------------------------------------------------------------------------
-- Natur: Baeume und kleine Huegel in der Landschaft
-------------------------------------------------------------------------------
local function buildNature(root: Instance)
	local folder = Parts.folder(root, "Nature")
	local rng = Random.new(SEED + 4)
	local terrain = Workspace.Terrain
	local placed = {}
	local function farFromOthers(x: number, z: number, minDist: number): boolean
		for _, p in placed do
			if (p.X - x) ^ 2 + (p.Z - z) ^ 2 < minDist * minDist then
				return false
			end
		end
		return true
	end

	-- Kleine Huegel in den Parks (Terrain), nur auf freien Flaechen
	local hills = 0
	local attempts = 0
	while hills < 14 and attempts < 400 do
		attempts += 1
		local x = rng:NextNumber(-Layout.INNER_X + 40, Layout.INNER_X - 40)
		local z = rng:NextNumber(-Layout.INNER_Z + 40, Layout.INNER_Z - 40)
		local radius = rng:NextNumber(26, 44)
		local footprint = math.sqrt(radius * radius - (0.62 * radius) ^ 2)
		if isFree(x, z, footprint + 8) and farFromOthers(x, z, footprint * 2 + 20) then
			terrain:FillBall(Vector3.new(x, -0.62 * radius, z), radius, Enum.Material.Grass)
			table.insert(placed, Vector3.new(x, 0, z))
			block(x - footprint, x + footprint, z - footprint, z + footprint)
			hills += 1
		end
	end

	-- Baeume: Laub- und Nadelbaeume, Stamm immer sichtbar auf dem Boden
	local trees = 0
	attempts = 0
	placed = {}
	while trees < 170 and attempts < 6000 do
		attempts += 1
		local x = rng:NextNumber(-Layout.INNER_X + 15, Layout.INNER_X - 15)
		local z = rng:NextNumber(-Layout.INNER_Z + 15, Layout.INNER_Z - 15)
		if isFree(x, z, 9) and farFromOthers(x, z, 22) then
			local scale = rng:NextNumber(0.85, 1.35)
			local position = Vector3.new(x, Layout.GROUND_TOP, z)
			if rng:NextNumber() < 0.45 then
				Parts.pine(folder, position, scale, rng)
			else
				Parts.tree(folder, position, scale, rng)
			end
			table.insert(placed, position)
			trees += 1
		end
	end
end

-------------------------------------------------------------------------------
-- Bergring (Terrain) mit Tunnelportalen
-------------------------------------------------------------------------------
-- Punkt und Aussennormale auf dem abgerundeten Rechteck der Kartengrenze
local CORNER_RADIUS = 260

local function boundaryPoints(spacingFn: (number) -> number): { { position: Vector3, normal: Vector3 } }
	local ix, iz, rc = Layout.INNER_X, Layout.INNER_Z, CORNER_RADIUS
	local segments = {
		{ kind = "line", from = Vector3.new(ix, 0, -(iz - rc)), to = Vector3.new(ix, 0, iz - rc), normal = Vector3.new(1, 0, 0) },
		{ kind = "arc", center = Vector3.new(ix - rc, 0, iz - rc), a1 = 0, a2 = math.pi / 2 },
		{ kind = "line", from = Vector3.new(ix - rc, 0, iz), to = Vector3.new(-(ix - rc), 0, iz), normal = Vector3.new(0, 0, 1) },
		{ kind = "arc", center = Vector3.new(-(ix - rc), 0, iz - rc), a1 = math.pi / 2, a2 = math.pi },
		{ kind = "line", from = Vector3.new(-ix, 0, iz - rc), to = Vector3.new(-ix, 0, -(iz - rc)), normal = Vector3.new(-1, 0, 0) },
		{ kind = "arc", center = Vector3.new(-(ix - rc), 0, -(iz - rc)), a1 = math.pi, a2 = 1.5 * math.pi },
		{ kind = "line", from = Vector3.new(-(ix - rc), 0, -iz), to = Vector3.new(ix - rc, 0, -iz), normal = Vector3.new(0, 0, -1) },
		{ kind = "arc", center = Vector3.new(ix - rc, 0, -(iz - rc)), a1 = 1.5 * math.pi, a2 = 2 * math.pi },
	}
	local points = {}
	local carry = 0
	for _, seg in segments do
		local length = seg.kind == "line" and (seg.to - seg.from).Magnitude or rc * (seg.a2 - seg.a1)
		local t = carry
		while t < length do
			local position, normal
			if seg.kind == "line" then
				position = seg.from + (seg.to - seg.from).Unit * t
				normal = seg.normal
			else
				local angle = seg.a1 + t / rc
				normal = Vector3.new(math.cos(angle), 0, math.sin(angle))
				position = seg.center + normal * rc
			end
			table.insert(points, { position = position, normal = normal })
			t += spacingFn(#points)
		end
		carry = t - length
	end
	return points
end

local TUNNELS = {
	{ position = Vector3.new(Layout.INNER_X, 0, 0), normal = Vector3.new(1, 0, 0) },
	{ position = Vector3.new(-Layout.INNER_X, 0, 0), normal = Vector3.new(-1, 0, 0) },
	{ position = Vector3.new(0, 0, Layout.INNER_Z), normal = Vector3.new(0, 0, 1) },
	{ position = Vector3.new(0, 0, -Layout.INNER_Z), normal = Vector3.new(0, 0, -1) },
}
local TUNNEL_DEPTH = 46 -- Abstand Portal <-> Bergfuss

local function buildMountains(root: Instance)
	local terrain = Workspace.Terrain
	terrain:SetMaterialColor(Enum.Material.Grass, Color3.fromRGB(80, 188, 62))
	terrain:SetMaterialColor(Enum.Material.Rock, Color3.fromRGB(150, 132, 118))
	terrain:SetMaterialColor(Enum.Material.Snow, Color3.fromRGB(240, 244, 250))
	local rng = Random.new(SEED + 5)

	-- Reihe 1: gruene Vorberge, Fuss genau auf der Kartengrenze
	local frontRadii = {}
	local front = boundaryPoints(function()
		local r = rng:NextNumber(125, 175)
		table.insert(frontRadii, r)
		return math.sqrt(r * r - (0.32 * r) ^ 2) * 0.5
	end)
	for i, point in front do
		local r = frontRadii[i] or 150
		local depth = 0.32 * r
		local foot = math.sqrt(r * r - depth * depth)
		terrain:FillBall(point.position + point.normal * foot - Vector3.new(0, depth, 0), r, Enum.Material.Grass)
		if i % 6 == 0 then
			task.wait()
		end
	end

	-- Reihe 2: hohe Felsberge dahinter, teils mit Schneekuppen
	local backRadii = {}
	local back = boundaryPoints(function()
		local r = rng:NextNumber(210, 300)
		table.insert(backRadii, r)
		return math.sqrt(r * r - (0.22 * r) ^ 2) * 0.55
	end)
	for i, point in back do
		local r = backRadii[i] or 250
		local depth = 0.22 * r
		local foot = math.sqrt(r * r - depth * depth)
		local center = point.position + point.normal * (125 + foot * 0.78) - Vector3.new(0, depth, 0)
		terrain:FillBall(center, r, Enum.Material.Rock)
		local peak = r - depth
		if peak > 200 then
			terrain:FillBall(center + Vector3.new(0, r - 16, 0), 40, Enum.Material.Snow)
		end
		if i % 4 == 0 then
			task.wait()
		end
	end

	-- Tunnel: Berg ueber der Strasse sicherstellen, dann Einschnitt freiraeumen
	local tunnels = Parts.folder(root, "Tunnels")
	for _, tunnel in TUNNELS do
		local n = tunnel.normal
		local side = Vector3.new(-n.Z, 0, n.X) -- quer zur Strasse
		terrain:FillBall(tunnel.position + n * 150 - Vector3.new(0, 50, 0), 175, Enum.Material.Rock)
		-- Einschnitt bis zum Portal (Luft = Terrain entfernen)
		local cutCenter = tunnel.position + n * ((TUNNEL_DEPTH - 40) / 2) + Vector3.new(0, 24, 0)
		local cutCf = CFrame.lookAt(cutCenter, cutCenter + n)
		terrain:FillBlock(cutCf, Vector3.new(92, 48, TUNNEL_DEPTH + 40), Enum.Material.Air)
		-- Tunnelmund hinter der Portaloeffnung ebenfalls freiraeumen
		local mouthCenter = tunnel.position + n * (TUNNEL_DEPTH + 4) + Vector3.new(0, 17, 0)
		terrain:FillBlock(CFrame.lookAt(mouthCenter, mouthCenter + n), Vector3.new(64, 34, 12), Enum.Material.Air)

		-- Portal: Fassade mit Oeffnung, dunkle Tunnelroehre
		local portalPos = tunnel.position + n * TUNNEL_DEPTH
		local portal = CFrame.lookAt(portalPos, portalPos - n) -- Vorderseite zeigt in die Stadt
		local concrete = Color3.fromRGB(170, 168, 160)
		Parts.block(tunnels, "PortalLeft", portal * CFrame.new(-44, 24, 0), Vector3.new(24, 48, 8), concrete, Enum.Material.Concrete)
		Parts.block(tunnels, "PortalRight", portal * CFrame.new(44, 24, 0), Vector3.new(24, 48, 8), concrete, Enum.Material.Concrete)
		Parts.block(tunnels, "PortalTop", portal * CFrame.new(0, 40, 0), Vector3.new(64, 16, 8), concrete, Enum.Material.Concrete)
		Parts.block(tunnels, "PortalTrim", portal * CFrame.new(0, 48.5, 0), Vector3.new(116, 2, 10), C.Curb, Enum.Material.Concrete)
		Parts.block(tunnels, "TunnelDark", portal * CFrame.new(0, 16, 7), Vector3.new(64, 32, 2), C.Black, nil, { CastShadow = false })
		-- Seitliche Stuetzmauern im Einschnitt
		for _, s in { -1, 1 } do
			local wallCenter = tunnel.position + n * (TUNNEL_DEPTH / 2 - 8) + side * s * 46 + Vector3.new(0, 10, 0)
			Parts.block(tunnels, "RetainingWall", CFrame.lookAt(wallCenter, wallCenter + n), Vector3.new(4, 20, TUNNEL_DEPTH + 16), concrete, Enum.Material.Concrete)
		end
		for _, s in { -1, 1 } do
			local lampPart = Parts.glow(tunnels, "TunnelLamp", portal * CFrame.new(s * 26, 30, -4.2), Vector3.new(4, 1, 0.4), Color3.fromRGB(255, 220, 150))
			Parts.light(lampPart, Color3.fromRGB(255, 220, 160), 24, 1)
		end
	end
end

-------------------------------------------------------------------------------
-- Spawn auf der Mittelinsel
-------------------------------------------------------------------------------
local function buildSpawn(root: Instance)
	local spawn = Instance.new("SpawnLocation")
	spawn.Name = "WelcomeSpawn"
	spawn.Anchored = true
	spawn.Size = Vector3.new(14, 1, 14)
	spawn.CFrame = CFrame.new(Layout.SPAWN_POSITION.X, Layout.ISLAND_TOP + 0.6, Layout.SPAWN_POSITION.Z)
	spawn.Color = C.Pavement
	spawn.Material = Enum.Material.Marble
	spawn.Neutral = true
	spawn.Duration = 0
	spawn.TopSurface = Enum.SurfaceType.Smooth
	spawn.Parent = root
end

-------------------------------------------------------------------------------
-- Oeffentliche Funktion
-------------------------------------------------------------------------------
function World.build()
	local existing = Workspace:FindFirstChild("KebabWorld")
	if existing and existing:GetAttribute("Built") then
		-- Welt existiert schon: nur Referenzen neu einsammeln
		local plots = Workspace:FindFirstChild("KebabPlots")
		if plots then
			for index = 1, #Layout.PLOTS do
				World.PlotFolders[index] = plots:FindFirstChild("Plot" .. index)
			end
		end
		return
	end
	if existing then
		existing:Destroy()
	end

	-- Studio-Standardobjekte entfernen bzw. abschalten (sonst flimmert die
	-- Baseplate mit dem Boden und Spieler spawnen am falschen Ort)
	local baseplate = Workspace:FindFirstChild("Baseplate")
	if baseplate and baseplate:IsA("BasePart") then
		baseplate:Destroy()
	end
	for _, child in Workspace:GetChildren() do
		if child:IsA("SpawnLocation") then
			child.Enabled = false
		end
	end

	buildLighting()
	local root = Instance.new("Folder")
	root.Name = "KebabWorld"

	buildGround(root)
	buildRoads(root)
	buildRoundabout(root)
	buildFountain(root)
	buildEggStations(root)
	buildShopCenter(root)
	buildStreetDecor(root)
	buildSpawn(root)

	local plotsRoot = Workspace:FindFirstChild("KebabPlots") or Instance.new("Folder")
	plotsRoot.Name = "KebabPlots"
	for index = 1, #Layout.PLOTS do
		buildPlotBase(plotsRoot, index)
	end

	buildNature(root)
	root:SetAttribute("Built", true)
	root.Parent = Workspace
	plotsRoot.Parent = Workspace

	-- Berge im Hintergrund erzeugen (dauert einige Sekunden, blockiert das Spiel nicht)
	task.spawn(function()
		local ok, err = pcall(buildMountains, root)
		if not ok then
			warn("[KebabWorld] Berge konnten nicht erzeugt werden: " .. tostring(err))
		end
		root:SetAttribute("MountainsReady", true)
	end)
end

return World
