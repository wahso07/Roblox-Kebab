--[[
	KebabEier – baut die Modelle direkt in Roblox Studio (gleiche Modelle wie KebabEier.rbxmx)
	Benutzung: Ansicht > Befehlsleiste öffnen, diesen ganzen Code einfügen, Enter drücken.
	Danach liegt im Workspace das Modell "KebabEier". Es bleibt KEIN Script im Spiel zurück.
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
local EIER = (function()
--[[
	Eier – die fünf Ei-Modelle. Jedes Ei dreht sich im Spiel von selbst:
	Das Ei hängt an einem HingeConstraint-Motor am verankerten Sockel (Physik, kein Script).
	Teile mit fest = true gehören zum Sockel und drehen sich nicht.
]]

local Bau = BAU
local rgb, v, TAU = Bau.rgb, Bau.v, Bau.TAU

local SOCKEL_H = 1
local A_R = 2.5
local A_C = SOCKEL_H + 0.6 + A_R -- Ei schwebt etwas über dem Sockel
local B_RX, B_RY = 2.2, 3.2
local B_C = A_C + 0.7
local EI_UNTEN, EI_OBEN = A_C - A_R, B_C + B_RY
local NAHT_Y = A_C + 1.25
local SENKRECHT = CFrame.Angles(0, 0, math.pi / 2)
local FEST = { fest = true }

local function radius(y)
	local ra = A_R * math.sqrt(math.max(0, 1 - ((y - A_C) / A_R) ^ 2))
	local rb = B_RX * math.sqrt(math.max(0, 1 - ((y - B_C) / B_RY) ^ 2))
	return math.max(ra, rb)
end

local function surface(y, th)
	local ra = A_R * math.sqrt(math.max(0, 1 - ((y - A_C) / A_R) ^ 2))
	local rb = B_RX * math.sqrt(math.max(0, 1 - ((y - B_C) / B_RY) ^ 2))
	local c, s = math.cos(th), math.sin(th)
	if ra >= rb then
		local p = v(ra * c, y, ra * s)
		return p, v(p.X, y - A_C, p.Z).Unit
	end
	local p = v(rb * c, y, rb * s)
	return p, v(p.X / B_RX ^ 2, (y - B_C) / B_RY ^ 2, p.Z / B_RX ^ 2).Unit
end

-- ---------------------------------------------------------------- Ei-Bausteine

local function neuesEi(name, titel, untertitel, farbe, s, seed)
	local b = Bau.neu(name, s)
	b.titel, b.untertitel, b.farbe = titel, untertitel, farbe
	b.rng = Random.new(seed)
	return b
end

local function schale(b, color, mat, refl)
	b:ell("Ei", Vector3.one * 2 * A_R, v(0, A_C, 0), color, mat, { refl = refl })
	b:ell("EiOben", v(2 * B_RX, 2 * B_RY, 2 * B_RX), v(0, B_C, 0), color, mat, { refl = refl })
end

local function band(b, name, y, h, color, mat, over, o)
	local d = 2 * (math.max(radius(y - h / 2), radius(y + h / 2)) + (over or 0.08))
	return b:scheibe(name, v(0, y, 0), d, h, color, mat, o)
end

local function patch(b, name, y, th, w, l, dicke, color, mat, o)
	o = o or {}
	local p, n = surface(y, th)
	local cf = Bau.oben(p + n * (o.lift or 0), n, o.forward)
	if o.ell == false then
		return b:box(name, v(w, dicke, l), cf, color, mat, o)
	end
	return b:ell(name, v(w, dicke, l), cf, color, mat, o)
end

local function sockel(b, color, mat, rand, randMat, d)
	d = d or 7
	b:scheibe("Sockel", v(0, SOCKEL_H / 2, 0), d, SOCKEL_H, color, mat, { fest = true, collide = true })
	if rand then
		b:scheibe("SockelRand", v(0, SOCKEL_H - 0.12, 0), d + 0.4, 0.3, rand, randMat or mat, FEST)
	end
end

-- Döner-Spieß: Fleischkegel (oben breiter) auf einem Metallspieß
local function doenerSpiess(b, fuss, hoehe, breite, o)
	b:zyl("Spiess", fuss - v(0, 0.3, 0), fuss + v(0, hoehe + 0.5, 0), breite * 0.12, rgb(200, 200, 205), "Metal", o)
	local n = 7
	for i = 0, n - 1 do
		local t = (i + 0.5) / n
		local d = breite * (0.55 + 0.45 * t)
		local col = if i % 2 == 0 then rgb(150, 82, 40) else rgb(178, 104, 52)
		b:scheibe("Fleisch", fuss + v(0, t * hoehe, 0), d, hoehe / n * 1.05, col, "SmoothPlastic", o)
	end
	b:scheibe("Fleisch", fuss + v(0, hoehe * 0.98, 0), breite * 0.9, hoehe * 0.06, rgb(120, 60, 28), "SmoothPlastic", o)
end

local function drehung(b, geschwindigkeit)
	local kern = b:box("Drehkern", Vector3.one * 0.4, v(0, A_C, 0), rgb(255, 255, 255), "SmoothPlastic", { transp = 1 })
	b:verschweissen(kern, false)
	local sockelTeil = b.parts.Sockel
	local a0 = Instance.new("Attachment")
	a0.Name = "DrehpunktSockel"
	a0.CFrame = sockelTeil.CFrame:Inverse() * kern.CFrame * SENKRECHT -- X-Achse = Drehachse (senkrecht)
	a0.Parent = sockelTeil
	local a1 = Instance.new("Attachment")
	a1.Name = "DrehpunktEi"
	a1.CFrame = SENKRECHT
	a1.Parent = kern
	local h = Instance.new("HingeConstraint")
	h.Name = "Drehmotor"
	h.Attachment0 = a0
	h.Attachment1 = a1
	h.ActuatorType = Enum.ActuatorType.Motor
	h.AngularVelocity = geschwindigkeit
	h.MotorMaxTorque = 1e9
	h.MotorMaxAcceleration = 1e4
	h.Parent = kern
	b.model.PrimaryPart = sockelTeil
	local schild = Bau.schild(sockelTeil, { { b.titel, b.farbe }, { b.untertitel, rgb(255, 255, 255) } }, 0, 260)
	schild.StudsOffset = Vector3.zero
	schild.StudsOffsetWorldSpace = v(0, (EI_OBEN + 2.2) * b.s - sockelTeil.Position.Y, 0)
end

-- ---------------------------------------------------------------- 1: Fladenbrot-Ei (Basic)

local function eiFladenbrot()
	local b = neuesEi("Ei1_Fladenbrot", "Fladenbrot-Ei", "Basic", rgb(255, 236, 200), 1, 1)
	local r = b.rng
	sockel(b, rgb(150, 100, 60), "Wood", rgb(120, 78, 45), "Wood")
	schale(b, rgb(226, 186, 122))
	band(b, "Band", NAHT_Y, 0.35, rgb(160, 104, 52))
	for _ = 1, 18 do
		local y, th, s = r:NextNumber(EI_UNTEN + 0.8, EI_OBEN - 0.9), r:NextNumber(0, TAU), r:NextNumber(0.6, 1.2)
		patch(b, "Roestfleck", y, th, s, s * r:NextNumber(0.7, 1.3), 0.12, rgb(176, 116, 60))
	end
	for _ = 1, 40 do
		local y, th = r:NextNumber(NAHT_Y + 0.3, EI_OBEN - 0.35), r:NextNumber(0, TAU)
		patch(b, "Sesam", y, th, 0.17, 0.3, 0.14, rgb(246, 236, 206), nil, { forward = v(math.cos(th * 3), 1, 0) })
	end
	drehung(b, 0.8)
	return b
end

-- ---------------------------------------------------------------- 2: Gewürz-Ei

local function chili(b, fuss, richtung, len, o)
	local spitze = b:horn("Chili", fuss, richtung, len, len * 0.35, rgb(215, 30, 25), "SmoothPlastic", o, v(0.12, -0.05, 0))
	b:zyl("ChiliStiel", fuss - richtung.Unit * 0.25, fuss + richtung.Unit * 0.05, len * 0.15, rgb(70, 140, 40), "SmoothPlastic", o)
	return spitze
end

local function eiGewuerz()
	local b = neuesEi("Ei2_Gewuerz", "Gewürz-Ei", "Scharf!", rgb(255, 150, 60), 1.08, 2)
	local r = b.rng
	sockel(b, rgb(178, 92, 52), "Concrete", rgb(120, 50, 30), "Concrete", 8)
	schale(b, rgb(205, 48, 32))
	b.parts.EiOben.Color = rgb(236, 150, 36)
	band(b, "BandCurry", NAHT_Y, 0.45, rgb(150, 30, 22))
	band(b, "BandKraeuter", A_C - 0.9, 0.3, rgb(84, 150, 52))
	for i = 0, 11 do
		local th = i / 12 * TAU
		patch(b, "Raute", NAHT_Y - 0.75, th, 0.5, 0.5, 0.1, rgb(240, 180, 50), nil,
			{ ell = false, forward = v(math.cos(th + math.pi / 4), 0, math.sin(th + math.pi / 4)) })
	end
	for _ = 1, 50 do
		local y = r:NextNumber(EI_UNTEN + 0.6, EI_OBEN - 0.6)
		if math.abs(y - NAHT_Y) >= 0.5 and math.abs(y - (A_C - 0.9)) >= 0.35 then
			local col = ({ rgb(120, 18, 14), rgb(40, 30, 28), rgb(250, 120, 40) })[r:NextInteger(1, 3)]
			local s = r:NextNumber(0.18, 0.34)
			patch(b, "Flocke", y, r:NextNumber(0, TAU), s, s * 1.4, 0.1, col, nil,
				{ ell = false, forward = v(r:NextNumber(-1, 1), 1, r:NextNumber(-1, 1)) })
		end
	end
	-- Chili-Krone oben
	for i = 0, 5 do
		local th = i / 6 * TAU
		local p, n = surface(EI_OBEN - 0.35, th)
		chili(b, p, n + v(0, 1.2, 0), 1.3)
	end
	-- Chilis und Gewürzgläser auf dem Sockel
	for i = 0, 5 do
		local th = i / 6 * TAU + 0.3
		chili(b, v(3.3 * math.cos(th), SOCKEL_H + 0.25, 3.3 * math.sin(th)), v(-math.sin(th), 0.15, math.cos(th)), 1.6, FEST)
	end
	for i, col in { rgb(220, 60, 30), rgb(240, 190, 40), rgb(90, 160, 60) } do
		local th = (i - 1) / 3 * TAU + 1.3
		local p = v(3.2 * math.cos(th), SOCKEL_H, 3.2 * math.sin(th))
		b:zyl("Gewuerzglas", p, p + v(0, 0.9, 0), 0.7, rgb(230, 240, 245), "Glass", { fest = true, transp = 0.4 })
		b:zyl("Gewuerz", p + v(0, 0.05, 0), p + v(0, 0.65, 0), 0.6, col, "SmoothPlastic", FEST)
		b:zyl("Deckel", p + v(0, 0.9, 0), p + v(0, 1.1, 0), 0.75, rgb(60, 60, 64), "Metal", FEST)
	end
	Bau.partikel(b.parts.Ei, { colors = { rgb(255, 120, 40), rgb(200, 40, 20) }, size = 0.2, rate = 8,
		lifetime = { 1.5, 2.5 }, speed = { 1, 2 }, light = 0.3 })
	drehung(b, 1)
	return b
end

-- ---------------------------------------------------------------- 3: Grill-Ei

local function eiGrill()
	local b = neuesEi("Ei3_Grill", "Grill-Ei", "Heiß vom Grill", rgb(255, 150, 70), 1.16, 3)
	local r = b.rng
	sockel(b, rgb(46, 46, 50), "Metal", rgb(90, 90, 96), "Metal", 8.5)
	schale(b, rgb(48, 44, 42), "Slate")
	band(b, "Grillrost", NAHT_Y, 0.4, rgb(95, 95, 100), "Metal", nil, { refl = 0.15 })
	for _, y in { A_C - 1.3, A_C - 0.2, NAHT_Y + 1.0, NAHT_Y + 2.0 } do
		band(b, "Glutstreifen", y, 0.16, rgb(255, 120, 30), "Neon", 0.03)
	end
	for i = 0, 9 do
		local th = i / 10 * TAU
		for _, y in { A_C - 0.75, NAHT_Y + 0.5, NAHT_Y + 1.5 } do
			patch(b, "Rostbalken", y, th, 0.22, 0.75, 0.16, rgb(70, 70, 74), "Metal", { ell = false, forward = Vector3.yAxis })
		end
	end
	-- Flammenkranz oben
	for i = 0, 7 do
		local th = i / 8 * TAU
		local p, n = surface(EI_OBEN - 0.5, th)
		b:horn("Flamme", p, n + v(0, 2.2, 0), 1.1, 0.5, if i % 2 == 0 then rgb(255, 140, 30) else rgb(255, 210, 60), "Neon")
	end
	-- Grillrost und Kohlen auf dem Sockel
	for i = -3, 3 do
		b:box("Rost", v(0.12, 0.12, 7.4), v(i * 1.05, SOCKEL_H + 0.55, 0), rgb(80, 80, 86), "Metal", FEST)
	end
	for i = 0, 23 do
		local th = i / 24 * TAU + r:NextNumber(-0.1, 0.1)
		local rr, s = r:NextNumber(2.4, 3.6), r:NextNumber(0.5, 0.9)
		local glut = r:NextNumber() < 0.6
		b:ell("Kohle", v(s, s * 0.7, s), v(rr * math.cos(th), SOCKEL_H + 0.2, rr * math.sin(th)),
			if glut then (if r:NextNumber() < 0.5 then rgb(255, 90, 20) else rgb(230, 50, 15)) else rgb(45, 35, 32),
			if glut then "Neon" else "Slate", FEST)
	end
	-- zwei gekreuzte Spieße mit Fleisch und Paprika hinter dem Ei
	for _, seite in { -1, 1 } do
		local a, e = v(seite * 3.4, SOCKEL_H, 2.6), v(-seite * 1.2, SOCKEL_H + 8.2, 1.4)
		b:zyl("Grillspiess", a, e, 0.16, rgb(200, 200, 205), "Metal", FEST)
		for k = 1, 5 do
			local p = a:Lerp(e, 0.3 + k * 0.11)
			if k % 2 == 1 then
				b:box("Fleischstueck", v(0.75, 0.6, 0.75), Bau.oben(p, e - a), rgb(140, 70, 35), "SmoothPlastic", FEST)
			else
				b:box("Paprika", v(0.6, 0.25, 0.6), Bau.oben(p, e - a), if k == 2 then rgb(220, 40, 30) else rgb(80, 170, 50),
					"SmoothPlastic", FEST)
			end
		end
	end
	Bau.licht(b.parts.Ei, rgb(255, 140, 60), 2.5, 16)
	Bau.partikel(b.parts.Ei, { name = "Rauch", colors = { rgb(90, 90, 90), rgb(40, 40, 40) }, size = 1, ende = 2.5, rate = 5,
		lifetime = { 2, 3 }, speed = { 1.5, 2.5 }, tex = "rauch" })
	Bau.partikel(b.parts.Sockel, { name = "Glut", colors = { rgb(255, 200, 60), rgb(255, 80, 10) }, size = 0.2, rate = 12,
		lifetime = { 1, 2 }, speed = { 2, 3 }, light = 1 })
	Bau.feuer(b.parts.Sockel, rgb(255, 130, 40), rgb(255, 60, 10), 4, 6)
	drehung(b, 1.2)
	return b
end

-- ---------------------------------------------------------------- 4: Lava-Ei

local function eiLava()
	local b = neuesEi("Ei4_Lava", "Lava-Ei", "Aus dem Vulkan", rgb(255, 110, 40), 1.26, 4)
	local r = b.rng
	sockel(b, rgb(40, 34, 34), "Slate", rgb(70, 45, 40), "Slate", 9)
	schale(b, rgb(32, 26, 30), "Slate")
	band(b, "Glutband", NAHT_Y, 0.28, rgb(255, 90, 20), "Neon", 0.04)
	local function riss(y, th, schritte, breite)
		local dy, dth = r:NextNumber(0.25, 0.45), r:NextNumber(-0.25, 0.25)
		for i = 1, schritte do
			local y2 = y + dy
			local th2 = th + dth / math.max(radius(y), 0.6) * 1.6
			if not (EI_UNTEN + 0.4 < y2 and y2 < EI_OBEN - 0.3) then
				break
			end
			local p1 = surface(y, th)
			local p2, n = surface(y2, th2)
			b:box("Riss", v(breite, 0.1, (p2 - p1).Magnitude + 0.06), Bau.oben((p1 + p2) / 2, n, p2 - p1),
				if r:NextNumber() < 0.7 then rgb(255, 110, 20) else rgb(255, 200, 60), "Neon")
			if breite > 0.12 and r:NextNumber() < 0.3 then
				riss(y2, th2, schritte - i, breite * 0.7)
			end
			y, th = y2, th2
			dy = math.clamp(dy + r:NextNumber(-0.15, 0.15), -0.45, 0.5)
			dth += r:NextNumber(-0.35, 0.35)
		end
	end
	for i = 0, 4 do
		riss(r:NextNumber(EI_UNTEN + 0.6, A_C), i / 5 * TAU, 10, 0.2)
	end
	-- Hörner oben
	for i = 0, 2 do
		local th = i / 3 * TAU
		local p, n = surface(EI_OBEN - 0.8, th)
		b:horn("Horn", p, n + v(0, 1.5, 0), 1.6, 0.6, rgb(28, 22, 24), "Slate", nil, v(0, 0.15, 0))
	end
	-- Felsbrocken, die mit dem Ei kreisen
	for i = 0, 5 do
		local th = i / 6 * TAU
		local p = v(4.3 * math.cos(th), A_C + 1.2 * math.sin(th * 2), 4.3 * math.sin(th))
		local s = r:NextNumber(0.7, 1.1)
		b:box("Brocken", v(s, s * 0.8, s * 0.9), CFrame.new(p) * CFrame.Angles(r:NextNumber(0, 3), r:NextNumber(0, 3), 0),
			rgb(36, 30, 32), "Slate")
		b:kugel("BrockenGlut", s * 0.55, p + v(0, s * 0.25, 0), rgb(255, 100, 20), "Neon")
	end
	b:ring("Glutring", v(0, A_C + 0.5, 0), 4.3, v(0.25, 1, 0.1), 28, 0.14, rgb(255, 120, 30), "Neon")
	-- Vulkansockel mit Zacken und Lavasee
	b:scheibe("Lavasee", v(0, SOCKEL_H + 0.02, 0), 5.8, 0.12, rgb(255, 70, 10), "Neon", FEST)
	for i = 0, 9 do
		local th = i / 10 * TAU
		local p = v(4.3 * math.cos(th), SOCKEL_H - 0.2, 4.3 * math.sin(th))
		b:horn("Zacke", p, v(math.cos(th) * 0.35, 1, math.sin(th) * 0.35), r:NextNumber(1.6, 2.8), 0.9, rgb(36, 30, 32), "Slate", FEST)
	end
	Bau.licht(b.parts.Ei, rgb(255, 90, 30), 3.5, 20)
	Bau.partikel(b.parts.Ei, { name = "Glut", colors = { rgb(255, 210, 60), rgb(255, 60, 10) }, size = 0.25, rate = 25,
		lifetime = { 1, 2 }, speed = { 2, 4 }, light = 1 })
	Bau.partikel(b.parts.Sockel, { name = "Rauch", colors = { rgb(70, 50, 45), rgb(30, 25, 25) }, size = 1.4, ende = 3, rate = 6,
		lifetime = { 2, 3.5 }, speed = { 2, 3 }, tex = "rauch" })
	Bau.feuer(b.parts.Sockel, rgb(255, 90, 20), rgb(180, 20, 0), 7, 9)
	drehung(b, 1.4)
	return b
end

-- ---------------------------------------------------------------- 5: Goldenes Döner-Ei

local function eiGold()
	local b = neuesEi("Ei5_GoldenesDoener", "Goldenes Döner-Ei", "Der König aller Eier", rgb(255, 215, 70), 1.4, 5)
	local gold, hell = rgb(255, 196, 52), rgb(255, 236, 160)
	-- zweistufiger Marmorsockel mit Goldsäulen
	b:scheibe("SockelUnten", v(0, 0.25, 0), 10, 0.5, rgb(236, 232, 224), "Marble", FEST)
	b:scheibe("Goldring", v(0, 0.5, 0), 10.3, 0.15, rgb(255, 210, 80), "Neon", FEST)
	sockel(b, rgb(240, 236, 228), "Marble", gold, "Foil", 7.5)
	b.parts.Sockel.CFrame += v(0, 0.5 * b.s, 0)
	b.parts.SockelRand.CFrame += v(0, 0.5 * b.s, 0)
	for i = 0, 3 do
		local th = i / 4 * TAU + math.pi / 4
		local p = v(4.3 * math.cos(th), 0.5, 4.3 * math.sin(th))
		b:zyl("Saeule", p, p + v(0, 3.2, 0), 0.7, rgb(245, 242, 235), "Marble", FEST)
		b:scheibe("Kapitell", p + v(0, 3.25, 0), 0.95, 0.2, gold, "Foil", FEST)
		b:kugel("Goldkugel", 0.7, p + v(0, 3.7, 0), gold, "Foil", { fest = true, refl = 0.3 })
	end
	b:zyl("Lichtsaeule", v(0, EI_OBEN + 0.8, 0), v(0, 26, 0), 2.6, rgb(255, 230, 140), "Neon", { fest = true, transp = 0.85, ohneSchatten = true })
	-- Ei
	schale(b, gold, "Foil", 0.25)
	band(b, "Samtband", NAHT_Y, 0.55, rgb(165, 18, 32), "Fabric", 0.1)
	band(b, "Goldkante", NAHT_Y + 0.33, 0.1, gold, "Foil", 0.13, { refl = 0.3 })
	band(b, "Goldkante", NAHT_Y - 0.33, 0.1, gold, "Foil", 0.13, { refl = 0.3 })
	band(b, "Zierband", A_C - 1.1, 0.18, hell, "Foil", 0.06, { refl = 0.3 })
	local farben = { rgb(40, 210, 255), rgb(180, 60, 255), rgb(60, 230, 110), rgb(255, 60, 90) }
	for i = 0, 7 do
		local th = i / 8 * TAU
		patch(b, "Edelstein", NAHT_Y, th, 0.45, 0.45, 0.45, farben[i % 4 + 1], "Glass",
			{ ell = false, lift = 0.18, forward = v(math.cos(th + 1), 1, 0) })
	end
	for ring_, y in { A_C - 0.4, NAHT_Y + 1.1, NAHT_Y + 2.0 } do
		local n = if ring_ < 3 then 14 else 10
		for i = 0, n - 1 do
			patch(b, "Niete", y, (i + 0.5 * (ring_ - 1)) / n * TAU, 0.24, 0.24, 0.2, hell, "Foil")
		end
	end
	-- Krone
	local ky = EI_OBEN - 0.45
	local kr = radius(ky) + 0.12
	b:scheibe("Kronenreif", v(0, ky, 0), 2 * kr, 0.5, gold, "Foil", { refl = 0.3 })
	for i = 0, 5 do
		local th = i / 6 * TAU
		local x, z = kr * math.cos(th), kr * math.sin(th)
		b:box("Zacke", v(0.3, 0.8, 0.3), Bau.oben(v(x * 0.92, ky + 0.55, z * 0.92), v(-x * 0.25, 1, -z * 0.25)), gold, "Foil", { refl = 0.3 })
		b:kugel("Perle", 0.32, v(x * 0.86, ky + 1.0, z * 0.86), rgb(250, 250, 255), "SmoothPlastic")
	end
	b:kugel("Kronjuwel", 0.75, v(0, EI_OBEN + 0.25, 0), rgb(220, 20, 40), "Glass", { refl = 0.2 })
	-- goldene Flügel
	for _, seite in { -1, 1 } do
		b:fluegel("Fluegel", v(seite * 2.0, NAHT_Y + 0.3, 0.6), seite, 3.6, { rgb(255, 205, 70), rgb(255, 235, 150), rgb(255, 250, 235) }, "SmoothPlastic", { refl = 0.1 })
	end
	-- zwei schräge Leuchtringe und ein kreisender Mini-Döner
	b:ring("Leuchtring", v(0, A_C + 0.8, 0), 4.6, v(0.35, 1, 0), 32, 0.16, rgb(255, 220, 90), "Neon")
	b:ring("Leuchtring", v(0, A_C + 0.8, 0), 4.9, v(-0.3, 1, 0.3), 32, 0.12, rgb(255, 255, 220), "Neon")
	doenerSpiess(b, v(0, A_C - 0.6, -4.7), 1.6, 0.9)
	Bau.licht(b.parts.Ei, rgb(255, 210, 110), 4, 24)
	Bau.glitzer(b.parts.Ei, rgb(255, 230, 120))
	Bau.partikel(b.parts.Ei, { name = "Sterne", colors = { rgb(255, 240, 160), rgb(255, 190, 40) }, size = 0.35, rate = 14,
		lifetime = { 1.5, 2.5 }, speed = { 0.5, 1.5 }, light = 1, spread = 180 })
	Bau.partikel(b.parts.Sockel, { name = "Goldregen", colors = { rgb(255, 250, 200), rgb(255, 200, 60) }, size = 0.25, rate = 20,
		lifetime = { 2, 3 }, speed = { 4, 6 }, light = 1, acc = v(0, -3, 0), spread = 20 })
	drehung(b, 1.6)
	return b
end

return { eiFladenbrot, eiGewuerz, eiGrill, eiLava, eiGold }

end)()

local alt = workspace:FindFirstChild("KebabEier")
if alt then
	alt:Destroy()
end
local alle = Instance.new("Model")
alle.Name = "KebabEier"
local x = 0
for i, bau in EIER do
	local b = bau()
	local breite = 12 * b.s
	if i > 1 then
		x += breite / 2
	end
	b.model:PivotTo(b.model:GetPivot() - Vector3.new(x, 0, 0))
	x += breite / 2 + 2
	b.model.Parent = alle
end
alle.Parent = workspace
print("KebabEier fertig")
