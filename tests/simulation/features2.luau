-- Pets in der Endphase (Stufe 9): alle kaufbar, max. 3 ausgeruestet, Bonus gedeckelt
local Sim = ...
local check, invoke, state, Config = Sim.check, Sim.invoke, Sim.statef, Sim.Config
local alice = Sim.alice
local SSS = Sim.getService("ServerScriptService")
local RS = Sim.getService("ReplicatedStorage")
local req = Sim.makeEnv(nil).require
local Data = req(SSS.KebabData)
local PetConfig = req(RS.KebabPetConfig)
local data = Data.get(alice)
local errorsBefore = #Sim.errors
data.Money = 1e9
for _, pet in PetConfig.Pets do
	if not data.Pets.Owned[pet.id] then
		local r = invoke("PetBuy", { id = pet.id })
		check(r.ok, "buy pet " .. pet.id .. " " .. tostring(r.message))
	end
end
check(#data.Pets.Equipped == PetConfig.MaxEquipped, "auto-equip stops at max")
local r = invoke("PetEquip", { id = "luckycat" })
if not table.find(data.Pets.Equipped, "luckycat") then
	check(not r.ok, "cannot equip more than max")
	invoke("PetUnequip", { id = data.Pets.Equipped[1] })
	check(invoke("PetEquip", { id = "luckycat" }).ok, "switch pets")
end
invoke("PetUnequip", { id = data.Pets.Equipped[1] })
invoke("PetEquip", { id = "dragon" })
local st = state()
check(st.bonus.petIncomePct <= Config.MaxPetBonusPct, "pet income bonus capped (" .. st.bonus.petIncomePct .. ")")
check(st.bonus.incomePct <= Config.MaxIncomeBonusPct, "total income bonus capped (" .. st.bonus.incomePct .. ")")
check(st.bonus.xpPct <= 40 and st.bonus.questPct <= 50, "xp/quest bonus capped")
-- Alle Pet-Modelle bauen fehlerfrei
local PetModels = req(RS.KebabPetModels)
for _, pet in PetConfig.Pets do
	local m = PetModels.build(pet.id)
	check(m ~= nil and (m:GetAttribute("Height") or 0) > 0.5, "pet model builds: " .. pet.id)
end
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
check(invoke("GetQuests").quests.claimable <= #q.rounds, "milestones cleared")
check(#Sim.errors == errorsBefore, "no errors in late feature tests")
