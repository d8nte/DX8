-- ============================================================
--  LoveStats Component — Revamp
--  3 stat cards (Total / Success / Failed) + animated status bar
-- ============================================================
return function(sectionObj, contentFrame, THEME, Tween, BaseComponent, UIFactory, AddConnection)
    return function()

        -- ── Device awareness (DeviceManager via shared) ───────────────────────
        local Device   = shared.DX8_Device
        local isMobile = Device and Device.isMobile or false

        -- ── Root container ────────────────────────────────────────────────────
        local container = UIFactory.Frame(contentFrame, {
            Size                   = UDim2.new(1, 0, 0, 100),
            BackgroundTransparency = 1,
        })

        -- ── Card row ──────────────────────────────────────────────────────────
        local row = UIFactory.Frame(container, {
            Size                   = UDim2.new(1, 0, 0, 62),
            Position               = UDim2.new(0, 0, 0, 0),
            BackgroundTransparency = 1,
        })
        UIFactory.New("UIListLayout", {
            FillDirection       = Enum.FillDirection.Horizontal,
            Padding             = UDim.new(0, 6),
            HorizontalAlignment = Enum.HorizontalAlignment.Left,
            VerticalAlignment   = Enum.VerticalAlignment.Center,
            SortOrder           = Enum.SortOrder.LayoutOrder,
        }, row)

        -- ── Card factory ──────────────────────────────────────────────────────
        -- Each card: accent left bar + bold value + colored uppercase label.
        -- No icon clutter — color is the differentiator.
        local function createCard(parent, color, defaultVal, label)
            local card = UIFactory.Frame(parent, {
                Size                   = UDim2.new(1/3, -4, 1, 0),
                BackgroundColor3       = THEME.BgPanelDark,
                BackgroundTransparency = 0.15,
                ClipsDescendants       = true,
            })
            UIFactory.Corner(card, 8)
            local stroke = UIFactory.Stroke(card, color, 1, 0.6)

            -- Subtle top-to-bottom tint from card color
            UIFactory.New("UIGradient", {
                Color        = ColorSequence.new({
                    ColorSequenceKeypoint.new(0, color),
                    ColorSequenceKeypoint.new(1, THEME.BgPanelDark),
                }),
                Rotation     = 135,
                Transparency = NumberSequence.new({
                    NumberSequenceKeypoint.new(0, 0.92),
                    NumberSequenceKeypoint.new(1, 1),
                }),
            }, card)

            -- Left accent bar — 3px wide, 52% card height, centered
            local bar = UIFactory.Frame(card, {
                Size             = UDim2.new(0, 3, 0.52, 0),
                Position         = UDim2.new(0, 8, 0.5, 0),
                AnchorPoint      = Vector2.new(0, 0.5),
                BackgroundColor3 = color,
            })
            UIFactory.Corner(bar, 2)

            -- Value — large, primary color, left-aligned after bar
            local valLbl = UIFactory.TextLabel(card, {
                Size              = UDim2.new(1, -22, 0, 24),
                Position          = UDim2.new(0, 18, 0, 8),
                Text              = tostring(defaultVal),
                TextColor3        = THEME.TextPrimary,
                Font              = Enum.Font.GothamBold,
                TextSize          = 18,
                TextXAlignment    = Enum.TextXAlignment.Left,
                TextTruncate      = Enum.TextTruncate.AtEnd,
            })

            -- Label — tiny uppercase, colored (slight transparency)
            local capLbl = UIFactory.TextLabel(card, {
                Size              = UDim2.new(1, -22, 0, 12),
                Position          = UDim2.new(0, 18, 0, 35),
                Text              = string.upper(label),
                TextColor3        = color,
                Font              = Enum.Font.GothamMedium,
                TextSize          = 8,
                TextTransparency  = 0.25,
                TextXAlignment    = Enum.TextXAlignment.Left,
            })

            -- Hover — PC only, touch has no MouseEnter
            if AddConnection and not isMobile then
                AddConnection(card.MouseEnter:Connect(function()
                    Tween(card,   0.15, { BackgroundTransparency = 0.02 })
                    Tween(stroke, 0.15, { Transparency = 0.25 })
                end))
                AddConnection(card.MouseLeave:Connect(function()
                    Tween(card,   0.15, { BackgroundTransparency = 0.15 })
                    Tween(stroke, 0.15, { Transparency = 0.6 })
                end))
            end

            return valLbl
        end

        local valTotal = createCard(row, THEME.Accent,                 0, "Total")
        local valOk    = createCard(row, Color3.fromRGB(80, 220, 120), 0, "Success")
        local valFail  = createCard(row, Color3.fromRGB(240, 90, 90),  0, "Failed")

        -- ── Status bar ────────────────────────────────────────────────────────
        -- Left: pulse dot + status text
        -- Right: "success / total" ratio
        local statusBar = UIFactory.Frame(container, {
            Size                   = UDim2.new(1, 0, 0, 28),
            Position               = UDim2.new(0, 0, 1, -28),
            BackgroundColor3       = THEME.BgPanelDark,
            BackgroundTransparency = 0.25,
        })
        UIFactory.Corner(statusBar, 6)
        local statusStroke = UIFactory.Stroke(statusBar, THEME.TextDim, 1, 0.65)

        -- Pulse dot
        local statusDot = UIFactory.Frame(statusBar, {
            Size             = UDim2.new(0, 7, 0, 7),
            Position         = UDim2.new(0, 10, 0.5, 0),
            AnchorPoint      = Vector2.new(0, 0.5),
            BackgroundColor3 = THEME.TextDim,
        })
        UIFactory.Corner(statusDot, 4)

        -- Status text (left)
        local statusLbl = UIFactory.TextLabel(statusBar, {
            Size           = UDim2.new(0.55, -28, 1, 0),
            Position       = UDim2.new(0, 24, 0, 0),
            Text           = "Idle",
            TextColor3     = THEME.TextDim,
            Font           = Enum.Font.GothamMedium,
            TextSize       = 10,
            TextXAlignment = Enum.TextXAlignment.Left,
        })

        -- Ratio (right) — "0 / 0"
        local ratioLbl = UIFactory.TextLabel(statusBar, {
            Size           = UDim2.new(0.45, -10, 1, 0),
            Position       = UDim2.new(0.55, 0, 0, 0),
            Text           = "0 / 0",
            TextColor3     = THEME.TextDim,
            TextTransparency = 0.25,
            Font           = Enum.Font.GothamMedium,
            TextSize       = 10,
            TextXAlignment = Enum.TextXAlignment.Right,
        })

        -- ── Component API ─────────────────────────────────────────────────────
        local comp = BaseComponent(container)
        local total, success, failed = 0, 0, 0

        -- Pop-bump on value update
        local function animateValue(lbl, newVal)
            lbl.Text = tostring(newVal)
            Tween(lbl, 0.07, { TextSize = 21 })
            task.delay(0.07, function()
                if lbl and lbl.Parent then
                    Tween(lbl, 0.12, { TextSize = 18 })
                end
            end)
        end

        local function updateRatio()
            ratioLbl.Text = tostring(success) .. " / " .. tostring(total)
        end

        -- Pulse loop — active when state == "running"
        local _pulseActive = false

        local function stopPulse()
            _pulseActive = false
        end

        local function startPulse(dotColor)
            _pulseActive = true
            task.spawn(function()
                while _pulseActive do
                    if not (statusDot and statusDot.Parent) then break end
                    Tween(statusDot, 0.45, { BackgroundTransparency = 0.65 })
                    task.wait(0.45)
                    if not _pulseActive then break end
                    Tween(statusDot, 0.45, { BackgroundTransparency = 0 })
                    task.wait(0.45)
                end
                -- snap back to solid
                if statusDot and statusDot.Parent then
                    statusDot.BackgroundTransparency = 0
                end
            end)
        end

        function comp:Reset()
            total, success, failed = 0, 0, 0
            valTotal.Text = "0"
            valOk.Text    = "0"
            valFail.Text  = "0"
            ratioLbl.Text = "0 / 0"
            self:SetStatus("Idle", "idle")
        end

        function comp:SetTotal(n)
            total = n
            animateValue(valTotal, n)
            updateRatio()
        end

        function comp:AddSent()
            success = success + 1
            animateValue(valOk, success)
            updateRatio()
        end

        function comp:AddFailed()
            failed = failed + 1
            animateValue(valFail, failed)
        end

        function comp:SetStatus(text, state)
            local colors = {
                idle    = THEME.TextDim,
                running = THEME.Accent,
                done    = Color3.fromRGB(80, 220, 120),
                error   = Color3.fromRGB(240, 90, 90),
            }
            local c = colors[state or "idle"] or THEME.TextDim

            stopPulse()
            statusLbl.Text = text
            Tween(statusLbl,   0.2, { TextColor3       = c })
            Tween(statusDot,   0.2, { BackgroundColor3 = c })
            Tween(statusStroke,0.2, { Color = c, Transparency = 0.45 })
            Tween(ratioLbl,    0.2, { TextColor3 = c })

            if state == "running" then
                startPulse(c)
            end
        end

        return comp
    end
end