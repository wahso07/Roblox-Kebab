-- Asset-Bibliothek: Baeume, Blumen und Laternen aus Vorlagen (wie die
-- eingebetteten Modelle in KebabAssetOverrides > Nature / Props).
-- Die echten Meshes kann die Simulation nicht laden – getestet wird mit
-- Ersatz-Vorlagen gleicher Struktur (Platzierung, Groesse, Sicherheit, Licht).
local Sim = ...
local check = Sim.check
local SSS = Sim.getService("ServerScriptService")
local RS = Sim.getService("ReplicatedStorage")
local req = Sim.makeEnv(nil).require
local Parts = req(SSS.KebabParts)
local Assets = req(RS.KebabAssets)
local V3, CF = Sim.Vector3, Sim.CFrame
local errorsBefore = #Sim.errors

local function folder(name, parent)
	local f = Sim.Instance.new("Folder")
	f.Name = name
	f.Parent = parent
	return f
end
local existing = RS:FindFirstChild("KebabAssetOverrides")
local root = existing or folder("KebabAssetOverrides", RS)
local nature = folder("Nature", root)
local trees = folder("Trees", nature)
local flowers = folder("Flowers", nature)
local plants = folder("Plants", nature)
local props = folder("Props", root)

-- Baum-Vorlage: liegt irgendwo in der Welt, gedreht, mit einem Script darin
local treeTemplate = Sim.Instance.new("Part")
treeTemplate.Name = "Tree_T"
treeTemplate.Size = V3.new(6, 10, 5)
treeTemplate.CFrame = CF.new(500, 30, -200) * CF.Angles(0, math.rad(90), 0)
treeTemplate.Parent = trees
local evil = Sim.Instance.new("Script")
evil.Name = "Virus"
evil.Parent = treeTemplate
local flowerTemplate = Sim.Instance.new("Part")
flowerTemplate.Name = "Flower_T"
flowerTemplate.Size = V3.new(0.3, 0.4, 0.3)
flowerTemplate.Parent = flowers
local plantTemplate = Sim.Instance.new("Part")
plantTemplate.Name = "Plant_T"
plantTemplate.Size = V3.new(5, 0.8, 4.5)
plantTemplate.Parent = plants
local lamp = Sim.Instance.new("Model")
lamp.Name = "LampPost"
local pole = Sim.Instance.new("Part")
pole.Name = "LampPost"
pole.Size = V3.new(1.2, 12, 1.2)
pole.CFrame = CF.new(0, 6, 0)
pole.Parent = lamp
local head = Sim.Instance.new("Part")
head.Name = "Light"
head.Size = V3.new(1.4, 1.2, 1.4)
head.CFrame = CF.new(0, 12.4, 0)
head.Parent = lamp
local pl = Sim.Instance.new("PointLight")
pl.Parent = head
lamp.Parent = props
Assets.clearCache()

local scratch = folder("LibraryTest", Sim.Workspace)
local ground = V3.new(40, 2, 40)

-- Baum
local tree = Parts.tree(scratch, ground, 1, Sim.Random.new(7))
check(tree ~= nil and tree:GetAttribute("Library") == "Tree_T", "tree uses the library template")
local cf, size = tree:GetBoundingBox()
check(size.Y >= 16.9 and size.Y <= 24.1, "tree scaled to tree height: " .. size.Y)
local trunk
for _, d in tree:GetDescendants() do
	if d:IsA("BasePart") and d.Name == "Tree_T" then
		trunk = d
	end
end
check(trunk ~= nil and trunk.Anchored and trunk.CanCollide, "tree is anchored and solid")
local minY = trunk.Position.Y - trunk.Size.Y / 2
check(math.abs(minY - ground.Y) < 0.05, "tree stands exactly on the ground (" .. minY .. ")")
check(math.abs(trunk.Position.X - ground.X) < 0.05 and math.abs(trunk.Position.Z - ground.Z) < 0.05, "tree centered on its spot")
check(tree:FindFirstChild("Virus", true) == nil, "scripts inside library models are removed")
check(treeTemplate.Parent == trees and treeTemplate.Position.Y == 30, "template itself stays untouched")
-- Ohne Bibliothek: der eingebaute Baum (Stamm + Krone)
local treesParent = trees.Parent
trees.Parent = nil
Assets.clearCache()
local fallback = Parts.tree(scratch, ground + V3.new(30, 0, 0), 1, Sim.Random.new(7))
check(fallback:FindFirstChild("Trunk") ~= nil and fallback:GetAttribute("Library") == nil, "without library: built-in tree")
trees.Parent = treesParent
Assets.clearCache()

-- Laterne
local street = Parts.lamp(scratch, ground + V3.new(0, 0, 30), V3.new(1, 0, 0), true)
local bulb = street:FindFirstChild("Light", true)
check(street:GetAttribute("Library") == "LampPost" and bulb ~= nil and bulb:HasTag("KebabLampBulb"), "lamp from library, bulb tagged for the night")
local light = bulb and bulb:FindFirstChildWhichIsA("Light")
check(light ~= nil and light.Enabled == false and light:HasTag("KebabLampLight"), "lamp light off by day, switched by the client")
local _, lampSize = street:GetBoundingBox()
check(math.abs(lampSize.Y - 15) < 0.1, "lamp scaled to 15 studs")

-- Blumenbeet
local bed = Parts.flowerBed(scratch, CF.new(ground + V3.new(-30, 0, 0)), 10, 3, Sim.Random.new(3))
local blooms = 0
for _, d in bed:GetChildren() do
	if d:IsA("Model") and d:GetAttribute("Library") == "Flower_T" then
		blooms += 1
	end
end
check(blooms >= 3, "flower bed uses library flowers (" .. blooms .. ")")

-- aufraeumen (die Welt der anderen Tests bleibt unveraendert)
scratch:Destroy()
nature:Destroy()
props:Destroy()
if not existing then
	root:Destroy()
end
Assets.clearCache()
check(#Sim.errors == errorsBefore, "no errors in the library test")
for i = errorsBefore + 1, #Sim.errors do
	print("  library error: " .. tostring(Sim.errors[i]))
end
