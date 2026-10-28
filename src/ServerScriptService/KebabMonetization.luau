--[[
	KebabMonetization  (ModuleScript)
	Ort: ServerScriptService > KebabMonetization

	Optionale Robux-Inhalte ueber die OFFIZIELLEN Roblox-Systeme:
	  * Game Passes (dauerhaft): Besitz wird mit UserOwnsGamePassAsync geprueft
	    und nach dem Kauf ueber PromptGamePassPurchaseFinished freigeschaltet.
	  * Developer Products (wiederholbar): werden ausschliesslich ueber
	    MarketplaceService.ProcessReceipt verarbeitet. Jede PurchaseId wird im
	    Spielstand gemerkt -> keine doppelte Gutschrift. PurchaseGranted wird
	    erst zurueckgegeben, wenn der Spielstand erfolgreich gespeichert wurde.

	Solange in KebabConfig die IDs 0 sind, ist NICHTS kaufbar. Es gibt hier keine
	erfundenen IDs. Ein Client kann einen Kauf NICHT per RemoteEvent ausloesen.
]]

local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("KebabConfig"))

local Monetization = {}

local deps -- { Data, Economy, Plots, Remotes }

function Monetization.init(dependencies)
	deps = dependencies
end

local function passById(passId: number)
	for _, pass in Config.GamePasses do
		if pass.id ~= 0 and pass.id == passId then
			return pass
		end
	end
	return nil
end

local function productById(productId: number)
	for _, product in Config.DevProducts do
		if product.id ~= 0 and product.id == productId then
			return product
		end
	end
	return nil
end

-- Prueft beim Beitritt, welche Game Passes der Spieler besitzt
function Monetization.checkPasses(player: Player)
	for _, pass in Config.GamePasses do
		if pass.id ~= 0 then
			local ok, owns = pcall(function()
				return MarketplaceService:UserOwnsGamePassAsync(player.UserId, pass.id)
			end)
			if ok and owns then
				deps.Economy.setPass(player, pass.key, true)
			elseif not ok then
				warn("[KebabMonetization] Game-Pass-Pruefung fehlgeschlagen: " .. tostring(owns))
			end
		end
	end
end

local function applyPassVisuals(player: Player)
	deps.Plots.restore(player)
	deps.Economy.pushState(player)
end

-- Vergibt die Belohnung eines Developer Products. Gibt true bei Erfolg zurueck.
local function grantProduct(player: Player, product): boolean
	if product.key == "CashSmall" or product.key == "CashLarge" then
		local stats = deps.Economy.getStats(player)
		local income = stats and stats.estimatedIncome or 0
		local amount = math.max(product.minimum, math.floor(income * product.incomeSeconds))
		local ok = deps.Economy.addMoney(player, amount, "robux")
		if ok then
			deps.Economy.notify(player, "💰 Danke für deinen Kauf! +" .. Config.formatMoney(amount), "money")
		end
		return ok
	elseif product.key == "Fireworks" then
		deps.Remotes.Effect:FireAllClients({ kind = "fireworks", plotIndex = deps.Plots.getIndex(player) })
		deps.Economy.notify(player, "🎆 Feuerwerk über deinem Imperium!", "success")
		return true
	end
	return false
end

local function processReceipt(receiptInfo)
	local player = Players:GetPlayerByUserId(receiptInfo.PlayerId)
	if not player then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	local profile = deps.Data.getProfile(player)
	local data = profile and profile.data
	if not data or not profile.saveEnabled then
		-- Ohne funktionierendes Speichern koennen wir den Kauf nicht sicher verbuchen.
		-- Roblox versucht es spaeter erneut (bzw. erstattet nach einiger Zeit).
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	local purchaseId = tostring(receiptInfo.PurchaseId)
	if table.find(data.Receipts, purchaseId) then
		return Enum.ProductPurchaseDecision.PurchaseGranted -- bereits verarbeitet
	end
	local product = productById(receiptInfo.ProductId)
	if not product then
		warn("[KebabMonetization] Unbekanntes Developer Product: " .. tostring(receiptInfo.ProductId))
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	if not grantProduct(player, product) then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	table.insert(data.Receipts, purchaseId)
	while #data.Receipts > 60 do
		table.remove(data.Receipts, 1)
	end
	deps.Economy.pushState(player)
	-- Erst nach erfolgreichem Speichern bestaetigen
	if deps.Data.save(player, false) then
		return Enum.ProductPurchaseDecision.PurchaseGranted
	end
	return Enum.ProductPurchaseDecision.NotProcessedYet
end

function Monetization.start()
	MarketplaceService.ProcessReceipt = processReceipt

	MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player, passId, purchased)
		if not purchased then
			return
		end
		local pass = passById(passId)
		if pass then
			deps.Economy.setPass(player, pass.key, true)
			deps.Economy.notify(player, "⭐ " .. pass.name .. " freigeschaltet – danke!", "success")
			applyPassVisuals(player)
		end
	end)
end

-- Fuer die Anzeige: welche Angebote sind ueberhaupt eingerichtet?
function Monetization.isConfigured(): boolean
	for _, pass in Config.GamePasses do
		if pass.id ~= 0 then
			return true
		end
	end
	for _, product in Config.DevProducts do
		if product.id ~= 0 then
			return true
		end
	end
	return false
end

return Monetization
