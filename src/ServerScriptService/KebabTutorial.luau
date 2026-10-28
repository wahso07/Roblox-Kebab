--[[
	KebabTutorial  (ModuleScript)
	Ort: ServerScriptService > KebabTutorial

	Das Tutorial wird vom SERVER gesteuert und im Spielstand gespeichert
	(Tutorial.Step). Ist es abgeschlossen, erscheint es nie wieder.

	Schritte:
	  0  Begruessung (Fenster mit "Los geht's")
	  1  Zum eigenen Grundstueck laufen (Pfeil zeigt auf den Baupunkt)
	  2  Ersten Doenerstand bauen (Pad betreten oder "Bauen" gedrueckt halten)
	  3  Ersten Doener verkaufen (ein Kunde kommt sofort)
	  4  Erstes Upgrade kaufen (Shop oder Upgrade-Menue)
	  5  Fertig
]]

local Tutorial = {}

local deps -- { Data, Plots, Economy, Customers, Remotes }
local DONE = 5
local ARRIVE_DISTANCE = 45

Tutorial.DONE = DONE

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
		local frame = deps.Plots.getFrame(index)
		return frame:PointToWorldSpace(Vector3.new(-56, 4, 70))
	end
	return nil
end

function Tutorial.getTarget(player: Player): Vector3?
	local step = getStep(player)
	return step and targetFor(player, step) or nil
end

function Tutorial.send(player: Player)
	local step = getStep(player)
	if step == nil then
		return
	end
	deps.Remotes.Tutorial:FireClient(player, { step = step, target = targetFor(player, step) })
end

local function setStep(player: Player, step: number)
	local data = deps.Data.get(player)
	if not data or data.Tutorial.Step == step then
		return
	end
	data.Tutorial.Step = step
	if step == 3 then
		deps.Customers.spawnSoon(player)
	end
	Tutorial.send(player)
	deps.Economy.pushState(player)
	if step == DONE then
		deps.Data.requestSave(player)
	end
end

-- Bringt alte/inkonsistente Spielstaende auf einen sinnvollen Schritt
function Tutorial.start(player: Player)
	local data = deps.Data.get(player)
	if not data then
		return
	end
	local step = data.Tutorial.Step
	if step < DONE then
		if data.Owned.stand and step < 3 then
			step = 3
		end
		if data.Stats.Sales > 0 and step == 3 then
			step = 4
		end
		data.Tutorial.Step = step
		if step == 3 then
			deps.Customers.spawnSoon(player)
		end
	end
	Tutorial.send(player)
end

function Tutorial.isDone(player: Player): boolean
	local step = getStep(player)
	return step ~= nil and step >= DONE
end

-- Vom Client: "Los geht's" (nur 0 -> 1) oder "Ueberspringen"
function Tutorial.handleClient(player: Player, action: any)
	local step = getStep(player)
	if step == nil then
		return false
	end
	if action == "continue" and step == 0 then
		setStep(player, 1)
		return true
	elseif action == "skip" and step < DONE then
		setStep(player, DONE)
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
		setStep(player, DONE)
	end
end

function Tutorial.onSale(player: Player)
	if getStep(player) == 3 then
		setStep(player, 4)
	end
end

-- Prueft regelmaessig, ob der Spieler sein Grundstueck erreicht hat (Schritt 1 -> 2)
function Tutorial.startWatcher()
	local Players = game:GetService("Players")
	task.spawn(function()
		while true do
			task.wait(0.5)
			for _, player in Players:GetPlayers() do
				if getStep(player) == 1 then
					local character = player.Character
					local root = character and character:FindFirstChild("HumanoidRootPart")
					local target = targetFor(player, 1)
					if root and target and ((root :: BasePart).Position - target).Magnitude < ARRIVE_DISTANCE then
						setStep(player, 2)
					end
				end
			end
		end
	end)
end

return Tutorial
