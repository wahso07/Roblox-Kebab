--!nocheck
-- Minimal Roblox runtime simulation for testing game scripts outside Roblox.
-- Validates every property read/write and Instance.new class against the API dump.
local API = __API
local Sim = {}
Sim.errors = {}
Sim.warnings = {}
Sim.prints = {}
Sim.unimplemented = {}
Sim.now = 0
Sim.frame = 0

local realTypeof = typeof
local function mtype(v)
	local mt = type(v) == "table" and getmetatable(v)
	if mt and type(mt) == "table" and mt.__type then
		return mt.__type
	end
	return realTypeof(v)
end
Sim.typeof = mtype

local function fail(msg, level)
	error(msg, (level or 1) + 1)
end

-------------------------------------------------------------------------------
-- Scheduler (virtual time)
-------------------------------------------------------------------------------
local queue = {}
local seq = 0
local function schedule(time, co, args)
	seq += 1
	table.insert(queue, { time = time, seq = seq, co = co, args = args })
end

local function reportError(co, err)
	local trace = debug.traceback(co, tostring(err))
	table.insert(Sim.errors, trace)
	print("[SIM ERROR] " .. trace)
end

local function resume(co, ...)
	if coroutine.status(co) == "dead" then
		return
	end
	local ok, err = coroutine.resume(co, ...)
	if not ok then
		reportError(co, err)
	end
end
Sim.resume = resume

local task = {}
function task.spawn(f, ...)
	local co = type(f) == "thread" and f or coroutine.create(f)
	resume(co, ...)
	return co
end
function task.defer(f, ...)
	local co = type(f) == "thread" and f or coroutine.create(f)
	schedule(Sim.now, co, table.pack(...))
	return co
end
function task.delay(t, f, ...)
	local co = type(f) == "thread" and f or coroutine.create(f)
	schedule(Sim.now + (t or 0), co, table.pack(...))
	return co
end
function task.wait(t)
	t = math.max(t or 0, 1 / 60)
	local co = coroutine.running()
	if not co or not coroutine.isyieldable() then
		fail("task.wait called outside coroutine", 2)
	end
	local start = Sim.now
	schedule(Sim.now + t, co, table.pack())
	coroutine.yield()
	return Sim.now - start
end
function task.cancel(co)
	for i = #queue, 1, -1 do
		if queue[i].co == co then
			table.remove(queue, i)
		end
	end
end
function task.synchronize() end
function task.desynchronize() end
Sim.task = task

local function runDue(untilTime)
	while true do
		local bestIndex, best = nil, nil
		for i, entry in queue do
			if entry.time <= untilTime and (best == nil or entry.time < best.time or (entry.time == best.time and entry.seq < best.seq)) then
				best, bestIndex = entry, i
			end
		end
		if not best then
			return
		end
		table.remove(queue, bestIndex)
		if best.time > Sim.now then
			Sim.now = best.time
		end
		resume(best.co, table.unpack(best.args, 1, best.args.n))
	end
end
Sim.runDue = runDue

-------------------------------------------------------------------------------
-- Signals
-------------------------------------------------------------------------------
local Signal = {}
Signal.__index = Signal
Signal.__type = "RBXScriptSignal"
function Signal.new(name)
	return setmetatable({ handlers = {}, waiting = {}, name = name }, Signal)
end
function Signal:Connect(fn)
	assert(type(fn) == "function", "Connect expects a function")
	local conn = { Connected = true, fn = fn }
	local signal = self
	function conn.Disconnect(c)
		c.Connected = false
		for i, h in signal.handlers do
			if h == c then
				table.remove(signal.handlers, i)
				break
			end
		end
	end
	setmetatable(conn, { __type = "RBXScriptConnection" })
	table.insert(self.handlers, conn)
	return conn
end
function Signal:Once(fn)
	local conn
	conn = self:Connect(function(...)
		conn:Disconnect()
		fn(...)
	end)
	return conn
end
function Signal:Wait()
	local co = coroutine.running()
	table.insert(self.waiting, co)
	return coroutine.yield()
end
-- Deferred like modern Roblox: handlers run at the end of the current step
function Signal:Fire(...)
	local args = table.pack(...)
	for _, conn in table.clone(self.handlers) do
		if conn.Connected then
			task.defer(conn.fn, table.unpack(args, 1, args.n))
		end
	end
	local waiting = self.waiting
	self.waiting = {}
	for _, co in waiting do
		schedule(Sim.now, co, args)
	end
end
-- Immediate (used by the frame loop for Heartbeat)
function Signal:FireNow(...)
	for _, conn in table.clone(self.handlers) do
		if conn.Connected then
			local co = coroutine.create(conn.fn)
			resume(co, ...)
		end
	end
end
Sim.Signal = Signal

-------------------------------------------------------------------------------
-- Datatypes
-------------------------------------------------------------------------------
local Vector3 = {}
local V3 = { __type = "Vector3" }
local function v3(x, y, z)
	return setmetatable({ X = x or 0, Y = y or 0, Z = z or 0 }, V3)
end
V3.__index = function(v, k)
	if k == "Magnitude" then
		return math.sqrt(v.X * v.X + v.Y * v.Y + v.Z * v.Z)
	elseif k == "Unit" then
		local m = math.sqrt(v.X * v.X + v.Y * v.Y + v.Z * v.Z)
		if m == 0 then
			return v3(0 / 0, 0 / 0, 0 / 0)
		end
		return v3(v.X / m, v.Y / m, v.Z / m)
	elseif k == "x" or k == "y" or k == "z" then
		return rawget(v, string.upper(k))
	elseif Vector3[k] and type(Vector3[k]) == "function" and k ~= "new" then
		return Vector3[k]
	end
	fail(tostring(k) .. " is not a valid member of Vector3", 2)
end
V3.__newindex = function()
	fail("Vector3 is immutable", 2)
end
V3.__add = function(a, b)
	if mtype(a) ~= "Vector3" or mtype(b) ~= "Vector3" then
		fail("invalid Vector3 addition with " .. mtype(a) .. " and " .. mtype(b), 2)
	end
	return v3(a.X + b.X, a.Y + b.Y, a.Z + b.Z)
end
V3.__sub = function(a, b)
	if mtype(a) ~= "Vector3" or mtype(b) ~= "Vector3" then
		fail("invalid Vector3 subtraction with " .. mtype(a) .. " and " .. mtype(b), 2)
	end
	return v3(a.X - b.X, a.Y - b.Y, a.Z - b.Z)
end
V3.__mul = function(a, b)
	if type(a) == "number" then
		return v3(a * b.X, a * b.Y, a * b.Z)
	elseif type(b) == "number" then
		return v3(a.X * b, a.Y * b, a.Z * b)
	elseif mtype(a) == "Vector3" and mtype(b) == "Vector3" then
		return v3(a.X * b.X, a.Y * b.Y, a.Z * b.Z)
	end
	fail("invalid Vector3 multiplication", 2)
end
V3.__div = function(a, b)
	if type(b) == "number" then
		return v3(a.X / b, a.Y / b, a.Z / b)
	end
	fail("invalid Vector3 division", 2)
end
V3.__unm = function(a)
	return v3(-a.X, -a.Y, -a.Z)
end
V3.__eq = function(a, b)
	return a.X == b.X and a.Y == b.Y and a.Z == b.Z
end
V3.__tostring = function(v)
	return string.format("%g, %g, %g", v.X, v.Y, v.Z)
end
function Vector3.new(x, y, z)
	for _, c in { x, y, z } do
		if c ~= nil and type(c) ~= "number" then
			fail("Vector3.new expects numbers", 2)
		end
	end
	return v3(x, y, z)
end
function Vector3.Dot(a, b)
	return a.X * b.X + a.Y * b.Y + a.Z * b.Z
end
function Vector3.Cross(a, b)
	return v3(a.Y * b.Z - a.Z * b.Y, a.Z * b.X - a.X * b.Z, a.X * b.Y - a.Y * b.X)
end
function Vector3.Lerp(a, b, t)
	return a + (b - a) * t
end
function Vector3.Abs(a)
	return v3(math.abs(a.X), math.abs(a.Y), math.abs(a.Z))
end
function Vector3.FuzzyEq(a, b, eps)
	return (a - b).Magnitude <= (eps or 1e-5)
end
Vector3.zero = v3(0, 0, 0)
Vector3.one = v3(1, 1, 1)
Vector3.xAxis = v3(1, 0, 0)
Vector3.yAxis = v3(0, 1, 0)
Vector3.zAxis = v3(0, 0, 1)
Sim.Vector3 = Vector3

local Vector2 = {}
local V2 = { __type = "Vector2" }
local function v2(x, y)
	return setmetatable({ X = x or 0, Y = y or 0 }, V2)
end
V2.__index = function(v, k)
	if k == "Magnitude" then
		return math.sqrt(v.X * v.X + v.Y * v.Y)
	elseif k == "Unit" then
		local m = math.sqrt(v.X * v.X + v.Y * v.Y)
		return v2(v.X / m, v.Y / m)
	elseif k == "Lerp" then
		return function(a, b, t)
			return v2(a.X + (b.X - a.X) * t, a.Y + (b.Y - a.Y) * t)
		end
	elseif k == "Dot" then
		return function(a, b)
			return a.X * b.X + a.Y * b.Y
		end
	end
	fail(tostring(k) .. " is not a valid member of Vector2", 2)
end
V2.__add = function(a, b)
	return v2(a.X + b.X, a.Y + b.Y)
end
V2.__sub = function(a, b)
	return v2(a.X - b.X, a.Y - b.Y)
end
V2.__mul = function(a, b)
	if type(a) == "number" then
		return v2(b.X * a, b.Y * a)
	end
	if type(b) == "number" then
		return v2(a.X * b, a.Y * b)
	end
	return v2(a.X * b.X, a.Y * b.Y)
end
V2.__div = function(a, b)
	if type(b) == "number" then
		return v2(a.X / b, a.Y / b)
	end
	return v2(a.X / b.X, a.Y / b.Y)
end
V2.__unm = function(a)
	return v2(-a.X, -a.Y)
end
V2.__eq = function(a, b)
	return a.X == b.X and a.Y == b.Y
end
function Vector2.new(x, y)
	return v2(x, y)
end
Vector2.zero = v2(0, 0)
Sim.Vector2 = Vector2

-- CFrame: rotation matrix rows r00..r22 plus position
local CFrame = {}
local CF = { __type = "CFrame" }
local function cf(x, y, z, r00, r01, r02, r10, r11, r12, r20, r21, r22)
	if x ~= x or y ~= y or z ~= z or r00 ~= r00 or r11 ~= r11 then
		error("NaN CFrame created", 2)
	end
	return setmetatable({
		x = x, y = y, z = z,
		r00 = r00, r01 = r01, r02 = r02,
		r10 = r10, r11 = r11, r12 = r12,
		r20 = r20, r21 = r21, r22 = r22,
	}, CF)
end
local function rot(c, vx, vy, vz)
	return c.r00 * vx + c.r01 * vy + c.r02 * vz, c.r10 * vx + c.r11 * vy + c.r12 * vz, c.r20 * vx + c.r21 * vy + c.r22 * vz
end
local function inverse(c)
	-- R^T, -R^T p
	local px = -(c.r00 * c.x + c.r10 * c.y + c.r20 * c.z)
	local py = -(c.r01 * c.x + c.r11 * c.y + c.r21 * c.z)
	local pz = -(c.r02 * c.x + c.r12 * c.y + c.r22 * c.z)
	return cf(px, py, pz, c.r00, c.r10, c.r20, c.r01, c.r11, c.r21, c.r02, c.r12, c.r22)
end
local CFMethods = {}
function CFMethods.Inverse(c)
	return inverse(c)
end
function CFMethods.PointToWorldSpace(c, v)
	local x, y, z = rot(c, v.X, v.Y, v.Z)
	return v3(x + c.x, y + c.y, z + c.z)
end
function CFMethods.PointToObjectSpace(c, v)
	return CFMethods.PointToWorldSpace(inverse(c), v)
end
function CFMethods.VectorToWorldSpace(c, v)
	return v3(rot(c, v.X, v.Y, v.Z))
end
function CFMethods.VectorToObjectSpace(c, v)
	return v3(rot(inverse(c), v.X, v.Y, v.Z))
end
function CFMethods.ToWorldSpace(c, o)
	return c * o
end
function CFMethods.ToObjectSpace(c, o)
	return inverse(c) * o
end
function CFMethods.GetComponents(c)
	return c.x, c.y, c.z, c.r00, c.r01, c.r02, c.r10, c.r11, c.r12, c.r20, c.r21, c.r22
end
function CFMethods.Lerp(a, b, t)
	local x, y, z = a.x + (b.x - a.x) * t, a.y + (b.y - a.y) * t, a.z + (b.z - a.z) * t
	if a.r00 == b.r00 and a.r01 == b.r01 and a.r02 == b.r02 and a.r10 == b.r10 and a.r11 == b.r11 and a.r12 == b.r12 then
		return cf(x, y, z, b.r00, b.r01, b.r02, b.r10, b.r11, b.r12, b.r20, b.r21, b.r22)
	end
	-- Drehung: Spalten linear mischen und wieder orthonormieren (naeherungsweise wie Roblox)
	local function mix(p, q)
		return p + (q - p) * t
	end
	local x0, x1, x2 = mix(a.r00, b.r00), mix(a.r10, b.r10), mix(a.r20, b.r20)
	local y0, y1, y2 = mix(a.r01, b.r01), mix(a.r11, b.r11), mix(a.r21, b.r21)
	local xm = math.sqrt(x0 * x0 + x1 * x1 + x2 * x2)
	if xm < 1e-6 then
		return cf(x, y, z, b.r00, b.r01, b.r02, b.r10, b.r11, b.r12, b.r20, b.r21, b.r22)
	end
	x0, x1, x2 = x0 / xm, x1 / xm, x2 / xm
	local d = x0 * y0 + x1 * y1 + x2 * y2
	y0, y1, y2 = y0 - x0 * d, y1 - x1 * d, y2 - x2 * d
	local ym = math.sqrt(y0 * y0 + y1 * y1 + y2 * y2)
	if ym < 1e-6 then
		return cf(x, y, z, b.r00, b.r01, b.r02, b.r10, b.r11, b.r12, b.r20, b.r21, b.r22)
	end
	y0, y1, y2 = y0 / ym, y1 / ym, y2 / ym
	local z0, z1, z2 = x1 * y2 - x2 * y1, x2 * y0 - x0 * y2, x0 * y1 - x1 * y0
	return cf(x, y, z, x0, y0, z0, x1, y1, z1, x2, y2, z2)
end
function CFMethods.ToEulerAnglesYXZ(c)
	local ry = math.atan2(c.r02, c.r22)
	return math.asin(-c.r12), ry, math.atan2(c.r10, c.r11)
end
CF.__index = function(c, k)
	if k == "Position" or k == "p" then
		return v3(c.x, c.y, c.z)
	elseif k == "X" then
		return c.x
	elseif k == "Y" then
		return c.y
	elseif k == "Z" then
		return c.z
	elseif k == "LookVector" then
		return v3(-c.r02, -c.r12, -c.r22)
	elseif k == "RightVector" then
		return v3(c.r00, c.r10, c.r20)
	elseif k == "UpVector" then
		return v3(c.r01, c.r11, c.r21)
	elseif k == "Rotation" then
		return cf(0, 0, 0, c.r00, c.r01, c.r02, c.r10, c.r11, c.r12, c.r20, c.r21, c.r22)
	elseif CFMethods[k] then
		return CFMethods[k]
	end
	fail(tostring(k) .. " is not a valid member of CFrame", 2)
end
CF.__newindex = function()
	fail("CFrame is immutable", 2)
end
local function ortho(c)
	-- Gram-Schmidt wie Roblox (haelt Rotationen orthonormal)
	local x = v3(c.r00, c.r10, c.r20)
	local y = v3(c.r01, c.r11, c.r21)
	local xm = x.Magnitude
	x = v3(x.X / xm, x.Y / xm, x.Z / xm)
	local d = x.X * y.X + x.Y * y.Y + x.Z * y.Z
	y = v3(y.X - x.X * d, y.Y - x.Y * d, y.Z - x.Z * d)
	local ym = y.Magnitude
	y = v3(y.X / ym, y.Y / ym, y.Z / ym)
	local z = v3(x.Y * y.Z - x.Z * y.Y, x.Z * y.X - x.X * y.Z, x.X * y.Y - x.Y * y.X)
	return cf(c.x, c.y, c.z, x.X, y.X, z.X, x.Y, y.Y, z.Y, x.Z, y.Z, z.Z)
end
CF.__mul = function(a, b)
	if mtype(b) == "CFrame" then
		local x, y, z = rot(a, b.x, b.y, b.z)
		local function col(c1, c2, c3)
			return rot(a, c1, c2, c3)
		end
		local a00, a10, a20 = col(b.r00, b.r10, b.r20)
		local a01, a11, a21 = col(b.r01, b.r11, b.r21)
		local a02, a12, a22 = col(b.r02, b.r12, b.r22)
		return ortho(cf(x + a.x, y + a.y, z + a.z, a00, a01, a02, a10, a11, a12, a20, a21, a22))
	elseif mtype(b) == "Vector3" then
		return CFMethods.PointToWorldSpace(a, b)
	end
	fail("invalid CFrame multiplication with " .. mtype(b), 2)
end
CF.__add = function(a, b)
	if mtype(b) ~= "Vector3" then
		fail("CFrame + expects Vector3", 2)
	end
	return cf(a.x + b.X, a.y + b.Y, a.z + b.Z, a.r00, a.r01, a.r02, a.r10, a.r11, a.r12, a.r20, a.r21, a.r22)
end
CF.__sub = function(a, b)
	if mtype(b) ~= "Vector3" then
		fail("CFrame - expects Vector3", 2)
	end
	return cf(a.x - b.X, a.y - b.Y, a.z - b.Z, a.r00, a.r01, a.r02, a.r10, a.r11, a.r12, a.r20, a.r21, a.r22)
end
CF.__tostring = function(c)
	return string.format("CFrame(%g, %g, %g)", c.x, c.y, c.z)
end
local function lookAtRaw(at, target, up)
	up = up or v3(0, 1, 0)
	local look = (target - at)
	if look.Magnitude < 1e-9 then
		return cf(at.X, at.Y, at.Z, 1, 0, 0, 0, 1, 0, 0, 0, 1)
	end
	look = look.Unit
	local zAxis = -look
	local xAxis = Vector3.Cross(up, zAxis)
	if xAxis.Magnitude < 1e-6 then
		xAxis = v3(1, 0, 0)
	else
		xAxis = xAxis.Unit
	end
	local yAxis = Vector3.Cross(zAxis, xAxis)
	return cf(at.X, at.Y, at.Z, xAxis.X, yAxis.X, zAxis.X, xAxis.Y, yAxis.Y, zAxis.Y, xAxis.Z, yAxis.Z, zAxis.Z)
end
function CFrame.new(a, b, c, ...)
	if a == nil then
		return cf(0, 0, 0, 1, 0, 0, 0, 1, 0, 0, 0, 1)
	elseif mtype(a) == "Vector3" and b == nil then
		return cf(a.X, a.Y, a.Z, 1, 0, 0, 0, 1, 0, 0, 0, 1)
	elseif mtype(a) == "Vector3" and mtype(b) == "Vector3" then
		return lookAtRaw(a, b)
	elseif type(a) == "number" and select("#", ...) == 0 then
		assert(type(b) == "number" and type(c) == "number", "CFrame.new expects 3 numbers")
		return cf(a, b, c, 1, 0, 0, 0, 1, 0, 0, 0, 1)
	elseif type(a) == "number" and select("#", ...) == 9 then
		return cf(a, b, c, ...)
	end
	fail("invalid arguments to CFrame.new", 2)
end
function CFrame.Angles(rx, ry, rz)
	local cx, sx = math.cos(rx), math.sin(rx)
	local cy, sy = math.cos(ry), math.sin(ry)
	local cz, sz = math.cos(rz), math.sin(rz)
	local X = cf(0, 0, 0, 1, 0, 0, 0, cx, -sx, 0, sx, cx)
	local Y = cf(0, 0, 0, cy, 0, sy, 0, 1, 0, -sy, 0, cy)
	local Z = cf(0, 0, 0, cz, -sz, 0, sz, cz, 0, 0, 0, 1)
	return X * Y * Z
end
CFrame.fromEulerAnglesXYZ = CFrame.Angles
function CFrame.lookAt(at, target, up)
	return lookAtRaw(at, target, up)
end
function CFrame.fromAxisAngle(axis, angle)
	axis = axis.Unit
	local c, s, t = math.cos(angle), math.sin(angle), 1 - math.cos(angle)
	local x, y, z = axis.X, axis.Y, axis.Z
	return cf(0, 0, 0, t * x * x + c, t * x * y - s * z, t * x * z + s * y, t * x * y + s * z, t * y * y + c, t * y * z - s * x, t * x * z - s * y, t * y * z + s * x, t * z * z + c)
end
CFrame.identity = cf(0, 0, 0, 1, 0, 0, 0, 1, 0, 0, 0, 1)
Sim.CFrame = CFrame

local function simpleType(typeName, fields)
	local mt = { __type = typeName }
	mt.__index = function(v, k)
		fail(tostring(k) .. " is not a valid member of " .. typeName, 2)
	end
	mt.__eq = function(a, b)
		for _, f in fields do
			if rawget(a, f) ~= rawget(b, f) then
				return false
			end
		end
		return true
	end
	return mt
end

local Color3 = {}
local C3 = simpleType("Color3", { "R", "G", "B" })
C3.__index = function(c, k)
	if k == "Lerp" then
		return function(a, b, t)
			return setmetatable({ R = a.R + (b.R - a.R) * t, G = a.G + (b.G - a.G) * t, B = a.B + (b.B - a.B) * t }, C3)
		end
	elseif k == "ToHSV" then
		return function()
			return 0, 0, 0
		end
	end
	fail(tostring(k) .. " is not a valid member of Color3", 2)
end
function Color3.new(r, g, b)
	return setmetatable({ R = r or 0, G = g or 0, B = b or 0 }, C3)
end
function Color3.fromRGB(r, g, b)
	for _, c in { r, g, b } do
		if type(c) ~= "number" then
			fail("Color3.fromRGB expects numbers", 2)
		end
	end
	return setmetatable({ R = r / 255, G = g / 255, B = b / 255 }, C3)
end
function Color3.fromHSV(h, s, v)
	return Color3.new(v, v, v)
end
Sim.Color3 = Color3

local UDim = {}
local UD = simpleType("UDim", { "Scale", "Offset" })
function UDim.new(s, o)
	return setmetatable({ Scale = s or 0, Offset = o or 0 }, UD)
end
local UDim2 = {}
local UD2 = simpleType("UDim2", { "X", "Y" })
function UDim2.new(xs, xo, ys, yo)
	if mtype(xs) == "UDim" then
		return setmetatable({ X = xs, Y = xo }, UD2)
	end
	for _, c in { xs, xo, ys, yo } do
		if c ~= nil and type(c) ~= "number" then
			fail("UDim2.new expects numbers", 2)
		end
	end
	return setmetatable({ X = UDim.new(xs, xo), Y = UDim.new(ys, yo) }, UD2)
end
UD2.__add = function(a, b)
	return UDim2.new(a.X.Scale + b.X.Scale, a.X.Offset + b.X.Offset, a.Y.Scale + b.Y.Scale, a.Y.Offset + b.Y.Offset)
end
UD2.__sub = function(a, b)
	return UDim2.new(a.X.Scale - b.X.Scale, a.X.Offset - b.X.Offset, a.Y.Scale - b.Y.Scale, a.Y.Offset - b.Y.Offset)
end
UD2.__eq = function(a, b)
	return a.X == b.X and a.Y == b.Y
end
UD2.__index = function(v, k)
	if k == "Lerp" then
		return function(a, b, t)
			local function m(p, q)
				return p + (q - p) * t
			end
			return UDim2.new(m(a.X.Scale, b.X.Scale), m(a.X.Offset, b.X.Offset), m(a.Y.Scale, b.Y.Scale), m(a.Y.Offset, b.Y.Offset))
		end
	elseif k == "Width" then
		return rawget(v, "X")
	elseif k == "Height" then
		return rawget(v, "Y")
	end
	fail(tostring(k) .. " is not a valid member of UDim2", 2)
end
function UDim2.fromScale(x, y)
	return UDim2.new(x, 0, y, 0)
end
function UDim2.fromOffset(x, y)
	return UDim2.new(0, x, 0, y)
end
Sim.UDim, Sim.UDim2 = UDim, UDim2

local function makeSimpleCtor(typeName, fields)
	local mt = simpleType(typeName, fields)
	return mt
end
local NumberRange = {}
local NR = makeSimpleCtor("NumberRange", { "Min", "Max" })
function NumberRange.new(a, b)
	assert(type(a) == "number", "NumberRange.new expects number")
	return setmetatable({ Min = a, Max = b or a }, NR)
end
local NumberSequenceKeypoint = {}
local NSK = makeSimpleCtor("NumberSequenceKeypoint", { "Time", "Value" })
function NumberSequenceKeypoint.new(t, v)
	assert(type(t) == "number" and type(v) == "number", "NumberSequenceKeypoint expects numbers")
	return setmetatable({ Time = t, Value = v }, NSK)
end
local NumberSequence = {}
local NS = makeSimpleCtor("NumberSequence", { "Keypoints" })
function NumberSequence.new(a, b)
	if type(a) == "number" then
		return setmetatable({ Keypoints = { NumberSequenceKeypoint.new(0, a), NumberSequenceKeypoint.new(1, b or a) } }, NS)
	end
	assert(type(a) == "table" and #a >= 2, "NumberSequence needs >= 2 keypoints")
	assert(a[1].Time == 0 and a[#a].Time == 1, "NumberSequence must start at 0 and end at 1")
	return setmetatable({ Keypoints = a }, NS)
end
local ColorSequence = {}
local CS = makeSimpleCtor("ColorSequence", { "Keypoints" })
function ColorSequence.new(a, b)
	assert(mtype(a) == "Color3" or type(a) == "table", "ColorSequence.new expects Color3")
	if b ~= nil then
		assert(mtype(b) == "Color3", "ColorSequence second arg Color3")
	end
	return setmetatable({ Keypoints = { a, b or a } }, CS)
end
local TweenInfo = {}
local TI = makeSimpleCtor("TweenInfo", { "Time" })
function TweenInfo.new(time, style, direction, repeats, reverses, delay)
	if style ~= nil and mtype(style) ~= "EnumItem" then
		fail("TweenInfo style must be EnumItem", 2)
	end
	if direction ~= nil and mtype(direction) ~= "EnumItem" then
		fail("TweenInfo direction must be EnumItem", 2)
	end
	return setmetatable({ Time = time or 1, EasingStyle = style, EasingDirection = direction }, TI)
end
Sim.NumberRange, Sim.NumberSequence, Sim.NumberSequenceKeypoint, Sim.ColorSequence, Sim.TweenInfo = NumberRange, NumberSequence, NumberSequenceKeypoint, ColorSequence, TweenInfo

local Random = {}
local RandomMT = { __type = "Random" }
RandomMT.__index = RandomMT
function Random.new(seed)
	local r = setmetatable({ state = (seed or 12345) % 2147483647 }, RandomMT)
	if r.state <= 0 then
		r.state += 2147483646
	end
	return r
end
function RandomMT:_next()
	self.state = (self.state * 48271) % 2147483647
	return self.state / 2147483647
end
function RandomMT:NextNumber(a, b)
	a, b = a or 0, b or 1
	return a + (b - a) * self:_next()
end
function RandomMT:NextInteger(a, b)
	assert(type(a) == "number" and type(b) == "number" and a <= b, "NextInteger range")
	return a + math.floor(self:_next() * (b - a + 1))
end
Sim.Random = Random

-------------------------------------------------------------------------------
-- Enums
-------------------------------------------------------------------------------
local EnumItemMT = { __type = "EnumItem" }
EnumItemMT.__index = function(e, k)
	if k == "IsA" then
		return function(self, name)
			return self.EnumType.Name == name
		end
	end
	fail(tostring(k) .. " is not a valid member of EnumItem", 2)
end
EnumItemMT.__tostring = function(e)
	return "Enum." .. rawget(e, "EnumType").Name .. "." .. rawget(e, "Name")
end
local EnumMT = { __type = "Enum" }
EnumMT.__index = function(enum, k)
	local items = rawget(enum, "_items")
	if items[k] then
		return items[k]
	end
	if k == "GetEnumItems" then
		return function()
			local list = {}
			for _, item in items do
				table.insert(list, item)
			end
			return list
		end
	elseif k == "FromName" then
		return function(_, name)
			return items[name]
		end
	end
	fail(tostring(k) .. " is not a valid EnumItem of Enum." .. rawget(enum, "Name"), 2)
end
local EnumRoot = {}
for name, list in API.Enums do
	local enum = setmetatable({ Name = name, _items = {} }, EnumMT)
	for i, itemName in list do
		enum._items[itemName] = setmetatable({ Name = itemName, Value = i - 1, EnumType = enum }, EnumItemMT)
	end
	EnumRoot[name] = enum
end
local Enum = setmetatable({}, {
	__index = function(_, k)
		if EnumRoot[k] then
			return EnumRoot[k]
		end
		fail(tostring(k) .. " is not a valid member of Enum", 2)
	end,
})
Sim.Enum = Enum

-------------------------------------------------------------------------------
-- Instances
-------------------------------------------------------------------------------
local Classes = API.Classes
local creatable = {}
for _, name in API.Creatable do
	creatable[name] = true
end
local propCache = {}
local function findProp(className, prop)
	local key = className .. "." .. prop
	local cached = propCache[key]
	if cached ~= nil then
		return cached or nil
	end
	local c = className
	while c do
		local info = Classes[c]
		if not info then
			break
		end
		if info.props[prop] then
			propCache[key] = info.props[prop]
			return info.props[prop]
		end
		c = info.super
	end
	propCache[key] = false
	return nil
end
local function hasMethod(className, method)
	local c = className
	while c do
		local info = Classes[c]
		if not info then
			return false
		end
		if info.methods[method] then
			return true
		end
		c = info.super
	end
	return false
end
local function isA(className, target)
	local c = className
	while c do
		if c == target then
			return true
		end
		local info = Classes[c]
		c = info and info.super
	end
	return false
end
Sim.isA = isA

local data = setmetatable({}, { __mode = "k" }) -- [inst] = internal
local InstanceMT = { __type = "Instance" }
local Impl = {} -- [className] = { method = fn }
local Instance = {}
Sim.allInstances = setmetatable({}, { __mode = "k" })
Sim.tagged = {} -- [tag] = { [inst] = true }
Sim.tagAdded = {}
Sim.tagRemoved = {}

local function tagSignal(tbl, tag)
	tbl[tag] = tbl[tag] or Signal.new("tag:" .. tag)
	return tbl[tag]
end

local DEFAULTS = {
	Name = nil, Anchored = false, CanCollide = true, CanQuery = true, CanTouch = true, CastShadow = true,
	Transparency = 0, Reflectance = 0, Visible = true, Enabled = true, Archivable = true, Massless = false,
	Size = function(i)
		if isA(i.ClassName, "BasePart") then
			return v3(4, 1, 2)
		elseif isA(i.ClassName, "GuiObject") then
			return UDim2.new(0, 100, 0, 100)
		end
		return nil
	end,
	CFrame = function()
		return CFrame.identity
	end,
	WorldPivot = function()
		return CFrame.identity
	end,
	Color = function()
		return Color3.fromRGB(163, 162, 165)
	end,
	WalkSpeed = 16, HipHeight = 2, Health = 100, MaxHealth = 100,
	Value = function(i)
		if i.ClassName == "NumberValue" or i.ClassName == "IntValue" then
			return 0
		end
		return nil
	end,
	ViewportSize = function()
		return v2(1194, 834)
	end,
	HoldDuration = 0, MaxActivationDistance = 10,
	ZIndex = 1, -- Roblox-Standard fuer GuiObjects
	ClockTime = 14,
	Text = "",
	CollisionGroup = "Default",
	JobId = "",
	CharacterAutoLoads = true,
	UserId = 0,
}

local function defaultFor(inst, prop, typeName)
	local d = DEFAULTS[prop]
	if type(d) == "function" then
		return d(inst)
	elseif d ~= nil then
		return d
	end
	if typeName == "number" then
		return 0
	elseif typeName == "boolean" then
		return false
	elseif typeName == "string" then
		return ""
	elseif typeName == "Vector3" then
		return v3(0, 0, 0)
	elseif typeName == "CFrame" then
		return CFrame.identity
	elseif typeName == "UDim2" then
		return UDim2.new(0, 0, 0, 0)
	elseif typeName == "UDim" then
		return UDim.new(0, 0)
	elseif typeName == "Vector2" then
		return v2(0, 0)
	end
	return nil
end

local function checkValue(inst, prop, typeName, value)
	if typeName == nil then
		return
	end
	local optional = string.sub(typeName, -1) == "?"
	local t = optional and string.sub(typeName, 1, -2) or typeName
	if value == nil then
		if optional or Classes[t] or t == "Instance" then
			return
		end
		fail(string.format("Cannot set %s.%s to nil (expected %s)", inst.ClassName, prop, t), 4)
	end
	local vt = mtype(value)
	local function bad()
		fail(string.format("Invalid value for %s.%s: expected %s, got %s", inst.ClassName, prop, t, vt), 4)
	end
	if t == "number" then
		if vt ~= "number" then
			bad()
		end
		if value ~= value then
			fail(string.format("NaN assigned to %s.%s", inst.ClassName, prop), 4)
		end
	elseif t == "boolean" or t == "string" then
		if vt ~= t then
			bad()
		end
	elseif t == "Vector3" or t == "CFrame" or t == "Color3" or t == "UDim2" or t == "UDim" or t == "Vector2" or t == "NumberRange" or t == "NumberSequence" or t == "ColorSequence" then
		if vt ~= t then
			bad()
		end
		if vt == "Vector3" and (value.X ~= value.X or value.Y ~= value.Y or value.Z ~= value.Z) then
			fail(string.format("NaN Vector3 assigned to %s.%s", inst.ClassName, prop), 4)
		end
		if vt == "CFrame" and (value.x ~= value.x or value.y ~= value.y or value.z ~= value.z or value.r00 ~= value.r00) then
			fail(string.format("NaN CFrame assigned to %s.%s", inst.ClassName, prop), 4)
		end
	elseif string.sub(t, 1, 4) == "Enum" and EnumRoot[string.sub(t, 5)] then
		local enumName = string.sub(t, 5)
		if vt == "EnumItem" then
			if rawget(value, "EnumType").Name ~= enumName then
				fail(string.format("Wrong enum for %s.%s: expected Enum.%s, got %s", inst.ClassName, prop, enumName, tostring(value)), 4)
			end
		elseif vt == "string" then
			if not rawget(EnumRoot[enumName], "_items")[value] then
				bad()
			end
		elseif vt ~= "number" then
			bad()
		end
	elseif Classes[t] and isA(t, "Instance") then
		if vt ~= "Instance" or not isA(value.ClassName, t) then
			bad()
		end
	end
end

local function new(className)
	local inst = setmetatable({}, InstanceMT)
	data[inst] = {
		class = className,
		props = {},
		children = {},
		attributes = {},
		tags = {},
		signals = {},
		propSignals = {},
		attrSignals = {},
	}
	data[inst].props.Name = className
	Sim.allInstances[inst] = true
	return inst
end
Sim.rawNew = new

local function getSignal(inst, name)
	local d = data[inst]
	local s = d.signals[name]
	if not s then
		s = Signal.new(name)
		d.signals[name] = s
	end
	return s
end

local function isDescendantOf(inst, ancestor)
	local p = data[inst].props.Parent
	while p do
		if p == ancestor then
			return true
		end
		p = data[p].props.Parent
	end
	return false
end

local function firePropChanged(inst, prop)
	local d = data[inst]
	local s = d.propSignals[prop]
	if s then
		s:Fire()
	end
	if d.signals.Changed then
		d.signals.Changed:Fire(prop)
	end
end

local function setParent(inst, parent)
	local d = data[inst]
	if d.destroyed then
		fail("The Parent property of " .. tostring(d.props.Name) .. " is locked, current parent: NULL, new parent " .. (parent and parent.Name or "NULL"), 3)
	end
	if parent == inst or (parent and isDescendantOf(parent, inst)) then
		fail("Attempt to set parent of " .. d.props.Name .. " to a descendant/self", 3)
	end
	if parent ~= nil and mtype(parent) ~= "Instance" then
		fail("Parent must be an Instance", 3)
	end
	local old = d.props.Parent
	if old == parent then
		return
	end
	if old then
		local siblings = data[old].children
		for i, c in siblings do
			if c == inst then
				table.remove(siblings, i)
				break
			end
		end
		local od = data[old]
		if od.signals.ChildRemoved then
			od.signals.ChildRemoved:Fire(inst)
		end
	end
	d.props.Parent = parent
	if parent then
		table.insert(data[parent].children, inst)
		local pd = data[parent]
		if pd.signals.ChildAdded then
			pd.signals.ChildAdded:Fire(inst)
		end
		-- DescendantAdded fuer alle Vorfahren
		local function fireDesc(target)
			local a = parent
			while a do
				local ad = data[a]
				if ad.signals.DescendantAdded then
					ad.signals.DescendantAdded:Fire(target)
				end
				a = ad.props.Parent
			end
		end
		fireDesc(inst)
		local function walk(x)
			for _, c in data[x].children do
				fireDesc(c)
				walk(c)
			end
		end
		walk(inst)
		-- Wartende WaitForChild
		if pd.waiters then
			for i = #pd.waiters, 1, -1 do
				local w = pd.waiters[i]
				if w.name == d.props.Name then
					table.remove(pd.waiters, i)
					schedule(Sim.now, w.co, table.pack(inst))
				end
			end
		end
	end
	firePropChanged(inst, "Parent")
	if d.signals.AncestryChanged then
		d.signals.AncestryChanged:Fire(inst, parent)
	end
end

InstanceMT.__index = function(inst, key)
	local d = data[inst]
	if not d then
		fail("invalid instance", 2)
	end
	if key == "ClassName" then
		return d.class
	elseif key == "Parent" or key == "Name" then
		return d.props[key]
	end
	-- implemented methods
	local c = d.class
	while c do
		local impl = Impl[c]
		if impl and impl[key] then
			return impl[key]
		end
		local info = Classes[c]
		c = info and info.super
	end
	local typeName = findProp(d.class, key)
	if typeName then
		if string.find(typeName, "^RBXScriptSignal") then
			return getSignal(inst, key)
		end
		local v = d.props[key]
		if v == nil and not d.propsSet[key] then
			return defaultFor(inst, key, typeName)
		end
		return v
	end
	if hasMethod(d.class, key) then
		local id = d.class .. ":" .. key
		if not Sim.unimplemented[id] then
			Sim.unimplemented[id] = true
			print("[SIM] unimplemented method " .. id)
		end
		return function()
			return nil
		end
	end
	for _, child in d.children do
		if data[child].props.Name == key then
			return child
		end
	end
	fail(tostring(key) .. " is not a valid member of " .. d.class .. ' "' .. tostring(d.props.Name) .. '"', 2)
end

InstanceMT.__newindex = function(inst, key, value)
	local d = data[inst]
	if key == "Parent" then
		setParent(inst, value)
		return
	elseif key == "Name" then
		if type(value) ~= "string" then
			fail("Name must be a string", 2)
		end
		d.props.Name = value
		firePropChanged(inst, "Name")
		return
	elseif key == "ClassName" then
		fail("ClassName is read-only", 2)
	end
	local typeName = findProp(d.class, key)
	if not typeName then
		fail(tostring(key) .. " is not a valid member of " .. d.class .. ' "' .. tostring(d.props.Name) .. '"', 2)
	end
	if string.find(typeName, "^RBXScriptSignal") then
		fail("Cannot assign to event " .. key, 2)
	end
	checkValue(inst, key, typeName, value)
	local setter = Impl.__setters[key]
	if setter and (key ~= "Position" and key ~= "CFrame" or isA(d.class, "BasePart")) then
		setter(inst, d, value)
	else
		d.props[key] = value
	end
	d.propsSet[key] = true
	firePropChanged(inst, key)
end

InstanceMT.__tostring = function(inst)
	return data[inst].props.Name
end

-- propsSet initialisieren
local rawNewInner = new
new = function(className)
	local inst = rawNewInner(className)
	data[inst].propsSet = {}
	return inst
end
Sim.rawNew = new

Impl.__setters = {}
-- Position <-> CFrame
Impl.__setters.Position = function(inst, d, value)
	local c = d.props.CFrame or CFrame.identity
	d.props.CFrame = cf(value.X, value.Y, value.Z, c.r00, c.r01, c.r02, c.r10, c.r11, c.r12, c.r20, c.r21, c.r22)
	d.propsSet.CFrame = true
end

-- Instance-Basismethoden
Impl.Instance = {}
local I = Impl.Instance
function I.IsA(inst, name)
	return isA(inst.ClassName, name)
end
function I.GetChildren(inst)
	return table.clone(data[inst].children)
end
function I.GetDescendants(inst)
	local out = {}
	local function walk(x)
		for _, c in data[x].children do
			table.insert(out, c)
			walk(c)
		end
	end
	walk(inst)
	return out
end
function I.FindFirstChild(inst, name, recursive)
	if type(name) ~= "string" then
		fail("FindFirstChild expects a string", 2)
	end
	for _, c in data[inst].children do
		if data[c].props.Name == name then
			return c
		end
	end
	if recursive then
		for _, c in data[inst].children do
			local found = I.FindFirstChild(c, name, true)
			if found then
				return found
			end
		end
	end
	return nil
end
function I.FindFirstChildOfClass(inst, className)
	for _, c in data[inst].children do
		if data[c].class == className then
			return c
		end
	end
	return nil
end
function I.FindFirstChildWhichIsA(inst, className)
	for _, c in data[inst].children do
		if isA(data[c].class, className) then
			return c
		end
	end
	return nil
end
function I.FindFirstAncestorOfClass(inst, className)
	local p = data[inst].props.Parent
	while p do
		if data[p].class == className then
			return p
		end
		p = data[p].props.Parent
	end
	return nil
end
function I.FindFirstAncestor(inst, name)
	local p = data[inst].props.Parent
	while p do
		if data[p].props.Name == name then
			return p
		end
		p = data[p].props.Parent
	end
	return nil
end
function I.FindFirstAncestorWhichIsA(inst, className)
	local p = data[inst].props.Parent
	while p do
		if isA(data[p].class, className) then
			return p
		end
		p = data[p].props.Parent
	end
	return nil
end
function I.IsDescendantOf(inst, ancestor)
	return isDescendantOf(inst, ancestor)
end
function I.WaitForChild(inst, name, timeout)
	local found = I.FindFirstChild(inst, name)
	if found then
		return found
	end
	local co = coroutine.running()
	local d = data[inst]
	d.waiters = d.waiters or {}
	local entry = { name = name, co = co }
	table.insert(d.waiters, entry)
	local limit = timeout or 30
	task.delay(limit, function()
		for i, w in d.waiters do
			if w == entry then
				table.remove(d.waiters, i)
				if timeout == nil then
					table.insert(Sim.errors, "WaitForChild timed out (infinite yield): " .. tostring(d.props.Name) .. "." .. name)
					print("[SIM] Infinite yield possible on " .. tostring(d.props.Name) .. ":WaitForChild(" .. name .. ")")
				end
				resume(co, nil)
				return
			end
		end
	end)
	return coroutine.yield()
end
function I.Destroy(inst)
	local d = data[inst]
	if d.destroyed then
		return
	end
	if d.signals.Destroying then
		d.signals.Destroying:Fire()
	end
	for _, c in table.clone(d.children) do
		I.Destroy(c)
	end
	if d.props.Parent then
		setParent(inst, nil)
	end
	for tag in d.tags do
		I.RemoveTag(inst, tag)
	end
	d.destroyed = true
	for _, s in d.signals do
		s.handlers = {}
	end
end
function I.ClearAllChildren(inst)
	for _, c in table.clone(data[inst].children) do
		I.Destroy(c)
	end
end
function I.Clone(inst)
	local d = data[inst]
	local copy = new(d.class)
	local cd = data[copy]
	for k, v in d.props do
		if k ~= "Parent" then
			cd.props[k] = v
		end
	end
	for k, v in d.propsSet do
		cd.propsSet[k] = v
	end
	for k, v in d.attributes do
		cd.attributes[k] = v
	end
	for tag in d.tags do
		I.AddTag(copy, tag)
	end
	local map = { [inst] = copy }
	for _, c in d.children do
		local cc = I.Clone(c)
		map[c] = cc
		setParent(cc, copy)
	end
	-- Referenzen innerhalb des Klons umbiegen (PrimaryPart, Welds)
	local function remap(x)
		local xd = data[x]
		for k, v in xd.props do
			if k ~= "Parent" and mtype(v) == "Instance" then
				local origin = nil
				for o, n in map do
					if o == v then
						origin = n
					end
				end
				if origin then
					xd.props[k] = origin
				end
			end
		end
		for _, c in xd.children do
			remap(c)
		end
	end
	local function collect(o, n)
		map[o] = n
		local oc, nc = data[o].children, data[n].children
		for i = 1, #oc do
			collect(oc[i], nc[i])
		end
	end
	collect(inst, copy)
	remap(copy)
	return copy
end
function I.GetAttribute(inst, name)
	return data[inst].attributes[name]
end
function I.GetAttributes(inst)
	return table.clone(data[inst].attributes)
end
function I.SetAttribute(inst, name, value)
	if type(name) ~= "string" then
		fail("Attribute name must be a string", 2)
	end
	local t = mtype(value)
	local allowed = { ["nil"] = true, string = true, number = true, boolean = true, Vector3 = true, Vector2 = true, Color3 = true, CFrame = true, UDim2 = true, UDim = true, NumberRange = true, NumberSequence = true, ColorSequence = true, EnumItem = true }
	if not allowed[t] then
		fail("SetAttribute: unsupported type " .. t .. " for attribute " .. name, 2)
	end
	local d = data[inst]
	if d.attributes[name] == value then
		return
	end
	d.attributes[name] = value
	local s = d.attrSignals[name]
	if s then
		s:Fire()
	end
	if d.signals.AttributeChanged then
		d.signals.AttributeChanged:Fire(name)
	end
end
function I.GetAttributeChangedSignal(inst, name)
	local d = data[inst]
	d.attrSignals[name] = d.attrSignals[name] or Signal.new("attr:" .. name)
	return d.attrSignals[name]
end
function I.GetPropertyChangedSignal(inst, prop)
	if not findProp(inst.ClassName, prop) and prop ~= "Parent" and prop ~= "Name" then
		fail(prop .. " is not a valid property name of " .. inst.ClassName, 2)
	end
	local d = data[inst]
	d.propSignals[prop] = d.propSignals[prop] or Signal.new("prop:" .. prop)
	return d.propSignals[prop]
end
function I.AddTag(inst, tag)
	local d = data[inst]
	if d.tags[tag] then
		return
	end
	d.tags[tag] = true
	Sim.tagged[tag] = Sim.tagged[tag] or {}
	Sim.tagged[tag][inst] = true
	tagSignal(Sim.tagAdded, tag):Fire(inst)
end
function I.RemoveTag(inst, tag)
	local d = data[inst]
	if not d.tags[tag] then
		return
	end
	d.tags[tag] = nil
	if Sim.tagged[tag] then
		Sim.tagged[tag][inst] = nil
	end
	tagSignal(Sim.tagRemoved, tag):Fire(inst)
end
function I.HasTag(inst, tag)
	return data[inst].tags[tag] == true
end
function I.GetTags(inst)
	local out = {}
	for t in data[inst].tags do
		table.insert(out, t)
	end
	return out
end
function I.GetFullName(inst)
	local names = {}
	local x = inst
	while x do
		table.insert(names, 1, data[x].props.Name)
		x = data[x].props.Parent
	end
	return table.concat(names, ".")
end

-- PVInstance / Model / BasePart
local function partsOf(inst)
	local list = {}
	if isA(inst.ClassName, "BasePart") then
		table.insert(list, inst)
	end
	for _, x in I.GetDescendants(inst) do
		if isA(data[x].class, "BasePart") then
			table.insert(list, x)
		end
	end
	return list
end
Impl.PVInstance = {}
function Impl.PVInstance.GetPivot(inst)
	local d = data[inst]
	if isA(d.class, "BasePart") then
		return d.props.CFrame or CFrame.identity
	end
	local primary = d.props.PrimaryPart
	if primary and data[primary] and not data[primary].destroyed then
		local offset = data[primary].props.PivotOffset or CFrame.identity
		return (data[primary].props.CFrame or CFrame.identity) * offset
	end
	return d.props.WorldPivot or CFrame.identity
end
function Impl.PVInstance.PivotTo(inst, target)
	if mtype(target) ~= "CFrame" then
		fail("PivotTo expects a CFrame", 2)
	end
	if target.x ~= target.x or target.r00 ~= target.r00 then
		fail("PivotTo with NaN CFrame", 2)
	end
	local current = Impl.PVInstance.GetPivot(inst)
	local okd, delta = pcall(function() return target * current:Inverse() end)
	if not okd then
		print("PivotTo debug", inst:GetFullName(), "target", target.x, target.y, target.z, target.r00, "current", current.x, current.y, current.z, current.r00, current.r11, current.r22)
		error(delta, 2)
	end
	for _, p in partsOf(inst) do
		local pd = data[p]
		pd.props.CFrame = delta * (pd.props.CFrame or CFrame.identity)
		pd.propsSet.CFrame = true
	end
	local d = data[inst]
	if not isA(d.class, "BasePart") and not d.props.PrimaryPart then
		d.props.WorldPivot = target
		d.propsSet.WorldPivot = true
	end
end
Impl.Model = {}
function Impl.Model.GetScale(inst)
	return data[inst].scale or 1
end
function Impl.Model.ScaleTo(inst, newScale)
	if type(newScale) ~= "number" or newScale <= 0 then
		fail("ScaleTo expects a positive number", 2)
	end
	local d = data[inst]
	local factor = newScale / (d.scale or 1)
	d.scale = newScale
	local pivot = Impl.PVInstance.GetPivot(inst)
	for _, p in partsOf(inst) do
		local pd = data[p]
		local cf = pd.props.CFrame or CFrame.identity
		local rel = pivot:ToObjectSpace(cf)
		local pos = rel.Position * factor
		pd.props.CFrame = pivot * (CFrame.new(pos.X, pos.Y, pos.Z) * rel.Rotation)
		pd.props.Size = (pd.props.Size or Vector3.new(4, 1, 2)) * factor
		pd.propsSet.CFrame = true
		pd.propsSet.Size = true
	end
end
-- Ausrichtung = Pivot des Modells, Box umschliesst alle Teile
function Impl.Model.GetBoundingBox(inst)
	local parts = partsOf(inst)
	local rotation = Impl.PVInstance.GetPivot(inst).Rotation
	if #parts == 0 then
		return rotation, Vector3.new(0, 0, 0)
	end
	local inv = rotation:Inverse()
	local minX, minY, minZ = math.huge, math.huge, math.huge
	local maxX, maxY, maxZ = -math.huge, -math.huge, -math.huge
	for _, p in parts do
		local pd = data[p].props
		local cf = pd.CFrame or CFrame.identity
		local size = pd.Size or Vector3.new(4, 1, 2)
		for _, sx in { -0.5, 0.5 } do
			for _, sy in { -0.5, 0.5 } do
				for _, sz in { -0.5, 0.5 } do
					local corner = inv * cf:PointToWorldSpace(Vector3.new(size.X * sx, size.Y * sy, size.Z * sz))
					minX, maxX = math.min(minX, corner.X), math.max(maxX, corner.X)
					minY, maxY = math.min(minY, corner.Y), math.max(maxY, corner.Y)
					minZ, maxZ = math.min(minZ, corner.Z), math.max(maxZ, corner.Z)
				end
			end
		end
	end
	local center = rotation * Vector3.new((minX + maxX) / 2, (minY + maxY) / 2, (minZ + maxZ) / 2)
	return CFrame.new(center.X, center.Y, center.Z) * rotation, Vector3.new(maxX - minX, maxY - minY, maxZ - minZ)
end
function Impl.Model.GetExtentsSize(inst)
	local _, size = Impl.Model.GetBoundingBox(inst)
	return size
end
Impl.BasePart = {}
function Impl.BasePart.SetNetworkOwner(inst, owner) end
function Impl.BasePart.GetMass()
	return 1
end
Sim.__positionGetter = true

-- Position lesen aus CFrame
local baseIndex = InstanceMT.__index
InstanceMT.__index = function(inst, key)
	if key == "Position" then
		local d = data[inst]
		if d and not isA(d.class, "BasePart") then
			return baseIndex(inst, key)
		end
		if d and isA(d.class, "BasePart") then
			return (d.props.CFrame or CFrame.identity).Position
		end
	end
	return baseIndex(inst, key)
end

function Instance.new(className, parent)
	if type(className) ~= "string" then
		fail("Instance.new expects a class name string", 2)
	end
	if not creatable[className] then
		fail("Unable to create an Instance of type \"" .. className .. "\"", 2)
	end
	local inst = new(className)
	if parent then
		inst.Parent = parent
	end
	return inst
end
Sim.Instance = Instance
Sim.Impl = Impl
Sim.data = data
Sim.getSignal = getSignal

return Sim
