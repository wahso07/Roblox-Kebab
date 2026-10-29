-- Pet-Schmiede (5 gleiche Pets -> naechste Stufe), Stufen-Darstellung,
-- Namensschilder nur aus der Naehe, Inventar-Raster und Schmiede-Fenster
local Sim = ...
local check, invoke = Sim.check, Sim.invoke
local alice = Sim.alice
local SSS = Sim.getService("ServerScriptService")
local RS = Sim.getService("ReplicatedStorage")
local req = Sim.makeEnv(nil).require
local Data = req(SSS.KebabData)
local Economy = req(SSS.KebabEconomy)
local Pets = req(SSS.KebabPets)
local PetConfig = req(RS.KebabPetConfig)
local data = Data.get(alice)
local ui = alice.PlayerGui.KebabUI
local errorsBefore = #Sim.errors

local function click(face)
	Sim.getSignal(face, "Activated"):Fire()
	Sim.advance(0.3)
end
-- Geld ohne Einnahmen (automatische Geschaefte erhoehen Money und TotalEarned gleich)
local function spendable()
	return data.Money - data.TotalEarned
end
local function setMoney(value)
	data.Money = 0
	Economy.addMoney(alice, value, "reward")
end
local function countOf(petId, tier)
	local n = 0
	for _, entry in data.Pets.Inventory do
		if entry.Id == petId and (entry.Tier or 0) == tier then
			n += 1
		end
	end
	return n
end
local function give(petId, tier, n)
	local pet = PetConfig.PetsById[petId]
	local uids = {}
	for _ = 1, n do
		data.Pets.NextId += 1
		local uid = "p" .. data.Pets.NextId
		data.Pets.Inventory[uid] = { Id = petId, Egg = pet.egg, Rarity = pet.rarity, Multiplier = pet.multiplier, At = 0, Tier = tier }
		table.insert(uids, uid)
	end
	return uids
end

-- Ausgangslage: leeres Inventar
for uid in data.Pets.Inventory do
	data.Pets.Inventory[uid] = nil
end
data.Pets.Equipped = {}
Pets.apply(alice)
Sim.advance(0.5)

-------------------------------------------------------------------------------
-- 1) Konfiguration: Werte und Kosten sind nachvollziehbar
-------------------------------------------------------------------------------
check(PetConfig.petMultiplier("dog", 0) == PetConfig.PetsById.dog.multiplier, "tier 0 = base multiplier")
check(math.abs(PetConfig.petMultiplier("dog", 1) - (1 + 0.05 * PetConfig.Tiers[1].factor)) < 1e-9, "gold multiplier = 1 + bonus x factor")
check(PetConfig.petMultiplier("dog", 2) > PetConfig.petMultiplier("dog", 1), "diamond stronger than gold")
check(PetConfig.fuseCost("dog", PetConfig.MaxTier) == nil, "no fusion beyond the max tier")
check(PetConfig.clampTier(7) == PetConfig.MaxTier and PetConfig.clampTier(-3) == 0 and PetConfig.clampTier(0 / 0) == 0 and PetConfig.clampTier("x") == 0, "tier values are clamped")
local decoded = PetConfig.decodeEquipped("dog,fox:1,lion:2,nope,cat:9")
check(#decoded == 4 and decoded[2].tier == 1 and decoded[3].tier == 2 and decoded[4].tier == PetConfig.MaxTier, "equipped attribute decoded safely")

-------------------------------------------------------------------------------
-- 2) Server: Pruefungen der Schmiede
-------------------------------------------------------------------------------
local dogs = give("dog", 0, 4)
data.Pets.Equipped = { dogs[1] }
Pets.apply(alice)
local cost = PetConfig.fuseCost("dog", 0) :: number
setMoney(cost * 3)
local r = invoke("PetFuse", { pet = "dog", tier = 0, requestId = "f1" })
check(not r.ok and countOf("dog", 0) == 4, "4 pets are not enough: " .. tostring(r.message))
give("dog", 0, 2) -- jetzt 6
local before = data.Money
for _, bad in { { pet = "dog", tier = 1.5 }, { pet = "dog", tier = -1 }, { pet = "dog", tier = "0" }, { pet = "nope", tier = 0 }, { pet = "dog", tier = PetConfig.MaxTier } } do
	r = invoke("PetFuse", bad)
	check(not r.ok and data.Money == before and countOf("dog", 0) == 6, "invalid fusion rejected: " .. tostring(bad.pet) .. "/" .. tostring(bad.tier))
end
setMoney(cost - 1)
r = invoke("PetFuse", { pet = "dog", tier = 0, requestId = "f2" })
check(not r.ok and countOf("dog", 0) == 6 and data.Money == cost - 1, "not enough money: nothing consumed")
setMoney(cost * 3)
local fusions0 = data.Stats.Fusions or 0
before = spendable()
r = invoke("PetFuse", { pet = "dog", tier = 0, requestId = "f3" })
check(r.ok and r.tier == 1 and r.id == "dog", "fusion works: " .. tostring(r.message))
check(countOf("dog", 0) == 1 and countOf("dog", 1) == 1, "5 consumed, 1 gold pet created")
check(spendable() == before - cost, "exact fusion cost charged")
check(data.Stats.Fusions == fusions0 + 1, "fusion counted")
-- unausgeruestete zuerst verbraucht -> das ausgeruestete Pet bleibt
check(data.Pets.Inventory[dogs[1]] ~= nil and table.find(data.Pets.Equipped, dogs[1]) ~= nil, "equipped pet kept when enough free copies exist")
-- gleiche Anfrage nochmal: nicht doppelt
local again = invoke("PetFuse", { pet = "dog", tier = 0, requestId = "f3" })
check(again.ok and again.uid == r.uid and spendable() == before - cost and countOf("dog", 1) == 1, "repeated request not charged twice")
local snap = invoke("GetState").state.pets
local goldEntry
for _, e in snap.inventory do
	if e.uid == r.uid then
		goldEntry = e
	end
end
check(goldEntry and goldEntry.tier == 1 and math.abs(goldEntry.multiplier - PetConfig.petMultiplier("dog", 1)) < 1e-9, "snapshot shows tier and tier multiplier")

-- Ausgeruestete werden verbraucht, wenn noetig: das neue Pet nimmt den Platz ein
local cats = give("cat", 0, 5)
data.Pets.Equipped = { cats[1], cats[2] }
Pets.apply(alice)
setMoney((PetConfig.fuseCost("cat", 0) :: number) * 2)
r = invoke("PetFuse", { pet = "cat", tier = 0, requestId = "f4" })
check(r.ok and r.equipped and table.find(data.Pets.Equipped, r.uid) ~= nil and #data.Pets.Equipped == 1, "consumed equipped pets are replaced by the new one")
check(string.find(alice:GetAttribute("EquippedPets"), "cat:1", 1, true) ~= nil, "equipped attribute carries the tier: " .. tostring(alice:GetAttribute("EquippedPets")))
local mult = Pets.multiplierFor(alice)
check(math.abs(mult - PetConfig.petMultiplier("cat", 1)) < 1e-9, "income multiplier uses the tier value")

-- Gespeicherte Stufe ueberlebt das Laden, kaputte Werte werden bereinigt
local raw = { Pets = { Inventory = { p1 = { Id = "dog", Tier = 1 }, p2 = { Id = "dog", Tier = 99 }, p3 = { Id = "dog", Tier = "hack" } }, Equipped = {} } }
local clean = Data.sanitize(raw)
check(clean.Pets.Inventory.p1.Tier == 1 and clean.Pets.Inventory.p2.Tier == PetConfig.MaxTier and clean.Pets.Inventory.p3.Tier == 0, "tier sanitized on load")

-------------------------------------------------------------------------------
-- 3) Client: Gold-Pet folgt mit Krone, Namensschild nur aus der Naehe
-------------------------------------------------------------------------------
Sim.advance(1)
local root = alice.Character.HumanoidRootPart
local petFolder = Sim.Workspace:FindFirstChild("KebabPets_Local")
local goldModel
for _, m in petFolder:GetChildren() do
	if m:GetAttribute("PetId") == "cat" and m:GetAttribute("Tier") == 1 then
		goldModel = m
	end
end
check(goldModel ~= nil and goldModel:FindFirstChild("TierCrown") ~= nil, "gold pet follows with a crown")
local tag = goldModel and goldModel:FindFirstChild("PetTag", true)
check(tag ~= nil and tag.MaxDistance <= 30, "pet name tag exists with a short max distance")
Sim.Workspace.CurrentCamera.CFrame = Sim.CFrame.lookAt(root.Position + Sim.Vector3.new(0, 4, 8), root.Position)
Sim.advance(0.5)
check(tag and tag.Enabled and tag.Name and tag:FindFirstChild("Name").TextTransparency < 0.2, "tag visible up close")
check(tag and string.find(tag:FindFirstChild("Name").Text, "Gold", 1, true) ~= nil, "tag names the tier")
Sim.Workspace.CurrentCamera.CFrame = Sim.CFrame.lookAt(root.Position + Sim.Vector3.new(0, 30, 60), root.Position)
Sim.advance(0.5)
check(tag and not tag.Enabled, "tag hidden from far away")

-------------------------------------------------------------------------------
-- 4) UI: Inventar-Raster, Details, Schmiede-Fenster mit Bestaetigung
-------------------------------------------------------------------------------
give("bunny", 0, 5)
Economy.pushState(alice)
Sim.advance(0.5)
local panel = ui.PetsPanel
click(ui.MenuLeft.Pets.Face)
if not panel.Visible then
	click(ui.MenuLeft.Pets.Face) -- (war intern noch als offen gemerkt -> zweiter Klick oeffnet)
end
check(panel.Visible, "pets panel opens")
check(panel:FindFirstChild("Owned_cat_1", true) ~= nil and panel:FindFirstChild("Owned_dog_1", true) ~= nil, "gold pets have their own tiles")
check(panel:FindFirstChild("Owned_bunny", true):FindFirstChild("Count", true) ~= nil, "duplicate count shown on the tile")
check(panel:FindFirstChild("Owned_cat_1", true):FindFirstChild("EquippedMark", true) ~= nil, "equipped pets are marked")
check(panel:FindFirstChild("Owned_cat_1", true):FindFirstChild("TierBadge", true) ~= nil, "tier badge on the tile")
click(panel:FindFirstChild("Owned_bunny", true))
local detail = panel:FindFirstChild("Detail", true)
check(detail and string.find(detail:FindFirstChild("Title").Text, PetConfig.PetsById.bunny.name, 1, true) ~= nil, "clicking a tile shows its details")
local forgeButton = detail:FindFirstChild("Forge", true)
check(forgeButton ~= nil and string.find(forgeButton.Face.Text, "5/5", 1, true) ~= nil, "detail shows fusion progress")
click(forgeButton.Face)
local forge = ui:FindFirstChild("ForgePanel")
check(forge and forge.Visible and not panel.Visible, "forge window opens from the inventory")
local row = forge:FindFirstChild("Fuse_bunny_0", true)
check(row ~= nil and row.LayoutOrder == 1, "selected pet listed first in the forge")
check(row and string.find(row:FindFirstChild("Values").Text, "→", 1, true) ~= nil, "forge shows old and new value")
setMoney((PetConfig.fuseCost("bunny", 0) :: number) + 5)
Sim.advance(0.5)
forge.Visible = false
click(forgeButton.Face) -- erneut oeffnen (Geld aktualisiert)
row = forge:FindFirstChild("Fuse_bunny_0", true)
local bunnies = countOf("bunny", 0)
click(row:FindFirstChild("Fuse", true).Face)
check(countOf("bunny", 0) == bunnies, "first click only asks for confirmation")
row = forge:FindFirstChild("Fuse_bunny_0", true)
check(row and string.find(row:FindFirstChild("Fuse", true).Face.Text, "Wirklich", 1, true) ~= nil and row:FindFirstChild("Warning") ~= nil, "confirmation shown with warning")
click(row:FindFirstChild("Fuse", true).Face)
check(countOf("bunny", 0) == bunnies - 5 and countOf("bunny", 1) == 1, "second click fuses")
forge.Visible = false
Sim.advance(0.3)

check(#Sim.errors == errorsBefore, "no errors in the pet forge test")
for i = errorsBefore + 1, #Sim.errors do
	print("  pets2 error: " .. tostring(Sim.errors[i]))
end
