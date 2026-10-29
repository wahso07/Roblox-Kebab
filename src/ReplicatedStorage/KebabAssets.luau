--[[
	KebabAssets  (ModuleScript)
	Ort: ReplicatedStorage > KebabAssets

	Eigene, hochwertigere Modelle (z. B. aus dem Roblox Creator Store) gegen die
	eingebauten Part-Modelle austauschen – OHNE Code zu aendern.

	So geht's (in Roblox Studio):
	  1. In ReplicatedStorage einen Ordner "KebabAssetOverrides" anlegen,
	     darin die Unterordner "Pets", "Eggs" und/oder "Vehicles".
	  2. Ein Model aus der Toolbox einfuegen und in den passenden Unterordner
	     ziehen. Es muss so heissen wie der Schluessel (Gross-/Kleinschreibung
	     egal; fuer octopus passt auch "Squid"):
	       Pets:     dog, cat, bunny, fox, luckycat, fries, ayran, kebab, panda,
	                 octopus, hedgehog, penguin, owl, unicorn, whale, turtle,
	                 robodog, phoenix, dragon, lion
	       Eggs:     basic, premium, elite, legendary
	       Vehicles: sedan, hatchback, van, taxi, pickup
	  3. Schaut das Modell in die falsche Richtung, am Model das Attribut
	     "YawOffset" (Zahl, Grad, z. B. 90 oder 180) setzen.
	  4. Fertig: Groesse und Position werden automatisch angepasst.
	  Tipp: Aus dem "$40 Pet System" kann der ganze Ordner
	  ServerScriptService > Data > PlayerData > Manager > Pets in
	  KebabAssetOverrides kopiert werden. Passende Namen (Dog, Cat, Fox,
	  Penguin, Unicorn, Whale, Turtle, Phoenix, Dragon, Lion, Squid) werden
	  dann automatisch verwendet, alle anderen Pets bleiben eingebaut.

	Natur und Strassenmoebel (Ordner "Nature" und "Props"):
	  Nature > Trees / Hedges / Plants / Flowers / Rocks / Grass: beliebige
	  MeshParts oder Models – es wird jeweils eine zufaellige Vorlage genommen
	  (Laubbaeume, Bluetenbeete ...). Props > LampPost: Strassenlaterne (ein Teil
	  namens "Light" wird nachts eingeschaltet).
	  Die Place-Datei aus build_place.py bringt diese Ordner schon mit (Modelle
	  aus den angehaengten Dateien, siehe README "Asset-Bibliothek").

	Sicherheit: Aus jedem eingesetzten Modell werden ALLE Scripts entfernt
	(Script, LocalScript, ModuleScript). Fremder Code laeuft also nie.
	Alle Teile werden verankert; Pets und Eier haben keine Kollision.
	Achte trotzdem auf die Lizenz/Nutzungsrechte des Modells.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Assets = {}

Assets.FOLDER = "KebabAssetOverrides"

-- Andere Namen, unter denen ein passendes Modell gefunden wird. Gross-/Klein-
-- schreibung ist egal ("Dog" passt zu dog). So kann man z. B. den kompletten
-- Pets-Ordner eines gekauften Pet-Pakets einfach hineinziehen.
Assets.ALIASES = {
	Pets = {
		octopus = { "Squid", "Octopus" },
	},
}

local function findNamed(folder: Instance, name: string): Model?
	local exact = folder:FindFirstChild(name)
	if exact and exact:IsA("Model") then
		return exact
	end
	local lower = string.lower(name)
	for _, child in folder:GetChildren() do
		if child:IsA("Model") and string.lower(child.Name) == lower then
			return child
		end
	end
	return nil
end

-- Importierte Sammeldateien (eine .glb mit mehreren Modellen), die zusaetzlich
-- durchsucht werden: assets/vehicles/KebabCars.glb -> Model "KebabCars"
Assets.IMPORTED = {
	Vehicles = "KebabCars",
}

function Assets.find(category: string, key: string): Model?
	local root = ReplicatedStorage:FindFirstChild(Assets.FOLDER)
	if not root then
		return nil
	end
	local folders = {}
	local folder = root:FindFirstChild(category)
	if folder then
		table.insert(folders, folder)
	end
	local importedName = Assets.IMPORTED[category]
	local imported = importedName and root:FindFirstChild(importedName, true)
	if imported then
		table.insert(folders, imported)
	end
	for _, f in folders do
		local model = findNamed(f, key)
		if model then
			return model
		end
		local aliases = Assets.ALIASES[category]
		for _, name in (aliases and aliases[key]) or {} do
			model = findNamed(f, name)
			if model then
				return model
			end
		end
	end
	return nil
end

--[[
	Kopiert und bereinigt ein Override-Modell.
	options:
	  height   = Zielhoehe in Studs (Pets, Eier)  ODER
	  length   = Ziellaenge in Studs (Fahrzeuge)
	  collide  = true: Teile mit Kollision (geparkte Autos)
	  rootName = Name des unsichtbaren Pivot-Teils (Standard "Root")
	Ergebnis: Model mit PrimaryPart (Pivot = Bodenmitte, Front = -Z) am Ursprung,
	Attribut "Height".
]]
function Assets.prepare(source: Model, options: { [string]: any }): Model?
	local ok, model = pcall(function()
		return source:Clone()
	end)
	if not ok or not model then
		warn("[KebabAssets] Modell konnte nicht kopiert werden: " .. source:GetFullName())
		return nil
	end
	-- 1) fremden Code entfernen
	for _, d in model:GetDescendants() do
		if d:IsA("BaseScript") or d:IsA("ModuleScript") then
			d:Destroy()
		end
	end
	-- 2) Teile vorbereiten
	local count = 0
	local collide = options.collide == true
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			count += 1
			d.Anchored = true
			d.CanCollide = collide
			d.CanQuery = collide
			d.CanTouch = false
		elseif d:IsA("Humanoid") then
			d.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
			d.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
		end
	end
	if count == 0 then
		warn("[KebabAssets] Modell ohne Teile: " .. source:GetFullName())
		model:Destroy()
		return nil
	end
	-- 3) Groesse anpassen
	local boxCf, size = model:GetBoundingBox()
	local current = if options.length then math.max(size.X, size.Z) else size.Y
	local wanted = options.length or options.height or current
	if current > 0.05 and wanted > 0 then
		local factor = wanted / current
		if math.abs(factor - 1) > 0.01 and factor > 0.01 and factor < 100 then
			model:ScaleTo(model:GetScale() * factor)
			boxCf, size = model:GetBoundingBox()
		end
	end
	-- 4) neuer Pivot: Bodenmitte, nur Drehung um die Hochachse (+ YawOffset)
	local look = boxCf.LookVector
	local flat = Vector3.new(look.X, 0, look.Z)
	local rotation = if flat.Magnitude > 0.01 then CFrame.lookAt(Vector3.zero, flat) else CFrame.new()
	-- YawOffset am Modell selbst oder an der importierten Sammlung (z. B. KebabCars)
	local yaw = tonumber(source:GetAttribute("YawOffset")) or (source.Parent and tonumber(source.Parent:GetAttribute("YawOffset"))) or 0
	rotation *= CFrame.Angles(0, math.rad(yaw), 0)
	local bottom = boxCf.Position - Vector3.new(0, size.Y / 2, 0)
	local root = Instance.new("Part")
	root.Name = options.rootName or "Root"
	root.Size = Vector3.new(1, 1, 1)
	root.Transparency = 1
	root.Anchored = true
	root.CanCollide = false
	root.CanQuery = false
	root.CanTouch = false
	root.CastShadow = false
	root.CFrame = CFrame.new(bottom) * rotation
	root.Parent = model
	model.PrimaryPart = root
	model:PivotTo(CFrame.new())
	model:SetAttribute("Height", size.Y)
	model:SetAttribute("Override", true)
	return model
end

-------------------------------------------------------------------------------
-- Eigene 3D-Pets (assets/pets/KebabPets.glb, in Studio importiert)
-------------------------------------------------------------------------------
--[[
	Sucht das Modell eines eigenen Pets. Der Importer legt aus KebabPets.glb ein
	Model "KebabPets" an; darin je Pet ein Model (z. B. "dog") mit seinen Teilen.
	Es wird irgendwo unter KebabAssetOverrides gesucht (auch als Ordner "OwnPets").
	Fallback fuer andere Importer-Varianten: Teile mit Namen "dog_Body" usw.
]]
local ownRoot: Instance? = nil
local function ownPetsRoot(): Instance?
	if ownRoot and ownRoot.Parent then
		return ownRoot
	end
	local root = ReplicatedStorage:FindFirstChild(Assets.FOLDER)
	if not root then
		return nil
	end
	for _, name in { "KebabPets", "OwnPets" } do
		local found = root:FindFirstChild(name, true)
		if found then
			ownRoot = found
			return found
		end
	end
	return nil
end

function Assets.findOwnPet(petId: string): Instance?
	local root = ownPetsRoot()
	if not root then
		return nil
	end
	local lower = string.lower(petId)
	for _, child in root:GetChildren() do
		if string.lower(child.Name) == lower then
			if child:IsA("Model") then
				return child
			elseif child:IsA("Folder") then
				local wrapped = Instance.new("Model")
				wrapped.Name = child.Name
				for _, part in child:GetChildren() do
					part:Clone().Parent = wrapped
				end
				return wrapped
			end
		end
	end
	-- Variante: lose Teile "dog_Body", "dog_Eyes" ... -> zu einem Model zusammenfassen
	local prefix = lower .. "_"
	local loose = {}
	for _, d in root:GetDescendants() do
		if d:IsA("BasePart") and string.sub(string.lower(d.Name), 1, #prefix) == prefix then
			table.insert(loose, d)
		end
	end
	if #loose == 0 then
		return nil
	end
	local model = Instance.new("Model")
	model.Name = petId
	for _, part in loose do
		part:Clone().Parent = model
	end
	return model
end

-------------------------------------------------------------------------------
-- Natur-/Deko-Vorlagen
-------------------------------------------------------------------------------
local templateCache: { [string]: { Instance } } = {}

-- Alle Vorlagen (MeshPart oder Model) aus KebabAssetOverrides > category > sub
function Assets.templates(category: string, sub: string?): { Instance }
	local key = category .. "/" .. (sub or "")
	local cached = templateCache[key]
	if cached then
		return cached
	end
	local list = {}
	local root = ReplicatedStorage:FindFirstChild(Assets.FOLDER)
	local folder = root and root:FindFirstChild(category)
	if folder and sub then
		folder = folder:FindFirstChild(sub)
	end
	if folder then
		for _, child in folder:GetChildren() do
			if child:IsA("BasePart") or child:IsA("Model") then
				table.insert(list, child)
			end
		end
		table.sort(list, function(a, b)
			return a.Name < b.Name
		end)
	end
	templateCache[key] = list
	return list
end

-- Vorlagen neu einlesen (z. B. nachdem Modelle eingefuegt wurden; fuer Tests)
function Assets.clearCache()
	table.clear(templateCache)
end

-- Zufaellige Vorlage (nil, wenn der Ordner fehlt oder leer ist)
function Assets.pick(category: string, sub: string?, rng: Random): Instance?
	local list = Assets.templates(category, sub)
	if #list == 0 then
		return nil
	end
	return list[rng:NextInteger(1, #list)]
end

--[[
	Setzt eine Vorlage in die Welt: Kopie ohne Scripts, verankert, auf die
	gewuenschte Hoehe skaliert, Unterkante genau auf "position", um die
	Hochachse um "yaw" gedreht.
	options: height (Studs), collide (bool), name
]]
function Assets.place(template: Instance, parent: Instance, position: Vector3, options: { [string]: any }): Model?
	local ok, copy = pcall(function()
		return template:Clone()
	end)
	if not ok or not copy then
		return nil
	end
	local model: Model
	if copy:IsA("Model") then
		model = copy
	else
		model = Instance.new("Model")
		copy.Parent = model
	end
	model.Name = options.name or template.Name
	local collide = options.collide == true
	local first: BasePart? = nil
	for _, d in model:GetDescendants() do
		if d:IsA("BaseScript") or d:IsA("ModuleScript") then
			d:Destroy()
		elseif d:IsA("BasePart") then
			d.Anchored = true
			d.CanCollide = collide
			d.CanTouch = false
			d.CanQuery = collide
			first = first or d
		end
	end
	if not first then
		model:Destroy()
		return nil
	end
	-- Box in Weltachsen messen (Pivot ohne Drehung), dann skalieren
	model.PrimaryPart = nil
	model.WorldPivot = CFrame.new(first.Position)
	local boxCf, size = model:GetBoundingBox()
	local wanted = options.height
	if wanted and size.Y > 0.05 then
		local factor = wanted / size.Y
		if factor > 0.01 and factor < 100 and math.abs(factor - 1) > 0.01 then
			model:ScaleTo(model:GetScale() * factor)
			boxCf, size = model:GetBoundingBox()
		end
	end
	model.WorldPivot = CFrame.new(boxCf.Position - Vector3.new(0, size.Y / 2, 0))
	model:PivotTo(CFrame.new(position) * CFrame.Angles(0, options.yaw or 0, 0))
	model:SetAttribute("Height", size.Y)
	model:SetAttribute("Library", template.Name)
	model.Parent = parent
	return model
end

return Assets
