-- Baut die Ei- und Tiermodelle (build/*/Kebab*.luau) in der Simulation, prüft sie
-- und schreibt sie als .rbxmx-Modelldateien sowie als Szene für die Vorschaubilder.
-- Aufruf über tools/build_modelle.py
local Sim = __load(HERE .. "mock.luau", nil)()
__load(HERE .. "services.luau", nil)(Sim)
local data = Sim.data
local mtype = Sim.typeof
local ws = Sim.getService("Workspace")
local BUILD = HERE .. "../../build/"
local Vector3 = Sim.Vector3

local fails = 0
local function check(c, m)
	if not c then
		fails += 1
		print("[FAIL] " .. m)
	end
end

-- ---------------------------------------------------------------- rbxmx-Export

local ENUMS = {
	Material = { Plastic = 256, SmoothPlastic = 272, Neon = 288, Wood = 512, WoodPlanks = 528, Marble = 784, Slate = 800,
		Concrete = 816, Granite = 832, Brick = 848, Pebble = 864, Cobblestone = 880, CorrodedMetal = 1040,
		DiamondPlate = 1056, Foil = 1072, Metal = 1088, Grass = 1280, Sand = 1296, Fabric = 1312, Ice = 1536,
		Glass = 1568, ForceField = 1584 },
	PartType = { Ball = 0, Block = 1, Cylinder = 2 },
	MeshType = { Sphere = 3 },
	SurfaceType = { Smooth = 0 },
	Font = { SourceSansBold = 4, GothamBlack = 20 },
	ActuatorType = { None = 0, Motor = 1 },
}

local function f(x)
	return string.format("%.5g", x)
end
local function esc(s)
	return (s:gsub("&", "&amp;"):gsub("<", "&lt;"):gsub(">", "&gt;"))
end
local function c3(c)
	return "<R>" .. f(c.R) .. "</R><G>" .. f(c.G) .. "</G><B>" .. f(c.B) .. "</B>"
end

local function propXml(inst, cls, name, val, refs)
	local t = mtype(val)
	local isPart = Sim.isA(cls, "BasePart")
	if t == "string" then
		if name == "Texture" then
			return '<Content name="Texture"><url>' .. esc(val) .. "</url></Content>"
		end
		return '<string name="' .. name .. '">' .. esc(val) .. "</string>"
	elseif t == "boolean" then
		return '<bool name="' .. name .. '">' .. tostring(val) .. "</bool>"
	elseif t == "number" then
		local xn = name
		if cls == "Fire" and (name == "Size" or name == "Heat") then
			xn = string.lower(name) .. "_xml"
		end
		return '<float name="' .. xn .. '">' .. f(val) .. "</float>"
	elseif t == "Vector3" then
		local xn = if isPart and name == "Size" then "size" else name
		return '<Vector3 name="' .. xn .. '"><X>' .. f(val.X) .. "</X><Y>" .. f(val.Y) .. "</Y><Z>" .. f(val.Z) .. "</Z></Vector3>"
	elseif t == "Vector2" then
		return '<Vector2 name="' .. name .. '"><X>' .. f(val.X) .. "</X><Y>" .. f(val.Y) .. "</Y></Vector2>"
	elseif t == "CFrame" then
		local c = { val:GetComponents() }
		local keys = { "X", "Y", "Z", "R00", "R01", "R02", "R10", "R11", "R12", "R20", "R21", "R22" }
		local s = '<CoordinateFrame name="' .. name .. '">'
		for i, k in keys do
			s ..= "<" .. k .. ">" .. f(c[i]) .. "</" .. k .. ">"
		end
		return s .. "</CoordinateFrame>"
	elseif t == "Color3" then
		if isPart and name == "Color" then
			local r, g, b = math.round(val.R * 255), math.round(val.G * 255), math.round(val.B * 255)
			return '<Color3uint8 name="Color3uint8">' .. tostring(0xFF000000 + r * 65536 + g * 256 + b) .. "</Color3uint8>"
		end
		return '<Color3 name="' .. name .. '">' .. c3(val) .. "</Color3>"
	elseif t == "EnumItem" then
		local enumName, itemName = tostring(val):match("^Enum%.(%w+)%.(%w+)$")
		local value = ENUMS[enumName] and ENUMS[enumName][itemName]
		assert(value, "Enum-Wert unbekannt: " .. tostring(val))
		local xn = if isPart and name == "Shape" then "shape" else name
		return '<token name="' .. xn .. '">' .. value .. "</token>"
	elseif t == "Instance" then
		assert(refs[val], "Ref zeigt aus dem Modell heraus: " .. name)
		return '<Ref name="' .. name .. '">' .. refs[val] .. "</Ref>"
	elseif t == "UDim2" then
		return '<UDim2 name="' .. name .. '"><XS>' .. f(val.X.Scale) .. "</XS><XO>" .. f(val.X.Offset) .. "</XO><YS>"
			.. f(val.Y.Scale) .. "</YS><YO>" .. f(val.Y.Offset) .. "</YO></UDim2>"
	elseif t == "NumberRange" then
		return '<NumberRange name="' .. name .. '">' .. f(val.Min) .. " " .. f(val.Max) .. " </NumberRange>"
	elseif t == "NumberSequence" then
		local s = ""
		for _, k in val.Keypoints do
			s ..= f(k.Time) .. " " .. f(k.Value) .. " 0 "
		end
		return '<NumberSequence name="' .. name .. '">' .. s .. "</NumberSequence>"
	elseif t == "ColorSequence" then
		local s = ""
		for _, k in val.Keypoints do
			s ..= f(k.Time) .. " " .. f(k.Value.R) .. " " .. f(k.Value.G) .. " " .. f(k.Value.B) .. " 0 "
		end
		return '<ColorSequence name="' .. name .. '">' .. s .. "</ColorSequence>"
	end
	error("Typ nicht exportierbar: " .. cls .. "." .. name .. " (" .. t .. ")")
end

local function rbxmx(root)
	local refs, n = {}, 0
	local function nummerieren(x)
		n += 1
		refs[x] = "RBX" .. n
		for _, c in data[x].children do
			nummerieren(c)
		end
	end
	nummerieren(root)
	local function item(x)
		local d = data[x]
		local names = {}
		for k in d.propsSet do
			if k ~= "Parent" then
				table.insert(names, k)
			end
		end
		if not d.propsSet.Name then
			table.insert(names, "Name")
		end
		table.sort(names)
		local props = {}
		for _, k in names do
			table.insert(props, propXml(x, d.class, k, d.props[k], refs))
		end
		local kids = {}
		for _, c in d.children do
			table.insert(kids, item(c))
		end
		return '<Item class="' .. d.class .. '" referent="' .. refs[x] .. '"><Properties>' .. table.concat(props)
			.. "</Properties>" .. table.concat(kids) .. "</Item>"
	end
	return '<roblox xmlns:xmime="http://www.w3.org/2005/05/xmlmime" xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance" '
		.. 'xsi:noNamespaceSchemaLocation="http://www.roblox.com/roblox.xsd" version="4">' .. item(root) .. "</roblox>"
end

-- ---------------------------------------------------------------- Szene für die Vorschau

local szene = {}
local function exportSzene(root)
	for _, m in root:GetChildren() do
		local lo, hi = Vector3.one * 1e9, -Vector3.one * 1e9
		for _, x in m:GetDescendants() do
			if x:IsA("BasePart") and x.Transparency < 0.8 then
				local p = x.Position
				lo = Vector3.new(math.min(lo.X, p.X), math.min(lo.Y, p.Y), math.min(lo.Z, p.Z))
				hi = Vector3.new(math.max(hi.X, p.X), math.max(hi.Y, p.Y), math.max(hi.Z, p.Z))
			end
		end
		table.insert(szene, string.format('{"k":"Modell","n":%q,"gruppe":%q,"lo":[%.2f,%.2f,%.2f],"hi":[%.2f,%.2f,%.2f]}', m.Name,
			root.Name, lo.X, lo.Y, lo.Z, hi.X, hi.Y, hi.Z))
	end
	for _, x in root:GetDescendants() do
		if x:IsA("BasePart") then
			local c = x.CFrame
			local mesh = x:FindFirstChildOfClass("SpecialMesh")
			local shape = if x.ClassName == "Part" then x.Shape.Name else x.ClassName
			local col = x.Color
			local comp = {}
			for _, z in { c:GetComponents() } do
				table.insert(comp, string.format("%.4f", z))
			end
			table.insert(szene, string.format('{"k":%q,"e":%s,"s":[%.3f,%.3f,%.3f],"c":[%s],"f":[%d,%d,%d],"m":%q,"t":%.2f,"r":%.2f}',
				shape, tostring(mesh ~= nil), x.Size.X, x.Size.Y, x.Size.Z, table.concat(comp, ","), math.round(col.R * 255),
				math.round(col.G * 255), math.round(col.B * 255), x.Material.Name, x.Transparency, x.Reflectance))
		elseif x:IsA("PointLight") then
			local p, col = x.Parent.Position, x.Color
			table.insert(szene, string.format('{"k":"Licht","p":[%.2f,%.2f,%.2f],"f":[%d,%d,%d],"b":%.2f,"w":%.2f}', p.X, p.Y, p.Z,
				math.round(col.R * 255), math.round(col.G * 255), math.round(col.B * 255), x.Brightness, x.Range))
		end
	end
end

-- ---------------------------------------------------------------- Prüfungen

local function near(a, b)
	return (a - b).Magnitude < 1e-3
end

local function pruefeModell(m, art)
	local teile, lose, effekte = 0, 0, 0
	for _, x in m:GetDescendants() do
		if x:IsA("BasePart") then
			teile += 1
			local p = x.Position
			check(p.X == p.X and p.Y == p.Y and p.Z == p.Z, "NaN in " .. x:GetFullName())
			if not x.Anchored and x.Name ~= "Drehkern" then
				lose += 1
				local w = x:FindFirstChildOfClass("Weld")
				check(w ~= nil, "loses Teil ohne Weld: " .. x:GetFullName())
				if w then
					check(near((w.Part0.CFrame * w.C0).Position, x.Position), "Weld-Versatz falsch: " .. x:GetFullName())
				end
			end
		elseif x:IsA("ParticleEmitter") or x:IsA("Fire") or x:IsA("PointLight") or x:IsA("Sparkles") then
			effekte += 1
		end
	end
	check(m.PrimaryPart ~= nil, "PrimaryPart fehlt: " .. m.Name)
	if art == "Ei" then
		local h = m:FindFirstChild("Drehmotor", true)
		check(h ~= nil, "Drehmotor fehlt: " .. m.Name)
		if h then
			local a0, a1 = h.Attachment0, h.Attachment1
			local w0, w1 = a0.Parent.CFrame * a0.CFrame, a1.Parent.CFrame * a1.CFrame
			check(near(w0.Position, w1.Position), "Drehpunkte liegen nicht übereinander: " .. m.Name)
			check(near(w0.RightVector, Vector3.yAxis) and near(w1.RightVector, Vector3.yAxis), "Drehachse nicht senkrecht: " .. m.Name)
			check(a0.Parent.Anchored and not a1.Parent.Anchored, "Sockel muss fest, Ei lose sein: " .. m.Name)
		end
	else
		check(m.PrimaryPart and m.PrimaryPart.Anchored, "Wurzel nicht verankert: " .. m.Name)
	end
	return teile, lose, effekte
end

-- ---------------------------------------------------------------- Ablauf

local function bauen(datei, modellName, art, ordner)
	local s = Sim.createScript("Script", modellName, Sim.getService("ServerScriptService"), BUILD .. datei)
	Sim.runScript(s)
	Sim.advance(0.5)
	local alle = ws:FindFirstChild(modellName)
	check(alle ~= nil, "Modell fehlt: " .. modellName)
	if not alle then
		return
	end
	__write(BUILD .. ordner .. "/" .. modellName .. ".rbxmx", rbxmx(alle))
	for i, m in alle:GetChildren() do
		local teile, lose, effekte = pruefeModell(m, art)
		print(string.format("  %-24s %4d Teile (%d drehend/verschweißt), %d Effekte", m.Name, teile, lose, effekte))
		local kopie = m
		__write(BUILD .. ordner .. "/" .. kopie.Name .. ".rbxmx", rbxmx(kopie))
	end
	if art == "Tier" then -- für die Vorschau neben die Eier stellen
		alle:PivotTo(alle:GetPivot() + Vector3.new(0, 0, 80))
	end
	exportSzene(alle)
end

bauen("eier/KebabEier.luau", "KebabEier", "Ei", "eier")
if SCENARIO == "alle" then
	bauen("tiere/KebabTiere.luau", "KebabTiere", "Tier", "tiere")
end
__write(HERE .. "scene_modelle.json", "[" .. table.concat(szene, ",\n") .. "]")
for _, e in Sim.errors do
	print("[ERROR] " .. tostring(e))
end
for _, p in Sim.prints do
	print("script: " .. p)
end
print(string.format("== %d Fehler, %d sim errors", fails, #Sim.errors))
return fails + #Sim.errors
