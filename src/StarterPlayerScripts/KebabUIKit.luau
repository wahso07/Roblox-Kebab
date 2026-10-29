--[[
	KebabUIKit  (ModuleScript)
	Ort: StarterPlayer > StarterPlayerScripts > KebabUIKit

	Einheitlicher UI-Baukasten fuer alle Menues im kraeftigen Cartoon-Stil:
	  * Farben/Schriften (Theme): satte Farben, dicke schwarze Konturen,
	    runde Schrift (Fredoka One) mit Umriss
	  * 3D-Knoepfe mit Kante, Glanz und Druck-Animation
	  * Panels, Karten, Fortschrittsbalken, Chips, Symbol-Kacheln
	  * Automatische Skalierung (iPad, Handy, PC)

	Wichtig (Roblox-Eigenheit): Ein UIGradient MULTIPLIZIERT die Hintergrund-
	farbe und faerbt auch Text ein. Deshalb bekommt jedes Objekt mit Verlauf
	automatisch einen weissen Hintergrund (Verlauf = echte Farben), und Text-
	Objekte bekommen nie einen Verlauf (sonst waere die Schrift eingefaerbt).
]]

local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Kit = {}

Kit.Theme = {
	Panel = Color3.fromRGB(36, 42, 86),
	PanelTop = Color3.fromRGB(62, 74, 140),
	Card = Color3.fromRGB(54, 64, 124),
	CardTop = Color3.fromRGB(80, 96, 172),
	Inset = Color3.fromRGB(20, 24, 54),
	Gold = Color3.fromRGB(255, 212, 40),
	Red = Color3.fromRGB(240, 56, 56),
	DarkRed = Color3.fromRGB(215, 35, 45),
	Green = Color3.fromRGB(50, 205, 60),
	Orange = Color3.fromRGB(255, 145, 25),
	Blue = Color3.fromRGB(35, 145, 255),
	Purple = Color3.fromRGB(160, 75, 250),
	Teal = Color3.fromRGB(20, 195, 185),
	Pink = Color3.fromRGB(250, 75, 155),
	Gray = Color3.fromRGB(125, 130, 150),
	Text = Color3.fromRGB(255, 255, 255),
	SubText = Color3.fromRGB(226, 232, 255),
	Money = Color3.fromRGB(120, 255, 90),
	Shadow = Color3.fromRGB(0, 0, 0),
}
local T = Kit.Theme
Kit.Outline = Color3.fromRGB(18, 16, 30) -- Farbe aller Cartoon-Konturen
Kit.TitleFont = Enum.Font.FredokaOne
Kit.BoldFont = Enum.Font.FredokaOne
Kit.BodyFont = Enum.Font.GothamBold

-------------------------------------------------------------------------------
-- Grundbausteine
-------------------------------------------------------------------------------
local function isText(instance: Instance): boolean
	return instance:IsA("TextLabel") or instance:IsA("TextButton") or instance:IsA("TextBox")
end

local function keypointColor(k: any): Color3
	return if typeof(k) == "Color3" then k else k.Value
end

-- Verlauf richtig anwenden (siehe Kopfkommentar)
local function fixGradient(gradient: UIGradient)
	local parent = gradient.Parent
	if not parent or not parent:IsA("GuiObject") then
		return
	end
	if isText(parent) then
		local points = gradient.Color.Keypoints
		local top, bottom = keypointColor(points[1]), keypointColor(points[#points])
		parent.BackgroundColor3 = top:Lerp(bottom, 0.5)
		gradient:Destroy()
	else
		parent.BackgroundColor3 = Color3.new(1, 1, 1)
	end
end

function Kit.new(className: string, props: { [string]: any }?, children: { Instance }?): any
	local instance = Instance.new(className)
	if props then
		for key, value in props do
			if key ~= "Parent" then
				(instance :: any)[key] = value
			end
		end
	end
	if children then
		for _, child in children do
			child.Parent = instance
			if child:IsA("UIGradient") then
				fixGradient(child)
			end
		end
	end
	if props and props.Parent then
		instance.Parent = props.Parent
	end
	return instance
end
local new = Kit.new

function Kit.corner(radius: number): UICorner
	return new("UICorner", { CornerRadius = UDim.new(0, radius) })
end

function Kit.stroke(color: Color3, thickness: number, transparency: number?): UIStroke
	return new("UIStroke", { Color = color, Thickness = thickness, Transparency = transparency or 0, ApplyStrokeMode = Enum.ApplyStrokeMode.Border, LineJoinMode = Enum.LineJoinMode.Round })
end

-- dicke schwarze Cartoon-Kontur um einen Rahmen
function Kit.outline(thickness: number?): UIStroke
	return Kit.stroke(Kit.Outline, thickness or 3)
end

-- Umriss um die Schrift eines Textes
function Kit.textOutline(target: GuiObject, thickness: number, transparency: number?): UIStroke
	return new("UIStroke", { Color = Kit.Outline, Thickness = thickness, Transparency = transparency or 0, ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual, LineJoinMode = Enum.LineJoinMode.Round, Parent = target })
end

function Kit.pad(px: number): UIPadding
	return new("UIPadding", { PaddingTop = UDim.new(0, px), PaddingBottom = UDim.new(0, px), PaddingLeft = UDim.new(0, px), PaddingRight = UDim.new(0, px) })
end

-- senkrechter Verlauf: oben -> unten (echte Farben, siehe fixGradient)
function Kit.gradient(top: Color3, bottom: Color3): UIGradient
	local gradient = new("UIGradient", { Color = ColorSequence.new(top, bottom), Rotation = 90 })
	-- auch wenn der Verlauf spaeter per .Parent eingehaengt wird
	gradient:GetPropertyChangedSignal("Parent"):Connect(function()
		fixGradient(gradient)
	end)
	return gradient
end

function Kit.lighten(color: Color3, amount: number): Color3
	return color:Lerp(Color3.new(1, 1, 1), amount)
end

function Kit.darken(color: Color3, amount: number): Color3
	return color:Lerp(Color3.new(0, 0, 0), amount)
end

-- Text mit Umriss: runde Schriften bekommen eine dicke Kontur, Fliesstext eine feine
function Kit.label(props: { [string]: any }): TextLabel
	local defaults = {
		BackgroundTransparency = 1,
		Font = Kit.BodyFont,
		TextColor3 = T.Text,
		TextSize = 18,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Center,
	}
	local outline = props.Outline
	for key, value in props do
		if key ~= "Outline" then
			defaults[key] = value
		end
	end
	local label = new("TextLabel", defaults)
	if outline ~= false then
		local size = if label.TextScaled then 24 else label.TextSize
		if label.Font == Enum.Font.FredokaOne then
			Kit.textOutline(label, if type(outline) == "number" then outline else math.clamp(size / 9, 1.5, 3.5))
		else
			Kit.textOutline(label, if type(outline) == "number" then outline else 1.2, 0.25)
		end
	end
	return label
end

function Kit.tween(instance: Instance, time: number, goal: { [string]: any }, style: Enum.EasingStyle?, direction: Enum.EasingDirection?)
	local t = TweenService:Create(instance, TweenInfo.new(time, style or Enum.EasingStyle.Quad, direction or Enum.EasingDirection.Out), goal)
	t:Play()
	return t
end

-- Harter Cartoon-Schatten hinter einem Element (dunkle, versetzte Flaeche)
function Kit.shadow(target: GuiObject, offset: number, radius: number, transparency: number?)
	local holder = target.Parent
	local s = new("Frame", {
		Name = target.Name .. "Shadow",
		AnchorPoint = target.AnchorPoint,
		Position = target.Position + UDim2.fromOffset(0, offset),
		Size = target.Size,
		BackgroundColor3 = T.Shadow,
		BackgroundTransparency = transparency or 0.4,
		ZIndex = math.max(0, target.ZIndex - 1),
		Visible = target.Visible,
		Parent = holder,
	}, { Kit.corner(radius) })
	target:GetPropertyChangedSignal("Visible"):Connect(function()
		s.Visible = target.Visible
	end)
	target:GetPropertyChangedSignal("Position"):Connect(function()
		s.Position = target.Position + UDim2.fromOffset(0, offset)
	end)
	target:GetPropertyChangedSignal("Size"):Connect(function()
		s.Size = target.Size
	end)
	-- skaliertes Ziel (eigene UIScale): Schatten mitskalieren
	local targetScale = target:FindFirstChildOfClass("UIScale")
	if targetScale then
		local shadowScale = new("UIScale", { Scale = targetScale.Scale, Parent = s })
		targetScale:GetPropertyChangedSignal("Scale"):Connect(function()
			shadowScale.Scale = targetScale.Scale
		end)
	end
	return s
end

-- Symbol auf einer farbigen Kachel (abgerundetes Quadrat mit Kontur und Glanz)
function Kit.iconCircle(parent: Instance, icon: string, color: Color3, size: number, position: UDim2, zIndex: number?): Frame
	local tile = new("Frame", {
		Size = UDim2.fromOffset(size, size),
		Position = position,
		BackgroundColor3 = color,
		ZIndex = zIndex or 1,
		Parent = parent,
	}, { Kit.corner(math.floor(size * 0.3)), Kit.gradient(Kit.lighten(color, 0.3), color), Kit.outline(if size >= 40 then 3 else 2) })
	Kit.label({ Text = icon, TextSize = math.floor(size * 0.6), TextXAlignment = Enum.TextXAlignment.Center, Size = UDim2.fromScale(1, 1), ZIndex = (zIndex or 1) + 1, Outline = false, Parent = tile })
	return tile
end

--[[
	3D-Knopf im Cartoon-Stil: dunkle Kante mit schwarzer Kontur, farbige
	Oberseite mit Glanzstreifen, weisse runde Schrift mit Umriss.
	Beim Druecken senkt sich die Oberseite. enabled = false -> grau, ohne Wirkung.
	Rueckgabe: Oberseite (TextButton) und Steuerung { SetEnabled, SetText, SetColor, Face, Holder }
]]
function Kit.button(props: { [string]: any }, onClick: () -> ()): (TextButton, any)
	local color = props.Color or T.Green
	local size = props.Size or UDim2.fromOffset(160, 48)
	local zIndex = props.ZIndex or 1
	local radius = props.Radius or 14
	local holder = new("Frame", {
		Name = props.Name or "Button",
		AnchorPoint = props.AnchorPoint or Vector2.zero,
		Position = props.Position or UDim2.new(),
		Size = size,
		BackgroundTransparency = 1,
		LayoutOrder = props.LayoutOrder or 0,
		ZIndex = zIndex,
		Parent = props.Parent,
	})
	local lip = new("Frame", {
		Name = "Lip",
		Size = UDim2.new(1, 0, 1, 0),
		BackgroundColor3 = Kit.darken(color, 0.45),
		ZIndex = zIndex,
		Parent = holder,
	}, { Kit.corner(radius), Kit.outline(3) })
	local textSize = props.TextSize or 20
	local button = new("TextButton", {
		Name = "Face",
		AutoButtonColor = false,
		Size = UDim2.new(1, 0, 1, -6),
		Position = UDim2.fromOffset(0, 0),
		BackgroundColor3 = color,
		Text = props.Text or "",
		Font = props.Font or Kit.TitleFont,
		TextSize = textSize,
		TextColor3 = T.Text,
		TextWrapped = true,
		ZIndex = zIndex + 1,
		Parent = holder,
	}, { Kit.corner(radius) })
	Kit.textOutline(button, math.clamp(textSize / 8, 1.5, 3))
	-- Glanzstreifen oben (leicht transparent, liegt ueber der Flaeche)
	local shine = new("Frame", {
		Name = "Shine",
		Size = UDim2.new(1, -10, 0.4, 0),
		Position = UDim2.fromOffset(5, 3),
		BackgroundColor3 = Color3.new(1, 1, 1),
		BackgroundTransparency = 0.8,
		ZIndex = zIndex + 1,
		Parent = button,
	}, { Kit.corner(math.max(4, radius - 4)) })
	local enabled = props.Enabled ~= false
	local function paint(c: Color3)
		button.BackgroundColor3 = c
		lip.BackgroundColor3 = Kit.darken(c, 0.45)
	end
	local function refresh()
		paint(enabled and color or T.Gray)
		button.TextTransparency = enabled and 0 or 0.2
		shine.Visible = enabled
	end
	refresh()
	button.MouseButton1Down:Connect(function()
		if enabled then
			Kit.tween(button, 0.06, { Position = UDim2.fromOffset(0, 4) })
		end
	end)
	local function release()
		Kit.tween(button, 0.1, { Position = UDim2.fromOffset(0, 0) })
	end
	button.MouseButton1Up:Connect(release)
	button.MouseLeave:Connect(release)
	button.Activated:Connect(function()
		if enabled then
			onClick()
		end
	end)
	-- Instanzen koennen keine eigenen Felder tragen -> Steuerung als 2. Rueckgabewert
	local api = { Face = button, Holder = holder }
	holder:SetAttribute("Enabled", enabled)
	function api.SetEnabled(value: boolean)
		enabled = value
		holder:SetAttribute("Enabled", value)
		refresh()
	end
	function api.SetText(text: string)
		button.Text = text
	end
	function api.SetColor(c: Color3)
		color = c
		refresh()
	end
	return button, api
end

-- Fortschrittsbalken; Rueckgabe: Frame + Funktion set(fraction, text?)
function Kit.progressBar(parent: Instance, position: UDim2, size: UDim2, color: Color3, zIndex: number?)
	local back = new("Frame", {
		Position = position,
		Size = size,
		BackgroundColor3 = T.Inset,
		ZIndex = zIndex or 1,
		Parent = parent,
	}, { Kit.corner(8), Kit.outline(2) })
	local fill = new("Frame", {
		Size = UDim2.fromScale(0, 1),
		BackgroundColor3 = color,
		ZIndex = (zIndex or 1) + 1,
		Parent = back,
	}, { Kit.corner(8), Kit.gradient(Kit.lighten(color, 0.35), color) })
	local text = Kit.label({
		Text = "",
		Font = Kit.BoldFont,
		TextSize = 13,
		TextXAlignment = Enum.TextXAlignment.Center,
		Size = UDim2.fromScale(1, 1),
		ZIndex = (zIndex or 1) + 2,
		Outline = 1.5,
		Parent = back,
	})
	local function set(fraction: number, label: string?)
		fraction = math.clamp(fraction, 0, 1)
		Kit.tween(fill, 0.25, { Size = UDim2.fromScale(fraction, 1) })
		fill.Visible = fraction > 0.001
		text.Text = label or ""
	end
	return back, set
end

-- kleiner farbiger "Chip" (z. B. Seltenheit)
function Kit.chip(parent: Instance, text: string, color: Color3, position: UDim2, zIndex: number?): Frame
	local chip = new("Frame", {
		Position = position,
		Size = UDim2.fromOffset(0, 24),
		AutomaticSize = Enum.AutomaticSize.X,
		BackgroundColor3 = color,
		ZIndex = zIndex or 1,
		Parent = parent,
	}, { Kit.corner(12), Kit.outline(2), new("UIPadding", { PaddingLeft = UDim.new(0, 10), PaddingRight = UDim.new(0, 10) }) })
	Kit.label({ Text = text, Font = Kit.BoldFont, TextSize = 14, AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, 24), ZIndex = (zIndex or 1) + 1, Outline = 1.5, Parent = chip })
	return chip
end

-------------------------------------------------------------------------------
-- Skalierung
-------------------------------------------------------------------------------
local scales = {}
Kit.scale = 1
Kit.userScale = 1
local callbacks = {}

function Kit.addScale(target: GuiObject): UIScale
	local s = new("UIScale", { Scale = Kit.scale, Parent = target })
	table.insert(scales, s)
	return s
end

function Kit.onScale(callback: (number) -> ())
	table.insert(callbacks, callback)
end

function Kit.updateScale()
	local camera = Workspace.CurrentCamera
	if not camera then
		return
	end
	local viewport = camera.ViewportSize
	-- Basisgroesse 1100 x 720: iPad ~1.0, Handy (quer) ~0.55
	local base = math.min(viewport.X / 1100, viewport.Y / 720)
	Kit.scale = math.clamp(base, 0.55, 1.25) * Kit.userScale
	for i = #scales, 1, -1 do
		local s = scales[i]
		if s.Parent then
			s.Scale = Kit.scale
		else
			table.remove(scales, i)
		end
	end
	for _, callback in callbacks do
		callback(Kit.scale)
	end
end

return Kit
