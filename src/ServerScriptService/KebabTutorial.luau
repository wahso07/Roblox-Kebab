--[[
	KebabTutorial  (ModuleScript)
	Ort: ServerScriptService > KebabTutorial

	Kurzes, aktionsbasiertes Tutorial – vom SERVER gesteuert und im Spielstand
	gespeichert (Tutorial.Step). Ist es abgeschlossen, erscheint es nie wieder.

	Schritte:
	  0  Begruessung: "Dein eigenes Doenerimperium beginnt jetzt!"
	     "Los geht's" bringt den Spieler DIREKT vor seinen ersten Baupunkt.
	  1  (alte Version: zum Grundstueck laufen) -> wird automatisch zu 2
	  2  Ersten Doenerstand bauen (Pad betreten oder "Bauen" halten)
	  3  Ersten Doener verkaufen – ein Kunde kommt sofort durch das Tor
	  4  Stand verbessern (irgendein Kauf oder Upgrade). Nach dem ersten
	     Verkauf gibt es einmalig einen Startbonus, damit das sofort klappt.
	  5  Fertig
	Erledigt der Spieler etwas schon vorher selbst, wird der Schritt
	uebersprungen. "Ueberspringen" beendet das Tutorial jederzeit.
]]

local Players = game:GetService("Players")

local Layout = require(script.Parent:WaitForChild("KebabLayout"))

local Tutorial = {}

local deps -- { Data, Plots, Economy, Customers, Remotes }
local DONE = 5
local GOTO_COOLDOWN = 3

Tutorial.DONE = DONE
Tutorial.START_BONUS = 185 -- reicht genau fuer das erste Upgrade (Geheimrezept, $250)

local lastGoto: { [Player]: number } = {}

function Tutorial.init(dependencies)
	deps = dependencies
end

local function getStep(player: Player): number?
	local data = deps.Data.get(player)
	return data and data.Tutorial.Step or nil
end

-- Ziel (Weltposition) fuer Pfeil und Markierung
local function targetFor(player: Player, step: number): Vector3?
	local index = deps.Plots.getIndex(player)
	if not index then
		return nil
	end
	if step == 1 or step == 2 then
		return deps.Plots.tutorialTarget(index)
	elseif step == 3 then
		-- vor dem ersten Bestellschalter (dort steht der Spieler zum Verkaufen)
		local frame = deps.Plots.getFrame(index)
		return frame:PointToWorldSpace(Vector3.new(Layout.SLOT_X - 2, Layout.PAVE_TOP + 1, Layout.SlotZ[1][1]))
	elseif step == 4 then
		-- erstes Upgrade: rundes Feld "Geheimrezept" neben der Theke
		local position = deps.Plots.upgradePadWorldPosition(index, "price")
		return position and position + Vector3.new(0, 1, 0) or nil
	end
	return nil
end

function Tutorial.getTarget(player: Player): Vector3?
	local step = getStep(player)
	return step and targetFor(player, step) or nil
end

function Tutorial.send(player: Player, extra: { [string]: any }?)
	local step = getStep(player)
	if step == nil then
		return
	end
	local payload = { step = step, target = targetFor(player, step) }
	if extra then
		for key, value in extra do
			payload[key] = value
		end
	end
	deps.Remotes.Tutorial:FireClient(player, payload)
end

-- Spieler an eine Stelle auf seinem Grundstueck bringen
local function teleport(player: Player, cf: CFrame)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if character and root then
		character:PivotTo(cf)
	end
end

local function teleportToStart(player: Player)
	local index = deps.Plots.getIndex(player)
	if index then
		teleport(player, deps.Plots.tutorialSpawnCFrame(index))
	end
end

local function setStep(player: Player, step: number, extra: { [string]: any }?)
	local data = deps.Data.get(player)
	if not data or data.Tutorial.Step == step then
		return
	end
	data.Tutorial.Step = step
	if step == 3 then
		deps.Customers.spawnTutorialCustomer(player)
	end
	Tutorial.send(player, extra)
	deps.Economy.pushState(player)
	if step == DONE then
		deps.Data.requestSave(player)
	end
end

local function purchasesBesidesStand(data): number
	local count = 0
	for id in data.Owned do
		if id ~= "stand" then
			count += 1
		end
	end
	for _, level in data.Upgrades do
		count += level
	end
	return count
end

-- Bringt alte/inkonsistente Spielstaende auf einen sinnvollen Schritt
function Tutorial.start(player: Player)
	local data = deps.Data.get(player)
	if not data then
		return
	end
	local step = data.Tutorial.Step
	if step < DONE then
		if step == 1 then
			step = 2
		end
		if data.Owned.stand and step < 3 then
			step = 3
		end
		if data.Stats.Sales > 0 and step == 3 then
			step = 4
		end
		if step == 4 and purchasesBesidesStand(data) > 0 then
			step = DONE
		end
		data.Tutorial.Step = step
		if step == 3 then
			deps.Customers.spawnTutorialCustomer(player)
		end
	end
	Tutorial.send(player)
end

function Tutorial.isDone(player: Player): boolean
	local step = getStep(player)
	return step ~= nil and step >= DONE
end

-- Wohin soll ein (neu) erscheinender Charakter? nil = am Brunnen lassen
function Tutorial.spawnFor(player: Player): CFrame?
	local step = getStep(player)
	local index = deps.Plots.getIndex(player)
	if step == nil or index == nil or step == 0 then
		return nil
	end
	if step < DONE then
		return deps.Plots.tutorialSpawnCFrame(index)
	end
	return deps.Plots.spawnCFrame(index)
end

--[[
	Vom Client:
	  "continue"  Begruessung bestaetigt -> direkt zum ersten Baupunkt
	  "skip"      Tutorial beenden (Spieler wird auf sein Grundstueck gebracht)
	  "goto"      "Hinbringen": zurueck zum aktuellen Tutorial-Ziel
]]
function Tutorial.handleClient(player: Player, action: any): boolean
	local step = getStep(player)
	if step == nil then
		return false
	end
	if action == "continue" and step == 0 then
		teleportToStart(player)
		setStep(player, 2)
		return true
	elseif action == "skip" and step < DONE then
		local index = deps.Plots.getIndex(player)
		if step == 0 and index then
			teleport(player, deps.Plots.spawnCFrame(index))
		end
		setStep(player, DONE)
		return true
	elseif action == "goto" and step >= 1 and step < DONE then
		if os.clock() - (lastGoto[player] or 0) < GOTO_COOLDOWN then
			return false
		end
		lastGoto[player] = os.clock()
		teleportToStart(player)
		return true
	end
	return false
end

function Tutorial.onPurchase(player: Player, id: string)
	local step = getStep(player)
	if step == nil or step >= DONE then
		return
	end
	if id == "stand" and step <= 2 then
		setStep(player, 3)
	elseif step == 4 then
		setStep(player, DONE, { finished = true })
	end
end

function Tutorial.onSale(player: Player)
	if getStep(player) ~= 3 then
		return
	end
	local data = deps.Data.get(player)
	local bonus = 0
	if data and not data.Tutorial.Bonus then
		data.Tutorial.Bonus = true -- erst markieren, dann auszahlen (nie doppelt)
		if deps.Economy.addMoney(player, Tutorial.START_BONUS, "reward") then
			bonus = Tutorial.START_BONUS
		end
	end
	setStep(player, 4, { firstSale = true, bonus = bonus })
end

-- Sicherheitsnetz: Schritt 1 gibt es nicht mehr (alte Spielstaende)
function Tutorial.startWatcher()
	task.spawn(function()
		while true do
			task.wait(2)
			for _, player in Players:GetPlayers() do
				if getStep(player) == 1 then
					setStep(player, 2)
				end
			end
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		lastGoto[player] = nil
	end)
end

return Tutorial
