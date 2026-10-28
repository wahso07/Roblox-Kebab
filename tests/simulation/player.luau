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
-- Begruessung: kompakte Karte mit "Los geht's", kein langer Text
local welcome = ui:FindFirstChild("Welcome")
check(welcome ~= nil and welcome.Visible, "welcome card visible")
check(welcome and welcome:FindFirstChild("Start", true) ~= nil, "welcome has start button")
local root = alice.Character.HumanoidRootPart
local plot = ws.KebabPlots.Plot1
local pad = plot.Pads:FindFirstChild("Pad_stand")
check(pad ~= nil, "stand pad exists")
check((root.Position - pad.Base.Position).Magnitude > 80, "before 'Los geht's' the player is not on the plot yet")
-- Blueprint (Hologramm) des ersten Gebaeudes am Pad
local blueprint = pad:FindFirstChild("Blueprint")
check(blueprint ~= nil and #blueprint:GetChildren() > 5, "stand pad shows a blueprint hologram")
-- Bild: Bauplan-Hologramm am ersten Baupunkt
Sim.exportName = "scene_bauplan.json"
__load(HERE .. "export.luau", nil)(Sim)
Sim.exportName = nil
check(invoke("Tutorial", { action = "continue" }).ok, "continue tutorial")
Sim.advance(1)
check(state().tutorialStep == 2, "tutorial step 2 directly after 'Los geht's'")
check(not invoke("Tutorial", { action = "continue" }).ok, "continue works only once")
check((root.Position - pad.Base.Position).Magnitude < 35, "teleported right next to the first pad: " .. (root.Position - pad.Base.Position).Magnitude)
local target = state().tutorialTarget
check(Sim.typeof(target) == "Vector3", "tutorial target vector")
check((pad.Base.Position - target).Magnitude < 3, "arrow points to stand pad")
-- Pfeil und Markierung existieren lokal
check(ws:FindFirstChild("KebabTutorialArrow") ~= nil, "3D arrow exists")
check(ws:FindFirstChild("KebabTutorialMarker") ~= nil, "3D marker exists")
local banner = ui:FindFirstChild("TutorialBanner", true)
check(banner ~= nil and banner.Visible, "tutorial banner visible")
-- Kamera folgt dem Spieler (wie in Roblox), damit lokale Effekte sichtbar sind
local camera = ws.CurrentCamera
camera.CFrame = Sim.CFrame.lookAt(root.Position + Sim.Vector3.new(20, 25, 20), pad.Base.Position)
-- Bauen: Pad betreten
Sim.triggerPrompt(pad.Base.BuyPrompt, alice)
Sim.advance(0.3, 0.1)
local sales = plot.Buildings:FindFirstChild("sales")
check(sales ~= nil, "stand built")
local seq = sales and sales:GetAttribute("BuildSeq")
check(seq ~= nil and sales:GetAttribute("BuildTime") ~= nil, "new building carries a build stamp")
local marked, hiddenNow = 0, 0
if sales then
	for _, d in sales:GetDescendants() do
		if Sim.isA(d.ClassName, "BasePart") and d:GetAttribute("Built") == seq then
			marked += 1
			if d.Transparency >= 0.99 then
				hiddenNow += 1
			end
		end
	end
end
check(marked > 10, "new parts are marked for the build animation: " .. marked)
check(hiddenNow > 0, "client build animation is running (" .. hiddenNow .. " parts still hidden)")
-- Bild: Stand mitten im Aufbau (ca. 0,5 s nach dem Kauf)
Sim.advance(0.2, 0.05)
Sim.exportName = "scene_bau.json"
__load(HERE .. "export.luau", nil)(Sim)
Sim.exportName = nil
Sim.advance(3.85)
local st = state()
check(table.find(st.owned, "stand") ~= nil, "stand owned")
check(st.money == 50, "money after stand 50, got " .. st.money)
check(st.tutorialStep == 3, "tutorial step 3")
check(plot.Pads:FindFirstChild("Pad_stand") == nil, "stand pad removed")
-- Nach der Animation steht jedes Teil exakt dort, wo der Server es gebaut hat:
-- Vergleich mit einem frischen Server-Neubau derselben Gruppe (ohne Animation)
do
	local Plots = Sim.makeEnv(nil).require(Sim.getService("ServerScriptService").KebabPlots)
	local frame = Plots.getFrame(1)
	local function skip(part)
		local ancestor = part.Parent
		while ancestor and ancestor ~= sales do
			if ancestor:HasTag("KebabWorker") or ancestor:HasTag("KebabSpit") or ancestor:HasTag("KebabRotor") or ancestor:HasTag("KebabNPC") then
				return true
			end
			ancestor = ancestor.Parent
		end
		return part:HasTag("KebabBeltItem")
	end
	local function snapshot(model)
		local list = {}
		for _, d in model:GetDescendants() do
			if Sim.isA(d.ClassName, "BasePart") and not skip(d) then
				local rel = frame:ToObjectSpace(d.CFrame)
				table.insert(list, string.format("%s|%.2f|%.2f|%.2f|%.2f|%.2f", d.Name, rel.X, rel.Y, rel.Z, d.Transparency, rel.LookVector.Y))
			end
		end
		table.sort(list)
		return list
	end
	local animated = snapshot(sales)
	local fresh = Plots.rebuildGroup(alice, "sales")
	Sim.advance(0.1)
	check(fresh ~= nil and fresh:GetAttribute("BuildSeq") == nil, "plain rebuild is not animated")
	local reference = snapshot(fresh)
	local same = #animated == #reference
	local firstDiff = nil
	for i = 1, math.max(#animated, #reference) do
		if animated[i] ~= reference[i] then
			same = false
			firstDiff = firstDiff or (tostring(animated[i]) .. " vs " .. tostring(reference[i]))
		end
	end
	check(same, "after the build animation every part is exactly at its server position (" .. #animated .. " parts) " .. tostring(firstDiff))
	sales = fresh
end
-- Auf den Tutorial-Kunden warten (kommt sofort durch das Tor)
local tStand = Sim.now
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
check(Sim.now - tStand < 45, "tutorial customer arrives quickly: " .. (Sim.now - tStand) .. "s")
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
	-- erster Verkauf +$15 und einmaliger Startbonus $75 (damit der naechste Kauf sofort klappt)
	check(st.money == 140, "first sale +15 and start bonus +75, money " .. st.money)
	check(st.tutorialStep == 4, "tutorial step 4")
	check(st.sales == 1, "sales counted")
	-- Spam: gleicher Prompt sofort erneut -> nichts
	Sim.triggerPrompt(prompt, alice)
	Sim.triggerPrompt(prompt, alice)
	Sim.advance(0.2)
	check(state().money == 140, "no double sale")
	local nextItem = Config.ItemsById[Config.nextGoal({ stand = true }).id]
	check(nextItem ~= nil and nextItem.price <= 140, "after the first sale the next purchase is affordable")
end
Sim.alice = alice
Sim.invoke = invoke
Sim.statef = state
Sim.Config = Config
