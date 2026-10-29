--[[
	KebabStructures  (ModuleScript)
	Ort: ServerScriptService > KebabStructures

	Baut alle sichtbaren Gebaeude, Maschinen, Fahrzeuge und Mitarbeiter auf
	einem Grundstueck. Jede "Gruppe" (z. B. sales, kitchen, factory) ist ein
	eigenes Model und wird aus dem aktuellen Spielstand neu aufgebaut.
	Dadurch stellt das Laden eines Spielstands exakt die gekauften Gebaeude
	wieder her – und nichts wird doppelt erzeugt.

	Alle Koordinaten sind lokale Grundstueckskoordinaten (siehe KebabLayout).
	Gebaeude links der Einfahrt (x < 0) zeigen mit der Front nach +X,
	Gebaeude rechts der Einfahrt (x > 0) nach -X – also immer zur Einfahrt.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Layout = require(script.Parent:WaitForChild("KebabLayout"))
local VehicleModels = require(ReplicatedStorage:WaitForChild("KebabVehicleModels"))
local Parts = require(script.Parent:WaitForChild("KebabParts"))

local C = Parts.Colors
local Structures = {}

local FLOOR = Layout.LAWN_TOP
local FACING = {
	["-z"] = CFrame.new(),
	["+z"] = CFrame.Angles(0, math.pi, 0),
	["+x"] = CFrame.Angles(0, -math.pi / 2, 0),
	["-x"] = CFrame.Angles(0, math.pi / 2, 0),
}

-------------------------------------------------------------------------------
-- Builder: zeichnet in lokalen Grundstueckskoordinaten
-------------------------------------------------------------------------------
local Builder = {}
Builder.__index = Builder

function Builder.new(model: Model, frame: CFrame)
	return setmetatable({ model = model, frame = frame }, Builder)
end

function Builder:cf(x: number, y: number, z: number): CFrame
	return self.frame * CFrame.new(x, y, z)
end

-- Quader ueber seine Grenzen (x1..x2, y1..y2, z1..z2)
function Builder:box(name: string, x1: number, x2: number, y1: number, y2: number, z1: number, z2: number, color: Color3, material: Enum.Material?, props: { [string]: any }?): Part
	local size = Vector3.new(math.abs(x2 - x1), math.abs(y2 - y1), math.abs(z2 - z1))
	return Parts.block(self.model, name, self:cf((x1 + x2) / 2, (y1 + y2) / 2, (z1 + z2) / 2), size, color, material, props)
end

-- Senkrechter Zylinder von y1 bis y2
function Builder:cyl(name: string, x: number, z: number, y1: number, y2: number, diameter: number, color: Color3, material: Enum.Material?, props: { [string]: any }?): Part
	return Parts.cylinderV(self.model, name, self:cf(x, (y1 + y2) / 2, z), y2 - y1, diameter, color, material, props)
end

function Builder:ball(name: string, x: number, y: number, z: number, diameter: number, color: Color3, material: Enum.Material?, props: { [string]: any }?): Part
	return Parts.ball(self.model, name, self:cf(x, y, z).Position, diameter, color, material, props)
end

function Builder:glow(name: string, x1: number, x2: number, y1: number, y2: number, z1: number, z2: number, color: Color3): Part
	return self:box(name, x1, x2, y1, y2, z1, z2, color, Enum.Material.Neon, { CanCollide = false, CastShadow = false })
end

function Builder:glass(name: string, x1: number, x2: number, y1: number, y2: number, z1: number, z2: number, tint: Color3?): Part
	return self:box(name, x1, x2, y1, y2, z1, z2, tint or C.Glass, Enum.Material.Glass, { Transparency = 0.35, Reflectance = 0.15 })
end

-- Schild, dessen beschriftete Vorderseite in Richtung "facing" zeigt
function Builder:sign(name: string, x: number, y: number, z: number, width: number, height: number, text: string, facing: string, opts: { [string]: any }?): Part
	local cf = self:cf(x, y, z) * FACING[facing]
	return Parts.sign(self.model, name, cf, Vector3.new(width, height, 0.6), text, opts)
end

-- Automatische Schiebetuer: der Client schiebt sie zur Seite, wenn jemand
-- davor steht. Sie hat keine Kollision (man kann immer hindurchgehen).
function Builder:autoDoor(part: BasePart, localAxis: Vector3, distance: number)
	part.CanCollide = false
	part:SetAttribute("SlideAxis", self.frame:VectorToWorldSpace(localAxis))
	part:SetAttribute("SlideDistance", distance)
	-- geschlossene Lage vom Server: der Client darf sie nicht waehrend einer
	-- Bau-Animation (Teil noch verschoben) selbst ablesen
	part:SetAttribute("ClosedCFrame", part.CFrame)
	part:AddTag("KebabAutoDoor")
end

-- Unsichtbare Markierung eines begehbaren Eingangs (fuer Tests und Wegweiser):
-- point = Mitte der Oeffnung am Boden (lokal), outward = Richtung nach draussen (lokal)
function Builder:entrance(point: Vector3, outward: Vector3, width: number)
	local marker = Parts.block(self.model, "EntranceMarker", self:cf(point.X, point.Y + 0.1, point.Z), Vector3.new(0.2, 0.2, 0.2), Color3.new(1, 1, 1), Enum.Material.SmoothPlastic, {
		Transparency = 1,
		CanCollide = false,
		CanQuery = false,
		CanTouch = false,
		CastShadow = false,
	})
	marker:SetAttribute("Outward", self.frame:VectorToWorldSpace(outward))
	marker:SetAttribute("Width", width)
	marker:AddTag("KebabEntrance")
	return marker
end

-- Senkrechter Quader, um die lokale Y-Achse gedreht (fuer Deko)
function Builder:rotBox(name: string, x: number, y: number, z: number, size: Vector3, yaw: number, color: Color3, material: Enum.Material?, props: { [string]: any }?): Part
	return Parts.block(self.model, name, self:cf(x, y, z) * CFrame.Angles(0, yaw, 0), size, color, material, props)
end

-------------------------------------------------------------------------------
-- Wiederverwendbare Bauteile
-------------------------------------------------------------------------------

--[[
	Doenerspiess: senkrechter Spiess mit gestapeltem Fleisch, Heizwand dahinter.
	"towardX/towardZ" = Richtung, in die der Spiess "schaut" (zur Theke).
	Das Fleisch-Model bekommt den Tag "KebabSpit" -> der Client dreht es lokal.
]]
function Builder:spit(x: number, y: number, z: number, scale: number, towardX: number, towardZ: number, golden: boolean?)
	local s = scale
	self:cyl("SpitBase", x, z, y, y + 0.5 * s, 2.8 * s, C.DarkMetal, Enum.Material.Metal)
	self:cyl("SpitRod", x, z, y + 0.5 * s, y + 8.2 * s, 0.3 * s, C.Metal, Enum.Material.Metal)

	local meat = Instance.new("Model")
	meat.Name = "Meat"
	local diameters = { 1.5, 1.85, 2.15, 2.4, 2.6, 2.55 } -- unten schmal, oben breit wie ein echter Doenerspiess
	local layerHeight = 1.0 * s
	local bottom = y + 1.0 * s
	for i, d in diameters do
		local color = (i % 2 == 0) and C.MeatDark or C.Meat
		local layerY = bottom + (i - 0.5) * layerHeight
		Parts.cylinderV(meat, "MeatLayer", self:cf(x, layerY, z), layerHeight, d * s, color, Enum.Material.SmoothPlastic)
	end
	-- Kruste: kleine Stuecke an der Oberflaeche (damit die Drehung sichtbar ist)
	for i = 0, 5 do
		local angle = i * math.pi / 3
		local radius = 1.2 * s
		local cy = bottom + (1 + (i % 4)) * layerHeight
		Parts.block(meat, "Crust", self:cf(x + math.cos(angle) * radius, cy, z + math.sin(angle) * radius) * CFrame.Angles(0, -angle, 0), Vector3.new(0.3 * s, 0.6 * s, 0.7 * s), C.MeatDark, nil, { CanCollide = false })
	end
	meat.WorldPivot = self:cf(x, bottom, z)
	meat:AddTag("KebabSpit")
	meat.Parent = self.model
	self:cyl("SpitTop", x, z, bottom + #diameters * layerHeight, bottom + #diameters * layerHeight + 0.3 * s, 1.4 * s, golden and C.Gold or C.Metal, Enum.Material.Metal)

	-- Heizwand hinter dem Spiess (gegenueber der Theke)
	local hx, hz = x - towardX * 2.0 * s, z - towardZ * 2.0 * s
	local wide = 3.0 * s
	local sx = math.abs(towardX) > 0 and 0.4 or wide
	local sz = math.abs(towardX) > 0 and wide or 0.4
	self:box("Heater", hx - sx / 2, hx + sx / 2, y + 0.5 * s, y + 8 * s, hz - sz / 2, hz + sz / 2, C.DarkMetal, Enum.Material.Metal)
	for row = 0, 2 do
		local gy = y + (2.0 + row * 1.9) * s
		local gx, gz = hx + towardX * 0.25, hz + towardZ * 0.25
		local glow = self:glow("HeatGlow", gx - (sx > 1 and sx / 2 - 0.3 or 0.1), gx + (sx > 1 and sx / 2 - 0.3 or 0.1), gy, gy + 0.5 * s, gz - (sz > 1 and sz / 2 - 0.3 or 0.1), gz + (sz > 1 and sz / 2 - 0.3 or 0.1), Color3.fromRGB(255, 110, 30))
		if row == 1 then
			Parts.light(glow, Color3.fromRGB(255, 140, 60), 10 * s, 1.2)
		end
	end
	return meat
end

-- Gestreifte Markise vor einer Front (Front zeigt nach +X oder -X)
function Builder:awning(frontX: number, dirX: number, z1: number, z2: number, y: number, depth: number, colorA: Color3, colorB: Color3)
	local stripes = math.max(2, math.floor((z2 - z1) / 2.5))
	local stripeWidth = (z2 - z1) / stripes
	local tilt = math.rad(18)
	for i = 0, stripes - 1 do
		local zc = z1 + (i + 0.5) * stripeWidth
		local cf = self:cf(frontX + dirX * depth / 2, y - math.sin(tilt) * depth / 2, zc) * CFrame.Angles(0, 0, -dirX * tilt)
		Parts.block(self.model, "Awning", cf, Vector3.new(depth, 0.3, stripeWidth + 0.02), (i % 2 == 0) and colorA or colorB, Enum.Material.Fabric, { CastShadow = true })
	end
end

-- Einfacher Mitarbeiter (blockige Figur mit Kochmuetze). cf = Fussmitte, Blick = LookVector
-- task = Aufgabe fuer die Client-Animation: counter, cook, machine, pack, carry, office, break
function Builder:figure(cf: CFrame, shirt: Color3, hatColor: Color3?, task: string?)
	local model = Instance.new("Model")
	model.Name = "Worker"
	model:SetAttribute("Task", task or "break")
	model:SetAttribute("BaseCFrame", cf)
	model:AddTag("KebabWorker")
	local skin = Color3.fromRGB(234, 184, 146)
	local function part(name: string, offset: Vector3, size: Vector3, color: Color3)
		return Parts.block(model, name, cf * CFrame.new(offset), size, color, nil, { CanCollide = false })
	end
	part("LeftLeg", Vector3.new(-0.5, 1, 0), Vector3.new(0.95, 2, 1), Color3.fromRGB(45, 50, 70))
	part("RightLeg", Vector3.new(0.5, 1, 0), Vector3.new(0.95, 2, 1), Color3.fromRGB(45, 50, 70))
	part("Torso", Vector3.new(0, 3, 0), Vector3.new(2, 2, 1), shirt)
	part("Apron", Vector3.new(0, 2.6, -0.55), Vector3.new(1.6, 2.2, 0.1), C.White)
	part("LeftArm", Vector3.new(-1.5, 3, -0.3), Vector3.new(0.95, 2, 1), shirt)
	part("RightArm", Vector3.new(1.5, 3, -0.3), Vector3.new(0.95, 2, 1), shirt)
	part("Head", Vector3.new(0, 4.6, 0), Vector3.new(1.2, 1.2, 1.2), skin)
	part("Eye", Vector3.new(-0.25, 4.75, -0.61), Vector3.new(0.18, 0.18, 0.05), C.Black)
	part("Eye", Vector3.new(0.25, 4.75, -0.61), Vector3.new(0.18, 0.18, 0.05), C.Black)
	if hatColor then
		Parts.cylinderV(model, "Hat", cf * CFrame.new(0, 5.45, 0), 0.5, 1.3, hatColor, nil, { CanCollide = false })
		Parts.ball(model, "HatTop", (cf * CFrame.new(0, 5.95, 0)).Position, 1.6, hatColor, nil, { CanCollide = false })
	end
	model.Parent = self.model
	return model
end

-- Auto (Nase zeigt in LookVector-Richtung von cf, cf = Mitte am Boden)
function Builder:car(cf: CFrame, color: Color3, kind: string?)
	-- detailliertes Fahrzeug aus KebabVehicleModels (Pivot = Bodenmitte)
	local chosen = kind or VehicleModels.Kinds[(math.floor(math.abs(cf.X * 7 + cf.Z * 3)) % #VehicleModels.Kinds) + 1]
	local model = VehicleModels.build(chosen, color, { collide = true })
	model.Name = "Car"
	model:PivotTo(cf)
	model.Parent = self.model
	return model
end

--[[
	Lieferwagen. Alle Teile sind an "Root" geschweisst, nur Root ist verankert.
	So kann der Server den ganzen Wagen ueber Root bewegen (Liefertouren).
]]
function Builder:truck(cf: CFrame, premium: boolean, name: string)
	local model = Instance.new("Model")
	model.Name = name
	local bodyColor = premium and Color3.fromRGB(40, 30, 60) or C.White
	local accent = premium and C.Gold or C.Red
	local root = Parts.block(model, "Root", cf * CFrame.new(0, 1.6, 0), Vector3.new(7, 1, 20), C.DarkMetal, Enum.Material.Metal, { CanCollide = false })
	local function part(name: string, offset: Vector3, size: Vector3, color: Color3, material: Enum.Material?)
		return Parts.block(model, name, cf * CFrame.new(offset), size, color, material, { CanCollide = false, Anchored = false, Massless = true })
	end
	part("Cargo", Vector3.new(0, 6.2, 3), Vector3.new(7.4, 8, 13), bodyColor)
	part("CargoStripe", Vector3.new(0, 3.4, 3), Vector3.new(7.5, 1, 13.1), accent)
	part("Cab", Vector3.new(0, 4.4, -6.6), Vector3.new(7, 5.6, 5), accent)
	part("Windshield", Vector3.new(0, 5.6, -9.12), Vector3.new(6, 2.4, 0.2), C.Glass, Enum.Material.Glass)
	part("Bumper", Vector3.new(0, 1.9, -9.3), Vector3.new(7.2, 1, 0.6), C.DarkMetal, Enum.Material.Metal)
	part("Grille", Vector3.new(0, 3.2, -9.12), Vector3.new(3.4, 1.4, 0.15), C.DarkMetal, Enum.Material.DiamondPlate)
	part("SideWindowL", Vector3.new(-3.52, 5.4, -6.9), Vector3.new(0.1, 1.8, 2.6), C.Glass, Enum.Material.Glass)
	part("SideWindowR", Vector3.new(3.52, 5.4, -6.9), Vector3.new(0.1, 1.8, 2.6), C.Glass, Enum.Material.Glass)
	part("MirrorL", Vector3.new(-4.0, 5.2, -8.6), Vector3.new(0.5, 1.0, 0.3), C.DarkMetal)
	part("MirrorR", Vector3.new(4.0, 5.2, -8.6), Vector3.new(0.5, 1.0, 0.3), C.DarkMetal)
	part("RoofLights", Vector3.new(0, 7.35, -7.6), Vector3.new(4, 0.35, 0.5), Color3.fromRGB(255, 170, 40), Enum.Material.Neon)
	part("CargoDoorLine", Vector3.new(0, 6.2, 9.52), Vector3.new(0.12, 7.6, 0.05), C.DarkMetal)
	part("Taillight", Vector3.new(-3.2, 2.6, 9.52), Vector3.new(0.8, 1.1, 0.1), Color3.fromRGB(220, 30, 30), Enum.Material.Neon)
	part("Taillight", Vector3.new(3.2, 2.6, 9.52), Vector3.new(0.8, 1.1, 0.1), Color3.fromRGB(220, 30, 30), Enum.Material.Neon)
	part("Headlight", Vector3.new(-2.6, 2.9, -9.15), Vector3.new(1.2, 0.8, 0.2), Color3.fromRGB(255, 250, 220), Enum.Material.Neon)
	part("Headlight", Vector3.new(2.6, 2.9, -9.15), Vector3.new(1.2, 0.8, 0.2), Color3.fromRGB(255, 250, 220), Enum.Material.Neon)
	for _, side in { -1, 1 } do
		local panel = part("SidePanel", Vector3.new(side * 3.75, 6.6, 3), Vector3.new(0.1, 5, 11), bodyColor)
		local gui = Instance.new("SurfaceGui")
		gui.Face = side > 0 and Enum.NormalId.Right or Enum.NormalId.Left
		gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		gui.PixelsPerStud = 20
		gui.LightInfluence = 0.3
		gui.Parent = panel
		local label = Instance.new("TextLabel")
		label.Size = UDim2.fromScale(1, 1)
		label.BackgroundTransparency = 1
		label.Text = "🥙 KEBAB EMPIRE\nLieferdienst"
		label.TextScaled = true
		label.Font = Enum.Font.FredokaOne
		label.TextColor3 = premium and C.Gold or C.Red
		label.Parent = gui
	end
	for _, wx in { -3.4, 3.4 } do
		for _, wz in { -6.5, 1, 7 } do
			Parts.cylinderH(model, "Wheel", cf * CFrame.new(wx, 1.5, wz), 1.2, 3, C.Black, nil, { CanCollide = false, Anchored = false, Massless = true })
		end
	end
	for _, child in model:GetChildren() do
		if child:IsA("BasePart") and child ~= root then
			local weld = Instance.new("WeldConstraint")
			weld.Part0 = root
			weld.Part1 = child
			weld.Parent = child
		end
	end
	model.PrimaryPart = root
	model.Parent = self.model
	return model
end

-- Einfache Halle: Boden, vier Waende, Glasband an der Front, Flachdach mit Attika
function Builder:hall(x1: number, x2: number, z1: number, z2: number, height: number, opts: { [string]: any })
	local wall = opts.wall or C.Cream
	local trim = opts.trim or C.Red
	local front = opts.front -- "+x" | "-x" | "-z" | "+z" (Seite mit dem Glasband)
	-- Eingang: standardmaessig in der Front, mit opts.doorSide auf einer anderen Seite
	local doorSide = if opts.noDoor then nil else (opts.doorSide or front)
	local t = 1.2
	self:box("Floor", x1, x2, FLOOR, FLOOR + 0.6, z1, z2, opts.floor or C.Stone, Enum.Material.Concrete)
	local y0 = FLOOR + 0.6
	local glassBottom = y0 + (opts.sill or 3)
	local glassTop = y0 + height - (opts.header or 4)
	local accent = opts.accent or wall:Lerp(Color3.new(0, 0, 0), 0.22)

	-- Seiten-Koordinaten: u = entlang der Wand, d = Abstand nach aussen (d < 0 = Wandinneres)
	local function sideFrame(side: string)
		local alongX = side == "-z" or side == "+z"
		local face = (side == "-x" and x1) or (side == "+x" and x2) or (side == "-z" and z1) or z2
		local dir = (side == "-x" or side == "-z") and -1 or 1
		local u1, u2 = (alongX and x1 or z1), (alongX and x2 or z2)
		return alongX, face, dir, u1, u2
	end
	local function sideBox(side: string, name: string, a1: number, a2: number, y1: number, y2: number, d1: number, d2: number, color: Color3, material: Enum.Material?, props: { [string]: any }?)
		local alongX, face, dir = sideFrame(side)
		local f1, f2 = face + dir * d1, face + dir * d2
		if alongX then
			return self:box(name, a1, a2, y1, y2, math.min(f1, f2), math.max(f1, f2), color, material, props)
		end
		return self:box(name, math.min(f1, f2), math.max(f1, f2), y1, y2, a1, a2, color, material, props)
	end

	-- Tuer-Lage (echte Oeffnung in der Wand, 5,2 Studs breit)
	local doorMid, doorTop = 0, 0
	local DOOR_HALF = 2.6
	if doorSide then
		local _, _, _, du1, du2 = sideFrame(doorSide)
		doorMid = (du1 + du2) / 2 + (if doorSide == front then opts.doorOffset or 0 else 0)
		doorTop = y0 + math.min(8, height - 2)
	end

	-- Wandstueck zwischen a1..a2 und yA..yB; die Front hat unten Wand, dann Glas, oben Wand
	local function wallSpan(side: string, a1: number, a2: number, yA: number, yB: number)
		if a2 - a1 < 0.05 or yB - yA < 0.05 then
			return
		end
		if side ~= front then
			sideBox(side, "Wall", a1, a2, yA, yB, -t, 0, wall, opts.material)
			return
		end
		for _, piece in { { "WallLower", y0, glassBottom }, { "Window", glassBottom, glassTop }, { "WallUpper", glassTop, y0 + height } } do
			local lo, hi = math.max(yA, piece[2]), math.min(yB, piece[3])
			if hi - lo > 0.05 then
				if piece[1] == "Window" then
					local alongX, face, dir = sideFrame(side)
					local f1, f2 = face - dir * t, face
					if alongX then
						self:glass("Window", a1, a2, lo, hi, math.min(f1, f2), math.max(f1, f2), opts.tint)
					else
						self:glass("Window", math.min(f1, f2), math.max(f1, f2), lo, hi, a1, a2, opts.tint)
					end
				else
					sideBox(side, piece[1], a1, a2, lo, hi, -t, 0, wall, opts.material)
				end
			end
		end
	end
	for _, side in { "-x", "+x", "-z", "+z" } do
		local _, _, _, u1, u2 = sideFrame(side)
		if side == doorSide then
			-- etwas breiter ausschneiden: Pfosten und Sturz verdecken die Schnittkanten
			local cut = DOOR_HALF + 0.3
			wallSpan(side, u1, doorMid - cut, y0, y0 + height)
			wallSpan(side, doorMid + cut, u2, y0, y0 + height)
			wallSpan(side, doorMid - cut, doorMid + cut, doorTop + 0.3, y0 + height)
		else
			wallSpan(side, u1, u2, y0, y0 + height)
		end
	end

	-- Fassadendetails: Sockel (an der Tuer unterbrochen), Ecklisenen, Fensterrahmen
	for _, side in { "-x", "+x", "-z", "+z" } do
		local alongX, _, _, u1, u2 = sideFrame(side)
		-- wie bisher: Laengsseiten (z) ueber die Ecken, Querseiten (x) dazwischen
		local a1, a2 = if alongX then u1 - 0.15 else u1 + 0.6, if alongX then u2 + 0.15 else u2 - 0.6
		if side == doorSide then
			sideBox(side, "Plinth", a1, doorMid - 3.2, y0 - 0.1, y0 + 1.2, -0.6, 0.15, accent, Enum.Material.Concrete)
			sideBox(side, "Plinth", doorMid + 3.2, a2, y0 - 0.1, y0 + 1.2, -0.6, 0.15, accent, Enum.Material.Concrete)
		else
			sideBox(side, "Plinth", a1, a2, y0 - 0.1, y0 + 1.2, -0.6, 0.15, accent, Enum.Material.Concrete)
		end
	end
	for _, cx in { x1, x2 } do
		for _, cz in { z1, z2 } do
			self:box("Pilaster", cx - 0.9, cx + 0.9, y0, y0 + height, cz - 0.9, cz + 0.9, accent)
		end
	end
	if front and glassTop - glassBottom > 1.5 then
		local _, _, _, u1, u2 = sideFrame(front)
		local span = u2 - u1
		local count = math.max(2, math.floor(span / 7))
		local doorInFront = doorSide == front
		for i = 1, count - 1 do
			local u = u1 + span * i / count
			if not (doorInFront and math.abs(u - doorMid) < 3.6 and glassBottom < doorTop) then
				sideBox(front, "Mullion", u - 0.18, u + 0.18, glassBottom, glassTop, -0.05, 0.12, C.DarkMetal, Enum.Material.Metal)
			end
		end
		if doorInFront and glassBottom - 0.3 < doorTop then
			sideBox(front, "Sill", u1 + 0.9, doorMid - 3.2, glassBottom - 0.3, glassBottom, -0.05, 0.35, accent)
			sideBox(front, "Sill", doorMid + 3.2, u2 - 0.9, glassBottom - 0.3, glassBottom, -0.05, 0.35, accent)
		else
			sideBox(front, "Sill", u1 + 0.9, u2 - 0.9, glassBottom - 0.3, glassBottom, -0.05, 0.35, accent)
		end
	end

	-- Eingang: Rahmen (zwei Pfosten + Sturz), Schiebetuer ohne Kollision, Vordach, Lampen
	if doorSide then
		local side = doorSide
		local mid = doorMid
		local alongX, face, dir = sideFrame(side)
		sideBox(side, "DoorFrame", mid - 3.2, mid - DOOR_HALF, y0, doorTop + 0.6, -t - 0.1, 0.3, accent)
		sideBox(side, "DoorFrame", mid + DOOR_HALF, mid + 3.2, y0, doorTop + 0.6, -t - 0.1, 0.3, accent)
		sideBox(side, "DoorFrame", mid - DOOR_HALF, mid + DOOR_HALF, doorTop, doorTop + 0.6, -t - 0.1, 0.3, accent)
		-- zweifluegelige Schiebetuer (oeffnet automatisch, Client-Animation)
		local axis = if alongX then Vector3.xAxis else Vector3.zAxis
		local leftDoor = sideBox(side, "Door", mid - DOOR_HALF, mid, y0, doorTop, 0.25, 0.4, Color3.fromRGB(70, 110, 140), Enum.Material.Glass, { Transparency = 0.25 })
		local rightDoor = sideBox(side, "Door", mid, mid + DOOR_HALF, y0, doorTop, 0.25, 0.4, Color3.fromRGB(70, 110, 140), Enum.Material.Glass, { Transparency = 0.25 })
		self:autoDoor(leftDoor, -axis, 2.4)
		self:autoDoor(rightDoor, axis, 2.4)
		sideBox(side, "DoorHandle", mid - 0.6, mid - 0.3, y0 + 3, y0 + 4.2, 0.4, 0.6, C.Metal, Enum.Material.Metal, { CanCollide = false })
		sideBox(side, "DoorHandle", mid + 0.3, mid + 0.6, y0 + 3, y0 + 4.2, 0.4, 0.6, C.Metal, Enum.Material.Metal, { CanCollide = false })
		sideBox(side, "Canopy", mid - 4.2, mid + 4.2, doorTop + 0.7, doorTop + 1.2, 0, 3.2, trim)
		for _, s2 in { -1, 1 } do
			local lampPart = sideBox(side, "WallLamp", mid + s2 * 3.9 - 0.3, mid + s2 * 3.9 + 0.3, doorTop - 1.2, doorTop - 0.4, 0, 0.5, Color3.fromRGB(255, 236, 190), Enum.Material.Neon, { CanCollide = false })
			lampPart:AddTag("KebabLampBulb")
		end
		sideBox(side, "Doormat", mid - 2.5, mid + 2.5, FLOOR, FLOOR + 0.1, 0.4, 2.4, Color3.fromRGB(150, 40, 40), Enum.Material.Fabric)
		local outward = if alongX then Vector3.new(0, 0, dir) else Vector3.new(dir, 0, 0)
		local point = if alongX then Vector3.new(mid, y0, face) else Vector3.new(face, y0, mid)
		self:entrance(point, outward, 2 * DOOR_HALF)
		self:keepClearAround(point, outward, 2 * DOOR_HALF)
	end
	-- fuer Einrichtung/Deko (Builder:furnish, Builder:decorateEntrance)
	self.lastHall = { x1 = x1, x2 = x2, z1 = z1, z2 = z2, y0 = y0, t = t, height = height, front = front, sill = opts.sill or 3, doorSide = doorSide, doorMid = doorMid }
	-- Dach mit roter Attika
	local top = y0 + height
	-- Dach in der Akzentfarbe des Gebaeudes (von oben bunt statt grau)
	self:box("Roof", x1 - 0.5, x2 + 0.5, top, top + 1, z1 - 0.5, z2 + 0.5, opts.roof or trim:Lerp(Color3.new(1, 1, 1), 0.12))
	-- Dachtechnik (Klimageraet + Lueftungsrohr) bei groesseren Gebaeuden
	if not opts.noRoofUnits and (x2 - x1) > 30 and (z2 - z1) > 30 then
		local rx, rz = x1 + (x2 - x1) * 0.3, z1 + (z2 - z1) * 0.65
		self:box("RoofUnit", rx - 3, rx + 3, top + 1, top + 3.6, rz - 2.5, rz + 2.5, C.Metal, Enum.Material.DiamondPlate)
		self:cyl("RoofFan", rx, rz, top + 3.6, top + 3.9, 3.6, C.DarkMetal, Enum.Material.Metal)
		self:cyl("Vent", x1 + (x2 - x1) * 0.7, z1 + (z2 - z1) * 0.3, top + 1, top + 4, 1.2, C.Metal, Enum.Material.Metal)
	end
	self:box("Parapet", x1 - 0.8, x2 + 0.8, top + 1, top + 2.4, z1 - 0.8, z1 + 0.4, trim)
	self:box("Parapet", x1 - 0.8, x2 + 0.8, top + 1, top + 2.4, z2 - 0.4, z2 + 0.8, trim)
	self:box("Parapet", x1 - 0.8, x1 + 0.4, top + 1, top + 2.4, z1 + 0.4, z2 - 0.4, trim)
	self:box("Parapet", x2 - 0.4, x2 + 0.8, top + 1, top + 2.4, z1 + 0.4, z2 - 0.4, trim)
	-- Deckenlicht
	local lamp = self:glow("CeilingLight", (x1 + x2) / 2 - 3, (x1 + x2) / 2 + 3, top - 0.5, top - 0.2, (z1 + z2) / 2 - 3, (z1 + z2) / 2 + 3, Color3.fromRGB(255, 244, 220))
	Parts.light(lamp, Color3.fromRGB(255, 240, 215), math.max(x2 - x1, z2 - z1) * 0.7, 1, "spot")
	return top
end

-------------------------------------------------------------------------------
-- Einrichtung & Deko: fuellt Hallen innen (an den Waenden entlang) und stellt
-- draussen neben den Eingang Pflanzkuebel, Bank und Muelleimer.
-- Jedes Teil wird nur gesetzt, wenn an der Stelle noch nichts steht und es
-- nicht im Laufweg des Eingangs liegt (siehe Test geometry_idle.luau).
-------------------------------------------------------------------------------
local PLANT_COLORS = { Color3.fromRGB(80, 170, 70), Color3.fromRGB(60, 150, 90), Color3.fromRGB(110, 185, 60) }
local CRATE_COLORS = { Color3.fromRGB(196, 150, 96), Color3.fromRGB(176, 128, 80), Color3.fromRGB(214, 170, 110) }

-- Achsenparalleler Umriss eines Teils im Rahmen des Grundstuecks
local function localBounds(frame: CFrame, part: BasePart)
	local cf = frame:ToObjectSpace(part.CFrame)
	local s = part.Size
	local function half(axis: string): number
		return math.abs(cf.RightVector[axis]) * s.X / 2 + math.abs(cf.UpVector[axis]) * s.Y / 2 + math.abs(cf.LookVector[axis]) * s.Z / 2
	end
	local p = cf.Position
	local hx, hy, hz = half("X"), half("Y"), half("Z")
	return p.X - hx, p.X + hx, p.Y - hy, p.Y + hy, p.Z - hz, p.Z + hz
end

-- Umrisse aller Teile, die schon im Modell stehen (einmal erfasst; neue Deko-Stuecke
-- werden mit Builder:occupy eingetragen – das spart viel Rechenzeit)
function Builder:scanBounds()
	local list = {}
	for _, d in self.model:GetDescendants() do
		if d:IsA("BasePart") then
			table.insert(list, { localBounds(self.frame, d) })
		end
	end
	self.bounds = list
end

function Builder:occupy(x1: number, x2: number, y1: number, y2: number, z1: number, z2: number)
	if self.bounds then
		table.insert(self.bounds, { x1, x2, y1, y2, z1, z2 })
	end
end

-- Ist der Quader frei (keine Ueberschneidung mit Teilen dieses Modells, nicht im Eingang)?
function Builder:isFree(x1: number, x2: number, y1: number, y2: number, z1: number, z2: number): boolean
	local eps = 0.05
	for _, zone in self.keepClear or {} do
		if x1 < zone[2] and x2 > zone[1] and z1 < zone[4] and z2 > zone[3] then
			return false
		end
	end
	if not self.bounds then
		self:scanBounds()
	end
	for _, bounds in self.bounds do
		if x1 < bounds[2] - eps and x2 > bounds[1] + eps and y1 < bounds[4] - eps and y2 > bounds[3] + eps and z1 < bounds[6] - eps and z2 > bounds[5] + eps then
			return false
		end
	end
	return true
end

-- Laufweg vor/hinter einem Eingang freihalten (fuer alle folgenden Deko-Teile)
function Builder:keepClearAround(point: Vector3, outward: Vector3, width: number)
	self.keepClear = self.keepClear or {}
	local side = Vector3.new(-outward.Z, 0, outward.X)
	local a = point + outward * 5 + side * (width / 2 + 1.5)
	local c = point - outward * 10 - side * (width / 2 + 1.5)
	table.insert(self.keepClear, { math.min(a.X, c.X), math.max(a.X, c.X), math.min(a.Z, c.Z), math.max(a.Z, c.Z) })
end

-- Einzelne Deko-Stuecke (Grundflaeche x1..x2 / z1..z2, stehen auf y)
local function crateStack(b, x: number, z: number, y: number, seed: number)
	local n = 1 + seed % 3
	for i = 1, n do
		local s = 2.6 - i * 0.25
		local ox = if i == 2 then 0.3 else 0
		b:box("Crate", x - s / 2 + ox, x + s / 2 + ox, y + (i - 1) * 2.45, y + (i - 1) * 2.45 + 2.4, z - s / 2, z + s / 2, CRATE_COLORS[(seed + i) % #CRATE_COLORS + 1], Enum.Material.WoodPlanks)
	end
end

local function barrels(b, x: number, z: number, y: number, color: Color3)
	for i, o in { Vector2.new(-0.9, -0.9), Vector2.new(0.9, -0.9), Vector2.new(0, 0.8) } do
		b:cyl("Barrel", x + o.X, z + o.Y, y, y + 2.8, 1.7, if i == 3 then C.Metal else color, Enum.Material.Metal)
	end
end

local function plantPot(b, x: number, z: number, y: number, seed: number)
	b:cyl("PlantPot", x, z, y, y + 1.6, 2, Color3.fromRGB(176, 88, 62), Enum.Material.Brick)
	b:ball("Plant", x, y + 2.7, z, 2.6, PLANT_COLORS[seed % #PLANT_COLORS + 1], Enum.Material.Grass, { CanCollide = false })
end

local function desk(b, x: number, z: number, y: number, alongX: boolean)
	local w, d = if alongX then 5 else 2.6, if alongX then 2.6 else 5
	b:box("Desk", x - w / 2, x + w / 2, y + 2.4, y + 2.7, z - d / 2, z + d / 2, C.Wood, Enum.Material.WoodPlanks)
	b:box("DeskLeg", x - w / 2, x - w / 2 + 0.3, y, y + 2.4, z - d / 2, z - d / 2 + 0.3, C.DarkMetal, Enum.Material.Metal)
	b:box("DeskLeg", x + w / 2 - 0.3, x + w / 2, y, y + 2.4, z + d / 2 - 0.3, z + d / 2, C.DarkMetal, Enum.Material.Metal)
	b:box("Monitor", x - 0.8, x + 0.8, y + 2.7, y + 3.9, z - 0.15, z + 0.15, Color3.fromRGB(30, 34, 44), Enum.Material.SmoothPlastic)
	b:glow("Screen", x - 0.7, x + 0.7, y + 2.8, y + 3.8, z - 0.2, z - 0.16, Color3.fromRGB(110, 190, 255))
end

-- Regal mit Kisten (laeuft entlang u; alongX = Regal liegt in X-Richtung)
local function rack(b, x1: number, x2: number, z1: number, z2: number, y: number, seed: number)
	local color = Color3.fromRGB(230, 120, 40)
	for _, cx in { x1, x2 - 0.3 } do
		for _, cz in { z1, z2 - 0.3 } do
			b:box("RackPost", cx, cx + 0.3, y, y + 7.6, cz, cz + 0.3, color, Enum.Material.Metal)
		end
	end
	for level = 0, 2 do
		local ly = y + 0.4 + level * 3.4
		b:box("RackShelf", x1 + 0.02, x2 - 0.02, ly, ly + 0.25, z1 + 0.02, z2 - 0.02, Color3.fromRGB(70, 110, 170), Enum.Material.Metal)
		if level < 2 then
			local long = math.max(x2 - x1, z2 - z1)
			local boxes = math.max(1, math.floor(long / 2.6))
			for i = 1, boxes do
				if (i + level + seed) % 4 ~= 0 then
					local f = (i - 0.5) / boxes
					local bx = if x2 - x1 >= z2 - z1 then x1 + (x2 - x1) * f else (x1 + x2) / 2
					local bz = if x2 - x1 >= z2 - z1 then (z1 + z2) / 2 else z1 + (z2 - z1) * f
					b:box("RackBox", bx - 1, bx + 1, ly + 0.25, ly + 2.2, bz - 0.9, bz + 0.9, CRATE_COLORS[(i + level + seed) % #CRATE_COLORS + 1], Enum.Material.Cardboard)
				end
			end
		end
	end
end

-- Offenes Kuechenregal: Pfosten, drei Boeden, darauf bunte Glaeser/Dosen
local function shelfUnit(b, x1: number, x2: number, z1: number, z2: number, y: number, seed: number)
	local white = Color3.fromRGB(240, 238, 230)
	for _, cx in { x1, x2 - 0.25 } do
		for _, cz in { z1, z2 - 0.25 } do
			b:box("ShelfPost", cx, cx + 0.25, y, y + 6, cz, cz + 0.25, white)
		end
	end
	local colors = { Color3.fromRGB(220, 60, 50), Color3.fromRGB(250, 200, 60), Color3.fromRGB(110, 180, 80), C.White }
	local alongX = x2 - x1 >= z2 - z1
	local long = math.max(x2 - x1, z2 - z1)
	local count = math.max(1, math.floor((long - 0.6) / 1.2))
	for level = 0, 2 do
		local ly = y + 0.5 + level * 2
		b:box("ShelfBoard", x1 + 0.02, x2 - 0.02, ly, ly + 0.2, z1 + 0.02, z2 - 0.02, white)
		for i = 1, count do
			if (i + level + seed) % 5 ~= 0 then
				local f = (i - 0.5) / count
				local px = if alongX then x1 + 0.3 + (x2 - x1 - 0.6) * f else (x1 + x2) / 2
				local pz = if alongX then (z1 + z2) / 2 else z1 + 0.3 + (z2 - z1 - 0.6) * f
				b:cyl("Jar", px, pz, ly + 0.2, ly + 1.3, 0.8, colors[(i + level + seed) % #colors + 1], Enum.Material.SmoothPlastic, { CanCollide = false })
			end
		end
	end
end

-- Ein Stueck Deko an eine Wand-Stelle stellen (u = entlang der Wand, d = Abstand zur Innenseite)
local PROP_SETS = {
	industrial = { "rack", "crates", "barrels", "rack", "crates" },
	food = { "shelf", "plant", "crates", "shelf", "barrels" },
	office = { "desk", "plant", "desk", "cabinet", "plant" },
	shop = { "plant", "shelf", "plant", "crates" },
}

function Builder:furnish(kind: string)
	local hall = self.lastHall
	if not hall then
		return
	end
	local set = PROP_SETS[kind] or PROP_SETS.industrial
	self:scanBounds()
	local y = hall.y0
	local t = hall.t
	local ix1, ix2, iz1, iz2 = hall.x1 + t + 0.3, hall.x2 - t - 0.3, hall.z1 + t + 0.3, hall.z2 - t - 0.3
	local placed = 0
	local seed = math.floor(math.abs(hall.x1 + hall.z1)) % 7
	for _, side in { "-x", "+x", "-z", "+z" } do
		if side ~= hall.front or hall.sill and hall.sill >= 8 then
			local alongX = side == "-z" or side == "+z"
			local u1, u2 = if alongX then ix1 else iz1, if alongX then ix2 else iz2
			local depth = 3.2
			local u = u1 + 4
			local i = seed
			while u < u2 - 4 do
				i += 1
				local prop = set[i % #set + 1]
				local length = if prop == "rack" then 9 elseif prop == "shelf" then 6 elseif prop == "desk" then 6 else 3.4
				local a1, a2 = u, u + length
				local d1, d2
				if side == "-x" then
					d1, d2 = ix1, ix1 + depth
				elseif side == "+x" then
					d1, d2 = ix2 - depth, ix2
				elseif side == "-z" then
					d1, d2 = iz1, iz1 + depth
				else
					d1, d2 = iz2 - depth, iz2
				end
				local bx1, bx2, bz1, bz2
				if alongX then
					bx1, bx2, bz1, bz2 = a1, a2, d1, d2
				else
					bx1, bx2, bz1, bz2 = d1, d2, a1, a2
				end
				local height = if prop == "rack" then 8 elseif prop == "shelf" or prop == "cabinet" then 6.2 else 4.5
				if a2 < u2 and self:isFree(bx1, bx2, y, y + height, bz1, bz2) then
					local cx, cz = (bx1 + bx2) / 2, (bz1 + bz2) / 2
					if prop == "rack" then
						rack(self, bx1, bx2, bz1, bz2, y, i)
					elseif prop == "shelf" then
						shelfUnit(self, bx1 + (if alongX then 0 else 0.8), bx2 - (if alongX then 0 else 0.8), bz1 + (if alongX then 0.8 else 0), bz2 - (if alongX then 0.8 else 0), y, i)
					elseif prop == "crates" then
						crateStack(self, cx, cz, y, i)
					elseif prop == "barrels" then
						barrels(self, cx, cz, y, if i % 2 == 0 then C.Red else C.Blue)
					elseif prop == "plant" then
						plantPot(self, cx, cz, y, i)
					elseif prop == "desk" then
						desk(self, cx, cz, y, alongX)
					elseif prop == "cabinet" then
						self:box("Cabinet", bx1 + 0.4, bx2 - 0.4, y, y + 6, bz1 + 0.4, bz2 - 0.4, Color3.fromRGB(150, 156, 170), Enum.Material.Metal)
					end
					self:occupy(bx1, bx2, y, y + height, bz1, bz2)
					placed += 1
				end
				u = a2 + 2.5
			end
		end
	end
	-- Haengelampen und Bodenmarkierungen in grossen Hallen
	local w, d = ix2 - ix1, iz2 - iz1
	-- Mitte grosser Industriehallen: Paletten mit Kisten und ein Gabelstapler
	if kind == "industrial" and w > 30 and d > 30 then
		local forklift = false
		for _, fx in { 0.3, 0.5, 0.7 } do
			for _, fz in { 0.35, 0.65 } do
				local px, pz = ix1 + w * fx, iz1 + d * fz
				if not forklift and self:isFree(px - 3, px + 3, y, y + 5, pz - 2, pz + 2) then
					forklift = true
					self:occupy(px - 3, px + 3, y, y + 5, pz - 2, pz + 2)
					self:box("ForkliftBody", px - 1.6, px + 1.6, y + 0.8, y + 2.6, pz - 1.3, pz + 1.3, C.Yellow, Enum.Material.SmoothPlastic)
					self:box("ForkliftSeat", px - 0.4, px + 1, y + 2.6, y + 3.4, pz - 0.7, pz + 0.7, C.Black)
					self:box("ForkliftCage", px - 0.6, px + 1.5, y + 4.6, y + 4.8, pz - 1.2, pz + 1.2, C.DarkMetal, Enum.Material.Metal)
					for _, cz in { -1.1, 1.1 } do
						self:box("ForkliftPost", px + 1.3, px + 1.5, y + 2.6, y + 4.6, pz + cz - 0.1, pz + cz + 0.1, C.DarkMetal, Enum.Material.Metal)
						self:box("Fork", px - 3, px - 1.6, y + 0.3, y + 0.5, pz + cz * 0.6 - 0.2, pz + cz * 0.6 + 0.2, C.DarkMetal, Enum.Material.Metal)
					end
					self:box("ForkliftMast", px - 1.9, px - 1.6, y + 0.3, y + 4.8, pz - 1, pz + 1, C.DarkMetal, Enum.Material.Metal)
					for _, wx in { -1, 1 } do
						for _, wz in { -1.35, 1.35 } do
							self:cyl("ForkliftWheel", px + wx, pz + wz, y, y + 1.3, 1.3, C.Black, Enum.Material.SmoothPlastic)
						end
					end
				elseif self:isFree(px - 2.4, px + 2.4, y, y + 5, pz - 2.4, pz + 2.4) then
					self:occupy(px - 2.4, px + 2.4, y, y + 5, pz - 2.4, pz + 2.4)
					self:box("Pallet", px - 2.2, px + 2.2, y, y + 0.6, pz - 2.2, pz + 2.2, C.Wood, Enum.Material.WoodPlanks)
					for i, o in { Vector2.new(-1, -1), Vector2.new(1, -1), Vector2.new(-1, 1), Vector2.new(1, 1) } do
						self:box("PalletBox", px + o.X - 0.95, px + o.X + 0.95, y + 0.6, y + 2.5, pz + o.Y - 0.95, pz + o.Y + 0.95, CRATE_COLORS[i % #CRATE_COLORS + 1], Enum.Material.Cardboard)
					end
					self:box("PalletBox", px - 0.95, px + 0.95, y + 2.5, y + 4.4, pz - 0.95, pz + 0.95, CRATE_COLORS[2], Enum.Material.Cardboard)
				end
			end
		end
	end
	if w > 30 and d > 30 and hall.height >= 12 then
		for _, fx in { 0.3, 0.7 } do
			for _, fz in { 0.3, 0.7 } do
				local lx, lz = ix1 + w * fx, iz1 + d * fz
				local top = y + hall.height
				if self:isFree(lx - 1.4, lx + 1.4, top - 4, top - 0.01, lz - 1.4, lz + 1.4) then
					self:occupy(lx - 1.4, lx + 1.4, top - 4, top - 0.01, lz - 1.4, lz + 1.4)
					self:box("LampCable", lx - 0.08, lx + 0.08, top - 3, top - 0.01, lz - 0.08, lz + 0.08, C.DarkMetal, Enum.Material.Metal, { CanCollide = false })
					local shade = self:cyl("LampShade", lx, lz, top - 3.6, top - 3, 2.6, Color3.fromRGB(60, 64, 74), Enum.Material.Metal, { CanCollide = false })
					local bulb = self:glow("LampBulb", lx - 0.6, lx + 0.6, top - 3.75, top - 3.6, lz - 0.6, lz + 0.6, Color3.fromRGB(255, 244, 214))
					bulb:AddTag("KebabLampBulb")
					shade.CastShadow = false
				end
			end
		end
		if kind == "industrial" then
			-- gelbe Laufweg-Markierung (flach, ohne Kollision)
			local my = y + 0.02
			for _, line in { { ix1 + 4.5, ix2 - 4.5, iz1 + 4.5, iz1 + 4.8 }, { ix1 + 4.5, ix2 - 4.5, iz2 - 4.8, iz2 - 4.5 } } do
				if self:isFree(line[1], line[2], my, my + 0.04, line[3], line[4]) then
					self:box("FloorLine", line[1], line[2], my, my + 0.04, line[3], line[4], C.Yellow, Enum.Material.SmoothPlastic, { CanCollide = false, CastShadow = false })
				end
			end
		end
	end
	return placed
end

-- Draussen neben dem Eingang: Pflanzkuebel links/rechts, Bank, Muelleimer
function Builder:decorateEntrance(seed: number?)
	local hall = self.lastHall
	if not hall or not hall.doorSide then
		return
	end
	local side = hall.doorSide
	local alongX = side == "-z" or side == "+z"
	local face = (side == "-x" and hall.x1) or (side == "+x" and hall.x2) or (side == "-z" and hall.z1) or hall.z2
	local dir = (side == "-x" or side == "-z") and -1 or 1
	local y = FLOOR
	local function at(u: number, dist: number): (number, number)
		local f = face + dir * dist
		if alongX then
			return u, f
		end
		return f, u
	end
	local mid = hall.doorMid
	self:scanBounds()
	for i, offset in { -6.5, 6.5 } do
		local x, z = at(mid + offset, 1.8)
		if self:isFree(x - 1.2, x + 1.2, y, y + 4, z - 1.2, z + 1.2) then
			self:occupy(x - 1.2, x + 1.2, y, y + 4, z - 1.2, z + 1.2)
			plantPot(self, x, z, y, (seed or 0) + i)
		end
	end
	local bx, bz = at(mid + 11, 1.6)
	local w = 2.2
	local bx1, bx2 = if alongX then bx - w else bx - 0.7, if alongX then bx + w else bx + 0.7
	local bz1, bz2 = if alongX then bz - 0.7 else bz - w, if alongX then bz + 0.7 else bz + w
	if self:isFree(bx1, bx2, y, y + 3, bz1, bz2) then
		self:occupy(bx1, bx2, y, y + 3, bz1, bz2)
		self:box("BenchSeat", bx1, bx2, y + 1.6, y + 1.9, bz1, bz2, C.Wood, Enum.Material.WoodPlanks)
		self:box("BenchLeg", bx1, bx1 + 0.4, y, y + 1.6, bz1, bz2, C.DarkMetal, Enum.Material.Metal)
		self:box("BenchLeg", bx2 - 0.4, bx2, y, y + 1.6, bz1, bz2, C.DarkMetal, Enum.Material.Metal)
	end
	local tx, tz = at(mid - 10.5, 1.4)
	if self:isFree(tx - 0.8, tx + 0.8, y, y + 2.6, tz - 0.8, tz + 0.8) then
		self:cyl("TrashBin", tx, tz, y, y + 2.4, 1.5, Color3.fromRGB(50, 120, 70), Enum.Material.Metal)
		self:cyl("TrashLid", tx, tz, y + 2.4, y + 2.6, 1.7, C.DarkMetal, Enum.Material.Metal)
	end
end

-- Rolltor in einer Wand
function Builder:rollDoor(x1: number, x2: number, z1: number, z2: number, height: number)
	self:box("RollDoor", x1, x2, FLOOR + 0.6, FLOOR + 0.6 + height, z1, z2, Color3.fromRGB(150, 156, 164), Enum.Material.CorrodedMetal)
end

-- Foerderband (Laengsrichtung X oder Z), Pakete werden vom Client bewegt
function Builder:conveyor(x1: number, x2: number, z1: number, z2: number, y: number, itemColor: Color3, itemSize: Vector3)
	local alongX = math.abs(x2 - x1) >= math.abs(z2 - z1)
	self:box("BeltFrame", x1, x2, y - 1.2, y - 0.2, z1, z2, C.DarkMetal, Enum.Material.Metal)
	local belt = self:box("Belt", x1, x2, y - 0.2, y, z1, z2, C.Black, Enum.Material.Rubber)
	belt:SetAttribute("AlongX", alongX)
	belt:AddTag("KebabConveyor")
	-- Beine
	local count = math.max(2, math.floor((alongX and math.abs(x2 - x1) or math.abs(z2 - z1)) / 8))
	for i = 0, count do
		local f = i / count
		local lx = alongX and (x1 + (x2 - x1) * f) or (x1 + x2) / 2
		local lz = alongX and (z1 + z2) / 2 or (z1 + (z2 - z1) * f)
		self:box("BeltLeg", lx - 0.3, lx + 0.3, FLOOR + 0.6, y - 1.2, lz - 0.3, lz + 0.3, C.Metal, Enum.Material.Metal)
	end
	-- Ware auf dem Band (wird vom Client entlang des Bands verschoben)
	local length = alongX and math.abs(x2 - x1) or math.abs(z2 - z1)
	local items = math.max(2, math.floor(length / 7))
	for i = 0, items - 1 do
		local f = (i + 0.5) / items
		local ix = alongX and (math.min(x1, x2) + math.abs(x2 - x1) * f) or (x1 + x2) / 2
		local iz = alongX and (z1 + z2) / 2 or (math.min(z1, z2) + math.abs(z2 - z1) * f)
		local item = Parts.block(self.model, "BeltItem", self:cf(ix, y + itemSize.Y / 2, iz), itemSize, itemColor, nil, { CanCollide = false })
		-- Start- und Endpunkt des Bands in Weltkoordinaten: der Client bewegt die Ware
		local fromLocal = alongX and Vector3.new(math.min(x1, x2) + 1, y + itemSize.Y / 2, iz) or Vector3.new(ix, y + itemSize.Y / 2, math.min(z1, z2) + 1)
		local toLocal = alongX and Vector3.new(math.max(x1, x2) - 1, y + itemSize.Y / 2, iz) or Vector3.new(ix, y + itemSize.Y / 2, math.max(z1, z2) - 1)
		item:SetAttribute("From", self.frame:PointToWorldSpace(fromLocal))
		item:SetAttribute("To", self.frame:PointToWorldSpace(toLocal))
		item:SetAttribute("Phase", f)
		item:AddTag("KebabBeltItem")
	end
	return belt
end

-- Rauchender Schornstein
function Builder:chimney(x: number, z: number, bottom: number, height: number, diameter: number)
	self:cyl("Chimney", x, z, bottom, bottom + height, diameter, C.Brick, Enum.Material.Brick)
	self:cyl("ChimneyRing", x, z, bottom + height - 1.5, bottom + height - 0.5, diameter + 0.6, C.Red)
	local top = self:box("SmokeSource", x - 0.5, x + 0.5, bottom + height, bottom + height + 0.2, z - 0.5, z + 0.5, C.Black, nil, { Transparency = 1, CanCollide = false })
	local smoke = Instance.new("ParticleEmitter")
	smoke.Name = "Smoke"
	smoke.Rate = 6
	smoke.Lifetime = NumberRange.new(4, 6)
	smoke.Speed = NumberRange.new(4, 6)
	smoke.SpreadAngle = Vector2.new(10, 10)
	smoke.Acceleration = Vector3.new(2, 1, 0)
	smoke.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 2), NumberSequenceKeypoint.new(1, diameter * 1.6) })
	smoke.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.35), NumberSequenceKeypoint.new(1, 1) })
	smoke.Color = ColorSequence.new(Color3.fromRGB(220, 220, 225))
	smoke.Parent = top
end

-- Kleiner Tisch mit Stuehlen und Sonnenschirm
function Builder:patioTable(x: number, z: number, y: number, umbrella: Color3)
	self:cyl("TableLeg", x, z, y, y + 2.6, 0.5, C.DarkMetal, Enum.Material.Metal)
	self:cyl("TableTop", x, z, y + 2.6, y + 2.9, 4.4, C.White)
	for i = 0, 3 do
		local angle = i * math.pi / 2
		local sx, sz = x + math.cos(angle) * 3.4, z + math.sin(angle) * 3.4
		self:box("Stool", sx - 0.8, sx + 0.8, y, y + 1.8, sz - 0.8, sz + 0.8, C.Wood, Enum.Material.Wood)
	end
	self:cyl("UmbrellaPole", x, z, y + 2.9, y + 9, 0.3, C.White)
	self:cyl("Umbrella", x, z, y + 8.6, y + 9.1, 10, umbrella, Enum.Material.Fabric)
	self:cyl("UmbrellaTop", x, z, y + 9.1, y + 9.8, 5, umbrella, Enum.Material.Fabric)
end

-------------------------------------------------------------------------------
-- GRUPPE: Verkaufsgebaeude (Stand -> Laden -> Restaurant)
-------------------------------------------------------------------------------
local function salesTrim(ctx): Color3
	return ctx.passes.GoldenStand and C.Gold or C.Red
end

local function buildStand(b, ctx)
	local trim = salesTrim(ctx)
	local x1, x2, z1, z2 = -78, -60, 60, 80
	local deck = FLOOR + 0.8
	b:box("Deck", x1, x2 + 1, FLOOR, deck, z1, z2, C.Wood, Enum.Material.WoodPlanks)
	-- Rueck- und Seitenwaende
	b:box("BackWall", x1, x1 + 0.8, deck, deck + 10, z1, z2, C.Cream)
	-- Seitenwand mit Personaleingang (zwischen Spiess und Theke)
	local gate1, gate2 = -67.5, -63.5
	b:box("SideWall", x1, gate1, deck, deck + 10, z1, z1 + 0.8, C.Cream)
	b:box("SideWall", gate2, x2, deck, deck + 10, z1, z1 + 0.8, C.Cream)
	b:box("SideWall", gate1, gate2, deck + 7.75, deck + 10, z1, z1 + 0.8, C.Cream)
	b:box("SideWall", x1, x2, deck, deck + 10, z2 - 0.8, z2, C.Cream)
	b:box("SideStripe", x1, gate1 - 0.2, deck + 1, deck + 2, z1 - 0.05, z1 + 0.85, trim)
	b:box("SideStripe", gate2 + 0.2, x2, deck + 1, deck + 2, z1 - 0.05, z1 + 0.85, trim)
	b:box("GateFrame", gate1 - 0.4, gate1 + 0.05, deck, deck + 7.9, z1 - 0.15, z1 + 0.95, trim)
	b:box("GateFrame", gate2 - 0.05, gate2 + 0.4, deck, deck + 7.9, z1 - 0.15, z1 + 0.95, trim)
	b:box("GateFrame", gate1 + 0.05, gate2 - 0.05, deck + 7.6, deck + 7.9, z1 - 0.15, z1 + 0.95, trim)
	b:sign("StaffSign", (gate1 + gate2) / 2, deck + 8.8, z1 - 0.2, 4, 1, "PERSONAL", "-z", { background = C.DarkRed, pixelsPerStud = 40 })
	b:entrance(Vector3.new((gate1 + gate2) / 2, deck, z1), Vector3.new(0, 0, -1), gate2 - gate1)
	b:box("SideStripe", x1, x2, deck + 1, deck + 2, z2 - 0.85, z2 + 0.05, trim)
	-- Theke vorne mit Edelstahl-Arbeitsplatte
	b:box("Counter", x2 - 2, x2, deck, deck + 3.6, z1 + 0.8, z2 - 0.8, trim)
	b:box("CounterTop", x2 - 2.6, x2 + 0.8, deck + 3.6, deck + 4.0, z1 + 0.5, z2 - 0.5, C.Metal, Enum.Material.Metal)
	-- Dach + Markise
	b:box("Roof", x1 - 1, x2 + 1, deck + 10, deck + 10.8, z1 - 1, z2 + 1, trim)
	b:awning(x2 + 1, 1, z1, z2, deck + 10, 4.5, trim, C.White)
	b:sign("StandSign", x2 + 1.2, deck + 12.4, (z1 + z2) / 2, 16, 3.2, "🥙 DÖNER", "+x", { background = C.Yellow, textColor = C.DarkRed, pixelsPerStud = 25 })
	-- Arbeitsbereich: Spiess(e), Brettchen, Menue
	b:spit(-72, deck, 66, 1, 1, 0, ctx.passes.GoldenStand)
	if ctx.owned.second_spit then
		b:spit(-72, deck, 74, 1, 1, 0, ctx.passes.GoldenStand)
	end
	b:box("PrepTable", -70, -63, deck, deck + 3.4, 77, 79.2, C.Metal, Enum.Material.Metal)
	b:box("CuttingBoard", -68, -65, deck + 3.4, deck + 3.6, 77.4, 78.8, C.Wood)
	b:sign("MenuBoard", x1 + 0.9, deck + 7, (z1 + z2) / 2, 10, 3, "MENÜ  Döner • Dürüm • Box", "+x", { background = C.Black, textColor = C.Yellow, pixelsPerStud = 25 })
	if ctx.owned.sauce_bar then
		for i, color in { Color3.fromRGB(245, 245, 235), Color3.fromRGB(210, 40, 30), Color3.fromRGB(110, 170, 70) } do
			local z = 74 + i * 1.3
			b:cyl("SauceBottle", -61, z, deck + 4.0, deck + 5.4, 0.8, color)
		end
	end
	local light = b:glow("StandLight", -72, -66, deck + 9.6, deck + 9.9, 66, 74, Color3.fromRGB(255, 240, 210))
	Parts.light(light, Color3.fromRGB(255, 230, 190), 18, 1.2, "spot")
end

-- Laden und Restaurant teilen sich diesen Aufbau
local function buildStore(b, ctx, spec)
	local trim = salesTrim(ctx)
	local x1, x2, z1, z2 = spec.x1, Layout.COUNTER_FRONT_X, spec.z1, spec.z2
	local h = spec.height
	local floorTop = FLOOR + 0.8
	b:box("Floor", x1, x2, FLOOR, floorTop, z1, z2, Color3.fromRGB(230, 225, 215), Enum.Material.Marble)
	-- Waende hinten und seitlich
	b:box("BackWall", x1, x1 + 1, floorTop, floorTop + h, z1, z2, spec.wall)
	-- Seitenwand zur Strasse mit echter Eingangsoeffnung (Tuer bei doorX)
	local doorX = x2 - 8
	b:box("SideWall", x1, doorX - 3.1, floorTop, floorTop + h, z1, z1 + 1, spec.wall)
	b:box("SideWall", doorX + 3.1, x2, floorTop, floorTop + h, z1, z1 + 1, spec.wall)
	b:box("SideWall", doorX - 3.1, doorX + 3.1, floorTop + 8.7, floorTop + h, z1, z1 + 1, spec.wall)
	b:box("SideWall", x1, x2, floorTop, floorTop + h, z2 - 1, z2, spec.wall)
	-- Front (zur Einfahrt): Theke durchgehend, Pfeiler, Verkaufsfenster, Glas
	b:box("FrontCounter", x2 - 1.5, x2, floorTop, floorTop + 3.6, z1 + 1, z2 - 1, trim)
	b:box("FrontCounterTop", x2 - 2, x2 + 1, floorTop + 3.6, floorTop + 4, z1 + 1, z2 - 1, C.Metal, Enum.Material.Metal)
	local openings = {}
	for _, z in spec.slots do
		table.insert(openings, { z - 5, z + 5 })
	end
	local cursor = z1 + 1
	local windowTop = floorTop + h - 4
	for _, opening in openings do
		if opening[1] - cursor > 0.5 then
			b:glass("ShopWindow", x2 - 0.6, x2, floorTop + 4, windowTop, cursor, opening[1])
		end
		b:box("Pillar", x2 - 1, x2, floorTop + 4, windowTop, opening[1] - 0.6, opening[1], spec.wall)
		b:box("Pillar", x2 - 1, x2, floorTop + 4, windowTop, opening[2], opening[2] + 0.6, spec.wall)
		b:awning(x2, 1, opening[1], opening[2], windowTop + 0.5, 4, trim, C.White)
		b:sign("WindowLabel", x2 + 0.35, floorTop + 2.2, (opening[1] + opening[2]) / 2, 6, 1.4, "BESTELLUNG", "+x", { background = C.DarkRed, pixelsPerStud = 30 })
		cursor = opening[2] + 0.6
	end
	if z2 - 1 - cursor > 0.5 then
		b:glass("ShopWindow", x2 - 0.6, x2, floorTop + 4, windowTop, cursor, z2 - 1)
	end
	b:box("FrontHeader", x2 - 1, x2, windowTop, floorTop + h, z1, z2, spec.wall)
	-- Gaeste-Eingang an der Seite (zur Strasse hin) mit Vordach und Lampen:
	-- Rahmen aus zwei Pfosten und Sturz, dazwischen frei (man kann hineingehen)
	b:box("EntranceFrame", doorX - 3.4, doorX - 2.8, floorTop, floorTop + 9, z1 - 0.3, z1 + 1.1, trim)
	b:box("EntranceFrame", doorX + 2.8, doorX + 3.4, floorTop, floorTop + 9, z1 - 0.3, z1 + 1.1, trim)
	b:box("EntranceFrame", doorX - 2.8, doorX + 2.8, floorTop + 8.4, floorTop + 9, z1 - 0.3, z1 + 1.1, trim)
	b:entrance(Vector3.new(doorX, floorTop, z1), Vector3.new(0, 0, -1), 5.6)
	local entranceLeft = b:glass("EntranceDoor", doorX - 2.8, doorX, floorTop, floorTop + 8.4, z1 - 0.35, z1 - 0.2, Color3.fromRGB(90, 140, 170))
	local entranceRight = b:glass("EntranceDoor", doorX, doorX + 2.8, floorTop, floorTop + 8.4, z1 - 0.35, z1 - 0.2, Color3.fromRGB(90, 140, 170))
	b:autoDoor(entranceLeft, -Vector3.xAxis, 2.6)
	b:autoDoor(entranceRight, Vector3.xAxis, 2.6)
	b:box("EntranceCanopy", doorX - 4.5, doorX + 4.5, floorTop + 9.2, floorTop + 9.7, z1 - 3.5, z1, trim)
	b:box("EntranceMat", doorX - 2.6, doorX + 2.6, FLOOR, FLOOR + 0.9, z1 - 2.6, z1 - 0.3, Color3.fromRGB(150, 40, 40), Enum.Material.Fabric)
	b:sign("OpenSign", doorX + 3.6 + 1.1, floorTop + 6, z1 - 0.4, 2, 1.2, "OFFEN", "-z", { background = C.Black, textColor = Color3.fromRGB(80, 255, 120), pixelsPerStud = 40 })
	-- Dach, Attika, grosses Schild
	local top = floorTop + h
	b:box("Roof", x1 - 0.6, x2 + 0.6, top, top + 1, z1 - 0.6, z2 + 0.6, trim:Lerp(Color3.new(1, 1, 1), 0.12))
	b:box("Parapet", x2 - 0.2, x2 + 1, top + 1, top + 3, z1 - 0.6, z2 + 0.6, trim)
	b:box("Parapet", x1 - 0.6, x1 + 0.6, top + 1, top + 3, z1 - 0.6, z2 + 0.6, trim)
	b:box("Parapet", x1 - 0.6, x2 + 1, top + 1, top + 3, z1 - 0.6, z1 + 0.6, trim)
	b:box("Parapet", x1 - 0.6, x2 + 1, top + 1, top + 3, z2 - 0.6, z2 + 0.6, trim)
	b:sign("StoreSign", x2 + 1.4, top + 4.5, (z1 + z2) / 2, math.min(46, (z2 - z1) - 6), 6, spec.title, "+x", { background = C.Yellow, textColor = C.DarkRed, pixelsPerStud = 14 })
	-- Kueche hinter der Theke: Spiesse an der Rueckwand
	local spits = spec.spits + (ctx.owned.second_spit and 1 or 0)
	for i = 1, spits do
		local z = z1 + (z2 - z1) * (i / (spits + 1))
		b:spit(x1 + 5, floorTop, z, 1.1, 1, 0, ctx.passes.GoldenStand)
	end
	b:box("PrepCounter", x2 - 9, x2 - 6, floorTop, floorTop + 3.4, z1 + 9, z2 - 4, C.Metal, Enum.Material.Metal)
	if ctx.owned.drinks_fridge then
		local fz1 = z1 + 2
		b:box("Fridge", x1 + 1, x1 + 5, floorTop, floorTop + 8, fz1, fz1 + 6, C.White)
		b:glass("FridgeDoor", x1 + 5, x1 + 5.2, floorTop + 0.5, floorTop + 7.5, fz1 + 0.5, fz1 + 5.5, Color3.fromRGB(180, 230, 255))
		for row = 0, 3 do
			for col = 0, 2 do
				local cz = fz1 + 1.5 + col * 1.5
				local colors = { Color3.fromRGB(220, 40, 40), Color3.fromRGB(40, 120, 220), Color3.fromRGB(250, 200, 40) }
				b:cyl("Can", x1 + 4.2, cz, floorTop + 1 + row * 1.7, floorTop + 2.2 + row * 1.7, 0.7, colors[col + 1])
			end
		end
		local fridgeLight = b:glow("FridgeLight", x1 + 4.6, x1 + 4.9, floorTop + 7.4, floorTop + 7.6, fz1 + 0.6, fz1 + 5.4, Color3.fromRGB(200, 240, 255))
		fridgeLight.Transparency = 0.2
	end
	if ctx.owned.sauce_bar then
		for i, color in { Color3.fromRGB(245, 245, 235), Color3.fromRGB(210, 40, 30), Color3.fromRGB(110, 170, 70), Color3.fromRGB(240, 200, 60) } do
			b:cyl("SauceBottle", x2 - 7.5, z1 + 9 + i * 1.6, floorTop + 3.4, floorTop + 4.8, 0.8, color)
		end
	end
	b:sign("MenuBoard", x1 + 1.1, floorTop + h - 5, (z1 + z2) / 2, math.min(24, (z2 - z1) - 10), 4, "Döner • Dürüm • Lahmacun • Pommes", "+x", { background = C.Black, textColor = C.Yellow, pixelsPerStud = 20 })
	for i = 1, 3 do
		local z = z1 + (z2 - z1) * i / 4
		local lamp = b:glow("CeilingLight", x1 + 6, x2 - 6, floorTop + h - 0.5, floorTop + h - 0.2, z - 1, z + 1, Color3.fromRGB(255, 244, 220))
		if i == 2 then
			Parts.light(lamp, Color3.fromRGB(255, 236, 200), 40, 1.2, "spot")
		end
	end
	return top
end

local function buildShop(b, ctx)
	buildStore(b, ctx, {
		x1 = -110, z1 = 45, z2 = 115, height = 16,
		slots = Layout.SlotZ[2], spits = 2,
		wall = C.Cream, title = "🥙 DÖNERLADEN",
	})
	-- Sitzbank vor dem Laden
	b:box("PlanterBox", -58, -56, Layout.PAVE_TOP, Layout.PAVE_TOP + 1.6, 44, 50, C.Brick, Enum.Material.Brick)
	b:ball("Bush", -57, Layout.PAVE_TOP + 2.4, 47, 3, C.DarkGrass, Enum.Material.Grass)
end

local function buildRestaurant(b, ctx)
	local top = buildStore(b, ctx, {
		x1 = -150, z1 = 20, z2 = 150, height = 22,
		slots = Layout.SlotZ[3], spits = 4,
		wall = Color3.fromRGB(245, 228, 200), title = "🥙 KEBAB EMPIRE RESTAURANT",
	})
	-- Gastraum mit Tischen hinter grossen Fenstern
	for _, z in { 32, 136 } do
		for _, x in { -128, -112 } do
			b:box("DiningTable", x - 2, x + 2, FLOOR + 0.8, FLOOR + 3.6, z - 3, z + 3, C.Wood, Enum.Material.Wood)
		end
	end
	-- Dachaufbauten: Klimageraete und Kuechenabluft
	for _, z in { 45, 105 } do
		b:box("AirUnit", -140, -132, top + 1, top + 5, z - 5, z + 5, C.Metal, Enum.Material.DiamondPlate)
		b:cyl("Fan", -136, z, top + 5, top + 5.4, 6, C.DarkMetal, Enum.Material.Metal)
	end
	b:chimney(-140, 75, top + 1, 8, 3)
	-- Leuchtstreifen unter der Attika
	b:glow("NeonStrip", -59.4, -59, top - 0.8, top - 0.3, 21, 149, ctx.passes.GoldenStand and C.Gold or Color3.fromRGB(255, 80, 60))
end

local function buildSales(b, ctx)
	local tier = ctx.stats.tier
	if tier >= 3 then
		buildRestaurant(b, ctx)
	elseif tier == 2 then
		buildShop(b, ctx)
	elseif tier == 1 then
		buildStand(b, ctx)
	else
		return false
	end
	-- Hinweisschild am Kundenplatz
	b:sign("QueueSign", -26, Layout.PAVE_TOP + 5, 24, 8, 2, "🧍 Warteschlange", "-z", { background = C.DarkWood, pixelsPerStud = 25 })
	b:box("QueueSignPost", -26.3, -25.7, Layout.PAVE_TOP, Layout.PAVE_TOP + 4, 24.4, 25, C.DarkMetal, Enum.Material.Metal)
	return true
end

-------------------------------------------------------------------------------
-- GRUPPEN: Dekoration
-------------------------------------------------------------------------------
local function buildSignPylon(b, ctx)
	local zone = Layout.Zones.signPylon
	local cx, cz = (zone.x1 + zone.x2) / 2, (zone.z1 + zone.z2) / 2
	b:box("PylonBase", cx - 5, cx + 5, FLOOR, FLOOR + 1.5, cz - 3, cz + 3, C.Stone, Enum.Material.Concrete)
	b:box("PylonLeg", cx - 4, cx - 3, FLOOR + 1.5, FLOOR + 16, cz - 0.5, cz + 0.5, C.DarkMetal, Enum.Material.Metal)
	b:box("PylonLeg", cx + 3, cx + 4, FLOOR + 1.5, FLOOR + 16, cz - 0.5, cz + 0.5, C.DarkMetal, Enum.Material.Metal)
	-- Leuchtkasten, beidseitig beschriftet (Strasse und Grundstueck)
	b:box("LightBox", cx - 5.5, cx + 5.5, FLOOR + 16, FLOOR + 27, cz - 1, cz + 1, salesTrim(ctx))
	b:sign("PylonFront", cx, FLOOR + 21.5, cz - 1.35, 10, 10, "🥙\nDÖNER\n24/7", "-z", { background = C.Yellow, textColor = C.DarkRed, pixelsPerStud = 25, padding = 0.05 })
	b:sign("PylonBack", cx, FLOOR + 21.5, cz + 1.35, 10, 10, "🥙\nKEBAB\nEMPIRE", "+z", { background = C.Yellow, textColor = C.DarkRed, pixelsPerStud = 25, padding = 0.05 })
	local top = b:glow("PylonTop", cx - 5.5, cx + 5.5, FLOOR + 27, FLOOR + 27.6, cz - 1.1, cz + 1.1, Color3.fromRGB(255, 120, 60))
	Parts.light(top, Color3.fromRGB(255, 180, 90), 26, 1.4)
	return true
end

local function buildFlowerBeds(b, ctx)
	local rng = Random.new(1000 + ctx.plotIndex)
	local hw = Layout.PLOT_WIDTH / 2
	for _, range in { { -hw + 10, -64 }, { 44, hw - 10 } } do
		local x = range[1]
		while x + 26 <= range[2] do
			Parts.flowerBed(b.model, b:cf(x + 13, FLOOR, 10), 26, 5, rng)
			x += 34
		end
	end
	-- Pflanzkuebel an der Einfahrt
	for _, x in { -24, 24 } do
		for _, z in { 12, 160 } do
			b:cyl("Planter", x, z, FLOOR, FLOOR + 2.2, 4, C.Brick, Enum.Material.Brick)
			b:ball("Shrub", x, FLOOR + 3.4, z, 4, C.DarkGrass, Enum.Material.Grass)
		end
	end
	return true
end

local function buildFlags(b, ctx)
	for _, x in { -23, 23 } do
		-- rechts endet die Reihe vor der Laderampe (dort fahren Lieferwagen)
		local rows = x < 0 and { 175, 235, 295, 355, 415 } or { 175, 235, 295 }
		for _, z in rows do
			b:cyl("FlagPole", x, z, FLOOR, FLOOR + 30, 0.6, C.White, Enum.Material.Metal)
			b:ball("PoleTop", x, FLOOR + 30.4, z, 1, C.Gold, Enum.Material.Metal)
			local dir = x < 0 and 1 or -1
			b:box("FlagCloth", x, x + dir * 0.15, FLOOR + 23, FLOOR + 29, z, z + 9, (z // 60) % 2 == 0 and C.Red or C.Yellow, Enum.Material.Fabric, { CanCollide = false })
			b:sign("FlagEmblem", x + dir * 0.2, FLOOR + 26, z + 4.5, 4, 4, "🥙", dir > 0 and "+x" or "-x", { background = C.White, collide = false, pixelsPerStud = 25 })
		end
	end
	return true
end

local function buildStringLights(b, ctx)
	-- Lichterketten ueber Terrasse und Kundenplatz
	local runs = {
		{ Vector3.new(-286, 0, 24), Vector3.new(-174, 0, 24) },
		{ Vector3.new(-286, 0, 116), Vector3.new(-174, 0, 116) },
		{ Vector3.new(-286, 0, 24), Vector3.new(-286, 0, 116) },
		{ Vector3.new(-174, 0, 24), Vector3.new(-174, 0, 116) },
		{ Vector3.new(-56, 0, 22), Vector3.new(-56, 0, 148) },
	}
	local poleTop = FLOOR + 13
	local poles = {}
	for _, run in runs do
		for _, p in run do
			local key = p.X .. ":" .. p.Z
			if not poles[key] then
				poles[key] = true
				local base = p.X == -56 and Layout.PAVE_TOP or FLOOR
				b:cyl("LightPole", p.X, p.Z, base, poleTop, 0.5, C.DarkWood, Enum.Material.Wood)
			end
		end
		local a, c = run[1], run[2]
		local bulbs = math.floor((c - a).Magnitude / 6)
		for i = 0, bulbs do
			local f = i / bulbs
			local sag = math.sin(f * math.pi) * 2
			local p = a:Lerp(c, f)
			local bulb = b:ball("Bulb", p.X, poleTop - 0.4 - sag, p.Z, 0.8, (i % 3 == 0) and Color3.fromRGB(255, 200, 120) or Color3.fromRGB(255, 240, 200), Enum.Material.Neon, { CanCollide = false, CastShadow = false })
			bulb:AddTag("KebabLampBulb")
			if i % 6 == 3 then
				local light = Parts.light(bulb, Color3.fromRGB(255, 210, 150), 16, 0.8)
				light.Enabled = false
				light:AddTag("KebabLampLight")
			end
		end
	end
	return true
end

-------------------------------------------------------------------------------
-- GRUPPE: Sitzterrasse
-------------------------------------------------------------------------------
local function buildSeating(b, ctx)
	local z = Layout.Zones.seating
	local deckTop = FLOOR + 0.6
	b:box("Deck", z.x1, z.x2, FLOOR, deckTop, z.z1, z.z2, C.Wood, Enum.Material.WoodPlanks)
	-- Hecke rundherum mit Durchgang Richtung Einfahrt
	b:box("Hedge", z.x1, z.x2, deckTop, deckTop + 3, z.z1, z.z1 + 2, C.DarkGrass, Enum.Material.Grass)
	b:box("Hedge", z.x1, z.x2, deckTop, deckTop + 3, z.z2 - 2, z.z2, C.DarkGrass, Enum.Material.Grass)
	b:box("Hedge", z.x1, z.x1 + 2, deckTop, deckTop + 3, z.z1 + 2, z.z2 - 2, C.DarkGrass, Enum.Material.Grass)
	b:box("Hedge", z.x2 - 2, z.x2, deckTop, deckTop + 3, z.z1 + 2, 55, C.DarkGrass, Enum.Material.Grass)
	b:box("Hedge", z.x2 - 2, z.x2, deckTop, deckTop + 3, 85, z.z2 - 2, C.DarkGrass, Enum.Material.Grass)
	local colors = { C.Red, C.Yellow, C.Green, C.Blue }
	local i = 0
	for _, tx in { -268, -238, -208 } do
		for _, tz in { 45, 95 } do
			i += 1
			b:patioTable(tx, tz, deckTop, colors[(i - 1) % #colors + 1])
		end
	end
	b:sign("TerraceSign", z.x2 + 0.4, deckTop + 6, 70, 14, 3, "☀ TERRASSE", "+x", { background = C.Green, pixelsPerStud = 20 })
	b:box("TerraceSignPost", z.x2 - 0.2, z.x2 + 0.2, deckTop, deckTop + 4.5, 69.6, 70.4, C.DarkWood)
	return true
end

-------------------------------------------------------------------------------
-- GRUPPE: Profikueche (mit Fritteuse und Salatstation)
-------------------------------------------------------------------------------
local function buildKitchen(b, ctx)
	local z = Layout.Zones.kitchen
	local top = b:hall(z.x1, z.x2, z.z1, z.z2, 14, { front = "+x", wall = Color3.fromRGB(255, 238, 175), sill = 2.5, header = 2.5, trim = salesTrim(ctx) })
	b:sign("KitchenSign", z.x2 + 1, top + 4, (z.z1 + z.z2) / 2, 30, 4.5, "👨‍🍳 PROFIKÜCHE", "+x", { background = C.DarkRed, pixelsPerStud = 16 })
	local y = FLOOR + 0.6
	-- Arbeitsstationen aus Edelstahl
	b:box("SteelCounter", -146, -142, y, y + 3.4, 170, 230, C.Metal, Enum.Material.Metal)
	b:box("SteelCounter", -120, -100, y, y + 3.4, 196, 202, C.Metal, Enum.Material.Metal)
	b:box("Hood", -148, -138, y + 10, y + 13, 172, 228, C.Metal, Enum.Material.Metal)
	b:spit(-144, y + 3.4, 180, 0.9, 1, 0)
	b:spit(-144, y + 3.4, 192, 0.9, 1, 0)
	-- Grillplatte
	b:box("Griddle", -146, -142, y + 3.4, y + 3.8, 206, 222, C.DarkMetal, Enum.Material.Metal)
	b:glow("GriddleHeat", -145.6, -142.4, y + 3.8, y + 3.9, 207, 221, Color3.fromRGB(255, 120, 40)).Transparency = 0.5
	if ctx.owned.fryer then
		b:box("Fryer", -132, -124, y, y + 4.2, 170, 178, C.Metal, Enum.Material.DiamondPlate)
		for _, fz in { 172, 176 } do
			b:box("FryerOil", -131, -125, y + 4.2, y + 4.3, fz - 1.4, fz + 1.4, Color3.fromRGB(230, 170, 40), Enum.Material.Neon)
			b:box("Basket", -130.5, -125.5, y + 4.4, y + 5.6, fz - 1.2, fz + 1.2, C.Metal, Enum.Material.Metal, { Transparency = 0.4 })
		end
		b:box("FriesStation", -122, -118, y, y + 3.4, 171, 177, C.Metal, Enum.Material.Metal)
		b:box("FriesTray", -121.6, -118.4, y + 3.4, y + 3.9, 171.5, 176.5, C.Bread)
		b:sign("FryerLabel", -123.9, y + 3, 174, 4, 1, "POMMES", "+x", { background = C.Yellow, textColor = C.DarkRed, pixelsPerStud = 40 })
	end
	if ctx.owned.veggie_station then
		b:box("SaladBar", -132, -122, y, y + 3.4, 214, 230, C.Metal, Enum.Material.Metal)
		local veggies = {
			Color3.fromRGB(100, 190, 80),
			Color3.fromRGB(220, 50, 40),
			Color3.fromRGB(245, 245, 235),
			Color3.fromRGB(140, 60, 150),
			Color3.fromRGB(250, 200, 70),
		}
		for i, color in veggies do
			local vz = 214 + i * 2.7
			b:box("VeggieBin", -130, -124, y + 3.4, y + 4.2, vz - 1.1, vz + 1.1, color, Enum.Material.Sand)
		end
		b:box("SneezeGuard", -127.2, -126.8, y + 4.2, y + 6.5, 214.5, 229.5, C.Glass, Enum.Material.Glass, { Transparency = 0.5 })
	end
	b:chimney(-140, 230, top + 1, 7, 2.6)
	-- Einrichtung innen, Deko am Eingang
	b:furnish("food")
	b:decorateEntrance()
	return true
end

-------------------------------------------------------------------------------
-- GRUPPE: Parkplatz
-------------------------------------------------------------------------------
local function buildParking(b, ctx)
	local z = Layout.Zones.parking
	b:box("ParkingLot", Layout.DRIVE_HALF, z.x2, Layout.ROAD_TOP - 1.6, Layout.ROAD_TOP, z.z1, z.z2, C.Asphalt, Enum.Material.Asphalt)
	local carColors = { Color3.fromRGB(200, 40, 40), Color3.fromRGB(40, 90, 200), C.White, Color3.fromRGB(40, 40, 46), Color3.fromRGB(240, 190, 40), Color3.fromRGB(60, 160, 90) }
	local spot = 0
	for _, row in { { z1 = 22, z2 = 42, carZ = 32, dir = 1 }, { z1 = 108, z2 = 128, carZ = 118, dir = -1 } } do
		for x = 34, 142, 12 do
			b:box("ParkLine", x - 0.25, x + 0.25, Layout.ROAD_TOP - 0.1, Layout.ROAD_TOP + 0.1, row.z1, row.z2, C.White, nil, { CanCollide = false })
			if x + 12 <= 146 then
				spot += 1
				if spot % 3 ~= 0 then
					local cf = b:cf(x + 6, Layout.ROAD_TOP, row.carZ) * (row.dir > 0 and CFrame.new() or CFrame.Angles(0, math.pi, 0))
					b:car(cf, carColors[(spot - 1) % #carColors + 1])
				end
			end
		end
	end
	b:sign("ParkingSign", 26, FLOOR + 9, 76, 6, 6, "🅿", "-x", { background = C.Blue, pixelsPerStud = 25 })
	b:box("ParkingPost", 26.6, 27.2, FLOOR, FLOOR + 6, 75.7, 76.3, C.DarkMetal, Enum.Material.Metal)
	for _, lz in { 60, 92 } do
		Parts.lamp(b.model, b:cf(146, Layout.ROAD_TOP, lz).Position, b:cf(0, 0, 0):VectorToWorldSpace(Vector3.new(-1, 0, 0)), false)
	end
	return true
end

-------------------------------------------------------------------------------
-- GRUPPE: Drive-In
-------------------------------------------------------------------------------
local function buildDriveThru(b, ctx)
	local z = Layout.Zones.drivethru
	-- Fahrspur als "U"
	b:box("Lane", z.x1, z.x1 + 14, Layout.ROAD_TOP - 1.6, Layout.ROAD_TOP, z.z1, z.z2, C.Asphalt, Enum.Material.Asphalt)
	b:box("Lane", z.x1 + 14, z.x2, Layout.ROAD_TOP - 1.6, Layout.ROAD_TOP, z.z2 - 14, z.z2, C.Asphalt, Enum.Material.Asphalt)
	b:box("Lane", z.x2 - 14, z.x2, Layout.ROAD_TOP - 1.6, Layout.ROAD_TOP, z.z1, z.z2 - 14, C.Asphalt, Enum.Material.Asphalt)
	-- Schalterhaeuschen in der Mitte
	local bx1, bx2, bz1, bz2 = z.x1 + 30, z.x2 - 30, z.z1 + 10, z.z2 - 30
	local top = b:hall(bx1, bx2, bz1, bz2, 11, { front = "-x", doorSide = "-z", wall = Color3.fromRGB(255, 226, 170), trim = salesTrim(ctx) })
	b:awning(bx1, -1, bz1 + 4, bz2 - 4, FLOOR + 10, 3.5, salesTrim(ctx), C.White)
	b:sign("DriveSign", (bx1 + bx2) / 2, top + 4, bz1 - 1, 34, 5, "🚗 DRIVE-IN", "-z", { background = C.Red, textColor = C.Yellow, pixelsPerStud = 14 })
	-- Menuetafel an der Spur
	b:box("MenuPost", z.x1 + 16, z.x1 + 17, FLOOR, FLOOR + 6, 104, 105, C.DarkMetal, Enum.Material.Metal)
	b:sign("DriveMenu", z.x1 + 16.6, FLOOR + 8, 104.5, 8, 4, "MENÜ", "-x", { background = C.Black, textColor = C.Yellow, pixelsPerStud = 25 })
	-- Ein Auto wartet am Schalter
	b:car(b:cf(z.x1 + 7, Layout.ROAD_TOP, 70), Color3.fromRGB(40, 110, 200))
	-- Einrichtung innen, Deko am Eingang
	b:furnish("food")
	b:decorateEntrance()
	return true
end

-------------------------------------------------------------------------------
-- GRUPPEN: Produktion
-------------------------------------------------------------------------------
local function buildColdStorage(b, ctx)
	local z = Layout.Zones.coldstorage
	local top = b:hall(z.x1 + 4, z.x2 - 4, z.z1 + 6, z.z2 - 10, 18, { front = "+x", wall = Color3.fromRGB(200, 232, 255), trim = C.Blue, sill = 13, header = 2, tint = Color3.fromRGB(190, 225, 255) })
	-- Rippenstruktur (Isolierpaneele)
	for x = z.x1 + 8, z.x2 - 8, 8 do
		b:box("Rib", x - 0.3, x + 0.3, FLOOR + 0.6, top, z.z1 + 5.4, z.z1 + 6, Color3.fromRGB(205, 212, 220))
	end
	b:rollDoor(z.x2 - 4.2, z.x2 - 3.6, 160, 176, 11)
	b:rollDoor(z.x2 - 4.2, z.x2 - 3.6, 190, 206, 11)
	for _, x in { z.x1 + 20, z.x1 + 50, z.x1 + 80 } do
		b:box("CoolingUnit", x - 6, x + 6, top + 1, top + 5, 196, 212, C.Metal, Enum.Material.DiamondPlate)
		b:cyl("CoolingFan", x, 204, top + 5, top + 5.4, 7, C.DarkMetal, Enum.Material.Metal)
	end
	b:sign("ColdSign", z.x2 - 3.4, top - 1.5, 168, 26, 4, "❄ KÜHLHAUS", "+x", { background = C.Blue, pixelsPerStud = 16 })
	-- Paletten mit Zutaten
	for i, color in { C.Bread, Color3.fromRGB(110, 180, 80), C.Meat } do
		local pz = 140
		local px = z.x1 + 16 + i * 14
		b:box("Pallet", px - 4, px + 4, FLOOR, FLOOR + 0.8, pz + 1, pz + 5, C.Wood, Enum.Material.WoodPlanks)
		b:box("Crates", px - 3.6, px + 3.6, FLOOR + 0.8, FLOOR + 4, pz + 1.4, pz + 4.6, color, Enum.Material.Cardboard)
	end
	-- Einrichtung innen, Deko am Eingang
	b:furnish("industrial")
	b:decorateEntrance()
	return true
end

local function buildProduction(b, ctx)
	local z = Layout.Zones.production
	local built = false
	if ctx.owned.meat_line then
		built = true
		local x1, x2 = z.x1, -180
		local top = b:hall(x1, x2, z.z1, z.z2, 16, { front = "-z", wall = Color3.fromRGB(255, 206, 196), trim = C.Red, sill = 3, header = 3 })
		b:sign("MeatSign", (x1 + x2) / 2, top + 4, z.z1 - 1, 40, 5, "🍖 FLEISCHPRODUKTION", "-z", { background = C.DarkRed, pixelsPerStud = 14 })
		local y = FLOOR + 0.6
		b:conveyor(x1 + 10, x2 - 10, 280, 284, y + 3.6, C.Meat, Vector3.new(2, 3.4, 2))
		b:conveyor(x1 + 10, x2 - 10, 306, 310, y + 3.6, C.Meat, Vector3.new(2, 3.4, 2))
		b:box("Grinder", x1 + 4, x1 + 12, y, y + 7, 272, 290, C.Metal, Enum.Material.DiamondPlate)
		b:cyl("GrinderHopper", x1 + 8, 281, y + 7, y + 10, 5, C.Metal, Enum.Material.Metal)
		b:box("Seasoner", x2 - 14, x2 - 6, y, y + 6, 298, 316, C.Red, Enum.Material.Metal)
		b:chimney(x1 + 12, z.z2 - 8, top + 1, 9, 3)
		b:furnish("food")
		b:decorateEntrance(1)
	end
	if ctx.owned.bread_oven then
		built = true
		local x1, x2 = -170, z.x2
		local top = b:hall(x1, x2, z.z1, z.z2, 16, { front = "+x", wall = Color3.fromRGB(255, 214, 168), trim = C.Orange, sill = 3, header = 3 })
		b:sign("BreadSign", x2 + 1, top + 4, (z.z1 + z.z2) / 2, 34, 5, "🫓 BÄCKEREI", "+x", { background = C.Orange, pixelsPerStud = 14 })
		local y = FLOOR + 0.6
		for _, oz in { 268, 292, 316 } do
			b:box("Oven", -166, -150, y, y + 9, oz - 7, oz + 7, C.Brick, Enum.Material.Brick)
			b:glow("OvenFire", -150.2, -149.9, y + 2, y + 5, oz - 4, oz + 4, Color3.fromRGB(255, 120, 30))
		end
		b:conveyor(-146, -70, 290, 294, y + 3.6, C.Bread, Vector3.new(3, 0.5, 3))
		b:box("DoughMixer", -100, -90, y, y + 6, 266, 276, C.Metal, Enum.Material.Metal)
		b:cyl("MixerBowl", -95, 271, y + 6, y + 8, 7, C.Metal, Enum.Material.Metal)
		b:chimney(-160, z.z2 - 8, top + 1, 10, 3)
		b:furnish("food")
		b:decorateEntrance(2)
	end
	return built
end

local function buildFactory(b, ctx)
	local z = Layout.Zones.factory
	local top = b:hall(z.x1, z.x2, z.z1, z.z2, 28, { front = "-x", wall = Color3.fromRGB(214, 98, 62), material = Enum.Material.Brick, trim = C.DarkMetal, sill = 10, header = 5, roof = Color3.fromRGB(205, 60, 50), noRoofUnits = true })
	-- Sheddach-Optik: Oberlichtreihen
	for zz = z.z1 + 15, z.z2 - 15, 30 do
		b:box("Skylight", z.x1 + 10, z.x2 - 10, top + 1, top + 3.5, zz - 4, zz + 4, C.Glass, Enum.Material.Glass, { Transparency = 0.3 })
	end
	b:sign("FactorySign", z.x1 - 1.2, top + 6, (z.z1 + z.z2) / 2, 80, 9, "🏭 KEBAB EMPIRE FABRIK", "-x", { background = C.DarkRed, textColor = C.Yellow, pixelsPerStud = 10 })
	b:rollDoor(z.x1 - 0.1, z.x1 + 0.2, 160, 180, 14)
	b:rollDoor(z.x1 - 0.1, z.x1 + 0.2, 270, 290, 14)
	b:chimney(z.x2 - 20, z.z2 - 20, top + 1, 26, 6)
	b:chimney(z.x2 - 20, z.z2 - 45, top + 1, 22, 5)
	local y = FLOOR + 0.6
	-- Grosse Maschinen
	for _, mz in { 190, 230, 270 } do
		b:box("Machine", z.x1 + 30, z.x1 + 50, y, y + 12, mz - 8, mz + 8, Color3.fromRGB(70, 120, 180), Enum.Material.DiamondPlate)
		b:glow("MachineLight", z.x1 + 29.8, z.x1 + 30, y + 9, y + 10, mz - 5, mz + 5, Color3.fromRGB(80, 255, 120))
	end
	b:cyl("Tank", z.x2 - 30, 180, y, y + 20, 14, C.Metal, Enum.Material.Metal)
	b:cyl("Tank", z.x2 - 30, 205, y, y + 20, 14, C.Metal, Enum.Material.Metal)
	if ctx.owned.conveyor then
		b:conveyor(z.x1 + 56, z.x2 - 45, 190, 194, y + 4, C.Cream, Vector3.new(3, 2.4, 3))
		b:conveyor(z.x1 + 56, z.x2 - 45, 230, 234, y + 4, C.Cream, Vector3.new(3, 2.4, 3))
		b:conveyor(z.x1 + 56, z.x2 - 45, 270, 274, y + 4, C.Cream, Vector3.new(3, 2.4, 3))
	end
	-- Einrichtung innen, Deko am Eingang
	b:furnish("industrial")
	b:decorateEntrance()
	return true
end

local function buildPackaging(b, ctx)
	local z = Layout.Zones.packaging
	local top = b:hall(z.x1, z.x2, z.z1, z.z2, 16, { front = "-x", wall = Color3.fromRGB(190, 240, 212), trim = C.Orange, sill = 4, header = 3 })
	b:sign("PackSign", z.x1 - 1, top + 4, (z.z1 + z.z2) / 2, 40, 5, "📦 VERPACKUNG", "-x", { background = C.Orange, pixelsPerStud = 14 })
	local y = FLOOR + 0.6
	b:conveyor(z.x1 + 8, z.x2 - 8, 185, 189, y + 3.4, Color3.fromRGB(190, 150, 100), Vector3.new(3, 2.4, 3))
	b:box("Wrapper", z.x2 - 20, z.x2 - 8, y, y + 8, 196, 210, C.Metal, Enum.Material.DiamondPlate)
	for i = 0, 2 do
		for j = 0, 1 do
			b:box("BoxStack", z.x1 + 10 + i * 8, z.x1 + 16 + i * 8, y, y + 4, 160 + j * 8, 166 + j * 8, Color3.fromRGB(190, 150, 100), Enum.Material.Cardboard)
		end
	end
	-- Einrichtung innen, Deko am Eingang
	b:furnish("industrial")
	b:decorateEntrance()
	return true
end

local function buildWarehouse(b, ctx)
	local z = Layout.Zones.warehouse
	local top = b:hall(z.x1, z.x2, z.z1, z.z2, 24, { front = "-x", wall = Color3.fromRGB(90, 150, 205), trim = C.Yellow, sill = 4, header = 3, material = Enum.Material.CorrodedMetal, doorOffset = -25 })
	b:sign("WareSign", z.x1 - 1, top + 4, (z.z1 + z.z2) / 2, 40, 5, "🏬 LAGERHALLE", "-x", { background = C.DarkMetal, textColor = C.Yellow, pixelsPerStud = 14 })
	-- Wellblech-Optik: senkrechte Rippen an den Seitenwaenden
	for x = z.x1 + 3, z.x2 - 3, 3 do
		b:box("Rib", x - 0.2, x + 0.2, FLOOR + 1.8, top - 0.2, z.z1 - 0.25, z.z1, Color3.fromRGB(100, 110, 124), Enum.Material.CorrodedMetal)
		b:box("Rib", x - 0.2, x + 0.2, FLOOR + 1.8, top - 0.2, z.z2, z.z2 + 0.25, Color3.fromRGB(100, 110, 124), Enum.Material.CorrodedMetal)
	end
	-- Paletten vor dem Rolltor
	for i = 0, 2 do
		b:box("Pallet", z.x1 - 9, z.x1 - 3, FLOOR, FLOOR + 0.6, 296 + i * 7, 301 + i * 7, C.Wood, Enum.Material.WoodPlanks)
		b:box("PalletGoods", z.x1 - 8.6, z.x1 - 3.4, FLOOR + 0.6, FLOOR + 3.4, 296.4 + i * 7, 300.6 + i * 7, Color3.fromRGB(190, 150, 100), Enum.Material.Cardboard)
	end
	b:rollDoor(z.x1 - 0.1, z.x1 + 0.2, 262, 292, 14)
	-- Hochregale (sichtbar durch das Glasband)
	local y = FLOOR + 0.6
	for _, rz in { 248, 306 } do
		b:box("RackPost", z.x1 + 8, z.x2 - 8, y, y + 20, rz - 0.4, rz + 0.4, C.Orange, Enum.Material.Metal, { Transparency = 0 })
		for level = 0, 3 do
			b:box("RackShelf", z.x1 + 8, z.x2 - 8, y + 2 + level * 5, y + 2.5 + level * 5, rz - 4, rz + 4, C.Blue, Enum.Material.Metal)
			b:box("RackGoods", z.x1 + 10, z.x2 - 10, y + 2.5 + level * 5, y + 5.5 + level * 5, rz - 3, rz + 3, Color3.fromRGB(190, 150, 100), Enum.Material.Cardboard)
		end
	end
	-- Gabelstapler
	b:box("ForkliftBody", z.x1 + 20, z.x1 + 26, y, y + 4, 274, 282, C.Yellow)
	b:box("ForkliftMast", z.x1 + 18.5, z.x1 + 19.5, y, y + 9, 275, 281, C.DarkMetal, Enum.Material.Metal)
	-- Einrichtung innen, Deko am Eingang
	b:furnish("industrial")
	b:decorateEntrance()
	return true
end

-------------------------------------------------------------------------------
-- GRUPPE: Laderampe + Lieferwagen
-------------------------------------------------------------------------------
Structures.TruckParking = {
	truck_1 = Vector3.new(48, 0, 345),
	truck_2 = Vector3.new(48, 0, 390),
}

local function buildDock(b, ctx)
	local z = Layout.Zones.dock
	b:box("Yard", Layout.DRIVE_HALF, 74, Layout.ROAD_TOP - 1.6, Layout.ROAD_TOP, z.z1, z.z2, C.Asphalt, Enum.Material.Asphalt)
	-- Rampe und Logistikgebaeude
	b:box("Ramp", 74, 84, FLOOR, FLOOR + 4.5, z.z1 + 5, z.z2 - 5, C.Stone, Enum.Material.Concrete)
	local top = b:hall(84, z.x2, z.z1 + 5, z.z2 - 5, 18, { front = "-x", doorSide = "-z", wall = Color3.fromRGB(216, 202, 255), trim = C.Red, sill = 15, header = 1.5 })
	for _, dz in { 340, 367, 394 } do
		b:rollDoor(83.8, 84.3, dz - 7, dz + 7, 12)
		b:box("DockBumper", 83.2, 84, FLOOR + 3, FLOOR + 5, dz - 7.5, dz - 6.5, C.Black)
		b:box("DockBumper", 83.2, 84, FLOOR + 3, FLOOR + 5, dz + 6.5, dz + 7.5, C.Black)
	end
	b:sign("DockSign", 83.4, top + 3.5, 367, 44, 5, "🚚 LOGISTIK & LIEFERUNG", "-x", { background = C.Red, pixelsPerStud = 14 })
	-- Parkmarkierungen fuer die Lieferwagen
	for _, pz in { 345, 390 } do
		b:box("BayLine", 28, 72, Layout.ROAD_TOP - 0.1, Layout.ROAD_TOP + 0.1, pz - 6, pz - 5.6, C.Yellow, nil, { CanCollide = false })
		b:box("BayLine", 28, 72, Layout.ROAD_TOP - 0.1, Layout.ROAD_TOP + 0.1, pz + 5.6, pz + 6, C.Yellow, nil, { CanCollide = false })
	end
	-- Lieferwagen (Nase zur Einfahrt = -X)
	for _, id in { "truck_1", "truck_2" } do
		if ctx.owned[id] then
			local p = Structures.TruckParking[id]
			local cf = b:cf(p.X, Layout.ROAD_TOP, p.Z) * CFrame.Angles(0, math.pi / 2, 0)
			local truck = b:truck(cf, ctx.passes.PremiumFleet == true, id == "truck_1" and "Truck1" or "Truck2")
			truck:SetAttribute("TruckId", id)
		end
	end
	-- Einrichtung innen, Deko am Eingang
	b:furnish("industrial")
	b:decorateEntrance()
	return true
end

local function buildHub(b, ctx)
	local z = Layout.Zones.hub
	local top = b:hall(z.x1, z.x2, z.z1, z.z2 - 30, 12, { front = "-z", wall = Color3.fromRGB(214, 255, 196), trim = C.Green, sill = 2, header = 2 })
	b:sign("HubSign", (z.x1 + z.x2) / 2, top + 3.5, z.z1 - 1, 50, 5, "🛵 ROLLER-LIEFERDIENST", "-z", { background = C.Green, pixelsPerStud = 14 })
	b:box("ScooterPad", z.x1, z.x2, FLOOR, FLOOR + 0.4, z.z2 - 28, z.z2, C.Pavement, Enum.Material.Concrete)
	local scooterColor = ctx.passes.PremiumFleet and C.Gold or C.Red
	for i = 0, 5 do
		local x = z.x1 + 10 + i * 13
		local sz = z.z2 - 14
		b:box("ScooterBody", x - 1, x + 1, FLOOR + 1.2, FLOOR + 2.6, sz - 2.5, sz + 2.5, scooterColor)
		b:box("ScooterBox", x - 1.4, x + 1.4, FLOOR + 2.6, FLOOR + 5, sz + 0.5, sz + 2.8, C.White)
		b:box("ScooterHandle", x - 1.5, x + 1.5, FLOOR + 3.8, FLOOR + 4.1, sz - 2.6, sz - 2.3, C.DarkMetal)
		b:box("ScooterStem", x - 0.2, x + 0.2, FLOOR + 1.2, FLOOR + 3.9, sz - 2.6, sz - 2.2, C.DarkMetal)
		for _, wz in { sz - 2.2, sz + 2.2 } do
			Parts.cylinderH(b.model, "ScooterWheel", b:cf(x, FLOOR + 0.9, wz), 0.6, 1.6, C.Black)
		end
	end
	-- Einrichtung innen, Deko am Eingang
	b:furnish("industrial")
	b:decorateEntrance()
	return true
end

-------------------------------------------------------------------------------
-- GRUPPEN: Zentrale, Helipad, Filialen, Grossfabrik, Monument
-------------------------------------------------------------------------------
local function buildHQ(b, ctx)
	local z = Layout.Zones.hq
	local x1, x2, z1, z2 = -270, -190, 385, 465
	local y = FLOOR
	b:box("HQPlaza", z.x1, z.x2, FLOOR, FLOOR + 0.6, z.z1, z.z2, C.Pavement, Enum.Material.Cobblestone)
	-- Turm: Glasfassade mit Geschossbaendern; im Erdgeschoss eine begehbare Lobby
	local floors = 11
	local floorHeight = 8
	local lobbyBottom = y + 1.2 -- Oberkante des untersten Geschossbands
	local lobbyTop = y + 0.6 + floorHeight - 0.4 -- Unterkante des zweiten Bands
	b:box("Core", x1 + 2, x2 - 2, lobbyTop, y + 0.6 + floors * floorHeight, z1 + 2, z2 - 2, Color3.fromRGB(60, 80, 110))
	b:glass("Facade", x1, x2, lobbyTop, y + 0.6 + floors * floorHeight, z1, z2, Color3.fromRGB(110, 170, 220))
	for f = 0, floors do
		local fy = y + 0.6 + f * floorHeight
		b:box("FloorBand", x1 - 0.4, x2 + 0.4, fy - 0.4, fy + 0.6, z1 - 0.4, z2 + 0.4, C.White)
	end
	-- Lobby: Glaswaende, Eingang auf der Seite zur Einfahrt (+x, z 420..430)
	local lobbyTint = Color3.fromRGB(150, 205, 240)
	b:glass("LobbyWall", x1, x1 + 0.6, lobbyBottom, lobbyTop, z1, z2, lobbyTint)
	b:glass("LobbyWall", x1 + 0.6, x2 - 0.6, lobbyBottom, lobbyTop, z1, z1 + 0.6, lobbyTint)
	b:glass("LobbyWall", x1 + 0.6, x2 - 0.6, lobbyBottom, lobbyTop, z2 - 0.6, z2, lobbyTint)
	b:glass("LobbyWall", x2 - 0.6, x2, lobbyBottom, lobbyTop, z1, 419.4, lobbyTint)
	b:glass("LobbyWall", x2 - 0.6, x2, lobbyBottom, lobbyTop, 430.6, z2, lobbyTint)
	b:box("DoorFrame", x2 - 0.8, x2 + 0.4, lobbyBottom, lobbyTop, 419.2, 420, C.White)
	b:box("DoorFrame", x2 - 0.8, x2 + 0.4, lobbyBottom, lobbyTop, 430, 430.8, C.White)
	b:entrance(Vector3.new(x2, lobbyBottom, 425), Vector3.new(1, 0, 0), 10)
	-- Einrichtung: Empfangstresen, Logo-Wand, Sitzecke, Pflanzen
	b:box("ReceptionDesk", x1 + 14, x1 + 18, lobbyBottom, lobbyBottom + 3.4, 414, 436, salesTrim(ctx))
	b:box("ReceptionTop", x1 + 13.6, x1 + 18.4, lobbyBottom + 3.4, lobbyBottom + 3.8, 413.6, 436.4, C.White, Enum.Material.Marble)
	b:sign("LobbyLogo", x1 + 0.8, lobbyBottom + 4, 425, 22, 3, "🥙 KEBAB EMPIRE", "+x", { background = C.DarkRed, textColor = C.Yellow, pixelsPerStud = 20 })
	b:figure(b:cf(x1 + 11, lobbyBottom, 425) * CFrame.Angles(0, -math.pi / 2, 0), Color3.fromRGB(40, 60, 110), nil, "office")
	for _, sz in { 398, 452 } do
		b:box("LobbySofa", x2 - 16, x2 - 8, lobbyBottom, lobbyBottom + 1.8, sz - 2, sz + 2, Color3.fromRGB(200, 60, 60), Enum.Material.Fabric)
		b:cyl("LobbyPlant", x2 - 4, sz, lobbyBottom, lobbyBottom + 1.6, 2.4, C.Brick, Enum.Material.Brick)
		b:ball("LobbyPlantLeaves", x2 - 4, lobbyBottom + 3, sz, 3.2, C.DarkGrass, Enum.Material.Grass)
	end
	local lobbyLight = b:glow("LobbyLight", x1 + 30, x1 + 50, lobbyTop - 0.3, lobbyTop, 415, 435, Color3.fromRGB(255, 244, 220))
	Parts.light(lobbyLight, Color3.fromRGB(255, 240, 215), 45, 1, "spot")
	local roofY = y + 0.6 + floors * floorHeight
	b:box("RoofCrown", x1 - 1, x2 + 1, roofY + 0.6, roofY + 4, z1 - 1, z2 + 1, salesTrim(ctx))
	b:sign("HQSignRoad", (x1 + x2) / 2, roofY + 9, z1 - 1, 70, 9, "KEBAB EMPIRE HQ", "-z", { background = C.DarkRed, textColor = C.Yellow, pixelsPerStud = 10 })
	b:sign("HQSignDrive", x2 + 1.2, roofY + 9, (z1 + z2) / 2, 70, 9, "KEBAB EMPIRE HQ", "+x", { background = C.DarkRed, textColor = C.Yellow, pixelsPerStud = 10 })
	b:cyl("Antenna", (x1 + x2) / 2, (z1 + z2) / 2, roofY + 4, roofY + 26, 1, C.Metal, Enum.Material.Metal)
	local beacon = b:ball("Beacon", (x1 + x2) / 2, roofY + 26.6, (z1 + z2) / 2, 1.6, Color3.fromRGB(255, 40, 40), Enum.Material.Neon)
	Parts.light(beacon, Color3.fromRGB(255, 60, 60), 20, 2)
	-- Eingang mit Vordach
	b:box("Canopy", x2, x2 + 12, y + 12, y + 13, 415, 435, salesTrim(ctx))
	for _, cz in { 416, 434 } do
		b:cyl("CanopyPost", x2 + 11, cz, y + 0.6, y + 12, 1, C.White, Enum.Material.Metal)
	end
	local hqLeft = b:box("Door", x2, x2 + 0.3, lobbyBottom, lobbyTop, 420, 425, C.DarkMetal, Enum.Material.Glass, { Transparency = 0.3 })
	local hqRight = b:box("Door", x2, x2 + 0.3, lobbyBottom, lobbyTop, 425, 430, C.DarkMetal, Enum.Material.Glass, { Transparency = 0.3 })
	b:autoDoor(hqLeft, -Vector3.zAxis, 4.6)
	b:autoDoor(hqRight, Vector3.zAxis, 4.6)
	-- kleiner Brunnen auf dem Vorplatz
	b:cyl("HQFountain", -230, 372, FLOOR + 0.6, FLOOR + 2, 12, C.Stone, Enum.Material.Marble)
	b:cyl("HQWater", -230, 372, FLOOR + 1.6, FLOOR + 2.2, 10.6, C.Water, Enum.Material.Glass, { Transparency = 0.2, CanCollide = false })
	return true
end

local function buildHelipad(b, ctx)
	local z = Layout.Zones.helipad
	local cx, cz = (z.x1 + z.x2) / 2, (z.z1 + z.z2) / 2
	b:cyl("PadBase", cx, cz, FLOOR, FLOOR + 3, 60, C.Stone, Enum.Material.Concrete)
	b:cyl("PadTop", cx, cz, FLOOR + 3, FLOOR + 3.3, 56, Color3.fromRGB(60, 64, 72), Enum.Material.Asphalt)
	b:box("H", cx - 7, cx - 4, FLOOR + 3.3, FLOOR + 3.5, cz - 9, cz + 9, C.White)
	b:box("H", cx + 4, cx + 7, FLOOR + 3.3, FLOOR + 3.5, cz - 9, cz + 9, C.White)
	b:box("H", cx - 4, cx + 4, FLOOR + 3.3, FLOOR + 3.5, cz - 1.5, cz + 1.5, C.White)
	for i = 0, 11 do
		local a = i * math.pi / 6
		b:ball("EdgeLight", cx + math.cos(a) * 26, FLOOR + 3.6, cz + math.sin(a) * 26, 0.8, Color3.fromRGB(80, 255, 120), Enum.Material.Neon, { CanCollide = false })
	end
	-- Hubschrauber
	local hy = FLOOR + 3.3
	local heliColor = ctx.passes.PremiumFleet and C.Gold or C.Red
	b:box("HeliBody", cx - 4, cx + 4, hy + 2, hy + 8, cz + 10, cz + 22, heliColor)
	b:glass("HeliCockpit", cx - 3.6, cx + 3.6, hy + 4, hy + 7.6, cz + 7.5, cz + 10, Color3.fromRGB(150, 210, 240))
	b:box("HeliTail", cx - 0.8, cx + 0.8, hy + 5, hy + 6.6, cz + 22, cz + 36, heliColor)
	b:box("HeliFin", cx - 0.3, cx + 0.3, hy + 5, hy + 10, cz + 34, cz + 37, heliColor)
	for _, sx in { -3.5, 3.5 } do
		b:box("Skid", cx + sx - 0.3, cx + sx + 0.3, hy, hy + 0.5, cz + 9, cz + 23, C.DarkMetal, Enum.Material.Metal)
		b:box("SkidStrut", cx + sx - 0.2, cx + sx + 0.2, hy + 0.5, hy + 2, cz + 15.8, cz + 16.2, C.DarkMetal, Enum.Material.Metal)
	end
	b:cyl("RotorMast", cx, cz + 16, hy + 8, hy + 9.4, 0.8, C.DarkMetal, Enum.Material.Metal)
	local rotor = Instance.new("Model")
	rotor.Name = "Rotor"
	local center = b:cf(cx, hy + 9.6, cz + 16)
	Parts.block(rotor, "Blade", center, Vector3.new(30, 0.25, 1.2), C.DarkMetal, Enum.Material.Metal, { CanCollide = false })
	Parts.block(rotor, "Blade", center * CFrame.Angles(0, math.pi / 2, 0), Vector3.new(30, 0.25, 1.2), C.DarkMetal, Enum.Material.Metal, { CanCollide = false })
	rotor.WorldPivot = center
	rotor:SetAttribute("Speed", 0.6)
	rotor:AddTag("KebabRotor")
	rotor.Parent = b.model
	return true
end

local function buildBranch(b, ctx, zoneName: string, title: string, front: string)
	local z = Layout.Zones[zoneName]
	local trim = salesTrim(ctx)
	local frontX = front == "+x" and z.x2 or z.x1
	local dir = front == "+x" and 1 or -1
	local backX = front == "+x" and z.x1 or z.x2
	local x1, x2 = math.min(frontX - dir * 2, backX), math.max(frontX - dir * 2, backX)
	local top = b:hall(x1, x2, z.z1 + 6, z.z2 - 6, 14, { front = front, wall = C.Cream, trim = trim, sill = 3, header = 3 })
	b:awning(frontX - dir * 2, dir, z.z1 + 8, z.z2 - 8, FLOOR + 13.5, 5, trim, C.White)
	b:sign("BranchSign", frontX - dir * 1.2, top + 4, (z.z1 + z.z2) / 2, math.min(44, z.z2 - z.z1 - 10), 5, title, front, { background = C.Yellow, textColor = C.DarkRed, pixelsPerStud = 14 })
	b:spit(backX + dir * 5, FLOOR + 0.6, (z.z1 + z.z2) / 2, 1.1, dir, 0, ctx.passes.GoldenStand)
	-- Kunden-Attrappen vor der Filiale
	local shirts = { Color3.fromRGB(60, 120, 200), Color3.fromRGB(200, 70, 70), Color3.fromRGB(80, 160, 90) }
	for i, shirt in shirts do
		local pz = z.z1 + 14 + i * 9
		local px = frontX + dir * 6
		b:figure(b:cf(px, FLOOR, pz) * (dir > 0 and FACING["-x"] or FACING["+x"]), shirt, nil)
	end
	-- Einrichtung innen, Deko am Eingang
	b:furnish("shop")
	b:decorateEntrance(3)
	return true
end

local function buildMegaFactory(b, ctx)
	local z = Layout.Zones.megafactory
	local top = b:hall(z.x1, z.x2, z.z1, z.z2, 36, { front = "-z", wall = Color3.fromRGB(196, 82, 62), material = Enum.Material.Brick, trim = C.Gold, sill = 12, header = 6, roof = Color3.fromRGB(40, 90, 180), noRoofUnits = true })
	for i = 0, 3 do
		b:chimney(z.x1 + 40 + i * 55, z.z2 - 15, top + 1, 30, 7)
	end
	b:sign("MegaSign", (z.x1 + z.x2) / 2, top + 7, z.z1 - 1, 120, 11, "🏭 KEBAB EMPIRE GROSSFABRIK", "-z", { background = C.DarkRed, textColor = C.Gold, pixelsPerStud = 8 })
	local y = FLOOR + 0.6
	b:conveyor(z.x1 + 12, z.x2 - 12, 452, 456, y + 4, C.Meat, Vector3.new(2.2, 3.6, 2.2))
	b:conveyor(z.x1 + 12, z.x2 - 12, 470, 474, y + 4, C.Bread, Vector3.new(3, 0.6, 3))
	for i = 0, 4 do
		b:box("Press", z.x1 + 30 + i * 45, z.x1 + 42 + i * 45, y, y + 16, 478, 490, Color3.fromRGB(70, 120, 180), Enum.Material.DiamondPlate)
	end
	-- Einrichtung innen, Deko am Eingang
	b:furnish("industrial")
	b:decorateEntrance()
	return true
end

local function buildMonument(b, ctx)
	local cx, cz = 0, 468
	b:cyl("Pedestal", cx, cz, Layout.PAVE_TOP, Layout.PAVE_TOP + 4, 30, C.Stone, Enum.Material.Marble)
	b:cyl("PedestalStep", cx, cz, Layout.PAVE_TOP + 4, Layout.PAVE_TOP + 7, 22, Color3.fromRGB(235, 228, 215), Enum.Material.Marble)
	-- riesiger goldener Doenerspiess
	local y = Layout.PAVE_TOP + 7
	b:cyl("GoldRod", cx, cz, y, y + 40, 1.4, C.Gold, Enum.Material.Metal)
	local meat = Instance.new("Model")
	meat.Name = "GoldMeat"
	local diameters = { 7, 9, 10, 10.4, 9.6, 8.4, 6.6 }
	for i, d in diameters do
		local ly = y + 3 + (i - 0.5) * 4.4
		Parts.cylinderV(meat, "GoldLayer", b:cf(cx, ly, cz), 4.4, d, i % 2 == 0 and Color3.fromRGB(240, 190, 60) or C.Gold, Enum.Material.Metal, { Reflectance = 0.25 })
	end
	meat.WorldPivot = b:cf(cx, y, cz)
	meat:AddTag("KebabSpit")
	meat.Parent = b.model
	b:cyl("GoldCap", cx, cz, y + 3 + #diameters * 4.4, y + 4 + #diameters * 4.4, 5, C.Gold, Enum.Material.Metal)
	b:sign("Plaque", cx, Layout.PAVE_TOP + 2.2, cz - 15.2, 18, 3, "👑 DÖNERIMPERIUM VON " .. string.upper(ctx.ownerName), "-z", { background = C.DarkRed, textColor = C.Gold, pixelsPerStud = 25 })
	for i = 0, 3 do
		local a = i * math.pi / 2 + math.pi / 4
		local spot = b:ball("MonumentLight", cx + math.cos(a) * 13, Layout.PAVE_TOP + 4.6, cz + math.sin(a) * 13, 1.2, Color3.fromRGB(255, 230, 150), Enum.Material.Neon)
		Parts.light(spot, Color3.fromRGB(255, 220, 140), 30, 1.5)
	end
	return true
end

-------------------------------------------------------------------------------
-- GRUPPE: Mitarbeiter (sichtbare Figuren an ihren Arbeitsplaetzen)
-------------------------------------------------------------------------------
-- Arbeitsplaetze in Prioritaetsreihenfolge (nur wenn das Gebaeude existiert)
local WORK_SPOTS = {
	{ requires = "kitchen", x = -136, z = 186, face = "-x", task = "cook" },
	{ requires = "kitchen", x = -136, z = 222, face = "-x", task = "cook" },
	{ requires = "cold_storage", x = -165, z = 168, face = "-x", task = "carry" },
	{ requires = "meat_line", x = -230, z = 295, face = "+z", task = "cook" },
	{ requires = "bread_oven", x = -146, z = 280, face = "-x", task = "cook" },
	{ requires = "factory", x = 62, z = 210, face = "+x", task = "machine" },
	{ requires = "factory", x = 62, z = 250, face = "+x", task = "machine" },
	{ requires = "packaging", x = 240, z = 200, face = "+x", task = "pack" },
	{ requires = "loading_dock", x = 78, z = 367, face = "-x", y = FLOOR + 4.5, task = "carry" },
	{ requires = "hq", x = -186, z = 425, face = "+x", task = "office" },
}

local function buildStaff(b, ctx)
	local stats = ctx.stats
	if stats.staff <= 0 then
		return false
	end
	local shirt = ctx.passes.GoldenStand and C.Gold or C.Red
	local placed = 0
	-- Zuerst an die Bestellschalter (hinter die Theke, Blick zur Einfahrt)
	local slots = Layout.SlotZ[stats.tier] or {}
	local behind = stats.tier == 1 and -64.5 or -64
	local floorY = FLOOR + 0.8 -- Standdeck und Ladenboden liegen gleich hoch
	for i = 1, math.min(stats.servingStaff, #slots) do
		local worker = b:figure(b:cf(behind, floorY, slots[i]) * FACING["+x"], shirt, C.White, "counter")
		worker:SetAttribute("Slot", i)
		placed += 1
	end
	-- Weitere Mitarbeiter an Arbeitsplaetze in Kueche, Produktion, Fabrik ...
	for _, spot in WORK_SPOTS do
		if placed >= stats.staff then
			break
		end
		if ctx.owned[spot.requires] then
			local isOffice = spot.requires == "hq"
			local hat = if isOffice then nil else C.White -- Buero: keine Kochmuetze
			b:figure(b:cf(spot.x, spot.y or FLOOR + 0.6, spot.z) * FACING[spot.face], if isOffice then C.Blue else shirt, hat, spot.task)
			placed += 1
		end
	end
	-- Uebrige warten im Pausenbereich neben dem Verkaufsgebaeude
	local i = 0
	while placed < stats.staff do
		b:figure(b:cf(-40 - i * 3, Layout.PAVE_TOP, 146), shirt, C.White, "break")
		placed += 1
		i += 1
	end
	return true
end

-------------------------------------------------------------------------------
-- GRUPPE: Stufen-Laternen entlang der Einfahrt (sichtbares Wachstum)
-- Pro erreichter Unternehmensstufe kommt ein Laternenpaar dazu; ab Stufe 5
-- tragen sie Fahnen, ab Stufe 9 sind sie golden.
-------------------------------------------------------------------------------
local STAGE_COLORS = {
	Color3.fromRGB(230, 70, 60), Color3.fromRGB(240, 140, 40), Color3.fromRGB(250, 200, 50),
	Color3.fromRGB(110, 200, 80), Color3.fromRGB(60, 170, 220), Color3.fromRGB(90, 110, 230),
	Color3.fromRGB(160, 90, 220), Color3.fromRGB(230, 90, 170), Color3.fromRGB(255, 200, 40),
}

local function buildStageLights(b, ctx)
	local stage = math.min(ctx.stats.stage, 9)
	if stage <= 0 then
		return false
	end
	local golden = stage >= 9
	local postColor = golden and C.Gold or C.DarkMetal
	for i = 1, stage do
		-- Abstaende so gewaehlt, dass keine Laterne auf einem Kundenweg
		-- (Warteplaetze z = 30..86, Schalter) oder einer LKW-Ausfahrt (z = 345/390) steht
		local z = if i == 1 then 50 else 60 + (i - 1) * 45
		for _, side in { -1, 1 } do
			local x = side * (Layout.DRIVE_HALF + 3)
			b:cyl("StagePost", x, z, FLOOR, FLOOR + 10, 0.7, postColor, Enum.Material.Metal)
			b:cyl("StagePostFoot", x, z, FLOOR, FLOOR + 0.6, 1.6, C.Stone, Enum.Material.Concrete)
			b:box("StageArm", x - side * 1.6, x, FLOOR + 9.6, FLOOR + 10, z - 0.15, z + 0.15, postColor, Enum.Material.Metal)
			local globe = b:ball("StageGlobe", x - side * 1.6, FLOOR + 9.3, z, 1.3, Color3.fromRGB(255, 236, 190), Enum.Material.Neon, { CanCollide = false, CastShadow = false })
			local light = Parts.light(globe, Color3.fromRGB(255, 225, 170), 18, 1)
			light:AddTag("KebabLampLight")
			if i >= 5 or golden then
				-- Fahne in der Farbe der Stufe
				b:box("StageFlag", x + side * 0.4, x + side * 2.6, FLOOR + 6.6, FLOOR + 8.4, z - 0.06, z + 0.06, STAGE_COLORS[i], Enum.Material.Fabric, { CanCollide = false })
			end
			-- kleines Schild mit der Stufennummer
			b:sign("StageNumber", x - side * 0.55, FLOOR + 4.2, z, 1.4, 1.4, tostring(i), side < 0 and "+x" or "-x", { background = STAGE_COLORS[i], pixelsPerStud = 30, collide = false })
		end
	end
	return true
end

-------------------------------------------------------------------------------
-- Gruppen-Tabelle
-------------------------------------------------------------------------------
Structures.Builders = {
	sales = buildSales,
	decor_sign = buildSignPylon,
	decor_garden = buildFlowerBeds,
	decor_flags = buildFlags,
	decor_lights = buildStringLights,
	seating = buildSeating,
	kitchen = buildKitchen,
	parking = buildParking,
	drivethru = buildDriveThru,
	coldstorage = buildColdStorage,
	production = buildProduction,
	factory = buildFactory,
	packaging = buildPackaging,
	warehouse = buildWarehouse,
	dock = buildDock,
	hub = buildHub,
	hq = buildHQ,
	helipad = buildHelipad,
	branch1 = function(b, ctx)
		return buildBranch(b, ctx, "branch1", "🥙 FILIALE NORD", "-x")
	end,
	branch2 = function(b, ctx)
		return buildBranch(b, ctx, "branch2", "🥙 FILIALE SÜD", "+x")
	end,
	megafactory = buildMegaFactory,
	monument = buildMonument,
	staff = buildStaff,
	stagelights = buildStageLights,
}

-- Welche Items gehoeren zu welcher Gruppe (wird aus der Config abgeleitet)
function Structures.groupHasContent(group: string, ctx, itemsInGroup: { string }): boolean
	if group == "staff" then
		return ctx.stats.staff > 0
	elseif group == "stagelights" then
		return ctx.stats.stage > 0
	end
	for _, id in itemsInGroup do
		if ctx.owned[id] then
			return true
		end
	end
	return false
end

--[[
	Baut eine Gruppe neu auf.
	container  = Plot.Buildings
	frame      = Grundstuecks-CFrame
	ctx        = { owned, stats, passes, ownerName, plotIndex }
]]
function Structures.rebuildGroup(container: Instance, frame: CFrame, group: string, ctx, itemsInGroup: { string })
	local old = container:FindFirstChild(group)
	if old then
		old:Destroy()
	end
	if not Structures.groupHasContent(group, ctx, itemsInGroup) then
		return nil
	end
	local builder = Structures.Builders[group]
	if not builder then
		warn("[KebabStructures] Unbekannte Gruppe: " .. group)
		return nil
	end
	local model = Instance.new("Model")
	model.Name = group
	local b = Builder.new(model, frame)
	local ok, result = pcall(builder, b, ctx)
	if not ok then
		warn("[KebabStructures] Fehler beim Bauen von " .. group .. ": " .. tostring(result))
		model:Destroy()
		return nil
	end
	if result == false then
		model:Destroy()
		return nil
	end
	model.Parent = container
	return model
end

-- Fuer andere Module (z. B. Feuerwerk, Effekte)
Structures.Builder = Builder

return Structures
