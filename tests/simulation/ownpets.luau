-- Eigene 3D-Pets (assets/pets/KebabPets.glb nach dem Import in Studio):
-- gefunden, eingefaerbt, animiert (Ohren, Schwanz, Fluegel, Blinzeln, Schlafen).
-- Die echten Meshes kann die Simulation nicht laden – getestet wird mit
-- MeshParts gleicher Struktur und gleicher Namen wie im Import.
local Sim = ...
local check = Sim.check
local alice = Sim.alice
local SSS = Sim.getService("ServerScriptService")
local RS = Sim.getService("ReplicatedStorage")
local req = Sim.makeEnv(nil).require
local Data = req(SSS.KebabData)
local Pets = req(SSS.KebabPets)
local PetModels = req(RS.KebabPetModels)
local Palette = req(RS.KebabPetPalette)
local PetConfig = req(RS.KebabPetConfig)
local V3, CF = Sim.Vector3, Sim.CFrame
local data = Data.get(alice)
local errorsBefore = #Sim.errors

-- Palette passt zu allen 20 Pets
local missing = {}
for _, pet in PetConfig.Pets do
	local entry = Palette[pet.id]
	if not (entry and entry.Body and entry.Body.color) then
		table.insert(missing, pet.id)
	end
end
check(#missing == 0, "palette has every pet with a body color: " .. table.concat(missing, ","))

-- Import nachstellen: KebabAssetOverrides > KebabPets > dog / whale (Teile wie im GLB)
local root = RS:FindFirstChild("KebabAssetOverrides")
local createdRoot = root == nil
if not root then
	root = Sim.Instance.new("Folder")
	root.Name = "KebabAssetOverrides"
	root.Parent = RS
end
local imported = Sim.Instance.new("Model")
imported.Name = "KebabPets"
local function mesh(model, name, size, pos)
	local p = Sim.Instance.new("MeshPart")
	p.Name = name
	p.Size = size
	p.CFrame = CF.new(pos)
	p.Color = Sim.Color3.fromRGB(163, 162, 165)
	p.TextureID = "rbxassetid://123"
	p.Parent = model
	return p
end
local dog = Sim.Instance.new("Model")
dog.Name = "dog"
mesh(dog, "Body", V3.new(1.8, 2.6, 2.2), V3.new(10, 1.3, 0))
mesh(dog, "EarL", V3.new(0.35, 1, 0.6), V3.new(9.1, 2.0, -0.2))
mesh(dog, "EarR", V3.new(0.35, 1, 0.6), V3.new(10.9, 2.0, -0.2))
mesh(dog, "Tail", V3.new(0.25, 0.6, 0.5), V3.new(10, 1.3, 1.2))
mesh(dog, "Eyes", V3.new(0.9, 0.4, 0.15), V3.new(10, 2.0, -1.05))
mesh(dog, "Shine", V3.new(0.7, 0.15, 0.1), V3.new(10, 2.1, -1.12))
local sa = Sim.Instance.new("SurfaceAppearance")
sa.Parent = dog.Body
dog.Parent = imported
local whale = Sim.Instance.new("Model")
whale.Name = "whale"
mesh(whale, "whale_Body", V3.new(2, 1.8, 3), V3.new(20, 1.5, 0))
mesh(whale, "whale_WingL", V3.new(0.9, 0.2, 0.5), V3.new(18.8, 1.1, 0))
mesh(whale, "whale_WingR", V3.new(0.9, 0.2, 0.5), V3.new(21.2, 1.1, 0))
whale.Parent = imported
imported.Parent = root

-- 1) Modell wird gefunden und eingefaerbt
local built = PetModels.build("dog")
check(built ~= nil and built:GetAttribute("OwnPet") == true, "own 3D pet is used")
local body = built and built:FindFirstChild("Body", true)
check(body and body.Color == Palette.dog.Body.color and body.TextureID == "" and body:FindFirstChildOfClass("SurfaceAppearance") == nil, "own pet colored from the palette (texture/appearance removed)")
check(built and math.abs(built:GetAttribute("Height") - 3.2) < 0.05, "own pet scaled to pet height")
local whaleBuilt = PetModels.build("whale")
check(whaleBuilt and whaleBuilt:FindFirstChild("WingL", true) ~= nil and whaleBuilt:FindFirstChild("whale_WingL", true) == nil, "importer prefixes ('whale_WingL') are removed")
check(PetModels.build("cat"):GetAttribute("OwnPet") == nil, "pets without a 3D model stay built-in")

-- 2) Im Spiel: ausruesten, folgen, animieren
for uid in data.Pets.Inventory do
	data.Pets.Inventory[uid] = nil
end
data.Pets.NextId += 1
local uid = "p" .. data.Pets.NextId
data.Pets.Inventory[uid] = { Id = "dog", Egg = "basic", Rarity = "Common", Multiplier = 1.05, At = 0, Tier = 0 }
data.Pets.NextId += 1
local uid2 = "p" .. data.Pets.NextId
data.Pets.Inventory[uid2] = { Id = "whale", Egg = "elite", Rarity = "Legendary", Multiplier = 3.2, At = 0, Tier = 0 }
data.Pets.Equipped = { uid, uid2 }
Pets.apply(alice)
local rootPart = alice.Character.HumanoidRootPart
Sim.Workspace.CurrentCamera.CFrame = CF.lookAt(rootPart.Position + V3.new(0, 5, 10), rootPart.Position)
Sim.advance(1.5)
local folder = Sim.Workspace:FindFirstChild("KebabPets_Local")
local follower, flyer
for _, m in folder:GetChildren() do
	if m:GetAttribute("PetId") == "dog" then
		follower = m
	elseif m:GetAttribute("PetId") == "whale" then
		flyer = m
	end
end
check(follower ~= nil and follower:GetAttribute("OwnPet") == true, "own dog follows the player")
local function relOf(model, name)
	local part = model:FindFirstChild(name, true)
	return model.PrimaryPart.CFrame:ToObjectSpace(part.CFrame)
end
-- Ohr und Schwanz bewegen sich relativ zum Koerper
local ear0, tail0 = relOf(follower, "EarL"), relOf(follower, "Tail")
Sim.advance(0.37)
local ear1, tail1 = relOf(follower, "EarL"), relOf(follower, "Tail")
check(ear0.UpVector:Dot(ear1.UpVector) < 0.99999, "ears move (" .. ear0.UpVector:Dot(ear1.UpVector) .. ")")
check(tail0.LookVector:Dot(tail1.LookVector) < 0.9999, "tail wags")
-- das Ohr dreht um seinen Ansatz: die Unterkante bleibt fast an Ort und Stelle
local earPart = follower:FindFirstChild("EarL", true)
check((ear1.Position - ear0.Position).Magnitude < 0.3, "ear rotates around its base (no drifting)")
-- Fluegel/Flossen des fliegenden Wals schlagen deutlich
local w0 = relOf(flyer, "WingL")
local minDot = 1
for _ = 1, 12 do
	Sim.advance(0.05)
	minDot = math.min(minDot, w0.UpVector:Dot(relOf(flyer, "WingL").UpVector))
end
check(minDot < 0.97, "flying pet flaps its fins (" .. minDot .. ")")
-- Blinzeln: innerhalb von 8 Sekunden werden die Augen kurz flach
local eyes = follower:FindFirstChild("Eyes", true)
-- erst wecken (vorherige Tests lassen die Figur lange stillstehen -> Pet schlaeft)
alice.Character:PivotTo(alice.Character:GetPivot() * CF.new(3, 0, 0))
Sim.advance(0.8)
local eyeHeight = eyes.Size.Y
check(follower.PrimaryPart:FindFirstChild("Zzz") == nil, "pet is awake after the player moved")
local minHeight = eyeHeight
for _ = 1, 160 do
	Sim.advance(0.05)
	alice.Character:PivotTo(alice.Character:GetPivot() * CF.new(0, 0, (_ % 2 == 0) and 0.2 or -0.2)) -- bleibt wach
	minHeight = math.min(minHeight, eyes.Size.Y)
end
check(minHeight < eyeHeight * 0.5, "eyes blink (" .. minHeight .. " of " .. eyeHeight .. ")")
Sim.advance(0.5)
check(math.abs(eyes.Size.Y - eyeHeight) < 0.01, "eyes open again")
-- Einschlafen nach langem Stillstand, Aufwachen beim Laufen
Sim.advance(22)
check(follower.PrimaryPart:FindFirstChild("Zzz") ~= nil and eyes.Size.Y < eyeHeight * 0.3, "pet falls asleep when the player stands still")
alice.Character:PivotTo(alice.Character:GetPivot() * CF.new(6, 0, 0))
Sim.advance(0.6)
check(follower.PrimaryPart:FindFirstChild("Zzz") == nil and eyes.Size.Y > eyeHeight * 0.9, "pet wakes up when the player moves")
check(earPart.Parent ~= nil, "parts stay in the model")

-- aufraeumen
data.Pets.Equipped = {}
Pets.apply(alice)
Sim.advance(1)
imported:Destroy()
if createdRoot then
	root:Destroy()
end
check(PetModels.build("dog"):GetAttribute("OwnPet") == nil, "without the import: built-in dog again")
check(#Sim.errors == errorsBefore, "no errors in the own pets test")
for i = errorsBefore + 1, #Sim.errors do
	print("  ownpets error: " .. tostring(Sim.errors[i]))
end
