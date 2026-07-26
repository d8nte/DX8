-- Label.lua — DX8Library Component
-- Simple text label, direct child of contentFrame (no wrapper)
return function(sectionObj, contentFrame, THEME, Tween, BaseComponent, UIFactory, AddConnection)
    return function(options)
        local title = options.Title or options[1] or "Label"

        local label = UIFactory.TextLabel(contentFrame, {
            Size           = UDim2.new(1, 0, 0, 20),
            Text           = title,
            TextColor3     = THEME.TextMuted,
            Font           = Enum.Font.Gotham,
            TextSize       = 11,
            TextXAlignment = Enum.TextXAlignment.Left,
            TextWrapped    = true,
        })

        -- ── ThemeManager live-update registration ────────────────────────────
        local TM = shared.DX8_Theme
        if TM then
            TM:Register(label, { TextColor3 = "TextMuted" })
        end

        -- ── Component API ────────────────────────────────────────────────────
        local comp = BaseComponent(label)

        function comp:Set(newText) label.Text = tostring(newText or "") end
        function comp:Get()        return label.Text end

        return comp
    end
end