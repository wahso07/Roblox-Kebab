-- Nur fuer Bilder: Welt bauen, dann alle 20 Pets (mit Effekt-Teilen) und 4 Eier
-- auf einer Schauplattform aufstellen und exportieren (gallery.json)
local Sim = ...
Sim.runScript(Sim.mainScript)
Sim.advance(2)
local RS = Sim.getService("ReplicatedStorage")
local req = Sim.makeEnv(nil).require
local PetConfig = req(RS.KebabPetConfig)
local PetModels = req(RS.KebabPetModels)
local folder = Sim.Instance.new("Folder")
folder.Name = "Gallery"
folder.Parent = Sim.Workspace
local base = Sim.Instance.new("Part")
base.Anchored = true
base.Size = Sim.Vector3.new(80, 1, 60)
base.CFrame = Sim.CFrame.new(0, 499.5, 0)
base.Color = Sim.Color3.fromRGB(60, 56, 70)
base.Parent = folder
for e, egg in PetConfig.Eggs do
	local z = -22 + (e - 1) * 14
	local eggModel = PetModels.buildEgg(egg.id, 1)
	eggModel:PivotTo(Sim.CFrame.new(-28, 500, z))
	eggModel.Parent = folder
	for i, petId in egg.pets do
		local m = PetModels.build(petId)
		m:PivotTo(Sim.CFrame.new(-18 + (i - 1) * 9, 500, z))
		m.Parent = folder
	end
end
Sim.exportName = "gallery.json"
__load(HERE .. "export.luau", nil)(Sim)
