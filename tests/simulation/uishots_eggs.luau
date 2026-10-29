-- Bilder vom Ei-Stand: Leiste, Karte (vorher/nachher), Animation mit 3 Eiern
-- Aufruf: SCENARIO_FILE=uishots_eggs.luau node run.mjs
local Sim = ...
__load(HERE .. "boot.luau", nil)(Sim)
__load(HERE .. "player.luau", nil)(Sim)
local alice = Sim.alice
local ui = alice.PlayerGui.KebabUI
local SSS = Sim.getService("ServerScriptService")
local req = Sim.makeEnv(nil).require
local Data = req(SSS.KebabData)
local Economy = req(SSS.KebabEconomy)
local Pets = req(SSS.KebabPets)
local exportGui = __load(HERE .. "guiexport.luau", nil)(Sim)
local data = Data.get(alice)
data.Money = 0
Economy.addMoney(alice, 2e9, "reward")
local pedestal = Sim.Workspace.KebabWorld.PetPlaza.EggStation_basic.Pedestal
alice.Character:PivotTo(Sim.CFrame.new(pedestal.Position + Sim.Vector3.new(6, 3, 0)))
Sim.advance(6)
exportGui(alice, "ui_eggbar.json")
Sim.exportBoards(alice, "ui_eggcard_new.json", { "EggCard_basic" }, 330, 270)
-- drei Eier: Gewoehnlich, Ungewoehnlich, Selten
local tickets = { 1, 8000, 9500 }
local n = 0
Pets.setRandomForTests({ NextInteger = function()
	n += 1
	return tickets[(n - 1) % 3 + 1]
end })
Sim.getSignal(ui.EggBar.Open3.Face, "Activated"):Fire()
Sim.advance(1.0)
exportGui(alice, "ui_hatch_shake.json")
Sim.advance(1.3)
exportGui(alice, "ui_hatch3.json")
Sim.advance(4)
Sim.exportBoards(alice, "ui_eggcard_found.json", { "EggCard_basic" }, 330, 270)
Sim.getSignal(ui.EggBar.AutoDelete.Face, "Activated"):Fire()
Sim.advance(0.5)
exportGui(alice, "ui_autodelete.json")
Sim.exportName = "scene_eggs.json"
__load(HERE .. "export.luau", nil)(Sim)
print("STAND", pedestal.Position)
