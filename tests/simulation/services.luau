--!nocheck
-- Services, Spieler, Bewegung, Remotes und Script-Loader fuer die Simulation
local Sim = ...
local API = __API
local data, Impl, new, Signal = Sim.data, Sim.Impl, Sim.rawNew, Sim.Signal
local Vector3, CFrame, Color3, Enum = Sim.Vector3, Sim.CFrame, Sim.Color3, Sim.Enum
local task, mtype = Sim.task, Sim.typeof
local I = Impl.Instance

local function fail(msg, level)
	error(msg, (level or 1) + 1)
end

local function rawset_(inst, key, value)
	data[inst].props[key] = value
	data[inst].propsSet[key] = true
end
Sim.rawset = rawset_

-------------------------------------------------------------------------------
-- DataModel und Services
-------------------------------------------------------------------------------
local serviceNames = {}
for _, name in API.Services do
	serviceNames[name] = true
end
local game = new("DataModel")
rawset_(game, "Name", "Game")
data[game].props.Name = "Game"
Sim.game = game
Sim.closeHandlers = {}

local services = {}
local function getService(name)
	if services[name] then
		return services[name]
	end
	if not serviceNames[name] then
		fail("'" .. tostring(name) .. "' is not a valid Service name", 3)
	end
	local s = new(name)
	data[s].props.Name = name
	s.Parent = game
	services[name] = s
	return s
end
Impl.ServiceProvider = {
	GetService = function(_, name)
		return getService(name)
	end,
	FindService = function(_, name)
		return services[name]
	end,
}
Impl.DataModel = {
	BindToClose = function(_, fn)
		assert(type(fn) == "function", "BindToClose expects function")
		table.insert(Sim.closeHandlers, fn)
	end,
}
Sim.getService = getService

local Workspace = getService("Workspace")
local terrain = new("Terrain")
data[terrain].props.Name = "Terrain"
terrain.Parent = Workspace
rawset_(Workspace, "Terrain", terrain)
local camera = new("Camera")
data[camera].props.Name = "Camera"
camera.Parent = Workspace
rawset_(Workspace, "CurrentCamera", camera)
Sim.Workspace = Workspace

Sim.terrain = { balls = {}, blocks = {}, colors = {} }
local function checkMaterial(m)
	if mtype(m) ~= "EnumItem" or m.EnumType.Name ~= "Material" then
		fail("Terrain: material must be Enum.Material", 3)
	end
end
Impl.Terrain = {
	FillBall = function(_, center, radius, material)
		if mtype(center) ~= "Vector3" or type(radius) ~= "number" then
			fail("FillBall(Vector3, number, Material) expected", 2)
		end
		checkMaterial(material)
		table.insert(Sim.terrain.balls, { center = center, radius = radius, material = material.Name })
	end,
	FillBlock = function(_, cframe, size, material)
		if mtype(cframe) ~= "CFrame" or mtype(size) ~= "Vector3" then
			fail("FillBlock(CFrame, Vector3, Material) expected", 2)
		end
		checkMaterial(material)
		table.insert(Sim.terrain.blocks, { cframe = cframe, size = size, material = material.Name })
	end,
	SetMaterialColor = function(_, material, color)
		checkMaterial(material)
		if mtype(color) ~= "Color3" then
			fail("SetMaterialColor expects Color3", 2)
		end
		Sim.terrain.colors[material.Name] = color
	end,
}

-- MaterialService: Basis-Material-Ersetzungen merken (fuer Tests)
Sim.materialOverrides = {}
Impl.MaterialService = {
	SetBaseMaterialOverride = function(_, material, name)
		checkMaterial(material)
		if type(name) ~= "string" then
			fail("SetBaseMaterialOverride expects string name", 2)
		end
		Sim.materialOverrides[material.Name] = name
	end,
	GetBaseMaterialOverride = function(_, material)
		checkMaterial(material)
		return Sim.materialOverrides[material.Name] or ""
	end,
}

local RunService = getService("RunService")
Impl.Workspace = {
	GetServerTimeNow = function()
		return 1700000000 + Sim.now
	end,
}
-- einfache Lochkamera-Projektion (wie in Roblox: Bildmitte, FieldOfView vertikal)
local function project(camera, position, withInset)
	if Sim.typeof(position) ~= "Vector3" then
		error("WorldToScreenPoint expects Vector3", 3)
	end
	local cf = camera.CFrame
	local rel = cf:PointToObjectSpace(position)
	local viewport = camera.ViewportSize
	local depth = -rel.Z
	if depth <= 0.01 then
		return Sim.Vector3.new(0, 0, depth), false
	end
	local fov = math.rad(camera.FieldOfView > 0 and camera.FieldOfView or 70)
	local scale = (viewport.Y / 2) / math.tan(fov / 2)
	local x = viewport.X / 2 + rel.X / depth * scale
	local y = viewport.Y / 2 - rel.Y / depth * scale - (withInset and 36 or 0)
	local onScreen = x >= 0 and x <= viewport.X and y >= 0 and y <= viewport.Y
	return Sim.Vector3.new(x, y, depth), onScreen
end
Impl.Camera = {
	WorldToScreenPoint = function(camera, position)
		return project(camera, position, true)
	end,
	WorldToViewportPoint = function(camera, position)
		return project(camera, position, false)
	end,
}
Impl.WorldRoot = {
	-- vereinfachter Raycast: trifft nur die Bodenebene y = 0
	Raycast = function(_, origin, direction, params)
		if Sim.typeof(origin) ~= "Vector3" or Sim.typeof(direction) ~= "Vector3" then
			error("Raycast expects Vector3", 2)
		end
		if params ~= nil and getmetatable(params) ~= Sim.RaycastParamsMeta then
			error("Raycast expects RaycastParams", 2)
		end
		if origin.Y >= 0 and origin.Y + direction.Y <= 0 and direction.Y < 0 then
			local t = origin.Y / -direction.Y
			return { Position = Sim.Vector3.new(origin.X + direction.X * t, 0, origin.Z + direction.Z * t), Normal = Sim.Vector3.new(0, 1, 0) }
		end
		return nil
	end,
}
Impl.RunService = {
	IsStudio = function()
		return Sim.isStudio ~= false
	end,
	IsServer = function()
		return true
	end,
	IsClient = function()
		return false
	end,
	IsRunning = function()
		return true
	end,
}

Impl.Debris = {
	AddItem = function(_, inst, lifetime)
		task.delay(lifetime or 10, function()
			if data[inst] and not data[inst].destroyed then
				inst:Destroy()
			end
		end)
	end,
}

Impl.CollectionService = {
	GetTagged = function(_, tag)
		local out = {}
		for inst in Sim.tagged[tag] or {} do
			table.insert(out, inst)
		end
		return out
	end,
	GetInstanceAddedSignal = function(_, tag)
		Sim.tagAdded[tag] = Sim.tagAdded[tag] or Signal.new("added:" .. tag)
		return Sim.tagAdded[tag]
	end,
	GetInstanceRemovedSignal = function(_, tag)
		Sim.tagRemoved[tag] = Sim.tagRemoved[tag] or Signal.new("removed:" .. tag)
		return Sim.tagRemoved[tag]
	end,
	AddTag = function(_, inst, tag)
		inst:AddTag(tag)
	end,
	HasTag = function(_, inst, tag)
		return inst:HasTag(tag)
	end,
}

Sim.collisionGroups = { Default = true }
Impl.PhysicsService = {
	RegisterCollisionGroup = function(_, name)
		Sim.collisionGroups[name] = true
	end,
	CollisionGroupSetCollidable = function(_, a, b, value)
		if not Sim.collisionGroups[a] or not Sim.collisionGroups[b] then
			fail("Collision group not registered", 2)
		end
		assert(type(value) == "boolean")
	end,
	IsCollisionGroupRegistered = function(_, name)
		return Sim.collisionGroups[name] == true
	end,
}

local guid = 0
Impl.HttpService = {
	GenerateGUID = function()
		guid += 1
		return string.format("GUID-%04d", guid)
	end,
}

-------------------------------------------------------------------------------
-- TweenService
-------------------------------------------------------------------------------
Impl.TweenService = {
	Create = function(_, inst, info, goals)
		if mtype(inst) ~= "Instance" or mtype(info) ~= "TweenInfo" or type(goals) ~= "table" then
			fail("TweenService:Create(Instance, TweenInfo, table) expected", 2)
		end
		for key, value in goals do
			-- Gueltigkeit sofort pruefen (wirft bei falschem Namen/Typ)
			local current = inst[key]
			if current ~= nil and mtype(current) ~= mtype(value) then
				fail("Tween goal type mismatch for " .. key, 2)
			end
		end
		local tween = new("Tween")
		data[tween].goal = { inst = inst, info = info, goals = goals }
		return tween
	end,
}
-- Easing wie in Roblox (Style + Direction), t = 0..1
local function easeIn(style, t)
	if style == "Linear" then
		return t
	elseif style == "Sine" then
		return 1 - math.cos(t * math.pi / 2)
	elseif style == "Quad" then
		return t * t
	elseif style == "Cubic" then
		return t * t * t
	elseif style == "Quart" then
		return t ^ 4
	elseif style == "Quint" then
		return t ^ 5
	elseif style == "Exponential" then
		return t == 0 and 0 or 2 ^ (10 * t - 10)
	elseif style == "Circular" then
		return 1 - math.sqrt(1 - t * t)
	elseif style == "Back" then
		local c1 = 1.70158
		return (c1 + 1) * t ^ 3 - c1 * t * t
	elseif style == "Elastic" then
		if t == 0 or t == 1 then
			return t
		end
		return -(2 ^ (10 * t - 10)) * math.sin((t * 10 - 10.75) * (2 * math.pi) / 3)
	elseif style == "Bounce" then
		local u = 1 - t
		local n1, d1 = 7.5625, 2.75
		local out
		if u < 1 / d1 then
			out = n1 * u * u
		elseif u < 2 / d1 then
			u -= 1.5 / d1
			out = n1 * u * u + 0.75
		elseif u < 2.5 / d1 then
			u -= 2.25 / d1
			out = n1 * u * u + 0.9375
		else
			u -= 2.625 / d1
			out = n1 * u * u + 0.984375
		end
		return 1 - out
	end
	return t
end
local function ease(info, t)
	-- Roblox-Standard: Quad / Out (rawget: fehlende Felder sind im Mock nil)
	local styleItem, directionItem = rawget(info, "EasingStyle"), rawget(info, "EasingDirection")
	local style = styleItem and styleItem.Name or "Quad"
	local direction = directionItem and directionItem.Name or "Out"
	if direction == "In" then
		return easeIn(style, t)
	elseif direction == "Out" then
		return 1 - easeIn(style, 1 - t)
	end
	if t < 0.5 then
		return easeIn(style, t * 2) / 2
	end
	return 1 - easeIn(style, (1 - t) * 2) / 2
end
local LERPABLE = { Vector3 = true, CFrame = true, Color3 = true, UDim2 = true, Vector2 = true }

Impl.Tween = {
	-- Zwischenwerte werden wie in Roblox schrittweise gesetzt (hoechstens
	-- ~10 Schritte je Tween, damit die Simulation schnell bleibt)
	Play = function(tween)
		local d = data[tween]
		local g = d.goal
		d.playing = true
		d.token = (d.token or 0) + 1
		local token = d.token
		local starts = {}
		for key in g.goals do
			starts[key] = g.inst[key]
		end
		local duration = g.info.Time
		local started = Sim.now
		local function apply(alpha)
			if not data[g.inst] or data[g.inst].destroyed then
				return
			end
			for key, value in g.goals do
				local a = starts[key]
				local v = nil
				if alpha >= 1 then
					v = value
				elseif type(value) == "number" and type(a) == "number" then
					v = a + (value - a) * alpha
				elseif LERPABLE[mtype(value)] and mtype(a) == mtype(value) then
					local ok, r = pcall(function()
						return a:Lerp(value, alpha)
					end)
					if ok then
						v = r
					end
				end
				if v ~= nil then
					g.inst[key] = v
				end
			end
		end
		task.spawn(function()
			local step = math.max(1 / 30, duration / 10)
			while true do
				task.wait(step)
				if not d.playing or d.token ~= token then
					return
				end
				local t = if duration > 0 then (Sim.now - started) / duration else 1
				if t >= 1 then
					d.playing = false
					apply(1)
					Sim.getSignal(tween, "Completed"):Fire(Enum.PlaybackState.Completed)
					return
				end
				apply(ease(g.info, t))
			end
		end)
	end,
	Cancel = function(tween)
		data[tween].playing = false
	end,
	Pause = function(tween)
		data[tween].playing = false
	end,
}

-------------------------------------------------------------------------------
-- DataStore
-------------------------------------------------------------------------------
Sim.dataStore = { stores = {}, failMode = nil, failCount = 0, writes = 0, reads = 0 }
local function checkSerializable(value, path)
	local t = type(value)
	if t == "number" then
		if value ~= value or value == math.huge or value == -math.huge then
			fail("DataStore cannot save NaN/inf at " .. path, 4)
		end
		return
	elseif t == "string" or t == "boolean" or t == "nil" then
		return
	elseif t == "table" then
		if getmetatable(value) ~= nil then
			fail("DataStore cannot save " .. mtype(value) .. " at " .. path, 4)
		end
		local n = #value
		local hasString = false
		for k, v in value do
			if type(k) == "string" then
				hasString = true
			elseif type(k) ~= "number" then
				fail("DataStore invalid key type at " .. path, 4)
			end
			checkSerializable(v, path .. "." .. tostring(k))
		end
		if hasString and n > 0 then
			fail("DataStore mixed table at " .. path, 4)
		end
		return
	end
	fail("DataStore cannot save type " .. t .. " at " .. path, 4)
end
local function deepCopy(v)
	if type(v) ~= "table" then
		return v
	end
	local c = {}
	for k, x in v do
		c[k] = deepCopy(x)
	end
	return c
end
local function maybeFail()
	local ds = Sim.dataStore
	if ds.failMode == "permanent" then
		error("StudioAccessToApisNotAllowed: Studio access to APIs is not allowed.", 3)
	elseif ds.failMode == "all" then
		error("502: API Services rejected request with error. Error code: 0", 3)
	elseif type(ds.failMode) == "number" and ds.failMode > 0 then
		ds.failMode -= 1
		error("502: temporary failure", 3)
	end
end
Impl.GlobalDataStore = {
	UpdateAsync = function(store, key, transform)
		assert(type(key) == "string" and type(transform) == "function", "UpdateAsync(string, function)")
		task.wait(0.05)
		maybeFail()
		local storeData = data[store].storeData
		Sim.dataStore.reads += 1
		local result = transform(deepCopy(storeData[key]))
		if result ~= nil then
			checkSerializable(result, key)
			storeData[key] = deepCopy(result)
			Sim.dataStore.writes += 1
		end
		return deepCopy(result)
	end,
	GetAsync = function(store, key)
		task.wait(0.05)
		maybeFail()
		return deepCopy(data[store].storeData[key])
	end,
	SetAsync = function(store, key, value)
		task.wait(0.05)
		maybeFail()
		checkSerializable(value, key)
		data[store].storeData[key] = deepCopy(value)
		Sim.dataStore.writes += 1
	end,
}
Impl.DataStoreService = {
	GetDataStore = function(_, name)
		local ds = Sim.dataStore
		if ds.failMode == "nostore" then
			error("You must publish this place to the web to access DataStore.", 2)
		end
		if not ds.stores[name] then
			local store = new("DataStore")
			data[store].props.Name = name
			data[store].storeData = {}
			ds.stores[name] = store
		end
		return ds.stores[name]
	end,
	GetRequestBudgetForRequestType = function(_, requestType)
		if mtype(requestType) ~= "EnumItem" or requestType.EnumType.Name ~= "DataStoreRequestType" then
			fail("GetRequestBudgetForRequestType expects Enum.DataStoreRequestType", 2)
		end
		return 60
	end,
}

-------------------------------------------------------------------------------
-- Marketplace
-------------------------------------------------------------------------------
Sim.ownedPasses = {}
Sim.prompts = {}
Impl.MarketplaceService = {
	UserOwnsGamePassAsync = function(_, userId, passId)
		assert(type(userId) == "number" and type(passId) == "number")
		task.wait(0.05)
		return Sim.ownedPasses[userId .. ":" .. passId] == true
	end,
	PromptGamePassPurchase = function(_, player, id)
		table.insert(Sim.prompts, { kind = "pass", player = player, id = id })
	end,
	PromptProductPurchase = function(_, player, id)
		table.insert(Sim.prompts, { kind = "product", player = player, id = id })
	end,
}

-------------------------------------------------------------------------------
-- Remotes
-------------------------------------------------------------------------------
local function serialize(value, path, seen)
	local t = mtype(value)
	if t == "function" or t == "thread" then
		fail("Remote cannot send " .. t .. " at " .. path, 4)
	end
	if type(value) == "table" and getmetatable(value) == nil then
		seen = seen or {}
		if seen[value] then
			fail("Remote cannot send cyclic table", 4)
		end
		seen[value] = true
		local n = #value
		local hasString = false
		local copy = {}
		for k, v in value do
			if type(k) == "string" then
				hasString = true
			elseif type(k) ~= "number" then
				fail("Remote: invalid key type " .. type(k) .. " at " .. path, 4)
			end
			if type(v) == "number" and (v ~= v or v == math.huge) and Sim.strictRemotes then
				fail("Remote: NaN/inf at " .. path .. "." .. tostring(k), 4)
			end
			copy[k] = serialize(v, path .. "." .. tostring(k), seen)
		end
		if hasString and n > 0 then
			fail("Remote: mixed table at " .. path, 4)
		end
		return copy
	end
	return value
end
Sim.remoteLog = {}
Sim.clientPlayer = nil
local function packSerialize(...)
	local args = table.pack(...)
	for i = 1, args.n do
		args[i] = serialize(args[i], "arg" .. i)
	end
	return args
end
Impl.RemoteEvent = {
	FireClient = function(remote, player, ...)
		if mtype(player) ~= "Instance" or player.ClassName ~= "Player" then
			fail("FireClient: first argument must be a Player", 2)
		end
		local args = packSerialize(...)
		table.insert(Sim.remoteLog, { remote = remote.Name, player = player, args = args })
		if player == Sim.clientPlayer then
			Sim.getSignal(remote, "OnClientEvent"):Fire(table.unpack(args, 1, args.n))
		end
	end,
	FireAllClients = function(remote, ...)
		local args = packSerialize(...)
		table.insert(Sim.remoteLog, { remote = remote.Name, player = "all", args = args })
		if Sim.clientPlayer then
			Sim.getSignal(remote, "OnClientEvent"):Fire(table.unpack(args, 1, args.n))
		end
	end,
	FireServer = function(remote, ...)
		local args = packSerialize(...)
		Sim.getSignal(remote, "OnServerEvent"):Fire(Sim.clientPlayer, table.unpack(args, 1, args.n))
	end,
}
Impl.RemoteFunction = {
	InvokeServer = function(remote, ...)
		local callback = data[remote].props.OnServerInvoke
		if not callback then
			fail("OnServerInvoke not set", 2)
		end
		local args = packSerialize(...)
		local results = table.pack(callback(Sim.clientPlayer, table.unpack(args, 1, args.n)))
		for i = 1, results.n do
			results[i] = serialize(results[i], "result" .. i)
		end
		return table.unpack(results, 1, results.n)
	end,
}

-------------------------------------------------------------------------------
-- Welds: Part1 folgt Part0, wenn Part0 per CFrame bewegt wird
-------------------------------------------------------------------------------
local weldsByPart0 = setmetatable({}, { __mode = "k" })
local function registerWeld(weld)
	local d = data[weld]
	local p0, p1 = d.props.Part0, d.props.Part1
	if p0 and p1 then
		weldsByPart0[p0] = weldsByPart0[p0] or {}
		table.insert(weldsByPart0[p0], weld)
	end
end
Impl.__setters.Part0 = function(inst, d, value)
	d.props.Part0 = value
	registerWeld(inst)
end
Impl.__setters.Part1 = function(inst, d, value)
	d.props.Part1 = value
	registerWeld(inst)
end
local function moveWelded(part, delta, visited)
	visited = visited or {}
	if visited[part] then
		return
	end
	visited[part] = true
	for _, weld in weldsByPart0[part] or {} do
		local wd = data[weld]
		if not wd.destroyed and wd.props.Part1 and data[wd.props.Part1] then
			local p1 = wd.props.Part1
			local p1d = data[p1]
			p1d.props.CFrame = delta * (p1d.props.CFrame or CFrame.identity)
			moveWelded(p1, delta, visited)
		end
	end
end
Impl.__setters.CFrame = function(inst, d, value)
	local old = d.props.CFrame or CFrame.identity
	d.props.CFrame = value
	if weldsByPart0[inst] then
		moveWelded(inst, value * old:Inverse())
	end
end

-------------------------------------------------------------------------------
-- Spieler, Figuren, Humanoid-Bewegung
-------------------------------------------------------------------------------
local Players = getService("Players")
rawset_(Players, "CharacterAutoLoads", true)
Sim.players = {}
Sim.kicked = {}
Sim.humanoids = setmetatable({}, { __mode = "k" })

local function part(parent, name, size, cframe)
	local p = Sim.Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = cframe
	p.Parent = parent
	return p
end

local function buildRig(name, position)
	local model = Sim.Instance.new("Model")
	model.Name = name
	local base = CFrame.new(position)
	local root = part(model, "HumanoidRootPart", Vector3.new(2, 2, 1), base)
	root.Transparency = 1
	part(model, "Head", Vector3.new(1.2, 1.2, 1.2), base * CFrame.new(0, 2.6, 0))
	part(model, "UpperTorso", Vector3.new(2, 1.6, 1), base * CFrame.new(0, 0.8, 0))
	part(model, "LowerTorso", Vector3.new(2, 0.4, 1), base * CFrame.new(0, -0.2, 0))
	part(model, "LeftFoot", Vector3.new(1, 0.4, 1), base * CFrame.new(-0.5, -2.8, 0))
	local humanoid = Sim.Instance.new("Humanoid")
	humanoid.Parent = model
	local animator = Sim.Instance.new("Animator")
	animator.Parent = humanoid
	model.PrimaryPart = root
	Sim.humanoids[humanoid] = true
	return model
end
Sim.buildRig = buildRig

Impl.Players = {
	GetPlayers = function()
		local out = {}
		for _, c in data[Players].children do
			if data[c].class == "Player" then
				table.insert(out, c)
			end
		end
		return out
	end,
	GetPlayerByUserId = function(_, id)
		for _, c in data[Players].children do
			if data[c].class == "Player" and data[c].props.UserId == id then
				return c
			end
		end
		return nil
	end,
	GetPlayerFromCharacter = function(_, character)
		for _, c in data[Players].children do
			if data[c].class == "Player" and data[c].props.Character == character and character ~= nil then
				return c
			end
		end
		return nil
	end,
	CreateHumanoidModelFromDescription = function(_, description, rigType)
		if mtype(description) ~= "Instance" or description.ClassName ~= "HumanoidDescription" then
			fail("CreateHumanoidModelFromDescription expects HumanoidDescription", 2)
		end
		if mtype(rigType) ~= "EnumItem" or rigType.EnumType.Name ~= "HumanoidRigType" then
			fail("rigType must be Enum.HumanoidRigType", 2)
		end
		task.wait(0.1)
		return buildRig("Player", Vector3.new(0, 3, 0))
	end,
}
Impl.Players.CreateHumanoidModelFromDescriptionAsync = Impl.Players.CreateHumanoidModelFromDescription

local function spawnPosition()
	for _, x in Workspace:GetDescendants() do
		if x.ClassName == "SpawnLocation" and x.Enabled ~= false then
			return x.Position + Vector3.new(0, 3.5, 0)
		end
	end
	return Vector3.new(0, 5, 0)
end

Impl.Player = {
	Kick = function(player, message)
		Sim.kicked[player] = message or ""
		Sim.removePlayer(player)
	end,
	LoadCharacter = function(player)
		local old = data[player].props.Character
		if old then
			old:Destroy()
		end
		local character = buildRig(player.Name, spawnPosition())
		rawset_(player, "Character", character)
		character.Parent = Workspace
		Sim.getSignal(player, "CharacterAdded"):Fire(character)
	end,
}

function Sim.addPlayer(name, userId)
	local player = new("Player")
	data[player].props.Name = name
	rawset_(player, "DisplayName", name)
	rawset_(player, "UserId", userId)
	local gui = new("PlayerGui")
	data[gui].props.Name = "PlayerGui"
	gui.Parent = player
	local scripts = new("PlayerScripts")
	data[scripts].props.Name = "PlayerScripts"
	scripts.Parent = player
	player.Parent = Players
	table.insert(Sim.players, player)
	Sim.getSignal(Players, "PlayerAdded"):Fire(player)
	if data[Players].props.CharacterAutoLoads ~= false then
		task.delay(0.5, function()
			if player.Parent then
				player:LoadCharacter()
			end
		end)
	end
	return player
end

function Sim.removePlayer(player)
	if not player.Parent then
		return
	end
	Sim.getSignal(Players, "PlayerRemoving"):Fire(player)
	local character = data[player].props.Character
	player.Parent = nil
	if character then
		character:Destroy()
	end
end

Impl.Humanoid = {
	MoveTo = function(humanoid, target)
		if mtype(target) ~= "Vector3" then
			fail("MoveTo expects Vector3", 2)
		end
		local d = data[humanoid]
		d.moveTarget = target
		d.moveStarted = Sim.now
		Sim.humanoids[humanoid] = true
	end,
	SetStateEnabled = function(_, state, enabled)
		if mtype(state) ~= "EnumItem" or state.EnumType.Name ~= "HumanoidStateType" then
			fail("SetStateEnabled expects HumanoidStateType", 2)
		end
		assert(type(enabled) == "boolean")
	end,
	GetState = function()
		return Enum.HumanoidStateType.Running
	end,
	ChangeState = function() end,
}
Impl.Animator = {
	LoadAnimation = function(_, animation)
		if mtype(animation) ~= "Instance" or animation.ClassName ~= "Animation" then
			fail("LoadAnimation expects Animation", 2)
		end
		local id = animation.AnimationId
		if type(id) ~= "string" or not string.find(id, "^rbxassetid://%d+$") then
			fail("Invalid AnimationId " .. tostring(id), 2)
		end
		local track = new("AnimationTrack")
		data[track].props.IsPlaying = false
		return track
	end,
}
Impl.ParticleEmitter = {
	Emit = function(_, n)
		assert(type(n) == "number", "Emit expects number")
	end,
}
Impl.AnimationTrack = {
	Play = function(track)
		data[track].props.IsPlaying = true
	end,
	Stop = function(track)
		data[track].props.IsPlaying = false
	end,
	AdjustSpeed = function(_, speed)
		assert(type(speed) == "number" and speed == speed, "AdjustSpeed number")
	end,
}

local function stepHumanoids(dt)
	for humanoid in Sim.humanoids do
		local d = data[humanoid]
		if d and not d.destroyed and d.moveTarget then
			local model = d.props.Parent
			local root = model and I.FindFirstChild(model, "HumanoidRootPart")
			if not root or data[root].props.Anchored then
				d.moveTarget = nil
			else
				local pos = root.Position
				local target = d.moveTarget
				local flat = Vector3.new(target.X - pos.X, 0, target.Z - pos.Z)
				local dist = flat.Magnitude
				local speed = humanoid.WalkSpeed
				local step = speed * dt
				local groundY = target.Y + humanoid.HipHeight + 1
				local newPos
				if dist <= step then
					newPos = Vector3.new(target.X, groundY, target.Z)
					d.moveTarget = nil
					Sim.getSignal(humanoid, "MoveToFinished"):Fire(true)
					Sim.getSignal(humanoid, "Running"):Fire(0)
				else
					local dir = flat.Unit
					newPos = Vector3.new(pos.X + dir.X * step, pos.Y + (groundY - pos.Y) * math.min(1, dt * 4), pos.Z + dir.Z * step)
					if not d.running then
						Sim.getSignal(humanoid, "Running"):Fire(speed)
					end
					if Sim.now - d.moveStarted > 8 then
						d.moveTarget = nil
						Sim.getSignal(humanoid, "MoveToFinished"):Fire(false)
						Sim.getSignal(humanoid, "Running"):Fire(0)
					end
				end
				d.running = d.moveTarget ~= nil
				if newPos.X ~= newPos.X then
					print("NaN move: pos", pos, "target", target, "dist", dist, "speed", speed, "step", step)
				end
				local look = dist > 0.01 and CFrame.lookAt(newPos, newPos + flat) or CFrame.new(newPos)
				model:PivotTo(look)
			end
		end
	end
end

-------------------------------------------------------------------------------
-- Prompts und Beruehrungen
-------------------------------------------------------------------------------
local ProximityPromptService = getService("ProximityPromptService")
function Sim.triggerPrompt(prompt, player)
	Sim.getSignal(prompt, "Triggered"):Fire(player)
	Sim.getSignal(ProximityPromptService, "PromptTriggered"):Fire(prompt, player)
end
function Sim.touch(target, hitPart)
	Sim.getSignal(target, "Touched"):Fire(hitPart)
end

-------------------------------------------------------------------------------
-- Frame-Schleife
-------------------------------------------------------------------------------
function Sim.advance(seconds, dt)
	dt = dt or 0.1
	local finish = Sim.now + seconds
	while Sim.now < finish - 1e-9 do
		local target = math.min(finish, Sim.now + dt)
		Sim.runDue(target)
		Sim.now = target
		local step = dt
		Sim.getSignal(RunService, "Stepped"):FireNow(Sim.now, step)
		Sim.getSignal(RunService, "Heartbeat"):FireNow(step)
		if Sim.clientPlayer then
			Sim.getSignal(RunService, "RenderStepped"):FireNow(step)
		end
		stepHumanoids(step)
		Sim.runDue(Sim.now)
		Sim.frame += 1
	end
end

-------------------------------------------------------------------------------
-- Script-Loader
-------------------------------------------------------------------------------
local moduleCache = {}
Sim.RaycastParamsMeta = {
	__index = function(_, k)
		error(tostring(k) .. " is not a valid member of RaycastParams", 2)
	end,
	__newindex = function(t, k, v)
		if k ~= "FilterType" and k ~= "FilterDescendantsInstances" and k ~= "IgnoreWater" and k ~= "CollisionGroup" and k ~= "RespectCanCollide" then
			error(tostring(k) .. " is not a valid member of RaycastParams", 2)
		end
		rawset(t, k, v)
	end,
}
Sim.RaycastParams = {
	new = function()
		return setmetatable({}, Sim.RaycastParamsMeta)
	end,
}
local function makeEnv(scriptInst)
	local osProxy = setmetatable({
		clock = function()
			return Sim.now
		end,
		time = function()
			return 1700000000 + math.floor(Sim.now)
		end,
	}, { __index = os })
	local env
	env = setmetatable({
		script = scriptInst,
		game = game,
		workspace = Workspace,
		Instance = Sim.Instance,
		Vector3 = Sim.Vector3,
		Vector2 = Sim.Vector2,
		CFrame = Sim.CFrame,
		Color3 = Sim.Color3,
		UDim = Sim.UDim,
		UDim2 = Sim.UDim2,
		RaycastParams = Sim.RaycastParams,
		Enum = Sim.Enum,
		Random = Sim.Random,
		NumberRange = Sim.NumberRange,
		NumberSequence = Sim.NumberSequence,
		NumberSequenceKeypoint = Sim.NumberSequenceKeypoint,
		ColorSequence = Sim.ColorSequence,
		TweenInfo = Sim.TweenInfo,
		task = Sim.task,
		typeof = Sim.typeof,
		os = osProxy,
		tick = function()
			return Sim.now
		end,
		time = function()
			return Sim.now
		end,
		wait = Sim.task.wait,
		print = function(...)
			local parts = {}
			for i = 1, select("#", ...) do
				table.insert(parts, tostring((select(i, ...))))
			end
			table.insert(Sim.prints, table.concat(parts, " "))
		end,
		warn = function(...)
			local parts = {}
			for i = 1, select("#", ...) do
				table.insert(parts, tostring((select(i, ...))))
			end
			local text = table.concat(parts, " ")
			table.insert(Sim.warnings, text)
			if Sim.echoWarnings then
				print("[WARN] " .. text)
			end
		end,
		require = function(target)
			if mtype(target) ~= "Instance" or target.ClassName ~= "ModuleScript" then
				error("require expects a ModuleScript", 2)
			end
			if moduleCache[target] ~= nil then
				return moduleCache[target]
			end
			local path = data[target].sourcePath
			local fn = __load(path, makeEnv(target))
			local result = table.pack(fn())
			if result.n ~= 1 then
				error("Module code did not return exactly one value: " .. path, 2)
			end
			moduleCache[target] = result[1]
			return result[1]
		end,
	}, { __index = getfenv(0) })
	return env
end
Sim.makeEnv = makeEnv

function Sim.createScript(className, name, parent, path)
	local inst = new(className)
	data[inst].props.Name = name
	data[inst].sourcePath = path
	inst.Parent = parent
	return inst
end

function Sim.runScript(inst)
	local fn = __load(data[inst].sourcePath, makeEnv(inst))
	return task.spawn(fn)
end

function Sim.close()
	local running = 0
	for _, fn in Sim.closeHandlers do
		running += 1
		task.spawn(function()
			fn()
			running -= 1
		end)
	end
	local guard = 0
	while running > 0 and guard < 400 do
		Sim.advance(0.1)
		guard += 1
	end
	return running == 0
end

return Sim
