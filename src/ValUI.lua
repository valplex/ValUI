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

		-- Every tab is built once and kept, so element handles stay valid.
		-- Docs: https://valplex.github.io/ValUI/
]]

local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local HttpService = game:GetService("HttpService")

local ValUI = {}
ValUI.Version = "2.0.0"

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
-- Keyboard hub
-- One place for every keybind, so capturing a new key can never also
-- fire a bind. Connected only while something needs it.
----------------------------------------------------------------
-- Looked up by number because Roblox renamed it from Unknown to None
local NO_KEY = Enum.KeyCode:FromValue(0)
local hub = { binds = {}, connections = nil, capture = nil }

local function hubUpdate()
	local needed = hub.capture ~= nil or next(hub.binds) ~= nil
	if needed and not hub.connections then
		hub.connections = {
			UserInputService.InputBegan:Connect(function(input, processed)
				if hub.capture then
					if input.KeyCode ~= NO_KEY then hub.capture.pick(input.KeyCode) end
					return
				end
				if processed or input.KeyCode == NO_KEY or UserInputService:GetFocusedTextBox() then return end
				local hit = {}
				for bind in hub.binds do
					if bind.key == input.KeyCode then table.insert(hit, bind) end
				end
				for _, bind in hit do
					bind.down = input.KeyCode
					task.spawn(bind.pressed)
				end
			end),
			UserInputService.InputEnded:Connect(function(input)
				local hit = {}
				for bind in hub.binds do
					if bind.down and bind.down == input.KeyCode then table.insert(hit, bind) end
				end
				for _, bind in hit do
					bind.down = nil
					if bind.released then task.spawn(bind.released) end
				end
			end),
		}
	elseif not needed and hub.connections then
		for _, c in hub.connections do c:Disconnect() end
		hub.connections = nil
	end
end

local function addBind(key, pressed, released)
	local bind = { key = key, pressed = pressed, released = released }
	hub.binds[bind] = true
	hubUpdate()
	return bind
end

local function removeBind(bind)
	if not hub.binds[bind] then return end
	hub.binds[bind] = nil
	if bind.down and bind.released then task.spawn(bind.released) end
	bind.down = nil
	hubUpdate()
end

local function setCapture(capture)
	local old = hub.capture
	hub.capture = capture
	if old and old ~= capture then old.cancel() end
	hubUpdate()
end

local function isKey(v)
	return typeof(v) == "EnumItem" and v.EnumType == Enum.KeyCode
end

----------------------------------------------------------------
-- Element handles
-- Toggle, Slider, Input, Keybind and ColorPicker all return one:
--   handle:Get()               current value
--   handle:Set(value, silent)  changes it. silent = true skips callbacks
--   handle:OnChanged(fn)       returns a function that disconnects it
--   handle:Reset()             back to the default
--   handle:SetVisible(bool)
--   handle:Destroy()
--   handle.Row                 the Frame
----------------------------------------------------------------

-- Which window a content frame belongs to
local owners = {}
local function ownerOf(inst)
	while inst do
		if owners[inst] then return owners[inst] end
		inst = inst.Parent
	end
	return nil
end

-- Row with a name and subtitle, leaving rightSpace pixels free on the right
local function baseRow(parent, data, order, className, rightSpace)
	local theme = themeOf(parent)
	local height = data.height or 50
	local hasSub = data.sub ~= nil and data.sub ~= ""

	local row = ValUI.Frame(parent, {
		name = className,
		size = UDim2.new(1, 0, 0, height),
		color = theme.Element,
		corner = 12,
		order = order,
	})
	row.BackgroundTransparency = theme.ElementAlpha
	local stroke = ValUI.Stroke(row, theme.ElementStroke, 1, 0.45)

	ValUI.Label(row, {
		name = "NameLabel",
		size = UDim2.new(1, -rightSpace - 20, 0, hasSub and 18 or height),
		position = UDim2.fromOffset(20, hasSub and height / 2 - 17 or 0),
		text = data.name or "",
		font = ValUI.Fonts.Medium,
		textSize = 16,
		truncate = true,
	})
	ValUI.Label(row, {
		name = "SubLabel",
		size = UDim2.new(1, -rightSpace - 20, 0, 14),
		position = UDim2.fromOffset(20, height / 2 + 2),
		text = data.sub or "",
		color = ValUI.Colors.Dim,
		textSize = 13,
		truncate = true,
	})

	row.MouseEnter:Connect(function()
		tween(row, 0.25, { BackgroundColor3 = theme.ElementHover })
		tween(stroke, 0.25, { Transparency = 0 })
	end)
	row.MouseLeave:Connect(function()
		tween(row, 0.35, { BackgroundColor3 = theme.Element })
		tween(stroke, 0.35, { Transparency = 0.45 })
	end)
	return row, theme, height
end

-- Dark box used by the text and key fields
local function fieldBox(row, theme, name, width, height, right)
	local box = ValUI.Frame(row, {
		name = name,
		size = UDim2.fromOffset(width, 28),
		position = UDim2.new(1, -right - width, 0, height / 2 - 14),
		color = theme.ElementHover,
		corner = 9,
	})
	return box, ValUI.Stroke(box, theme.ElementStroke, 1, 0.2)
end

local function textBox(parent, props)
	local box = Instance.new("TextBox")
	box.Name = "Box"
	box.Size = UDim2.new(1, -16, 1, 0)
	box.Position = UDim2.fromOffset(8, 0)
	box.BackgroundTransparency = 1
	box.Text = ""
	box.PlaceholderText = props.placeholder or ""
	box.PlaceholderColor3 = ValUI.Colors.Dim
	box.TextColor3 = ValUI.Colors.Text
	box.Font = ValUI.Fonts.Medium
	box.TextSize = 14
	box.TextXAlignment = props.align or Enum.TextXAlignment.Left
	box.ClearTextOnFocus = props.clearOnFocus or false
	box.ClipsDescendants = true
	box.Parent = parent
	return box
end

local function clickArea(parent, name, size, position)
	local hit = Instance.new("TextButton")
	hit.Name = name
	hit.Size = size
	hit.Position = position or UDim2.new()
	hit.BackgroundTransparency = 1
	hit.AutoButtonColor = false
	hit.Text = ""
	hit.ZIndex = 5
	hit.Parent = parent
	return hit
end

-- Calls fn(x, y), each 0 to 1, while the area is held
local function dragArea(hit, fn)
	local active, connections, scroll

	local function stop()
		if not active then return end
		active = nil
		for _, c in connections do c:Disconnect() end
		if scroll then scroll.ScrollingEnabled = true end
	end
	local function update(position)
		local corner, size = hit.AbsolutePosition, hit.AbsoluteSize
		if size.X <= 0 or size.Y <= 0 then return end
		fn(math.clamp((position.X - corner.X) / size.X, 0, 1), math.clamp((position.Y - corner.Y) / size.Y, 0, 1))
	end

	hit.InputBegan:Connect(function(input)
		if active then return end
		if input.UserInputType ~= Enum.UserInputType.MouseButton1
			and input.UserInputType ~= Enum.UserInputType.Touch then return end
		active = input
		-- Otherwise a finger on the slider would scroll the page
		scroll = hit:FindFirstAncestorOfClass("ScrollingFrame")
		if scroll then scroll.ScrollingEnabled = false end
		connections = {
			UserInputService.InputChanged:Connect(function(changed)
				if changed == active or (changed.UserInputType == Enum.UserInputType.MouseMovement
					and active.UserInputType == Enum.UserInputType.MouseButton1) then
					update(changed.Position)
				end
			end),
			UserInputService.InputEnded:Connect(function(ended)
				if ended == active or (ended.UserInputType == Enum.UserInputType.MouseButton1
					and active.UserInputType == Enum.UserInputType.MouseButton1) then
					stop()
				end
			end),
		}
		update(input.Position)
	end)
	hit.Destroying:Connect(stop)
end

-- spec.clean(v)  returns a valid value, or nil to refuse it
-- spec.show(v)   draws it
-- spec.encode / spec.decode  convert to and from something JSON can hold
local function newHandle(row, data, default, spec)
	local listeners = {}
	local handle = { Row = row, Flag = data.flag, Default = default, Value = default }
	local owner = ownerOf(row.Parent)

	function handle:Get()
		return handle.Value
	end

	function handle:Fire()
		if spec.changed then task.spawn(spec.changed, handle.Value) end
		for fn in table.clone(listeners) do task.spawn(fn, handle.Value) end
	end

	-- Returns false when the value is not usable
	function handle:Set(value, silent)
		local cleaned = spec.clean(value)
		if cleaned == nil then
			spec.show(handle.Value)
			return false
		end
		local changed = cleaned ~= handle.Value
		handle.Value = cleaned
		spec.show(cleaned)
		if changed then
			if owner and data.flag then owner.config.changed(handle) end
			if not silent then handle:Fire() end
		end
		return true
	end

	function handle:Reset()
		return handle:Set(handle.Default)
	end

	function handle:OnChanged(fn)
		-- Wrapped so the same function can be added twice
		local function listener(value) fn(value) end
		listeners[listener] = true
		return function() listeners[listener] = nil end
	end

	function handle:SetVisible(v)
		row.Visible = v and true or false
	end

	function handle:Destroy()
		row:Destroy()
	end

	handle.Encode = function() return spec.encode and spec.encode(handle.Value) or handle.Value end
	handle.Decode = function(raw)
		if spec.decode then return spec.decode(raw) end
		return raw
	end

	spec.show(default, true)
	if data.flag then
		if owner then
			owner.config.register(handle)
			row.Destroying:Connect(function() owner.config.unregister(handle) end)
		else
			warn("[ValUI] Flag \"" .. tostring(data.flag) .. "\" ignored, its element is not inside a window")
		end
	end
	return handle
end

----------------------------------------------------------------
-- Toggle
----------------------------------------------------------------
function ValUI.Toggle(parent, data, order)
	data = data or {}
	local row, theme, height = baseRow(parent, data, order, "Toggle", 70)

	local switch = ValUI.Frame(row, {
		name = "Switch",
		size = UDim2.fromOffset(44, 24),
		position = UDim2.new(1, -58, 0, height / 2 - 12),
		color = theme.ElementHover,
		corner = 12,
	})
	local stroke = ValUI.Stroke(switch, theme.ElementStroke, 1, 0.2)
	local knob = ValUI.Frame(switch, {
		name = "Knob",
		size = UDim2.fromOffset(18, 18),
		color = WHITE,
		corner = 9,
	})

	local on = data.color or ValUI.Colors.Accent
	local handle = newHandle(row, data, data.default == true, {
		changed = data.callback,
		clean = function(v)
			if type(v) == "boolean" then return v end
			return nil
		end,
		show = function(v, instant)
			local time = instant and 0 or 0.25
			tween(switch, time, { BackgroundColor3 = v and on or theme.ElementHover })
			tween(stroke, time, { Color = v and on or theme.ElementStroke })
			tween(knob, time, { Position = UDim2.fromOffset(v and 23 or 3, 3) })
		end,
	})

	clickArea(row, "Hit", UDim2.fromScale(1, 1)).MouseButton1Click:Connect(function()
		handle:Set(not handle.Value)
	end)
	return handle
end

----------------------------------------------------------------
-- Slider
----------------------------------------------------------------
local function decimalsOf(n)
	for d = 0, 5 do
		local scaled = n * 10 ^ d
		if math.abs(scaled - math.round(scaled)) < 1e-6 then return d end
	end
	return 6
end

function ValUI.Slider(parent, data, order)
	data = data or {}
	local min, max, step = data.min or 0, data.max or 100, data.step or 1
	assert(max > min, "[ValUI] Slider max must be above min")
	assert(step > 0, "[ValUI] Slider step must be above 0")
	local places = "%." .. math.max(decimalsOf(step), decimalsOf(min), decimalsOf(max)) .. "f"
	local suffix = data.suffix or ""

	local function clean(v)
		if type(v) ~= "number" or v ~= v then return nil end
		if v >= max then return max end
		if v <= min then return min end
		-- Formatting removes float noise like 0.30000000000000004
		return tonumber(string.format(places, math.min(max, min + math.round((v - min) / step) * step)))
	end

	local row, theme, height = baseRow(parent, data, order, "Slider", 222)
	local track = ValUI.Frame(row, {
		name = "Track",
		size = UDim2.fromOffset(130, 6),
		position = UDim2.new(1, -208, 0, height / 2 - 3),
		color = theme.ElementHover,
		corner = 3,
	})
	ValUI.Stroke(track, theme.ElementStroke, 1, 0.2)
	local fill = ValUI.Frame(track, { name = "Fill", color = data.color or ValUI.Colors.Accent, corner = 3 })
	local knob = ValUI.Frame(track, { name = "Knob", size = UDim2.fromOffset(16, 16), color = WHITE, corner = 8 })
	knob.AnchorPoint = Vector2.new(0.5, 0.5)
	local field = fieldBox(row, theme, "ValueField", 56, height, 12)
	local box = textBox(field, { align = Enum.TextXAlignment.Center })
	box.Size = UDim2.new(1, -6, 1, 0)
	box.Position = UDim2.fromOffset(3, 0)

	local handle = newHandle(row, data, clean(data.default) or min, {
		changed = data.callback,
		clean = clean,
		show = function(v)
			local alpha = (v - min) / (max - min)
			fill.Size = UDim2.fromScale(alpha, 1)
			knob.Position = UDim2.fromScale(alpha, 0.5)
			box.Text = string.format(places, v) .. suffix
		end,
	})

	dragArea(clickArea(row, "Hit", UDim2.fromOffset(130, 28), UDim2.new(1, -208, 0, height / 2 - 14)), function(x)
		handle:Set(min + (max - min) * x)
	end)
	-- Type an exact number. Anything else puts the old one back.
	box.FocusLost:Connect(function()
		handle:Set(tonumber(box.Text:match("%-?%d*%.?%d+")))
	end)
	return handle
end

----------------------------------------------------------------
-- Input (text or numbers)
----------------------------------------------------------------
function ValUI.Input(parent, data, order)
	data = data or {}
	local width = data.width or 150
	local row, theme, height = baseRow(parent, data, order, "Input", width + 26)
	local field, stroke = fieldBox(row, theme, "Field", width, height, 12)
	local box = textBox(field, { placeholder = data.placeholder, clearOnFocus = data.clearOnFocus })

	local function clean(v)
		if data.numeric then
			v = tonumber(v)
			if v == nil or v ~= v or math.abs(v) == math.huge then return nil end
			return math.clamp(v, data.min or -math.huge, data.max or math.huge)
		end
		if type(v) == "number" then v = tostring(v) end
		if type(v) ~= "string" then return nil end
		if data.maxLength and utf8.len(v) and utf8.len(v) > data.maxLength then
			v = v:sub(1, utf8.offset(v, data.maxLength + 1) - 1)
		end
		return v
	end

	local default = clean(data.default)
	if default == nil then default = data.numeric and clean(0) or "" end
	local handle = newHandle(row, data, default, {
		changed = data.callback,
		clean = clean,
		show = function(v) box.Text = tostring(v) end,
	})

	box.Focused:Connect(function()
		tween(stroke, 0.25, { Color = ValUI.Colors.Accent, Transparency = 0 })
	end)
	box.FocusLost:Connect(function()
		tween(stroke, 0.25, { Color = theme.ElementStroke, Transparency = 0.2 })
		handle:Set(box.Text)
	end)
	return handle
end

----------------------------------------------------------------
-- Keybind
-- callback runs on press. With hold = true it gets true, then false on release.
-- changed runs when the key is rebound.
-- menuKey = true makes it control the window's own show / hide key.
----------------------------------------------------------------
function ValUI.Keybind(parent, data, order)
	data = data or {}
	local window = ownerOf(parent)
	local isMenu = data.menuKey == true
	assert(not isMenu or window, "[ValUI] A menuKey Keybind must be inside a window")

	local row, theme, height = baseRow(parent, data, order, "Keybind", 122)
	local field, stroke = fieldBox(row, theme, "Field", 96, height, 12)
	local label = ValUI.Label(field, {
		name = "KeyLabel",
		size = UDim2.new(1, -12, 1, 0),
		position = UDim2.fromOffset(6, 0),
		font = ValUI.Fonts.Medium,
		align = Enum.TextXAlignment.Center,
		truncate = true,
	})

	local bind, capture
	local default = isKey(data.default) and data.default or NO_KEY
	if isMenu then default = isKey(data.default) and data.default or window:GetToggleKey() end

	local handle = newHandle(row, data, default, {
		changed = data.changed,
		clean = function(v)
			if v == nil then v = NO_KEY end
			-- Without a key the menu could never be opened again
			if not isKey(v) or (isMenu and v == NO_KEY) then return nil end
			return v
		end,
		show = function(v)
			label.Text = v == NO_KEY and "None" or v.Name
			if bind then bind.key = v end
			if isMenu then window:SetToggleKey(v) end
		end,
		encode = function(v) return v == NO_KEY and "" or v.Name end,
		decode = function(raw)
			if type(raw) ~= "string" then return false end
			if raw == "" then return NO_KEY end
			local ok, key = pcall(function() return Enum.KeyCode[raw] end)
			return ok and key or false
		end,
	})

	if isMenu then
		window.menuBinds[handle] = true
	else
		bind = addBind(handle.Value, function()
			if data.callback then data.callback(data.hold and true or handle.Value) end
		end, data.hold and function()
			if data.callback then data.callback(false) end
		end or nil)
	end

	local function endCapture()
		capture = nil
		tween(stroke, 0.25, { Color = theme.ElementStroke, Transparency = 0.2 })
		label.Text = handle.Value == NO_KEY and "None" or handle.Value.Name
	end
	clickArea(field, "Hit", UDim2.fromScale(1, 1)).MouseButton1Click:Connect(function()
		if capture then
			setCapture(nil)
			return
		end
		capture = {
			cancel = endCapture,
			pick = function(key)
				setCapture(nil)
				if key == Enum.KeyCode.Escape then return end
				handle:Set(key == Enum.KeyCode.Backspace and NO_KEY or key)
			end,
		}
		label.Text = "Press a key"
		tween(stroke, 0.25, { Color = ValUI.Colors.Accent, Transparency = 0 })
		setCapture(capture)
	end)

	row.Destroying:Connect(function()
		if capture then setCapture(nil) end
		if bind then removeBind(bind) end
		if isMenu then window.menuBinds[handle] = nil end
	end)
	return handle
end

----------------------------------------------------------------
-- ColorPicker (click the row to open it)
----------------------------------------------------------------
local RAINBOW = {}
for i = 0, 6 do
	RAINBOW[i + 1] = ColorSequenceKeypoint.new(i / 6, Color3.fromHSV(i / 6 % 1, 1, 1))
end

local function hexToColor(text)
	local hex = type(text) == "string" and text:match("^%s*#?(%x%x%x%x%x%x)%s*$")
	return hex and Color3.fromHex(hex) or nil
end

function ValUI.ColorPicker(parent, data, order)
	data = data or {}
	local row, theme, height = baseRow(parent, data, order, "ColorPicker", 70)
	row.ClipsDescendants = true

	local swatch = ValUI.Frame(row, {
		name = "Swatch",
		size = UDim2.fromOffset(44, 24),
		position = UDim2.new(1, -58, 0, height / 2 - 12),
		corner = 8,
	})
	ValUI.Stroke(swatch, WHITE, 1, 0.6)

	local panel = ValUI.Frame(row, {
		name = "Panel",
		size = UDim2.new(1, -40, 0, 146),
		position = UDim2.fromOffset(20, height + 2),
		transparent = true,
	})
	panel.Visible = false

	-- Saturation runs left to right, brightness bottom to top
	local square = ValUI.Frame(panel, { name = "Square", size = UDim2.new(1, 0, 0, 80), corner = 8 })
	local whiteLayer = ValUI.Frame(square, { name = "White", size = UDim2.fromScale(1, 1), color = WHITE, corner = 8 })
	gradient(whiteLayer, ColorSequence.new(WHITE), 0, NumberSequence.new(0, 1))
	local blackLayer = ValUI.Frame(square, { name = "Black", size = UDim2.fromScale(1, 1), color = Color3.new(), corner = 8 })
	gradient(blackLayer, ColorSequence.new(WHITE), 90, NumberSequence.new(1, 0))
	blackLayer.ZIndex = 2

	local hue = ValUI.Frame(panel, {
		name = "Hue",
		size = UDim2.new(1, 0, 0, 12),
		position = UDim2.fromOffset(0, 90),
		color = WHITE,
		corner = 6,
	})
	gradient(hue, ColorSequence.new(RAINBOW), 0)

	local function cursor(on)
		local c = ValUI.Frame(on, { name = "Cursor", size = UDim2.fromOffset(12, 12), corner = 6 })
		c.AnchorPoint = Vector2.new(0.5, 0.5)
		c.ZIndex = 3
		ValUI.Stroke(c, WHITE, 2)
		return c
	end
	local squareCursor, hueCursor = cursor(square), cursor(hue)

	local hexField = ValUI.Frame(panel, {
		name = "HexField",
		size = UDim2.fromOffset(96, 26),
		position = UDim2.fromOffset(0, 112),
		color = theme.ElementHover,
		corner = 8,
	})
	local hexBox = textBox(hexField, { align = Enum.TextXAlignment.Center })

	-- Kept apart from the color, since grey and black have no hue of their own
	local h, s, v = 0, 0, 1
	local dragging = false

	local handle = newHandle(row, data, typeof(data.default) == "Color3" and data.default or WHITE, {
		changed = data.callback,
		clean = function(c)
			if typeof(c) == "Color3" then return c end
			return hexToColor(c)
		end,
		show = function(c)
			if not dragging then
				local newH, newS, newV = c:ToHSV()
				if newS > 0 and newV > 0 then h = newH end
				if newV > 0 then s = newS end
				v = newV
			end
			swatch.BackgroundColor3 = c
			square.BackgroundColor3 = Color3.fromHSV(h, 1, 1)
			squareCursor.BackgroundColor3 = c
			squareCursor.Position = UDim2.fromScale(s, 1 - v)
			hueCursor.BackgroundColor3 = Color3.fromHSV(h, 1, 1)
			hueCursor.Position = UDim2.fromScale(h, 0.5)
			hexBox.Text = "#" .. c:ToHex():upper()
		end,
		encode = function(c) return "#" .. c:ToHex() end,
		decode = function(raw) return hexToColor(raw) or false end,
	})

	local function drag()
		dragging = true
		handle:Set(Color3.fromHSV(h, s, v))
		dragging = false
	end
	dragArea(clickArea(square, "Hit", UDim2.fromScale(1, 1)), function(x, y)
		s, v = x, 1 - y
		drag()
	end)
	dragArea(clickArea(hue, "Hit", UDim2.new(1, 0, 1, 10), UDim2.fromOffset(0, -5)), function(x)
		h = math.min(x, 0.999) -- 1 is the same red as 0
		drag()
	end)
	hexBox.FocusLost:Connect(function() handle:Set(hexBox.Text) end)

	local open, token = false, 0
	function handle:SetOpen(value)
		open = value and true or false
		token += 1
		local mine = token
		if open then panel.Visible = true end
		local t = tween(row, 0.3, { Size = UDim2.new(1, 0, 0, open and height + 150 or height) })
		local function finish()
			if mine == token and not open then panel.Visible = false end
		end
		if t then t.Completed:Once(finish) else finish() end
	end
	clickArea(row, "Hit", UDim2.new(1, 0, 0, height)).MouseButton1Click:Connect(function()
		handle:SetOpen(not open)
	end)
	return handle
end

----------------------------------------------------------------
-- Config
-- Remembers every element that has a flag. Roblox gives client UI nowhere
-- to save, so the caller supplies load and save. Without them, configs last
-- until the player leaves.
--   config = {
--       name = "default",
--       autoSave = true,   -- save a second after a change
--       autoLoad = true,   -- load when the window opens
--       load = function(name) return text end,  -- nil when nothing is saved
--       save = function(name, text) end,
--   }
----------------------------------------------------------------
local sessionConfigs = {}

local function newConfig(options)
	local on = options ~= nil
	options = options or {}
	local load = options.load or function(name) return sessionConfigs[name] end
	local save = options.save or function(name, text) sessionConfigs[name] = text end

	local config = { flags = {}, enabled = on, name = options.name or "default" }
	local data = {}      -- flag = JSON friendly value, kept for tabs not built yet
	local pending = {}   -- flags loaded but not yet given to an element
	local loading = false
	-- Stays false after a failed load, so autosave cannot wipe good data
	local ready = options.autoLoad == false
	local closed = false
	local dirty, saveToken, loadToken = false, 0, 0

	local function apply(handle, fire)
		local value = handle.Decode(data[handle.Flag])
		loading = true
		local ok = handle:Set(value, true)
		-- A saved value that no longer makes sense falls back to the default
		if not ok then handle:Reset() end
		loading = false
		if ok and fire then handle:Fire() end
	end

	function config.register(handle)
		local flag = handle.Flag
		if config.flags[flag] then warn("[ValUI] Flag \"" .. tostring(flag) .. "\" is used twice") end
		config.flags[flag] = handle
		if data[flag] == nil then return end
		apply(handle, false)
		if pending[flag] then
			pending[flag] = nil
			-- Deferred, so the caller has the handle before its callback runs
			task.defer(function()
				if config.flags[flag] == handle then handle:Fire() end
			end)
		end
	end

	function config.unregister(handle)
		if config.flags[handle.Flag] == handle then config.flags[handle.Flag] = nil end
	end

	function config.changed(handle)
		if loading or closed then return end
		data[handle.Flag] = handle.Encode()
		dirty = true
		if not on or not ready or options.autoSave == false then return end
		saveToken += 1
		local token = saveToken
		task.delay(1, function()
			if token == saveToken and dirty then config.save() end
		end)
	end

	function config.save(name)
		for flag, handle in config.flags do data[flag] = handle.Encode() end
		saveToken += 1
		dirty = false
		local text = HttpService:JSONEncode(data)
		local ok, err = pcall(save, name or config.name, text)
		if not ok then
			dirty = true
			warn("[ValUI] Config did not save:", err)
			return false, err
		end
		if name == nil then ready = true end
		return true
	end

	function config.load(name)
		loadToken += 1
		local token = loadToken
		local ok, text = pcall(load, name or config.name)
		if token ~= loadToken then return false, "Another load started" end
		if not ok then
			warn("[ValUI] Config did not load:", text)
			return false, text
		end
		if text == nil or text == "" then
			ready = true
			return false, "Nothing saved"
		end
		local decoded, result = pcall(function() return HttpService:JSONDecode(text) end)
		if not decoded or type(result) ~= "table" then
			warn("[ValUI] Config is not valid JSON, so it was ignored")
			return false, "Bad data"
		end

		data, pending = result, {}
		for flag in data do pending[flag] = true end
		for flag, handle in table.clone(config.flags) do
			pending[flag] = nil
			if data[flag] ~= nil then
				apply(handle, true)
			else
				loading = true
				handle:Reset()
				loading = false
			end
		end
		ready, dirty = true, false
		return true
	end

	function config.reset()
		data, pending = {}, {}
		for _, handle in table.clone(config.flags) do handle:Reset() end
	end

	-- Runs on unload. Saves anything still waiting on the autosave delay.
	function config.close()
		closed = true
		if on and ready and dirty and options.autoSave ~= false then config.save() end
		saveToken += 1
	end

	return config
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

local openWindows = {}

function ValUI.Window(props)
	props = props or {}
	local size = props.size or { 475, 500 }
	local w, h = size[1], size[2]
	local toggleKey = props.toggleKey or Enum.KeyCode.RightShift
	local themeName = ValUI.Themes[props.theme] and props.theme or ValUI.DefaultTheme
	local theme = ValUI.Themes[themeName]
	local tabs = props.tabs or {}
	local hasTabs = #tabs > 0
	local window = {}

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

	-- Menu key
	local menuBind = addBind(toggleKey, function() setVisible(not (shown and frame.Visible)) end)

	-- Content. Body clips the slide animation between tabs.
	local bodyTop = hasTabs and (TOPBAR + STRIP + 2) or TOPBAR
	local body = ValUI.Frame(frame, {
		name = "Body",
		size = UDim2.new(1, 0, 1, -bodyTop - (hasStatusBar and 40 or 10)),
		position = UDim2.fromOffset(0, bodyTop),
		transparent = true,
	})
	body.ClipsDescendants = true

	-- One page per tab, built the first time it opens and then kept
	local pages = {}
	local tabCallbacks = {}
	local rebuilds = {}
	local function newFrame(visible)
		local scroll = ValUI.ScrollFrame(body, { name = "Content", transparent = true })
		scroll.Visible = visible
		scroll:SetAttribute("ValUITheme", themeName)
		ValUI.Padding(scroll, 6, 19, 14, 19)
		owners[scroll] = window
		return scroll
	end
	local function getPage(name)
		if not pages[name] then pages[name] = { frame = newFrame(false), built = false } end
		return pages[name]
	end
	local function build(name)
		local page = getPage(name)
		if page.built or not tabCallbacks[name] then return end
		page.built = true
		local ok, err = pcall(tabCallbacks[name], page.frame)
		if not ok then warn("[ValUI] Tab error:", err) end
	end

	-- Tab strip
	local sidebar
	local tabButtons = {}
	local activeTab = ""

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
			rebuilds[tab.name] = tab.rebuild == true
			getPage(tab.name)
		end
	end

	-- Window object
	window.Gui = gui
	window.Frame = frame
	window.TitleBar = titleBar
	window.TitleLabel = titleLabel
	window.Profile = profile
	window.Content = hasTabs and pages[tabs[1].name].frame or newFrame(true)
	window.CountLabel = countLabel
	window.Sidebar = sidebar
	window.menuBinds = {}
	window.config = newConfig(props.config)
	window.Flags = window.config.flags

	function window:SetVisible(v)
		setVisible(v)
	end

	function window:SetTitle(t)
		titleLabel.Text = t
	end

	function window:ClearContent()
		for _, child in window.Content:GetChildren() do
			if child:IsA("GuiObject") then child:Destroy() end
		end
	end

	function window:SetCount(n)
		setCount(n .. " items")
	end

	-- The callback fills the tab once, the first time it opens
	function window:SetTabCallback(name, fn)
		tabCallbacks[name] = fn
		getPage(name).built = false
	end

	-- The tab's frame, for adding elements without a callback
	function window:Tab(name)
		return getPage(name).frame
	end

	function window:GetToggleKey()
		return menuBind.key
	end

	function window:SetToggleKey(key)
		assert(isKey(key) and key ~= NO_KEY, "[ValUI] SetToggleKey needs an Enum.KeyCode")
		if menuBind.key == key then return end
		menuBind.key = key
		for handle in table.clone(window.menuBinds) do handle:Set(key) end
	end

	-- Both return true, or false and a reason. They can yield.
	function window:SaveConfig(name)
		return window.config.save(name)
	end

	function window:LoadConfig(name)
		return window.config.load(name)
	end

	function window:ResetConfig()
		window.config.reset()
	end

	local unloaded = false
	local cleanups = {}
	function window:OnUnload(fn)
		table.insert(cleanups, fn)
	end

	-- Removes the window, its keybinds and connections, then runs OnUnload functions
	function window:Unload()
		if unloaded then return end
		unloaded = true
		openWindows[window] = nil
		-- Spawned because save can yield. It reads every value before it does.
		task.spawn(window.config.close)
		removeBind(menuBind)
		gui:Destroy()
		for frameKey, owner in table.clone(owners) do
			if owner == window then owners[frameKey] = nil end
		end
		for _, fn in cleanups do task.spawn(fn) end
	end

	function window:Destroy()
		window:Unload()
	end
	gui.Destroying:Connect(function() window:Unload() end)

	local switchToken = 0
	local function open(name, force)
		if not tabButtons[name] and not tabCallbacks[name] and not pages[name] then
			warn("[ValUI] There is no tab named " .. tostring(name))
			return
		end
		if name == activeTab and not force and getPage(name).built then return end
		switchToken += 1
		local token = switchToken
		local previous, current = tabButtons[activeTab], tabButtons[name]
		local last = pages[activeTab]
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

		local page = getPage(name)
		if tabCallbacks[name] and page.built and (force or rebuilds[name]) then
			-- A new frame, so an old callback that is still waiting cannot add to it
			owners[page.frame] = nil
			page.frame:Destroy()
			page.frame = newFrame(false)
			page.built = false
		end
		if last and last ~= page then last.frame.Visible = false end
		page.frame.Visible = true
		window.Content = page.frame
		if not page.built and tabCallbacks[name] then setCount("Loading...") end

		-- Slide in from the side the new tab is on
		if animated() then
			local from = 0
			if previous and current and previous ~= current then
				from = current.index > previous.index and 60 or -60
			end
			page.frame.Position = UDim2.fromOffset(from, from == 0 and 14 or 0)
			tween(page.frame, 0.45, { Position = UDim2.new() })
		end

		build(name)

		-- A callback can yield. If another tab was opened meanwhile, leave its count alone.
		if token ~= switchToken or unloaded then return end
		local count = 0
		for _, child in page.frame:GetChildren() do
			if child:IsA("GuiObject") then count += 1 end
		end
		window:SetCount(count)
	end

	function window:SwitchTab(name)
		if hasTabs then open(name, rebuilds[name]) end
	end

	-- Runs the open tab's callback again. Handles from that tab stop working.
	function window:Refresh()
		if activeTab ~= "" then open(activeTab, true) end
	end

	gui.Parent = props.parent or Players.LocalPlayer.PlayerGui
	if props.visible ~= false then setVisible(true) end

	openWindows[window] = true

	-- Deferred, so the caller can set callbacks first. Opens the first tab unless
	-- the caller already opened one, then loads the config.
	task.defer(function()
		if unloaded then return end
		if hasTabs and props.autoStart ~= false and activeTab == "" then
			task.spawn(function() window:SwitchTab(tabs[1].name) end)
		end
		if not window.config.enabled then return end
		-- Saved settings should apply without the player opening each tab
		for _, tab in tabs do
			if not rebuilds[tab.name] then task.spawn(build, tab.name) end
		end
		if props.config.autoLoad ~= false then window.config.load() end
	end)

	return window
end

-- Unloads every window and toast
local toastGuis = {}
function ValUI.Unload()
	for window in table.clone(openWindows) do window:Unload() end
	for gui in table.clone(toastGuis) do gui:Destroy() end
	table.clear(toastGuis)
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
		toastGuis[gui] = true
		gui.Destroying:Connect(function() toastGuis[gui] = nil end)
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
-- Codes are checked by your own server script through a RemoteFunction
-- named LoginCheck, so they never exist on the client.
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
