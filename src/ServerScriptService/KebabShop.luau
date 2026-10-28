--[[
	KebabShop  (ModuleScript)
	Ort: ServerScriptService > KebabShop

	Kauf-Pads im zentralen Kaufzentrum rund um den Kreisverkehr.
	Die Pads sind fuer alle Spieler gleich. Wer den Kauf-Knopf benutzt, kauft
	FUER SICH SELBST (fuer das eigene Grundstueck) – niemand kann versehentlich
	fuer andere kaufen. Geprueft wird alles in KebabEconomy.purchaseItem.

	Hier gibt es bewusst KEIN "Draufsteigen = kaufen", nur einen
	gedrueckt zu haltenden Knopf (ProximityPrompt): auf dem belebten Platz soll
	niemand aus Versehen etwas kaufen.
	Der Kaufstatus (gekauft / gesperrt / zu teuer) wird pro Spieler lokal im
	Client angezeigt.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("KebabConfig"))
local Parts = require(script.Parent:WaitForChild("KebabParts"))

local Shop = {}

local deps -- { World, Plots, Economy }

function Shop.init(dependencies)
	deps = dependencies
end

function Shop.build()
	local root = workspace:FindFirstChild("KebabWorld")
	if not root then
		return
	end
	local shopFolder = Parts.folder(root, "ShopPads")
	shopFolder:ClearAllChildren()

	local byCategory = {}
	for _, item in Config.Items do
		if item.location == "center" then
			byCategory[item.category] = byCategory[item.category] or {}
			table.insert(byCategory[item.category], item)
		end
	end

	for category, items in byCategory do
		local slots = deps.World.ShopPadSlots[category]
		if not slots then
			warn("[KebabShop] Kein Pavillon fuer Kategorie " .. category)
			continue
		end
		if #items > #slots then
			warn(string.format("[KebabShop] Zu viele Items in %s (%d > %d)", category, #items, #slots))
		end
		local folder = Parts.folder(shopFolder, category)
		for i, item in items do
			local position = slots[i]
			if not position then
				break
			end
			local _, prompt = deps.Plots.makePad(folder, position, item, nil, "Kaufen")
			prompt.HoldDuration = 0.6
			prompt:SetAttribute("CenterPad", true)
			local itemId = item.id
			local lastUse = {}
			prompt.Triggered:Connect(function(player)
				if os.clock() - (lastUse[player] or 0) < 1 then
					return
				end
				lastUse[player] = os.clock()
				local ok, message = deps.Economy.purchaseItem(player, itemId, "center")
				if not ok then
					-- kurze Rueckmeldung direkt am Pad (wackeln, rot aufleuchten)
					deps.Remotes.Effect:FireClient(player, { kind = "padDenied", itemId = itemId, center = true, message = message })
				end
			end)
		end
	end
end

return Shop
