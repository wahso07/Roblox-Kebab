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
