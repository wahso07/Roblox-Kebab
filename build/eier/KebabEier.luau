--[[
	KebabEier – baut die 5 Ei-Modelle direkt in Roblox Studio (gleiche Eier wie KebabEier.rbxmx)
	Benutzung: Ansicht > Befehlsleiste öffnen, diesen ganzen Code einfügen, Enter drücken.
	Danach liegt im Workspace das Modell "KebabEier". Es bleibt KEIN Script im Spiel zurück.
]]

local SOCKEL_H = 1
local A_R = 2.5
local A_C = SOCKEL_H - 0.05 + A_R
local B_RX, B_RY = 2.2, 3.2
local B_C = A_C + 0.7
local EI_UNTEN, EI_OBEN = A_C - A_R, B_C + B_RY
local NAHT_Y = A_C + 1.25
local SENKRECHT = CFrame.Angles(0, 0, math.pi / 2) -- Zylinderachse zeigt nach oben
local TAU = 2 * math.pi
local rgb = Color3.fromRGB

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
		local p = Vector3.new(ra * c, y, ra * s)
		return p, Vector3.new(p.X, y - A_C, p.Z).Unit
	end
	local p = Vector3.new(rb * c, y, rb * s)
	return p, Vector3.new(p.X / B_RX ^ 2, (y - B_C) / B_RY ^ 2, p.Z / B_RX ^ 2).Unit
end

local function rotFrom(pos, up, forward)
	up = up.Unit
	if not forward then
		forward = if math.abs(up.Y) < 0.95 then Vector3.yAxis else Vector3.xAxis
	end
	local fwd = (forward - up * forward:Dot(up)).Unit
	local right = up:Cross(fwd).Unit
	return CFrame.fromMatrix(pos, right, up, right:Cross(up))
end

-- ---------------------------------------------------------------- Bausteine

local function newEgg(name, title, seed)
	local model = Instance.new("Model")
	model.Name = name
	return { model = model, title = title, rng = Random.new(seed), parts = {} }
end

local function P(e, name, size, cf, color, mat, o)
	o = o or {}
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CanCollide = o.collide or false
	p.Shape = Enum.PartType[o.shape or "Block"]
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = Enum.Material[mat or "SmoothPlastic"]
	p.Reflectance = o.refl or 0
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	if o.ell then
		local m = Instance.new("SpecialMesh")
		m.Name = "Form"
		m.MeshType = Enum.MeshType.Sphere
		m.Parent = p
	end
	p.Parent = e.model
	e.parts[name] = e.parts[name] or p
	return p
end

local function shell(e, color, mat, refl)
	P(e, "Ei", Vector3.one * 2 * A_R, CFrame.new(0, A_C, 0), color, mat, { ell = true, refl = refl, collide = true })
	P(e, "EiOben", Vector3.new(2 * B_RX, 2 * B_RY, 2 * B_RX), CFrame.new(0, B_C, 0), color, mat,
		{ ell = true, refl = refl, collide = true })
end

local function band(e, name, y, h, color, mat, over, refl)
	local d = 2 * (math.max(radius(y - h / 2), radius(y + h / 2)) + (over or 0.08))
	return P(e, name, Vector3.new(h, d, d), CFrame.new(0, y, 0) * SENKRECHT, color, mat,
		{ shape = "Cylinder", refl = refl })
end

local function patch(e, name, y, th, w, l, thick, color, mat, o)
	o = o or {}
	local p, n = surface(y, th)
	return P(e, name, Vector3.new(w, thick, l), rotFrom(p + n * (o.lift or 0), n, o.forward), color, mat,
		{ ell = o.ell ~= false })
end

local function sockel(e, color, mat, rand, randMat)
	P(e, "Sockel", Vector3.new(SOCKEL_H, 7, 7), CFrame.new(0, SOCKEL_H / 2, 0) * SENKRECHT, color, mat,
		{ shape = "Cylinder", collide = true })
	if rand then
		P(e, "SockelRand", Vector3.new(0.3, 7.4, 7.4), CFrame.new(0, SOCKEL_H - 0.12, 0) * SENKRECHT, rand,
			randMat or mat, { shape = "Cylinder" })
	end
end

local function label(e, color)
	local gui = Instance.new("BillboardGui")
	gui.Name = "Namensschild"
	gui.Size = UDim2.fromOffset(220, 50)
	gui.StudsOffset = Vector3.new(0, B_RY + 1.6, 0)
	gui.MaxDistance = 80
	gui.LightInfluence = 0
	local t = Instance.new("TextLabel")
	t.Name = "Name"
	t.Size = UDim2.fromScale(1, 1)
	t.BackgroundTransparency = 1
	t.TextScaled = true
	t.Font = Enum.Font.SourceSansBold
	t.Text = e.title
	t.TextColor3 = color
	t.TextStrokeTransparency = 0.2
	t.Parent = gui
	gui.Parent = e.parts.EiOben
end

local function light(part, color, brightness, range)
	local l = Instance.new("PointLight")
	l.Name = "Leuchten"
	l.Color, l.Brightness, l.Range = color, brightness, range
	l.Parent = part
end

local function fire(part, color, color2, size, heat)
	local f = Instance.new("Fire")
	f.Name = "Feuer"
	f.Color, f.SecondaryColor, f.Size, f.Heat = color, color2, size, heat
	f.Parent = part
end

local function particles(part, d)
	local pe = Instance.new("ParticleEmitter")
	pe.Name = "Partikel"
	pe.Color = ColorSequence.new(d.colors[1], d.colors[2])
	pe.Size = NumberSequence.new(d.size, d.size * (if d.fade then 2.5 else 0.3))
	pe.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.2), NumberSequenceKeypoint.new(0.7, 0.4), NumberSequenceKeypoint.new(1, 1),
	})
	pe.Lifetime = NumberRange.new(d.lifetime[1], d.lifetime[2])
	pe.Rate = d.rate
	pe.Speed = NumberRange.new(d.speed[1], d.speed[2])
	pe.SpreadAngle = Vector2.new(35, 35)
	pe.LightEmission = d.light
	pe.Texture = if d.star then "rbxasset://textures/particles/sparkles_main.dds"
		elseif d.fade then "rbxasset://textures/particles/smoke_main.dds"
		else "rbxasset://textures/particles/fire_main.dds"
	pe.Parent = part
end

local function pick(rng, list)
	return list[rng:NextInteger(1, #list)]
end

-- ---------------------------------------------------------------- Die fünf Eier

local function eiFladenbrot()
	local e = newEgg("Ei1_Fladenbrot", "Fladenbrot-Ei", 1)
	local r = e.rng
	sockel(e, rgb(150, 100, 60), "Wood", rgb(120, 78, 45), "Wood")
	shell(e, rgb(226, 186, 122))
	band(e, "Band", NAHT_Y, 0.35, rgb(160, 104, 52))
	for _ = 1, 16 do -- geröstete Stellen
		local y, th, s = r:NextNumber(EI_UNTEN + 0.8, EI_OBEN - 0.9), r:NextNumber(0, TAU), r:NextNumber(0.6, 1.2)
		patch(e, "Roestfleck", y, th, s, s * r:NextNumber(0.7, 1.3), 0.12, rgb(176, 116, 60))
	end
	for _ = 1, 36 do -- Sesam
		local y, th = r:NextNumber(NAHT_Y + 0.3, EI_OBEN - 0.35), r:NextNumber(0, TAU)
		patch(e, "Sesam", y, th, 0.17, 0.3, 0.14, rgb(246, 236, 206), nil,
			{ forward = Vector3.new(math.cos(th * 3), 1, 0) })
	end
	label(e, rgb(255, 240, 210))
	return e
end

local function eiGewuerz()
	local e = newEgg("Ei2_Gewuerz", "Gewürz-Ei", 2)
	local r = e.rng
	sockel(e, rgb(178, 92, 52), "Concrete", rgb(120, 50, 30), "Concrete")
	shell(e, rgb(205, 48, 32))
	e.parts.EiOben.Color = rgb(236, 150, 36) -- Oberteil in Curry-Gelb
	band(e, "BandCurry", NAHT_Y, 0.45, rgb(150, 30, 22))
	band(e, "BandKraeuter", A_C - 0.9, 0.3, rgb(84, 150, 52))
	for i = 0, 11 do -- Rauten unter dem Band
		local th = i / 12 * TAU
		patch(e, "Raute", NAHT_Y - 0.75, th, 0.5, 0.5, 0.1, rgb(240, 180, 50), nil,
			{ ell = false, forward = Vector3.new(math.cos(th + math.pi / 4), 0, math.sin(th + math.pi / 4)) })
	end
	for _ = 1, 46 do -- Chiliflocken und Pfeffer
		local y = r:NextNumber(EI_UNTEN + 0.6, EI_OBEN - 0.6)
		if math.abs(y - NAHT_Y) >= 0.5 and math.abs(y - (A_C - 0.9)) >= 0.35 then
			local th = r:NextNumber(0, TAU)
			local col = pick(r, { rgb(120, 18, 14), rgb(40, 30, 28), rgb(250, 120, 40) })
			local s = r:NextNumber(0.18, 0.34)
			patch(e, "Flocke", y, th, s, s * 1.4, 0.1, col, nil,
				{ ell = false, forward = Vector3.new(r:NextNumber(-1, 1), 1, r:NextNumber(-1, 1)) })
		end
	end
	for _ = 1, 9 do -- Pfefferkörner oben
		local th, y = r:NextNumber(0, TAU), EI_OBEN - r:NextNumber(0.05, 0.4)
		patch(e, "Pfefferkorn", y, th, 0.34, 0.34, 0.34, rgb(52, 36, 30), nil, { lift = 0.08 })
	end
	particles(e.parts.Ei, { colors = { rgb(255, 120, 40), rgb(200, 40, 20) }, size = 0.18, rate = 6,
		lifetime = { 1.5, 2.5 }, speed = { 1, 2 }, light = 0.3 })
	label(e, rgb(255, 220, 120))
	return e
end

local function eiGrill()
	local e = newEgg("Ei3_Grill", "Grill-Ei", 3)
	local r = e.rng
	sockel(e, rgb(46, 46, 50), "Metal", rgb(90, 90, 96), "Metal")
	shell(e, rgb(48, 44, 42), "Slate")
	band(e, "Grillrost", NAHT_Y, 0.4, rgb(95, 95, 100), "Metal", nil, 0.15)
	for _, y in { A_C - 1.3, A_C - 0.2, NAHT_Y + 1.0, NAHT_Y + 2.0 } do
		band(e, "Glutstreifen", y, 0.16, rgb(255, 120, 30), "Neon", 0.03)
	end
	for i = 0, 7 do -- Grillstäbe
		local th = i / 8 * TAU
		for _, y in { A_C - 0.75, NAHT_Y + 0.5, NAHT_Y + 1.5 } do
			patch(e, "Rostbalken", y, th, 0.22, 0.75, 0.16, rgb(70, 70, 74), "Metal",
				{ ell = false, forward = Vector3.yAxis })
		end
	end
	for i = 0, 17 do -- glühende Kohlen
		local th = i / 18 * TAU + r:NextNumber(-0.1, 0.1)
		local rr, s = r:NextNumber(2.6, 3.2), r:NextNumber(0.5, 0.8)
		local col = pick(r, { rgb(255, 90, 20), rgb(230, 50, 15), rgb(60, 40, 35) })
		P(e, "Kohle", Vector3.new(s, s * 0.7, s), CFrame.new(rr * math.cos(th), SOCKEL_H + 0.2, rr * math.sin(th)),
			col, if col.B * 255 < 30 then "Neon" else "Slate", { ell = true })
	end
	light(e.parts.Ei, rgb(255, 140, 60), 2, 14)
	particles(e.parts.Ei, { colors = { rgb(90, 90, 90), rgb(40, 40, 40) }, size = 0.9, rate = 5,
		lifetime = { 2, 3 }, speed = { 1.5, 2.5 }, light = 0, fade = true })
	fire(e.parts.Sockel, rgb(255, 130, 40), rgb(255, 60, 10), 3, 5)
	label(e, rgb(255, 170, 90))
	return e
end

local function eiLava()
	local e = newEgg("Ei4_Lava", "Lava-Ei", 4)
	local r = e.rng
	sockel(e, rgb(40, 34, 34), "Slate", rgb(255, 80, 10), "Neon")
	shell(e, rgb(32, 26, 30), "Slate")
	band(e, "Glutband", NAHT_Y, 0.28, rgb(255, 90, 20), "Neon", 0.04)
	local function riss(y, th, schritte, breite) -- verzweigte Lava-Risse
		local dy, dth = r:NextNumber(0.25, 0.45), r:NextNumber(-0.25, 0.25)
		for i = 1, schritte do
			local y2 = y + dy
			local th2 = th + dth / math.max(radius(y), 0.6) * 1.6
			if not (EI_UNTEN + 0.4 < y2 and y2 < EI_OBEN - 0.3) then
				break
			end
			local p1 = surface(y, th)
			local p2, n = surface(y2, th2)
			local col = if r:NextNumber() < 0.7 then rgb(255, 110, 20) else rgb(255, 200, 60)
			P(e, "Riss", Vector3.new(breite, 0.16, (p2 - p1).Magnitude + 0.08), rotFrom((p1 + p2) / 2, n, p2 - p1),
				col, "Neon")
			if breite > 0.12 and r:NextNumber() < 0.3 then
				riss(y2, th2, schritte - i, breite * 0.7)
			end
			y, th = y2, th2
			dy = math.clamp(dy + r:NextNumber(-0.15, 0.15), -0.45, 0.5)
			dth += r:NextNumber(-0.35, 0.35)
		end
	end
	for i = 0, 6 do
		riss(r:NextNumber(EI_UNTEN + 0.6, A_C), i / 7 * TAU, 12, 0.22)
	end
	P(e, "Lavasee", Vector3.new(0.12, 6, 6), CFrame.new(0, SOCKEL_H + 0.02, 0) * SENKRECHT, rgb(255, 70, 10), "Neon",
		{ shape = "Cylinder" })
	light(e.parts.Ei, rgb(255, 90, 30), 3, 18)
	particles(e.parts.Ei, { colors = { rgb(255, 200, 60), rgb(255, 60, 10) }, size = 0.22, rate = 18,
		lifetime = { 1, 2 }, speed = { 2, 4 }, light = 1 })
	fire(e.parts.Sockel, rgb(255, 90, 20), rgb(180, 20, 0), 6, 8)
	label(e, rgb(255, 120, 50))
	return e
end

local function eiGold()
	local e = newEgg("Ei5_GoldenesDoener", "Goldenes Döner-Ei", 5)
	local gold = rgb(255, 196, 52)
	sockel(e, rgb(236, 232, 224), "Marble", gold, "Foil")
	P(e, "Goldring", Vector3.new(0.18, 7.8, 7.8), CFrame.new(0, 0.5, 0) * SENKRECHT, rgb(255, 210, 80), "Neon",
		{ shape = "Cylinder" })
	shell(e, gold, "Foil", 0.25)
	band(e, "Samtband", NAHT_Y, 0.55, rgb(165, 18, 32), "Fabric", 0.1)
	band(e, "Goldkante", NAHT_Y + 0.33, 0.1, gold, "Foil", 0.13, 0.3)
	band(e, "Goldkante", NAHT_Y - 0.33, 0.1, gold, "Foil", 0.13, 0.3)
	band(e, "Zierband", A_C - 1.1, 0.18, rgb(255, 230, 140), "Foil", 0.06, 0.3)
	local farben = { rgb(40, 210, 255), rgb(180, 60, 255), rgb(60, 230, 110), rgb(255, 60, 90) }
	for i = 0, 7 do -- Edelsteine im Samtband
		local th = i / 8 * TAU
		patch(e, "Edelstein", NAHT_Y, th, 0.42, 0.42, 0.42, farben[i % 4 + 1], "Glass",
			{ ell = false, lift = 0.18, forward = Vector3.new(math.cos(th + 1), 1, 0) })
	end
	for ring, y in { A_C - 0.4, NAHT_Y + 1.1, NAHT_Y + 2.0 } do -- Goldnieten
		local n = if ring < 3 then 14 else 10
		for i = 0, n - 1 do
			patch(e, "Niete", y, (i + 0.5 * (ring - 1)) / n * TAU, 0.24, 0.24, 0.2, rgb(255, 236, 160), "Foil")
		end
	end
	local ky = EI_OBEN - 0.45 -- Krone
	local kr = radius(ky) + 0.12
	P(e, "Kronenreif", Vector3.new(0.5, 2 * kr, 2 * kr), CFrame.new(0, ky, 0) * SENKRECHT, gold, "Foil",
		{ shape = "Cylinder", refl = 0.3 })
	for i = 0, 5 do
		local th = i / 6 * TAU
		local x, z = kr * math.cos(th), kr * math.sin(th)
		P(e, "Zacke", Vector3.new(0.3, 0.75, 0.3),
			rotFrom(Vector3.new(x * 0.92, ky + 0.55, z * 0.92), Vector3.new(-x * 0.25, 1, -z * 0.25)), gold, "Foil",
			{ refl = 0.3 })
		P(e, "Perle", Vector3.one * 0.3, CFrame.new(x * 0.86, ky + 0.98, z * 0.86), rgb(250, 250, 255),
			"SmoothPlastic", { shape = "Ball" })
	end
	P(e, "Kronjuwel", Vector3.one * 0.7, CFrame.new(0, EI_OBEN + 0.22, 0), rgb(220, 20, 40), "Glass",
		{ shape = "Ball", refl = 0.2 })
	light(e.parts.Ei, rgb(255, 210, 110), 3, 20)
	local sp = Instance.new("Sparkles")
	sp.Name = "Glitzer"
	sp.SparkleColor = rgb(255, 230, 120)
	sp.Parent = e.parts.Ei
	particles(e.parts.Ei, { colors = { rgb(255, 240, 160), rgb(255, 190, 40) }, size = 0.3, rate = 10,
		lifetime = { 1.5, 2.5 }, speed = { 0.5, 1.2 }, light = 1, star = true })
	label(e, rgb(255, 215, 80))
	return e
end

-- ---------------------------------------------------------------- Alles in den Workspace

local alt = workspace:FindFirstChild("KebabEier")
if alt then
	alt:Destroy()
end
local alle = Instance.new("Model")
alle.Name = "KebabEier"
for i, bau in { eiFladenbrot, eiGewuerz, eiGrill, eiLava, eiGold } do
	local e = bau()
	e.model.PrimaryPart = e.parts.Sockel
	e.model:PivotTo(e.model:GetPivot() + Vector3.new((i - 1) * 11 - 22, 0, 0))
	e.model.Parent = alle
end
alle.Parent = workspace
print("KebabEier fertig: 5 Eier im Workspace")
