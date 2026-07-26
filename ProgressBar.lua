--  ProgressBar.lua — DX8Library Component  v2.0
--  Drop this file into DX8/DX8Library/ProgressBar.lua
--
--  ── Layout: default (52 px) ──────────────────────────────────
--    UIPadding top/bottom 8, left/right 10
--    UIListLayout vertical, gap 4
--    ├─ headerRow  (16 px) — [dot · title] ··· [badge pill]
--    └─ trackWrap  (12 px) — [track(clipped) > fill] [glowTip sibling]
--
--  ── Layout: Compact = true (32 px) ──────────────────────────
--    ├─ headerRow  (12 px) — [dot · title] ··· [inline value text]
--    └─ trackWrap  ( 8 px) — [track(clipped) > fill]
--
--  ── Options ──────────────────────────────────────────────────
--    Title      string            label text
--    Default    number  0–100     initial percent (alias: Percent)
--    Value      number            raw value (use with Max)
--    Max        number            raw maximum (default 100)
--    Status     string            initial badge text (overrides auto)
--    Color      Color3            custom fill color (skips ThemeManager)
--    Glow       bool    true      glowing tip at fill edge
--    Striped    bool    false     tick marks overlaid on track
--    Compact    bool    false     slim 32 px mode, no badge pill
--    Animated   bool    true      false = instant, no tweens
--    Format     fn(pct,val,max)   custom badge/inline text formatter
--    OnComplete fn()              fires once when percent hits 100
--
--  ── API ──────────────────────────────────────────────────────
--    :SetPercent(pct, statusText?)   — set 0–100
--    :Set(pct, statusText?)          — alias
--    :SetValue(val, max?)            — raw value; optional max override
--    :SetMax(max)                    — change max, recompute ratio
--    :SetStatus(text)                — badge / inline text direct set
--    :SetTitle(text)
--    :SetColor(Color3)
--    :SetAnimated(bool)              — toggle tweens at runtime
--    :SetIndeterminate(bool)         — scanning bounce animation
--    :Increment(n?)                  — add n percent (default 1)
--    :Decrement(n?)                  — subtract n percent (default 1)
--    :Get()                          — current percent (0–100)
--    :GetValue()                     — current raw value
--    :Reset()
--    :SetEnabled(bool)
--    :Destroy()                      — inherited from BaseComponent
-- =============================================================
return function(sectionObj, contentFrame, THEME, Tween, BaseComponent, UIFactory, AddConnection)
    return function(options)

        -- ── Parse options ─────────────────────────────────────────────────────
        local title         = options.Title   or options[1] or "Progress"
        local compact       = options.Compact == true
        local showGlow      = (not compact) and (options.Glow ~= false)
        local showStripes   = options.Striped == true
        local _animated     = options.Animated ~= false
        local _onComplete   = options.OnComplete
        local _format       = options.Format   -- fn(pct, val, max) → string
        local _useThemeColor = not options.Color

        -- Raw value / max support
        local _max   = tonumber(options.Max) or 100
        if _max <= 0 then _max = 100 end
        local _value = tonumber(options.Value) or 0

        -- Resolve initial percent: Value/Max takes priority over Default/Percent
        local initPct
        if options.Value ~= nil then
            initPct = math.clamp((_value / _max) * 100, 0, 100)
        else
            initPct = math.clamp(
                tonumber(options.Default or options.Percent or 0),
                0, 100
            )
            _value = (_max * initPct) / 100
        end

        local fillColor   = options.Color or THEME.Accent
        local initRatio   = initPct / 100
        local _current    = initPct
        local _enabled    = true
        local _completed  = initPct >= 100
        local _indeterminate = false
        local _indKey     = 0

        -- Default formatter
        local function _defaultFormat(pct, val, max)
            if options.Value ~= nil or options.Max ~= nil then
                return string.format("%d/%d", math.floor(val), math.floor(max))
            end
            return tostring(math.floor(pct)) .. "%"
        end
        local function _fmt(pct, val, max)
            if _format then return tostring(_format(pct, val, max)) end
            return _defaultFormat(pct, val, max)
        end

        local initStatus = options.Status or _fmt(initPct, _value, _max)

        -- ── Safe tween wrapper (respects _animated flag) ──────────────────────
        local function T(obj, t, props)
            if _animated then
                Tween(obj, t, props)
            else
                for k, v in pairs(props) do obj[k] = v end
            end
        end

        -- ── Heights ───────────────────────────────────────────────────────────
        local containerH = compact and 32 or 52
        local headerH    = compact and 12 or 16
        local trackH_px  = compact and 5  or 8
        local trackWrapH = compact and 8  or 12

        -- ── Outer container ───────────────────────────────────────────────────
        local container = UIFactory.Frame(contentFrame, {
            Size             = UDim2.new(1, 0, 0, containerH),
            BackgroundColor3 = THEME.BgPanelDark,
            ClipsDescendants = false,
        })
        UIFactory.Corner(container, 6)
        local borderStroke = UIFactory.Stroke(container, THEME.Border, 1, 0.4)
        UIFactory.Padding(container, 8, 8, 10, 10)
        UIFactory.ListLayout(container, {
            FillDirection       = Enum.FillDirection.Vertical,
            HorizontalAlignment = Enum.HorizontalAlignment.Left,
            VerticalAlignment   = Enum.VerticalAlignment.Top,
            Padding             = UDim.new(0, 4),
        })

        -- ── Header row ────────────────────────────────────────────────────────
        local headerRow = UIFactory.Frame(container, {
            Size                   = UDim2.new(1, 0, 0, headerH),
            BackgroundTransparency = 1,
        })

        -- Accent dot
        local dotH    = compact and 7 or 10
        local dotW    = 3
        local accentDot = UIFactory.Frame(headerRow, {
            Size             = UDim2.new(0, dotW, 0, dotH),
            AnchorPoint      = Vector2.new(0, 0.5),
            Position         = UDim2.new(0, 0, 0.5, 0),
            BackgroundColor3 = fillColor,
        })
        UIFactory.Corner(accentDot, 2)

        -- Title label
        local titleLbl = UIFactory.TextLabel(headerRow, {
            Size           = UDim2.new(1, compact and -60 or -80, 1, 0),
            Position       = UDim2.new(0, dotW + 6, 0, 0),
            Text           = title,
            TextColor3     = THEME.TextPrimary,
            Font           = Enum.Font.GothamBold,
            TextSize       = compact and 9 or 11,
            TextXAlignment = Enum.TextXAlignment.Left,
            TextTruncate   = Enum.TextTruncate.AtEnd,
        })

        -- Right-side value display: badge pill (normal) or inline text (compact)
        local badgeBg, badgeStroke, statusLbl

        if compact then
            -- Inline plain text for compact mode
            statusLbl = UIFactory.TextLabel(headerRow, {
                Size           = UDim2.new(0, 54, 1, 0),
                AnchorPoint    = Vector2.new(1, 0.5),
                Position       = UDim2.new(1, 0, 0.5, 0),
                Text           = initStatus,
                TextColor3     = fillColor,
                Font           = Enum.Font.GothamBold,
                TextSize       = 9,
                TextXAlignment = Enum.TextXAlignment.Right,
            })
        else
            -- Badge pill
            badgeBg = UIFactory.Frame(headerRow, {
                Size             = UDim2.new(0, 64, 0, 15),
                AnchorPoint      = Vector2.new(1, 0.5),
                Position         = UDim2.new(1, 0, 0.5, 0),
                BackgroundColor3 = THEME.BgMain,
            })
            UIFactory.Corner(badgeBg, 5)
            badgeStroke = UIFactory.Stroke(badgeBg, fillColor, 1, 0.45)

            statusLbl = UIFactory.TextLabel(badgeBg, {
                Size           = UDim2.new(1, -4, 1, 0),
                Position       = UDim2.new(0, 2, 0, 0),
                Text           = initStatus,
                TextColor3     = fillColor,
                Font           = Enum.Font.GothamBold,
                TextSize       = 9,
                TextXAlignment = Enum.TextXAlignment.Center,
            })
        end

        -- ── Track wrap (transparent hit area, holds track + glowTip) ──────────
        local trackWrap = UIFactory.Frame(container, {
            Size                   = UDim2.new(1, 0, 0, trackWrapH),
            BackgroundTransparency = 1,
        })

        -- Visual track bar — clipped so fill respects rounded corners
        local track = UIFactory.Frame(trackWrap, {
            Size             = UDim2.new(1, 0, 0, trackH_px),
            Position         = UDim2.new(0, 0, 0.5, -math.floor(trackH_px / 2)),
            BackgroundColor3 = THEME.BgMain,
            ClipsDescendants = true,
        })
        UIFactory.Corner(track, math.floor(trackH_px / 2))

        -- Fill bar
        local fillBar = UIFactory.Frame(track, {
            Size             = UDim2.new(initRatio, 0, 1, 0),
            Position         = UDim2.new(0, 0, 0, 0),
            BackgroundColor3 = fillColor,
        })
        -- No corner needed — track is already clipping with rounded corners

        -- Shimmer gradient (subtle left-to-right highlight)
        UIFactory.New("UIGradient", {
            Color = ColorSequence.new({
                ColorSequenceKeypoint.new(0,   Color3.new(1, 1, 1)),
                ColorSequenceKeypoint.new(0.55, Color3.new(1, 1, 1)),
                ColorSequenceKeypoint.new(1,   Color3.new(0.7, 0.7, 0.7)),
            }),
            Transparency = NumberSequence.new({
                NumberSequenceKeypoint.new(0, 0.18),
                NumberSequenceKeypoint.new(1, 0),
            }),
        }, fillBar)

        -- Stripe tick marks (optional) — N-1 semi-transparent dividers on track
        if showStripes then
            local TICK_COUNT = 10
            local stripeLayer = UIFactory.Frame(track, {
                Size                   = UDim2.new(1, 0, 1, 0),
                BackgroundTransparency = 1,
                ZIndex                 = 4,
            })
            for i = 1, TICK_COUNT - 1 do
                UIFactory.Frame(stripeLayer, {
                    Size             = UDim2.new(0, 1, 1, 0),
                    Position         = UDim2.new(i / TICK_COUNT, 0, 0, 0),
                    BackgroundColor3 = Color3.new(0, 0, 0),
                    BackgroundTransparency = 0.65,
                    ZIndex           = 5,
                })
            end
        end

        -- Glow tip — sibling of track inside trackWrap (not clipped by track)
        -- Positioned at fill's leading edge via scale X = initRatio
        local glowTip, glowRing
        if showGlow then
            local tipSize = trackH_px * 2 + 2  -- e.g. 18 px for normal
            glowTip = UIFactory.Frame(trackWrap, {
                Size                   = UDim2.new(0, tipSize, 0, tipSize),
                AnchorPoint            = Vector2.new(0.5, 0.5),
                Position               = UDim2.new(initRatio, 0, 0.5, 0),
                BackgroundColor3       = fillColor,
                BackgroundTransparency = initPct <= 0 and 1 or 0,
                ZIndex                 = 6,
            })
            UIFactory.Corner(glowTip, math.floor(tipSize / 2))
            glowRing = UIFactory.Stroke(glowTip, fillColor, 2, 0.3)
        end

        -- ── Hover ─────────────────────────────────────────────────────────────
        AddConnection(container.MouseEnter:Connect(function()
            if not _enabled then return end
            T(container,    0.18, { BackgroundColor3 = THEME.BgPanel })
            T(borderStroke, 0.18, { Transparency     = 0.1 })
        end))
        AddConnection(container.MouseLeave:Connect(function()
            T(container,    0.18, { BackgroundColor3 = THEME.BgPanelDark })
            T(borderStroke, 0.18, { Transparency     = 0.4 })
        end))

        -- ── ThemeManager registration ──────────────────────────────────────────
        local TM = shared.DX8_Theme
        if TM then
            TM:Register(container,    { BackgroundColor3 = "BgPanelDark" })
            TM:Register(borderStroke, { Color            = "Border"       })
            TM:Register(titleLbl,     { TextColor3       = "TextPrimary"  })
            TM:Register(track,        { BackgroundColor3 = "BgMain"       })
            if badgeBg  then TM:Register(badgeBg, { BackgroundColor3 = "BgMain" }) end

            if _useThemeColor then
                TM:Register(accentDot,  { BackgroundColor3 = "Accent" })
                TM:Register(fillBar,    { BackgroundColor3 = "Accent" })
                TM:Register(statusLbl,  { TextColor3       = "Accent" })
                if badgeStroke then TM:Register(badgeStroke, { Color = "Accent" }) end
                if glowTip     then TM:Register(glowTip,  { BackgroundColor3 = "Accent" }) end
                if glowRing    then TM:Register(glowRing,  { Color           = "Accent" }) end
            end
        end

        -- ── Internal: animate fill to ratio ───────────────────────────────────
        local function _animateFill(pct, statusText)
            if not _enabled then return end
            if _indeterminate then return end

            local ratio  = math.clamp(pct / 100, 0, 1)
            local txt    = statusText or _fmt(pct, _value, _max)

            T(fillBar, 0.32, { Size = UDim2.new(ratio, 0, 1, 0) })
            statusLbl.Text = txt

            -- Badge micro-bounce
            if not compact and _animated then
                Tween(statusLbl, 0.07, { TextSize = 11 })
                task.delay(0.07, function()
                    if statusLbl and statusLbl.Parent then
                        Tween(statusLbl, 0.12, { TextSize = 9 })
                    end
                end)
            end

            -- Glow tip
            if glowTip then
                T(glowTip, 0.32, { Position = UDim2.new(ratio, 0, 0.5, 0) })
                T(glowTip, 0.18, {
                    BackgroundTransparency = ratio < 0.01 and 1 or 0,
                })
            end

            -- OnComplete callback
            if pct >= 100 and not _completed then
                _completed = true
                if _onComplete then task.spawn(_onComplete) end
            elseif pct < 100 then
                _completed = false
            end
        end

        -- ── Indeterminate bounce ───────────────────────────────────────────────
        local function _startIndeterminate()
            _indeterminate = true
            _indKey = _indKey + 1
            local key = _indKey
            local scanWidth = 0.35

            if glowTip then glowTip.BackgroundTransparency = 1 end
            fillBar.Size     = UDim2.new(scanWidth, 0, 1, 0)
            fillBar.Position = UDim2.new(0, 0, 0, 0)

            local function bounce()
                if not _indeterminate or _indKey ~= key then return end
                Tween(fillBar, 0.6, { Position = UDim2.new(1 - scanWidth, 0, 0, 0) })
                task.delay(0.62, function()
                    if not _indeterminate or _indKey ~= key then return end
                    Tween(fillBar, 0.6, { Position = UDim2.new(0, 0, 0, 0) })
                    task.delay(0.62, bounce)
                end)
            end
            bounce()
        end

        local function _stopIndeterminate()
            _indeterminate = false
            _indKey = _indKey + 1
            fillBar.Position = UDim2.new(0, 0, 0, 0)
            local ratio = math.clamp(_current / 100, 0, 1)
            T(fillBar, 0.25, { Size = UDim2.new(ratio, 0, 1, 0) })
            if glowTip then
                T(glowTip, 0.18, {
                    BackgroundTransparency = ratio < 0.01 and 1 or 0,
                })
            end
        end

        -- ── BaseComponent + API ────────────────────────────────────────────────
        local comp = BaseComponent(container)

        function comp:SetPercent(pct, statusText)
            _current = math.clamp(pct, 0, 100)
            _value   = (_max * _current) / 100
            _animateFill(_current, statusText)
        end

        function comp:Set(pct, statusText)
            self:SetPercent(pct, statusText)
        end

        function comp:SetValue(val, maxOverride)
            if maxOverride then _max = math.max(1, maxOverride) end
            _value   = math.clamp(val, 0, _max)
            _current = math.clamp((_value / _max) * 100, 0, 100)
            _animateFill(_current, nil)
        end

        function comp:SetMax(max)
            _max     = math.max(1, max)
            _current = math.clamp((_value / _max) * 100, 0, 100)
            _animateFill(_current, nil)
        end

        function comp:Increment(n)
            n = tonumber(n) or 1
            self:SetPercent(math.min(_current + n, 100))
        end

        function comp:Decrement(n)
            n = tonumber(n) or 1
            self:SetPercent(math.max(_current - n, 0))
        end

        function comp:SetStatus(text)
            statusLbl.Text = tostring(text or "")
        end

        function comp:SetTitle(text)
            titleLbl.Text = tostring(text or "")
        end

        function comp:SetColor(c)
            _useThemeColor = false
            T(accentDot,  0.22, { BackgroundColor3 = c })
            T(fillBar,    0.22, { BackgroundColor3 = c })
            T(statusLbl,  0.22, { TextColor3       = c })
            if badgeStroke then T(badgeStroke, 0.22, { Color = c }) end
            if glowTip     then T(glowTip,  0.22, { BackgroundColor3 = c }) end
            if glowRing    then T(glowRing,  0.22, { Color           = c }) end
            fillColor = c
        end

        function comp:SetAnimated(bool)
            _animated = bool ~= false
        end

        function comp:SetIndeterminate(bool)
            if bool then
                _startIndeterminate()
            else
                _stopIndeterminate()
            end
        end

        function comp:Get()
            return _current
        end

        function comp:GetValue()
            return _value
        end

        function comp:Reset()
            _current   = 0
            _value     = 0
            _completed = false
            statusLbl.Text = _fmt(0, 0, _max)
            T(fillBar, 0.28, { Size = UDim2.new(0, 0, 1, 0) })
            if glowTip then
                T(glowTip, 0.18, {
                    BackgroundTransparency = 1,
                    Position = UDim2.new(0, 0, 0.5, 0),
                })
            end
        end

        local _baseSetEnabled = comp.SetEnabled
        function comp:SetEnabled(enabled)
            _enabled = enabled
            local textAlpha = enabled and 0 or 0.6
            local fillAlpha = enabled and 0 or 0.55
            T(titleLbl,  0.18, { TextTransparency       = textAlpha })
            T(statusLbl, 0.18, { TextTransparency       = textAlpha })
            T(fillBar,   0.18, { BackgroundTransparency = fillAlpha })
            _baseSetEnabled(self, enabled)
        end

        -- Sync initial visual without tween
        if initPct > 0 then
            fillBar.Size = UDim2.new(initRatio, 0, 1, 0)
            if glowTip then
                glowTip.Position = UDim2.new(initRatio, 0, 0.5, 0)
            end
        end

        return comp
    end
end