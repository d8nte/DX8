-- ============================================================
--  StatCard v3 — DX8 Native Design
--  Matches ProgressBar + section header design language exactly:
--    • BgPanelDark solid (no glassmorphism)
--    • THEME.Border stroke 1px / 0.4 — same as ProgressBar
--    • Left accent strip 3px / Corner 2 — mirrors accentDot
--    • BgPanel on hover, borderStroke → 0.1 — mirrors ProgressBar hover
--    • ThemeManager:Register on card, borderStroke, valueLbl, captionLbl
--    • Flash: accent strip + value text color pulse
--  Full API surface preserved from v2:
--    Set, Get, GetNum, Add, Sub, Reset,
--    SetIcon, SetTitle, SetColor, Flash
-- ============================================================
return function(sectionObj, contentFrame, THEME, Tween, BaseComponent, UIFactory, AddConnection)
    return function(options)

        -- ── Options ────────────────────────────────────────────────────────────
        local iconText     = options.Icon    or "●"
        local labelText    = options.Title   or options[1] or ""
        local defaultValue = options.Default or "0"
        local color        = options.Color   or THEME.Accent
        local cardWidth    = options.Width   or 0.32      -- UDim scale for Size.X
        local cardHeight   = options.Height  or 48        -- pixels for Size.Y
        local isCompact    = options.Compact or false     -- narrower layout
        local formatFn     = options.Format               -- function(num) → string
        local onClickCb    = options.OnClick              -- function()

        -- Internal numeric tracker (parallel to displayed text)
        local _numValue = tonumber(defaultValue) or 0

        -- ── Compact-aware sizes ────────────────────────────────────────────────
        --  All measurements mirror ProgressBar's proportions scaled to a stat card.
        --  accentDot in ProgressBar: 3px wide, 10px tall, left=8, Corner 2.
        --  Here we extend the strip to nearly full card height for visual weight.
        local stripW        = isCompact and 2  or 3
        local stripLeft     = isCompact and 5  or 7       -- aligns with PB accentDot left=8
        local stripH        = cardHeight - (isCompact and 16 or 14)
        local iconLeft      = stripLeft + stripW + 5      -- strip right edge + 5px gap
        local iconGlyphSz   = isCompact and 11 or 13
        local iconW         = isCompact and 13 or 15      -- width reserved for icon glyph
        local valueFontSz   = isCompact and 13 or 16
        local valuePop      = valueFontSz + 3             -- pop-up size for Set animation
        local captionSz     = isCompact and 7  or 8
        local textLeft      = iconLeft + iconW + 4        -- left edge of value/caption column
        local valueTopOff   = isCompact and 5  or 7
        local captionTopOff = isCompact and 22 or 29

        -- ── Card ──────────────────────────────────────────────────────────────
        --  Solid BgPanelDark — no BackgroundTransparency, no UIGradient.
        --  Corner 6 matches ProgressBar and inline AddStatCard fallback.
        local card = UIFactory.Frame(contentFrame, {
            Size             = UDim2.new(cardWidth, 0, 0, cardHeight),
            BackgroundColor3 = THEME.BgPanelDark,
            ClipsDescendants = true,
        })
        UIFactory.Corner(card, 6)

        --  THEME.Border stroke, 1px, 0.4 transparency — identical to ProgressBar.
        --  Not per-card accent colored; accent identity lives in the strip + icon.
        local borderStroke = UIFactory.Stroke(card, THEME.Border, 1, 0.4)

        -- ── Left accent strip ─────────────────────────────────────────────────
        --  Same construction as ProgressBar's accentDot (3px, Corner 2) but
        --  extended vertically to span most of the card height.
        local accentStrip = UIFactory.Frame(card, {
            Size             = UDim2.new(0, stripW, 0, stripH),
            Position         = UDim2.new(0, stripLeft, 0.5, 0),
            AnchorPoint      = Vector2.new(0, 0.5),
            BackgroundColor3 = color,
        })
        UIFactory.Corner(accentStrip, 2)

        -- ── Icon label ────────────────────────────────────────────────────────
        --  Plain text glyph — no icon badge background, matching DX8's lean style.
        --  Color-tinted with the per-card accent color, vertically centered.
        local iconLbl = UIFactory.TextLabel(card, {
            Size           = UDim2.new(0, iconW, 0, iconW + 2),
            Position       = UDim2.new(0, iconLeft, 0.5, 0),
            AnchorPoint    = Vector2.new(0, 0.5),
            Text           = iconText,
            TextColor3     = color,
            Font           = Enum.Font.GothamBold,
            TextSize       = iconGlyphSz,
            TextXAlignment = Enum.TextXAlignment.Center,
        })

        -- ── Value label ───────────────────────────────────────────────────────
        local valueLbl = UIFactory.TextLabel(card, {
            Size             = UDim2.new(1, -(textLeft + 4), 0, 20),
            Position         = UDim2.new(0, textLeft, 0, valueTopOff),
            Text             = tostring(defaultValue),
            TextColor3       = THEME.TextPrimary,
            Font             = Enum.Font.GothamBold,
            TextSize         = valueFontSz,
            TextXAlignment   = Enum.TextXAlignment.Left,
        })

        -- ── Caption label ─────────────────────────────────────────────────────
        --  Uppercase + TextMuted — mirrors ProgressBar's titleLbl convention.
        local captionLbl = UIFactory.TextLabel(card, {
            Size             = UDim2.new(1, -(textLeft + 4), 0, 12),
            Position         = UDim2.new(0, textLeft, 0, captionTopOff),
            Text             = string.upper(labelText),
            TextColor3       = THEME.TextMuted,
            Font             = Enum.Font.Gotham,
            TextSize         = captionSz,
            TextXAlignment   = Enum.TextXAlignment.Left,
        })

        -- ── Hover ─────────────────────────────────────────────────────────────
        --  BgPanel + borderStroke → 0.1 : identical to ProgressBar hover.
        if AddConnection then
            pcall(function()
                AddConnection(card.MouseEnter:Connect(function()
                    Tween(card,         0.2, { BackgroundColor3 = THEME.BgPanel })
                    Tween(borderStroke, 0.2, { Transparency = 0.1 })
                end))
                AddConnection(card.MouseLeave:Connect(function()
                    Tween(card,         0.2, { BackgroundColor3 = THEME.BgPanelDark })
                    Tween(borderStroke, 0.2, { Transparency = 0.4 })
                end))
            end)
        end

        -- ── OnClick overlay ───────────────────────────────────────────────────
        if onClickCb and AddConnection then
            local clickBtn = UIFactory.TextButton(card, {
                Size                   = UDim2.new(1, 0, 1, 0),
                BackgroundTransparency = 1,
                ZIndex                 = (card.ZIndex or 1) + 2,
            })
            AddConnection(clickBtn.MouseButton1Click:Connect(onClickCb))
        end

        -- ── ThemeManager registration ─────────────────────────────────────────
        --  Mirrors ProgressBar exactly: container → BgPanelDark, stroke → Border,
        --  title text → TextMuted, value text → TextPrimary.
        --  accentStrip + iconLbl are NOT registered — they carry per-card color.
        local TM = shared.DX8_Theme
        if TM then
            TM:Register(card,         { BackgroundColor3 = "BgPanelDark" })
            TM:Register(borderStroke, { Color            = "Border"      })
            TM:Register(valueLbl,     { TextColor3       = "TextPrimary" })
            TM:Register(captionLbl,   { TextColor3       = "TextMuted"   })
        end

        -- ── Component ─────────────────────────────────────────────────────────
        local comp = BaseComponent(card)

        -- Applies Format function if val is numeric, otherwise raw tostring
        local function _display(n, raw)
            if n ~= nil and formatFn then return formatFn(n) end
            return tostring(raw)
        end

        -- Micro pop animation — same timing as ProgressBar's statusLbl pop
        local function _popValue()
            Tween(valueLbl, 0.07, { TextSize = valuePop })
            task.delay(0.07, function()
                Tween(valueLbl, 0.12, { TextSize = valueFontSz })
            end)
        end

        -- :Set(val) — accepts string or number; runs Format if val is numeric
        function comp:Set(val)
            local n = tonumber(val)
            if n ~= nil then _numValue = n end
            valueLbl.Text = _display(n, val)
            _popValue()
        end

        -- :Get() — current display string
        function comp:Get()
            return valueLbl.Text
        end

        -- :GetNum() — current raw numeric value
        function comp:GetNum()
            return _numValue
        end

        -- :Add(n) — increment by n (default 1)
        function comp:Add(n)
            _numValue = _numValue + (tonumber(n) or 1)
            valueLbl.Text = _display(_numValue, _numValue)
            _popValue()
        end

        -- :Sub(n) — decrement by n (default 1)
        function comp:Sub(n)
            _numValue = _numValue - (tonumber(n) or 1)
            valueLbl.Text = _display(_numValue, _numValue)
            _popValue()
        end

        -- :Reset(val) — reset to val, or original default if omitted
        function comp:Reset(val)
            local v = val ~= nil and val or defaultValue
            local n = tonumber(v)
            _numValue = n or 0
            valueLbl.Text = _display(n, v)
        end

        -- :SetIcon(t) — swap icon glyph
        function comp:SetIcon(t)
            iconLbl.Text = tostring(t)
        end

        -- :SetTitle(t) — swap caption text
        function comp:SetTitle(t)
            captionLbl.Text = string.upper(tostring(t))
        end

        -- :SetColor(c) — update per-card accent color
        function comp:SetColor(c)
            color = c
            Tween(accentStrip, 0.2, { BackgroundColor3 = c })
            Tween(iconLbl,     0.2, { TextColor3       = c })
        end

        -- :Flash(flashColor, dur)
        --  Pulses the accent strip + value text to flashColor, then restores.
        --  More integrated than the v2 stroke flash — both the strip and the
        --  number light up together, creating a clear "event fired" signal.
        function comp:Flash(flashColor, dur)
            dur = dur or 0.15
            Tween(accentStrip, dur, { BackgroundColor3 = flashColor })
            Tween(valueLbl,    dur, { TextColor3       = flashColor })
            task.delay(dur + 0.12, function()
                Tween(accentStrip, 0.3, { BackgroundColor3 = color           })
                Tween(valueLbl,    0.3, { TextColor3       = THEME.TextPrimary })
            end)
        end

        return comp
    end
end