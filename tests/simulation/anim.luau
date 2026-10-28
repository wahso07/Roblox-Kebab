-- Spielgefuehl (fruehe Phase): Ziel-Karte, Wegweiser, Kauf-Feedback,
-- abgelehnte Kaeufe ohne Bau-Animation, Startbonus nur einmal, Markt-Teleport,
-- Geld-Meilensteine. Alice spielt mit laufendem Client.
local Sim = ...
local check, invoke = Sim.check, Sim.invoke
local alice = Sim.alice
local ws = Sim.Workspace
local SSS = Sim.getService("ServerScriptService")
local req = Sim.makeEnv(nil).require
local Data = req(SSS.KebabData)
local Economy = req(SSS.KebabEconomy)
local Tutorial = req(SSS.KebabTutorial)
local Layout = req(SSS.KebabLayout)
local Config = Sim.Config
local data = Data.get(alice)
local ui = alice.PlayerGui.KebabUI
local plot = ws.KebabPlots.Plot1
local errorsBefore = #Sim.errors

local function click(face)
	Sim.getSignal(face, "Activated"):Fire()
	Sim.advance(0.3)
end
local function holderFace(parent, name)
	local h = parent:FindFirstChild(name, true)
	return h and h:FindFirstChild("Face")
end
-- Geld ohne Einnahmen (passives Einkommen veraendert Money und TotalEarned gleich)
local function spendable()
	return data.Money - data.TotalEarned
end
local function effectsSince(since, kind, player)
	local list = {}
	for i = since + 1, #Sim.remoteLog do
		local e = Sim.remoteLog[i]
		local payload = e.args[1]
		if e.remote == "Effect" and type(payload) == "table" and payload.kind == kind and (player == nil or e.player == player or e.player == "all") then
			table.insert(list, payload)
		end
	end
	return list
end
local function buildStamps()
	local t = {}
	for _, m in plot.Buildings:GetChildren() do
		t[m.Name] = m:GetAttribute("BuildSeq") or 0
	end
	return t
end
local function newStamps(before)
	local changed = {}
	for _, m in plot.Buildings:GetChildren() do
		local seq = m:GetAttribute("BuildSeq") or 0
		if seq ~= (before[m.Name] or 0) then
			table.insert(changed, m.Name)
		end
	end
	return changed
end
local root = alice.Character.HumanoidRootPart
ws.CurrentCamera.CFrame = Sim.CFrame.lookAt(root.Position + Sim.Vector3.new(20, 25, 20), root.Position)

-------------------------------------------------------------------------------
-- 1) Ziel-Karte im HUD: Meilenstein + naechster Kauf + Wegweiser
-------------------------------------------------------------------------------
Sim.advance(1)
local card = ui:FindFirstChild("GoalCard", true)
check(card ~= nil and card.Visible, "goal card visible in the HUD")
local goalTitle = card and card:FindFirstChild("GoalTitle", true)
check(goalTitle ~= nil and #goalTitle.Text > 3, "goal card names a goal: " .. tostring(goalTitle and goalTitle.Text))
local buyLabel = card and card:FindFirstChild("BuyLabel", true)
local nextItem = Config.nextGoal(data.Owned)
check(nextItem ~= nil and buyLabel ~= nil and string.find(buyLabel.Text, nextItem.name, 1, true) ~= nil, "goal card shows the next purchase: " .. tostring(buyLabel and buyLabel.Text))
-- Wegweiser: 📍 setzt Pfeil + Markierung zum Pad des naechsten Kaufs
local arrowBefore = ws:FindFirstChild("KebabTutorialArrow")
check(arrowBefore == nil, "no arrow while no target is set")
local navFace = holderFace(card, "NavButton")
check(navFace ~= nil, "nav button exists")
if navFace then
	click(navFace)
end
local arrow = ws:FindFirstChild("KebabTutorialArrow")
check(arrow ~= nil, "nav button shows the 3D arrow")
local marker = ws:FindFirstChild("KebabTutorialMarker")
local pad = nextItem and plot.Pads:FindFirstChild("Pad_" .. nextItem.id)
if pad and marker then
	local _, size = marker:GetBoundingBox()
	local cf = marker:GetBoundingBox()
	check((Sim.Vector3.new(cf.Position.X, 0, cf.Position.Z) - Sim.Vector3.new(pad.Base.Position.X, 0, pad.Base.Position.Z)).Magnitude < 3, "marker sits on the pad of the next purchase")
	check(size.X > 2, "marker has a visible size")
end
-- Shop zeigt den empfohlenen Kauf oben mit Hervorhebung
click(ui.MenuLeft.Shop.Face)
local recommended = ui.ShopPanel:FindFirstChild("Recommended", true)
check(ui.ShopPanel.Visible and recommended ~= nil, "shop highlights the recommended item")
click(ui.MenuLeft.Shop.Face) -- schliessen

-------------------------------------------------------------------------------
-- 2) Abgelehnter Kauf: keine Bau-Animation, nichts abgebucht, klare Meldung
-------------------------------------------------------------------------------
local target
for _, model in plot.Pads:GetChildren() do
	local item = Config.ItemsById[model:GetAttribute("ItemId") or ""]
	if item and Config.itemStatus(item, data.Owned) == "available" then
		target = target or { model = model, item = item }
	end
end
check(target ~= nil, "an own pad for an available item exists")
if target then
	alice.Character:PivotTo(Sim.CFrame.new(target.model.Base.Position + Sim.Vector3.new(0, 3, 6)))
	Sim.advance(0.5)
	local buttonHome = target.model.Button.CFrame
	local logBefore = #Sim.remoteLog
	local stamps = buildStamps()
	data.Money = target.item.price - 1
	local money0 = spendable()
	Sim.touch(target.model.Button, alice.Character.HumanoidRootPart)
	Sim.advance(0.6)
	check(not data.Owned[target.item.id], "not enough money: item not bought")
	check(spendable() == money0, "not enough money: nothing charged")
	local denied = effectsSince(logBefore, "padDenied", alice)
	check(#denied == 1 and string.find(tostring(denied[1].message), "fehl", 1, true) ~= nil, "pad denied effect with missing amount: " .. tostring(denied[1] and denied[1].message))
	check(#effectsSince(logBefore, "build") == 0, "failed purchase triggers no build effect")
	check(#newStamps(stamps) == 0, "failed purchase stamps no build animation")
	-- Mehrfach-Antippen: hoechstens eine Ablehnung pro Sekunde, keine Fehler
	for _ = 1, 4 do
		Sim.touch(target.model.Button, alice.Character.HumanoidRootPart)
	end
	Sim.advance(0.3)
	check(#effectsSince(logBefore, "padDenied", alice) <= 2, "denial feedback is rate limited")
	-- Knopf sinkt nach mehreren Ablehnungen nicht ab (Ruhelage bleibt)
	Sim.advance(1.5)
	check((target.model.Button.Position - buttonHome.Position).Magnitude < 0.01, "button back in its rest position (no sinking)")
	check(target.model.Button.Color ~= Sim.Color3.fromRGB(220, 60, 50), "button color restored after the denial")

	-------------------------------------------------------------------------
	-- 3) Erfolgreicher Kauf: genau einmal bezahlt, Bau-Effekt, Animation
	-------------------------------------------------------------------------
	logBefore = #Sim.remoteLog
	stamps = buildStamps()
	data.Money = target.item.price + 5
	money0 = spendable()
	Sim.touch(target.model.Button, alice.Character.HumanoidRootPart)
	Sim.touch(target.model.Button, alice.Character.HumanoidRootPart)
	Sim.advance(0.2)
	check(data.Owned[target.item.id] == true, "pad purchase works")
	check(spendable() == money0 - target.item.price, "charged exactly once despite double touch")
	local builds = effectsSince(logBefore, "build")
	check(#builds == 1 and builds[1].itemId == target.item.id and builds[1].ownerUserId == alice.UserId, "exactly one build effect for the owner")
	local changed = newStamps(stamps)
	check(#changed >= 1, "purchase stamps a build animation (" .. table.concat(changed, ",") .. ")")
	-- Bestaetigungs-Banner mit dem Namen (Banner kommen nacheinander)
	local bannerFound = false
	for _ = 1, 40 do
		Sim.advance(0.2)
		for _, banner in ui:GetChildren() do
			local title = banner.Name == "Banner" and banner:FindFirstChild("Title", true)
			if title and string.find(title.Text, target.item.name, 1, true) then
				bannerFound = true
			end
		end
		if bannerFound then
			break
		end
	end
	check(bannerFound, "confirmation banner names the new building (" .. target.item.name .. ")")
	Sim.advance(4)
end

-------------------------------------------------------------------------------
-- 4) Startbonus gibt es nur einmal (auch wenn der Schritt zurueckgesetzt wird)
-------------------------------------------------------------------------------
check(data.Tutorial.Bonus == true, "tutorial bonus flag saved")
local step0 = data.Tutorial.Step
data.Tutorial.Step = 3
local before = spendable()
Tutorial.onSale(alice)
check(spendable() == before, "start bonus is never paid twice")
check(data.Tutorial.Step == 4, "tutorial step still advances")
data.Tutorial.Step = step0

-------------------------------------------------------------------------------
-- 5) Teleport zum Markt und zurueck (mit Abklingzeit)
-------------------------------------------------------------------------------
Sim.advance(3.5)
check(invoke("TeleportMarket").ok, "teleport to market")
Sim.advance(0.5)
local position = alice.Character.HumanoidRootPart.Position
check((position - Layout.SPAWN_POSITION).Magnitude < 6, "player stands at the market fountain")
check(not invoke("TeleportHome").ok, "teleport cooldown prevents spam")
Sim.advance(3.2)
check(invoke("TeleportHome").ok, "teleport home after cooldown")
Sim.advance(0.5)
local Plots = req(SSS.KebabPlots)
local home = alice.Character.HumanoidRootPart.Position
check((home - Plots.spawnCFrame(1).Position).Magnitude < 10, "player is back on the own plot")
-- Menue-Knopf "Markt" funktioniert mit Blende (kein Panel)
Sim.advance(3.2)
click(ui.MenuRight.Markt.Face)
Sim.advance(0.6)
check((alice.Character.HumanoidRootPart.Position - Layout.SPAWN_POSITION).Magnitude < 6, "menu button 'Markt' teleports")
local fade = ui:FindFirstChild("FadeOverlay", true)
check(fade == nil or fade.BackgroundTransparency > 0.95, "fade overlay is gone again")
Sim.advance(3.2)
invoke("TeleportHome")
Sim.advance(0.5)

-------------------------------------------------------------------------------
-- 6) Geld-Meilenstein: einmalig gefeiert
-------------------------------------------------------------------------------
local mark = data.Stats.MoneyMark
local nextMark = if mark <= 0 then 1000 else mark * 10
data.TotalEarned = nextMark - 10
local logBefore = #Sim.remoteLog
Economy.addMoney(alice, 20, "sale")
Economy.addMoney(alice, 20, "sale")
local goals = effectsSince(logBefore, "moneyGoal", alice)
check(#goals == 1 and goals[1].amount == nextMark and data.Stats.MoneyMark == nextMark, "money goal celebrated once (" .. nextMark .. ")")
Sim.advance(3)

check(#Sim.errors == errorsBefore, "no errors in animation/feel tests")
for i = errorsBefore + 1, #Sim.errors do
	print("  anim error: " .. tostring(Sim.errors[i]))
end
