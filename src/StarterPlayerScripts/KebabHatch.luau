--[[
	KebabHatch  (ModuleScript)
	Ort: StarterPlayer > StarterPlayerScripts > KebabHatch

	Schluepf-Animation fuer 1 oder 3 Eier gleichzeitig. Der SERVER zieht die
	Pets (Anfrage "EggHatch" am Ei-Stand, siehe KebabEggStand); dieses Modul
	zeigt nur genau die Ergebnisse, die der Server zurueckgibt.

	Ablauf je Ei (alle Eier nebeneinander, leicht versetzt):
	  1 Ei springt in die Bildschirmmitte
	  2 Ei wackelt immer staerker, Funken
	  3 Blitz – das Ei platzt, das Pet erscheint mit Strahlenkranz in der
	    Seltenheitsfarbe; Name, Seltenheit, Chance, Multiplikator,
	    "NEU!" (zum ersten Mal) bzw. "Auto-Delete" (geloescht)
	  4 kurz stehen lassen, ausblenden
	Antippen/Klicken ueberspringt bis zum Ergebnis. "Effekte reduzieren"
	kuerzt die Animation. Legendaere Pets: goldener Schimmer, laengere Anzeige.

	Sounds: IDs zentral in ReplicatedStorage > KebabSounds eintragen
	(hatchShake, hatchCrack, hatchReveal, hatchEpic, hatchLegendary). Leer = still.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Kit = require(script.Parent:WaitForChild("KebabUIKit"))
local PetConfig = require(ReplicatedStorage:WaitForChild("KebabPetConfig"))
local PetModels = require(ReplicatedStorage:WaitForChild("KebabPetModels"))
local Sounds = require(ReplicatedStorage:WaitForChild("KebabSounds"))

local T = Kit.Theme
local new, label = Kit.new, Kit.label

local Hatch = {}

local ctx
local overlay, dim, tint, flash, row, skipArea
local slots = {} -- laufende Eier
local running = nil -- { t, done, hold, onDone, egg, results }

-- Zeitplan (Sekunden); mit "Effekte reduzieren" kuerzer
local TIMES = { appear = 0.3, crack = 1.5, stagger = 0.18 }
local TIMES_REDUCED = { appear = 0.15, crack = 0.6, stagger = 0.08 }

local function times()
	return if ctx.settings().ReduceFX == true then TIMES_REDUCED else TIMES
end

local function playSound(key: string)
	if ctx.settings().Sounds == false then
		return
	end
	Sounds.play(key)
end

-------------------------------------------------------------------------------
-- Aufbau (einmalig)
-------------------------------------------------------------------------------
local function build()
	overlay = new("Frame", {
		Name = "HatchOverlay",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Visible = false,
		ZIndex = 60,
		Parent = ctx.gui,
	})
	dim = new("Frame", { Name = "Dim", Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromRGB(8, 6, 14), BackgroundTransparency = 1, ZIndex = 60, Parent = overlay })
	tint = new("Frame", { Name = "Tint", Size = UDim2.fromScale(1, 1), BackgroundColor3 = T.Gold, BackgroundTransparency = 1, ZIndex = 61, Parent = overlay }, {
		new("UIGradient", { Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.5, 0.3), NumberSequenceKeypoint.new(1, 1) }), Rotation = 90 }),
	})
	row = new("Frame", {
		Name = "Eggs",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.45),
		Size = UDim2.fromOffset(980, 420),
		BackgroundTransparency = 1,
		ZIndex = 62,
		Parent = overlay,
	})
	Kit.addScale(row)
	flash = new("Frame", { Name = "Flash", Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 1, ZIndex = 75, Parent = overlay })
	-- Antippen ueberspringt (unsichtbarer Knopf ueber allem)
	skipArea = new("TextButton", { Name = "SkipArea", Text = "", AutoButtonColor = false, BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 76, Parent = overlay })
	skipArea.Activated:Connect(function()
		Hatch.skip()
	end)
	label({ Name = "SkipHint", Text = "Antippen zum Überspringen", Font = Kit.BoldFont, TextSize = 16, TextColor3 = Color3.fromRGB(230, 230, 240), TextXAlignment = Enum.TextXAlignment.Center, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -120), Size = UDim2.fromOffset(300, 22), ZIndex = 77, Parent = overlay })
end

local function clearRow()
	for _, child in row:GetChildren() do
		if child:IsA("GuiObject") then
			child:Destroy()
		end
	end
	table.clear(slots)
end

-- Kamera so setzen, dass das Modell die Ansicht fuellt
local function frameModel(camera: Camera, model: Model, fill: number)
	local cf, size = model:GetBoundingBox()
	local radius = math.max(size.X, size.Y, size.Z) * 0.5
	local distance = radius / math.tan(math.rad(camera.FieldOfView / 2)) / fill + radius
	local center = cf.Position
	camera.CFrame = CFrame.lookAt(center + Vector3.new(0, radius * 0.25, -distance), center)
end

-- Funken: kleine Quadrate fliegen aus der Mitte eines Eis
local function burst(slot, count: number, color: Color3, speed: number)
	if ctx.settings().ReduceFX == true then
		count = math.floor(count / 3)
	end
	for _ = 1, count do
		local size = math.random(6, 14)
		local spark = new("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.42),
			Size = UDim2.fromOffset(size, size),
			Rotation = math.random(0, 90),
			BackgroundColor3 = math.random() < 0.3 and Color3.new(1, 1, 1) or color,
			BorderSizePixel = 0,
			ZIndex = 66,
			Parent = slot.frame,
		}, { Kit.corner(3) })
		local angle = math.random() * math.pi * 2
		local distance = speed * (0.5 + math.random())
		Kit.tween(spark, 0.6 + math.random() * 0.3, {
			Position = UDim2.new(0.5, math.cos(angle) * distance, 0.42, math.sin(angle) * distance),
			BackgroundTransparency = 1,
		}, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
		task.delay(1, function()
			spark:Destroy()
		end)
	end
end

-- Ein Ei-Platz: Ansicht (Ei, spaeter Pet), Strahlen, Texte
local function makeSlot(index: number, count: number, eggId: string, result)
	local width = if count == 1 then 380 else 300
	local frame = new("Frame", {
		Name = "Slot" .. index,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, (index - (count + 1) / 2) * (width + 20), 0.5, 0),
		Size = UDim2.fromOffset(width, 420),
		BackgroundTransparency = 1,
		ZIndex = 62,
		Parent = row,
	})
	local pop = new("UIScale", { Name = "Pop", Scale = 0, Parent = frame })
	local pet = PetConfig.PetsById[result.id]
	local rarity = PetConfig.Rarities[pet.rarity]
	-- Strahlenkranz hinter dem Pet (nach dem Platzen sichtbar, dreht sich)
	local rays = new("Frame", { Name = "Rays", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.42), Size = UDim2.fromOffset(10, 10), BackgroundTransparency = 1, ZIndex = 62, Visible = false, Parent = frame })
	for i = 0, 7 do
		new("Frame", {
			Name = "Ray",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromOffset(40, width * 1.05),
			Rotation = i * 22.5,
			BackgroundColor3 = rarity.color,
			BackgroundTransparency = 0.55,
			BorderSizePixel = 0,
			ZIndex = 62,
			Parent = rays,
		}, { new("UIGradient", { Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.5, 0), NumberSequenceKeypoint.new(1, 1) }), Rotation = 90 }) })
	end
	local view = new("ViewportFrame", {
		Name = "View",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.42),
		Size = UDim2.fromOffset(width - 40, width - 40),
		BackgroundTransparency = 1,
		Ambient = Color3.fromRGB(200, 200, 200),
		LightColor = Color3.fromRGB(255, 255, 255),
		LightDirection = Vector3.new(-0.4, -1, 0.6),
		ZIndex = 64,
		Parent = frame,
	})
	local camera = new("Camera", { FieldOfView = 40, Parent = view })
	view.CurrentCamera = camera
	local egg = PetModels.buildEgg(eggId, 1)
	if egg then
		egg:PivotTo(CFrame.new())
		egg.Parent = view
		frameModel(camera, egg, 0.8)
	end
	-- Texte (erst nach dem Platzen)
	local info = new("Frame", { Name = "Info", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0.78, 0), Size = UDim2.new(1, 0, 0, 100), BackgroundTransparency = 1, Visible = false, ZIndex = 67, Parent = frame })
	label({ Name = "Rarity", Text = rarity.name, Font = Kit.TitleFont, TextSize = 26, TextColor3 = rarity.color, Outline = 3, TextXAlignment = Enum.TextXAlignment.Center, Size = UDim2.new(1, 0, 0, 30), ZIndex = 67, Parent = info })
	label({ Name = "PetName", Text = pet.name, Font = Kit.TitleFont, TextSize = 22, Outline = 3, TextXAlignment = Enum.TextXAlignment.Center, Size = UDim2.new(1, 0, 0, 28), Position = UDim2.fromOffset(0, 30), ZIndex = 67, Parent = info })
	label({
		Name = "Details",
		Text = if result.deleted then "🗑️ Auto-Delete" else string.format("%s  ·  %s", PetConfig.chanceText(pet.id), PetConfig.multiplierText(pet.multiplier)),
		Font = Kit.BoldFont, TextSize = 17, TextColor3 = if result.deleted then Color3.fromRGB(255, 150, 140) else T.Money,
		TextXAlignment = Enum.TextXAlignment.Center, Size = UDim2.new(1, 0, 0, 22), Position = UDim2.fromOffset(0, 60), ZIndex = 67, Parent = info,
	})
	if result.isNew then
		local badge = new("Frame", { Name = "NewBadge", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, width * 0.28, 0.16, 0), Size = UDim2.fromOffset(84, 36), BackgroundColor3 = T.Red, Rotation = 12, Visible = false, ZIndex = 68, Parent = frame }, {
			Kit.corner(12), Kit.outline(3),
		})
		label({ Text = "NEU!", Font = Kit.TitleFont, TextSize = 22, TextXAlignment = Enum.TextXAlignment.Center, Size = UDim2.fromScale(1, 1), ZIndex = 69, Parent = badge })
	end
	return {
		frame = frame,
		pop = pop,
		view = view,
		camera = camera,
		egg = egg,
		rays = rays,
		info = info,
		result = result,
		pet = pet,
		rarity = rarity,
		crackAt = 0,
		cracked = false,
		appeared = false,
	}
end

-------------------------------------------------------------------------------
-- Ablauf
-------------------------------------------------------------------------------
local function crack(slot)
	if slot.cracked then
		return
	end
	slot.cracked = true
	local rarity = slot.rarity
	if slot.egg then
		slot.egg:Destroy()
		slot.egg = nil
	end
	local model = PetModels.build(slot.pet.id, { effects = false })
	if model then
		model:PivotTo(CFrame.new())
		model.Parent = slot.view
		frameModel(slot.camera, model, 0.75)
		slot.model = model
	end
	if slot.result.deleted then
		slot.view.ImageTransparency = 0.45
	end
	slot.rays.Visible = true
	slot.info.Visible = true
	local badge = slot.frame:FindFirstChild("NewBadge")
	if badge then
		badge.Visible = true
	end
	slot.pop.Scale = 0.6
	Kit.tween(slot.pop, 0.35, { Scale = 1 }, Enum.EasingStyle.Back)
	burst(slot, if rarity.order >= 4 then 30 else 16, rarity.color, 170)
	local order = rarity.order
	if order >= 5 then
		playSound("hatchLegendary")
		tint.BackgroundColor3 = T.Gold
		tint.BackgroundTransparency = 0.4
		Kit.tween(tint, 2.2, { BackgroundTransparency = 1 })
		if ctx.onLegendary then
			ctx.onLegendary(slot.pet)
		end
	elseif order >= 4 then
		playSound("hatchEpic")
	else
		playSound("hatchReveal")
	end
end

local function finish()
	local done = running and running.onDone
	running = nil
	Kit.tween(dim, 0.25, { BackgroundTransparency = 1 })
	for _, slot in slots do
		Kit.tween(slot.pop, 0.25, { Scale = 0 })
	end
	task.delay(0.27, function()
		if running == nil then
			overlay.Visible = false
			clearRow()
		end
	end)
	if done then
		task.spawn(done)
	end
end

local function step(dt: number)
	local state = running
	if not state then
		return
	end
	state.t += dt
	local t = state.t
	local tm = times()
	local allCracked = true
	for i, slot in slots do
		local crackAt = tm.crack + (i - 1) * tm.stagger
		if not slot.appeared and t >= (i - 1) * tm.stagger * 0.5 then
			slot.appeared = true
			Kit.tween(slot.pop, tm.appear, { Scale = 1 }, Enum.EasingStyle.Back)
		end
		if not slot.cracked then
			allCracked = false
			if t >= crackAt or state.skipped then
				crack(slot)
				if i == #slots then
					flash.BackgroundTransparency = 0.25
					Kit.tween(flash, 0.35, { BackgroundTransparency = 1 })
					playSound("hatchCrack")
				end
			elseif slot.egg and t > tm.appear then
				-- Wackeln: immer staerker und schneller
				local progress = math.clamp((t - tm.appear) / math.max(0.1, crackAt - tm.appear), 0, 1)
				local amp = math.rad(4 + 22 * progress)
				local speed = 10 + 26 * progress
				slot.egg:PivotTo(CFrame.Angles(0, t * 0.6, math.sin(t * speed) * amp))
				if math.floor(t * 4) ~= math.floor((t - dt) * 4) and progress > 0.4 then
					burst(slot, 3, Color3.new(1, 1, 1), 90)
					playSound("hatchShake")
				end
			end
		end
		if slot.cracked then
			slot.rays.Rotation = (slot.rays.Rotation + dt * 40) % 360
			if slot.model then
				slot.model:PivotTo(CFrame.Angles(0, math.sin(t * 1.5) * 0.4, 0))
			end
		end
	end
	if allCracked then
		state.holdLeft -= dt
		if state.holdLeft <= 0 then
			finish()
		end
	end
end

-------------------------------------------------------------------------------
-- Oeffentliche Schnittstelle
-------------------------------------------------------------------------------
-- Spielt die Animation fuer die Server-Ergebnisse ab; onDone wird danach aufgerufen.
-- fast = kuerzere Anzeige (Auto-Modus)
function Hatch.play(eggId: string, results: { any }, onDone: (() -> ())?, fast: boolean?)
	clearRow()
	local best = 1
	for i, result in results do
		if PetConfig.PetsById[result.id] then
			table.insert(slots, makeSlot(i, #results, eggId, result))
			best = math.max(best, PetConfig.Rarities[result.rarity].order)
		end
	end
	if #slots == 0 then
		if onDone then
			task.spawn(onDone)
		end
		return
	end
	local hold = if fast then 0.9 else 1.6
	if best >= 5 then
		hold = 3
	elseif best >= 4 then
		hold += 0.6
	end
	running = { t = 0, holdLeft = hold, onDone = onDone, skipped = false }
	overlay.Visible = true
	dim.BackgroundTransparency = 1
	Kit.tween(dim, 0.25, { BackgroundTransparency = 0.6 })
	playSound("hatchShake")
end

-- Bis zum Ergebnis springen (erneut antippen: sofort schliessen)
function Hatch.skip()
	if not running then
		return
	end
	if running.skipped then
		running.holdLeft = math.min(running.holdLeft, 0.05)
	else
		running.skipped = true
		running.holdLeft = math.min(running.holdLeft, 0.9)
	end
end

function Hatch.isOpen(): boolean
	return running ~= nil
end

function Hatch.close()
	if running then
		running.onDone = nil
		finish()
	end
end

function Hatch.init(context)
	ctx = context
	build()
	RunService.RenderStepped:Connect(function(dt)
		if running then
			step(math.min(dt, 0.1))
		end
	end)
end

return Hatch
