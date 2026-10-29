--[[
	KebabQuestConfig  (ModuleScript)
	Ort: ReplicatedStorage > KebabQuestConfig

	Quests (Aufgaben). Zwei Arten:

	1) Meilensteine (einmalig): Der Fortschritt wird aus dauerhaften, vom
	   Server gezaehlten Werten berechnet (Verkaeufe, Stufe, Besitz ...).
	   Belohnung kann genau EINMAL abgeholt werden.

	2) Wiederholbare Aufgaben: Fortschritt wird ab Beginn einer "Runde" vom
	   Server gezaehlt. Nach dem Abholen startet nach einer Wartezeit eine neue
	   Runde mit neuem Ziel. Pro Runde gibt es genau eine Belohnung.

	Bedingungstypen (Meilensteine):
	  stat     data.Stats[key] >= target  (Sales, ManualServes, Produced, QuizCorrect, TotalEarned)
	  owned    Item "key" gekauft
	  stage    Unternehmensstufe >= target
	  category Anzahl gekaufter Items der Kategorie "key" >= target
	  staff    Anzahl Mitarbeiter >= target
	  pets     Anzahl verschiedener entdeckter Pet-Arten >= target
	  hatched  Anzahl geoeffneter Eier >= target
	  upgrades gekaufte Geschaeftsstufen (ueber Stufe 1 hinaus) >= target
	  managers eingestellte Manager >= target
	  rebirths Anzahl Rebirths >= target
	Geld-Belohnung = max(money, Einkommen pro Sekunde x 60)
]]

local QuestConfig = {}

QuestConfig.RepeatCooldown = 5 * 60 -- Sekunden bis zur naechsten Runde einer wiederholbaren Aufgabe

QuestConfig.Milestones = {
	{ id = "m_stand", name = "Der erste Stand", desc = "Baue deinen ersten Dönerstand.", kind = "owned", key = "stand", target = 1, money = 60, xp = 25 },
	{ id = "m_sell5", name = "Die ersten Kunden", desc = "Verkaufe deine ersten 5 Döner am Dönerstand.", kind = "stat", key = "Sales", target = 5, money = 50, xp = 15 },
	{ id = "m_earn500", name = "Erste Einnahmen", desc = "Verdiene insgesamt $500.", kind = "stat", key = "TotalEarned", target = 500, money = 120, xp = 25 },
	{ id = "m_upgrade1", name = "Besser als gestern", desc = "Stell dich auf das Feld einer Geschäfts-Station und kauf eine Stufe.", kind = "upgrades", target = 1, money = 100, xp = 20 },
	{ id = "m_sell25", name = "Erste Stammkunden", desc = "Verkaufe insgesamt 25 Döner.", kind = "stat", key = "Sales", target = 25, money = 150, xp = 40 },
	{ id = "m_machine", name = "Technik-Fan", desc = "Kaufe deine erste Maschine.", kind = "category", key = "Maschinen", target = 1, money = 200, xp = 40 },
	{ id = "m_staff1", name = "Chef sein", desc = "Stelle deinen ersten Mitarbeiter ein.", kind = "staff", target = 1, money = 300, xp = 50 },
	{ id = "m_serve50", name = "Mit Herz bedient", desc = "Starte 50 Verkäufe selbst (Taste E an einer Station).", kind = "stat", key = "ManualServes", target = 50, money = 500, xp = 60 },
	{ id = "m_shop", name = "Ein richtiger Laden", desc = "Erweitere deinen Stand zum Dönerladen.", kind = "owned", key = "shop", target = 1, money = 800, xp = 80 },
	{ id = "m_pet", name = "Bester Freund", desc = "Öffne dein erstes Ei am Brunnen.", kind = "hatched", target = 1, money = 600, xp = 60 },
	{ id = "m_quiz5", name = "Döner-Experte", desc = "Beantworte 5 Quizfragen richtig.", kind = "stat", key = "QuizCorrect", target = 5, money = 1000, xp = 100 },
	{ id = "m_sell500", name = "Beliebt in der Stadt", desc = "Verkaufe insgesamt 500 Döner.", kind = "stat", key = "Sales", target = 500, money = 3000, xp = 120 },
	{ id = "m_stage3", name = "Profi in der Küche", desc = "Erreiche Unternehmensstufe 3.", kind = "stage", target = 3, money = 5000, xp = 150 },
	{ id = "m_staff4", name = "Starkes Team", desc = "Beschäftige 4 Mitarbeiter.", kind = "staff", target = 4, money = 12000, xp = 180 },
	{ id = "m_stage4", name = "Restaurantbesitzer", desc = "Erreiche Unternehmensstufe 4.", kind = "stage", target = 4, money = 20000, xp = 220 },
	{ id = "m_storage", name = "Volle Lager", desc = "Schalte das Kühlhaus & Zutatenlager frei.", kind = "owned", key = "cold_storage", target = 1, money = 40000, xp = 260 },
	{ id = "m_produce", name = "Produktionsstart", desc = "Produziere Waren im Wert von $250.000.", kind = "stat", key = "Produced", target = 250000, money = 60000, xp = 300 },
	{ id = "m_factory", name = "Fabrikant", desc = "Schalte die Dönerfabrik frei.", kind = "owned", key = "factory", target = 1, money = 200000, xp = 400 },
	{ id = "m_quiz20", name = "Wandelndes Lexikon", desc = "Beantworte 20 Quizfragen richtig.", kind = "stat", key = "QuizCorrect", target = 20, money = 150000, xp = 400 },
	{ id = "m_stage7", name = "Logistik-Profi", desc = "Erreiche Unternehmensstufe 7.", kind = "stage", target = 7, money = 500000, xp = 500 },
	{ id = "m_earn10m", name = "Millionär", desc = "Verdiene insgesamt $10 Mio.", kind = "stat", key = "TotalEarned", target = 10000000, money = 1000000, xp = 600 },
	{ id = "m_earn1b", name = "Milliardär", desc = "Verdiene insgesamt $1 Mrd.", kind = "stat", key = "TotalEarned", target = 1e9, money = 5000000, xp = 800 },
	{ id = "m_manager4", name = "Chefetage", desc = "Stelle 4 Manager ein – vier Geschäfte laufen automatisch.", kind = "managers", target = 4, money = 2000000, xp = 700 },
	{ id = "m_rebirth", name = "Doppelt so stark", desc = "Mache deinen ersten Rebirth (×2 auf alle Geschäfte).", kind = "rebirths", target = 1, money = 1000, xp = 1000 },
	{ id = "m_pets5", name = "Pet-Sammler", desc = "Entdecke 5 verschiedene Pets.", kind = "pets", target = 5, money = 750000, xp = 600 },
	{ id = "m_stage9", name = "Dönerkaiser", desc = "Erreiche Unternehmensstufe 9 – das Dönerimperium.", kind = "stage", target = 9, money = 5000000, xp = 1500 },
}

--[[
	Wiederholbare Aufgaben. event = welches Server-Ereignis zaehlt:
	  sale     jeder Durchlauf des Doenerstands
	  serve    Durchlauf, den der Spieler selbst startet (Taste E)
	  earn     verdientes Geld aller Geschaefte
	  produce  Geld aus automatisch laufenden Geschaeften (mit Manager)
	  quiz     richtig beantwortete Quizfrage
	Ziel und Belohnung haengen von der aktuellen Stufe/dem Einkommen ab und
	werden vom Server beim Start einer Runde festgelegt.
]]
QuestConfig.Repeatables = {
	{ id = "r_sell", name = "Dönerschicht", event = "sale", minStage = 1, xp = 30, desc = "Verkaufe %s Döner." },
	{ id = "r_serve", name = "Persönlicher Service", event = "serve", minStage = 1, xp = 30, desc = "Starte %s Verkäufe selbst (Taste E an einer Station)." },
	{ id = "r_earn", name = "Umsatzziel", event = "earn", minStage = 1, xp = 40, desc = "Verdiene %s." },
	{ id = "r_quiz", name = "Wissensdurst", event = "quiz", minStage = 1, xp = 40, desc = "Beantworte %s Quizfragen richtig." },
	{ id = "r_produce", name = "Volle Produktion", event = "produce", minStage = 5, xp = 60, desc = "Produziere Waren im Wert von %s." },
}

QuestConfig.MilestonesById = {}
for _, quest in QuestConfig.Milestones do
	assert(not QuestConfig.MilestonesById[quest.id], "Doppelte Quest " .. quest.id)
	QuestConfig.MilestonesById[quest.id] = quest
end
QuestConfig.RepeatablesById = {}
for _, quest in QuestConfig.Repeatables do
	QuestConfig.RepeatablesById[quest.id] = quest
end

--[[
	Ziel und Belohnung einer neuen Runde (Server ruft das beim Rundenstart auf).
	stage = aktuelle Stufe, income = geschaetztes Einkommen pro Sekunde,
	saleValue = Wert eines Verkaufs
]]
function QuestConfig.roundFor(quest, stage: number, income: number, saleValue: number, passivePerSec: number): (number, number)
	stage = math.max(stage, 1)
	income = math.max(income, 2)
	if quest.event == "sale" then
		local target = 10 + stage * 5
		return target, math.max(100, math.floor(target * math.max(saleValue, 10) * 1.2))
	elseif quest.event == "serve" then
		local target = 5 + stage
		return target, math.max(120, math.floor(target * math.max(saleValue, 10) * 2))
	elseif quest.event == "earn" then
		local target = math.max(1000, math.floor(income * 240 / 100 + 0.5) * 100)
		return target, math.max(150, math.floor(target * 0.15))
	elseif quest.event == "quiz" then
		return 2, math.max(200, math.floor(income * 60))
	elseif quest.event == "produce" then
		local target = math.max(10000, math.floor(passivePerSec * 300 / 1000 + 0.5) * 1000)
		return target, math.floor(target * 0.15)
	end
	return 1, 100
end

return QuestConfig
