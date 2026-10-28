--[[
	KebabPets  (ModuleScript)
	Ort: ServerScriptService > KebabPets

	Pet-System (serverseitig):
	  * Kaufen: Stufe, Preis und Besitz werden auf dem Server geprueft.
	  * Ausruesten/Ablegen: nur eigene Pets, max. PetConfig.MaxEquipped.
	  * Boni: werden aus data.Pets.Equipped berechnet (KebabEconomy.bonusFor),
	    nie vom Client uebernommen.
	  * Darstellung: Der Server setzt am Spieler das Attribut "EquippedPets"
	    (z. B. "dog,cat"). Jeder Client baut daraus die Pet-Modelle und laesst sie
	    fluessig folgen (KebabPetFollow) – fuer alle Spieler sichtbar, ohne
	    Netzwerklast durch staendige Positionsupdates.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("KebabConfig"))
local PetConfig = require(ReplicatedStorage:WaitForChild("KebabPetConfig"))

local Pets = {}

local deps -- { Data, Economy, Quests }

function Pets.init(dependencies)
	deps = dependencies
end

function Pets.snapshot(player: Player)
	local data = deps.Data.get(player)
	if not data then
		return { owned = {}, equipped = {}, max = PetConfig.MaxEquipped }
	end
	local owned = {}
	for id in data.Pets.Owned do
		table.insert(owned, id)
	end
	return { owned = owned, equipped = table.clone(data.Pets.Equipped), max = PetConfig.MaxEquipped }
end

-- Attribut fuer die Darstellung setzen und Boni neu berechnen
function Pets.apply(player: Player)
	local data = deps.Data.get(player)
	if not data then
		return
	end
	player:SetAttribute("EquippedPets", table.concat(data.Pets.Equipped, ","))
	deps.Economy.recompute(player)
	deps.Customers.refreshPlot(player)
	deps.Economy.pushState(player)
end

local function validPet(petId: any)
	if type(petId) ~= "string" then
		return nil
	end
	return PetConfig.PetsById[petId]
end

function Pets.buy(player: Player, petId: any): (boolean, string)
	local pet = validPet(petId)
	if not pet then
		return false, "Unbekanntes Pet."
	end
	local data = deps.Data.get(player)
	local stats = deps.Economy.getStats(player)
	if not data or not stats then
		return false, "Dein Spielstand wird noch geladen."
	end
	if data.Pets.Owned[pet.id] then
		return false, pet.name .. " gehört dir bereits."
	end
	if stats.stage < pet.requiresStage then
		return false, string.format("%s ist ab Unternehmensstufe %d erhältlich.", pet.name, pet.requiresStage)
	end
	if not deps.Economy.spend(player, pet.price) then
		return false, string.format("Nicht genug Geld: %s kostet %s.", pet.name, Config.formatMoney(pet.price))
	end
	data.Pets.Owned[pet.id] = true
	-- automatisch ausruesten, wenn ein Platz frei ist
	if #data.Pets.Equipped < PetConfig.MaxEquipped then
		table.insert(data.Pets.Equipped, pet.id)
	end
	deps.Economy.notify(player, "🐾 " .. pet.name .. " ist jetzt dein Begleiter!", "success")
	Pets.apply(player)
	deps.Quests.refresh(player)
	deps.Data.requestSave(player)
	return true, pet.name .. " gekauft!"
end

function Pets.equip(player: Player, petId: any): (boolean, string)
	local pet = validPet(petId)
	local data = deps.Data.get(player)
	if not pet or not data then
		return false, "Ungültige Anfrage."
	end
	if not data.Pets.Owned[pet.id] then
		return false, "Dieses Pet gehört dir nicht."
	end
	if table.find(data.Pets.Equipped, pet.id) then
		return false, pet.name .. " ist schon ausgerüstet."
	end
	if #data.Pets.Equipped >= PetConfig.MaxEquipped then
		return false, string.format("Du kannst höchstens %d Pets gleichzeitig ausrüsten.", PetConfig.MaxEquipped)
	end
	table.insert(data.Pets.Equipped, pet.id)
	Pets.apply(player)
	deps.Data.requestSave(player)
	return true, pet.name .. " ausgerüstet."
end

function Pets.unequip(player: Player, petId: any): (boolean, string)
	local pet = validPet(petId)
	local data = deps.Data.get(player)
	if not pet or not data then
		return false, "Ungültige Anfrage."
	end
	local index = table.find(data.Pets.Equipped, pet.id)
	if not index then
		return false, pet.name .. " ist nicht ausgerüstet."
	end
	table.remove(data.Pets.Equipped, index)
	Pets.apply(player)
	deps.Data.requestSave(player)
	return true, pet.name .. " abgelegt."
end

function Pets.setup(player: Player)
	local data = deps.Data.get(player)
	if data then
		player:SetAttribute("EquippedPets", table.concat(data.Pets.Equipped, ","))
	end
end

return Pets
