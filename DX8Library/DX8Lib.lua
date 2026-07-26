-- ============================================================
--  DX8Library.lua (v0.9.1 - Central Input Manager + Keybind Rewrite consolidated)
--  UI Library Framework - DX8 Style (Pure Library Component)
-- ============================================================

-- Clean up any remaining processes from previous executions if they exist
if shared.DX8_Cleanup then
    local success, err = pcall(shared.DX8_Cleanup)
    if success then
        print("[DX8] Previous script successfully terminated and cleared.")
    else
        warn("[DX8] Failed to clear previous script:", err)
    end
end

-- Modern Anti-Cheat Protection Layer using cloneref
local function safeGetRef(serviceName)
    local success, service = pcall(game.GetService, game, serviceName)
    if success and service then
        if typeof(cloneref) == "function" then
            return cloneref(service)
        end
        return service
    end
    return nil
end

local Players           = safeGetRef("Players")
local RunService        = safeGetRef("RunService")
local UserInputService  = safeGetRef("UserInputService")
local TweenService      = safeGetRef("TweenService")
local HttpService       = safeGetRef("HttpService")
local ReplicatedStorage = safeGetRef("ReplicatedStorage")
local CoreGui           = safeGetRef("CoreGui")

local LocalPlayer = Players.LocalPlayer

-- Safe UI Parent determination function (Prioritizing gethui)
local function getSafeGuiParent()
    if typeof(gethui) == "function" then
        local success, result = pcall(gethui)
        if success and result then return result end
    end
    if CoreGui then return CoreGui end
    return LocalPlayer:WaitForChild("PlayerGui")
end

-- Generate a unique ID for the current execution session
local currentScriptID = HttpService:GenerateGUID(false)
shared.DX8_CurrentExecutionID = currentScriptID

-- ============================================================
-- CORE LIBRARY DECLARATION
-- ============================================================
local DX8 = {}
DX8.__index = DX8

-- Flag System (#9) — global registry for all component flag values
DX8.Flags = {}


local UI_NAME = "DX8UI"
local screenGui = nil
local notifyGui = nil
local notifyHolder = nil

local Connections = {} 

local function AddConnection(conn)
    table.insert(Connections, conn)
end

-- Global Memory & UI Cleanup Function (Global Unload)
local function Unload()
    shared.DX8_CurrentExecutionID = nil 
    
    for _, conn in pairs(Connections) do
        if conn then 
            pcall(function() conn:Disconnect() end) 
        end
    end
    Connections = {}
    
    if screenGui then
        pcall(function() screenGui:Destroy() end)
        screenGui = nil
    end
    
    if notifyGui then
        pcall(function() notifyGui:Destroy() end)
        notifyGui = nil
    end
    
    local parent = getSafeGuiParent()
    if parent then
        local oldUI = parent:FindFirstChild(UI_NAME)
        if oldUI then 
            pcall(function() oldUI:Destroy() end) 
        end
    end
    
    if TooltipManager then
        pcall(function() TooltipManager:Destroy() end)
    end

    print("[DX8] All main UI elements and event listeners successfully cleared.")
end

-- ============================================================
-- THEME PRESETS REGISTRY
-- ============================================================
local ThemePresets = {
    Default = {
        BgMain       = Color3.fromRGB(32,  38,  50),
        BgPanel      = Color3.fromRGB(44,  53,  70),
        BgPanelDark  = Color3.fromRGB(26,  32,  43),
        Accent       = Color3.fromRGB(150, 211, 246),
        AccentSoft   = Color3.fromRGB(118, 178, 224),
        TextOnAccent = Color3.fromRGB(18,  32,  46),
        TextPrimary  = Color3.fromRGB(232, 244, 250),
        TextMuted    = Color3.fromRGB(160, 182, 204),
        TextDim      = Color3.fromRGB(112, 134, 156),
        Border       = Color3.fromRGB(68,  90,  116),
    },
    Dark = {
        BgMain       = Color3.fromRGB(16,  18,  24),
        BgPanel      = Color3.fromRGB(28,  30,  40),
        BgPanelDark  = Color3.fromRGB(10,  12,  18),
        Accent       = Color3.fromRGB(130, 190, 255),
        AccentSoft   = Color3.fromRGB(100, 155, 220),
        TextOnAccent = Color3.fromRGB(10,  20,  35),
        TextPrimary  = Color3.fromRGB(220, 235, 255),
        TextMuted    = Color3.fromRGB(140, 160, 190),
        TextDim      = Color3.fromRGB(85,  105, 135),
        Border       = Color3.fromRGB(45,  60,  90),
    },
    Neon = {
        BgMain       = Color3.fromRGB(10,  10,  18),
        BgPanel      = Color3.fromRGB(20,  20,  32),
        BgPanelDark  = Color3.fromRGB(5,   5,   12),
        Accent       = Color3.fromRGB(100, 255, 200),
        AccentSoft   = Color3.fromRGB(60,  220, 170),
        TextOnAccent = Color3.fromRGB(5,   30,  20),
        TextPrimary  = Color3.fromRGB(200, 255, 235),
        TextMuted    = Color3.fromRGB(120, 190, 160),
        TextDim      = Color3.fromRGB(60,  120, 100),
        Border       = Color3.fromRGB(40,  90,  70),
    },
    Sakura = {
        BgMain       = Color3.fromRGB(30,  20,  28),
        BgPanel      = Color3.fromRGB(48,  30,  44),
        BgPanelDark  = Color3.fromRGB(18,  12,  18),
        Accent       = Color3.fromRGB(255, 160, 200),
        AccentSoft   = Color3.fromRGB(230, 130, 170),
        TextOnAccent = Color3.fromRGB(40,  10,  25),
        TextPrimary  = Color3.fromRGB(255, 235, 245),
        TextMuted    = Color3.fromRGB(200, 160, 185),
        TextDim      = Color3.fromRGB(140, 100, 125),
        Border       = Color3.fromRGB(100, 60,  85),
    },
}

-- ============================================================
-- THEME MANAGER (#6 + #7 — Centralized + Dynamic Live Update)
-- ============================================================
local ThemeManager = {}
do
    local _activePreset = "Default"
    local _current      = {}
    local _listeners    = {} -- { { props = {"BackgroundColor3"}, token = "BgMain", object = frame }, ... }
    local _namedListeners = {} -- { { fn = func, id = str }, ... }

    -- Copy the starting preset into _current
    for k, v in pairs(ThemePresets.Default) do _current[k] = v end

    -- Returns the current Color3 for the given token
    function ThemeManager:Get(token)
        return _current[token] or Color3.new(1, 1, 1)
    end

    -- Returns the currently active preset name
    function ThemeManager:GetName()
        return _activePreset
    end

    -- Returns the list of available preset names
    function ThemeManager:GetPresets()
        local list = {}
        for name in pairs(ThemePresets) do table.insert(list, name) end
        table.sort(list)
        return list
    end

    -- Registers a new custom preset
    function ThemeManager:AddPreset(name, tokens)
        ThemePresets[name] = tokens
    end

    --[[
        Register an Instance property to auto-update when theme changes.
        @param object   Roblox Instance
        @param propMap  Table of { PropertyName = "ThemeToken" }, e.g. { BackgroundColor3 = "BgMain" }
    ]]
    function ThemeManager:Register(object, propMap)
        if not object or not propMap then return end
        table.insert(_listeners, { object = object, propMap = propMap })
    end

    -- Register a callback that fires with the new theme table on SetTheme()
    function ThemeManager:OnChanged(fn)
        table.insert(_namedListeners, fn)
    end

    --[[
        Switch to a new preset by name and tween all registered objects.
        @param presetName  string key in ThemePresets
        @param tweenTime   optional number, default 0.35s
    ]]
    function ThemeManager:SetTheme(presetName, tweenTime)
        local preset = ThemePresets[presetName]
        if not preset then
            warn("[ThemeManager] Unknown preset: " .. tostring(presetName))
            return
        end
        _activePreset = presetName
        tweenTime = tweenTime or 0.35

        -- Update current snapshot
        for k, v in pairs(preset) do _current[k] = v end

        -- Tween all registered objects
        for _, entry in ipairs(_listeners) do
            local obj = entry.object
            if obj and obj.Parent then
                local tweenProps = {}
                for prop, token in pairs(entry.propMap) do
                    local color = preset[token]
                    if color then tweenProps[prop] = color end
                end
                if next(tweenProps) then
                    if TweenService then
                        local tw = TweenService:Create(
                            obj,
                            TweenInfo.new(tweenTime, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
                            tweenProps
                        )
                        tw:Play()
                    end
                end
            end
        end

        -- Fire named listeners
        for _, fn in ipairs(_namedListeners) do
            pcall(fn, _current, presetName)
        end

        print("[ThemeManager] Theme set to: " .. presetName)
    end

    -- Clean up dead references (call periodically or on unload)
    function ThemeManager:Cleanup()
        local alive = {}
        for _, entry in ipairs(_listeners) do
            if entry.object and entry.object.Parent then
                table.insert(alive, entry)
            end
        end
        _listeners = alive
    end
    shared.DX8_Theme = ThemeManager
end

-- Convenience alias so existing code using THEME.X still works
local THEME = setmetatable({}, {
    __index = function(_, key) return ThemeManager:Get(key) end,
    __newindex = function() end,
})

-- ============================================================
-- ANIMATION MANAGER (DYNAMIC GLOBAL ENGINE)
-- ============================================================
local AnimationManager = {}

do
    -- Penampung preset bawaan & preset kustom dari TestSuite
    AnimationManager.GlobalPreset = "Bounce"
    AnimationManager.CustomPresets = {}

    -- Fungsi untuk menambahkan preset baru dari luar library
    function AnimationManager:AddPreset(name, tweenInfo)
        self.CustomPresets[name] = tweenInfo
    end

    function AnimationManager:Animate(instance, properties, context)
        local tweenService = game:GetService("TweenService")

        -- 1. Cek apakah yang aktif adalah preset kustom (berbasis TweenInfo)
        if self.CustomPresets[self.GlobalPreset] then
            local info = self.CustomPresets[self.GlobalPreset]
            local tween = tweenService:Create(instance, info, properties)
            tween:Play()
            return tween
        end

        -- 2. Jika bukan preset kustom, jalankan logika preset bawaan
        local duration = 0.18
        local easingStyle = Enum.EasingStyle.Quad
        local easingDirection = Enum.EasingDirection.Out

        if self.GlobalPreset == "Fast" then
            duration = duration * 0.55
            easingStyle = Enum.EasingStyle.Quad
        elseif self.GlobalPreset == "Slow" then
            duration = duration * 1.8
            easingStyle = Enum.EasingStyle.Quad
        elseif self.GlobalPreset == "Spring" then
            duration = duration * 2.2         -- Goyangan elastis lebih berasa
            easingStyle = Enum.EasingStyle.Elastic 
        elseif self.GlobalPreset == "Bounce" then
            duration = duration * 1.3         -- Jeda waktu untuk efek mantul
            easingStyle = Enum.EasingStyle.Back    -- Menggunakan Back untuk efek overshoot
        end

        local tweenInfo = TweenInfo.new(duration, easingStyle, easingDirection)
        local tween = tweenService:Create(instance, tweenInfo, properties)
        tween:Play()
        
        return tween
    end

    -- Backward compatibility wrapper
    function AnimationManager:Fast(obj, props)   return self:Animate(obj, props, "Button") end
    function AnimationManager:Normal(obj, props)  return self:Animate(obj, props, "Default") end
    function AnimationManager:Smooth(obj, props)  return self:Animate(obj, props, "Tab") end
    function AnimationManager:Bounce(obj, props)  return self:Animate(obj, props, "Window") end
end

-- ============================================================
-- ASSET ICONS CONFIGURATION
-- ============================================================
local ICONS = {
    Home       = "rbxasset://textures/ui/Settings/MenuBarIcons/GameSettingsTab.png",
    Favorite   = "rbxasset://textures/ui/MyFeed/icon_favorite_on_2x.png",
    Teleport   = "rbxasset://textures/ui/Settings/MenuBarIcons/PlayersTab.png",
    Shop       = "rbxasset://textures/ui/PurchasePrompt/RobuxIcon.png",
    Automation = "rbxasset://textures/ui/Settings/MenuBarIcons/ReportTab.png",
    Events     = "rbxasset://textures/ui/Settings/MenuBarIcons/HelpTab.png",
}

-- ============================================================
-- UTILITY MANAGER (#24 — Corner, Stroke, Padding, Ripple, Layout)
-- ============================================================
local UtilityManager = {}
do
    function UtilityManager.Corner(parent, radius)
        local c = Instance.new("UICorner")
        c.CornerRadius = UDim.new(0, radius or 6)
        c.Parent = parent
        return c
    end

    function UtilityManager.Stroke(parent, color, thickness, transparency)
        local s = Instance.new("UIStroke")
        s.Color              = color or Color3.new(1,1,1)
        s.Thickness          = thickness or 1
        s.Transparency       = transparency or 0
        s.ApplyStrokeMode    = Enum.ApplyStrokeMode.Border
        s.Parent             = parent
        return s
    end

    function UtilityManager.Padding(parent, top, bottom, left, right)
        local p = Instance.new("UIPadding")
        p.PaddingTop    = UDim.new(0, top    or 0)
        p.PaddingBottom = UDim.new(0, bottom or 0)
        p.PaddingLeft   = UDim.new(0, left   or 0)
        p.PaddingRight  = UDim.new(0, right  or 0)
        p.Parent        = parent
        return p
    end

    function UtilityManager.ListLayout(parent, props)
        local layout = Instance.new("UIListLayout")
        layout.SortOrder            = Enum.SortOrder.LayoutOrder
        layout.HorizontalAlignment  = Enum.HorizontalAlignment.Center
        if props then for k, v in pairs(props) do layout[k] = v end end
        layout.Parent = parent
        return layout
    end

    --[[
        Ripple effect — creates an expanding circle inside a frame on click.
        @param frame      The clipping frame to attach the ripple to
        @param color      Color3 for the ripple
        @param inputPos   Vector2 or Vector3 absolute position of click
    ]]
    function UtilityManager.Ripple(frame, color, inputPos)
        if not (frame and frame.Parent) then return end
        local ripple = Instance.new("Frame")
        ripple.AnchorPoint          = Vector2.new(0.5, 0.5)
        ripple.BackgroundColor3     = color or Color3.new(1,1,1)
        ripple.BackgroundTransparency = 0.75
        ripple.BorderSizePixel      = 0
        ripple.ZIndex               = (frame.ZIndex or 1) + 5
        ripple.Size                 = UDim2.new(0, 0, 0, 0)
        -- Position relative to frame
        local abs = frame.AbsolutePosition
        local relX = (inputPos and (inputPos.X - abs.X) / frame.AbsoluteSize.X) or 0.5
        local relY = (inputPos and (inputPos.Y - abs.Y) / frame.AbsoluteSize.Y) or 0.5
        ripple.Position = UDim2.new(relX, 0, relY, 0)
        local corner = Instance.new("UICorner")
        corner.CornerRadius = UDim.new(1, 0)
        corner.Parent = ripple
        ripple.Parent = frame
        local targetSize = math.max(frame.AbsoluteSize.X, frame.AbsoluteSize.Y) * 2.2
        if TweenService then
            local tw = TweenService:Create(
                ripple,
                TweenInfo.new(0.45, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
                { Size = UDim2.new(0, targetSize, 0, targetSize), BackgroundTransparency = 1 }
            )
            tw:Play()
            tw.Completed:Connect(function() ripple:Destroy() end)
        end
    end
end

-- ============================================================
-- INTERACTION HELPERS & DRAG SYSTEM
-- ============================================================
local function Tween(obj, t, props)
    if TweenService and obj then
        local tween = TweenService:Create(obj, TweenInfo.new(t, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), props)
        tween:Play()
        return tween
    end
end

local function MakeCorner(parent, radius)
    local corner = Instance.new("UICorner")
    corner.CornerRadius = UDim.new(0, radius)
    corner.Parent = parent
    return corner
end

local function MakeStroke(parent, color, thickness, trans)
    local stroke = Instance.new("UIStroke")
    stroke.Color = color or Color3.new(1,1,1)
    stroke.Thickness = thickness or 1
    stroke.Transparency = trans or 0
    stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
    stroke.Parent = parent
    return stroke
end

-- ============================================================
-- CENTRAL INPUT MANAGER (#5 — Single UIS routing layer)
-- Replaces per-feature InputBegan/Changed/Ended connections.
-- All drag, resize, slider, and keybind handling goes here.
-- ============================================================
local InputManager = {}
do
    -- Internal subscriber lists per event type
    local _beganHandlers   = {}  -- { id, fn, filter }
    local _changedHandlers = {}  -- { id, fn }
    local _endedHandlers   = {}  -- { id, fn, filter }
    local _keybinds        = {}  -- { id, key, fn, active }
    local _handlerIdCounter = 0

    local function nextId()
        _handlerIdCounter = _handlerIdCounter + 1
        return "im_" .. _handlerIdCounter
    end

    -- The 3 shared UIS connections (constant regardless of how many features)
    local _connBegan = UserInputService.InputBegan:Connect(function(input, processed)
        -- Keybind dispatch (respects processed flag per binding, unless ignoreProcessed=true)
        for _, kb in ipairs(_keybinds) do
            if kb.active and input.KeyCode == kb.key and (kb.ignoreProcessed or not processed) then
                pcall(kb.fn, input)
            end
        end
        -- General began handlers
        for _, h in ipairs(_beganHandlers) do
            if not h.filter or h.filter(input) then
                pcall(h.fn, input, processed)
            end
        end
    end)
    AddConnection(_connBegan)

    local _connChanged = UserInputService.InputChanged:Connect(function(input)
        for _, h in ipairs(_changedHandlers) do
            pcall(h.fn, input)
        end
    end)
    AddConnection(_connChanged)

    local _connEnded = UserInputService.InputEnded:Connect(function(input)
        for _, h in ipairs(_endedHandlers) do
            if not h.filter or h.filter(input) then
                pcall(h.fn, input)
            end
        end
    end)
    AddConnection(_connEnded)

    --[[ Subscribe to InputBegan
        @param fn      function(input, processed)
        @param filter  optional function(input) → bool, fires only if true
        @return id string for unsubscribing
    ]]
    function InputManager:OnBegan(fn, filter)
        local id = nextId()
        table.insert(_beganHandlers, { id = id, fn = fn, filter = filter })
        return id
    end

    --[[ Subscribe to InputChanged
        @param fn  function(input)
        @return id string
    ]]
    function InputManager:OnChanged(fn)
        local id = nextId()
        table.insert(_changedHandlers, { id = id, fn = fn })
        return id
    end

    --[[ Subscribe to InputEnded
        @param fn      function(input)
        @param filter  optional function(input) → bool
        @return id string
    ]]
    function InputManager:OnEnded(fn, filter)
        local id = nextId()
        table.insert(_endedHandlers, { id = id, fn = fn, filter = filter })
        return id
    end

    --[[ Unsubscribe any handler by id ]]
    function InputManager:Off(id)
        local function removeFrom(list)
            for i, h in ipairs(list) do
                if h.id == id then table.remove(list, i) return end
            end
        end
        removeFrom(_beganHandlers)
        removeFrom(_changedHandlers)
        removeFrom(_endedHandlers)
        -- Also remove from keybinds
        for i, kb in ipairs(_keybinds) do
            if kb.id == id then table.remove(_keybinds, i) return end
        end
    end

    --[[ Register a keybind (#4 Keybind Rewrite)
        @param key              Enum.KeyCode
        @param fn               function(input) callback
        @param ignoreProcessed  bool, default false (true = fires even if game processed it)
        @return id for unregistering with :Off(id)
    ]]
    function InputManager:BindKey(key, fn, ignoreProcessed)
        local id = nextId()
        table.insert(_keybinds, {
            id = id,
            key = key,
            fn = fn,
            active = true,
            ignoreProcessed = ignoreProcessed or false,
        })
        return id
    end

    --[[ Temporarily pause/resume a keybind ]]
    function InputManager:SetKeyActive(id, active)
        for _, kb in ipairs(_keybinds) do
            if kb.id == id then kb.active = active return end
        end
    end

    --[[ Rebind an existing keybind to a new KeyCode (used by AddKeybind UI) ]]
    function InputManager:SetKey(id, newKey)
        for _, kb in ipairs(_keybinds) do
            if kb.id == id then kb.key = newKey; return true end
        end
        return false
    end

    --[[ Returns list of registered keybind keys (for display/UI) ]]
    function InputManager:GetKeybinds()
        local out = {}
        for _, kb in ipairs(_keybinds) do
            table.insert(out, { id = kb.id, key = kb.key, active = kb.active })
        end
        return out
    end

    --[[ Helper: is this input a primary click or touch? ]]
    function InputManager.IsClick(input)
        return input.UserInputType == Enum.UserInputType.MouseButton1
            or input.UserInputType == Enum.UserInputType.Touch
    end

    --[[ Helper: is this input a mouse/touch move? ]]
    function InputManager.IsMove(input)
        return input.UserInputType == Enum.UserInputType.MouseMovement
            or input.UserInputType == Enum.UserInputType.Touch
    end
end

-- ============================================================
-- DEVICE MANAGER — Platform detection, responsive constants,
-- keyboard-height tracking. Exposed via shared.DX8_Device
-- so any component module can consume without re-detecting.
-- ============================================================
local DeviceManager = {}
do
    local UIS = UserInputService
    local _GuiService = safeGetRef("GuiService")

    -- ── Core platform flags (evaluated once at load) ──────────────────────
    -- Mobile  : phone — touch only, no physical keyboard
    -- Tablet  : iPad/tab with keyboard attached
    -- PC      : mouse + keyboard
    -- Console : gamepad only (no touch, no keyboard)
    DeviceManager.isMobile   = UIS.TouchEnabled  and not UIS.KeyboardEnabled
    DeviceManager.isTablet   = UIS.TouchEnabled  and     UIS.KeyboardEnabled
    DeviceManager.isPC       = UIS.MouseEnabled  and     UIS.KeyboardEnabled
    DeviceManager.isConsole  = UIS.GamepadEnabled and not UIS.TouchEnabled and not UIS.KeyboardEnabled
    DeviceManager.hasTouch   = UIS.TouchEnabled
    DeviceManager.hasMouse   = UIS.MouseEnabled
    DeviceManager.hasGamepad = UIS.GamepadEnabled

    -- ── Responsive layout constants ───────────────────────────────────────
    -- Touch-safe minimum tap target height
    DeviceManager.itemHeight    = DeviceManager.isMobile and 44 or 30
    -- Max dropdown rows visible before scroll kicks in
    DeviceManager.popupMaxItems = DeviceManager.isMobile and 5  or 7
    -- Scrollbar thickness (0 on mobile — touch scrolls without it)
    DeviceManager.scrollbarW    = DeviceManager.isMobile and 0  or 3

    -- ── Viewport (live from camera) ───────────────────────────────────────
    function DeviceManager:GetViewport()
        local cam = workspace.CurrentCamera
        return cam and cam.ViewportSize or Vector2.new(1280, 720)
    end

    -- ── Keyboard height tracking ──────────────────────────────────────────
    -- On mobile, the on-screen keyboard pushes content up.
    -- Listeners (e.g. Dropdown) can react via OnKeyboardChanged.
    DeviceManager._keyboardHeight    = 0
    DeviceManager._keyboardCallbacks = {}

    if _GuiService then
        local ok = pcall(function()
            DeviceManager._keyboardHeight = _GuiService.KeyboardHeight
            AddConnection(_GuiService:GetPropertyChangedSignal("KeyboardHeight"):Connect(function()
                DeviceManager._keyboardHeight = _GuiService.KeyboardHeight
                for _, fn in ipairs(DeviceManager._keyboardCallbacks) do
                    pcall(fn, DeviceManager._keyboardHeight)
                end
            end))
        end)
    end

    function DeviceManager:GetKeyboardHeight()
        return self._keyboardHeight or 0
    end

    -- Register a callback that fires whenever keyboard shows/hides
    function DeviceManager:OnKeyboardChanged(fn)
        table.insert(self._keyboardCallbacks, fn)
        return function()  -- returns a disconnector
            for i, cb in ipairs(self._keyboardCallbacks) do
                if cb == fn then table.remove(self._keyboardCallbacks, i); break end
            end
        end
    end

    -- ── Effective viewport height (accounts for keyboard) ─────────────────
    function DeviceManager:GetEffectiveViewport()
        local vp = self:GetViewport()
        return Vector2.new(vp.X, vp.Y - self._keyboardHeight)
    end

    -- ── Expose globally for cross-module access ───────────────────────────
    shared.DX8_Device = DeviceManager
end

-- Backward-compat shims so existing CreateWindow calls keep working
local function isMobileDevice()  return DeviceManager.isMobile end
local function getViewportSize() return DeviceManager:GetViewport() end

-- ============================================================
-- DRAG SYSTEM (with Drag vs Click threshold protection & Bounds Clamping)
-- ============================================================
local function EnableDrag(clickFrame, targetFrame)
    targetFrame = targetFrame or clickFrame
    local dragging        = false
    local dragInput       = nil
    local dragStart       = nil
    local startPos        = nil
    local hasMoved        = false
    local lastDragEndTime = 0

    local cBegan = clickFrame.InputBegan:Connect(function(input)
        if InputManager.IsClick(input) then
            dragging   = true
            dragStart  = input.Position
            startPos   = targetFrame.Position
            hasMoved   = false

            local cEnded
            cEnded = input.Changed:Connect(function()
                if input.UserInputState == Enum.UserInputState.End then
                    dragging = false
                    if hasMoved then
                        lastDragEndTime = os.clock()
                    end
                    cEnded:Disconnect()
                end
            end)
        end
    end)
    AddConnection(cBegan)

    local cFrameChanged = clickFrame.InputChanged:Connect(function(input)
        if InputManager.IsMove(input) then dragInput = input end
    end)
    AddConnection(cFrameChanged)

    InputManager:OnChanged(function(input)
        if input == dragInput and dragging then
            local delta = input.Position - dragStart
            if delta.Magnitude > 6 then
                hasMoved = true
            end

            local vp = getViewportSize()
            local frameSize = targetFrame.AbsoluteSize
            local targetX = startPos.X.Offset + delta.X
            local targetY = startPos.Y.Offset + delta.Y

            -- Screen boundary clamping: prevents dragging off-screen on Mobile / PC
            if frameSize.X > 0 and frameSize.Y > 0 then
                targetX = math.clamp(targetX, 0, math.max(0, vp.X - frameSize.X))
                targetY = math.clamp(targetY, 0, math.max(0, vp.Y - frameSize.Y))
            end

            targetFrame.Position = UDim2.new(
                startPos.X.Scale, targetX,
                startPos.Y.Scale, targetY
            )
        end
    end)

    return function()
        return hasMoved or (os.clock() - lastDragEndTime < 0.2)
    end
end

-- ============================================================
-- RESIZE SYSTEM (now routed through InputManager)
-- ============================================================
local function EnableResize(resizeBtn, targetFrame, mode)
    local dragging  = false
    local dragStart = nil
    local startSize = nil

    local cBegan = resizeBtn.InputBegan:Connect(function(input)
        if InputManager.IsClick(input) then
            dragging  = true
            dragStart = input.Position
            startSize = targetFrame.Size

            local cEnded
            cEnded = input.Changed:Connect(function()
                if input.UserInputState == Enum.UserInputState.End then
                    dragging = false
                    cEnded:Disconnect()
                end
            end)
        end
    end)
    AddConnection(cBegan)

    -- Route through shared InputManager
    InputManager:OnChanged(function(input)
        if dragging and InputManager.IsMove(input) then
            local delta = input.Position - dragStart
            local newW  = startSize.X.Offset
            local newH  = startSize.Y.Offset
            if mode == "X" or mode == "XY" then
                newW = math.clamp(startSize.X.Offset + delta.X, 350, 800)
            end
            if mode == "Y" or mode == "XY" then
                newH = math.clamp(startSize.Y.Offset + delta.Y, 250, 600)
            end
            targetFrame.Size = UDim2.new(0, newW, 0, newH)
        end
    end)
end



-- ============================================================
-- UI FACTORY — Centralized Instance Creator
-- ============================================================
local UIFactory = {}

-- Base creator: className, props table (set directly), parent
function UIFactory.New(className, props, parent)
    local inst = Instance.new(className)
    if props then
        for k, v in pairs(props) do
            inst[k] = v
        end
    end
    if parent then inst.Parent = parent end
    return inst
end

function UIFactory.Frame(parent, props)
    local defaults = {
        BackgroundTransparency = 0,
        BorderSizePixel = 0,
    }
    if props then for k, v in pairs(props) do defaults[k] = v end end
    return UIFactory.New("Frame", defaults, parent)
end

function UIFactory.TextButton(parent, props)
    local defaults = {
        AutoButtonColor = false,
        BackgroundTransparency = 0,
        BorderSizePixel = 0,
        Text = "",
    }
    if props then for k, v in pairs(props) do defaults[k] = v end end
    return UIFactory.New("TextButton", defaults, parent)
end

function UIFactory.TextLabel(parent, props)
    local defaults = {
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        Text = "",
    }
    if props then for k, v in pairs(props) do defaults[k] = v end end
    return UIFactory.New("TextLabel", defaults, parent)
end

function UIFactory.ImageLabel(parent, props)
    local defaults = {
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
    }
    if props then for k, v in pairs(props) do defaults[k] = v end end
    return UIFactory.New("ImageLabel", defaults, parent)
end

function UIFactory.ScrollFrame(parent, props)
    local defaults = {
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        ScrollBarThickness = 3,
        CanvasSize = UDim2.new(0, 0, 0, 0),
        AutomaticCanvasSize = Enum.AutomaticSize.Y,
    }
    if props then for k, v in pairs(props) do defaults[k] = v end end
    return UIFactory.New("ScrollingFrame", defaults, parent)
end

function UIFactory.TextBox(parent, props)
    local defaults = {
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        Text = "",
        ClearTextOnFocus = false,
    }
    if props then for k, v in pairs(props) do defaults[k] = v end end
    return UIFactory.New("TextBox", defaults, parent)
end

function UIFactory.Corner(parent, radius)
    return UIFactory.New("UICorner", { CornerRadius = UDim.new(0, radius or 6) }, parent)
end

function UIFactory.Stroke(parent, color, thickness, transparency)
    return UIFactory.New("UIStroke", {
        Color = color or Color3.new(1, 1, 1),
        Thickness = thickness or 1,
        Transparency = transparency or 0,
        ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
    }, parent)
end

function UIFactory.Padding(parent, top, bottom, left, right)
    return UIFactory.New("UIPadding", {
        PaddingTop    = UDim.new(0, top    or 0),
        PaddingBottom = UDim.new(0, bottom or 0),
        PaddingLeft   = UDim.new(0, left   or 0),
        PaddingRight  = UDim.new(0, right  or 0),
    }, parent)
end

function UIFactory.ListLayout(parent, props)
    local defaults = {
        SortOrder = Enum.SortOrder.LayoutOrder,
        HorizontalAlignment = Enum.HorizontalAlignment.Center,
    }
    if props then for k, v in pairs(props) do defaults[k] = v end end
    return UIFactory.New("UIListLayout", defaults, parent)
end

function UIFactory.AddHoverBorder(trigger, stroke)
    local cEnter = trigger.MouseEnter:Connect(function()
        Tween(stroke, 0.15, {Color = THEME.AccentSoft})
    end)
    local cLeave = trigger.MouseLeave:Connect(function()
        Tween(stroke, 0.15, {Color = THEME.Border})
    end)
    AddConnection(cEnter)
    AddConnection(cLeave)
end

function UIFactory.AddHoverButton(btn, stroke)
    local cEnter = btn.MouseEnter:Connect(function()
        Tween(btn, 0.15, {BackgroundColor3 = THEME.BgPanel, TextColor3 = THEME.Accent})
        Tween(stroke, 0.15, {Color = THEME.AccentSoft})
    end)
    local cLeave = btn.MouseLeave:Connect(function()
        Tween(btn, 0.15, {BackgroundColor3 = THEME.BgPanelDark, TextColor3 = THEME.TextMuted})
        Tween(stroke, 0.15, {Color = THEME.Border})
    end)
    AddConnection(cEnter)
    AddConnection(cLeave)
end

-- ============================================================
-- CONFIG MANAGER (#11) — Save / Load / Delete / List per-script configs
-- ============================================================
local ConfigManager = {}
do
    local CONFIG_FOLDER = "DX8/Configs/"

    -- Lightweight serializer — handles string, number, boolean, table (non-recursive check)
    local function serialize(val, depth)
        depth = depth or 0
        local t = type(val)
        if t == "string"  then return string.format("%q", val) end
        if t == "number"  then return tostring(val) end
        if t == "boolean" then return tostring(val) end
        if t == "table" and depth < 10 then
            local parts = {}
            for k, v in pairs(val) do
                local key = type(k) == "string"
                    and ("[" .. string.format("%q", k) .. "]")
                    or ("[" .. tostring(k) .. "]")
                table.insert(parts, key .. "=" .. serialize(v, depth + 1))
            end
            return "{" .. table.concat(parts, ",") .. "}"
        end
        return "nil"
    end

    local function deserialize(str)
        local fn, err = loadstring("return " .. str)
        if fn then
            local ok, val = pcall(fn)
            return ok and val or {}
        end
        return {}
    end

    local function ensureFolder()
        pcall(function()
            if not isfolder("DX8") then makefolder("DX8") end
            if not isfolder(CONFIG_FOLDER) then makefolder(CONFIG_FOLDER) end
        end)
    end

    --- Save a config table under `name`.
    function ConfigManager:Save(name, data)
        ensureFolder()
        local ok = pcall(writefile, CONFIG_FOLDER .. tostring(name) .. ".cfg", serialize(data))
        DX8.Log("[Config] Save", name, ok and "ok" or "failed")
        return ok
    end

    --- Load a config. Returns empty table if not found.
    function ConfigManager:Load(name)
        local ok, content = pcall(readfile, CONFIG_FOLDER .. tostring(name) .. ".cfg")
        if ok and content then
            return deserialize(content)
        end
        DX8.Log("[Config] Load", name, "not found — returning {}")
        return {}
    end

    --- Delete a config file.
    function ConfigManager:Delete(name)
        local ok = pcall(delfile, CONFIG_FOLDER .. tostring(name) .. ".cfg")
        DX8.Log("[Config] Delete", name, ok and "ok" or "failed")
        return ok
    end

    --- List all saved config names.
    function ConfigManager:List()
        local ok, files = pcall(listfiles, CONFIG_FOLDER)
        if not ok or not files then return {} end
        local names = {}
        for _, path in ipairs(files) do
            local name = path:match("([^/\\]+)%.cfg$")
            if name then table.insert(names, name) end
        end
        return names
    end

    --- Save all current DX8.Flags to a config file.
    function ConfigManager:SaveFlags(name)
        return self:Save(name or "flags", DX8.Flags)
    end

    --- Load a config and apply values to matching DX8.Flags entries.
    function ConfigManager:LoadFlags(name)
        local data = self:Load(name or "flags")
        for k, v in pairs(data) do
            DX8.Flags[k] = v
        end
        return data
    end
end

-- ============================================================
-- BASE COMPONENT — Shared Interface for All Components
-- ============================================================

local TooltipManager = {}
do
    local tipGui = nil
    local tipBg = nil
    local tipLbl = nil
    local currentOwner = nil

    function TooltipManager:Init()
        if tipGui then return end

        local parent = getSafeGuiParent()
        tipGui = Instance.new("ScreenGui")
        tipGui.Name = "DX8_GlobalTooltip" 
        tipGui.ResetOnSpawn = false
        tipGui.DisplayOrder = 999
        tipGui.Enabled      = false
        tipGui.Parent       = parent

        tipBg = Instance.new("Frame")
        tipBg.BackgroundColor3 = THEME.BgPanelDark
        tipBg.BorderSizePixel   = 0
        tipBg.AutomaticSize     = Enum.AutomaticSize.XY
        tipBg.Parent            = tipGui

        UIFactory.Corner(tipBg, 4)
        local tipStroke = UIFactory.Stroke(tipBg, THEME.Border, 1, 0.4)
        UIFactory.Padding(tipBg, 4, 4, 6, 6)

        tipLbl = UIFactory.TextLabel(tipBg, {
            Size = UDim2.new(0, 0, 0, 0),
            AutomaticSize = Enum.AutomaticSize.XY,
            TextColor3 = THEME.TextMuted,
            Font = Enum.Font.Gotham,
            TextSize = 9,
        })

        ThemeManager:Register(tipBg,     { BackgroundColor3 = "BgPanelDark" })
        ThemeManager:Register(tipStroke, { Color = "Border" })
        ThemeManager:Register(tipLbl,    { TextColor3 = "TextMuted" })

    local mouseConn = UserInputService.InputChanged:Connect(function(input)
        if tipGui.Enabled and input.UserInputType == Enum.UserInputType.MouseMovement then
            tipBg.Position = UDim2.new(0, input.Position.X + 12, 0, input.Position.Y - 24)
        end
    end)
        AddConnection(mouseConn)
end

    function TooltipManager:Show(owner, text)
        self:Init() -- Pastikan UI tooltip terbuat
        currentOwner = owner
        tipLbl.Text = tostring(text)
        tipGui.Enabled = true

        local mousePos = UserInputService:GetMouseLocation()
        tipBg.Position = UDim2.new(0, mousePos.X + 12, 0, mousePos.Y - 24)
    end

    function TooltipManager:Hide(owner)
        -- Hanya matikan kalau komponen yang nyuruh hide adalah komponen yang sedang aktif
        if currentOwner == owner then
            if tipGui then tipGui.Enabled = false end
            currentOwner = nil
        end
    end

    function TooltipManager:Destroy()
        if tipGui then
            pcall(function() tipGui:Destroy() end)
            tipGui, tipBg, tipLbl = nil, nil, nil
        end
    end
end

local _componentIdCounter = 0
local function BaseComponent(frame)
    local self = {}
    local _frame = frame
    local _enabled = true
    local _value = nil

    -- Component ID (#18 — unique ID per component)
    _componentIdCounter = _componentIdCounter + 1
    self.Id = "DX8_comp_" .. _componentIdCounter
    function self:GetId() return self.Id end

    -- Direct frame access
    function self:GetFrame() return _frame end

    -- Override the internal frame reference (called by component after creation)
    function self:_bind(f) _frame = f end

    -- Show / Hide
    function self:SetVisible(visible)
        if _frame then
            _frame.Visible = visible
        end
    end
    function self:Show()  if _frame then _frame.Visible = true  end end
    function self:Hide()  if _frame then _frame.Visible = false end end

    -- Enable / Disable (greys out, blocks interaction)
    function self:SetEnabled(enabled)
        _enabled = enabled
        if _frame then
            Tween(_frame, 0.15, { BackgroundTransparency = enabled and 0.1 or 0.5 })
            -- Propagate to child TextLabels
            for _, child in ipairs(_frame:GetDescendants()) do
                if child:IsA("TextLabel") or child:IsA("TextButton") then
                    Tween(child, 0.15, { TextTransparency = enabled and 0 or 0.6 })
                end
            end
        end
    end

    function self:IsEnabled() return _enabled end

    -- Destroy the component frame
    function self:Destroy()
        if _frame then
            _frame:Destroy()
            _frame = nil
        end
    end

    -- Generic value accessors — overridden by component
    function self:Set(v) _value = v end
    function self:Get() return _value end

    return self
end


-- ============================================================
-- NOTIFICATION QUEUE (#27) — anti-overlap sequential display
-- ============================================================
local _notifyQueue   = {}
local _notifyRunning = false

local function _runNotifyQueue()
    if _notifyRunning then return end
    _notifyRunning = true
    task.spawn(function()
        while #_notifyQueue > 0 do
            local item = table.remove(_notifyQueue, 1)
            local title    = item.title
            local text     = item.text
            local duration = item.duration

            local parent = getSafeGuiParent()
            if not parent then task.wait(0.1); continue end

            if not notifyGui then
                notifyGui = Instance.new("ScreenGui")
                notifyGui.Name = "DX8Notifications"
                notifyGui.ResetOnSpawn = false
                notifyGui.Parent = parent
            end
            if not notifyHolder then
                notifyHolder = Instance.new("Frame")
                notifyHolder.Name = "NotifyHolder"
                notifyHolder.Size = UDim2.new(0, 240, 0, 400)
                notifyHolder.Position = UDim2.new(1, -250, 1, -410)
                notifyHolder.BackgroundTransparency = 1
                notifyHolder.Parent = notifyGui
                local holderLayout = Instance.new("UIListLayout")
                holderLayout.Padding = UDim.new(0, 8)
                holderLayout.VerticalAlignment = Enum.VerticalAlignment.Bottom
                holderLayout.SortOrder = Enum.SortOrder.LayoutOrder
                holderLayout.Parent = notifyHolder
            end

            local notif = Instance.new("Frame")
            notif.Name = "Notification"
            notif.Size = UDim2.new(1, 0, 0, 0)
            notif.BackgroundColor3 = THEME.BgMain
            notif.BackgroundTransparency = 0.1
            notif.BorderSizePixel = 0
            notif.ClipsDescendants = true
            notif.AutomaticSize = Enum.AutomaticSize.Y
            notif.Parent = notifyHolder
            MakeCorner(notif, 6)
            local stroke = MakeStroke(notif, THEME.Border, 1, 0.4)

            local accentLine = Instance.new("Frame")
            accentLine.Size = UDim2.new(0, 3, 1, 0)
            accentLine.BackgroundColor3 = THEME.AccentSoft
            accentLine.BorderSizePixel = 0
            accentLine.Parent = notif
            MakeCorner(accentLine, 2)

            local titleLbl = Instance.new("TextLabel")
            titleLbl.Name = "Title"
            titleLbl.Size = UDim2.new(1, -15, 0, 18)
            titleLbl.Position = UDim2.new(0, 10, 0, 5)
            titleLbl.BackgroundTransparency = 1
            titleLbl.Text = title
            titleLbl.TextColor3 = THEME.Accent
            titleLbl.Font = Enum.Font.GothamBold
            titleLbl.TextSize = 11
            titleLbl.TextXAlignment = Enum.TextXAlignment.Left
            titleLbl.Parent = notif

            local textLbl = Instance.new("TextLabel")
            textLbl.Name = "Text"
            textLbl.Size = UDim2.new(1, -15, 0, 0)
            textLbl.Position = UDim2.new(0, 10, 0, 23)
            textLbl.BackgroundTransparency = 1
            textLbl.Text = text
            textLbl.TextColor3 = THEME.TextPrimary
            textLbl.Font = Enum.Font.Gotham
            textLbl.TextSize = 10
            textLbl.TextWrapped = true
            textLbl.TextXAlignment = Enum.TextXAlignment.Left
            textLbl.AutomaticSize = Enum.AutomaticSize.Y
            textLbl.Parent = notif

            local pad = Instance.new("UIPadding")
            pad.PaddingBottom = UDim.new(0, 8)
            pad.Parent = notif

            Tween(notif, 0.25, { Size = UDim2.new(1, 0, 0, 45) })
            task.wait(duration + 0.25)

            if notif and notif.Parent then
                Tween(notif, 0.2, { BackgroundTransparency = 1 })
                Tween(stroke, 0.2, { Transparency = 1 })
                Tween(accentLine, 0.2, { BackgroundTransparency = 1 })
                Tween(titleLbl, 0.15, { TextTransparency = 1 })
                Tween(textLbl, 0.15, { TextTransparency = 1 })
                task.wait(0.18)
                notif.AutomaticSize = Enum.AutomaticSize.None
                Tween(notif, 0.25, { Size = UDim2.new(1, 0, 0, 0) })
                task.wait(0.3)
                pcall(function() notif:Destroy() end)
            end

            task.wait(0.1) -- small gap between queued notifications
        end
        _notifyRunning = false
    end)
end

function DX8:Notify(title, text, duration)
    table.insert(_notifyQueue, {
        title    = tostring(title    or "Notification"),
        text     = tostring(text     or ""),
        duration = tonumber(duration) or 3,
    })
    _runNotifyQueue()
    DX8.emit("Notify", title, text, duration)
end

--- Clear all pending queued notifications without showing them.
function DX8:ClearNotifyQueue()
    _notifyQueue = {}
end

-- ============================================================
-- TARGET MANAGER HELPER SYSTEM
-- ============================================================
function DX8:CreateTarget(options)
    options = options or {}
    local goal = math.max(0, tonumber(options.Goal) or 0)
    local current = 0
    local onReach = options.OnReach
    local onReset = options.OnReset
    local reached = false

    local targetObj = {}

    function targetObj:SetGoal(g)
        goal = math.max(0, tonumber(g) or 0)
        if goal > 0 and current >= goal and not reached then
            reached = true
            if onReach then task.spawn(onReach, current, goal) end
        elseif goal > 0 and current < goal then
            reached = false
        end
    end

    function targetObj:GetGoal()
        return goal
    end

    function targetObj:Get()
        return current
    end

    function targetObj:IsReached()
        return reached
    end

    function targetObj:Set(n)
        current = math.max(0, tonumber(n) or 0)
        if goal > 0 and current >= goal and not reached then
            reached = true
            if onReach then task.spawn(onReach, current, goal) end
        elseif goal > 0 and current < goal then
            reached = false
        end
    end

    function targetObj:Add(n)
        n = tonumber(n) or 1
        self:Set(current + n)
    end

    function targetObj:Reset()
        current = 0
        reached = false
        if onReset then task.spawn(onReset) end
    end

    return targetObj
end

-- ============================================================
-- INTERFACE INTERNAL WINDOW CREATOR
-- ============================================================
function DX8:CreateWindow(options)
    options = options or {}
    local titleText    = options.Name      or "DX8 Window"
    local communityURL = options.Community or "https://projectreal.gg"
    local toggleKey    = options.ToggleKey or Enum.KeyCode.RightShift

    local guiParent = getSafeGuiParent()

    screenGui = Instance.new("ScreenGui")
    screenGui.Name          = UI_NAME
    screenGui.ResetOnSpawn  = false
    screenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
    screenGui.Parent        = guiParent

    local isMobile = isMobileDevice()
    local vp = getViewportSize()

    local defaultW = isMobile and math.min(math.floor(vp.X * 0.88), 380) or 420
    local defaultH = isMobile and math.min(math.floor(vp.Y * 0.82), 260) or 280

    local mainFrame = Instance.new("Frame")
    mainFrame.Name                 = "MainWindow"
    mainFrame.Size                 = UDim2.new(0, defaultW, 0, defaultH)
    mainFrame.Position             = UDim2.new(0.5, -math.floor(defaultW / 2), 0.5, -math.floor(defaultH / 2)) -- Center on load!
    mainFrame.BackgroundColor3     = THEME.BgMain
    mainFrame.BackgroundTransparency = 0.08
    mainFrame.BorderSizePixel      = 0
    mainFrame.Active               = true
    mainFrame.ClipsDescendants     = true
    mainFrame.Parent               = screenGui
    MakeCorner(mainFrame, 6)
    MakeStroke(mainFrame, THEME.Border, 1, 0.3)

    local mouseUnlocker = Instance.new("TextButton")
    mouseUnlocker.Name = "MouseUnlocker"
    mouseUnlocker.Size = UDim2.new(0, 0, 0, 0)
    mouseUnlocker.Visible = true
    mouseUnlocker.Modal = true 
    mouseUnlocker.Parent = mainFrame

    local titleBar = Instance.new("Frame")
    titleBar.Name             = "TitleBar"
    titleBar.Size             = UDim2.new(1, 0, 0, 35)
    titleBar.BackgroundColor3 = THEME.Accent
    titleBar.BorderSizePixel  = 0
    titleBar.Parent           = mainFrame
    MakeCorner(titleBar, 6)

    local titleGradient = Instance.new("UIGradient")
    titleGradient.Color = ColorSequence.new({
        ColorSequenceKeypoint.new(0, THEME.Accent),
        ColorSequenceKeypoint.new(1, THEME.AccentSoft),
    })
    titleGradient.Parent = titleBar

    local titlePatch = Instance.new("Frame")
    titlePatch.Size             = UDim2.new(1, 0, 0, 8)
    titlePatch.Position         = UDim2.new(0, 0, 1, -8)
    titlePatch.BackgroundColor3 = THEME.AccentSoft
    titlePatch.BorderSizePixel  = 0
    titlePatch.Parent           = titleBar

    local titleLabel = Instance.new("TextLabel")
    titleLabel.Name              = "TitleLabel"
    titleLabel.Size              = UDim2.new(1, -40, 1, 0)
    titleLabel.Position          = UDim2.new(0, 10, 0, 0)
    titleLabel.BackgroundTransparency = 1
    titleLabel.Text              = titleText
    titleLabel.TextColor3        = THEME.TextOnAccent
    titleLabel.TextXAlignment    = Enum.TextXAlignment.Left
    titleLabel.TextSize          = 14
    titleLabel.Font              = Enum.Font.GothamBold
    titleLabel.Parent            = titleBar

    local minBtn = Instance.new("TextButton")
    minBtn.Name             = "MinBtn"
    minBtn.Size             = UDim2.new(0, 22, 0, 22)
    minBtn.AnchorPoint      = Vector2.new(1, 0.5)
    minBtn.Position         = UDim2.new(1, -6, 0.5, 0)
    minBtn.BackgroundColor3 = THEME.BgPanelDark
    minBtn.Text             = "—"
    minBtn.TextColor3       = THEME.TextPrimary
    minBtn.Font             = Enum.Font.GothamBold
    minBtn.TextSize = 14
    minBtn.ZIndex           = 3
    minBtn.AutoButtonColor  = false
    minBtn.Parent           = titleBar
    MakeCorner(minBtn, 4)

    local miniIconSize = isMobile and 48 or 44
    local miniIcon = Instance.new("TextButton")
    miniIcon.Name             = "MiniIcon"
    miniIcon.Size             = UDim2.new(0, miniIconSize, 0, miniIconSize)
    miniIcon.Position         = UDim2.new(0, 15, 0, 15)
    miniIcon.BackgroundColor3 = THEME.BgMain
    miniIcon.Text             = "DX8"
    miniIcon.TextColor3       = THEME.TextPrimary
    miniIcon.Font = Enum.Font.GothamBold
    miniIcon.TextSize         = 12
    miniIcon.Visible          = false
    miniIcon.ZIndex           = 10
    miniIcon.AutoButtonColor  = false
    miniIcon.Parent           = screenGui
    MakeCorner(miniIcon, 6)
    MakeStroke(miniIcon, THEME.Border, 1, 0.5)

    local isMinimized = false
    local function toggleMinimize()
        isMinimized = not isMinimized
        if isMinimized then
            mainFrame.Visible = false
            miniIcon.Visible = true
        else
            mainFrame.Visible = true
            miniIcon.Visible = false
        end
    end

    EnableDrag(titleBar, mainFrame)
    local isMiniIconDragging = EnableDrag(miniIcon)

    minBtn.MouseButton1Click:Connect(toggleMinimize)
    miniIcon.MouseButton1Click:Connect(function()
        if isMiniIconDragging() then
            return -- Prevents accidental UI open/close after dragging miniIcon!
        end
        toggleMinimize()
    end)

    minBtn.MouseEnter:Connect(function()
        Tween(minBtn, 0.15, {BackgroundColor3 = Color3.fromRGB(220, 80, 80), TextColor3 = Color3.fromRGB(255,255,255)})
    end)
    minBtn.MouseLeave:Connect(function()
        Tween(minBtn, 0.15, {BackgroundColor3 = THEME.BgPanelDark, TextColor3 = THEME.TextPrimary})
    end)
    miniIcon.MouseEnter:Connect(function()
        Tween(miniIcon, 0.15, {BackgroundColor3 = THEME.BgPanel})
    end)
    miniIcon.MouseLeave:Connect(function()
        Tween(miniIcon, 0.15, {BackgroundColor3 = THEME.BgMain})
    end)

    -- Toggle-UI keybind, routed through the Central Input Manager (#5, #4)
    InputManager:BindKey(toggleKey, function()
        if isMinimized then
            toggleMinimize()
        else
            mainFrame.Visible = not mainFrame.Visible
        end
    end, false)

    -- Register window chrome elements for live dynamic theme updates (#7)
    ThemeManager:Register(mainFrame,      { BackgroundColor3 = "BgMain" })
    ThemeManager:Register(titleBar,       { BackgroundColor3 = "Accent" })
    ThemeManager:Register(titlePatch,     { BackgroundColor3 = "AccentSoft" })
    ThemeManager:Register(titleLabel,     { TextColor3 = "TextOnAccent" })
    ThemeManager:Register(minBtn,         { BackgroundColor3 = "BgPanelDark", TextColor3 = "TextPrimary" })
    ThemeManager:Register(miniIcon,       { BackgroundColor3 = "BgMain", TextColor3 = "TextPrimary" })


    local sidebar = Instance.new("ScrollingFrame")
    sidebar.Name                = "Sidebar"
    sidebar.Size                = UDim2.new(0, 115, 1, -50)
    sidebar.Position            = UDim2.new(0, 5, 0, 50)
    sidebar.BackgroundTransparency = 1
    sidebar.BorderSizePixel     = 0
    sidebar.ScrollBarThickness  = 0
    sidebar.AutomaticCanvasSize = Enum.AutomaticSize.Y
    sidebar.CanvasSize          = UDim2.new(0,0,0,0)
    sidebar.Parent              = mainFrame



    local sidebarPad = Instance.new("UIPadding")
    sidebarPad.PaddingTop   = UDim.new(0, 6)
    sidebarPad.PaddingLeft  = UDim.new(0, 2)
    sidebarPad.PaddingRight = UDim.new(0, 2)
    sidebarPad.Parent       = sidebar

    local sidebarLayout = Instance.new("UIListLayout")
    sidebarLayout.Padding      = UDim.new(0, 5)
    sidebarLayout.SortOrder    = Enum.SortOrder.LayoutOrder
    sidebarLayout.Parent       = sidebar

    local infoBar = Instance.new("Frame")
    infoBar.Name                = "InfoBar"
    infoBar.Size                = UDim2.new(1, -135, 0, 25)
    infoBar.Position            = UDim2.new(0, 130, 0, 45)
    infoBar.BackgroundTransparency = 1
    infoBar.Parent              = mainFrame

    local activeTabLabel = Instance.new("TextLabel")
    activeTabLabel.Name              = "ActiveTabLabel"
    activeTabLabel.Size              = UDim2.new(1, -65, 1, 0)
    activeTabLabel.BackgroundTransparency = 1
    activeTabLabel.Text              = "—"
    activeTabLabel.TextColor3        = THEME.TextMuted
    activeTabLabel.Font              = Enum.Font.GothamBold
    activeTabLabel.TextSize          = 11
    activeTabLabel.TextXAlignment    = Enum.TextXAlignment.Left
    activeTabLabel.Parent            = infoBar

    local webBtn = Instance.new("TextButton")
    webBtn.Name             = "WebBtn"
    webBtn.Size             = UDim2.new(0, 60, 0, 18)
    webBtn.AnchorPoint      = Vector2.new(1, 0.5)
    webBtn.Position         = UDim2.new(1, -5, 0.5, 0)
    webBtn.BackgroundColor3 = THEME.BgPanel
    webBtn.BackgroundTransparency = 0.5
    webBtn.Text             = "Community"
    webBtn.TextColor3       = THEME.TextPrimary
    webBtn.Font             = Enum.Font.GothamBold
    webBtn.TextSize         = 10
    webBtn.AutoButtonColor  = false
    webBtn.Parent           = infoBar
    MakeCorner(webBtn, 4)

    webBtn.MouseEnter:Connect(function()
        Tween(webBtn, 0.15, {BackgroundTransparency = 0.2, TextColor3 = THEME.Accent})
    end)
    webBtn.MouseLeave:Connect(function()
        Tween(webBtn, 0.15, {BackgroundTransparency = 0.5, TextColor3 = THEME.TextPrimary})
    end)
    webBtn.MouseButton1Click:Connect(function()
        if setclipboard then
            setclipboard(communityURL)
            webBtn.Text = "Copied!"
            task.wait(1.5)
            webBtn.Text = "Community"
        else
            print("Community Link:", communityURL)
        end
    end)

    -- Register infoBar children for live theme updates
    ThemeManager:Register(activeTabLabel, { TextColor3 = "TextMuted" })
    ThemeManager:Register(webBtn,         { BackgroundColor3 = "BgPanel", TextColor3 = "TextPrimary" })

    local contentArea = Instance.new("Frame")

    contentArea.Name                = "ContentArea"
    contentArea.Size                = UDim2.new(1, -135, 1, -80)
    contentArea.Position            = UDim2.new(0, 125, 0, 75)
    contentArea.BackgroundTransparency = 1
    contentArea.BorderSizePixel     = 0
    contentArea.Parent              = mainFrame

    local uiScale = Instance.new("UIScale")
    uiScale.Parent = mainFrame

    local function responsiveScale()
        local camera = workspace.CurrentCamera
        if camera then
            local viewport = camera.ViewportSize
            local baseWidth = 440 
            local baseHeight = 300
            
            if viewport.X < baseWidth or viewport.Y < baseHeight then
                local scaleX = viewport.X / baseWidth
                local scaleY = viewport.Y / baseHeight
                uiScale.Scale = math.min(scaleX, scaleY) * 0.92 
            else
                uiScale.Scale = 1
            end
        end
    end

    if workspace.CurrentCamera then
        local camConn = workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(responsiveScale)
        AddConnection(camConn)
    end
    responsiveScale()

    -- ============================================================
    -- TRIPLE-AXIS RESIZER SYSTEM INJECTION (X, Y, & DIAGONAL XY)
    -- ============================================================
    local resizeX = Instance.new("TextButton")
    resizeX.Name = "ResizeHandle_X"
    resizeX.Size = UDim2.new(0, 6, 1, -15)
    resizeX.Position = UDim2.new(1, -6, 0, 0)
    resizeX.BackgroundTransparency = 1
    resizeX.Text = ""
    resizeX.ZIndex = 10
    resizeX.Parent = mainFrame
    EnableResize(resizeX, mainFrame, "X")

    local resizeY = Instance.new("TextButton")
    resizeY.Name = "ResizeHandle_Y"
    resizeY.Size = UDim2.new(1, -15, 0, 6)
    resizeY.Position = UDim2.new(0, 0, 1, -6)
    resizeY.BackgroundTransparency = 1
    resizeY.Text = ""
    resizeY.ZIndex = 10
    resizeY.Parent = mainFrame
    EnableResize(resizeY, mainFrame, "Y")

    local resizeXY = Instance.new("TextButton")
    resizeXY.Name = "ResizeHandle_XY"
    resizeXY.Size = UDim2.new(0, 15, 0, 15)
    resizeXY.Position = UDim2.new(1, -15, 1, -15)
    resizeXY.BackgroundTransparency = 1
    resizeXY.Text = "◢"
    resizeXY.TextColor3 = THEME.TextDim
    resizeXY.TextSize = 11
    resizeXY.ZIndex = 11
    resizeXY.Parent = mainFrame
    EnableResize(resizeXY, mainFrame, "XY")

    local windowObj = {}
    local tabList = {}
    local tabBtnList = {}
    local isFirstTab = true

    -- ============================================================
    -- TAB IMPLEMENTATION
    -- ============================================================
    function windowObj:CreateTab(tabName, iconName)
        local tabBtn = Instance.new("TextButton")
        tabBtn.Name             = tabName .. "Btn"
        tabBtn.Size             = UDim2.new(1, 0, 0, 22)
        tabBtn.BackgroundColor3 = THEME.Border
        tabBtn.BackgroundTransparency = 1
        tabBtn.Text             = ""
        tabBtn.AutoButtonColor  = false
        tabBtn.Parent           = sidebar
        MakeCorner(tabBtn, 4)
        local btnStroke = MakeStroke(tabBtn, THEME.AccentSoft, 1, 1)

        local indicator = Instance.new("Frame")
        indicator.Name            = "indicator"
        indicator.Size            = UDim2.new(0, 3, 0, 0)
        indicator.AnchorPoint     = Vector2.new(0, 0.5)
        indicator.Position        = UDim2.new(0, 4, 0.5, 0)
        indicator.BackgroundColor3 = THEME.AccentSoft
        indicator.BorderSizePixel = 0
        indicator.Visible         = true
        indicator.Parent          = tabBtn
        MakeCorner(indicator, 2)

        local img = Instance.new("ImageLabel")
        img.Size             = UDim2.new(0, 14, 0, 14)
        img.AnchorPoint      = Vector2.new(0, 0.5)
        img.Position         = UDim2.new(0, 12, 0.5, 0)
        img.BackgroundTransparency = 1
        img.Image            = ICONS[iconName] or iconName or ICONS.Home
        img.ImageColor3      = THEME.TextDim
        img.Parent           = tabBtn

        local lbl = Instance.new("TextLabel")
        lbl.Size             = UDim2.new(1, -34, 1, 0)
        lbl.Position         = UDim2.new(0, 30, 0, 0)
        lbl.BackgroundTransparency = 1
        lbl.Text             = tabName
        lbl.TextColor3       = THEME.TextDim
        lbl.Font             = Enum.Font.GothamBold
        lbl.TextSize         = 11
        lbl.TextXAlignment   = Enum.TextXAlignment.Left
        lbl.Parent           = tabBtn

        local container = Instance.new("ScrollingFrame")
        container.Name                = tabName .. "Container"
        container.Size                = UDim2.new(1, 0, 1, 0)
        container.BackgroundTransparency = 1
        container.BorderSizePixel     = 0
        container.ScrollBarThickness  = 3
        container.ScrollBarImageColor3 = THEME.AccentSoft
        container.Visible             = false
        container.ClipsDescendants    = true
        container.AutomaticCanvasSize = Enum.AutomaticSize.Y
        container.CanvasSize          = UDim2.new(0,0,0,0)
        container.Parent              = contentArea

        local containerLayout = Instance.new("UIListLayout")
        containerLayout.Padding      = UDim.new(0, 8)
        containerLayout.SortOrder    = Enum.SortOrder.LayoutOrder
        containerLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
        containerLayout.Parent       = container

        local containerPad = Instance.new("UIPadding")
        containerPad.PaddingTop    = UDim.new(0, 2)
        containerPad.PaddingBottom = UDim.new(0, 6)
        containerPad.PaddingLeft   = UDim.new(0, 6)
        containerPad.PaddingRight  = UDim.new(0, 6)
        containerPad.Parent        = container

        table.insert(tabList, container)
        table.insert(tabBtnList, tabBtn)

        -- Register tab elements for live theme updates (#7)
        ThemeManager:Register(indicator,  { BackgroundColor3 = "AccentSoft" })
        ThemeManager:Register(img,        { ImageColor3 = "TextDim" })
        ThemeManager:Register(lbl,        { TextColor3 = "TextDim" })
        ThemeManager:Register(container,  { ScrollBarImageColor3 = "AccentSoft" })


        local function selectTab()
            for _, c in ipairs(tabList) do c.Visible = false end

            for _, b in ipairs(tabBtnList) do
                AnimationManager:Animate(b, { BackgroundTransparency = 1}, "Tab")
                AnimationManager:Animate(b.indicator, { Size = UDim2.new(0, 3, 0, 0) }, "Tab")
                AnimationManager:Animate(b.ImageLabel, { ImageColor3 = THEME.TextDim }, "Tab")
                AnimationManager:Animate(b.TextLabel, { TextColor3 = THEME.TextDim }, "Tab")
                b.UIStroke.Transparency = 1
            end

            container.Visible = true
                AnimationManager:Animate(tabBtn, { BackgroundTransparency = 0.6, BackgroundColor3 = THEME.BgPanelDark}, "Tab")
                AnimationManager:Animate(indicator, { Size = UDim2.new(0, 3, 0, 14) }, "Tab")
                AnimationManager:Animate(img, { ImageColor3 = THEME.Accent }, "Tab")
                AnimationManager:Animate(lbl, { TextColor3 = THEME.TextPrimary }, "Tab")
                btnStroke.Transparency = 0
                activeTabLabel.Text = tabName
        end

        tabBtn.MouseButton1Click:Connect(selectTab)

        tabBtn.MouseEnter:Connect(function()
            if not container.Visible then
                Tween(lbl, 0.15, {TextColor3 = THEME.TextMuted})
                Tween(img, 0.15, {ImageColor3 = THEME.TextMuted})
            end
        end)
        tabBtn.MouseLeave:Connect(function()
            if not container.Visible then
                Tween(lbl, 0.15, {TextColor3 = THEME.TextDim})
                Tween(img, 0.15, {ImageColor3 = THEME.TextDim})
            end
        end)

        if isFirstTab then
            isFirstTab = false
            selectTab()
        end

        local tabObj = {}

        -- ============================================================
        -- SECTION IMPLEMENTATION (PREMIUM COLLAPSIBLE EDITION)
        -- ============================================================
        function tabObj:AddSection(sectionName)
            local sectionFrame = Instance.new("Frame")
            sectionFrame.Name             = sectionName .. "Section"
            sectionFrame.Size             = UDim2.new(1, -2, 0, 0)
            sectionFrame.BackgroundColor3 = THEME.BgPanel
            sectionFrame.BackgroundTransparency = 0.35 
            sectionFrame.BorderSizePixel  = 0
            sectionFrame.ClipsDescendants = true
            sectionFrame.AutomaticSize    = Enum.AutomaticSize.Y
            sectionFrame.Parent           = container
            MakeCorner(sectionFrame, 5)
            local sStroke = MakeStroke(sectionFrame, THEME.Border, 1, 0.45)

            local sectionLayout = Instance.new("UIListLayout")
            sectionLayout.SortOrder    = Enum.SortOrder.LayoutOrder
            sectionLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
            sectionLayout.Parent       = sectionFrame

            local headerBtn = Instance.new("TextButton")
            headerBtn.Name = "HeaderBar"
            headerBtn.Size = UDim2.new(1, 0, 0, 26) -- Slightly more compact
            headerBtn.BackgroundColor3 = THEME.BgPanelDark
            headerBtn.BackgroundTransparency = 0.7 -- Very subtle tint
            headerBtn.Text = ""
            headerBtn.AutoButtonColor = false
            headerBtn.Parent = sectionFrame
            MakeCorner(headerBtn, 5)

            local accentLine = Instance.new("Frame")
            accentLine.Size = UDim2.new(0, 3, 1, -12)
            accentLine.Position = UDim2.new(0, 8, 0.5, 0)
            accentLine.AnchorPoint = Vector2.new(0, 0.5)
            accentLine.BackgroundColor3 = THEME.Accent
            accentLine.BorderSizePixel = 0
            accentLine.Parent = headerBtn
            MakeCorner(accentLine, 1.5)

            local titleLabel = Instance.new("TextLabel")
            titleLabel.Size = UDim2.new(1, -50, 1, 0)
            titleLabel.Position = UDim2.new(0, 18, 0, 0)
            titleLabel.BackgroundTransparency = 1
            titleLabel.Text = sectionName
            titleLabel.TextColor3 = THEME.TextMuted
            titleLabel.Font = Enum.Font.GothamBold
            titleLabel.TextSize = 10
            titleLabel.TextXAlignment = Enum.TextXAlignment.Left
            titleLabel.Parent = headerBtn

            local arrowIndicator = Instance.new("TextLabel")
            arrowIndicator.Name            = "Arrow"
            arrowIndicator.Size            = UDim2.new(0, 16, 0, 16)
            arrowIndicator.Position        = UDim2.new(1, -18, 0.5, 0)
            arrowIndicator.AnchorPoint     = Vector2.new(0.5, 0.5) 
            arrowIndicator.BackgroundTransparency = 1
            arrowIndicator.Text            = "▼"
            arrowIndicator.TextColor3      = THEME.TextDim
            arrowIndicator.Font            = Enum.Font.GothamBold
            arrowIndicator.TextSize         = 8
            arrowIndicator.TextXAlignment  = Enum.TextXAlignment.Center
            arrowIndicator.TextYAlignment  = Enum.TextYAlignment.Center
            arrowIndicator.Rotation        = -90 -- Starts collapsed!
            arrowIndicator.Parent          = headerBtn

            -- Subtle divider line
            local separatorLine = Instance.new("Frame")
            separatorLine.Name = "Separator"
            separatorLine.Size = UDim2.new(1, -16, 0, 1)
            separatorLine.Position = UDim2.new(0, 8, 0, 0)
            separatorLine.BackgroundColor3 = THEME.Border
            separatorLine.BackgroundTransparency = 0.5
            separatorLine.BorderSizePixel = 0
            separatorLine.Visible = false -- Starts collapsed!
            separatorLine.Parent = sectionFrame

            local contentFrame = Instance.new("Frame")
            contentFrame.Name = "ContentArea"
            contentFrame.Size = UDim2.new(1, 0, 0, 0)
            contentFrame.BackgroundTransparency = 1
            contentFrame.ClipsDescendants = true 
            contentFrame.AutomaticSize = Enum.AutomaticSize.None -- Starts collapsed!
            contentFrame.Visible = false -- Starts collapsed!
            contentFrame.Parent = sectionFrame

            local contentLayout = Instance.new("UIListLayout")
            contentLayout.Padding      = UDim.new(0, 6)
            contentLayout.SortOrder    = Enum.SortOrder.LayoutOrder
            contentLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
            contentLayout.Parent       = contentFrame

            local contentPad = Instance.new("UIPadding")
            contentPad.PaddingTop    = UDim.new(0, 6)
            contentPad.PaddingBottom = UDim.new(0, 8)
            contentPad.PaddingLeft   = UDim.new(0, 8)
            contentPad.PaddingRight  = UDim.new(0, 8)
            contentPad.Parent        = contentFrame

            local isOpen = false -- Starts collapsed!
            local isAnimating = false 

            local function setSectionOpen(open)
                if isAnimating then return end
                if open == isOpen then return end
                isAnimating = true
                isOpen = open
                Tween(arrowIndicator, 0.2, { Rotation = isOpen and 0 or -90 })
                if isOpen then
                    separatorLine.Visible = true
                    local targetH = contentLayout.AbsoluteContentSize.Y
                        + contentPad.PaddingTop.Offset
                        + contentPad.PaddingBottom.Offset
                    contentFrame.Visible = true
                    contentFrame.AutomaticSize = Enum.AutomaticSize.None
                    contentFrame.Size = UDim2.new(1, 0, 0, 0)
                    Tween(contentFrame, 0.2, { Size = UDim2.new(1, 0, 0, targetH) })
                    task.delay(0.2, function()
                        if isOpen then contentFrame.AutomaticSize = Enum.AutomaticSize.Y end
                        isAnimating = false
                    end)
                else
                    contentFrame.Size = UDim2.new(1, 0, 0, contentFrame.AbsoluteSize.Y)
                    contentFrame.AutomaticSize = Enum.AutomaticSize.None
                    Tween(contentFrame, 0.2, { Size = UDim2.new(1, 0, 0, 0) })
                    task.delay(0.2, function()
                        if not isOpen then 
                            contentFrame.Visible = false 
                            separatorLine.Visible = false
                        end
                        isAnimating = false
                    end)
                end
            end

            local sectionToggleConn = headerBtn.MouseButton1Click:Connect(function()
                setSectionOpen(not isOpen)
            end)
            AddConnection(sectionToggleConn)

            headerBtn.MouseEnter:Connect(function()
                Tween(headerBtn, 0.15, {BackgroundTransparency = 0.5})
                Tween(titleLabel, 0.15, {TextColor3 = THEME.TextPrimary})
                Tween(arrowIndicator, 0.15, {TextColor3 = THEME.Accent})
            end)
            headerBtn.MouseLeave:Connect(function()
                Tween(headerBtn, 0.15, {BackgroundTransparency = 0.7})
                Tween(titleLabel, 0.15, {TextColor3 = THEME.TextMuted})
                Tween(arrowIndicator, 0.15, {TextColor3 = THEME.TextDim})
            end)

            local sectionObj = {}

            -- ============================================================
            -- COLLAPSIBLE SECTION (#15) — programmatic API
            -- ============================================================
            function sectionObj:Collapse() setSectionOpen(false) end
            function sectionObj:Expand()   setSectionOpen(true)  end
            function sectionObj:Toggle()   setSectionOpen(not isOpen) end
            function sectionObj:IsOpen()   return isOpen end


            -- Dynamic Loader helper with robust fallbacks
            local function loadComponent(name, defaultFn)
                local path = "DX8/DX8Library/" .. name .. ".lua"
                local success, content = pcall(readfile, path)
                local compFunc = defaultFn
                if success and content then
                    local fn, err = loadstring(content)
                    if fn then
                        local ok, compInit = pcall(fn)
                        if ok and typeof(compInit) == "function" then
                            compFunc = compInit(sectionObj, contentFrame, THEME, Tween, BaseComponent, UIFactory, AddConnection)
                        end
                    end
                end
                return function(first, second, ...)
                    local options = first
                    if first == sectionObj then
                        options = second
                    end
                    local comp = compFunc(options, ...)

                    -- ============================================================
                    -- DESCRIPTION SUPPORT (#19) — renders a small label below component
                    -- ============================================================
                    if type(options) == "table" and options.Description then
                        UIFactory.TextLabel(contentFrame, {
                            Size           = UDim2.new(1, -8, 0, 0),
                            Text           = tostring(options.Description),
                            TextColor3     = THEME.TextDim,
                            Font           = Enum.Font.Gotham,
                            TextSize       = 9,
                            TextXAlignment = Enum.TextXAlignment.Left,
                            TextWrapped    = true,
                            AutomaticSize  = Enum.AutomaticSize.Y,
                        })
                    end

                    -- ============================================================
                    -- TOOLTIP SUPPORT (#20) — floating label on hover via comp frame
                    -- ============================================================
                    if type(options) == "table" and options.Tooltip and comp and comp.GetFrame then
                        local parentFrame = comp:GetFrame()
                        if parentFrame then
                            -- Komponen tidak perlu bikin UI sendiri, cukup panggil sang Manager terpusat!
                            local enterConn = parentFrame.MouseEnter:Connect(function()
                                TooltipManager:Show(parentFrame, options.Tooltip)
                            end)
                            
                            local leaveConn = parentFrame.MouseLeave:Connect(function()
                                TooltipManager:Hide(parentFrame)
                            end)
                            
                            AddConnection(enterConn)
                            AddConnection(leaveConn)
                            
                            -- Kita hapus custom destroy override bawaan karena UI tooltip sudah diurus global!
                        end
                    end


                    -- ============================================================
                    -- FLAG SYSTEM (#9 & #10) — auto-register flag + auto sync on Set
                    -- ============================================================
                    if type(options) == "table" and options.Flag and comp then
                        local flagName = tostring(options.Flag)
                        -- Initialize flag to the component's default value
                        DX8.Flags[flagName] = comp:Get()
                        -- Wrap comp:Set to auto-sync DX8.Flags on every change
                        local _origSet = comp.Set
                        function comp:Set(val, ...)
                            _origSet(self, val, ...)
                            DX8.Flags[flagName] = self:Get()
                        end
                    end

                    return comp
                end
            end



            -- Component 1: AddLabel
            sectionObj.AddLabel = loadComponent("Label", function(options)
                local title = options.Title or options[1] or "Label"
                local label = UIFactory.TextLabel(contentFrame, {
                    Size             = UDim2.new(1, -4, 0, 16),
                    Text             = title,
                    TextColor3       = THEME.TextMuted,
                    Font             = Enum.Font.Gotham,
                    TextSize         = 10,
                    TextXAlignment   = Enum.TextXAlignment.Left,
                    TextWrapped      = true,
                })
                local comp = BaseComponent(label)
                function comp:Set(newText) label.Text = tostring(newText or "") end
                function comp:Get() return label.Text end
                return comp
            end)

            -- Component 2: AddStatCard
            sectionObj.AddStatCard = loadComponent("StatCard", function(options)
                local iconText     = options.Icon or "●"
                local labelText    = options.Title or options[1] or ""
                local defaultValue = options.Default or "0"
                local color        = options.Color or THEME.Accent

                local card = UIFactory.Frame(contentFrame, {
                    Size             = UDim2.new(0.31, 0, 0, 44),
                    BackgroundColor3 = THEME.BgPanelDark,
                })
                UIFactory.Corner(card, 6)
                local stroke = UIFactory.Stroke(card, color, 1, 0.6)

                local iconLbl = UIFactory.TextLabel(card, {
                    Size              = UDim2.new(1, 0, 0, 18),
                    Position          = UDim2.new(0, 0, 0, 4),
                    Text              = iconText,
                    TextColor3        = color,
                    Font              = Enum.Font.GothamBold,
                    TextSize          = 14,
                    TextXAlignment    = Enum.TextXAlignment.Center,
                })

                local valueLbl = UIFactory.TextLabel(card, {
                    Size             = UDim2.new(1, 0, 0, 14),
                    Position         = UDim2.new(0, 0, 0, 20),
                    Text             = tostring(defaultValue),
                    TextColor3       = THEME.TextPrimary,
                    Font             = Enum.Font.GothamBold,
                    TextSize         = 13,
                    TextXAlignment   = Enum.TextXAlignment.Center,
                })

                local captionLbl = UIFactory.TextLabel(card, {
                    Size           = UDim2.new(1, -4, 0, 10),
                    Position       = UDim2.new(0, 2, 1, -12),
                    Text           = labelText,
                    TextColor3     = THEME.TextDim,
                    Font           = Enum.Font.Gotham,
                    TextSize       = 9,
                    TextXAlignment = Enum.TextXAlignment.Center,
                    TextWrapped    = true,
                })

                local comp = BaseComponent(card)
                function comp:Set(val) valueLbl.Text = tostring(val) end
                function comp:Get() return valueLbl.Text end
                function comp:SetColor(c)
                    Tween(iconLbl, 0.2, {TextColor3 = c})
                    stroke.Color = c
                end
                return comp
            end)

            -- Component 3: AddLoveStats
            sectionObj.AddLoveStats = loadComponent("LoveStats", function()
                local container = UIFactory.Frame(contentFrame, {
                    Size = UDim2.new(1, 0, 0, 74),
                    BackgroundTransparency = 1,
                })
                local layout = UIFactory.ListLayout(container, {
                    Padding = UDim.new(0, 8),
                    HorizontalAlignment = Enum.HorizontalAlignment.Center,
                })

                local gridFrame = UIFactory.Frame(container, {
                    Size              = UDim2.new(1, 0, 0, 44),
                    BackgroundTransparency = 1,
                })

                local grid = UIFactory.New("UIGridLayout", {
                    CellSize               = UDim2.new(0.31, 0, 1, 0),
                    CellPadding            = UDim2.new(0.035, 0, 0, 0),
                    FillDirection          = Enum.FillDirection.Horizontal,
                    HorizontalAlignment    = Enum.HorizontalAlignment.Center,
                    VerticalAlignment      = Enum.VerticalAlignment.Center,
                    SortOrder              = Enum.SortOrder.LayoutOrder,
                }, gridFrame)

                local cardTotal = UIFactory.Frame(gridFrame, { BackgroundColor3 = THEME.BgPanelDark, LayoutOrder = 1 })
                UIFactory.Corner(cardTotal, 6)
                local strokeTotal = UIFactory.Stroke(cardTotal, THEME.Accent, 1, 0.5)
                local iconTotal = UIFactory.TextLabel(cardTotal, { Size = UDim2.new(1, 0, 0, 16), Position = UDim2.new(0, 0, 0, 4), Text = "♥", TextColor3 = THEME.Accent, Font = Enum.Font.GothamBold, TextSize = 13, TextXAlignment = Enum.TextXAlignment.Center })
                local valTotal = UIFactory.TextLabel(cardTotal, { Size = UDim2.new(1, 0, 0, 13), Position = UDim2.new(0, 0, 0, 19), Text = "0", TextColor3 = THEME.TextPrimary, Font = Enum.Font.GothamBold, TextSize = 13, TextXAlignment = Enum.TextXAlignment.Center })
                local capTotal = UIFactory.TextLabel(cardTotal, { Size = UDim2.new(1, -2, 0, 9), Position = UDim2.new(0, 1, 1, -11), Text = "Total", TextColor3 = THEME.TextDim, Font = Enum.Font.Gotham, TextSize = 9, TextXAlignment = Enum.TextXAlignment.Center })

                local cardOk = UIFactory.Frame(gridFrame, { BackgroundColor3 = THEME.BgPanelDark, LayoutOrder = 2 })
                UIFactory.Corner(cardOk, 6)
                local strokeOk = UIFactory.Stroke(cardOk, Color3.fromRGB(80, 220, 120), 1, 0.5)
                local iconOk = UIFactory.TextLabel(cardOk, { Size = UDim2.new(1, 0, 0, 16), Position = UDim2.new(0, 0, 0, 4), Text = "✓", TextColor3 = Color3.fromRGB(80, 220, 120), Font = Enum.Font.GothamBold, TextSize = 13, TextXAlignment = Enum.TextXAlignment.Center })
                local valOk = UIFactory.TextLabel(cardOk, { Size = UDim2.new(1, 0, 0, 13), Position = UDim2.new(0, 0, 0, 19), Text = "0", TextColor3 = THEME.TextPrimary, Font = Enum.Font.GothamBold, TextSize = 13, TextXAlignment = Enum.TextXAlignment.Center })
                local capOk = UIFactory.TextLabel(cardOk, { Size = UDim2.new(1, -2, 0, 9), Position = UDim2.new(0, 1, 1, -11), Text = "Sent", TextColor3 = THEME.TextDim, Font = Enum.Font.Gotham, TextSize = 9, TextXAlignment = Enum.TextXAlignment.Center })

                local cardFail = UIFactory.Frame(gridFrame, { BackgroundColor3 = THEME.BgPanelDark, LayoutOrder = 3 })
                UIFactory.Corner(cardFail, 6)
                local strokeFail = UIFactory.Stroke(cardFail, Color3.fromRGB(220, 90, 90), 1, 0.5)
                local iconFail = UIFactory.TextLabel(cardFail, { Size = UDim2.new(1, 0, 0, 16), Position = UDim2.new(0, 0, 0, 4), Text = "✗", TextColor3 = Color3.fromRGB(220, 90, 90), Font = Enum.Font.GothamBold, TextSize = 13, TextXAlignment = Enum.TextXAlignment.Center })
                local valFail = UIFactory.TextLabel(cardFail, { Size = UDim2.new(1, 0, 0, 13), Position = UDim2.new(0, 0, 0, 19), Text = "0", TextColor3 = THEME.TextPrimary, Font = Enum.Font.GothamBold, TextSize = 13, TextXAlignment = Enum.TextXAlignment.Center })
                local capFail = UIFactory.TextLabel(cardFail, { Size = UDim2.new(1, -2, 0, 9), Position = UDim2.new(0, 1, 1, -11), Text = "Failed", TextColor3 = THEME.TextDim, Font = Enum.Font.Gotham, TextSize = 9, TextXAlignment = Enum.TextXAlignment.Center })

                local statusBar = UIFactory.Frame(container, { Size = UDim2.new(1, 0, 0, 22), BackgroundColor3 = THEME.BgPanelDark })
                UIFactory.Corner(statusBar, 5)
                local statusLbl = UIFactory.TextLabel(statusBar, { Size = UDim2.new(1, -10, 1, 0), Position = UDim2.new(0, 8, 0, 0), Text = "● Idle", TextColor3 = THEME.TextDim, Font = Enum.Font.GothamBold, TextSize = 10, TextXAlignment = Enum.TextXAlignment.Left })

                local comp = BaseComponent(container)
                local _total, _sent, _failed = 0, 0, 0

                function comp:Reset()
                    _total, _sent, _failed = 0, 0, 0
                    valTotal.Text = "0"
                    valOk.Text    = "0"
                    valFail.Text  = "0"
                    statusLbl.Text      = "● Idle"
                    statusLbl.TextColor3 = THEME.TextDim
                end
                function comp:SetTotal(n) _total = n; valTotal.Text = tostring(n) end
                function comp:AddSent() _sent = _sent + 1; valOk.Text = tostring(_sent) end
                function comp:AddFailed() _failed = _failed + 1; valFail.Text = tostring(_failed) end
                function comp:SetStatus(text, state)
                    local colors = { idle = THEME.TextDim, running = THEME.Accent, done = Color3.fromRGB(80, 220, 120), error = Color3.fromRGB(220, 90, 90) }
                    local dots = { idle = "●", running = "◉", done = "✓", error = "✗" }
                    local s = state or "idle"
                    statusLbl.Text       = (dots[s] or "●") .. " " .. text
                    Tween(statusLbl, 0.2, {TextColor3 = colors[s] or THEME.TextDim})
                end
                return comp
            end)

            local ModalManager = {}

            function ModalManager:Show(data)
                -- Ambil Parent GUI yang aman dari library
                local parent = screenGui or localPlayer:WaitForChild("PlayerGui")
                if not parent then return end

                -- 1. Background Blur / Overlay
                local overlay = UIFactory.Frame(parent, {
                    Size = UDim2.new(1, 0, 1, 0),
                    BackgroundColor3 = Color3.fromRGB(0, 0, 0),
                    BackgroundTransparency = 1, -- Mulai dari transparan untuk animasi
                    ZIndex = 10
                })
                
                -- 2. Kotak Modal Utama
                local modalFrame = UIFactory.Frame(overlay, {
                    Size = UDim2.new(0, 260, 0, 120),
                    Position = UDim2.new(0.5, -130, 0.5, -60),
                    BackgroundColor3 = THEME.BgMain,
                    ClipsDescendants = true,
                    ZIndex = 10
                })
                UIFactory.Corner(modalFrame, 6)
                UIFactory.Stroke(modalFrame, THEME.Border, 1, 0.2)

                -- 3. Judul Modal
                local titleLbl = UIFactory.TextLabel(modalFrame, {
                    Size = UDim2.new(1, -20, 0, 25),
                    Position = UDim2.new(0, 10, 0, 8),
                    Text = data.Title or "Confirmation",
                    TextColor3 = THEME.Accent,
                    Font = Enum.Font.GothamBold,
                    TextSize = 12,
                    TextXAlignment = Enum.TextXAlignment.Center
                })

                -- 4. Pesan Konfirmasi (Are you sure?)
                local descLbl = UIFactory.TextLabel(modalFrame, {
                    Size = UDim2.new(1, -20, 0, 40),
                    Position = UDim2.new(0, 10, 0, 32),
                    Text = data.Description or "Are you sure?",
                    TextColor3 = THEME.TextPrimary,
                    Font = Enum.Font.Gotham,
                    TextSize = 10,
                    TextWrapped = true,
                    TextXAlignment = Enum.TextXAlignment.Center
                })

                -- 5. Tombol [Yes]
                local yesBtn = UIFactory.TextButton(modalFrame, {
                    Size = UDim2.new(0, 110, 0, 24),
                    Position = UDim2.new(0, 10, 1, -34),
                    BackgroundColor3 = Color3.fromRGB(220, 90, 90), -- Warna merah untuk aksi delete
                    Text = "Yes",
                    TextColor3 = Color3.fromRGB(255, 255, 255),
                    Font = Enum.Font.GothamBold,
                    TextSize = 11
                })
                UIFactory.Corner(yesBtn, 4)

                -- 6. Tombol [No]
                local noBtn = UIFactory.TextButton(modalFrame, {
                    Size = UDim2.new(0, 110, 0, 24),
                    Position = UDim2.new(1, -120, 1, -34),
                    BackgroundColor3 = THEME.BgPanelDark,
                    Text = "No",
                    TextColor3 = THEME.TextMuted,
                    Font = Enum.Font.GothamBold,
                    TextSize = 11
                })
                UIFactory.Corner(noBtn, 4)
                UIFactory.Stroke(noBtn, THEME.Border, 1, 0.4)

                -- Efek Animasi Fade-In saat muncul
                Tween(overlay, 0.2, { BackgroundTransparency = 0.5 })

                -- Logika Tombol Ditekan
                yesBtn.MouseButton1Click:Connect(function()
                    Tween(overlay, 0.15, { BackgroundTransparency = 1 })
                    task.wait(0.15)
                    overlay:Destroy()
                    if data.Callback then task.spawn(data.Callback) end
                end)

                noBtn.MouseButton1Click:Connect(function()
                    Tween(overlay, 0.15, { BackgroundTransparency = 1 })
                    task.wait(0.15)
                    overlay:Destroy()
                end)
            end

            -- Component 4: AddButton
            sectionObj.AddButton = loadComponent("Button", function(...)
                local rawArgs = {...}
                local pureArgs = {}

                for _, arg in ipairs(rawArgs) do
                    if type(arg) == "table" then
                        if arg == sectionObj or arg.AddButton then continue end
                    end
                    table.insert(pureArgs, arg)
                end

                local title, callback, askConfirm, confirmMsg
                local mainArg = pureArgs[1]

                if type(mainArg) == "table" then
                    title      = mainArg.Title or mainArg.title or mainArg[1] or "Button"
                    callback   = mainArg.Callback or mainArg.callback or mainArg[2]
                    askConfirm = mainArg.Confirm or mainArg.confirm or false
                    confirmMsg = mainArg.ConfirmMessage or mainArg.confirmMessage or "This action cannot be undone."
                else
                    title      = pureArgs[1] or "Button"
                    callback   = pureArgs[2]
                    askConfirm = pureArgs[3] or false
                    confirmMsg = pureArgs[4] or "This action cannot be undone."
                end

                askConfirm = (askConfirm == true)

                local colorBg       = THEME.BgPanelDark or Color3.fromRGB(30, 30, 30)
                local colorText     = THEME.TextMuted or Color3.fromRGB(150, 150, 150)
                local colorBorder   = THEME.Border or Color3.fromRGB(45, 45, 45)

                local btn = UIFactory.TextButton(contentFrame, {
                    Size             = UDim2.new(1, 0, 0, 24),
                    BackgroundColor3 = colorBg,
                    Text             = title,
                    TextColor3       = colorText,
                    Font             = Enum.Font.GothamBold,
                    TextSize         = 11,
                })
                UIFactory.Corner(btn, 5)
                local stroke = UIFactory.Stroke(btn, colorBorder, 1, 0.4)
                UIFactory.AddHoverButton(btn, stroke)

                btn.MouseButton1Click:Connect(function()
                    if not callback then return end

                    -- Jika askConfirm AKTIF, panggil ModalManager internal milik library
                    if askConfirm then
                        ModalManager:Show({
                            Title = title,
                            Description = confirmMsg,
                            Callback = callback
                        })
                        return
                    end
                    task.spawn(callback)
                end)

                local comp = BaseComponent(btn)
                return comp
            end)

            -- Component 5: AddToggle
            sectionObj.AddToggle = loadComponent("Toggle", function(options)
                local title    = options.Title or options[1] or "Toggle"
                local toggled  = options.Default ~= nil and options.Default or false
                local callback = options.Callback or options[2]
                local btn = UIFactory.TextButton(contentFrame, { Size = UDim2.new(1, 0, 0, 26), BackgroundColor3 = THEME.BgPanelDark })
                UIFactory.Corner(btn, 5)
                local toggleStroke = UIFactory.Stroke(btn, THEME.Border, 1, 0.4)
                local nameLbl = UIFactory.TextLabel(btn, { Size = UDim2.new(1, -50, 1, 0), Position = UDim2.new(0, 8, 0, 0), Text = title, TextColor3 = THEME.TextMuted, Font = Enum.Font.GothamBold, TextSize = 11, TextXAlignment = Enum.TextXAlignment.Left })
                local switch = UIFactory.Frame(btn, { Size = UDim2.new(0, 32, 0, 16), AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -6, 0.5, 0), BackgroundColor3 = toggled and THEME.AccentSoft or THEME.BgMain })
                UIFactory.Corner(switch, 8)
                local circle = UIFactory.Frame(switch, { Size = UDim2.new(0, 12, 0, 12), AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, toggled and 17 or 3, 0.5, 0), BackgroundColor3 = THEME.TextPrimary })
                UIFactory.Corner(circle, 6)
                local function updateVisuals()
                    AnimationManager:Animate(switch, { BackgroundColor3 = toggled and THEME.AccentSoft or THEME.BgMain }, "Toggle")
                    AnimationManager:Animate(circle, { Position = UDim2.new(0, toggled and 17 or 3, 0.5, 0) }, "Toggle")
                    AnimationManager:Animate(nameLbl, { TextColor3 = toggled and THEME.TextPrimary or THEME.TextMuted }, "Toggle")
                end              
                btn.MouseButton1Click:Connect(function()
                    toggled = not toggled
                    updateVisuals()
                    if callback then task.spawn(callback, toggled) end
                end)
                UIFactory.AddHoverBorder(btn, toggleStroke)
                updateVisuals()
                local comp = BaseComponent(btn)
                function comp:Set(state) toggled = state; updateVisuals() end
                function comp:Get() return toggled end
                return comp
            end)

            -- Component 6: AddSlider
            sectionObj.AddSlider = loadComponent("Slider", function(options)
                local title    = options.Title or options[1] or "Slider"
                local min      = options.Min or 0
                local max      = options.Max or 100
                local callback = options.Callback
                local currentVal = options.Default ~= nil and math.clamp(options.Default, min, max) or min
                local dragging = false
                local sliderFrame = UIFactory.Frame(contentFrame, { Size = UDim2.new(1, 0, 0, 36), BackgroundColor3 = THEME.BgPanelDark })
                UIFactory.Corner(sliderFrame, 5)
                local sStroke = UIFactory.Stroke(sliderFrame, THEME.Border, 1, 0.4)
                local titleLbl = UIFactory.TextLabel(sliderFrame, { Size = UDim2.new(1, -60, 0, 18), Position = UDim2.new(0, 8, 0, 2), Text = title, TextColor3 = THEME.TextMuted, Font = Enum.Font.GothamBold, TextSize = 10, TextXAlignment = Enum.TextXAlignment.Left })
                local valLbl = UIFactory.TextLabel(sliderFrame, { Size = UDim2.new(0, 50, 0, 18), Position = UDim2.new(1, -58, 0, 2), Text = tostring(currentVal), TextColor3 = THEME.Accent, Font = Enum.Font.GothamBold, TextSize = 10, TextXAlignment = Enum.TextXAlignment.Right })
                local track = UIFactory.TextButton(sliderFrame, { Size = UDim2.new(1, -16, 0, 4), Position = UDim2.new(0, 8, 0, 24), BackgroundColor3 = THEME.BgMain })
                UIFactory.Corner(track, 2)
                local fill = UIFactory.Frame(track, { Size = UDim2.new((currentVal - min) / (max - min), 0, 1, 0), BackgroundColor3 = THEME.AccentSoft })
                UIFactory.Corner(fill, 2)
                local knob = UIFactory.Frame(track, { Size = UDim2.new(0, 10, 0, 10), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new((currentVal - min) / (max - min), 0, 0.5, 0), BackgroundColor3 = THEME.TextPrimary })
                UIFactory.Corner(knob, 5)
                local function updateSlider(inputPos)
                    local percent = math.clamp((inputPos - track.AbsolutePosition.X) / track.AbsoluteSize.X, 0, 1)
                    currentVal = math.round(min + percent * (max - min))
                    valLbl.Text = tostring(currentVal)
                    fill.Size = UDim2.new(percent, 0, 1, 0)
                    knob.Position = UDim2.new(percent, 0, 0.5, 0)
                    if callback then task.spawn(callback, currentVal) end
                end
                track.InputBegan:Connect(function(input)
                    if InputManager.IsClick(input) then dragging = true; updateSlider(input.Position.X) end
                end)
                InputManager:OnChanged(function(input)
                    if dragging and InputManager.IsMove(input) then updateSlider(input.Position.X) end
                end)
                InputManager:OnEnded(function(input)
                    if InputManager.IsClick(input) then dragging = false end
                end)
                UIFactory.AddHoverBorder(sliderFrame, sStroke)
                local comp = BaseComponent(sliderFrame)
                function comp:Set(val)
                    currentVal = math.clamp(val, min, max); valLbl.Text = tostring(currentVal)
                    local percent = (currentVal - min) / (max - min)
                    fill.Size = UDim2.new(percent, 0, 1, 0); knob.Position = UDim2.new(percent, 0, 0.5, 0)
                    if callback then task.spawn(callback, currentVal) end
                end
                function comp:Get() return currentVal end
                return comp
            end)

            -- Component 7: AddTextBox
            sectionObj.AddTextBox = loadComponent("TextBox", function(options)
                local title       = options.Title or options[1] or "TextBox"
                local placeholder = options.Placeholder or "Enter text..."
                local defaultText = options.Default or ""
                local callback    = options.Callback or options[2]
                local boxFrame = UIFactory.Frame(contentFrame, { Size = UDim2.new(1, 0, 0, 36), BackgroundColor3 = THEME.BgPanelDark })
                UIFactory.Corner(boxFrame, 5)
                local bStroke = UIFactory.Stroke(boxFrame, THEME.Border, 1, 0.4)
                UIFactory.TextLabel(boxFrame, { Size = UDim2.new(1, -16, 0, 16), Position = UDim2.new(0, 8, 0, 2), Text = title, TextColor3 = THEME.TextMuted, Font = Enum.Font.GothamBold, TextSize = 10, TextXAlignment = Enum.TextXAlignment.Left })
                local inputBg = UIFactory.Frame(boxFrame, { Size = UDim2.new(1, -16, 0, 14), Position = UDim2.new(0, 8, 0, 18), BackgroundColor3 = THEME.BgMain })
                UIFactory.Corner(inputBg, 3)
                local textBox = UIFactory.TextBox(inputBg, { Size = UDim2.new(1, -8, 1, 0), Position = UDim2.new(0, 4, 0, 0), PlaceholderText = placeholder, Text = tostring(defaultText), TextColor3 = THEME.TextPrimary, PlaceholderColor3 = THEME.TextDim, Font = Enum.Font.Gotham, TextSize = 9, TextXAlignment = Enum.TextXAlignment.Left })
                textBox.FocusLost:Connect(function(enterPressed) if callback then task.spawn(callback, textBox.Text, enterPressed) end end)
                UIFactory.AddHoverBorder(boxFrame, bStroke)
                local comp = BaseComponent(boxFrame)
                function comp:Set(text) textBox.Text = tostring(text or "") end
                function comp:Get() return textBox.Text end
                return comp
            end)

-- Component 8: AddDropdown (Flexible Multi-Layout Fallback)
            sectionObj.AddDropdown = loadComponent("Dropdown", function(options)
                local dropName   = options.Title or options[1] or "Dropdown"
                local itemsList  = options.List or options[2] or {}
                local callback   = options.Callback
                local currentSelection = options.Default or itemsList[1] or "None"
                local dropdownOpen = false

                -- Mengatur susunan tombol fleksibel (Single, Double, Triple)
                local buttonsData = options.Buttons or {}
                if options.Button then 
                    table.insert(buttonsData, options.Button)
                end

                local numButtons = #buttonsData
                if numButtons > 2 then numButtons = 2 end

                -- Kalkulasi ukuran dinamis area klik dropdown
                local btnWidth = 44
                local btnPadding = 4
                local totalButtonsWidth = (numButtons * btnWidth) + (numButtons > 0 and (numButtons * btnPadding) + 4 or 0)

                -- Base Wrapper Frame
                local wrap = UIFactory.Frame(contentFrame, {
                    Size             = UDim2.new(1, 0, 0, 24),
                    BackgroundColor3 = THEME.BgPanelDark,
                    ClipsDescendants = true,
                })
                UIFactory.Corner(wrap, 4)
                local wStroke = UIFactory.Stroke(wrap, THEME.Border, 1, 0.4)

                -- Main Dropdown Click Area
                local dropBtnWidth = UDim2.new(1, -totalButtonsWidth, 0, 24)
                local dropBtn = UIFactory.TextButton(wrap, {
                    Size                 = dropBtnWidth,
                    BackgroundTransparency = 1,
                })

                local lbl = UIFactory.TextLabel(dropBtn, {
                    Size           = UDim2.new(1, -24, 1, 0),
                    Position       = UDim2.new(0, 8, 0, 0),
                    Text           = dropName .. ": " .. tostring(currentSelection),
                    TextColor3     = THEME.TextMuted,
                    Font           = Enum.Font.GothamBold,
                    TextSize       = 10,
                    TextXAlignment = Enum.TextXAlignment.Left,
                })

                local arrowDrop = UIFactory.TextLabel(dropBtn, {
                    Size           = UDim2.new(0, 16, 1, 0),
                    Position       = UDim2.new(1, -18, 0, 0),
                    Text           = "▼",
                    TextColor3     = THEME.TextMuted,
                    Font           = Enum.Font.GothamBold,
                    TextSize       = 9,
                })

                -- Render Tombol Aksi secara Dinamis (Samping Kanan)
                for i = 1, numButtons do
                    local bData = buttonsData[i]
                    local bText = bData.Text or "Exec"
                    local bCallback = bData.Callback
                    local xOffset = -6 - ((numButtons - i) * (btnWidth + btnPadding))

                    local actionBtn = UIFactory.TextButton(wrap, {
                        Size             = UDim2.new(0, btnWidth, 0, 18),
                        Position         = UDim2.new(1, xOffset - btnWidth, 0, 3), 
                        BackgroundColor3 = THEME.AccentSoft,
                        Text             = bText,
                        TextColor3       = THEME.TextPrimary,
                        Font             = Enum.Font.GothamBold,
                        TextSize         = 9,
                    })
                    UIFactory.Corner(actionBtn, 3)
                    local actStroke = UIFactory.Stroke(actionBtn, THEME.Accent, 1, 0.6)

                    actionBtn.MouseButton1Click:Connect(function()
                        if bCallback then task.spawn(bCallback, currentSelection) end
                    end)
                    UIFactory.AddHoverBorder(actionBtn, actStroke)
                end

                -- Area List & Search Box ketika Dropdown Terbuka
                local searchBoxBg = UIFactory.Frame(wrap, {
                    Size             = UDim2.new(1, -12, 0, 16),
                    Position         = UDim2.new(0, 6, 0, 28),
                    BackgroundColor3 = THEME.BgMain,
                    Visible          = false,
                })
                UIFactory.Corner(searchBoxBg, 3)

                local searchBox = UIFactory.TextBox(searchBoxBg, {
                    Size              = UDim2.new(1, -8, 1, 0),
                    Position          = UDim2.new(0, 4, 0, 0),
                    PlaceholderText   = "Search...",
                    TextColor3        = THEME.TextPrimary,
                    PlaceholderColor3 = THEME.TextDim,
                    Font              = Enum.Font.Gotham,
                    TextSize          = 9,
                    TextXAlignment    = Enum.TextXAlignment.Left,
                })

                local containerList = UIFactory.ScrollFrame(wrap, {
                    Size                 = UDim2.new(1, -12, 0, 84),
                    Position             = UDim2.new(0, 6, 0, 48),
                    ScrollBarThickness   = 2,
                    ScrollBarImageColor3 = THEME.AccentSoft,
                    Visible              = false,
                })

                UIFactory.New("UIListLayout", {
                    Padding   = UDim.new(0, 2),
                    SortOrder = Enum.SortOrder.LayoutOrder,
                }, containerList)

                local function updateDropdownSize()
                    local targetHeight = dropdownOpen and 136 or 24
                    Tween(wrap, 0.18, { Size = UDim2.new(1, 0, 0, targetHeight) })
                end

                local function toggleDropdown(forceState)
                    dropdownOpen = (forceState ~= nil) and forceState or not dropdownOpen
                    arrowDrop.Text = dropdownOpen and "▲" or "▼"
                    searchBoxBg.Visible = dropdownOpen
                    containerList.Visible = dropdownOpen
                    updateDropdownSize()
                end

                dropBtn.MouseButton1Click:Connect(function() toggleDropdown() end)

                local function renderItems()
                    for _, child in ipairs(containerList:GetChildren()) do
                        if child:IsA("TextButton") then child:Destroy() end
                    end
                    for _, val in ipairs(itemsList) do
                        local itemBtn = UIFactory.TextButton(containerList, {
                            Size             = UDim2.new(1, 0, 0, 18),
                            BackgroundColor3 = THEME.BgMain,
                            Text             = tostring(val),
                            TextColor3       = (val == currentSelection) and THEME.Accent or THEME.TextMuted,
                            Font             = Enum.Font.Gotham,
                            TextSize         = 9,
                        })
                        UIFactory.Corner(itemBtn, 3)
                        itemBtn.MouseButton1Click:Connect(function()
                            currentSelection = val
                            lbl.Text = dropName .. ": " .. tostring(currentSelection)
                            toggleDropdown(false)
                            renderItems()
                            if callback then task.spawn(callback, currentSelection) end
                        end)
                    end
                end

                searchBox:GetPropertyChangedSignal("Text"):Connect(function()
                    local query = string.lower(searchBox.Text)
                    for _, child in ipairs(containerList:GetChildren()) do
                        if child:IsA("TextButton") then
                            child.Visible = (query == "" or string.find(string.lower(child.Text), query)) and true or false
                        end
                    end
                end)

                renderItems()
                UIFactory.AddHoverBorder(dropBtn, wStroke)

                local comp = BaseComponent(wrap)
                function comp:Set(val)
                    currentSelection = val
                    lbl.Text = dropName .. ": " .. tostring(currentSelection)
                end
                function comp:Get() return currentSelection end
                function comp:Refresh(newList)
                    itemsList = newList or {}
                    currentSelection = itemsList[1] or "None"
                    lbl.Text = dropName .. ": " .. tostring(currentSelection)
                    searchBox.Text = ""
                    renderItems()
                end
                return comp
            end)

            -- Component 9: AddKeybind (#4 — Keybind Rewrite, user-facing picker)
            sectionObj.AddKeybind = loadComponent("Keybind", function(options)
                local title           = options.Title or options[1] or "Keybind"
                local defaultKey      = options.Default or options[2] or Enum.KeyCode.Unknown
                local callback        = options.Callback or options[3]
                local ignoreProcessed = (options.IgnoreProcessed ~= nil) and options.IgnoreProcessed or false

                local currentKey = defaultKey
                local listening  = false
                local listenHandlerId = nil

                local function keyText(k)
                    return (k and k ~= Enum.KeyCode.Unknown) and k.Name or "None"
                end

                local kbFrame = UIFactory.Frame(contentFrame, { Size = UDim2.new(1, 0, 0, 30), BackgroundColor3 = THEME.BgPanelDark })
                UIFactory.Corner(kbFrame, 5)
                local kStroke = UIFactory.Stroke(kbFrame, THEME.Border, 1, 0.4)
                UIFactory.TextLabel(kbFrame, { Size = UDim2.new(1, -84, 1, 0), Position = UDim2.new(0, 8, 0, 0), Text = title, TextColor3 = THEME.TextMuted, Font = Enum.Font.GothamBold, TextSize = 11, TextXAlignment = Enum.TextXAlignment.Left })
                local keyBtn = UIFactory.TextButton(kbFrame, { Size = UDim2.new(0, 70, 0, 20), AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(1, -76, 0.5, 0), BackgroundColor3 = THEME.BgMain, Text = keyText(currentKey), TextColor3 = THEME.Accent, Font = Enum.Font.GothamBold, TextSize = 10 })
                UIFactory.Corner(keyBtn, 4)
                local keyBtnStroke = UIFactory.Stroke(keyBtn, THEME.Border, 1, 0.4)

                -- Actual dispatch lives in InputManager, same shared UIS connection as every other keybind (#5)
                local bindId = InputManager:BindKey(currentKey, function(input)
                    if listening then return end
                    if callback then task.spawn(callback, currentKey, input) end
                end, ignoreProcessed)

                local function stopListening()
                    listening = false
                    Tween(keyBtn, 0.15, { BackgroundColor3 = THEME.BgMain })
                    Tween(keyBtnStroke, 0.15, { Color = THEME.Border })
                    if listenHandlerId then InputManager:Off(listenHandlerId); listenHandlerId = nil end
                end

                local function startListening()
                    if listening then return end
                    listening = true
                    keyBtn.Text = "..."
                    Tween(keyBtn, 0.15, { BackgroundColor3 = THEME.Accent })
                    Tween(keyBtnStroke, 0.15, { Color = THEME.Accent })
                    listenHandlerId = InputManager:OnBegan(function(input)
                        if input.UserInputType ~= Enum.UserInputType.Keyboard then return end
                        if input.KeyCode == Enum.KeyCode.Escape then
                            keyBtn.Text = keyText(currentKey)
                            stopListening()
                            return
                        end
                        currentKey = input.KeyCode
                        InputManager:SetKey(bindId, currentKey)
                        keyBtn.Text = keyText(currentKey)
                        stopListening()
                    end)
                end

                keyBtn.MouseButton1Click:Connect(startListening)
                UIFactory.AddHoverBorder(kbFrame, kStroke)

                local comp = BaseComponent(kbFrame)
                function comp:Set(key)
                    currentKey = key or Enum.KeyCode.Unknown
                    InputManager:SetKey(bindId, currentKey)
                    keyBtn.Text = keyText(currentKey)
                end
                function comp:Get() return currentKey end
                function comp:SetActive(active) InputManager:SetKeyActive(bindId, active) end
                return comp
            end)

            -- Component 10: AddProgressBar
            sectionObj.AddProgressBar = loadComponent("ProgressBar", function(options)
                -- Delegate to the modular ProgressBar.lua component
                local mod = loadfile and loadfile("DX8Library/ProgressBar.lua")
                if mod then
                    local factory = mod()
                    if factory then
                        return factory(sectionObj, contentFrame, THEME, Tween, BaseComponent, UIFactory, AddConnection)(options)
                    end
                end

                -- ── Inline fallback (used inside Roblox executor context) ──────────
                local title      = options.Title   or options[1] or "Progress"
                local initPct    = math.clamp(options.Default or 0, 0, 100)
                local initStatus = options.Status  or tostring(initPct) .. "%"
                local fillColor  = options.Color   or THEME.Accent
                local showGlow   = options.Glow    ~= false
                local height     = options.Height  or 46

                local _enabled = true
                local _current = initPct

                -- Outer Card
                local container = UIFactory.Frame(contentFrame, {
                    Size             = UDim2.new(1, 0, 0, height),
                    BackgroundColor3 = THEME.BgPanelDark,
                    ClipsDescendants = true,
                })
                UIFactory.Corner(container, 6)
                local borderStroke = UIFactory.Stroke(container, THEME.Border, 1, 0.4)

                -- Header Row
                local headerRow = UIFactory.Frame(container, {
                    Size     = UDim2.new(1, 0, 0, 18),
                    Position = UDim2.new(0, 0, 0, 7),
                    BackgroundTransparency = 1,
                })

                -- Left accent dot
                local accentDot = UIFactory.Frame(headerRow, {
                    Size        = UDim2.new(0, 3, 0, 10),
                    Position    = UDim2.new(0, 8, 0.5, 0),
                    AnchorPoint = Vector2.new(0, 0.5),
                    BackgroundColor3 = fillColor,
                })
                UIFactory.Corner(accentDot, 2)

                -- Title label
                local titleLbl = UIFactory.TextLabel(headerRow, {
                    Size           = UDim2.new(0.6, -20, 1, 0),
                    Position       = UDim2.new(0, 18, 0, 0),
                    Text           = title,
                    TextColor3     = THEME.TextMuted,
                    Font           = Enum.Font.GothamBold,
                    TextSize       = 10,
                    TextXAlignment = Enum.TextXAlignment.Left,
                })

                -- Status badge (right-side pill)
                local badgeBg = UIFactory.Frame(headerRow, {
                    Size        = UDim2.new(0, 54, 0, 14),
                    AnchorPoint = Vector2.new(1, 0.5),
                    Position    = UDim2.new(1, -8, 0.5, 0),
                    BackgroundColor3 = THEME.BgMain,
                })
                UIFactory.Corner(badgeBg, 4)
                local badgeStroke = UIFactory.Stroke(badgeBg, fillColor, 1, 0.55)

                local statusLbl = UIFactory.TextLabel(badgeBg, {
                    Size           = UDim2.new(1, -4, 1, 0),
                    Position       = UDim2.new(0, 2, 0, 0),
                    Text           = initStatus,
                    TextColor3     = fillColor,
                    Font           = Enum.Font.GothamBold,
                    TextSize       = 9,
                    TextXAlignment = Enum.TextXAlignment.Center,
                })

                -- Track + Fill
                local trackH = 6
                local trackY = height - 12
                local track = UIFactory.Frame(container, {
                    Size     = UDim2.new(1, -16, 0, trackH),
                    Position = UDim2.new(0, 8, 0, trackY),
                    BackgroundColor3 = THEME.BgMain,
                })
                UIFactory.Corner(track, trackH / 2)

                local fillBar = UIFactory.Frame(track, {
                    Size             = UDim2.new(math.clamp(initPct / 100, 0, 1), 0, 1, 0),
                    BackgroundColor3 = fillColor,
                })
                UIFactory.Corner(fillBar, trackH / 2)

                -- Shimmer gradient on fill
                UIFactory.New("UIGradient", {
                    Color = ColorSequence.new({
                        ColorSequenceKeypoint.new(0, Color3.new(1, 1, 1)),
                        ColorSequenceKeypoint.new(0.5, Color3.new(1, 1, 1)),
                        ColorSequenceKeypoint.new(1, Color3.new(0.72, 0.72, 0.72)),
                    }),
                    Transparency = NumberSequence.new({
                        NumberSequenceKeypoint.new(0, 0.25),
                        NumberSequenceKeypoint.new(1, 0),
                    }),
                }, fillBar)

                -- Glow tip — sibling of fillBar inside track, never clipped by fill width
                local glowTip
                if showGlow then
                    local initRatio = math.clamp(initPct / 100, 0, 1)
                    glowTip = UIFactory.Frame(track, {
                        Size                   = UDim2.new(0, trackH * 2, 0, trackH * 2),
                        AnchorPoint            = Vector2.new(0.5, 0.5),
                        Position               = UDim2.new(initRatio, 0, 0.5, 0),
                        BackgroundColor3       = fillColor,
                        BackgroundTransparency = initPct <= 0 and 1 or 0,
                        ZIndex                 = 3,
                    })
                    UIFactory.Corner(glowTip, trackH)
                    UIFactory.Stroke(glowTip, fillColor, 3, 0.3)
                end

                -- Hover
                AddConnection(container.MouseEnter:Connect(function()
                    if not _enabled then return end
                    Tween(container,    0.2, { BackgroundColor3 = THEME.BgPanel })
                    Tween(borderStroke, 0.2, { Transparency = 0.1 })
                end))
                AddConnection(container.MouseLeave:Connect(function()
                    Tween(container,    0.2, { BackgroundColor3 = THEME.BgPanelDark })
                    Tween(borderStroke, 0.2, { Transparency = 0.4 })
                end))

                -- Theme registration
                local TM = shared.DX8_Theme
                if TM then
                    TM:Register(container,    { BackgroundColor3 = "BgPanelDark" })
                    TM:Register(borderStroke, { Color = "Border" })
                    TM:Register(titleLbl,     { TextColor3 = "TextMuted" })
                    TM:Register(badgeBg,      { BackgroundColor3 = "BgMain" })
                    TM:Register(track,        { BackgroundColor3 = "BgMain" })
                end

                local comp = BaseComponent(container)

                -- Internal animate helper
                local function _animateFill(pct, statusText)
                    if not _enabled then return end
                    local ratio = math.clamp(pct / 100, 0, 1)
                    Tween(fillBar, 0.38, { Size = UDim2.new(ratio, 0, 1, 0) })
                    statusLbl.Text = statusText or (tostring(math.floor(pct)) .. "%")
                    Tween(statusLbl, 0.07, { TextSize = 11 })
                    task.delay(0.07, function() Tween(statusLbl, 0.12, { TextSize = 9 }) end)
                    if glowTip then
                        Tween(glowTip, 0.38, { Position = UDim2.new(ratio, 0, 0.5, 0) })
                        Tween(glowTip, 0.2, { BackgroundTransparency = ratio < 0.01 and 1 or 0 })
                    end
                end

                -- API
                function comp:SetPercent(pct, statusText)
                    _current = math.clamp(pct, 0, 100)
                    _animateFill(_current, statusText)
                end
                function comp:Set(pct, statusText) self:SetPercent(pct, statusText) end
                function comp:SetStatus(text) statusLbl.Text = tostring(text or "") end
                function comp:SetTitle(text)  titleLbl.Text  = tostring(text or "") end
                function comp:SetColor(c)
                    fillColor = c
                    Tween(fillBar,     0.22, { BackgroundColor3 = c })
                    Tween(accentDot,   0.22, { BackgroundColor3 = c })
                    Tween(statusLbl,   0.22, { TextColor3       = c })
                    Tween(badgeStroke, 0.22, { Color            = c })
                    if glowTip then
                        Tween(glowTip, 0.22, { BackgroundColor3 = c })
                        local gs = glowTip:FindFirstChildOfClass("UIStroke")
                        if gs then Tween(gs, 0.22, { Color = c }) end
                    end
                end
                function comp:Get() return _current end
                function comp:Reset()
                    _current = 0
                    Tween(fillBar, 0.3, { Size = UDim2.new(0, 0, 1, 0) })
                    statusLbl.Text = "0%"
                    if glowTip then Tween(glowTip, 0.2, { BackgroundTransparency = 1 }) end
                end
                local _baseSetEnabled = comp.SetEnabled
                function comp:SetEnabled(enabled)
                    _enabled = enabled
                    Tween(container,  0.2, { BackgroundTransparency = enabled and 0 or 0.45 })
                    Tween(titleLbl,   0.2, { TextTransparency = enabled and 0 or 0.6 })
                    Tween(statusLbl,  0.2, { TextTransparency = enabled and 0 or 0.6 })
                    Tween(fillBar,    0.2, { BackgroundTransparency = enabled and 0 or 0.6 })
                    _baseSetEnabled(self, enabled)
                end

                return comp
            end)

            -- ============================================================
            -- SECTION VISIBILITY API (#16 — Hide Section, #3 — Consistent API)
            -- ============================================================
            function sectionObj:SetVisible(visible)
                sectionFrame.Visible = visible
            end
            function sectionObj:Hide() sectionFrame.Visible = false end
            function sectionObj:Show() sectionFrame.Visible = true  end
            function sectionObj:IsVisible() return sectionFrame.Visible end

            -- ============================================================
            -- DESCRIPTION SUPPORT (#19 — Description Support on Section)
            -- ============================================================
            function sectionObj:AddDescription(text)
                local descLbl = UIFactory.TextLabel(contentFrame, {
                    Size           = UDim2.new(1, -4, 0, 0),
                    Text           = text or "",
                    TextColor3     = THEME.TextDim,
                    Font           = Enum.Font.Gotham,
                    TextSize       = 9,
                    TextXAlignment = Enum.TextXAlignment.Left,
                    TextWrapped    = true,
                    AutomaticSize  = Enum.AutomaticSize.Y,
                })
                local comp = BaseComponent(descLbl)
                function comp:Set(newText) descLbl.Text = tostring(newText or "") end
                function comp:Get() return descLbl.Text end
                return comp
            end

            -- ============================================================
            -- PLUGIN SYSTEM (#38) — wire registered plugins into this section
            -- ============================================================
            for pluginName, pluginInitFn in pairs(DX8._pluginComponents) do
                local methodName = "Add" .. pluginName
                if not sectionObj[methodName] then
                    sectionObj[methodName] = loadComponent(pluginName, function(opts)
                        local fn = pluginInitFn(sectionObj, contentFrame, THEME, Tween, BaseComponent, UIFactory, AddConnection)
                        return fn and fn(opts) or BaseComponent(Instance.new("Frame"))
                    end)
                end
            end

            return sectionObj
        end

        -- Allow caller to fully remove this tab (button + content) from the window
        function tabObj:Destroy()
            -- Remove from tracked lists so other tabs still work correctly
            for idx, c in ipairs(tabList) do
                if c == container then table.remove(tabList, idx); break end
            end
            for idx, b in ipairs(tabBtnList) do
                if b == tabBtn then table.remove(tabBtnList, idx); break end
            end
            pcall(function() container:Destroy() end)
            pcall(function() tabBtn:Destroy() end)
            -- If the first remaining tab exists, select it automatically
            if tabList[1] and tabBtnList[1] then
                tabBtnList[1].MouseButton1Click:Fire()
            end
        end

        return tabObj
    end

    -- ============================================================
    -- WINDOW MANAGER (#13/#14) — register & manage this window
    -- ============================================================
    local windowName = titleText
    windowObj.Name = windowName
    windowObj._frame = mainFrame

    --- Close (destroy) this window and remove from registry.
    function windowObj:Close()
        if mainFrame and mainFrame.Parent then
            mainFrame:Destroy()
        end
        DX8.Windows[windowName] = nil
    end

    --- Show the window frame.
    function windowObj:Show()
        mainFrame.Visible = true
        miniIcon.Visible = false
    end

    --- Hide the window frame.
    function windowObj:Hide()
        mainFrame.Visible = false
        miniIcon.Visible = false
    end

    --- Get the underlying Roblox Frame.
    function windowObj:GetFrame()
        return mainFrame
    end

    --- Save current window position to config (#14 — Window State).
    function windowObj:SaveState()
        local pos = mainFrame.Position
        ConfigManager:Save("_window_" .. windowName, {
            xScale     = pos.X.Scale,
            xOffset    = pos.X.Offset,
            yScale     = pos.Y.Scale,
            yOffset    = pos.Y.Offset,
            minimized  = isMinimized,
        })
    end

    --- Restore window position/minimize state from config (#14).
    function windowObj:LoadState()
        local data = ConfigManager:Load("_window_" .. windowName)
        if data.xScale then
            mainFrame.Position = UDim2.new(data.xScale, data.xOffset, data.yScale, data.yOffset)
        elseif data.x then
            -- Fallback support for older config format
            mainFrame.Position = UDim2.new(0, data.x, 0, data.y or 0)
        end
        if data.minimized then
            -- Default to maximized on startup so the user knows the loader executed successfully.
            isMinimized = false
            mainFrame.Visible = true
            miniIcon.Visible = false
        end
    end

    -- Auto-save position on drag-end
    local _dragSaveConn
    _dragSaveConn = game:GetService("UserInputService").InputEnded:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 then
            pcall(function() windowObj:SaveState() end)
        end
    end)
    AddConnection(_dragSaveConn)

    --- Dynamically scale the UI (e.g. 0.7x to 1.3x)
    function windowObj:SetScale(scaleValue)
        if typeof(scaleValue) == "number" then
            uiScale.Scale = math.clamp(scaleValue, 0.6, 1.4)
        end
    end

    -- Register in global registry
    DX8.Windows[windowName] = windowObj

    return windowObj
end

-- ============================================================
-- GLOBAL EXPORTS
-- ============================================================
shared.DX8_Cleanup = Unload
-- ============================================================
-- GLOBAL EVENT SYSTEM (#35) — pub/sub: on/off/once/emit
-- ============================================================
local _eventListeners = {}

--- Subscribe to an event. Returns a handle for removal.
function DX8.on(event, fn)
    event = tostring(event)
    if not _eventListeners[event] then _eventListeners[event] = {} end
    local handle = { event = event, fn = fn }
    table.insert(_eventListeners[event], handle)
    return handle
end

--- Unsubscribe a handle returned by DX8.on() or DX8.once().
function DX8.off(handle)
    if not handle or not handle.event then return end
    local list = _eventListeners[handle.event]
    if not list then return end
    for i, h in ipairs(list) do
        if h == handle then table.remove(list, i); break end
    end
end

--- Subscribe once — auto-removes after first fire.
function DX8.once(event, fn)
    local handle
    handle = DX8.on(event, function(...)
        DX8.off(handle)
        fn(...)
    end)
    return handle
end

--- Fire an event, passing args to all listeners.
function DX8.emit(event, ...)
    event = tostring(event)
    local list = _eventListeners[event]
    if not list then return end
    for _, h in ipairs(list) do
        task.spawn(h.fn, ...)
    end
end

-- Wire built-in events into existing systems
local _origSetTheme = ThemeManager.SetTheme
function ThemeManager:SetTheme(name, custom)
    _origSetTheme(self, name, custom)
    DX8.emit("ThemeChanged", name)
end

local _origConfigLoad = ConfigManager.Load
function ConfigManager:Load(name)
    local data = _origConfigLoad(self, name)
    DX8.emit("ConfigLoaded", name, data)
    return data
end

local _origConfigSave = ConfigManager.Save
function ConfigManager:Save(name, data)
    local ok = _origConfigSave(self, name, data)
    DX8.emit("ConfigSaved", name, data)
    return ok
end

-- ============================================================
-- PLUGIN SYSTEM (#38) — register custom components library-wide
-- ============================================================
local _pluginComponents = {}

--- Register a new component plugin.
-- name: the string key used as AddName on sectionObj (e.g. "ColorPicker" → section:AddColorPicker)
-- initFn: same signature as a component file's return value:
--   function(sectionObj, contentFrame, THEME, Tween, BaseComponent, UIFactory, AddConnection)
--       return function(options) ... return comp end
--   end
function DX8.RegisterComponent(name, initFn)
    _pluginComponents[tostring(name)] = initFn
    DX8.emit("ComponentRegistered", name)
end

--- Expose the plugin registry for inspection.
function DX8.GetComponents()
    local list = {}
    for name in pairs(_pluginComponents) do table.insert(list, name) end
    return list
end

-- Internal accessor used by sectionObj creation (called inside CreateWindow scope)
DX8._pluginComponents = _pluginComponents


-- Expose sub-managers on the DX8 object for external use
DX8.Theme   = ThemeManager     -- DX8.Theme:SetTheme("Neon"), DX8.Theme:Get("Accent")
DX8.Animate = AnimationManager -- DX8.Animate:Fast(obj, props)
DX8.Utility = UtilityManager   -- DX8.Utility.Ripple(frame, color, inputPos)
DX8.Config  = ConfigManager    -- DX8.Config:Save/Load/Delete/List/SaveFlags/LoadFlags
DX8.Windows = DX8.Windows or {}-- Window registry — DX8.Windows["WindowName"]:Close/Show/Hide/SaveState

-- ============================================================
-- VERSION SYSTEM (#37)
-- ============================================================
DX8.Version = "0.2.0"

-- ============================================================
-- FLAG HELPERS (#1/#9) — clean read API for the flag registry
-- ============================================================
--- Read a single flag value. Returns nil if flag doesn't exist.
function DX8.GetFlag(name)
    return DX8.Flags[tostring(name)]
end

--- Read all flags as a shallow copy (safe to iterate without mutating registry)
function DX8.GetFlags()
    local copy = {}
    for k, v in pairs(DX8.Flags) do copy[k] = v end
    return copy
end

--- Set a flag value directly (bypasses comp:Set but updates registry)
function DX8.SetFlag(name, value)
    DX8.Flags[tostring(name)] = value
end

-- ============================================================
-- NATIVE DX8 CONFIRMATION & PROMPT DIALOG ENGINE (#39 & #40)
-- CanvasGroup Unified Fade-In/Out & Refined DX8 Dark Palette Integration
-- Presets: "Danger" / "Delete", "Warning", "Success", "Info", "Question"
-- Flexible Call Signatures:
--   DX8:ShowConfirm("Title", "Message", onConfirm)
--   DX8:ShowConfirm("Message", onConfirm)
--   DX8:ShowConfirm({ Title="...", Message="...", Type="Danger", ... })
-- ============================================================
function DX8:ShowCustomConfirm(arg1, arg2, arg3)
    local options = {}
    local onConfirmCallback = nil

    if type(arg1) == "table" then
        options = arg1
        onConfirmCallback = options.Callback or options.OnConfirm or options.onConfirmCallback
    elseif type(arg1) == "string" and type(arg2) == "string" then
        options.Title = arg1
        options.Message = arg2
        if type(arg3) == "function" then onConfirmCallback = arg3 end
        if type(arg3) == "table" then
            for k, v in pairs(arg3) do options[k] = v end
            onConfirmCallback = options.Callback or options.OnConfirm or onConfirmCallback
        end
    elseif type(arg1) == "string" and type(arg2) == "function" then
        options.Message = arg1
        onConfirmCallback = arg2
        if type(arg3) == "table" then
            for k, v in pairs(arg3) do options[k] = v end
        end
    elseif type(arg1) == "string" then
        options.Message = arg1
        if type(arg2) == "table" then options = arg2 end
    end

    local titleText   = options.Title or "Konfirmasi"
    local messageText = options.Message or options.Description or "Apakah kamu yakin ingin melanjutkan?"
    local dialogType  = options.Type or options.Preset or "Question"
    local yesText     = options.YesText or options.ConfirmText or "Ya, Lanjutkan"
    local noText      = options.NoText or options.CancelText or "Batal"
    local onCancel    = options.OnCancel or options.onCancelCallback
    local singleBtn   = options.SingleButton or false

    local THEME = ThemeManager

    -- Preset Color Accents
    local presetColors = {
        Danger  = { Accent = Color3.fromRGB(230, 70, 70),  TextOn = Color3.fromRGB(255, 255, 255) },
        Delete  = { Accent = Color3.fromRGB(230, 70, 70),  TextOn = Color3.fromRGB(255, 255, 255) },
        Warning = { Accent = Color3.fromRGB(245, 165, 35), TextOn = Color3.fromRGB(25, 20, 10) },
        Success = { Accent = Color3.fromRGB(45, 200, 115), TextOn = Color3.fromRGB(10, 30, 15) },
    }
    local presetData = presetColors[dialogType]

    local accentColor = presetData and presetData.Accent or THEME:Get("Accent")
    local textOnAccent= presetData and presetData.TextOn or THEME:Get("TextOnAccent")

    local parentUI = getSafeGuiParent()
    if not parentUI then parentUI = game:GetService("CoreGui") end

    local confirmGui = Instance.new("ScreenGui")
    confirmGui.Name = "DX8_ConfirmWindow"
    confirmGui.ResetOnSpawn = false
    confirmGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
    confirmGui.DisplayOrder = 999999
    confirmGui.IgnoreGuiInset = true
    confirmGui.Parent = parentUI

    -- Dark Overlay (Full Screen 100% Inset Cover)
    local bgOverlay = Instance.new("TextButton")
    bgOverlay.Name = "Overlay"
    bgOverlay.Size = UDim2.new(1, 0, 1, 0)
    bgOverlay.BackgroundColor3 = Color3.fromRGB(0, 0, 0)
    bgOverlay.BackgroundTransparency = 1
    bgOverlay.AutoButtonColor = false
    bgOverlay.Text = ""
    bgOverlay.ZIndex = 1
    bgOverlay.Parent = confirmGui

    Tween(bgOverlay, 0.22, { BackgroundTransparency = 0.6 })

    -- Main Card Frame (Uses CanvasGroup for Unified 100% Synchronized Fade In/Out!)
    local cardW, cardH = 340, 155
    local modalFrame
    local hasCanvasGroup = pcall(function() modalFrame = Instance.new("CanvasGroup") end)
    if not hasCanvasGroup or not modalFrame then
        modalFrame = Instance.new("Frame")
    end

    modalFrame.Name = "ModalCard"
    modalFrame.Size = UDim2.new(0, cardW, 0, cardH)
    modalFrame.AnchorPoint = Vector2.new(0.5, 0.5)
    modalFrame.Position = UDim2.new(0.5, 0, 0.5, 0)
    modalFrame.BackgroundColor3 = THEME:Get("BgMain")
    modalFrame.BorderSizePixel = 0
    modalFrame.Active = true
    modalFrame.ClipsDescendants = true
    modalFrame.ZIndex = 2
    modalFrame.Parent = bgOverlay

    MakeCorner(modalFrame, 6)
    local cardStroke = MakeStroke(modalFrame, THEME:Get("Border"), 1, 0.3)

    -- Set initial GroupTransparency if CanvasGroup is supported
    if modalFrame:IsA("CanvasGroup") then
        modalFrame.GroupTransparency = 1
        Tween(modalFrame, 0.22, { GroupTransparency = 0 })
    else
        modalFrame.BackgroundTransparency = 1
        Tween(modalFrame, 0.22, { BackgroundTransparency = 0.08 })
    end

    -- Header Bar
    local titleBar = Instance.new("Frame")
    titleBar.Name = "TitleBar"
    titleBar.Size = UDim2.new(1, 0, 0, 34)
    titleBar.BackgroundColor3 = THEME:Get("BgPanelDark")
    titleBar.BorderSizePixel = 0
    titleBar.ZIndex = 3
    titleBar.Parent = modalFrame
    MakeCorner(titleBar, 6)

    -- Left Accent Bar (Integrated Color Indicator)
    local leftAccentBar = Instance.new("Frame")
    leftAccentBar.Size = UDim2.new(0, 3, 1, -12)
    leftAccentBar.Position = UDim2.new(0, 10, 0, 6)
    leftAccentBar.BackgroundColor3 = accentColor
    leftAccentBar.BorderSizePixel = 0
    leftAccentBar.ZIndex = 4
    leftAccentBar.Parent = titleBar
    MakeCorner(leftAccentBar, 2)

    -- Title Label
    local titleLabel = Instance.new("TextLabel")
    titleLabel.Name = "TitleLabel"
    titleLabel.Size = UDim2.new(1, -50, 1, 0)
    titleLabel.Position = UDim2.new(0, 22, 0, 0)
    titleLabel.BackgroundTransparency = 1
    titleLabel.Text = titleText
    titleLabel.TextColor3 = THEME:Get("TextPrimary")
    titleLabel.TextXAlignment = Enum.TextXAlignment.Left
    titleLabel.TextSize = 13
    titleLabel.Font = Enum.Font.GothamBold
    titleLabel.ZIndex = 4
    titleLabel.Parent = titleBar

    -- Close Button [X]
    local closeXBtn = Instance.new("TextButton")
    closeXBtn.Name = "CloseBtn"
    closeXBtn.Size = UDim2.new(0, 20, 0, 20)
    closeXBtn.AnchorPoint = Vector2.new(1, 0.5)
    closeXBtn.Position = UDim2.new(1, -8, 0.5, 0)
    closeXBtn.BackgroundColor3 = THEME:Get("BgPanel")
    closeXBtn.Text = "✕"
    closeXBtn.TextColor3 = THEME:Get("TextMuted")
    closeXBtn.Font = Enum.Font.GothamBold
    closeXBtn.TextSize = 11
    closeXBtn.ZIndex = 4
    closeXBtn.AutoButtonColor = false
    closeXBtn.Parent = titleBar
    MakeCorner(closeXBtn, 4)

    closeXBtn.MouseEnter:Connect(function() Tween(closeXBtn, 0.15, { TextColor3 = THEME:Get("TextPrimary") }) end)
    closeXBtn.MouseLeave:Connect(function() Tween(closeXBtn, 0.15, { TextColor3 = THEME:Get("TextMuted") }) end)

    -- Message Body Label
    local msgLbl = Instance.new("TextLabel")
    msgLbl.Size = UDim2.new(1, -24, 0, 48)
    msgLbl.Position = UDim2.new(0, 12, 0, 42)
    msgLbl.BackgroundTransparency = 1
    msgLbl.Text = messageText
    msgLbl.TextColor3 = THEME:Get("TextMuted")
    msgLbl.Font = Enum.Font.GothamMedium
    msgLbl.TextSize = 12
    msgLbl.TextWrapped = true
    msgLbl.TextXAlignment = Enum.TextXAlignment.Left
    msgLbl.TextYAlignment = Enum.TextYAlignment.Top
    msgLbl.ZIndex = 3
    msgLbl.Parent = modalFrame

    -- Bottom Button Container
    local btnContainer = Instance.new("Frame")
    btnContainer.Size = UDim2.new(1, -24, 0, 30)
    btnContainer.Position = UDim2.new(0, 12, 1, -38)
    btnContainer.BackgroundTransparency = 1
    btnContainer.ZIndex = 3
    btnContainer.Parent = modalFrame

    local function closeDialog(fn)
        -- Unified Synchronized Fade Out
        if modalFrame:IsA("CanvasGroup") then
            Tween(modalFrame, 0.18, { GroupTransparency = 1 })
        else
            Tween(modalFrame, 0.18, { BackgroundTransparency = 1 })
        end
        Tween(bgOverlay, 0.18, { BackgroundTransparency = 1 })
        task.delay(0.19, function()
            confirmGui:Destroy()
            if fn then fn() end
        end)
    end

    closeXBtn.MouseButton1Click:Connect(function() closeDialog(onCancel) end)

    if singleBtn then
        local okBtn = Instance.new("TextButton")
        okBtn.Size = UDim2.new(1, 0, 1, 0)
        okBtn.BackgroundColor3 = accentColor
        okBtn.Text = yesText
        okBtn.TextColor3 = textOnAccent
        okBtn.Font = Enum.Font.GothamBold
        okBtn.TextSize = 12
        okBtn.ZIndex = 3
        okBtn.AutoButtonColor = false
        okBtn.Parent = btnContainer
        MakeCorner(okBtn, 5)

        okBtn.MouseEnter:Connect(function() Tween(okBtn, 0.15, { BackgroundTransparency = 0.15 }) end)
        okBtn.MouseLeave:Connect(function() Tween(okBtn, 0.15, { BackgroundTransparency = 0 }) end)
        okBtn.MouseButton1Click:Connect(function() closeDialog(onConfirmCallback) end)
    else
        local yesBtn = Instance.new("TextButton")
        yesBtn.Size = UDim2.new(0.48, 0, 1, 0)
        yesBtn.Position = UDim2.new(0.52, 0, 0, 0)
        yesBtn.BackgroundColor3 = accentColor
        yesBtn.Text = yesText
        yesBtn.TextColor3 = textOnAccent
        yesBtn.Font = Enum.Font.GothamBold
        yesBtn.TextSize = 12
        yesBtn.ZIndex = 3
        yesBtn.AutoButtonColor = false
        yesBtn.Parent = btnContainer
        MakeCorner(yesBtn, 5)

        local noBtn = Instance.new("TextButton")
        noBtn.Size = UDim2.new(0.48, 0, 1, 0)
        noBtn.Position = UDim2.new(0, 0, 0, 0)
        noBtn.BackgroundColor3 = THEME:Get("BgPanelDark")
        noBtn.Text = noText
        noBtn.TextColor3 = THEME:Get("TextMuted")
        noBtn.Font = Enum.Font.GothamBold
        noBtn.TextSize = 12
        noBtn.ZIndex = 3
        noBtn.AutoButtonColor = false
        noBtn.Parent = btnContainer
        MakeCorner(noBtn, 5)
        MakeStroke(noBtn, THEME:Get("Border"), 1, 0.4)

        yesBtn.MouseEnter:Connect(function() Tween(yesBtn, 0.15, { BackgroundTransparency = 0.15 }) end)
        yesBtn.MouseLeave:Connect(function() Tween(yesBtn, 0.15, { BackgroundTransparency = 0 }) end)
        noBtn.MouseEnter:Connect(function() Tween(noBtn, 0.15, { BackgroundColor3 = THEME:Get("BgPanel") }) end)
        noBtn.MouseLeave:Connect(function() Tween(noBtn, 0.15, { BackgroundColor3 = THEME:Get("BgPanelDark") }) end)

        yesBtn.MouseButton1Click:Connect(function() closeDialog(onConfirmCallback) end)
        noBtn.MouseButton1Click:Connect(function() closeDialog(onCancel) end)
    end
end

--- Universal Confirm Alias
function DX8:ShowConfirm(arg1, arg2, arg3)
    self:ShowCustomConfirm(arg1, arg2, arg3)
end

-- ============================================================
-- NATIVE DX8 PROMPT INPUT DIALOG (#40 — CanvasGroup Fade & DX8 Palette)
-- ============================================================
function DX8:ShowPrompt(title, placeholder, onConfirmCallback, options)
    options = options or {}
    local defaultText = options.Default or ""
    local yesText     = options.YesText or "Simpan"
    local noText      = options.NoText or "Batal"
    local THEME       = ThemeManager

    local parentUI = getSafeGuiParent()
    if not parentUI then parentUI = game:GetService("CoreGui") end

    local promptGui = Instance.new("ScreenGui")
    promptGui.Name = "DX8_PromptWindow"
    promptGui.ResetOnSpawn = false
    promptGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
    promptGui.DisplayOrder = 999999
    promptGui.IgnoreGuiInset = true
    promptGui.Parent = parentUI

    local bgOverlay = Instance.new("TextButton")
    bgOverlay.Size = UDim2.new(1, 0, 1, 0)
    bgOverlay.BackgroundColor3 = Color3.fromRGB(0, 0, 0)
    bgOverlay.BackgroundTransparency = 1
    bgOverlay.AutoButtonColor = false
    bgOverlay.Text = ""
    bgOverlay.Parent = promptGui

    Tween(bgOverlay, 0.22, { BackgroundTransparency = 0.6 })

    local cardW, cardH = 340, 165
    local modalFrame
    local hasCanvasGroup = pcall(function() modalFrame = Instance.new("CanvasGroup") end)
    if not hasCanvasGroup or not modalFrame then
        modalFrame = Instance.new("Frame")
    end

    modalFrame.Name = "ModalCard"
    modalFrame.Size = UDim2.new(0, cardW, 0, cardH)
    modalFrame.AnchorPoint = Vector2.new(0.5, 0.5)
    modalFrame.Position = UDim2.new(0.5, 0, 0.5, 0)
    modalFrame.BackgroundColor3 = THEME:Get("BgMain")
    modalFrame.BorderSizePixel = 0
    modalFrame.Active = true
    modalFrame.ClipsDescendants = true
    modalFrame.ZIndex = 2
    modalFrame.Parent = bgOverlay

    MakeCorner(modalFrame, 6)
    local cardStroke = MakeStroke(modalFrame, THEME:Get("Border"), 1, 0.3)

    if modalFrame:IsA("CanvasGroup") then
        modalFrame.GroupTransparency = 1
        Tween(modalFrame, 0.22, { GroupTransparency = 0 })
    else
        modalFrame.BackgroundTransparency = 1
        Tween(modalFrame, 0.22, { BackgroundTransparency = 0.08 })
    end

    -- Title Bar
    local titleBar = Instance.new("Frame")
    titleBar.Size = UDim2.new(1, 0, 0, 34)
    titleBar.BackgroundColor3 = THEME:Get("BgPanelDark")
    titleBar.BorderSizePixel = 0
    titleBar.ZIndex = 3
    titleBar.Parent = modalFrame
    MakeCorner(titleBar, 6)

    local leftAccentBar = Instance.new("Frame")
    leftAccentBar.Size = UDim2.new(0, 3, 1, -12)
    leftAccentBar.Position = UDim2.new(0, 10, 0, 6)
    leftAccentBar.BackgroundColor3 = THEME:Get("Accent")
    leftAccentBar.BorderSizePixel = 0
    leftAccentBar.ZIndex = 4
    leftAccentBar.Parent = titleBar
    MakeCorner(leftAccentBar, 2)

    local titleLbl = Instance.new("TextLabel")
    titleLbl.Size = UDim2.new(1, -50, 1, 0)
    titleLbl.Position = UDim2.new(0, 22, 0, 0)
    titleLbl.BackgroundTransparency = 1
    titleLbl.Text = title or "Input Text"
    titleLbl.TextColor3 = THEME:Get("TextPrimary")
    titleLbl.Font = Enum.Font.GothamBold
    titleLbl.TextSize = 13
    titleLbl.TextXAlignment = Enum.TextXAlignment.Left
    titleLbl.Parent = titleBar

    local closeXBtn = Instance.new("TextButton")
    closeXBtn.Size = UDim2.new(0, 20, 0, 20)
    closeXBtn.AnchorPoint = Vector2.new(1, 0.5)
    closeXBtn.Position = UDim2.new(1, -8, 0.5, 0)
    closeXBtn.BackgroundColor3 = THEME:Get("BgPanel")
    closeXBtn.Text = "✕"
    closeXBtn.TextColor3 = THEME:Get("TextMuted")
    closeXBtn.Font = Enum.Font.GothamBold
    closeXBtn.TextSize = 11
    closeXBtn.ZIndex = 4
    closeXBtn.AutoButtonColor = false
    closeXBtn.Parent = titleBar
    MakeCorner(closeXBtn, 4)

    closeXBtn.MouseEnter:Connect(function() Tween(closeXBtn, 0.15, { TextColor3 = THEME:Get("TextPrimary") }) end)
    closeXBtn.MouseLeave:Connect(function() Tween(closeXBtn, 0.15, { TextColor3 = THEME:Get("TextMuted") }) end)

    -- TextBox Input Frame
    local inputFrame = Instance.new("Frame")
    inputFrame.Size = UDim2.new(1, -24, 0, 32)
    inputFrame.Position = UDim2.new(0, 12, 0, 44)
    inputFrame.BackgroundColor3 = THEME:Get("BgPanelDark")
    inputFrame.Parent = modalFrame
    MakeCorner(inputFrame, 5)
    local inputStroke = MakeStroke(inputFrame, THEME:Get("Border"), 1, 0.4)

    local textBox = Instance.new("TextBox")
    textBox.Size = UDim2.new(1, -16, 1, 0)
    textBox.Position = UDim2.new(0, 8, 0, 0)
    textBox.BackgroundTransparency = 1
    textBox.Text = defaultText
    textBox.PlaceholderText = placeholder or "Ketik sesuatu..."
    textBox.PlaceholderColor3 = THEME:Get("TextDim")
    textBox.TextColor3 = THEME:Get("TextPrimary")
    textBox.Font = Enum.Font.GothamMedium
    textBox.TextSize = 12
    textBox.TextXAlignment = Enum.TextXAlignment.Left
    textBox.ClearTextOnFocus = false
    textBox.Parent = inputFrame

    textBox.Focused:Connect(function() Tween(inputStroke, 0.2, { Color = THEME:Get("Accent"), Transparency = 0 }) end)
    textBox.FocusLost:Connect(function() Tween(inputStroke, 0.2, { Color = THEME:Get("Border"), Transparency = 0.4 }) end)

    local btnContainer = Instance.new("Frame")
    btnContainer.Size = UDim2.new(1, -24, 0, 30)
    btnContainer.Position = UDim2.new(0, 12, 1, -38)
    btnContainer.BackgroundTransparency = 1
    btnContainer.Parent = modalFrame

    local function closePrompt(inputText)
        if modalFrame:IsA("CanvasGroup") then
            Tween(modalFrame, 0.18, { GroupTransparency = 1 })
        else
            Tween(modalFrame, 0.18, { BackgroundTransparency = 1 })
        end
        Tween(bgOverlay, 0.18, { BackgroundTransparency = 1 })
        task.delay(0.19, function()
            promptGui:Destroy()
            if inputText ~= nil and onConfirmCallback then
                onConfirmCallback(inputText)
            end
        end)
    end

    closeXBtn.MouseButton1Click:Connect(function() closePrompt(nil) end)

    local yesBtn = Instance.new("TextButton")
    yesBtn.Size = UDim2.new(0.48, 0, 1, 0)
    yesBtn.Position = UDim2.new(0.52, 0, 0, 0)
    yesBtn.BackgroundColor3 = THEME:Get("Accent")
    yesBtn.Text = yesText
    yesBtn.TextColor3 = THEME:Get("TextOnAccent")
    yesBtn.Font = Enum.Font.GothamBold
    yesBtn.TextSize = 12
    yesBtn.AutoButtonColor = false
    yesBtn.Parent = btnContainer
    MakeCorner(yesBtn, 5)

    local yesGrad = Instance.new("UIGradient")
    yesGrad.Color = ColorSequence.new({
        ColorSequenceKeypoint.new(0, THEME:Get("Accent")),
        ColorSequenceKeypoint.new(1, THEME:Get("AccentSoft")),
    })
    yesGrad.Parent = yesBtn

    local noBtn = Instance.new("TextButton")
    noBtn.Size = UDim2.new(0.48, 0, 1, 0)
    noBtn.Position = UDim2.new(0, 0, 0, 0)
    noBtn.BackgroundColor3 = THEME:Get("BgPanelDark")
    noBtn.Text = noText
    noBtn.TextColor3 = THEME:Get("TextMuted")
    noBtn.Font = Enum.Font.GothamBold
    noBtn.TextSize = 12
    noBtn.AutoButtonColor = false
    noBtn.Parent = btnContainer
    MakeCorner(noBtn, 5)
    MakeStroke(noBtn, THEME:Get("Border"), 1, 0.4)

    yesBtn.MouseEnter:Connect(function() Tween(yesBtn, 0.15, { BackgroundTransparency = 0.15 }) end)
    yesBtn.MouseLeave:Connect(function() Tween(yesBtn, 0.15, { BackgroundTransparency = 0 }) end)
    noBtn.MouseEnter:Connect(function() Tween(noBtn, 0.15, { BackgroundColor3 = THEME:Get("BgPanel") }) end)
    noBtn.MouseLeave:Connect(function() Tween(noBtn, 0.15, { BackgroundColor3 = THEME:Get("BgPanelDark") }) end)

    yesBtn.MouseButton1Click:Connect(function() closePrompt(textBox.Text) end)
    noBtn.MouseButton1Click:Connect(function() closePrompt(nil) end)
end

-- ============================================================
-- DEVICE — public handle on DeviceManager
-- ============================================================
DX8.Device = DeviceManager

-- ============================================================
-- DEBUG MODE (#36) — enable with DX8.Debug = true before window:new()
-- ============================================================
DX8.Debug = false
local _origPrint = print
function DX8.Log(...)
    if DX8.Debug then
        _origPrint("[DX8]", ...)
    end
end

return DX8