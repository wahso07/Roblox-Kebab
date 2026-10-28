local Sim = ...
local out = {}
local ws = Sim.Workspace
for _, x in ws:GetDescendants() do
	-- sichtbare Transparenz = Transparency kombiniert mit dem lokalen LocalTransparencyModifier
	local visibleT = Sim.isA(x.ClassName, "BasePart") and x.ClassName ~= "Terrain" and (1 - (1 - x.Transparency) * (1 - x.LocalTransparencyModifier)) or 1
	if visibleT < 0.99 then
		local c = x.CFrame
		local shape = x.ClassName == "WedgePart" and "Wedge" or ((x.ClassName == "Part" or x.ClassName == "SpawnLocation" or x.ClassName == "Seat") and x.Shape and x.Shape.Name or "Block")
		-- SpecialMesh "Sphere" (Ei-Schalen) -> Ellipsoid
		local mesh = x:FindFirstChildOfClass("SpecialMesh")
		if mesh and mesh.MeshType == Sim.Enum.MeshType.Sphere then
			shape = "Ellipsoid"
		end
		local col = x.Color
		local mat = x.Material and x.Material.Name or "Plastic"
		table.insert(out, string.format('[%q,%.2f,%.2f,%.2f,%.3f,%.3f,%.3f,%.4f,%.4f,%.4f,%.4f,%.4f,%.4f,%.4f,%.4f,%.4f,%.3f,%.3f,%.3f,%.2f,%q]',
			shape, x.Size.X, x.Size.Y, x.Size.Z, c.x, c.y, c.z, c.r00, c.r01, c.r02, c.r10, c.r11, c.r12, c.r20, c.r21, c.r22, col.R, col.G, col.B, visibleT, mat))
	end
end
local balls = {}
for _, b in Sim.terrain.balls do
	table.insert(balls, string.format("[%.1f,%.1f,%.1f,%.1f,%q]", b.center.X, b.center.Y, b.center.Z, b.radius, b.material))
end
local blocks = {}
for _, b in Sim.terrain.blocks do
	local c = b.cframe
	table.insert(blocks, string.format("[%.1f,%.1f,%.1f,%.4f,%.4f,%.1f,%.1f,%.1f]", c.x, c.y, c.z, c.r00, c.r20, b.size.X, b.size.Y, b.size.Z))
end
__write(HERE .. (Sim.exportName or "scene.json"), '{"parts":[' .. table.concat(out, ",") .. '],"balls":[' .. table.concat(balls, ",") .. '],"carves":[' .. table.concat(blocks, ",") .. ']}')
print("exported parts", #out)
