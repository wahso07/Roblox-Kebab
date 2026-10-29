-- Bildschirmfotos der UI (fuer README und zur Kontrolle der Optik)
-- Laeuft als eigenes Szenario: SCENARIO_FILE=uishots_scenario.luau
local Sim = ...
local alice = Sim.alice
local ui = alice.PlayerGui.KebabUI
local exportGui = __load(HERE .. "guiexport.luau", nil)(Sim)
local function click(face)
	Sim.getSignal(face, "Activated"):Fire()
	Sim.advance(0.6)
end
local function closeAll()
	for _, child in ui:GetChildren() do
		if string.sub(child.Name, -5) == "Panel" and child.Visible then
			local close = child:FindFirstChild("Header") and child.Header:FindFirstChild("Button", true)
			if close then
				click(close:FindFirstChild("Face") or close)
			end
		end
	end
	Sim.advance(0.5)
end
Sim.advance(2)
exportGui(alice, "ui_hud.json")
for _, entry in { { "MenuLeft", "Shop", "ui_shop.json" }, { "MenuLeft", "Upgrades", "ui_upgrades.json" }, { "MenuLeft", "Pets", "ui_pets.json" }, { "MenuLeft", "Aufgaben", "ui_quests.json" }, { "MenuLeft", "Bonus", "ui_daily.json" } } do
	local menu = ui:FindFirstChild(entry[1])
	local holder = menu and menu:FindFirstChild(entry[2])
	if holder then
		click(holder:FindFirstChild("Face") or holder)
		exportGui(alice, entry[3])
		closeAll()
	else
		print("menu button missing", entry[2])
	end
end
