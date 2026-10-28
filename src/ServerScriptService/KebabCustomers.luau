--[[
	KebabCustomers  (ModuleScript)
	Ort: ServerScriptService > KebabCustomers

	Kunden-NPCs, Verkauf an der Theke und Liefertouren.

	Ablauf eines Kunden (alles serverseitig):
	  1. erscheint auf dem Gehweg vor dem Grundstueck (Spawn-Cooldown, Obergrenzen)
	  2. laeuft ueber den Gehweg zur Einfahrt, durch das Tor auf den Kundenplatz
	  3. stellt sich an (Warteschlange) und geht zum naechsten freien Schalter
	  4. bestellt -> der Spieler haelt "Doener verkaufen" ODER ein Mitarbeiter bedient
	  5. Server schreibt den Verkauf gut (Betrag berechnet NUR der Server)
	  6. Kunde verlaesst das Grundstueck und wird entfernt

	Navigation: Wegpunkte (keine Pathfinding-Abhaengigkeit). Bleibt ein Kunde
	haengen, wird er zum naechsten Wegpunkt versetzt – niemand bleibt ewig stecken.
]]

local Players = game:GetService("Players")
local PhysicsService = game:GetService("PhysicsService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage:WaitForChild("KebabConfig"))
local Layout = require(script.Parent:WaitForChild("KebabLayout"))
local Parts = require(script.Parent:WaitForChild("KebabParts"))
local Structures = require(script.Parent:WaitForChild("KebabStructures"))

local Customers = {}

local NPC_GROUP = "KebabNPC"
local PLAYER_GROUP = "KebabPlayers"
-- Roblox-Standardanimationen (R15, aus dem Standard-"Animate"-Script)
local WALK_ANIMATION = "rbxassetid://507777826"
local IDLE_ANIMATION = "rbxassetid://507766388"
local CHEER_ANIMATION = "rbxassetid://507770677"
local WAVE_ANIMATION = "rbxassetid://507770239"
local POINT_ANIMATION = "rbxassetid://507770453"

local deps -- { Economy, Plots, Tutorial }
local runtimes = {} -- [plotIndex] = runtime
local templates = {}
local globalCount = 0
local rng = Random.new()

function Customers.init(dependencies)
	deps = dependencies
end

-------------------------------------------------------------------------------
-- NPC-Vorlagen
-------------------------------------------------------------------------------
local PALETTES = {
	{ skin = Color3.fromRGB(234, 184, 146), shirt = Color3.fromRGB(52, 120, 210), pants = Color3.fromRGB(40, 44, 60) },
	{ skin = Color3.fromRGB(160, 110, 80), shirt = Color3.fromRGB(210, 60, 60), pants = Color3.fromRGB(60, 60, 70) },
	{ skin = Color3.fromRGB(250, 214, 180), shirt = Color3.fromRGB(70, 170, 90), pants = Color3.fromRGB(90, 70, 50) },
	{ skin = Color3.fromRGB(110, 76, 56), shirt = Color3.fromRGB(240, 190, 50), pants = Color3.fromRGB(35, 40, 80) },
	{ skin = Color3.fromRGB(226, 170, 130), shirt = Color3.fromRGB(150, 80, 200), pants = Color3.fromRGB(50, 50, 55) },
	{ skin = Color3.fromRGB(196, 140, 100), shirt = Color3.fromRGB(240, 240, 240), pants = Color3.fromRGB(70, 90, 120) },
	{ skin = Color3.fromRGB(245, 205, 170), shirt = Color3.fromRGB(255, 140, 60), pants = Color3.fromRGB(30, 30, 35) },
	{ skin = Color3.fromRGB(140, 95, 70), shirt = Color3.fromRGB(60, 200, 200), pants = Color3.fromRGB(80, 60, 110) },
	{ skin = Color3.fromRGB(232, 190, 150), shirt = Color3.fromRGB(240, 110, 160), pants = Color3.fromRGB(60, 75, 95) },
	{ skin = Color3.fromRGB(95, 65, 48), shirt = Color3.fromRGB(110, 120, 60), pants = Color3.fromRGB(45, 45, 50) },
	{ skin = Color3.fromRGB(255, 220, 190), shirt = Color3.fromRGB(30, 60, 120), pants = Color3.fromRGB(150, 130, 100) },
	{ skin = Color3.fromRGB(180, 125, 90), shirt = Color3.fromRGB(200, 30, 50), pants = Color3.fromRGB(35, 50, 90) },
}

-- Frisuren, Muetzen und Brillen: aus Parts, am Kopf festgeschweisst.
-- So sieht jeder Kunde anders aus, ohne externe Katalog-Assets.
local HAIR_COLORS = {
	Color3.fromRGB(30, 22, 18),
	Color3.fromRGB(90, 55, 30),
	Color3.fromRGB(150, 100, 50),
	Color3.fromRGB(230, 190, 110),
	Color3.fromRGB(170, 60, 30),
	Color3.fromRGB(190, 190, 195),
}
local CAP_COLORS = {
	Color3.fromRGB(220, 40, 40),
	Color3.fromRGB(40, 110, 220),
	Color3.fromRGB(40, 160, 80),
	Color3.fromRGB(250, 200, 40),
	Color3.fromRGB(35, 35, 40),
}
local HAIR_STYLES = { "short", "long", "cap", "bun", "beanie", "spiky" }

local function addAccessories(model: Model)
	local head = model:FindFirstChild("Head")
	if not head or not head:IsA("BasePart") then
		return
	end
	local size = head.Size
	local hx, hy, hz = size.X, size.Y, size.Z
	local base = head.CFrame
	local hairColor = HAIR_COLORS[rng:NextInteger(1, #HAIR_COLORS)]
	local style = HAIR_STYLES[rng:NextInteger(1, #HAIR_STYLES)]
	local function attach(name: string, partSize: Vector3, offset: CFrame, color: Color3, material: Enum.Material?, shape: Enum.PartType?)
		local p = Instance.new("Part")
		p.Name = name
		p.Size = partSize
		p.CFrame = base * offset
		p.Color = color
		p.Material = material or Enum.Material.SmoothPlastic
		p.Anchored = false
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.Massless = true
		p.CastShadow = false
		p.CollisionGroup = NPC_GROUP
		if shape then
			p.Shape = shape
		end
		p.Parent = model
		local weld = Instance.new("WeldConstraint")
		weld.Part0 = head
		weld.Part1 = p
		weld.Parent = p
		return p
	end
	if style == "short" or style == "long" or style == "bun" or style == "spiky" then
		attach("HairTop", Vector3.new(hx * 1.08, hy * 0.32, hz * 1.08), CFrame.new(0, hy * 0.42, 0.02), hairColor)
		attach("HairBack", Vector3.new(hx * 1.08, hy * (style == "long" and 1.25 or 0.65), hz * 0.28), CFrame.new(0, style == "long" and -hy * 0.1 or hy * 0.15, hz * 0.42), hairColor)
		attach("HairFringe", Vector3.new(hx * 1.06, hy * 0.18, hz * 0.2), CFrame.new(0, hy * 0.3, -hz * 0.47), hairColor)
	end
	if style == "bun" then
		attach("Bun", Vector3.new(hx * 0.5, hx * 0.5, hx * 0.5), CFrame.new(0, hy * 0.62, hz * 0.3), hairColor, nil, Enum.PartType.Ball)
	elseif style == "spiky" then
		for i = -1, 1 do
			attach("Spike", Vector3.new(hx * 0.25, hy * 0.35, hz * 0.25), CFrame.new(i * hx * 0.28, hy * 0.65, 0) * CFrame.Angles(0, 0, math.rad(i * -15 + 45)), hairColor)
		end
	elseif style == "cap" then
		local capColor = CAP_COLORS[rng:NextInteger(1, #CAP_COLORS)]
		attach("Cap", Vector3.new(hx * 1.12, hy * 0.38, hz * 1.12), CFrame.new(0, hy * 0.45, 0), capColor)
		attach("CapBrim", Vector3.new(hx * 0.95, hy * 0.08, hz * 0.6), CFrame.new(0, hy * 0.3, -hz * 0.72), capColor)
	elseif style == "beanie" then
		local capColor = CAP_COLORS[rng:NextInteger(1, #CAP_COLORS)]
		attach("Beanie", Vector3.new(hy * 0.55, hx * 1.1, hz * 1.1), CFrame.new(0, hy * 0.42, 0) * CFrame.Angles(0, 0, math.rad(90)), capColor, Enum.Material.Fabric, Enum.PartType.Cylinder)
		attach("Pompom", Vector3.new(hx * 0.35, hx * 0.35, hx * 0.35), CFrame.new(0, hy * 0.78, 0), Color3.fromRGB(250, 250, 250), Enum.Material.Fabric, Enum.PartType.Ball)
	end
	if rng:NextNumber() < 0.25 then
		attach("Glasses", Vector3.new(hx * 0.9, hy * 0.14, 0.06), CFrame.new(0, hy * 0.08, -hz * 0.52), Color3.fromRGB(25, 25, 30), Enum.Material.Glass)
	end
end

-- Ersatzfigur, falls CreateHumanoidModelFromDescription nicht verfuegbar ist
local function buildBlockyRig(palette): Model
	local model = Instance.new("Model")
	model.Name = "Customer"
	local root = Parts.block(model, "HumanoidRootPart", CFrame.new(0, 3, 0), Vector3.new(2, 2, 1), Color3.new(1, 1, 1), nil, { Transparency = 1, Anchored = false, CanCollide = true })
	local function limb(name: string, offset: Vector3, size: Vector3, color: Color3)
		local part = Parts.block(model, name, CFrame.new(offset), size, color, nil, { Anchored = false, CanCollide = false, Massless = true })
		local weld = Instance.new("WeldConstraint")
		weld.Part0 = root
		weld.Part1 = part
		weld.Parent = part
	end
	limb("LeftLeg", Vector3.new(-0.5, 1, 0), Vector3.new(0.95, 2, 1), palette.pants)
	limb("RightLeg", Vector3.new(0.5, 1, 0), Vector3.new(0.95, 2, 1), palette.pants)
	limb("Torso", Vector3.new(0, 3, 0), Vector3.new(2, 2, 1), palette.shirt)
	limb("LeftArm", Vector3.new(-1.5, 3, 0), Vector3.new(0.95, 2, 1), palette.skin)
	limb("RightArm", Vector3.new(1.5, 3, 0), Vector3.new(0.95, 2, 1), palette.skin)
	limb("Head", Vector3.new(0, 4.6, 0), Vector3.new(1.2, 1.2, 1.2), palette.skin)
	local humanoid = Instance.new("Humanoid")
	humanoid.RigType = Enum.HumanoidRigType.R15
	humanoid.HipHeight = 2
	humanoid.Parent = model
	model.PrimaryPart = root
	model:SetAttribute("Blocky", true)
	return model
end

local function buildTemplates()
	local folder = ServerStorage:FindFirstChild("KebabNPCTemplates") or Instance.new("Folder")
	folder.Name = "KebabNPCTemplates"
	folder.Parent = ServerStorage
	for _, palette in PALETTES do
		local ok, model = pcall(function()
			local description = Instance.new("HumanoidDescription")
			description.HeadColor = palette.skin
			description.LeftArmColor = palette.skin
			description.RightArmColor = palette.skin
			description.TorsoColor = palette.shirt
			description.LeftLegColor = palette.pants
			description.RightLegColor = palette.pants
			-- neue API zuerst, aeltere als Rueckfall
			local okAsync, rig = pcall(function()
				return (Players :: any):CreateHumanoidModelFromDescriptionAsync(description, Enum.HumanoidRigType.R15)
			end)
			if okAsync and rig then
				return rig
			end
			return Players:CreateHumanoidModelFromDescription(description, Enum.HumanoidRigType.R15)
		end)
		if not ok or not model then
			if not ok then
				warn("[KebabCustomers] Standard-Avatar nicht verfuegbar, nutze Ersatzfigur: " .. tostring(model))
			end
			model = buildBlockyRig(palette)
		end
		model.Name = "Customer"
		local humanoid = model:FindFirstChildOfClass("Humanoid")
		if humanoid then
			humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
			humanoid.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
			humanoid.WalkSpeed = Config.CustomerWalkSpeed
			humanoid.BreakJointsOnDeath = false
		end
		for _, part in model:GetDescendants() do
			if part:IsA("BasePart") then
				part.CollisionGroup = NPC_GROUP
				part.CanQuery = false
			end
		end
		model.Parent = folder
		table.insert(templates, model)
	end
end

local function setupCollisionGroups()
	pcall(function()
		PhysicsService:RegisterCollisionGroup(NPC_GROUP)
		PhysicsService:RegisterCollisionGroup(PLAYER_GROUP)
		PhysicsService:CollisionGroupSetCollidable(NPC_GROUP, NPC_GROUP, false)
		PhysicsService:CollisionGroupSetCollidable(NPC_GROUP, PLAYER_GROUP, false)
	end)
end

-- Spielerfiguren kollidieren nicht mit Kunden (niemand blockiert den Weg)
function Customers.tagCharacter(character: Model)
	for _, part in character:GetDescendants() do
		if part:IsA("BasePart") then
			part.CollisionGroup = PLAYER_GROUP
		end
	end
	character.DescendantAdded:Connect(function(part)
		if part:IsA("BasePart") then
			part.CollisionGroup = PLAYER_GROUP
		end
	end)
end

-------------------------------------------------------------------------------
-- Positionen (lokal -> Welt)
-------------------------------------------------------------------------------
local function worldPoint(runtime, x: number, y: number, z: number): Vector3
	return runtime.frame:PointToWorldSpace(Vector3.new(x, y, z))
end

local function slotPosition(runtime, slot: number): Vector3?
	local slots = Layout.SlotZ[runtime.tier]
	if not slots or not slots[slot] then
		return nil
	end
	return worldPoint(runtime, Layout.SLOT_X, Layout.PAVE_TOP, slots[slot])
end

local function queuePosition(runtime, k: number): Vector3
	local spot = Layout.QueueSpots[math.min(k, #Layout.QueueSpots)]
	return worldPoint(runtime, spot.X, Layout.PAVE_TOP, spot.Y)
end

-------------------------------------------------------------------------------
-- Bewegung
-------------------------------------------------------------------------------
local function flatDistance(a: Vector3, b: Vector3): number
	return Vector3.new(a.X - b.X, 0, a.Z - b.Z).Magnitude
end

-- Laeuft zu einem Punkt. Haengt der Kunde fest, wird er versetzt.
local function walkTo(customer, target: Vector3, timeout: number?): boolean
	local humanoid, root = customer.humanoid, customer.root
	local limit = timeout or 25
	local started = os.clock()
	local lastIssue = -100
	local lastPosition = root.Position
	local stuck = 0
	while customer.alive do
		if flatDistance(root.Position, target) < 2.2 then
			return true
		end
		if os.clock() - lastIssue > 4 then
			humanoid:MoveTo(target)
			lastIssue = os.clock()
		end
		task.wait(0.2)
		if not customer.alive then
			return false
		end
		if (root.Position - lastPosition).Magnitude < 0.25 then
			stuck += 0.2
		else
			stuck = 0
		end
		lastPosition = root.Position
		if stuck > 2.5 or os.clock() - started > limit then
			local look = target - root.Position
			look = Vector3.new(look.X, 0, look.Z)
			local rotation = look.Magnitude > 0.1 and CFrame.lookAt(Vector3.zero, look) or CFrame.new()
			customer.model:PivotTo(CFrame.new(target + Vector3.new(0, 3, 0)) * rotation)
			return true
		end
	end
	return false
end

local function walkPath(customer, points: { Vector3 }): boolean
	for _, point in points do
		if not walkTo(customer, point) then
			return false
		end
	end
	return true
end

-------------------------------------------------------------------------------
-- Sprechblase ueber dem Kunden
-------------------------------------------------------------------------------
local function setBubble(customer, text: string?)
	local head = customer.model:FindFirstChild("Head")
	if not head then
		return
	end
	local gui = head:FindFirstChild("OrderBubble")
	if not text then
		if gui then
			gui:Destroy()
		end
		return
	end
	if not gui then
		gui = Instance.new("BillboardGui")
		gui.Name = "OrderBubble"
		gui.Size = UDim2.fromScale(3.4, 1.6)
		gui.StudsOffset = Vector3.new(0, 2.6, 0)
		gui.MaxDistance = 90
		gui.LightInfluence = 0
		local label = Instance.new("TextLabel")
		label.Name = "Text"
		label.Size = UDim2.fromScale(1, 1)
		label.BackgroundColor3 = Color3.new(1, 1, 1)
		label.TextScaled = true
		label.Font = Enum.Font.FredokaOne
		label.TextColor3 = Color3.fromRGB(60, 40, 30)
		label.Parent = gui
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0.4, 0)
		corner.Parent = label
		gui.Parent = head
	end
	(gui:FindFirstChild("Text") :: TextLabel).Text = text
end

-- Kleiner Doener in der Hand (nach dem Kauf)
local function giveKebab(model: Model)
	local hand = model:FindFirstChild("RightHand") or model:FindFirstChild("RightArm") or model:FindFirstChild("Right Arm")
	if not hand or not hand:IsA("BasePart") or model:FindFirstChild("HeldKebab") then
		return
	end
	local function piece(name: string, size: Vector3, offset: CFrame, color: Color3, shape: Enum.PartType?)
		local p = Instance.new("Part")
		p.Name = name
		p.Size = size
		p.CFrame = hand.CFrame * offset
		p.Color = color
		p.Material = Enum.Material.SmoothPlastic
		p.Anchored = false
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.Massless = true
		p.CastShadow = false
		p.CollisionGroup = NPC_GROUP
		if shape then
			p.Shape = shape
		end
		local weld = Instance.new("WeldConstraint")
		weld.Part0 = hand
		weld.Part1 = p
		weld.Parent = p
		p.Parent = model
		return p
	end
	local below = -hand.Size.Y / 2 - 0.2
	piece("HeldKebab", Vector3.new(0.55, 0.55, 1.1), CFrame.new(0, below, -0.35), Color3.fromRGB(235, 200, 140))
	piece("HeldMeat", Vector3.new(0.45, 0.35, 0.9), CFrame.new(0, below + 0.25, -0.35), Color3.fromRGB(150, 85, 45))
	piece("HeldSalad", Vector3.new(0.5, 0.12, 0.8), CFrame.new(0, below + 0.42, -0.35), Color3.fromRGB(90, 170, 70))
end

-------------------------------------------------------------------------------
-- Kunde: Lebenszyklus
-------------------------------------------------------------------------------
local function despawn(customer)
	if not customer.alive then
		return
	end
	customer.alive = false
	local runtime = customer.runtime
	if runtime.customers[customer] then
		runtime.customers[customer] = nil
		runtime.count -= 1
		globalCount -= 1
	end
	for i, other in runtime.waiting do
		if other == customer then
			table.remove(runtime.waiting, i)
			break
		end
	end
	if customer.slot and runtime.slots[customer.slot] == customer then
		runtime.slots[customer.slot] = false
		Customers.updatePrompt(runtime, customer.slot)
	end
	if customer.model then
		customer.model:Destroy()
	end
end

local function freeSlot(customer)
	local runtime = customer.runtime
	if customer.slot and runtime.slots[customer.slot] == customer then
		runtime.slots[customer.slot] = false
		Customers.updatePrompt(runtime, customer.slot)
	end
	customer.slot = nil
end

local function leave(customer, happy: boolean)
	if customer.state == "leaving" or not customer.alive then
		return
	end
	customer.state = "leaving"
	freeSlot(customer)
	local runtime = customer.runtime
	for i, other in runtime.waiting do
		if other == customer then
			table.remove(runtime.waiting, i)
			break
		end
	end
	setBubble(customer, happy and "😋 Lecker!" or "😠 Zu lange!")
	customer.happy = happy
	if happy then
		giveKebab(customer.model)
		customer.gesture(if rng:NextNumber() < 0.6 then "cheer" else "wave")
	end
	task.delay(2.5, function()
		if customer.alive then
			setBubble(customer, nil)
		end
	end)
	customer.leaveSignal = true
end

local function completeSale(runtime, customer, manual: boolean?)
	if customer.state ~= "ordering" or not customer.alive then
		return false
	end
	local position = customer.root.Position + Vector3.new(0, 4, 0)
	deps.Economy.creditSale(runtime.player, position, manual)
	leave(customer, true)
	return true
end

local function customerThread(customer)
	local runtime = customer.runtime
	local side = customer.side
	local sidewalkZ = Layout.SIDEWALK_LOCAL_Z
	local function P(x: number, y: number, z: number): Vector3
		return worldPoint(runtime, x, y, z)
	end

	-- 1) Gehweg -> Einfahrt -> Tor -> Kundenplatz (Tutorial-Kunde startet am Tor)
	local entry = if customer.fromGate
		then { P(-22, Layout.PAVE_TOP, 26) }
		else {
			P(side * 26, Layout.WALK_TOP, sidewalkZ),
			P(Layout.CUSTOMER_IN_X, Layout.ROAD_TOP, sidewalkZ + 2),
			P(Layout.CUSTOMER_IN_X, Layout.ROAD_TOP, 12),
			P(-22, Layout.PAVE_TOP, 26),
		}
	if not walkPath(customer, entry) then
		return
	end
	customer.state = "queued"
	customer.enteredAt = os.clock()
	table.insert(runtime.waiting, customer)

	-- 2) Warten / zum Schalter gehen (Ziel wird von der Hauptschleife gesetzt)
	local lastTarget = nil
	local lastIssue = 0
	while customer.alive and not customer.leaveSignal do
		local target = customer.target
		if target then
			local far = flatDistance(customer.root.Position, target) > 1.6
			if far and (lastTarget == nil or (target - lastTarget).Magnitude > 0.5 or os.clock() - lastIssue > 3) then
				customer.humanoid:MoveTo(target)
				lastTarget = target
				lastIssue = os.clock()
			elseif far and os.clock() - lastIssue > 12 then
				customer.model:PivotTo(CFrame.new(target + Vector3.new(0, 3, 0)))
			end
		end
		task.wait(0.25)
	end
	if not customer.alive then
		return
	end
	if customer.happy then
		-- kurz jubeln, dann mit dem Doener in der Hand gehen
		customer.humanoid:MoveTo(customer.root.Position)
		task.wait(1.1)
		if not customer.alive then
			return
		end
	end

	-- 3) Grundstueck verlassen, auf der anderen Seite weitergehen
	local z = runtime.frame:PointToObjectSpace(customer.root.Position).Z
	local exit = {
		P(Layout.CUSTOMER_OUT_X, Layout.ROAD_TOP, math.clamp(z, 10, 150)),
		P(Layout.CUSTOMER_OUT_X, Layout.ROAD_TOP, 0),
		P(Layout.CUSTOMER_OUT_X, Layout.ROAD_TOP, sidewalkZ + 2),
		P(-side * 26, Layout.WALK_TOP, sidewalkZ),
		P(-side * Layout.CUSTOMER_SPAWN_OFFSET, Layout.WALK_TOP, sidewalkZ),
	}
	walkPath(customer, exit)
	despawn(customer)
end

--[[
	Erzeugt eine NPC-Figur (Kunde oder Marktbesucher) mit zufaelligem Aussehen,
	Lauf-/Idle-Animation und vorbereiteten Gesten (Jubeln, Winken, Zeigen).
	Rueckgabe: { model, humanoid, root, gesture = function(name) } oder nil
]]
function Customers.createNPC(parent: Instance, cf: CFrame, walkSpeed: number?)
	if #templates == 0 then
		return nil
	end
	local template = templates[rng:NextInteger(1, #templates)]
	local model = template:Clone()
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	local root = model:FindFirstChild("HumanoidRootPart")
	if not humanoid or not root then
		model:Destroy()
		return nil
	end
	addAccessories(model)
	model:PivotTo(cf)
	model:AddTag("KebabNPC")
	model.Parent = parent
	humanoid.WalkSpeed = (walkSpeed or Config.CustomerWalkSpeed) * rng:NextNumber(0.9, 1.15)
	for _, state in { Enum.HumanoidStateType.Seated, Enum.HumanoidStateType.Climbing, Enum.HumanoidStateType.FallingDown, Enum.HumanoidStateType.Ragdoll, Enum.HumanoidStateType.Swimming } do
		humanoid:SetStateEnabled(state, false)
	end
	pcall(function()
		(root :: BasePart):SetNetworkOwner(nil)
	end)

	local gestures = {}
	-- Animationen (Roblox-Standardanimationen); bei Ersatzfiguren nicht moeglich
	if not model:GetAttribute("Blocky") then
		pcall(function()
			local animator = humanoid:FindFirstChildOfClass("Animator") or Instance.new("Animator")
			animator.Parent = humanoid
			local function load(id: string, looped: boolean)
				local animation = Instance.new("Animation")
				animation.AnimationId = id
				local track = animator:LoadAnimation(animation)
				track.Looped = looped
				return track
			end
			local walkTrack = load(WALK_ANIMATION, true)
			local idleTrack = load(IDLE_ANIMATION, true)
			gestures.cheer = load(CHEER_ANIMATION, false)
			gestures.wave = load(WAVE_ANIMATION, false)
			gestures.point = load(POINT_ANIMATION, false)
			idleTrack:Play()
			humanoid.Running:Connect(function(speed)
				if speed > 0.5 then
					if not walkTrack.IsPlaying then
						walkTrack:Play(0.2)
						idleTrack:Stop(0.2)
					end
					walkTrack:AdjustSpeed(speed / 14)
				elseif walkTrack.IsPlaying then
					walkTrack:Stop(0.2)
					idleTrack:Play(0.2)
				end
			end)
		end)
	end
	return {
		model = model,
		humanoid = humanoid,
		root = root,
		gesture = function(name: string)
			local track = gestures[name]
			if track then
				pcall(function()
					track:Play(0.15)
				end)
			end
		end,
	}
end

local function spawnCustomer(runtime, fromGate: boolean?)
	local side = rng:NextNumber() < 0.5 and -1 or 1
	local start: CFrame
	if fromGate then
		-- Tutorial: direkt hinter dem Tor, kurzer Weg zur Theke
		start = CFrame.new(worldPoint(runtime, Layout.CUSTOMER_IN_X, Layout.ROAD_TOP + 3, 4)) * runtime.frame.Rotation
	else
		start = CFrame.new(worldPoint(runtime, side * Layout.CUSTOMER_SPAWN_OFFSET, Layout.WALK_TOP + 3, Layout.SIDEWALK_LOCAL_Z)) * runtime.frame.Rotation * CFrame.Angles(0, side > 0 and math.pi / 2 or -math.pi / 2, 0)
	end
	local npc = Customers.createNPC(runtime.npcFolder, start)
	if not npc then
		return nil
	end

	local customer = {
		model = npc.model,
		humanoid = npc.humanoid,
		root = npc.root,
		gesture = npc.gesture,
		runtime = runtime,
		side = side,
		fromGate = fromGate == true,
		state = "arriving",
		alive = true,
		slot = nil,
		target = nil,
		enteredAt = os.clock(),
		spawnedAt = os.clock(),
	}
	local humanoid = npc.humanoid
	runtime.customers[customer] = true
	runtime.count += 1
	globalCount += 1
	humanoid.Died:Connect(function()
		despawn(customer)
	end)
	task.spawn(customerThread, customer)
	return customer
end

-------------------------------------------------------------------------------
-- Bestellschalter (ProximityPrompts an der Theke)
-------------------------------------------------------------------------------
function Customers.updatePrompt(runtime, slot: number)
	local prompt = runtime.prompts[slot]
	if not prompt then
		return
	end
	local customer = runtime.slots[slot]
	prompt:SetAttribute("HasCustomer", customer ~= false and customer ~= nil and customer.state == "ordering")
end

local function buildServicePoints(runtime)
	local folder = runtime.serviceFolder
	folder:ClearAllChildren()
	runtime.prompts = {}
	local slots = Layout.SlotZ[runtime.tier]
	if not slots then
		return
	end
	local stats = deps.Economy.getStats(runtime.player)
	for i, z in slots do
		local part = Parts.block(folder, "ServicePoint" .. i, runtime.frame * CFrame.new(Layout.COUNTER_FRONT_X + 0.6, Layout.LAWN_TOP + 5.6, z), Vector3.new(1.5, 1.5, 5), Color3.new(1, 1, 1), nil, { Transparency = 1, CanCollide = false, CanQuery = false })
		local prompt = Instance.new("ProximityPrompt")
		prompt.Name = "ServePrompt"
		prompt.ActionText = "Döner verkaufen"
		prompt.ObjectText = "Schalter " .. i
		prompt.KeyboardKeyCode = Enum.KeyCode.F
		prompt.HoldDuration = stats and stats.prepTime or Config.BasePrepTime
		prompt.MaxActivationDistance = 13
		prompt.RequiresLineOfSight = false
		prompt.Style = Enum.ProximityPromptStyle.Default
		prompt:SetAttribute("OwnerUserId", runtime.player.UserId)
		prompt:SetAttribute("HasCustomer", false)
		prompt:SetAttribute("ServePrompt", true)
		prompt.Parent = part
		runtime.prompts[i] = prompt
		prompt.Triggered:Connect(function(who)
			if who ~= runtime.player or not runtime.active then
				return
			end
			local customer = runtime.slots[i]
			if not customer or customer.state ~= "ordering" then
				return
			end
			-- Exploit-Schutz: Entfernung und Cooldown pruefen
			local character = who.Character
			local hrp = character and character:FindFirstChild("HumanoidRootPart")
			if not hrp or ((hrp :: BasePart).Position - part.Position).Magnitude > 22 then
				return
			end
			if not deps.Economy.canManualSell(who) then
				return
			end
			deps.Economy.markManualSale(who)
			completeSale(runtime, customer, true)
		end)
	end
end

-------------------------------------------------------------------------------
-- Grundstueck aktivieren / aktualisieren / aufraeumen
-------------------------------------------------------------------------------
function Customers.setupPlot(player: Player, index: number)
	Customers.clearPlot(index)
	local folder = deps.Plots.getFolder(index)
	local runtime = {
		player = player,
		index = index,
		frame = deps.Plots.getFrame(index),
		npcFolder = Parts.folder(folder, "NPCs"),
		serviceFolder = Parts.folder(folder, "Service"),
		customers = {},
		count = 0,
		waiting = {},
		slots = {},
		prompts = {},
		tier = 0,
		nextSpawn = os.clock() + 4,
		active = true,
		trucks = {},
	}
	runtimes[index] = runtime
	Customers.refreshPlot(player)
	return runtime
end

local function runtimeFor(player: Player)
	local index = deps.Plots.getIndex(player)
	local runtime = index and runtimes[index]
	if runtime and runtime.player == player then
		return runtime
	end
	return nil
end

-- Nach Kaeufen: Verkaufsstufe, Schalter und Zubereitungszeit aktualisieren
function Customers.refreshPlot(player: Player)
	local runtime = runtimeFor(player)
	local stats = deps.Economy.getStats(player)
	if not runtime or not stats then
		return
	end
	if stats.tier ~= runtime.tier then
		runtime.tier = stats.tier
		local slotCount = Layout.SlotZ[stats.tier] and #Layout.SlotZ[stats.tier] or 0
		for i = 1, slotCount do
			if runtime.slots[i] == nil then
				runtime.slots[i] = false
			end
		end
		buildServicePoints(runtime)
		for i = 1, slotCount do
			local customer = runtime.slots[i]
			if customer then
				customer.target = slotPosition(runtime, i)
				customer.state = "queued" -- muss erst am neuen Schalter ankommen
				customer.serveAt = nil
			end
		end
	end
	for _, prompt in runtime.prompts do
		prompt.HoldDuration = stats.prepTime
	end
	for i = 1, #runtime.prompts do
		Customers.updatePrompt(runtime, i)
	end
end

function Customers.clearPlot(index: number)
	local runtime = runtimes[index]
	if not runtime then
		return
	end
	runtime.active = false
	for customer in runtime.customers do
		despawn(customer)
	end
	runtime.serviceFolder:ClearAllChildren()
	runtime.trucks = {}
	runtimes[index] = nil
end

-- sofort einen Kunden schicken
function Customers.spawnSoon(player: Player)
	local runtime = runtimeFor(player)
	if runtime then
		runtime.nextSpawn = math.min(runtime.nextSpawn, os.clock() + 1)
	end
end

-- Tutorial: der erste Kunde kommt direkt durch das Tor (kurzer Weg zur Theke)
function Customers.spawnTutorialCustomer(player: Player)
	local runtime = runtimeFor(player)
	if not runtime or runtime.tutorialCustomer then
		return
	end
	runtime.tutorialCustomer = true
	task.spawn(function()
		-- warten, bis der Stand steht und die Schalter bereit sind
		for _ = 1, 20 do
			if runtime.tier > 0 or not runtime.active then
				break
			end
			task.wait(0.25)
		end
		if runtime.active and runtime.tier > 0 then
			spawnCustomer(runtime, true)
			runtime.nextSpawn = math.max(runtime.nextSpawn, os.clock() + 6)
		end
	end)
end

-------------------------------------------------------------------------------
-- Liefertouren der Lieferwagen
-------------------------------------------------------------------------------
local TRUCK_SPEED = 42

local function tweenRoot(root: BasePart, target: CFrame, duration: number)
	local tween = TweenService:Create(root, TweenInfo.new(math.max(duration, 0.05), Enum.EasingStyle.Linear), { CFrame = target })
	tween:Play()
	task.wait(duration)
end

local function driveSegment(truck: Model, root: BasePart, from: Vector3, to: Vector3, reverse: boolean?)
	if not truck.Parent or (to - from).Magnitude < 0.5 then
		return
	end
	local heading = reverse and CFrame.lookAt(from, from - (to - from)) or CFrame.lookAt(from, to)
	if not reverse then
		tweenRoot(root, heading, 0.5)
	end
	if not truck.Parent then
		return
	end
	tweenRoot(root, heading.Rotation + to, (to - from).Magnitude / TRUCK_SPEED)
end

local function truckLoop(runtime, truck: Model)
	local root = truck.PrimaryPart
	if not root then
		return
	end
	local parked = root.CFrame
	local y = parked.Position.Y
	local frame = runtime.frame
	local plot = Layout.PLOTS[runtime.index]
	local local0 = frame:PointToObjectSpace(parked.Position)
	local function L(x: number, z: number): Vector3
		local p = frame:PointToWorldSpace(Vector3.new(x, 0, z))
		return Vector3.new(p.X, y, p.Z)
	end
	local dirX = plot.cx > 0 and 1 or -1 -- zum naechstgelegenen Tunnel
	local laneOut = dirX > 0 and -Layout.OUTER_LANE or Layout.OUTER_LANE -- Rechtsverkehr
	local laneBack = -laneOut
	local driveway = L(8, local0.Z)
	local mouth = L(8, Layout.ROAD_EDGE_LOCAL_Z + 6)
	local turnOut = Vector3.new(mouth.X + dirX * 20, y, laneOut)
	local tunnelOut = Vector3.new(dirX * (Layout.INNER_X + 66), y, laneOut)
	local tunnelBack = Vector3.new(dirX * (Layout.INNER_X + 66), y, laneBack)
	local turnBack = Vector3.new(mouth.X + dirX * 20, y, laneBack)

	while truck.Parent and runtime.active do
		task.wait(rng:NextNumber(20, 32))
		if not truck.Parent or not runtime.active then
			break
		end
		local route = { parked.Position, driveway, mouth, turnOut, tunnelOut }
		for i = 1, #route - 1 do
			driveSegment(truck, root, route[i], route[i + 1])
		end
		task.wait(8) -- im Tunnel: Lieferung wird zugestellt
		local back = { tunnelBack, turnBack, mouth, driveway }
		if truck.Parent then
			root.CFrame = CFrame.lookAt(tunnelBack, turnBack)
		end
		for i = 1, #back - 1 do
			driveSegment(truck, root, back[i], back[i + 1])
		end
		-- rueckwaerts einparken
		driveSegment(truck, root, driveway, parked.Position, true)
		if truck.Parent then
			root.CFrame = parked
		end
		if truck.Parent and runtime.active then
			local stats = deps.Economy.getStats(runtime.player)
			local bonus = math.max(50, math.floor((stats and stats.passivePerSec or 0) * 20))
			if deps.Economy.addMoney(runtime.player, bonus, "delivery") then
				deps.Economy.notify(runtime.player, "🚚 Lieferauftrag erledigt: +" .. Config.formatMoney(bonus), "money")
			end
		end
	end
end

function Customers.onDockRebuilt(player: Player, dockModel: Model)
	local runtime = runtimeFor(player)
	if not runtime then
		return
	end
	for _, child in dockModel:GetChildren() do
		if child:IsA("Model") and child:GetAttribute("TruckId") then
			task.spawn(truckLoop, runtime, child)
		end
	end
end

-------------------------------------------------------------------------------
-- Hauptschleife
-------------------------------------------------------------------------------
local function step(runtime)
	local player = runtime.player
	local stats = deps.Economy.getStats(player)
	if not stats or stats.tier <= 0 or not runtime.active then
		return
	end
	local now = os.clock()

	-- Neue Kunden (Cooldown + Obergrenzen pro Grundstueck und im Server)
	if now >= runtime.nextSpawn then
		-- gehende Kunden zaehlen nicht (sie verlassen gleich das Grundstueck)
		local active = 0
		for customer in runtime.customers do
			if customer.state ~= "leaving" then
				active += 1
			end
		end
		if active < stats.customerCap and globalCount < Config.MaxCustomersGlobal then
			spawnCustomer(runtime)
		end
		runtime.nextSpawn = now + stats.spawnInterval * rng:NextNumber(0.85, 1.15)
	end

	-- Freie Schalter mit wartenden Kunden besetzen
	for i = 1, #runtime.slots do
		if runtime.slots[i] == false and #runtime.waiting > 0 then
			local customer = table.remove(runtime.waiting, 1)
			runtime.slots[i] = customer
			customer.slot = i
			customer.target = slotPosition(runtime, i)
		end
	end
	for k, customer in runtime.waiting do
		customer.target = queuePosition(runtime, k)
	end

	-- Kunden am Schalter: bestellen, ggf. vom Mitarbeiter bedient werden
	for i, customer in runtime.slots do
		if customer and customer.alive then
			if customer.state == "queued" and customer.target and flatDistance(customer.root.Position, customer.target) < 2.5 then
				customer.state = "ordering"
				customer.orderedAt = now
				local multiplier = stats.orderMultiplier
				setBubble(customer, multiplier >= 1.5 and string.format("🥙 x%d", math.floor(multiplier + 0.5)) or "🥙 Döner, bitte!")
				if i <= stats.servingStaff then
					customer.serveAt = now + stats.staffServeTime
				end
				Customers.updatePrompt(runtime, i)
				-- Kunde schaut zur Theke
				local look = runtime.frame:VectorToWorldSpace(Vector3.new(-1, 0, 0))
				customer.root.CFrame = CFrame.lookAt(customer.root.Position, customer.root.Position + look)
			elseif customer.state == "ordering" then
				if i <= stats.servingStaff and not customer.serveAt then
					customer.serveAt = now + stats.staffServeTime
				end
				if customer.serveAt and now >= customer.serveAt then
					completeSale(runtime, customer)
				end
			end
		end
	end

	-- Geduld: wer zu lange wartet, geht (ohne zu bezahlen)
	for customer in runtime.customers do
		local waited = now - customer.enteredAt
		if (customer.state == "queued" or customer.state == "ordering") and waited > Config.CustomerPatience * 0.6 and not customer.impatient then
			customer.impatient = true
			setBubble(customer, if customer.state == "ordering" then "😤 Bitte schnell!" else "⏳ Dauert's noch?")
		end
		if (customer.state == "queued" or customer.state == "ordering") and waited > Config.CustomerPatience then
			leave(customer, false)
		elseif now - customer.spawnedAt > Config.CustomerPatience * 3 then
			despawn(customer) -- Notbremse: niemand bleibt ewig
		end
	end
end

-- Fuer andere Module (Marktbesucher): dieselben Lauf-/Anzeige-Hilfen
Customers.walkTo = walkTo
Customers.walkPath = walkPath
Customers.setBubble = setBubble
Customers.giveKebab = giveKebab

function Customers.start()
	setupCollisionGroups()
	buildTemplates()
	task.spawn(function()
		while true do
			task.wait(0.25)
			for _, runtime in runtimes do
				local ok, err = pcall(step, runtime)
				if not ok then
					warn("[KebabCustomers] " .. tostring(err))
				end
			end
		end
	end)
end

Customers.TruckParking = Structures.TruckParking

return Customers
