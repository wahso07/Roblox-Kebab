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
local card = ui:FindFirstChild("NextPurchase", true)
check(card ~= nil and card.Visible, "next-purchase pill visible in the HUD")
local nextTitle = card and card:FindFirstChild("NextTitle", true)
local nextItem = Config.nextGoal(data.Owned)
check(nextItem ~= nil and nextTitle ~= nil and string.find(nextTitle.Text, nextItem.name, 1, true) ~= nil, "pill shows the next purchase: " .. tostring(nextTitle and nextTitle.Text))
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
	for _ = 1, 100 do -- Banner kommen nacheinander (aeltere koennen noch in der Warteschlange stehen)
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
Tutorial.send(alice) -- Client wieder auf den echten Schritt bringen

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
-- Knopf "Markt" in den Optionen funktioniert mit Blende
Sim.advance(3.2)
click(ui.MenuRight.Optionen.Face)
check(ui.SettingsPanel.Visible, "options panel open")
click(holderFace(ui.SettingsPanel, "TeleportMarket"))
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

-------------------------------------------------------------------------------
-- 7) "NEU!"-Hinweis fuer neu freigeschaltete Kaeufe (Umriss + Zeiger)
-------------------------------------------------------------------------------
local function status(id)
	return Config.itemStatus(Config.ItemsById[id], data.Owned)
end
local unlockA, unlockB
local open = {}
for _, b in Config.Items do
	if not data.Owned[b.id] then
		table.insert(open, b)
	end
end
-- das naechste Feld kaufen -> das zweite wird kaufbar (NEU-Hinweis), das
-- (VisiblePads+1)-te erscheint als gesperrte Vorschau
local unlockNext = open[Config.VisiblePads + 1]
unlockA, unlockB = open[1], open[2]
check(unlockNext ~= nil and status(unlockNext.id) == "locked" and status(unlockA.id) == "available" and status(unlockB.id) == "preview", "only the next field is buyable, the next ones are previews")
check(unlockA ~= nil, "found a purchase that unlocks something new")
local previewPad = plot.Pads:FindFirstChild("Pad_" .. unlockB.id)
check(previewPad ~= nil and previewPad:GetAttribute("Preview") == true and previewPad:FindFirstChild("BuyPrompt", true) == nil, "preview pad is shown without a buy prompt")
local denied = invoke("BuyItem", { id = unlockB.id })
check(not denied.ok and string.find(denied.message, unlockA.name, 1, true) ~= nil, "preview item cannot be bought before the next one: " .. tostring(denied.message))
-- Der UI-Test hat vorher alle Optionen umgeschaltet: Wegweiser wieder an
invoke("SaveSettings", { Arrow = true, Popups = true, ReduceFX = false })
Economy.pushState(alice)
Sim.advance(0.5)
if unlockA and unlockB then
	-- weit weg stehen (am Brunnen), damit der Hinweis nicht sofort "erreicht" ist
	alice.Character:PivotTo(Sim.CFrame.new(Layout.SPAWN_POSITION))
	Economy.addMoney(alice, unlockA.price + 10, "reward")
	Sim.advance(3.2)
	local r = invoke("BuyItem", { id = unlockA.id })
	check(r.ok, "buy " .. unlockA.id .. " (unlocks " .. unlockB.id .. "): " .. tostring(r.message))
	Sim.advance(1.5)
	-- (es koennen mehrere Hinweise gleichzeitig da sein: gezielt den neuen suchen)
	local highlight
	for _, h in ws.KebabLocalFX:GetChildren() do
		if h.ClassName == "Highlight" and h.Name == "KebabNewHint" and h.Adornee and h.Adornee:GetAttribute("ItemId") == unlockB.id then
			highlight = h
		end
	end
	check(highlight ~= nil, "NEU outline on the pad of " .. unlockB.id)
	local pointer
	for _, f in ui:GetDescendants() do
		local l = f.Name == "NewHint" and f:FindFirstChild("Label", true)
		if l and string.find(l.Text, unlockB.name, 1, true) then
			pointer = f
		end
	end
	check(pointer ~= nil and pointer.Visible, "NEU pointer names the new item (" .. unlockB.name .. ")")
	-- hingehen -> Hinweis verschwindet
	if highlight and highlight.Adornee then
		alice.Character:PivotTo(Sim.CFrame.new(highlight.Adornee:GetPivot().Position + Sim.Vector3.new(5, 3, 5)))
		Sim.advance(1)
		check(highlight.Parent == nil, "NEU hint disappears when the player arrives")
	end
end

-------------------------------------------------------------------------------
-- 8) Kleine Meldung, sobald ein NEUES GEBAEUDE freigeschaltet werden kann
--    (fuer Multiplikatoren/Manager/Stufen gibt es nach dem Tutorial keine Hinweise)
-------------------------------------------------------------------------------
local function toastTexts()
	local list = {}
	for _, x in ui.Toasts:GetDescendants() do
		if x.ClassName == "TextLabel" then
			table.insert(list, x.Text)
		end
	end
	return table.concat(list, " | ")
end
local building
for _, id in Config.PurchaseOrder do
	local item = Config.ItemsById[id]
	if not data.Owned[id] and item.role == "unlock" then
		building = item
		break
	end
end
-- Sind (durch vorherige Tests) schon alle Gebaeude gekauft, das letzte Gebaeude
-- und alles danach wieder abgeben (betroffene Gebaeude und Stationen neu aufbauen)
if building == nil then
	local lastUnlock
	for i, id in Config.PurchaseOrder do
		if Config.ItemsById[id].role == "unlock" then
			lastUnlock = i
		end
	end
	for i = lastUnlock, #Config.PurchaseOrder do
		local item = Config.ItemsById[Config.PurchaseOrder[i]]
		data.Owned[item.id] = nil
		if item.role == "unlock" and item.earner then
			data.Earners[item.earner] = nil
		end
	end
	building = Config.ItemsById[Config.PurchaseOrder[lastUnlock]]
	data.Money = 0
	Economy.recompute(alice)
	Plots.restore(alice)
	req(SSS.KebabEarners).recompute(alice)
	Economy.pushState(alice)
	Sim.advance(2)
end
check(building ~= nil and not data.Owned[building.id], "a building is left to unlock")
-- die Felder davor kaufen, bis das Gebaeude-Feld sichtbar ist
for _ = 1, 30 do
	if not building or Config.itemStatus(building, data.Owned) == "available" then
		break
	end
	local nextItem
	for _, id in Config.PurchaseOrder do
		if not data.Owned[id] then
			nextItem = Config.ItemsById[id]
			break
		end
	end
	Economy.addMoney(alice, nextItem.price, "reward")
	Sim.advance(0.3)
	invoke("BuyItem", { id = nextItem.id })
	Sim.advance(0.3)
end
check(building and Config.itemStatus(building, data.Owned) == "available", "building field is visible")
-- Vorbedingung: Geld deutlich unter dem Preis (eine fruehere Meldung fuer dieses
-- Gebaeude gilt dann als "verbraucht", die naechste darf wieder kommen)
data.Money = 0
Economy.addMoney(alice, 1, "reward")
Sim.advance(4.5)
check(string.find(toastTexts(), "Neues Gebäude", 1, true) == nil, "no building message before it is affordable")
if building then
	Economy.addMoney(alice, building.price * 2, "reward")
	Sim.advance(2.5)
	local texts = toastTexts()
	check(string.find(texts, "Neues Gebäude freischaltbar", 1, true) ~= nil and string.find(texts, building.name, 1, true) ~= nil, "small message for the new building: " .. texts)
	check(string.find(texts, "leisten", 1, true) == nil, "no generic purchase reminder")
	local marked = false
	for _, x in ui.NextPurchase:GetDescendants() do
		if x.ClassName == "TextLabel" and string.find(x.Text, "✅", 1, true) then
			marked = true
		end
	end
	check(marked, "next-purchase pill marks the purchase as affordable")
end

-------------------------------------------------------------------------------
-- 9) Anzeige ueber der Station + Stufen-Feld: Preis, Ablehnung, fremde Spieler
-------------------------------------------------------------------------------
local Earners = req(SSS.KebabEarners)
local board = alice.PlayerGui:FindFirstChild("EarnerBoard_stand")
local station = plot.Stations:FindFirstChild("Station_stand")
check(board ~= nil and board.ClassName == "BillboardGui" and station ~= nil, "station board exists")
if board and station then
	-- Automatik kurz aus, damit kein Einkommen dazwischenfunkt
	local managers = {}
	for _, earner in Config.Earners do
		if data.Owned[earner.managerItem] then
			managers[earner.managerItem] = true
			data.Owned[earner.managerItem] = nil
		end
	end
	Earners.recompute(alice)
	Sim.advance(Config.Earners[#Config.Earners].interval + 0.5)
	local cost = board.Card.Cost
	local button = station.Button
	local level0 = data.Earners.stand
	local price = Config.earnerLevelCost("stand", level0)
	data.Money = 0
	Economy.addMoney(alice, 1, "reward") -- Anzeige aktualisiert sich bei jeder Geldaenderung
	Sim.advance(0.5)
	check(cost.Text == "", "after the tutorial the big board shows no upgrade hint: " .. cost.Text)
	local fieldPrice = alice.PlayerGui:FindFirstChild("FieldPrice_stand")
	check(fieldPrice ~= nil and fieldPrice.MaxDistance <= 30 and fieldPrice.Price.Text == "⬆ " .. Config.formatMoney(price), "small level price directly at the field: " .. tostring(fieldPrice and fieldPrice.Price.Text))
	-- zu wenig Geld: nichts passiert, das Feld meldet die Ablehnung einmal
	local logBefore = #Sim.remoteLog
	alice.Character:PivotTo(Sim.CFrame.new(button.Position + Sim.Vector3.new(0, 3, 0)))
	Sim.touch(button, alice.Character.HumanoidRootPart)
	Sim.advance(1.5)
	check(data.Earners.stand == level0, "no level without enough money")
	local denied = 0
	for _, e in effectsSince(logBefore, "padDenied", alice) do
		if e.earnerId == "stand" then
			denied += 1
		end
	end
	check(denied == 1, "denied level field gives feedback once (" .. denied .. ")")
	-- Geld fuer genau eine Stufe: Anzeige wird gruen, Kauf beim Draufbleiben
	Economy.addMoney(alice, math.ceil(price), "reward")
	Sim.advance(0.6)
	check(data.Earners.stand == level0 + 1, "standing on the field buys as soon as money arrives")
	alice.Character:PivotTo(Sim.CFrame.new(button.Position + Sim.Vector3.new(14, 3, 0)))
	Sim.advance(0.6)
	Economy.addMoney(alice, math.ceil(Config.earnerLevelCost("stand", level0 + 1)) + 1, "reward")
	Sim.advance(0.3)
	check(fieldPrice.Price.TextColor3 == Sim.Color3.fromRGB(150, 255, 120), "field price turns green when affordable")
	-- fremde Spieler koennen das Feld nicht benutzen
	local bob = Sim.bob
	if bob and bob.Character then
		local before = data.Earners.stand
		Sim.touch(button, bob.Character.HumanoidRootPart)
		Sim.advance(1)
		check(data.Earners.stand == before, "other players cannot use my level field")
	end
	check(Earners.station(alice, "stand") == station, "station lookup")
	for id in managers do
		data.Owned[id] = true
	end
	Earners.recompute(alice)
end

check(#Sim.errors == errorsBefore, "no errors in animation/feel tests")
for i = errorsBefore + 1, #Sim.errors do
	print("  anim error: " .. tostring(Sim.errors[i]))
end
