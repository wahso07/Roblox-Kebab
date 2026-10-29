--[[
	KebabParts  (ModuleScript)
	Ort: ServerScriptService > KebabParts

	Wiederverwendbare Bau-Funktionen fuer Parts, Zylinder, Schilder, Ringe,
	Baeume, Laternen und Baenke. Alle Funktionen erzeugen verankerte
	(Anchored) Parts mit glatten Oberflaechen.

	Wichtige Roblox-Eigenheit: Ein Zylinder-Part liegt standardmaessig entlang
	der X-Achse. cylinderV() dreht ihn deshalb so, dass er senkrecht steht.
	Size.X ist danach die HOEHE.

	Baeume, Blumen und Laternen nehmen echte 3D-Modelle aus der Asset-
	Bibliothek (ReplicatedStorage > KebabAssetOverrides > Nature / Props),
	wenn sie vorhanden ist; sonst werden sie wie bisher aus Parts gebaut.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Parts = {}

-- Asset-Bibliothek erst bei Bedarf laden
local Assets
local function assets()
	if not Assets then
		Assets = require(ReplicatedStorage:WaitForChild("KebabAssets"))
	end
	return Assets
end

local DEFAULT_MATERIAL = Enum.Material.SmoothPlastic
local UPRIGHT = CFrame.Angles(0, 0, math.rad(90))

Parts.Colors = {
	Asphalt = Color3.fromRGB(58, 60, 66),
	Sidewalk = Color3.fromRGB(222, 216, 204),
	Curb = Color3.fromRGB(160, 158, 152),
	Grass = Color3.fromRGB(84, 196, 66),
	Lawn = Color3.fromRGB(108, 218, 82),
	DarkGrass = Color3.fromRGB(56, 168, 62),
	Pavement = Color3.fromRGB(240, 222, 190),
	Stone = Color3.fromRGB(176, 170, 160),
	White = Color3.fromRGB(245, 245, 240),
	Cream = Color3.fromRGB(250, 238, 214),
	Red = Color3.fromRGB(238, 52, 48),
	DarkRed = Color3.fromRGB(190, 30, 36),
	Orange = Color3.fromRGB(255, 145, 25),
	Yellow = Color3.fromRGB(255, 215, 40),
	Gold = Color3.fromRGB(230, 180, 50),
	Wood = Color3.fromRGB(150, 100, 60),
	DarkWood = Color3.fromRGB(105, 70, 42),
	Trunk = Color3.fromRGB(110, 74, 44),
	Metal = Color3.fromRGB(150, 155, 162),
	DarkMetal = Color3.fromRGB(70, 74, 80),
	Glass = Color3.fromRGB(150, 205, 235),
	Water = Color3.fromRGB(50, 175, 255),
	Brick = Color3.fromRGB(212, 96, 62),
	Roof = Color3.fromRGB(72, 76, 86),
	Black = Color3.fromRGB(20, 20, 24),
	Green = Color3.fromRGB(40, 185, 80),
	Blue = Color3.fromRGB(35, 140, 255),
	Meat = Color3.fromRGB(160, 92, 46),
	MeatDark = Color3.fromRGB(118, 62, 30),
	Bread = Color3.fromRGB(226, 182, 120),
}

-- Setzt beliebige Eigenschaften (z. B. { CanCollide = false })
local function apply(instance: Instance, props: { [string]: any }?)
	if props then
		for key, value in props do
			(instance :: any)[key] = value
		end
	end
end

function Parts.folder(parent: Instance, name: string): Folder
	local existing = parent:FindFirstChild(name)
	if existing and existing:IsA("Folder") then
		return existing
	end
	local folder = Instance.new("Folder")
	folder.Name = name
	folder.Parent = parent
	return folder
end

function Parts.model(parent: Instance, name: string): Model
	local model = Instance.new("Model")
	model.Name = name
	model.Parent = parent
	return model
end

-- Basis: Quader
function Parts.block(parent: Instance, name: string, cf: CFrame, size: Vector3, color: Color3, material: Enum.Material?, props: { [string]: any }?): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.Size = size
	part.CFrame = cf
	part.Color = color
	part.Material = material or DEFAULT_MATERIAL
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	apply(part, props)
	part.Parent = parent
	return part
end

-- Quader ueber Ober-/Unterkante: steht mit der Unterseite auf "bottom"
function Parts.box(parent: Instance, name: string, frame: CFrame, x: number, z: number, bottom: number, sx: number, sy: number, sz: number, color: Color3, material: Enum.Material?, props: { [string]: any }?): Part
	return Parts.block(parent, name, frame * CFrame.new(x, bottom + sy / 2, z), Vector3.new(sx, sy, sz), color, material, props)
end

-- Flache Platte zwischen x1..x2 / z1..z2 mit Oberkante "top"
function Parts.slab(parent: Instance, name: string, frame: CFrame, x1: number, x2: number, z1: number, z2: number, top: number, thickness: number, color: Color3, material: Enum.Material?, props: { [string]: any }?): Part
	local sx, sz = math.abs(x2 - x1), math.abs(z2 - z1)
	local cf = frame * CFrame.new((x1 + x2) / 2, top - thickness / 2, (z1 + z2) / 2)
	return Parts.block(parent, name, cf, Vector3.new(sx, thickness, sz), color, material, props)
end

-- Senkrechter Zylinder. "center" ist der Mittelpunkt.
function Parts.cylinderV(parent: Instance, name: string, center: CFrame, height: number, diameter: number, color: Color3, material: Enum.Material?, props: { [string]: any }?): Part
	local part = Parts.block(parent, name, center * UPRIGHT, Vector3.new(height, diameter, diameter), color, material, props)
	part.Shape = Enum.PartType.Cylinder
	return part
end

-- Senkrechter Zylinder, der mit der Unterseite auf "bottom" steht
function Parts.column(parent: Instance, name: string, frame: CFrame, x: number, z: number, bottom: number, height: number, diameter: number, color: Color3, material: Enum.Material?, props: { [string]: any }?): Part
	return Parts.cylinderV(parent, name, frame * CFrame.new(x, bottom + height / 2, z), height, diameter, color, material, props)
end

-- Liegender Zylinder entlang der lokalen X-Achse von "cf"
function Parts.cylinderH(parent: Instance, name: string, cf: CFrame, length: number, diameter: number, color: Color3, material: Enum.Material?, props: { [string]: any }?): Part
	local part = Parts.block(parent, name, cf, Vector3.new(length, diameter, diameter), color, material, props)
	part.Shape = Enum.PartType.Cylinder
	return part
end

function Parts.ball(parent: Instance, name: string, position: Vector3, diameter: number, color: Color3, material: Enum.Material?, props: { [string]: any }?): Part
	local part = Parts.block(parent, name, CFrame.new(position), Vector3.new(diameter, diameter, diameter), color, material, props)
	part.Shape = Enum.PartType.Ball
	return part
end

function Parts.wedge(parent: Instance, name: string, cf: CFrame, size: Vector3, color: Color3, material: Enum.Material?, props: { [string]: any }?): WedgePart
	local part = Instance.new("WedgePart")
	part.Name = name
	part.Anchored = true
	part.Size = size
	part.CFrame = cf
	part.Color = color
	part.Material = material or DEFAULT_MATERIAL
	apply(part, props)
	part.Parent = parent
	return part
end

-- Neon-Leuchtteil, das keine Kollision hat (Lampen, Leuchtstreifen)
function Parts.glow(parent: Instance, name: string, cf: CFrame, size: Vector3, color: Color3): Part
	return Parts.block(parent, name, cf, size, color, Enum.Material.Neon, { CanCollide = false, CastShadow = false })
end

function Parts.light(part: BasePart, color: Color3, range: number, brightness: number, kind: string?): Light
	local light: Light
	if kind == "spot" then
		local spot = Instance.new("SpotLight")
		spot.Face = Enum.NormalId.Bottom
		spot.Angle = 100
		light = spot
	else
		light = Instance.new("PointLight")
	end
	light.Color = color
	light.Range = range
	light.Brightness = brightness
	light.Shadows = false
	light.Parent = part
	return light
end

--[[
	Schild mit Text auf einer Flaeche.
	Die Text-Seite ist standardmaessig die Vorderseite (Front = Richtung
	cf.LookVector). Wer das Schild lesen soll, muss also von vorne draufschauen.
]]
function Parts.sign(parent: Instance, name: string, cf: CFrame, size: Vector3, text: string, opts: { [string]: any }?): Part
	opts = opts or {}
	local board = Parts.block(parent, name, cf, size, opts.background or Parts.Colors.Red, opts.material, { CanCollide = opts.collide ~= false })
	local gui = Instance.new("SurfaceGui")
	gui.Name = "SignGui"
	gui.Face = opts.face or Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = opts.pixelsPerStud or 20
	gui.LightInfluence = 0
	gui.MaxDistance = opts.maxDistance or 1000
	gui.Parent = board

	local label = Instance.new("TextLabel")
	label.Name = "Text"
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Text = text
	label.TextScaled = true
	label.Font = opts.font or Enum.Font.FredokaOne
	label.TextColor3 = opts.textColor or Parts.Colors.White
	label.TextStrokeTransparency = opts.stroke == false and 1 or 0.6
	label.Parent = gui

	local padding = Instance.new("UIPadding")
	local pad = UDim.new(opts.padding or 0.08, 0)
	padding.PaddingTop = pad
	padding.PaddingBottom = pad
	padding.PaddingLeft = UDim.new(0.03, 0)
	padding.PaddingRight = UDim.new(0.03, 0)
	padding.Parent = label

	-- Beidseitig lesbar (z. B. Pavillonschilder): Rueckseite mit gleichem Text
	if opts.doubleSided then
		local back = gui:Clone()
		back.Name = "SignGuiBack"
		back.Face = Enum.NormalId.Back
		back.Parent = board
	end
	return board
end

--[[
	Ring aus Segmenten (fuer Bordsteine, Brunnenrand, Gehwegring).
	Die Segmente ueberlappen leicht. Weil alle Segmente exakt dieselbe Farbe,
	dasselbe glatte Material und dieselbe Hoehe haben, ist an den
	Ueberlappungen kein Flimmern sichtbar.
	skip(angle) -> true laesst ein Segment aus (z. B. fuer Strasseneinmuendungen).
]]
function Parts.ring(parent: Instance, name: string, center: Vector3, innerRadius: number, outerRadius: number, bottom: number, top: number, segments: number, color: Color3, material: Enum.Material?, skip: ((number) -> boolean)?): { Part }
	local result = {}
	local width = outerRadius - innerRadius
	local midRadius = (innerRadius + outerRadius) / 2
	local step = 2 * math.pi / segments
	local length = 2 * outerRadius * math.tan(step / 2) + 0.2
	for i = 0, segments - 1 do
		local angle = i * step
		if not (skip and skip(angle)) then
			local position = center + Vector3.new(math.cos(angle) * midRadius, (bottom + top) / 2, math.sin(angle) * midRadius)
			-- Segment so drehen, dass seine X-Achse radial nach aussen zeigt
			local cf = CFrame.new(position) * CFrame.Angles(0, -angle, 0)
			table.insert(result, Parts.block(parent, name, cf, Vector3.new(width, top - bottom, length), color, material))
		end
	end
	return result
end

-------------------------------------------------------------------------------
-- Natur und Strassenmoebel
-------------------------------------------------------------------------------

-- Laubbaum: brauner Stamm steht AUF dem Boden (Unterkante = groundY).
-- Mit Asset-Bibliothek: ein zufaelliges Baum-Modell, dazu manchmal Pflanzen am Fuss.
function Parts.tree(parent: Instance, position: Vector3, scale: number, rng: Random): Model
	local template = assets().pick("Nature", "Trees", rng)
	if template then
		local placed = assets().place(template, parent, position, { height = rng:NextNumber(17, 24) * scale, yaw = rng:NextNumber(0, math.pi * 2), collide = true, name = "Tree" })
		if placed then
			local plant = rng:NextInteger(1, 3) == 1 and assets().pick("Nature", "Plants", rng)
			if plant then
				local angle = rng:NextNumber(0, math.pi * 2)
				local offset = Vector3.new(math.cos(angle), 0, math.sin(angle)) * 3.2 * scale
				assets().place(plant, placed, position + offset, { height = rng:NextNumber(1.2, 2.2), yaw = angle, name = "Plant" })
			end
			return placed
		end
	end
	local model = Parts.model(parent, "Tree")
	local trunkHeight = 11 * scale
	local trunkWidth = 1.8 * scale
	local groundY = position.Y
	Parts.cylinderV(model, "Trunk", CFrame.new(position.X, groundY + trunkHeight / 2, position.Z), trunkHeight, trunkWidth, Parts.Colors.Trunk, Enum.Material.Wood)
	-- kraeftiges Gruen, dazwischen bunte Bluetenbaeume (rosa, gold, orange)
	local kind = rng:NextInteger(1, 10)
	local leafColor = if kind == 1 then Color3.fromRGB(255, 150, 200)
		elseif kind == 2 then Color3.fromRGB(255, 205, 50)
		elseif kind == 3 then Color3.fromRGB(255, 135, 60)
		else Color3.fromRGB(60 + rng:NextInteger(0, 40), 175 + rng:NextInteger(0, 40), 50 + rng:NextInteger(0, 30))
	local crownY = groundY + trunkHeight + 3 * scale
	Parts.ball(model, "Crown", Vector3.new(position.X, crownY, position.Z), 12 * scale, leafColor, Enum.Material.Grass, { CastShadow = true })
	Parts.ball(model, "Crown", Vector3.new(position.X + 3.5 * scale, crownY - 2 * scale, position.Z + 1.5 * scale), 8.5 * scale, leafColor, Enum.Material.Grass)
	Parts.ball(model, "Crown", Vector3.new(position.X - 3 * scale, crownY - 1.5 * scale, position.Z - 2.5 * scale), 8 * scale, leafColor, Enum.Material.Grass)
	return model
end

-- Nadelbaum im Low-Poly-Stil (gestapelte, gedrehte Bloecke)
function Parts.pine(parent: Instance, position: Vector3, scale: number, rng: Random): Model
	local model = Parts.model(parent, "PineTree")
	local trunkHeight = 7 * scale
	local groundY = position.Y
	Parts.cylinderV(model, "Trunk", CFrame.new(position.X, groundY + trunkHeight / 2, position.Z), trunkHeight, 1.6 * scale, Parts.Colors.Trunk, Enum.Material.Wood)
	local color = Color3.fromRGB(30 + rng:NextInteger(0, 25), 140 + rng:NextInteger(0, 35), 70 + rng:NextInteger(0, 20))
	local y = groundY + trunkHeight - 1 * scale
	local twist = rng:NextNumber(0, math.pi / 2)
	for layer = 1, 4 do
		local width = (12 - layer * 2.4) * scale
		local height = 4.2 * scale
		local cf = CFrame.new(position.X, y + height / 2, position.Z) * CFrame.Angles(0, twist + layer * 0.4, 0)
		Parts.block(model, "Needles", cf, Vector3.new(width, height, width), color, Enum.Material.Grass)
		y += height * 0.72
	end
	return model
end

-- Strassenlaterne. "facing" = Richtung, in die der Lampenarm zeigt.
-- Mit Asset-Bibliothek: Modell "LampPost" (Teil "Light" leuchtet nachts).
function Parts.lamp(parent: Instance, position: Vector3, facing: Vector3, withLight: boolean): Model
	local template = assets().templates("Props")[1]
	if template and template.Name == "LampPost" then
		local placed = assets().place(template, parent, position, { height = 15, yaw = math.atan2(-facing.X, -facing.Z), collide = true, name = "StreetLamp" })
		local bulb = placed and placed:FindFirstChild("Light", true)
		if placed and bulb and bulb:IsA("BasePart") then
			bulb.CanCollide = false
			bulb:AddTag("KebabLampBulb")
			local light = bulb:FindFirstChildWhichIsA("Light")
			if withLight then
				light = light or Parts.light(bulb, Color3.fromRGB(255, 225, 170), 36, 1.6, "spot")
				light.Enabled = false -- wird nachts vom Client eingeschaltet
				light:AddTag("KebabLampLight")
			elseif light then
				light:Destroy()
			end
			return placed
		elseif placed then
			placed:Destroy()
		end
	end
	local model = Parts.model(parent, "StreetLamp")
	local base = CFrame.lookAt(position, position + facing)
	Parts.column(model, "Foot", base, 0, 0, 0, 1, 1.6, Parts.Colors.DarkMetal, Enum.Material.Metal)
	Parts.column(model, "Pole", base, 0, 0, 1, 15, 0.7, Parts.Colors.DarkMetal, Enum.Material.Metal)
	Parts.block(model, "Arm", base * CFrame.new(0, 15.6, -1.6), Vector3.new(0.5, 0.5, 3.6), Parts.Colors.DarkMetal, Enum.Material.Metal)
	Parts.block(model, "Housing", base * CFrame.new(0, 15.4, -3.4), Vector3.new(1.8, 0.7, 1.8), Parts.Colors.DarkMetal, Enum.Material.Metal)
	local bulb = Parts.glow(model, "Bulb", base * CFrame.new(0, 14.9, -3.4), Vector3.new(1.4, 0.3, 1.4), Color3.fromRGB(255, 236, 190))
	bulb:AddTag("KebabLampBulb")
	if withLight then
		local light = Parts.light(bulb, Color3.fromRGB(255, 225, 170), 36, 1.6, "spot")
		light.Enabled = false -- wird nachts vom Client eingeschaltet
		light:AddTag("KebabLampLight")
	end
	return model
end

--[[
	Parkbank. "facing" = Blickrichtung der sitzenden Person.
	Die Rueckenlehne liegt auf der Gegenseite (hinter der Person).
	Die Sitzflaeche ist ein echter Seat – man kann sich hinsetzen.
]]
function Parts.bench(parent: Instance, position: Vector3, facing: Vector3): Model
	local model = Parts.model(parent, "ParkBench")
	local base = CFrame.lookAt(position, position + facing)
	for _, x in { -2.6, 2.6 } do
		Parts.block(model, "Leg", base * CFrame.new(x, 1, 0.1), Vector3.new(0.4, 2, 2.2), Parts.Colors.DarkMetal, Enum.Material.Metal)
		Parts.block(model, "BackSupport", base * CFrame.new(x, 2.9, 1.15), Vector3.new(0.4, 2.2, 0.3), Parts.Colors.DarkMetal, Enum.Material.Metal)
	end
	local seat = Instance.new("Seat")
	seat.Name = "Seat"
	seat.Anchored = true
	seat.Size = Vector3.new(6.2, 0.4, 2.2)
	seat.CFrame = base * CFrame.new(0, 2.2, 0)
	seat.Color = Parts.Colors.Wood
	seat.Material = Enum.Material.Wood
	seat.TopSurface = Enum.SurfaceType.Smooth
	seat.Parent = model
	-- Rueckenlehne hinten (+Z lokal, also entgegen der Blickrichtung)
	Parts.block(model, "Backrest", base * CFrame.new(0, 3.3, 1.25) * CFrame.Angles(math.rad(-12), 0, 0), Vector3.new(6.2, 1.6, 0.3), Parts.Colors.Wood, Enum.Material.Wood)
	return model
end

function Parts.trashBin(parent: Instance, position: Vector3): Model
	local model = Parts.model(parent, "TrashBin")
	local base = CFrame.new(position)
	Parts.column(model, "Bin", base, 0, 0, 0, 3.2, 2.2, Color3.fromRGB(40, 95, 60), Enum.Material.Metal)
	Parts.column(model, "Lid", base, 0, 0, 3.2, 0.4, 2.5, Parts.Colors.DarkMetal, Enum.Material.Metal)
	return model
end

-- Blumenbeet mit Einfassung, Erde und bunten Bluetenkugeln
function Parts.flowerBed(parent: Instance, cf: CFrame, length: number, width: number, rng: Random): Model
	local model = Parts.model(parent, "FlowerBed")
	Parts.block(model, "Border", cf * CFrame.new(0, 0.5, 0), Vector3.new(length, 1, width), Parts.Colors.Stone, Enum.Material.Brick)
	Parts.block(model, "Soil", cf * CFrame.new(0, 0.6, 0), Vector3.new(length - 0.8, 1, width - 0.8), Color3.fromRGB(92, 64, 44), Enum.Material.Ground)
	local palette = {
		Color3.fromRGB(235, 70, 90),
		Color3.fromRGB(255, 200, 60),
		Color3.fromRGB(240, 240, 255),
		Color3.fromRGB(190, 90, 220),
		Color3.fromRGB(255, 140, 60),
	}
	local count = math.clamp(math.floor(length / 2.2), 2, 14)
	for i = 1, count do
		local x = -length / 2 + 1.2 + (i - 1) * ((length - 2.4) / math.max(1, count - 1))
		local z = rng:NextNumber(-width / 2 + 1, width / 2 - 1)
		local flowerCf = cf * CFrame.new(x, 1.6, z)
		local flower = assets().pick("Nature", "Flowers", rng)
		if not (flower and assets().place(flower, model, (cf * CFrame.new(x, 1.1, z)).Position, { height = rng:NextNumber(1.2, 1.8), yaw = rng:NextNumber(0, math.pi * 2), name = "Bloom" })) then
			Parts.block(model, "Stem", flowerCf * CFrame.new(0, -0.2, 0), Vector3.new(0.2, 0.8, 0.2), Parts.Colors.Green, nil, { CanCollide = false, CastShadow = false })
			Parts.ball(model, "Bloom", flowerCf.Position + Vector3.new(0, 0.4, 0), 0.9, palette[rng:NextInteger(1, #palette)], nil, { CanCollide = false, CastShadow = false })
		end
	end
	return model
end

return Parts
