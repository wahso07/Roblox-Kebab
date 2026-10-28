local Sim = ...
local check = Sim.check
local alice = Sim.alice
local ui = alice.PlayerGui.KebabUI
local errorsBefore = #Sim.errors
local function click(button)
	Sim.getSignal(button, "Activated"):Fire()
	Sim.advance(0.3)
end
local menu = ui.Menu
local clicked = 0
for _, b in menu:GetChildren() do
	if b.ClassName == "TextButton" then
		click(b) clicked += 1
		-- Tabs/Knoepfe im offenen Panel
		for _, panel in ui:GetChildren() do
			if panel.ClassName == "Frame" and panel.Visible and string.find(panel.Name, "Panel") then
				for _, x in panel:GetDescendants() do
					if x.ClassName == "TextButton" and x.Text ~= "✕" and x.Text ~= "Überspringen" and x.Text ~= "Los" then
						click(x) clicked += 1
						if not panel.Visible then break end
					end
				end
			end
		end
		click(b)
	end
end
print("ui buttons clicked:", clicked)
check(#Sim.errors == errorsBefore, "no errors clicking through UI")
-- Shop-Terminal oeffnet Shop
local terminal = Sim.Workspace.KebabWorld.ShopCenter.Maschinen.ShopTerminal
Sim.triggerPrompt(terminal.ProximityPrompt, alice)
Sim.advance(0.5)
check(ui.ShopPanel.Visible, "terminal opens shop")
