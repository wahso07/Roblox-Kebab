-- Lebendige Welt (spaete Phase, alles gebaut): Schiebetueren, Mitarbeiter-
-- Animationen, Stufen-Laternen, Marktbesucher, Pet-Animationen.
local Sim = ...
local check, invoke = Sim.check, Sim.invoke
local alice = Sim.alice
local ws = Sim.Workspace
local SSS = Sim.getService("ServerScriptService")
local req = Sim.makeEnv(nil).require
local Data = req(SSS.KebabData)
local Ambient = req(SSS.KebabAmbient)
local data = Data.get(alice)
local plot = ws.KebabPlots.Plot1
local errorsBefore = #Sim.errors
local V3, CF = Sim.Vector3, Sim.CFrame

local function moveAlice(position)
	alice.Character:PivotTo(CF.new(position))
	ws.CurrentCamera.CFrame = CF.lookAt(position + V3.new(18, 22, 18), position)
end
local function tagged(tag, ancestor)
	local list = {}
	for inst in pairs(Sim.tagged[tag] or {}) do
		if inst.Parent and (ancestor == nil or inst:IsDescendantOf(ancestor)) then
			table.insert(list, inst)
		end
	end
	return list
end

-------------------------------------------------------------------------------
-- 1) Schiebetueren oeffnen sich, wenn jemand davor steht, und schliessen wieder
-------------------------------------------------------------------------------
local doors = tagged("KebabAutoDoor", plot)
check(#doors >= 4, "automatic sliding doors on the plot: " .. #doors)
local door
for _, d in doors do
	if d:FindFirstAncestor("hq") then
		door = d
	end
end
door = door or doors[1]
if door then
	local closed = door:GetAttribute("ClosedCFrame")
	check(Sim.typeof(closed) == "CFrame", "door carries its closed position from the server")
	local distance = door:GetAttribute("SlideDistance")
	moveAlice(closed.Position + V3.new(0, 40, 0) + V3.new(60, 0, 0))
	Sim.advance(1.2)
	check((door.Position - closed.Position).Magnitude < 0.05, "door closed while nobody is near")
	-- davor stellen (2 Studs neben der Tuer, auf Bodenhoehe)
	moveAlice(closed.Position + door.CFrame.LookVector * 3 + V3.new(0, 1, 0))
	Sim.advance(1.2)
	local opened = (door.Position - closed.Position).Magnitude
	check(math.abs(opened - distance) < 0.1, "door slides open when a player stands in front (" .. string.format("%.2f", opened) .. ")")
	moveAlice(closed.Position + V3.new(80, 3, 0))
	Sim.advance(1.5)
	check((door.Position - closed.Position).Magnitude < 0.05, "door closes again")
end

-------------------------------------------------------------------------------
-- 2) Mitarbeiter bewegen sich erkennbar und stehen auf dem Boden
-------------------------------------------------------------------------------
local workers = tagged("KebabWorker", plot)
check(#workers >= 5, "worker figures on the plot: " .. #workers)
local tasks = {}
for _, w in workers do
	tasks[w:GetAttribute("Task") or "?"] = true
end
local taskCount = 0
for _ in tasks do
	taskCount += 1
end
check(taskCount >= 4, "workers have different recognizable tasks: " .. taskCount)
-- ein arbeitender Mitarbeiter (in der Pause bewegen sich die Arme nur selten)
local sample = workers[1]
for _, w in workers do
	if w:GetAttribute("Task") ~= "break" then
		sample = w
		break
	end
end
if sample then
	local base = sample:GetAttribute("BaseCFrame")
	moveAlice(base.Position + V3.new(12, 3, 12))
	Sim.advance(0.5)
	local arm = sample:FindFirstChild("RightArm")
	local before = arm.CFrame
	Sim.advance(0.7)
	check((arm.CFrame.Position - before.Position).Magnitude > 0.01 or arm.CFrame.LookVector:Dot(before.LookVector) < 0.9999, "worker arm moves (animation runs, task " .. tostring(sample:GetAttribute("Task")) .. ")")
	-- kein Teil im Boden oder schwebend (Ruhelage stimmt auch nach Bau-Animationen)
	local okAll = true
	for _, w in workers do
		local b = w:GetAttribute("BaseCFrame")
		for _, p in w:GetChildren() do
			if Sim.isA(p.ClassName, "BasePart") then
				local bottom = p.Position.Y - p.Size.Y / 2
				if bottom < b.Position.Y - 0.6 or p.Position.Y > b.Position.Y + 7.5 then
					okAll = false
				end
			end
		end
	end
	check(okAll, "all worker figures stand on their floor")
end

-------------------------------------------------------------------------------
-- 3) Jede Stufe veraendert die Welt: Laternen entlang der Einfahrt
-------------------------------------------------------------------------------
local lights = plot.Buildings:FindFirstChild("stagelights")
check(lights ~= nil, "stage lights exist")
if lights then
	local globes = 0
	for _, d in lights:GetDescendants() do
		if d.Name == "StageGlobe" then
			globes += 1
		end
	end
	check(globes == 18, "two lamps per reached stage (stage 9 -> 18): " .. globes)
end

-------------------------------------------------------------------------------
-- 4) Marktbesucher am Brunnen
-------------------------------------------------------------------------------
local folder = ws.KebabWorld:FindFirstChild("MarketVisitors")
check(folder ~= nil, "market visitor folder exists")
local maxSeen, outside = 0, 0
local firstPositions = {}
for i = 1, 40 do
	Sim.advance(1)
	local list = folder and folder:GetChildren() or {}
	maxSeen = math.max(maxSeen, #list)
	for _, npc in list do
		local root = npc:FindFirstChild("HumanoidRootPart")
		if root then
			local flat = V3.new(root.Position.X, 0, root.Position.Z).Magnitude
			if flat > 70 then
				outside += 1
			end
			if i == 25 then
				firstPositions[npc] = root.Position
			end
		end
	end
end
check(maxSeen >= 2 and maxSeen <= Ambient.MAX_VISITORS, "visitors around the fountain (max " .. maxSeen .. ")")
check(outside == 0, "visitors stay on the island")
local moved = 0
for npc, position in firstPositions do
	local root = npc.Parent and npc:FindFirstChild("HumanoidRootPart")
	if root and (root.Position - position).Magnitude > 2 then
		moved += 1
	end
end
check(moved >= 1, "visitors walk around (" .. moved .. " moved)")
-- Besucher stehen nicht im Brunnenbecken (Radius 27)
local inBasin = 0
for _, npc in folder:GetChildren() do
	local root = npc:FindFirstChild("HumanoidRootPart")
	if root and V3.new(root.Position.X, 0, root.Position.Z).Magnitude < 28 then
		inBasin += 1
	end
end
check(inBasin == 0, "no visitor inside the fountain basin")

-------------------------------------------------------------------------------
-- 5) Pets: Ablegen/Ausruesten mit Animation, Freudensprung beim Verkauf
-------------------------------------------------------------------------------
local home = alice.Character.HumanoidRootPart.Position
moveAlice(home)
local petFolder = ws:FindFirstChild("KebabPets_Local")
local function alicePets()
	local list = {}
	for _, m in petFolder:GetChildren() do
		if string.sub(m.Name, 1, 6) == "Alice_" then
			table.insert(list, m)
		end
	end
	return list
end
Sim.advance(1)
local count0 = #alicePets()
check(count0 == #data.Pets.Equipped and count0 >= 1, "local pet models match equipped pets (" .. count0 .. ")")
local uid = data.Pets.Equipped[1]
if uid then
	local petId = data.Pets.Inventory[uid].Id
	local yBefore = {}
	for _, m in alicePets() do
		yBefore[m] = m:GetPivot().Position.Y
	end
	check(invoke("PetUnequip", { uid = uid }).ok, "unequip pet")
	Sim.advance(0.1)
	check(#alicePets() == count0, "unequipped pet shrinks away first (still visible)")
	local jumpy = 0
	for _, m in alicePets() do
		if yBefore[m] and math.abs(m:GetPivot().Position.Y - yBefore[m]) > 1.2 then
			jumpy += 1
		end
	end
	check(jumpy == 0, "no pet jumps in height when one is put away")
	Sim.advance(0.6)
	check(#alicePets() == count0 - 1, "unequipped pet is gone after the animation")
	Sim.advance(0.5)
	check(invoke("PetEquip", { uid = uid }).ok, "equip pet again")
	Sim.advance(0.05, 0.05)
	local newModel
	for _, m in alicePets() do
		if m.Name == "Alice_" .. petId and m:GetScale() < 0.99 then
			newModel = m
		end
	end
	check(newModel ~= nil, "equipped pet pops in small")
	Sim.advance(0.8)
	check(newModel ~= nil and math.abs(newModel:GetScale() - 1) < 1e-6, "equipped pet reaches full size")
	check(#alicePets() == count0, "pet count back to normal")
	-- Pets, die bleiben, werden nicht neu erzeugt
	local others = {}
	for _, m in alicePets() do
		others[m] = true
	end
	Sim.advance(1)
	for _, m in alicePets() do
		check(others[m] == true, "staying pets are not recreated")
	end
end
-- Freudensprung beim Verkauf
Sim.advance(5) -- Besitzer steht still -> Pets sitzen
local pets = alicePets()
local y0 = {}
for _, m in pets do
	y0[m] = m:GetPivot().Position.Y
end
alice:SetAttribute("KS_PetCheer", os.clock())
Sim.advance(0.3)
local jumped = 0
for _, m in pets do
	if m:GetPivot().Position.Y - y0[m] > 0.8 then
		jumped += 1
	end
end
check(jumped >= 1, "pets jump for joy after a sale (" .. jumped .. ")")
Sim.advance(1)
local PetConfig = req(Sim.getService("ReplicatedStorage").KebabPetConfig)
for _, m in pets do
	local def = PetConfig.PetsById[string.sub(m.Name, 7)]
	if def and not def.fly then -- fliegende Pets schweben ohnehin auf und ab
		check(math.abs(m:GetPivot().Position.Y - y0[m]) < 0.35, "pet lands again (" .. m.Name .. ")")
	end
end

check(#Sim.errors == errorsBefore, "no errors in living-world tests")
for i = errorsBefore + 1, #Sim.errors do
	print("  anim2 error: " .. tostring(Sim.errors[i]))
end
