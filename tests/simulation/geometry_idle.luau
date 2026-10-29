-- Stationen und Kauf-Felder duerfen nicht in Gebaeuden stecken.
-- Erwartet: Alice hat alles gekauft (Sim.alice, Plot 1).
local Sim = ...
local check = Sim.check
local SSS = Sim.getService("ServerScriptService")
local req = Sim.makeEnv(nil).require
local Plots = req(SSS.KebabPlots)
local Data = req(SSS.KebabData)
local Earners = req(SSS.KebabEarners)
local Economy = req(SSS.KebabEconomy)
local data = Data.get(Sim.alice)
local Config = Sim.Config
local plot = Sim.Workspace.KebabPlots.Plot1
local RADIUS = 5.2 -- Feld 9,6 Studs Durchmesser + etwas Luft

-- Achsenparalleler Grundriss eines (evtl. gedrehten) Teils
local function footprint(part)
	local cf, s = part.CFrame, part.Size
	local hx = math.abs(cf.RightVector.X) * s.X / 2 + math.abs(cf.UpVector.X) * s.Y / 2 + math.abs(cf.LookVector.X) * s.Z / 2
	local hz = math.abs(cf.RightVector.Z) * s.X / 2 + math.abs(cf.UpVector.Z) * s.Y / 2 + math.abs(cf.LookVector.Z) * s.Z / 2
	local hy = math.abs(cf.RightVector.Y) * s.X / 2 + math.abs(cf.UpVector.Y) * s.Y / 2 + math.abs(cf.LookVector.Y) * s.Z / 2
	local p = cf.Position
	return p.X - hx, p.X + hx, p.Z - hz, p.Z + hz, p.Y - hy, p.Y + hy
end
local function blockers(position, groups, root)
	local hits = {}
	for _, model in (root or plot.Buildings):GetChildren() do
		if groups == nil or groups[model.Name] then
			for _, d in model:GetDescendants() do
				if Sim.isA(d.ClassName, "BasePart") and d.CanCollide and d.Transparency < 0.9 then
					local x0, x1, z0, z1, y0, y1 = footprint(d)
					local cx = math.clamp(position.X, x0, x1)
					local cz = math.clamp(position.Z, z0, z1)
					local dx, dz = position.X - cx, position.Z - cz
					if dx * dx + dz * dz < RADIUS * RADIUS and y1 > position.Y + 0.8 and y0 < position.Y + 6 then
						table.insert(hits, model.Name .. "/" .. d.Name)
					end
				end
			end
		end
	end
	return hits
end
for _, earner in Config.Earners do
	local position = Plots.stationWorldPosition(1, earner.id)
	local hits = blockers(position, nil)
	check(#hits == 0, "station " .. earner.id .. " is free: " .. table.concat(hits, ", ", 1, math.min(#hits, 4)))
end
-- Felder: frei von allem, was zu ihrer Zeit schon gebaut ist -> jede Ausbaustufe
-- nachstellen (die ersten i-1 Kaeufe besitzen) und das i-te Feld pruefen. Die
-- Zwischenstaende werden ausserhalb der Welt gebaut (kein Client sieht sie).
local Structures = req(SSS.KebabStructures)
local frame = Plots.getFrame(1)
local itemsByGroup = {}
for _, item in Config.Items do
	if item.group then
		itemsByGroup[item.group] = itemsByGroup[item.group] or {}
		table.insert(itemsByGroup[item.group], item.id)
	end
end
local staging = Sim.Instance.new("Folder")
for i, id in Config.PurchaseOrder do
	local owned = {}
	for j = 1, i - 1 do
		owned[Config.PurchaseOrder[j]] = true
	end
	staging:ClearAllChildren()
	local ctx = { owned = owned, stats = Config.computeStats(owned, {}, {}), passes = {}, ownerName = "Test", plotIndex = 1 }
	for group in Structures.Builders do
		Structures.rebuildGroup(staging, frame, group, ctx, itemsByGroup[group] or {})
	end
	local position = Plots.padWorldPosition(1, id)
	check(position ~= nil, "pad position for " .. id)
	if position then
		local hits = blockers(position, nil, staging)
		check(#hits == 0, "pad " .. id .. " is free: " .. table.concat(hits, ", ", 1, math.min(#hits, 4)))
		-- nicht auf einer Station
		for _, earner in Config.Earners do
			local st = Plots.stationWorldPosition(1, earner.id)
			local d = Sim.Vector3.new(st.X - position.X, 0, st.Z - position.Z).Magnitude
			check(d > 10, "pad " .. id .. " keeps distance to station " .. earner.id .. " (" .. math.floor(d) .. ")")
		end
	end
end
staging:Destroy()

-- Felder untereinander
for i, a in Config.PurchaseOrder do
	for j = i + 1, math.min(i + Config.VisiblePads, #Config.PurchaseOrder) do
		local b = Config.PurchaseOrder[j]
		local pa, pb = Plots.padWorldPosition(1, a), Plots.padWorldPosition(1, b)
		check((pa - pb).Magnitude > 10, "pads " .. a .. " and " .. b .. " do not touch")
	end
end

-- Echte Eingaenge: von 3 Studs draussen bis 6 Studs drinnen ist der Weg frei
-- (keine kollidierenden Teile in Kopf-/Koerperhoehe), bei voll ausgebautem Grundstueck
local entrances = {}
for _, d in plot:GetDescendants() do
	if d:HasTag("KebabEntrance") then
		table.insert(entrances, d)
	end
end
check(#entrances >= 14, "buildings have walk-in entrances: " .. #entrances)
local solids = {}
for _, d in plot:GetDescendants() do
	if Sim.isA(d.ClassName, "BasePart") and d.CanCollide then
		local model = d:FindFirstAncestorOfClass("Model")
		if not (model and model:FindFirstChildOfClass("Humanoid")) then
			table.insert(solids, d)
		end
	end
end
local function inside(part, p)
	local lp = part.CFrame:PointToObjectSpace(p)
	local h = part.Size / 2
	return math.abs(lp.X) < h.X and math.abs(lp.Y) < h.Y and math.abs(lp.Z) < h.Z
end
for _, marker in entrances do
	local out = marker:GetAttribute("Outward")
	local width = marker:GetAttribute("Width") or 4
	local side = Sim.Vector3.new(-out.Z, 0, out.X)
	local base = marker.Position - Sim.Vector3.new(0, 0.1, 0)
	local near = {}
	for _, part in solids do
		if (part.Position - base).Magnitude < 12 + part.Size.Magnitude / 2 then
			table.insert(near, part)
		end
	end
	local blocked = {}
	for depth = -6, 3, 0.5 do
		for lateral = -(width / 2 - 0.9), width / 2 - 0.9, 0.8 do
			for _, height in { 1.2, 2.5, 4, 5.2 } do
				local p = base + out * depth + side * lateral + Sim.Vector3.new(0, height, 0)
				for _, part in near do
					if inside(part, p) then
						blocked[part.Parent.Name .. "/" .. part.Name] = true
					end
				end
			end
		end
	end
	local list = {}
	for name in blocked do
		table.insert(list, name)
	end
	check(#list == 0, "entrance of " .. marker.Parent.Name .. " is walkable: " .. table.concat(list, ", "))
end
