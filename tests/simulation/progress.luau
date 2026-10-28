local Sim = ...
local check, invoke, state, Config = Sim.check, Sim.invoke, Sim.statef, Sim.Config
local alice = Sim.alice
local ws = Sim.Workspace
local plot = ws.KebabPlots.Plot1
-- Bot: bedient Kunden und kauft das guenstigste Verfuegbare (wie ein echter Spieler)
local function serveAll()
	for _, sp in plot.Service:GetChildren() do
		local p = sp:FindFirstChild("ServePrompt")
		if p and p:GetAttribute("HasCustomer") then
			alice.Character:PivotTo(Sim.CFrame.new(sp.Position + Sim.Vector3.new(6, 0, 0)))
			Sim.triggerPrompt(p, alice)
		end
	end
end
local function buyCheapest()
	local st = state()
	local owned = {}
	for _, id in st.owned do owned[id] = true end
	local best, bestCost, kind
	for _, item in Config.Items do
		if not owned[item.id] and #Config.missingRequirements(item.requires, owned) == 0 and (not best or item.price < bestCost) then
			best, bestCost, kind = item.id, item.price, "item"
		end
	end
	for _, up in Config.Upgrades do
		local lvl = st.upgrades[up.id] or 0
		local cost = Config.upgradeCost(up.id, lvl)
		if cost and #Config.missingRequirements(up.requires, owned) == 0 and cost < (bestCost or math.huge) * 0.6 then
			best, bestCost, kind = up.id, cost, "upgrade"
		end
	end
	if best and st.money >= bestCost then
		local r = invoke(kind == "item" and "BuyItem" or "BuyUpgrade", { id = best })
		check(r.ok, "buy " .. best .. ": " .. tostring(r.message))
		return best
	end
end
local log = {}
local lastStage = -1
for t = 1, (Sim.longRun and 40 or 12) * 60 * 2 do -- in 0.5s-Schritten
	Sim.advance(0.5, 0.25)
	if t % 2 == 0 then serveAll() end
	if t % 4 == 0 then
		local bought = buyCheapest()
		if bought then table.insert(log, string.format("%5.0fs %s", Sim.now, bought)) end
	end
	local st = alice:GetAttribute("Stage")
	if st ~= lastStage then
		print(string.format("  stage %d at %.0fs (%.1f min)", st, Sim.now, Sim.now / 60))
		lastStage = st
	end
end
local st = state()
print("after 40 min: money", st.money, "stage", st.stats.stage, "sales", st.sales, "income/s", st.stats.estimatedIncome)
print(table.concat(log, "\n"))
check(st.stats.stage >= (Sim.longRun and 2 or 1), "stage progress")
check(#Sim.errors == 0, "no errors during play")
