--[[
	KebabAmbient  (ModuleScript)
	Ort: ServerScriptService > KebabAmbient

	Belebter Marktplatz am Brunnen: Besucher-NPCs kommen auf die Mittelinsel,
	schlendern um den Brunnen, schauen sich die Ei-Stationen und das Quiz an,
	zeigen auf Dinge, jubeln oder winken – und gehen wieder.

	Rein dekorativ: Besucher kaufen nichts, zaehlen fuer nichts und
	blockieren niemanden (gleiche Kollisionsgruppe wie die Kunden).
	Benutzt dieselben NPC-Figuren und Roblox-Standardanimationen wie
	KebabCustomers (Customers.createNPC).

	Wege: Alle Ziele liegen auf einem Rundweg (Radius 36) um den Brunnen.
	Von dort gehen die Besucher nur strahlenfoermig nach aussen bzw. innen.
	Die Winkel sind so gewaehlt, dass dabei keine Laterne, Bank, kein Beet
	und keine Ei-Station im Weg steht (siehe KebabWorld: Mittelinsel).
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Layout = require(script.Parent:WaitForChild("KebabLayout"))
local PetConfig = require(ReplicatedStorage:WaitForChild("KebabPetConfig"))

local Ambient = {}

local deps -- { Customers }
local rng = Random.new()

Ambient.MAX_VISITORS = 5
local RING_RADIUS = 36 -- Rundweg um den Brunnen (Becken endet bei 27)
local FOUNTAIN_RADIUS = 31 -- hier stehen Besucher, die den Brunnen ansehen
local ENTRY_RADIUS = 66 -- Rand der Mittelinsel (Bordstein ab 71,5)
-- Zugaenge zur Insel: neben den Baenken (0/180 Grad), zwischen den Beeten
local ENTRY_ANGLES = { -11, 11, 169, 191 }
local WALK_SPEED = 7

local PHRASES = {
	egg = { "Wow! 😍", "Welches Ei nehm ich? 🤔", "Ein Drache?! 🐉", "So süß! 🐾" },
	quiz = { "Ich weiß die Antwort! 💡", "Quiz-Zeit! ❓" },
	fountain = { "Schöner Brunnen ✨", "Hier riecht's nach Döner 🥙", "Was für ein Tag ☀️" },
}

local visitors = {}
local folder: Folder? = nil

function Ambient.init(dependencies)
	deps = dependencies
end

local function at(angleDeg: number, radius: number): Vector3
	local a = math.rad(angleDeg)
	return Vector3.new(math.cos(a) * radius, Layout.ISLAND_TOP, math.sin(a) * radius)
end

-- kuerzester Weg auf dem Rundweg, in Schritten von hoechstens 30 Grad
local function ringPath(fromDeg: number, toDeg: number): { Vector3 }
	local diff = ((toDeg - fromDeg + 180) % 360) - 180
	local steps = math.max(1, math.ceil(math.abs(diff) / 30))
	local points = {}
	for i = 1, steps do
		table.insert(points, at(fromDeg + diff * i / steps, RING_RADIUS))
	end
	return points
end

local function pickActivity()
	local roll = rng:NextNumber()
	if roll < 0.55 then
		local egg = PetConfig.Eggs[rng:NextInteger(1, #PetConfig.Eggs)]
		local side = rng:NextNumber() < 0.5 and -7 or 7
		return { kind = "egg", angle = egg.angle + side, radius = 50, look = at(egg.angle, Layout.PET_STALL_RADIUS or 60), gesture = "point" }
	elseif roll < 0.7 then
		local side = rng:NextNumber() < 0.5 and -9 or 9
		return { kind = "quiz", angle = 90 + side, radius = 53, look = at(90, Layout.QUIZ_RADIUS or 62), gesture = "point" }
	end
	return {
		kind = "fountain",
		angle = rng:NextNumber(0, 360),
		radius = FOUNTAIN_RADIUS,
		look = Vector3.new(0, Layout.ISLAND_TOP, 0),
		gesture = rng:NextNumber() < 0.5 and "wave" or "cheer",
	}
end

local function face(visitor, target: Vector3)
	local position = visitor.root.Position
	local look = Vector3.new(target.X - position.X, 0, target.Z - position.Z)
	if look.Magnitude > 0.1 then
		visitor.model:PivotTo(CFrame.lookAt(position, position + look))
	end
end

local function remove(visitor)
	visitor.alive = false
	local index = table.find(visitors, visitor)
	if index then
		table.remove(visitors, index)
	end
	if visitor.model then
		visitor.model:Destroy()
	end
end

local function nearestEntry(angle: number): number
	local best, bestDiff = ENTRY_ANGLES[1], math.huge
	for _, entry in ENTRY_ANGLES do
		local diff = math.abs(((entry - angle + 180) % 360) - 180)
		if diff < bestDiff then
			best, bestDiff = entry, diff
		end
	end
	return best
end

local function run(visitor, entryAngle: number)
	local Customers = deps.Customers
	local walk = function(target: Vector3): boolean
		return visitor.alive and Customers.walkTo(visitor, target, 20)
	end
	if not walk(at(entryAngle, RING_RADIUS)) then
		return
	end
	local angle = entryAngle
	for _ = 1, rng:NextInteger(2, 4) do
		local activity = pickActivity()
		for _, point in ringPath(angle, activity.angle) do
			if not walk(point) then
				return
			end
		end
		angle = activity.angle
		if not walk(at(activity.angle, activity.radius)) then
			return
		end
		face(visitor, activity.look)
		task.wait(0.4)
		if rng:NextNumber() < 0.6 then
			visitor.gesture(activity.gesture)
		end
		if rng:NextNumber() < 0.3 then
			local list = PHRASES[activity.kind]
			Customers.setBubble(visitor, list[rng:NextInteger(1, #list)])
			task.delay(3, function()
				if visitor.alive then
					Customers.setBubble(visitor, nil)
				end
			end)
		end
		task.wait(rng:NextNumber(3, 7))
		if not walk(at(activity.angle, RING_RADIUS)) then
			return
		end
	end
	-- gehen: zum naechsten Zugang und von der Insel
	local exitAngle = nearestEntry(angle)
	for _, point in ringPath(angle, exitAngle) do
		if not walk(point) then
			return
		end
	end
	walk(at(exitAngle, ENTRY_RADIUS))
end

local function spawnVisitor()
	if not folder then
		return
	end
	local entryAngle = ENTRY_ANGLES[rng:NextInteger(1, #ENTRY_ANGLES)]
	local start = at(entryAngle, ENTRY_RADIUS) + Vector3.new(0, 3, 0)
	local cf = CFrame.lookAt(start, Vector3.new(0, start.Y, 0))
	local npc = deps.Customers.createNPC(folder, cf, WALK_SPEED)
	if not npc then
		return
	end
	npc.model.Name = "Besucher"
	npc.model:SetAttribute("Visitor", true)
	npc.alive = true
	npc.born = os.clock()
	table.insert(visitors, npc)
	-- manche Besucher haben schon einen Doener in der Hand
	if rng:NextNumber() < 0.4 then
		deps.Customers.giveKebab(npc.model)
	end
	task.spawn(function()
		local ok, err = pcall(run, npc, entryAngle)
		if not ok then
			warn("[KebabAmbient] " .. tostring(err))
		end
		remove(npc)
	end)
end

function Ambient.count(): number
	return #visitors
end

function Ambient.start()
	local world = Workspace:FindFirstChild("KebabWorld")
	local f = Instance.new("Folder")
	f.Name = "MarketVisitors"
	f.Parent = world or Workspace
	folder = f
	task.spawn(function()
		task.wait(3)
		while true do
			task.wait(rng:NextNumber(5, 10))
			-- nur wenn jemand spielt; aufraeumen, falls ein Besucher haengt
			for i = #visitors, 1, -1 do
				local visitor = visitors[i]
				if os.clock() - visitor.born > 240 or not visitor.model.Parent then
					remove(visitor)
				end
			end
			if #Players:GetPlayers() > 0 and #visitors < Ambient.MAX_VISITORS then
				spawnVisitor()
			end
		end
	end)
end

return Ambient
