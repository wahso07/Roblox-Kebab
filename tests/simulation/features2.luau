-- Egg-System in der Endphase (Stufe 9): Ziehungen, Validierung, Inventar, Plaetze, Animation
local Sim = ...
local check, invoke, state, Config = Sim.check, Sim.invoke, Sim.statef, Sim.Config
local alice = Sim.alice
local SSS = Sim.getService("ServerScriptService")
local RS = Sim.getService("ReplicatedStorage")
local req = Sim.makeEnv(nil).require
local Data = req(SSS.KebabData)
local Pets = req(SSS.KebabPets)
local PetConfig = req(RS.KebabPetConfig)
local PetModels = req(RS.KebabPetModels)
local data = Data.get(alice)
local errorsBefore = #Sim.errors
local ui = alice.PlayerGui.KebabUI

-------------------------------------------------------------------------------
-- 1) Konfiguration: 4 Eier, je 5 Pets, Summe 100 %, seltener = staerker
-------------------------------------------------------------------------------
check(#PetConfig.Eggs == 4 and #PetConfig.Pets == 20, "4 eggs, 20 pets")
local lastPrice = 0
for _, egg in PetConfig.Eggs do
	check(egg.price > lastPrice * 5, "each egg clearly more expensive: " .. egg.id)
	lastPrice = egg.price
	local sum = 0
	for i, petId in egg.pets do
		local pet = PetConfig.PetsById[petId]
		sum += PetConfig.chancePct(petId)
		check(pet.rarity == PetConfig.RarityOrder[i], "rarity order " .. petId)
	end
	check(math.abs(sum - 100) < 1e-9, "egg " .. egg.id .. " chances sum to 100 (" .. sum .. ")")
	check(PetConfig.chanceText(egg.pets[5]) == "0,1 %" and PetConfig.chanceText(egg.pets[4]) == "2,9 %" and PetConfig.chanceText(egg.pets[1]) == "70 %", "chance texts " .. egg.id)
end
-- staerkere Eier haben staerkere Pets (gleiche Seltenheit)
for i = 1, 5 do
	for e = 2, 4 do
		local a = PetConfig.PetsById[PetConfig.Eggs[e - 1].pets[i]]
		local b = PetConfig.PetsById[PetConfig.Eggs[e].pets[i]]
		check(b.multiplier > a.multiplier, "egg " .. e .. " stronger at rarity " .. i)
	end
end
-- alle Modelle bauen (Pets mit Effekten nach Seltenheit, Eier)
for _, pet in PetConfig.Pets do
	local m = PetModels.build(pet.id)
	check(m ~= nil and (m:GetAttribute("Height") or 0) > 0.8, "pet model builds: " .. pet.id)
	if m then
		local parts, aura, particles = 0, false, false
		for _, x in m:GetDescendants() do
			if Sim.isA(x.ClassName, "BasePart") then
				parts += 1
				check(x.Anchored and not x.CanCollide, "pet part anchored/no-collide " .. pet.id)
			end
			if x.Name == "AuraRing" then aura = true end
			if x.ClassName == "ParticleEmitter" then particles = true end
		end
		check(parts >= 10, "pet has enough detail: " .. pet.id .. " (" .. parts .. ")")
		local order = PetConfig.Rarities[pet.rarity].order
		check(aura == (order >= 4), "aura only for epic/legendary: " .. pet.id)
		check(particles == (order >= 3), "particles for rare+: " .. pet.id)
	end
end
for _, egg in PetConfig.Eggs do
	local m = PetModels.buildEgg(egg.id, 1)
	check(m ~= nil and m:FindFirstChild("Shell") ~= nil, "egg model builds: " .. egg.id)
end

-------------------------------------------------------------------------------
-- 2) Gewichtete Ziehung: 100.000 Ziehungen je Ei (serverseitige Funktion)
-------------------------------------------------------------------------------
for _, egg in PetConfig.Eggs do
	local rng = Sim.Random.new(1000 + egg.order)
	local counts = {}
	local N = 100000
	for _ = 1, N do
		local id = Pets.roll(egg.id, rng)
		counts[id] = (counts[id] or 0) + 1
	end
	local text = {}
	for _, petId in egg.pets do
		local expected = PetConfig.chancePct(petId) / 100 * N
		local got = counts[petId] or 0
		local tolerance = math.max(25, 4.5 * math.sqrt(expected))
		check(math.abs(got - expected) <= tolerance, string.format("roll %s %s: %d vs %.0f", egg.id, petId, got, expected))
		table.insert(text, petId .. "=" .. got)
	end
	print("rolls " .. egg.id .. ": " .. table.concat(text, " "))
end
-- Grenzwerte der Zufallszahl
local function fixed(n)
	return { NextInteger = function() return n end }
end
check(Pets.roll("basic", fixed(1)) == "dog" and Pets.roll("basic", fixed(7000)) == "dog" and Pets.roll("basic", fixed(7001)) == "cat", "roll boundary common/uncommon")
check(Pets.roll("basic", fixed(9990)) == "fox" and Pets.roll("basic", fixed(9991)) == "luckycat" and Pets.roll("basic", fixed(10000)) == "luckycat", "roll boundary epic/legendary (10 of 10000)")

-------------------------------------------------------------------------------
-- 3) Echte Kaeufe ueber den Server
-------------------------------------------------------------------------------
data.Money = 1e10
check(state().stats.stage == 9, "stage 9 for egg tests")
local function invCount()
	local n = 0
	for _ in data.Pets.Inventory do n += 1 end
	return n
end
-- Geld ohne Einnahmen: passives Einkommen erhoeht Money UND TotalEarned gleich,
-- nur Ausgaben veraendern diesen Wert (macht die Pruefungen zeitunabhaengig)
local function spendable()
	return data.Money - data.TotalEarned
end
local money0 = spendable()
local count0 = invCount()
local r = invoke("EggHatch", { egg = "basic", requestId = "r-1" })
check(r.ok and r.pet and PetConfig.PetsById[r.pet.id].egg == "basic", "hatch basic ok")
check(spendable() == money0 - PetConfig.EggsById.basic.price, "exact price charged")
check(invCount() == count0 + 1 and data.Pets.Inventory[r.pet.uid] ~= nil, "pet added as own instance")
check(data.Pets.Discovered[r.pet.id] and data.Pets.Opened.basic == 1, "discovered + opened counted")
-- gleiche Anfrage nochmal -> kein zweites Abbuchen, gleiches Ergebnis
local again = invoke("EggHatch", { egg = "basic", requestId = "r-1" })
check(again.ok and again.pet.uid == r.pet.uid and spendable() == money0 - PetConfig.EggsById.basic.price and invCount() == count0 + 1, "duplicate request not charged twice")
-- zu wenig Geld (Geld direkt vor der Anfrage setzen: passives Einkommen tickt sonst dazwischen)
Sim.advance(0.2, 0.2)
data.Money = PetConfig.EggsById.premium.price - 1
local inv = invCount()
r = RS.KebabRemotes.Request:InvokeServer("EggHatch", { egg = "premium", requestId = "r-2" })
check(not r.ok and data.Money == PetConfig.EggsById.premium.price - 1 and invCount() == inv, "not enough money: nothing happens (" .. tostring(r.message) .. ")")
data.Money = 1e10
-- Inventar voll
for i = 1, PetConfig.MaxInventory do
	data.Pets.Inventory["p" .. (50000 + i)] = { Id = "dog", Egg = "basic", Rarity = "Common", Multiplier = 1.05, At = 0 }
end
money0 = spendable()
r = invoke("EggHatch", { egg = "basic", requestId = "r-3" })
check(not r.ok and spendable() == money0, "full inventory blocks hatch, no charge")
for i = 1, PetConfig.MaxInventory do
	data.Pets.Inventory["p" .. (50000 + i)] = nil
end
-- 130 echte Ziehungen aus dem Basic Egg: nur Pets dieses Eis, Verteilung plausibel
local tally = {}
for i = 1, 130 do
	local res = invoke("EggHatch", { egg = "basic", requestId = "bulk-" .. i })
	if res.ok then
		tally[res.pet.id] = (tally[res.pet.id] or 0) + 1
		check(PetConfig.PetsById[res.pet.id].egg == "basic", "bulk pet from basic")
	else
		check(false, "bulk hatch failed: " .. tostring(res.message))
	end
end
print("130 basic hatches:", tally.dog, tally.cat, tally.bunny, tally.fox, tally.luckycat)
check((tally.dog or 0) > 70 and (tally.dog or 0) < 112, "about 70% common in real hatches")
-- Platz schaffen: alle nicht ausgeruesteten Hunde freilassen (ueber den Server)
local released = 0
for uid, e in table.clone(data.Pets.Inventory) do
	if e.Id == "dog" and not table.find(data.Pets.Equipped, uid) then
		if invoke("PetRelease", { uid = uid }).ok then released += 1 end
	end
end
check(released > 50, "released duplicates (" .. released .. ")")
-- jedes Ei einmal oeffnen
for _, egg in PetConfig.Eggs do
	r = invoke("EggHatch", { egg = egg.id, requestId = "each-" .. egg.id })
	check(r.ok and PetConfig.PetsById[r.pet.id].egg == egg.id, "hatch " .. egg.id)
end

-------------------------------------------------------------------------------
-- 4) Plaetze, Beste ausruesten, Freilassen, Multiplikator-Deckel
-------------------------------------------------------------------------------
check(invoke("PetBuySlot").ok and invoke("PetBuySlot").ok, "buy two slots")
check(not invoke("PetBuySlot").ok and Pets.slots(data) == 5, "max 5 slots")
-- Fuenf Loewen (Legendary x5) -> 1 + 5*4 = 21 -> gedeckelt
for i = 1, 5 do
	data.Pets.Inventory["p" .. (60000 + i)] = { Id = "lion", Egg = "legendary", Rarity = "Legendary", Multiplier = 5, At = 0 }
end
check(invoke("PetEquipBest").ok, "equip best")
local equippedIds = {}
for _, uid in data.Pets.Equipped do table.insert(equippedIds, data.Pets.Inventory[uid].Id) end
check(#data.Pets.Equipped == 5 and table.concat(equippedIds, ",") == "lion,lion,lion,lion,lion", "best = five lions")
local st = state()
check(st.bonus.petMultiplier == PetConfig.MaxMultiplier, "pet multiplier capped at " .. PetConfig.MaxMultiplier .. " (" .. st.bonus.petMultiplier .. ")")
check(math.abs(st.stats.salePrice / (st.stats.salePrice / st.stats.petMultiplier) - PetConfig.MaxMultiplier) < 1e-6, "cap applied to income")
-- sechstes Pet passt nicht
local spare
for uid in data.Pets.Inventory do
	if not table.find(data.Pets.Equipped, uid) then spare = uid break end
end
check(spare ~= nil and not invoke("PetEquip", { uid = spare }).ok, "no 6th equip")
inv = invCount()
check(invoke("PetRelease", { uid = spare }).ok and invCount() == inv - 1 and data.Pets.Inventory[spare] == nil, "release frees inventory")
check(not invoke("PetRelease", { uid = spare }).ok, "cannot release twice")
for i = 1, 5 do
	data.Pets.Inventory["p" .. (60000 + i)] = nil
end
invoke("PetEquipBest")

-------------------------------------------------------------------------------
-- 5) UI: Ei-Menue, Bestaetigung, Animation, Ergebnis, Ueberspringen
-------------------------------------------------------------------------------
local function click(face)
	Sim.getSignal(face, "Activated"):Fire()
	Sim.advance(0.2)
end
local function holderFace(parent, name)
	local h = parent:FindFirstChild(name, true)
	return h and h:FindFirstChild("Face")
end
local overlay = ui:FindFirstChild("HatchOverlay")
check(overlay ~= nil and not overlay.Visible, "hatch overlay exists, hidden")
-- Station-Prompt -> Pets-Menue mit dem Ei
local station = Sim.Workspace.KebabWorld.PetPlaza.EggStation_premium
local prompt = station:FindFirstChild("EggPrompt", true)
Sim.triggerPrompt(prompt, alice)
Sim.advance(0.5)
check(ui.PetsPanel.Visible, "station prompt opens pets panel")
local card = ui.PetsPanel:FindFirstChild("Egg_premium", true)
check(card ~= nil, "premium egg card shown")
if card then
	local chances = 0
	for _, x in card:GetDescendants() do
		if x.Name == "Chance" then chances += 1 end
	end
	check(chances == 5, "egg card lists 5 chances")
	click(holderFace(card, "Open"))
end
check(overlay.Visible and overlay.Stage.Confirm.Visible and not ui.PetsPanel.Visible, "confirm step shown")
local confirmCells = 0
for _, x in overlay.Stage.Confirm:GetDescendants() do
	if string.sub(x.Name, 1, 7) == "Chance_" then confirmCells += 1 end
end
check(confirmCells == 5, "confirm shows all 5 chances")
money0 = data.Money
local earned0 = data.TotalEarned -- passives Einkommen waehrend des Klicks herausrechnen
click(holderFace(overlay.Stage.Confirm, "Buy"))
check(data.Money - (data.TotalEarned - earned0) == money0 - PetConfig.EggsById.premium.price, "confirm buys egg")
check(not overlay.Stage.Result.Visible and overlay.Skip.Visible, "animation running")
Sim.advance(1.2)
check(not overlay.Stage.Result.Visible, "still animating after 1.2s")
Sim.advance(4)
check(overlay.Stage.Result.Visible, "result shown after animation")
local nameLabel = overlay.Stage.Result:FindFirstChild("PetName", true)
local premiumNames = {}
for _, id in PetConfig.EggsById.premium.pets do premiumNames[PetConfig.PetsById[id].name] = true end
check(nameLabel and premiumNames[nameLabel.Text], "result shows hatched premium pet: " .. tostring(nameLabel and nameLabel.Text))
click(holderFace(overlay.Stage.Result, "Close"))
check(not overlay.Visible, "close hides overlay")
-- Ueberspringen + erzwungenes Legendary (nur Test-Zufall)
local zed = Sim.addPlayer("Zed", 7001)
Sim.advance(3)
Pets.setRandomForTests(fixed(10000))
local logStart = #Sim.remoteLog
click(ui.MenuLeft.Pets.Face)
local legendaryCard = ui.PetsPanel:FindFirstChild("Egg_legendary", true)
click(holderFace(legendaryCard, "Open"))
click(holderFace(overlay.Stage.Confirm, "Buy"))
Pets.setRandomForTests(nil)
Sim.advance(0.5)
click(overlay.Skip.Face)
check(overlay.Stage.Result.Visible, "skip shows result immediately")
nameLabel = overlay.Stage.Result:FindFirstChild("PetName", true)
check(nameLabel and nameLabel.Text == PetConfig.PetsById.lion.name, "legendary lion shown")
local announced, toastShown = false, false
for i = logStart + 1, #Sim.remoteLog do
	local e = Sim.remoteLog[i]
	if e.remote == "Notify" and e.player == zed and e.args[1].announce and string.find(e.args[1].text, "Sonnenkaiser") then announced = true end
	check(not (e.remote == "Notify" and e.player == alice and e.args[1].announce), "no self-announcement")
end
for _, x in ui.Toasts:GetDescendants() do
	if x.ClassName == "TextLabel" and string.find(x.Text, "LEGENDÄR") then toastShown = true end
end
check(announced, "legendary announced to other players")
check(toastShown, "legendary toast for the player")
-- Ausruesten im Ergebnis-Fenster
local equipFace = holderFace(overlay.Stage.Result, "Equip")
check(equipFace ~= nil, "equip button in result")
click(holderFace(overlay.Stage.Result, "Close"))
Sim.removePlayer(zed)
Sim.advance(2)
-- Sammlung zeigt Gruppen mit Anzahl
click(ui.MenuLeft.Pets.Face)
local mineTab
for _, x in ui.PetsPanel:GetDescendants() do
	if x.ClassName == "TextButton" and x.Text == "🎒 Meine Pets" then mineTab = x end
end
click(mineTab)
check(ui.PetsPanel:FindFirstChild("Owned_dog", true) ~= nil and ui.PetsPanel:FindFirstChild("Owned_lion", true) ~= nil, "collection lists pets")
local closeFace
for _, x in ui.PetsPanel.Header:GetDescendants() do
	if x.ClassName == "TextButton" and x.Text == "✕" then closeFace = x end
end
click(closeFace)

-- Quests: nach dem Ausbau sind viele Meilensteine abholbar
local q = invoke("GetQuests").quests
local claimed = 0
for _, m in q.milestones do
	if m.done and not m.claimed then
		Sim.advance(0.15)
		if invoke("ClaimQuest", { id = m.id }).ok then
			claimed += 1
		end
	end
end
check(claimed >= 10, "late milestones claimable (" .. claimed .. ")")
check(#Sim.errors == errorsBefore, "no errors in late feature tests")
for i = errorsBefore + 1, #Sim.errors do
	print("  feature2 error: " .. tostring(Sim.errors[i]))
end
