-- Revamped Compact Toggle Component
return function(sectionObj, contentFrame, THEME, Tween, BaseComponent, UIFactory, AddConnection)
    return function(options)
        local title    = options.Title or options[1] or "Toggle"
        local toggled  = options.Default ~= nil and options.Default or false
        local callback = options.Callback or options[2]
        local _enabled = true

        -- Ketebalan dikurangi menjadi 22px
        local btn = UIFactory.TextButton(contentFrame, {
            Size             = UDim2.new(1, 0, 0, 22),
            BackgroundColor3 = THEME.BgPanelDark,
        })
        UIFactory.Corner(btn, 4)
        local toggleStroke = UIFactory.Stroke(btn, THEME.Border, 1, 0.4)

        local nameLbl = UIFactory.TextLabel(btn, {
            Size           = UDim2.new(1, -45, 1, 0),
            Position       = UDim2.new(0, 8, 0, 0),
            Text           = title,
            TextColor3     = THEME.TextMuted,
            Font           = Enum.Font.GothamBold,
            TextSize       = 10,
            TextXAlignment = Enum.TextXAlignment.Left,
        })

        -- Kapsul switch dibuat lebih mungil (26x12)
        local switch = UIFactory.Frame(btn, {
            Size             = UDim2.new(0, 26, 0, 12),
            AnchorPoint      = Vector2.new(1, 0.5),
            Position         = UDim2.new(1, -6, 0.5, 0),
            BackgroundColor3 = toggled and THEME.AccentSoft or THEME.BgMain,
        })
        UIFactory.Corner(switch, 6)

        local circle = UIFactory.Frame(switch, {
            Size             = UDim2.new(0, 8, 0, 8),
            AnchorPoint      = Vector2.new(0, 0.5),
            Position         = UDim2.new(0, toggled and 15 or 2, 0.5, 0),
            BackgroundColor3 = THEME.TextPrimary,
        })
        UIFactory.Corner(circle, 4)

        local function updateVisuals()
            Tween(switch, 0.15, { BackgroundColor3 = toggled and THEME.AccentSoft or THEME.BgMain })
            Tween(circle, 0.15, { Position = UDim2.new(0, toggled and 15 or 2, 0.5, 0) })
            Tween(nameLbl, 0.12, { TextColor3 = toggled and THEME.TextPrimary or THEME.TextMuted })
        end

        btn.MouseButton1Click:Connect(function()
            -- #3: block interaction when disabled
            if not _enabled then return end
            toggled = not toggled
            updateVisuals()
            if callback then task.spawn(callback, toggled) end
        end)

        UIFactory.AddHoverBorder(btn, toggleStroke)
        updateVisuals()

        local comp = BaseComponent(btn)
        function comp:Set(state)
            toggled = state
            updateVisuals()
        end
        function comp:Get() return toggled end
        -- #1: consistent write helpers
        function comp:SetTitle(text)
            nameLbl.Text = tostring(text or "")
        end
        function comp:SetCallback(fn)
            callback = fn
        end
        -- #3: SetEnabled override — also blocks click
        local _baseSetEnabled = comp.SetEnabled
        function comp:SetEnabled(enabled)
            _enabled = enabled
            _baseSetEnabled(self, enabled)
        end
        return comp
    end
end