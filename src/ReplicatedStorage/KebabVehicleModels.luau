--[[
	KebabVehicleModels  (ModuleScript)
	Ort: ReplicatedStorage > KebabVehicleModels

	Detaillierte, stilisierte Fahrzeuge aus Parts: Karosserie mit Motorhaube,
	Fensterscheiben mit Saeulen, Raeder mit Felgen, Scheinwerfer, Ruecklichter,
	Kuehlergrill, Stossstangen, Spiegel und Kennzeichen.

	VehicleModels.build(kind, color, options) -> Model
	  kind: "sedan" | "hatchback" | "van" | "taxi" | "pickup"
	  Pivot (PrimaryPart "Body") steht in der Mitte am Boden, die Fahrzeugnase
	  zeigt nach -Z (LookVector). Benutzt vom Server (Parkplatz, Drive-In) und
	  vom Client (Strassenverkehr).
	options.collide = true, wenn das Fahrzeug Kollision haben soll (geparkt)
]]

local VehicleModels = {}

VehicleModels.Kinds = { "sedan", "hatchback", "van", "taxi", "pickup" }
VehicleModels.Colors = {
	Color3.fromRGB(200, 40, 45),
	Color3.fromRGB(40, 95, 200),
	Color3.fromRGB(240, 240, 240),
	Color3.fromRGB(35, 35, 42),
	Color3.fromRGB(60, 160, 95),
	Color3.fromRGB(250, 180, 40),
	Color3.fromRGB(140, 145, 155),
	Color3.fromRGB(120, 60, 160),
}

local GLASS = Color3.fromRGB(120, 175, 215)
local TRIM = Color3.fromRGB(40, 42, 48)
local CHROME = Color3.fromRGB(200, 205, 212)
local TIRE = Color3.fromRGB(28, 28, 30)

local function part(model: Model, name: string, size: Vector3, offset: CFrame, color: Color3, material: Enum.Material?, collide: boolean?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CanCollide = collide == true
	p.CanQuery = collide == true
	p.CanTouch = false
	p.Size = size
	p.CFrame = offset
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = model
	return p
end

local function wheel(model: Model, x: number, z: number, radius: number)
	local tire = part(model, "Tire", Vector3.new(0.9, radius * 2, radius * 2), CFrame.new(x, radius, z), TIRE)
	tire.Shape = Enum.PartType.Cylinder
	local rim = part(model, "Rim", Vector3.new(0.95, radius * 1.2, radius * 1.2), CFrame.new(x + (x > 0 and 0.02 or -0.02), radius, z), CHROME, Enum.Material.Metal)
	rim.Shape = Enum.PartType.Cylinder
	rim.CastShadow = false
end

--[[
	Gemeinsamer Aufbau. spec:
	  length, width, bodyH (Unterkoerper), cabinH, cabinLen, cabinZ (Mitte),
	  hoodDrop (wie weit die Motorhaube tiefer liegt), wheelR, wheelZ
]]
local function base(model: Model, color: Color3, spec, collide: boolean?)
	local L, W = spec.length, spec.width
	local floor = spec.wheelR * 0.9
	local bodyTop = floor + spec.bodyH
	local body = part(model, "Body", Vector3.new(W, spec.bodyH, L), CFrame.new(0, floor + spec.bodyH / 2, 0), color, nil, collide)
	-- Kabine aus Glas, darueber Dach und Saeulen in Wagenfarbe
	local cz, cl, ch = spec.cabinZ, spec.cabinLen, spec.cabinH
	part(model, "Glass", Vector3.new(W - 0.5, ch, cl), CFrame.new(0, bodyTop + ch / 2, cz), GLASS, Enum.Material.Glass).Transparency = 0.15
	part(model, "Roof", Vector3.new(W - 0.4, 0.25, cl + 0.1), CFrame.new(0, bodyTop + ch + 0.12, cz), color)
	for _, z in { cz - cl / 2 + 0.15, cz + cl / 2 - 0.15, cz } do
		for _, side in { -1, 1 } do
			part(model, "Pillar", Vector3.new(0.12, ch, 0.3), CFrame.new(side * (W / 2 - 0.22), bodyTop + ch / 2, z), color)
		end
	end
	-- Front: Grill, Scheinwerfer, Stossstange, Kennzeichen
	local front = -L / 2
	part(model, "Grille", Vector3.new(W * 0.45, spec.bodyH * 0.45, 0.12), CFrame.new(0, floor + spec.bodyH * 0.45, front - 0.04), TRIM)
	for _, side in { -1, 1 } do
		part(model, "Headlight", Vector3.new(W * 0.2, spec.bodyH * 0.28, 0.1), CFrame.new(side * W * 0.34, floor + spec.bodyH * 0.6, front - 0.05), Color3.fromRGB(255, 248, 215), Enum.Material.Neon)
		part(model, "Taillight", Vector3.new(W * 0.18, spec.bodyH * 0.25, 0.1), CFrame.new(side * W * 0.36, floor + spec.bodyH * 0.62, -front + 0.05), Color3.fromRGB(220, 25, 25), Enum.Material.Neon)
		part(model, "Mirror", Vector3.new(0.35, 0.3, 0.25), CFrame.new(side * (W / 2 + 0.12), bodyTop + 0.25, cz - cl / 2 + 0.3), color)
		part(model, "SideTrim", Vector3.new(0.06, 0.18, L * 0.8), CFrame.new(side * (W / 2 + 0.02), floor + spec.bodyH * 0.4, 0), TRIM)
	end
	part(model, "BumperF", Vector3.new(W + 0.1, 0.45, 0.35), CFrame.new(0, floor + 0.2, front - 0.1), TRIM)
	part(model, "BumperR", Vector3.new(W + 0.1, 0.45, 0.35), CFrame.new(0, floor + 0.2, -front + 0.1), TRIM)
	part(model, "Plate", Vector3.new(1.4, 0.4, 0.05), CFrame.new(0, floor + 0.55, front - 0.3), Color3.fromRGB(245, 245, 245))
	part(model, "PlateR", Vector3.new(1.4, 0.4, 0.05), CFrame.new(0, floor + 0.55, -front + 0.3), Color3.fromRGB(245, 245, 245))
	for _, x in { -(W / 2 - 0.35), W / 2 - 0.35 } do
		for _, z in { -spec.wheelZ, spec.wheelZ } do
			wheel(model, x, z, spec.wheelR)
		end
	end
	return body, bodyTop
end

local specs = {
	sedan = { length = 12, width = 5.6, bodyH = 1.5, cabinH = 1.6, cabinLen = 5.4, cabinZ = 0.6, wheelR = 1.1, wheelZ = 3.7 },
	hatchback = { length = 10, width = 5.4, bodyH = 1.5, cabinH = 1.7, cabinLen = 5.2, cabinZ = 1.2, wheelR = 1.05, wheelZ = 3.2 },
	van = { length = 13, width = 6, bodyH = 1.6, cabinH = 3.0, cabinLen = 10, cabinZ = 1.0, wheelR = 1.15, wheelZ = 4.1 },
	taxi = { length = 12, width = 5.6, bodyH = 1.5, cabinH = 1.6, cabinLen = 5.4, cabinZ = 0.6, wheelR = 1.1, wheelZ = 3.7 },
	pickup = { length = 13, width = 6, bodyH = 1.8, cabinH = 1.8, cabinLen = 4, cabinZ = -1.6, wheelR = 1.3, wheelZ = 4.1 },
}

-- Eigene Fahrzeugmodelle aus ReplicatedStorage > KebabAssetOverrides > Vehicles
local Assets
local function overrideFor(kind: string, length: number, collide: boolean?): Model?
	if not Assets then
		Assets = require(script.Parent:WaitForChild("KebabAssets"))
	end
	local source = Assets.find("Vehicles", kind)
	return source and Assets.prepare(source, { length = length, collide = collide, rootName = "Body" }) or nil
end

function VehicleModels.build(kind: string, color: Color3, options: { [string]: any }?): Model
	options = options or {}
	local spec = specs[kind] or specs.sedan
	local custom = overrideFor(kind, spec.length, options.collide)
	if custom then
		custom.Name = "Vehicle_" .. kind
		return custom
	end
	local model = Instance.new("Model")
	model.Name = "Vehicle_" .. kind
	if kind == "taxi" then
		color = Color3.fromRGB(250, 205, 40)
	end
	local body, bodyTop = base(model, color, spec, options.collide)
	if kind == "taxi" then
		local sign = part(model, "TaxiSign", Vector3.new(1.8, 0.5, 0.8), CFrame.new(0, bodyTop + spec.cabinH + 0.5, spec.cabinZ), Color3.fromRGB(255, 255, 230), Enum.Material.Neon)
		sign.CastShadow = false
		part(model, "Checker", Vector3.new(0.08, 0.3, spec.length * 0.7), CFrame.new(-(spec.width / 2 + 0.03), bodyTop - 0.3, 0), Color3.fromRGB(30, 30, 30))
		part(model, "Checker", Vector3.new(0.08, 0.3, spec.length * 0.7), CFrame.new(spec.width / 2 + 0.03, bodyTop - 0.3, 0), Color3.fromRGB(30, 30, 30))
	elseif kind == "pickup" then
		-- offene Ladeflaeche mit Bordwaenden
		local bedZ = spec.length / 2 - 3
		part(model, "BedFloor", Vector3.new(spec.width - 0.6, 0.2, 5.4), CFrame.new(0, bodyTop + 0.1, bedZ), TRIM)
		for _, side in { -1, 1 } do
			part(model, "BedWall", Vector3.new(0.25, 0.9, 5.4), CFrame.new(side * (spec.width / 2 - 0.15), bodyTop + 0.45, bedZ), color)
		end
		part(model, "Tailgate", Vector3.new(spec.width - 0.3, 0.9, 0.25), CFrame.new(0, bodyTop + 0.45, spec.length / 2 - 0.15), color)
		part(model, "Crate", Vector3.new(2, 1, 2), CFrame.new(0.6, bodyTop + 0.7, bedZ + 0.5), Color3.fromRGB(190, 150, 100), Enum.Material.WoodPlanks)
	elseif kind == "van" then
		part(model, "Stripe", Vector3.new(spec.width + 0.04, 0.4, 9), CFrame.new(0, bodyTop + 0.4, 1.4), Color3.fromRGB(255, 255, 255))
		part(model, "RoofRack", Vector3.new(spec.width - 1, 0.2, 6), CFrame.new(0, bodyTop + spec.cabinH + 0.35, 1.5), TRIM)
	end
	model.PrimaryPart = body
	-- Pivot am Boden in der Mitte, damit PivotTo(Bodenposition) direkt passt
	model.WorldPivot = CFrame.new(0, 0, 0)
	body.PivotOffset = CFrame.new(0, -body.Position.Y, 0)
	return model
end

-- Platziert ein Fahrzeug: cf = Bodenmitte, Nase in LookVector-Richtung
function VehicleModels.place(model: Model, cf: CFrame)
	model:PivotTo(cf)
end

return VehicleModels
