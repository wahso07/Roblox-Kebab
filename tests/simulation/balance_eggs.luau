-- Wirtschafts-Simulation MIT Eiern: Spieler oeffnet Eier, wenn ein Ei hoechstens
-- EGG_BUDGET der aktuellen Kasse kostet, und ruestet immer die besten Pets aus.
local Sim = __load(HERE .. "mock.luau", nil)()
local env = setmetatable({ script = nil, Vector3 = Sim.Vector3, Enum = Sim.Enum, Color3 = Sim.Color3 }, { __index = getfenv(0) })
local Config = __load(SRC .. "ReplicatedStorage/KebabConfig.luau", env)()
local PetConfig = __load(SRC .. "ReplicatedStorage/KebabPetConfig.luau", env)()
local EGG_SPEND = tonumber(EGG_SPEND_ENV) or 0.25 -- Anteil des Einkommens fuer Eier
local seed = 7
local rng = Sim.Random.new(seed)
for run = 1, 2 do
	local withEggs = run == 2
	local owned, ups, money, t = {}, {}, Config.StartMoney, 0
	local stageAt = {}
	local pets = {}
	local slots, eggBank = 3, 0
	local opened = 0
	local dt = 5
	local function petMult()
		table.sort(pets, function(a, b) return a > b end)
		local ids = 0
		local sum = 0
		for i = 1, math.min(slots, #pets) do
			sum += pets[i] - 1
			ids += 1
		end
		return math.min(PetConfig.MaxMultiplier, 1 + sum)
	end
	while t < 14 * 3600 do
		local s = Config.computeStats(owned, ups, {}, { petMultiplier = petMult() })
		local income = s.passivePerSec
		if s.tier > 0 then
			local arrivals = 1 / s.spawnInterval * 0.85
			local cap = s.servingStaff / s.staffServeTime + ((s.servingStaff < s.slots) and 0.7 / s.prepTime or 0)
			income += math.min(arrivals, cap) * Config.saleValue(s)
		end
		if withEggs and s.stage >= PetConfig.Eggs[1].requiresStage then
			-- ein Teil des Einkommens geht in eine "Ei-Kasse"
			eggBank += income * dt * EGG_SPEND
			money += income * dt * (1 - EGG_SPEND)
			local best
			for _, egg in PetConfig.Eggs do
				if s.stage >= egg.requiresStage then best = egg end
			end
			while best and eggBank >= best.price do
				eggBank -= best.price
				opened += 1
				local ticket = rng:NextInteger(1, PetConfig.TotalWeight)
				local acc = 0
				for _, id in best.pets do
					local pet = PetConfig.PetsById[id]
					acc += PetConfig.Rarities[pet.rarity].weight
					if ticket <= acc then
						table.insert(pets, pet.multiplier)
						break
					end
				end
			end
			if s.stage >= 6 and slots == 3 then slots = 4 end
			if s.stage >= 8 and slots == 4 then slots = 5 end
		else
			money += income * dt
		end
		t += dt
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
				if not stageAt[st] then
					stageAt[st] = t
					print(string.format("%s stage %d at %.1f min, pet x%.2f, eggs %d", withEggs and "EGGS " or "plain", st, t / 60, petMult(), opened))
				end
			else
				break
			end
		end
	end
	print(string.format("%s end: pet x%.2f, eggs opened %d", withEggs and "EGGS " or "plain", petMult(), opened))
end
return 0
