-- Slider.lua — DX8Library Component
-- Stacked layout:  [title · value]  on top row,  [track]  on bottom row
-- Uses UIListLayout (vertical) + absolute positioning inside each sub-row
-- Mobile-compatible via UIScale on parent window; knob 14 px for finger targets
return function(sectionObj, contentFrame, THEME, Tween, BaseComponent, UIFactory, AddConnection)
    local UIS = game:GetService("UserInputService")

    return function(options)
        local title    = options.Title or options[1] or "Slider"
        local min      = options.Min or 0
        local max      = options.Max or 100
        local step     = options.Step or options.Increment
        local callback = options.Callback

        -- Clamp + snap default value
        local currentVal = options.Default ~= nil
            and math.clamp(options.Default, min, max)
            or  min
        if step then
            currentVal = math.round((currentVal - min) / step) * step + min
            currentVal = math.clamp(currentVal, min, max)
        end

        local dragging = false
        local _enabled = true

        -- ── Outer frame (stacked, 50 px) ─────────────────────────────────────
        -- UIPadding top/bottom 7, left/right 10
        -- UIListLayout vertical, gap 4 between rows
        -- Contents: topRow (16 px) + trackRow (16 px) = 32 + 7 + 7 + 4 = 50 px
        local sliderFrame = UIFactory.Frame(contentFrame, {
            Size             = UDim2.new(1, 0, 0, 50),
            BackgroundColor3 = THEME.BgPanelDark,
            ClipsDescendants = true,
        })
        UIFactory.Corner(sliderFrame, 6)
        local sStroke = UIFactory.Stroke(sliderFrame, THEME.Border, 1, 0.4)
        UIFactory.Padding(sliderFrame, 7, 7, 10, 10)  -- top, bottom, left, right
        UIFactory.ListLayout(sliderFrame, {
            FillDirection       = Enum.FillDirection.Vertical,
            HorizontalAlignment = Enum.HorizontalAlignment.Center,
            VerticalAlignment   = Enum.VerticalAlignment.Top,
            Padding             = UDim.new(0, 4),
        })

        -- ── Row 1 — title + value input (16 px) ──────────────────────────────
        local topRow = UIFactory.Frame(sliderFrame, {
            Size                   = UDim2.new(1, 0, 0, 16),
            BackgroundTransparency = 1,
        })

        -- Title: fills left side, leaving 54 px for value box + 4 px gap
        local titleLbl = UIFactory.TextLabel(topRow, {
            Size           = UDim2.new(1, -54, 1, 0),
            Position       = UDim2.new(0, 0, 0, 0),
            Text           = title,
            TextColor3     = THEME.TextMuted,
            Font           = Enum.Font.GothamBold,
            TextSize       = 11,
            TextXAlignment = Enum.TextXAlignment.Left,
            TextTruncate   = Enum.TextTruncate.AtEnd,
        })

        -- Value input: 50 px wide, flush to right edge of topRow
        local valInputBg = UIFactory.Frame(topRow, {
            Size             = UDim2.new(0, 50, 1, 0),
            Position         = UDim2.new(1, -50, 0, 0),
            BackgroundColor3 = THEME.BgMain,
        })
        UIFactory.Corner(valInputBg, 4)
        local valBorder = UIFactory.Stroke(valInputBg, THEME.Border, 1, 0.4)

        local valInput = UIFactory.TextBox(valInputBg, {
            Size              = UDim2.new(1, 0, 1, 0),
            Text              = tostring(currentVal),
            TextColor3        = THEME.Accent,
            Font              = Enum.Font.GothamBold,
            TextSize          = 10,
            TextXAlignment    = Enum.TextXAlignment.Center,
            ClearTextOnFocus  = false,
        })

        -- ── Row 2 — track (16 px) ────────────────────────────────────────────
        local trackRow = UIFactory.Frame(sliderFrame, {
            Size                   = UDim2.new(1, 0, 0, 16),
            BackgroundTransparency = 1,
        })

        -- Invisible full-height button = large touch / click target
        -- ZIndex 3 so it sits above the visual track
        local trackHit = UIFactory.TextButton(trackRow, {
            Size                   = UDim2.new(1, 0, 1, 0),
            BackgroundTransparency = 1,
            ZIndex                 = 3,
        })

        -- Visual track bar — centered vertically in the 16 px row (height 5 px)
        -- Position Y: 0.5 scale − 2 px offset = (16/2) − 2 = 6 px from top  ✓
        local track = UIFactory.Frame(trackRow, {
            Size             = UDim2.new(1, 0, 0, 5),
            Position         = UDim2.new(0, 0, 0.5, -2),
            BackgroundColor3 = THEME.BgMain,
            ZIndex           = 1,
        })
        UIFactory.Corner(track, 3)

        local pct0 = (currentVal - min) / (max - min)

        local fill = UIFactory.Frame(track, {
            Size             = UDim2.new(pct0, 0, 1, 0),
            BackgroundColor3 = THEME.AccentSoft,
        })
        UIFactory.Corner(fill, 3)

        -- Knob: 14 px diameter — comfortable finger target
        local knob = UIFactory.Frame(track, {
            Size             = UDim2.new(0, 14, 0, 14),
            AnchorPoint      = Vector2.new(0.5, 0.5),
            Position         = UDim2.new(pct0, 0, 0.5, 0),
            BackgroundColor3 = THEME.TextPrimary,
            ZIndex           = 2,
        })
        UIFactory.Corner(knob, 7)

        -- ── Core value logic ──────────────────────────────────────────────────
        local function applyVal(val)
            if step then
                val = math.round((val - min) / step) * step + min
            else
                val = math.round(val)
            end
            currentVal   = math.clamp(val, min, max)
            valInput.Text = tostring(currentVal)
            local p = (currentVal - min) / (max - min)
            fill.Size     = UDim2.new(p, 0, 1, 0)
            knob.Position = UDim2.new(p, 0, 0.5, 0)
        end

        local function updateFromMouse()
            -- AbsolutePosition of the VISUAL track bar for accurate percent
            local mp  = UIS:GetMouseLocation()
            local tp  = track.AbsolutePosition
            local ts  = track.AbsoluteSize
            if ts.X == 0 then return end
            local p   = math.clamp((mp.X - tp.X) / ts.X, 0, 1)
            applyVal(min + p * (max - min))
            if callback then task.spawn(callback, currentVal) end
        end

        -- ── Input events ──────────────────────────────────────────────────────
        AddConnection(trackHit.InputBegan:Connect(function(input)
            if not _enabled then return end
            if input.UserInputType == Enum.UserInputType.MouseButton1
            or input.UserInputType == Enum.UserInputType.Touch then
                dragging = true
                updateFromMouse()
            end
        end))

        AddConnection(UIS.InputChanged:Connect(function(input)
            if not dragging then return end
            if input.UserInputType == Enum.UserInputType.MouseMovement
            or input.UserInputType == Enum.UserInputType.Touch then
                updateFromMouse()
            end
        end))

        AddConnection(UIS.InputEnded:Connect(function(input)
            if input.UserInputType == Enum.UserInputType.MouseButton1
            or input.UserInputType == Enum.UserInputType.Touch then
                dragging = false
            end
        end))

        -- Manual value input
        AddConnection(valInput.Focused:Connect(function()
            Tween(valBorder, 0.18, { Color = THEME.Accent, Transparency = 0 })
        end))

        AddConnection(valInput.FocusLost:Connect(function()
            Tween(valBorder, 0.18, { Color = THEME.Border, Transparency = 0.4 })
            if not _enabled then valInput.Text = tostring(currentVal); return end
            local n = tonumber(valInput.Text)
            if n then
                applyVal(n)
                if callback then task.spawn(callback, currentVal) end
            else
                valInput.Text = tostring(currentVal)
            end
        end))

        UIFactory.AddHoverBorder(sliderFrame, sStroke)

        -- ── ThemeManager live-update registration ─────────────────────────────
        local TM = shared.DX8_Theme
        if TM then
            TM:Register(sliderFrame, { BackgroundColor3 = "BgPanelDark"  })
            TM:Register(sStroke,     { Color            = "Border"        })
            TM:Register(titleLbl,    { TextColor3       = "TextMuted"     })
            TM:Register(valInputBg,  { BackgroundColor3 = "BgMain"        })
            TM:Register(valBorder,   { Color            = "Border"        })
            TM:Register(valInput,    { TextColor3       = "Accent"        })
            TM:Register(track,       { BackgroundColor3 = "BgMain"        })
            TM:Register(fill,        { BackgroundColor3 = "AccentSoft"    })
            TM:Register(knob,        { BackgroundColor3 = "TextPrimary"   })
        end

        -- ── Component API ─────────────────────────────────────────────────────
        local comp = BaseComponent(sliderFrame)

        function comp:Set(val)
            applyVal(val)
            if callback then task.spawn(callback, currentVal) end
        end
        function comp:Get()          return currentVal end
        function comp:SetTitle(text) titleLbl.Text = tostring(text or "") end
        function comp:SetCallback(fn) callback = fn end

        function comp:SetMin(n)
            min = n
            comp:Set(math.clamp(currentVal, min, max))
        end
        function comp:SetMax(n)
            max = n
            comp:Set(math.clamp(currentVal, min, max))
        end
        function comp:SetStep(n) step = n end

        local _baseSetEnabled = comp.SetEnabled
        function comp:SetEnabled(enabled)
            _enabled              = enabled
            trackHit.Active       = enabled
            valInput.TextEditable = enabled
            _baseSetEnabled(self, enabled)
        end

        return comp
    end
end