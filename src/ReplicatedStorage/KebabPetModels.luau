--[[
	KebabPetModels  (ModuleScript)
	Ort: ReplicatedStorage > KebabPetModels

	Baut die 20 Pet-Modelle und die 4 Ei-Modelle aus Parts (stilisierter
	Roblox-Look, keine externen Assets noetig). Wird vom Server (Ei-Stationen
	am Brunnen) und vom Client (Begleiter, Vorschauen, Hatching-Animation)
	benutzt.

	PetModels.build(petId, options?) -> Model
	  options.effects = false: ohne Partikel/Licht (z.B. fuer ViewportFrames)
	  Effekte je Seltenheit: Rare = Funkeln, Epic = Aura-Ring + Partikel +
	  Licht, Legendary = doppelte Aura, Heiligenschein, Partikel, starkes Licht.
	  Teile mit dem Attribut "FX" koennen beim Folgen animiert werden.
	PetModels.buildEgg(eggId, scale?) -> Model (Pivot am Boden)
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
	-- gestreiftes Halstuch mit Zipfel
	local cloth, dots = Color3.fromRGB(45, 110, 220), Color3.fromRGB(250, 250, 250)
	part(m, "Bandana", Vector3.new(1.0, 0.25, 0.9), CFrame.new(0, 1.5, -0.75), cloth, Enum.Material.Fabric)
	part(m, "BandanaTip", Vector3.new(0.5, 0.5, 0.12), CFrame.new(0, 1.3, -1.2) * CFrame.Angles(0, 0, math.rad(45)), cloth, Enum.Material.Fabric)
	ball(m, "Dot", 0.12, Vector3.new(-0.12, 1.32, -1.27), dots)
	ball(m, "Dot", 0.12, Vector3.new(0.12, 1.22, -1.27), dots)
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
	-- Kochmuetze (zwischen den Ohren) und Holzloeffel
	cyl(m, "HatBand", 0.35, 0.95, Vector3.new(0, 2.55, -0.55), WHITE, Enum.Material.Fabric)
	ball(m, "HatPuff", 1.1, Vector3.new(0, 2.95, -0.55), WHITE, Enum.Material.Fabric)
	part(m, "Spoon", Vector3.new(0.12, 1.3, 0.12), CFrame.new(0.7, 1.15, -0.6) * CFrame.Angles(0, 0, math.rad(-25)), Color3.fromRGB(170, 120, 70), Enum.Material.Wood)
	ball(m, "SpoonHead", 0.35, Vector3.new(0.98, 1.7, -0.6), Color3.fromRGB(170, 120, 70), Enum.Material.Wood)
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
	-- Flammenschweif (leuchtend) und Glut-Augenbrauen
	ball(m, "Tail", 1.0, Vector3.new(0, 1.55, 1.35), Color3.fromRGB(255, 120, 30), Enum.Material.Neon)
	ball(m, "Flame", 0.75, Vector3.new(0, 2.1, 1.75), Color3.fromRGB(255, 170, 40), Enum.Material.Neon)
	ball(m, "Flame", 0.45, Vector3.new(0, 2.6, 1.95), Color3.fromRGB(255, 230, 90), Enum.Material.Neon)
	for _, side in { -1, 1 } do
		part(m, "Ember", Vector3.new(0.3, 0.08, 0.06), CFrame.new(side * 0.3, 2.45, -1.37) * CFrame.Angles(0, 0, math.rad(side * -15)), Color3.fromRGB(255, 140, 30), Enum.Material.Neon)
	end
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
	-- Kochmuetze und Wok mit Flammen
	cyl(m, "HatBand", 0.4, 1.0, Vector3.new(0, 3.05, -0.75), WHITE, Enum.Material.Fabric)
	ball(m, "HatPuff", 1.25, Vector3.new(0, 3.5, -0.75), WHITE, Enum.Material.Fabric)
	cyl(m, "Wok", 0.3, 1.2, Vector3.new(0.95, 1.55, -1.1), Color3.fromRGB(50, 50, 55), Enum.Material.Metal)
	part(m, "WokHandle", Vector3.new(0.9, 0.12, 0.12), CFrame.new(0.3, 1.6, -1.15), Color3.fromRGB(120, 70, 40), Enum.Material.Wood)
	ball(m, "WokFlame", 0.6, Vector3.new(0.95, 1.95, -1.1), Color3.fromRGB(255, 150, 40), Enum.Material.Neon)
	ball(m, "WokFlame", 0.35, Vector3.new(1.1, 2.3, -1.05), Color3.fromRGB(255, 220, 80), Enum.Material.Neon)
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
	local gold, white, red = Color3.fromRGB(255, 205, 60), Color3.fromRGB(255, 214, 80), Color3.fromRGB(220, 30, 40)
	part(m, "Base", Vector3.new(1.6, 0.35, 1.3), CFrame.new(0, 0.18, 0), red)
	ball(m, "Body", 1.7, Vector3.new(0, 1.2, 0.05), white, Enum.Material.Metal)
	ball(m, "Head", 1.5, Vector3.new(0, 2.35, -0.15), white, Enum.Material.Metal)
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


-------------------------------------------------------------------------------
-- Premium Egg: Soßen-Krake (Legendary)
-------------------------------------------------------------------------------
builders.octopus = function(m: Model)
	local skin, spots, gold = Color3.fromRGB(170, 70, 200), Color3.fromRGB(120, 40, 160), Color3.fromRGB(255, 200, 50)
	ball(m, "Head", 2.2, Vector3.new(0, 2.3, 0), skin)
	for _, p in { { -0.6, 2.9, -0.7 }, { 0.5, 3.1, -0.5 }, { 0.1, 2.6, -1.0 } } do
		ball(m, "Spot", 0.35, Vector3.new(p[1], p[2], p[3]), spots)
	end
	eyes(m, 2.25, -1.0, 0.42, 0.42)
	part(m, "Smile", Vector3.new(0.5, 0.08, 0.05), CFrame.new(0, 1.82, -0.98), Color3.fromRGB(70, 20, 80))
	-- acht Arme rundherum, nach aussen gebogen
	for i = 0, 7 do
		local a = i * math.pi / 4
		local dir = Vector3.new(math.sin(a), 0, math.cos(a))
		local upper = Vector3.new(0, 1.15, 0) + dir * 0.75
		local lower = Vector3.new(0, 0.35, 0) + dir * 1.35
		part(m, "Arm", Vector3.new(0.35, 1.0, 0.35), CFrame.lookAt(upper, upper + dir) * CFrame.Angles(math.rad(-25), 0, 0), skin)
		ball(m, "ArmTip", 0.45, lower, spots)
	end
	-- goldene Krone mit Zacken und Edelsteinen
	cyl(m, "Crown", 0.45, 1.3, Vector3.new(0, 3.55, 0), gold, Enum.Material.Metal)
	for i = 0, 4 do
		local a = i * math.pi * 2 / 5
		part(m, "CrownSpike", Vector3.new(0.25, 0.45, 0.25), CFrame.new(math.sin(a) * 0.5, 3.95, math.cos(a) * 0.5) * CFrame.Angles(0, a, math.rad(45)), gold, Enum.Material.Metal)
	end
	ball(m, "Gem", 0.3, Vector3.new(0, 3.55, -0.66), Color3.fromRGB(230, 30, 60), Enum.Material.Neon)
	-- zwei Soßenflaschen in den Armen
	cyl(m, "SauceRed", 0.9, 0.45, Vector3.new(-1.45, 1.5, -0.6), Color3.fromRGB(220, 40, 40))
	cyl(m, "SauceWhite", 0.9, 0.45, Vector3.new(1.45, 1.5, -0.6), Color3.fromRGB(245, 245, 240))
end

-------------------------------------------------------------------------------
-- Elite Egg
-------------------------------------------------------------------------------
builders.hedgehog = function(m: Model)
	local body, face, crystal = Color3.fromRGB(110, 80, 70), Color3.fromRGB(235, 205, 170), Color3.fromRGB(120, 230, 255)
	ball(m, "Body", 1.9, Vector3.new(0, 1.05, 0.15), body)
	ball(m, "Face", 1.0, Vector3.new(0, 1.05, -0.75), face)
	ball(m, "Nose", 0.22, Vector3.new(0, 1.05, -1.27), BLACK)
	eyes(m, 1.3, -1.05, 0.25, 0.2)
	for _, side in { -1, 1 } do
		ball(m, "Foot", 0.4, Vector3.new(side * 0.5, 0.18, -0.4), face)
	end
	-- Kristall-Stacheln
	local rng = Random.new(7)
	for i = 1, 12 do
		local a = (i / 12) * math.pi * 1.6 - math.pi * 0.8
		local y = 1.1 + rng:NextNumber(0, 0.7)
		local pos = Vector3.new(math.sin(a) * 0.85, y, 0.35 + math.cos(a) * 0.45)
		part(m, "Crystal", Vector3.new(0.22, 0.75, 0.22), CFrame.lookAt(pos, pos + Vector3.new(math.sin(a), 0.9, 0.6)) * CFrame.Angles(math.rad(-90), 0, 0), crystal, Enum.Material.Neon)
	end
end

builders.penguin = function(m: Model)
	local black, white, orange, scarf = Color3.fromRGB(30, 34, 46), Color3.fromRGB(250, 250, 252), Color3.fromRGB(255, 150, 40), Color3.fromRGB(220, 50, 70)
	for _, side in { -1, 1 } do
		part(m, "Foot", Vector3.new(0.5, 0.15, 0.6), CFrame.new(side * 0.35, 0.08, -0.2), orange)
		part(m, "Wing", Vector3.new(0.2, 1.3, 0.8), CFrame.new(side * 0.95, 1.4, 0) * CFrame.Angles(0, 0, math.rad(side * 12)), black)
	end
	ball(m, "Body", 1.9, Vector3.new(0, 1.2, 0), black)
	ball(m, "Belly", 1.5, Vector3.new(0, 1.15, -0.3), white)
	ball(m, "Head", 1.35, Vector3.new(0, 2.4, -0.05), black)
	part(m, "Beak", Vector3.new(0.35, 0.2, 0.45), CFrame.new(0, 2.3, -0.8), orange)
	eyes(m, 2.55, -0.6, 0.27, 0.22)
	cyl(m, "Scarf", 0.3, 1.25, Vector3.new(0, 1.92, -0.05), scarf, Enum.Material.Fabric)
	part(m, "ScarfEnd", Vector3.new(0.3, 0.8, 0.12), CFrame.new(0.35, 1.5, -0.6) * CFrame.Angles(0, 0, math.rad(10)), scarf, Enum.Material.Fabric)
	-- Eiskristall auf dem Kopf
	part(m, "IceCrystal", Vector3.new(0.35, 0.6, 0.35), CFrame.new(0, 3.2, 0) * CFrame.Angles(0, math.rad(45), math.rad(45)), Color3.fromRGB(170, 230, 255), Enum.Material.Ice)
end

builders.owl = function(m: Model)
	local feather, belly, hat, star = Color3.fromRGB(130, 95, 70), Color3.fromRGB(225, 200, 160), Color3.fromRGB(60, 50, 150), Color3.fromRGB(255, 230, 90)
	ball(m, "Body", 1.8, Vector3.new(0, 1.2, 0), feather)
	ball(m, "Belly", 1.3, Vector3.new(0, 1.05, -0.4), belly)
	ball(m, "Head", 1.5, Vector3.new(0, 2.35, -0.1), feather)
	for _, side in { -1, 1 } do
		ball(m, "EyeRing", 0.65, Vector3.new(side * 0.33, 2.4, -0.68), WHITE)
		ball(m, "GlowEye", 0.35, Vector3.new(side * 0.33, 2.4, -0.92), Color3.fromRGB(120, 230, 255), Enum.Material.Neon)
		part(m, "Wing", Vector3.new(0.25, 1.3, 1.1), CFrame.new(side * 0.95, 1.35, 0.1) * CFrame.Angles(0, 0, math.rad(side * 25)), feather)
		part(m, "Talon", Vector3.new(0.35, 0.2, 0.4), CFrame.new(side * 0.35, 0.3, -0.45), Color3.fromRGB(230, 170, 50))
	end
	part(m, "Beak", Vector3.new(0.25, 0.35, 0.3), CFrame.new(0, 2.15, -0.85) * CFrame.Angles(math.rad(20), 0, 0), Color3.fromRGB(230, 170, 50))
	-- Zauberhut mit Sternen
	cyl(m, "HatBrim", 0.12, 1.9, Vector3.new(0, 3.0, -0.1), hat)
	part(m, "HatCone1", Vector3.new(1.0, 0.7, 1.0), CFrame.new(0, 3.4, -0.1), hat)
	part(m, "HatCone2", Vector3.new(0.65, 0.6, 0.65), CFrame.new(0, 3.95, -0.05) * CFrame.Angles(math.rad(-10), 0, 0), hat)
	part(m, "HatTip", Vector3.new(0.3, 0.5, 0.3), CFrame.new(0, 4.4, 0.1) * CFrame.Angles(math.rad(-25), 0, 0), hat)
	part(m, "Star", Vector3.new(0.3, 0.3, 0.08), CFrame.new(0.2, 3.5, -0.62) * CFrame.Angles(0, 0, math.rad(45)), star, Enum.Material.Neon)
	part(m, "Star", Vector3.new(0.22, 0.22, 0.08), CFrame.new(-0.25, 3.95, -0.4) * CFrame.Angles(0, 0, math.rad(45)), star, Enum.Material.Neon)
end

builders.unicorn = function(m: Model)
	local body, hoof = Color3.fromRGB(250, 245, 255), Color3.fromRGB(200, 170, 230)
	local mane = { Color3.fromRGB(255, 120, 170), Color3.fromRGB(255, 200, 90), Color3.fromRGB(120, 220, 160), Color3.fromRGB(110, 170, 255), Color3.fromRGB(190, 130, 255) }
	for _, x in { -0.45, 0.45 } do
		for _, z in { -0.65, 0.75 } do
			part(m, "Leg", Vector3.new(0.35, 1.1, 0.35), CFrame.new(x, 0.65, z), body)
			part(m, "Hoof", Vector3.new(0.38, 0.22, 0.38), CFrame.new(x, 0.11, z), hoof)
		end
	end
	part(m, "Body", Vector3.new(1.3, 1.1, 2.1), CFrame.new(0, 1.65, 0.05), body)
	part(m, "Neck", Vector3.new(0.75, 1.1, 0.7), CFrame.new(0, 2.4, -0.8) * CFrame.Angles(math.rad(-20), 0, 0), body)
	part(m, "Head", Vector3.new(0.85, 0.8, 1.25), CFrame.new(0, 2.95, -1.2), body)
	part(m, "Muzzle", Vector3.new(0.7, 0.55, 0.4), CFrame.new(0, 2.8, -1.85), Color3.fromRGB(255, 220, 235))
	eyes(m, 3.1, -1.6, 0.35, 0.22)
	-- Kristallhorn
	part(m, "Horn", Vector3.new(0.25, 1.1, 0.25), CFrame.new(0, 3.75, -1.45) * CFrame.Angles(math.rad(-25), 0, 0), Color3.fromRGB(150, 240, 255), Enum.Material.Neon)
	-- Regenbogenmaehne und -schweif
	for i, color in mane do
		part(m, "Mane", Vector3.new(0.2, 0.45, 0.35), CFrame.new(0, 3.3 - i * 0.25, -1.0 + i * 0.22), color)
		part(m, "TailHair", Vector3.new(0.25, 0.25, 0.5), CFrame.new(0, 2.0 - i * 0.18, 1.2 + i * 0.12) * CFrame.Angles(math.rad(-35), 0, 0), color)
	end
	pointyEar(m, -0.22, 3.4, -1.0, 0.3, body)
	pointyEar(m, 0.22, 3.4, -1.0, 0.3, body)
end

builders.whale = function(m: Model)
	local deep, glow, star = Color3.fromRGB(40, 30, 110), Color3.fromRGB(120, 90, 255), Color3.fromRGB(255, 255, 220)
	ball(m, "Body", 2.4, Vector3.new(0, 1.5, 0), deep)
	ball(m, "BodyBack", 2.1, Vector3.new(0, 1.55, 0.9), deep)
	ball(m, "BodyTail", 1.5, Vector3.new(0, 1.65, 1.7), deep)
	ball(m, "Belly", 1.8, Vector3.new(0, 1.05, -0.2), glow)
	eyes(m, 1.8, -1.12, 0.6, 0.3)
	part(m, "Smile", Vector3.new(0.9, 0.08, 0.05), CFrame.new(0, 1.3, -1.15), Color3.fromRGB(20, 15, 60))
	-- Schwanzflosse und Seitenflossen
	part(m, "TailStem", Vector3.new(0.8, 0.8, 1.2), CFrame.new(0, 1.7, 2.3) * CFrame.Angles(math.rad(-15), 0, 0), deep)
	for _, side in { -1, 1 } do
		part(m, "Fluke", Vector3.new(1.3, 0.15, 0.7), CFrame.new(side * 0.6, 2.05, 2.9) * CFrame.Angles(0, math.rad(side * 20), math.rad(side * 15)), glow, Enum.Material.Neon)
		part(m, "Fin", Vector3.new(0.9, 0.12, 0.5), CFrame.new(side * 1.25, 1.1, -0.2) * CFrame.Angles(0, 0, math.rad(side * -30)), glow)
	end
	-- Sterne auf dem Ruecken (Kosmos-Muster)
	local rng = Random.new(11)
	for _ = 1, 9 do
		local a = rng:NextNumber(-1.1, 1.1)
		local z = rng:NextNumber(-0.6, 1.6)
		ball(m, "Star", rng:NextNumber(0.12, 0.22), Vector3.new(math.sin(a) * 1.02, 1.6 + math.cos(a) * 0.98, z), star, Enum.Material.Neon)
	end
	-- Wasser-/Sternenfontaene
	part(m, "Spout", Vector3.new(0.2, 0.7, 0.2), CFrame.new(0, 3.0, -0.2), Color3.fromRGB(170, 220, 255), Enum.Material.Neon)
	ball(m, "SpoutTop", 0.5, Vector3.new(0, 3.45, -0.2), Color3.fromRGB(200, 240, 255), Enum.Material.Neon)
end

-------------------------------------------------------------------------------
-- Legendary Egg
-------------------------------------------------------------------------------
builders.turtle = function(m: Model)
	local skin, shell, lava = Color3.fromRGB(70, 60, 55), Color3.fromRGB(40, 30, 30), Color3.fromRGB(255, 100, 20)
	for _, x in { -0.75, 0.75 } do
		for _, z in { -0.65, 0.65 } do
			part(m, "Leg", Vector3.new(0.5, 0.6, 0.5), CFrame.new(x, 0.3, z), skin)
		end
	end
	part(m, "ShellBase", Vector3.new(2.1, 0.5, 2.3), CFrame.new(0, 0.85, 0), shell, Enum.Material.Basalt)
	ball(m, "Shell", 2.2, Vector3.new(0, 1.1, 0), shell, Enum.Material.Basalt)
	-- gluehende Lavaspalten und kleine Vulkane
	for i = 0, 5 do
		local a = i * math.pi / 3
		part(m, "LavaCrack", Vector3.new(0.12, 0.08, 0.9), CFrame.new(math.sin(a) * 0.65, 1.95, math.cos(a) * 0.65) * CFrame.Angles(0, a, math.rad(-35)), lava, Enum.Material.Neon)
	end
	part(m, "Volcano", Vector3.new(0.6, 0.5, 0.6), CFrame.new(0, 2.25, 0.1), shell, Enum.Material.Basalt)
	ball(m, "Magma", 0.45, Vector3.new(0, 2.5, 0.1), lava, Enum.Material.Neon)
	ball(m, "Head", 0.9, Vector3.new(0, 1.1, -1.45), skin)
	eyes(m, 1.25, -1.85, 0.22, 0.2)
	part(m, "Tail", Vector3.new(0.3, 0.3, 0.6), CFrame.new(0, 0.6, 1.3), skin)
end

builders.robodog = function(m: Model)
	local chrome, dark, neon = Color3.fromRGB(190, 196, 206), Color3.fromRGB(50, 55, 66), Color3.fromRGB(60, 240, 255)
	legs(m, dark, 0.35, 0.85, 0.55, 0.75)
	for _, x in { -0.55, 0.55 } do
		for _, z in { -0.75, 0.75 } do
			ball(m, "Joint", 0.4, Vector3.new(x, 0.85, z), chrome, Enum.Material.Metal)
		end
	end
	part(m, "Body", Vector3.new(1.4, 1.0, 2.1), CFrame.new(0, 1.4, 0.05), chrome, Enum.Material.Metal)
	part(m, "Panel", Vector3.new(1.42, 0.25, 1.4), CFrame.new(0, 1.55, 0.1), dark)
	part(m, "PowerCore", Vector3.new(0.5, 0.5, 0.06), CFrame.new(0.72, 1.4, 0.2) * CFrame.Angles(0, math.rad(90), 0), neon, Enum.Material.Neon)
	part(m, "Head", Vector3.new(1.2, 1.0, 1.1), CFrame.new(0, 2.35, -0.95), chrome, Enum.Material.Metal)
	part(m, "Visor", Vector3.new(1.0, 0.3, 0.1), CFrame.new(0, 2.45, -1.52), neon, Enum.Material.Neon)
	part(m, "Jaw", Vector3.new(0.7, 0.35, 0.5), CFrame.new(0, 1.95, -1.5), dark)
	for _, side in { -1, 1 } do
		part(m, "Ear", Vector3.new(0.2, 0.6, 0.4), CFrame.new(side * 0.45, 3.0, -0.9) * CFrame.Angles(0, 0, math.rad(side * -15)), dark)
	end
	part(m, "Antenna", Vector3.new(0.08, 0.8, 0.08), CFrame.new(0.3, 3.2, -0.7), dark)
	ball(m, "AntennaTip", 0.25, Vector3.new(0.3, 3.65, -0.7), Color3.fromRGB(255, 60, 60), Enum.Material.Neon)
	part(m, "Tail", Vector3.new(0.15, 0.15, 0.9), CFrame.new(0, 1.9, 1.35) * CFrame.Angles(math.rad(-40), 0, 0), chrome, Enum.Material.Metal)
	ball(m, "TailLight", 0.25, Vector3.new(0, 2.25, 1.7), neon, Enum.Material.Neon)
end

builders.phoenix = function(m: Model)
	local red, orange, yellow = Color3.fromRGB(230, 50, 30), Color3.fromRGB(255, 130, 30), Color3.fromRGB(255, 220, 80)
	ball(m, "Body", 1.6, Vector3.new(0, 1.5, 0), red)
	ball(m, "Chest", 1.1, Vector3.new(0, 1.5, -0.45), orange)
	ball(m, "Head", 1.0, Vector3.new(0, 2.4, -0.55), red)
	part(m, "Beak", Vector3.new(0.25, 0.25, 0.45), CFrame.new(0, 2.3, -1.1) * CFrame.Angles(math.rad(20), 0, 0), yellow)
	eyes(m, 2.5, -0.98, 0.22, 0.18)
	-- Flammenkamm
	for i = 0, 2 do
		part(m, "Crest", Vector3.new(0.15, 0.6 - i * 0.12, 0.25), CFrame.new(0, 3.0 - i * 0.05, -0.55 + i * 0.25) * CFrame.Angles(math.rad(-20 - i * 15), 0, 0), i == 0 and yellow or orange, Enum.Material.Neon)
	end
	-- gestufte Feuerfluegel
	for _, side in { -1, 1 } do
		for i = 0, 2 do
			local colors = { red, orange, yellow }
			part(m, "Wing", Vector3.new(1.1 - i * 0.15, 0.12, 0.8 - i * 0.12), CFrame.new(side * (0.9 + i * 0.75), 1.8 + i * 0.4, 0.1 + i * 0.1) * CFrame.Angles(0, 0, math.rad(side * (20 + i * 12))), colors[i + 1], i == 0 and Enum.Material.SmoothPlastic or Enum.Material.Neon)
		end
	end
	-- lange Schwanzfedern
	for i, x in { -0.3, 0, 0.3 } do
		part(m, "TailFeather", Vector3.new(0.18, 0.12, 1.6), CFrame.new(x, 1.1, 1.3) * CFrame.Angles(math.rad(25), math.rad(x * 40), 0), i == 2 and yellow or orange, Enum.Material.Neon)
	end
end

builders.lion = function(m: Model)
	local gold, mane, crown, cape = Color3.fromRGB(240, 185, 70), Color3.fromRGB(255, 140, 30), Color3.fromRGB(255, 215, 60), Color3.fromRGB(170, 20, 40)
	legs(m, gold, 0.5, 0.9, 0.55, 0.8)
	part(m, "Body", Vector3.new(1.5, 1.2, 2.3), CFrame.new(0, 1.5, 0.15), gold)
	-- Umhang mit Goldsaum
	part(m, "Cape", Vector3.new(1.7, 0.15, 2.0), CFrame.new(0, 2.15, 0.35) * CFrame.Angles(math.rad(-8), 0, 0), cape, Enum.Material.Fabric)
	part(m, "CapeTrim", Vector3.new(1.75, 0.18, 0.2), CFrame.new(0, 2.05, 1.35), crown, Enum.Material.Metal)
	-- Sonnenmaehne: Ring aus leuchtenden Strahlen
	ball(m, "ManeCore", 1.9, Vector3.new(0, 2.6, -0.85), mane)
	for i = 0, 11 do
		local a = i * math.pi / 6
		local pos = Vector3.new(math.cos(a) * 1.05, 2.6 + math.sin(a) * 1.05, -0.8)
		part(m, "SunRay", Vector3.new(0.3, 0.7, 0.2), CFrame.new(pos) * CFrame.Angles(0, 0, a - math.pi / 2), i % 2 == 0 and Color3.fromRGB(255, 220, 80) or mane, Enum.Material.Neon)
	end
	ball(m, "Face", 1.25, Vector3.new(0, 2.55, -1.3), gold)
	part(m, "Muzzle", Vector3.new(0.7, 0.45, 0.35), CFrame.new(0, 2.3, -1.88), Color3.fromRGB(255, 235, 190))
	ball(m, "Nose", 0.25, Vector3.new(0, 2.5, -2.02), Color3.fromRGB(120, 60, 40))
	eyes(m, 2.75, -1.85, 0.27, 0.22)
	-- Krone
	cyl(m, "Crown", 0.4, 1.0, Vector3.new(0, 3.55, -1.15), crown, Enum.Material.Metal)
	for i = 0, 4 do
		local a = i * math.pi * 2 / 5
		part(m, "CrownSpike", Vector3.new(0.22, 0.4, 0.22), CFrame.new(math.sin(a) * 0.4, 3.9, -1.15 + math.cos(a) * 0.4) * CFrame.Angles(0, a, math.rad(45)), crown, Enum.Material.Metal)
	end
	ball(m, "CrownGem", 0.28, Vector3.new(0, 3.55, -1.66), Color3.fromRGB(60, 150, 255), Enum.Material.Neon)
	part(m, "Tail", Vector3.new(0.2, 0.2, 1.2), CFrame.new(0, 1.8, 1.7) * CFrame.Angles(math.rad(-30), 0, 0), gold)
	ball(m, "TailTuft", 0.45, Vector3.new(0, 2.15, 2.25), mane, Enum.Material.Neon)
end

-------------------------------------------------------------------------------
-- Effekte je Seltenheit
-------------------------------------------------------------------------------
local function emitter(parent: Instance, color: Color3, rate: number, size: number)
	local e = Instance.new("ParticleEmitter")
	e.Name = "RarityParticles"
	e.Rate = rate
	e.Lifetime = NumberRange.new(0.8, 1.4)
	e.Speed = NumberRange.new(0.5, 1.5)
	e.SpreadAngle = Vector2.new(180, 180)
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, size), NumberSequenceKeypoint.new(1, 0) })
	e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.2), NumberSequenceKeypoint.new(1, 1) })
	e.Color = ColorSequence.new(color)
	e.LightEmission = 0.8
	e.Parent = parent
	return e
end

local function addEffects(m: Model, root: BasePart, rarity: string, color: Color3, height: number)
	if rarity == "Rare" then
		emitter(root, color, 2, 0.25)
	elseif rarity == "Epic" or rarity == "Legendary" then
		local legendary = rarity == "Legendary"
		-- Aura-Ring am Boden (dreht sich beim Folgen)
		local ring = part(m, "AuraRing", Vector3.new(0.08, 3.6, 3.6), CFrame.new(0, 0.06, 0) * CFrame.Angles(0, 0, math.rad(90)), color, Enum.Material.Neon, Enum.PartType.Cylinder)
		ring.Transparency = 0.55
		ring:SetAttribute("FX", "spin")
		if legendary then
			local outer = part(m, "AuraRing2", Vector3.new(0.06, 4.6, 4.6), CFrame.new(0, 0.04, 0) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(255, 245, 200), Enum.Material.Neon, Enum.PartType.Cylinder)
			outer.Transparency = 0.75
			outer:SetAttribute("FX", "spin")
			-- Heiligenschein ueber dem Kopf
			local halo = part(m, "Halo", Vector3.new(0.1, 1.3, 1.3), CFrame.new(0, height + 0.5, 0) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(255, 230, 120), Enum.Material.Neon, Enum.PartType.Cylinder)
			halo.Transparency = 0.25
			halo:SetAttribute("FX", "bob")
			local holeCover = part(m, "HaloInner", Vector3.new(0.12, 0.9, 0.9), halo.CFrame, Color3.fromRGB(255, 255, 255), Enum.Material.Neon, Enum.PartType.Cylinder)
			holeCover.Transparency = 0.8
			holeCover:SetAttribute("FX", "bob")
		end
		emitter(root, color, legendary and 9 or 5, legendary and 0.45 or 0.32)
		local light = Instance.new("PointLight")
		light.Name = "RarityLight"
		light.Color = color
		light.Range = legendary and 12 or 8
		light.Brightness = legendary and 2 or 1
		light.Shadows = false
		light.Parent = root
	end
end

-- Stufe aus der Pet-Schmiede sichtbar machen, ohne das Pet umzufaerben:
-- Gold = kleine goldene Krone + Goldfunken, Diamant = schwebender Diamant + Glitzern
local function addTier(m: Model, root: BasePart, tier: number, height: number)
	if tier == 1 then
		local gold = Color3.fromRGB(255, 200, 40)
		local y = height + 0.22
		local band = part(m, "TierCrown", Vector3.new(0.28, 0.9, 0.9), CFrame.new(0, y, 0) * CFrame.Angles(0, 0, math.rad(90)), gold, Enum.Material.Metal, Enum.PartType.Cylinder)
		band:SetAttribute("FX", "bob")
		for i = 0, 2 do
			local angle = math.rad(i * 120)
			local spike = part(m, "TierCrownSpike", Vector3.new(0.2, 0.32, 0.2), CFrame.new(math.cos(angle) * 0.36, y + 0.28, math.sin(angle) * 0.36) * CFrame.Angles(0, angle, math.rad(45)), gold, Enum.Material.Metal)
			spike:SetAttribute("FX", "bob")
		end
		local e = emitter(root, gold, 3, 0.22)
		e.Name = "TierParticles"
	elseif tier >= 2 then
		local cyan = Color3.fromRGB(120, 235, 255)
		local gem = part(m, "TierGem", Vector3.new(0.55, 0.55, 0.55), CFrame.new(0, height + 0.75, 0) * CFrame.Angles(math.rad(45), 0, math.rad(45)), cyan, Enum.Material.Neon)
		gem.Transparency = 0.15
		gem:SetAttribute("FX", "bob")
		local e = emitter(root, cyan, 6, 0.26)
		e.Name = "TierParticles"
		local light = Instance.new("PointLight")
		light.Name = "TierLight"
		light.Color = cyan
		light.Range = 7
		light.Brightness = 1.2
		light.Shadows = false
		light.Parent = root
	end
end

-- PetConfig wird erst beim Bauen gelesen (vermeidet Lade-Reihenfolgeprobleme)
local PetConfig
local function config()
	if not PetConfig then
		PetConfig = require(script.Parent:WaitForChild("KebabPetConfig"))
	end
	return PetConfig
end

-- Eigene Modelle aus ReplicatedStorage > KebabAssetOverrides (siehe KebabAssets)
local Assets
local function assets()
	if not Assets then
		Assets = require(script.Parent:WaitForChild("KebabAssets"))
	end
	return Assets
end

-- Farben der eigenen 3D-Pets (erzeugt von tools/petgen)
local Palette
local function palette()
	if Palette == nil then
		local module = script.Parent:FindFirstChild("KebabPetPalette")
		Palette = module and require(module) or false
	end
	return Palette
end

-- Eigenes 3D-Pet einfaerben: Teilnamen vereinheitlichen ("dog_Body" -> "Body"),
-- Farbe/Material aus der Palette, Texturen/SurfaceAppearance entfernen
local function applyPalette(model: Model, petId: string)
	local colors = palette() and palette()[petId]
	if not colors then
		return
	end
	local prefix = string.lower(petId) .. "_"
	for _, d in model:GetDescendants() do
		if d:IsA("SurfaceAppearance") or d:IsA("Decal") or d:IsA("Texture") then
			d:Destroy()
		elseif d:IsA("BasePart") then
			if string.sub(string.lower(d.Name), 1, #prefix) == prefix then
				d.Name = string.sub(d.Name, #prefix + 1)
			end
			local entry = colors[d.Name]
			if entry then
				d.Color = entry.color
				if entry.material == "Neon" then
					d.Material = Enum.Material.Neon
				else
					d.Material = Enum.Material.SmoothPlastic
					d.Reflectance = if entry.material == "Metal" then 0.3 else 0
				end
				if d:IsA("MeshPart") then
					d.TextureID = ""
				end
			end
		end
	end
	model:SetAttribute("OwnPet", true)
end

function PetModels.build(petId: string, options: { [string]: any }?): Model?
	local builder = builders[petId]
	if not builder then
		return nil
	end
	local model: Model
	local root: BasePart
	local height = 0
	-- Reihenfolge: eigenes 3D-Pet > Pet-Paket > eingebautes Part-Modell
	local own = assets().findOwnPet(petId)
	local override = own or assets().find("Pets", petId)
	local prepared = override and assets().prepare(override :: Model, { height = 3.2 })
	if prepared and own then
		applyPalette(prepared, petId)
	end
	if prepared then
		model = prepared
		root = model.PrimaryPart :: BasePart
		height = model:GetAttribute("Height") or 3.2
		for _, p in model:GetDescendants() do
			if p:IsA("BasePart") then
				p.CastShadow = false
			end
		end
	else
		model = Instance.new("Model")
		root = part(model, "Root", Vector3.new(1, 1, 1), CFrame.new(0, 0, 0), WHITE) -- Pivot = Bodenmitte
		root.Transparency = 1
		builder(model)
		model.PrimaryPart = root
		for _, p in model:GetChildren() do
			if p:IsA("BasePart") and p ~= root then
				height = math.max(height, p.Position.Y + p.Size.Y / 2)
			end
		end
	end
	model.Name = "Pet_" .. petId
	local pet = config().PetsById[petId]
	local rarity = pet and pet.rarity or "Common"
	local tier = config().clampTier(options and options.tier)
	if not (options and options.effects == false) then
		addEffects(model, root, rarity, config().Rarities[rarity].color, height)
		addTier(model, root, tier, height)
	end
	model:SetAttribute("Height", height)
	model:SetAttribute("Tier", tier)
	model:SetAttribute("PetId", petId)
	model:SetAttribute("Rarity", rarity)
	return model
end

-------------------------------------------------------------------------------
-- Eier: Ellipsoid (SpecialMesh "Sphere") mit eigener Dekoration je Ei
-------------------------------------------------------------------------------
local function shell(m: Model, a: number, b: number, color: Color3, material: Enum.Material?): Part
	local p = part(m, "Shell", Vector3.new(a * 2, b * 2, a * 2), CFrame.new(0, b, 0), color, material)
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Sphere
	mesh.Parent = p
	return p
end

-- Punkt auf der Ei-Oberflaeche (Hoehe y ueber Boden, Winkel a)
local function surface(a: number, b: number, y: number, angle: number, inset: number?): (Vector3, Vector3)
	local rel = math.clamp((y - b) / b, -0.98, 0.98)
	local r = a * math.sqrt(1 - rel * rel) - (inset or 0)
	local dir = Vector3.new(math.sin(angle), 0, -math.cos(angle))
	return Vector3.new(0, y, 0) + dir * r, dir
end

local eggBuilders = {}

eggBuilders.basic = function(m: Model, a: number, b: number)
	shell(m, a, b, Color3.fromRGB(250, 248, 238))
	local spot = Color3.fromRGB(110, 200, 90)
	for _, s in { { 0.5, 0, 0.5 }, { 0.9, 1.2, 0.38 }, { 1.35, 2.4, 0.42 }, { 0.7, 3.4, 0.32 }, { 1.2, 4.6, 0.36 }, { 0.45, 5.4, 0.3 } } do
		local pos = surface(a, b, b * s[1], s[2], s[3] * a * 0.25)
		ball(m, "Spot", s[3] * a * 0.9, pos, spot)
	end
	-- Grasnest am Boden
	for i = 0, 15 do
		local ang = i * math.pi / 8
		part(m, "Grass", Vector3.new(0.15 * a, 0.5 * a, 0.15 * a), CFrame.new(math.sin(ang) * a * 0.85, 0.2 * a, math.cos(ang) * a * 0.85) * CFrame.Angles(math.rad(math.sin(ang * 3) * 20), ang, math.rad(15)), Color3.fromRGB(90, 170, 70), Enum.Material.Grass)
	end
end

eggBuilders.premium = function(m: Model, a: number, b: number)
	shell(m, a, b, Color3.fromRGB(60, 120, 230), Enum.Material.SmoothPlastic)
	local gold = Color3.fromRGB(255, 200, 60)
	for _, y in { 0.75, 1.25 } do
		local h = b * y
		local rel = (h - b) / b
		local r = a * math.sqrt(1 - rel * rel)
		cyl(m, "Band", 0.12 * b, r * 2 + 0.06, Vector3.new(0, h, 0), gold, Enum.Material.Metal)
	end
	-- goldener Stern vorne
	local pos = surface(a, b, b * 1.0, 0, -0.05)
	for _, rot in { 0, 45 } do
		part(m, "Star", Vector3.new(a * 0.45, a * 0.45, 0.08), CFrame.new(pos) * CFrame.Angles(0, 0, math.rad(rot)), gold, Enum.Material.Neon)
	end
	ball(m, "TopGem", a * 0.25, Vector3.new(0, b * 2 - a * 0.05, 0), gold, Enum.Material.Metal)
end

eggBuilders.elite = function(m: Model, a: number, b: number)
	local s = shell(m, a, b, Color3.fromRGB(150, 80, 230), Enum.Material.Glass)
	s.Transparency = 0.25
	ball(m, "Core", a * 0.9, Vector3.new(0, b, 0), Color3.fromRGB(200, 150, 255), Enum.Material.Neon)
	-- Kristallsplitter am Fuss und oben
	local crystal = Color3.fromRGB(120, 240, 255)
	for i = 0, 6 do
		local ang = i * math.pi * 2 / 7
		local base = Vector3.new(math.sin(ang) * a * 0.85, a * 0.25, math.cos(ang) * a * 0.85)
		part(m, "Crystal", Vector3.new(a * 0.22, a * (0.6 + (i % 3) * 0.2), a * 0.22), CFrame.lookAt(base, base + Vector3.new(math.sin(ang), 1.6, math.cos(ang))) * CFrame.Angles(math.rad(-90), 0, 0), crystal, Enum.Material.Neon)
	end
	part(m, "TopCrystal", Vector3.new(a * 0.3, a * 0.7, a * 0.3), CFrame.new(0, b * 2 + a * 0.15, 0) * CFrame.Angles(0, math.rad(45), 0), crystal, Enum.Material.Neon)
end

eggBuilders.legendary = function(m: Model, a: number, b: number)
	shell(m, a, b, Color3.fromRGB(30, 26, 40), Enum.Material.SmoothPlastic)
	local gold = Color3.fromRGB(255, 200, 50)
	-- leuchtende Goldrisse (Zickzack) rundherum
	for k = 0, 3 do
		local ang0 = k * math.pi / 2
		for i = 0, 4 do
			local y = b * (0.45 + i * 0.28)
			local ang = ang0 + (i % 2 == 0 and 0.12 or -0.12)
			local pos = surface(a, b, y, ang, -0.02)
			part(m, "GoldCrack", Vector3.new(0.12 * a, b * 0.32, 0.06), CFrame.lookAt(pos, pos + Vector3.new(math.sin(ang), 0, -math.cos(ang))) * CFrame.Angles(0, 0, math.rad(i % 2 == 0 and 25 or -25)), gold, Enum.Material.Neon)
		end
	end
	-- Krone oben
	local top = b * 2
	cyl(m, "Crown", a * 0.3, a * 0.8, Vector3.new(0, top - a * 0.05, 0), gold, Enum.Material.Metal)
	for i = 0, 4 do
		local ang = i * math.pi * 2 / 5
		part(m, "CrownSpike", Vector3.new(a * 0.14, a * 0.3, a * 0.14), CFrame.new(math.sin(ang) * a * 0.3, top + a * 0.2, math.cos(ang) * a * 0.3) * CFrame.Angles(0, ang, math.rad(45)), gold, Enum.Material.Metal)
	end
	-- schwebender Sternenring
	local ring = Instance.new("Model")
	ring.Name = "OrbitRing"
	ring.Parent = m
	for i = 0, 17 do
		local ang = i * math.pi / 9
		ball(ring :: any, "Orbit", a * 0.16, Vector3.new(math.sin(ang) * a * 1.45, b * 1.1, math.cos(ang) * a * 1.45), i % 3 == 0 and Color3.fromRGB(255, 255, 230) or gold, Enum.Material.Neon)
	end
end

-- scale 1 = ca. 4 x 5 Studs
function PetModels.buildEgg(eggId: string, scale: number?): Model?
	local builder = eggBuilders[eggId]
	if not builder then
		return nil
	end
	scale = scale or 1
	local a, b = 2 * scale, 2.5 * scale
	local override = assets().find("Eggs", eggId)
	local model = override and assets().prepare(override, { height = b * 2 })
	if model then
		model.Name = "Egg_" .. eggId
		model:SetAttribute("EggId", eggId)
		model:SetAttribute("Height", b * 2)
		return model
	end
	model = Instance.new("Model")
	model.Name = "Egg_" .. eggId
	local root = part(model, "Root", Vector3.new(1, 1, 1), CFrame.new(0, 0, 0), WHITE)
	root.Transparency = 1
	builder(model, a, b)
	model.PrimaryPart = root
	model:SetAttribute("EggId", eggId)
	model:SetAttribute("Height", b * 2)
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

function PetModels.eggIds(): { string }
	local list = {}
	for id in eggBuilders do
		table.insert(list, id)
	end
	return list
end

return PetModels
