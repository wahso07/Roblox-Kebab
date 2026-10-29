-- Bildschirmfotos der UI (fuer README und zur Kontrolle der Optik)
-- Laeuft als eigenes Szenario: SCENARIO_FILE=uishots_scenario.luau
local Sim = ...
local alice = Sim.alice
local ui = alice.PlayerGui.KebabUI
local SSS = Sim.getService("ServerScriptService")
local req = Sim.makeEnv(nil).require
local Data = req(SSS.KebabData)
local Economy = req(SSS.KebabEconomy)
local Earners = req(SSS.KebabEarners)
local Config = Sim.Config
local data = Data.get(alice)
local exportGui = __load(HERE .. "guiexport.luau", nil)(Sim)
local function click(face)
	Sim.getSignal(face, "Activated"):Fire()
	Sim.advance(0.6)
end
local function closeAll()
	for _, child in ui:GetChildren() do
		if string.sub(child.Name, -5) == "Panel" and child.Visible then
			child.Visible = false
		end
	end
	Sim.advance(0.5)
end
Sim.advance(4)
exportGui(alice, "ui_hud.json")
-- etwas Fortschritt: die ersten Felder, Stufen, erster Manager
data.Money = 0
for _, id in { "sign_pylon", "second_spit", "employee_1", "sauce_bar", "seating" } do
	Economy.addMoney(alice, Config.ItemsById[id].price, "reward")
	Economy.purchaseItem(alice, id, "pad")
	Sim.advance(0.5)
end
data.Money = 1e7
Earners.buyLevels(alice, "stand", 30)
Earners.buyLevels(alice, "terrace", 12)
data.Money = 2.3e4
data.Rebirths = 2
data.RunEarned = 7.5e12 -- Rebirth bereit (Voraussetzung nach 2 Rebirths: $7,2 Bio.)
-- ein paar eigene Pets fuer das Menue "Meine Pets"
local PetConfig = req(Sim.getService("ReplicatedStorage").KebabPetConfig)
for i, petId in { "dog", "dog", "cat", "bunny", "fries", "fox", "dog", "dog", "dog", "cat", "ayran", "penguin" } do
	local pet = PetConfig.PetsById[petId]
	data.Pets.Inventory["shot" .. i] = { Id = petId, Egg = pet.egg, Rarity = pet.rarity, Multiplier = pet.multiplier, At = 0, Tier = if i == 4 then 1 else 0 }
	data.Pets.Discovered[petId] = true
end
data.Pets.Equipped = { "shot6", "shot4", "shot5" }
Economy.pushState(alice)
-- Banner der Kaeufe ablaufen lassen (sie kommen nacheinander)
Sim.advance(25)
exportGui(alice, "ui_hud2.json")
Sim.exportBoards(alice, "ui_boards.json", { "EarnerBoard_stand", "EarnerBoard_terrace" })
for _, entry in { { "MenuLeft", "Shop", "ui_shop.json" }, { "MenuLeft", "Pets", "ui_pets.json" }, { "MenuLeft", "Rebirth", "ui_rebirth.json" }, { "MenuLeft", "Bonus", "ui_daily.json" }, { "MenuRight", "Aufgaben", "ui_quests.json" }, { "MenuRight", "Optionen", "ui_settings.json" } } do
	local menu = ui:FindFirstChild(entry[1])
	local holder = menu and menu:FindFirstChild(entry[2])
	if holder then
		click(holder:FindFirstChild("Face") or holder)
		exportGui(alice, entry[3])
		closeAll()
	else
		print("menu button missing", entry[2])
	end
end
-- Pet-Schmiede aus dem Inventar oeffnen (Bello ist 5x vorhanden)
click(ui.MenuLeft.Pets.Face)
local dogTile = ui.PetsPanel:FindFirstChild("Owned_dog", true)
if dogTile then
	click(dogTile)
	exportGui(alice, "ui_pets_detail.json")
	click(ui.PetsPanel:FindFirstChild("Forge", true).Face)
	exportGui(alice, "ui_forge.json")
end
closeAll()
-- Offline-Einnahmen beim Wiederkommen
data.LastOnline = 1700000000 + math.floor(Sim.now) - 2 * 3600
Earners.setup(alice)
Sim.advance(1.5)
exportGui(alice, "ui_offline.json")
