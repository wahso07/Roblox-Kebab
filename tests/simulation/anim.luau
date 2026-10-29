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

-------------------------------------------------------------------------------
-- 7) "NEU!"-Hinweis fuer neu freigeschaltete Kaeufe (Umriss + Zeiger)
-------------------------------------------------------------------------------
local function status(id)
	return Config.itemStatus(Config.ItemsById[id], data.Owned)
end
local unlockA, unlockB
for _, b in Config.Items do
	if not unlockA and status(b.id) == "locked" then
		local missing = Config.missingRequirements(b.requires, data.Owned)
		if #missing == 1 and status(missing[1]) == "available" then
			unlockA, unlockB = Config.ItemsById[missing[1]], b
		end
	end
end
check(unlockA ~= nil, "found a purchase that unlocks something new")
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
-- 8) Kaufkraft-Erinnerung: naechster Kauf 12 s bezahlbar -> ein Hinweis
-------------------------------------------------------------------------------
-- (je Kauf wird nur einmal erinnert; das gerade freigeschaltete Objekt war noch nie
-- Ziel -> billigere Ziele vorher kaufen, bis es das naechste Ziel ist)
local goalItem = Config.nextGoal(data.Owned)
for _ = 1, 20 do
	if not goalItem or not unlockB or goalItem.id == unlockB.id then
		break
	end
	Economy.addMoney(alice, goalItem.price, "reward")
	Sim.advance(0.4)
	invoke("BuyItem", { id = goalItem.id })
	Sim.advance(0.4)
	goalItem = Config.nextGoal(data.Owned)
end
check(goalItem ~= nil and unlockB ~= nil and goalItem.id == unlockB.id, "newly unlocked item is now the next goal")
if goalItem then
	Sim.advance(1)
	Economy.addMoney(alice, goalItem.price * 2, "reward")
	Sim.advance(13.5)
	local found = false
	for _, x in ui:GetDescendants() do
		if x.ClassName == "TextLabel" and string.find(x.Text, "leisten", 1, true) and string.find(x.Text, goalItem.name, 1, true) then
			found = true
		end
	end
	check(found, "affordability reminder for " .. goalItem.name)
	local buyLabel2 = ui:FindFirstChild("BuyLabel", true)
	check(buyLabel2 ~= nil and string.find(buyLabel2.Text, "✅", 1, true) ~= nil, "goal card marks the next purchase as affordable")
end

-------------------------------------------------------------------------------
-- 9) Stand-Anzeige an der Theke: Verkaufswert + Upgrades direkt in der Welt
-------------------------------------------------------------------------------
local board = alice.PlayerGui:FindFirstChild("StandBoard")
check(board ~= nil and board.ClassName == "BillboardGui", "stand board exists")
if board then
	local sum, n = Sim.Vector3.new(0, 0, 0), 0
	for _, part in plot.Service:GetChildren() do
		if Sim.isA(part.ClassName, "BasePart") then
			sum += part.Position
			n += 1
		end
	end
	local counter = sum / math.max(n, 1)
	alice.Character:PivotTo(Sim.CFrame.new(counter + Sim.Vector3.new(120, 3, 0)))
	Sim.advance(0.6)
	check(not board.Enabled, "stand board hidden when far away")
	alice.Character:PivotTo(Sim.CFrame.new(counter + Sim.Vector3.new(8, 3, 0)))
	Sim.advance(0.6)
	check(board.Enabled, "stand board shown at the own counter")
	local earn = board:FindFirstChild("Earn", true)
	check(earn ~= nil and string.find(earn.Text, "pro Döner", 1, true) ~= nil, "stand board shows the sale value: " .. tostring(earn and earn.Text))
	local priceInfo = board:FindFirstChild("Upgrade_price", true)
	check(priceInfo ~= nil and not priceInfo:IsA("GuiButton"), "board shows the price upgrade (display only, buying is on the floor pads)")
	-- Upgrades werden auf den runden Feldern neben der Theke gekauft
	local pad = plot.Pads:FindFirstChild("UpPad_price")
	check(pad ~= nil, "round upgrade pad 'Geheimrezept' next to the counter")
	if pad and priceInfo then
		local button = pad:FindFirstChild("Button")
		local root = alice.Character.HumanoidRootPart
		local level0 = data.Upgrades.price or 0
		local cost = Config.upgradeCost("price", level0)
		-- zu wenig Geld: nichts passiert, Pad meldet die Ablehnung
		data.Money = 0
		Economy.addMoney(alice, 1, "reward")
		Sim.advance(1.3)
		check(string.find(priceInfo:FindFirstChild("Cost").Text, "Fehlt", 1, true) ~= nil, "board shows the missing amount")
		local effects = #Sim.remoteLog
		alice.Character:PivotTo(Sim.CFrame.new(button.Position + Sim.Vector3.new(0, 3, 0)))
		Sim.touch(button, root)
		Sim.advance(0.5)
		check((data.Upgrades.price or 0) == level0, "no upgrade without enough money")
		local denied = 0
		for i = effects + 1, #Sim.remoteLog do
			local e = Sim.remoteLog[i]
			if e.remote == "Effect" and type(e.args[1]) == "table" and e.args[1].kind == "padDenied" and e.args[1].upgradeId == "price" then
				denied += 1
			end
		end
		check(denied == 1, "denied upgrade pad gives feedback once")
		local status = pad:FindFirstChild("Status", true)
		check(status ~= nil and string.find(status.Text, "Fehlt", 1, true) ~= nil, "upgrade pad sign shows the missing amount: " .. tostring(status and status.Text))
		-- genug Geld fuer genau zwei Stufen
		if cost then
			local cost2 = Config.upgradeCost("price", level0 + 1) or 0
			Economy.addMoney(alice, cost + cost2 + 5, "reward")
			Sim.advance(1.5)
			check(string.find(status.Text, "Drauftreten", 1, true) ~= nil, "upgrade pad says step on it when affordable")
			Sim.touch(button, root)
			Sim.advance(0.5)
			check((data.Upgrades.price or 0) == level0 + 1, "stepping on the upgrade pad buys one level")
			local priceLabel = pad:FindFirstChild("Price", true)
			check(priceLabel ~= nil and priceLabel.Text == Config.formatMoney(cost2), "pad shows the next price: " .. tostring(priceLabel and priceLabel.Text))
			-- weiter draufstehen kauft nicht noch einmal
			Sim.advance(1.5)
			Sim.touch(button, root)
			Sim.advance(0.5)
			check((data.Upgrades.price or 0) == level0 + 1, "standing on the pad does not buy again")
			-- runter und wieder drauf: naechste Stufe
			alice.Character:PivotTo(Sim.CFrame.new(button.Position + Sim.Vector3.new(14, 3, 0)))
			Sim.advance(0.8)
			alice.Character:PivotTo(Sim.CFrame.new(button.Position + Sim.Vector3.new(0, 3, 0)))
			Sim.touch(button, root)
			Sim.advance(0.5)
			check((data.Upgrades.price or 0) == level0 + 2, "step off and on again buys the next level")
		end
		-- fremde Spieler koennen das Pad nicht benutzen
		local bob = Sim.bob
		if bob and bob.Character then
			local before = data.Upgrades.price or 0
			Economy.addMoney(alice, 100000, "reward")
			Sim.advance(1.5)
			Sim.touch(button, bob.Character.HumanoidRootPart)
			Sim.advance(0.5)
			check((data.Upgrades.price or 0) == before, "other players cannot use my upgrade pad")
		end
	end
end

check(#Sim.errors == errorsBefore, "no errors in animation/feel tests")
for i = errorsBefore + 1, #Sim.errors do
	print("  anim error: " .. tostring(Sim.errors[i]))
end
