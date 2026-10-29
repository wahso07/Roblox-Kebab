local Sim = ...
local check, state, Config = Sim.check, Sim.statef, Sim.Config
local alice = Sim.alice
local ws = Sim.Workspace
local plot = ws.KebabPlots.Plot1
local SSS = Sim.getService("ServerScriptService")
local req = Sim.makeEnv(nil).require
local Data = req(SSS.KebabData)
local Economy = req(SSS.KebabEconomy)
local Earners = req(SSS.KebabEarners)
local data = Data.get(alice)
-- Bot wie ein echter Spieler: verkauft per E, solange es keinen Manager gibt,
-- kauft das naechste Feld, sobald es bezahlbar ist, sonst Stufen beim
-- Geschaeft mit dem besten Verhaeltnis (Mehrverdienst / Preis).
local function sellByHand()
	for _, station in plot.Stations:GetChildren() do
		local prompt = station:FindFirstChild("SellPrompt", true)
		if prompt and prompt.Enabled and not station:GetAttribute("Running") then
			alice.Character:PivotTo(Sim.CFrame.new(station.Base.Position + Sim.Vector3.new(9, 3, 0)))
			Sim.triggerPrompt(prompt, alice)
		end
	end
end
local function nextItem()
	for _, id in Config.PurchaseOrder do
		if not data.Owned[id] then
			return Config.ItemsById[id]
		end
	end
	return nil
end
local function buySomething()
	local item = nextItem()
	if item and data.Money >= item.price then
		local ok, message = Economy.purchaseItem(alice, item.id, "pad")
		check(ok, "buy " .. item.id .. ": " .. tostring(message))
		return item.id
	end
	-- Stufen: bestes Verhaeltnis, aber das naechste Feld nicht aus den Augen verlieren
	local best, bestRatio = nil, 0
	for _, earner in Config.Earners do
		local level = data.Earners[earner.id] or 0
		local cost = level > 0 and Config.earnerLevelCost(earner.id, level)
		if cost and cost <= data.Money and (not item or cost < item.price * 0.5) then
			local gain = earner.value * (Config.levelFactor(level + 1) - Config.levelFactor(level)) / earner.interval
			if gain / cost > bestRatio then
				best, bestRatio = earner.id, gain / cost
			end
		end
	end
	if best then
		Earners.buyLevels(alice, best, 1)
		return "level:" .. best
	end
	return nil
end
local log = {}
local lastItem = nil
local minutes = Sim.longRun and 40 or 15
local t0 = Sim.now
for t = 1, minutes * 60 * 2 do -- in 0.5s-Schritten
	Sim.advance(0.5, 0.25)
	sellByHand()
	for _ = 1, 20 do
		local bought = buySomething()
		if not bought then
			break
		end
		if string.sub(bought, 1, 6) ~= "level:" then
			table.insert(log, string.format("%6.1f min  %s", (Sim.now - t0) / 60, bought))
			lastItem = bought
		end
	end
end
local st = state()
print(string.format("after %d min: money %s, income/s %s, items %d, last %s", minutes, Config.formatMoney(st.money), Config.formatMoney(alice:GetAttribute("IncomeTotal") or 0), #st.owned, tostring(lastItem)))
print(table.concat(log, "\n"))
local owned = 0
for _ in data.Owned do
	owned += 1
end
check(owned >= 12, "steady progress: " .. owned .. " items in " .. minutes .. " min")
check(data.Owned.employee_1 == true, "first manager within " .. minutes .. " min")
check(#Sim.errors == 0, "no errors during play")
