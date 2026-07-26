-- ============================================================
--  DX8_Fishing.lua
--  Module Otomatisasi Pancing
--  [FINAL - Ready to Use]
-- ============================================================

-- ============================================================
-- LOAD DX8 LIBRARY
-- ============================================================
local DX8 = _G.DX8_Library
if not DX8 then
    warn("[DX8] Library not found, attempting to load...")
    task.wait(1)
    DX8 = _G.DX8_Library
    if not DX8 then
        error("[DX8] DX8 Library not found! Please load DX8 first.")
    end
end

local win = _G.DX8_MainWindow
if not win then
    error("[DX8] Main Window not found! Create a window first.")
end

-- ============================================================
-- SERVICES
-- ============================================================
local Players             = game:GetService("Players")
local ReplicatedStorage   = game:GetService("ReplicatedStorage")
local RunService          = game:GetService("RunService")
local VirtualInputManager = game:GetService("VirtualInputManager")
local LocalPlayer         = Players.LocalPlayer
local PlayerGui           = LocalPlayer:WaitForChild("PlayerGui")

-- ============================================================
-- CLEANUP PREVIOUS SCRIPT
-- ============================================================
if shared.DX8_Fishing_Cleanup then
    pcall(shared.DX8_Fishing_Cleanup)
end

pcall(function()
    local folders = {workspace, workspace:FindFirstChild("Temp")}
    for _, parent in ipairs(folders) do
        if parent then
            for _, child in ipairs(parent:GetChildren()) do
                if string.sub(child.Name, 1, 11) == "DX8_Hotspot" then
                    child:Destroy()
                end
            end
        end
    end
    local fz = (getFishingZone and getFishingZone())
        or (workspace:FindFirstChild("Main") and workspace.Main:FindFirstChild("FishingZone"))
    if fz then
        for _, part in ipairs(fz:GetChildren()) do
            for _, child in ipairs(part:GetChildren()) do
                if string.sub(child.Name, 1, 11) == "DX8_Hotspot" then
                    child:Destroy()
                end
            end
        end
    end
end)

-- ============================================================
-- SCRIPT ID
-- ============================================================
local fishingScriptID = os.clock()
shared.DX8_Fishing_CurrentID = fishingScriptID

-- ============================================================
-- FISHING STATE
-- ============================================================
local isBotRunning        = false
local isRodDetached       = true
local isCharacterMoving   = false
local isScriptLoaded      = true
local isMinigameActive    = false
local castWhileWalking    = false

local currentStage    = "Idle"
local totalFishCaught = 0
local timeoutCount    = 0

local timeoutPerStage = {
    ["Verify Cast"]    = 0,
    ["Waiting Pull"]   = 0,
    ["Post Pull Wait"] = 0,
    ["Catch"]          = 0,
}

local activeRod          = nil
local castToken          = nil
local rodConnections     = {}
local FishingConnections = {}
local isFishingLoopRunning = false

local isLegitFishingRunning   = false
local legitStatusPancing       = "Idle"
local legitWaktuCastTerakhir   = 0
local LEGIT_TIMEOUT_CAST       = 8.0
local legitBaitHasLanded       = false
local legitBaitLandedConn      = nil
local legitCancelConn          = nil

local Config = {
    CAST_HOLD_DURATION    = 1,
    POST_PULL_DELAY       = 1.0,
    PRE_END_DELAY         = 0.0,
    POST_END_DELAY        = 0.1,
    PRE_CAST_DELAY        = 0.1,
    VERIFY_CAST_TIMEOUT   = 10.0,
    WAITING_PULL_TIMEOUT  = 50.0,
    POST_PULL_TIMEOUT     = 5.0,
    -- Click speed (seconds between clicks during minigame).
    -- Controlled by the "Click Speed (CPS)" slider below.
    CLICK_INTERVAL        = 0.067,  -- default: ~15 CPS
}

local MINIGAME = {
    DECAY_RATE      = 0.132,
    GAIN_PASSIVE    = 0.055,
    CLICK_BOOST     = 0.068,
    WRONG_CLICK     = 0.33,
    STATE_MIN       = 1.8,
    STATE_MAX       = 3.6,
    START_FILL      = 0.45,
    WIN_THRESHOLD   = 0.99,
    LOSE_THRESHOLD  = 0.01,
    PRETAP_COUNT_MIN = 2,
    PRETAP_COUNT_MAX = 4,
}

local autoFishingToggleRef = nil
local legitFishingToggleRef = nil

-- Forward-declared stat cards (assigned in UI section)
local statFishCaught  = nil
local statFishRate    = nil
local statFishSession = nil

local function AddFishingConnection(conn)
    table.insert(FishingConnections, conn)
end

-- ============================================================
-- HOTSPOT MARKER SYSTEM
-- ============================================================
local _hotspotMarkers   = {}
local hotspotLockEnabled = false
local lastHotspotResult  = "—"
local hotspotStatusLabel = nil
local hotspotDisplayMode = "all_active"

local function clearHotspotMarkers()
    for _, marker in pairs(_hotspotMarkers) do
        pcall(function() marker:Destroy() end)
    end
    _hotspotMarkers = {}
    for _, child in ipairs(workspace:GetChildren()) do
        if string.sub(child.Name, 1, 11) == "DX8_Hotspot" then
            pcall(function() child:Destroy() end)
        end
    end
    local main = workspace:FindFirstChild("Main")
    local fz   = main and main:FindFirstChild("FishingZone")
    if fz then
        for _, part in ipairs(fz:GetChildren()) do
            for _, child in ipairs(part:GetChildren()) do
                if string.sub(child.Name, 1, 11) == "DX8_Hotspot" then
                    pcall(function() child:Destroy() end)
                end
            end
        end
    end
end

local function isHotspotActive(part)
    local att     = part:FindFirstChildOfClass("Attachment")
    local emitter = att and att:FindFirstChild("GroundFlasg")
    return emitter and emitter.Enabled == true
end

local function createPoolMarker(position, name, color, alpha, labelText, size)
    color = color or Color3.fromRGB(0, 220, 255)
    alpha = alpha or 0.92
    size  = size  or 60

    local pool = Instance.new("Part")
    pool.Name         = "DX8_Hotspot_" .. tostring(name)
    pool.Size         = Vector3.new(size, 0.05, size)
    pool.CFrame       = CFrame.new(position.X, 16.31, position.Z)
    pool.Anchored     = true
    pool.CanCollide   = false
    pool.Transparency = 1
    pool.CastShadow   = false
    pool.Parent       = workspace

    local decal = Instance.new("Decal")
    decal.Name        = "GlowDecal"
    decal.Texture     = "rbxassetid://15413222872"
    decal.Face        = Enum.NormalId.Top
    decal.Color3      = color
    decal.Transparency = alpha
    decal.Parent      = pool

    local surfGui = Instance.new("SurfaceGui")
    surfGui.Name        = "DX8_RingGui"
    surfGui.Face        = Enum.NormalId.Top
    surfGui.SizingMode  = Enum.SurfaceGuiSizingMode.PixelsPerStud
    surfGui.PixelsPerStud = 8
    surfGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
    surfGui.Parent      = pool

    local ringFrame = Instance.new("Frame")
    ringFrame.Name                  = "Ring"
    ringFrame.Size                  = UDim2.new(1, -2, 1, -2)
    ringFrame.Position              = UDim2.new(0, 1, 0, 1)
    ringFrame.BackgroundTransparency = 1
    ringFrame.BorderSizePixel       = 0
    ringFrame.Parent                = surfGui

    local corner = Instance.new("UICorner")
    corner.CornerRadius = UDim.new(0.5, 0)
    corner.Parent       = ringFrame

    local stroke = Instance.new("UIStroke")
    stroke.Thickness        = 2.5
    stroke.Color            = color
    stroke.Transparency     = 0.15
    stroke.ApplyStrokeMode  = Enum.ApplyStrokeMode.Border
    stroke.Parent           = ringFrame

    local bb = Instance.new("BillboardGui")
    bb.Size         = UDim2.new(0, 150, 0, 28)
    bb.StudsOffset  = Vector3.new(0, 5, 0)
    bb.AlwaysOnTop  = true
    bb.Parent       = pool

    local lbl = Instance.new("TextLabel")
    lbl.Size                    = UDim2.new(1, 0, 1, 0)
    lbl.BackgroundTransparency  = 1
    lbl.Text                    = labelText or ("🎣 " .. tostring(name))
    lbl.TextColor3              = color
    lbl.Font                    = Enum.Font.GothamBold
    lbl.TextSize                = 13
    lbl.TextStrokeColor3        = Color3.new(0, 0, 0)
    lbl.TextStrokeTransparency  = 0.4
    lbl.Parent                  = bb

    table.insert(_hotspotMarkers, pool)
    return pool
end

local function getFishingZone()
    if _G.IDV_Map and _G.IDV_Map.GetFishingZone then
        local fz = _G.IDV_Map.GetFishingZone()
        if fz then return fz end
    end
    local main = workspace:FindFirstChild("Main")
    if main and main:FindFirstChild("FishingZone") then
        return main.FishingZone
    end
    local rsMain = ReplicatedStorage:FindFirstChild("Main")
    return rsMain and rsMain:FindFirstChild("FishingZone")
end

local function getHotspots()
    local hotspots = {}
    local fz = getFishingZone()
    if not fz then return hotspots end
    for idx, part in ipairs(fz:GetChildren()) do
        if part:IsA("BasePart") then
            table.insert(hotspots, {
                position = part.Position,
                part     = part,
                index    = idx,
                isActive = isHotspotActive(part)
            })
        end
    end
    return hotspots
end

local function getClosestHotspot(fromPos)
    local hotspots = getHotspots()
    local closest, minDist = nil, math.huge
    for _, data in ipairs(hotspots) do
        if data.isActive then
            local d = (fromPos - data.position).Magnitude
            if d < minDist then minDist = d; closest = data end
        end
    end
    if not closest then
        for _, data in ipairs(hotspots) do
            local d = (fromPos - data.position).Magnitude
            if d < minDist then minDist = d; closest = data end
        end
    end
    return closest, minDist
end

local function showAllActiveMarkers()
    clearHotspotMarkers()
    local hotspots  = getHotspots()
    local char      = LocalPlayer.Character
    local root      = char and char:FindFirstChild("HumanoidRootPart")
    local playerPos = root and root.Position or Vector3.new(0, 0, 0)
    local closestActive = getClosestHotspot(playerPos)

    local count = 0
    for _, data in ipairs(hotspots) do
        if data.isActive then
            count = count + 1
            local dist      = (playerPos - data.position).Magnitude
            local isNearest = (closestActive and closestActive.index == data.index)
            local col       = isNearest and Color3.fromRGB(255, 200, 0) or Color3.fromRGB(0, 220, 255)
            local lbl       = isNearest
                and string.format("⭐ Active Hotspot %d (%.0f studs)", data.index, dist)
                or  string.format("🎣 Active Hotspot %d", data.index)
            createPoolMarker(data.position, "Zone_" .. data.index, col, 0.92, lbl, 60)
        end
    end
    return count
end

local function showNearestMarker()
    clearHotspotMarkers()
    local char = LocalPlayer.Character
    local root = char and char:FindFirstChild("HumanoidRootPart")
    if not root then return 0 end
    local closest, dist = getClosestHotspot(root.Position)
    if not closest then return 0 end
    local lbl = string.format("⭐ Nearest Hotspot (%.0f studs)", dist)
    createPoolMarker(closest.position, "Nearest", Color3.fromRGB(255, 200, 0), 0.92, lbl, 60)
    return 1
end

local function showAllExistMarkers()
    clearHotspotMarkers()
    local hotspots  = getHotspots()
    local char      = LocalPlayer.Character
    local root      = char and char:FindFirstChild("HumanoidRootPart")
    local playerPos = root and root.Position or Vector3.new(0, 0, 0)

    for _, data in ipairs(hotspots) do
        local col, alpha, size, lbl
        if data.isActive then
            col   = Color3.fromRGB(0, 220, 255)
            alpha = 0.92
            size  = 60
            lbl   = string.format("🎣 Active Zone %d", data.index)
        else
            col   = Color3.fromRGB(130, 130, 130)
            alpha = 0.96
            size  = 25
            lbl   = string.format("○ Zone %d (Inactive)", data.index)
        end
        createPoolMarker(data.position, "Exist_" .. data.index, col, alpha, lbl, size)
    end
    return #hotspots
end

local function updateHotspotMarkers()
    if hotspotDisplayMode == "nearest" then
        return showNearestMarker()
    elseif hotspotDisplayMode == "all_exist" then
        return showAllExistMarkers()
    else
        return showAllActiveMarkers()
    end
end

local _lastMarkerRedrawTime = 0
local _markerRedrawConn = RunService.Heartbeat:Connect(function()
    if not isScriptLoaded then return end
    if not hotspotLockEnabled then return end
    local now = tick()
    if (now - _lastMarkerRedrawTime) < 5 then return end
    _lastMarkerRedrawTime = now
    local alive    = 0
    local expected = #_hotspotMarkers
    for _, marker in ipairs(_hotspotMarkers) do
        if marker and marker.Parent then alive = alive + 1 end
    end
    if expected == 0 or alive < math.ceil(expected * 0.5) then
        pcall(updateHotspotMarkers)
    end
end)
table.insert(FishingConnections, _markerRedrawConn)

local function alignToNearestHotspot(castPower)
    local char = LocalPlayer.Character
    local root = char and char:FindFirstChild("HumanoidRootPart")
    if not root then return end
    local closest, dist = getClosestHotspot(root.Position)
    if not closest then return end
    local flatDir = Vector3.new(
        closest.position.X - root.Position.X, 0,
        closest.position.Z - root.Position.Z
    )
    if flatDir.Magnitude > 0.1 then
        root.CFrame = CFrame.new(root.Position, root.Position + flatDir)
    end
    lastHotspotResult = string.format("Locked Active — %.0f studs", dist)
    if hotspotStatusLabel then
        pcall(function() hotspotStatusLabel:SetTitle("Status: " .. lastHotspotResult) end)
    end
end

local function snapBaitToHotspot(baitPart, multiplierTable)
    if not baitPart or not baitPart.Parent then return end
    local closest = getClosestHotspot(baitPart.Position)
    if not closest then return end
    pcall(function()
        baitPart.CFrame = CFrame.new(closest.position + Vector3.new(0, 0.5, 0))
    end)
    lastHotspotResult = "Snapped ✔"
    if hotspotStatusLabel then
        pcall(function() hotspotStatusLabel:SetTitle("Status: " .. lastHotspotResult) end)
    end
end

-- ============================================================
-- FISHING CORE FUNCTIONS
-- ============================================================
local lastClickX, lastClickY = 0, 0

local function pressMouse()
    local camera       = workspace.CurrentCamera
    local viewportSize = camera and camera.ViewportSize or Vector2.new(800, 600)
    lastClickX = math.random(math.round(viewportSize.X * 0.45), math.round(viewportSize.X * 0.55))
    lastClickY = math.random(math.round(viewportSize.Y * 0.45), math.round(viewportSize.Y * 0.55))
    VirtualInputManager:SendMouseButtonEvent(lastClickX, lastClickY, 0, true, game, 0)
end

local function releaseMouse()
    VirtualInputManager:SendMouseButtonEvent(lastClickX, lastClickY, 0, false, game, 0)
end

local function getCurrentRod()
    local char = LocalPlayer.Character
    if not char then return nil end
    for _, v in ipairs(char:GetChildren()) do
        if v:IsA("Tool") and string.find(string.lower(v.Name), "rod") then return v end
    end
    return nil
end

local function getRodFromBackpack()
    local backpack = LocalPlayer:FindFirstChildOfClass("Backpack")
    if not backpack then return nil end
    for _, tool in ipairs(backpack:GetChildren()) do
        if tool:IsA("Tool") and string.find(string.lower(tool.Name), "rod") then return tool end
    end
    return nil
end

local function unhookRod()
    activeRod = nil; castToken = nil; isMinigameActive = false
    for k, conn in pairs(rodConnections) do
        if typeof(conn) == "RBXScriptConnection" then conn:Disconnect() end
    end
    table.clear(rodConnections)
end

local timeoutReset, handleCatch, simulateMinigame

timeoutReset = function(stageName)
    timeoutCount = timeoutCount + 1
    if timeoutPerStage[stageName] ~= nil then
        timeoutPerStage[stageName] = timeoutPerStage[stageName] + 1
    end
    releaseMouse(); unhookRod()
    currentStage = "Idle"
    task.spawn(function()
        local char    = LocalPlayer.Character
        local current = getCurrentRod()
        if current and LocalPlayer:FindFirstChildOfClass("Backpack") then
            unhookRod(); current.Parent = LocalPlayer.Backpack
        end
        task.wait(0.3)
        local rod = getRodFromBackpack()
        if rod and char then rod.Parent = char end
    end)
end

local function hookRod(tool)
    if activeRod == tool then return end
    unhookRod(); activeRod = tool

    local toolReady      = tool:WaitForChild("ToolReady", 5)
    local startMinigame  = tool:WaitForChild("StartMinigame", 5)
    local baitLanded     = tool:WaitForChild("BaitLanded", 5)
    local fishingCanceled = tool:WaitForChild("FishingCanceled", 5)
    local minigameOpened = tool:FindFirstChild("MinigameOpened")

    if toolReady and toolReady:IsA("RemoteEvent") then
        rodConnections.ToolReady = toolReady.OnClientEvent:Connect(function(token) castToken = token end)
    end

    if startMinigame and startMinigame:IsA("RemoteEvent") then
        rodConnections.StartMinigame = startMinigame.OnClientEvent:Connect(function()
            if currentStage == "Waiting Pull" or currentStage == "Verify Cast" then
                currentStage = "Catching"; isMinigameActive = true; task.spawn(handleCatch)
            end
        end)
    end

    if minigameOpened and minigameOpened:IsA("RemoteEvent") then
        rodConnections.MinigameOpened = minigameOpened.OnClientEvent:Connect(function()
            if currentStage == "Waiting Pull" or currentStage == "Verify Cast" then
                currentStage = "Catching"; isMinigameActive = true; task.spawn(handleCatch)
            end
        end)
    end

    if baitLanded and baitLanded:IsA("RemoteEvent") then
        rodConnections.BaitLanded = baitLanded.OnClientEvent:Connect(function(baitPart, multiplierTable)
            if hotspotLockEnabled then
                task.spawn(function()
                    task.wait(0.05)
                    snapBaitToHotspot(baitPart, multiplierTable)
                end)
            end
            if currentStage == "Verify Cast" then
                currentStage = "Waiting Pull"
                local checkTime = os.clock()
                rodConnections.BaitTime = checkTime
                task.spawn(function()
                    task.wait(Config.WAITING_PULL_TIMEOUT)
                    if currentStage == "Waiting Pull"
                        and rodConnections.BaitTime == checkTime
                        and isBotRunning
                    then
                        timeoutReset("Waiting Pull")
                    end
                end)
            end
        end)
    end

    if fishingCanceled and fishingCanceled:IsA("RemoteEvent") then
        rodConnections.FishingCanceled = fishingCanceled.OnClientEvent:Connect(function()
            isMinigameActive = false; currentStage = "Idle"
        end)
    end
end

local function automateDragPreFishing(preHolder)
    local dragBtn    = preHolder:WaitForChild("DragButton", 3)
    local targetFrame = preHolder:WaitForChild("TargetFrame", 3)
    if not dragBtn or not targetFrame then return false end
    local dragDetector = dragBtn:WaitForChild("UIDragDetector", 3)
    if not dragDetector then return false end

    local start = os.clock()
    while preHolder.Visible and (os.clock() - start) < 6 do
        pcall(function()
            dragBtn.Position = targetFrame.Position
            task.wait(0.04)
            if firesignal then
                firesignal(dragDetector.DragStart)
                task.wait(0.02)
                firesignal(dragDetector.DragContinue)
                task.wait(0.02)
                firesignal(dragDetector.DragEnd)
            end
        end)
        task.wait(0.2)
    end
    return true
end

local function clickUIButton()
    local success = false
    for _, gui in ipairs(PlayerGui:GetChildren()) do
        if gui:IsA("ScreenGui") then
            local fishingHolder = gui:FindFirstChild("FishingHolder")
            if fishingHolder and fishingHolder.Visible then
                for _, child in ipairs(fishingHolder:GetDescendants()) do
                    if child:IsA("TextButton") or child:IsA("ImageButton") then
                        if child.Visible and child.Active then
                            pcall(function()
                                child:Fire("MouseButton1Down")
                                task.wait(0.01)
                                child:Fire("MouseButton1Up")
                                child:Fire("Activated")
                            end)
                            success = true
                            break
                        end
                    end
                end
            end
            local preHolder = gui:FindFirstChild("PreFishingHolder")
            if preHolder and preHolder.Visible then
                local dragBtn = preHolder:FindFirstChild("DragButton")
                if dragBtn and dragBtn.Visible then
                    pcall(function()
                        dragBtn:Fire("MouseButton1Down")
                        task.wait(0.01)
                        dragBtn:Fire("MouseButton1Up")
                    end)
                    success = true
                end
            end
        end
    end
    return success
end

local function safeVirtualClick()
    local camera   = workspace.CurrentCamera
    if not camera then return end
    local viewport = camera.ViewportSize
    local centerX  = viewport.X / 2
    local centerY  = viewport.Y / 2
    local offsetX  = math.random(-50, 50)
    local offsetY  = math.random(-20, 20)
    VirtualInputManager:SendMouseButtonEvent(centerX + offsetX, centerY + offsetY, 0, true, game, 0)
    task.wait(0.005)
    VirtualInputManager:SendMouseButtonEvent(centerX + offsetX, centerY + offsetY, 0, false, game, 0)
end

local function smartClick()
    if clickUIButton() then return true end
    safeVirtualClick()
    return false
end

simulateMinigame = function()
    local preDragDone = false
    task.spawn(function()
        local deadline   = os.clock() + 3
        local fishingGui = nil
        while os.clock() < deadline do
            for _, gui in ipairs(PlayerGui:GetChildren()) do
                if gui:FindFirstChild("PreFishingHolder") then
                    fishingGui = gui; break
                end
            end
            if fishingGui then break end
            task.wait(0.05)
        end

        if not fishingGui then
            task.wait(1.5)
            preDragDone = true
            return
        end

        local preHolder = fishingGui:FindFirstChild("PreFishingHolder")
        if preHolder then
            automateDragPreFishing(preHolder)
        end
        preDragDone = true
    end)

    local waitDeadline = os.clock() + 6
    while not preDragDone and os.clock() < waitDeadline do
        task.wait(0.05)
    end
    if not isBotRunning or not isScriptLoaded then return false end

    local currentFill   = MINIGAME.START_FILL
    local isGreenPhase  = true
    local stateStart    = os.clock()
    local stateDuration = math.random() * (MINIGAME.STATE_MAX - MINIGAME.STATE_MIN) + MINIGAME.STATE_MIN
    local lastTick      = os.clock()
    local lastClickTime = 0  -- tracks when we last fired a click, independent of loop rate

    local function getActualBarFill()
        for _, gui in ipairs(PlayerGui:GetChildren()) do
            local fishHolder = gui:FindFirstChild("FishingHolder")
            if fishHolder and fishHolder.Visible then
                local frame = fishHolder:FindFirstChild("FishingFrame")
                if frame then
                    local barContainer = frame:FindFirstChild("BarContainer", true)
                    if barContainer then
                        local bar = barContainer:FindFirstChild("Bar", true)
                        if bar then return bar.Size.X.Scale end
                    end
                    local bar = frame:FindFirstChild("Bar", true)
                    if bar then return bar.Size.X.Scale end
                end
            end
        end
        return nil
    end

    -- Physics loop always ticks at ~60fps regardless of click speed.
    -- Click timing is decoupled: fires when (now - lastClickTime) >= CLICK_INTERVAL.
    while isBotRunning and isScriptLoaded do
        local now = os.clock()
        local dt  = now - lastTick
        lastTick  = now

        -- Sync to real bar fill if readable
        local realFill = getActualBarFill()
        if realFill then currentFill = realFill end

        -- Phase flip
        if (now - stateStart) > stateDuration then
            isGreenPhase  = not isGreenPhase
            stateStart    = now
            stateDuration = math.random() * (MINIGAME.STATE_MAX - MINIGAME.STATE_MIN) + MINIGAME.STATE_MIN
        end

        -- Fill physics (dt-accurate, unaffected by CPS)
        if isGreenPhase then
            currentFill = currentFill - MINIGAME.DECAY_RATE * dt
        else
            currentFill = currentFill + MINIGAME.GAIN_PASSIVE * dt
        end
        currentFill = math.clamp(currentFill, 0, 1)

        -- Click gate: only fires when enough time has passed per CLICK_INTERVAL
        if isGreenPhase and currentFill < 0.92 and (now - lastClickTime) >= Config.CLICK_INTERVAL then
            lastClickTime = now

            pcall(function()
                VirtualInputManager:SendMouseButtonEvent(
                    lastClickX + math.random(-5, 5),
                    lastClickY + math.random(-5, 5),
                    0, true, game, 1
                )
                VirtualInputManager:SendMouseButtonEvent(
                    lastClickX + math.random(-5, 5),
                    lastClickY + math.random(-5, 5),
                    0, false, game, 1
                )
            end)

            if firesignal then
                for _, gui in ipairs(PlayerGui:GetChildren()) do
                    local fh = gui:FindFirstChild("FishingHolder")
                    if fh and fh.Visible then
                        for _, child in ipairs(fh:GetDescendants()) do
                            if (child:IsA("TextButton") or child:IsA("ImageButton")) and child.Visible then
                                pcall(function() firesignal(child.MouseButton1Down) end)
                                break
                            end
                        end
                        break
                    end
                end
            end

            currentFill = math.clamp(currentFill + MINIGAME.CLICK_BOOST, 0, 1)
        end

        -- Fixed 60fps loop tick — physics stays accurate at any CPS setting
        task.wait(0.016)

        if currentFill >= MINIGAME.WIN_THRESHOLD  then return true  end
        if currentFill <= MINIGAME.LOSE_THRESHOLD then return false end
    end

    return false
end

handleCatch = function()
    local catchTool = activeRod
    if not catchTool then currentStage = "Idle"; return end

    local won = simulateMinigame()
    if not isBotRunning or not isScriptLoaded or activeRod ~= catchTool then
        currentStage = "Idle"; return
    end

    local catchRemote = catchTool:FindFirstChild("Catch")
    if catchRemote and catchRemote:IsA("RemoteEvent") then
        pcall(function() catchRemote:FireServer(won) end)
        if won then
            totalFishCaught = totalFishCaught + 1
            if statFishCaught then
                statFishCaught:Set(totalFishCaught)
                statFishCaught:Flash(Color3.fromRGB(80, 220, 120))
            end
            if idvTargetFishManager then idvTargetFishManager:Set(totalFishCaught) end
            if idvTargetFishProgressBar then
                if idvTargetFishGoal > 0 then
                    local pct = math.clamp((totalFishCaught / idvTargetFishGoal) * 100, 0, 100)
                    idvTargetFishProgressBar:SetPercent(pct, string.format("%d/%d", totalFishCaught, idvTargetFishGoal))
                else
                    idvTargetFishProgressBar:SetStatus(tostring(totalFishCaught) .. " caught")
                end
            end
        end
    else
        timeoutReset("Catch"); return
    end

    task.wait(Config.POST_END_DELAY + (math.random(-30, 30) / 1000))

    pcall(function()
        for _, gui in pairs(PlayerGui:GetChildren()) do
            if gui:IsA("ScreenGui") and gui:FindFirstChild("FishingHolder", true) then
                gui:Destroy(); break
            end
        end
    end)

    currentStage = "Idle"
end

local function checkRodAndState()
    if not isScriptLoaded then return end
    local tool = getCurrentRod()
    if tool then isRodDetached = false; hookRod(tool) else isRodDetached = true; unhookRod() end
    local char = LocalPlayer.Character
    local hum  = char and char:FindFirstChildOfClass("Humanoid")
    if hum then isCharacterMoving = (hum.MoveDirection.Magnitude > 0.1) end
end

local function startFishingEngine()
    if isFishingLoopRunning then return end
    isFishingLoopRunning = true
    while isBotRunning and isScriptLoaded and shared.DX8_Fishing_CurrentID == fishingScriptID do
        if isRodDetached or (isCharacterMoving and not castWhileWalking) then
            task.wait(0.2); continue
        end
        if currentStage == "Idle" then
            if activeRod and castToken then
                task.wait(math.random(1000, 2000) / 1000)
                if not isBotRunning or not isScriptLoaded or not activeRod or not castToken then continue end
                currentStage = "Casting"
                local holdDuration = Config.CAST_HOLD_DURATION + (math.random(-50, 50) / 1000)
                local power        = holdDuration * 2
                local castTool     = activeRod
                local token        = castToken
                castToken          = nil
                task.wait(holdDuration)
                if not isBotRunning or not isScriptLoaded or activeRod ~= castTool then
                    currentStage = "Idle"; continue
                end
                currentStage = "Verify Cast"
                if hotspotLockEnabled then
                    alignToNearestHotspot(power)
                    task.wait(0.05)
                end
                task.spawn(function() pcall(function() castTool.Cast:InvokeServer(power, token) end) end)
                task.spawn(function()
                    task.wait(Config.VERIFY_CAST_TIMEOUT)
                    if currentStage == "Verify Cast" and isBotRunning then
                        timeoutReset("Verify Cast")
                    end
                end)
            else
                if activeRod and not castToken then
                    task.wait(0.5)
                    pcall(function()
                        local current = getCurrentRod()
                        if current and LocalPlayer:FindFirstChildOfClass("Backpack") then
                            current.Parent = LocalPlayer.Backpack; task.wait(0.2)
                            if LocalPlayer.Character then current.Parent = LocalPlayer.Character end
                        end
                    end)
                    task.wait(0.8)
                else
                    task.wait(0.5)
                end
            end
        end
        task.wait(0.1)
    end
    isFishingLoopRunning = false
end

local function LegitCariBobberAktif(character)
    if not character then return nil end
    local bobber = character:FindFirstChild("Bobber")
    if bobber then return bobber end
    for _, obj in ipairs(workspace:GetChildren()) do
        local objName = string.lower(obj.Name)
        if (string.find(objName, string.lower(LocalPlayer.Name)) and string.find(objName, "bobber"))
            or obj.Name == "Bobber"
        then
            return obj
        end
    end
    return nil
end

local function LegitDapatkanFishingGui()
    for _, gui in ipairs(PlayerGui:GetChildren()) do
        if gui:FindFirstChild("FishingHolder") and gui:FindFirstChild("PreFishingHolder") then
            return gui
        end
    end
    return nil
end

local function startLegitFishingEngine()
    task.wait(2)
    while isLegitFishingRunning and isScriptLoaded and shared.DX8_Fishing_CurrentID == fishingScriptID do
        local loopSuccess, loopError = pcall(function()
            local char = LocalPlayer.Character
            local hum  = char and char:FindFirstChildOfClass("Humanoid")

            if not char or not hum or hum.Health <= 0 then
                legitStatusPancing = "Idle"
                if legitBaitLandedConn then pcall(function() legitBaitLandedConn:Disconnect() end); legitBaitLandedConn = nil end
                if legitCancelConn    then pcall(function() legitCancelConn:Disconnect()    end); legitCancelConn    = nil end
                task.wait(0.5)
                return
            end

            local tool = char:FindFirstChildOfClass("Tool")

            if not tool and hum then
                local backpack = LocalPlayer:FindFirstChildOfClass("Backpack")
                if backpack then
                    tool = backpack:FindFirstChildOfClass("Tool")
                    if tool and string.find(string.lower(tool.Name), "rod") then
                        hum:EquipTool(tool)
                        task.wait(0.5)
                    end
                end
            end

            if tool and string.find(string.lower(tool.Name), "rod") then
                local fishingGui = LegitDapatkanFishingGui()
                local bobber     = LegitCariBobberAktif(char)
                if bobber then legitBaitHasLanded = true end

                if tool:FindFirstChild("BaitLanded") and not legitBaitLandedConn then
                    legitBaitLandedConn = tool.BaitLanded.OnClientEvent:Connect(function()
                        legitBaitHasLanded = true
                    end)
                end

                if tool:FindFirstChild("FishingCanceled") and not legitCancelConn then
                    legitCancelConn = tool.FishingCanceled.OnClientEvent:Connect(function(reason)
                        legitStatusPancing = "Idle"
                        legitBaitHasLanded = false
                        DX8:Notify("Fishing Engine", "Sesi pancing batal: " .. tostring(reason), 2)
                        task.wait(1.0)
                    end)
                end

                if not bobber and not fishingGui then
                    if legitStatusPancing == "Fishing" then
                        legitStatusPancing = "Cooldown"
                        task.wait(1.5)
                        legitStatusPancing = "Idle"
                    end

                    if legitStatusPancing == "Idle" then
                        legitStatusPancing        = "Casting"
                        legitWaktuCastTerakhir    = tick()

                        VirtualInputManager:SendMouseButtonEvent(10, 10, 0, false, game, 1)
                        task.wait(0.05)
                        legitBaitHasLanded = false

                        if hotspotLockEnabled then
                            alignToNearestHotspot(Config.CAST_HOLD_DURATION * 2)
                            task.wait(0.05)
                        end

                        tool:Activate()
                        task.wait(0.05)

                        VirtualInputManager:SendMouseButtonEvent(10, 10, 0, true, game, 1)
                        task.wait(Config.CAST_HOLD_DURATION)
                        VirtualInputManager:SendMouseButtonEvent(10, 10, 0, false, game, 1)
                        legitStatusPancing = "Waiting"

                    elseif legitStatusPancing == "Waiting" and not legitBaitHasLanded then
                        if (tick() - legitWaktuCastTerakhir) > LEGIT_TIMEOUT_CAST then
                            legitStatusPancing = "Idle"
                        end
                    end
                else
                    legitStatusPancing = "Fishing"
                    local preFishing    = fishingGui and fishingGui:FindFirstChild("PreFishingHolder")
                    local fishingHolder = fishingGui and fishingGui:FindFirstChild("FishingHolder")

                    if preFishing and preFishing.Visible then
                        if not preFishing:FindFirstChild("_DX8PreHook") then
                            local hookTag      = Instance.new("BoolValue")
                            hookTag.Name       = "_DX8PreHook"
                            hookTag.Parent     = preFishing
                            task.spawn(function() automateDragPreFishing(preFishing) end)
                        end
                    elseif fishingHolder then
                        local fishingFrame = fishingHolder:FindFirstChild("FishingFrame")
                        local infoLabel    = fishingFrame and fishingFrame:FindFirstChild("InfoLabel")

                        if infoLabel then
                            if infoLabel.Text == "Click/tap to raise the bar!" then
                                pcall(function()
                                    VirtualInputManager:SendMouseButtonEvent(500, 500, 0, true, game, 1)
                                    task.wait(0.01)
                                    VirtualInputManager:SendMouseButtonEvent(500, 500, 0, false, game, 1)
                                end)
                                task.wait(Config.CLICK_INTERVAL)
                            elseif infoLabel.Text == "Stop click/tap" then
                                task.wait(0.05)
                            else
                                task.wait(0.05)
                            end
                        else
                            task.wait(0.05)
                        end
                    else
                        task.wait(0.05)
                    end
                end
            else
                legitStatusPancing = "Idle"
                if legitBaitLandedConn then legitBaitLandedConn:Disconnect(); legitBaitLandedConn = nil end
                if legitCancelConn    then legitCancelConn:Disconnect();    legitCancelConn    = nil end
            end
        end)

        if not loopSuccess then
            warn("[DX8 Engine Warning] State error: " .. tostring(loopError))
            task.wait(1.0)
        end

        task.wait(0.005)
    end
end

local function UnloadFishingEngine()
    isScriptLoaded        = false
    isBotRunning          = false
    isLegitFishingRunning = false

    if legitBaitLandedConn then pcall(function() legitBaitLandedConn:Disconnect() end) end
    if legitCancelConn      then pcall(function() legitCancelConn:Disconnect() end) end

    local function _unhook()
        activeRod = nil; castToken = nil; isMinigameActive = false
        for _, conn in pairs(rodConnections) do
            if typeof(conn) == "RBXScriptConnection" then pcall(function() conn:Disconnect() end) end
        end
        table.clear(rodConnections)
    end
    pcall(_unhook)
    pcall(function() VirtualInputManager:SendMouseButtonEvent(0, 0, 0, false, game, 0) end)

    for _, conn in pairs(FishingConnections) do
        if conn then pcall(function() conn:Disconnect() end) end
    end
    FishingConnections = {}
    pcall(function() clearHotspotMarkers() end)
    if fishingTab then pcall(function() fishingTab:Destroy() end) end
    print("[DX8] Fishing engine cleaned.")
end

shared.DX8_Fishing_Cleanup = UnloadFishingEngine

local originalCleanup = shared.DX8_Cleanup
shared.DX8_Cleanup = function()
    UnloadFishingEngine()
    if originalCleanup then originalCleanup() end
end

-- ============================================================
-- FISHING UI
-- ============================================================
local fishingTab    = win:CreateTab("🐟 Fishing", "Automation")
local ctrlSection   = fishingTab:AddSection("Automation")
local targetSection = fishingTab:AddSection("Target Catch System")
local hotspotSection = fishingTab:AddSection("Hotspot")
local sellSection   = fishingTab:AddSection("Sell All Fish")
local utilSection   = fishingTab:AddSection("Anti-AFK")

-- ── FISH STATS ───────────────────────────────────────────────
local statsSection = fishingTab:AddSection("📊 Stats")
statFishCaught  = statsSection:AddStatCard({ Icon = "🐟", Title = "Caught",  Default = "0",      Color = Color3.fromRGB(80, 220, 120)  })
statFishRate    = statsSection:AddStatCard({ Icon = "⚡", Title = "Rate",    Default = "0/min",  Color = Color3.fromRGB(255, 200, 50)  })
statFishSession = statsSection:AddStatCard({ Icon = "⏱️", Title = "Session", Default = "0s",     Color = Color3.fromRGB(150, 211, 246) })
local fishStatusLabel = statsSection:AddLabel({ Title = "Status: Idle" })

local _fish_cframe = statFishCaught:GetFrame().Parent

local _fish_gw = Instance.new("Frame")
_fish_gw.Name                   = "FishStatGrid"
_fish_gw.Size                   = UDim2.new(1, -4, 0, 60)
_fish_gw.BackgroundTransparency = 1
_fish_gw.BorderSizePixel        = 0
_fish_gw.Parent                 = _fish_cframe

local _fish_gl = Instance.new("UIGridLayout")
_fish_gl.CellSize            = UDim2.new(0.333, -4, 0, 54)
_fish_gl.CellPadding         = UDim2.new(0, 5, 0, 0)
_fish_gl.FillDirection       = Enum.FillDirection.Horizontal
_fish_gl.HorizontalAlignment = Enum.HorizontalAlignment.Center
_fish_gl.SortOrder           = Enum.SortOrder.LayoutOrder
_fish_gl.Parent              = _fish_gw

local function _fish_mv(comp, order)
    local f = comp:GetFrame(); f.LayoutOrder = order; f.Parent = _fish_gw
end
_fish_mv(statFishCaught, 1); _fish_mv(statFishRate, 2); _fish_mv(statFishSession, 3)

local _fishSessionStart = os.clock()

task.spawn(function()
    while true do
        task.wait(0.5)
        local elapsed   = os.clock() - _fishSessionStart
        local mins      = math.floor(elapsed / 60)
        local secs      = math.floor(elapsed % 60)
        local rate      = elapsed > 0 and string.format("%.1f/min", (totalFishCaught / elapsed) * 60) or "0/min"
        local sessionStr = mins > 0 and string.format("%dm %ds", mins, secs) or string.format("%ds", secs)

        statFishCaught:Set(tostring(totalFishCaught))
        statFishRate:Set(rate)
        statFishSession:Set(sessionStr)
        fishStatusLabel:Set("Status: " .. (currentStage or "Idle"))
    end
end)

-- ── TARGET CATCH SYSTEM ──────────────────────────────────────
local idvTargetFishGoal        = 0
local idvTargetFishProgressBar = nil
local idvTargetFishManager     = nil

idvTargetFishProgressBar = targetSection:AddProgressBar({
    Title   = "Fish Catch Target Progress",
    Default = 0,
    Status  = "Unlimited",
})

idvTargetFishManager = DX8:CreateTarget({
    Goal = 0,
    OnReach = function(current, goal)
        isBotRunning = false
        isLegitFishingRunning = false
        if autoFishingToggleRef  then autoFishingToggleRef:Set(false)  end
        if legitFishingToggleRef then legitFishingToggleRef:Set(false) end
        unhookRod()
        releaseMouse()
        if idvTargetFishProgressBar then
            idvTargetFishProgressBar:SetStatus("GOAL REACHED! 🎉")
            idvTargetFishProgressBar:SetColor(Color3.fromRGB(80, 220, 120))
        end
        DX8:Notify("🎯 Target Reached!", string.format("Target %d ikan di IDV Fishing telah tercapai! Auto Fishing dihentikan.", goal), 5)
    end
})

targetSection:AddSlider({
    Title       = "Target Catch (0 = Unlimited)",
    Min         = 0,
    Max         = 500,
    Step        = 5,
    Default     = 0,
    Flag        = "IDV_TargetFish",
    Description = "Set target jumlah ikan. Auto Fishing otomatis mati jika tercapai.",
    Callback    = function(val)
        idvTargetFishGoal = val
        idvTargetFishManager:SetGoal(val)
        if val <= 0 then
            idvTargetFishProgressBar:Reset()
            idvTargetFishProgressBar:SetStatus("Unlimited")
            idvTargetFishProgressBar:SetColor(Color3.fromRGB(150, 211, 246))
        else
            local pct = math.clamp((totalFishCaught / val) * 100, 0, 100)
            idvTargetFishProgressBar:SetPercent(pct, string.format("%d/%d", totalFishCaught, val))
        end
    end
})

targetSection:AddButton({
    Title       = "↺ Reset Target Counter",
    Description = "Reset hitungan progress target pancing ke 0.",
    Callback    = function()
        totalFishCaught = 0
        idvTargetFishManager:Reset()
        idvTargetFishProgressBar:Reset()
        if idvTargetFishGoal > 0 then
            idvTargetFishProgressBar:SetStatus(string.format("0/%d", idvTargetFishGoal))
        else
            idvTargetFishProgressBar:SetStatus("Unlimited")
        end
        DX8:Notify("Target System", "Hitungan progress target pancing di-reset ke 0.", 2)
    end
})

-- ── AUTOMATION TOGGLES + CLICK SPEED ─────────────────────────
autoFishingToggleRef = ctrlSection:AddToggle({
    Title       = "Blatant (W.I.P)",
    Default     = false,
    Flag        = "BlatantFish",
    Description = "Instant catch bypass minigame pancing.",
    Tooltip     = "Menggunakan silent remote invoke. Sangat cepat tapi berisiko tinggi.",
    Callback    = function(state)
        if state and isLegitFishingRunning then
            isLegitFishingRunning = false; legitStatusPancing = "Idle"
            if legitFishingToggleRef then legitFishingToggleRef:Set(false) end
        end
        isBotRunning = state
        if state then
            currentStage = "Idle"
            task.spawn(function()
                local char    = LocalPlayer.Character
                local current = getCurrentRod()
                if current and LocalPlayer:FindFirstChildOfClass("Backpack") then
                    current.Parent = LocalPlayer.Backpack
                end
                task.wait(0.3)
                local rod = getRodFromBackpack()
                if rod and char then rod.Parent = char end
                task.wait(0.5)
                startFishingEngine()
            end)
        else
            unhookRod(); releaseMouse()
        end
    end
})

legitFishingToggleRef = ctrlSection:AddToggle({
    Title       = "Legit Fishing",
    Default     = false,
    Flag        = "LegitFish",
    Description = "Pancing otomatis dengan input mouse virtual.",
    Tooltip     = "Memainkan minigame secara legit dengan melacak koordinat bar pancing (sangat aman).",
    Callback    = function(state)
        if state and isBotRunning then
            isBotRunning = false; unhookRod(); releaseMouse()
            if autoFishingToggleRef then autoFishingToggleRef:Set(false) end
        end
        isLegitFishingRunning = state
        if state then task.spawn(startLegitFishingEngine) else legitStatusPancing = "Idle" end
    end
})

-- Click Speed slider — sets how fast the minigame gets clicked
ctrlSection:AddSlider({
    Title       = "Click Speed (CPS)",
    Min         = 1,
    Max         = 10,
    Step        = 1,
    Default     = 5,
    Flag        = "FishClickCPS",
    Description = "Kecepatan klik saat minigame pancing (clicks per second). Lebih tinggi = lebih agresif.",
    Tooltip     = "Default 1 CPS. Naikkan jika bar sering turun, turunkan untuk terlihat lebih legit.",
    Callback    = function(v)
        Config.CLICK_INTERVAL = 1 / v
    end
})

-- ── HOTSPOT ──────────────────────────────────────────────────
hotspotStatusLabel = hotspotSection:AddLabel({ Title = "Status: Nonaktif" })

hotspotSection:AddDropdown({
    Title       = "Mode Tampilan",
    Description = "Pilih jenis marker yang ditampilkan di dunia game.",
    Tooltip     = "All Active: semua zona + highlight nearest | Nearest Only: 1 zona terdekat | All Exist: peta semua zona (abu-abu).",
    Flag        = "HotspotDisplayMode",
    Default     = "Show All Active Hotspot",
    Options     = {
        "Show All Active Hotspot",
        "Show Nearest Hotspot",
        "All Hotspot Exist",
    },
    Callback    = function(selected)
        if selected == "Show All Active Hotspot" then
            hotspotDisplayMode = "all_active"
        elseif selected == "Show Nearest Hotspot" then
            hotspotDisplayMode = "nearest"
        elseif selected == "All Hotspot Exist" then
            hotspotDisplayMode = "all_exist"
        end
        if hotspotLockEnabled then
            local count = updateHotspotMarkers()
            lastHotspotResult = string.format("Mode: %s (%d zona)", selected, count)
            if hotspotStatusLabel then
                pcall(function() hotspotStatusLabel:SetTitle("Status: " .. lastHotspotResult) end)
            end
        end
    end,
})

hotspotSection:AddToggle({
    Title       = "Hotspot Lock",
    Default     = false,
    Flag        = "HotspotLock",
    Description = "Cast otomatis diarahkan ke zona ikan terbaik.",
    Tooltip     = "Saat aktif: karakter menghadap hotspot sebelum cast, umpan di-snap ke zona saat mendarat.",
    Callback    = function(state)
        hotspotLockEnabled = state
        if state then
            local count = updateHotspotMarkers()
            if count > 0 then
                DX8:Notify("Hotspot Lock", string.format("%d zona ditemukan & ditandai!", count), 3)
                lastHotspotResult = string.format("%d zona aktif", count)
            else
                DX8:Notify("Hotspot Lock", "Tidak ada zona ditemukan. Coba Refresh.", 3)
                lastHotspotResult = "Tidak ada zona"
            end
        else
            clearHotspotMarkers()
            lastHotspotResult = "Nonaktif"
        end
        if hotspotStatusLabel then
            pcall(function() hotspotStatusLabel:SetTitle("Status: " .. lastHotspotResult) end)
        end
    end,
})

hotspotSection:AddButton({
    Title       = "Refresh Markers",
    Description = "Scan ulang FishingZone dan perbarui marker sesuai mode aktif.",
    Callback    = function()
        local count = updateHotspotMarkers()
        lastHotspotResult = string.format("%d zona (%s)", count, hotspotDisplayMode)
        if hotspotStatusLabel then
            pcall(function() hotspotStatusLabel:SetTitle("Status: " .. lastHotspotResult) end)
        end
        DX8:Notify("Hotspot", string.format("%d zona ditemukan, marker diperbarui!", count), 2)
    end,
})

hotspotSection:AddButton({
    Title       = "Clear Markers",
    Description = "Hapus semua marker visual dari workspace.",
    Callback    = function()
        clearHotspotMarkers()
        lastHotspotResult = "Marker dihapus"
        if hotspotStatusLabel then
            pcall(function() hotspotStatusLabel:SetTitle("Status: Marker dihapus") end)
        end
        DX8:Notify("Hotspot", "Semua marker dihapus.", 2)
    end,
})

hotspotSection:AddToggle({
    Title    = "Fishing Hotspot ESP / Chams",
    Default  = false,
    Flag     = "FishingHotspotESP",
    Callback = function(v)
        if _G.IDV_ESP and _G.IDV_ESP.SetFishingESP then
            _G.IDV_ESP.SetFishingESP(v)
        end
    end
})

-- ── SELL ALL FISH ─────────────────────────────────────────────
local autoSellFishLoop     = false
local autoSellFishInterval = 180
local autoSellFishThread   = nil

local function startAutoSellFishLoop()
    if autoSellFishThread then task.cancel(autoSellFishThread) end
    autoSellFishThread = task.spawn(function()
        while autoSellFishLoop and isScriptLoaded do
            task.wait(autoSellFishInterval)
            if not autoSellFishLoop or not isScriptLoaded then break end
            if _G.IDV_AutoSell and _G.IDV_AutoSell.SellFish then
                DX8:Notify("Auto Sell Fish", "Memulai auto sell ikan interval...", 3)
                _G.IDV_AutoSell.SellFish(function(success, serverMsg)
                    if serverMsg and serverMsg ~= "" then
                        local title = success and "Auto Sell Fish Success" or "Auto Sell Fish"
                        DX8:Notify(title, serverMsg, 4)
                    end
                end)
            end
        end
    end)
end

sellSection:AddButton({
    Title       = "🚶 Walk & Sell All Fish (FishShop NPC)",
    Description = "Pathfind dan berjalan ke FishShop NPC untuk menjual semua ikan secara aman.",
    Callback    = function()
        DX8:Notify("Auto Sell", "Berjalan ke FishShop NPC...", 3)
        if _G.IDV_AutoSell and _G.IDV_AutoSell.SellFish then
            _G.IDV_AutoSell.SellFish(function(success, serverMsg)
                if serverMsg and serverMsg ~= "" then
                    local title = success and "Auto Sell Fish Success" or "Auto Sell Fish"
                    DX8:Notify(title, serverMsg, 4)
                elseif success then
                    DX8:Notify("Auto Sell", "Sukses menjual semua ikan di FishShop!", 3)
                else
                    DX8:Notify("Auto Sell", "Selesai di area FishShop.", 3)
                end
            end)
        end
    end
})

sellSection:AddToggle({
    Title       = "Auto Sell Fish Loop",
    Default     = false,
    Flag        = "FishAutoSellLoop",
    Description = "Otomatis berjalan dan menjual ikan ke FishShop secara berkala.",
    Callback    = function(v)
        autoSellFishLoop = v
        if v then
            DX8:Notify("Auto Sell Fish", "Auto sell ikan interval diaktifkan (" .. autoSellFishInterval .. "s)", 3)
            startAutoSellFishLoop()
        else
            if autoSellFishThread then task.cancel(autoSellFishThread); autoSellFishThread = nil end
            DX8:Notify("Auto Sell Fish", "Auto sell ikan interval dimatikan.", 2)
        end
    end
})

sellSection:AddSlider({
    Title       = "Sell Fish Interval (s)",
    Min         = 30,
    Max         = 600,
    Step        = 30,
    Default     = 180,
    Flag        = "FishSellInterval",
    Description = "Interval jeda waktu (detik) untuk menjual ikan.",
    Callback    = function(v)
        autoSellFishInterval = v
        if autoSellFishLoop then startAutoSellFishLoop() end
    end
})

-- ── SELL TP DELAY ─────────────────────────────────────────────
sellSection:AddSlider({
    Title       = "TP Delay",
    Min         = 0,
    Max         = 50,
    Step        = 1,
    Default     = 20,
    Flag        = "FishingTpDelay",
    Description = "Waktu tunggu return teleport (satuan 0.1 detik).",
    Tooltip     = "20 = 2.0 detik jeda pengaman.",
    Callback    = function(val)
        tpReturnStreamWait = val / 10
    end
})

-- ── UTIL (ANTI-AFK / ROD SHOP) ────────────────────────────────
local rodShopToggle = nil

rodShopToggle = utilSection:AddToggle({
    Title       = "Open Rod Shop",
    Default     = false,
    Flag        = "OpenRodShop",
    Description = "Buka UI toko pancing dari mana saja.",
    Tooltip     = "Sinkronisasi status toggle secara langsung dengan status UI game yang asli.",
    Callback    = function(state)
        local RodShop           = PlayerGui:FindFirstChild("RodShop")
        local RodShopController = RodShop and RodShop:FindFirstChild("RodShopUIController")
        if RodShopController then
            if state then
                local ShowFunction = RodShopController:FindFirstChild("ShowFunction")
                if ShowFunction and (ShowFunction:IsA("BindableFunction") or ShowFunction:IsA("RemoteFunction")) then
                    pcall(function() ShowFunction:Invoke(false) end)
                end
            else
                local HideFunction = RodShopController:FindFirstChild("HideFunction")
                if HideFunction then pcall(function() HideFunction:Invoke() end) end
            end
        else
            if state then
                DX8:Notify("Rod Shop Error", "UI Rod Shop belum siap atau tidak ditemukan!", 3)
                if rodShopToggle then rodShopToggle:Set(false) end
            end
        end
    end
})

task.spawn(function()
    local RodShop = PlayerGui:WaitForChild("RodShop", 15)
    if RodShop and RodShop:IsA("ScreenGui") then
        local function syncVisuals(isVisible)
            if rodShopToggle and rodShopToggle:Get() ~= isVisible then
                pcall(function() rodShopToggle:Set(isVisible) end)
            end
        end
        local guiConn = RodShop:GetPropertyChangedSignal("Enabled"):Connect(function()
            syncVisuals(RodShop.Enabled)
        end)
        table.insert(FishingConnections, guiConn)
        syncVisuals(RodShop.Enabled)
    end
end)

-- ============================================================
-- SAVE MANAGER
-- ============================================================
pcall(function()
    local ThemeManager = (DX8 and DX8.Theme) or nil
    local SaveManager  = nil
    local okSave, resSave = pcall(function() return loadstring(readfile("DX8/DX8Library/SaveManager.lua"))() end)
    if okSave and resSave then SaveManager = resSave end

    if ThemeManager and ThemeManager.Init then pcall(function() ThemeManager:Init(DX8) end) end

    if not SaveManager then
        warn("[DX8] SaveManager failed to load!")
        return
    end

    SaveManager:Init()

    if _G.DX8_Toggles then
        for name, obj in pairs(_G.DX8_Toggles) do SaveManager:BindToggle(name, obj) end
    end
    if _G.DX8_Sliders then
        for name, obj in pairs(_G.DX8_Sliders) do SaveManager:BindSlider(name, obj) end
    end
    if autoFishingToggleRef  then SaveManager:BindToggle("AutoFish",  autoFishingToggleRef)  end
    if legitFishingToggleRef then SaveManager:BindToggle("LegitFish", legitFishingToggleRef) end

    local configTab  = win:CreateTab("Settings", "Settings")
    local configSec  = configTab:AddSection("Save Manager")

    local configNameBox = configSec:AddTextBox({ Title = "Config Name", Placeholder = "e.g. default", Callback = function() end })

    local existingConfigs = SaveManager:GetConfigs()
    local configDrop = configSec:AddDropdown({
        Title    = "Load Config",
        List     = #existingConfigs > 0 and existingConfigs or {"(none)"},
        Default  = existingConfigs[1] or "(none)",
        Callback = function() end
    })

    configSec:AddButton({
        Title    = "💾 Save Config",
        Callback = function()
            local name = configNameBox:Get()
            if not name or name == "" then
                DX8:Notify("Save Manager", "Isi nama config dulu!", 3)
                return
            end
            local ok, msg = SaveManager:Save(name)
            if ok then
                DX8:Notify("Save Manager", "Config '" .. name .. "' berhasil disimpan! ✅", 3)
                local fresh = SaveManager:GetConfigs()
                if configDrop.Refresh then configDrop:Refresh(#fresh > 0 and fresh or {"(none)"}) end
            else
                DX8:Notify("Save Manager", "Gagal simpan: " .. tostring(msg), 4)
            end
        end
    })

    configSec:AddButton({
        Title    = "📂 Load Config",
        Callback = function()
            local name = configDrop:Get()
            if not name or name == "" or name == "(none)" then
                DX8:Notify("Save Manager", "Pilih config dulu dari dropdown!", 3)
                return
            end
            local ok, msg = SaveManager:Load(name)
            if ok then
                DX8:Notify("Save Manager", "Config '" .. name .. "' berhasil di-load! ✅", 3)
            else
                DX8:Notify("Save Manager", "Gagal load: " .. tostring(msg), 4)
            end
        end
    })

    configSec:AddButton({
        Title    = "🗑️ Delete Config",
        Callback = function()
            local name = configDrop:Get()
            if not name or name == "" or name == "(none)" then
                DX8:Notify("Save Manager", "Pilih config yang mau dihapus!", 3)
                return
            end
            local path = SaveManager.Folder .. "/" .. name .. ".json"
            if isfile and isfile(path) then
                pcall(delfile, path)
                DX8:Notify("Save Manager", "Config '" .. name .. "' dihapus!", 3)
                local fresh = SaveManager:GetConfigs()
                if configDrop.Refresh then configDrop:Refresh(#fresh > 0 and fresh or {"(none)"}) end
            else
                DX8:Notify("Save Manager", "File tidak ditemukan!", 3)
            end
        end
    })

    task.delay(1.5, function()
        local ok, _ = SaveManager:Load("default")
        if ok then DX8:Notify("Save Manager", "Auto-loaded config 'default'!", 2) end
    end)

    shared.DX8_SaveManager = SaveManager
end)