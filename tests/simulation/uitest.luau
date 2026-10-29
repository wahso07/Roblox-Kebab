local Sim = ...
local check = Sim.check
local alice = Sim.alice
local ui = alice.PlayerGui.KebabUI
local errorsBefore = #Sim.errors
local function click(face)
	Sim.getSignal(face, "Activated"):Fire()
	Sim.advance(0.3)
end
local function faces(container)
	local list = {}
	for _, x in container:GetDescendants() do
		if x.ClassName == "TextButton" and x.Name == "Face" then
			table.insert(list, x)
		end
	end
	return list
end
local function openPanels()
	local list = {}
	for _, child in ui:GetChildren() do
		if child.ClassName == "Frame" and child.Visible and string.sub(child.Name, -5) == "Panel" then
			table.insert(list, child)
		end
	end
	return list
end

check(ui:FindFirstChild("MenuLeft") ~= nil and ui:FindFirstChild("MenuRight") ~= nil, "menu columns exist")
check(ui:FindFirstChild("HUD") ~= nil, "HUD exists")
local expected = { "Robux", "Pets", "Rebirth", "Daily", "Quests", "Quiz", "Settings" }
for _, name in expected do
	check(ui:FindFirstChild(name .. "Panel") ~= nil, "panel exists: " .. name)
end

local clicked = 0
local opened = {}
for _, columnName in { "MenuLeft", "MenuRight" } do
	for _, holder in ui[columnName]:GetChildren() do
		local face = holder:FindFirstChild("Face")
		-- "Heim" und "Markt" teleportieren (kein Panel) -> eigener Test
		if face then
			click(face)
			clicked += 1
			local visible = openPanels()
			check(#visible == 1, "menu button " .. holder.Name .. " opens exactly one panel (" .. #visible .. ")")
			local panel = visible[1]
			if panel then
				opened[panel.Name] = true
				-- alle Knoepfe im offenen Panel einmal druecken (Kaufen, Tabs, Ausruesten ...)
				for _, x in faces(panel) do
					-- Rebirth-Knopf und Reise-Knoepfe haben eigene Tests
					local special = x.Parent and (x.Parent.Name == "TeleportHome" or x.Parent.Name == "TeleportMarket" or x.Parent.Name == "DoRebirth")
					if x.Parent and x:IsDescendantOf(panel) and x.Text ~= "✕" and not special then
						click(x)
						clicked += 1
						-- "Öffnen" eines Eis zeigt die Bestaetigung -> abbrechen
						local overlay = ui:FindFirstChild("HatchOverlay")
						if overlay and overlay.Visible then
							local cancel = overlay:FindFirstChild("Cancel", true)
							if cancel then
								click(cancel.Face)
							end
							check(not overlay.Visible, "hatch confirm can be cancelled")
						end
						if not panel.Visible then
							break
						end
					end
				end
				-- Schliessen ueber das X
				if panel.Visible then
					local close
					for _, x in faces(panel.Header) do
						if x.Text == "✕" then
							close = x
						end
					end
					check(close ~= nil, panel.Name .. " has close button")
					if close then
						click(close)
					end
					check(not panel.Visible, panel.Name .. " closes with X")
				end
			end
		end
	end
end
print("ui buttons clicked:", clicked)
for _, name in expected do
	-- das Quiz oeffnet sich am Quiz-Stand (Test unten), nicht ueber das Menue
	if name ~= "Quiz" then
		check(opened[name .. "Panel"], "menu opened " .. name)
	end
end
check(#Sim.errors == errorsBefore, "no errors clicking through UI")
for i = errorsBefore + 1, #Sim.errors do
	print("  ui error: " .. tostring(Sim.errors[i]))
end

-- Shop-Terminal oeffnet Shop
local terminal = Sim.Workspace.KebabWorld.ShopCenter.Maschinen.ShopTerminal
Sim.triggerPrompt(terminal.ProximityPrompt, alice)
Sim.advance(0.5)
check(ui.RobuxPanel.Visible, "terminal opens shop")
-- Ei-Station oeffnet das Pets-Menue mit diesem Ei
local station = Sim.Workspace.KebabWorld.PetPlaza:FindFirstChild("EggStation_basic")
check(station ~= nil, "egg station exists")
if station then
	local prompt = station:FindFirstChild("EggPrompt", true)
	check(prompt ~= nil and prompt:GetAttribute("OpenEgg") == "basic", "egg prompt exists")
	if prompt then
		Sim.triggerPrompt(prompt, alice)
		Sim.advance(0.5)
		check(ui.PetsPanel.Visible and not ui.RobuxPanel.Visible, "egg prompt opens pets panel")
	end
end
local quizPrompt
for _, x in Sim.Workspace.KebabWorld.PetPlaza:GetDescendants() do
	if x.ClassName == "ProximityPrompt" and x:GetAttribute("OpenQuiz") then
		quizPrompt = x
	end
end
check(quizPrompt ~= nil, "quiz prompt exists")
if quizPrompt then
	Sim.triggerPrompt(quizPrompt, alice)
	Sim.advance(0.5)
	check(ui.QuizPanel.Visible, "quiz prompt opens quiz panel")
end
for _, panel in openPanels() do
	panel.Visible = false
end
-- Klick-Test kann die Theken-Einteilung verstellt haben -> zurueck auf automatisch
Sim.advance(0.2)
Sim.invoke("SetStaffCounter", { value = -1 })
