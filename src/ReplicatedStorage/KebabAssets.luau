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

function Assets.find(category: string, key: string): Model?
	local root = ReplicatedStorage:FindFirstChild(Assets.FOLDER)
	local folder = root and root:FindFirstChild(category)
	if not folder then
		return nil
	end
	local model = findNamed(folder, key)
	if model then
		return model
	end
	local aliases = Assets.ALIASES[category]
	for _, name in (aliases and aliases[key]) or {} do
		model = findNamed(folder, name)
		if model then
			return model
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
	local yaw = tonumber(source:GetAttribute("YawOffset")) or 0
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

return Assets
