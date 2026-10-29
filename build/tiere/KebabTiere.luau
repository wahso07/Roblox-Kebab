--[[
	KebabTiere – baut die Modelle direkt in Roblox Studio (gleiche Modelle wie KebabTiere.rbxmx)
	Benutzung: Ansicht > Befehlsleiste öffnen, diesen ganzen Code einfügen, Enter drücken.
	Danach liegt im Workspace das Modell "KebabTiere". Es bleibt KEIN Script im Spiel zurück.
	Erzeugt von tools/build_modelle.py aus modelle/*.luau – dort ändern, nicht hier.
]]
local BAU = (function()
--[[
	Bau – gemeinsamer Baukasten für die Ei- und Tiermodelle (nur Parts, keine Scripts im Ergebnis)
	Koordinaten: Boden y = 0, vorne = -Z. Alle Maße werden mit dem Maßstab b.s multipliziert.
]]

local Bau = {}
Bau.__index = Bau

local rgb = Color3.fromRGB
Bau.rgb = rgb
Bau.TAU = 2 * math.pi

-- Seltenheiten (Name, Farbe für Schilder)
Bau.SELTEN = {
	G = { "Gewöhnlich", rgb(200, 200, 200) },
	U = { "Ungewöhnlich", rgb(90, 220, 90) },
	S = { "Selten", rgb(70, 150, 255) },
	E = { "Episch", rgb(190, 90, 255) },
	L = { "Legendär", rgb(255, 190, 40) },
	M = { "Mythisch", rgb(255, 60, 90) },
	X = { "Geheim", rgb(255, 255, 255) },
}

-- ---------------------------------------------------------------- Mathe

-- CFrame, dessen Y-Achse = up zeigt; Z-Achse möglichst entlang forward
function Bau.oben(pos, up, forward)
	up = up.Unit
	if not forward then
		forward = if math.abs(up.Y) < 0.95 then Vector3.yAxis else Vector3.zAxis
	end
	local fwd = forward - up * forward:Dot(up)
	if fwd.Magnitude < 1e-4 then
		fwd = if math.abs(up.X) < 0.9 then Vector3.xAxis else Vector3.zAxis
		fwd = fwd - up * fwd:Dot(up)
	end
	fwd = fwd.Unit
	local right = up:Cross(fwd).Unit
	return CFrame.fromMatrix(pos, right, up, right:Cross(up))
end

-- CFrame, dessen X-Achse entlang dir zeigt (für Zylinder)
function Bau.achse(pos, dir)
	dir = dir.Unit
	local hilf = if math.abs(dir.Y) < 0.95 then Vector3.yAxis else Vector3.zAxis
	local up = (hilf - dir * hilf:Dot(dir)).Unit
	return CFrame.fromMatrix(pos, dir, up, dir:Cross(up))
end

-- Punkt und Normale auf einem Ellipsoid (Mitte c, Halbachsen r) in Richtung dir
function Bau.aufEll(c, r, dir)
	local u = dir.Unit
	local t = 1 / math.sqrt((u.X / r.X) ^ 2 + (u.Y / r.Y) ^ 2 + (u.Z / r.Z) ^ 2)
	local p = u * t
	return c + p, Vector3.new(p.X / r.X ^ 2, p.Y / r.Y ^ 2, p.Z / r.Z ^ 2).Unit
end

function Bau.v(x, y, z)
	return Vector3.new(x, y, z)
end

-- ---------------------------------------------------------------- Builder

function Bau.neu(name, s)
	local model = Instance.new("Model")
	model.Name = name
	return setmetatable({ model = model, s = s or 1, parts = {}, teile = {} }, Bau)
end

-- Grundfunktion: ein Teil anlegen. cf ist in unskalierten Einheiten.
function Bau:teil(name, klasse, size, cf, color, mat, o)
	o = o or {}
	local s = self.s
	local p = Instance.new(klasse)
	p.Name = name
	p.Anchored = true
	p.CanCollide = o.collide or false
	p.CanTouch = o.collide or false
	p.CastShadow = not o.ohneSchatten
	if klasse == "Part" then
		p.Shape = Enum.PartType[o.shape or "Block"]
	end
	p.Size = size * s
	p.CFrame = cf - cf.Position + cf.Position * s
	p.Color = color
	p.Material = Enum.Material[mat or "SmoothPlastic"]
	p.Reflectance = o.refl or 0
	p.Transparency = o.transp or 0
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	if o.ell then
		local m = Instance.new("SpecialMesh")
		m.Name = "Form"
		m.MeshType = Enum.MeshType.Sphere
		m.Parent = p
	end
	p.Parent = self.model
	self.parts[name] = self.parts[name] or p
	table.insert(self.teile, { part = p, fest = o.fest })
	return p
end

function Bau:box(name, size, cf, color, mat, o)
	if typeof(cf) == "Vector3" then
		cf = CFrame.new(cf)
	end
	return self:teil(name, "Part", size, cf, color, mat, o)
end

function Bau:ell(name, size, cf, color, mat, o)
	o = table.clone(o or {})
	o.ell = true
	return self:box(name, size, cf, color, mat, o)
end

function Bau:kugel(name, d, pos, color, mat, o)
	o = table.clone(o or {})
	o.shape = "Ball"
	return self:box(name, Vector3.one * d, pos, color, mat, o)
end

-- Zylinder von a nach b
function Bau:zyl(name, a, b, d, color, mat, o)
	o = table.clone(o or {})
	o.shape = "Cylinder"
	return self:teil(name, "Part", Vector3.new((b - a).Magnitude, d, d), Bau.achse((a + b) / 2, b - a), color, mat, o)
end

-- flache Scheibe (Zylinder mit senkrechter Achse)
function Bau:scheibe(name, pos, d, h, color, mat, o)
	return self:zyl(name, pos - Vector3.yAxis * h / 2, pos + Vector3.yAxis * h / 2, d, color, mat, o)
end

function Bau:keil(name, size, cf, color, mat, o)
	return self:teil(name, "WedgePart", size, cf, color, mat, o)
end

-- Stab/Glied als gestrecktes Ellipsoid von a nach b
function Bau:glied(name, a, b, d, color, mat, o)
	local len = (b - a).Magnitude
	return self:ell(name, Vector3.new(d, len + d * 0.5, d), Bau.oben((a + b) / 2, b - a), color, mat, o)
end

-- spitz zulaufendes Horn/Stachel aus Ellipsoiden (von Basis a in Richtung dir)
function Bau:horn(name, a, dir, len, d0, color, mat, o, kruemmung)
	local n = if len < 0.5 then 2 elseif len < 1 then 4 else 6
	local p = a
	dir = dir.Unit
	for i = 1, n do
		local t = (i - 0.5) / n
		local d = d0 * (1 - t * 0.85)
		local step = dir * (len / n)
		local mitte = p + step / 2
		self:ell(name, Vector3.new(d, len / n * 2.4, d), Bau.oben(mitte, dir), color, mat, o)
		p += step
		if kruemmung then
			dir = (dir + kruemmung).Unit
		end
	end
	return p
end

-- Auge auf einem Ellipsoid-Kopf
function Bau:auge(c, r, dir, d, color, o)
	o = o or {}
	local p, n = Bau.aufEll(c, r, dir)
	local glanz = o.mat or "SmoothPlastic"
	local a = self:ell("Auge", Vector3.new(d, d * 0.5, d * (o.hoch or 1.15)), Bau.oben(p, n), color or rgb(25, 22, 28), glanz,
		{ refl = 0.15 })
	if not o.ohneGlanz then
		self:kugel("Glanzpunkt", d * 0.32, p + n * d * 0.18 + Vector3.new(0, d * 0.22, 0) - n:Cross(Vector3.yAxis) * d * 0.12,
			rgb(255, 255, 255), "Neon")
	end
	return a
end

-- Ring aus kurzen Stücken um mitte, in der Ebene senkrecht zu normal
function Bau:ring(name, mitte, r, normal, n, dicke, color, mat, o)
	normal = normal.Unit
	local u = (if math.abs(normal.Y) < 0.9 then Vector3.yAxis else Vector3.xAxis):Cross(normal).Unit
	local w = normal:Cross(u)
	local seg = Bau.TAU * r / n * 1.08
	for i = 0, n - 1 do
		local a = i / n * Bau.TAU
		local p = mitte + (u * math.cos(a) + w * math.sin(a)) * r
		local tang = -u * math.sin(a) + w * math.cos(a)
		self:box(name, Vector3.new(dicke, dicke, seg), Bau.oben(p, normal, tang), color, mat, o)
	end
end

-- Federflügel: Ansatz a, seite = +1 rechts / -1 links, Federn fächern nach oben auf
function Bau:fluegel(name, a, seite, spann, farben, mat, o, federn)
	local n = federn or 6
	for i = 1, n do
		local t = (i - 1) / (n - 1)
		local winkel = math.rad(-15 + 75 * t)
		local len = spann * (1.05 - 0.45 * t)
		local dir = Vector3.new(seite * math.cos(winkel), math.sin(winkel), 0.3).Unit
		self:ell(name, Vector3.new(len * 0.28, len, len * 0.1), Bau.oben(a + dir * len / 2, dir, Vector3.zAxis),
			farben[(i - 1) % #farben + 1], mat, o)
	end
end

-- ---------------------------------------------------------------- Effekte

function Bau.licht(part, color, brightness, range)
	local l = Instance.new("PointLight")
	l.Name = "Leuchten"
	l.Color, l.Brightness, l.Range = color, brightness, range
	l.Parent = part
	return l
end

function Bau.feuer(part, color, color2, size, heat)
	local f = Instance.new("Fire")
	f.Name = "Feuer"
	f.Color, f.SecondaryColor, f.Size, f.Heat = color, color2, size, heat
	f.Parent = part
	return f
end

function Bau.glitzer(part, color)
	local sp = Instance.new("Sparkles")
	sp.Name = "Glitzer"
	sp.SparkleColor = color
	sp.Parent = part
	return sp
end

local TEX = {
	funke = "rbxasset://textures/particles/sparkles_main.dds",
	rauch = "rbxasset://textures/particles/smoke_main.dds",
	feuer = "rbxasset://textures/particles/fire_main.dds",
}
function Bau.partikel(part, d)
	local pe = Instance.new("ParticleEmitter")
	pe.Name = d.name or "Partikel"
	pe.Color = if d.c3 then ColorSequence.new({
		ColorSequenceKeypoint.new(0, d.colors[1]), ColorSequenceKeypoint.new(0.5, d.colors[2]),
		ColorSequenceKeypoint.new(1, d.colors[3]),
	}) else ColorSequence.new(d.colors[1], d.colors[2])
	pe.Size = NumberSequence.new(d.size, d.size * (d.ende or 0.3))
	pe.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, d.t0 or 0.1), NumberSequenceKeypoint.new(0.7, 0.4), NumberSequenceKeypoint.new(1, 1),
	})
	pe.Lifetime = NumberRange.new(d.lifetime[1], d.lifetime[2])
	pe.Rate = d.rate
	pe.Speed = NumberRange.new(d.speed[1], d.speed[2])
	pe.SpreadAngle = Vector2.new(d.spread or 35, d.spread or 35)
	pe.LightEmission = d.light or 0
	pe.RotSpeed = NumberRange.new(-90, 90)
	pe.Rotation = NumberRange.new(0, 360)
	if d.acc then
		pe.Acceleration = d.acc
	end
	pe.Texture = TEX[d.tex or "funke"]
	pe.Parent = part
	return pe
end

function Bau.schild(part, zeilen, offsetY, breite)
	local gui = Instance.new("BillboardGui")
	gui.Name = "Namensschild"
	gui.Size = UDim2.fromOffset(breite or 220, 26 * #zeilen)
	gui.StudsOffset = Vector3.new(0, offsetY, 0)
	gui.MaxDistance = 90
	gui.LightInfluence = 0
	for i, z in zeilen do
		local t = Instance.new("TextLabel")
		t.Name = "Zeile" .. i
		t.Size = UDim2.new(1, 0, 1 / #zeilen, 0)
		t.Position = UDim2.new(0, 0, (i - 1) / #zeilen, 0)
		t.BackgroundTransparency = 1
		t.TextScaled = true
		t.Font = Enum.Font.GothamBlack
		t.Text = z[1]
		t.TextColor3 = z[2]
		t.TextStrokeTransparency = 0.1
		t.Parent = gui
	end
	gui.Parent = part
	return gui
end

-- ---------------------------------------------------------------- Abschluss

-- Alle Teile außer der Wurzel an die Wurzel schweißen (Weld mit festem Versatz).
-- fest = true-Teile bleiben verankert und werden nicht verschweißt (z. B. Ei-Sockel).
function Bau:verschweissen(wurzel, wurzelVerankert)
	for _, t in self.teile do
		local p = t.part
		if p ~= wurzel and not t.fest then
			local w = Instance.new("Weld")
			w.Name = "Halt"
			w.Part0 = wurzel
			w.Part1 = p
			w.C0 = wurzel.CFrame:Inverse() * p.CFrame
			w.Parent = p
			p.Anchored = false
		end
	end
	wurzel.Anchored = wurzelVerankert
end

return Bau

end)()
local TIERE = (function()
--[[
	Tiere – 25 Haustier-Modelle (5 pro Ei). Je höher das Ei, desto größer und krasser.
	Jedes Tier: Model mit unsichtbarer, verankerter "Wurzel" (PrimaryPart); alle anderen Teile
	sind daran festgeschweißt. Ein späteres Haustier-Script muss nur die Wurzel bewegen.
	Vorne = -Z, Boden y = 0.
]]

local Bau = BAU
local rgb, v, TAU = Bau.rgb, Bau.v, Bau.TAU
local SCHWARZ = rgb(25, 22, 28)
local WEISS = rgb(248, 246, 242)
local ROSA = rgb(255, 160, 175)
local GOLD = rgb(255, 196, 52)

-- ---------------------------------------------------------------- Körperteile

local function neuesTier(name, titel, rar, s)
	local b = Bau.neu(name, s)
	b.titel, b.rar = titel, rar
	return b
end

-- Augenpaar auf einem Ellipsoid-Kopf H = { mitte, größe }
local function augen(b, H, o)
	o = o or {}
	local r = H[2] / 2
	for _, sx in { -1, 1 } do
		local dir = v(sx * (o.abstand or 0.42), o.hoehe or 0.12, -1)
		if o.ring then -- heller Rand ums Auge
			local p, n = Bau.aufEll(H[1], r, dir)
			b:ell("Augenrand", v(o.d * 1.5, 0.08, o.d * 1.6), Bau.oben(p, n), o.ring)
		end
		b:auge(H[1], r, dir, o.d or 0.3, o.farbe, { mat = o.mat, ohneGlanz = o.ohneGlanz, hoch = o.form })
		if o.pupille then
			local p, n = Bau.aufEll(H[1], r, dir)
			b:ell("Pupille", v(o.d * 0.45, 0.06, o.d * (o.schlitz and 0.9 or 0.45)), Bau.oben(p + n * o.d * 0.24, n), o.pupille)
		end
	end
end

-- Fleck/Streifen flach auf einem Ellipsoid
local function fleck(b, name, c, size, dir, w, l, color, mat, forward)
	local p, n = Bau.aufEll(c, size / 2, dir)
	return b:ell(name, v(w, 0.1, l), Bau.oben(p, n, forward), color, mat)
end

-- Vierbeiner-Grundkörper. f: haupt, bauch, beine, pfoten, mat, K = {mitte, größe}, H = {mitte, größe}
local function vier(b, f)
	local K = f.K or { v(0, 1.0, 0.25), v(1.25, 1.05, 1.7) }
	local H = f.H or { v(0, 1.9, -0.7), v(1.5, 1.35, 1.35) }
	b:ell("Koerper", K[2], K[1], f.haupt, f.mat, f.o)
	if f.bauch then
		b:ell("Bauch", K[2] * v(0.78, 0.72, 0.85), K[1] + v(0, -K[2].Y * 0.16, -K[2].Z * 0.06), f.bauch, f.mat, f.o)
	end
	b:ell("Kopf", H[2], H[1], f.kopf or f.haupt, f.mat, f.o)
	local bx, d = f.beinX or 0.36, f.beinD or 0.4
	local oben = K[1].Y - K[2].Y * 0.12
	for _, x in { -bx, bx } do
		for _, z in { f.vorn or K[1].Z - K[2].Z * 0.32, f.hinten or K[1].Z + K[2].Z * 0.3 } do
			b:glied("Bein", v(x, oben, z), v(x, 0.22, z), d, f.beine or f.haupt, f.mat, f.o)
			b:ell("Pfote", v(d * 1.15, d * 0.6, d * 1.35), v(x, 0.13, z - 0.06), f.pfoten or f.beine or f.haupt, f.pfotenMat or f.mat, f.o)
		end
	end
	return K, H
end

local function schnauze(b, H, size, farbe, nase, o)
	local c = H[1] + v(0, -H[2].Y * 0.17, -H[2].Z * 0.4)
	b:ell("Schnauze", size, c, farbe, nil, o)
	local spitze = c + v(0, size.Y * 0.22, -size.Z * 0.46)
	b:ell("Nase", v(size.X * 0.36, size.Y * 0.32, size.X * 0.26), spitze, nase or SCHWARZ, nil, o)
	return c
end

local function spitzOhren(b, H, farbe, innen, len, o)
	for _, sx in { -1, 1 } do
		local p = H[1] + v(sx * H[2].X * 0.28, H[2].Y * 0.36, 0.05)
		local dir = v(sx * 0.4, 1, 0.12)
		b:horn("Ohr", p, dir, len or 0.65, 0.48, farbe, nil, o)
		if innen then
			b:horn("OhrInnen", p + v(0, 0.06, -0.12), dir, (len or 0.65) * 0.75, 0.26, innen, nil, o)
		end
	end
end

local function rundOhren(b, H, farbe, d, innen)
	for _, sx in { -1, 1 } do
		local p = H[1] + v(sx * H[2].X * 0.36, H[2].Y * 0.38, 0.08)
		b:ell("Ohr", v(d, d, d * 0.5), p, farbe)
		if innen then
			b:ell("OhrInnen", v(d * 0.6, d * 0.6, d * 0.3), p + v(0, 0, -d * 0.12), innen)
		end
	end
end

-- Kette aus Gliedern (Schwanz, Tentakel …)
local function kette(b, name, start, schritte, d0, farben, mat, o)
	local p = start
	for i, schritt in schritte do
		local d = d0 * (1 - (i - 1) / #schritte * 0.55)
		local e = p + schritt
		b:glied(name, p, e, d, farben[(i - 1) % #farben + 1], mat, o)
		p = e
	end
	return p
end

local function buschSchwanz(b, start, dir, len, d, farbe, spitze, mat)
	dir = dir.Unit
	b:ell("Schwanz", v(d, len, d), Bau.oben(start + dir * len / 2, dir), farbe, mat)
	if spitze then
		b:ell("Schwanzspitze", v(d * 0.8, len * 0.38, d * 0.8), Bau.oben(start + dir * len * 0.92, dir), spitze, mat)
	end
	return start + dir * len
end

local function schnurrhaare(b, c, farbe)
	for _, sx in { -1, 1 } do
		for k = -1, 1 do
			local a = c + v(sx * 0.32, k * 0.07, 0)
			b:box("Schnurrhaar", v(0.6, 0.03, 0.03), CFrame.new(a + v(sx * 0.28, 0, 0)) * CFrame.Angles(0, 0, sx * k * 0.15), farbe)
		end
	end
end

-- Fledermaus-/Drachenflügel: Knochen + Flughäute
local function drachenFluegel(b, schulter, seite, gr, knochen, haut, mat)
	local ell = schulter + v(seite * 1.2 * gr, 1.1 * gr, 0.25 * gr)
	b:glied("Fluegelknochen", schulter, ell, 0.22, knochen)
	local spitzen = {
		ell + v(seite * 1.5 * gr, 0.7 * gr, 0.45 * gr),
		ell + v(seite * 1.6 * gr, -0.4 * gr, 0.8 * gr),
		ell + v(seite * 0.9 * gr, -1.2 * gr, 1.0 * gr),
	}
	for _, s in spitzen do
		b:glied("Fluegelfinger", ell, s, 0.14, knochen)
		b:horn("Kralle", s, s - ell, 0.3, 0.14, knochen)
	end
	local punkte = { schulter + v(0, 0.2, 0.3), spitzen[1], spitzen[2], spitzen[3], schulter + v(seite * 0.2, -0.6 * gr, 0.6 * gr) }
	for i = 1, #punkte - 1 do
		local a, c = punkte[i], punkte[i + 1]
		local mitte = (ell + a + c) / 3
		local n = (a - ell):Cross(c - ell)
		local breite = (a - c).Magnitude
		local lang = math.max((a - ell).Magnitude, (c - ell).Magnitude)
		b:ell("Flughaut", v(breite * 0.9, 0.06, lang * 1.1), Bau.oben(mitte, n, ((a + c) / 2 - ell)), haut, mat, { transp = 0.05 })
	end
end

-- Seltenheits-Effekte
local function effekte(b, teil, farbe)
	local r = b.rar
	local stufe = ({ G = 0, U = 0, S = 0, E = 1, L = 2, M = 3, X = 4 })[r]
	if stufe >= 1 then
		Bau.partikel(teil, { name = "Aura", colors = { farbe, rgb(255, 255, 255) }, size = 0.22 * b.s, rate = 5 + 4 * stufe,
			lifetime = { 1, 2 }, speed = { 0.3, 0.9 }, light = 1, spread = 180 })
	end
	if stufe >= 2 then
		Bau.licht(teil, farbe, 1.5 + stufe * 0.5, 8 + 2 * stufe)
		Bau.glitzer(teil, farbe)
	end
	if stufe >= 3 then
		b:ring("Bodenring", v(0, 0.06, 0.2), 1.9, Vector3.yAxis, 28, 0.1, farbe, "Neon")
	end
end

local function fertig(b, hoehe, farbe, effektTeil)
	local w = b:box("Wurzel", Vector3.one * 0.4, v(0, 0.6, 0), WEISS, nil, { transp = 1 })
	effekte(b, effektTeil or b.parts.Koerper, farbe or Bau.SELTEN[b.rar][2])
	b:verschweissen(w, true)
	b.model.PrimaryPart = w
	local r = Bau.SELTEN[b.rar]
	Bau.schild(w, { { b.titel, WEISS }, { r[1], r[2] } }, (hoehe - 0.6) * b.s + 1, 200)
	return b
end

-- ================================================================ Ei 1: Fladenbrot-Ei (Basic)

local S1 = 1

local function kueken()
	local b = neuesTier("Kueken", "Küken", "G", S1)
	local gelb, orange = rgb(255, 214, 70), rgb(255, 140, 30)
	b:ell("Koerper", v(1.6, 1.5, 1.6), v(0, 0.95, 0), gelb)
	local H = { v(0, 1.95, -0.25), v(1.2, 1.15, 1.15) }
	b:ell("Kopf", H[2], H[1], gelb)
	augen(b, H, { abstand = 0.38, d = 0.24 })
	b:ell("Schnabel", v(0.36, 0.16, 0.42), H[1] + v(0, -0.1, -0.6), orange)
	b:ell("Schnabel", v(0.3, 0.1, 0.3), H[1] + v(0, -0.2, -0.55), rgb(235, 110, 20))
	for _, sx in { -1, 1 } do
		fleck(b, "Wange", H[1], H[2], v(sx * 0.75, -0.15, -1), 0.25, 0.18, ROSA)
		b:ell("Fluegel", v(0.3, 0.8, 0.9), Bau.oben(v(sx * 0.78, 1.0, 0.05), v(sx * 0.35, 1, 0.1)), rgb(250, 195, 50))
		b:glied("Bein", v(sx * 0.3, 0.45, 0), v(sx * 0.3, 0.1, -0.05), 0.15, orange)
		for k = -1, 1 do
			b:glied("Zeh", v(sx * 0.3, 0.06, -0.05), v(sx * 0.3 + k * 0.15, 0.06, -0.35), 0.1, orange)
		end
	end
	for k = -1, 1 do
		b:ell("Feder", v(0.14, 0.42, 0.14), Bau.oben(H[1] + v(k * 0.1, 0.62, 0.05), v(k * 0.5, 1, 0.2)), gelb)
	end
	b:ell("Schwanzfeder", v(0.4, 0.2, 0.5), Bau.oben(v(0, 1.25, 0.8), v(0, 1, 1)), rgb(250, 195, 50))
	return fertig(b, 2.6)
end

local function hase()
	local b = neuesTier("Hase", "Hase", "G", S1)
	local fell, innen = rgb(238, 234, 228), ROSA
	local K, H = vier(b, { haupt = fell, bauch = WEISS, K = { v(0, 0.95, 0.25), v(1.25, 1.1, 1.5) },
		H = { v(0, 1.85, -0.6), v(1.35, 1.25, 1.25) } })
	augen(b, H, { d = 0.3 })
	schnauze(b, H, v(0.55, 0.35, 0.35), WEISS, ROSA)
	b:box("Zaehne", v(0.18, 0.14, 0.04), H[1] + v(0, -0.45, -0.62), WEISS)
	for _, sx in { -1, 1 } do
		local a, e = H[1] + v(sx * 0.25, 0.5, 0.1), H[1] + v(sx * 0.45, 1.75, 0.3)
		b:glied("Ohr", a, e, 0.42, fell)
		b:glied("OhrInnen", a + v(0, 0.1, -0.1), e + v(0, -0.15, -0.12), 0.22, innen)
	end
	b:kugel("Schwanz", 0.55, K[1] + v(0, 0.1, 0.85), WEISS)
	return fertig(b, 3.6)
end

local function katze()
	local b = neuesTier("Katze", "Katze", "U", S1)
	local fell, dunkel = rgb(240, 165, 90), rgb(205, 115, 45)
	local K, H = vier(b, { haupt = fell, bauch = WEISS, pfoten = WEISS })
	augen(b, H, { d = 0.34, farbe = rgb(90, 190, 90), pupille = SCHWARZ, schlitz = true })
	local sn = schnauze(b, H, v(0.6, 0.35, 0.35), WEISS, ROSA)
	schnurrhaare(b, sn + v(0, 0, -0.1), rgb(120, 110, 100))
	spitzOhren(b, H, fell, ROSA)
	for k = -1, 1 do
		fleck(b, "Streifen", H[1], H[2], v(k * 0.25, 0.85, -0.6), 0.12, 0.45, dunkel)
	end
	for i, z in { -0.2, 0.25, 0.7 } do
		fleck(b, "Streifen", K[1], K[2], v(0, 1, z), 0.16, 0.9, dunkel, nil, v(1, 0, 0))
	end
	kette(b, "Schwanz", K[1] + v(0, 0.2, 0.8), { v(0, 0.15, 0.45), v(0, 0.45, 0.25), v(0, 0.5, 0), v(0, 0.35, -0.2) }, 0.28,
		{ fell, dunkel })
	return fertig(b, 2.9)
end

local function hund()
	local b = neuesTier("Hund", "Hund", "U", S1)
	local fell, ohr = rgb(185, 125, 72), rgb(110, 70, 40)
	local K, H = vier(b, { haupt = fell, bauch = rgb(240, 225, 200), pfoten = rgb(240, 225, 200) })
	augen(b, H, { d = 0.32 })
	local sn = schnauze(b, H, v(0.8, 0.55, 0.65), rgb(240, 225, 200), SCHWARZ)
	b:ell("Zunge", v(0.28, 0.08, 0.32), sn + v(0, -0.3, -0.25), ROSA)
	for _, sx in { -1, 1 } do
		b:ell("Ohr", v(0.32, 0.95, 0.55), Bau.oben(H[1] + v(sx * 0.78, -0.05, 0.1), v(sx * 0.3, 1, 0)), ohr)
	end
	fleck(b, "Fleck", K[1], K[2], v(0.6, 1, 0.3), 0.7, 0.8, ohr)
	b:zyl("Halsband", v(0, 1.55, -0.38), v(0, 1.35, -0.2), 1.05, rgb(210, 30, 40))
	b:kugel("Marke", 0.24, v(0, 1.25, -0.72), GOLD, "Foil", { refl = 0.2 })
	kette(b, "Schwanz", K[1] + v(0, 0.25, 0.8), { v(0, 0.35, 0.3), v(0, 0.35, 0.05) }, 0.26, { fell })
	return fertig(b, 2.7)
end

local function schaf()
	local b = neuesTier("Schaf", "Schaf", "S", S1)
	local wolle, gesicht, dunkel = rgb(248, 248, 244), rgb(95, 85, 90), rgb(55, 50, 55)
	local K = { v(0, 1.15, 0.2), v(1.4, 1.2, 1.7) }
	b:ell("Koerper", K[2], K[1], wolle)
	for i = 0, 9 do
		local a = i / 10 * TAU
		local p = K[1] + v(0.62 * math.cos(a), 0.32 * math.sin(a * 2) + 0.15, 0.72 * math.sin(a))
		b:kugel("Wolle", 0.85 + (i % 3) * 0.08, p, wolle)
	end
	b:kugel("Wolle", 1.0, K[1] + v(0, 0.55, 0), wolle)
	for _, x in { -0.38, 0.38 } do
		for _, z in { -0.3, 0.75 } do
			b:glied("Bein", v(x, 0.9, z), v(x, 0.22, z), 0.3, dunkel)
			b:ell("Huf", v(0.34, 0.2, 0.4), v(x, 0.11, z - 0.04), SCHWARZ)
		end
	end
	local H = { v(0, 1.8, -0.85), v(0.95, 1.05, 1.0) }
	b:ell("Kopf", H[2], H[1], gesicht)
	augen(b, H, { d = 0.24, ring = WEISS, abstand = 0.45 })
	b:ell("Nase", v(0.35, 0.18, 0.12), H[1] + v(0, -0.3, -0.47), dunkel)
	for k = -1, 1 do
		b:kugel("Wolle", 0.48, H[1] + v(k * 0.22, 0.48, 0.12), wolle)
	end
	for _, sx in { -1, 1 } do
		b:ell("Ohr", v(0.6, 0.2, 0.3), Bau.oben(H[1] + v(sx * 0.6, 0.15, 0.1), v(0, 1, 0)), gesicht)
	end
	b:zyl("Halsband", v(0, 1.5, -0.62), v(0, 1.32, -0.45), 0.95, rgb(40, 110, 200))
	b:kugel("Glocke", 0.32, v(0, 1.18, -0.86), GOLD, "Foil", { refl = 0.2 })
	return fertig(b, 2.6)
end

-- ================================================================ Ei 2: Gewürz-Ei

local S2 = 1.1

local function fuchs(name, titel, rar, s, farben)
	local b = neuesTier(name, titel, rar, s)
	local f = farben or { haupt = rgb(235, 115, 40), hell = WEISS, dunkel = rgb(55, 38, 34) }
	local K, H = vier(b, { haupt = f.haupt, bauch = f.hell, beine = f.dunkel, pfoten = f.pfoten or f.dunkel, pfotenMat = f.pfotenMat })
	augen(b, H, { d = 0.3, farbe = f.augen, mat = f.augenMat, ohneGlanz = f.augenMat == "Neon" })
	schnauze(b, H, v(0.62, 0.4, 0.55), f.hell, SCHWARZ)
	for _, sx in { -1, 1 } do
		fleck(b, "Wange", H[1], H[2], v(sx * 0.8, -0.35, -0.5), 0.55, 0.45, f.hell)
	end
	spitzOhren(b, H, f.haupt, f.ohrInnen or f.hell, 0.75)
	return b, K, H, f
end

local function fuchsNormal()
	local b, K = fuchs("Fuchs", "Fuchs", "G", S2)
	buschSchwanz(b, K[1] + v(0, 0.15, 0.75), v(0, 0.75, 1), 1.7, 0.75, rgb(235, 115, 40), WEISS)
	return fertig(b, 2.9)
end

local function waschbaer()
	local b = neuesTier("Waschbaer", "Waschbär", "G", S2)
	local fell, hell, dunkel = rgb(135, 135, 142), rgb(225, 225, 228), rgb(45, 42, 48)
	local K, H = vier(b, { haupt = fell, bauch = hell, beine = dunkel })
	for _, sx in { -1, 1 } do
		fleck(b, "Maske", H[1], H[2], v(sx * 0.42, 0.1, -1), 0.65, 0.5, dunkel)
		fleck(b, "Braue", H[1], H[2], v(sx * 0.4, 0.45, -1), 0.5, 0.22, hell)
	end
	augen(b, H, { d = 0.3 })
	schnauze(b, H, v(0.55, 0.38, 0.4), hell, SCHWARZ)
	rundOhren(b, H, fell, 0.5, hell)
	local p = K[1] + v(0, 0.1, 0.8)
	for i = 1, 6 do
		local e = p + v(0, 0.22, 0.25)
		b:glied("Schwanz", p, e, 0.55 - i * 0.03, if i % 2 == 0 then dunkel else fell)
		p = e
	end
	return fertig(b, 2.8)
end

local function pinguin()
	local b = neuesTier("Pinguin", "Pinguin", "U", S2)
	local schwarz, orange = rgb(35, 38, 52), rgb(255, 150, 30)
	b:ell("Koerper", v(1.5, 2.0, 1.4), v(0, 1.15, 0), schwarz)
	b:ell("Bauch", v(1.15, 1.6, 0.9), v(0, 1.05, -0.32), WEISS)
	local H = { v(0, 2.25, -0.05), v(1.3, 1.15, 1.2) }
	b:ell("Kopf", H[2], H[1], schwarz)
	for _, sx in { -1, 1 } do
		fleck(b, "Gesicht", H[1], H[2], v(sx * 0.4, 0.05, -1), 0.5, 0.55, WEISS)
		b:ell("Flosse", v(0.25, 1.05, 0.5), Bau.oben(v(sx * 0.78, 1.2, 0), v(sx * 0.45, 1, 0)), schwarz)
		b:ell("Fuss", v(0.45, 0.15, 0.6), v(sx * 0.32, 0.08, -0.3), orange)
	end
	augen(b, H, { d = 0.26, abstand = 0.4 })
	b:ell("Schnabel", v(0.35, 0.22, 0.55), H[1] + v(0, -0.12, -0.65), orange)
	b:scheibe("Schal", v(0, 1.8, -0.02), 1.42, 0.25, rgb(220, 40, 50), "Fabric")
	b:ell("Schalende", v(0.3, 0.7, 0.12), Bau.oben(v(0.35, 1.45, -0.62), v(0.2, 1, -0.2)), rgb(220, 40, 50), "Fabric")
	b:ell("Schwanz", v(0.5, 0.15, 0.5), v(0, 0.3, 0.7), schwarz)
	return fertig(b, 3.1)
end

local function eule()
	local b = neuesTier("Eule", "Eule", "S", S2)
	local braun, hell, dunkel = rgb(150, 105, 65), rgb(228, 198, 150), rgb(95, 62, 38)
	b:ell("Koerper", v(1.6, 1.9, 1.5), v(0, 1.15, 0), braun)
	b:ell("Bauch", v(1.2, 1.45, 1.0), v(0, 1.05, -0.3), hell)
	for i = 0, 7 do
		local x, y = (i % 3 - 1) * 0.32, 0.65 + math.floor(i / 3) * 0.38
		fleck(b, "Tupfen", v(0, 1.05, -0.3), v(1.2, 1.45, 1.0), v(x, y - 1.05, -1), 0.14, 0.14, dunkel)
	end
	local H = { v(0, 2.35, -0.05), v(1.7, 1.4, 1.4) }
	b:ell("Kopf", H[2], H[1], braun)
	for _, sx in { -1, 1 } do
		fleck(b, "Gesichtsscheibe", H[1], H[2], v(sx * 0.42, -0.02, -1), 0.8, 0.8, hell)
		b:horn("Federohr", H[1] + v(sx * 0.55, 0.5, 0), v(sx * 0.5, 1, 0.1), 0.6, 0.32, dunkel)
		b:ell("Fluegel", v(0.35, 1.35, 1.0), Bau.oben(v(sx * 0.8, 1.2, 0.1), v(sx * 0.25, 1, 0.1)), dunkel)
		for k = 0, 2 do
			b:glied("Kralle", v(sx * 0.3, 0.25, -0.35), v(sx * 0.3 + (k - 1) * 0.15, 0.06, -0.6), 0.12, rgb(240, 190, 60))
		end
	end
	augen(b, H, { d = 0.5, abstand = 0.42, hoehe = 0.02, farbe = rgb(255, 180, 30), mat = "Neon", ohneGlanz = true, pupille = SCHWARZ })
	b:horn("Schnabel", H[1] + v(0, -0.2, -0.68), v(0, -1, -0.6), 0.35, 0.22, rgb(240, 190, 60))
	return fertig(b, 3.3)
end

local function panda()
	local b = neuesTier("Panda", "Panda", "E", S2)
	local K, H = vier(b, { haupt = WEISS, beine = SCHWARZ, K = { v(0, 1.05, 0.25), v(1.4, 1.15, 1.75) },
		H = { v(0, 1.95, -0.7), v(1.55, 1.4, 1.35) }, beinD = 0.48 })
	b:ell("Schultern", v(1.45, 0.75, 0.6), K[1] + v(0, 0.08, -0.35), SCHWARZ)
	for _, sx in { -1, 1 } do
		local p, n = Bau.aufEll(H[1], H[2] / 2, v(sx * 0.42, 0.1, -1))
		b:ell("Augenfleck", v(0.5, 0.12, 0.62), Bau.oben(p, n, v(sx * 0.35, 1, 0)), SCHWARZ)
	end
	augen(b, H, { d = 0.24, ring = WEISS })
	schnauze(b, H, v(0.6, 0.4, 0.4), WEISS, SCHWARZ)
	rundOhren(b, H, SCHWARZ, 0.55)
	-- Bambus im Maul
	local a, e = H[1] + v(-1.0, -0.38, -0.65), H[1] + v(1.0, -0.3, -0.6)
	b:zyl("Bambus", a, e, 0.17, rgb(110, 180, 60))
	for t = 0.2, 0.8, 0.3 do
		b:zyl("Knoten", a:Lerp(e, t) - v(0.03, 0, 0), a:Lerp(e, t) + v(0.03, 0, 0), 0.21, rgb(80, 140, 45))
	end
	for k = 0, 2 do
		b:ell("Blatt", v(0.22, 0.05, 0.6), Bau.oben(e + v(0.1, 0.1, 0), v(0, 1, 0), v(math.cos(k * 1.4), 0.3, math.sin(k * 1.4))), rgb(90, 190, 70))
	end
	b:kugel("Schwanz", 0.45, K[1] + v(0, 0.15, 0.9), WEISS)
	return fertig(b, 2.9, rgb(150, 230, 120))
end

-- ================================================================ Ei 3: Grill-Ei

local S3 = 1.25

local function wolf(name, titel, rar, s, f)
	local b = neuesTier(name, titel, rar, s)
	local K, H = vier(b, { haupt = f.haupt, bauch = f.hell, beine = f.haupt, pfoten = f.hell, mat = f.mat,
		K = { v(0, 1.1, 0.3), v(1.3, 1.1, 1.85) }, H = { v(0, 2.0, -0.75), v(1.35, 1.25, 1.3) } })
	augen(b, H, { d = 0.28, farbe = f.augen, mat = "Neon", ohneGlanz = true, form = 0.8, abstand = 0.4 })
	schnauze(b, H, v(0.7, 0.5, 0.85), f.hell, SCHWARZ)
	spitzOhren(b, H, f.haupt, f.innen, 0.8)
	for k = -1, 1 do
		b:ell("Halsfell", v(0.65, 0.8, 0.5), Bau.oben(H[1] + v(k * 0.45, -0.7, 0.35), v(k * 0.5, 1, -0.4)), f.hell, f.mat)
	end
	buschSchwanz(b, K[1] + v(0, 0.1, 0.85), v(0, 0.35, 1), 1.7, 0.7, f.haupt, f.hell, f.mat)
	return b, K, H
end

local function wolfNormal()
	local b = wolf("Wolf", "Wolf", "G", S3, { haupt = rgb(115, 120, 135), hell = rgb(215, 215, 222), augen = rgb(120, 200, 255),
		innen = rgb(70, 60, 70) })
	return fertig(b, 3.1)
end

local function krokodil(name, titel, rar, s, f)
	local b = neuesTier(name, titel, rar, s)
	local K = { v(0, 0.68, 0.3), v(1.4, 0.82, 2.6) }
	b:ell("Koerper", K[2], K[1], f.haupt, f.mat)
	b:ell("Bauch", v(1.1, 0.5, 2.2), K[1] + v(0, -0.18, 0), f.bauch, f.mat)
	b:ell("Oberkiefer", v(0.95, 0.45, 1.7), v(0, 0.85, -1.55), f.haupt, f.mat)
	b:ell("Unterkiefer", v(0.85, 0.3, 1.5), v(0, 0.55, -1.45), f.bauch, f.mat)
	for _, sx in { -1, 1 } do
		for i = 0, 5 do
			b:horn("Zahn", v(sx * 0.4, 0.68, -0.85 - i * 0.22), v(0, -1, 0), 0.18, 0.1, WEISS)
		end
		local H = { v(sx * 0.3, 1.12, -1.0), v(0.42, 0.38, 0.42) }
		b:ell("Augenhuegel", H[2], H[1], f.haupt, f.mat)
		b:ell("Auge", v(0.24, 0.1, 0.26), Bau.oben(H[1] + v(0, 0.02, -0.18), v(0, 0.2, -1)), f.augen, "Neon")
		b:ell("Pupille", v(0.06, 0.05, 0.22), Bau.oben(H[1] + v(0, 0.02, -0.23), v(0, 0.2, -1)), SCHWARZ)
		for _, z in { -0.55, 1.15 } do
			b:glied("Bein", v(sx * 0.55, 0.6, z), v(sx * 0.95, 0.15, z - 0.1), 0.34, f.haupt, f.mat)
			b:ell("Fuss", v(0.42, 0.18, 0.52), v(sx * 0.97, 0.09, z - 0.22), f.haupt, f.mat)
		end
	end
	b:ell("Nasenloch", v(0.12, 0.08, 0.12), v(-0.15, 1.08, -2.3), SCHWARZ)
	b:ell("Nasenloch", v(0.12, 0.08, 0.12), v(0.15, 1.08, -2.3), SCHWARZ)
	for i = 0, 6 do
		for _, sx in { -1, 1 } do
			local z = -0.6 + i * 0.32
			local p = Bau.aufEll(K[1], K[2] / 2, v(sx * 0.22, 1, z - K[1].Z))
			b:horn("Panzerzacke", p - v(0, 0.05, 0), v(0, 1, 0.3), 0.3 + (f.zacken or 0), 0.26, f.zackenFarbe or f.dunkel, f.zackenMat or f.mat)
		end
	end
	local spitze = b:horn("Schwanz", v(0, 0.62, 1.45), v(0, -0.1, 1), 2.4, 0.85, f.haupt, f.mat, nil, v(0.08, 0, 0))
	return b, K, spitze
end

local function krokodilNormal()
	local b = krokodil("Krokodil", "Krokodil", "U", S3, { haupt = rgb(75, 128, 62), bauch = rgb(170, 190, 115),
		dunkel = rgb(50, 90, 45), augen = rgb(255, 210, 40) })
	return fertig(b, 1.6)
end

local function gorilla()
	local b = neuesTier("Gorilla", "Gorilla", "S", S3)
	local fell, grau, haut = rgb(48, 45, 52), rgb(165, 165, 172), rgb(110, 100, 100)
	b:ell("Koerper", v(1.9, 1.7, 1.4), v(0, 1.65, 0.1), fell)
	b:ell("Brust", v(1.3, 1.1, 0.8), v(0, 1.75, -0.32), haut)
	b:ell("Silberruecken", v(1.4, 1.1, 0.6), v(0, 1.95, 0.55), grau)
	local H = { v(0, 2.75, -0.35), v(1.15, 1.1, 1.05) }
	b:ell("Kopf", H[2], H[1], fell)
	b:ell("Gesicht", v(0.85, 0.75, 0.5), H[1] + v(0, -0.12, -0.35), haut)
	b:ell("Stirnwulst", v(0.95, 0.22, 0.35), H[1] + v(0, 0.2, -0.45), fell)
	augen(b, { H[1] + v(0, 0.05, -0.1), v(0.85, 0.75, 0.9) }, { d = 0.18, abstand = 0.38, hoehe = 0.08 })
	b:ell("Nase", v(0.42, 0.2, 0.2), H[1] + v(0, -0.15, -0.62), rgb(70, 62, 62))
	for _, sx in { -1, 1 } do
		local schulter, ell, hand = v(sx * 0.95, 2.1, -0.05), v(sx * 1.3, 1.15, -0.35), v(sx * 1.2, 0.3, -0.55)
		b:glied("Oberarm", schulter, ell, 0.65, fell)
		b:glied("Unterarm", ell, hand, 0.58, fell)
		b:ell("Faust", v(0.6, 0.5, 0.6), hand - v(0, 0.08, 0), haut)
		b:glied("Bein", v(sx * 0.45, 1.05, 0.3), v(sx * 0.5, 0.22, 0.25), 0.62, fell)
		b:ell("Fuss", v(0.55, 0.25, 0.75), v(sx * 0.5, 0.12, 0.1), haut)
	end
	-- Goldkette mit Döner-Anhänger
	b:ring("Goldkette", v(0, 2.25, -0.25), 0.62, v(0, 1, -0.35), 16, 0.12, GOLD, "Foil", { refl = 0.3 })
	b:horn("Anhaenger", v(0, 1.75, -0.95), v(0, -1, 0), 0.45, 0.4, rgb(170, 95, 45))
	b:kugel("AnhaengerGold", 0.16, v(0, 1.82, -0.95), GOLD, "Foil")
	return fertig(b, 3.4)
end

local function tiger(name, titel, rar, s, f)
	local b = neuesTier(name, titel, rar, s)
	local K, H = vier(b, { haupt = f.haupt, bauch = f.hell, pfoten = f.hell, mat = f.mat, K = { v(0, 1.05, 0.3), v(1.3, 1.05, 1.9) },
		H = { v(0, 1.95, -0.75), v(1.5, 1.35, 1.35) }, beinD = 0.44 })
	augen(b, H, { d = 0.3, farbe = f.augen, mat = "Neon", ohneGlanz = true, pupille = SCHWARZ, schlitz = true })
	local sn = schnauze(b, H, v(0.75, 0.45, 0.45), f.hell, rgb(200, 90, 100))
	schnurrhaare(b, sn + v(0, 0, -0.12), WEISS)
	rundOhren(b, H, f.haupt, 0.48, f.hell)
	for k = -1, 1 do
		fleck(b, "Streifen", H[1], H[2], v(k * 0.28, 0.9, -0.55), 0.11, 0.5, f.streifen, f.streifenMat)
	end
	for _, sx in { -1, 1 } do
		fleck(b, "Streifen", H[1], H[2], v(sx, 0.1, -0.4), 0.1, 0.45, f.streifen, f.streifenMat)
		for i = 0, 4 do
			local z = -0.7 + i * 0.36
			fleck(b, "Streifen", K[1], K[2], v(sx * 1, 0.55, z), 0.13, 0.85, f.streifen, f.streifenMat, v(0, 1, 0))
		end
	end
	local p = K[1] + v(0, 0.2, 0.9)
	for i = 1, 5 do
		local e = p + v(0, 0.28 - i * 0.03, 0.3)
		b:glied("Schwanz", p, e, 0.3, if i % 2 == 0 then f.streifen else f.haupt, if i % 2 == 0 then f.streifenMat else f.mat)
		p = e
	end
	return b, K, H
end

local function tigerNormal()
	local b = tiger("Tiger", "Tiger", "E", S3, { haupt = rgb(240, 140, 40), hell = WEISS, streifen = rgb(30, 25, 25),
		augen = rgb(120, 255, 120) })
	return fertig(b, 2.9, rgb(255, 140, 40))
end

local function feuerFuchs()
	local b, K, H = fuchs("FeuerFuchs", "Feuer-Fuchs", "L", S3, { haupt = rgb(255, 85, 25), hell = rgb(255, 215, 120),
		dunkel = rgb(120, 25, 15), augen = rgb(255, 240, 80), augenMat = "Neon", pfoten = rgb(255, 150, 30), pfotenMat = "Neon",
		ohrInnen = rgb(255, 220, 60) })
	local basis = K[1] + v(0, 0.25, 0.75)
	local farben = { rgb(255, 120, 20), rgb(255, 200, 50), rgb(255, 70, 20) }
	for i, dir in { v(0, 1, 0.8), v(-0.4, 1, 1), v(0.4, 1, 1) } do
		b:horn("Flammenschwanz", basis, dir, 1.8 - (i - 1) * 0.25, 0.75, farben[i], "Neon", nil, v(0, 0.1, -0.05))
	end
	for _, sx in { -1, 1 } do
		b:horn("Flamme", H[1] + v(sx * 0.38, 0.95, 0.05), v(sx * 0.4, 1, 0.1), 0.45, 0.2, rgb(255, 230, 80), "Neon")
	end
	local feuerTeil = b.parts.Flammenschwanz
	Bau.feuer(feuerTeil, rgb(255, 140, 40), rgb(255, 60, 10), 3, 6)
	Bau.partikel(feuerTeil, { name = "Glut", colors = { rgb(255, 220, 80), rgb(255, 60, 10) }, size = 0.2 * S3, rate = 12,
		lifetime = { 0.8, 1.6 }, speed = { 1, 2.5 }, light = 1, tex = "feuer" })
	return fertig(b, 3.1, rgb(255, 120, 30))
end

-- ================================================================ Ei 4: Lava-Ei

local S4 = 1.4

local function lavaEchse()
	local b, K, spitze = krokodil("LavaEchse", "Lava-Echse", "S", S4, { haupt = rgb(45, 32, 32), bauch = rgb(90, 40, 30),
		dunkel = rgb(30, 22, 22), augen = rgb(255, 140, 20), mat = "Slate", zacken = 0.25, zackenFarbe = rgb(255, 110, 20),
		zackenMat = "Neon" })
	local r = Random.new(16)
	for _ = 1, 14 do
		local dir = v(r:NextNumber(-1, 1), r:NextNumber(0, 0.8), r:NextNumber(-1, 1))
		fleck(b, "Glutriss", K[1], K[2], dir, 0.12, r:NextNumber(0.4, 0.8), rgb(255, 120, 20), "Neon", v(r:NextNumber(-1, 1), 0, 1))
	end
	for _, sx in { -1, 1 } do
		b:horn("Horn", v(sx * 0.3, 1.25, -1.15), v(sx * 0.3, 1, 0.6), 0.6, 0.22, rgb(30, 22, 22), "Slate", nil, v(0, 0, 0.1))
	end
	b:kugel("Schwanzglut", 0.35, spitze, rgb(255, 150, 30), "Neon")
	Bau.licht(b.parts.Koerper, rgb(255, 100, 30), 2, 10)
	Bau.partikel(b.parts.Koerper, { name = "Glut", colors = { rgb(255, 210, 60), rgb(255, 60, 10) }, size = 0.18 * S4, rate = 10,
		lifetime = { 1, 2 }, speed = { 1, 2 }, light = 1 })
	return fertig(b, 1.7, rgb(255, 120, 30))
end

local function eisWolf()
	local eis = rgb(160, 215, 250)
	local b, K, H = wolf("EisWolf", "Eis-Wolf", "S", S4, { haupt = eis, hell = rgb(235, 248, 255), augen = rgb(90, 230, 255),
		innen = rgb(110, 170, 220), mat = "Ice" })
	local kristall = rgb(120, 225, 255)
	for i = 0, 4 do
		local p = Bau.aufEll(K[1], K[2] / 2, v(0, 1, -0.6 + i * 0.3))
		b:horn("Kristall", p - v(0, 0.1, 0), v(0, 1, 0.3), 0.7 - math.abs(i - 2) * 0.12, 0.35, kristall, "Glass")
	end
	for _, sx in { -1, 1 } do
		local p = Bau.aufEll(K[1], K[2] / 2, v(sx, 0.6, -0.6))
		b:horn("Kristall", p, v(sx, 1, -0.2), 0.55, 0.3, kristall, "Glass")
	end
	b:horn("Stirnkristall", H[1] + v(0, 0.55, -0.4), v(0, 1, -0.6), 0.5, 0.25, kristall, "Neon")
	Bau.licht(b.parts.Koerper, kristall, 2, 10)
	Bau.partikel(b.parts.Koerper, { name = "Schnee", colors = { WEISS, rgb(190, 235, 255) }, size = 0.2 * S4, rate = 10,
		lifetime = { 1.5, 2.5 }, speed = { 0.3, 0.8 }, light = 0.5, spread = 180, acc = v(0, -1, 0) })
	return fertig(b, 3.2, kristall)
end

local function schattenPanther()
	local lila = rgb(190, 70, 255)
	local b = neuesTier("SchattenPanther", "Schatten-Panther", "E", S4)
	local fell = rgb(28, 24, 38)
	local K, H = vier(b, { haupt = fell, beine = fell, K = { v(0, 1.15, 0.3), v(1.15, 0.95, 2.0) },
		H = { v(0, 1.95, -0.85), v(1.3, 1.15, 1.2) }, beinD = 0.36 })
	augen(b, H, { d = 0.3, farbe = lila, mat = "Neon", ohneGlanz = true, form = 0.7, abstand = 0.42 })
	schnauze(b, H, v(0.6, 0.38, 0.4), rgb(40, 35, 52), rgb(80, 30, 110))
	spitzOhren(b, H, fell, lila, 0.5)
	for _, sx in { -1, 1 } do
		for i = 0, 3 do
			fleck(b, "Rune", K[1], K[2], v(sx, 0.4, -0.6 + i * 0.4), 0.08, 0.55, lila, "Neon", v(0, 1, 0.5))
		end
		fleck(b, "Rune", H[1], H[2], v(sx * 0.7, 0.5, -0.6), 0.07, 0.4, lila, "Neon")
	end
	kette(b, "Schwanz", K[1] + v(0, 0.2, 0.95), { v(0, 0.1, 0.5), v(0, 0.4, 0.35), v(0, 0.55, 0.05), v(0, 0.35, -0.25), v(0, 0.1, -0.25) },
		0.24, { fell })
	b:kugel("Schwanzspitze", 0.3, K[1] + v(0, 1.7, 1.35), lila, "Neon")
	Bau.partikel(b.parts.Koerper, { name = "Schatten", colors = { rgb(90, 30, 140), rgb(10, 5, 20) }, size = 0.9 * S4, ende = 2,
		rate = 8, lifetime = { 1, 2 }, speed = { 0.2, 0.6 }, tex = "rauch", t0 = 0.4, spread = 180 })
	Bau.licht(b.parts.Koerper, lila, 1.5, 9)
	return fertig(b, 3, lila)
end

local function kristallHirsch()
	local b = neuesTier("KristallHirsch", "Kristall-Hirsch", "L", S4)
	local fell, hell = rgb(228, 222, 248), WEISS
	local kristall, rosa = rgb(110, 230, 255), rgb(255, 130, 230)
	local K = { v(0, 1.75, 0.25), v(1.15, 1.0, 1.85) }
	b:ell("Koerper", K[2], K[1], fell)
	b:ell("Bauch", v(0.9, 0.6, 1.5), K[1] + v(0, -0.25, 0), hell)
	for _, x in { -0.35, 0.35 } do
		for _, z in { -0.4, 0.85 } do
			b:glied("Bein", v(x, 1.55, z), v(x, 0.25, z), 0.28, fell)
			b:ell("Huf", v(0.3, 0.25, 0.34), v(x, 0.12, z - 0.02), kristall, "Neon")
		end
	end
	b:glied("Hals", v(0, 2.0, -0.45), v(0, 2.75, -0.85), 0.55, fell)
	local H = { v(0, 2.95, -1.0), v(0.8, 0.8, 0.95) }
	b:ell("Kopf", H[2], H[1], fell)
	b:ell("Schnauze", v(0.5, 0.45, 0.65), H[1] + v(0, -0.15, -0.5), hell)
	b:ell("Nase", v(0.22, 0.14, 0.12), H[1] + v(0, -0.08, -0.82), rosa, "Neon")
	augen(b, H, { d = 0.24, abstand = 0.55, farbe = kristall, mat = "Neon", ohneGlanz = true, pupille = SCHWARZ })
	for _, sx in { -1, 1 } do
		b:ell("Ohr", v(0.22, 0.55, 0.12), Bau.oben(H[1] + v(sx * 0.48, 0.25, 0.1), v(sx, 0.5, 0)), fell)
		local basis = H[1] + v(sx * 0.22, 0.38, 0.05)
		local spitze = b:horn("Geweih", basis, v(sx * 0.35, 1, 0.25), 1.5, 0.28, kristall, "Glass", nil, v(sx * 0.05, 0, 0.04))
		b:horn("Geweihzacke", basis + v(sx * 0.15, 0.55, 0.12), v(sx, 0.7, -0.2), 0.6, 0.18, rosa, "Glass")
		b:horn("Geweihzacke", basis + v(sx * 0.3, 1.0, 0.25), v(sx * 0.2, 1, -0.6), 0.55, 0.16, kristall, "Glass")
		b:kugel("Geweihlicht", 0.22, spitze, kristall, "Neon")
	end
	for i = 0, 2 do
		local p = Bau.aufEll(K[1], K[2] / 2, v(0, 1, -0.3 + i * 0.35))
		b:horn("Ruecken", p - v(0, 0.08, 0), v(0, 1, 0.2), 0.6, 0.3, if i == 1 then rosa else kristall, "Glass")
	end
	b:ell("Schwanz", v(0.3, 0.4, 0.3), K[1] + v(0, 0.25, 0.95), hell)
	Bau.partikel(b.parts.Koerper, { name = "Kristallstaub", colors = { kristall, rosa }, size = 0.2 * S4, rate = 10,
		lifetime = { 1.5, 2.5 }, speed = { 0.4, 1 }, light = 1, spread = 180 })
	return fertig(b, 4.6, kristall)
end

local function phoenix()
	local b = neuesTier("Phoenix", "Phönix", "L", S4)
	local rot, orange, gelb = rgb(230, 55, 30), rgb(255, 140, 30), rgb(255, 220, 70)
	b:ell("Koerper", v(1.3, 1.6, 1.4), Bau.oben(v(0, 1.55, 0.05), v(0, 1, 0.25)), rot)
	b:ell("Brust", v(1.0, 1.25, 0.9), v(0, 1.5, -0.3), orange)
	local H = { v(0, 2.6, -0.35), v(1.0, 0.95, 0.95) }
	b:ell("Kopf", H[2], H[1], rot)
	augen(b, H, { d = 0.24, abstand = 0.5, farbe = gelb, mat = "Neon", ohneGlanz = true, pupille = SCHWARZ })
	b:horn("Schnabel", H[1] + v(0, -0.1, -0.45), v(0, -0.5, -1), 0.5, 0.28, GOLD, "Foil")
	for i = -2, 2 do
		b:horn("Kamm", H[1] + v(i * 0.08, 0.4, 0.05), v(i * 0.2, 1, 0.8), 0.8 - math.abs(i) * 0.12, 0.2,
			if i % 2 == 0 then orange else gelb, "Neon", nil, v(0, -0.1, 0.1))
	end
	for _, sx in { -1, 1 } do
		b:fluegel("Fluegel", v(sx * 0.55, 1.95, 0.2), sx, 2.4, { rot, orange, gelb }, "Neon", nil, 7)
		b:glied("Bein", v(sx * 0.3, 0.9, 0), v(sx * 0.3, 0.1, -0.05), 0.14, GOLD, "Foil")
		for k = -1, 1 do
			b:glied("Kralle", v(sx * 0.3, 0.07, -0.05), v(sx * 0.3 + k * 0.15, 0.06, -0.38), 0.1, GOLD, "Foil")
		end
	end
	for i = -2, 2 do
		local a = v(i * 0.12, 1.1, 0.6)
		local e = kette(b, "Schwanzfeder", a, { v(i * 0.2, -0.25, 0.7), v(i * 0.3, -0.2, 0.7), v(i * 0.35, 0.05, 0.6) }, 0.3,
			{ rot, orange, gelb }, "Neon")
		b:kugel("Federauge", 0.22, e, gelb, "Neon")
	end
	Bau.feuer(b.parts.Koerper, rgb(255, 140, 40), rgb(255, 50, 10), 4, 7)
	Bau.partikel(b.parts.Koerper, { name = "Glut", colors = { gelb, rgb(255, 50, 10) }, size = 0.25 * S4, rate = 16,
		lifetime = { 1, 2 }, speed = { 1, 3 }, light = 1, tex = "feuer" })
	return fertig(b, 3.6, orange)
end

-- ================================================================ Ei 5: Goldenes Döner-Ei

local S5 = 1.6

local function krone(b, mitte, r, gold, steine)
	b:scheibe("Kronenreif", mitte, 2 * r, 0.22, gold, "Foil", { refl = 0.3 })
	for i = 0, 4 do
		local a = i / 5 * TAU
		local p = mitte + v(r * 0.92 * math.cos(a), 0.25, r * 0.92 * math.sin(a))
		b:box("Kronenzacke", v(0.14, 0.42, 0.14), Bau.oben(p, v(math.cos(a) * 0.2, 1, math.sin(a) * 0.2)), gold, "Foil", { refl = 0.3 })
		b:kugel("Kronenstein", 0.14, p + v(0, 0.25, 0), steine[i % #steine + 1], "Neon")
	end
end

local function goldLoewe()
	local b = neuesTier("GoldLoewe", "Goldener Löwe", "E", S5)
	local gold, maehne, hell = rgb(245, 195, 70), rgb(215, 125, 30), rgb(255, 235, 170)
	local K, H = vier(b, { haupt = gold, bauch = hell, pfoten = hell, K = { v(0, 1.1, 0.3), v(1.35, 1.15, 1.95) },
		H = { v(0, 2.0, -0.75), v(1.35, 1.25, 1.25) }, beinD = 0.48, o = { refl = 0.12 } })
	for ringNr, rad in { 0.85, 1.05 } do
		local n = 12 + ringNr * 2
		for i = 0, n - 1 do
			local a = i / n * TAU
			local dir = v(math.cos(a), math.sin(a), 0.35)
			b:ell("Maehne", v(0.5, 0.8, 0.45), Bau.oben(H[1] + v(math.cos(a) * rad * 0.75, math.sin(a) * rad * 0.7, 0.25 + ringNr * 0.12), dir),
				if (i + ringNr) % 2 == 0 then maehne else rgb(235, 150, 40))
		end
	end
	augen(b, H, { d = 0.28, farbe = rgb(255, 215, 60), mat = "Neon", ohneGlanz = true, pupille = SCHWARZ })
	schnauze(b, H, v(0.7, 0.45, 0.45), hell, rgb(110, 60, 50))
	rundOhren(b, H, gold, 0.42, hell)
	krone(b, H[1] + v(0, 0.62, 0.05), 0.42, GOLD, { rgb(255, 40, 60), rgb(40, 200, 255), rgb(60, 230, 100) })
	local e = kette(b, "Schwanz", K[1] + v(0, 0.25, 0.95), { v(0, 0.2, 0.45), v(0, 0.45, 0.25), v(0, 0.35, 0.05) }, 0.22, { gold })
	b:ell("Schwanzquaste", v(0.4, 0.55, 0.4), e, maehne)
	return fertig(b, 3.3, GOLD)
end

local function einhorn()
	local b = neuesTier("Einhorn", "Einhorn", "L", S5)
	local weiss = rgb(252, 250, 255)
	local regenbogen = { rgb(255, 80, 90), rgb(255, 160, 50), rgb(255, 230, 70), rgb(90, 220, 110), rgb(70, 170, 255), rgb(170, 100, 255) }
	local K = { v(0, 1.75, 0.25), v(1.25, 1.15, 2.1) }
	b:ell("Koerper", K[2], K[1], weiss)
	for _, x in { -0.38, 0.38 } do
		for _, z in { -0.5, 0.95 } do
			b:glied("Bein", v(x, 1.55, z), v(x, 0.28, z), 0.36, weiss)
			b:ell("Huf", v(0.4, 0.28, 0.44), v(x, 0.14, z - 0.02), GOLD, "Foil", { refl = 0.3 })
		end
	end
	b:glied("Hals", v(0, 2.15, -0.55), v(0, 2.95, -0.95), 0.7, weiss)
	local H = { v(0, 3.15, -1.2), v(0.75, 0.8, 1.15) }
	b:ell("Kopf", v(0.75, 1.15, 0.8), Bau.oben(H[1], v(0, -0.35, -1), v(0, 1, 0)), weiss)
	b:ell("Maul", v(0.6, 0.55, 0.5), H[1] + v(0, -0.25, -0.5), rgb(255, 215, 235))
	augen(b, { H[1], v(0.75, 0.8, 0.9) }, { d = 0.24, abstand = 0.6, farbe = rgb(140, 80, 220), pupille = SCHWARZ })
	b:horn("Horn", H[1] + v(0, 0.4, -0.25), v(0, 1, -0.55), 1.2, 0.3, GOLD, "Foil", { refl = 0.3 })
	for i = 0, 7 do
		local t = i / 8
		local a = t * TAU * 1.5
		local p = H[1] + v(0, 0.4, -0.25) + v(0, 1, -0.55).Unit * (t * 1.05) + v(math.cos(a), 0, math.sin(a)) * 0.14 * (1 - t)
		b:kugel("Hornspirale", 0.1, p, rgb(255, 255, 230), "Neon")
	end
	for _, sx in { -1, 1 } do
		b:horn("Ohr", H[1] + v(sx * 0.25, 0.38, 0.15), v(sx * 0.3, 1, 0.2), 0.35, 0.2, weiss)
		b:fluegel("Fluegel", v(sx * 0.5, 2.25, -0.1), sx, 2.0, { weiss, rgb(255, 225, 245), rgb(225, 235, 255) }, "SmoothPlastic", nil, 6)
	end
	for i = 0, 6 do
		local t = i / 6
		local p = v(0, 2.2, -0.45):Lerp(v(0, 3.35, -0.95), t) + v(0, 0.12, 0.2)
		b:ell("Maehne", v(0.32, 0.6, 0.4), Bau.oben(p, v(0, 0.6, 1)), regenbogen[i % 6 + 1])
	end
	kette(b, "Schweif", K[1] + v(0, 0.25, 1.0), { v(0, 0, 0.4), v(0, -0.35, 0.3), v(0, -0.45, 0.15), v(0, -0.4, 0.05),
		v(0, -0.3, 0) }, 0.42, regenbogen)
	Bau.partikel(b.parts.Koerper, { name = "Regenbogen", c3 = true, colors = { rgb(255, 120, 150), rgb(255, 240, 120), rgb(120, 200, 255) },
		size = 0.25 * S5, rate = 14, lifetime = { 1.5, 2.5 }, speed = { 0.4, 1 }, light = 1, spread = 180 })
	return fertig(b, 4.3, rgb(255, 170, 230))
end

local function kraken()
	local b = neuesTier("Kraken", "Kraken", "L", S5)
	local lila, hell, neon = rgb(135, 50, 175), rgb(200, 140, 230), rgb(255, 90, 210)
	b:ell("Koerper", v(1.9, 2.2, 1.9), Bau.oben(v(0, 2.35, 0.2), v(0, 1, 0.3)), lila)
	local H = { v(0, 1.65, -0.15), v(1.7, 1.2, 1.6) }
	b:ell("Kopf", H[2], H[1], lila)
	augen(b, H, { d = 0.55, abstand = 0.45, hoehe = 0.15, farbe = rgb(255, 230, 60), mat = "Neon", ohneGlanz = true,
		pupille = SCHWARZ, schlitz = true })
	local r = Random.new(23)
	for _ = 1, 10 do
		fleck(b, "Leuchtfleck", v(0, 2.35, 0.2), v(1.9, 2.2, 1.9), v(r:NextNumber(-1, 1), r:NextNumber(0, 1), r:NextNumber(-0.2, 1)),
			0.25, 0.25, neon, "Neon")
	end
	for i = 0, 7 do
		local a = (i + 0.5) / 8 * TAU
		local aus = v(math.cos(a), 0, math.sin(a))
		local start = v(0, 1.1, -0.1) + aus * 0.6
		local schritte = { aus * 0.5 + v(0, -0.45, 0), aus * 0.6 + v(0, -0.45, 0), aus * 0.55 + v(0, -0.05, 0),
			aus * 0.35 + v(0, 0.3, 0), aus * 0.05 + v(0, 0.35, 0) - aus:Cross(Vector3.yAxis) * 0.2 }
		local p = start
		for k, schritt in schritte do
			local e = p + schritt
			b:glied("Tentakel", p, e, 0.5 * (1 - (k - 1) / #schritte * 0.6), if k % 2 == 0 then lila else rgb(150, 60, 190))
			if k <= 3 then
				b:kugel("Saugnapf", 0.14, (p + e) / 2 - v(0, 0.18, 0) + aus * 0.05, neon, "Neon")
			end
			p = e
		end
	end
	krone(b, v(0, 3.4, 0.4), 0.45, GOLD, { neon, rgb(80, 220, 255) })
	Bau.partikel(b.parts.Koerper, { name = "Blasen", colors = { rgb(200, 240, 255), rgb(150, 200, 255) }, size = 0.25 * S5, rate = 8,
		lifetime = { 2, 3 }, speed = { 1, 2 }, light = 0.5, spread = 40 })
	return fertig(b, 3.8, neon)
end

local function drache(name, titel, rar, s, f)
	local b = neuesTier(name, titel, rar, s)
	local K = { v(0, 1.3, 0.35), v(1.45, 1.25, 2.1) }
	b:ell("Koerper", K[2], K[1], f.haupt, f.mat)
	b:ell("Bauch", v(1.1, 0.85, 1.8), K[1] + v(0, -0.25, -0.05), f.bauch, f.bauchMat)
	for i = 0, 4 do
		b:ell("Bauchplatte", v(0.9, 0.12, 0.25), K[1] + v(0, -0.6, -0.7 + i * 0.35), f.bauch2 or f.bauch, f.bauchMat)
	end
	for _, x in { -0.5, 0.5 } do
		for _, z in { -0.35, 1.05 } do
			b:glied("Bein", v(x, 1.15, z), v(x * 1.15, 0.25, z - 0.1), 0.5, f.haupt, f.mat)
			b:ell("Pranke", v(0.55, 0.3, 0.65), v(x * 1.15, 0.15, z - 0.2), f.haupt, f.mat)
			for k = -1, 1 do
				b:horn("Kralle", v(x * 1.15 + k * 0.17, 0.12, z - 0.48), v(0, -0.3, -1), 0.22, 0.1, f.krallen or WEISS)
			end
		end
	end
	b:glied("Hals", v(0, 1.75, -0.5), v(0, 2.55, -0.9), 0.75, f.haupt, f.mat)
	local H = { v(0, 2.8, -1.2), v(1.0, 0.85, 1.15) }
	b:ell("Kopf", H[2], H[1], f.kopf or f.haupt, f.kopfMat or f.mat)
	b:ell("Schnauze", v(0.75, 0.55, 0.85), H[1] + v(0, -0.15, -0.6), f.kopf or f.haupt, f.kopfMat or f.mat)
	for _, sx in { -1, 1 } do
		b:ell("Nasenloch", v(0.12, 0.08, 0.1), H[1] + v(sx * 0.17, 0.0, -1.02), SCHWARZ)
		b:horn("Zahn", H[1] + v(sx * 0.22, -0.38, -0.85), v(0, -1, 0), 0.2, 0.1, WEISS)
		b:horn("Horn", H[1] + v(sx * 0.3, 0.35, 0.25), v(sx * 0.3, 0.6, 1), 1.3, 0.32, f.hoerner, f.hoernerMat, nil, v(0, 0.12, 0))
		b:horn("Wangenstachel", H[1] + v(sx * 0.48, -0.1, 0.2), v(sx, 0.2, 0.6), 0.45, 0.16, f.hoerner, f.hoernerMat)
		drachenFluegel(b, v(sx * 0.55, 1.95, 0.1), sx, 1.25, f.knochen or f.haupt, f.haut, f.hautMat)
	end
	augen(b, { H[1] + v(0, 0.12, 0), v(1.0, 0.7, 1.0) }, { d = 0.26, abstand = 0.55, farbe = f.augen, mat = "Neon", ohneGlanz = true,
		pupille = SCHWARZ, schlitz = true })
	-- Rückenstacheln von Kopf bis Schwanz
	local weg = { H[1] + v(0, 0.45, 0.3), v(0, 2.45, -0.6), v(0, 2.05, -0.3), v(0, 1.95, 0.15), v(0, 1.9, 0.6), v(0, 1.75, 1.0) }
	for i, p in weg do
		b:horn("Rueckenstachel", p, v(0, 1, 0.5), 0.55 - i * 0.03, 0.3, f.stacheln, f.stachelnMat)
	end
	local spitze = b:horn("Schwanz", v(0, 1.2, 1.3), v(0, -0.3, 1), 2.6, 0.75, f.haupt, f.mat, nil, v(0.1, 0.12, 0))
	b:keil("Schwanzspitze", v(0.12, 0.6, 0.7), Bau.oben(spitze, v(0, 1, 0), v(1, 0, 0.6)), f.stacheln, f.stachelnMat)
	return b, K, H
end

local function dracheNormal()
	local b, K, H = drache("Drache", "Drache", "M", S5, { haupt = rgb(165, 22, 35), bauch = rgb(240, 180, 60), bauch2 = rgb(220, 150, 40),
		hoerner = rgb(235, 225, 195), augen = rgb(255, 230, 60), stacheln = rgb(255, 110, 20), stachelnMat = "Neon",
		knochen = rgb(120, 15, 25), haut = rgb(200, 45, 50) })
	local maul = b.parts.Schnauze
	Bau.feuer(maul, rgb(255, 140, 40), rgb(255, 40, 10), 3, 4)
	Bau.partikel(maul, { name = "Feueratem", colors = { rgb(255, 230, 90), rgb(255, 50, 10) }, size = 0.5 * S5, ende = 1.5, rate = 20,
		lifetime = { 0.5, 1 }, speed = { 4, 6 }, light = 1, tex = "feuer", spread = 15 })
	return fertig(b, 4.1, rgb(255, 80, 40))
end

local function doenerDrache()
	local brot, toast, fleisch1, fleisch2 = rgb(232, 192, 125), rgb(190, 130, 65), rgb(150, 82, 40), rgb(180, 106, 54)
	local salat, tomate, zwiebel = rgb(95, 190, 60), rgb(225, 45, 35), rgb(230, 200, 235)
	local b, K, H = drache("DoenerDrache", "Döner-Drache", "X", S5, { haupt = fleisch1, bauch = brot, bauch2 = toast,
		kopf = brot, hoerner = rgb(205, 205, 212), hoernerMat = "Metal", augen = rgb(255, 40, 40), stacheln = salat,
		knochen = rgb(205, 205, 212), haut = brot, krallen = GOLD })
	-- Körper als Dönerspieß: Fleischschichten rundherum
	for i = 0, 7 do
		local z = K[1].Z - 0.9 + i * 0.26
		b:zyl("Fleischschicht", v(0, K[1].Y, z - 0.06), v(0, K[1].Y, z + 0.06), 1.3 - math.abs(i - 3.5) * 0.08,
			if i % 2 == 0 then fleisch1 else fleisch2)
	end
	b:zyl("Spiess", v(0, K[1].Y + 0.1, K[1].Z - 1.4), v(0, K[1].Y + 0.1, K[1].Z + 1.6), 0.14, rgb(205, 205, 212), "Metal", { refl = 0.3 })
	-- Salat, Tomate und Zwiebel zwischen den Rückenstacheln
	for i = 0, 4 do
		local p = v(0, 1.9 - i * 0.02, -0.25 + i * 0.32)
		b:ell("Tomate", v(0.38, 0.1, 0.38), Bau.oben(p + v(0.32, 0, 0), v(1, 1, 0)), tomate)
		b:ell("Zwiebel", v(0.34, 0.08, 0.34), Bau.oben(p + v(-0.32, 0, 0), v(-1, 1, 0)), zwiebel)
	end
	-- Röststellen auf Brotkopf und Brotflügeln
	local r = Random.new(42)
	for _, teil in b.model:GetChildren() do
		if teil:IsA("BasePart") and teil.Name == "Flughaut" then
			for _ = 1, 2 do
				local off = v(r:NextNumber(-0.25, 0.25), 0.04, r:NextNumber(-0.25, 0.25)) * teil.Size
				b:ell("Roeststelle", v(0.35, 0.03, 0.3), (teil.CFrame - teil.CFrame.Position + teil.CFrame.Position / b.s) * CFrame.new(off / b.s),
					toast)
			end
		end
	end
	-- Salat und Soße im Maul, Knoblauchsoße auf dem Rücken
	b:ell("Salatmaul", v(0.85, 0.15, 0.4), H[1] + v(0, -0.38, -0.75), salat)
	b:ell("Tomatenmaul", v(0.3, 0.12, 0.3), H[1] + v(0.22, -0.32, -0.95), tomate)
	for i = 0, 3 do
		b:ell("Sosse", v(0.35, 0.22, 0.5), K[1] + v((i % 2 - 0.5) * 0.5, 0.6, -0.5 + i * 0.35), rgb(250, 250, 240))
	end
	krone(b, H[1] + v(0, 0.5, -0.05), 0.4, GOLD, { rgb(255, 40, 60), rgb(40, 200, 255), rgb(60, 230, 100) })
	b:ring("Heiligenschein", H[1] + v(0, 1.25, 0), 0.6, v(0, 1, 0.2), 20, 0.1, rgb(255, 230, 90), "Neon")
	local maul = b.parts.Schnauze
	Bau.feuer(maul, rgb(255, 160, 40), rgb(255, 60, 10), 3, 4)
	Bau.partikel(maul, { name = "Feueratem", colors = { rgb(255, 230, 90), rgb(255, 50, 10) }, size = 0.5 * S5, ende = 1.5, rate = 20,
		lifetime = { 0.5, 1 }, speed = { 4, 6 }, light = 1, tex = "feuer", spread = 15 })
	Bau.partikel(b.parts.Koerper, { name = "Regenbogen", c3 = true, colors = { rgb(255, 80, 80), rgb(255, 230, 80), rgb(80, 200, 255) },
		size = 0.3 * S5, rate = 18, lifetime = { 1.5, 2.5 }, speed = { 0.5, 1.2 }, light = 1, spread = 180 })
	return fertig(b, 4.3, GOLD)
end

return {
	{ kueken, hase, katze, hund, schaf },
	{ fuchsNormal, waschbaer, pinguin, eule, panda },
	{ wolfNormal, krokodilNormal, gorilla, tigerNormal, feuerFuchs },
	{ lavaEchse, eisWolf, schattenPanther, kristallHirsch, phoenix },
	{ goldLoewe, einhorn, kraken, dracheNormal, doenerDrache },
}

end)()

local alt = workspace:FindFirstChild("KebabTiere")
if alt then
	alt:Destroy()
end
local alle = Instance.new("Model")
alle.Name = "KebabTiere"
for ei, reihe in TIERE do
	local x = 0
	for i, bau in reihe do
		local b = bau()
		local breite = 7 * b.s
		if i > 1 then
			x += breite / 2
		end
		b.model:PivotTo(b.model:GetPivot() + Vector3.new(-x, 0, (ei - 1) * 18))
		x += breite / 2 + 1.5
		b.model.Parent = alle
	end
end
alle.Parent = workspace
print("KebabTiere fertig")
