-- Button Component
return function(sectionObj, contentFrame, THEME, Tween, BaseComponent, UIFactory, AddConnection)
    return function(options)
        local title    = options.Title or options[1] or "Button"
        local callback = options.Callback or options[2]
        local _enabled = true

        local btn = UIFactory.TextButton(contentFrame, {
            Size             = UDim2.new(1, 0, 0, 24),
            BackgroundColor3 = THEME.BgPanelDark,
            Text             = title,
            TextColor3       = THEME.TextMuted,
            Font             = Enum.Font.GothamBold,
            TextSize         = 11,
        })
        UIFactory.Corner(btn, 5)
        local stroke = UIFactory.Stroke(btn, THEME.Border, 1, 0.4)

        UIFactory.AddHoverButton(btn, stroke)

        btn.MouseButton1Click:Connect(function()
            if not _enabled then return end
            if callback then task.spawn(callback) end
        end)

        local comp = BaseComponent(btn)
        -- #1: SetTitle — consistent write API
        function comp:SetTitle(text)
            btn.Text = tostring(text or "")
        end
        -- #3: SetEnabled override — block click + visual fade
        local _baseSetEnabled = comp.SetEnabled
        function comp:SetEnabled(enabled)
            _enabled = enabled
            _baseSetEnabled(self, enabled)
        end
        return comp
    end
end
