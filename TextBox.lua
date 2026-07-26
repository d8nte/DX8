-- TextBox.lua — DX8Library Component
-- Horizontal row: title left · input right
-- Mobile-compatible via UIScale on parent window
return function(sectionObj, contentFrame, THEME, Tween, BaseComponent, UIFactory, AddConnection)
    return function(options)
        local title       = options.Title or options[1] or "TextBox"
        local placeholder = options.Placeholder or "..."
        local defaultText = options.Default or ""
        local callback    = options.Callback or options[2]
        local validate    = options.Validate  -- "Integer" | "Float" | "Number" | "Text"
        local _enabled    = true
        local currentText = tostring(defaultText)

        -- ── Outer frame ──────────────────────────────────────────────────────
        local boxFrame = UIFactory.Frame(contentFrame, {
            Size             = UDim2.new(1, 0, 0, 36),
            BackgroundColor3 = THEME.BgPanelDark,
        })
        UIFactory.Corner(boxFrame, 6)
        local bStroke = UIFactory.Stroke(boxFrame, THEME.Border, 1, 0.4)

        -- ── Title — left 45 % (with 10 px left margin) ───────────────────────
        -- Size  : (0.45 * frameW - 14) wide  →  leaves room for 2 px gap + inputBg
        -- Position: (10 px from left, vertically centered)
        local titleLbl = UIFactory.TextLabel(boxFrame, {
            Size           = UDim2.new(0.45, -14, 1, 0),
            Position       = UDim2.new(0, 10, 0, 0),
            Text           = title,
            TextColor3     = THEME.TextMuted,
            Font           = Enum.Font.GothamBold,
            TextSize       = 11,
            TextXAlignment = Enum.TextXAlignment.Left,
            TextTruncate   = Enum.TextTruncate.AtEnd,
        })

        -- ── Input background — right 55 %, vertically centered ───────────────
        -- Position: 0.45 * frameW + 2 px gap from title end
        -- Height 24 px → vertically centered in 36 px frame: (36-24)/2 = 6 → UDim2(0.5,-12)
        local inputBg = UIFactory.Frame(boxFrame, {
            Size             = UDim2.new(0.55, -10, 0, 24),
            Position         = UDim2.new(0.45, 2, 0.5, -12),
            BackgroundColor3 = THEME.BgMain,
        })
        UIFactory.Corner(inputBg, 4)
        local iBorder = UIFactory.Stroke(inputBg, THEME.Border, 1, 0.5)
        UIFactory.Padding(inputBg, 0, 0, 6, 6)  -- left / right text padding

        local textBox = UIFactory.TextBox(inputBg, {
            Size              = UDim2.new(1, 0, 1, 0),
            Text              = currentText,
            PlaceholderText   = placeholder,
            TextColor3        = THEME.TextPrimary,
            PlaceholderColor3 = THEME.TextDim,
            Font              = Enum.Font.Gotham,
            TextSize          = 11,
            TextXAlignment    = Enum.TextXAlignment.Left,
        })

        -- ── Validation helper ────────────────────────────────────────────────
        local function validateText(raw)
            if not validate then return tostring(raw) end
            local clean = tostring(raw)
            if validate == "Integer" then
                local n = tonumber(clean)
                if n then return tostring(math.round(n)) end
                local f = tonumber(clean:gsub("[^%d%-]", ""))
                return f and tostring(math.round(f)) or currentText
            elseif validate == "Float" or validate == "Number" then
                local n = tonumber(clean)
                if n then return tostring(n) end
                local stripped = clean:gsub("[^%d%.%-]", "")
                local parts    = string.split(stripped, ".")
                if #parts > 2 then stripped = parts[1] .. "." .. table.concat(parts, "", 2) end
                local f = tonumber(stripped)
                return f and tostring(f) or currentText
            end
            return clean
        end

        -- ── Focus / blur visual feedback ─────────────────────────────────────
        AddConnection(textBox.Focused:Connect(function()
            Tween(iBorder, 0.18, { Color = THEME.Accent, Transparency = 0 })
        end))

        AddConnection(textBox.FocusLost:Connect(function(enterPressed)
            Tween(iBorder, 0.18, { Color = THEME.Border, Transparency = 0.5 })
            if not _enabled then textBox.Text = currentText; return end
            local validated = validateText(textBox.Text)
            currentText     = validated
            textBox.Text    = validated
            if callback then task.spawn(callback, validated, enterPressed) end
        end))

        UIFactory.AddHoverBorder(boxFrame, bStroke)

        -- ── ThemeManager live-update registration ────────────────────────────
        local TM = shared.DX8_Theme
        if TM then
            TM:Register(boxFrame,  { BackgroundColor3  = "BgPanelDark" })
            TM:Register(bStroke,   { Color             = "Border"      })
            TM:Register(titleLbl,  { TextColor3        = "TextMuted"   })
            TM:Register(inputBg,   { BackgroundColor3  = "BgMain"      })
            TM:Register(iBorder,   { Color             = "Border"      })
            TM:Register(textBox,   { TextColor3        = "TextPrimary",
                                     PlaceholderColor3 = "TextDim"     })
        end

        -- ── Component API ────────────────────────────────────────────────────
        local comp = BaseComponent(boxFrame)

        function comp:Set(text)
            local v = validateText(text)
            currentText  = v
            textBox.Text = v
        end
        function comp:Get()                return currentText end
        function comp:SetTitle(text)       titleLbl.Text = tostring(text or "") end
        function comp:SetCallback(fn)      callback = fn end
        function comp:SetPlaceholder(text) textBox.PlaceholderText = tostring(text or "") end
        function comp:Focus()              textBox:CaptureFocus() end
        function comp:Blur()               textBox:ReleaseFocus() end

        local _baseSetEnabled = comp.SetEnabled
        function comp:SetEnabled(enabled)
            _enabled             = enabled
            textBox.TextEditable = enabled
            _baseSetEnabled(self, enabled)
        end

        return comp
    end
end