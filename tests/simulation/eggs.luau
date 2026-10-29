-- Egg-Hatching am Ei-Stand: Karte (unbekannte Pets schwarz), nur am Stand,
-- E/R/T (1, 3, Auto), Auto-Delete, Animation fuer 1 und 3 Eier, Pets-Menue nur eigene
local Sim = ...
local check, invoke = Sim.check, Sim.invoke
local alice = Sim.alice
local SSS = Sim.getService("ServerScriptService")
local RS = Sim.getService("ReplicatedStorage")
local req = Sim.makeEnv(nil).require
local Data = req(SSS.KebabData)
local Pets = req(SSS.KebabPets)
local PetConfig = req(RS.KebabPetConfig)
local data = Data.get(alice)
local ui = alice.PlayerGui.KebabUI
local plaza = Sim.Workspace.KebabWorld.PetPlaza
local errorsBefore = #Sim.errors
local egg = PetConfig.EggsById.basic

local function click(face)
	Sim.getSignal(face, "Activated"):Fire()
	Sim.advance(0.3)
end
local Economy = req(SSS.KebabEconomy)
-- Geld setzen und an den Client melden (wie nach einer echten Einnahme)
local function setMoney(value)
	data.Money = 0
	Economy.addMoney(alice, value, "reward")
end
local function invCount()
	local n = 0
	for _ in data.Pets.Inventory do
		n += 1
	end
	return n
end
-- Geld ohne Einnahmen (automatische Geschaefte erhoehen Money und TotalEarned gleich)
local function spendable()
	return data.Money - data.TotalEarned
end
local function standAt(eggId, distance)
	local pedestal = plaza["EggStation_" .. eggId].Pedestal
	alice.Character:PivotTo(Sim.CFrame.new(pedestal.Position + Sim.Vector3.new(distance, 3, 0)))
	Sim.advance(0.5)
end
local function waitHatch()
	for _ = 1, 80 do
		Sim.advance(0.1)
		local overlay = ui:FindFirstChild("HatchOverlay")
		if not (overlay and overlay.Visible) then
			return true
		end
	end
	return false
end

-- Ausgangslage: noch kein Pet entdeckt
for id in data.Pets.Discovered do
	data.Pets.Discovered[id] = nil
end
for uid in data.Pets.Inventory do
	data.Pets.Inventory[uid] = nil
end
data.Pets.Equipped = {}
invoke("GetState")
Sim.advance(1)

-------------------------------------------------------------------------------
-- 1) Karte ueber dem Ei: alle Pets schwarz und "???"
-------------------------------------------------------------------------------
local card = alice.PlayerGui:FindFirstChild("EggCard_basic")
check(card ~= nil and card.ClassName == "BillboardGui", "egg card above the basic egg")
local allDark = true
for _, petId in egg.pets do
	local tile = card and card:FindFirstChild("Pet_" .. petId, true)
	local view = tile and tile:FindFirstChild("View")
	local name = tile and tile:FindFirstChild("PetName")
	if not (view and view.ImageColor3 == Sim.Color3.new(0, 0, 0) and name and name.Text == "???") then
		allDark = false
	end
	check(tile and tile.Chance.Text == PetConfig.chanceText(petId), "tile shows the chance of " .. petId)
end
check(allDark, "undiscovered pets are black silhouettes with ???")
local preview = plaza.EggStation_basic:FindFirstChild("Preview_dog")
local darkParts = 0
for _, p in preview:GetDescendants() do
	if Sim.isA(p.ClassName, "BasePart") and p.Color == Sim.Color3.fromRGB(12, 12, 16) then
		darkParts += 1
	end
end
check(darkParts > 3, "preview pet at the stand is black (" .. darkParts .. " parts)")
-- keine Pet-Namen mehr auf dem Schild am Stand
local sign = plaza.EggStation_basic:FindFirstChild("EggSign")
check(sign ~= nil and string.find(sign:FindFirstChild("Text", true).Text, "Bello", 1, true) == nil, "stand sign does not reveal pet names")
check(plaza.EggStation_basic:FindFirstChild("EggPrompt", true) == nil, "old egg prompt removed")

-------------------------------------------------------------------------------
-- 2) Nur am Stand oeffnen, keine Stufen-Sperre
-------------------------------------------------------------------------------
setMoney(egg.price * 20)
alice.Character:PivotTo(Sim.CFrame.new(Sim.Workspace.KebabPlots.Plot1.Base.Lawn.Position + Sim.Vector3.new(0, 5, 0)))
Sim.advance(0.5)
local money0 = spendable()
local r = invoke("EggHatch", { egg = "basic", requestId = "far-1" })
check(not r.ok and string.find(r.message, "Ei-Stand", 1, true) ~= nil and spendable() == money0, "hatching away from the stand is refused: " .. tostring(r.message))
check(ui:FindFirstChild("EggBar") and not ui.EggBar.Visible, "egg bar hidden away from the stand")
standAt("basic", 6)
check(ui.EggBar.Visible, "egg bar visible at the stand")
check(ui.EggBar.Price.Amount.Text == Sim.Config.formatMoney(egg.price), "bar shows the egg price")
r = invoke("EggHatch", { egg = "basic", count = 2 })
check(not r.ok, "only 1 or 3 eggs at once")
check(alice:GetAttribute("Stage") == nil or alice:GetAttribute("Stage") <= 2, "test runs on an early stage")

-------------------------------------------------------------------------------
-- 3) E = 1 Ei: Animation, danach ist das Pet entdeckt
-------------------------------------------------------------------------------
Pets.setRandomForTests({ NextInteger = function() return 1 end }) -- Gewoehnlich (Bello)
money0 = spendable()
click(ui.EggBar.Open1.Face)
local overlay = ui:FindFirstChild("HatchOverlay")
check(overlay ~= nil and overlay.Visible, "hatch animation starts")
check(#overlay.Eggs:GetChildren() >= 1 and overlay.Eggs:FindFirstChild("Slot1") ~= nil and overlay.Eggs:FindFirstChild("Slot2") == nil, "one egg in the animation")
check(spendable() == money0 - egg.price, "one egg charged exactly")
check(not ui.EggBar.Visible, "bar hides during the animation")
Sim.advance(1)
check(overlay.Visible and not overlay.Eggs.Slot1.Info.Visible, "egg still shaking after 1 s")
Sim.advance(1)
check(overlay.Eggs.Slot1.Info.Visible and overlay.Eggs.Slot1.Info.PetName.Text == PetConfig.PetsById.dog.name, "pet revealed after the crack")
check(overlay.Eggs.Slot1:FindFirstChild("NewBadge") ~= nil, "first time: NEU! badge")
check(waitHatch(), "animation closes by itself")
check(invCount() == 1 and data.Pets.Discovered.dog, "pet in the inventory and discovered")
Sim.advance(0.5)
local dogTile = card:FindFirstChild("Pet_dog", true)
check(dogTile.View.ImageColor3 == Sim.Color3.new(1, 1, 1) and dogTile.PetName.Text == PetConfig.PetsById.dog.name, "discovered pet shown in color with its name")
check(card:FindFirstChild("Pet_cat", true).PetName.Text == "???", "other pets stay hidden")
local restored = true
for _, p in preview:GetDescendants() do
	if Sim.isA(p.ClassName, "BasePart") and p.Color == Sim.Color3.fromRGB(12, 12, 16) then
		restored = false
	end
end
check(restored, "preview pet at the stand gets its colors back")
check(ui.EggBar.Visible, "bar back after the animation")

-------------------------------------------------------------------------------
-- 4) R = 3 Eier, Ueberspringen
-------------------------------------------------------------------------------
money0 = spendable()
local before = invCount()
click(ui.EggBar.Open3.Face)
check(overlay.Visible and overlay.Eggs:FindFirstChild("Slot3") ~= nil, "three eggs in the animation")
check(spendable() == money0 - egg.price * 3, "three eggs charged (3x price)")
click(overlay.SkipArea)
Sim.advance(0.2)
check(overlay.Eggs.Slot3.Info.Visible, "skip jumps to the result")
check(waitHatch(), "animation closes after skipping")
check(invCount() == before + 3, "three pets added")

-------------------------------------------------------------------------------
-- 5) Auto-Delete: bekannte Gewoehnliche werden nicht behalten, neue schon
-------------------------------------------------------------------------------
click(ui.EggBar.AutoDelete.Face)
local popup = ui:FindFirstChild("AutoDeletePopup")
check(popup ~= nil and popup.Visible, "auto-delete settings open")
click(popup.Row_Common)
Sim.advance(0.5)
check(data.Pets.AutoDelete.Common == true, "auto-delete for common saved")
check(popup.Row_Common:FindFirstChild("Check", true).Text == "✔", "checkbox shows the setting")
check(not invoke("PetAutoDelete", { rarity = "Legendary", enabled = true }).ok, "legendary can never be auto-deleted")
before = invCount()
click(ui.EggBar.Open1.Face)
check(waitHatch(), "auto-delete hatch finished")
check(invCount() == before, "known common pet was auto-deleted")
check(data.Pets.Hatched >= 5, "deleted pets still count as hatched")
Pets.setRandomForTests({ NextInteger = function() return 9000 end }) -- Ungewoehnlich, neu
before = invCount()
click(ui.EggBar.Open1.Face)
check(waitHatch(), "uncommon hatch finished")
check(invCount() == before + 1 and data.Pets.Discovered.cat, "new pet kept and discovered")
invoke("PetAutoDelete", { rarity = "Common", enabled = false })

-------------------------------------------------------------------------------
-- 6) T = Auto: oeffnet weiter, bis das Geld nicht mehr reicht
-------------------------------------------------------------------------------
Pets.setRandomForTests(nil)
setMoney(egg.price * 5 + 1)
local hatched0 = data.Pets.Hatched
click(ui.EggBar.Auto.Face)
check(ui.EggBar.Auto.Caption.Text == "Auto: AN", "auto mode on")
for _ = 1, 200 do
	Sim.advance(0.2)
	if ui.EggBar.Auto.Caption.Text ~= "Auto: AN" then
		break
	end
end
check(data.Pets.Hatched - hatched0 == 5, "auto opened eggs until the money ran out: " .. (data.Pets.Hatched - hatched0))
check(ui.EggBar.Auto.Caption.Text == "Auto", "auto mode stops without money")
-- Weggehen beendet Auto
setMoney(egg.price * 20)
click(ui.EggBar.Auto.Face)
standAt("basic", 40)
waitHatch()
Sim.advance(1)
local afterLeave = data.Pets.Hatched
Sim.advance(4)
check(data.Pets.Hatched == afterLeave and not ui.EggBar.Visible, "leaving the stand stops auto")

-------------------------------------------------------------------------------
-- 7) Pets-Menue: nur eigene Pets, keine Eier
-------------------------------------------------------------------------------
click(ui.MenuLeft.Pets.Face)
local panel = ui.PetsPanel
check(panel.Visible, "pets panel opens")
check(panel:FindFirstChild("Egg_basic", true) == nil, "no egg catalog in the pets panel")
check(panel:FindFirstChild("Owned_dog", true) ~= nil and panel:FindFirstChild("Owned_cat", true) ~= nil, "owned pets listed")
check(panel:FindFirstChild("Owned_lion", true) == nil, "pets you do not own are not shown")
panel.Visible = false
Sim.advance(0.3)

check(#Sim.errors == errorsBefore, "no errors in the egg stand test")
for i = errorsBefore + 1, #Sim.errors do
	print("  egg error: " .. tostring(Sim.errors[i]))
end
