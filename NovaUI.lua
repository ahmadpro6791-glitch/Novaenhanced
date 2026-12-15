--[[
    NovaUI 1.1.0
    UI library for Roblox executor scripts (Luau).

    Windows, tabs, sections, labels, paragraphs, buttons, toggles, sliders,
    dropdowns (single/multi/searchable), inputs, keybinds, color pickers,
    notifications, themes (live switching), per-window search and config files.

    Needs: a LocalScript-capable environment (executor). Optional executor
    functions: gethui / protect_gui (hiding the GUI), writefile / readfile /
    isfile / isfolder / makefolder / listfiles (configs).

    Docs: see README.md and docs/API.md
]]

local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")
local HttpService = game:GetService("HttpService")
local CoreGui = game:GetService("CoreGui")

local RGB = Color3.fromRGB

local Library = {
    Version = "1.1.0",
    Windows = {},
    Flags = {}, -- Orion-compatible flag registry (flag -> element); see Library:MakeWindow
}

Library.Themes = {
    Dark = {
        Background = RGB(16, 16, 20), Surface = RGB(22, 22, 28), Element = RGB(30, 30, 38),
        ElementHover = RGB(40, 40, 50), Accent = RGB(99, 102, 241), Text = RGB(236, 236, 242),
        SubText = RGB(140, 140, 156), Stroke = RGB(48, 48, 60),
        Success = RGB(34, 197, 94), Warning = RGB(234, 179, 8), Danger = RGB(239, 68, 68),
    },
    Midnight = {
        Background = RGB(10, 12, 22), Surface = RGB(15, 18, 32), Element = RGB(22, 26, 44),
        ElementHover = RGB(32, 37, 60), Accent = RGB(56, 189, 248), Text = RGB(226, 232, 245),
        SubText = RGB(128, 140, 170), Stroke = RGB(38, 45, 72),
        Success = RGB(52, 211, 153), Warning = RGB(250, 204, 21), Danger = RGB(248, 113, 113),
    },
    Rose = {
        Background = RGB(20, 14, 18), Surface = RGB(28, 19, 25), Element = RGB(38, 26, 34),
        ElementHover = RGB(50, 34, 44), Accent = RGB(244, 63, 94), Text = RGB(245, 233, 238),
        SubText = RGB(165, 135, 148), Stroke = RGB(64, 44, 56),
        Success = RGB(74, 222, 128), Warning = RGB(251, 191, 36), Danger = RGB(251, 113, 133),
    },
    Light = {
        Background = RGB(243, 244, 248), Surface = RGB(255, 255, 255), Element = RGB(236, 238, 244),
        ElementHover = RGB(224, 227, 236), Accent = RGB(79, 70, 229), Text = RGB(24, 24, 32),
        SubText = RGB(100, 104, 120), Stroke = RGB(206, 210, 222),
        Success = RGB(22, 163, 74), Warning = RGB(202, 138, 4), Danger = RGB(220, 38, 38),
    },
}

------------------------------------------------------------------------------
-- Utilities
------------------------------------------------------------------------------

local function create(className, props, children)
    local inst = Instance.new(className)
    local parent
    for key, value in pairs(props or {}) do
        if key == "Parent" then
            parent = value
        else
            inst[key] = value
        end
    end
    for _, child in ipairs(children or {}) do
        child.Parent = inst
    end
    if parent then
        inst.Parent = parent
    end
    return inst
end

local function tween(inst, duration, props, style)
    local t = TweenService:Create(
        inst,
        TweenInfo.new(duration, style or Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
        props
    )
    t:Play()
    return t
end

local function safeCall(fn, ...)
    if type(fn) ~= "function" then
        return
    end
    local ok, err = pcall(fn, ...)
    if not ok then
        warn("[NovaUI] callback error: " .. tostring(err))
    end
end

local function shallowCopy(t)
    local out = {}
    for k, v in pairs(t) do
        out[k] = v
    end
    return out
end

local function indexOf(list, value)
    for i, v in ipairs(list) do
        if v == value then
            return i
        end
    end
    return nil
end

local function toHex(c)
    return string.format(
        "#%02X%02X%02X",
        math.floor(c.R * 255 + 0.5),
        math.floor(c.G * 255 + 0.5),
        math.floor(c.B * 255 + 0.5)
    )
end

local function fromHex(text)
    local r, g, b = string.match(tostring(text), "^%s*#?(%x%x)(%x%x)(%x%x)%s*$")
    if not r then
        return nil
    end
    return RGB(tonumber(r, 16), tonumber(g, 16), tonumber(b, 16))
end

-- Collects connections, instances and cleanup functions and releases them together.
local Janitor = {}
Janitor.__index = Janitor

function Janitor.new()
    return setmetatable({ items = {} }, Janitor)
end

function Janitor:Add(item)
    self.items[#self.items + 1] = item
    return item
end

function Janitor:Clean()
    local items = self.items
    self.items = {}
    for _, item in ipairs(items) do
        local kind = typeof(item)
        if kind == "RBXScriptConnection" then
            item:Disconnect()
        elseif kind == "Instance" then
            item:Destroy()
        elseif kind == "function" then
            pcall(item)
        end
    end
end

local function resolveGuiParent()
    if type(gethui) == "function" then
        local ok, ui = pcall(gethui)
        if ok and typeof(ui) == "Instance" then
            return ui
        end
    end
    local ok = pcall(function()
        local probe = Instance.new("Folder")
        probe.Parent = CoreGui
        probe:Destroy()
    end)
    if ok then
        return CoreGui
    end
    return Players.LocalPlayer:WaitForChild("PlayerGui")
end

local function protectGui(gui)
    if type(protectgui) == "function" then
        pcall(protectgui, gui)
    elseif type(syn) == "table" and type(syn.protect_gui) == "function" then
        pcall(syn.protect_gui, gui)
    end
end

local function getEnv()
    if type(getgenv) == "function" then
        local ok, env = pcall(getgenv)
        if ok and type(env) == "table" then
            return env
        end
    end
    return _G
end

local function isPointerStart(input)
    local t = input.UserInputType
    return t == Enum.UserInputType.MouseButton1 or t == Enum.UserInputType.Touch
end

local function isPointerMove(input)
    local t = input.UserInputType
    return t == Enum.UserInputType.MouseMovement or t == Enum.UserInputType.Touch
end

-- Icons are drawn from rounded bars because Gotham has no arrow, check or close glyphs
-- (those characters render as empty boxes).
local Icons = {}

local function iconBar(window, box, bars, size, position, rotation, colorSource)
    local bar = create("Frame", {
        AnchorPoint = Vector2.new(0.5, 0.5),
        Position = position,
        Size = size,
        Rotation = rotation,
        BorderSizePixel = 0,
        Parent = box,
    })
    create("UICorner", { CornerRadius = UDim.new(1, 0), Parent = bar })
    window:_bind(bar, "BackgroundColor3", colorSource)
    bars[#bars + 1] = bar
end

local function iconBox(parent, name, w, h)
    return create("Frame", {
        Name = name,
        AnchorPoint = Vector2.new(0.5, 0.5),
        Size = UDim2.new(0, w, 0, h),
        BackgroundTransparency = 1,
        Parent = parent,
    })
end

-- Points down at Rotation 0; rotate the returned frame to point elsewhere.
function Icons.chevron(window, parent, colorSource)
    local box, bars = iconBox(parent, "Chevron", 12, 12), {}
    iconBar(window, box, bars, UDim2.new(0, 7, 0, 2), UDim2.new(0, 3.75, 0, 6.25), 45, colorSource)
    iconBar(window, box, bars, UDim2.new(0, 7, 0, 2), UDim2.new(0, 8.25, 0, 6.25), -45, colorSource)
    return box, bars
end

function Icons.check(window, parent, colorSource)
    local box, bars = iconBox(parent, "Check", 12, 12), {}
    iconBar(window, box, bars, UDim2.new(0, 4.5, 0, 2), UDim2.new(0, 3.2, 0, 7.2), 45, colorSource)
    iconBar(window, box, bars, UDim2.new(0, 9, 0, 2), UDim2.new(0, 7.6, 0, 6), -45, colorSource)
    return box, bars
end

function Icons.close(window, parent, colorSource)
    local box, bars = iconBox(parent, "Close", 12, 12), {}
    iconBar(window, box, bars, UDim2.new(0, 13, 0, 2), UDim2.new(0.5, 0, 0.5, 0), 45, colorSource)
    iconBar(window, box, bars, UDim2.new(0, 13, 0, 2), UDim2.new(0.5, 0, 0.5, 0), -45, colorSource)
    return box, bars
end

function Icons.minus(window, parent, colorSource)
    local box, bars = iconBox(parent, "Minus", 12, 12), {}
    iconBar(window, box, bars, UDim2.new(0, 12, 0, 2), UDim2.new(0.5, 0, 0.5, 0), 0, colorSource)
    return box, bars
end

function Icons.menu(window, parent, colorSource)
    local box, bars = iconBox(parent, "Menu", 16, 14), {}
    for i = 0, 2 do
        iconBar(window, box, bars, UDim2.new(0, 16, 0, 2), UDim2.new(0.5, 0, 0, 2 + i * 5), 0, colorSource)
    end
    return box, bars
end

-- Text boxes get a 1px border that turns accent-colored while focused.
local function focusRing(window, box)
    local stroke = create("UIStroke", {
        Thickness = 1,
        ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
        Parent = box,
    })
    window:_bind(stroke, "Color", "Stroke")
    box.Focused:Connect(function()
        tween(stroke, 0.12, { Color = window.Theme.Accent })
    end)
    box.FocusLost:Connect(function()
        tween(stroke, 0.12, { Color = window.Theme.Stroke })
    end)
end

-- Calls onMove(Vector2) while a pointer drags that started on `frame`.
-- The global InputChanged connection only exists during a drag.
local function trackDrag(frame, onMove, janitor, onEnd)
    local moveConn
    local function stop()
        if moveConn then
            moveConn:Disconnect()
            moveConn = nil
        end
    end
    janitor:Add(frame.InputBegan:Connect(function(input)
        if not isPointerStart(input) then
            return
        end
        onMove(Vector2.new(input.Position.X, input.Position.Y))
        stop()
        moveConn = UserInputService.InputChanged:Connect(function(changed)
            if isPointerMove(changed) then
                onMove(Vector2.new(changed.Position.X, changed.Position.Y))
            end
        end)
        local endConn
        endConn = input.Changed:Connect(function()
            if input.UserInputState == Enum.UserInputState.End then
                endConn:Disconnect()
                stop()
                if onEnd then
                    onEnd()
                end
            end
        end)
    end))
    janitor:Add(stop)
end

------------------------------------------------------------------------------
-- Classes
------------------------------------------------------------------------------

local Window = {}
Window.__index = Window

local Tab = {}
Tab.__index = Tab

local Section = {}
Section.__index = Section

local Elements = {}

------------------------------------------------------------------------------
-- Theming
------------------------------------------------------------------------------

function Window:_resolve(source)
    if type(source) == "function" then
        return source(self.Theme)
    end
    return self.Theme[source]
end

-- Binds a property to a theme key (or a function(theme) -> value) and applies it now.
function Window:_bind(inst, prop, source)
    local map = self._themed[inst]
    if not map then
        map = {}
        self._themed[inst] = map
    end
    map[prop] = source
    if self._bindTab then
        self._owner[inst] = self._bindTab
    end
    inst[prop] = self:_resolve(source)
end

function Window:SetTheme(nameOrTable)
    local source
    if type(nameOrTable) == "table" then
        source = nameOrTable
    else
        source = Library.Themes[nameOrTable]
    end
    if not source then
        return false
    end
    local merged = shallowCopy(Library.Themes.Dark)
    for k, v in pairs(source) do
        merged[k] = v
    end
    self.Theme = merged
    local active = self.ActiveTab
    for inst, map in pairs(self._themed) do
        if inst.Parent == nil then
            self._themed[inst] = nil
        else
            -- Only the window chrome and the visible tab are animated; hidden tabs are assigned directly.
            local owner = self._owner[inst]
            local animate = owner == nil or owner == active
            for prop, src in pairs(map) do
                local value = self:_resolve(src)
                if animate then
                    tween(inst, 0.2, { [prop] = value })
                else
                    inst[prop] = value
                end
            end
        end
    end
    return true
end

------------------------------------------------------------------------------
-- Element plumbing
------------------------------------------------------------------------------

local function newRow(ctx, opts, controlWidth, interactive)
    local window = ctx.Window
    ctx.Order = (ctx.Order or 0) + 1

    local row = create("Frame", {
        Name = "Row",
        Size = UDim2.new(1, 0, 0, 0),
        AutomaticSize = Enum.AutomaticSize.Y,
        BorderSizePixel = 0,
        LayoutOrder = ctx.Order,
        Parent = ctx.Container,
    })
    window:_bind(row, "BackgroundColor3", "Element")
    create("UICorner", { CornerRadius = UDim.new(0, 6), Parent = row })
    local stroke = create("UIStroke", {
        Thickness = 1,
        ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
        Parent = row,
    })
    window:_bind(stroke, "Color", "Stroke")
    create("UIPadding", {
        PaddingTop = UDim.new(0, 7),
        PaddingBottom = UDim.new(0, 7),
        PaddingLeft = UDim.new(0, 10),
        PaddingRight = UDim.new(0, 10),
        Parent = row,
    })
    create("UIListLayout", {
        SortOrder = Enum.SortOrder.LayoutOrder,
        Padding = UDim.new(0, 6),
        Parent = row,
    })

    local head = create("Frame", {
        Name = "Head",
        Size = UDim2.new(1, 0, 0, 20),
        BackgroundTransparency = 1,
        LayoutOrder = 1,
        Parent = row,
    })
    local title = create("TextLabel", {
        Name = "Title",
        Size = UDim2.new(1, -(controlWidth + 8), 1, 0),
        BackgroundTransparency = 1,
        Font = Enum.Font.GothamBold,
        TextSize = 13,
        TextXAlignment = Enum.TextXAlignment.Left,
        TextTruncate = Enum.TextTruncate.AtEnd,
        Text = tostring(opts.Title or opts.Name or opts.Text or ""),
        Parent = head,
    })
    window:_bind(title, "TextColor3", "Text")

    local description = opts.Description or ""
    local desc = create("TextLabel", {
        Name = "Description",
        Size = UDim2.new(1, 0, 0, 0),
        AutomaticSize = Enum.AutomaticSize.Y,
        BackgroundTransparency = 1,
        Font = Enum.Font.GothamMedium,
        TextSize = 12,
        TextWrapped = true,
        TextXAlignment = Enum.TextXAlignment.Left,
        TextYAlignment = Enum.TextYAlignment.Top,
        Text = description,
        Visible = description ~= "",
        LayoutOrder = 2,
        Parent = row,
    })
    window:_bind(desc, "TextColor3", "SubText")

    if interactive then
        row.MouseEnter:Connect(function()
            tween(row, 0.12, { BackgroundColor3 = window.Theme.ElementHover })
            tween(stroke, 0.12, { Color = window.Theme.Accent })
        end)
        row.MouseLeave:Connect(function()
            tween(row, 0.12, { BackgroundColor3 = window.Theme.Element })
            tween(stroke, 0.12, { Color = window.Theme.Stroke })
        end)
    end

    return { Row = row, Head = head, Title = title, Desc = desc }
end

local function baseElement(ctx, opts, kind)
    local window = ctx.Window
    local el = {
        Type = kind,
        Flag = opts.Flag,
        Window = window,
        _callback = opts.Callback,
        _throttle = opts.Throttle,
        _listeners = {},
        _janitor = Janitor.new(),
    }
    if el.Flag then
        if window.Elements[el.Flag] then
            warn("[NovaUI] duplicate flag '" .. tostring(el.Flag) .. "', the newer element replaces the older one")
        end
        window.Elements[el.Flag] = el
    end
    window.Janitor:Add(function()
        el._janitor:Clean()
    end)

    function el:Get()
        return self.Value
    end

    function el:OnChanged(fn)
        self._listeners[#self._listeners + 1] = fn
        return function()
            local i = indexOf(self._listeners, fn)
            if i then
                table.remove(self._listeners, i)
            end
        end
    end

    return el
end

local function fire(el, value)
    safeCall(el._callback, value)
    for _, fn in ipairs(el._listeners) do
        safeCall(fn, value)
    end
end

-- Stores the value and notifies listeners. With opts.Throttle (seconds) the first change fires at once,
-- later changes inside the interval are coalesced and the latest value is delivered when it ends.
local function commit(window, el, value, silent)
    el.Value = value
    if el.Flag then
        window.Flags[el.Flag] = value
    end
    if silent then
        el._dirty = false
        return
    end
    local interval = el._throttle
    if not interval or interval <= 0 then
        fire(el, value)
        return
    end
    local now = os.clock()
    local wait = (el._lastFire or -math.huge) + interval - now
    if wait <= 0 then
        el._lastFire = now
        el._dirty = false
        fire(el, value)
    else
        el._dirty = true
        if not el._timer then
            el._timer = true
            task.delay(wait, function()
                el._timer = nil
                if el._destroyed or window._destroyed or not el._dirty then
                    return
                end
                el._dirty = false
                el._lastFire = os.clock()
                fire(el, el.Value)
            end)
        end
    end
end

local function finish(ctx, el, parts)
    local window = ctx.Window
    local item = { row = parts.Row, title = parts.Title.Text, visible = true }
    table.insert(ctx.Tab.Items, item)
    el.Row = parts.Row

    function el:SetTitle(text)
        text = tostring(text)
        parts.Title.Text = text
        item.title = text
    end

    function el:SetDescription(text)
        text = text or ""
        parts.Desc.Text = text
        parts.Desc.Visible = text ~= ""
    end

    function el:SetVisible(visible)
        item.visible = visible and true or false
        parts.Row.Visible = item.visible and window:_matches(item)
    end

    function el:Destroy()
        el._destroyed = true
        local i = indexOf(ctx.Tab.Items, item)
        if i then
            table.remove(ctx.Tab.Items, i)
        end
        if el.Flag and window.Elements[el.Flag] == el then
            window.Elements[el.Flag] = nil
            window.Flags[el.Flag] = nil
        end
        el._janitor:Clean()
        parts.Row:Destroy()
    end

    if el.Flag then
        window.Flags[el.Flag] = el.Value
    end
    return el
end

------------------------------------------------------------------------------
-- Elements
------------------------------------------------------------------------------

Elements.Label = function(ctx, opts)
    local parts = newRow(ctx, opts, 0, false)
    local el = baseElement(ctx, opts, "Label")
    function el:Set(text)
        self:SetTitle(text)
    end
    return finish(ctx, el, parts)
end

Elements.Paragraph = function(ctx, opts)
    local mapped = { Title = opts.Title or "", Description = opts.Content or opts.Description or "" }
    local parts = newRow(ctx, mapped, 0, false)
    parts.Head.Visible = mapped.Title ~= ""
    local el = baseElement(ctx, opts, "Paragraph")
    function el:Set(title, content)
        self:SetTitle(title or "")
        parts.Head.Visible = (title or "") ~= ""
        self:SetDescription(content)
    end
    return finish(ctx, el, parts)
end

Elements.Divider = function(ctx, opts)
    ctx.Order = (ctx.Order or 0) + 1
    local line = create("Frame", {
        Name = "Divider",
        Size = UDim2.new(1, 0, 0, 1),
        BorderSizePixel = 0,
        LayoutOrder = ctx.Order,
        Parent = ctx.Container,
    })
    ctx.Window:_bind(line, "BackgroundColor3", "Stroke")
    return { Row = line, Destroy = function() line:Destroy() end }
end

Elements.Button = function(ctx, opts)
    local window = ctx.Window
    local parts = newRow(ctx, opts, 20, true)
    local el = baseElement(ctx, opts, "Button")

    local glyph = Icons.chevron(window, parts.Head, "Accent")
    glyph.Position = UDim2.new(1, -8, 0.5, 0)
    glyph.Rotation = -90

    local click = create("TextButton", {
        Name = "Click",
        Size = UDim2.new(1, 0, 1, 0),
        BackgroundTransparency = 1,
        Text = "",
        ZIndex = 2,
        Parent = parts.Head,
    })

    function el:Fire()
        safeCall(self._callback)
    end

    function el:SetCallback(fn)
        self._callback = fn
    end

    function el:Set(text)
        self:SetTitle(text)
    end

    click.MouseButton1Click:Connect(function()
        glyph.Position = UDim2.new(1, -2, 0.5, 0)
        tween(glyph, 0.25, { Position = UDim2.new(1, -8, 0.5, 0) }, Enum.EasingStyle.Back)
        el:Fire()
    end)

    return finish(ctx, el, parts)
end

Elements.Toggle = function(ctx, opts)
    local window = ctx.Window
    local parts = newRow(ctx, opts, 40, true)
    local el = baseElement(ctx, opts, "Toggle")
    el.Value = opts.Default == true

    local track = create("Frame", {
        Name = "Track",
        AnchorPoint = Vector2.new(1, 0.5),
        Position = UDim2.new(1, 0, 0.5, 0),
        Size = UDim2.new(0, 36, 0, 18),
        BorderSizePixel = 0,
        Parent = parts.Head,
    })
    create("UICorner", { CornerRadius = UDim.new(1, 0), Parent = track })
    window:_bind(track, "BackgroundColor3", function(theme)
        return el.Value and (opts.Color or theme.Accent) or theme.Stroke
    end)
    local knob = create("Frame", {
        Name = "Knob",
        AnchorPoint = Vector2.new(0, 0.5),
        Size = UDim2.new(0, 14, 0, 14),
        BackgroundColor3 = RGB(255, 255, 255),
        BorderSizePixel = 0,
        Parent = track,
    })
    create("UICorner", { CornerRadius = UDim.new(1, 0), Parent = knob })

    local function render(animate)
        local on = el.Value
        local pos = on and UDim2.new(1, -17, 0.5, 0) or UDim2.new(0, 3, 0.5, 0)
        local color = on and (opts.Color or window.Theme.Accent) or window.Theme.Stroke
        if animate then
            tween(knob, 0.15, { Position = pos })
            tween(track, 0.15, { BackgroundColor3 = color })
        else
            knob.Position = pos
            track.BackgroundColor3 = color
        end
    end
    render(false)

    function el:Set(value, silent)
        value = value and true or false
        if value == self.Value then
            return
        end
        commit(window, self, value, silent)
        render(true)
    end

    function el:Toggle()
        self:Set(not self.Value)
    end

    function el:Serialize()
        return self.Value
    end

    function el:Deserialize(data)
        self:Set(data == true)
    end

    local click = create("TextButton", {
        Name = "Click",
        Size = UDim2.new(1, 0, 1, 0),
        BackgroundTransparency = 1,
        Text = "",
        ZIndex = 2,
        Parent = parts.Head,
    })
    click.MouseButton1Click:Connect(function()
        el:Toggle()
    end)

    return finish(ctx, el, parts)
end

Elements.Slider = function(ctx, opts)
    local window = ctx.Window
    local min = opts.Min or 0
    local max = opts.Max or 100
    if max <= min then
        warn("[NovaUI] slider Max must be greater than Min; using Max = Min + 1")
        max = min + 1
    end
    local step = opts.Step or opts.Increment or 1
    if step <= 0 then
        step = 1
    end
    local suffix = opts.Suffix or ""

    local decimals = 0
    local frac = string.match(tostring(step), "%.(%d+)")
    if frac then
        decimals = #frac
    end
    local function round(n)
        local m = 10 ^ decimals
        return math.floor(n * m + 0.5) / m
    end
    local function snap(n)
        n = math.clamp(n, min, max)
        n = min + math.floor((n - min) / step + 0.5) * step
        return round(math.clamp(n, min, max))
    end

    local parts = newRow(ctx, opts, 80, true)
    local el = baseElement(ctx, opts, "Slider")
    el.Value = snap(tonumber(opts.Default) or min)

    -- The value is plain bold text; a background appears only while it is being edited.
    local box = create("TextBox", {
        Name = "Value",
        AnchorPoint = Vector2.new(1, 0.5),
        Position = UDim2.new(1, 0, 0.5, 0),
        Size = UDim2.new(0, 76, 0, 20),
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        ClearTextOnFocus = false,
        Font = Enum.Font.GothamBold,
        TextSize = 12,
        TextXAlignment = Enum.TextXAlignment.Right,
        Text = "",
        Parent = parts.Head,
    })
    window:_bind(box, "BackgroundColor3", "Surface")
    window:_bind(box, "TextColor3", "Text")
    create("UICorner", { CornerRadius = UDim.new(0, 4), Parent = box })
    create("UIPadding", { PaddingRight = UDim.new(0, 4), PaddingLeft = UDim.new(0, 4), Parent = box })

    local hit = create("Frame", {
        Name = "Hit",
        Size = UDim2.new(1, 0, 0, 18),
        BackgroundTransparency = 1,
        LayoutOrder = 3,
        Parent = parts.Row,
    })
    local bar = create("Frame", {
        Name = "Bar",
        AnchorPoint = Vector2.new(0, 0.5),
        Position = UDim2.new(0, 0, 0.5, 0),
        Size = UDim2.new(1, 0, 0, 6),
        BorderSizePixel = 0,
        Parent = hit,
    })
    window:_bind(bar, "BackgroundColor3", "Surface")
    create("UICorner", { CornerRadius = UDim.new(1, 0), Parent = bar })
    local fill = create("Frame", {
        Name = "Fill",
        Size = UDim2.new(0, 0, 1, 0),
        BorderSizePixel = 0,
        Parent = bar,
    })
    if opts.Color then
        fill.BackgroundColor3 = opts.Color
    else
        window:_bind(fill, "BackgroundColor3", "Accent")
    end
    create("UICorner", { CornerRadius = UDim.new(1, 0), Parent = fill })
    local knob = create("Frame", {
        Name = "Knob",
        AnchorPoint = Vector2.new(0.5, 0.5),
        Size = UDim2.new(0, 14, 0, 14),
        BackgroundColor3 = RGB(255, 255, 255),
        BorderSizePixel = 0,
        ZIndex = 2,
        Parent = bar,
    })
    create("UICorner", { CornerRadius = UDim.new(1, 0), Parent = knob })
    local ring = create("UIStroke", {
        Thickness = 2,
        ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
        Parent = knob,
    })
    if opts.Color then
        ring.Color = opts.Color
    else
        window:_bind(ring, "Color", "Accent")
    end

    local dragging = false

    local function place(alpha, duration)
        alpha = math.clamp(alpha, 0, 1)
        local fillSize = UDim2.new(alpha, 0, 1, 0)
        local knobPos = UDim2.new(alpha, 0, 0.5, 0)
        if duration and duration > 0 then
            tween(fill, duration, { Size = fillSize })
            tween(knob, duration, { Position = knobPos })
        else
            fill.Size = fillSize
            knob.Position = knobPos
        end
    end

    local function alphaOf(value)
        return (value - min) / (max - min)
    end

    local function render(animated)
        if not dragging then
            place(alphaOf(el.Value), animated and 0.1 or nil)
        end
        box.Text = tostring(el.Value) .. suffix
    end
    render(false)

    function el:Set(value, silent)
        value = tonumber(value)
        if not value then
            return
        end
        value = snap(value)
        if value ~= self.Value then
            commit(window, self, value, silent)
        end
        render(true)
    end

    function el:Serialize()
        return self.Value
    end

    function el:Deserialize(data)
        self:Set(data)
    end

    -- While dragging, the knob follows the pointer smoothly and the value snaps to the step.
    trackDrag(hit, function(pos)
        local width = bar.AbsoluteSize.X
        if width <= 0 then
            return
        end
        if not dragging then
            dragging = true
            tween(knob, 0.1, { Size = UDim2.new(0, 18, 0, 18) })
        end
        local alpha = math.clamp((pos.X - bar.AbsolutePosition.X) / width, 0, 1)
        el:Set(min + alpha * (max - min))
        place(alpha, 0.06)
    end, el._janitor, function()
        dragging = false
        tween(knob, 0.12, { Size = UDim2.new(0, 14, 0, 14) })
        place(alphaOf(el.Value), 0.12)
    end)

    box.Focused:Connect(function()
        tween(box, 0.12, { BackgroundTransparency = 0 })
    end)
    box.FocusLost:Connect(function()
        tween(box, 0.12, { BackgroundTransparency = 1 })
        local n = tonumber(string.match(box.Text, "-?%d+%.?%d*"))
        if n then
            el:Set(n)
        end
        render(true)
    end)

    return finish(ctx, el, parts)
end

Elements.Input = function(ctx, opts)
    local window = ctx.Window
    local width = opts.Width or 150
    local parts = newRow(ctx, opts, width, true)
    local el = baseElement(ctx, opts, "Input")
    el.Value = tostring(opts.Default or "")

    local box = create("TextBox", {
        Name = "Box",
        AnchorPoint = Vector2.new(1, 0.5),
        Position = UDim2.new(1, 0, 0.5, 0),
        Size = UDim2.new(0, width, 0, 22),
        BorderSizePixel = 0,
        ClearTextOnFocus = false,
        Font = Enum.Font.GothamMedium,
        TextSize = 12,
        Text = el.Value,
        PlaceholderText = opts.Placeholder or "",
        TextTruncate = Enum.TextTruncate.AtEnd,
        Parent = parts.Head,
    })
    window:_bind(box, "BackgroundColor3", "Surface")
    window:_bind(box, "TextColor3", "Text")
    window:_bind(box, "PlaceholderColor3", "SubText")
    create("UICorner", { CornerRadius = UDim.new(0, 5), Parent = box })
    focusRing(window, box)

    local numeric = opts.Numeric == true

    function el:Set(text, silent)
        text = tostring(text or "")
        if numeric then
            text = string.gsub(text, "[^%d%.%-]", "")
        end
        box.Text = text
        if text ~= self.Value then
            commit(window, self, text, silent)
        end
    end

    function el:Serialize()
        return self.Value
    end

    function el:Deserialize(data)
        self:Set(data)
    end

    if opts.Live then
        box:GetPropertyChangedSignal("Text"):Connect(function()
            if numeric then
                local cleaned = string.gsub(box.Text, "[^%d%.%-]", "")
                if cleaned ~= box.Text then
                    box.Text = cleaned
                    return
                end
            end
            if box.Text ~= el.Value then
                commit(window, el, box.Text)
            end
        end)
    end
    box.FocusLost:Connect(function()
        if opts.TextDisappear then
            local text = box.Text
            if text ~= "" then
                el:Set(text)
                box.Text = ""
                commit(window, el, "", true)
            end
        else
            el:Set(box.Text)
        end
    end)

    return finish(ctx, el, parts)
end

Elements.Dropdown = function(ctx, opts)
    local window = ctx.Window
    local multi = opts.Multi == true
    local list = {}
    for _, v in ipairs(opts.Options or opts.Values or {}) do
        list[#list + 1] = tostring(v)
    end
    local maxHeight = opts.MaxHeight or 150
    local searchable = opts.Search
    if searchable == nil then
        searchable = #list > 8
    end
    local searchOffset = searchable and 28 or 0

    local parts = newRow(ctx, opts, 140, true)
    local el = baseElement(ctx, opts, "Dropdown")

    local current = nil
    local selected = {}

    local button = create("TextButton", {
        Name = "Button",
        AnchorPoint = Vector2.new(1, 0.5),
        Position = UDim2.new(1, 0, 0.5, 0),
        Size = UDim2.new(0, 132, 0, 22),
        BorderSizePixel = 0,
        AutoButtonColor = false,
        Text = "",
        Parent = parts.Head,
    })
    window:_bind(button, "BackgroundColor3", "Surface")
    create("UICorner", { CornerRadius = UDim.new(0, 5), Parent = button })
    local valueLabel = create("TextLabel", {
        Name = "Value",
        Position = UDim2.new(0, 8, 0, 0),
        Size = UDim2.new(1, -26, 1, 0),
        BackgroundTransparency = 1,
        Font = Enum.Font.GothamMedium,
        TextSize = 12,
        TextXAlignment = Enum.TextXAlignment.Left,
        TextTruncate = Enum.TextTruncate.AtEnd,
        Text = "",
        Parent = button,
    })
    window:_bind(valueLabel, "TextColor3", "Text")
    local arrow = Icons.chevron(window, button, "SubText")
    arrow.Position = UDim2.new(1, -14, 0.5, 0)

    local panel = create("Frame", {
        Name = "List",
        Size = UDim2.new(1, 0, 0, 0),
        BorderSizePixel = 0,
        Visible = false,
        LayoutOrder = 3,
        Parent = parts.Row,
    })
    window:_bind(panel, "BackgroundColor3", "Surface")
    create("UICorner", { CornerRadius = UDim.new(0, 6), Parent = panel })

    local searchBox
    if searchable then
        searchBox = create("TextBox", {
            Name = "Search",
            Position = UDim2.new(0, 4, 0, 3),
            Size = UDim2.new(1, -8, 0, 22),
            BorderSizePixel = 0,
            ClearTextOnFocus = false,
            Font = Enum.Font.GothamMedium,
            TextSize = 12,
            Text = "",
            PlaceholderText = "Search...",
            Parent = panel,
        })
        window:_bind(searchBox, "BackgroundColor3", "Element")
        window:_bind(searchBox, "TextColor3", "Text")
        window:_bind(searchBox, "PlaceholderColor3", "SubText")
        create("UICorner", { CornerRadius = UDim.new(0, 5), Parent = searchBox })
        focusRing(window, searchBox)
    end

    local scroll = create("ScrollingFrame", {
        Name = "Options",
        Position = UDim2.new(0, 0, 0, searchOffset),
        Size = UDim2.new(1, 0, 1, -searchOffset),
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        ScrollBarThickness = 3,
        CanvasSize = UDim2.new(0, 0, 0, 0),
        AutomaticCanvasSize = Enum.AutomaticSize.Y,
        Parent = panel,
    })
    create("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, Parent = scroll })
    create("UIPadding", {
        PaddingTop = UDim.new(0, 2),
        PaddingBottom = UDim.new(0, 2),
        PaddingLeft = UDim.new(0, 2),
        PaddingRight = UDim.new(0, 2),
        Parent = scroll,
    })

    local buttons = {}
    local optionJanitor = Janitor.new()
    el._janitor:Add(function()
        optionJanitor:Clean()
    end)

    local function isSelected(name)
        if multi then
            return selected[name] == true
        end
        return current == name
    end

    local function snapshot()
        if multi then
            local out = {}
            for _, name in ipairs(list) do
                if selected[name] then
                    out[#out + 1] = name
                end
            end
            return out
        end
        return current
    end

    local function display()
        if multi then
            local picked = snapshot()
            if #picked == 0 then
                return opts.Placeholder or "None"
            end
            return table.concat(picked, ", ")
        end
        return current or opts.Placeholder or "None"
    end

    local function paint()
        valueLabel.Text = display()
        for name, b in pairs(buttons) do
            local on = isSelected(name)
            b.Label.TextColor3 = on and window.Theme.Accent or window.Theme.Text
            b.Check.Visible = on
        end
    end

    local function resize()
        local body = math.min(#list * 22 + 4, maxHeight)
        panel.Size = UDim2.new(1, 0, 0, searchOffset + body)
    end

    local setOpen
    local function pick(name)
        if multi then
            selected[name] = not selected[name] or nil
        else
            if current == name and opts.AllowDeselect then
                current = nil
            else
                current = name
            end
        end
        paint()
        commit(window, el, snapshot())
        if not multi then
            setOpen(false)
        end
    end

    local function rebuild()
        optionJanitor:Clean()
        for _, b in pairs(buttons) do
            b.Button:Destroy()
        end
        buttons = {}
        for i, name in ipairs(list) do
            local b = create("TextButton", {
                Name = name,
                Size = UDim2.new(1, 0, 0, 22),
                BackgroundTransparency = 1,
                AutoButtonColor = false,
                Text = "",
                LayoutOrder = i,
                Parent = scroll,
            })
            local label = create("TextLabel", {
                Name = "Label",
                Position = UDim2.new(0, 8, 0, 0),
                Size = UDim2.new(1, -30, 1, 0),
                BackgroundTransparency = 1,
                Font = Enum.Font.GothamMedium,
                TextSize = 12,
                TextXAlignment = Enum.TextXAlignment.Left,
                TextTruncate = Enum.TextTruncate.AtEnd,
                Text = name,
                Parent = b,
            })
            local check = Icons.check(window, b, "Accent")
            check.Position = UDim2.new(1, -14, 0.5, 0)
            check.Visible = false
            window:_bind(label, "TextColor3", function(theme)
                return isSelected(name) and theme.Accent or theme.Text
            end)
            b.MouseEnter:Connect(function()
                b.BackgroundTransparency = 0
                b.BackgroundColor3 = window.Theme.ElementHover
            end)
            b.MouseLeave:Connect(function()
                b.BackgroundTransparency = 1
            end)
            b.MouseButton1Click:Connect(function()
                pick(name)
            end)
            buttons[name] = { Label = label, Check = check, Button = b }
        end
        resize()
        paint()
    end

    if searchBox then
        searchBox:GetPropertyChangedSignal("Text"):Connect(function()
            local q = string.lower(searchBox.Text)
            for name, b in pairs(buttons) do
                b.Button.Visible = q == "" or string.find(string.lower(name), q, 1, true) ~= nil
            end
        end)
    end

    setOpen = function(open)
        panel.Visible = open
        tween(arrow, 0.15, { Rotation = open and 180 or 0 })
    end
    button.MouseButton1Click:Connect(function()
        setOpen(not panel.Visible)
    end)

    local function applyValue(value)
        if multi then
            selected = {}
            if type(value) == "table" then
                for _, name in ipairs(value) do
                    if indexOf(list, tostring(name)) then
                        selected[tostring(name)] = true
                    end
                end
            end
        else
            if value ~= nil and value ~= "" and indexOf(list, tostring(value)) then
                current = tostring(value)
            else
                current = nil
            end
        end
    end

    function el:Set(value, silent)
        applyValue(value)
        paint()
        commit(window, self, snapshot(), silent)
    end

    -- Replaces the option list. Selections that no longer exist are dropped.
    -- Does not fire Callback; Flags and Value are updated.
    local function setOptions(newOptions)
        list = {}
        for _, v in ipairs(newOptions or {}) do
            list[#list + 1] = tostring(v)
        end
        el.Options = list
        applyValue(snapshot())
        rebuild()
        commit(window, el, snapshot(), true)
    end

    function el:Refresh(newOptions)
        setOptions(newOptions)
    end

    -- Appends options that are not already present. Does not fire Callback.
    function el:AddOptions(extra)
        local merged = shallowCopy(list)
        for _, v in ipairs(extra or {}) do
            v = tostring(v)
            if not indexOf(merged, v) then
                merged[#merged + 1] = v
            end
        end
        setOptions(merged)
    end

    function el:Open()
        setOpen(true)
    end

    function el:Close()
        setOpen(false)
    end

    function el:Serialize()
        local v = snapshot()
        if v == nil then
            return ""
        end
        return v
    end

    function el:Deserialize(data)
        self:Set(data)
    end

    applyValue(opts.Default)
    rebuild()
    el.Options = list
    el.Value = snapshot()

    return finish(ctx, el, parts)
end

Elements.Keybind = function(ctx, opts)
    local window = ctx.Window
    local parts = newRow(ctx, opts, 90, true)
    local el = baseElement(ctx, opts, "Keybind")
    el._callback = opts.ChangedCallback
    local activate = opts.Callback
    local mode = opts.Mode == "Hold" and "Hold" or "Press"
    local held = false

    local button = create("TextButton", {
        Name = "Key",
        AnchorPoint = Vector2.new(1, 0.5),
        Position = UDim2.new(1, 0, 0.5, 0),
        Size = UDim2.new(0, 84, 0, 22),
        BorderSizePixel = 0,
        AutoButtonColor = false,
        Font = Enum.Font.GothamMedium,
        TextSize = 12,
        Text = "None",
        Parent = parts.Head,
    })
    window:_bind(button, "BackgroundColor3", "Surface")
    window:_bind(button, "TextColor3", "Text")
    create("UICorner", { CornerRadius = UDim.new(0, 5), Parent = button })

    local function label()
        button.Text = el.Value and el.Value.Name or "None"
    end

    local function toKeyCode(key)
        if typeof(key) == "EnumItem" then
            return key
        end
        if type(key) == "string" and key ~= "" and key ~= "None" then
            local ok, result = pcall(function()
                return Enum.KeyCode[key]
            end)
            if ok then
                return result
            end
        end
        return nil
    end

    function el:Set(key, silent)
        key = toKeyCode(key)
        commit(window, self, key, silent)
        label()
    end

    function el:_press(key)
        if self.Value and key == self.Value then
            if mode == "Hold" then
                held = true
                safeCall(activate, true)
            else
                safeCall(activate)
            end
        end
    end

    function el:_release(key)
        if mode == "Hold" and held and self.Value and key == self.Value then
            held = false
            safeCall(activate, false)
        end
    end

    function el:_finishListen(key)
        if key == Enum.KeyCode.Escape then
            self:Set(nil)
        elseif key ~= Enum.KeyCode.Unknown then
            self:Set(key)
        else
            label()
        end
    end

    function el:Serialize()
        return self.Value and self.Value.Name or ""
    end

    function el:Deserialize(data)
        self:Set(data)
    end

    window.Keybinds[el] = true
    el._janitor:Add(function()
        window.Keybinds[el] = nil
        if window._listening == el then
            window._listening = nil
        end
    end)

    button.MouseButton1Click:Connect(function()
        window._listening = el
        button.Text = "..."
    end)

    el.Value = toKeyCode(opts.Default)
    label()
    return finish(ctx, el, parts)
end

Elements.ColorPicker = function(ctx, opts)
    local window = ctx.Window
    local parts = newRow(ctx, opts, 44, true)
    local el = baseElement(ctx, opts, "ColorPicker")

    local start = opts.Default
    if type(start) == "string" then
        start = fromHex(start)
    end
    if typeof(start) ~= "Color3" then
        start = RGB(255, 255, 255)
    end
    local h, s, v = start:ToHSV()
    el.Value = Color3.fromHSV(h, s, v)

    local swatch = create("TextButton", {
        Name = "Swatch",
        AnchorPoint = Vector2.new(1, 0.5),
        Position = UDim2.new(1, 0, 0.5, 0),
        Size = UDim2.new(0, 36, 0, 18),
        BorderSizePixel = 0,
        AutoButtonColor = false,
        Text = "",
        Parent = parts.Head,
    })
    create("UICorner", { CornerRadius = UDim.new(0, 4), Parent = swatch })
    local swatchStroke = create("UIStroke", { Thickness = 1, ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Parent = swatch })
    window:_bind(swatchStroke, "Color", "Stroke")

    local panel = create("Frame", {
        Name = "Panel",
        Size = UDim2.new(1, 0, 0, 136),
        BackgroundTransparency = 1,
        Visible = false,
        LayoutOrder = 3,
        Parent = parts.Row,
    })

    local sv = create("Frame", {
        Name = "SV",
        Size = UDim2.new(1, -26, 0, 104),
        BorderSizePixel = 0,
        Parent = panel,
    })
    create("UICorner", { CornerRadius = UDim.new(0, 5), Parent = sv })
    local white = create("Frame", {
        Name = "White",
        Size = UDim2.new(1, 0, 1, 0),
        BackgroundColor3 = RGB(255, 255, 255),
        BorderSizePixel = 0,
        Parent = sv,
    })
    create("UICorner", { CornerRadius = UDim.new(0, 5), Parent = white })
    create("UIGradient", { Transparency = NumberSequence.new(0, 1), Parent = white })
    local black = create("Frame", {
        Name = "Black",
        Size = UDim2.new(1, 0, 1, 0),
        BackgroundColor3 = RGB(0, 0, 0),
        BorderSizePixel = 0,
        Parent = sv,
    })
    create("UICorner", { CornerRadius = UDim.new(0, 5), Parent = black })
    create("UIGradient", { Rotation = 90, Transparency = NumberSequence.new(1, 0), Parent = black })
    local cursor = create("Frame", {
        Name = "Cursor",
        AnchorPoint = Vector2.new(0.5, 0.5),
        Size = UDim2.new(0, 8, 0, 8),
        BackgroundColor3 = RGB(255, 255, 255),
        ZIndex = 3,
        Parent = sv,
    })
    create("UICorner", { CornerRadius = UDim.new(1, 0), Parent = cursor })
    create("UIStroke", { Thickness = 1, Color = RGB(0, 0, 0), Parent = cursor })

    local hue = create("Frame", {
        Name = "Hue",
        Position = UDim2.new(1, -16, 0, 0),
        Size = UDim2.new(0, 16, 0, 104),
        BackgroundColor3 = RGB(255, 255, 255),
        BorderSizePixel = 0,
        Parent = panel,
    })
    create("UICorner", { CornerRadius = UDim.new(0, 5), Parent = hue })
    local keypoints = {}
    for i = 0, 6 do
        keypoints[#keypoints + 1] = ColorSequenceKeypoint.new(i / 6, Color3.fromHSV(i / 6, 1, 1))
    end
    create("UIGradient", { Rotation = 90, Color = ColorSequence.new(keypoints), Parent = hue })
    local hueCursor = create("Frame", {
        Name = "Cursor",
        AnchorPoint = Vector2.new(0, 0.5),
        Size = UDim2.new(1, 0, 0, 3),
        BackgroundColor3 = RGB(255, 255, 255),
        BorderSizePixel = 0,
        ZIndex = 3,
        Parent = hue,
    })
    create("UIStroke", { Thickness = 1, Color = RGB(0, 0, 0), Parent = hueCursor })

    local hex = create("TextBox", {
        Name = "Hex",
        Position = UDim2.new(0, 0, 0, 110),
        Size = UDim2.new(1, 0, 0, 24),
        BorderSizePixel = 0,
        ClearTextOnFocus = false,
        Font = Enum.Font.GothamMedium,
        TextSize = 12,
        Text = "",
        Parent = panel,
    })
    window:_bind(hex, "BackgroundColor3", "Surface")
    window:_bind(hex, "TextColor3", "Text")
    create("UICorner", { CornerRadius = UDim.new(0, 5), Parent = hex })
    focusRing(window, hex)

    local function render()
        local c = Color3.fromHSV(h, s, v)
        swatch.BackgroundColor3 = c
        sv.BackgroundColor3 = Color3.fromHSV(h, 1, 1)
        cursor.Position = UDim2.new(s, 0, 1 - v, 0)
        hueCursor.Position = UDim2.new(0, 0, h, 0)
        hex.Text = toHex(c)
    end

    local function apply(silent)
        render()
        commit(window, el, Color3.fromHSV(h, s, v), silent)
    end

    trackDrag(sv, function(pos)
        local size = sv.AbsoluteSize
        if size.X <= 0 or size.Y <= 0 then
            return
        end
        s = math.clamp((pos.X - sv.AbsolutePosition.X) / size.X, 0, 1)
        v = 1 - math.clamp((pos.Y - sv.AbsolutePosition.Y) / size.Y, 0, 1)
        apply()
    end, el._janitor)

    trackDrag(hue, function(pos)
        local size = hue.AbsoluteSize
        if size.Y <= 0 then
            return
        end
        h = math.clamp((pos.Y - hue.AbsolutePosition.Y) / size.Y, 0, 1)
        apply()
    end, el._janitor)

    function el:Set(color, silent)
        if type(color) == "table" and color.r and color.g and color.b then
            color = Color3.new(color.r, color.g, color.b)
        elseif type(color) == "string" then
            color = fromHex(color)
        end
        if typeof(color) ~= "Color3" then
            return
        end
        h, s, v = color:ToHSV()
        apply(silent)
    end

    function el:Serialize()
        return { r = self.Value.R, g = self.Value.G, b = self.Value.B }
    end

    function el:Deserialize(data)
        self:Set(data)
    end

    hex.FocusLost:Connect(function()
        local c = fromHex(hex.Text)
        if c then
            el:Set(c)
        else
            render()
        end
    end)

    swatch.MouseButton1Click:Connect(function()
        panel.Visible = not panel.Visible
    end)

    render()
    return finish(ctx, el, parts)
end

------------------------------------------------------------------------------
-- Element attachment for Tab and Section
------------------------------------------------------------------------------

local ElementList = {
    { "Label", "Text" },
    { "Paragraph", "Content" },
    { "Divider", "Title" },
    { "Button", "Title" },
    { "Toggle", "Title" },
    { "Slider", "Title" },
    { "Dropdown", "Title" },
    { "Input", "Title" },
    { "Keybind", "Title" },
    { "ColorPicker", "Title" },
}

local function attachElements(class)
    for _, entry in ipairs(ElementList) do
        local name, stringKey = entry[1], entry[2]
        class["Add" .. name] = function(self, opts)
            if type(opts) == "string" then
                opts = { [stringKey] = opts }
            end
            local window = self.Window
            window._bindTab = self.Tab
            local ok, result = pcall(Elements[name], self, opts or {})
            window._bindTab = nil
            if not ok then
                error(result, 0)
            end
            return result
        end
    end
end

attachElements(Tab)
attachElements(Section)

------------------------------------------------------------------------------
-- Sections
------------------------------------------------------------------------------

function Tab:AddSection(opts)
    if type(opts) == "string" then
        opts = { Title = opts }
    end
    opts = opts or {}
    local window = self.Window
    self.Order = (self.Order or 0) + 1
    window._bindTab = self

    local frame = create("Frame", {
        Name = "Section",
        Size = UDim2.new(1, 0, 0, 0),
        AutomaticSize = Enum.AutomaticSize.Y,
        BackgroundTransparency = 1,
        LayoutOrder = self.Order,
        Parent = self.Container,
    })
    create("UIListLayout", {
        SortOrder = Enum.SortOrder.LayoutOrder,
        Padding = UDim.new(0, 6),
        Parent = frame,
    })
    local header = create("TextButton", {
        Name = "Header",
        Size = UDim2.new(1, 0, 0, 22),
        BackgroundTransparency = 1,
        AutoButtonColor = false,
        Text = "",
        LayoutOrder = 0,
        Parent = frame,
    })
    local label = create("TextLabel", {
        Name = "Title",
        Size = UDim2.new(1, -20, 1, 0),
        Position = UDim2.new(0, 2, 0, 0),
        BackgroundTransparency = 1,
        Font = Enum.Font.GothamBold,
        TextSize = 11,
        TextXAlignment = Enum.TextXAlignment.Left,
        Text = string.upper(tostring(opts.Title or opts.Name or "")),
        Parent = header,
    })
    window:_bind(label, "TextColor3", "SubText")
    local arrow = Icons.chevron(window, header, "SubText")
    arrow.Position = UDim2.new(1, -10, 0.5, 0)
    window._bindTab = nil
    local content = create("Frame", {
        Name = "Content",
        Size = UDim2.new(1, 0, 0, 0),
        AutomaticSize = Enum.AutomaticSize.Y,
        BackgroundTransparency = 1,
        LayoutOrder = 1,
        Parent = frame,
    })
    create("UIListLayout", {
        SortOrder = Enum.SortOrder.LayoutOrder,
        Padding = UDim.new(0, 6),
        Parent = content,
    })

    local section = setmetatable({
        Window = window,
        Tab = self,
        Container = content,
        Frame = frame,
        Order = 0,
    }, Section)

    function section:SetCollapsed(collapsed)
        content.Visible = not collapsed
        tween(arrow, 0.15, { Rotation = collapsed and -90 or 0 })
    end

    function section:SetTitle(text)
        label.Text = string.upper(tostring(text))
    end

    function section:Destroy()
        frame:Destroy()
    end

    header.MouseButton1Click:Connect(function()
        section:SetCollapsed(content.Visible)
    end)
    if opts.Collapsed then
        section:SetCollapsed(true)
    end
    return section
end

------------------------------------------------------------------------------
-- Tabs
------------------------------------------------------------------------------

function Tab:_setActive(active)
    local window = self.Window
    self.Active = active
    if active then
        self.Indicator.Size = UDim2.new(0, 3, 0, 6)
        self.Indicator.Visible = true
        tween(self.Indicator, 0.2, { Size = UDim2.new(0, 3, 0, 16) }, Enum.EasingStyle.Back)
    else
        self.Indicator.Visible = false
    end
    tween(self.Button, 0.15, { BackgroundTransparency = active and 0 or 1 })
    tween(self.Label, 0.15, { TextColor3 = active and window.Theme.Text or window.Theme.SubText })
    if self.IconImage then
        tween(self.IconImage, 0.15, { ImageColor3 = active and window.Theme.Accent or window.Theme.SubText })
    end
end

function Tab:Select()
    self.Window:SelectTab(self)
end

function Window:AddTab(opts)
    if type(opts) == "string" then
        opts = { Name = opts }
    end
    opts = opts or {}
    local tab = setmetatable({
        Window = self,
        Name = tostring(opts.Name or opts.Title or "Tab"),
        Items = {},
        Order = 0,
        Active = false,
    }, Tab)

    local button = create("TextButton", {
        Name = tab.Name,
        Size = UDim2.new(1, 0, 0, 30),
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        AutoButtonColor = false,
        Text = "",
        LayoutOrder = #self.Tabs + 1,
        Parent = self.TabList,
    })
    self:_bind(button, "BackgroundColor3", "Element")
    create("UICorner", { CornerRadius = UDim.new(0, 6), Parent = button })
    local indicator = create("Frame", {
        Name = "Indicator",
        AnchorPoint = Vector2.new(0, 0.5),
        Position = UDim2.new(0, 5, 0.5, 0),
        Size = UDim2.new(0, 3, 0, 16),
        BorderSizePixel = 0,
        Visible = false,
        Parent = button,
    })
    self:_bind(indicator, "BackgroundColor3", "Accent")
    create("UICorner", { CornerRadius = UDim.new(1, 0), Parent = indicator })

    local labelOffset = 16
    if opts.Icon then
        local icon = opts.Icon
        if type(icon) == "number" then
            icon = "rbxassetid://" .. icon
        end
        tab.IconImage = create("ImageLabel", {
            Name = "Icon",
            AnchorPoint = Vector2.new(0, 0.5),
            Position = UDim2.new(0, 14, 0.5, 0),
            Size = UDim2.new(0, 16, 0, 16),
            BackgroundTransparency = 1,
            Image = icon,
            Parent = button,
        })
        self:_bind(tab.IconImage, "ImageColor3", function(theme)
            return tab.Active and theme.Accent or theme.SubText
        end)
        labelOffset = 38
    end
    tab.Label = create("TextLabel", {
        Name = "Label",
        Position = UDim2.new(0, labelOffset, 0, 0),
        Size = UDim2.new(1, -(labelOffset + 6), 1, 0),
        BackgroundTransparency = 1,
        Font = Enum.Font.GothamBold,
        TextSize = 13,
        TextXAlignment = Enum.TextXAlignment.Left,
        TextTruncate = Enum.TextTruncate.AtEnd,
        Text = tab.Name,
        Parent = button,
    })
    self:_bind(tab.Label, "TextColor3", function(theme)
        return tab.Active and theme.Text or theme.SubText
    end)

    local page = create("ScrollingFrame", {
        Name = tab.Name,
        Size = UDim2.new(1, 0, 1, 0),
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        ScrollBarThickness = 3,
        CanvasSize = UDim2.new(0, 0, 0, 0),
        AutomaticCanvasSize = Enum.AutomaticSize.Y,
        Visible = false,
        Parent = self.Pages,
    })
    create("UIListLayout", {
        SortOrder = Enum.SortOrder.LayoutOrder,
        Padding = UDim.new(0, 6),
        Parent = page,
    })
    create("UIPadding", {
        PaddingTop = UDim.new(0, 10),
        PaddingBottom = UDim.new(0, 10),
        PaddingLeft = UDim.new(0, 10),
        PaddingRight = UDim.new(0, 12),
        Parent = page,
    })

    tab.Button = button
    tab.Indicator = indicator
    tab.Page = page
    tab.Container = page
    tab.Tab = tab

    button.MouseButton1Click:Connect(function()
        self:SelectTab(tab)
    end)

    self.Tabs[#self.Tabs + 1] = tab
    if #self.Tabs == 1 then
        self:SelectTab(tab)
    end
    return tab
end

function Window:SelectTab(tab)
    if type(tab) == "string" then
        local found
        for _, t in ipairs(self.Tabs) do
            if t.Name == tab then
                found = t
                break
            end
        end
        tab = found
    end
    if type(tab) ~= "table" or tab == self.ActiveTab then
        return
    end
    local previous = self.ActiveTab
    if previous then
        previous.Page.Visible = false
        previous:_setActive(false)
    end
    self.ActiveTab = tab
    tab.Page.Visible = true
    tab:_setActive(true)
    self:_applySearch()
end

------------------------------------------------------------------------------
-- Search
------------------------------------------------------------------------------

function Window:_matches(item)
    local q = string.lower(self.SearchBox.Text)
    return q == "" or string.find(string.lower(item.title), q, 1, true) ~= nil
end

function Window:_applySearch()
    local tab = self.ActiveTab
    if not tab then
        return
    end
    for _, item in ipairs(tab.Items) do
        if item.row.Parent then
            item.row.Visible = item.visible ~= false and self:_matches(item)
        end
    end
end

------------------------------------------------------------------------------
-- Notifications
------------------------------------------------------------------------------

function Window:Notify(opts)
    if type(opts) == "string" then
        opts = { Content = opts }
    end
    opts = opts or {}
    local duration = opts.Duration or opts.Time or 4
    local accentKey = ({ Info = "Accent", Success = "Success", Warning = "Warning", Error = "Danger" })[opts.Type or "Info"]
        or "Accent"

    local notes = {}
    for _, note in ipairs(self._notes or {}) do
        if note.Parent then
            notes[#notes + 1] = note
        end
    end
    while #notes >= 5 do
        table.remove(notes, 1):Destroy()
    end
    self._notes = notes

    local outer = create("Frame", {
        Name = "Notification",
        Size = UDim2.new(1, 0, 0, 0),
        AutomaticSize = Enum.AutomaticSize.Y,
        BackgroundTransparency = 1,
        Parent = self.NotifyHolder,
    })
    local card = create("Frame", {
        Name = "Card",
        Position = UDim2.new(0, 320, 0, 0),
        Size = UDim2.new(1, 0, 0, 0),
        AutomaticSize = Enum.AutomaticSize.Y,
        BorderSizePixel = 0,
        ClipsDescendants = true,
        Parent = outer,
    })
    self:_bind(card, "BackgroundColor3", "Surface")
    create("UICorner", { CornerRadius = UDim.new(0, 8), Parent = card })
    local stroke = create("UIStroke", { Thickness = 1, ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Parent = card })
    self:_bind(stroke, "Color", "Stroke")
    create("UIPadding", {
        PaddingTop = UDim.new(0, 9),
        PaddingBottom = UDim.new(0, 9),
        PaddingLeft = UDim.new(0, 12),
        PaddingRight = UDim.new(0, 12),
        Parent = card,
    })
    create("UIListLayout", {
        SortOrder = Enum.SortOrder.LayoutOrder,
        Padding = UDim.new(0, 4),
        Parent = card,
    })
    local titleText = opts.Title or opts.Name
    local hasTitle = titleText ~= nil and titleText ~= ""
    if hasTitle or opts.Image then
        local titleRow = create("Frame", {
            Name = "TitleRow",
            Size = UDim2.new(1, 0, 0, 18),
            BackgroundTransparency = 1,
            LayoutOrder = 1,
            Parent = card,
        })
        local offset = 0
        if opts.Image then
            local image = opts.Image
            if type(image) == "number" then
                image = "rbxassetid://" .. image
            end
            create("ImageLabel", {
                Name = "Image",
                AnchorPoint = Vector2.new(0, 0.5),
                Position = UDim2.new(0, 0, 0.5, 0),
                Size = UDim2.new(0, 16, 0, 16),
                BackgroundTransparency = 1,
                Image = image,
                Parent = titleRow,
            })
            offset = 22
        end
        if hasTitle then
            local title = create("TextLabel", {
                Name = "Title",
                Position = UDim2.new(0, offset, 0, 0),
                Size = UDim2.new(1, -offset, 1, 0),
                BackgroundTransparency = 1,
                Font = Enum.Font.GothamBold,
                TextSize = 13,
                TextXAlignment = Enum.TextXAlignment.Left,
                TextTruncate = Enum.TextTruncate.AtEnd,
                Text = tostring(titleText),
                Parent = titleRow,
            })
            self:_bind(title, "TextColor3", "Text")
        end
    end
    if opts.Content and opts.Content ~= "" then
        local content = create("TextLabel", {
            Name = "Content",
            Size = UDim2.new(1, 0, 0, 0),
            AutomaticSize = Enum.AutomaticSize.Y,
            BackgroundTransparency = 1,
            Font = Enum.Font.GothamMedium,
            TextSize = 12,
            TextWrapped = true,
            TextXAlignment = Enum.TextXAlignment.Left,
            TextYAlignment = Enum.TextYAlignment.Top,
            Text = tostring(opts.Content),
            LayoutOrder = 2,
            Parent = card,
        })
        self:_bind(content, "TextColor3", "SubText")
    end
    local bar = create("Frame", {
        Name = "Timer",
        Size = UDim2.new(1, 0, 0, 2),
        BorderSizePixel = 0,
        LayoutOrder = 3,
        Parent = card,
    })
    self:_bind(bar, "BackgroundColor3", accentKey)

    notes[#notes + 1] = outer
    tween(card, 0.25, { Position = UDim2.new(0, 0, 0, 0) })
    tween(bar, duration, { Size = UDim2.new(0, 0, 0, 2) }, Enum.EasingStyle.Linear)
    task.delay(duration, function()
        if not outer.Parent then
            return
        end
        tween(card, 0.25, { Position = UDim2.new(0, 320, 0, 0) })
        task.delay(0.3, function()
            if outer.Parent then
                outer:Destroy()
            end
        end)
    end)
    return outer
end

------------------------------------------------------------------------------
-- Config files
------------------------------------------------------------------------------

local function fsAvailable()
    return type(writefile) == "function"
        and type(readfile) == "function"
        and type(isfile) == "function"
        and type(isfolder) == "function"
        and type(makefolder) == "function"
end

local function sanitizeName(name)
    return (string.gsub(tostring(name or "default"), "[^%w%-_ ]", "_"))
end

local function ensureFolder(path)
    local built = ""
    for part in string.gmatch(path, "[^/]+") do
        built = built == "" and part or (built .. "/" .. part)
        if not isfolder(built) then
            makefolder(built)
        end
    end
end

function Window:SaveConfig(name)
    if not fsAvailable() then
        return false, "this executor does not expose file functions"
    end
    local data = {}
    for flag, el in pairs(self.Elements) do
        if el.Serialize and not el.NoSave then
            local ok, value = pcall(el.Serialize, el)
            if ok then
                data[flag] = value
            end
        end
    end
    local okEncode, json = pcall(HttpService.JSONEncode, HttpService, data)
    if not okEncode then
        return false, tostring(json)
    end
    local ok, err = pcall(function()
        ensureFolder(self.ConfigFolder)
        writefile(self.ConfigFolder .. "/" .. sanitizeName(name) .. ".json", json)
    end)
    if not ok then
        return false, tostring(err)
    end
    return true
end

-- Returns true and the number of elements restored. Callbacks fire for changed values.
function Window:LoadConfig(name)
    if not fsAvailable() then
        return false, "this executor does not expose file functions"
    end
    local path = self.ConfigFolder .. "/" .. sanitizeName(name) .. ".json"
    if not isfile(path) then
        return false, "config not found: " .. path
    end
    local okRead, raw = pcall(readfile, path)
    if not okRead then
        return false, tostring(raw)
    end
    local okDecode, data = pcall(HttpService.JSONDecode, HttpService, raw)
    if not okDecode or type(data) ~= "table" then
        return false, "config file is not valid JSON"
    end
    local restored = 0
    for flag, value in pairs(data) do
        local el = self.Elements[flag]
        if el and el.Deserialize and not el.NoSave then
            if pcall(el.Deserialize, el, value) then
                restored = restored + 1
            end
        end
    end
    return true, restored
end

function Window:ListConfigs()
    local out = {}
    if not fsAvailable() or type(listfiles) ~= "function" then
        return out
    end
    local ok, files = pcall(listfiles, self.ConfigFolder)
    if not ok or type(files) ~= "table" then
        return out
    end
    for _, path in ipairs(files) do
        local name = string.match(path, "([^/\\]+)%.json$")
        if name then
            out[#out + 1] = name
        end
    end
    table.sort(out)
    return out
end

------------------------------------------------------------------------------
-- Window
------------------------------------------------------------------------------

function Window:_makeToggleButton(gui, opts)
    local size = 46
    local btn = create("TextButton", {
        Name = "ToggleButton",
        AnchorPoint = Vector2.new(0.5, 0.5),
        Position = UDim2.new(0, size / 2 + 8, 0, 120),
        Size = UDim2.new(0, size, 0, size),
        BorderSizePixel = 0,
        AutoButtonColor = false,
        Text = "",
        ZIndex = 5,
        Parent = gui,
    })
    self:_bind(btn, "BackgroundColor3", "Accent")
    create("UICorner", { CornerRadius = UDim.new(1, 0), Parent = btn })
    local ring = create("UIStroke", {
        Thickness = 2,
        Transparency = 0.55,
        Color = RGB(255, 255, 255),
        ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
        Parent = btn,
    })
    self._toggleRing = ring
    local scale = create("UIScale", { Parent = btn })

    if opts.Icon then
        local image = opts.Icon
        if type(image) == "number" then
            image = "rbxassetid://" .. image
        end
        create("ImageLabel", {
            Name = "Icon",
            AnchorPoint = Vector2.new(0.5, 0.5),
            Position = UDim2.new(0.5, 0, 0.5, 0),
            Size = UDim2.new(0, 26, 0, 26),
            BackgroundTransparency = 1,
            Image = image,
            ZIndex = 6,
            Parent = btn,
        })
    else
        local icon = Icons.menu(self, btn, function()
            return RGB(255, 255, 255)
        end)
        icon.Position = UDim2.new(0.5, 0, 0.5, 0)
    end

    -- A tap toggles the window; dragging moves the button and it snaps to the nearest side edge.
    local moved = false
    local moveConn
    self.Janitor:Add(btn.InputBegan:Connect(function(input)
        if not isPointerStart(input) then
            return
        end
        moved = false
        local startX, startY = input.Position.X, input.Position.Y
        local originX, originY = btn.Position.X.Offset, btn.Position.Y.Offset
        tween(scale, 0.1, { Scale = 0.9 })
        if moveConn then
            moveConn:Disconnect()
        end
        moveConn = UserInputService.InputChanged:Connect(function(changed)
            if not isPointerMove(changed) then
                return
            end
            local dx, dy = changed.Position.X - startX, changed.Position.Y - startY
            if not moved and dx * dx + dy * dy > 36 then
                moved = true
            end
            if moved then
                local vp = gui.AbsoluteSize
                btn.Position = UDim2.new(
                    0, math.clamp(originX + dx, size / 2, vp.X - size / 2),
                    0, math.clamp(originY + dy, size / 2, vp.Y - size / 2)
                )
            end
        end)
        local endConn
        endConn = input.Changed:Connect(function()
            if input.UserInputState ~= Enum.UserInputState.End then
                return
            end
            endConn:Disconnect()
            if moveConn then
                moveConn:Disconnect()
                moveConn = nil
            end
            tween(scale, 0.18, { Scale = 1 }, Enum.EasingStyle.Back)
            if moved then
                local vp = gui.AbsoluteSize
                local x = btn.Position.X.Offset
                local target = x < vp.X / 2 and (size / 2 + 8) or (vp.X - size / 2 - 8)
                tween(btn, 0.2, { Position = UDim2.new(0, target, 0, btn.Position.Y.Offset) })
            else
                self:Toggle()
            end
        end)
    end))
    self.Janitor:Add(function()
        if moveConn then
            moveConn:Disconnect()
        end
    end)
end

function Window:SetVisible(visible)
    visible = visible and true or false
    if self.Visible == visible and self.Main.Visible == visible then
        return
    end
    self.Visible = visible
    self._visibleToken = (self._visibleToken or 0) + 1
    local token = self._visibleToken
    if self._toggleRing then
        tween(self._toggleRing, 0.2, { Transparency = visible and 0.55 or 0.1 })
    end
    if visible then
        self.Main.Visible = true
        self.UIScale.Scale = 0.94
        tween(self.UIScale, 0.2, { Scale = 1 }, Enum.EasingStyle.Back)
    else
        tween(self.UIScale, 0.12, { Scale = 0.94 })
        task.delay(0.13, function()
            if self._visibleToken == token and not self._destroyed then
                self.Main.Visible = false
            end
        end)
    end
end

function Window:Toggle()
    self:SetVisible(not self.Visible)
end

function Window:SetToggleKey(key)
    self.ToggleKey = key
end

function Window:SetTitle(title, subtitle)
    self.TitleLabel.Text = tostring(title)
    if subtitle ~= nil then
        self.SubtitleLabel.Text = tostring(subtitle)
        self.SubtitleLabel.Visible = tostring(subtitle) ~= ""
    end
end

function Window:Destroy()
    if self._destroyed then
        return
    end
    self._destroyed = true
    safeCall(self.CloseCallback)
    for flag, el in pairs(self._orionFlags or {}) do
        if Library.Flags[flag] == el then
            Library.Flags[flag] = nil
        end
    end
    self.Janitor:Clean()
    self.Gui:Destroy()
    local i = indexOf(Library.Windows, self)
    if i then
        table.remove(Library.Windows, i)
    end
    local registry = getEnv().__NovaUIWindows
    if registry and registry[self.Title] == self then
        registry[self.Title] = nil
    end
end

function Library:DestroyAll()
    local copy = shallowCopy(Library.Windows)
    for _, window in ipairs(copy) do
        window:Destroy()
    end
end

function Library:CreateWindow(opts)
    opts = opts or {}

    -- Re-executing a script replaces its previous window instead of stacking a second one.
    local env = getEnv()
    env.__NovaUIWindows = env.__NovaUIWindows or {}
    local title = tostring(opts.Title or "NovaUI")
    local previous = env.__NovaUIWindows[title]
    if previous and previous.Destroy then
        pcall(previous.Destroy, previous)
    end

    local themeSource = opts.Theme or "Dark"
    if type(themeSource) == "string" then
        themeSource = Library.Themes[themeSource] or Library.Themes.Dark
    end
    local theme = shallowCopy(Library.Themes.Dark)
    for k, v in pairs(themeSource) do
        theme[k] = v
    end

    local self = setmetatable({
        Title = title,
        Theme = theme,
        Janitor = Janitor.new(),
        Tabs = {},
        Elements = {},
        Flags = {},
        Keybinds = {},
        Visible = true,
        ConfigFolder = opts.ConfigFolder or ("NovaUI/" .. string.gsub(title, "[^%w%-_ ]", "_")),
        ToggleKey = Enum.KeyCode.RightShift,
        _themed = setmetatable({}, { __mode = "k" }),
        _owner = setmetatable({}, { __mode = "k" }),
    }, Window)
    if opts.ToggleKey ~= nil then
        self.ToggleKey = opts.ToggleKey
    end
    self.CloseCallback = opts.CloseCallback

    local viewport = Vector2.new(1280, 720)
    local camera = workspace.CurrentCamera
    if camera then
        viewport = camera.ViewportSize
    end
    local size = opts.Size
    if typeof(size) ~= "UDim2" then
        size = UDim2.new(0, math.min(580, viewport.X - 20), 0, math.min(400, viewport.Y - 20))
    end

    local gui = create("ScreenGui", {
        Name = "NovaUI_" .. string.sub(HttpService:GenerateGUID(false), 1, 8),
        ResetOnSpawn = false,
        ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
        DisplayOrder = 999,
        IgnoreGuiInset = false,
    })
    protectGui(gui)
    gui.Parent = resolveGuiParent()
    self.Gui = gui

    local main = create("Frame", {
        Name = "Main",
        AnchorPoint = Vector2.new(0.5, 0.5),
        Position = UDim2.new(0.5, 0, 0.5, 0),
        Size = size,
        BorderSizePixel = 0,
        ClipsDescendants = true,
        Parent = gui,
    })
    self:_bind(main, "BackgroundColor3", "Background")
    create("UICorner", { CornerRadius = UDim.new(0, 10), Parent = main })
    local mainStroke = create("UIStroke", { Thickness = 1, ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Parent = main })
    self:_bind(mainStroke, "Color", "Stroke")
    self.Main = main
    self.UIScale = create("UIScale", { Parent = main })

    -- Top bar
    local top = create("Frame", {
        Name = "TopBar",
        Size = UDim2.new(1, 0, 0, 38),
        BorderSizePixel = 0,
        Parent = main,
    })
    self:_bind(top, "BackgroundColor3", "Surface")
    -- ClipsDescendants does not round children, so full-bleed panels carry their own corners.
    create("UICorner", { CornerRadius = UDim.new(0, 10), Parent = top })
    local topFill = create("Frame", {
        Name = "CornerFill",
        Position = UDim2.new(0, 0, 0.5, 0),
        Size = UDim2.new(1, 0, 0.5, 0),
        BorderSizePixel = 0,
        Parent = top,
    })
    self:_bind(topFill, "BackgroundColor3", "Surface")
    local topLine = create("Frame", {
        Name = "Line",
        AnchorPoint = Vector2.new(0, 1),
        Position = UDim2.new(0, 0, 1, 0),
        Size = UDim2.new(1, 0, 0, 1),
        BorderSizePixel = 0,
        Parent = top,
    })
    self:_bind(topLine, "BackgroundColor3", "Stroke")

    local titleHolder = create("Frame", {
        Name = "Titles",
        Position = UDim2.new(0, 14, 0, 0),
        Size = UDim2.new(0, 0, 1, 0),
        AutomaticSize = Enum.AutomaticSize.X,
        BackgroundTransparency = 1,
        Parent = top,
    })
    create("UIListLayout", {
        FillDirection = Enum.FillDirection.Horizontal,
        VerticalAlignment = Enum.VerticalAlignment.Center,
        Padding = UDim.new(0, 8),
        SortOrder = Enum.SortOrder.LayoutOrder,
        Parent = titleHolder,
    })
    if opts.Icon then
        local icon = opts.Icon
        if type(icon) == "number" then
            icon = "rbxassetid://" .. icon
        end
        create("ImageLabel", {
            Name = "Icon",
            Size = UDim2.new(0, 18, 0, 18),
            BackgroundTransparency = 1,
            Image = icon,
            LayoutOrder = 0,
            Parent = titleHolder,
        })
    end
    self.TitleLabel = create("TextLabel", {
        Name = "Title",
        Size = UDim2.new(0, 0, 0, 18),
        AutomaticSize = Enum.AutomaticSize.X,
        BackgroundTransparency = 1,
        Font = Enum.Font.GothamBold,
        TextSize = 14,
        Text = title,
        LayoutOrder = 1,
        Parent = titleHolder,
    })
    self:_bind(self.TitleLabel, "TextColor3", "Text")
    local subtitle = tostring(opts.Subtitle or "")
    self.SubtitleLabel = create("TextLabel", {
        Name = "Subtitle",
        Size = UDim2.new(0, 0, 0, 18),
        AutomaticSize = Enum.AutomaticSize.X,
        BackgroundTransparency = 1,
        Font = Enum.Font.GothamMedium,
        TextSize = 12,
        Text = subtitle,
        Visible = subtitle ~= "",
        LayoutOrder = 2,
        Parent = titleHolder,
    })
    self:_bind(self.SubtitleLabel, "TextColor3", "SubText")

    local function topButton(name, offset, iconKind, hoverKey)
        local b = create("TextButton", {
            Name = name,
            AnchorPoint = Vector2.new(1, 0.5),
            Position = UDim2.new(1, offset, 0.5, 0),
            Size = UDim2.new(0, 26, 0, 26),
            BackgroundTransparency = 1,
            BorderSizePixel = 0,
            AutoButtonColor = false,
            Text = "",
            Parent = top,
        })
        self:_bind(b, "BackgroundColor3", hoverKey)
        create("UICorner", { CornerRadius = UDim.new(1, 0), Parent = b })
        local icon, bars = Icons[iconKind](self, b, "SubText")
        icon.Position = UDim2.new(0.5, 0, 0.5, 0)
        b.MouseEnter:Connect(function()
            tween(b, 0.12, { BackgroundTransparency = hoverKey == "Danger" and 0.1 or 0 })
            for _, bar in ipairs(bars) do
                tween(bar, 0.12, { BackgroundColor3 = hoverKey == "Danger" and RGB(255, 255, 255) or self.Theme.Text })
            end
        end)
        b.MouseLeave:Connect(function()
            tween(b, 0.12, { BackgroundTransparency = 1 })
            for _, bar in ipairs(bars) do
                tween(bar, 0.12, { BackgroundColor3 = self.Theme.SubText })
            end
        end)
        return b
    end
    local closeButton = topButton("Close", -8, "close", "Danger")
    local minimizeButton = topButton("Minimize", -40, "minus", "ElementHover")
    closeButton.MouseButton1Click:Connect(function()
        self:Destroy()
    end)
    minimizeButton.MouseButton1Click:Connect(function()
        self:SetVisible(false)
        if typeof(self.ToggleKey) == "EnumItem" then
            self:Notify({ Title = self.Title, Content = "Press " .. self.ToggleKey.Name .. " to show the window again.", Duration = 3 })
        end
    end)

    -- Dragging the window by its top bar; at least 80px of the window and the whole top bar stay reachable.
    local dragging = false
    local dragStart, startCenterX, startCenterY, moveConn
    self.Janitor:Add(top.InputBegan:Connect(function(input)
        if not isPointerStart(input) then
            return
        end
        dragging = true
        dragStart = input.Position
        startCenterX = main.AbsolutePosition.X + main.AbsoluteSize.X / 2
        startCenterY = main.AbsolutePosition.Y + main.AbsoluteSize.Y / 2
        if moveConn then
            moveConn:Disconnect()
        end
        moveConn = UserInputService.InputChanged:Connect(function(changed)
            if dragging and isPointerMove(changed) then
                local vp = gui.AbsoluteSize
                local w, h = main.AbsoluteSize.X, main.AbsoluteSize.Y
                local x = math.clamp(startCenterX + (changed.Position.X - dragStart.X), 80 - w / 2, vp.X - 80 + w / 2)
                local y = math.clamp(startCenterY + (changed.Position.Y - dragStart.Y), h / 2, vp.Y - 38 + h / 2)
                main.Position = UDim2.new(0, x, 0, y)
            end
        end)
        local endConn
        endConn = input.Changed:Connect(function()
            if input.UserInputState == Enum.UserInputState.End then
                dragging = false
                endConn:Disconnect()
                if moveConn then
                    moveConn:Disconnect()
                    moveConn = nil
                end
            end
        end)
    end))
    self.Janitor:Add(function()
        if moveConn then
            moveConn:Disconnect()
        end
    end)

    -- Sidebar
    local showCard = opts.PlayerCard ~= false and Players.LocalPlayer ~= nil
    local side = create("Frame", {
        Name = "Sidebar",
        Position = UDim2.new(0, 0, 0, 38),
        Size = UDim2.new(0, 150, 1, -38),
        BorderSizePixel = 0,
        Parent = main,
    })
    self:_bind(side, "BackgroundColor3", "Surface")
    create("UICorner", { CornerRadius = UDim.new(0, 10), Parent = side })
    local sideTopFill = create("Frame", {
        Name = "TopFill",
        Size = UDim2.new(1, 0, 0, 14),
        BorderSizePixel = 0,
        Parent = side,
    })
    self:_bind(sideTopFill, "BackgroundColor3", "Surface")
    local sideRightFill = create("Frame", {
        Name = "RightFill",
        Position = UDim2.new(1, -14, 0, 0),
        Size = UDim2.new(0, 14, 1, 0),
        BorderSizePixel = 0,
        Parent = side,
    })
    self:_bind(sideRightFill, "BackgroundColor3", "Surface")
    local sideLine = create("Frame", {
        Name = "Line",
        AnchorPoint = Vector2.new(1, 0),
        Position = UDim2.new(1, 0, 0, 0),
        Size = UDim2.new(0, 1, 1, 0),
        BorderSizePixel = 0,
        Parent = side,
    })
    self:_bind(sideLine, "BackgroundColor3", "Stroke")
    self.SearchBox = create("TextBox", {
        Name = "Search",
        Position = UDim2.new(0, 8, 0, 8),
        Size = UDim2.new(1, -17, 0, 26),
        BorderSizePixel = 0,
        ClearTextOnFocus = false,
        Font = Enum.Font.GothamMedium,
        TextSize = 12,
        Text = "",
        PlaceholderText = "Search...",
        Parent = side,
    })
    self:_bind(self.SearchBox, "BackgroundColor3", "Element")
    self:_bind(self.SearchBox, "TextColor3", "Text")
    self:_bind(self.SearchBox, "PlaceholderColor3", "SubText")
    create("UICorner", { CornerRadius = UDim.new(0, 6), Parent = self.SearchBox })
    create("UIPadding", { PaddingLeft = UDim.new(0, 8), Parent = self.SearchBox })
    focusRing(self, self.SearchBox)
    self.SearchBox:GetPropertyChangedSignal("Text"):Connect(function()
        self:_applySearch()
    end)

    self.TabList = create("ScrollingFrame", {
        Name = "Tabs",
        Position = UDim2.new(0, 0, 0, 42),
        Size = UDim2.new(1, -1, 1, -(42 + (showCard and 52 or 0))),
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        ScrollBarThickness = 0,
        CanvasSize = UDim2.new(0, 0, 0, 0),
        AutomaticCanvasSize = Enum.AutomaticSize.Y,
        Parent = side,
    })
    create("UIListLayout", {
        SortOrder = Enum.SortOrder.LayoutOrder,
        Padding = UDim.new(0, 3),
        Parent = self.TabList,
    })
    create("UIPadding", {
        PaddingLeft = UDim.new(0, 6),
        PaddingRight = UDim.new(0, 6),
        PaddingTop = UDim.new(0, 2),
        Parent = self.TabList,
    })

    -- Player card
    if showCard then
        local player = Players.LocalPlayer
        local card = create("Frame", {
            Name = "PlayerCard",
            AnchorPoint = Vector2.new(0, 1),
            Position = UDim2.new(0, 0, 1, 0),
            Size = UDim2.new(1, -1, 0, 52),
            BackgroundTransparency = 1,
            Parent = side,
        })
        local cardLine = create("Frame", {
            Name = "Line",
            Size = UDim2.new(1, -16, 0, 1),
            Position = UDim2.new(0, 8, 0, 0),
            BorderSizePixel = 0,
            Parent = card,
        })
        self:_bind(cardLine, "BackgroundColor3", "Stroke")
        local avatar = create("ImageLabel", {
            Name = "Avatar",
            AnchorPoint = Vector2.new(0, 0.5),
            Position = UDim2.new(0, 10, 0.5, 1),
            Size = UDim2.new(0, 32, 0, 32),
            BorderSizePixel = 0,
            Image = "",
            Parent = card,
        })
        self:_bind(avatar, "BackgroundColor3", "Element")
        create("UICorner", { CornerRadius = UDim.new(1, 0), Parent = avatar })
        local avatarRing = create("UIStroke", {
            Thickness = 2,
            ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
            Parent = avatar,
        })
        self:_bind(avatarRing, "Color", "Accent")
        local nameLabel = create("TextLabel", {
            Name = "Name",
            Position = UDim2.new(0, 50, 0, 10),
            Size = UDim2.new(1, -58, 0, 16),
            BackgroundTransparency = 1,
            Font = Enum.Font.GothamBold,
            TextSize = 13,
            TextXAlignment = Enum.TextXAlignment.Left,
            TextTruncate = Enum.TextTruncate.AtEnd,
            Text = tostring(player.DisplayName or player.Name),
            Parent = card,
        })
        self:_bind(nameLabel, "TextColor3", "Text")
        local userLabel = create("TextLabel", {
            Name = "Username",
            Position = UDim2.new(0, 50, 0, 27),
            Size = UDim2.new(1, -58, 0, 14),
            BackgroundTransparency = 1,
            Font = Enum.Font.GothamBold,
            TextSize = 11,
            TextXAlignment = Enum.TextXAlignment.Left,
            TextTruncate = Enum.TextTruncate.AtEnd,
            Text = "@" .. tostring(player.Name),
            Parent = card,
        })
        self:_bind(userLabel, "TextColor3", "SubText")
        -- GetUserThumbnailAsync yields and can fail, so it runs off the main flow and the card works without it.
        task.spawn(function()
            local ok, content = pcall(function()
                return Players:GetUserThumbnailAsync(
                    player.UserId,
                    Enum.ThumbnailType.HeadShot,
                    Enum.ThumbnailSize.Size48x48
                )
            end)
            if ok and content and avatar.Parent then
                avatar.Image = content
            end
        end)
    end

    -- Pages
    self.Pages = create("Frame", {
        Name = "Pages",
        Position = UDim2.new(0, 150, 0, 38),
        Size = UDim2.new(1, -150, 1, -38),
        BackgroundTransparency = 1,
        Parent = main,
    })

    -- Notifications
    self.NotifyHolder = create("Frame", {
        Name = "Notifications",
        AnchorPoint = Vector2.new(1, 1),
        Position = UDim2.new(1, -12, 1, -12),
        Size = UDim2.new(0, 280, 1, -24),
        BackgroundTransparency = 1,
        Parent = gui,
    })
    create("UIListLayout", {
        SortOrder = Enum.SortOrder.LayoutOrder,
        VerticalAlignment = Enum.VerticalAlignment.Bottom,
        Padding = UDim.new(0, 6),
        Parent = self.NotifyHolder,
    })

    -- Floating show/hide button (touch devices by default; ToggleButton = true forces it on)
    local showToggle = opts.ToggleButton
    if showToggle == nil then
        showToggle = opts.MobileButton
    end
    if showToggle == nil then
        showToggle = UserInputService.TouchEnabled
    end
    if showToggle then
        self:_makeToggleButton(gui, opts)
    end

    -- One keyboard handler per window: toggle key, keybind listening, keybind activation.
    self.Janitor:Add(UserInputService.InputBegan:Connect(function(input, processed)
        if input.UserInputType ~= Enum.UserInputType.Keyboard then
            return
        end
        local key = input.KeyCode
        local listening = self._listening
        if listening then
            self._listening = nil
            listening:_finishListen(key)
            return
        end
        if processed then
            return
        end
        if self.ToggleKey and key == self.ToggleKey then
            self:Toggle()
            return
        end
        for keybind in pairs(self.Keybinds) do
            keybind:_press(key)
        end
    end))
    self.Janitor:Add(UserInputService.InputEnded:Connect(function(input)
        if input.UserInputType ~= Enum.UserInputType.Keyboard then
            return
        end
        for keybind in pairs(self.Keybinds) do
            keybind:_release(input.KeyCode)
        end
    end))

    if opts.IntroEnabled then
        local intro = create("Frame", {
            Name = "Intro",
            Size = UDim2.new(1, 0, 1, 0),
            BorderSizePixel = 0,
            ZIndex = 50,
            Parent = main,
        })
        self:_bind(intro, "BackgroundColor3", "Background")
        create("UICorner", { CornerRadius = UDim.new(0, 10), Parent = intro })
        local introImage
        if opts.IntroIcon then
            local image = opts.IntroIcon
            if type(image) == "number" then
                image = "rbxassetid://" .. image
            end
            introImage = create("ImageLabel", {
                Name = "Image",
                AnchorPoint = Vector2.new(0.5, 0.5),
                Position = UDim2.new(0.5, 0, 0.5, -24),
                Size = UDim2.new(0, 48, 0, 48),
                BackgroundTransparency = 1,
                Image = image,
                ZIndex = 51,
                Parent = intro,
            })
        end
        local introText = create("TextLabel", {
            Name = "Text",
            AnchorPoint = Vector2.new(0.5, 0.5),
            Position = UDim2.new(0.5, 0, 0.5, introImage and 22 or 0),
            Size = UDim2.new(1, 0, 0, 24),
            BackgroundTransparency = 1,
            Font = Enum.Font.GothamBold,
            TextSize = 16,
            Text = tostring(opts.IntroText or title),
            ZIndex = 51,
            Parent = intro,
        })
        self:_bind(introText, "TextColor3", "Text")
        task.delay(1.4, function()
            if not intro.Parent then
                return
            end
            tween(intro, 0.4, { BackgroundTransparency = 1 })
            tween(introText, 0.4, { TextTransparency = 1 })
            if introImage then
                tween(introImage, 0.4, { ImageTransparency = 1 })
            end
            task.delay(0.45, function()
                if intro.Parent then
                    intro:Destroy()
                end
            end)
        end)
    end

    Library.Windows[#Library.Windows + 1] = self
    env.__NovaUIWindows[title] = self
    return self
end

return Library
