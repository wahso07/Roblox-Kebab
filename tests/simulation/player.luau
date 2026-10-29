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
check(alice:GetAttribute("Money") == Config.StartMoney, "start money, got " .. tostring(alice:GetAttribute("Money")))
check(alice.leaderstats.Geld.Value == Config.StartMoney, "leaderstats")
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
local marked, hiddenNow, flying = 0, 0, 0
local midPos = {}
if sales then
	for _, d in sales:GetDescendants() do
		if Sim.isA(d.ClassName, "BasePart") and d:GetAttribute("Built") == seq then
			marked += 1
			midPos[d] = d.Position
			-- nur lokal ausgeblendet: die echte Transparenz bleibt unangetastet
			if d.LocalTransparencyModifier >= 0.99 then
				hiddenNow += 1
			end
			if not d.CanCollide and d.LocalTransparencyModifier < 0.99 then
				flying += 1
			end
		end
	end
end
check(marked > 10, "new parts are marked for the build animation: " .. marked)
check(hiddenNow > 0, "client build animation is running (" .. hiddenNow .. " parts still hidden)")
check(flying > 0, "build pieces are in flight (" .. flying .. ")")
-- unsichtbare Kollisions-Kopien halten den Platz frei, solange Teile fliegen
local ghosts = 0
local localFx = ws:FindFirstChild("KebabLocalFX")
if localFx then
	for _, g in localFx:GetChildren() do
		if g.Name == "BuildGhost" then
			ghosts += 1
			check(g.Transparency == 1 and g.CanCollide and #g:GetChildren() == 0 and #g:GetTags() == 0, "collision ghost is invisible, solid and bare")
		end
	end
end
check(ghosts > 0, "collision ghosts exist during the flight: " .. ghosts)
-- Bild: Stand mitten im Aufbau (ca. 0,5 s nach dem Kauf)
Sim.advance(0.2, 0.05)
Sim.exportName = "scene_bau.json"
__load(HERE .. "export.luau", nil)(Sim)
Sim.exportName = nil
Sim.advance(3.85)
local st = state()
check(table.find(st.owned, "stand") ~= nil, "stand owned")
check(st.money == Config.StartMoney - Config.ItemsById.stand.price, "money after stand, got " .. st.money)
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
				table.insert(list, string.format("%s|%.2f|%.2f|%.2f|%.2f|%.2f|%.2f|%s", d.Name, rel.X, rel.Y, rel.Z, d.Transparency, d.LocalTransparencyModifier, rel.LookVector.Y, tostring(d.CanCollide)))
			end
		end
		table.sort(list)
		return list
	end
	-- waehrend der Animation waren viele Teile noch unterwegs (nicht an ihrem Platz)
	local away = 0
	for d, pos in midPos do
		if d.Parent and (d.Position - pos).Magnitude > 2 then
			away += 1
		end
	end
	check(away >= 5, "pieces flew in from elsewhere (" .. away .. " parts were away from their place)")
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
	local leftover = 0
	for _, g in (ws:FindFirstChild("KebabLocalFX") and ws.KebabLocalFX:GetChildren() or {}) do
		if g.Name == "BuildGhost" then
			leftover += 1
		end
	end
	check(leftover == 0, "collision ghosts are removed after the animation (" .. leftover .. ")")
	sales = fresh
end
-- Station des Doenerstands: Feld (Stufen kaufen) + E (verkaufen)
local station = plot.Stations:FindFirstChild("Station_stand")
check(station ~= nil, "stand station exists after buying the stand")
local sellPrompt = station and station:FindFirstChild("SellPrompt", true)
check(sellPrompt ~= nil and sellPrompt.Enabled and sellPrompt.KeyboardKeyCode == Sim.Enum.KeyCode.E, "sell prompt with E")
check(station:GetAttribute("Level") == 1 and station:GetAttribute("Auto") == false, "station level 1, manual")
check((station.Base.Position - state().tutorialTarget).Magnitude < 3, "tutorial arrow points to the station")
local board = alice.PlayerGui:FindFirstChild("EarnerBoard_stand")
check(board ~= nil and board.Card.Status.Text:find("E drücken") ~= nil, "board above the station: " .. tostring(board and board.Card.Status.Text))
local money0 = state().money
-- zu weit weg -> kein Verkauf
alice.Character:PivotTo(Sim.CFrame.new(station.Base.Position + Sim.Vector3.new(60, 3, 0)))
Sim.triggerPrompt(sellPrompt, alice)
Sim.advance(2)
check(state().money == money0, "no sale from far away")
alice.Character:PivotTo(Sim.CFrame.new(station.Base.Position + Sim.Vector3.new(9, 3, 0)))
Sim.triggerPrompt(sellPrompt, alice)
Sim.advance(0.3)
check(station:GetAttribute("Running") == true, "cycle running")
check(board.Card.Status.Text:find("zubereitet") ~= nil, "board shows the running cycle")
-- Spam waehrend des Durchlaufs -> kein zweiter Durchlauf
Sim.triggerPrompt(sellPrompt, alice)
Sim.triggerPrompt(sellPrompt, alice)
Sim.advance(1)
st = state()
local value1 = Config.Earners[1].value
check(st.money == money0 + value1 + 25, "first sale + start bonus: " .. st.money)
check(st.tutorialStep == 4, "tutorial step 4 after the first sale")
check(st.sales == 1, "sales counted once")
check(station:GetAttribute("Running") == false, "manual cycle stops after one run")
-- Aufs Feld stellen: Stufen werden gekauft, solange man darauf steht
local levelCost = Config.earnerLevelCost("stand", 1)
check(levelCost <= st.money, "level 2 is affordable after the first sale")
alice.Character:PivotTo(Sim.CFrame.new(station.Button.Position + Sim.Vector3.new(0, 3, 0)))
Sim.touch(station.Button, alice.Character.HumanoidRootPart)
Sim.advance(0.3)
check(station:GetAttribute("Level") == 2, "stepping on the field buys a level: " .. tostring(station:GetAttribute("Level")))
check(state().tutorialStep == 5, "tutorial finished after the first level")
Sim.advance(3)
local lv = station:GetAttribute("Level")
check(lv > 2, "holding on the field keeps buying: " .. tostring(lv))
local moneyNow = state().money
check(moneyNow >= 0 and moneyNow < Config.earnerLevelCost("stand", lv), "bought until the money ran out")
-- vom Feld gehen -> kein weiterer Kauf
alice.Character:PivotTo(Sim.CFrame.new(station.Base.Position + Sim.Vector3.new(12, 3, 0)))
for _ = 1, 40 do
	Sim.triggerPrompt(sellPrompt, alice)
	Sim.advance(1.1)
end
check(station:GetAttribute("Level") == lv, "leaving the field stops buying")
check(state().money > moneyNow + 30, "selling by hand earns money: " .. state().money)
Sim.alice = alice
Sim.invoke = invoke
Sim.statef = state
Sim.Config = Config
