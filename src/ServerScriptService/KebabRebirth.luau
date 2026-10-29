--[[
	KebabRebirth  (ModuleScript)
	Ort: ServerScriptService > KebabRebirth

	Rebirth mit Investoren (Idle-Tycoon-Prinzip):
	  * Aus dem gesamten Geschaeftseinkommen ergeben sich Investoren:
	      Investoren gesamt = floor((Einkommen gesamt / divisor) ^ power)
	  * Beim Rebirth bekommt man die neuen Investoren dazu; jeder bringt
	    dauerhaft +2 % auf alle Geschaefte.
	  * Zurueckgesetzt werden Geld, Kauf-Felder/Gebaeude und Geschaeftsstufen.
	    Bleiben: Investoren, Pets, XP/Level, Quests, Tagesbonus, Einstellungen.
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
	local total = Config.investorsFor(data.LifetimeEarned)
	local gain = math.max(0, total - data.Investors)
	-- Wie viel Einkommen braucht man fuer den naechsten Investor?
	local nextAt = Config.Rebirth.divisor * ((data.Investors + gain + 1) ^ (1 / Config.Rebirth.power))
	return {
		investors = data.Investors,
		gain = gain,
		rebirths = data.Rebirths,
		bonusPct = data.Investors * Config.Rebirth.bonusPerInvestor * 100,
		bonusAfterPct = (data.Investors + gain) * Config.Rebirth.bonusPerInvestor * 100,
		nextInvestorAt = nextAt,
		lifetime = data.LifetimeEarned,
	}
end

function Rebirth.rebirth(player: Player): (boolean, string)
	local data = deps.Data.get(player)
	local index = deps.Plots.getIndex(player)
	if not data or not index then
		return false, "Dein Spielstand wird noch geladen."
	end
	local total = Config.investorsFor(data.LifetimeEarned)
	local gain = total - data.Investors
	if gain < 1 then
		return false, "Noch keine neuen Investoren – verdiene mehr Geld!"
	end
	-- zuerst den neuen Stand festschreiben (ohne Wartezeit dazwischen)
	data.Investors = total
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
	deps.Economy.notify(player, string.format("🔁 Rebirth! +%d Investoren – jetzt +%d %% auf alles.", gain, math.floor(total * Config.Rebirth.bonusPerInvestor * 100 + 0.5)), "stage")
	deps.Remotes.Effect:FireAllClients({ kind = "rebirth", plotIndex = index, ownerUserId = player.UserId, investors = total, gain = gain })
	deps.Economy.pushState(player)
	deps.Data.requestSave(player)
	return true, "Rebirth erfolgreich!"
end

return Rebirth
