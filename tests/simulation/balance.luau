-- Wirtschafts-Simulation der Idle-Wirtschaft (nur Formeln aus KebabConfig, ohne Welt):
-- Ein Bot kauft das naechste Feld, sobald er es bezahlen kann, sonst die Stufe mit dem
-- besten Verhaeltnis (Mehrverdienst / Preis). Geschaefte ohne Manager verdienen nur einen
-- Teil (der Spieler kann nicht ueberall gleichzeitig E druecken).
-- Lauf 1 ohne Eier, Lauf 2: ein Viertel des Einkommens geht in Eier, beste Pets ausgeruestet.
-- Aufruf: npm run balance
local Sim = __load(HERE .. "mock.luau", nil)()
local env = setmetatable({ script = nil, Vector3 = Sim.Vector3, Enum = Sim.Enum, Color3 = Sim.Color3 }, { __index = getfenv(0) })
local Config = __load(SRC .. "ReplicatedStorage/KebabConfig.luau", env)()
local PetConfig = __load(SRC .. "ReplicatedStorage/KebabPetConfig.luau", env)()
local EGG_SPEND = 0.25
local MANUAL_SHARE = { 0.6, 0.3, 0.3 } -- Anteil ohne Manager (erste drei Geschaefte), danach 0
local rng = Sim.Random.new(7)

for run = 1, 2 do
	local withEggs = run == 2
	local owned, levels = {}, {}
	local money, t, dt = Config.StartMoney, 0, 1
	local pets, slots, eggBank, opened = {}, 3, 0, 0
	local log = {}
	local function petMult()
		table.sort(pets, function(a, b)
			return a > b
		end)
		local sum = 0
		for i = 1, math.min(slots, #pets) do
			sum += pets[i] - 1
		end
		return math.min(PetConfig.MaxMultiplier, 1 + sum)
	end
	local function rate(i, earner, level)
		local value = earner.value * Config.levelFactor(level) * Config.earnerItemMultiplier(earner.id, owned) * petMult()
		local perSecond = value / earner.interval
		if owned[earner.managerItem] then
			return perSecond, perSecond
		end
		return perSecond * (MANUAL_SHARE[i] or 0), perSecond
	end
	while t < 4 * 3600 and not owned[Config.PurchaseOrder[#Config.PurchaseOrder]] do
		local income = 0
		for i, earner in Config.Earners do
			local level = levels[earner.id] or 0
			if level > 0 then
				income += (rate(i, earner, level))
			end
		end
		local stage = Config.computeStats(owned, {}, {}).stage
		if withEggs and stage >= PetConfig.Eggs[1].requiresStage then
			eggBank += income * dt * EGG_SPEND
			money += income * dt * (1 - EGG_SPEND)
			local best
			for _, egg in PetConfig.Eggs do
				if stage >= egg.requiresStage then
					best = egg
				end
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
			if stage >= 6 and slots == 3 then
				slots = 4
			end
			if stage >= 8 and slots == 4 then
				slots = 5
			end
		else
			money += income * dt
		end
		t += dt
		for _ = 1, 200 do
			local nextItem
			for _, id in Config.PurchaseOrder do
				if not owned[id] then
					nextItem = Config.ItemsById[id]
					break
				end
			end
			if nextItem and money >= nextItem.price then
				money -= nextItem.price
				owned[nextItem.id] = true
				if nextItem.role == "unlock" then
					levels[nextItem.earner] = 1
					table.insert(log, string.format("  %-18s nach %5.1f min", Config.EarnersById[nextItem.earner].name, t / 60))
				end
			else
				local best, bestRatio, bestCost
				for i, earner in Config.Earners do
					local level = levels[earner.id] or 0
					local cost = level > 0 and Config.earnerLevelCost(earner.id, level)
					-- fuer das naechste Feld sparen, wenn es bald bezahlbar ist
					if cost and cost <= money and (not nextItem or money - cost >= nextItem.price * 0.5 or cost < nextItem.price * 0.1) then
						local _, full = rate(i, earner, level)
						local gain = full * (Config.levelFactor(level + 1) / Config.levelFactor(level) - 1)
						if gain / cost > (bestRatio or 0) then
							best, bestRatio, bestCost = earner.id, gain / cost, cost
						end
					end
				end
				if not best then
					break
				end
				money -= bestCost
				levels[best] += 1
			end
		end
	end
	print(withEggs and "MIT Eiern (25 % des Einkommens):" or "OHNE Eier:")
	print(table.concat(log, "\n"))
	print(string.format("  Monument (alles gekauft) nach %.1f min, Pet-Multiplikator x%.2f, %d Eier", t / 60, petMult(), opened))
end
return 0
