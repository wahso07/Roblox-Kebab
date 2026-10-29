-- Nur fuer Bilder: Grundstueck mit den ersten Geschaeften, Stationen und Kauf-Feldern
local Sim = ...
__load(HERE .. "boot.luau", nil)(Sim)
__load(HERE .. "player.luau", nil)(Sim)
local SSS = Sim.getService("ServerScriptService")
local req = Sim.makeEnv(nil).require
local Data = req(SSS.KebabData)
local Economy = req(SSS.KebabEconomy)
local Earners = req(SSS.KebabEarners)
local Config = Sim.Config
local alice = Sim.alice
local data = Data.get(alice)
for i = 1, 15 do
	local id = Config.PurchaseOrder[i]
	if not data.Owned[id] then
		data.Money = Config.ItemsById[id].price
		Economy.purchaseItem(alice, id, "pad")
		Sim.advance(0.4)
	end
end
data.Money = 1e9
Earners.buyLevels(alice, "stand", 40)
Earners.buyLevels(alice, "terrace", 20)
Earners.buyLevels(alice, "kitchen", 8)
data.Money = 2e6
Sim.advance(8)
local plot = Sim.Workspace.KebabPlots.Plot1
for _, st in plot.Stations:GetChildren() do
	print("station", st.Name, st.Base.Position)
end
for _, pad in plot.Pads:GetChildren() do
	print("pad", pad.Name, pad.Base.Position)
end
alice.Character:PivotTo(Sim.CFrame.new(plot.Stations.Station_stand.Base.Position + Sim.Vector3.new(6, 3, 6)))
Sim.advance(1)
Sim.exportName = "scene_idle.json"
__load(HERE .. "export.luau", nil)(Sim)
