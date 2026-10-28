--[[
	KebabPetModels  (ModuleScript)
	Ort: ReplicatedStorage > KebabPetModels

	Baut die Pet-Modelle aus Parts (stilisierter Roblox-Look, keine externen
	Assets noetig). Wird vom Server (Ausstellungsstuecke an den Staenden) und
	vom Client (Begleiter, die dem Spieler folgen) benutzt.

	PetModels.build(petId) -> Model
	  * Pivot (PrimaryPart "Root", unsichtbar) liegt am Boden in der Mitte,
	    das Pet schaut in Richtung -Z (LookVector).
	  * Alle Teile sind verankert, ohne Kollision und ohne Schatten
	    (leicht fuer die Performance).
	  * Attribut "Height": Hoehe des Modells (fuer Schwebe-Effekte).
]]

local PetModels = {}

local function part(model: Model, name: string, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material?, shape: Enum.PartType?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	if shape then
		p.Shape = shape
	end
	p.Parent = model
	return p
end

local function ball(model: Model, name: string, d: number, pos: Vector3, color: Color3, material: Enum.Material?): Part
	return part(model, name, Vector3.new(d, d, d), CFrame.new(pos), color, material, Enum.PartType.Ball)
end

-- senkrechter Zylinder (Hoehe h, Durchmesser d) mit Mitte pos
local function cyl(model: Model, name: string, h: number, d: number, pos: Vector3, color: Color3, material: Enum.Material?): Part
	return part(model, name, Vector3.new(h, d, d), CFrame.new(pos) * CFrame.Angles(0, 0, math.rad(90)), color, material, Enum.PartType.Cylinder)
end

local BLACK = Color3.fromRGB(25, 22, 22)
local WHITE = Color3.fromRGB(250, 250, 250)
local PINK = Color3.fromRGB(250, 160, 170)

-- Augen (mit Glanzpunkt) auf einer Kopf-Vorderseite bei z
local function eyes(model: Model, y: number, z: number, spread: number, size: number)
	for _, side in { -1, 1 } do
		ball(model, "Eye", size, Vector3.new(side * spread, y, z), BLACK)
		ball(model, "EyeShine", size * 0.35, Vector3.new(side * spread + size * 0.15, y + size * 0.18, z - size * 0.4), WHITE, Enum.Material.Neon)
	end
end

local function legs(model: Model, color: Color3, w: number, h: number, xOff: number, zOff: number)
	for _, x in { -xOff, xOff } do
		for _, z in { -zOff, zOff } do
			part(model, "Leg", Vector3.new(w, h, w), CFrame.new(x, h / 2, z), color)
		end
	end
end

-- spitzes Ohr: um 45 Grad gedrehter Block, halb im Kopf versenkt
local function pointyEar(model: Model, x: number, y: number, z: number, size: number, color: Color3, inner: Color3?)
	part(model, "Ear", Vector3.new(size, size, size * 0.35), CFrame.new(x, y, z) * CFrame.Angles(0, 0, math.rad(45)), color)
	if inner then
		part(model, "EarInner", Vector3.new(size * 0.55, size * 0.55, size * 0.1), CFrame.new(x, y - size * 0.05, z - size * 0.2) * CFrame.Angles(0, 0, math.rad(45)), inner)
	end
end

local builders = {}

builders.dog = function(m: Model)
	local fur, dark, light = Color3.fromRGB(196, 140, 84), Color3.fromRGB(120, 80, 46), Color3.fromRGB(240, 214, 170)
	legs(m, fur, 0.45, 0.8, 0.55, 0.75)
	part(m, "Body", Vector3.new(1.5, 1.1, 2.1), CFrame.new(0, 1.3, 0.1), fur)
	part(m, "Belly", Vector3.new(1.1, 0.3, 1.6), CFrame.new(0, 0.8, 0.1), light)
	part(m, "Head", Vector3.new(1.35, 1.25, 1.2), CFrame.new(0, 2.2, -0.9), fur)
	part(m, "Snout", Vector3.new(0.75, 0.55, 0.55), CFrame.new(0, 1.95, -1.65), light)
	ball(m, "Nose", 0.32, Vector3.new(0, 2.12, -1.95), BLACK)
	eyes(m, 2.4, -1.5, 0.32, 0.26)
	for _, side in { -1, 1 } do
		part(m, "Ear", Vector3.new(0.3, 0.9, 0.55), CFrame.new(side * 0.78, 2.15, -0.85) * CFrame.Angles(0, 0, math.rad(side * 12)), dark)
	end
	part(m, "Collar", Vector3.new(1.4, 0.22, 1.25), CFrame.new(0, 1.62, -0.9), Color3.fromRGB(210, 40, 40))
	ball(m, "Tag", 0.25, Vector3.new(0, 1.5, -1.52), Color3.fromRGB(240, 200, 60), Enum.Material.Metal)
	part(m, "Tail", Vector3.new(0.25, 0.25, 0.9), CFrame.new(0, 1.85, 1.35) * CFrame.Angles(math.rad(-40), 0, 0), dark)
end

builders.cat = function(m: Model)
	local fur, stripe, light = Color3.fromRGB(240, 150, 60), Color3.fromRGB(200, 105, 35), Color3.fromRGB(255, 236, 210)
	legs(m, fur, 0.38, 0.7, 0.45, 0.65)
	part(m, "Body", Vector3.new(1.25, 1, 1.8), CFrame.new(0, 1.15, 0.1), fur)
	for i = 0, 2 do
		part(m, "Stripe", Vector3.new(1.27, 0.15, 0.2), CFrame.new(0, 1.55, -0.4 + i * 0.5), stripe)
	end
	ball(m, "Head", 1.35, Vector3.new(0, 2.05, -0.75), fur)
	part(m, "Muzzle", Vector3.new(0.6, 0.35, 0.3), CFrame.new(0, 1.85, -1.38), light)
	ball(m, "Nose", 0.18, Vector3.new(0, 2.0, -1.46), PINK)
	eyes(m, 2.2, -1.3, 0.28, 0.24)
	pointyEar(m, -0.4, 2.65, -0.7, 0.5, fur, PINK)
	pointyEar(m, 0.4, 2.65, -0.7, 0.5, fur, PINK)
	for _, side in { -1, 1 } do
		for i = 0, 1 do
			part(m, "Whisker", Vector3.new(0.6, 0.04, 0.04), CFrame.new(side * 0.55, 1.88 + i * 0.1, -1.4) * CFrame.Angles(0, 0, math.rad(side * (8 - i * 16))), WHITE)
		end
	end
	part(m, "Tail1", Vector3.new(0.22, 0.22, 0.9), CFrame.new(0, 1.4, 1.3) * CFrame.Angles(math.rad(-25), 0, 0), fur)
	part(m, "Tail2", Vector3.new(0.22, 0.8, 0.22), CFrame.new(0, 2.0, 1.65), stripe)
end

builders.bunny = function(m: Model)
	local fur, inner = Color3.fromRGB(245, 245, 245), PINK
	ball(m, "Body", 1.7, Vector3.new(0, 0.95, 0.2), fur)
	ball(m, "Head", 1.25, Vector3.new(0, 1.95, -0.55), fur)
	for _, side in { -1, 1 } do
		part(m, "Ear", Vector3.new(0.35, 1.3, 0.2), CFrame.new(side * 0.25, 2.95, -0.5) * CFrame.Angles(0, 0, math.rad(side * -10)), fur)
		part(m, "EarInner", Vector3.new(0.2, 1.0, 0.05), CFrame.new(side * 0.25, 2.95, -0.62) * CFrame.Angles(0, 0, math.rad(side * -10)), inner)
		ball(m, "Foot", 0.55, Vector3.new(side * 0.45, 0.22, -0.35), fur)
	end
	ball(m, "Nose", 0.18, Vector3.new(0, 1.85, -1.17), inner)
	part(m, "Teeth", Vector3.new(0.22, 0.18, 0.05), CFrame.new(0, 1.66, -1.12), WHITE)
	eyes(m, 2.08, -1.05, 0.28, 0.22)
	ball(m, "Tail", 0.6, Vector3.new(0, 1.0, 1.1), WHITE)
end

builders.fries = function(m: Model)
	local red, yellow = Color3.fromRGB(220, 40, 40), Color3.fromRGB(255, 205, 60)
	for _, side in { -1, 1 } do
		part(m, "Foot", Vector3.new(0.45, 0.3, 0.6), CFrame.new(side * 0.4, 0.15, -0.05), Color3.fromRGB(150, 25, 25))
	end
	part(m, "Box", Vector3.new(1.5, 1.6, 1.1), CFrame.new(0, 1.1, 0), red)
	part(m, "BoxTop", Vector3.new(1.75, 0.5, 1.25), CFrame.new(0, 2.05, 0), red)
	part(m, "Logo", Vector3.new(0.7, 0.5, 0.05), CFrame.new(0, 0.85, -0.57), yellow)
	local fries = { { -0.5, 0.1, -10 }, { -0.25, 0.25, 6 }, { 0, 0.05, -3 }, { 0.25, 0.3, 12 }, { 0.5, 0.0, -8 }, { -0.1, -0.25, 9 }, { 0.35, -0.2, -14 } }
	for _, f in fries do
		part(m, "Fry", Vector3.new(0.18, 1.2, 0.18), CFrame.new(f[1], 2.6 + f[2] * 0.4, f[2]) * CFrame.Angles(math.rad(f[3] * 0.6), 0, math.rad(f[3])), yellow)
	end
	eyes(m, 1.45, -0.58, 0.3, 0.3)
	part(m, "Smile", Vector3.new(0.45, 0.08, 0.05), CFrame.new(0, 1.12, -0.57), Color3.fromRGB(90, 15, 15))
end

builders.fox = function(m: Model)
	local fur, white, dark = Color3.fromRGB(235, 115, 35), Color3.fromRGB(250, 245, 235), Color3.fromRGB(40, 30, 28)
	legs(m, dark, 0.35, 0.8, 0.45, 0.7)
	part(m, "Body", Vector3.new(1.2, 1, 1.9), CFrame.new(0, 1.25, 0.1), fur)
	part(m, "Chest", Vector3.new(0.9, 0.8, 0.3), CFrame.new(0, 1.2, -0.8), white)
	part(m, "Head", Vector3.new(1.2, 1.05, 1.0), CFrame.new(0, 2.1, -0.85), fur)
	part(m, "Snout", Vector3.new(0.55, 0.45, 0.7), CFrame.new(0, 1.9, -1.55), white)
	ball(m, "Nose", 0.22, Vector3.new(0, 2.0, -1.92), dark)
	eyes(m, 2.25, -1.36, 0.3, 0.22)
	pointyEar(m, -0.38, 2.7, -0.8, 0.55, fur, dark)
	pointyEar(m, 0.38, 2.7, -0.8, 0.55, fur, dark)
	ball(m, "Tail", 1.0, Vector3.new(0, 1.55, 1.35), fur)
	ball(m, "TailTip", 0.6, Vector3.new(0, 1.75, 1.8), white)
end

builders.kebab = function(m: Model)
	local meat, crust, metal = Color3.fromRGB(175, 105, 55), Color3.fromRGB(125, 68, 32), Color3.fromRGB(180, 185, 192)
	cyl(m, "Base", 0.3, 1.4, Vector3.new(0, 0.15, 0), metal, Enum.Material.Metal)
	cyl(m, "Rod", 3.2, 0.15, Vector3.new(0, 1.9, 0), metal, Enum.Material.Metal)
	local diameters = { 0.8, 1.0, 1.2, 1.35, 1.45, 1.4 }
	for i, d in diameters do
		cyl(m, "Meat", 0.36, d, Vector3.new(0, 0.42 + i * 0.36, 0), i % 2 == 0 and crust or meat)
	end
	cyl(m, "Cap", 0.12, 0.8, Vector3.new(0, 2.75, 0), metal, Enum.Material.Metal)
	eyes(m, 1.95, -0.7, 0.25, 0.26)
	part(m, "Smile", Vector3.new(0.4, 0.08, 0.05), CFrame.new(0, 1.62, -0.7), Color3.fromRGB(70, 30, 15))
	-- Arme mit Mini-Brot
	for _, side in { -1, 1 } do
		part(m, "Arm", Vector3.new(0.5, 0.14, 0.14), CFrame.new(side * 0.85, 1.4, -0.1) * CFrame.Angles(0, 0, math.rad(side * -30)), crust)
	end
	part(m, "Bread", Vector3.new(0.6, 0.25, 0.45), CFrame.new(1.15, 1.6, -0.1), Color3.fromRGB(230, 185, 120))
end

builders.panda = function(m: Model)
	local white, black = Color3.fromRGB(248, 248, 248), Color3.fromRGB(30, 30, 34)
	for _, x in { -0.55, 0.55 } do
		part(m, "Leg", Vector3.new(0.55, 0.7, 0.55), CFrame.new(x, 0.35, -0.5), black)
		part(m, "Leg", Vector3.new(0.55, 0.7, 0.55), CFrame.new(x, 0.35, 0.6), black)
	end
	ball(m, "Body", 1.9, Vector3.new(0, 1.25, 0.05), white)
	part(m, "Shoulders", Vector3.new(1.7, 0.5, 0.9), CFrame.new(0, 1.55, -0.35), black)
	ball(m, "Head", 1.45, Vector3.new(0, 2.35, -0.75), white)
	for _, side in { -1, 1 } do
		ball(m, "Ear", 0.5, Vector3.new(side * 0.55, 2.98, -0.7), black)
		ball(m, "Patch", 0.45, Vector3.new(side * 0.3, 2.42, -1.35), black)
		ball(m, "Eye", 0.18, Vector3.new(side * 0.3, 2.45, -1.53), WHITE, Enum.Material.Neon)
	end
	ball(m, "Nose", 0.24, Vector3.new(0, 2.15, -1.45), black)
	part(m, "Bamboo", Vector3.new(0.15, 1.6, 0.15), CFrame.new(0.75, 1.6, -0.95) * CFrame.Angles(0, 0, math.rad(-20)), Color3.fromRGB(110, 180, 70))
end

builders.ayran = function(m: Model)
	local white, blue = Color3.fromRGB(245, 248, 252), Color3.fromRGB(40, 110, 210)
	for _, side in { -1, 1 } do
		part(m, "Foot", Vector3.new(0.4, 0.25, 0.55), CFrame.new(side * 0.35, 0.12, -0.05), blue)
	end
	cyl(m, "Bottle", 2.0, 1.35, Vector3.new(0, 1.25, 0), white)
	cyl(m, "Shoulder", 0.4, 1.0, Vector3.new(0, 2.45, 0), white)
	cyl(m, "Neck", 0.35, 0.7, Vector3.new(0, 2.8, 0), white)
	cyl(m, "Cap", 0.35, 0.8, Vector3.new(0, 3.12, 0), blue)
	cyl(m, "Label", 0.7, 1.39, Vector3.new(0, 1.05, 0), blue)
	part(m, "LabelText", Vector3.new(0.7, 0.18, 0.05), CFrame.new(0, 1.05, -0.7), white)
	eyes(m, 1.85, -0.66, 0.27, 0.26)
	part(m, "Smile", Vector3.new(0.4, 0.07, 0.05), CFrame.new(0, 1.55, -0.68), Color3.fromRGB(30, 60, 120))
end

builders.dragon = function(m: Model)
	local gold, dark, red = Color3.fromRGB(255, 196, 40), Color3.fromRGB(205, 140, 20), Color3.fromRGB(230, 60, 40)
	legs(m, dark, 0.4, 0.7, 0.5, 0.6)
	part(m, "Body", Vector3.new(1.3, 1.2, 1.9), CFrame.new(0, 1.3, 0.1), gold, Enum.Material.Metal)
	part(m, "Belly", Vector3.new(1.0, 0.9, 0.2), CFrame.new(0, 1.25, -0.88), Color3.fromRGB(255, 230, 140))
	part(m, "Neck", Vector3.new(0.7, 0.9, 0.7), CFrame.new(0, 2.05, -0.7) * CFrame.Angles(math.rad(20), 0, 0), gold, Enum.Material.Metal)
	part(m, "Head", Vector3.new(1.0, 0.85, 1.25), CFrame.new(0, 2.6, -1.1), gold, Enum.Material.Metal)
	part(m, "Snout", Vector3.new(0.7, 0.45, 0.6), CFrame.new(0, 2.45, -1.85), gold, Enum.Material.Metal)
	for _, side in { -1, 1 } do
		ball(m, "Nostril", 0.12, Vector3.new(side * 0.15, 2.6, -2.16), dark)
		part(m, "Horn", Vector3.new(0.18, 0.7, 0.18), CFrame.new(side * 0.32, 3.2, -0.85) * CFrame.Angles(math.rad(-25), 0, math.rad(side * -15)), Color3.fromRGB(250, 245, 230))
		-- Fluegel: zwei Segmente
		part(m, "Wing", Vector3.new(1.6, 0.12, 1.0), CFrame.new(side * 1.25, 2.1, 0.2) * CFrame.Angles(0, 0, math.rad(side * 25)), red)
		part(m, "WingTip", Vector3.new(0.9, 0.12, 0.7), CFrame.new(side * 2.15, 2.65, 0.3) * CFrame.Angles(0, 0, math.rad(side * 45)), red)
	end
	eyes(m, 2.8, -1.7, 0.3, 0.2)
	part(m, "Tail1", Vector3.new(0.5, 0.5, 1.0), CFrame.new(0, 1.2, 1.4), gold, Enum.Material.Metal)
	part(m, "Tail2", Vector3.new(0.35, 0.35, 0.9), CFrame.new(0, 1.45, 2.1) * CFrame.Angles(math.rad(-25), 0, 0), gold, Enum.Material.Metal)
	part(m, "TailTip", Vector3.new(0.5, 0.5, 0.15), CFrame.new(0, 1.8, 2.55) * CFrame.Angles(0, 0, math.rad(45)), red)
	-- Mini-Doener in den Klauen
	cyl(m, "MiniKebab", 0.6, 0.45, Vector3.new(0.5, 1.25, -1.05), Color3.fromRGB(175, 105, 55))
end

builders.luckycat = function(m: Model)
	local gold, white, red = Color3.fromRGB(255, 205, 60), Color3.fromRGB(252, 250, 245), Color3.fromRGB(220, 30, 40)
	part(m, "Base", Vector3.new(1.6, 0.35, 1.3), CFrame.new(0, 0.18, 0), red)
	ball(m, "Body", 1.7, Vector3.new(0, 1.2, 0.05), white)
	ball(m, "Head", 1.5, Vector3.new(0, 2.35, -0.15), white)
	pointyEar(m, -0.42, 3.0, -0.1, 0.5, white, PINK)
	pointyEar(m, 0.42, 3.0, -0.1, 0.5, white, PINK)
	eyes(m, 2.45, -0.85, 0.3, 0.24)
	ball(m, "Nose", 0.15, Vector3.new(0, 2.25, -0.9), PINK)
	part(m, "Collar", Vector3.new(1.2, 0.22, 1.0), CFrame.new(0, 1.82, -0.15), red)
	ball(m, "Bell", 0.35, Vector3.new(0, 1.65, -0.7), gold, Enum.Material.Metal)
	-- winkende Pfote
	part(m, "RaisedArm", Vector3.new(0.4, 1.0, 0.4), CFrame.new(0.75, 2.2, -0.35) * CFrame.Angles(0, 0, math.rad(-12)), white)
	ball(m, "Paw", 0.45, Vector3.new(0.85, 2.75, -0.4), white)
	part(m, "Coin", Vector3.new(0.9, 1.1, 0.12), CFrame.new(-0.35, 1.25, -0.85), gold, Enum.Material.Metal)
end

function PetModels.build(petId: string): Model?
	local builder = builders[petId]
	if not builder then
		return nil
	end
	local model = Instance.new("Model")
	model.Name = "Pet_" .. petId
	local root = part(model, "Root", Vector3.new(1, 1, 1), CFrame.new(0, 0, 0), WHITE) -- Pivot = Bodenmitte
	root.Transparency = 1
	builder(model)
	model.PrimaryPart = root
	local height = 0
	for _, p in model:GetChildren() do
		if p:IsA("BasePart") and p ~= root then
			height = math.max(height, p.Position.Y + p.Size.Y / 2)
		end
	end
	model:SetAttribute("Height", height)
	model:SetAttribute("PetId", petId)
	return model
end

-- Liste aller Modelle (fuer Tests)
function PetModels.ids(): { string }
	local list = {}
	for id in builders do
		table.insert(list, id)
	end
	return list
end

return PetModels
