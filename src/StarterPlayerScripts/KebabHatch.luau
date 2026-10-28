--[[
	KebabHatch  (ModuleScript)
	Ort: StarterPlayer > StarterPlayerScripts > KebabHatch

	Ei-Oeffnung mit mehrphasiger Animation. Der SERVER zieht das Pet
	(Anfrage "EggHatch"); dieses Modul zeigt nur genau das Ergebnis, das der
	Server zurueckgibt – die Animation kann es nicht veraendern.

	Phasen:
	  1 Auswahl & Bestaetigung: Ei gross, Preis, alle 5 Pets mit Chancen
	  2 Vorbereitung: Hintergrund dunkel, Ei schwebt in die Mitte und dreht sich
	  3 Spannung: Ei zittert immer staerker, Lichtblitze, Funken (Staerke nach
	    Ei-Stufe, nicht nach Ergebnis)
	    + bei Epic/Legendary: Zusatzphase – Ei leuchtet in der Seltenheitsfarbe
	  4 Oeffnung: weisser Blitz, Funkenexplosion, Pet erscheint
	  5 Ergebnis: Pet gross, Name, Seltenheit, Multiplikator, Strahlenkranz;
	    Knoepfe Ausruesten / Nochmal / Schliessen
	Jederzeit ueberspringbar ("Überspringen" oder Antippen). Einstellung
	"Effekte reduzieren" kuerzt die Animation und spart Partikel.

	Sounds: IDs unten in SOUNDS eintragen (Creator Store > Audio). Leer = still.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")

local Kit = require(script.Parent:WaitForChild("KebabUIKit"))
local Config = require(ReplicatedStorage:WaitForChild("KebabConfig"))
local PetConfig = require(ReplicatedStorage:WaitForChild("KebabPetConfig"))
local PetModels = require(ReplicatedStorage:WaitForChild("KebabPetModels"))

local T = Kit.Theme
local new, label = Kit.new, Kit.label
local player = Players.LocalPlayer

-- Eigene Sound-IDs eintragen, z.B. "rbxassetid://1234567890" (keine erfundenen IDs!)
local SOUNDS = {
	shake = "", -- Zittern (kurzer Klopfer)
	crack = "", -- Ei bricht auf
	reveal = "", -- normales Ergebnis
	epic = "", -- Episch
	legendary = "", -- Legendaer (unverwechselbar)
}

local Hatch = {}

local ctx
local overlay, dim, rays, stage, eggView, eggCamera, flash, sparks
local confirmPanel, resultPanel, skipButton, tint
local currentEgg = nil -- Ei-Konfiguration
local eggModel: Model? = nil
local petModel: Model? = nil
local running = nil -- Animationszustand
local requestCounter = 0
local busy = false

local function rarityInfo(rarity: string)
	return PetConfig.Rarities[rarity]
end

local function playSound(key: string)
	local id = SOUNDS[key]
	if id == "" or (ctx.settings().Sounds == false) then
		return
	end
	local sound = Instance.new("Sound")
	sound.SoundId = id
	sound.Volume = key == "legendary" and 0.9 or 0.6
	sound.Parent = SoundService
	sound:Play()
	task.delay(6, function()
		sound:Destroy()
	end)
end

local function reduced(): boolean
	return ctx.settings().ReduceFX == true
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
		Active = true,
		Parent = ctx.gui,
	})
	dim = new("Frame", { Name = "Dim", Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromRGB(8, 6, 14), BackgroundTransparency = 1, ZIndex = 60, Parent = overlay })
	tint = new("Frame", { Name = "Tint", Size = UDim2.fromScale(1, 1), BackgroundColor3 = T.Gold, BackgroundTransparency = 1, ZIndex = 61, Parent = overlay }, {
		new("UIGradient", { Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.5, 0.2), NumberSequenceKeypoint.new(1, 1) }), Rotation = 90 }),
	})
	stage = new("Frame", {
		Name = "Stage",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(900, 640),
		BackgroundTransparency = 1,
		ZIndex = 62,
		Parent = overlay,
	})
	Kit.addScale(stage)
	-- Strahlenkranz hinter dem Pet (dreht sich in Phase 5)
	rays = new("Frame", { Name = "Rays", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0, 230), Size = UDim2.fromOffset(10, 10), BackgroundTransparency = 1, ZIndex = 62, Visible = false, Parent = stage })
	for i = 0, 11 do
		new("Frame", {
			Name = "Ray",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromOffset(46, 640),
			Rotation = i * 15,
			BackgroundColor3 = T.Gold,
			BackgroundTransparency = 0.82,
			BorderSizePixel = 0,
			ZIndex = 62,
			Parent = rays,
		}, { new("UIGradient", { Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.5, 0), NumberSequenceKeypoint.new(1, 1) }), Rotation = 90 }) })
	end
	eggView = new("ViewportFrame", {
		Name = "EggView",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, 0, 0, 230),
		Size = UDim2.fromOffset(400, 400),
		BackgroundTransparency = 1,
		Ambient = Color3.fromRGB(200, 200, 200),
		LightColor = Color3.fromRGB(255, 255, 255),
		LightDirection = Vector3.new(-0.4, -1, 0.6),
		ZIndex = 63,
		Parent = stage,
	})
	new("UIScale", { Name = "Pop", Parent = eggView })
	eggCamera = new("Camera", { FieldOfView = 40, Parent = eggView })
	eggView.CurrentCamera = eggCamera
	sparks = new("Frame", { Name = "Sparks", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 64, Parent = stage })
	flash = new("Frame", { Name = "Flash", Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 1, ZIndex = 70, Parent = overlay })

	-- Phase 1: Bestaetigung
	confirmPanel = new("Frame", {
		Name = "Confirm",
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -6),
		Size = UDim2.fromOffset(860, 210),
		BackgroundColor3 = T.Panel,
		ZIndex = 65,
		Visible = false,
		Parent = stage,
	}, { Kit.corner(20), Kit.stroke(T.Gold, 3), Kit.gradient(T.PanelTop, T.Panel) })
	-- Phase 5: Ergebnis
	resultPanel = new("Frame", {
		Name = "Result",
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -6),
		Size = UDim2.fromOffset(700, 200),
		BackgroundColor3 = T.Panel,
		ZIndex = 65,
		Visible = false,
		Parent = stage,
	}, { Kit.corner(20), Kit.stroke(T.Gold, 3), Kit.gradient(T.PanelTop, T.Panel) })
	skipButton = Kit.button({ Name = "Skip", Text = "Überspringen ⏩", TextSize = 18, Color = T.Gray, AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -16, 1, -16), Size = UDim2.fromOffset(200, 54), ZIndex = 71, Parent = overlay }, function()
		Hatch.skip()
	end)
	skipButton.Parent.Visible = false
end

local function clearChildren(frame: Instance)
	for _, child in frame:GetChildren() do
		if child:IsA("GuiObject") then
			child:Destroy()
		end
	end
end

local function setModel(model: Model?)
	for _, child in eggView:GetChildren() do
		if child:IsA("Model") then
			child:Destroy()
		end
	end
	if model then
		model.Parent = eggView
	end
end

local function framing(height: number, fov: number?)
	if fov then
		eggCamera.FieldOfView = fov
	end
	local distance = height * 1.9 + 3
	eggCamera.CFrame = CFrame.lookAt(Vector3.new(0, height * 0.55, -distance), Vector3.new(0, height * 0.5, 0))
end

-- Funken: kleine Quadrate fliegen von der Mitte nach aussen
local function burst(count: number, color: Color3, speed: number)
	if reduced() then
		count = math.floor(count / 3)
	end
	for _ = 1, count do
		local size = math.random(8, 18)
		local spark = new("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(0.5, 0, 0, 230),
			Size = UDim2.fromOffset(size, size),
			Rotation = math.random(0, 90),
			BackgroundColor3 = math.random() < 0.3 and Color3.new(1, 1, 1) or color,
			BorderSizePixel = 0,
			ZIndex = 64,
			Parent = sparks,
		}, { Kit.corner(3) })
		local angle = math.random() * math.pi * 2
		local distance = speed * (0.5 + math.random())
		Kit.tween(spark, 0.7 + math.random() * 0.4, {
			Position = UDim2.new(0.5, math.cos(angle) * distance, 0, 230 + math.sin(angle) * distance),
			BackgroundTransparency = 1,
			Rotation = spark.Rotation + 180,
		}, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
		task.delay(1.2, function()
			spark:Destroy()
		end)
	end
end

local function flashScreen(strength: number, duration: number)
	flash.BackgroundTransparency = 1 - strength
	Kit.tween(flash, duration, { BackgroundTransparency = 1 })
end

-------------------------------------------------------------------------------
-- Schliessen
-------------------------------------------------------------------------------
function Hatch.close()
	running = nil
	overlay.Visible = false
	confirmPanel.Visible = false
	resultPanel.Visible = false
	skipButton.Parent.Visible = false
	rays.Visible = false
	setModel(nil)
	clearChildren(sparks)
	eggModel, petModel = nil, nil
	if ctx.onHatchClosed then
		ctx.onHatchClosed()
	end
end

function Hatch.isOpen(): boolean
	return overlay ~= nil and overlay.Visible
end

-------------------------------------------------------------------------------
-- Phase 5: Ergebnis
-------------------------------------------------------------------------------
local function showResult(result)
	running = nil
	skipButton.Parent.Visible = false
	local pet = PetConfig.PetsById[result.pet.id]
	local rarity = rarityInfo(pet.rarity)
	-- Ergebnis-Modell (falls uebersprungen wurde, jetzt einsetzen)
	if not petModel then
		petModel = PetModels.build(pet.id, { effects = false })
		setModel(petModel)
	end
	local height = petModel and petModel:GetAttribute("Height") or 3
	-- bei Legendary laeuft gerade der Kamera-Zoom (FOV nicht ueberschreiben)
	local zooming = pet.rarity == "Legendary" and not reduced() and eggCamera.FieldOfView > 40
	framing(height, if zooming then nil else 38)
	eggView.ImageColor3 = Color3.new(1, 1, 1)
	rays.Visible = true
	for _, ray in rays:GetChildren() do
		if ray:IsA("Frame") then
			ray.BackgroundColor3 = rarity.color
			ray.BackgroundTransparency = pet.rarity == "Legendary" and 0.55 or (pet.rarity == "Epic" and 0.68 or 0.82)
		end
	end
	dim.BackgroundColor3 = Kit.darken(rarity.color, 0.82)
	tint.BackgroundColor3 = rarity.color
	tint.BackgroundTransparency = (pet.rarity == "Legendary" or pet.rarity == "Epic") and 0.55 or 0.85

	clearChildren(resultPanel)
	resultPanel.Visible = true
	resultPanel:FindFirstChildOfClass("UIStroke").Color = rarity.color
	label({ Name = "PetName", Text = pet.name, Font = Kit.TitleFont, TextSize = 34, TextColor3 = Kit.lighten(rarity.color, 0.3), TextStrokeTransparency = 0.4, TextXAlignment = Enum.TextXAlignment.Center, Size = UDim2.new(1, -20, 0, 40), Position = UDim2.fromOffset(10, 8), ZIndex = 66, Parent = resultPanel })
	label({
		Name = "Details",
		Text = string.format("%s  ·  %s Einnahmen  ·  Chance %s%s", string.upper(rarity.name), PetConfig.multiplierText(pet.multiplier), PetConfig.chanceText(pet.id), result.isNew and "  ·  🆕 NEU!" or ""),
		Font = Kit.BoldFont, TextSize = 19, TextColor3 = rarity.color, TextXAlignment = Enum.TextXAlignment.Center,
		Size = UDim2.new(1, -20, 0, 26), Position = UDim2.fromOffset(10, 50), ZIndex = 66, Parent = resultPanel,
	})
	label({ Text = pet.desc, TextSize = 15, TextColor3 = T.SubText, TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Center, Size = UDim2.new(1, -40, 0, 36), Position = UDim2.fromOffset(20, 78), ZIndex = 66, Parent = resultPanel })
	local row = new("Frame", { Position = UDim2.new(0, 0, 1, -70), Size = UDim2.new(1, 0, 0, 60), BackgroundTransparency = 1, ZIndex = 66, Parent = resultPanel }, {
		new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Center, Padding = UDim.new(0, 14), SortOrder = Enum.SortOrder.LayoutOrder }),
	})
	local equipped = result.equipped == true
	local _, equipControl = Kit.button({ Name = "Equip", Text = equipped and "✔ Ausgerüstet" or "Ausrüsten", TextSize = 19, Color = equipped and T.Gray or T.Green, Enabled = not equipped, Size = UDim2.fromOffset(200, 56), LayoutOrder = 1, ZIndex = 66, Parent = row }, function()
		local response = ctx.request("PetEquip", { uid = result.pet.uid })
		if response.ok then
			equipped = true
		else
			ctx.toast(response.message or "Fehler", "warning")
		end
	end)
	Kit.button({ Name = "Again", Text = "Nochmal " .. Config.formatMoney(currentEgg.price), TextSize = 17, Color = T.Blue, Size = UDim2.fromOffset(230, 56), LayoutOrder = 2, ZIndex = 66, Parent = row }, function()
		Hatch.start(currentEgg.id)
	end)
	Kit.button({ Name = "Close", Text = "Schließen", TextSize = 19, Color = T.DarkRed, Size = UDim2.fromOffset(170, 56), LayoutOrder = 3, ZIndex = 66, Parent = row }, function()
		Hatch.close()
	end)
	-- Ausruesten-Knopf aktualisieren, nachdem er gedrueckt wurde
	task.spawn(function()
		while resultPanel.Visible and equipControl.Holder.Parent do
			if equipped then
				equipControl.SetText("✔ Ausgerüstet")
				equipControl.SetEnabled(false)
				break
			end
			task.wait(0.1)
		end
	end)
	-- Zusatzmeldung bei Legendary (erst jetzt, nie vor der Enthuellung)
	if pet.rarity == "Legendary" and ctx.onLegendary then
		ctx.onLegendary(pet)
	end
	-- Pop-Effekt
	local pop = eggView:FindFirstChild("Pop") :: UIScale
	pop.Scale = 0.4
	Kit.tween(pop, 0.45, { Scale = 1 }, Enum.EasingStyle.Back)
end

-------------------------------------------------------------------------------
-- Phasen 2–4 (pro Frame)
-------------------------------------------------------------------------------
local function timeline(result)
	local pet = PetConfig.PetsById[result.pet.id]
	local rarityOrder = rarityInfo(pet.rarity).order
	local fast = reduced()
	local tier = currentEgg.order -- 1..4: staerkere Eier zittern heftiger
	local prep = fast and 0.35 or 0.6
	local shake = fast and 1.0 or 2.0
	local extra = 0
	if rarityOrder == 5 then
		extra = fast and 0.6 or 1.5
	elseif rarityOrder == 4 then
		extra = fast and 0.4 or 0.9
	end
	return {
		result = result,
		pet = pet,
		t = 0,
		prep = prep,
		shakeEnd = prep + shake,
		extraEnd = prep + shake + extra,
		tier = tier,
		rarityOrder = rarityOrder,
		nextFlash = prep + shake * 0.45,
		nextSpark = prep,
		revealed = false,
	}
end

local function reveal(state)
	state.revealed = true
	local rarity = rarityInfo(state.pet.rarity)
	playSound("crack")
	flashScreen(state.rarityOrder >= 4 and 1 or 0.85, state.rarityOrder >= 5 and 0.9 or 0.5)
	burst(state.rarityOrder >= 5 and 70 or (state.rarityOrder >= 4 and 45 or 26), rarity.color, state.rarityOrder >= 5 and 420 or 300)
	petModel = PetModels.build(state.pet.id, { effects = false })
	setModel(petModel)
	eggModel = nil
	if state.rarityOrder >= 5 then
		playSound("legendary")
		-- kurzer Kamera-Zoom (sanft, auch auf dem Handy angenehm)
		local height = petModel and petModel:GetAttribute("Height") or 3
		framing(height, 60)
		Kit.tween(eggCamera, 0.8, { FieldOfView = 38 }, Enum.EasingStyle.Quad)
	elseif state.rarityOrder == 4 then
		playSound("epic")
	else
		playSound("reveal")
	end
	showResult(state.result)
end

local function step(dt: number)
	local state = running
	if not state then
		return
	end
	state.t += dt
	local t = state.t
	local model = eggModel
	if t < state.prep then
		-- Phase 2: Ei schwebt herein, Hintergrund dunkelt ab
		local k = t / state.prep
		if model then
			model:PivotTo(CFrame.new(0, (1 - k) * -3, 0) * CFrame.Angles(0, k * math.pi, 0))
		end
	elseif t < state.extraEnd then
		-- Phase 3: Zittern, immer staerker
		local shakeT = math.clamp((t - state.prep) / (state.shakeEnd - state.prep), 0, 1)
		local inExtra = t >= state.shakeEnd
		local amplitude = (0.04 + shakeT * 0.14) * (1 + state.tier * 0.15)
		local frequency = 14 + shakeT * 22
		if inExtra then
			amplitude *= 1.6
			frequency = 40
		end
		if model then
			model:PivotTo(CFrame.Angles(math.sin(t * frequency) * amplitude * 0.5, t * 0.8, math.sin(t * frequency * 1.3) * amplitude))
		end
		if t >= state.nextSpark then
			state.nextSpark = t + (reduced() and 0.45 or 0.18) * (1 - shakeT * 0.5)
			burst(2 + state.tier, currentEgg.accent, 140)
		end
		if t >= state.nextFlash then
			state.nextFlash = t + 0.55 - shakeT * 0.25
			flashScreen(0.25 + shakeT * 0.2, 0.25)
			playSound("shake")
		end
		if inExtra then
			-- Zusatzphase Epic/Legendary: Ei glueht in Seltenheitsfarbe
			local color = rarityInfo(state.pet.rarity).color
			local k = math.clamp((t - state.shakeEnd) / (state.extraEnd - state.shakeEnd), 0, 1)
			eggView.ImageColor3 = Color3.new(1, 1, 1):Lerp(color, k * 0.8)
			tint.BackgroundColor3 = color
			tint.BackgroundTransparency = 1 - k * 0.6
		end
	elseif not state.revealed then
		-- Phase 4: Oeffnung
		reveal(state)
	end
end

-------------------------------------------------------------------------------
-- Phase 1: Auswahl & Bestaetigung
-------------------------------------------------------------------------------
local function showEgg(egg)
	eggModel = PetModels.buildEgg(egg.id, 1)
	setModel(eggModel)
	framing(5, 40)
	eggView.ImageColor3 = Color3.new(1, 1, 1)
	local pop = eggView:FindFirstChild("Pop") :: UIScale
	pop.Scale = 1
end

function Hatch.confirm(eggId: string)
	local egg = PetConfig.EggsById[eggId]
	if not egg or busy then
		return
	end
	currentEgg = egg
	running = nil
	overlay.Visible = true
	resultPanel.Visible = false
	rays.Visible = false
	clearChildren(sparks)
	dim.BackgroundColor3 = Color3.fromRGB(8, 6, 14)
	dim.BackgroundTransparency = 0.25
	tint.BackgroundTransparency = 1
	showEgg(egg)
	if eggModel then
		eggModel:PivotTo(CFrame.Angles(0, math.rad(-20), 0))
	end
	clearChildren(confirmPanel)
	confirmPanel.Visible = true
	local state = ctx.getState()
	local stageNow = state and state.stats and state.stats.stage or 0
	local locked = stageNow < egg.requiresStage
	label({ Text = "🥚 " .. egg.name .. "  ·  " .. egg.subtitle, Font = Kit.TitleFont, TextSize = 26, TextColor3 = T.Gold, TextXAlignment = Enum.TextXAlignment.Center, Size = UDim2.new(1, 0, 0, 32), Position = UDim2.fromOffset(0, 8), ZIndex = 66, Parent = confirmPanel })
	local list = new("Frame", { Position = UDim2.fromOffset(14, 44), Size = UDim2.new(1, -28, 0, 84), BackgroundTransparency = 1, ZIndex = 66, Parent = confirmPanel }, {
		new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }),
	})
	for i, petId in egg.pets do
		local pet = PetConfig.PetsById[petId]
		local rarity = rarityInfo(pet.rarity)
		local cell = new("Frame", { Name = "Chance_" .. petId, Size = UDim2.new(0.2, -7, 1, 0), BackgroundColor3 = Kit.darken(rarity.color, 0.6), LayoutOrder = i, ZIndex = 66, Parent = list }, { Kit.corner(12), Kit.stroke(rarity.color, 2, 0.2) })
		label({ Text = pet.name, Font = Kit.BoldFont, TextSize = 13, TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Center, Size = UDim2.new(1, -8, 0, 32), Position = UDim2.fromOffset(4, 2), ZIndex = 67, Parent = cell })
		label({ Text = PetConfig.chanceText(petId), Font = Kit.TitleFont, TextSize = 22, TextColor3 = rarity.color, TextStrokeTransparency = 0.4, TextXAlignment = Enum.TextXAlignment.Center, Size = UDim2.new(1, 0, 0, 26), Position = UDim2.fromOffset(0, 34), ZIndex = 67, Parent = cell })
		label({ Text = rarity.name .. " · " .. PetConfig.multiplierText(pet.multiplier), TextSize = 12, TextXAlignment = Enum.TextXAlignment.Center, Size = UDim2.new(1, 0, 0, 18), Position = UDim2.fromOffset(0, 62), ZIndex = 67, Parent = cell })
	end
	local money = ctx.money()
	local affordable = money >= egg.price
	local buttonText
	if locked then
		buttonText = "🔒 ab Stufe " .. egg.requiresStage
	elseif not affordable then
		buttonText = "Fehlt " .. Config.formatMoney(egg.price - money)
	else
		buttonText = "Kaufen & öffnen  " .. Config.formatMoney(egg.price)
	end
	Kit.button({ Name = "Buy", Text = buttonText, TextSize = 19, Color = T.Green, Enabled = not locked and affordable, AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(0.5, -8, 1, -12), Size = UDim2.fromOffset(330, 58), ZIndex = 66, Parent = confirmPanel }, function()
		Hatch.start(egg.id)
	end)
	Kit.button({ Name = "Cancel", Text = "Abbrechen", TextSize = 19, Color = T.DarkRed, AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0.5, 8, 1, -12), Size = UDim2.fromOffset(200, 58), ZIndex = 66, Parent = confirmPanel }, function()
		Hatch.close()
	end)
end

-------------------------------------------------------------------------------
-- Kauf beim Server, dann Animation
-------------------------------------------------------------------------------
function Hatch.start(eggId: string)
	local egg = PetConfig.EggsById[eggId]
	if not egg or busy then
		return
	end
	currentEgg = egg
	busy = true
	requestCounter += 1
	local requestId = string.format("%d-%d-%d", player.UserId, requestCounter, math.floor(os.clock() * 1000) % 100000000)
	local result = ctx.request("EggHatch", { egg = egg.id, requestId = requestId })
	busy = false
	if not result.ok or type(result.pet) ~= "table" or not PetConfig.PetsById[result.pet.id] then
		ctx.toast(result.message or "Das Ei konnte nicht geöffnet werden.", "warning")
		return
	end
	-- Ergebnis steht fest -> Animation
	overlay.Visible = true
	confirmPanel.Visible = false
	resultPanel.Visible = false
	rays.Visible = false
	clearChildren(sparks)
	petModel = nil
	dim.BackgroundColor3 = Color3.fromRGB(8, 6, 14)
	dim.BackgroundTransparency = 0.6
	Kit.tween(dim, 0.4, { BackgroundTransparency = 0.15 })
	tint.BackgroundTransparency = 1
	showEgg(egg)
	skipButton.Parent.Visible = true
	running = timeline(result)
	if ctx.onHatched then
		ctx.onHatched(result)
	end
end

-- Animation sofort beenden und Ergebnis zeigen
function Hatch.skip()
	local state = running
	if state and not state.revealed then
		state.revealed = true
		petModel = nil
		local rarity = rarityInfo(state.pet.rarity)
		flashScreen(0.6, 0.3)
		burst(12, rarity.color, 220)
		showResult(state.result)
	end
end

function Hatch.init(context)
	ctx = context
	build()
	RunService.RenderStepped:Connect(function(dt)
		if running then
			step(math.min(dt, 0.1))
		end
		-- Strahlenkranz dreht sich in Phase 5
		if rays and rays.Visible then
			rays.Rotation = (rays.Rotation + dt * 18) % 360
			if petModel and petModel.Parent == eggView then
				petModel:PivotTo(CFrame.Angles(0, math.sin(os.clock() * 0.8) * 0.5, 0))
			end
		end
	end)
	-- Antippen des Hintergrunds ueberspringt die Animation
	dim.InputBegan:Connect(function(input)
		if running and (input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch) then
			Hatch.skip()
		end
	end)
end

return Hatch
