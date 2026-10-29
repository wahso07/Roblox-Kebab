local Sim = ...
local check = Sim.check
local ws = Sim.Workspace
local V3 = Sim.Vector3
local function parts(root)
	local out = {}
	for _, x in root:GetDescendants() do
		if Sim.isA(x.ClassName, "BasePart") then table.insert(out, x) end
	end
	return out
end
-- 1) keine Part-Groesse > 2048, alles verankert
for _, p in parts(ws.KebabWorld) do
	local s = p.Size
	check(s.X <= 2048 and s.Y <= 2048 and s.Z <= 2048, "part too big " .. p:GetFullName())
	check(p.Anchored, "unanchored world part " .. p:GetFullName())
end
-- 2) Torschilder zeigen zur Strasse, liegen zwischen den Pfosten
for i = 1, 4 do
	local plot = ws.KebabPlots["Plot" .. i]
	local gate = plot.Base.Gate
	local sign = gate.GateSign
	local pos = sign.Position
	local toRoad = V3.new(0, 0, -math.sign(pos.Z))
	check(sign.CFrame.LookVector:Dot(toRoad) > 0.99, "gate sign " .. i .. " faces road")
	check(sign.SignGui.Face.Name == "Front", "sign face front")
	-- Pfosten
	for _, pillar in gate:GetChildren() do
		if pillar.Name == "Pillar" then
			local dx = math.abs(pillar.Position.X - pos.X)
			check(dx - pillar.Size.X / 2 >= sign.Size.X / 2 - 0.01, "sign not inside pillar " .. i)
		end
	end
	-- Owner sign faces into plot
	check(gate.OwnerSign.CFrame.LookVector:Dot(-toRoad) > 0.99, "owner sign faces plot " .. i)
	-- Kein Zaunteil in der Toroeffnung (lokal |x|<30 nahe z=0)
	local frame = sign.CFrame -- gleiche Rotation wie Grundstueck
	local origin = Sim.CFrame.new(pos.X, 0, (math.abs(pos.Z) - 3.1 + 3.1) * math.sign(pos.Z))
	for _, f in parts(plot.Base.Fence) do
		local lp = (Sim.CFrame.new(pos.X, 0, math.sign(pos.Z) * 70)):PointToObjectSpace(f.Position)
		check(not (math.abs(lp.X) < 30 and math.abs(lp.Z) < 3), "fence blocks gate " .. i .. " " .. f.Name)
	end
	-- Einfahrt reicht bis zur Fahrbahn und ins Grundstueck
	local drive = plot.Base.Driveway
	local zs = { drive.Position.Z - drive.Size.Z / 2, drive.Position.Z + drive.Size.Z / 2 }
	local near = math.min(math.abs(zs[1]), math.abs(zs[2]))
	local far = math.max(math.abs(zs[1]), math.abs(zs[2]))
	check(math.abs(near - 24) < 0.5, "driveway reaches road edge " .. i .. " near=" .. near)
	check(far > 70 + 400, "driveway reaches deep into plot " .. i)
end
-- 3) Baenke an der Hauptstrasse schauen zur Fahrbahn
local benches = 0
for _, m in ws.KebabWorld.StreetDecor:GetChildren() do
	if m.Name == "ParkBench" then
		local seat = m.Seat
		local p = seat.Position
		local toRoad
		if math.abs(p.Z) < 45 and math.abs(p.X) > 45 then
			toRoad = V3.new(0, 0, -math.sign(p.Z))
		else
			toRoad = V3.new(-math.sign(p.X), 0, 0)
		end
		check(seat.CFrame.LookVector:Dot(toRoad) > 0.99, "bench faces road at " .. tostring(p))
		local back = m.Backrest.Position
		check((back - p):Dot(toRoad) < 0, "backrest away from road at " .. tostring(p))
		benches += 1
	end
end
print("benches checked:", benches)
-- 4) Baumstaemme stehen auf dem Boden
local trees = 0
for _, x in ws.KebabWorld:GetDescendants() do
	if x.Name == "Trunk" then
		local bottom = x.Position.Y - x.Size.X / 2 -- Zylinder: Size.X ist die Hoehe
		local ground = 0
		local grp = x.Parent.Parent.Name
		if grp ~= "Nature" and grp ~= "StreetDecor" then ground = 1.0 end
		check(math.abs(bottom - ground) < 0.05, "trunk bottom at ground " .. x:GetFullName() .. " y=" .. bottom)
		check(math.abs(x.CFrame.UpVector.X) > 0.99 or math.abs(x.CFrame.RightVector.Y) > 0.99, "trunk upright")
		trees += 1
	end
end
print("trees checked:", trees)
-- 5) Flimmern: gleiche Oberkante, Ueberlappung, unterschiedliches Aussehen
local slabs = {}
for _, root in { ws.KebabWorld, ws.KebabPlots } do
	for _, p in parts(root) do
		if p.ClassName == "Part" and (p.Shape == nil or p.Shape.Name == "Block") and p.Size.X > 6 and p.Size.Z > 6 and p.Size.Y < 4 then
			local r = p.CFrame
			if math.abs(r.UpVector.Y) > 0.999 and (math.abs(r.RightVector.X) > 0.999 or math.abs(r.RightVector.Z) > 0.999) then
				local sx = math.abs(r.RightVector.X) > 0.5 and p.Size.X or p.Size.Z
				local sz = math.abs(r.RightVector.X) > 0.5 and p.Size.Z or p.Size.X
				table.insert(slabs, { p = p, top = p.Position.Y + p.Size.Y / 2, x1 = p.Position.X - sx / 2, x2 = p.Position.X + sx / 2, z1 = p.Position.Z - sz / 2, z2 = p.Position.Z + sz / 2 })
			end
		end
	end
end
local zf = 0
for i = 1, #slabs do
	local a = slabs[i]
	for j = i + 1, #slabs do
		local b = slabs[j]
		if math.abs(a.top - b.top) < 0.02 then
			local ox = math.min(a.x2, b.x2) - math.max(a.x1, b.x1)
			local oz = math.min(a.z2, b.z2) - math.max(a.z1, b.z1)
			if ox > 0.3 and oz > 0.3 and (a.p.Color ~= b.p.Color or a.p.Material ~= b.p.Material) then
				zf += 1
				if zf <= 10 then print("  z-fight:", a.p:GetFullName(), b.p:GetFullName(), ox, oz) end
			end
		end
	end
end
check(zf == 0, "coplanar overlapping surfaces: " .. zf)
print("slabs checked:", #slabs)
-- 6) Bergring geschlossen: jede Richtung hat einen Berg >= 60 hoch kurz hinter der Grenze
local gaps = 0
for deg = 0, 359, 2 do
	local a = math.rad(deg)
	local dir = V3.new(math.cos(a), 0, math.sin(a))
	-- Schnittpunkt mit Grenzrechteck
	local t = math.min(960 / math.max(math.abs(dir.X), 1e-6), 680 / math.max(math.abs(dir.Z), 1e-6))
	local best = 0
	for d = t, t + 500, 20 do
		local p = dir * d
		for _, ball in Sim.terrain.balls do
			local dx, dz = p.X - ball.center.X, p.Z - ball.center.Z
			local h2 = ball.radius ^ 2 - dx * dx - dz * dz
			if h2 > 0 then
				best = math.max(best, ball.center.Y + math.sqrt(h2))
			end
		end
	end
	if best < 100 then gaps += 1; print("  low mountain at", deg, best) end
end
check(gaps == 0, "mountain ring closed (gaps " .. gaps .. ")")
-- 7) Huegel/Berge nicht auf Grundstuecken oder Strassen
for _, ball in Sim.terrain.balls do
	local foot2 = ball.radius ^ 2 - ball.center.Y ^ 2
	if foot2 > 0 and ball.material ~= "Snow" then
		local foot = math.sqrt(foot2)
		local c = ball.center
		for i = 1, 4 do
			local px = (i % 2 == 0) and 560 or -560
			local pz = (i <= 2) and 320 or -320
			local dx = math.max(math.abs(c.X - px) - 300, 0)
			local dz = math.max(math.abs(c.Z - pz) - 250, 0)
			check(dx * dx + dz * dz > foot * foot, "terrain ball overlaps plot " .. i .. " at " .. tostring(c))
		end
	end
end
-- Pet-Staende und Quiz-Stand: auf der Mittelinsel, ausserhalb des Brunnenbeckens,
-- ohne Ueberschneidung mit anderen festen Teilen der Insel, Spawn frei
do
	local world = ws.KebabWorld
	local plaza = world.PetPlaza
	local ISLAND, BASIN = 74, 27.5
	local function box(p)
		local cf, s = p.CFrame, p.Size
		local hx = math.abs(cf.RightVector.X) * s.X / 2 + math.abs(cf.UpVector.X) * s.Y / 2 + math.abs(cf.LookVector.X) * s.Z / 2
		local hy = math.abs(cf.RightVector.Y) * s.X / 2 + math.abs(cf.UpVector.Y) * s.Y / 2 + math.abs(cf.LookVector.Y) * s.Z / 2
		local hz = math.abs(cf.RightVector.Z) * s.X / 2 + math.abs(cf.UpVector.Z) * s.Y / 2 + math.abs(cf.LookVector.Z) * s.Z / 2
		local c = p.Position
		return c.X - hx, c.X + hx, c.Y - hy, c.Y + hy, c.Z - hz, c.Z + hz
	end
	local solid = {}
	for _, p in parts(plaza) do
		local x0, x1, _, _, z0, z1 = box(p)
		if p.Shape == Sim.Enum.PartType.Cylinder or p.Shape == Sim.Enum.PartType.Ball then
			-- runde Teile: Mittelpunktabstand + Radius
			local c = p.Position
			local r = math.sqrt(c.X * c.X + c.Z * c.Z) + math.max(p.Size.Y, p.Size.Z) / 2
			check(r < ISLAND, "plaza part leaves island: " .. p:GetFullName() .. " r=" .. math.floor(r))
		else
			for _, x in { x0, x1 } do
				for _, z in { z0, z1 } do
					local r = math.sqrt(x * x + z * z)
					check(r < ISLAND, "plaza part leaves island: " .. p:GetFullName() .. " r=" .. math.floor(r))
				end
			end
		end
		local cx, cz = (x0 + x1) / 2, (z0 + z1) / 2
		check(math.sqrt(cx * cx + cz * cz) > BASIN, "plaza part inside fountain: " .. p:GetFullName())
		if p.CanCollide then
			table.insert(solid, { p, box(p) })
		end
	end
	local overlaps = 0
	for _, other in parts(world) do
		if other.CanCollide and not other:IsDescendantOf(plaza) and other.Size.Y < 30 then
			local ox0, ox1, oy0, oy1, oz0, oz1 = box(other)
			if oy1 > 2.4 and math.sqrt(other.Position.X ^ 2 + other.Position.Z ^ 2) < ISLAND + 2 then
				for _, s in solid do
					local _, x0, x1, y0, y1, z0, z1 = table.unpack(s)
					-- grob per AABB, dann genau im Objektraum des Stand-Teils
					local hit = x0 < ox1 - 0.05 and x1 > ox0 + 0.05 and z0 < oz1 - 0.05 and z1 > oz0 + 0.05 and y0 < oy1 - 0.05 and y1 > oy0 + 0.05
					if hit then
						local lp = s[1].CFrame:PointToObjectSpace(other.Position)
						local r = math.max(ox1 - ox0, oz1 - oz0) / 2
						hit = math.abs(lp.X) < s[1].Size.X / 2 + r - 0.05 and math.abs(lp.Z) < s[1].Size.Z / 2 + r - 0.05
					end
					if hit then
						overlaps += 1
						print("  overlap: " .. s[1]:GetFullName() .. " <-> " .. other:GetFullName())
						break
					end
				end
			end
		end
	end
	check(overlaps == 0, "plaza overlaps island objects: " .. overlaps)
	-- Spawnpunkt frei
	local spawnPos = V3.new(0, 4.8, -60)
	for _, s in solid do
		local _, x0, x1, _, _, z0, z1 = table.unpack(s)
		check(not (spawnPos.X > x0 - 4 and spawnPos.X < x1 + 4 and spawnPos.Z > z0 - 4 and spawnPos.Z < z1 + 4), "plaza blocks spawn: " .. s[1]:GetFullName())
	end
end
