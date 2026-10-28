local Sim = __load(HERE .. "mock.luau", nil)()
__load(HERE .. "services.luau", nil)(Sim)
local data = Sim.data
local failures = {}
local function check(cond, msg)
	if not cond then
		table.insert(failures, msg)
		print("[FAIL] " .. msg)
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
Sim.createScript("ModuleScript", "KebabConfig", RS, SRC .. "ReplicatedStorage/KebabConfig.luau")
for _, name in { "KebabLayout", "KebabParts", "KebabWorld", "KebabStructures", "KebabData", "KebabEconomy", "KebabPlots", "KebabCustomers", "KebabTutorial", "KebabShop", "KebabMonetization" } do
	Sim.createScript("ModuleScript", name, SSS, SRC .. "ServerScriptService/" .. name .. ".luau")
end
local main = Sim.createScript("Script", "KebabMain", SSS, SRC .. "ServerScriptService/KebabMain.server.luau")
Sim.clientScripts = {
	Sim.createScript("LocalScript", "KebabClient", SPS, SRC .. "StarterPlayerScripts/KebabClient.client.luau"),
	Sim.createScript("LocalScript", "KebabWorldFX", SPS, SRC .. "StarterPlayerScripts/KebabWorldFX.client.luau"),
}
Sim.mainScript = main
local scenario = __load(HERE .. "scenario.luau", nil)
local ok, err = pcall(scenario, Sim)
if not ok then
	print("[SCENARIO CRASH] " .. tostring(err))
	table.insert(failures, "scenario crash: " .. tostring(err))
end
print(string.format("== %d sim errors, %d failures, %d warnings, virtual time %.1fs", #Sim.errors, #failures, #Sim.warnings, Sim.now))
for _, w in Sim.warnings do print("  warn: " .. w) end
return #Sim.errors + #failures
