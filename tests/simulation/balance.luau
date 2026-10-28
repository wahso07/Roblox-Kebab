local Sim = __load(HERE .. "mock.luau", nil)()
local env = setmetatable({ script = nil, Vector3 = Sim.Vector3, Enum = Sim.Enum }, { __index = getfenv(0) })
local Config = __load(SRC .. "ReplicatedStorage/KebabConfig.luau", env)()
local owned, ups, money, t = {}, {}, Config.StartMoney, 0
local stageAt = {}
local dt = 5
-- Annahme: Spieler bedient aktiv 70% der Zeit, Kundenstrom wie im Spiel
while t < 14 * 3600 do
	local s = Config.computeStats(owned, ups, {})
	local income = s.passivePerSec
	if s.tier > 0 then
		local arrivals = 1 / s.spawnInterval * 0.85 -- Laufwege/Geduld
		local cap = s.servingStaff / s.staffServeTime + ((s.servingStaff < s.slots) and 0.7 / s.prepTime or 0)
		income += math.min(arrivals, cap) * Config.saleValue(s)
	end
	money += income * dt
	t += dt
	-- kaufen: guenstigstes Item, Upgrades wenn < 40% des naechsten Items
	for _ = 1, 5 do
		local best, cost, kind
		for _, item in Config.Items do
			if not owned[item.id] and #Config.missingRequirements(item.requires, owned) == 0 and (not best or item.price < cost) then
				best, cost, kind = item, item.price, "item"
			end
		end
		for _, up in Config.Upgrades do
			local c = Config.upgradeCost(up.id, ups[up.id] or 0)
			if c and #Config.missingRequirements(up.requires, owned) == 0 and c < (cost or math.huge) * 0.4 then
				best, cost, kind = up, c, "up"
			end
		end
		if best and money >= cost then
			money -= cost
			if kind == "item" then owned[best.id] = true else ups[best.id] = (ups[best.id] or 0) + 1 end
			local st = Config.computeStats(owned, ups, {}).stage
			if not stageAt[st] then stageAt[st] = t; print(string.format("stage %d (%s) at %.1f min, income %.0f/s", st, Config.Stages[st].name, t / 60, income)) end
		else
			break
		end
	end
end
local n = 0
for _ in owned do n += 1 end
print("owned", n, "of", #Config.Items)
return 0
