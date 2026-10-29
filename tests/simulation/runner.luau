local Sim = __load(HERE .. "mock.luau", nil)()
__load(HERE .. "services.luau", nil)(Sim)
local data = Sim.data
local failures = {}
local passed = 0
local function check(cond, msg)
	if not cond then
		table.insert(failures, msg)
		print("[FAIL] " .. msg)
	else
		passed += 1
	end
end
Sim.check = check
Sim.failures = failures

-- Spielstruktur wie in Roblox Studio anlegen
local game = Sim.game
local SSS = Sim.getService("ServerScriptService")
local RS = Sim.getService("ReplicatedStorage")
local SP = Sim.getService("StarterPlayer")
local SPS = Sim.rawNew("StarterPlayerScripts"); data[SPS].props.Name = "StarterPlayerScripts"; SPS.Parent = SP
for _, name in { "KebabConfig", "KebabPetConfig", "KebabQuestConfig", "KebabPetModels", "KebabVehicleModels", "KebabSounds", "KebabAssets", "KebabPetPalette" } do
	Sim.createScript("ModuleScript", name, RS, SRC .. "ReplicatedStorage/" .. name .. ".luau")
end
for _, name in { "KebabLayout", "KebabParts", "KebabWorld", "KebabStructures", "KebabData", "KebabEconomy", "KebabPlots", "KebabCustomers", "KebabTutorial", "KebabMonetization", "KebabQuests", "KebabQuiz", "KebabQuizData", "KebabPets", "KebabAmbient", "KebabDaily", "KebabMaterials", "KebabEarners", "KebabRebirth" } do
	Sim.createScript("ModuleScript", name, SSS, SRC .. "ServerScriptService/" .. name .. ".luau")
end
local main = Sim.createScript("Script", "KebabMain", SSS, SRC .. "ServerScriptService/KebabMain.server.luau")
Sim.clientModules = {
	Sim.createScript("ModuleScript", "KebabUIKit", SPS, SRC .. "StarterPlayerScripts/KebabUIKit.luau"),
	Sim.createScript("ModuleScript", "KebabPanels", SPS, SRC .. "StarterPlayerScripts/KebabPanels.luau"),
	Sim.createScript("ModuleScript", "KebabHatch", SPS, SRC .. "StarterPlayerScripts/KebabHatch.luau"),
	Sim.createScript("ModuleScript", "KebabFX", SPS, SRC .. "StarterPlayerScripts/KebabFX.luau"),
	Sim.createScript("ModuleScript", "KebabEarnerBoards", SPS, SRC .. "StarterPlayerScripts/KebabEarnerBoards.luau"),
	Sim.createScript("ModuleScript", "KebabEggStand", SPS, SRC .. "StarterPlayerScripts/KebabEggStand.luau"),
}
Sim.clientScripts = {
	Sim.createScript("LocalScript", "KebabClient", SPS, SRC .. "StarterPlayerScripts/KebabClient.client.luau"),
	Sim.createScript("LocalScript", "KebabWorldFX", SPS, SRC .. "StarterPlayerScripts/KebabWorldFX.client.luau"),
	Sim.createScript("LocalScript", "KebabPetFollow", SPS, SRC .. "StarterPlayerScripts/KebabPetFollow.client.luau"),
}
Sim.mainScript = main
local scenario = __load(HERE .. (SCENARIO_FILE or "scenario.luau"), nil)
local ok, err = pcall(scenario, Sim)
if not ok then
	print("[SCENARIO CRASH] " .. tostring(err))
	table.insert(failures, "scenario crash: " .. tostring(err))
end
print(string.format("== %d sim errors, %d failures, %d checks passed, %d warnings, virtual time %.1fs", #Sim.errors, #failures, passed, #Sim.warnings, Sim.now))
for _, w in Sim.warnings do print("  warn: " .. w) end
return #Sim.errors + #failures
