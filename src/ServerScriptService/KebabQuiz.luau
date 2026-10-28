--[[
	KebabQuiz  (ModuleScript)
	Ort: ServerScriptService > KebabQuiz

	Quiz-System (komplett serverseitig gesteuert):
	  * Der Server waehlt die Frage, mischt die Antworten und merkt sich die
	    offene Frage. Der Client sieht nie, welche Antwort richtig ist.
	  * Antwort wird nur akzeptiert, wenn eine Frage offen ist, nicht zu schnell
	    (unter 1,5 s) und nicht zu spaet (90 s) geantwortet wurde.
	  * Belohnung (Geld + XP) gibt es fuer jede Frage nur EINMAL (data.Quiz.Rewarded).
	  * Nach jeder Antwort gilt ein Cooldown (data.Quiz.NextAt, auch gespeichert).
	  * Sind alle Fragen beantwortet, kann man im Uebungsmodus weiterspielen
	    (kleine XP, kein Geld) – kein Geld-Farming moeglich.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("KebabConfig"))
local Questions = require(script.Parent:WaitForChild("KebabQuizData"))

local Quiz = {}

Quiz.COOLDOWN = 20 -- Sekunden nach jeder Antwort
Quiz.MIN_ANSWER_TIME = 1.5
Quiz.ANSWER_TIMEOUT = 90
Quiz.PRACTICE_XP = 5

local DIFFICULTY = {
	[1] = { name = "Leicht", incomeSeconds = 45, minMoney = 100, xp = Config.XP.quizEasy },
	[2] = { name = "Mittel", incomeSeconds = 90, minMoney = 250, xp = Config.XP.quizMedium },
	[3] = { name = "Schwer", incomeSeconds = 180, minMoney = 600, xp = Config.XP.quizHard },
}

local deps -- { Data, Economy, Quests }
local pending = {} -- [Player] = { question, order, issuedAt, practice }
local rng = Random.new()

local byId = {}
for _, q in Questions do
	assert(not byId[q.id], "Doppelte Quiz-ID " .. q.id)
	assert(q.answers[q.correct], "Ungueltige Loesung bei " .. q.id)
	byId[q.id] = q
end

function Quiz.init(dependencies)
	deps = dependencies
end

local function rewardFor(player: Player, question): number
	local info = DIFFICULTY[question.difficulty]
	local stats = deps.Economy.getStats(player)
	local income = stats and stats.estimatedIncome or 0
	return math.max(info.minMoney, math.floor(income * info.incomeSeconds))
end

local function countRewarded(data): number
	local n = 0
	for id in data.Quiz.Rewarded do
		if byId[id] then
			n += 1
		end
	end
	return n
end

function Quiz.snapshot(player: Player)
	local data = deps.Data.get(player)
	if not data then
		return { total = #Questions, rewarded = 0, nextIn = 0 }
	end
	return {
		total = #Questions,
		rewarded = countRewarded(data),
		correct = data.Stats.QuizCorrect,
		nextIn = math.max(0, data.Quiz.NextAt - os.time()),
	}
end

local function present(entry)
	local q = entry.question
	local answers = {}
	for i, original in entry.order do
		answers[i] = q.answers[original]
	end
	return {
		ok = true,
		question = q.question,
		answers = answers,
		difficulty = q.difficulty,
		difficultyName = DIFFICULTY[q.difficulty].name,
		topic = q.topic,
		practice = entry.practice,
		rewardMoney = entry.practice and 0 or entry.rewardMoney,
		rewardXP = entry.practice and Quiz.PRACTICE_XP or DIFFICULTY[q.difficulty].xp,
	}
end

-- Neue Frage anfordern. difficulty: 1/2/3 oder nil (beliebig)
function Quiz.start(player: Player, difficulty: any)
	local data = deps.Data.get(player)
	if not data then
		return { ok = false, message = "Dein Spielstand wird noch geladen." }
	end
	local wait = data.Quiz.NextAt - os.time()
	if wait > 0 then
		return { ok = false, message = string.format("Nächste Frage in %d Sekunden.", wait), nextIn = wait }
	end
	-- Offene Frage weiterverwenden (kein "Neu wuerfeln" bis eine leichte kommt)
	local open = pending[player]
	if open and os.clock() - open.issuedAt < Quiz.ANSWER_TIMEOUT then
		return present(open)
	end
	if difficulty ~= nil and not DIFFICULTY[difficulty] then
		difficulty = nil
	end
	local candidates = {}
	for _, q in Questions do
		if not data.Quiz.Rewarded[q.id] and (difficulty == nil or q.difficulty == difficulty) then
			table.insert(candidates, q)
		end
	end
	local practice = false
	if #candidates == 0 then
		-- alle (passenden) Fragen schon belohnt -> Uebungsmodus
		practice = true
		for _, q in Questions do
			if difficulty == nil or q.difficulty == difficulty then
				table.insert(candidates, q)
			end
		end
	end
	local question = candidates[rng:NextInteger(1, #candidates)]
	local order = {}
	for i = 1, #question.answers do
		order[i] = i
	end
	for i = #order, 2, -1 do
		local j = rng:NextInteger(1, i)
		order[i], order[j] = order[j], order[i]
	end
	local entry = { question = question, order = order, issuedAt = os.clock(), practice = practice }
	entry.rewardMoney = rewardFor(player, question)
	pending[player] = entry
	return present(entry)
end

-- Antwort pruefen. choice = Nummer der angezeigten Antwort (1..n)
function Quiz.answer(player: Player, choice: any)
	local data = deps.Data.get(player)
	local entry = pending[player]
	if not data then
		return { ok = false, message = "Dein Spielstand wird noch geladen." }
	end
	if not entry then
		return { ok = false, message = "Es ist keine Frage offen." }
	end
	if type(choice) ~= "number" or choice ~= math.floor(choice) or choice < 1 or choice > #entry.order then
		return { ok = false, message = "Ungültige Antwort." }
	end
	local elapsed = os.clock() - entry.issuedAt
	if elapsed < Quiz.MIN_ANSWER_TIME then
		return { ok = false, message = "Lies die Frage in Ruhe – nicht so schnell!" }
	end
	pending[player] = nil
	if elapsed > Quiz.ANSWER_TIMEOUT then
		data.Quiz.NextAt = os.time() + Quiz.COOLDOWN
		return { ok = false, message = "Die Zeit ist abgelaufen. Versuch es gleich noch einmal.", nextIn = Quiz.COOLDOWN }
	end

	local question = entry.question
	local correct = entry.order[choice] == question.correct
	local correctIndex = table.find(entry.order, question.correct)
	data.Quiz.NextAt = os.time() + Quiz.COOLDOWN
	data.Stats.QuizAnswered += 1

	local result = {
		ok = true,
		correct = correct,
		correctIndex = correctIndex,
		explanation = question.explanation,
		rewardMoney = 0,
		rewardXP = 0,
		nextIn = Quiz.COOLDOWN,
	}
	if correct then
		data.Stats.QuizCorrect += 1
		deps.Quests.onEvent(player, "quiz", 1)
		if not entry.practice and not data.Quiz.Rewarded[question.id] then
			data.Quiz.Rewarded[question.id] = true -- erst sperren, dann belohnen
			result.rewardMoney = entry.rewardMoney
			result.rewardXP = DIFFICULTY[question.difficulty].xp
			deps.Economy.reward(player, result.rewardMoney, result.rewardXP, "Quiz richtig")
		else
			result.rewardXP = deps.Economy.addXP(player, Quiz.PRACTICE_XP, "quiz")
		end
		deps.Quests.refresh(player)
		deps.Data.requestSave(player)
	end
	deps.Economy.pushState(player)
	return result
end

function Quiz.cleanup(player: Player)
	pending[player] = nil
end

return Quiz
