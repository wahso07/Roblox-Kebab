-- Erzeugt die Preistabellen fuer die README aus KebabConfig (shots/tabellen.md)
-- Aufruf: SCENARIO_FILE=readme_tables.luau node run.mjs
local Sim = ...
local RS = Sim.getService("ReplicatedStorage")
local Config = Sim.makeEnv(nil).require(RS.KebabConfig)
local out = {}
local function add(s) table.insert(out, s) end
add("| # | Geschäft | Dauer | Verdienst Stufe 1 | Preis Stufe 2 | freigeschaltet durch | Manager |")
add("|---|---|---|---|---|---|---|")
for i, e in Config.Earners do
	add(string.format("| %d | %s %s | %s s | %s | %s | %s (%s) | %s (%s) |", i, e.icon, e.name, tostring(e.interval), Config.formatMoney(e.value), Config.formatMoney(Config.earnerLevelCost(e.id, 1)), Config.ItemsById[e.unlockItem].name, Config.formatMoney(Config.ItemsById[e.unlockItem].price), Config.ItemsById[e.managerItem].name, Config.formatMoney(Config.ItemsById[e.managerItem].price)))
end
add("")
add("| Nr. | Kauf-Feld | Preis | Wirkung |")
add("|---|---|---|---|")
for i, id in Config.PurchaseOrder do
	local item = Config.ItemsById[id]
	add(string.format("| %d | %s | %s | %s |", i, item.name, Config.formatMoney(item.price), Config.itemRoleText(item)))
end
__write(HERE .. "shots/tabellen.md", table.concat(out, "\n"))
print("tables written")
