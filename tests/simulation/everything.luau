local Sim = ...
local check, invoke, state, Config = Sim.check, Sim.invoke, Sim.statef, Sim.Config
local alice = Sim.alice
local plot = Sim.Workspace.KebabPlots.Plot1
-- Testgeld (nur in der Simulation): direkt im Spielstand
local Data = Sim.makeEnv(nil).require(Sim.getService("ServerScriptService").KebabData)
Data.get(alice).Money = 1e9
-- Fehlkauf: Voraussetzung fehlt
local r = invoke("BuyItem", { id = "empire_monument" })
check(not r.ok and string.find(r.message, "Benötigt"), "locked item rejected")
r = invoke("BuyItem", { id = "does_not_exist" })
check(not r.ok, "unknown item rejected")
r = invoke("BuyItem", { id = 42 })
check(not r.ok, "bad type rejected")
-- Rate-Limit: 30 Anfragen ohne Pause
local limited = 0
for _ = 1, 30 do
	local res = Sim.getService("ReplicatedStorage").KebabRemotes.Request:InvokeServer("GetState")
	if not res.ok then limited += 1 end
end
check(limited >= 15, "rate limit blocks spam (" .. limited .. ")")
Sim.advance(2)
-- alles in Reihenfolge kaufen
for pass = 1, 10 do
	for _, item in Config.Items do
		local st = state()
		if not table.find(st.owned, item.id) then
			local owned = {}
			for _, id in st.owned do owned[id] = true end
			if #Config.missingRequirements(item.requires, owned) == 0 then
				local res = invoke("BuyItem", { id = item.id })
				check(res.ok, "buy " .. item.id .. " " .. tostring(res.message))
				Sim.advance(0.3)
			end
		end
	end
end
local st = state()
check(#st.owned == #Config.Items, "all items owned " .. #st.owned)
check(st.stats.stage == 9, "stage 9")
r = invoke("BuyItem", { id = "stand" })
check(not r.ok, "no double purchase")
-- jede Gruppe gebaut
local groups = {}
for _, item in Config.Items do groups[item.group] = true end
for g in groups do
	check(plot.Buildings:FindFirstChild(g) ~= nil, "group built: " .. g)
end
local workers = 0
for _, x in plot.Buildings.staff:GetChildren() do if x.Name == "Worker" then workers += 1 end end
check(workers == st.stats.staff, "visible workers " .. workers .. " == staff " .. st.stats.staff)
local itemPads, upgradePads = 0, 0
for _, pad in plot.Pads:GetChildren() do
	if string.sub(pad.Name, 1, 4) == "Pad_" then
		itemPads += 1
	elseif string.sub(pad.Name, 1, 6) == "UpPad_" then
		upgradePads += 1
	end
end
check(itemPads == 0, "no item pads left")
check(upgradePads >= 1, "upgrade pads stay until the upgrades are maxed (" .. upgradePads .. ")")
-- Upgrades bis Maximum
for _, up in Config.Upgrades do
	for _ = 1, up.maxLevel do invoke("BuyUpgrade", { id = up.id }) Sim.advance(0.15) end
	r = invoke("BuyUpgrade", { id = up.id })
	check(not r.ok, "upgrade max " .. up.id)
end
check(#plot.Pads:GetChildren() == 0, "no pads left after maxing every upgrade")
local parts = 0
for _, x in plot:GetDescendants() do if Sim.isA(x.ClassName, "BasePart") then parts += 1 end end
print("parts on full plot:", parts)
-- Lieferwagen fahren eine Tour und bringen Bonus
local truck = plot.Buildings.dock:FindFirstChild("Truck1")
-- erst warten, bis der Wagen eingeparkt ist (er kann gerade auf Tour sein)
local SSS = Sim.getService("ServerScriptService")
local Plots = Sim.makeEnv(nil).require(SSS.KebabPlots)
local Customers = Sim.makeEnv(nil).require(SSS.KebabCustomers)
local parking = Plots.getFrame(1):PointToWorldSpace(Customers.TruckParking.truck_1)
local function atParking()
	local p = truck.PrimaryPart.Position
	return Sim.Vector3.new(p.X - parking.X, 0, p.Z - parking.Z).Magnitude < 3
end
for _ = 1, 160 do
	if truck.Parent and atParking() then
		break
	end
	Sim.advance(0.5, 0.25)
end
check(atParking(), "truck parked at the dock before the tour test")
local start = truck.PrimaryPart.Position
local moneyBefore = state().money
local maxDist = 0
local returned = false
for _ = 1, 140 do
	Sim.advance(1, 0.25)
	if truck.Parent then
		local d = (truck.PrimaryPart.Position - start).Magnitude
		maxDist = math.max(maxDist, d)
		if maxDist > 300 and d < 1 then returned = true end
	end
end
print("truck max distance", maxDist)
check(maxDist > 300, "truck drove a tour")
check(returned, "truck back at dock")
-- Rumpfteile folgen dem Root
check((truck.Cargo.Position - truck.PrimaryPart.Position).Magnitude < 10, "truck parts welded")
local delivered = false
for _, entry in Sim.remoteLog do
	if entry.remote == "Notify" and string.find(entry.args[1].text, "Lieferauftrag") then delivered = true end
end
check(delivered, "delivery bonus notified")
-- Mitarbeiter bedienen automatisch
local salesBefore = state().sales
Sim.advance(60, 0.25)
check(state().sales > salesBefore + 5, "staff serve customers automatically (" .. (state().sales - salesBefore) .. ")")
check(#Sim.errors == 0, "no runtime errors after buying everything")
