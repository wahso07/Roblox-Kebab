--[[
	KebabMaterials  (ModuleScript)
	Ort: ServerScriptService > KebabMaterials

	Optionale PBR-Texturen aus der angehaengten Datei "Stylized_PBR_Textures"
	(73 MaterialVariants). Das Spiel funktioniert ohne sie genauso.

	So geht's (in Roblox Studio):
	  1. Die Datei Stylized_PBR_Textures.rbxm einfuegen und den Ordner
	     "Textures" in den Dienst MaterialService ziehen.
	  2. Fertig: Beim Serverstart werden die passenden Varianten benutzt:
	       Gras, Laubgras, Fels, Erde, Sand, Kopfsteinpflaster, Schlamm
	       -> ersetzen das Standard-Material (Terrain und Parts)
	       Baumstaemme -> Rinden-Textur ("Bark")
	  Abschalten: an MaterialService das Attribut KebabPBR = false setzen.

	Es werden nur Varianten verwendet, deren BaseMaterial passt; fehlt eine,
	bleibt das normale Roblox-Material. Liegen Varianten in Unterordnern,
	werden die verwendeten direkt unter MaterialService gelegt.
	Hinweis: Wie die Texturen in eurem Spiel aussehen, laesst sich nur in
	Roblox Studio pruefen (die Bilder liegen auf den Roblox-Servern).
]]

local MaterialService = game:GetService("MaterialService")
local Workspace = game:GetService("Workspace")

local Materials = {}

-- Standard-Material -> Varianten-Namen (der erste vorhandene wird verwendet)
Materials.OVERRIDES = {
	{ material = Enum.Material.Grass, names = { "Grass_", "Grass" } },
	{ material = Enum.Material.LeafyGrass, names = { "Grass2", "LeafyGrass" } },
	{ material = Enum.Material.Rock, names = { "Rock" } },
	{ material = Enum.Material.Ground, names = { "Ground" } },
	{ material = Enum.Material.Sand, names = { "SandyGround_01" } },
	{ material = Enum.Material.Cobblestone, names = { "Cobblestone_01", "Cobblestone_02" } },
	{ material = Enum.Material.Mud, names = { "GroundMud" } },
}
-- Einzelne Teile (nach Name) bekommen eine eigene Variante
Materials.PARTS = {
	{ partName = "Trunk", material = Enum.Material.Wood, names = { "Bark", "Bark_02" } },
}

Materials.applied = {} -- [Varianten-Name] = true (fuer Anzeige und Tests)

local function findVariant(name: string, material: Enum.Material): MaterialVariant?
	local top = MaterialService:FindFirstChild(name)
	if top and top:IsA("MaterialVariant") and top.BaseMaterial == material then
		return top
	end
	for _, d in MaterialService:GetDescendants() do
		if d:IsA("MaterialVariant") and d.Name == name and d.BaseMaterial == material then
			-- in Unterordnern: direkt unter MaterialService legen (falls Name frei)
			if d.Parent ~= MaterialService and not top then
				d.Parent = MaterialService
			end
			return d
		end
	end
	return nil
end

local function pick(names: { string }, material: Enum.Material): string?
	for _, name in names do
		if findVariant(name, material) then
			return name
		end
	end
	return nil
end

function Materials.apply(): number
	table.clear(Materials.applied)
	if MaterialService:GetAttribute("KebabPBR") == false then
		return 0
	end
	local count = 0
	for _, entry in Materials.OVERRIDES do
		local name = pick(entry.names, entry.material)
		if name then
			local ok, err = pcall(function()
				MaterialService:SetBaseMaterialOverride(entry.material, name)
			end)
			if ok then
				Materials.applied[name] = true
				count += 1
			else
				warn("[KebabMaterials] " .. entry.material.Name .. ": " .. tostring(err))
			end
		end
	end
	for _, entry in Materials.PARTS do
		local name = pick(entry.names, entry.material)
		if name then
			local used = false
			for _, part in Workspace:GetDescendants() do
				if part:IsA("BasePart") and part.Name == entry.partName and part.Material == entry.material and part.MaterialVariant == "" then
					part.MaterialVariant = name
					used = true
				end
			end
			if used then
				Materials.applied[name] = true
				count += 1
			end
		end
	end
	if count > 0 then
		print(string.format("[KebabMaterials] %d PBR-Texturen aktiv.", count))
	end
	return count
end

return Materials
