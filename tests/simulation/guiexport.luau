-- Exportiert die sichtbare Bildschirm-UI eines Spielers als JSON fuer uirender.html
-- Aufruf: __load(HERE .. "guiexport.luau", nil)(Sim)(player, "datei.json")
local Sim = ...

local function esc(s)
	s = tostring(s)
	s = string.gsub(s, '[%c"\\]', function(c)
		if c == "\n" then
			return "\\n"
		elseif c == '"' then
			return '\\"'
		elseif c == "\\" then
			return "\\\\"
		end
		return ""
	end)
	return '"' .. s .. '"'
end

local function num(n)
	if n ~= n or n == math.huge or n == -math.huge then
		return "0"
	end
	return string.format("%.4g", n)
end

local function color(c, default)
	c = c or default or { R = 0, G = 0, B = 0 }
	return string.format("[%d,%d,%d]", math.floor(c.R * 255 + 0.5), math.floor(c.G * 255 + 0.5), math.floor(c.B * 255 + 0.5))
end

local function udim2(u)
	return string.format("[%s,%s,%s,%s]", num(u.X.Scale), num(u.X.Offset), num(u.Y.Scale), num(u.Y.Offset))
end

local function enumName(e)
	return e and esc(e.Name) or "null"
end

local GUI_OBJECTS = { Frame = true, TextLabel = true, TextButton = true, TextBox = true, ImageLabel = true, ImageButton = true, ScrollingFrame = true, ViewportFrame = true, CanvasGroup = true }

local function node(inst)
	local c = inst.ClassName
	local f = { '"c":' .. esc(c), '"n":' .. esc(inst.Name) }
	local function add(k, v)
		table.insert(f, '"' .. k .. '":' .. v)
	end
	if GUI_OBJECTS[c] then
		if not inst.Visible then
			return nil
		end
		add("pos", udim2(inst.Position))
		add("size", udim2(inst.Size))
		add("ap", string.format("[%s,%s]", num(inst.AnchorPoint.X), num(inst.AnchorPoint.Y)))
		add("bg", color(inst.BackgroundColor3, { R = 0.64, G = 0.635, B = 0.647 }))
		add("bgt", num(inst.BackgroundTransparency))
		add("z", num(inst.ZIndex))
		add("lo", num(inst.LayoutOrder))
		add("rot", num(inst.Rotation))
		add("auto", enumName(inst.AutomaticSize))
		add("clip", tostring(inst.ClipsDescendants == true))
		if c == "TextLabel" or c == "TextButton" or c == "TextBox" then
			add("text", esc(inst.Text))
			add("tc", color(inst.TextColor3))
			add("tt", num(inst.TextTransparency))
			add("ts", num(inst.TextSize))
			add("scaled", tostring(inst.TextScaled == true))
			add("font", enumName(inst.Font))
			add("stt", num(inst.TextStrokeTransparency))
			add("stc", color(inst.TextStrokeColor3))
			add("xa", enumName(inst.TextXAlignment))
			add("ya", enumName(inst.TextYAlignment))
			add("wrap", tostring(inst.TextWrapped == true))
		end
		if c == "ImageLabel" or c == "ImageButton" then
			add("img", esc(inst.Image))
			add("ic", color(inst.ImageColor3, { R = 1, G = 1, B = 1 }))
			add("it", num(inst.ImageTransparency))
		end
	elseif c == "UICorner" then
		add("r", string.format("[%s,%s]", num(inst.CornerRadius.Scale), num(inst.CornerRadius.Offset)))
	elseif c == "UIStroke" then
		if inst.Enabled == false then
			return nil
		end
		add("col", color(inst.Color))
		add("th", num(inst.Thickness))
		add("tr", num(inst.Transparency))
		add("mode", enumName(inst.ApplyStrokeMode))
	elseif c == "UIGradient" then
		if inst.Enabled == false then
			return nil
		end
		local kps = {}
		local sequence = inst.Color
		if Sim.typeof(sequence) == "Color3" then
			sequence = { Keypoints = { sequence, sequence } } -- (Mock-Standardwert)
		end
		for _, k in sequence.Keypoints do
			local col = if Sim.typeof(k) == "Color3" then k else k.Value
			table.insert(kps, color(col))
		end
		add("cols", "[" .. table.concat(kps, ",") .. "]")
		add("rot", num(inst.Rotation))
	elseif c == "UIListLayout" then
		add("dir", enumName(inst.FillDirection))
		add("pad", string.format("[%s,%s]", num(inst.Padding.Scale), num(inst.Padding.Offset)))
		add("ha", enumName(inst.HorizontalAlignment))
		add("va", enumName(inst.VerticalAlignment))
	elseif c == "UIGridLayout" then
		add("cell", udim2(inst.CellSize))
		add("cpad", udim2(inst.CellPadding))
	elseif c == "UIPadding" then
		add("p", string.format("[%s,%s,%s,%s]", num(inst.PaddingTop.Offset), num(inst.PaddingRight.Offset), num(inst.PaddingBottom.Offset), num(inst.PaddingLeft.Offset)))
	elseif c == "UIScale" then
		add("s", num(inst.Scale))
	elseif c == "UIAspectRatioConstraint" then
		add("ar", num(inst.AspectRatio))
	else
		return nil
	end
	local kids = {}
	for _, child in inst:GetChildren() do
		local s = node(child)
		if s then
			table.insert(kids, s)
		end
	end
	if #kids > 0 then
		add("k", "[" .. table.concat(kids, ",") .. "]")
	end
	return "{" .. table.concat(f, ",") .. "}"
end

-- Anzeigen ueber Stationen (BillboardGuis) nebeneinander als feste Pixel-Karten
function Sim.exportBoards(player, fileName, names, width, height)
	width, height = width or 330, height or 205
	local kids = {}
	for i, name in names do
		local board = player.PlayerGui:FindFirstChild(name)
		local card = board and board:FindFirstChild("Card")
		local s = card and node(card)
		if s then
			table.insert(kids, string.format('{"c":"Frame","n":"Slot","pos":[0,%d,0,%d],"size":[0,%d,0,%d],"ap":[0,0],"bg":[0,0,0],"bgt":1,"z":1,"lo":0,"rot":0,"auto":"None","clip":false,"k":[%s]}', 20 + (i - 1) * (width + 24), 20, width, height, s))
		end
	end
	local w = 40 + #names * width + (#names - 1) * 24
	__write(HERE .. "shots/" .. fileName, string.format('{"w":%d,"h":%d,"guis":[{"n":"Boards","order":1,"inset":true,"k":[%s]}]}', w, height + 40, table.concat(kids, ",")))
	print("boards exported", fileName)
end

return function(player, fileName)
	local guis = {}
	for _, gui in player.PlayerGui:GetChildren() do
		if gui.ClassName == "ScreenGui" and gui.Enabled then
			local kids = {}
			for _, child in gui:GetChildren() do
				local s = node(child)
				if s then
					table.insert(kids, s)
				end
			end
			table.insert(guis, string.format('{"n":%s,"order":%s,"inset":%s,"k":[%s]}', esc(gui.Name), num(gui.DisplayOrder), tostring(gui.IgnoreGuiInset == true), table.concat(kids, ",")))
		end
	end
	local viewport = Sim.Workspace.CurrentCamera.ViewportSize
	__write(HERE .. "shots/" .. fileName, string.format('{"w":%s,"h":%s,"guis":[%s]}', num(viewport.X), num(viewport.Y), table.concat(guis, ",")))
	print("gui exported", fileName)
end
