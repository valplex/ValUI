--[[
	Val UI - Reusable UI Library
	ModuleScript. Put in ReplicatedStorage.

	Horizontal-tab layout styled after Rayfield Gen2, with an animated
	Christmas scene (snow, snowmen, trees, lights) behind the content.

	Usage:
		local ValUI = require(game.ReplicatedStorage.ValUI)

		local window = ValUI.Window({
			title = "My Menu",
			subtitle = "Optional small line",   -- optional
			theme = "Christmas",                -- default. "Default" = plain dark
			size = {475, 500},                  -- optional
			tabs = {
				{ name = "Home" },
				{ name = "Settings", icon = "rbxassetid://..." }, -- icon optional, image ids only
			},
		})

		window:SetTabCallback("Home", function(content)
			-- content is a ScrollingFrame. Add rows to it:
			ValUI.Row(content, {
				name = "Item Name",
				sub = "Description here",
				status = "Active",
				color = ValUI.Colors.Green,
				btn = "Go",
				action = function(setStatus) setStatus("Done", ValUI.Colors.Green) end,
			})
		end)

		window:SwitchTab("Home")
]]

local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")

local ValUI = {}
ValUI.Version = "1.0.0"

local rgb = Color3.fromRGB
local WHITE = Color3.new(1, 1, 1)

----------------------------------------------------------------
-- Theme
----------------------------------------------------------------
ValUI.Colors = {
	BG         = rgb(16, 16, 16),
	Sidebar    = rgb(24, 24, 24),
	Surface    = rgb(32, 32, 32),
	Accent     = rgb(23, 153, 110),
	Green      = rgb(60, 200, 120),
	Red        = rgb(220, 60, 80),
	Yellow     = rgb(240, 200, 60),
	Purple     = rgb(180, 100, 255),
	Orange     = rgb(240, 150, 50),
	Cyan       = rgb(60, 200, 220),
	Pink       = rgb(220, 100, 180),
	Text       = rgb(255, 255, 255),
	Dim        = rgb(165, 165, 172),
	Divider    = rgb(52, 52, 52),
	TabHover   = rgb(50, 50, 50),
	TabActive  = rgb(60, 60, 60),
}

ValUI.Fonts = {
	Bold   = Enum.Font.BuilderSansBold,
	Medium = Enum.Font.BuilderSansMedium,
	Normal = Enum.Font.BuilderSans,
}

ValUI.Themes = {
	Default = {
		Window            = ColorSequence.new(rgb(10, 10, 10), rgb(25, 25, 25)),
		Element           = rgb(32, 32, 32),
		ElementHover      = rgb(42, 42, 42),
		ElementAlpha      = 0,
		ElementStroke     = rgb(48, 48, 48),
		Tab               = ColorSequence.new(rgb(50, 50, 50), rgb(35, 35, 35)),
		TabStroke         = ColorSequence.new(rgb(95, 95, 95), rgb(50, 50, 50)),
		TabSelected       = ColorSequence.new(rgb(50, 50, 50), rgb(35, 35, 35)),
		TabSelectedStroke = ColorSequence.new(rgb(95, 95, 95), rgb(50, 50, 50)),
		HeaderAlpha       = 0.5,
	},
	Christmas = {
		Window            = ColorSequence.new(rgb(8, 13, 30), rgb(30, 46, 80)),
		Element           = rgb(20, 26, 42),
		ElementHover      = rgb(32, 41, 64),
		ElementAlpha      = 0.14,
		ElementStroke     = rgb(68, 84, 120),
		Tab               = ColorSequence.new(rgb(70, 86, 122), rgb(46, 58, 88)),
		TabStroke         = ColorSequence.new(rgb(130, 150, 190), rgb(70, 86, 122)),
		TabSelected       = ColorSequence.new(rgb(214, 48, 62), rgb(150, 24, 38)),
		TabSelectedStroke = ColorSequence.new(rgb(255, 130, 138), rgb(190, 50, 62)),
		HeaderAlpha       = 0.2,
		Scene             = true,
	},
}
ValUI.DefaultTheme = "Christmas"

-- Rows only know their parent, so the window tags its content with the theme name
local function themeOf(parent)
	local name = parent and parent:GetAttribute("ValUITheme")
	return ValUI.Themes[name or ValUI.DefaultTheme] or ValUI.Themes.Default
end

----------------------------------------------------------------
-- Animation helper
----------------------------------------------------------------
-- Applies instantly outside a running game, or when the player prefers reduced motion
local function animated()
	return RunService:IsRunning() and not GuiService.ReducedMotionEnabled
end

local function tween(inst, duration, goal, style, direction)
	if not animated() then
		for k, v in goal do inst[k] = v end
		return nil
	end
	local t = TweenService:Create(inst, TweenInfo.new(
		duration,
		style or Enum.EasingStyle.Quint,
		direction or Enum.EasingDirection.Out
	), goal)
	t:Play()
	return t
end

----------------------------------------------------------------
-- Low-level element builders
----------------------------------------------------------------

function ValUI.Corner(parent, radius)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, radius or 12)
	c.Parent = parent
	return c
end

function ValUI.Stroke(parent, color, thickness, transparency)
	local s = Instance.new("UIStroke")
	s.Color = color or ValUI.Colors.Divider
	s.Thickness = thickness or 1
	s.Transparency = transparency or 0
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Parent = parent
	return s
end

function ValUI.ListLayout(parent, padding, direction)
	local l = Instance.new("UIListLayout")
	l.Padding = UDim.new(0, padding or 3)
	l.FillDirection = direction or Enum.FillDirection.Vertical
	l.SortOrder = Enum.SortOrder.LayoutOrder
	l.Parent = parent
	return l
end

function ValUI.Padding(parent, top, right, bottom, left)
	local p = Instance.new("UIPadding")
	p.PaddingTop = UDim.new(0, top or 0)
	p.PaddingRight = UDim.new(0, right or 0)
	p.PaddingBottom = UDim.new(0, bottom or 0)
	p.PaddingLeft = UDim.new(0, left or 0)
	p.Parent = parent
	return p
end

local function gradient(parent, color, rotation, transparency)
	local g = Instance.new("UIGradient")
	g.Color = color
	g.Rotation = rotation or 90
	if transparency then g.Transparency = transparency end
	g.Parent = parent
	return g
end

-- Purely cosmetic, so a client without UIShadow just goes without
local function shadow(parent, blur, transparency)
	pcall(function()
		local s = Instance.new("UIShadow")
		s.Color = Color3.new()
		s.BlurRadius = UDim.new(0, blur)
		s.Transparency = transparency
		s.Parent = parent
	end)
end

----------------------------------------------------------------
-- Label
----------------------------------------------------------------
function ValUI.Label(parent, props)
	props = props or {}
	local lbl = Instance.new("TextLabel")
	lbl.Name = props.name or "Label"
	lbl.Size = props.size or UDim2.new(1, 0, 0, 20)
	lbl.Position = props.position or UDim2.new(0, 0, 0, 0)
	lbl.BackgroundTransparency = 1
	lbl.BorderSizePixel = 0
	lbl.Text = props.text or ""
	lbl.TextColor3 = props.color or ValUI.Colors.Text
	lbl.TextTransparency = props.textTransparency or 0
	lbl.Font = props.font or ValUI.Fonts.Normal
	lbl.TextSize = props.textSize or 14
	lbl.TextXAlignment = props.align or Enum.TextXAlignment.Left
	lbl.TextTruncate = props.truncate and Enum.TextTruncate.AtEnd or Enum.TextTruncate.None
	if props.order then lbl.LayoutOrder = props.order end
	lbl.Parent = parent
	return lbl
end

----------------------------------------------------------------
-- Button
----------------------------------------------------------------
function ValUI.Button(parent, props)
	props = props or {}
	local btn = Instance.new("TextButton")
	btn.Name = props.name or "Button"
	btn.Size = props.size or UDim2.fromOffset(60, 28)
	btn.Position = props.position or UDim2.new(0, 0, 0, 0)
	btn.BackgroundColor3 = props.color or ValUI.Colors.Accent
	btn.BackgroundTransparency = props.transparency or 0
	btn.BorderSizePixel = 0
	btn.AutoButtonColor = false
	btn.Text = props.text or "Button"
	btn.TextColor3 = props.textColor or WHITE
	btn.Font = props.font or ValUI.Fonts.Medium
	btn.TextSize = props.textSize or 14
	if props.order then btn.LayoutOrder = props.order end
	btn.Parent = parent
	ValUI.Corner(btn, props.corner or 9)

	-- Press effect
	local scale = Instance.new("UIScale")
	scale.Parent = btn
	btn.MouseButton1Down:Connect(function() tween(scale, 0.12, { Scale = 0.93 }) end)
	btn.MouseButton1Up:Connect(function() tween(scale, 0.3, { Scale = 1 }, Enum.EasingStyle.Back) end)

	-- Hover effect. Without hoverColor, a light overlay is used so the button's
	-- own color can still be changed freely by the caller.
	if props.hoverColor then
		local base = btn.BackgroundColor3
		btn.MouseEnter:Connect(function() tween(btn, 0.25, { BackgroundColor3 = props.hoverColor }) end)
		btn.MouseLeave:Connect(function()
			tween(btn, 0.25, { BackgroundColor3 = base })
			tween(scale, 0.25, { Scale = 1 })
		end)
	else
		local glow = Instance.new("Frame")
		glow.Name = "Hover"
		glow.Size = UDim2.fromScale(1, 1)
		glow.BackgroundColor3 = WHITE
		glow.BackgroundTransparency = 1
		glow.BorderSizePixel = 0
		glow.Parent = btn
		ValUI.Corner(glow, props.corner or 9)
		btn.MouseEnter:Connect(function() tween(glow, 0.25, { BackgroundTransparency = 0.86 }) end)
		btn.MouseLeave:Connect(function()
			tween(glow, 0.25, { BackgroundTransparency = 1 })
			tween(scale, 0.25, { Scale = 1 })
		end)
	end

	if props.action then
		btn.MouseButton1Click:Connect(props.action)
	end

	return btn
end

----------------------------------------------------------------
-- Frame
----------------------------------------------------------------
function ValUI.Frame(parent, props)
	props = props or {}
	local f = Instance.new("Frame")
	f.Name = props.name or "Frame"
	f.Size = props.size or UDim2.new(1, 0, 0, 40)
	f.Position = props.position or UDim2.new(0, 0, 0, 0)
	f.BackgroundColor3 = props.color or ValUI.Colors.Surface
	f.BackgroundTransparency = props.transparent and 1 or 0
	f.BorderSizePixel = 0
	if props.order then f.LayoutOrder = props.order end
	f.Parent = parent

	if props.corner then ValUI.Corner(f, props.corner) end
	if props.stroke then ValUI.Stroke(f, props.strokeColor, props.strokeThickness) end

	return f
end

----------------------------------------------------------------
-- ScrollFrame
----------------------------------------------------------------
function ValUI.ScrollFrame(parent, props)
	props = props or {}
	local sf = Instance.new("ScrollingFrame")
	sf.Name = props.name or "ScrollFrame"
	sf.Size = props.size or UDim2.new(1, 0, 1, 0)
	sf.Position = props.position or UDim2.new(0, 0, 0, 0)
	sf.BackgroundColor3 = props.color or ValUI.Colors.BG
	sf.BackgroundTransparency = props.transparent and 1 or 0
	sf.BorderSizePixel = 0
	sf.ScrollBarThickness = props.scrollBar or 3
	sf.ScrollBarImageColor3 = props.scrollColor or ValUI.Colors.Dim
	sf.ScrollBarImageTransparency = 0.4
	sf.CanvasSize = UDim2.new(0, 0, 0, 0)
	sf.AutomaticCanvasSize = Enum.AutomaticSize.Y
	sf.ScrollingDirection = Enum.ScrollingDirection.Y
	if props.order then sf.LayoutOrder = props.order end
	sf.Parent = parent

	ValUI.ListLayout(sf, props.padding or 7)

	return sf
end

----------------------------------------------------------------
-- Row (the main data row from the menu)
----------------------------------------------------------------
function ValUI.Row(parent, data, order)
	data = data or {}
	local theme = themeOf(parent)
	local hasSub = data.sub ~= nil and data.sub ~= ""
	local rightSpace = data.btn and 178 or 112

	local row = ValUI.Frame(parent, {
		name = "Row",
		size = UDim2.new(1, 0, 0, data.height or 50),
		color = theme.Element,
		corner = 12,
		order = order,
	})
	row.BackgroundTransparency = theme.ElementAlpha
	local rowStroke = ValUI.Stroke(row, theme.ElementStroke, 1, 0.45)

	-- Name (centered when there is no subtitle)
	ValUI.Label(row, {
		name = "NameLabel",
		size = hasSub and UDim2.new(1, -rightSpace - 20, 0, 18) or UDim2.new(1, -rightSpace - 20, 1, 0),
		position = hasSub and UDim2.new(0, 20, 0.5, -17) or UDim2.fromOffset(20, 0),
		text = data.name or "",
		font = ValUI.Fonts.Medium,
		textSize = 16,
		truncate = true,
	})

	-- Subtitle
	ValUI.Label(row, {
		name = "SubLabel",
		size = UDim2.new(1, -rightSpace - 20, 0, 14),
		position = UDim2.new(0, 20, 0.5, 2),
		text = data.sub or "",
		color = ValUI.Colors.Dim,
		textSize = 13,
		truncate = true,
	})

	-- Status indicator
	local sf = ValUI.Frame(row, {
		name = "Status",
		size = UDim2.fromOffset(88, 16),
		position = UDim2.new(1, -rightSpace + 6, 0.5, -8),
		transparent = true,
	})
	local hasStatus = data.status ~= nil and data.status ~= ""

	local dot = ValUI.Frame(sf, {
		name = "Dot",
		size = UDim2.fromOffset(6, 6),
		position = UDim2.new(0, 0, 0.5, -3),
		color = data.color or ValUI.Colors.Dim,
		corner = 99,
	})
	dot.Visible = hasStatus

	local statusLabel = ValUI.Label(sf, {
		name = "StatusLabel",
		size = UDim2.new(1, -12, 1, 0),
		position = UDim2.fromOffset(12, 0),
		text = data.status or "",
		color = data.color or ValUI.Colors.Dim,
		textSize = 14,
		truncate = true,
	})

	local function setStatus(text, color)
		color = color or ValUI.Colors.Dim
		text = text or ""
		statusLabel.Text = text
		dot.Visible = text ~= ""
		tween(statusLabel, 0.3, { TextColor3 = color })
		tween(dot, 0.3, { BackgroundColor3 = color })
		if animated() then
			-- Small pop so a change is noticeable
			dot.Size = UDim2.fromOffset(12, 12)
			dot.Position = UDim2.new(0, -3, 0.5, -6)
			tween(dot, 0.5, { Size = UDim2.fromOffset(6, 6), Position = UDim2.new(0, 0, 0.5, -3) })
		end
	end

	-- Action button
	if data.btn then
		ValUI.Button(row, {
			name = "ActionButton",
			size = UDim2.fromOffset(60, 28),
			position = UDim2.new(1, -72, 0.5, -14),
			text = data.btn,
			action = function()
				if data.action then data.action(setStatus) end
			end,
		})
	end

	-- Hover
	row.MouseEnter:Connect(function()
		tween(row, 0.25, { BackgroundColor3 = theme.ElementHover })
		tween(rowStroke, 0.25, { Transparency = 0 })
	end)
	row.MouseLeave:Connect(function()
		tween(row, 0.35, { BackgroundColor3 = theme.Element })
		tween(rowStroke, 0.35, { Transparency = 0.45 })
	end)

	return row, setStatus
end

----------------------------------------------------------------
-- Separator
----------------------------------------------------------------
function ValUI.Separator(parent, order)
	return ValUI.Frame(parent, {
		name = "Separator",
		size = UDim2.new(1, 0, 0, 1),
		color = themeOf(parent).ElementStroke,
		order = order,
	})
end

----------------------------------------------------------------
-- Header (section header inside content)
----------------------------------------------------------------
function ValUI.Header(parent, text, order)
	local lbl = ValUI.Label(parent, {
		name = "Header",
		size = UDim2.new(1, 0, 0, 26),
		text = text,
		textTransparency = themeOf(parent).HeaderAlpha,
		font = ValUI.Fonts.Medium,
		textSize = 15,
		order = order,
	})
	ValUI.Padding(lbl, 0, 0, 0, 10)
	return lbl
end

----------------------------------------------------------------
-- Draggable mixin
----------------------------------------------------------------
function ValUI.MakeDraggable(handle, target)
	local dragInput, dragStart, startPos
	handle.Active = true

	handle.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1
			or input.UserInputType == Enum.UserInputType.Touch then
			dragInput = input
			dragStart = input.Position
			startPos = target.Position
		end
	end)

	local moved = UserInputService.InputChanged:Connect(function(input)
		if not dragInput then return end
		if input == dragInput or (input.UserInputType == Enum.UserInputType.MouseMovement
			and dragInput.UserInputType == Enum.UserInputType.MouseButton1) then
			local delta = input.Position - dragStart
			target.Position = UDim2.new(
				startPos.X.Scale, startPos.X.Offset + delta.X,
				startPos.Y.Scale, startPos.Y.Offset + delta.Y
			)
		end
	end)

	-- Listen globally so letting go outside the handle still ends the drag
	local ended = UserInputService.InputEnded:Connect(function(input)
		if dragInput and (input == dragInput or input.UserInputType == dragInput.UserInputType) then
			dragInput = nil
		end
	end)

	handle.Destroying:Connect(function()
		moved:Disconnect()
		ended:Disconnect()
	end)
end

----------------------------------------------------------------
-- Christmas scene (drawn from plain UI shapes, no image assets)
----------------------------------------------------------------
local BULBS = { rgb(255, 74, 84), rgb(255, 206, 84), rgb(84, 220, 130), rgb(92, 170, 255) }

-- Centered on x, y
local function shape(parent, name, x, y, w, h, color, z, radius, rotation)
	local f = Instance.new("Frame")
	f.Name = name
	f.AnchorPoint = Vector2.new(0.5, 0.5)
	f.Position = UDim2.fromOffset(x, y)
	f.Size = UDim2.fromOffset(w, h)
	f.BackgroundColor3 = color
	f.BorderSizePixel = 0
	f.ZIndex = z or 1
	f.Rotation = rotation or 0
	f.Parent = parent
	if radius then ValUI.Corner(f, radius) end
	return f
end

local function group(parent, name, x, y, w, h, z)
	local f = shape(parent, name, x, y, w, h, WHITE, z)
	f.BackgroundTransparency = 1
	return f
end

local function line(parent, x1, y1, x2, y2, thickness, color, z)
	local dx, dy = x2 - x1, y2 - y1
	return shape(parent, "Wire", (x1 + x2) / 2, (y1 + y2) / 2, math.sqrt(dx * dx + dy * dy) + 1, thickness,
		color, z, nil, math.deg(math.atan2(dy, dx)))
end

-- A triangle is two squares, each cut along its diagonal by a hard gradient edge
local CUT = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 1),
	NumberSequenceKeypoint.new(0.495, 1),
	NumberSequenceKeypoint.new(0.505, 0),
	NumberSequenceKeypoint.new(1, 0),
})
local function triangle(parent, x, top, s, color, z)
	local flat = ColorSequence.new(WHITE)
	gradient(shape(parent, "Left", x - s / 2 + 0.4, top + s / 2, s, s, color, z), flat, 45, CUT)
	gradient(shape(parent, "Right", x + s / 2 - 0.4, top + s / 2, s, s, color, z), flat, 135, CUT)
end

local function buildTree(parent, x, ground, k, z, distant, lights)
	local g = group(parent, "Tree", x, ground - 45 * k, 80 * k, 90 * k, z)
	local green = distant and rgb(24, 58, 58) or rgb(28, 104, 66)
	local snow = distant and rgb(96, 118, 152) or rgb(222, 234, 248)

	shape(g, "Trunk", 40 * k, 83 * k, 9 * k, 16 * k, distant and rgb(44, 38, 44) or rgb(92, 62, 44), 1)
	for i, tier in { { 42, 34 }, { 25, 26 }, { 10, 18 } } do
		triangle(g, 40 * k, tier[1] * k, tier[2] * k, green:Lerp(WHITE, (i - 1) * 0.05), i * 2)
		triangle(g, 40 * k, tier[1] * k, tier[2] * 0.34 * k, snow, i * 2 + 1)
	end
	if distant then return end

	local gold = rgb(255, 214, 92)
	shape(g, "Star", 40 * k, 9 * k, 9 * k, 9 * k, gold, 9, nil, 45)
	shape(g, "Star", 40 * k, 9 * k, 8 * k, 8 * k, gold, 9)
	for i, p in { { 33, 25 }, { 46, 24 }, { 26, 48 }, { 40, 44 }, { 55, 48 }, { 17, 73 }, { 32, 69 }, { 48, 72 }, { 64, 73 } } do
		local bulb = shape(g, "Bulb", p[1] * k, p[2] * k, 4.5 * k, 4.5 * k, BULBS[(i - 1) % #BULBS + 1], 10, 99)
		table.insert(lights, { frame = bulb, phase = i * 1.9 + x })
	end
end

local function buildSnowman(parent, x, ground, k, z, facing)
	local g = group(parent, "Snowman", x, ground - 52 * k, 90 * k, 110 * k, z)
	local snow, shade, coal = rgb(238, 244, 252), rgb(196, 210, 232), rgb(30, 32, 40)
	local scarf, stick = rgb(208, 44, 58), rgb(104, 74, 54)

	local function arm(name, ax, angle)
		local pivot = group(g, name, ax * k, 51 * k, 52 * k, 52 * k, 1)
		pivot.Rotation = angle
		shape(pivot, "Stick", 38 * k, 26 * k, 26 * k, 2.6 * k, stick, 1, 2)
		shape(pivot, "Twig", 46 * k, 23 * k, 9 * k, 2 * k, stick, 1, 2, -40)
		shape(pivot, "Twig", 46 * k, 29 * k, 9 * k, 2 * k, stick, 1, 2, 40)
		return pivot
	end
	arm("ArmStill", 45 - 13 * facing, facing == 1 and 200 or -20)
	local wave = arm("ArmWave", 45 + 13 * facing, facing == 1 and -40 or 220)

	for i, b in { { 84, 48 }, { 54, 35 }, { 29, 25 } } do
		local ball = shape(g, "Ball", 45 * k, b[1] * k, b[2] * k, b[2] * k, WHITE, i + 1, 999)
		gradient(ball, ColorSequence.new(snow, shade), 70)
	end
	shape(g, "Eye", 41 * k, 27 * k, 3 * k, 3 * k, coal, 6, 99)
	shape(g, "Eye", 49 * k, 27 * k, 3 * k, 3 * k, coal, 6, 99)
	shape(g, "Nose", (45 + 5 * facing) * k, 31 * k, 11 * k, 3 * k, rgb(244, 138, 48), 7, 2)
	shape(g, "Button", 45 * k, 50 * k, 3.4 * k, 3.4 * k, coal, 6, 99)
	shape(g, "Button", 45 * k, 58 * k, 3.4 * k, 3.4 * k, coal, 6, 99)
	shape(g, "Scarf", 45 * k, 40 * k, 25 * k, 6 * k, scarf, 7, 3)
	shape(g, "ScarfTail", (45 - 7 * facing) * k, 47 * k, 6 * k, 14 * k, scarf, 7, 2, 8 * facing)
	shape(g, "HatBrim", 45 * k, 18 * k, 28 * k, 3.4 * k, coal, 8, 2)
	shape(g, "HatTop", 45 * k, 9 * k, 18 * k, 17 * k, coal, 8, 2)
	shape(g, "HatBand", 45 * k, 14.5 * k, 18 * k, 3.6 * k, scarf, 9)

	return { body = g, arm = wave, angle = wave.Rotation, phase = x }
end

-- Adds the scene behind anything. light = true leaves out the moon, snowmen and big trees.
function ValUI.Scene(main, w, h, radius, light)
	local rng = Random.new(25)

	-- CanvasGroup because it clips to the rounded corners and clips rotated shapes
	local scene = Instance.new("CanvasGroup")
	scene.Name = "Scene"
	scene.Size = UDim2.fromScale(1, 1)
	scene.BackgroundTransparency = 1
	scene.BorderSizePixel = 0
	scene.ZIndex = 0
	scene.Parent = main
	ValUI.Corner(scene, radius)

	local lights, snowmen, flakes = {}, {}, {}

	-- Stars and moon
	for i = 1, 24 do
		local size = rng:NextNumber(1, 2.4)
		local star = shape(scene, "SkyStar", rng:NextNumber(0, w), rng:NextNumber(20, h * 0.6), size, size, rgb(220, 230, 255), 1, 99)
		star.BackgroundTransparency = 0.3
		if i % 2 == 0 then table.insert(lights, { frame = star, phase = i * 2.3 }) end
	end
	if not light then
	local halo = shape(scene, "MoonHalo", w * 0.62, h * 0.6, 74, 74, rgb(200, 215, 255), 1, 99)
	halo.BackgroundTransparency = 0.9
	shape(scene, "Moon", w * 0.62, h * 0.6, 46, 46, rgb(236, 238, 226), 1, 99)
	end

	-- Snowy hills: big circles poking up from below the window
	local function hill(cx, top, color, z)
		local r = w * 1.1
		shape(scene, "Hill", cx, top + r, r * 2, r * 2, color, z, 9999)
		return function(x) return top + r - math.sqrt(math.max(0, r * r - (x - cx) ^ 2)) end
	end
	local backL = hill(w * 0.25, h - 128, rgb(42, 60, 96), 2)
	local backR = hill(w * 0.9, h - 118, rgb(42, 60, 96), 2)
	for _, t in { { 0.05, 0.62 }, { 0.24, 0.78 }, { 0.4, 0.6 }, { 0.6, 0.72 }, { 0.78, 0.6 }, { 0.95, 0.74 } } do
		local x = t[1] * w
		buildTree(scene, x, math.min(backL(x), backR(x)) + 6, t[2], 3, true, lights)
	end
	local frontL = hill(w * 0.2, h - 56, rgb(104, 126, 164), 4)
	local frontR = hill(w * 0.85, h - 48, rgb(112, 134, 172), 4)
	local function ground(x) return math.min(frontL(x), frontR(x)) + 8 end

	if not light then
	buildTree(scene, w * 0.11, ground(w * 0.11), 1.35, 5, false, lights)
	buildTree(scene, w * 0.9, ground(w * 0.9), 1.2, 5, false, lights)
	buildTree(scene, w * 0.5, ground(w * 0.5), 0.95, 5, false, lights)
	table.insert(snowmen, buildSnowman(scene, w * 0.31, ground(w * 0.31), 0.95, 6, 1))
	table.insert(snowmen, buildSnowman(scene, w * 0.7, ground(w * 0.7), 0.75, 6, -1))
	end

	-- String of lights along the top edge
	local count = math.max(4, math.floor(w / 30))
	local px, py
	for i = 0, count do
		local x = i * w / count
		local y = 3 + 7 * math.abs(math.sin(i * math.pi / 4))
		if px then line(scene, px, py, x, y, 1, rgb(60, 92, 76), 7) end
		local bulb = shape(scene, "Bulb", x, y + 4, 5, 8, BULBS[i % #BULBS + 1], 8, 99)
		table.insert(lights, { frame = bulb, phase = i * 1.57 })
		px, py = x, y
	end

	-- Snow
	for _ = 1, 55 do
		local depth = rng:NextNumber()
		local size = 1.6 + depth * 3
		local x, y = rng:NextNumber(0, w), rng:NextNumber(0, h)
		local flake = shape(scene, "Snowflake", x, y, size, size, WHITE, 9, 99)
		flake.BackgroundTransparency = 0.55 - depth * 0.45
		table.insert(flakes, {
			frame = flake, x = x, y = y,
			speed = 16 + depth * 34,
			sway = 5 + depth * 10,
			phase = rng:NextNumber(0, 6.28),
		})
	end

	if not RunService:IsRunning() then return end

	local clock, lightTimer = 0, 0
	local connection = RunService.Heartbeat:Connect(function(dt)
		-- Costs nothing while the window is closed
		if not main.Visible or GuiService.ReducedMotionEnabled then return end
		dt = math.min(dt, 0.1)
		clock += dt

		for _, f in flakes do
			f.y += f.speed * dt
			if f.y > h + 6 then
				f.y = -6
				f.x = math.random() * w
			end
			f.frame.Position = UDim2.fromOffset(f.x + math.sin(clock * 0.9 + f.phase) * f.sway, f.y)
		end

		for _, s in snowmen do
			s.arm.Rotation = s.angle + math.sin(clock * 4 + s.phase) * 16
			s.body.Rotation = math.sin(clock * 1.3 + s.phase) * 2
		end

		lightTimer += dt
		if lightTimer > 0.08 then
			lightTimer = 0
			for _, l in lights do
				l.frame.BackgroundTransparency = 0.35 + math.sin(clock * 2.6 + l.phase) * 0.35
			end
		end
	end)
	main.Destroying:Connect(function() connection:Disconnect() end)
end

----------------------------------------------------------------
-- Window (horizontal tab strip, Rayfield Gen2 style)
----------------------------------------------------------------
local RADIUS = 20
local TOPBAR = 64
local STRIP = 38

local TAB_STATES = {
	selected   = { background = 0,    stroke = 0,    text = 0 },
	hover      = { background = 0.45, stroke = 0.4,  text = 0.1 },
	unselected = { background = 0.7,  stroke = 0.65, text = 0.35 },
}

function ValUI.Window(props)
	props = props or {}
	local size = props.size or { 475, 500 }
	local w, h = size[1], size[2]
	local toggleKey = props.toggleKey or Enum.KeyCode.RightShift
	local themeName = ValUI.Themes[props.theme] and props.theme or ValUI.DefaultTheme
	local theme = ValUI.Themes[themeName]
	local tabs = props.tabs or {}
	local hasTabs = #tabs > 0

	-- ScreenGui
	local gui = Instance.new("ScreenGui")
	gui.Name = props.name or "ValUIWindow"
	gui.ResetOnSpawn = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.DisplayOrder = props.displayOrder or 100

	-- Main frame
	local frame = ValUI.Frame(gui, {
		name = "Main",
		size = UDim2.fromOffset(w, h),
		position = UDim2.fromScale(0.5, 0.5),
		color = WHITE,
		corner = RADIUS,
	})
	frame.AnchorPoint = Vector2.new(0.5, 0.5)
	frame.Active = true
	frame.Visible = false
	gradient(frame, theme.Window, 90)
	ValUI.Stroke(frame, WHITE, 1, 0.88)
	shadow(frame, 36, 0.35)
	local scale = Instance.new("UIScale")
	scale.Parent = frame

	if theme.Scene then ValUI.Scene(frame, w, h, RADIUS) end

	-- Open / close animation
	local shown = false
	local visToken = 0
	local function setVisible(v)
		v = v and true or false
		if v == shown and frame.Visible == v then return end
		shown = v
		visToken += 1
		local token = visToken
		if v then
			if not frame.Visible then scale.Scale = animated() and 0 or 1 end
			frame.Visible = true
			tween(scale, 0.5, { Scale = 1 }, Enum.EasingStyle.Back)
		else
			local t = tween(scale, 0.2, { Scale = 0.88 }, Enum.EasingStyle.Quint, Enum.EasingDirection.In)
			local function finish()
				if token ~= visToken then return end
				frame.Visible = false
				scale.Scale = 1
			end
			if t then t.Completed:Once(finish) else finish() end
		end
	end

	-- Title bar
	local titleBar = ValUI.Frame(frame, {
		name = "TitleBar",
		size = UDim2.new(1, 0, 0, TOPBAR),
		transparent = true,
	})
	local titleLabel = ValUI.Label(titleBar, {
		name = "TitleLabel",
		size = UDim2.new(1, -240, 0, 22),
		position = UDim2.fromOffset(25, 15),
		text = props.title or "Window",
		font = ValUI.Fonts.Bold,
		textSize = 20,
		truncate = true,
	})
	-- Item count sits under the title, after the subtitle if there is one
	local countLabel = ValUI.Label(titleBar, {
		name = "CountLabel",
		size = UDim2.new(1, -240, 0, 14),
		position = UDim2.fromOffset(25, 37),
		text = props.subtitle or "",
		textTransparency = 0.35,
		textSize = 13,
		truncate = true,
	})
	local function setCount(text)
		countLabel.Text = props.subtitle and (props.subtitle .. "  |  " .. text) or text
	end

	-- Close button
	ValUI.Button(titleBar, {
		name = "CloseButton",
		size = UDim2.fromOffset(30, 30),
		position = UDim2.new(1, -46, 0.5, -15),
		color = WHITE,
		transparency = 1,
		text = "×",
		textSize = 28,
		font = ValUI.Fonts.Normal,
		action = function() setVisible(false) end,
	})

	-- Player name and profile picture
	local player = Players.LocalPlayer
	local profile = ValUI.Frame(titleBar, {
		name = "Profile",
		size = UDim2.fromOffset(150, 40),
		position = UDim2.new(1, -204, 0.5, -20),
		color = theme.Element,
		corner = 20,
	})
	profile.BackgroundTransparency = 0.25
	ValUI.Stroke(profile, theme.ElementStroke, 1, 0.3)
	local picture = Instance.new("ImageLabel")
	picture.Name = "ProfilePicture"
	picture.Size = UDim2.fromOffset(32, 32)
	picture.Position = UDim2.fromOffset(4, 4)
	picture.BackgroundColor3 = theme.ElementHover
	picture.BorderSizePixel = 0
	picture.Image = player and ("rbxthumb://type=AvatarHeadShot&id=" .. player.UserId .. "&w=420&h=420") or ""
	picture.Parent = profile
	ValUI.Corner(picture, 16)
	ValUI.Label(profile, {
		name = "DisplayName",
		size = UDim2.new(1, -56, 0, 16),
		position = UDim2.fromOffset(43, 5),
		text = player and player.DisplayName or "Display Name",
		font = ValUI.Fonts.Medium,
		textSize = 14,
		truncate = true,
	})
	ValUI.Label(profile, {
		name = "Username",
		size = UDim2.new(1, -56, 0, 12),
		position = UDim2.fromOffset(43, 21),
		text = "@" .. (player and player.Name or "username"),
		color = ValUI.Colors.Dim,
		textSize = 12,
		truncate = true,
	})

	-- Status bar: live clock and FPS. Turn off with statusBar = false.
	local hasStatusBar = props.statusBar ~= false
	if hasStatusBar then
		local bar = ValUI.Frame(frame, {
			name = "StatusBar",
			size = UDim2.new(1, -38, 0, 24),
			position = UDim2.new(0, 19, 1, -34),
			color = theme.Element,
			corner = 12,
		})
		bar.BackgroundTransparency = 0.25
		local clockLabel = ValUI.Label(bar, {
			name = "Clock",
			size = UDim2.new(1, -90, 1, 0),
			position = UDim2.fromOffset(12, 0),
			textSize = 13,
		})
		local fpsLabel = ValUI.Label(bar, {
			name = "FPS",
			size = UDim2.new(0, 70, 1, 0),
			position = UDim2.new(1, -82, 0, 0),
			text = "FPS: --",
			textSize = 13,
			align = Enum.TextXAlignment.Right,
		})
		local function updateClock()
			clockLabel.Text = os.date("%B %d, %Y") .. "  |  " .. (os.date("%I:%M:%S %p"):gsub("^0", ""))
		end
		updateClock()
		if RunService:IsRunning() then
			local elapsed, frames = 0, 0
			local connection = RunService.Heartbeat:Connect(function(dt)
				elapsed += dt
				frames += 1
				if elapsed < 0.5 then return end
				if frame.Visible then
					updateClock()
					fpsLabel.Text = "FPS: " .. math.floor(frames / elapsed + 0.5)
				end
				elapsed, frames = 0, 0
			end)
			gui.Destroying:Connect(function() connection:Disconnect() end)
		end
	end

	ValUI.MakeDraggable(titleBar, frame)

	-- Drag pill under the window
	local dragHit = ValUI.Frame(frame, {
		name = "DragBar",
		size = UDim2.fromOffset(140, 20),
		position = UDim2.new(0.5, -70, 1, 5),
		transparent = true,
	})
	local dragPill = ValUI.Frame(dragHit, {
		name = "Pill",
		size = UDim2.fromOffset(100, 4),
		position = UDim2.fromScale(0.5, 0.5),
		color = WHITE,
		corner = 99,
	})
	dragPill.AnchorPoint = Vector2.new(0.5, 0.5)
	dragPill.BackgroundTransparency = 0.6
	dragHit.MouseEnter:Connect(function()
		tween(dragPill, 0.25, { Size = UDim2.fromOffset(120, 4), BackgroundTransparency = 0.3 })
	end)
	dragHit.MouseLeave:Connect(function()
		tween(dragPill, 0.25, { Size = UDim2.fromOffset(100, 4), BackgroundTransparency = 0.6 })
	end)
	ValUI.MakeDraggable(dragHit, frame)

	-- Toggle key
	local toggleConnection = UserInputService.InputBegan:Connect(function(input, processed)
		if processed then return end
		if input.KeyCode == toggleKey then setVisible(not (shown and frame.Visible)) end
	end)
	gui.Destroying:Connect(function() toggleConnection:Disconnect() end)

	-- Content. Body clips the slide animation between tabs.
	local bodyTop = hasTabs and (TOPBAR + STRIP + 2) or TOPBAR
	local body = ValUI.Frame(frame, {
		name = "Body",
		size = UDim2.new(1, 0, 1, -bodyTop - (hasStatusBar and 40 or 10)),
		position = UDim2.fromOffset(0, bodyTop),
		transparent = true,
	})
	body.ClipsDescendants = true
	local scroll = ValUI.ScrollFrame(body, { name = "Content", transparent = true })
	scroll:SetAttribute("ValUITheme", themeName)
	ValUI.Padding(scroll, 6, 19, 14, 19)

	-- Tab strip
	local sidebar
	local tabButtons = {}
	local activeTab = ""
	local tabCallbacks = {}
	local window = {}

	local function styleTab(entry, state, duration)
		local s = TAB_STATES[state]
		local selected = state == "selected"
		entry.fill.Color = selected and theme.TabSelected or theme.Tab
		entry.edge.Color = selected and theme.TabSelectedStroke or theme.TabStroke
		tween(entry.button, duration, { BackgroundTransparency = s.background })
		tween(entry.stroke, duration, { Transparency = s.stroke })
		tween(entry.label, duration, { TextTransparency = s.text })
		if entry.icon then tween(entry.icon, duration, { ImageTransparency = s.text }) end
	end

	if hasTabs then
		sidebar = Instance.new("ScrollingFrame")
		sidebar.Name = "TabStrip"
		sidebar.Size = UDim2.new(1, 0, 0, STRIP)
		sidebar.Position = UDim2.fromOffset(0, TOPBAR - 1)
		sidebar.BackgroundTransparency = 1
		sidebar.BorderSizePixel = 0
		sidebar.ScrollBarThickness = 0
		sidebar.ScrollingDirection = Enum.ScrollingDirection.X
		sidebar.CanvasSize = UDim2.new(0, 0, 0, 0)
		sidebar.AutomaticCanvasSize = Enum.AutomaticSize.X
		sidebar.Parent = frame
		ValUI.ListLayout(sidebar, 7, Enum.FillDirection.Horizontal).VerticalAlignment = Enum.VerticalAlignment.Center
		ValUI.Padding(sidebar, 0, 22, 0, 22)

		for i, tab in tabs do
			local btn = Instance.new("TextButton")
			btn.Name = "Tab_" .. tab.name
			btn.Size = UDim2.fromOffset(0, 34)
			btn.AutomaticSize = Enum.AutomaticSize.X
			btn.BackgroundColor3 = WHITE
			btn.BorderSizePixel = 0
			btn.AutoButtonColor = false
			btn.Text = ""
			btn.LayoutOrder = i
			btn.Parent = sidebar
			ValUI.Corner(btn, 17)
			ValUI.Padding(btn, 0, 15, 0, 15)
			local list = ValUI.ListLayout(btn, 6, Enum.FillDirection.Horizontal)
			list.VerticalAlignment = Enum.VerticalAlignment.Center

			local entry = { button = btn, index = i }
			entry.fill = gradient(btn, theme.Tab, 90)
			entry.stroke = ValUI.Stroke(btn, WHITE, 1)
			entry.edge = gradient(entry.stroke, theme.TabStroke, 90)

			-- Icons are images only. Accepts an asset id number or an rbx... string.
			local image = type(tab.icon) == "number" and ("rbxassetid://" .. tab.icon)
				or (type(tab.icon) == "string" and tab.icon:match("^rbx") and tab.icon)
			if image then
				local icon = Instance.new("ImageLabel")
				icon.Name = "Icon"
				icon.Size = UDim2.fromOffset(16, 16)
				icon.BackgroundTransparency = 1
				icon.Image = image
				icon.ImageColor3 = tab.color or WHITE
				icon.LayoutOrder = 1
				icon.Parent = btn
				entry.icon = icon
			end

			entry.label = ValUI.Label(btn, {
				name = "TabLabel",
				size = UDim2.fromOffset(0, 34),
				text = tab.name,
				font = ValUI.Fonts.Medium,
				textSize = 16,
				order = 2,
			})
			entry.label.AutomaticSize = Enum.AutomaticSize.X
			styleTab(entry, "unselected", 0)

			btn.MouseEnter:Connect(function()
				if activeTab ~= tab.name then styleTab(entry, "hover", 0.25) end
			end)
			btn.MouseLeave:Connect(function()
				if activeTab ~= tab.name then styleTab(entry, "unselected", 0.25) end
			end)
			btn.MouseButton1Click:Connect(function() window:SwitchTab(tab.name) end)

			tabButtons[tab.name] = entry
		end
	end

	-- Window object
	window.Gui = gui
	window.Frame = frame
	window.TitleBar = titleBar
	window.TitleLabel = titleLabel
	window.Profile = profile
	window.Content = scroll
	window.CountLabel = countLabel
	window.Sidebar = sidebar

	function window:SetVisible(v)
		setVisible(v)
	end

	function window:SetTitle(t)
		titleLabel.Text = t
	end

	function window:ClearContent()
		for _, child in scroll:GetChildren() do
			if child:IsA("GuiObject") then child:Destroy() end
		end
	end

	function window:SetCount(n)
		setCount(n .. " items")
	end

	function window:SetTabCallback(name, fn)
		tabCallbacks[name] = fn
	end

	function window:Destroy()
		gui:Destroy()
	end

	local switchToken = 0
	function window:SwitchTab(name)
		if not hasTabs then return end
		switchToken += 1
		local token = switchToken
		local previous, current = tabButtons[activeTab], tabButtons[name]
		activeTab = name

		for tabName, entry in tabButtons do
			styleTab(entry, tabName == name and "selected" or "unselected", 0.4)
		end

		-- Keep the selected pill in view when the strip overflows
		if current then
			local left = current.button.AbsolutePosition.X - sidebar.AbsolutePosition.X
			local right = left + current.button.AbsoluteSize.X
			local shift = left < 22 and left - 22 or math.max(0, right + 22 - sidebar.AbsoluteSize.X)
			if shift ~= 0 then
				tween(sidebar, 0.4, { CanvasPosition = Vector2.new(math.max(0, sidebar.CanvasPosition.X + shift), 0) })
			end
		end

		window:ClearContent()
		scroll.CanvasPosition = Vector2.zero
		setCount("Loading...")

		-- Slide in from the side the new tab is on
		if animated() then
			local from = 0
			if previous and current and previous ~= current then
				from = current.index > previous.index and 60 or -60
			end
			scroll.Position = UDim2.fromOffset(from, from == 0 and 14 or 0)
			tween(scroll, 0.45, { Position = UDim2.new() })
		end

		if tabCallbacks[name] then
			local ok, err = pcall(tabCallbacks[name], scroll)
			if not ok then warn("[ValUI] Tab error:", err) end
		end

		-- A callback can yield. If another tab was opened meanwhile, leave its labels alone.
		if token ~= switchToken then return end
		local count = 0
		for _, child in scroll:GetChildren() do
			if child:IsA("GuiObject") then count += 1 end
		end
		window:SetCount(count)
	end

	-- Reloads the open tab (clicking its pill does the same)
	function window:Refresh()
		if activeTab ~= "" then window:SwitchTab(activeTab) end
	end

	gui.Parent = props.parent or Players.LocalPlayer.PlayerGui
	if props.visible ~= false then setVisible(true) end

	-- Auto-open first tab, unless the caller already opened one
	if hasTabs and props.autoStart ~= false then
		task.defer(function()
			if activeTab == "" then window:SwitchTab(tabs[1].name) end
		end)
	end

	return window
end

----------------------------------------------------------------
-- Notification toast (stacks in the bottom right)
----------------------------------------------------------------
function ValUI.Toast(text, duration, color, parent)
	parent = parent or Players.LocalPlayer.PlayerGui
	local theme = ValUI.Themes[ValUI.DefaultTheme] or ValUI.Themes.Default
	local gui = parent:FindFirstChild("ValUIToasts")
	if not gui then
		gui = Instance.new("ScreenGui")
		gui.Name = "ValUIToasts"
		gui.ResetOnSpawn = false
		gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
		gui.DisplayOrder = 200
		gui.Parent = parent
		local list = ValUI.ListLayout(gui, 8)
		list.HorizontalAlignment = Enum.HorizontalAlignment.Right
		list.VerticalAlignment = Enum.VerticalAlignment.Bottom
		ValUI.Padding(gui, 0, 16, 16, 0)
	end

	-- The layout owns the slot, so the toast inside it is free to slide
	local slot = ValUI.Frame(gui, {
		name = "ToastSlot",
		size = UDim2.fromOffset(280, 46),
		transparent = true,
	})
	local toast = ValUI.Frame(slot, {
		name = "Toast",
		size = UDim2.fromScale(1, 1),
		color = color or theme.Element,
		corner = 14,
	})
	ValUI.Stroke(toast, WHITE, 1, 0.85)
	shadow(toast, 20, 0.5)
	ValUI.Label(toast, {
		name = "ToastLabel",
		size = UDim2.new(1, -36, 1, 0),
		position = UDim2.fromOffset(18, 0),
		text = text,
		textSize = 15,
		font = ValUI.Fonts.Medium,
		truncate = true,
	})
	toast.Destroying:Connect(function()
		task.defer(function() slot:Destroy() end)
	end)

	if animated() then
		toast.Position = UDim2.fromOffset(320, 0)
		tween(toast, 0.5, { Position = UDim2.new() })
	end

	task.delay(duration or 3, function()
		if not toast.Parent then return end
		local out = tween(toast, 0.35, { Position = UDim2.fromOffset(320, 0) }, Enum.EasingStyle.Quint, Enum.EasingDirection.In)
		if out then out.Completed:Wait() end
		tween(slot, 0.2, { Size = UDim2.fromOffset(280, 0) })
		task.wait(0.2)
		slot:Destroy()
	end)

	return toast
end

----------------------------------------------------------------
-- Login screen
-- Codes are checked by the LoginServer script through the LoginCheck
-- RemoteFunction, so they never exist on the client.
--   ValUI.Login({ title = "Welcome", onSuccess = function() ... end })
----------------------------------------------------------------
function ValUI.Login(props)
	props = props or {}
	local player = Players.LocalPlayer
	local onSuccess = props.onSuccess or function() end
	if player:GetAttribute("LoggedIn") then
		task.spawn(onSuccess)
		return nil
	end

	local remote = game:GetService("ReplicatedStorage"):WaitForChild("LoginCheck")
	local window = ValUI.Window({
		name = "ValUILogin",
		title = props.title or "Welcome",
		subtitle = props.subtitle or "Enter your code to continue",
		theme = props.theme,
		size = props.size or { 400, 470 },
		displayOrder = 150,
		statusBar = false,
		toggleKey = Enum.KeyCode.World95, -- a key nobody has, so the login cannot be hidden
	})
	window.Profile.Visible = false
	window.TitleBar.CloseButton.Visible = false
	local theme = themeOf(window.Content)
	local buttonText = props.buttonText or "Log in"

	local form = ValUI.Frame(window.Frame, {
		name = "LoginForm",
		size = UDim2.new(1, -56, 0, 240),
		position = UDim2.fromOffset(28, 70),
		transparent = true,
	})

	-- Avatar and name
	local avatar = Instance.new("ImageLabel")
	avatar.Name = "Avatar"
	avatar.Size = UDim2.fromOffset(64, 64)
	avatar.Position = UDim2.new(0.5, -32, 0, 0)
	avatar.BackgroundColor3 = theme.Element
	avatar.BorderSizePixel = 0
	avatar.Image = "rbxthumb://type=AvatarHeadShot&id=" .. player.UserId .. "&w=420&h=420"
	avatar.Parent = form
	ValUI.Corner(avatar, 32)
	ValUI.Stroke(avatar, WHITE, 2, 0.6)

	ValUI.Label(form, {
		name = "DisplayName",
		size = UDim2.new(1, 0, 0, 20),
		position = UDim2.fromOffset(0, 72),
		text = player.DisplayName,
		font = ValUI.Fonts.Bold,
		textSize = 18,
		align = Enum.TextXAlignment.Center,
		truncate = true,
	})
	ValUI.Label(form, {
		name = "Username",
		size = UDim2.new(1, 0, 0, 14),
		position = UDim2.fromOffset(0, 92),
		text = "@" .. player.Name,
		color = ValUI.Colors.Dim,
		textSize = 13,
		align = Enum.TextXAlignment.Center,
		truncate = true,
	})

	-- Code field
	local field = ValUI.Frame(form, {
		name = "CodeField",
		size = UDim2.new(1, 0, 0, 44),
		position = UDim2.fromOffset(0, 120),
		color = theme.Element,
		corner = 12,
	})
	field.BackgroundTransparency = 0.08
	local fieldStroke = ValUI.Stroke(field, theme.ElementStroke, 1, 0.2)

	local box = Instance.new("TextBox")
	box.Name = "CodeBox"
	box.Size = UDim2.new(1, -32, 1, 0)
	box.Position = UDim2.fromOffset(16, 0)
	box.BackgroundTransparency = 1
	box.Text = ""
	box.PlaceholderText = props.placeholder or "Enter code"
	box.PlaceholderColor3 = ValUI.Colors.Dim
	box.TextColor3 = ValUI.Colors.Text
	box.Font = ValUI.Fonts.Medium
	box.TextSize = 16
	box.TextXAlignment = Enum.TextXAlignment.Left
	box.ClearTextOnFocus = false
	box.ClipsDescendants = true
	box.Parent = field

	local message = ValUI.Label(form, {
		name = "Message",
		size = UDim2.new(1, 0, 0, 18),
		position = UDim2.fromOffset(0, 168),
		textSize = 14,
		align = Enum.TextXAlignment.Center,
	})
	local button = ValUI.Button(form, {
		name = "LoginButton",
		size = UDim2.new(1, 0, 0, 42),
		position = UDim2.fromOffset(0, 190),
		text = buttonText,
		textSize = 16,
		corner = 12,
	})

	local function fail(text)
		message.Text = text
		message.TextColor3 = ValUI.Colors.Red:Lerp(WHITE, 0.3)
		tween(fieldStroke, 0.2, { Color = ValUI.Colors.Red, Transparency = 0 })
		for _, x in { 8, -7, 5, -3, 0 } do
			tween(field, 0.06, { Position = UDim2.fromOffset(x, 120) })
			task.wait(0.06)
		end
	end

	local busy, checking = false, false
	local function submit()
		if busy then return end
		busy = true
		if not box.Text:find("%S") then
			fail("Enter a code first")
			busy = false
			return
		end
		checking = true
		box.TextEditable = false
		message.Text = ""
		task.spawn(function()
			local dots = 0
			while checking do
				button.Text = "Checking" .. string.rep(".", dots % 4)
				dots += 1
				task.wait(0.2)
			end
		end)

		local reached, accepted, reply = pcall(remote.InvokeServer, remote, box.Text)
		checking = false

		if reached and accepted then
			button.Text = "Logged in"
			message.Text = reply
			message.TextColor3 = ValUI.Colors.Green
			tween(fieldStroke, 0.2, { Color = ValUI.Colors.Green, Transparency = 0 })
			task.wait(0.9)
			window:SetVisible(false)
			task.wait(0.4)
			window:Destroy()
			onSuccess()
			return
		end
		button.Text = buttonText
		box.TextEditable = true
		fail(reached and reply or "Could not reach the server. Try again")
		busy = false
	end

	button.MouseButton1Click:Connect(submit)
	box.Focused:Connect(function()
		tween(fieldStroke, 0.25, { Color = ValUI.Colors.Green, Transparency = 0 })
	end)
	box.FocusLost:Connect(function(enterPressed)
		tween(fieldStroke, 0.25, { Color = theme.ElementStroke, Transparency = 0.2 })
		if enterPressed then submit() end
	end)

	return window
end

return ValUI
