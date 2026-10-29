-- Prüft build/eier/KebabEier.luau (Befehlsleisten-Code für die 5 Eier) in der Simulation
local Sim = __load(HERE .. "mock.luau", nil)()
__load(HERE .. "services.luau", nil)(Sim)
local ws = Sim.getService("Workspace")
local s = Sim.createScript("Script", "KebabEier", Sim.getService("ServerScriptService"), HERE .. "../../build/eier/KebabEier.luau")
Sim.runScript(s)
Sim.advance(1)
local fails = 0
local function check(c, m) if not c then fails += 1; print("[FAIL] " .. m) end end
local alle = ws:FindFirstChild("KebabEier")
check(alle ~= nil, "Modell KebabEier fehlt")
check(#alle:GetChildren() == 5, "nicht 5 Eier")
for _, ei in alle:GetChildren() do
	local n, effekte = 0, 0
	for _, d in ei:GetDescendants() do
		if d:IsA("BasePart") then
			n += 1
			local p = d.Position
			check(p.X == p.X and p.Y == p.Y and p.Z == p.Z, "NaN in " .. d:GetFullName())
			check(d.Anchored, "nicht verankert: " .. d:GetFullName())
		elseif d:IsA("ParticleEmitter") or d:IsA("Fire") or d:IsA("PointLight") or d:IsA("Sparkles") then
			effekte += 1
		end
	end
	local unten, oben = ei:FindFirstChild("Ei"), ei:FindFirstChild("EiOben")
	check(math.abs(unten.Position.Y - 3.45) < 0.01 and oben.Position.Y > unten.Position.Y + 0.5, "Ei liegt falsch: " .. ei.Name)
	check(math.abs(oben.Position.X - unten.Position.X) < 0.01, "Ei gekippt: " .. ei.Name)
	check(ei.PrimaryPart ~= nil and ei.PrimaryPart.Name == "Sockel", "PrimaryPart fehlt: " .. ei.Name)
	check(ei:FindFirstChild("Namensschild", true) ~= nil, "Namensschild fehlt: " .. ei.Name)
	print(string.format("%-20s %3d Teile, %d Effekte, Sockel bei %s", ei.Name, n, effekte, tostring(ei.PrimaryPart.Position)))
end
for _, e in Sim.errors do print("[ERROR] " .. tostring(e)) end
for _, p in Sim.prints do print("script: " .. p) end
print(string.format("== %d Fehler, %d sim errors", fails, #Sim.errors))
return fails + #Sim.errors
