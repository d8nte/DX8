-- ── SCRIPT CLEANUP ON RE-EXECUTION ───────────────────────────────────────────
if shared.DX8_Mining_Cleanup then
    pcall(shared.DX8_Mining_Cleanup)
end

local MiningConnections = {}
local function AddConn(conn)
    table.insert(MiningConnections, conn)
    return conn
end

-- ── DX8 BOOTSTRAP ─────────────────────────────────────────────────────────────
local DX8 = _G.DX8_Library
if not DX8 then error("[Mining] DX8 Library not found — execute DX8Library.lua first.") end
local win = _G.DX8_MainWindow
if not win then error("[DX8] Main Window not found!") end

-- ── SERVICES ──────────────────────────────────────────────────────────────────
local Players            = game:GetService("Players")
local RunService         = game:GetService("RunService")
local UserInputService   = game:GetService("UserInputService")
local PathfindingService = game:GetService("PathfindingService")

local LocalPlayer = Players.LocalPlayer
local PlayerGui   = LocalPlayer:WaitForChild("PlayerGui")

-- ── CONFIG ────────────────────────────────────────────────────────────────────
local CFG = {
    -- Mining
    SEARCH_RADIUS    = 40,      -- studs: ore must be inside this to trigger
    LOOP_DELAY       = 0.8,     -- seconds between main loop ticks
    HIT_GAP          = 0.12,    -- seconds debounce between minigame hits
    SAFE_ZONE_PCT    = 0.05,    -- fraction of bar zone that counts as "in zone"
    WATCHDOG_TIME    = 3,       -- seconds before unlocking if mining UI never opens

    -- Walk
    AUTO_WALK        = true,
    WALK_RADIUS      = 2000,    -- studs: max range to look for distant ores (covers entire map)
    WALK_SPEED       = 32,      -- WalkSpeed while walking (Roblox default = 16)
    NAV_MODE         = "Smart", -- "Smart" (PathfindingService) or "Direct"
    DETECT_INTERVAL  = 0.15,    -- seconds: how fast we check for ore WHILE walking

    -- Ore filter
    HOTSPOT_MODE     = "Prioritize Hotspot", -- "Prioritize Hotspot", "Only Hotspot", "All Ores", "Only Normal"

    -- Sell filter: ore types to KEEP (not sell)
    KEEP_ORES        = {},  -- e.g. {"Mythril","Uranium","Void"}

    -- Auto Sell
    AUTO_SELL        = false,   -- auto sell loop enable
    SELL_INTERVAL    = 180,     -- seconds between auto sell checks

    -- Visual
    SHOW_RADIUS      = false,

    -- Misc
    DEBUG            = false,
}
_G.Mining_CFG = CFG

-- ── STATE ─────────────────────────────────────────────────────────────────────
local running      = false    -- auto-mine loop on/off
local busy         = false    -- currently in a mining minigame session
local walking      = false    -- walk thread running
local pausedForSell= false    -- paused temporarily during sell workflow
local status       = "Idle"
local totalMined   = 0
local totalFailed  = 0
local sessionToken = nil
local mainThread   = nil
local walkThread   = nil
local autoSellThread = nil

local function log(...) if CFG.DEBUG then print("[Mining]", ...) end end

-- Clear stale hook-guard attributes from any prior execution
do
    local function clearTool(parent)
        if not parent then return end
        for _, v in ipairs(parent:GetChildren()) do
            if v:IsA("Tool") and (v:FindFirstChild("Mine") or v:GetAttribute("IsPickaxe")) then
                pcall(function() v:SetAttribute("_DX8TokenHooked",  nil) end)
                pcall(function() v:SetAttribute("_DX8ResultHooked", nil) end)
            end
        end
    end
    clearTool(LocalPlayer and LocalPlayer.Character)
    clearTool(LocalPlayer and LocalPlayer:FindFirstChild("Backpack"))
end

-- ── HELPERS: ORE CONTAINERS ───────────────────────────────────────────────────
local function getContainer()
    if _G.IDV_Map and _G.IDV_Map.GetMiningContainer then
        local c = _G.IDV_Map.GetMiningContainer()
        if c then return c end
    end
    local main = workspace:FindFirstChild("Main")
    if main and main:FindFirstChild("ActiveMiningStones") then
        return main.ActiveMiningStones
    end
    local rsMain = game:GetService("ReplicatedStorage"):FindFirstChild("Main")
    return rsMain and rsMain:FindFirstChild("ActiveMiningStones")
end

local function getStonePos(stone)
    if stone:IsA("Model") then
        local cf = stone:GetBoundingBox()
        return cf.Position
    elseif stone:IsA("BasePart") then
        return stone.Position
    end
    return nil
end

local function isHotspot(stone)
    if not stone then return false end
    -- The game explicitly sets attribute "IsHotspot" = true on hotspot stones
    local attr = stone:GetAttribute("IsHotspot")
    if attr ~= nil then
        return attr == true
    end
    -- Fallback: name-based detection
    local name = stone.Name:lower()
    return name:find("hotspot") ~= nil or name:find("hot") ~= nil
end

local function isAllowed(stone)
    if not stone then return false end
    -- Basic check: must have a Position or be a Model
    if not (stone:IsA("BasePart") or stone:IsA("Model")) then return false end
    -- Hotspot mode filter
    local mode = CFG.HOTSPOT_MODE or "Prioritize Hotspot"
    if mode == "Only Hotspot" then
        return isHotspot(stone)
    elseif mode == "Only Normal" then
        return not isHotspot(stone)
    end
    -- "All Ores" and "Prioritize Hotspot" — accept everything
    return true
end

local function findOre(maxRadius)
    local char = LocalPlayer.Character
    local hrp  = char and char:FindFirstChild("HumanoidRootPart")
    if not hrp then return nil, nil, nil end
    local container = getContainer()
    if not container then return nil, nil, nil end

    local bestHotDist,  bestHotPos,  bestHotStone  = maxRadius, nil, nil
    local bestNormDist, bestNormPos, bestNormStone = maxRadius, nil, nil
    local bestAnyDist,  bestAnyPos,  bestAnyStone  = maxRadius, nil, nil

    for _, stone in ipairs(container:GetChildren()) do
        if isAllowed(stone) then
            local pos = getStonePos(stone)
            if pos then
                local d = (hrp.Position - pos).Magnitude
                if d < maxRadius then
                    if d < bestAnyDist then
                        bestAnyDist, bestAnyPos, bestAnyStone = d, pos, stone
                    end
                    if isHotspot(stone) then
                        if d < bestHotDist then
                            bestHotDist, bestHotPos, bestHotStone = d, pos, stone
                        end
                    else
                        if d < bestNormDist then
                            bestNormDist, bestNormPos, bestNormStone = d, pos, stone
                        end
                    end
                end
            end
        end
    end

    local mode = CFG.HOTSPOT_MODE or "Prioritize Hotspot"

    if mode == "Only Hotspot" then
        return bestHotStone, bestHotDist, bestHotPos
    elseif mode == "Only Normal" then
        return bestNormStone, bestNormDist, bestNormPos
    elseif mode == "All Ores" then
        return bestAnyStone, bestAnyDist, bestAnyPos
    else
        -- "Prioritize Hotspot" (Default):
        -- Prefer Hotspot if found within radius; fallback to closest Normal ore
        if bestHotStone then
            return bestHotStone, bestHotDist, bestHotPos
        end
        return bestNormStone, bestNormDist, bestNormPos
    end
end

-- ── HELPERS: PICKAXE ──────────────────────────────────────────────────────────
local function findPickaxe()
    local char = LocalPlayer.Character
    local bp   = LocalPlayer:FindFirstChild("Backpack")
    local function check(parent)
        if not parent then return nil end
        for _, v in ipairs(parent:GetChildren()) do
            if v:IsA("Tool") and (v:FindFirstChild("Mine") or v:GetAttribute("IsPickaxe")) then
                return v
            end
        end
    end
    return check(char) or check(bp)
end

local function equip(pickaxe)
    local char = LocalPlayer.Character
    if not char or pickaxe.Parent == char then return end
    local hum = char:FindFirstChildOfClass("Humanoid")
    if hum then hum:EquipTool(pickaxe) end
end

-- ── TARGET STATE (forward-declared — hookToken closure needs these) ───────────
local idvTargetMineGoal        = 0
local idvTargetMineProgressBar = nil
local idvTargetMineManager     = nil

-- Status stat cards (forward-declared; assigned in the UI section below)
local statTotal    = nil   -- total attempts (mined + failed)
local statMined    = nil   -- successful mines
local statFailed   = nil   -- failed mines
local statRate     = nil   -- success rate %
local statusBarLbl = nil   -- status text label inside the hand-built status bar

-- Color constants (used in hookToken and the UI section)
local _GREEN = Color3.fromRGB(80,  220, 120)
local _RED   = Color3.fromRGB(220, 90,  90)
local _BLUE  = Color3.fromRGB(100, 195, 255)

-- ── TOKEN ─────────────────────────────────────────────────────────────────────
local function hookToken(pickaxe)
    if not pickaxe then return end
    local ev = pickaxe:FindFirstChild("ToolReady")
    if ev then
        if not pickaxe:GetAttribute("_DX8TokenHooked") then
            pickaxe:SetAttribute("_DX8TokenHooked", true)
            ev.OnClientEvent:Connect(function(tok)
                sessionToken = tok
                log("token received:", tostring(tok))
            end)
        end
    end

    local mineResult = pickaxe:FindFirstChild("MineResult")
    if mineResult and not pickaxe:GetAttribute("_DX8ResultHooked") then
        pickaxe:SetAttribute("_DX8ResultHooked", true)
        mineResult.OnClientEvent:Connect(function(result)
            -- Server sends a table; CanMine=true means ore successfully mined
            local success = type(result) == "table" and result.CanMine == true
            if success then
                totalMined = totalMined + 1
                -- Target manager
                if idvTargetMineManager then idvTargetMineManager:Set(totalMined) end
                if idvTargetMineProgressBar then
                    if idvTargetMineGoal > 0 then
                        local pct = math.clamp((totalMined / idvTargetMineGoal) * 100, 0, 100)
                        idvTargetMineProgressBar:SetPercent(pct, string.format("%d/%d", totalMined, idvTargetMineGoal))
                    else
                        idvTargetMineProgressBar:SetStatus(tostring(totalMined) .. " mined")
                    end
                end
                -- Stat cards — drive from authoritative counters, flash green
                if statTotal  then statTotal:Set(totalMined + totalFailed) end
                if statMined  then statMined:Set(totalMined); statMined:Flash(_GREEN) end
                if CFG.DEBUG and type(result) == "table" then
                    log(string.format("Mined: %s [%s] $%d | total: %d",
                        result.OreName or "?", result.Rarity or "?",
                        result.Price or 0, totalMined))
                end
                log("MineResult: SUCCESS, total:", totalMined)
            else
                totalFailed = totalFailed + 1
                -- Stat cards — drive from authoritative counters, flash red
                if statTotal  then statTotal:Set(totalMined + totalFailed) end
                if statFailed then statFailed:Set(totalFailed); statFailed:Flash(_RED) end
                log("MineResult: FAILED, total:", totalFailed)
            end
        end)
    end
end

local function ensureToken()
    local p = findPickaxe()
    if not p then return end
    hookToken(p)
    if p.Parent ~= LocalPlayer.Character then
        equip(p)
    end
    if not sessionToken then
        task.spawn(function()
            local char = LocalPlayer.Character
            local hum  = char and char:FindFirstChildOfClass("Humanoid")
            if hum and p then
                hum:UnequipTools()
                task.wait(0.2)
                hum:EquipTool(p)
                hookToken(p)
            end
        end)
    end
end

-- Auto-hook whenever pickaxe enters character or backpack
AddConn(LocalPlayer.CharacterAdded:Connect(function(char)
    sessionToken = nil
    task.wait(1)
    ensureToken()
end))

task.spawn(function()
    -- Hook on backpack adds
    local bp = LocalPlayer:WaitForChild("Backpack", 5)
    if bp then
        AddConn(bp.ChildAdded:Connect(function(child)
            if child:IsA("Tool") and (child:FindFirstChild("Mine") or child:GetAttribute("IsPickaxe")) then
                task.wait(0.2)
                hookToken(child)
            end
        end))
    end
    -- Hook current pickaxe immediately
    task.wait(0.5)
    ensureToken()
end)

-- ── WALK ENGINE ───────────────────────────────────────────────────────────────
local _origSpeed   = nil
local _walkTarget  = nil
local _oreScanner  = nil

local function setSpeed(spd)
    local char = LocalPlayer.Character
    local hum  = char and char:FindFirstChildOfClass("Humanoid")
    if not hum then return end
    pcall(function() hum.WalkSpeed = spd end)
end
local _jumpConn = nil  -- jump detector connection, cleaned up by stopWalk

local function stopWalk()
    walking = false
    _walkTarget = nil
    if _G.IDV_Pathfinding and _G.IDV_Pathfinding.Stop then
        pcall(_G.IDV_Pathfinding.Stop)
    end
    if walkThread  then task.cancel(walkThread);  walkThread  = nil end
    if _oreScanner then pcall(function() _oreScanner:Disconnect() end); _oreScanner = nil end
    if _origSpeed  then setSpeed(_origSpeed);     _origSpeed  = nil end
    local char = LocalPlayer.Character
    local hum  = char and char:FindFirstChildOfClass("Humanoid")
    local hrp  = char and char:FindFirstChild("HumanoidRootPart")
    if hum and hrp then pcall(function() hum:MoveTo(hrp.Position) end) end
end

-- Test coordinate grabbed live (city map crevice, FloorMaterial=Air)
local _TEST_PIT_POS = Vector3.new(367.160, 84.118, 5906.909)

-- Flawless walk engine using IDV_pathfinding module:
-- 1. Delegates path creation, waypoint iteration, and wall collision stuck-jump to IDV_pathfinding.lua
-- 2. Parallel RunService ore scanner — interrupts walk instantly when ore enters SEARCH_RADIUS
local function startWalk(targetPos)
    stopWalk()

    local char = LocalPlayer.Character
    local hrp  = char and char:FindFirstChild("HumanoidRootPart")
    local hum  = char and char:FindFirstChildOfClass("Humanoid")
    if not (hrp and hum) then return end

    if _origSpeed == nil then _origSpeed = hum.WalkSpeed end
    setSpeed(CFG.WALK_SPEED)
    walking     = true
    _walkTarget = targetPos

    -- ── ORE SCANNER ──────────────────────────────────────────────────────────
    local _scanClock = os.clock()
    _oreScanner = RunService.Heartbeat:Connect(function()
        if not walking or busy or not running then
            if _oreScanner then _oreScanner:Disconnect(); _oreScanner = nil end
            return
        end
        if os.clock() - _scanClock < CFG.DETECT_INTERVAL then return end
        _scanClock = os.clock()
        local s, _, p = findOre(CFG.SEARCH_RADIUS)
        if s and p then
            stopWalk()
        end
    end)

    -- ── DELEGATE TO ADVANCED PATHFINDING MODULE ──────────────────────────────
    if _G.IDV_Pathfinding and _G.IDV_Pathfinding.WalkTo then
        _G.IDV_Pathfinding.WalkTo(targetPos, {
            speed           = CFG.WALK_SPEED,
            agentRadius     = 3.0,
            agentJumpHeight = 14.0,
        })
    end
end


-- ── RADIUS VISUAL ─────────────────────────────────────────────────────────────
local _rFill, _rBorder, _rAdorn = nil, nil, nil
local _ringThread = nil
local RING_COLOR = Color3.fromRGB(100, 195, 255)

local function killRing()
    for _, p in ipairs({_rFill, _rBorder, _rAdorn}) do
        if p then pcall(function() p:Destroy() end) end
    end
    _rFill, _rBorder, _rAdorn = nil, nil, nil

    -- Clean any leftover ring parts in workspace from previous script runs
    pcall(function()
        for _, child in ipairs(workspace:GetChildren()) do
            if child.Name == "DX8_RFill" or child.Name == "DX8_RBorder" or child.Name == "DX8_RAdorn" then
                child:Destroy()
            end
        end
    end)
end

-- Clean stray ring parts on script load
killRing()

local function makeDisk(name, r, trans)
    local p = Instance.new("Part")
    p.Name, p.Anchored, p.CanCollide, p.CanQuery = name, true, false, false
    p.CanTouch, p.CastShadow = false, false
    p.Transparency, p.Material = trans, Enum.Material.Neon
    p.Color, p.Shape = RING_COLOR, Enum.PartType.Cylinder
    p.Size   = Vector3.new(0.12, r * 2, r * 2)
    p.Parent = workspace
    return p
end

local function buildRing(r)
    killRing()
    _rFill   = makeDisk("DX8_RFill",   r,        0.97)
    _rBorder = makeDisk("DX8_RBorder", r + 0.8,  0.5)
    _rAdorn  = Instance.new("SelectionBox")
    _rAdorn.Name = "DX8_RAdorn"
    _rAdorn.Color3, _rAdorn.LineThickness  = RING_COLOR, 0.04
    _rAdorn.SurfaceTransparency, _rAdorn.Adornee = 1, _rBorder
    _rAdorn.Parent = workspace
end

local _lastRingR = 0
if _ringThread then task.cancel(_ringThread) end
_ringThread = task.spawn(function()
    local myExecId = shared.DX8_CurrentExecutionID
    while shared.DX8_CurrentExecutionID == myExecId do
        task.wait(0.03)
        if CFG.SHOW_RADIUS then
            local char = LocalPlayer.Character
            local hrp  = char and char:FindFirstChild("HumanoidRootPart")
            if hrp then
                local r = CFG.SEARCH_RADIUS
                if not _rBorder or not _rBorder.Parent or math.abs(r - _lastRingR) > 0.5 then
                    buildRing(r)
                    _lastRingR = r
                end
                local cf = CFrame.new(hrp.Position - Vector3.new(0, 3.1, 0))
                         * CFrame.Angles(0, 0, math.pi / 2)
                if _rFill   then _rFill.CFrame   = cf end
                if _rBorder then _rBorder.CFrame = cf end
            end
        elseif _rBorder then
            killRing()
        end
    end
    killRing()
end)

-- ── MINING UI HOOK ────────────────────────────────────────────────────────────
local function hookMiningUI(gui)
    local PreHolder  = gui:FindFirstChild("PreMiningHolder")
    local MineHolder = gui:FindFirstChild("MiningHolder")
    if not (PreHolder and MineHolder) then return end

    local DragBtn   = PreHolder:FindFirstChild("DragButton")
    local TargetFrm = PreHolder:FindFirstChild("TargetFrame")
    local DragDet   = DragBtn and DragBtn:FindFirstChild("UIDragDetector")
    local MineFrm   = MineHolder:FindFirstChild("MiningFrame")
    local BarCont   = MineFrm and MineFrm:FindFirstChild("BarContainer")
    local Bar       = BarCont and BarCont:FindFirstChild("Bar")
    local Point     = BarCont and BarCont:FindFirstChild("Point")
    local InfoLabel = MineFrm and MineFrm:FindFirstChild("InfoLabel")

    if not (DragBtn and TargetFrm and DragDet and Bar and Point) then
        warn("[Mining] missing UI elements in", gui.Name)
        return
    end

    -- Find registerHit via upvalue scan
    local registerHitFn = nil
    local function scanHit()
        if not getconnections or not getupvalues then return nil end
        local ok, conns = pcall(getconnections, UserInputService.InputBegan)
        if not ok then return nil end
        for _, c in ipairs(conns) do
            local fn = c.Function
            if type(fn) ~= "function" then continue end
            local ok2, ups = pcall(getupvalues, fn)
            if not ok2 then continue end
            local hasPoint = false
            for _, v in pairs(ups) do if v == Point then hasPoint = true; break end end
            if not hasPoint then continue end
            for _, v in pairs(ups) do
                if type(v) ~= "function" then continue end
                local ok3, inner = pcall(getupvalues, v)
                if not ok3 then continue end
                local hasGui, hasRemote = false, false
                for _, iv in pairs(inner) do
                    if typeof(iv) == "Instance" then
                        if iv:IsA("GuiObject") then hasGui = true end
                        if iv:IsA("RemoteFunction") or iv:IsA("RemoteEvent") then hasRemote = true end
                    end
                end
                if hasGui and hasRemote then return v end
            end
        end
        return nil
    end
    registerHitFn = scanHit()

    local VIM = game:GetService("VirtualInputManager")
    local hitDebounce = false
    local function doHit()
        if hitDebounce then return end
        hitDebounce = true
        task.delay(CFG.HIT_GAP, function() hitDebounce = false end)

        if registerHitFn then
            local ok, err = pcall(registerHitFn)
            if ok then return end
            registerHitFn = scanHit()
            if registerHitFn then pcall(registerHitFn); return end
        end

        local abs  = Point.AbsolutePosition
        local sz   = Point.AbsoluteSize
        local px   = math.floor(abs.X + sz.X * 0.5)
        local py   = math.floor(abs.Y + sz.Y * 0.5)
        pcall(function()
            VIM:SendMouseButtonEvent(px, py, 0, true,  game, 1)
            VIM:SendMouseButtonEvent(px, py, 0, false, game, 1)
        end)
    end

    -- Fire MinigameOpened if possible
    local px = findPickaxe()
    if px and sessionToken then
        local ev = px:FindFirstChild("MinigameOpened")
        if ev then task.spawn(function() pcall(function() ev:FireServer(sessionToken) end) end) end
    end

    log("hooked UI:", gui.Name)

    local preHandled = false
    local counted    = false
    local conn, roundConn

    conn = RunService.Heartbeat:Connect(function()
        if not running then
            conn:Disconnect()
            if roundConn then roundConn:Disconnect() end
            busy = false
            return
        end
        if not gui.Parent then
            conn:Disconnect()
            if roundConn then roundConn:Disconnect() end
            return
        end

        -- Phase 1: PreMining — drag button to target
        if PreHolder.Visible and DragDet.Enabled then
            status = "PreMining"
            if not preHandled then
                preHandled = true
                task.spawn(function()
                    DragBtn.Position = UDim2.new(
                        TargetFrm.Position.X.Scale, TargetFrm.Position.X.Offset,
                        TargetFrm.Position.Y.Scale, TargetFrm.Position.Y.Offset
                    )
                    RunService.Heartbeat:Wait()
                    pcall(firesignal, DragDet.DragStart)
                    task.wait(0.02)
                    pcall(firesignal, DragDet.DragContinue)
                    repeat task.wait()
                    until not gui.Parent or MineHolder.Visible or not PreHolder.Visible
                    preHandled = false
                end)
            end

        -- Phase 2: Minigame — hit the zone
        elseif MineHolder.Visible then
            status = "Mining ⛏️"

            -- Hit detection (result counted via MineResult RemoteEvent in hookToken)
            local marker = Point.Position.X.Scale
            local center = Bar.Position.X.Scale
            local half   = Bar.Size.X.Scale / 2
            local safe   = half * CFG.SAFE_ZONE_PCT
            if marker >= center - safe and marker <= center + safe then
                doHit()
            end
        end
    end)

    -- Refresh multipliers each round
    roundConn = gui:GetAttributeChangedSignal("CurrentRound"):Connect(function()
        local p2 = findPickaxe()
        if p2 and sessionToken then
            local rf = p2:FindFirstChild("RefreshMultipliers")
            if rf then pcall(function() rf:FireServer(sessionToken) end) end
        end
    end)

    -- On GUI close
    gui.Destroying:Connect(function()
        conn:Disconnect()
        if roundConn then roundConn:Disconnect() end
        task.wait(0.3)
        busy = false
        counted = false
        status = "Idle"
        log("session done")
    end)
end

-- Watcher: hook mining GUI as soon as it appears
AddConn(PlayerGui.ChildAdded:Connect(function(child)
    RunService.Heartbeat:Wait()
    if child:FindFirstChild("PreMiningHolder") then
        busy = true
        hookMiningUI(child)
    end
end))
for _, g in ipairs(PlayerGui:GetChildren()) do
    if g:FindFirstChild("PreMiningHolder") then
        busy = true
        hookMiningUI(g)
    end
end

-- ── TRIGGER ORE ───────────────────────────────────────────────────────────────
-- Walk character close to stone, then invoke Mine remote
local function triggerOre(stone, stonePos)
    local pickaxe = findPickaxe()
    if not pickaxe then log("no pickaxe"); busy = false; return end

    -- Equip only if not already in character hands
    local char = LocalPlayer.Character
    local wasInBackpack = pickaxe.Parent ~= char
    equip(pickaxe)
    -- Wait for server to register the tool as equipped
    if wasInBackpack then
        task.wait(0.5)
    end

    -- Re-grab after equip (in case reference changed)
    pickaxe = findPickaxe()
    if not pickaxe then log("pickaxe lost after equip"); busy = false; return end

    local mineRemote = pickaxe:FindFirstChild("Mine")
    if not mineRemote then log("Mine remote missing"); busy = false; return end
    if not sessionToken then
        log("no token — forcing unequip/equip refresh")
        ensureToken()
        local tw = os.clock() + 2.5
        while not sessionToken and os.clock() < tw do task.wait(0.15) end
        if not sessionToken then
            log("token timeout")
            busy = false
            return
        end
    end

    -- Walk close to the stone first (server needs proximity)
    char = LocalPlayer.Character
    local hrp = char and char:FindFirstChild("HumanoidRootPart")
    local hum = char and char:FindFirstChildOfClass("Humanoid")
    if hrp and hum and stonePos then
        local dist = (hrp.Position - stonePos).Magnitude
        if dist > 10 then
            hum:MoveTo(stonePos)
            local t = os.clock() + 6
            while os.clock() < t do
                task.wait(0.1)
                if not running then busy = false; return end
                if (hrp.Position - stonePos).Magnitude < 10 then break end
            end
        end
    end

    local token = sessionToken
    log("invoking Mine with token:", tostring(token))
    task.spawn(function()
        local ok, res = pcall(function() return mineRemote:InvokeServer(token) end)
        log("Mine invoke result:", ok, tostring(res))
        if not ok then
            busy = false
        end
    end)

    -- Watchdog: unlock busy if mining UI never opens in time
    task.delay(CFG.WATCHDOG_TIME, function()
        if not busy then return end
        local hasUI = false
        for _, g in ipairs(PlayerGui:GetChildren()) do
            if g:FindFirstChild("PreMiningHolder") then hasUI = true; break end
        end
        if not hasUI then
            log("watchdog unlock — no UI appeared")
            busy = false
        end
    end)
end

-- ── MAIN LOOP ─────────────────────────────────────────────────────────────────
local function mainLoop()
    while running do
        task.wait(CFG.LOOP_DELAY)
        if not running then break end
        if pausedForSell then
            status = "💰 Selling Ores..."
            continue
        end
        if busy then status = "Mining ⛏️"; continue end

        local char = LocalPlayer.Character
        if not char or not char:FindFirstChild("HumanoidRootPart") then
            status = "No Character"
            continue
        end

        local pickaxe = findPickaxe()
        if not pickaxe then
            status = "No Pickaxe"
            local p = findPickaxe()
            if p then equip(p); task.wait(0.5) end
            continue
        end

        -- Ensure token requested in background (non-blocking for walk)
        if not sessionToken then
            ensureToken()
        end

        -- 1. Look for ore inside SEARCH_RADIUS to trigger
        local stone, dist, pos = findOre(CFG.SEARCH_RADIUS)
        if stone and pos then
            if not sessionToken then
                status = "Equipping Pickaxe..."
                equip(pickaxe)
                task.wait(0.3)
                continue
            end
            stopWalk()
            status = string.format("Found Ore! (%.0f studs)", dist)
            busy   = true
            triggerOre(stone, pos)
            continue
        end

        -- 2. No close ore → auto walk to distant ore
        if CFG.AUTO_WALK then
            if not walking then
                local wstone, wdist, wpos = findOre(CFG.WALK_RADIUS)
                if wpos then
                    status = string.format("🚶 Walking (%.0f studs)", wdist)
                    startWalk(wpos)
                else
                    status = "🔍 No Ores Found"
                end
            else
                status = "🚶 Walking..."
            end
        else
            status = "No Ore Nearby"
            if walking then stopWalk() end
        end
    end
    status = "Idle"
    stopWalk()
end

local function pauseForSell()
    pausedForSell = true
    stopWalk()
end

local function resumeAfterSell()
    pausedForSell = false
    status = "Idle"
    if running and CFG.AUTO_WALK then
        task.wait(0.5)
        local wstone, wdist, wpos = findOre(CFG.WALK_RADIUS)
        if wpos then
            status = string.format("🚶 Returning to Ore (%.0f studs)", wdist)
            startWalk(wpos)
        end
    end
end

-- ── START / STOP ──────────────────────────────────────────────────────────────
local miningToggleRef = nil

local function startMining()
    if running then return end
    running = true
    ensureToken()
    if mainThread then task.cancel(mainThread) end
    mainThread = task.spawn(mainLoop)
    DX8:Notify("⛏️ Mining", "Auto Mining dimulai!", 2)
end

local function stopMining()
    running = false
    busy    = false
    stopWalk()
    if mainThread then task.cancel(mainThread); mainThread = nil end
    status = "Idle"
    DX8:Notify("⛏️ Mining", "Auto Mining dihentikan.", 2)
end

-- ── CLEANUP REGISTRATION ──────────────────────────────────────────────────────
local function CleanupScript()
    running = false
    busy    = false
    stopWalk()
    if mainThread  then task.cancel(mainThread);  mainThread  = nil end
    if walkThread  then task.cancel(walkThread);  walkThread  = nil end
    if _ringThread then task.cancel(_ringThread); _ringThread = nil end
    if _oreScanner then pcall(function() _oreScanner:Disconnect() end); _oreScanner = nil end
    if _jumpConn   then pcall(function() _jumpConn:Disconnect() end);   _jumpConn   = nil end
    killRing()
    for _, conn in ipairs(MiningConnections) do
        if conn then pcall(function() conn:Disconnect() end) end
    end
    MiningConnections = {}
    do
        local function clearTool(parent)
            if not parent then return end
            for _, v in ipairs(parent:GetChildren()) do
                if v:IsA("Tool") and (v:FindFirstChild("Mine") or v:GetAttribute("IsPickaxe")) then
                    pcall(function() v:SetAttribute("_DX8TokenHooked",  nil) end)
                    pcall(function() v:SetAttribute("_DX8ResultHooked", nil) end)
                end
            end
        end
        clearTool(LocalPlayer and LocalPlayer.Character)
        clearTool(LocalPlayer and LocalPlayer:FindFirstChild("Backpack"))
    end
    print("[Mining] Script cleaned up on unload/re-execute.")
end

shared.DX8_Mining_Cleanup = CleanupScript

local prevCleanup = shared.DX8_Cleanup
shared.DX8_Cleanup = function()
    CleanupScript()
    if prevCleanup then prevCleanup() end
end

-- ── UI ────────────────────────────────────────────────────────────────────────
local miningTab       = win:CreateTab("⛏️ Mining", "Automation")
local controlSection  = miningTab:AddSection("Controls")
local targetSection   = miningTab:AddSection("Target")
local statusSection   = miningTab:AddSection("Status")
local settingsSection = miningTab:AddSection("Settings")

idvTargetMineProgressBar = targetSection:AddProgressBar({
    Title   = "Mining Target Progress",
    Default = 0,
    Status  = "Unlimited",
})

idvTargetMineManager = DX8:CreateTarget({
    Goal = 0,
    OnReach = function(current, goal)
        stopMining()
        if miningToggleRef then miningToggleRef:Set(false) end
        if idvTargetMineProgressBar then
            idvTargetMineProgressBar:SetStatus("🎉 GOAL REACHED!")
            idvTargetMineProgressBar:SetColor(Color3.fromRGB(80, 220, 120))
        end
        DX8:Notify("🎯 Target!", string.format("Target %d tambang tercapai!", goal), 5)
    end,
})

targetSection:AddSlider({
    Title    = "Target (0 = Unlimited)",
    Min = 0, Max = 500, Step = 5, Default = 0,
    Flag     = "IDV_TargetMine",
    Callback = function(val)
        idvTargetMineGoal = val
        idvTargetMineManager:SetGoal(val)
        if val <= 0 then
            idvTargetMineProgressBar:Reset()
            idvTargetMineProgressBar:SetStatus(tostring(totalMined) .. " mined")
            idvTargetMineProgressBar:SetColor(Color3.fromRGB(150, 211, 246))
        else
            local pct = math.clamp((totalMined / val) * 100, 0, 100)
            idvTargetMineProgressBar:SetPercent(pct, string.format("%d/%d", totalMined, val))
        end
    end,
})

targetSection:AddButton({
    Title    = "↺ Reset Counter",
    Callback = function()
        totalMined = 0
        idvTargetMineManager:Reset()
        idvTargetMineProgressBar:Reset()
        if idvTargetMineGoal > 0 then
            idvTargetMineProgressBar:SetStatus(string.format("0/%d", idvTargetMineGoal))
        else
            idvTargetMineProgressBar:SetStatus("0 mined")
        end
        DX8:Notify("Target", "Counter di-reset.", 2)
    end,
})

-- Controls
miningToggleRef = controlSection:AddToggle({
    Title    = "Auto Mining",
    Default  = false,
    Flag     = "AutoMining",
    Callback = function(state)
        if state then startMining() else stopMining() end
    end,
})

controlSection:AddButton({
    Title    = "🔧 Equip Pickaxe",
    Callback = function()
        local p = findPickaxe()
        if p then
            equip(p); task.wait(0.3); hookToken(p)
            DX8:Notify("Mining", "Pickaxe equipped & hooked!", 2)
        else
            DX8:Notify("Mining", "No pickaxe found!", 2)
        end
    end,
})

-- ── STATUS SECTION — 4 StatCard v2 cards in a 2×2 grid ───────────────────────
-- Create all 4 cards (they auto-parent to statusSection's contentFrame)
statTotal  = statusSection:AddStatCard({ Icon = "⛏️", Title = "Total",  Default = "0",  Color = _BLUE  })
statMined  = statusSection:AddStatCard({ Icon = "✓",   Title = "Mined",  Default = "0",  Color = _GREEN })
statFailed = statusSection:AddStatCard({ Icon = "✗",   Title = "Failed", Default = "0",  Color = _RED   })
statRate   = statusSection:AddStatCard({
    Icon   = "📊",
    Title  = "Rate",
    Default = "0%",
    Color  = _BLUE,
    Format = function(n) return string.format("%.1f%%", n) end,
})

-- Pull contentFrame reference from the first card's parent
local _cframe = statTotal:GetFrame().Parent

-- Build a 2×2 grid wrapper and reparent all 4 cards into it.
-- UIGridLayout overrides each card's own Size — Width/Height in AddStatCard
-- are irrelevant here; the cell dimensions below control the layout.
local _gridWrap = Instance.new("Frame")
_gridWrap.Name                 = "MiningStatGrid"
_gridWrap.Size                 = UDim2.new(1, -4, 0, 116)  -- 2 rows × 54px + 6px gap ≈ 114
_gridWrap.BackgroundTransparency = 1
_gridWrap.BorderSizePixel      = 0
_gridWrap.Parent               = _cframe

local _grid = Instance.new("UIGridLayout")
_grid.CellSize              = UDim2.new(0.5, -4, 0, 54)
_grid.CellPadding           = UDim2.new(0,   6,  0, 6)
_grid.FillDirection         = Enum.FillDirection.Horizontal
_grid.HorizontalAlignment   = Enum.HorizontalAlignment.Center
_grid.SortOrder             = Enum.SortOrder.LayoutOrder
_grid.Parent                = _gridWrap

local function _moveToGrid(comp, order)
    local f = comp:GetFrame()
    f.LayoutOrder = order
    f.Parent = _gridWrap
end
_moveToGrid(statTotal,  1)
_moveToGrid(statMined,  2)
_moveToGrid(statFailed, 3)
_moveToGrid(statRate,   4)

-- Status bar — hand-built since UIFactory / Tween aren't accessible here.
-- shared.DX8_Theme is the public ThemeManager surface exposed by DX8Lib.
local _TMGR = shared.DX8_Theme
local function _tc(t) return (_TMGR and _TMGR:Get(t)) or Color3.new(1, 1, 1) end

local _statusBar = Instance.new("Frame")
_statusBar.Name              = "MiningStatusBar"
_statusBar.Size              = UDim2.new(1, -4, 0, 22)
_statusBar.BackgroundColor3  = _tc("BgPanelDark")
_statusBar.BorderSizePixel   = 0
_statusBar.Parent            = _cframe
local _sc = Instance.new("UICorner"); _sc.CornerRadius = UDim.new(0, 5); _sc.Parent = _statusBar

statusBarLbl = Instance.new("TextLabel")
statusBarLbl.Size                 = UDim2.new(1, -10, 1, 0)
statusBarLbl.Position             = UDim2.new(0, 8, 0, 0)
statusBarLbl.BackgroundTransparency = 1
statusBarLbl.Text                 = "● Idle"
statusBarLbl.TextColor3           = _tc("TextDim")
statusBarLbl.Font                 = Enum.Font.GothamBold
statusBarLbl.TextSize             = 10
statusBarLbl.TextXAlignment       = Enum.TextXAlignment.Left
statusBarLbl.Parent               = _statusBar

-- Status polling — updates rate card + status bar text every 0.5s
task.spawn(function()
    local _IDLE_COLOR    = _tc("TextDim")
    local _RUNNING_COLOR = _tc("Accent")
    local _DOTS = { idle = "●", running = "◉" }
    while true do
        task.wait(0.5)
        local tot     = totalMined + totalFailed
        local rateNum = tot > 0 and (totalMined / tot * 100) or 0
        if statRate then statRate:Set(rateNum) end
        if statusBarLbl then
            local state   = running and "running" or "idle"
            local rateStr = string.format("%.1f%%", rateNum)
            statusBarLbl.Text       = (_DOTS[state] or "●") .. " " .. status .. "  |  " .. rateStr
            statusBarLbl.TextColor3 = (state == "running") and _RUNNING_COLOR or _IDLE_COLOR
        end
    end
end)

-- Settings
settingsSection:AddSlider({
    Title = "Search Radius (studs)", Min = 5, Max = 120, Step = 1,
    Default = CFG.SEARCH_RADIUS, Flag = "MineSearchR",
    Callback = function(v) CFG.SEARCH_RADIUS = v end,
})

settingsSection:AddSlider({
    Title = "Safe Zone %", Min = 1, Max = 100, Step = 1,
    Default = CFG.SAFE_ZONE_PCT * 100, Flag = "MineSafeZone",
    Callback = function(v) CFG.SAFE_ZONE_PCT = v / 100 end,
})

settingsSection:AddSlider({
    Title = "Loop Delay (s)", Min = 0.2, Max = 3, Step = 0.1,
    Default = CFG.LOOP_DELAY, Flag = "MineLoopDelay",
    Callback = function(v) CFG.LOOP_DELAY = v end,
})

settingsSection:AddToggle({
    Title = "Auto Walk", Default = CFG.AUTO_WALK, Flag = "MineAutoWalk",
    Callback = function(v)
        CFG.AUTO_WALK = v
        if not v then stopWalk() end
    end,
})

settingsSection:AddDropdown({
    Title = "Nav Mode", List = {"Smart", "Direct"}, Default = CFG.NAV_MODE, Flag = "MineNavMode",
    Callback = function(v) CFG.NAV_MODE = v end,
})

settingsSection:AddSlider({
    Title = "Walk Speed", Min = 16, Max = 100, Step = 2,
    Default = CFG.WALK_SPEED, Flag = "MineWalkSpeed",
    Callback = function(v) CFG.WALK_SPEED = v end,
})

settingsSection:AddSlider({
    Title = "Walk Radius (studs)", Min = 50, Max = 3000, Step = 50,
    Default = CFG.WALK_RADIUS, Flag = "MineWalkRadius",
    Callback = function(v) CFG.WALK_RADIUS = v end,
})

settingsSection:AddSlider({
    Title = "Ore Detect Interval (s)", Min = 0.05, Max = 1, Step = 0.05,
    Default = CFG.DETECT_INTERVAL, Flag = "MineDetectInterval",
    Callback = function(v) CFG.DETECT_INTERVAL = v end,
})

settingsSection:AddDropdown({
    Title   = "Hotspot Priority Mode",
    List    = {"Prioritize Hotspot", "Only Hotspot", "All Ores", "Only Normal"},
    Default = CFG.HOTSPOT_MODE,
    Flag    = "MineHotspotMode",
    Callback = function(v)
        CFG.HOTSPOT_MODE = v
        DX8:Notify("Mining", "Mode target batu: " .. v, 2)
    end,
})

-- Multi-select: ore tiers to KEEP (not sell when auto-sell triggers)
local ALL_ORE_TIERS = {
    "Ancient", "Mythic", "Legend", "Epic", "Rare", "Uncommon", "Common"
}
settingsSection:AddDropdown({
    Title       = "Keep Ore Tiers (Don't Sell)",
    List        = ALL_ORE_TIERS,
    Default     = {},
    Flag        = "MineKeepOres",
    MultiSelect = true,
    Callback    = function(v)
        -- v is a table of selected ore tiers to hold back
        CFG.KEEP_ORES = v
        if type(v) == "table" and next(v) then
            local names = table.concat(v, ", ")
            DX8:Notify("Sell Filter", "Tahan tier: " .. names, 3)
        else
            DX8:Notify("Sell Filter", "Jual semua tier (tidak ada yang ditahan)", 2)
        end
    end,
})

settingsSection:AddToggle({
    Title = "Show Radius Visual", Default = CFG.SHOW_RADIUS, Flag = "MineShowRadius",
    Callback = function(v)
        CFG.SHOW_RADIUS = v
        if not v then killRing() end
    end,
})

settingsSection:AddToggle({
    Title = "Show Path Trail", Default = false, Flag = "MineShowPathTrail",
    Callback = function(v)
        if _G.IDV_Pathfinding and _G.IDV_Pathfinding.SetShowPath then
            _G.IDV_Pathfinding.SetShowPath(v)
        end
    end,
})

settingsSection:AddToggle({
    Title = "Ore ESP / Chams", Default = false, Flag = "MineOreESP",
    Callback = function(v)
        if _G.IDV_ESP and _G.IDV_ESP.SetOreESP then
            _G.IDV_ESP.SetOreESP(v)
        end
    end,
})

controlSection:AddButton({
    Title = "💰 Walk & Sell Ores",
    Callback = function()
        if _G.IDV_AutoSell and _G.IDV_AutoSell.SellOres then
            local keepList = CFG.KEEP_ORES or {}
            local keepCount = 0
            for _ in pairs(keepList) do keepCount = keepCount + 1 end
            local msg = keepCount > 0
                and ("Menjual ore (tahan " .. keepCount .. " tipe)...")
                or  "Menjual semua ore..."
            DX8:Notify("Auto Sell", msg, 3)
            stopMining()
            _G.IDV_AutoSell.SellOres(keepList, function(success, serverMsg)
                if serverMsg and serverMsg ~= "" then
                    local title = success and "Auto Sell Success" or "Auto Sell"
                    DX8:Notify(title, serverMsg, 4)
                elseif success then
                    DX8:Notify("Auto Sell", "Sukses menjual ore di OreShop!", 3)
                else
                    DX8:Notify("Auto Sell", "Selesai di area OreShop.", 3)
                end
            end)
        end
    end,
})

-- ── AUTO SELL LOOP SYSTEM ─────────────────────────────────────────────────────
local function startAutoSellLoop()
    if autoSellThread then task.cancel(autoSellThread) end
    autoSellThread = task.spawn(function()
        while CFG.AUTO_SELL and running do
            task.wait(CFG.SELL_INTERVAL)
            if not CFG.AUTO_SELL or not running then break end
            if not busy and _G.IDV_AutoSell and _G.IDV_AutoSell.SellOres then
                DX8:Notify("Auto Sell Loop", "Memulai auto sell interval...", 3)
                _G.IDV_AutoSell.SellOres(CFG.KEEP_ORES or {}, function(success, serverMsg)
                    if serverMsg and serverMsg ~= "" then
                        local title = success and "Auto Sell Success" or "Auto Sell"
                        DX8:Notify(title, serverMsg, 4)
                    end
                end)
            end
        end
    end)
end

settingsSection:AddToggle({
    Title = "Auto Sell Loop", Default = CFG.AUTO_SELL, Flag = "MineAutoSellLoop",
    Callback = function(v)
        CFG.AUTO_SELL = v
        if v then
            DX8:Notify("Auto Sell Loop", "Auto sell interval diaktifkan (" .. CFG.SELL_INTERVAL .. "s)", 3)
            startAutoSellLoop()
        else
            if autoSellThread then task.cancel(autoSellThread); autoSellThread = nil end
            DX8:Notify("Auto Sell Loop", "Auto sell interval dimatikan.", 2)
        end
    end,
})

settingsSection:AddSlider({
    Title = "Sell Interval (s)", Min = 30, Max = 600, Step = 30,
    Default = CFG.SELL_INTERVAL, Flag = "MineSellInterval",
    Callback = function(v)
        CFG.SELL_INTERVAL = v
        if CFG.AUTO_SELL then startAutoSellLoop() end
    end,
})

settingsSection:AddToggle({
    Title = "Debug Logging", Default = CFG.DEBUG, Flag = "MineDebug",
    Callback = function(v) CFG.DEBUG = v end,
})

settingsSection:AddButton({
    Title = "🔄 Reset Stats",
    Callback = function()
        totalMined  = 0
        totalFailed = 0
        if statTotal  then statTotal:Set("0") end
        if statMined  then statMined:Set("0") end
        if statFailed then statFailed:Set("0") end
        if statRate   then statRate:Set(0) end
        DX8:Notify("Mining", "Stats di-reset!", 2)
    end,
})

-- ── GLOBAL API ────────────────────────────────────────────────────────────────
_G.Mining = {
    Start            = startMining,
    Stop             = stopMining,
    PauseForSell     = pauseForSell,
    ResumeAfterSell  = resumeAfterSell,
    ToggleRef        = miningToggleRef
}

log("IDV_mining v4 loaded — toggle ON to begin")