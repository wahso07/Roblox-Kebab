local Sim = ...
local check, Config = Sim.check, Sim.Config
local ws = Sim.Workspace
local SSS = Sim.getService("ServerScriptService")
local req = Sim.makeEnv(nil).require
local Data = req(SSS.KebabData)
local store = Sim.dataStore.stores["KebabEmpire_PlayerData_v1"]
local alice = Sim.alice
local ownedBefore = 0
for _ in Data.get(alice).Owned do ownedBefore += 1 end
local petsBefore = table.concat(Data.get(alice).Pets.Equipped, ",")
local petAttrBefore = alice:GetAttribute("EquippedPets")
local invBefore = {}
for uid, e in Data.get(alice).Pets.Inventory do invBefore[uid] = e.Id end
local hatchedBefore = Data.get(alice).Pets.Hatched
local slotsBefore = Data.get(alice).Pets.SlotUpgrades
local claimedBefore = 0
for _ in Data.get(alice).Quests.Claimed do claimedBefore += 1 end
local quizBefore = 0
for _ in Data.get(alice).Quiz.Rewarded do quizBefore += 1 end
local xpBefore = Data.get(alice).XP
-- 1) Verlassen -> gespeichert, Sperre frei, Grundstueck frei
Sim.clientPlayer = nil
Sim.removePlayer(alice)
Sim.advance(3)
local saved = Sim.data[store].storeData["player_1001"]
check(saved ~= nil, "alice saved")
local n = 0
for _ in saved.Owned do n += 1 end
check(n == ownedBefore, "saved owned count " .. n)
check(saved.Session == nil, "session lock released")
check(saved.Tutorial.Step == 5, "tutorial done saved")
check(ws.KebabPlots.Plot1:GetAttribute("OwnerUserId") == nil, "plot 1 freed")
check(#ws.KebabPlots.Plot1.Buildings:GetChildren() == 0, "plot 1 cleared")
check(#ws.KebabPlots.Plot1.NPCs:GetChildren() == 0, "npcs cleared")
-- 2) Vier neue Spieler, fuenfter wird abgewiesen
local players = {}
for i = 1, 4 do
	players[i] = Sim.addPlayer("P" .. i, 2000 + i)
end
Sim.advance(3)
local seen = {}
for i, p in players do
	local idx = p:GetAttribute("PlotIndex")
	check(idx ~= nil and not seen[idx], "unique plot for P" .. i)
	if idx then seen[idx] = true end
end
local fifth = Sim.addPlayer("P5", 2005)
Sim.advance(1)
check(Sim.kicked[fifth] ~= nil, "fifth player kicked: " .. tostring(Sim.kicked[fifth]))
-- 3) Fremdes Pad: P2 versucht das Stand-Pad von P1
local p1plot = ws.KebabPlots["Plot" .. players[1]:GetAttribute("PlotIndex")]
local pad = p1plot.Pads.Pad_stand
local button = pad.Button
Sim.triggerPrompt(pad.Base.BuyPrompt, players[2])
Sim.touch(pad.Button, players[2].Character.HumanoidRootPart)
Sim.advance(2)
check(not Data.get(players[1]).Owned.stand and not Data.get(players[2]).Owned.stand, "foreign pad does nothing")
check(Data.get(players[2]).Money == Config.StartMoney, "foreign pad cost nothing")
-- Draufsteigen als Besitzer kauft
Sim.touch(pad.Button, players[1].Character.HumanoidRootPart)
Sim.advance(1)
check(Data.get(players[1]).Owned.stand == true, "owner touch buys")
check(Data.get(players[1]).Money == Config.StartMoney - 100, "charged once")
Sim.touch(button, players[1].Character.HumanoidRootPart)
Sim.advance(2)
check(Data.get(players[1]).Money == Config.StartMoney - 100, "not charged twice")
-- Fuer Bilder: P2 baut bis zum Laden
local Eco = req(SSS.KebabEconomy)
Data.get(players[2]).Money = 100000
for _, id in { "stand", "sign_pylon", "second_spit", "sauce_bar", "employee_1", "shop", "drinks_fridge", "seating", "employee_2", "flower_beds" } do
	local okb, msg = Eco.purchaseItem(players[2], id, "menu")
	check(okb, "p2 buys " .. id .. " " .. tostring(msg))
end
Sim.advance(20)
print("PLOTS p1", players[1]:GetAttribute("PlotIndex"), "p2", players[2]:GetAttribute("PlotIndex"))
Sim.exportName = "scene2.json"
__load(HERE .. "export.luau", nil)(Sim)
-- 4) Alice kommt zurueck, wenn ein Platz frei ist
Sim.removePlayer(players[3])
Sim.advance(3)
local alice2 = Sim.addPlayer("Alice", 1001)
Sim.advance(4)
check(alice2:GetAttribute("PlotIndex") ~= nil, "alice got a plot again")
local d = Data.get(alice2)
local m = 0
for _ in d.Owned do m += 1 end
check(m == ownedBefore, "progress restored " .. m)
check(d.Tutorial.Step == 5, "tutorial not shown again")
local invSame, invN = true, 0
for uid, id in invBefore do
	invN += 1
	if not d.Pets.Inventory[uid] or d.Pets.Inventory[uid].Id ~= id then invSame = false end
end
check(invSame and invN > 20, "every pet instance restored after rejoin (" .. invN .. ")")
check(table.concat(d.Pets.Equipped, ",") == petsBefore and #d.Pets.Equipped == 5, "equipped pets restored")
check(alice2:GetAttribute("EquippedPets") == petAttrBefore, "equipped pets attribute restored")
check(d.Pets.Hatched == hatchedBefore and d.Pets.SlotUpgrades == slotsBefore and d.Pets.Unlocked.legendary and d.Pets.Discovered.lion, "egg progress restored")
local nextUid = "p" .. (d.Pets.NextId + 1)
check(d.Pets.Inventory[nextUid] == nil, "next pet id is free after reload")
local claimedAfter, quizAfter = 0, 0
for _ in d.Quests.Claimed do claimedAfter += 1 end
for _ in d.Quiz.Rewarded do quizAfter += 1 end
check(claimedAfter == claimedBefore and claimedAfter > 0, "quest claims restored")
check(quizAfter == quizBefore and quizAfter > 0, "quiz rewards restored")
check(d.XP == xpBefore, "xp restored")
check(d.Settings.ShowPets == true, "settings restored")
local aplot = ws.KebabPlots["Plot" .. alice2:GetAttribute("PlotIndex")]
check(aplot.Buildings:FindFirstChild("monument") ~= nil and aplot.Buildings:FindFirstChild("factory") ~= nil, "buildings restored")
check(Data.getProfile(alice2).status == "loaded", "status loaded")
-- Figur steht auf eigenem Grundstueck
Sim.advance(1)
local rp = alice2.Character.HumanoidRootPart.Position
local lawn = aplot.Base.Lawn.Position
check(math.abs(rp.X - lawn.X) < 300 and math.abs(rp.Z - lawn.Z) < 260, "returning player spawns at plot")
-- 5) Robux: Developer Product, doppelte Quittung
local MS = Sim.getService("MarketplaceService")
local Mon = req(SSS.KebabMonetization)
local cfg = Config.DevProductsByKey.CashSmall
local process = Sim.data[MS].props.ProcessReceipt
check(type(process) == "function", "ProcessReceipt set")
local res
local co = coroutine.create(function()
	res = process({ PlayerId = 1001, ProductId = 999, PurchaseId = "A" })
end)
Sim.resume(co); Sim.advance(1)
check(res == Sim.Enum.ProductPurchaseDecision.NotProcessedYet, "unknown/unconfigured product not granted")
cfg.id = 555 -- nur im Test: als waere es im Dashboard eingerichtet
local moneyBefore = d.Money
co = coroutine.create(function() res = process({ PlayerId = 1001, ProductId = 555, PurchaseId = "B" }) end)
Sim.resume(co); Sim.advance(2)
check(res == Sim.Enum.ProductPurchaseDecision.PurchaseGranted, "product granted")
local gained = d.Money - moneyBefore
check(gained >= 500, "cash pack paid " .. gained)
co = coroutine.create(function() res = process({ PlayerId = 1001, ProductId = 555, PurchaseId = "B" }) end)
Sim.resume(co); Sim.advance(2)
check(res == Sim.Enum.ProductPurchaseDecision.PurchaseGranted and d.Money - moneyBefore < gained * 1.5, "duplicate receipt not paid twice")
cfg.id = 0
Sim.removePlayer(alice2)
Sim.removePlayer(players[2])
Sim.removePlayer(players[4])
Sim.advance(3)
-- 6) DataStore-Ausfall: Laden schlaegt fehl -> nie speichern
Sim.dataStore.failMode = "all"
local carol = Sim.addPlayer("Carol", 3001)
Sim.advance(60)
local prof = Data.getProfile(carol)
check(prof and prof.status == "failed" and not prof.saveEnabled, "failed load disables saving")
local writesBefore = Sim.dataStore.writes
Sim.dataStore.failMode = nil
Data.get(carol).Money = 999999
Sim.removePlayer(carol)
Sim.advance(3)
check(Sim.data[store].storeData["player_3001"] == nil, "nothing written after failed load")
-- 7) Studio ohne API-Zugriff
Sim.dataStore.failMode = "permanent"
local dave = Sim.addPlayer("Dave", 3002)
Sim.advance(3)
check(Data.getProfile(dave).status == "studio", "studio mode detected")
Sim.dataStore.failMode = nil
Sim.removePlayer(dave)
Sim.advance(2)
-- 8) Sitzungssperre eines anderen Servers
Sim.data[store].storeData["player_4001"] = { Money = 777, Owned = { stand = true }, Session = { Id = "other-server", Time = 1700000000 + math.floor(Sim.now) } }
local erin = Sim.addPlayer("Erin", 4001)
Sim.advance(5)
check(Data.getProfile(erin) == nil or Data.getProfile(erin).status ~= "loaded", "waits while locked")
Sim.advance(40)
local pe = Data.getProfile(erin)
check(pe and pe.status == "loaded" and pe.data.Money == 777, "lock eventually taken over, data kept")
-- Alter Spielstand (Pets direkt gekauft) wird in Exemplare umgewandelt
Sim.data[store].storeData["player_4101"] = { Money = 5, Owned = { stand = true }, Pets = { Owned = { dog = true, dragon = true, bogus = true }, Equipped = { "dragon", "bogus" } } }
local legacy = Sim.addPlayer("Lea", 4101)
Sim.advance(4)
local ld = Data.get(legacy)
local legacyIds = {}
for _, e in ld.Pets.Inventory do legacyIds[e.Id] = true end
check(legacyIds.dog and legacyIds.dragon and not legacyIds.bogus, "legacy pets migrated")
check(#ld.Pets.Equipped == 1 and ld.Pets.Inventory[ld.Pets.Equipped[1]].Id == "dragon", "legacy equipped migrated")
check(legacy:GetAttribute("EquippedPets") == "dragon", "legacy pet visible")
Sim.removePlayer(legacy)
Sim.advance(2)
-- 9) Shutdown speichert alle
local p1 = players[1]
Data.get(p1).Money = 4242
local ok = Sim.close()
check(ok, "BindToClose finished")
check(Sim.data[store].storeData["player_2001"].Money == 4242, "shutdown save")
check(#Sim.errors == 0, "no runtime errors in multiplayer tests")
