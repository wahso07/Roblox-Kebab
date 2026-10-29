-- Idle-Tycoon-Kern: Kauf-Felder der Reihe nach, Geschaefte mit Stufen,
-- Manager (Automatik), Multiplikatoren, Rebirth (x2 je Rebirth), Offline-Einnahmen
local Sim = ...
local check, invoke = Sim.check, Sim.invoke
local alice = Sim.alice
local SSS = Sim.getService("ServerScriptService")
local req = Sim.makeEnv(nil).require
local Data = req(SSS.KebabData)
local Earners = req(SSS.KebabEarners)
local Economy = req(SSS.KebabEconomy)
local Config = Sim.Config
local data = Data.get(alice)
local plot = Sim.Workspace.KebabPlots.Plot1
local errorsBefore = #Sim.errors

local function visiblePads()
	local list = {}
	for _, pad in plot.Pads:GetChildren() do
		local id = pad:GetAttribute("ItemId")
		if id then
			table.insert(list, id)
		end
	end
	table.sort(list, function(a, b)
		return Config.ItemsById[a].order < Config.ItemsById[b].order
	end)
	return list
end
local function expectedPads()
	local list = {}
	for _, item in Config.Items do
		if not data.Owned[item.id] and #list < Config.VisiblePads then
			table.insert(list, item.id)
		end
	end
	return list
end
local function same(a, b)
	return table.concat(a, ",") == table.concat(b, ",")
end

-------------------------------------------------------------------------------
-- 1) Nur die naechsten Kauf-Felder sind sichtbar, in fester Reihenfolge
-------------------------------------------------------------------------------
check(#Config.Items == #Config.PurchaseOrder, "every item is in the purchase order")
for i, id in Config.PurchaseOrder do
	check(Config.ItemsById[id] and Config.ItemsById[id].order == i, "order of " .. id)
end
for _, earner in Config.Earners do
	check(Config.ItemsById[earner.unlockItem].role == "unlock", earner.id .. " has an unlock item")
	check(Config.ItemsById[earner.managerItem].role == "manager", earner.id .. " has a manager item")
	check(Config.ItemsById[earner.unlockItem].order < Config.ItemsById[earner.managerItem].order, earner.id .. ": unlock before manager")
end
check(same(visiblePads(), expectedPads()), "visible pads = next " .. Config.VisiblePads .. ": " .. table.concat(visiblePads(), ","))
-- ein spaeteres Feld laesst sich nicht vorziehen (auch nicht per Remote)
data.Money = 1e12
local locked = Config.PurchaseOrder[#Config.PurchaseOrder]
local r = invoke("BuyItem", { id = locked })
check(not r.ok and data.Owned[locked] == nil, "locked item cannot be bought: " .. tostring(r.message))

-------------------------------------------------------------------------------
-- 2) Multiplikator: Werbeschild verdoppelt den Doenerstand
-------------------------------------------------------------------------------
local before = Earners.valueOf(alice, "stand")
r = invoke("BuyItem", { id = "sign_pylon" })
check(r.ok, "buy sign pylon: " .. tostring(r.message))
local after = Earners.valueOf(alice, "stand")
check(math.abs(after / before - 2) < 1e-6, "sign pylon doubles the stand value: " .. after / before)
check(same(visiblePads(), expectedPads()), "next pad appears after a purchase")

-------------------------------------------------------------------------------
-- 3) Manager: Doenerstand laeuft automatisch, Prompt verschwindet
-------------------------------------------------------------------------------
local station = plot.Stations.Station_stand
for _, id in { "second_spit", "employee_1" } do
	r = invoke("BuyItem", { id = id })
	check(r.ok, "buy " .. id .. ": " .. tostring(r.message))
end
Sim.advance(0.5)
check(station:GetAttribute("Auto") == true, "manager makes the stand automatic")
check(station.Base.SellPrompt.Enabled == false, "sell prompt hidden when automatic")
check(alice.PlayerGui.EarnerBoard_stand.Card.Status.Text:find("Automatisch") ~= nil, "board shows automatic mode")
data.Money = 0
local value, interval = Earners.valueOf(alice, "stand")
Sim.advance(10)
local earned = data.Money
local expected = value / interval * 10
check(earned >= expected * 0.85 and earned <= expected * 1.1, string.format("automatic income ~%.0f in 10 s, got %.0f", expected, earned))
check(math.abs(alice:GetAttribute("IncomeRate") - value / interval) < 1e-6, "IncomeRate attribute = automatic income")

-------------------------------------------------------------------------------
-- 4) Stufen: Kosten, Meilensteine, Remote-Missbrauch
-------------------------------------------------------------------------------
data.Money = 1e9
local lv = data.Earners.stand
local ok = Earners.buyLevels(alice, "stand", 25 - lv)
check(ok and data.Earners.stand == 25, "buy up to level 25")
check(Config.levelFactor(25) == 50 and Config.levelFactor(24) == 24, "level 25 doubles the value")
check(not Earners.buyLevels(alice, "nope", 1), "unknown earner refused")
check(not Earners.buyLevels(alice, "terrace", 1), "locked earner refused")
data.Money = 0
check(not Earners.buyLevels(alice, "stand", 1) and data.Earners.stand == 25, "no money -> no level")
check(Config.earnerLevelCost("stand", Config.EarnerMaxLevel) == nil, "no cost beyond the max level")

-------------------------------------------------------------------------------
-- 5) Durchspielen: alle Felder der Reihe nach, neue Stationen erscheinen
-------------------------------------------------------------------------------
data.Money = 1e14
for _, id in Config.PurchaseOrder do
	if not data.Owned[id] then
		r = invoke("BuyItem", { id = id })
		check(r.ok, "buy " .. id .. ": " .. tostring(r.message))
	end
end
Sim.advance(2)
check(#plot.Pads:GetChildren() == 0, "no pads left after buying everything")
for _, earner in Config.Earners do
	local st = plot.Stations:FindFirstChild("Station_" .. earner.id)
	check(st ~= nil and st:GetAttribute("Auto") == true, earner.id .. " station exists and runs automatically")
	check(alice.PlayerGui:FindFirstChild("EarnerBoard_" .. earner.id) ~= nil, earner.id .. " board exists")
end
local monument = Earners.valueOf(alice, "stand")
check(monument > 0, "values are positive")
local s = invoke("GetState").state
check(#s.earners == #Config.Earners and s.rebirth ~= nil, "state carries earners and rebirth info")

-------------------------------------------------------------------------------
-- 6) Rebirth: Voraussetzung, Reset, x2 je Rebirth
-------------------------------------------------------------------------------
local Rebirth = req(SSS.KebabRebirth)
check(Config.rebirthMultiplier(0) == 1 and Config.rebirthMultiplier(1) == 2 and Config.rebirthMultiplier(3) == 8, "rebirth multiplier x2 per rebirth")
check(Config.rebirthCost(1) > Config.rebirthCost(0), "every rebirth needs more income")
local rebirthsBefore = data.Rebirths
local cost = Config.rebirthCost(rebirthsBefore)
-- knapp zu wenig verdient -> abgelehnt (direkt auf dem Server, ohne dass Zeit vergeht)
data.RunEarned = cost - 1
local ok0, msg0 = Rebirth.rebirth(alice)
check(not ok0 and data.Rebirths == rebirthsBefore and string.find(msg0, "verdienen", 1, true) ~= nil, "rebirth refused below the requirement: " .. tostring(msg0))
local snap = Rebirth.snapshot(alice)
check(snap.ready == false and snap.cost == cost and snap.nextMultiplier == 2 * snap.multiplier, "rebirth snapshot")
local function petCount()
	local n = 0
	for _ in data.Pets.Inventory do
		n += 1
	end
	return n
end
data.Pets.Inventory["test1"] = { Id = "dog", Egg = "basic", Rarity = "Common", Multiplier = 1.05, At = 0 }
local petsBefore = petCount()
data.RunEarned = cost
r = invoke("Rebirth")
check(r.ok, "rebirth works: " .. tostring(r.message))
Sim.advance(2)
check(data.Rebirths == rebirthsBefore + 1, "rebirth counted")
check(data.Money == Config.StartMoney and next(data.Owned) == nil and next(data.Earners) == nil, "money, items and earners reset")
check(data.RunEarned < Config.rebirthCost(data.Rebirths), "run income starts again")
check(petCount() == petsBefore and petsBefore > 0, "pets stay after rebirth")
data.Pets.Inventory["test1"] = nil
check(#plot.Stations:GetChildren() == 0, "stations removed after rebirth")
check(same(visiblePads(), expectedPads()), "pads start again at the beginning")
r = invoke("Rebirth")
check(not r.ok, "no second rebirth without new income")
-- x2 wirkt auf den Verdienst (gleiche Stufe, gleiche Felder)
r = invoke("BuyItem", { id = "stand" })
check(r.ok, "rebuy the stand")
local valueAfter = Earners.valueOf(alice, "stand")
data.Rebirths -= 1
local valueBefore = Earners.valueOf(alice, "stand")
data.Rebirths += 1
check(math.abs(valueAfter / valueBefore - 2) < 1e-6, "rebirth doubles the income: x" .. valueAfter / valueBefore)
check(alice.PlayerGui.KebabUI.MenuLeft.Rebirth:FindFirstChild("Face") ~= nil, "rebirth tile exists")

-------------------------------------------------------------------------------
-- 7) Offline-Einnahmen: 50 % der Automatik, hoechstens 4 Stunden
-------------------------------------------------------------------------------
data.Money = 1e9
invoke("BuyItem", { id = "sign_pylon" })
invoke("BuyItem", { id = "second_spit" })
invoke("BuyItem", { id = "employee_1" })
Sim.advance(0.5)
local auto = Earners.income(alice)
check(auto > 0, "automatic income after the manager")
-- Uhrzeit wie im Spiel (die Simulation fuehrt eine virtuelle os.time)
local function osTime()
	return 1700000000 + math.floor(Sim.now)
end
local offlineFx
local conn = Sim.getService("ReplicatedStorage").KebabRemotes.Effect.OnClientEvent:Connect(function(p)
	if p.kind == "offline" then
		offlineFx = p
	end
end)
data.Money = 0
data.LastOnline = osTime() - 3600
Earners.setup(alice)
Sim.advance(0.5)
local offline = math.floor(auto * 3600 * Config.Offline.rate)
check(data.Money >= offline and data.Money <= offline + auto * 1, "1 h offline = 50 %: expected " .. offline .. ", got " .. data.Money)
check(offlineFx ~= nil and offlineFx.amount == offline, "offline popup event")
local popup = alice.PlayerGui.KebabUI:FindFirstChild("OfflinePopup", true)
check(popup ~= nil and popup.Visible, "offline popup visible")
data.Money = 0
data.LastOnline = osTime() - 48 * 3600
Earners.setup(alice)
check(data.Money <= math.floor(auto * Config.Offline.maxSeconds * Config.Offline.rate) + 1, "offline capped at 4 h")
data.Money = 0
data.LastOnline = osTime() - 10
Earners.setup(alice)
check(data.Money == 0, "no offline income for a short absence")
conn:Disconnect()
-- wie ein Spieler: "Super!" druecken -> Fenster weg (sonst warten alle Banner)
local ui = alice.PlayerGui.KebabUI
for _ = 1, 5 do
	local open = ui:FindFirstChild("OfflinePopup")
	if not open then
		break
	end
	Sim.getSignal(open:FindFirstChild("Collect", true):FindFirstChild("Face"), "Activated"):Fire()
	Sim.advance(0.3)
end
check(ui:FindFirstChild("OfflinePopup") == nil, "offline popup closes with its button")
Economy.pushState(alice)
Sim.advance(1)
check(#Sim.errors == errorsBefore, "no runtime errors in the idle test")
