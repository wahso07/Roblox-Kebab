--[[
	KebabRebirth  (ModuleScript)
	Ort: ServerScriptService > KebabRebirth

	Rebirth (Idle-Tycoon-Prinzip):
	  * Jeder Rebirth verdoppelt dauerhaft den Verdienst aller Geschaefte
	    (x2, x4, x8 ... = Config.rebirthMultiplier(Rebirths)).
	  * Voraussetzung: im aktuellen Durchgang so viel mit Geschaeften verdient
	    (Config.rebirthCost(Rebirths), wird mit jedem Rebirth teurer).
	  * Zurueckgesetzt werden Geld, Kauf-Felder/Gebaeude und Geschaeftsstufen.
	    Bleiben: Rebirth-Multiplikator, Pets, XP/Level, Quests, Tagesbonus, Einstellungen.
	Alles wird auf dem Server geprueft; der Client schickt nur "Rebirth".
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("KebabConfig"))

local Rebirth = {}

local deps -- { Data, Economy, Plots, Earners, Customers, Pets, Quests, Remotes }

function Rebirth.init(dependencies)
	deps = dependencies
end

function Rebirth.snapshot(player: Player)
	local data = deps.Data.get(player)
	if not data then
		return nil
	end
	local cost = Config.rebirthCost(data.Rebirths)
	return {
		rebirths = data.Rebirths,
		multiplier = Config.rebirthMultiplier(data.Rebirths),
		nextMultiplier = Config.rebirthMultiplier(data.Rebirths + 1),
		cost = cost,
		earned = data.RunEarned,
		ready = data.RunEarned >= cost,
	}
end

function Rebirth.rebirth(player: Player): (boolean, string)
	local data = deps.Data.get(player)
	local index = deps.Plots.getIndex(player)
	if not data or not index then
		return false, "Dein Spielstand wird noch geladen."
	end
	local cost = Config.rebirthCost(data.Rebirths)
	if data.RunEarned < cost then
		return false, string.format("Für den Rebirth musst du in diesem Durchgang %s verdienen (noch %s).", Config.formatMoney(cost), Config.formatMoney(cost - data.RunEarned))
	end
	-- zuerst den neuen Stand festschreiben (ohne Wartezeit dazwischen)
	data.Rebirths += 1
	data.Money = Config.StartMoney
	data.RunEarned = 0
	data.Owned = {}
	data.Earners = {}
	data.Tutorial.Step = math.max(data.Tutorial.Step, 5)
	-- Grundstueck leeren und neu aufbauen (nur das Start-Feld bleibt)
	deps.Earners.reset(player)
	deps.Customers.clearPlot(index)
	deps.Plots.clear(index)
	deps.Economy.recompute(player)
	deps.Plots.restore(player)
	deps.Customers.setupPlot(player, index)
	deps.Earners.recompute(player)
	deps.Quests.refresh(player)
	local multiplier = Config.rebirthMultiplier(data.Rebirths)
	deps.Economy.notify(player, string.format("🔁 Rebirth %d! Alle Geschäfte verdienen jetzt ×%s.", data.Rebirths, Config.formatNumber(multiplier)), "stage")
	deps.Remotes.Effect:FireAllClients({ kind = "rebirth", plotIndex = index, ownerUserId = player.UserId, rebirths = data.Rebirths, multiplier = multiplier })
	deps.Economy.pushState(player)
	deps.Data.requestSave(player)
	return true, "Rebirth erfolgreich!"
end

return Rebirth
