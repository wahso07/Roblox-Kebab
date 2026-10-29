--[[
	KebabFX  (ModuleScript)
	Ort: StarterPlayer > StarterPlayerScripts > KebabFX
	(liegt neben KebabClient, KebabWorldFX und KebabPetFollow)

	Gemeinsame Effekte fuer alle Client-Scripts – rein lokal auf diesem Geraet:
	  3D:  Funken, Staubwolke, Ringwelle, Lichtsaeule, schwebender Text
	  UI:  Banner (mit Warteschlange, antippen = schliessen), Konfetti,
	       fliegende Muenzen zur Geldanzeige, Bildschirm-Blende (Teleport),
	       Hervorheben von Knoepfen (Rahmen + Pfeil), Puls-Effekt
	  Bau: Einflug-Animation fuer neue Gebaeudeteile (Attribut "Built"):
	       Teile fliegen vom Spieler heran und plumpsen an ihren Platz;
	       Pad gedrueckt / abgelehnt, neues Pad erscheint
	Alles beachtet die Einstellung "Effekte reduzieren" (Attribut KS_ReduceFX):
	kuerzere Animationen, weniger Partikel.
]]

local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Kit = require(script.Parent:WaitForChild("KebabUIKit"))
local Sounds = require(ReplicatedStorage:WaitForChild("KebabSounds"))

local FX = {}
local player = Players.LocalPlayer
local T = Kit.Theme
local new, label = Kit.new, Kit.label
local rng = Random.new()

FX.MAX_DISTANCE = 450 -- weiter entfernte 3D-Effekte werden nicht gezeigt

function FX.reduced(): boolean
	return player:GetAttribute("KS_ReduceFX") == true
end

function FX.sound(key: string, parent: Instance?, speed: number?)
	return Sounds.play(key, parent, speed)
end

-- Kauf-Serie: jeder weitere Kauf innerhalb von 2 s klingt etwas hoeher
-- (bis zur doppelten Tonhoehe), danach beginnt die Serie von vorn.
local combo = { count = 0, last = -math.huge }
function FX.comboSound(key: string)
	local now = os.clock()
	if now - combo.last > 2 then
		combo.count = 0
	end
	combo.last = now
	local speed = math.min(2, 1 + combo.count / 12)
	combo.count += 1
	return FX.sound(key, nil, speed), speed
end

local function tween(instance: Instance, time: number, goal: { [string]: any }, style: Enum.EasingStyle?, direction: Enum.EasingDirection?): Tween
	local t = TweenService:Create(instance, TweenInfo.new(time, style or Enum.EasingStyle.Quad, direction or Enum.EasingDirection.Out), goal)
	t:Play()
	return t
end
FX.tween = tween

-------------------------------------------------------------------------------
-- 3D-Effekte
-------------------------------------------------------------------------------
local fxFolder: Folder? = nil
function FX.folder(): Folder
	if not fxFolder or not fxFolder.Parent then
		local existing = Workspace:FindFirstChild("KebabLocalFX")
		if existing and existing:IsA("Folder") then
			fxFolder = existing
		else
			local f = Instance.new("Folder")
			f.Name = "KebabLocalFX"
			f.Parent = Workspace
			fxFolder = f
		end
	end
	return fxFolder :: Folder
end

function FX.cameraDistance(position: Vector3): number
	local camera = Workspace.CurrentCamera
	return camera and (camera.CFrame.Position - position).Magnitude or 0
end

local function visibleAt(position: Vector3): boolean
	return FX.cameraDistance(position) < FX.MAX_DISTANCE
end

local function localPart(props: { [string]: any }): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Size = props.Size or Vector3.new(0.2, 0.2, 0.2)
	p.Transparency = props.Transparency or 1
	p.Material = props.Material or Enum.Material.Neon
	p.Color = props.Color or Color3.new(1, 1, 1)
	if props.Shape then
		p.Shape = props.Shape
	end
	p.CFrame = props.CFrame or CFrame.new()
	p.Parent = FX.folder()
	return p
end

-- Partikel-Explosion (Funken, Konfetti in 3D)
function FX.burst(position: Vector3, color: Color3, count: number, speed: number, opts: { [string]: any }?)
	if not visibleAt(position) then
		return
	end
	opts = opts or {}
	if FX.reduced() then
		count = math.max(1, math.floor(count / 3))
	end
	local part = localPart({ CFrame = CFrame.new(position) })
	local life = opts.lifetime or 0.8
	local emitter = Instance.new("ParticleEmitter")
	emitter.Rate = 0
	emitter.Lifetime = NumberRange.new(life, life * 1.6)
	emitter.Speed = NumberRange.new(speed * 0.5, speed)
	emitter.SpreadAngle = Vector2.new(180, 180)
	emitter.Acceleration = opts.gravity or Vector3.new(0, -18, 0)
	emitter.Drag = opts.drag or 2
	emitter.LightEmission = opts.light or 0.8
	local size = opts.size or 0.6
	emitter.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, size), NumberSequenceKeypoint.new(1, 0) })
	emitter.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, opts.startTransparency or 0), NumberSequenceKeypoint.new(1, 1) })
	emitter.Color = ColorSequence.new(color)
	emitter.Parent = part
	emitter:Emit(count)
	Debris:AddItem(part, life * 1.6 + 0.5)
end

-- Staubwolke am Boden (Bauen)
function FX.dust(position: Vector3, radius: number)
	FX.burst(position + Vector3.new(0, 0.5, 0), Color3.fromRGB(205, 190, 170), math.clamp(math.floor(radius * 2.5), 12, 60), math.clamp(radius * 0.7, 4, 18), {
		size = 2.2,
		lifetime = 1.1,
		gravity = Vector3.new(0, 3, 0),
		light = 0,
		drag = 3,
		startTransparency = 0.35,
	})
end

-- Flache Ringwelle am Boden
function FX.ring(position: Vector3, color: Color3, radius: number, duration: number?)
	if not visibleAt(position) then
		return
	end
	local time = duration or 0.6
	local ring = localPart({
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(0.12, 1, 1),
		Color = color,
		Transparency = 0.25,
		CFrame = CFrame.new(position) * CFrame.Angles(0, 0, math.rad(90)),
	})
	tween(ring, time, { Size = Vector3.new(0.12, radius * 2, radius * 2), Transparency = 1 })
	Debris:AddItem(ring, time + 0.1)
end

-- Lichtsaeule (Freischaltung, Teleport-Ankunft)
function FX.beam(position: Vector3, color: Color3, height: number, duration: number?)
	if not visibleAt(position) or FX.reduced() then
		return
	end
	local time = duration or 1.1
	local pillar = localPart({
		Size = Vector3.new(2.4, height, 2.4),
		Color = color,
		Transparency = 0.35,
		CFrame = CFrame.new(position + Vector3.new(0, height / 2, 0)),
	})
	tween(pillar, time, { Size = Vector3.new(0.1, height, 0.1), Transparency = 1 })
	Debris:AddItem(pillar, time + 0.1)
end

-- Schwebender Text in der Welt (z. B. "+10% Verkaufswert")
function FX.floatText(position: Vector3, text: string, color: Color3, rise: number?)
	if not visibleAt(position) or player:GetAttribute("KS_Popups") == false then
		return
	end
	local part = localPart({ CFrame = CFrame.new(position) })
	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.fromOffset(260, 54)
	gui.AlwaysOnTop = true
	gui.LightInfluence = 0
	gui.Parent = part
	local textLabel = Instance.new("TextLabel")
	textLabel.Size = UDim2.fromScale(1, 1)
	textLabel.BackgroundTransparency = 1
	textLabel.Font = Enum.Font.FredokaOne
	textLabel.TextScaled = true
	textLabel.TextColor3 = color
	textLabel.TextStrokeTransparency = 0.2
	textLabel.Text = text
	textLabel.Parent = gui
	tween(part, 1.6, { CFrame = CFrame.new(position + Vector3.new(0, rise or 7, 0)) })
	task.delay(0.6, function()
		tween(textLabel, 1, { TextTransparency = 1, TextStrokeTransparency = 1 })
	end)
	Debris:AddItem(part, 1.7)
end

-------------------------------------------------------------------------------
-- UI-Effekte (brauchen die ScreenGui des KebabClient)
-------------------------------------------------------------------------------
local gui: ScreenGui? = nil
local targets: { [string]: any } = {}
local layer: Frame? = nil -- Ebene fuer Muenzen/Konfetti (deckt die ganze GUI ab)

function FX.attachGui(screenGui: ScreenGui, t: { [string]: any }?)
	gui = screenGui
	targets = t or {}
	layer = new("Frame", {
		Name = "FXLayer",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		ZIndex = 85,
		Parent = screenGui,
	})
end

function FX.hasGui(): boolean
	return gui ~= nil
end

-- Bildschirmposition (GUI-Koordinaten) eines Weltpunkts
function FX.worldToGui(position: Vector3): Vector2?
	local camera = Workspace.CurrentCamera
	if not camera or not layer then
		return nil
	end
	local point, onScreen = camera:WorldToScreenPoint(position)
	if not onScreen or point.Z <= 0 then
		return nil
	end
	return Vector2.new(point.X, point.Y) - layer.AbsolutePosition
end

local function guiCenter(target: GuiObject): Vector2?
	if not layer then
		return nil
	end
	return target.AbsolutePosition + target.AbsoluteSize / 2 - layer.AbsolutePosition
end
FX.guiCenter = guiCenter

-- Kurzer "Puls" (vergroessern und zurueck) fuer einen UI-Knopf/Bereich
function FX.pulse(target: GuiObject, amount: number?)
	local s = target:FindFirstChild("FXPulse")
	if not s then
		if target:FindFirstChildOfClass("UIScale") then
			return -- hat schon eine Skalierung (z. B. Panels) -> nicht stoeren
		end
		s = new("UIScale", { Name = "FXPulse", Parent = target })
	end
	local scale = s :: UIScale
	scale.Scale = 1 + (amount or 0.15)
	tween(scale, 0.35, { Scale = 1 }, Enum.EasingStyle.Back)
end

-- Muenzen fliegen von einer Bildschirmstelle zur Geldanzeige
function FX.flyCoins(fromGui: Vector2?, count: number, onArrive: (() -> ())?)
	local target = targets.money :: GuiObject?
	local finish = guiCenter(target :: any)
	if not layer or not target or not finish then
		if onArrive then
			onArrive()
		end
		return
	end
	local start = fromGui or Vector2.new(layer.AbsoluteSize.X / 2, layer.AbsoluteSize.Y / 2)
	if FX.reduced() then
		count = math.min(count, 3)
	end
	count = math.clamp(count, 1, 14)
	local arrived = 0
	for i = 1, count do
		local coin = label({
			Name = "Coin",
			Text = "💰",
			TextSize = 30,
			TextXAlignment = Enum.TextXAlignment.Center,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Size = UDim2.fromOffset(36, 36),
			Position = UDim2.fromOffset(start.X, start.Y),
			ZIndex = 86,
			Parent = layer,
		})
		local spread = Vector2.new(rng:NextNumber(-50, 50), rng:NextNumber(-40, 20))
		task.delay((i - 1) * 0.045, function()
			if not coin.Parent then
				return
			end
			-- erst kurz auseinander, dann zur Geldanzeige
			tween(coin, 0.18, { Position = UDim2.fromOffset(start.X + spread.X, start.Y + spread.Y) })
			task.wait(0.18)
			if not coin.Parent then
				return
			end
			tween(coin, 0.45, { Position = UDim2.fromOffset(finish.X, finish.Y), TextSize = 18 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
			task.wait(0.45)
			coin:Destroy()
			arrived += 1
			if arrived == 1 then
				FX.sound("coin")
			end
			if arrived == count then
				FX.pulse(target, 0.12)
				if onArrive then
					onArrive()
				end
			end
		end)
	end
end

-- Konfetti von oben
local CONFETTI_COLORS = {
	Color3.fromRGB(255, 80, 80),
	Color3.fromRGB(255, 205, 60),
	Color3.fromRGB(80, 200, 255),
	Color3.fromRGB(120, 230, 110),
	Color3.fromRGB(220, 120, 255),
	Color3.fromRGB(255, 255, 255),
}
function FX.confetti(count: number)
	if not layer then
		return
	end
	if FX.reduced() then
		count = math.floor(count / 3)
	end
	for _ = 1, count do
		local x = rng:NextNumber(0.05, 0.95)
		local piece = new("Frame", {
			Name = "Confetti",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(x, 0, -0.04, 0),
			Size = UDim2.fromOffset(rng:NextInteger(7, 12), rng:NextInteger(12, 20)),
			Rotation = rng:NextNumber(0, 180),
			BackgroundColor3 = CONFETTI_COLORS[rng:NextInteger(1, #CONFETTI_COLORS)],
			BorderSizePixel = 0,
			ZIndex = 84,
			Parent = layer,
		})
		local time = rng:NextNumber(1.6, 2.8)
		task.delay(rng:NextNumber(0, 0.5), function()
			if piece.Parent then
				tween(piece, time, {
					Position = UDim2.new(x + rng:NextNumber(-0.12, 0.12), 0, 1.05, 0),
					Rotation = piece.Rotation + rng:NextNumber(360, 900),
				}, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
			end
		end)
		Debris:AddItem(piece, time + 0.7)
	end
end

-- Bildschirm-Blende (fuer Teleports): toBlack = true abdunkeln, false aufhellen
function FX.fade(toBlack: boolean, duration: number?)
	if not gui then
		return
	end
	local overlay = gui:FindFirstChild("FadeOverlay") :: Frame?
	if not overlay then
		overlay = new("Frame", {
			Name = "FadeOverlay",
			Size = UDim2.fromScale(1, 1),
			BackgroundColor3 = Color3.fromRGB(10, 8, 14),
			BackgroundTransparency = 1,
			Visible = false,
			ZIndex = 95,
			Parent = gui,
		})
	end
	local o = overlay :: Frame
	local time = duration or 0.25
	o.Visible = true
	tween(o, time, { BackgroundTransparency = if toBlack then 0 else 1 })
	task.wait(time)
	if not toBlack then
		o.Visible = false
	end
end

-------------------------------------------------------------------------------
-- Banner (grosse Einblendung fuer wichtige Ereignisse, mit Warteschlange)
-------------------------------------------------------------------------------
local bannerQueue = {}
local bannerBusy = false
local bannerBlocked: (() -> boolean)? = nil

-- Solange ein Fenster offen ist, warten Banner (nichts legt sich ueber Menues)
function FX.setBannerBlocker(fn: () -> boolean)
	bannerBlocked = fn
end

local function showBanner(spec)
	if not gui then
		return
	end
	local color = spec.color or T.Gold
	local big = spec.big == true
	local width, height = if big then 640 else 560, if big then 150 else 112
	local holder = new("Frame", {
		Name = "Banner",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.36),
		Size = UDim2.fromOffset(width, height),
		BackgroundTransparency = 1,
		ZIndex = 70,
		Parent = gui,
	})
	local scale = Kit.addScale(holder)
	local card = new("TextButton", {
		Name = "Card",
		AutoButtonColor = false,
		Text = "",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = T.Panel,
		ZIndex = 70,
		Parent = holder,
	}, { Kit.corner(22), Kit.outline(4), Kit.gradient(T.PanelTop, T.Panel) })
	local shine = new("Frame", {
		Name = "Shine",
		Size = UDim2.new(0, 60, 1, 0),
		Position = UDim2.new(-0.2, 0, 0, 0),
		BackgroundColor3 = Color3.new(1, 1, 1),
		BackgroundTransparency = 0.82,
		BorderSizePixel = 0,
		Rotation = 12,
		ZIndex = 71,
		Parent = card,
	})
	local iconSize = if big then 96 else 76
	Kit.iconCircle(card, spec.icon or "🎉", color, iconSize, UDim2.new(0, 16, 0.5, -iconSize / 2), 72)
	label({
		Name = "Title",
		Text = spec.title,
		Font = Kit.TitleFont,
		TextSize = if big then 36 else 28,
		TextColor3 = Kit.lighten(color, 0.25),
		TextStrokeTransparency = 0.4,
		TextWrapped = true,
		Size = UDim2.new(1, -(iconSize + 40), 0, if big then 70 else 52),
		Position = UDim2.fromOffset(iconSize + 30, if spec.subtitle then 10 else (height - 52) / 2),
		ZIndex = 72,
		Parent = card,
	})
	if spec.subtitle then
		label({
			Name = "Subtitle",
			Text = spec.subtitle,
			TextSize = if big then 18 else 16,
			TextColor3 = T.SubText,
			TextWrapped = true,
			TextYAlignment = Enum.TextYAlignment.Top,
			Size = UDim2.new(1, -(iconSize + 40), 0, height - (if big then 84 else 64)),
			Position = UDim2.fromOffset(iconSize + 30, if big then 80 else 60),
			ZIndex = 72,
			Parent = card,
		})
	end
	-- Einblenden: von klein auf gross, Glanz faehrt ueber die Karte
	local base = Kit.scale
	scale.Scale = base * 0.5
	tween(scale, 0.35, { Scale = base }, Enum.EasingStyle.Back)
	tween(shine, 0.9, { Position = UDim2.new(1.2, 0, 0, 0) })
	if spec.sound then
		FX.sound(spec.sound)
	end
	local closed = false
	card.Activated:Connect(function()
		closed = true
	end)
	local hold = spec.duration or (if FX.reduced() then 1.6 else 2.6)
	local waited = 0
	while waited < hold and not closed do
		task.wait(0.1)
		waited += 0.1
	end
	tween(scale, 0.25, { Scale = base * 0.85 })
	tween(card, 0.25, { BackgroundTransparency = 1 })
	for _, d in card:GetDescendants() do
		if d:IsA("TextLabel") then
			tween(d, 0.25, { TextTransparency = 1, TextStrokeTransparency = 1 })
		elseif d:IsA("Frame") then
			tween(d, 0.25, { BackgroundTransparency = 1 })
		elseif d:IsA("UIStroke") then
			tween(d, 0.25, { Transparency = 1 })
		end
	end
	task.wait(0.27)
	holder:Destroy()
end

--[[
	spec = { title, subtitle?, icon?, color?, duration?, big?, sound? }
	Mehrere Banner kommen nacheinander. Gewoehnliche Banner werden bei langer
	Warteschlange verworfen, "big"-Banner (Stufe, Legendaer) nie.
]]
function FX.banner(spec: { [string]: any })
	if not gui then
		return
	end
	table.insert(bannerQueue, spec)
	while #bannerQueue > 4 do
		local dropped = false
		for i, queued in bannerQueue do
			if not queued.big then
				table.remove(bannerQueue, i)
				dropped = true
				break
			end
		end
		if not dropped then
			break
		end
	end
	if bannerBusy then
		return
	end
	bannerBusy = true
	task.spawn(function()
		while #bannerQueue > 0 do
			while bannerBlocked and bannerBlocked() do
				task.wait(0.25)
			end
			local nextSpec = table.remove(bannerQueue, 1)
			local ok, err = pcall(showBanner, nextSpec)
			if not ok then
				warn("[KebabFX] Banner: " .. tostring(err))
			end
		end
		bannerBusy = false
	end)
end

function FX.bannerPending(): number
	return #bannerQueue + (if bannerBusy then 1 else 0)
end

-------------------------------------------------------------------------------
-- "NEU!"-Hinweis: Umriss um ein Objekt in der Welt + Zeiger, der am
-- Bildschirmrand in seine Richtung zeigt (wenn es nicht zu sehen ist)
-------------------------------------------------------------------------------
local NEW_HINT_MAX = 3
local NEW_HINT_LIFETIME = 40
local NEW_HINT_NEAR = 18
local newHints = {}

local function hintPosition(target: Instance): Vector3?
	if not target.Parent then
		return nil
	end
	if target:IsA("BasePart") then
		return target.Position
	elseif target:IsA("Model") then
		local base = target:FindFirstChild("Base")
		if base and base:IsA("BasePart") then
			return base.Position
		end
		return target:GetPivot().Position
	end
	return nil
end

local function removeHint(hint, instant: boolean?)
	if hint.removed then
		return
	end
	hint.removed = true
	hint.highlight:Destroy()
	if instant then
		hint.frame:Destroy()
		return
	end
	tween(hint.scale, 0.3, { Scale = 0 }, Enum.EasingStyle.Back, Enum.EasingDirection.In)
	task.delay(0.32, function()
		hint.frame:Destroy()
	end)
end

--[[
	target: Pad-Modell oder Teil; title: kurzer Name; icon: Emoji;
	isDone: optional, true = Hinweis entfernen (z. B. gekauft)
]]
function FX.newHint(target: Instance, title: string, icon: string?, isDone: (() -> boolean)?)
	if not layer then
		return
	end
	for _, hint in newHints do
		if hint.target == target and not hint.removed then
			return -- gibt es schon
		end
	end
	-- hoechstens 3 gleichzeitig: den aeltesten entfernen
	local active = {}
	for _, hint in newHints do
		if not hint.removed then
			table.insert(active, hint)
		end
	end
	if #active >= NEW_HINT_MAX then
		removeHint(active[1], true)
	end
	local highlight = Instance.new("Highlight")
	highlight.Name = "KebabNewHint"
	highlight.Adornee = target
	highlight.FillColor = Color3.fromRGB(255, 215, 80)
	highlight.FillTransparency = 0.7
	highlight.OutlineColor = Color3.fromRGB(255, 248, 200)
	highlight.OutlineTransparency = 0
	highlight.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
	highlight.Parent = FX.folder()
	local frame = new("Frame", {
		Name = "NewHint",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Size = UDim2.fromOffset(150, 74),
		BackgroundTransparency = 1,
		Visible = false,
		ZIndex = 60,
		Parent = layer,
	})
	local scale = new("UIScale", { Scale = 0, Parent = frame })
	local badge = new("Frame", {
		Name = "Badge",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.fromScale(0.5, 0),
		Size = UDim2.fromOffset(150, 36),
		BackgroundColor3 = Color3.fromRGB(255, 196, 40),
		ZIndex = 61,
		Parent = frame,
	}, { Kit.corner(18), Kit.outline(3) })
	label({
		Name = "Label",
		Text = "NEU! " .. (icon or "✨") .. " " .. title,
		Font = Kit.TitleFont,
		TextSize = 16,
		TextColor3 = Color3.fromRGB(70, 40, 10),
		TextXAlignment = Enum.TextXAlignment.Center,
		TextTruncate = Enum.TextTruncate.AtEnd,
		Size = UDim2.new(1, -10, 1, 0),
		Position = UDim2.fromOffset(5, 0),
		ZIndex = 62,
		Parent = badge,
	})
	local arrow = label({
		Name = "Arrow",
		Text = "▼",
		Font = Kit.TitleFont,
		TextSize = 30,
		TextColor3 = Color3.fromRGB(255, 210, 60),
		TextStrokeTransparency = 0.2,
		TextXAlignment = Enum.TextXAlignment.Center,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Size = UDim2.fromOffset(36, 36),
		Position = UDim2.new(0.5, 0, 0, 56),
		ZIndex = 62,
		Parent = frame,
	})
	tween(scale, 0.4, { Scale = 1 }, Enum.EasingStyle.Back)
	FX.sound("questDone")
	table.insert(newHints, {
		target = target,
		highlight = highlight,
		frame = frame,
		scale = scale,
		arrow = arrow,
		started = os.clock(),
		isDone = isDone,
	})
end

function FX.clearNewHints()
	for _, hint in newHints do
		removeHint(hint, true)
	end
	table.clear(newHints)
end

RunService.RenderStepped:Connect(function()
	if #newHints == 0 or not layer then
		return
	end
	local camera = Workspace.CurrentCamera
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local size = layer.AbsoluteSize
	local bob = math.sin(os.clock() * 6) * 5
	for i = #newHints, 1, -1 do
		local hint = newHints[i]
		if hint.removed then
			table.remove(newHints, i)
			continue
		end
		local position = hintPosition(hint.target)
		local done = position == nil
			or os.clock() - hint.started > NEW_HINT_LIFETIME
			or (hint.isDone ~= nil and hint.isDone())
			or (root ~= nil and root:IsA("BasePart") and (root.Position - position).Magnitude < NEW_HINT_NEAR)
		if done then
			removeHint(hint)
			table.remove(newHints, i)
			continue
		end
		if camera and position then
			local point = camera:WorldToScreenPoint(position + Vector3.new(0, 4, 0))
			local p = Vector2.new(point.X, point.Y) - layer.AbsolutePosition
			if point.Z < 0 then
				p = size - p -- hinter der Kamera: Richtung spiegeln
			end
			local margin = 70
			local inside = point.Z > 0 and p.X > margin and p.X < size.X - margin and p.Y > margin and p.Y < size.Y - margin
			local frame, arrow = hint.frame, hint.arrow
			frame.Visible = true
			if inside then
				-- ueber dem Objekt, Pfeil zeigt nach unten
				frame.Position = UDim2.fromOffset(p.X, p.Y - 70 + bob)
				arrow.Rotation = 0
				arrow.Position = UDim2.new(0.5, 0, 0, 56)
			else
				-- am Bildschirmrand festhalten, Pfeil zeigt in die Richtung
				local center = size / 2
				local dir = p - center
				if dir.Magnitude < 1 then
					dir = Vector2.new(0, 1)
				end
				local half = center - Vector2.new(margin, margin)
				local factor = math.min(half.X / math.max(math.abs(dir.X), 1e-3), half.Y / math.max(math.abs(dir.Y), 1e-3))
				local edge = center + dir * math.min(factor, 1e6)
				frame.Position = UDim2.fromOffset(edge.X, edge.Y)
				arrow.Rotation = math.deg(math.atan2(-dir.X, dir.Y))
				local unit = dir.Unit
				arrow.Position = UDim2.new(0.5, unit.X * 46, 0.5, unit.Y * 46 + bob * 0.3)
			end
		end
	end
end)

-------------------------------------------------------------------------------
-- Hervorhebung eines UI-Elements (Tutorial): pulsierender Rahmen + Pfeil
-------------------------------------------------------------------------------
local highlights: { [GuiObject]: { frame: Frame, arrow: TextLabel } } = {}

function FX.highlight(target: GuiObject, enabled: boolean, arrowSide: string?)
	local existing = highlights[target]
	if not enabled then
		if existing then
			existing.frame:Destroy()
			existing.arrow:Destroy()
			highlights[target] = nil
		end
		return
	end
	if existing then
		return
	end
	local frame = new("Frame", {
		Name = "FXHighlight",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.new(1, 14, 1, 14),
		BackgroundTransparency = 1,
		ZIndex = 20,
		Parent = target,
	}, { Kit.corner(20), Kit.outline(4) })
	local side = arrowSide or "right"
	local arrow = label({
		Name = "FXArrow",
		Text = if side == "right" then "👈" elseif side == "left" then "👉" else "👇",
		TextSize = 40,
		TextXAlignment = Enum.TextXAlignment.Center,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Size = UDim2.fromOffset(48, 48),
		Position = if side == "right" then UDim2.new(1, 34, 0.5, 0) elseif side == "left" then UDim2.new(0, -34, 0.5, 0) else UDim2.new(0.5, 0, 0, -34),
		ZIndex = 21,
		Parent = target,
	})
	highlights[target] = { frame = frame, arrow = arrow }
end

RunService.RenderStepped:Connect(function()
	if next(highlights) == nil then
		return
	end
	local t = os.clock()
	local wave = (math.sin(t * 5) + 1) / 2
	for target, h in highlights do
		if not target.Parent then
			h.frame:Destroy()
			h.arrow:Destroy()
			highlights[target] = nil
		else
			local stroke = h.frame:FindFirstChildOfClass("UIStroke")
			if stroke then
				stroke.Transparency = wave * 0.6
			end
			h.frame.Size = UDim2.new(1, 12 + wave * 8, 1, 12 + wave * 8)
			local base = h.arrow.Position
			local offset = math.sin(t * 6) * 6
			if h.arrow.Text == "👇" then
				h.arrow.Position = UDim2.new(base.X.Scale, base.X.Offset, 0, -34 + offset)
			elseif h.arrow.Text == "👈" then
				h.arrow.Position = UDim2.new(1, 34 + offset, 0.5, 0)
			else
				h.arrow.Position = UDim2.new(0, -34 - offset, 0.5, 0)
			end
		end
	end
end)

-------------------------------------------------------------------------------
-- Bau-Animation
-------------------------------------------------------------------------------
-- Teile, die schon von KebabWorldFX bewegt werden (Spiesse, Rotoren, Baender),
-- werden nicht zusaetzlich animiert.
local function animatedElsewhere(part: BasePart): boolean
	if part:HasTag("KebabBeltItem") then
		return true
	end
	local ancestor = part.Parent
	while ancestor and ancestor:IsA("Model") do
		if ancestor:HasTag("KebabSpit") or ancestor:HasTag("KebabRotor") then
			return true
		end
		ancestor = ancestor.Parent
	end
	return false
end

local running: { [Instance]: () -> () } = {}
-- Zielposition aller Teile, die gerade animiert werden (fuer andere Skripte)
local restOf: { [BasePart]: CFrame } = setmetatable({}, { __mode = "k" }) :: any

-- Wo gehoert ein Teil hin? Waehrend einer Bau-Animation ist part.CFrame noch
-- verschoben – andere Skripte (Mitarbeiter, Tueren) lesen deshalb hier.
function FX.restCFrame(part: BasePart): CFrame
	return restOf[part] or part.CFrame
end

-- Laufende Animation sofort beenden (alles an den richtigen Platz)
function FX.finishBuild(model: Instance)
	local finish = running[model]
	if finish then
		finish()
	end
end

function FX.isBuilding(model: Instance): boolean
	return running[model] ~= nil
end

--[[
	Laesst die neuen Teile (Attribut Built == seq) eines Modells entstehen.

	style "building" / "decor" (Einflug): Die Teile fliegen von "origin"
	(Position des Besitzers) in einem Bogen und mit Drehung heran, schweben
	kurz ueber ihrem Platz und fallen dann alle gemeinsam an ihre Stelle
	("Plumps"). Ist der Besitzer weit weg, kommen sie von oben.
	style "worker": Figur steigt mit Funkeln aus dem Boden.

	Es wird nur LocalTransparencyModifier (rein lokal) veraendert, nie die
	echte Transparenz. Waehrend des Flugs halten unsichtbare Kopien die
	Kollision am Zielort (niemand laeuft durch ein entstehendes Gebaeude).
	Am Ende steht jedes Teil exakt dort, wo der Server es gebaut hat.
	Rueckgabe: Dauer in Sekunden (0 = nichts zu tun)
]]
local MAX_FLYING = 140 -- mehr Teile fliegen nicht (die uebrigen blenden am Platz ein)
local ORIGIN_RANGE = 160 -- weiter weg: Teile kommen von oben statt vom Spieler

local function cubicOut(t: number): number
	local u = 1 - t
	return 1 - u * u * u
end

local function quartIn(t: number): number
	return t * t * t * t
end

local function bezier(t: number, a: Vector3, c: Vector3, b: Vector3): Vector3
	local u = 1 - t
	return a * (u * u) + c * (2 * u * t) + b * (t * t)
end

-- unsichtbare Kollisions-Kopie am Zielort (ohne Kinder, Tags und Attribute)
local function makeGhost(part: BasePart, goal: CFrame): BasePart?
	local ok, ghost = pcall(function()
		return part:Clone()
	end)
	if not ok or not ghost then
		return nil
	end
	ghost:ClearAllChildren()
	for _, tag in ghost:GetTags() do
		ghost:RemoveTag(tag)
	end
	for name in ghost:GetAttributes() do
		ghost:SetAttribute(name, nil)
	end
	ghost.Name = "BuildGhost"
	ghost.Anchored = true
	ghost.CanCollide = true
	ghost.CanQuery = false
	ghost.CanTouch = false
	ghost.CastShadow = false
	ghost.Transparency = 1
	ghost.CFrame = goal
	ghost.Parent = FX.folder()
	return ghost
end

function FX.animateBuild(model: Model, seq: number, style: string?, origin: Vector3?): number
	FX.finishBuild(model)
	local parts = {}
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") and d:GetAttribute("Built") == seq and not animatedElsewhere(d) then
			table.insert(parts, d)
		end
	end
	if #parts == 0 then
		return 0
	end
	local minY, maxY = math.huge, -math.huge
	local sum = Vector3.zero
	local minX, maxX, minZ, maxZ = math.huge, -math.huge, math.huge, -math.huge
	for _, p in parts do
		local pos = p.Position
		minY = math.min(minY, pos.Y - p.Size.Y / 2)
		maxY = math.max(maxY, pos.Y + p.Size.Y / 2)
		minX, maxX = math.min(minX, pos.X), math.max(maxX, pos.X)
		minZ, maxZ = math.min(minZ, pos.Z), math.max(maxZ, pos.Z)
		sum += pos
	end
	local center = sum / #parts
	if not visibleAt(center) then
		return 0
	end
	style = style or "building"
	local reduced = FX.reduced()
	local worker = style == "worker"
	local ground = Vector3.new(center.X, minY, center.Z)
	local radius = math.clamp(math.max(maxX - minX, maxZ - minZ) / 2, 3, 45)

	-- Zeitplan (Sekunden)
	local fly = if reduced or worker then 0 else 1.0 -- Flugdauer je Teil
	local stagger = if reduced or worker then 0 else 0.5 -- Teile starten nacheinander
	local dropStart = if reduced then 0.25 elseif worker then 0.12 else 1.5
	local dropTime = if reduced then 0.2 elseif worker then 0.35 else 0.4
	local total = dropStart + dropTime
	local float = if worker then -3.5 else 2 -- Hoehe ueber (unter) dem Ziel vor dem "Plumps"

	if origin == nil or (origin - center).Magnitude > ORIGIN_RANGE then
		origin = Vector3.new(center.X, maxY + 45, center.Z)
	end

	-- Teile vorbereiten
	local entries = {}
	local movers = {}
	local hidden = {}
	local ghosts = {}
	for _, p in parts do
		local cf = p.CFrame
		local entry = { part = p, cf = cf, collide = p.CanCollide, modifier = p.LocalTransparencyModifier, mover = false }
		restOf[p] = cf
		table.insert(entries, entry)
		if p.Transparency < 0.98 then
			table.insert(movers, entry)
		end
		for _, child in p:GetChildren() do
			if child:IsA("SurfaceGui") or child:IsA("BillboardGui") or child:IsA("Light") or child:IsA("ParticleEmitter") then
				table.insert(hidden, { instance = child, enabled = (child :: any).Enabled })
				;(child :: any).Enabled = false
			elseif child:IsA("Decal") then
				table.insert(hidden, { instance = child, modifier = child.LocalTransparencyModifier })
				child.LocalTransparencyModifier = 1
			end
		end
		p.LocalTransparencyModifier = 1
	end
	-- nur die groessten Teile fliegen, kleine Details blenden am Platz ein
	table.sort(movers, function(a, b)
		local sa, sb = a.part.Size, b.part.Size
		return sa.X * sa.Y * sa.Z > sb.X * sb.Y * sb.Z
	end)
	for i = #movers, MAX_FLYING + 1, -1 do
		table.remove(movers, i)
	end
	-- von unten nach oben starten
	table.sort(movers, function(a, b)
		return a.cf.Position.Y < b.cf.Position.Y
	end)
	for i, entry in movers do
		entry.mover = true
	end
	-- kleine sichtbare Teile, die nicht fliegen, blenden am Platz ein
	local faders = {}
	for _, entry in entries do
		if not entry.mover and entry.part.Transparency < 0.98 then
			table.insert(faders, entry)
		end
	end
	for i, entry in movers do
		entry.start = (i - 1) / math.max(#movers - 1, 1) * stagger
		entry.float = entry.cf + Vector3.new(0, float, 0)
		if fly > 0 then
			local floatPos = entry.float.Position
			entry.from = origin + Vector3.new(rng:NextNumber(-3, 3), rng:NextNumber(-3, 3), rng:NextNumber(-3, 3))
			entry.fromRot = CFrame.Angles(rng:NextNumber(-math.pi, math.pi), rng:NextNumber(-math.pi, math.pi), rng:NextNumber(-math.pi, math.pi))
			entry.goalRot = entry.cf.Rotation
			local flat = Vector3.new(floatPos.X - entry.from.X, 0, floatPos.Z - entry.from.Z).Magnitude
			entry.control = Vector3.new((entry.from.X + floatPos.X) / 2, math.max(entry.from.Y, floatPos.Y) + math.min(flat * 0.5, 40), (entry.from.Z + floatPos.Z) / 2)
			entry.part.CFrame = CFrame.new(entry.from) * entry.fromRot
		else
			entry.part.CFrame = entry.float
		end
		if entry.collide then
			entry.part.CanCollide = false
			local ghost = makeGhost(entry.part, entry.cf)
			if ghost then
				table.insert(ghosts, ghost)
			end
		end
	end

	local connection: RBXScriptConnection? = nil
	local finished = false
	local function finish()
		if finished then
			return
		end
		finished = true
		running[model] = nil
		if connection then
			connection:Disconnect()
		end
		for _, entry in entries do
			restOf[entry.part] = nil
			if entry.part.Parent then
				entry.part.CFrame = entry.cf
				entry.part.LocalTransparencyModifier = entry.modifier
				entry.part.CanCollide = entry.collide
			end
		end
		for _, h in hidden do
			if h.instance.Parent then
				if h.modifier ~= nil then
					(h.instance :: any).LocalTransparencyModifier = h.modifier
				else
					(h.instance :: any).Enabled = h.enabled
				end
			end
		end
		for _, ghost in ghosts do
			ghost:Destroy()
		end
	end
	running[model] = finish

	local started = os.clock()
	local function step()
		local t = os.clock() - started
		if t >= total then
			finish()
			if not worker then
				FX.burst(Vector3.new(center.X, maxY + 1, center.Z), Color3.fromRGB(255, 220, 90), 30, 14)
				FX.ring(ground + Vector3.new(0, 0.4, 0), Color3.fromRGB(120, 255, 140), radius * 1.4, 0.7)
				FX.dust(ground, radius)
			end
			FX.sound("buildDone")
			return
		end
		if t >= dropStart then
			-- alle gemeinsam an ihren Platz fallen lassen (Mitarbeiter: weich aus dem Boden)
			local k = math.clamp((t - dropStart) / dropTime, 0, 1)
			local a = if worker then cubicOut(k) else quartIn(k)
			for _, entry in movers do
				if entry.part.Parent then
					entry.part.CFrame = entry.float:Lerp(entry.cf, a)
					entry.part.LocalTransparencyModifier = 0
				end
			end
		else
			for _, entry in movers do
				local p = entry.part
				if p.Parent and t >= entry.start then
					if fly > 0 and t - entry.start < fly then
						local k = cubicOut((t - entry.start) / fly)
						p.CFrame = CFrame.new(bezier(k, entry.from, entry.control, entry.float.Position)) * entry.fromRot:Lerp(entry.goalRot, k)
						p.LocalTransparencyModifier = 1 - k
					else
						p.CFrame = entry.float
						p.LocalTransparencyModifier = if fly > 0 then 0 else 1 - math.clamp(t / dropStart, 0, 1)
					end
				end
			end
		end
		-- kleine Teile (nicht fliegend) blenden waehrenddessen am Platz ein
		local fade = math.clamp(t / total, 0, 1)
		for _, entry in faders do
			if entry.part.Parent then
				entry.part.LocalTransparencyModifier = 1 - fade
			end
		end
	end
	connection = RunService.RenderStepped:Connect(step)
	step()

	FX.sound("build")
	if worker then
		FX.burst(center + Vector3.new(0, 2, 0), Color3.fromRGB(255, 230, 120), 24, 10)
		FX.ring(ground + Vector3.new(0, 0.3, 0), Color3.fromRGB(255, 210, 80), 4, 0.5)
	end
	return total
end

-- Ruhelage eines Pad-Teils: beim ersten Kontakt gemerkt, damit Druecken,
-- Ablehnen und Erscheinen sich nicht gegenseitig verschieben (kein "Absinken")
local homes: { [BasePart]: CFrame } = setmetatable({}, { __mode = "k" }) :: any
local function homeOf(part: BasePart): CFrame
	local cf = homes[part]
	if not cf then
		cf = part.CFrame
		homes[part] = cf
	end
	return cf
end

-- Pad wird gedrueckt (sofortige Rueckmeldung, noch bevor der Server antwortet)
local pressing: { [BasePart]: boolean } = {}
function FX.padPress(button: BasePart)
	if pressing[button] then
		return
	end
	pressing[button] = true
	local base = homeOf(button)
	tween(button, 0.08, { CFrame = base - Vector3.new(0, 0.2, 0) })
	FX.ring(button.Position + Vector3.new(0, 0.3, 0), Color3.fromRGB(140, 255, 160), 5, 0.4)
	FX.sound("padStep")
	task.delay(0.22, function()
		if button.Parent then
			tween(button, 0.15, { CFrame = base }, Enum.EasingStyle.Back)
		end
		task.wait(0.6)
		pressing[button] = nil
	end)
end

-- Kauf abgelehnt: Pad wackelt und leuchtet kurz rot
local DENIED_COLOR = Color3.fromRGB(220, 60, 50)
local denied: { [BasePart]: { color: Color3, count: number } } = {}
function FX.padDenied(model: Model)
	local button = model:FindFirstChild("Button")
	if not button or not button:IsA("BasePart") then
		return
	end
	-- mehrere Ablehnungen kurz hintereinander: Originalfarbe nur einmal merken
	local state = denied[button]
	if state then
		state.count += 1
	else
		state = { color = button.Color, count = 1 }
		denied[button] = state
	end
	local base = homeOf(button)
	button.Color = DENIED_COLOR
	FX.sound("denied")
	FX.ring(button.Position + Vector3.new(0, 0.3, 0), Color3.fromRGB(255, 80, 70), 5.5, 0.45)
	task.spawn(function()
		for i = 1, 6 do
			if not button.Parent then
				break
			end
			button.CFrame = base * CFrame.new((if i % 2 == 0 then 1 else -1) * 0.35, 0, 0)
			task.wait(0.05)
		end
		if button.Parent then
			button.CFrame = base
		end
		task.wait(0.4)
		state.count -= 1
		if state.count <= 0 then
			denied[button] = nil
			-- nur zuruecksetzen, wenn niemand die Farbe inzwischen geaendert hat
			if button.Parent and button.Color == DENIED_COLOR then
				button.Color = state.color
			end
		end
	end)
end

-- Neues Pad erscheint: Teile steigen aus dem Boden, Ring + "NEU"-Text
function FX.padAppear(model: Model)
	local parts = {}
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") and d.Parent == model then
			table.insert(parts, d)
		end
	end
	local base = model:FindFirstChild("Base")
	if not base or not base:IsA("BasePart") or not visibleAt(base.Position) then
		return
	end
	for _, p in parts do
		local cf = homeOf(p)
		local transparency = p.Transparency
		p.CFrame = cf - Vector3.new(0, 1.5, 0)
		p.Transparency = 1
		tween(p, 0.45, { CFrame = cf, Transparency = transparency }, Enum.EasingStyle.Back)
	end
	FX.ring(base.Position + Vector3.new(0, 0.5, 0), Color3.fromRGB(255, 220, 90), 7, 0.6)
	FX.floatText(base.Position + Vector3.new(0, 3, 0), "✨ NEU", Color3.fromRGB(255, 225, 90), 5)
end

return FX
