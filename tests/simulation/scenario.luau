local Sim = ...
local check = Sim.check
-- Studio-Standardobjekte wie in einer neuen Baseplate-Vorlage
local bp = Sim.Instance.new("Part"); bp.Name = "Baseplate"; bp.Size = Sim.Vector3.new(2048, 16, 2048); bp.Anchored = true; bp.Parent = Sim.Workspace
local sp0 = Sim.Instance.new("SpawnLocation"); sp0.Name = "SpawnLocation"; sp0.Parent = Sim.Workspace
local co = Sim.runScript(Sim.mainScript)
Sim.advance(2)
local ws = Sim.Workspace
check(ws:FindFirstChild("KebabWorld") ~= nil, "KebabWorld exists")
check(ws:FindFirstChild("KebabPlots") ~= nil, "KebabPlots exists")
check(ws:FindFirstChild("Baseplate") == nil, "default baseplate removed")
check(sp0.Enabled == false, "default spawn disabled")
Sim.advance(30)
local count = 0
for inst in Sim.allInstances do if Sim.isA(inst.ClassName, "BasePart") and inst:IsDescendantOf(ws) then count += 1 end end
print("parts in workspace:", count, "terrain balls:", #Sim.terrain.balls, "blocks:", #Sim.terrain.blocks)
check(ws.KebabWorld:GetAttribute("MountainsReady") == true, "mountains ready")
__load(HERE .. "geometry.luau", nil)(Sim)
__load(HERE .. "player.luau", nil)(Sim)
__load(HERE .. "idle.luau", nil)(Sim)
__load(HERE .. "uitest.luau", nil)(Sim)
__load(HERE .. "features.luau", nil)(Sim)
__load(HERE .. "eggs.luau", nil)(Sim)
__load(HERE .. "pets2.luau", nil)(Sim)
__load(HERE .. "library.luau", nil)(Sim)
__load(HERE .. "ownpets.luau", nil)(Sim)
__load(HERE .. "progress.luau", nil)(Sim)
__load(HERE .. "anim.luau", nil)(Sim)
__load(HERE .. "everything.luau", nil)(Sim)
__load(HERE .. "features2.luau", nil)(Sim)
__load(HERE .. "anim2.luau", nil)(Sim)
__load(HERE .. "attachments.luau", nil)(Sim)
__load(HERE .. "uitest.luau", nil)(Sim)
__load(HERE .. "export.luau", nil)(Sim)
__load(HERE .. "multi.luau", nil)(Sim)
