--[[
	KebabEarners  (ModuleScript)
	Ort: ServerScriptService > KebabEarners

	Die Geschaefte ("Earner") – Herz der Wirtschaft im Idle-Tycoon-Stil:
	  * Jedes freigeschaltete Geschaeft hat eine Station auf dem Grundstueck:
	    ein rundes Feld (draufstehen = Stufen kaufen, immer schneller) und eine
	    Anzeige mit Stufe, Verdienst pro Durchlauf und Fortschrittsbalken.
	  * Ein Durchlauf dauert interval Sekunden und bringt Geld.
	    Ohne Manager startet der Spieler jeden Durchlauf selbst (Taste E an der
	    Station), mit Manager laeuft das Geschaeft automatisch weiter.
	  * Werte und Preise kommen nur aus KebabConfig; der Client schickt nichts
	    ausser "Prompt ausgeloest" bzw. steht auf einem Feld.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage:WaitForChild("KebabConfig"))

local Earners = {}

local deps -- { Data, Economy, Plots, Tutorial, Quests, Remotes }
local runtimes = {} -- [Player] = { cycles = { [id] = { running, start, finish } }, buying = { [id] = true }, values = {} }

Earners.TICK = 0.1
Earners.REARM_DISTANCE = 5.6 -- so weit darf man sich vom Feld entfernen, bevor das Kaufen stoppt
Earners.BUY_DELAYS = { 0.5, 0.4, 0.3, 0.25, 0.2, 0.15 } -- danach 0.1 s pro Stufe
Earners.MAX_CATCHUP = 50

function Earners.init(dependencies)
	deps = dependencies
end

local function now(): number
	return Workspace:GetServerTimeNow()
end

local function levelOf(data, earnerId: string): number
	return data.Earners[earnerId] or 0
end

local function isAuto(data, earner): boolean
	return data.Owned[earner.managerItem] == true
end

-- Boni, die auf alle Geschaefte wirken (Level, Pets, Investoren, Game Pass)
local function globalMultiplier(player: Player, data): number
	local bonus = deps.Economy.bonusFor(player)
	local levelFactor = 1 + math.clamp(bonus.levelPct or 0, 0, Config.MaxIncomeBonusPct) / 100
	local investors = 1 + (data.Investors or 0) * Config.Rebirth.bonusPerInvestor
	return levelFactor * (bonus.petMultiplier or 1) * investors
end

local function intervalFor(player: Player, earner): number
	local state = deps.Economy.getState(player)
	local turbo = state and state.passes and state.passes.TurboGrill
	return earner.interval * (if turbo then 0.85 else 1)
end

-- Wert pro Durchlauf und Dauer (serverseitig, aus dem Spielstand)
function Earners.valueOf(player: Player, earnerId: string): (number, number)
	local data = deps.Data.get(player)
	local earner = Config.EarnersById[earnerId]
	if not data or not earner then
		return 0, 1
	end
	local level = levelOf(data, earnerId)
	local value = earner.value * Config.levelFactor(level) * Config.earnerItemMultiplier(earnerId, data.Owned) * globalMultiplier(player, data)
	return value, intervalFor(player, earner)
end

-- Einkommen pro Sekunde: auto = nur automatische Geschaefte, total = alle
function Earners.income(player: Player): (number, number)
	local data = deps.Data.get(player)
	if not data then
		return 0, 0
	end
	local auto, total = 0, 0
	for _, earner in Config.Earners do
		if levelOf(data, earner.id) > 0 then
			local value, interval = Earners.valueOf(player, earner.id)
			local perSecond = value / interval
			total += perSecond
			if isAuto(data, earner) then
				auto += perSecond
			end
		end
	end
	return auto, total
end

-------------------------------------------------------------------------------
-- Stationen auf dem Grundstueck
-------------------------------------------------------------------------------
local function stationFolder(player: Player): Instance?
	local index = deps.Plots.getIndex(player)
	local plot = index and deps.Plots.getFolder(index)
	return plot and plot:FindFirstChild("Stations")
end

local function station(player: Player, earnerId: string): Model?
	local folder = stationFolder(player)
	local model = folder and folder:FindFirstChild("Station_" .. earnerId)
	return if model and model:IsA("Model") then model else nil
end
Earners.station = station

-- Attribute der Station = Daten fuer die Anzeige im Client
local function syncStation(player: Player, earner)
	local model = station(player, earner.id)
	local data = deps.Data.get(player)
	local runtime = runtimes[player]
	if not model or not data or not runtime then
		return
	end
	local level = levelOf(data, earner.id)
	local value, interval = Earners.valueOf(player, earner.id)
	local cycle = runtime.cycles[earner.id]
	model:SetAttribute("Level", level)
	model:SetAttribute("Value", value)
	model:SetAttribute("Interval", interval)
	model:SetAttribute("Auto", isAuto(data, earner))
	model:SetAttribute("NextCost", Config.earnerLevelCost(earner.id, level) or -1)
	model:SetAttribute("Running", cycle ~= nil and cycle.running == true)
	model:SetAttribute("CycleStart", cycle and cycle.start or 0)
	model:SetAttribute("CycleEnd", cycle and cycle.finish or 0)
	local prompt = model:FindFirstChild("SellPrompt", true)
	if prompt and prompt:IsA("ProximityPrompt") then
		prompt.Enabled = not isAuto(data, earner)
	end
end

-- Kaufen durch Draufstehen: kauft Stufe um Stufe, solange man auf dem Feld steht
local function startBuying(player: Player, earnerId: string, button: BasePart)
	local runtime = runtimes[player]
	if not runtime or runtime.buying[earnerId] then
		return
	end
	runtime.buying[earnerId] = true
	task.spawn(function()
		local bought = 0
		local nextBuy = os.clock()
		local lastDenied = 0
		while runtimes[player] == runtime and button.Parent do
			local character = player.Character
			local root = character and character:FindFirstChild("HumanoidRootPart")
			if not root or not root:IsA("BasePart") then
				break
			end
			local offset = root.Position - button.Position
			if Vector3.new(offset.X, 0, offset.Z).Magnitude > Earners.REARM_DISTANCE or math.abs(offset.Y) > 9 then
				break
			end
			if os.clock() >= nextBuy then
				local ok, message = Earners.buyLevels(player, earnerId, 1)
				if ok then
					bought += 1
					nextBuy = os.clock() + (Earners.BUY_DELAYS[bought] or 0.1)
				else
					if os.clock() - lastDenied > 3 then
						lastDenied = os.clock()
						deps.Remotes.Effect:FireClient(player, { kind = "padDenied", earnerId = earnerId, plotIndex = deps.Plots.getIndex(player), message = message })
					end
					nextBuy = os.clock() + 0.5
				end
			end
			task.wait(0.05)
		end
		if runtime.buying then
			runtime.buying[earnerId] = nil
		end
	end)
end

-- Stationen fuer alle freigeschalteten Geschaefte anlegen (fehlende nachbauen)
function Earners.refreshStations(player: Player)
	local data = deps.Data.get(player)
	local index = deps.Plots.getIndex(player)
	local plot = index and deps.Plots.getFolder(index)
	if not data or not plot then
		return
	end
	local folder = plot:FindFirstChild("Stations")
	if not folder then
		folder = Instance.new("Folder")
		folder.Name = "Stations"
		folder.Parent = plot
	end
	for _, earner in Config.Earners do
		local unlocked = levelOf(data, earner.id) > 0
		local existing = folder:FindFirstChild("Station_" .. earner.id)
		if not unlocked then
			if existing then
				existing:Destroy()
			end
		elseif not existing then
			local model, prompt, button = deps.Plots.makeStation(folder, index, earner, player.UserId)
			if model then
				prompt.Triggered:Connect(function(who)
					if who == player then
						Earners.startCycle(player, earner.id, true)
					end
				end)
				button.Touched:Connect(function(hit)
					local character = hit.Parent
					if character and Players:GetPlayerFromCharacter(character) == player then
						startBuying(player, earner.id, button)
					end
				end)
			end
		end
		syncStation(player, earner)
	end
end

-------------------------------------------------------------------------------
-- Durchlaeufe
-------------------------------------------------------------------------------
function Earners.startCycle(player: Player, earnerId: string, manual: boolean): boolean
	local runtime = runtimes[player]
	local data = deps.Data.get(player)
	local earner = Config.EarnersById[earnerId]
	if not runtime or not data or not earner or levelOf(data, earnerId) <= 0 then
		return false
	end
	local cycle = runtime.cycles[earnerId]
	if cycle and cycle.running then
		return false
	end
	-- Manuell nur in der Naehe der eigenen Station (Exploit-Schutz)
	if manual then
		local model = station(player, earnerId)
		local base = model and model:FindFirstChild("Base")
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		if not base or not root or ((root :: BasePart).Position - (base :: BasePart).Position).Magnitude > 18 then
			return false
		end
	end
	local _, interval = Earners.valueOf(player, earnerId)
	local start = now()
	runtime.cycles[earnerId] = { running = true, start = start, finish = start + interval, manual = manual }
	syncStation(player, earner)
	return true
end

local function payout(player: Player, earner, cycles: number, manual: boolean)
	local data = deps.Data.get(player)
	if not data then
		return
	end
	local value = Earners.valueOf(player, earner.id)
	local amount = value * cycles
	if amount < 1 then
		return
	end
	if deps.Economy.addMoney(player, amount, "earner") then
		data.LifetimeEarned = (data.LifetimeEarned or 0) + amount
		data.RunEarned = (data.RunEarned or 0) + amount
		local model = station(player, earner.id)
		local base = model and model:FindFirstChild("Base")
		deps.Remotes.SaleFx:FireClient(player, {
			amount = amount,
			position = base and (base :: BasePart).Position + Vector3.new(0, 7, 0) or nil,
			earnerId = earner.id,
			manual = manual,
		})
		deps.Quests.onEvent(player, "earn", amount)
		if earner.id == "stand" then
			data.Stats.Sales += cycles
			deps.Quests.onEvent(player, "sale", cycles)
		end
		if manual then
			data.Stats.ManualServes += 1
			deps.Quests.onEvent(player, "serve", 1)
			deps.Economy.addXP(player, 2, "sale")
			deps.Tutorial.onSale(player)
		else
			data.Stats.Produced += amount
			deps.Quests.onEvent(player, "produce", amount)
		end
	end
end

local function step()
	local t = now()
	for player, runtime in runtimes do
		local data = deps.Data.get(player)
		if data then
			for _, earner in Config.Earners do
				if levelOf(data, earner.id) > 0 then
					local cycle = runtime.cycles[earner.id]
					local auto = isAuto(data, earner)
					if cycle and cycle.running and t >= cycle.finish then
						local interval = math.max(0.05, cycle.finish - cycle.start)
						local count = 1
						if auto then
							-- verpasste Durchlaeufe nachholen (z. B. bei Server-Ruckler), gedeckelt
							count = math.min(Earners.MAX_CATCHUP, 1 + math.floor((t - cycle.finish) / interval))
						end
						payout(player, earner, count, cycle.manual == true)
						if auto and runtimes[player] == runtime then
							local _, newInterval = Earners.valueOf(player, earner.id)
							local start = math.max(cycle.finish + (count - 1) * interval, t - newInterval)
							runtime.cycles[earner.id] = { running = true, start = start, finish = start + newInterval, manual = false }
						else
							runtime.cycles[earner.id] = { running = false, start = 0, finish = 0 }
						end
						syncStation(player, earner)
					elseif auto and not (cycle and cycle.running) then
						Earners.startCycle(player, earner.id, false)
					end
				end
			end
		end
	end
end

-------------------------------------------------------------------------------
-- Stufen kaufen
-------------------------------------------------------------------------------
function Earners.buyLevels(player: Player, earnerId: any, count: number?): (boolean, string)
	if type(earnerId) ~= "string" then
		return false, "Ungültige Anfrage."
	end
	local earner = Config.EarnersById[earnerId]
	local data = deps.Data.get(player)
	if not earner or not data then
		return false, "Unbekanntes Geschäft."
	end
	local level = levelOf(data, earnerId)
	if level <= 0 then
		return false, earner.name .. " ist noch nicht freigeschaltet."
	end
	local n = math.clamp(math.floor(tonumber(count) or 1), 1, 100)
	local cost = Config.earnerLevelsCost(earnerId, level, n)
	if not cost then
		return false, earner.name .. " ist auf der Höchststufe."
	end
	if not deps.Economy.spend(player, cost) then
		return false, string.format("Dir fehlen %s für %s Stufe %d.", Config.formatMoney(cost - data.Money), earner.name, level + 1)
	end
	data.Earners[earnerId] = level + n
	deps.Economy.addXP(player, n, "level")
	Earners.recompute(player)
	deps.Remotes.Effect:FireClient(player, { kind = "earnerLevel", earnerId = earnerId, level = level + n, plotIndex = deps.Plots.getIndex(player) })
	-- Meilenstein: jede 25. Stufe verdoppelt den Wert
	if (level + n) // 25 > level // 25 then
		deps.Economy.notify(player, string.format("⚡ %s Stufe %d: Verdienst verdoppelt!", earner.name, ((level + n) // 25) * 25), "level")
	end
	deps.Tutorial.onPurchase(player, "level:" .. earnerId)
	deps.Quests.refresh(player)
	deps.Economy.pushState(player)
	deps.Data.requestSave(player)
	return true, earner.name .. " Stufe " .. (level + n)
end

-------------------------------------------------------------------------------
-- Kaeufe, Zustand, Offline-Einnahmen
-------------------------------------------------------------------------------
function Earners.onItemPurchased(player: Player, item)
	local data = deps.Data.get(player)
	if not data then
		return
	end
	if item.role == "unlock" and item.earner and levelOf(data, item.earner) <= 0 then
		data.Earners[item.earner] = 1
		local earner = Config.EarnersById[item.earner]
		deps.Economy.notify(player, string.format("%s Neues Geschäft: %s!", earner.icon, earner.name), "stage")
	elseif item.role == "manager" and item.earner then
		local earner = Config.EarnersById[item.earner]
		deps.Economy.notify(player, string.format("🤵 Manager eingestellt: %s läuft jetzt automatisch!", earner.name), "success")
	end
	Earners.recompute(player)
end

-- Werte neu berechnen, Stationen aktualisieren
function Earners.recompute(player: Player)
	if not runtimes[player] then
		return
	end
	Earners.refreshStations(player)
	for _, earner in Config.Earners do
		syncStation(player, earner)
	end
	local auto, total = Earners.income(player)
	player:SetAttribute("IncomeRate", auto)
	player:SetAttribute("IncomeTotal", total)
end

function Earners.snapshot(player: Player)
	local data = deps.Data.get(player)
	if not data then
		return {}
	end
	local list = {}
	for _, earner in Config.Earners do
		local level = levelOf(data, earner.id)
		local value, interval = Earners.valueOf(player, earner.id)
		table.insert(list, {
			id = earner.id,
			level = level,
			value = value,
			interval = interval,
			auto = isAuto(data, earner),
			nextCost = Config.earnerLevelCost(earner.id, level),
			multiplier = Config.earnerItemMultiplier(earner.id, data.Owned),
		})
	end
	return list
end

function Earners.setup(player: Player)
	runtimes[player] = { cycles = {}, buying = {} }
	local data = deps.Data.get(player)
	if not data then
		return
	end
	-- Offline-Einnahmen (nur automatische Geschaefte, Anteil und Dauer gedeckelt)
	local last = data.LastOnline or 0
	local away = os.time() - last
	if last > 0 and away >= Config.Offline.minSeconds then
		local seconds = math.min(away, Config.Offline.maxSeconds)
		local auto = Earners.income(player)
		local amount = math.floor(auto * seconds * Config.Offline.rate)
		if amount >= 1 and deps.Economy.addMoney(player, amount, "offline") then
			data.LifetimeEarned = (data.LifetimeEarned or 0) + amount
			data.RunEarned = (data.RunEarned or 0) + amount
			deps.Remotes.Effect:FireClient(player, { kind = "offline", amount = amount, seconds = seconds })
		end
	end
	data.LastOnline = os.time()
	Earners.recompute(player)
end

-- Rebirth: alles Geschaeftliche zuruecksetzen
function Earners.reset(player: Player)
	local runtime = runtimes[player]
	if runtime then
		runtime.cycles = {}
	end
	local folder = stationFolder(player)
	if folder then
		folder:ClearAllChildren()
	end
end

function Earners.cleanup(player: Player)
	local data = deps.Data.get(player)
	if data then
		data.LastOnline = os.time()
	end
	runtimes[player] = nil
end

function Earners.start()
	task.spawn(function()
		local lastStamp = os.clock()
		while true do
			task.wait(Earners.TICK)
			local ok, err = pcall(step)
			if not ok then
				warn("[KebabEarners] " .. tostring(err))
			end
			-- Zeitstempel fuer Offline-Einnahmen (falls der Server abstuerzt)
			if os.clock() - lastStamp > 30 then
				lastStamp = os.clock()
				for player in runtimes do
					local data = deps.Data.get(player)
					if data then
						data.LastOnline = os.time()
					end
				end
			end
		end
	end)
end

return Earners
