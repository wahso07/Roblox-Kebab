--[[
	KebabQuestConfig  (ModuleScript)
	Ort: ReplicatedStorage > KebabQuestConfig

	Zwei klar getrennte Arten von Aufgaben:

	1) Dauerhafte Meilensteine: Fortschritt aus dauerhaft gespeicherten, vom
	   Server gezaehlten Werten (Verkaeufe, Besitz, Pets ...). Jeder Meilenstein
	   kann genau EINMAL abgeholt werden – fuer immer (gespeichert in
	   data.Quests.Claimed, eindeutige IDs).

	2) Sitzungsaufgaben: gelten nur fuer die aktuelle Spielsitzung. Der Server
	   zaehlt ab dem Beitritt; jede Aufgabe kann pro Sitzung genau EINMAL
	   abgeholt werden. Nichts davon wird gespeichert: beim naechsten Beitritt
	   beginnen alle Sitzungsaufgaben von vorne (mit Zielen passend zum dann
	   aktuellen Einkommen).

	Bedingungstypen (Meilensteine):
	  stat      data.Stats[key] >= target  (Sales, ManualServes, Produced, QuizCorrect, Fusions)
	            bzw. key = "TotalEarned" (gesamter Verdienst)
	  owned     Item "key" gekauft
	  items     Anzahl gekaufter Kauf-Felder >= target
	  complete  Anzahl Geschaefte, deren Felder ALLE gekauft sind >= target
	  level     hoechste Geschaeftsstufe >= target
	  stage     Unternehmensstufe >= target
	  category  Anzahl gekaufter Items der Kategorie "key" >= target
	  staff     Anzahl Mitarbeiter >= target
	  pets      Anzahl verschiedener entdeckter Pet-Arten >= target
	  rarity    ein Pet der Seltenheit "key" (oder hoeher) entdeckt
	  hatched   Anzahl geoeffneter Eier >= target
	  upgrades  gekaufte Geschaeftsstufen (ueber Stufe 1 hinaus) >= target
	  managers  eingestellte Manager >= target
	  rebirths  Anzahl Rebirths >= target
	Geld-Belohnung = max(money, Einkommen pro Sekunde x 60)
]]

local QuestConfig = {}

QuestConfig.Milestones = {
	-- Start
	{ id = "m_stand", name = "Der erste Stand", desc = "Baue deinen ersten Dönerstand.", kind = "owned", key = "stand", target = 1, money = 60, xp = 25 },
	{ id = "m_sell5", name = "Die ersten Kunden", desc = "Verkaufe deine ersten 5 Döner am Dönerstand.", kind = "stat", key = "Sales", target = 5, money = 50, xp = 15 },
	{ id = "m_upgrade1", name = "Besser als gestern", desc = "Stell dich auf das Feld einer Geschäfts-Station und kauf eine Stufe.", kind = "upgrades", target = 1, money = 100, xp = 20 },
	{ id = "m_earn500", name = "Erste Einnahmen", desc = "Verdiene insgesamt $500.", kind = "stat", key = "TotalEarned", target = 500, money = 120, xp = 25 },
	{ id = "m_items5", name = "Kleines Geschäft", desc = "Kaufe 5 Kauf-Felder.", kind = "items", target = 5, money = 200, xp = 30 },
	{ id = "m_sell25", name = "Erste Stammkunden", desc = "Verkaufe insgesamt 25 Döner.", kind = "stat", key = "Sales", target = 25, money = 150, xp = 40 },
	{ id = "m_machine", name = "Technik-Fan", desc = "Kaufe deine erste Maschine.", kind = "category", key = "Maschinen", target = 1, money = 200, xp = 40 },
	{ id = "m_staff1", name = "Chef sein", desc = "Stelle deinen ersten Mitarbeiter ein.", kind = "staff", target = 1, money = 300, xp = 50 },
	{ id = "m_level25", name = "Stufe 25", desc = "Bring ein Geschäft auf Stufe 25 – das verdoppelt seinen Verdienst.", kind = "level", target = 25, money = 400, xp = 60 },
	{ id = "m_serve50", name = "Mit Herz bedient", desc = "Starte 50 Verkäufe selbst (Taste E an einer Station).", kind = "stat", key = "ManualServes", target = 50, money = 500, xp = 60 },
	-- Erste Gebaeude
	{ id = "m_terrace", name = "Plätze für Gäste", desc = "Schalte die Sitzterrasse frei.", kind = "owned", key = "seating", target = 1, money = 600, xp = 70 },
	{ id = "m_shop", name = "Ein richtiger Laden", desc = "Erweitere deinen Stand zum Dönerladen.", kind = "owned", key = "shop", target = 1, money = 800, xp = 80 },
	{ id = "m_items15", name = "Wachsendes Unternehmen", desc = "Kaufe 15 Kauf-Felder.", kind = "items", target = 15, money = 2000, xp = 120 },
	{ id = "m_sell500", name = "Beliebt in der Stadt", desc = "Verkaufe insgesamt 500 Döner.", kind = "stat", key = "Sales", target = 500, money = 3000, xp = 120 },
	{ id = "m_earn1m", name = "Die erste Million", desc = "Verdiene insgesamt $1 Mio.", kind = "stat", key = "TotalEarned", target = 1e6, money = 4000, xp = 140 },
	{ id = "m_kitchen", name = "Profi in der Küche", desc = "Schalte die Profiküche frei.", kind = "owned", key = "kitchen", target = 1, money = 5000, xp = 150 },
	{ id = "m_staff4", name = "Starkes Team", desc = "Beschäftige 4 Mitarbeiter.", kind = "staff", target = 4, money = 12000, xp = 180 },
	{ id = "m_restaurant", name = "Restaurantbesitzer", desc = "Baue deinen Laden zum Restaurant aus.", kind = "owned", key = "restaurant", target = 1, money = 20000, xp = 220 },
	{ id = "m_complete1", name = "Voll ausgebaut", desc = "Kaufe alle Felder eines Geschäfts (z. B. alles für den Dönerstand).", kind = "complete", target = 1, money = 25000, xp = 240 },
	{ id = "m_drive", name = "Bitte vorfahren", desc = "Eröffne den Drive-In.", kind = "owned", key = "drive_thru", target = 1, money = 30000, xp = 250 },
	{ id = "m_storage", name = "Volle Lager", desc = "Schalte das Kühlhaus & Zutatenlager frei.", kind = "owned", key = "cold_storage", target = 1, money = 40000, xp = 260 },
	{ id = "m_sell2000", name = "Döner-Legende", desc = "Verkaufe insgesamt 2.000 Döner.", kind = "stat", key = "Sales", target = 2000, money = 50000, xp = 280 },
	{ id = "m_produce", name = "Produktionsstart", desc = "Lass deine Geschäfte automatisch $250.000 verdienen.", kind = "stat", key = "Produced", target = 250000, money = 60000, xp = 300 },
	{ id = "m_level100", name = "Stufe 100", desc = "Bring ein Geschäft auf Stufe 100.", kind = "level", target = 100, money = 80000, xp = 320 },
	{ id = "m_factory", name = "Fabrikant", desc = "Schalte die Dönerfabrik frei.", kind = "owned", key = "factory", target = 1, money = 200000, xp = 400 },
	{ id = "m_items30", name = "Großunternehmer", desc = "Kaufe 30 Kauf-Felder.", kind = "items", target = 30, money = 300000, xp = 450 },
	{ id = "m_dock", name = "Ab auf die Straße", desc = "Schalte die Laderampe & den Lieferdienst frei.", kind = "owned", key = "loading_dock", target = 1, money = 400000, xp = 480 },
	{ id = "m_complete4", name = "Vier komplette Geschäfte", desc = "Kaufe alle Felder von 4 Geschäften.", kind = "complete", target = 4, money = 600000, xp = 520 },
	{ id = "m_earn10m", name = "Millionär", desc = "Verdiene insgesamt $10 Mio.", kind = "stat", key = "TotalEarned", target = 10000000, money = 1000000, xp = 600 },
	{ id = "m_manager4", name = "Chefetage", desc = "Stelle 4 Manager ein – vier Geschäfte laufen automatisch.", kind = "managers", target = 4, money = 2000000, xp = 700 },
	{ id = "m_hq", name = "Konzernzentrale", desc = "Baue die Zentrale des Döner-Konzerns.", kind = "owned", key = "hq", target = 1, money = 3000000, xp = 800 },
	{ id = "m_earn1b", name = "Milliardär", desc = "Verdiene insgesamt $1 Mrd.", kind = "stat", key = "TotalEarned", target = 1e9, money = 5000000, xp = 800 },
	{ id = "m_level250", name = "Stufe 250", desc = "Bring ein Geschäft auf Stufe 250.", kind = "level", target = 250, money = 6000000, xp = 900 },
	{ id = "m_items40", name = "Alles gebaut", desc = "Kaufe alle 40 Kauf-Felder.", kind = "items", target = 40, money = 8000000, xp = 1200 },
	{ id = "m_complete8", name = "Das ganze Imperium", desc = "Kaufe alle Felder aller 8 Geschäfte.", kind = "complete", target = 8, money = 9000000, xp = 1300 },
	{ id = "m_monument", name = "Für die Ewigkeit", desc = "Errichte das Imperiums-Denkmal.", kind = "owned", key = "empire_monument", target = 1, money = 10000000, xp = 1500 },
	-- Rebirth
	{ id = "m_rebirth", name = "Doppelt so stark", desc = "Mache deinen ersten Rebirth (×2 auf alle Geschäfte).", kind = "rebirths", target = 1, money = 1000, xp = 1000 },
	{ id = "m_rebirth3", name = "Immer wieder neu", desc = "Mache 3 Rebirths (×8 auf alle Geschäfte).", kind = "rebirths", target = 3, money = 5000, xp = 2000 },
	{ id = "m_earn1t", name = "Billionär", desc = "Verdiene insgesamt $1 Bio.", kind = "stat", key = "TotalEarned", target = 1e12, money = 50000000, xp = 2500 },
	-- Pets
	{ id = "m_pet", name = "Bester Freund", desc = "Öffne dein erstes Ei am Brunnen.", kind = "hatched", target = 1, money = 600, xp = 60 },
	{ id = "m_hatch10", name = "Eier-Fan", desc = "Öffne 10 Eier.", kind = "hatched", target = 10, money = 50000, xp = 200 },
	{ id = "m_rare", name = "Etwas Besonderes", desc = "Entdecke ein seltenes Pet (Selten oder besser).", kind = "rarity", key = "Rare", target = 1, money = 80000, xp = 250 },
	{ id = "m_pets5", name = "Pet-Sammler", desc = "Entdecke 5 verschiedene Pets.", kind = "pets", target = 5, money = 750000, xp = 600 },
	{ id = "m_fuse1", name = "Goldschmied", desc = "Verbessere dein erstes Pet in der Pet-Schmiede.", kind = "stat", key = "Fusions", target = 1, money = 100000, xp = 300 },
	{ id = "m_hatch50", name = "Brutmeister", desc = "Öffne 50 Eier.", kind = "hatched", target = 50, money = 1000000, xp = 700 },
	{ id = "m_epic", name = "Episch!", desc = "Entdecke ein episches Pet (Episch oder besser).", kind = "rarity", key = "Epic", target = 1, money = 1500000, xp = 800 },
	{ id = "m_pets10", name = "Halber Zoo", desc = "Entdecke 10 verschiedene Pets.", kind = "pets", target = 10, money = 3000000, xp = 900 },
	{ id = "m_hatch250", name = "Eier ohne Ende", desc = "Öffne 250 Eier.", kind = "hatched", target = 250, money = 8000000, xp = 1500 },
	{ id = "m_legendary", name = "Legende", desc = "Entdecke ein legendäres Pet.", kind = "rarity", key = "Legendary", target = 1, money = 20000000, xp = 2500 },
	{ id = "m_pets20", name = "Alle gefunden", desc = "Entdecke alle 20 Pets.", kind = "pets", target = 20, money = 100000000, xp = 5000 },
	-- Wissen
	{ id = "m_quiz5", name = "Döner-Experte", desc = "Beantworte 5 Quizfragen richtig.", kind = "stat", key = "QuizCorrect", target = 5, money = 1000, xp = 100 },
	{ id = "m_quiz20", name = "Wandelndes Lexikon", desc = "Beantworte 20 Quizfragen richtig.", kind = "stat", key = "QuizCorrect", target = 20, money = 150000, xp = 400 },
}

--[[
	Sitzungsaufgaben. event = welches Server-Ereignis zaehlt:
	  sale      Durchlauf des Doenerstands
	  serve     Durchlauf, den der Spieler selbst startet (Taste E)
	  earn      verdientes Geld aller Geschaefte
	  produce   Geld aus automatisch laufenden Geschaeften (mit Manager)
	  level     gekaufte Geschaeftsstufen
	  purchase  gekauftes Kauf-Feld
	  hatch     geoeffnetes Ei
	  quiz      richtig beantwortete Quizfrage
	requires = Voraussetzung, ab der die Aufgabe in dieser Sitzung erscheint:
	  manager  mindestens ein Manager eingestellt
	  items    es gibt noch ungekaufte Kauf-Felder
	  eggs     schon einmal ein Ei geoeffnet oder genug Geld fuer 3 Basic-Eier
]]
QuestConfig.SessionTasks = {
	{ id = "s_sell", name = "Dönerschicht", event = "sale", xp = 30, desc = "Verkaufe %s Döner am Dönerstand." },
	{ id = "s_serve", name = "Persönlicher Service", event = "serve", xp = 30, desc = "Starte %s Verkäufe selbst (Taste E an einer Station)." },
	{ id = "s_earn", name = "Umsatzziel", event = "earn", xp = 40, desc = "Verdiene %s in dieser Sitzung." },
	{ id = "s_levels", name = "Ausbau-Tag", event = "level", xp = 40, desc = "Kaufe %s Geschäftsstufen auf den Stations-Feldern." },
	{ id = "s_build", name = "Neues bauen", event = "purchase", xp = 50, requires = "items", desc = "Kaufe %s neue Kauf-Felder." },
	{ id = "s_produce", name = "Volle Produktion", event = "produce", xp = 60, requires = "manager", desc = "Lass deine Geschäfte automatisch %s verdienen." },
	{ id = "s_hatch", name = "Glückspilz", event = "hatch", xp = 50, requires = "eggs", desc = "Öffne %s Eier am Brunnen." },
	{ id = "s_quiz", name = "Wissensdurst", event = "quiz", xp = 40, desc = "Beantworte %s Quizfragen richtig." },
}

QuestConfig.MilestonesById = {}
for _, quest in QuestConfig.Milestones do
	assert(not QuestConfig.MilestonesById[quest.id], "Doppelte Quest " .. quest.id)
	QuestConfig.MilestonesById[quest.id] = quest
end
QuestConfig.SessionTasksById = {}
for _, quest in QuestConfig.SessionTasks do
	assert(not QuestConfig.SessionTasksById[quest.id] and not QuestConfig.MilestonesById[quest.id], "Doppelte Aufgabe " .. quest.id)
	QuestConfig.SessionTasksById[quest.id] = quest
end

QuestConfig.RequirementText = {
	manager = "Erscheint, sobald ein Geschäft einen Manager hat.",
	items = "Alle Kauf-Felder sind gekauft.",
	eggs = "Erscheint, sobald du dir Eier leisten kannst.",
}

--[[
	Ziel und Belohnung einer Sitzungsaufgabe (der Server legt sie fest, sobald
	die Aufgabe in der Sitzung erscheint, und aendert sie danach nicht mehr).
	stage = aktuelle Stufe, income = geschaetztes Einkommen pro Sekunde,
	saleValue = Wert eines Verkaufs, itemsLeft = noch ungekaufte Felder
]]
function QuestConfig.sessionGoal(quest, stage: number, income: number, saleValue: number, passivePerSec: number, itemsLeft: number): (number, number)
	stage = math.max(stage, 1)
	income = math.max(income, 2)
	local event = quest.event
	if event == "sale" then
		local target = 10 + stage * 5
		return target, math.max(100, math.floor(target * math.max(saleValue, 10) * 1.2))
	elseif event == "serve" then
		local target = 5 + stage
		return target, math.max(120, math.floor(target * math.max(saleValue, 10) * 2))
	elseif event == "earn" then
		local target = math.max(1000, math.floor(income * 240 / 100 + 0.5) * 100)
		return target, math.max(150, math.floor(target * 0.15))
	elseif event == "produce" then
		local target = math.max(10000, math.floor(passivePerSec * 300 / 1000 + 0.5) * 1000)
		return target, math.floor(target * 0.15)
	elseif event == "level" then
		return 10, math.max(150, math.floor(income * 45))
	elseif event == "purchase" then
		local target = math.clamp(itemsLeft, 1, 2)
		return target, math.max(200, math.floor(income * 60))
	elseif event == "hatch" then
		return 3, math.max(300, math.floor(income * 60))
	elseif event == "quiz" then
		return 2, math.max(200, math.floor(income * 60))
	end
	return 1, 100
end

return QuestConfig
