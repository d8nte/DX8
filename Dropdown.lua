-- ============================================================
--  Dropdown.lua  (DX8 Library — Popup Edition v3)
--  Inline header stays put. Click opens a clean floating popup:
--  semi-transparent panel, search, scrollable list, slide-in.
-- ============================================================

return function(sectionObj, contentFrame, THEME, Tween, BaseComponent, UIFactory, AddConnection)

    local function getPopupParent()
        if typeof(gethui) == "function" then
            local ok, r = pcall(gethui)
            if ok and r then return r end
        end
        local ok, cg = pcall(function() return game:GetService("CoreGui") end)
        if ok and cg then return cg end
        return game:GetService("Players").LocalPlayer:WaitForChild("PlayerGui")
    end

    return function(options)
        local dropName  = options.Title    or options[1] or "Dropdown"
        local itemsList = options.List     or options[2] or {}
        local callback  = options.Callback
        local _enabled  = true
        local scope     = options.Persistent and "persistent" or "session"

        -- ── Device awareness ──────────────────────────────────────────────────
        local Device   = shared.DX8_Device or { isMobile = false, itemHeight = 30,
                          popupMaxItems = 7, scrollbarW = 3, _keyboardHeight = 0,
                          GetViewport = function() return workspace.CurrentCamera.ViewportSize end,
                          GetKeyboardHeight = function() return 0 end,
                          OnKeyboardChanged = function(_, _) return function() end end }
        local isMobile = Device.isMobile

        -- ── Selection state ───────────────────────────────────────────────────
        local currentSelection
        if options.MultiSelect then
            currentSelection = {}
            if type(options.Default) == "table" then
                for _, v in ipairs(options.Default) do currentSelection[v] = true end
            elseif options.Default then
                currentSelection[options.Default] = true
            end
        else
            currentSelection = options.Default or itemsList[1] or "None"
        end

        local function getSelectionText()
            if options.MultiSelect then
                local t = {}
                for _, item in ipairs(itemsList) do
                    if currentSelection[item] then table.insert(t, tostring(item)) end
                end
                return #t > 0 and table.concat(t, ", ") or "None"
            end
            return tostring(currentSelection)
        end

        -- ── Button definitions ────────────────────────────────────────────────
        local buttonsData = {}
        if type(options.Buttons) == "table" then
            for i = 1, math.min(#options.Buttons, 3) do
                table.insert(buttonsData, options.Buttons[i])
            end
        elseif type(options.Button) == "table" then
            table.insert(buttonsData, options.Button)
        elseif type(options.Callback) == "function" then
            table.insert(buttonsData, { Text = "Execute", Callback = options.Callback })
        end
        local numButtons = #buttonsData

        -- ── Inline header heights ─────────────────────────────────────────────
        local headerH = 46
        local dockH   = numButtons > 0 and 28 or 0
        local totalH  = headerH + dockH

        -- ── Wrapper ───────────────────────────────────────────────────────────
        local wrap = UIFactory.Frame(contentFrame, {
            Size                   = UDim2.new(1, 0, 0, totalH),
            BackgroundTransparency = 1,
        })

        -- Title label
        local titleLbl = UIFactory.TextLabel(wrap, {
            Size           = UDim2.new(1, -4, 0, 16),
            Position       = UDim2.new(0, 2, 0, 0),
            Text           = dropName,
            TextColor3     = THEME.TextPrimary,
            Font           = Enum.Font.GothamBold,
            TextSize       = 11,
            TextXAlignment = Enum.TextXAlignment.Left,
        })

        -- Drop header button
        local dropBtn = UIFactory.TextButton(wrap, {
            Size             = UDim2.new(1, -2, 0, 26),
            Position         = UDim2.new(0, 1, 0, 18),
            BackgroundColor3 = THEME.BgPanelDark,
            Text             = "",
        })
        UIFactory.Corner(dropBtn, 5)
        local wStroke = UIFactory.Stroke(dropBtn, THEME.Border, 1, 0.35)

        -- Left accent pill on inline button
        local headerAccent = UIFactory.Frame(dropBtn, {
            Size             = UDim2.new(0, 3, 0, 14),
            Position         = UDim2.new(0, 6, 0.5, 0),
            AnchorPoint      = Vector2.new(0, 0.5),
            BackgroundColor3 = THEME.Accent,
        })
        UIFactory.Corner(headerAccent, 2)

        local selectionLbl = UIFactory.TextLabel(dropBtn, {
            Size           = UDim2.new(1, -36, 1, 0),
            Position       = UDim2.new(0, 16, 0, 0),
            Text           = getSelectionText(),
            TextColor3     = THEME.TextPrimary,
            Font           = Enum.Font.Gotham,
            TextSize       = 10,
            TextXAlignment = Enum.TextXAlignment.Left,
            TextTruncate   = Enum.TextTruncate.AtEnd,
        })

        local arrowLbl = UIFactory.TextLabel(dropBtn, {
            Size       = UDim2.new(0, 20, 1, 0),
            Position   = UDim2.new(1, -22, 0, 0),
            Text       = "▾",
            TextColor3 = THEME.TextMuted,
            Font       = Enum.Font.GothamBold,
            TextSize   = 12,
        })

        -- ── Action button dock ────────────────────────────────────────────────
        if numButtons > 0 then
            local buttonDock = UIFactory.Frame(wrap, {
                Size             = UDim2.new(1, -2, 0, 24),
                Position         = UDim2.new(0, 1, 0, headerH),
                BackgroundColor3 = THEME.BgPanelDark,
            })
            UIFactory.Corner(buttonDock, 4)
            UIFactory.Stroke(buttonDock, THEME.Border, 1, 0.4)

            local TM = shared.DX8_Theme
            for i = 1, numButtons do
                local bData = buttonsData[i]
                local actionBtn = UIFactory.TextButton(buttonDock, {
                    Size                   = UDim2.new(1 / numButtons, 0, 1, 0),
                    Position               = UDim2.new((i - 1) / numButtons, 0, 0, 0),
                    BackgroundTransparency = 1,
                    Text                   = bData.Text or "Exec",
                    TextColor3             = THEME.TextMuted,
                    Font                   = Enum.Font.GothamBold,
                    TextSize               = 9,
                })
                if TM then TM:Register(actionBtn, { TextColor3 = "TextMuted" }) end
                if i < numButtons then
                    local div = Instance.new("Frame")
                    div.Size                  = UDim2.new(0, 1, 1, -6)
                    div.Position              = UDim2.new(1, -1, 0, 3)
                    div.BackgroundColor3      = THEME.Border
                    div.BackgroundTransparency = 0.5
                    div.BorderSizePixel       = 0
                    div.Parent                = actionBtn
                end
                AddConnection(actionBtn.MouseEnter:Connect(function()
                    Tween(actionBtn, 0.12, { TextColor3 = THEME.Accent })
                end), scope)
                AddConnection(actionBtn.MouseLeave:Connect(function()
                    Tween(actionBtn, 0.12, { TextColor3 = THEME.TextMuted })
                end), scope)
                actionBtn.MouseButton1Click:Connect(function()
                    if bData.Callback then task.spawn(bData.Callback, currentSelection) end
                end)
            end
        end

        -- ── Popup lifecycle ───────────────────────────────────────────────────
        local _popupGui  = nil
        local _popupOpen = false

        local _kbDisconnect = nil  -- keyboard listener disconnector (mobile only)

        local function destroyPopup()
            if _kbDisconnect then pcall(_kbDisconnect); _kbDisconnect = nil end
            if _popupGui then
                pcall(function() _popupGui:Destroy() end)
                _popupGui = nil
            end
            _popupOpen = false
            arrowLbl.Text = "▾"
            Tween(wStroke, 0.15, { Transparency = 0.35 })
            Tween(dropBtn, 0.15, { BackgroundColor3 = THEME.BgPanelDark })
        end

        -- ── Render items ──────────────────────────────────────────────────────
        local function renderItems(containerList, searchQuery)
            -- clear all non-layout children
            for _, child in ipairs(containerList:GetChildren()) do
                if not child:IsA("UIListLayout") and not child:IsA("UIPadding") then
                    child:Destroy()
                end
            end

            local query        = string.lower(searchQuery or "")
            local visibleCount = 0

            for idx, val in ipairs(itemsList) do
                local text = tostring(val)
                if query ~= "" and not string.find(string.lower(text), query, 1, true) then
                    continue
                end

                visibleCount = visibleCount + 1
                local isSelected = options.MultiSelect
                    and (not not currentSelection[val])
                    or  (val == currentSelection)

                -- Row button — text-only layout, no indicator column
                local itemBtn = UIFactory.TextButton(containerList, {
                    Name                   = "Item_" .. idx,
                    Size                   = UDim2.new(1, 0, 0, Device.itemHeight),
                    BackgroundColor3       = isSelected and THEME.Accent or THEME.BgPanel,
                    BackgroundTransparency = isSelected and 0.75 or 1,
                    Text                   = "",
                    ZIndex                 = 5,
                })
                UIFactory.Corner(itemBtn, 6)

                -- Check icon — only visible when selected
                local checkLbl = UIFactory.TextLabel(itemBtn, {
                    Size           = UDim2.new(0, 22, 1, 0),
                    Position       = UDim2.new(0, 4, 0, 0),
                    Text           = isSelected and "✓" or "",
                    TextColor3     = THEME.Accent,
                    Font           = Enum.Font.GothamBold,
                    TextSize       = 11,
                    TextXAlignment = Enum.TextXAlignment.Center,
                    ZIndex         = 6,
                })

                -- Item text
                local itemLbl = UIFactory.TextLabel(itemBtn, {
                    Size           = UDim2.new(1, -30, 1, 0),
                    Position       = UDim2.new(0, 26, 0, 0),
                    Text           = text,
                    TextColor3     = isSelected and THEME.Accent or THEME.TextPrimary,
                    Font           = isSelected and Enum.Font.GothamBold or Enum.Font.Gotham,
                    TextSize       = 11,
                    TextXAlignment = Enum.TextXAlignment.Left,
                    TextTruncate   = Enum.TextTruncate.AtEnd,
                    ZIndex         = 6,
                })

                -- hover only fires on PC (MouseEnter doesn't exist on touch)
                if not isSelected and not isMobile then
                    itemBtn.MouseEnter:Connect(function()
                        Tween(itemBtn, 0.1, {
                            BackgroundTransparency = 0.88,
                            BackgroundColor3       = THEME.BgPanel,
                        })
                    end)
                    itemBtn.MouseLeave:Connect(function()
                        Tween(itemBtn, 0.1, { BackgroundTransparency = 1 })
                    end)
                end

                itemBtn.MouseButton1Click:Connect(function()
                    if options.MultiSelect then
                        currentSelection[val] = not currentSelection[val]
                        selectionLbl.Text     = getSelectionText()
                        renderItems(containerList, searchQuery or "")
                        if callback then task.spawn(callback, currentSelection) end
                    else
                        currentSelection  = val
                        selectionLbl.Text = getSelectionText()
                        destroyPopup()
                        if callback then task.spawn(callback, currentSelection) end
                    end
                end)
            end

            -- Empty state
            if visibleCount == 0 then
                UIFactory.TextLabel(containerList, {
                    Name           = "Item_empty",
                    Size           = UDim2.new(1, 0, 0, 32),
                    Text           = query ~= ""
                        and 'No results for "' .. searchQuery .. '"'
                        or  "No items",
                    TextColor3     = THEME.TextDim,
                    Font           = Enum.Font.Gotham,
                    TextSize       = 10,
                    TextXAlignment = Enum.TextXAlignment.Center,
                    ZIndex         = 5,
                })
            end
        end

        -- ── Open popup ────────────────────────────────────────────────────────
        local function openPopup()
            if _popupOpen then destroyPopup(); return end
            if not _enabled then return end

            _popupOpen = true
            arrowLbl.Text = "▴"
            Tween(wStroke, 0.15, { Transparency = 0.05 })
            Tween(dropBtn, 0.15, { BackgroundColor3 = THEME.BgPanel })

            -- ── Sizing ────────────────────────────────────────────────────────
            local absPos  = dropBtn.AbsolutePosition
            local absSize = dropBtn.AbsoluteSize
            local vp      = Device:GetViewport()
            local kbH     = Device:GetKeyboardHeight()
            local effH    = vp.Y - kbH  -- usable height above keyboard

            local ITEM_H    = Device.itemHeight
            local ITEM_GAP  = 3
            local HEADER_H  = isMobile and 44 or 36
            local SEARCH_H  = isMobile and 40 or 34
            local visMax    = Device.popupMaxItems
            local LIST_H    = math.min(#itemsList, visMax) * (ITEM_H + ITEM_GAP) + 6

            -- clamp popup width to never overflow viewport (critical on narrow mobile screens)
            local POP_W = math.min(
                math.max(absSize.X + 8, isMobile and 200 or 220),
                vp.X - 20
            )
            local POP_H = HEADER_H + SEARCH_H + 1 + LIST_H + 12
            -- clamp popup height to 65% of effective viewport on mobile
            if isMobile then
                local maxH = math.floor(effH * 0.65)
                if POP_H > maxH then
                    LIST_H = maxH - HEADER_H - SEARCH_H - 1 - 12
                    POP_H  = maxH
                end
            end

            local GAP = 5
            local px  = absPos.X - 4
            local py  = absPos.Y + absSize.Y + GAP

            -- flip above if off-screen (uses effective height, not raw vp.Y)
            if py + POP_H > effH - 10 then py = absPos.Y - POP_H - GAP end
            if px + POP_W > vp.X - 10 then px = vp.X - POP_W - 10 end
            px = math.max(px, 10)
            py = math.max(py, 10)

            -- ── ScreenGui ─────────────────────────────────────────────────────
            local parent  = getPopupParent()
            _popupGui     = Instance.new("ScreenGui")
            _popupGui.Name           = "DX8_DropdownPopup"
            _popupGui.ResetOnSpawn   = false
            _popupGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
            _popupGui.DisplayOrder   = 150
            _popupGui.Parent         = parent

            -- Backdrop — fullscreen click-to-close
            local backdrop = Instance.new("TextButton")
            backdrop.Name                   = "Backdrop"
            backdrop.Size                   = UDim2.new(1, 0, 1, 0)
            backdrop.BackgroundTransparency = 1
            backdrop.Text                   = ""
            backdrop.ZIndex                 = 1
            backdrop.Parent                 = _popupGui

            -- ── Main panel ────────────────────────────────────────────────────
            local panel = UIFactory.Frame(_popupGui, {
                Size                   = UDim2.fromOffset(POP_W, POP_H),
                Position               = UDim2.fromOffset(px, py - 8),  -- starts above for slide-in
                BackgroundColor3       = THEME.BgMain,
                BackgroundTransparency = 0.18,
                ClipsDescendants       = true,
                ZIndex                 = 2,
            })
            UIFactory.Corner(panel, 10)
            UIFactory.Stroke(panel, THEME.Accent, 1.5, 0.4)

            -- ── Header — just title + bottom divider ──────────────────────────
            local headerBar = UIFactory.Frame(panel, {
                Size                   = UDim2.new(1, 0, 0, HEADER_H),
                BackgroundColor3       = THEME.BgPanelDark,
                BackgroundTransparency = 0.35,
                ZIndex                 = 3,
            })

            UIFactory.TextLabel(headerBar, {
                Size           = UDim2.new(1, -16, 1, 0),
                Position       = UDim2.new(0, 12, 0, 0),
                Text           = dropName,
                TextColor3     = THEME.TextPrimary,
                Font           = Enum.Font.GothamBold,
                TextSize       = 12,
                TextXAlignment = Enum.TextXAlignment.Left,
                ZIndex         = 4,
            })

            -- Thin divider below header
            UIFactory.Frame(panel, {
                Size                   = UDim2.new(1, -20, 0, 1),
                Position               = UDim2.new(0, 10, 0, HEADER_H),
                BackgroundColor3       = THEME.Border,
                BackgroundTransparency = 0.4,
                ZIndex                 = 3,
            })

            -- ── Search row ────────────────────────────────────────────────────
            local searchRow = UIFactory.Frame(panel, {
                Size                   = UDim2.new(1, -16, 0, SEARCH_H - 6),
                Position               = UDim2.new(0, 8, 0, HEADER_H + 6),
                BackgroundColor3       = THEME.BgPanelDark,
                BackgroundTransparency = 0.1,
                ZIndex                 = 3,
            })
            UIFactory.Corner(searchRow, 6)
            local searchStroke = UIFactory.Stroke(searchRow, THEME.Border, 1, 0.4)

            local searchBox = UIFactory.TextBox(searchRow, {
                Size              = UDim2.new(1, -16, 1, -2),
                Position          = UDim2.new(0, 8, 0, 1),
                PlaceholderText   = "Search...",
                TextColor3        = THEME.TextPrimary,
                PlaceholderColor3 = THEME.TextDim,
                Font              = Enum.Font.Gotham,
                TextSize          = 11,
                TextXAlignment    = Enum.TextXAlignment.Left,
                ZIndex            = 4,
                ClearTextOnFocus  = false,
            })

            searchBox.Focused:Connect(function()
                Tween(searchStroke, 0.15, { Transparency = 0.05, Color = THEME.Accent })
            end)
            searchBox.FocusLost:Connect(function()
                Tween(searchStroke, 0.15, { Transparency = 0.4, Color = THEME.Border })
            end)

            -- ── Scroll list ───────────────────────────────────────────────────
            local listTop = HEADER_H + SEARCH_H + 1 + 4

            local containerList = UIFactory.ScrollFrame(panel, {
                Size                 = UDim2.new(1, -8, 0, LIST_H),
                Position             = UDim2.new(0, 4, 0, listTop),
                ScrollBarThickness   = Device.scrollbarW,
                ScrollBarImageColor3 = THEME.Accent,
                ZIndex               = 3,
            })
            UIFactory.New("UIListLayout", {
                Padding   = UDim.new(0, ITEM_GAP),
                SortOrder = Enum.SortOrder.LayoutOrder,
            }, containerList)
            UIFactory.Padding(containerList, 3, 3, 2, 2)

            -- ── Slide-in animation ────────────────────────────────────────────
            task.defer(function()
                Tween(panel, 0.2, {
                    BackgroundTransparency = 0.18,
                    Position               = UDim2.fromOffset(px, py),
                })
            end)

            -- ── Mobile keyboard repositioning ─────────────────────────────────
            -- When the search TextBox gains focus, the on-screen keyboard rises
            -- and shrinks the usable viewport. Reposition the panel so it stays visible.
            if isMobile then
                _kbDisconnect = Device:OnKeyboardChanged(function(kbHeight)
                    if not (_popupGui and _popupGui.Parent) then return end
                    local newEffH = vp.Y - kbHeight
                    local safeY   = math.clamp(py, 10, newEffH - POP_H - 10)
                    Tween(panel, 0.2, { Position = UDim2.fromOffset(px, safeY) })
                end)
            end

            renderItems(containerList, "")

            searchBox:GetPropertyChangedSignal("Text"):Connect(function()
                renderItems(containerList, searchBox.Text)
            end)

            backdrop.MouseButton1Click:Connect(destroyPopup)
            wrap.Destroying:Connect(destroyPopup)
        end

        -- ── Inline button hover ───────────────────────────────────────────────
        AddConnection(dropBtn.MouseEnter:Connect(function()
            if not _enabled or _popupOpen then return end
            Tween(wStroke, 0.15, { Transparency = 0.1 })
        end), scope)
        AddConnection(dropBtn.MouseLeave:Connect(function()
            if _popupOpen then return end
            Tween(wStroke, 0.15, { Transparency = 0.35 })
        end), scope)
        AddConnection(dropBtn.MouseButton1Click:Connect(function()
            if not _enabled then return end
            openPopup()
        end), scope)

        -- ── Component API ─────────────────────────────────────────────────────
        local comp = BaseComponent(wrap)

        function comp:Set(val)
            if options.MultiSelect then
                currentSelection = type(val) == "table" and val or { [val] = true }
            else
                currentSelection = val
            end
            selectionLbl.Text = getSelectionText()
        end

        function comp:Get() return currentSelection end

        function comp:Refresh(newList)
            itemsList        = newList or {}
            currentSelection = options.MultiSelect and {} or (itemsList[1] or "None")
            selectionLbl.Text = getSelectionText()
            destroyPopup()
        end

        function comp:SetTitle(text)
            titleLbl.Text = tostring(text or "")
        end

        local _baseSetEnabled = comp.SetEnabled
        function comp:SetEnabled(enabled)
            _enabled = enabled
            if not enabled then destroyPopup() end
            Tween(dropBtn, 0.2, { BackgroundTransparency = enabled and 0 or 0.5 })
            Tween(titleLbl, 0.2, { TextTransparency = enabled and 0 or 0.55 })
            _baseSetEnabled(self, enabled)
        end

        local _baseDestroy = comp.Destroy
        function comp:Destroy()
            destroyPopup()
            if _baseDestroy then _baseDestroy(self) end
        end

        return comp
    end
end