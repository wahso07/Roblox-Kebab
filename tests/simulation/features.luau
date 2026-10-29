-- Quests, Quiz, Pets, Team-Einteilung (fruehe Phase, Stufe 1-2)
local Sim = ...
local check, invoke, state = Sim.check, Sim.invoke, Sim.statef
local alice = Sim.alice
local SSS = Sim.getService("ServerScriptService")
local req = Sim.makeEnv(nil).require
local Data = req(SSS.KebabData)
local Quests = req(SSS.KebabQuests)
local QuizData = req(SSS.KebabQuizData)
local Quiz = req(SSS.KebabQuiz)
local errorsBefore = #Sim.errors
local data = Data.get(alice)
-- Geld ohne Einnahmen (automatische Geschaefte erhoehen Money und TotalEarned gleich)
local function spendable()
	return data.Money - data.TotalEarned
end

-------------------------------------------------------------------------------
-- Quests
-------------------------------------------------------------------------------
local q = invoke("GetQuests").quests
check(q and #q.milestones >= 40 and #q.session >= 6, "quest snapshot has milestones and session tasks: " .. #q.milestones .. "/" .. #(q.session or {}))
local function findQuest(list, id)
	for _, e in list do
		if e.id == id then
			return e
		end
	end
	return nil
end
local mStand = findQuest(q.milestones, "m_stand")
check(mStand and mStand.done and not mStand.claimed, "first milestone done, not yet claimed")
check(q.claimable >= 1 and alice:GetAttribute("QuestsClaimable") == q.claimable, "claimable count + attribute")
local money0 = data.Money
local r = invoke("ClaimQuest", { id = "m_stand" })
check(r.ok, "claim milestone: " .. tostring(r.message))
check(data.Money > money0, "milestone paid money")
r = invoke("ClaimQuest", { id = "m_stand" })
check(not r.ok, "milestone cannot be claimed twice")
r = invoke("ClaimQuest", { id = "m_pets20" })
check(not r.ok, "unfinished milestone rejected")
check(not invoke("ClaimQuest", { id = "nope" }).ok and not invoke("ClaimQuest", { id = 5 }).ok and not invoke("ClaimQuest", nil).ok, "bad quest ids rejected")
-- Sitzungsaufgaben werden nicht gespeichert
check(data.Quests.Rounds == nil, "session tasks are not part of the saved data")

-- Sitzungsaufgabe: Fortschritt nur durch Server-Ereignisse, einmal pro Sitzung
local sell = findQuest(q.session, "s_sell")
check(sell and sell.available and sell.target > 0, "session task s_sell available")
local function sessionEntry(id)
	return findQuest(invoke("GetQuests").quests.session, id)
end
-- (nach den vorherigen Tests kann sie schon erfuellt sein -> nur pruefen, wenn offen)
if not sessionEntry("s_sell").done then
	r = invoke("ClaimQuest", { id = "s_sell" })
	check(not r.ok, "unfinished session task rejected")
end
Quests.onEvent(alice, "sale", 1e6)
check(sessionEntry("s_sell").done, "progress reaches target")
money0 = data.Money
r = invoke("ClaimQuest", { id = "s_sell" })
check(r.ok and data.Money > money0, "session reward paid")
money0 = data.Money
r = invoke("ClaimQuest", { id = "s_sell" })
check(not r.ok and data.Money == money0, "session task not paid twice")
Quests.onEvent(alice, "sale", 999)
Sim.advance(400, 1)
Quests.refresh(alice, true)
local again = sessionEntry("s_sell")
check(again.claimed and again.done, "session task stays claimed for the rest of the session (also after waiting)")
check(not invoke("ClaimQuest", { id = "s_sell" }).ok, "still no second reward after waiting")
-- neuer Beitritt = neue Sitzung: Aufgaben beginnen von vorne
Quests.cleanup(alice)
Quests.setup(alice)
local fresh = sessionEntry("s_sell")
check(fresh and fresh.available and not fresh.claimed and fresh.progress < fresh.target, "new session: task starts over (" .. tostring(fresh and fresh.progress) .. ")")
local mAgain = findQuest(invoke("GetQuests").quests.milestones, "m_stand")
check(mAgain.claimed and not invoke("ClaimQuest", { id = "m_stand" }).ok, "milestone stays claimed in a new session")
-- Neue Ereignisarten zaehlen
Quests.onEvent(alice, "level", 3)
check(sessionEntry("s_levels").progress == 3, "levels count for the session task")
Quests.onEvent(alice, "purchase", 1)
local build = sessionEntry("s_build")
check(build and build.progress == 1, "purchases count for the session task")
-- ungueltige Mengen werden ignoriert
Quests.onEvent(alice, "level", 0 / 0)
Quests.onEvent(alice, "level", -5)
check(sessionEntry("s_levels").progress == 3, "invalid amounts ignored")
-- Voraussetzung: "Volle Produktion" erst mit Manager
local produce = sessionEntry("s_produce")
local hasManager = false
for _, earner in Sim.Config.Earners do
	if data.Owned[earner.managerItem] then
		hasManager = true
	end
end
check(produce.available == hasManager, "produce task depends on a manager")
if not produce.available then
	check(not invoke("ClaimQuest", { id = "s_produce" }).ok, "locked session task cannot be claimed")
end

-------------------------------------------------------------------------------
-- Quiz
-------------------------------------------------------------------------------
local function correctIndex(question)
	for _, qd in QuizData do
		if qd.question == question.question then
			local answerText = qd.answers[qd.correct]
			return table.find(question.answers, answerText)
		end
	end
	return nil
end
-- der UI-Klicktest hat evtl. schon eine Frage gestartet/beantwortet
Sim.advance(Quiz.COOLDOWN + 1, 1)
Quiz.cleanup(alice)
check(not invoke("QuizAnswer", { choice = 1 }).ok, "answer without question rejected")
local question = invoke("QuizStart", { difficulty = 1 })
if not question.ok then print("quiz start:", question.message) end
check(question.ok and type(question.question) == "string" and #question.answers >= 3, "quiz question delivered")
check(question.correct == nil and question.correctIndex == nil, "solution not sent to client")
local again = invoke("QuizStart", { difficulty = 3 })
check(again.ok and again.question == question.question, "open question is kept (no rerolling)")
r = invoke("QuizAnswer", { choice = 1 })
check(not r.ok and string.find(r.message, "schnell"), "too fast answer rejected")
Sim.advance(2)
check(not invoke("QuizAnswer", { choice = 99 }).ok and not invoke("QuizAnswer", { choice = "a" }).ok, "invalid choice rejected")
local idx = correctIndex(question)
check(idx ~= nil, "test finds correct answer")
money0 = data.Money
local xp0 = data.XP
r = invoke("QuizAnswer", { choice = idx })
check(r.ok and r.correct and r.correctIndex == idx and type(r.explanation) == "string", "correct answer recognised")
check(r.rewardMoney > 0 and data.Money >= money0 + r.rewardMoney - 1, "correct answer pays money")
check(data.XP > xp0 or data.XP < xp0, "correct answer gives XP (xp changed, level-up resets rest)")
check(data.Stats.QuizCorrect >= 1, "quiz stat counted")
r = invoke("QuizStart", {})
check(not r.ok and r.nextIn and r.nextIn > 0, "cooldown after answer")
Sim.advance(21, 1)
question = invoke("QuizStart", {})
check(question.ok, "new question after cooldown")
Sim.advance(2)
idx = correctIndex(question)
local wrong = idx == 1 and 2 or 1
money0 = spendable()
r = invoke("QuizAnswer", { choice = wrong })
check(r.ok and not r.correct and r.correctIndex == idx and r.rewardMoney == 0 and spendable() == money0, "wrong answer: feedback, no reward")
-- Jede Frage nur einmal belohnt -> Uebungsmodus
local savedRewarded = table.clone(data.Quiz.Rewarded)
for _, qd in QuizData do
	data.Quiz.Rewarded[qd.id] = true
end
Sim.advance(21, 1)
question = invoke("QuizStart", {})
check(question.ok and question.practice and question.rewardMoney == 0, "all rewarded -> practice mode")
Sim.advance(2)
money0 = spendable()
r = invoke("QuizAnswer", { choice = correctIndex(question) })
check(r.ok and r.correct and r.rewardMoney == 0 and spendable() == money0, "practice pays no money")
data.Quiz.Rewarded = savedRewarded
check(state().quiz.rewarded >= 1, "quiz snapshot counts rewarded")
-- Zeitlimit
Sim.advance(21, 1)
question = invoke("QuizStart", {})
Sim.advance(95, 1)
r = invoke("QuizAnswer", { choice = 1 })
check(not r.ok and r.nextIn, "timed out answer rejected")

-------------------------------------------------------------------------------
-- Eier & Pets (fruehe Phase): keine Stufen-Sperre mehr, aber nur am Ei-Stand
-------------------------------------------------------------------------------
local stage = state().stats.stage
check(stage < 3, "test runs early (stage " .. stage .. ")")
local moneyBefore = spendable()
r = invoke("EggHatch", { egg = "basic", requestId = "early-1" })
check(not r.ok and string.find(r.message, "Ei-Stand", 1, true) ~= nil, "egg away from the stand rejected: " .. tostring(r.message))
check(spendable() == moneyBefore and data.Pets.Hatched == 0, "rejected egg costs nothing")
for _, bad in { "nope", 5, nil, {}, "legendary\0" } do
	check(not invoke("EggHatch", { egg = bad }).ok, "invalid egg rejected: " .. tostring(bad))
end
check(not invoke("EggHatch", nil).ok, "missing payload rejected")
check(not invoke("PetEquip", { uid = "p999" }).ok and not invoke("PetEquip", { uid = 7 }).ok, "unknown pet uid rejected")
-- Testaufbau: zwei Pets direkt ins Inventar legen (wie nach einer Ziehung)
data.Pets.Inventory.p901 = { Id = "dog", Egg = "basic", Rarity = "Common", Multiplier = 1.05, At = 0 }
data.Pets.Inventory.p902 = { Id = "cat", Egg = "basic", Rarity = "Uncommon", Multiplier = 1.1, At = 0 }
local Earners = Sim.makeEnv(nil).require(Sim.getService("ServerScriptService").KebabEarners)
local before = Earners.valueOf(alice, "stand")
r = invoke("PetEquip", { uid = "p901" })
check(r.ok and alice:GetAttribute("EquippedPets") == "dog", "equip by uid")
check(math.abs(state().bonus.petMultiplier - 1.05) < 1e-9, "single pet multiplier x1.05")
check(math.abs(Earners.valueOf(alice, "stand") / before - 1.05) < 1e-6, "multiplier affects the business value")
check(not invoke("PetEquip", { uid = "p901" }).ok, "already equipped")
check(invoke("PetEquip", { uid = "p902" }).ok, "equip second pet")
check(math.abs(state().bonus.petMultiplier - 1.15) < 1e-9, "pets add up (1 + 0.05 + 0.10), not multiply: " .. state().bonus.petMultiplier)
check(not invoke("PetRelease", { uid = "p901" }).ok, "equipped pet cannot be released")
r = invoke("PetUnequip", { uid = "p902" })
check(r.ok and alice:GetAttribute("EquippedPets") == "dog", "unequip")
check(not invoke("PetUnequip", { uid = "p902" }).ok, "cannot unequip twice")
check(invoke("PetEquip", { uid = "p902" }).ok, "re-equip")
check(alice:GetAttribute("EquippedPets") == "dog,cat", "two pets equipped: " .. tostring(alice:GetAttribute("EquippedPets")))

-- Client: Pets erscheinen und folgen
Sim.advance(1)
local petFolder = Sim.Workspace:FindFirstChild("KebabPets_Local")
check(petFolder ~= nil, "client pet folder")
local catModel = petFolder and petFolder:FindFirstChild("Alice_cat")
local dogModel = petFolder and petFolder:FindFirstChild("Alice_dog")
check(catModel ~= nil and dogModel ~= nil, "client shows equipped pets")
local root = alice.Character.HumanoidRootPart
Sim.Workspace.CurrentCamera.CFrame = root.CFrame * Sim.CFrame.new(0, 10, 20)
Sim.advance(1)
if catModel then
	local d0 = (catModel:GetPivot().Position - root.Position).Magnitude
	check(d0 < 9, "pet near owner (" .. math.floor(d0) .. ")")
	alice.Character:PivotTo(root.CFrame * Sim.CFrame.new(0, 0, -30))
	Sim.advance(0.2)
	local mid = (catModel:GetPivot().Position - root.Position).Magnitude
	Sim.advance(2)
	local d1 = (catModel:GetPivot().Position - root.Position).Magnitude
	check(mid > d1 and d1 < 9, string.format("pet follows smoothly (%.1f -> %.1f)", mid, d1))
	check(catModel:GetPivot().Position.Y > -0.5, "pet not below ground")
	for _, p in catModel:GetDescendants() do
		if Sim.isA(p.ClassName, "BasePart") and (p.CanCollide or not p.Anchored) then
			check(false, "pet part must be anchored and non-colliding: " .. p.Name)
			break
		end
	end
end
-- fremde Pets ausblenden
alice:SetAttribute("KS_ShowPets", false)
Sim.advance(0.5)
check(petFolder:FindFirstChild("Alice_cat") ~= nil, "own pets stay visible when others are hidden")
alice:SetAttribute("KS_ShowPets", true)
r = invoke("SaveSettings", { ShowPets = false })
check(r.ok and data.Settings.ShowPets == false, "ShowPets setting saved")
invoke("SaveSettings", { ShowPets = true })
-- Ei-Station: kein "gesperrt" mehr, nur Name und Preis auf dem Schild
local station = Sim.Workspace.KebabWorld.PetPlaza.EggStation_basic
local lockedText = false
for _, x in station:GetDescendants() do
	if (x.ClassName == "TextLabel") and string.find(x.Text, "Stufe", 1, true) then
		lockedText = true
	end
end
check(not lockedText, "egg station shows no stage lock")

-------------------------------------------------------------------------------
-- Team-Einteilung (Theke / Kueche)
-------------------------------------------------------------------------------
local st = state()
check(not invoke("SetStaffCounter", { value = 99 }).ok and not invoke("SetStaffCounter", { value = "x" }).ok, "invalid staff counter rejected")
if st.stats.staff > 0 then
	check(invoke("SetStaffCounter", { value = 0 }).ok and state().stats.servingStaff == 0, "all staff to kitchen")
end
check(invoke("SetStaffCounter", { value = -1 }).ok and state().staffCounter == -1, "staff back to automatic")

check(#Sim.errors == errorsBefore, "no errors in feature tests")
for i = errorsBefore + 1, #Sim.errors do
	print("  feature error: " .. tostring(Sim.errors[i]))
end
