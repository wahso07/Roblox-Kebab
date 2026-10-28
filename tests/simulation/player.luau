local Sim = ...
local check = Sim.check
local ws = Sim.Workspace
local RS = Sim.getService("ReplicatedStorage")
local Players = Sim.getService("Players")
local remotes = RS.KebabRemotes
local Config = Sim.makeEnv(nil).require(RS.KebabConfig)

local alice = Sim.addPlayer("Alice", 1001)
Sim.rawset(Players, "LocalPlayer", alice)
Sim.clientPlayer = alice
Sim.advance(3)
check(alice:GetAttribute("PlotIndex") == 1, "alice got plot 1")
check(alice:GetAttribute("Money") == 150, "start money 150, got " .. tostring(alice:GetAttribute("Money")))
check(alice.leaderstats.Geld.Value == 150, "leaderstats")
-- Client-Scripts starten (wie StarterPlayerScripts)
for _, m in Sim.clientModules do
	local copy = m:Clone()
	Sim.data[copy].sourcePath = Sim.data[m].sourcePath
	copy.Parent = alice.PlayerScripts
end
for _, s in Sim.clientScripts do
	local copy = s:Clone()
	Sim.data[copy].sourcePath = Sim.data[s].sourcePath
	copy.Parent = alice.PlayerScripts
	Sim.runScript(copy)
end
Sim.advance(3)
local ui = alice.PlayerGui:FindFirstChild("KebabUI")
check(ui ~= nil, "UI created")
local function invoke(action, payload)
	Sim.advance(0.13, 0.13)
	return remotes.Request:InvokeServer(action, payload)
end
local function state() return invoke("GetState").state end
check(state().tutorialStep == 0, "tutorial step 0")
check(invoke("Tutorial", { action = "continue" }).ok, "continue tutorial")
Sim.advance(1)
check(state().tutorialStep == 1, "tutorial step 1")
local target = state().tutorialTarget
check(Sim.typeof(target) == "Vector3", "tutorial target vector")
local plot = ws.KebabPlots.Plot1
local pad = plot.Pads:FindFirstChild("Pad_stand")
check(pad ~= nil, "stand pad exists")
check((pad.Base.Position - target).Magnitude < 3, "arrow points to stand pad")
-- Pfeil existiert lokal
check(ws:FindFirstChild("KebabTutorialArrow") ~= nil, "3D arrow exists")
alice.Character:PivotTo(Sim.CFrame.new(target + Sim.Vector3.new(5, 3, 0)))
Sim.advance(1)
check(state().tutorialStep == 2, "tutorial step 2 after arriving")
-- Fremder Spieler kann nicht bauen (gleich noch einmal mit Bob)
Sim.triggerPrompt(pad.Base.BuyPrompt, alice)
Sim.advance(1)
local st = state()
check(table.find(st.owned, "stand") ~= nil, "stand owned")
check(st.money == 50, "money after stand 50, got " .. st.money)
check(st.tutorialStep == 3, "tutorial step 3")
check(plot.Buildings:FindFirstChild("sales") ~= nil, "stand built")
check(plot.Pads:FindFirstChild("Pad_stand") == nil, "stand pad removed")
-- Auf Kunden warten
local prompt
for _ = 1, 90 do
	Sim.advance(1)
	for _, sp in plot.Service:GetChildren() do
		local p = sp:FindFirstChild("ServePrompt")
		if p and p:GetAttribute("HasCustomer") then prompt = p end
	end
	if prompt then break end
end
check(prompt ~= nil, "a customer arrived at the counter (t=" .. Sim.now .. ")")
local npcs = #plot.NPCs:GetChildren()
print("npcs on plot:", npcs)
if prompt then
	-- zu weit weg -> kein Verkauf
	alice.Character:PivotTo(Sim.CFrame.new(prompt.Parent.Position + Sim.Vector3.new(60, 0, 0)))
	Sim.triggerPrompt(prompt, alice)
	Sim.advance(0.5)
	check(state().money == 50, "no sale from far away")
	alice.Character:PivotTo(Sim.CFrame.new(prompt.Parent.Position + Sim.Vector3.new(6, 0, 0)))
	Sim.triggerPrompt(prompt, alice)
	Sim.advance(0.5)
	st = state()
	check(st.money == 65, "first sale +15, money " .. st.money)
	check(st.tutorialStep == 4, "tutorial step 4")
	check(st.sales == 1, "sales counted")
	-- Spam: gleicher Prompt sofort erneut -> nichts
	Sim.triggerPrompt(prompt, alice)
	Sim.triggerPrompt(prompt, alice)
	Sim.advance(0.2)
	check(state().money == 65, "no double sale")
end
Sim.alice = alice
Sim.invoke = invoke
Sim.statef = state
Sim.Config = Config
