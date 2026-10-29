--[[
	KebabDaily  (ModuleScript)
	Ort: ServerScriptService > KebabDaily

	Taeglicher Bonus mit 7-Tage-Reihe.
	Idee aus der angehaengten Datei "DailyReward1.0" – dort war die Logik aber
	unsicher (zwei schnelle Klicks = doppelte Belohnung, eigener DataStore mit
	SetAsync bei jeder Geldaenderung, Kick bei zu fruehem Klick). Hier neu und
	sicher umgesetzt:
	  * Alles serverseitig im normalen Spielstand (KebabData), kein zweiter
	    DataStore und keine Wartezeit zwischen Pruefen und Gutschreiben –
	    deshalb ist doppeltes Abholen unmoeglich.
	  * Zuerst wird der Tag als abgeholt markiert, dann belohnt.
	  * Ein Kalendertag (UTC) = ein Bonus. Wer am Folgetag wiederkommt, steigt
	    in der Reihe auf (Tag 1 .. 7, danach von vorn); nach einer Luecke
	    beginnt die Reihe wieder bei Tag 1.
	  * Hoehe waechst mit dem aktuellen Einkommen (Config.dailyReward).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("KebabConfig"))

local Daily = {}

Daily.DAY_SECONDS = 86400

local deps -- { Data, Economy }

function Daily.init(dependencies)
	deps = dependencies
end

-- austauschbar fuer Tests
function Daily.now(): number
	return os.time()
end

local function today(): number
	return math.floor(Daily.now() / Daily.DAY_SECONDS)
end

-- Welcher Tag der Reihe als naechstes dran ist (nur gueltig, wenn heute frei)
local function nextStreakDay(daily, day: number): number
	if daily.LastDay == day - 1 and daily.Streak >= 1 then
		return daily.Streak % #Config.DailyRewards + 1
	end
	return 1
end

function Daily.snapshot(player: Player)
	local data = deps.Data.get(player)
	local stats = deps.Economy.getStats(player)
	if not data or not stats then
		return nil
	end
	local day = today()
	local available = data.Daily.LastDay < day
	local current = if available then nextStreakDay(data.Daily, day) else math.max(1, data.Daily.Streak)
	local rewards = {}
	for i in Config.DailyRewards do
		local money, xp = Config.dailyReward(i, stats.estimatedIncome)
		rewards[i] = { money = money, xp = xp }
	end
	return {
		available = available,
		day = current,
		nextIn = (day + 1) * Daily.DAY_SECONDS - Daily.now(),
		rewards = rewards,
	}
end

function Daily.claim(player: Player): (boolean, string, { [string]: any }?)
	local data = deps.Data.get(player)
	local stats = deps.Economy.getStats(player)
	if not data or not stats then
		return false, "Dein Spielstand wird noch geladen."
	end
	local day = today()
	if data.Daily.LastDay >= day then
		return false, "Heute schon abgeholt – morgen gibt es den nächsten Bonus!"
	end
	local streakDay = nextStreakDay(data.Daily, day)
	-- zuerst markieren, dann belohnen
	data.Daily.LastDay = day
	data.Daily.Streak = streakDay
	local money, xp = Config.dailyReward(streakDay, stats.estimatedIncome)
	deps.Economy.reward(player, money, xp, "Tagesbonus (Tag " .. streakDay .. ")")
	deps.Data.requestSave(player)
	deps.Economy.pushState(player)
	return true, "Tagesbonus erhalten!", { day = streakDay, money = money, xp = xp }
end

return Daily
