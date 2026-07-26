-- ============================================================
--  IDV_pathfinding.lua — Advanced Standalone Pathfinding Module
--  Version 2.0: Anti-Float Jump, Realistic Ground Pathing, Deadlock Recompute
-- ============================================================

local PathfindingService = game:GetService("PathfindingService")
local Players            = game:GetService("Players")
local RunService         = game:GetService("RunService")
local Workspace          = game:GetService("Workspace")

local LocalPlayer = Players.LocalPlayer

-- ── GLOBAL CONNECTION HELPER ──────────────────────────────────────────────────
local function RegConn(conn, scope)
    if shared.DX8_RegisterConnection then
        shared.DX8_RegisterConnection(conn, scope)
    end
    return conn
end

-- ── MODULE STATE ──────────────────────────────────────────────────────────────
local _walking      = false
local _walkThread   = nil
local _stuckConn    = nil
local _showPath     = false
local _trailFolder  = nil

-- ── HELPERS: TRAIL VISUALIZER ─────────────────────────────────────────────────
local function clearPathVisuals()
    if _trailFolder then
        pcall(function() _trailFolder:Destroy() end)
        _trailFolder = nil
    end
end

local function renderPathVisuals(waypoints)
    clearPathVisuals()
    if not _showPath or not waypoints or #waypoints < 2 then return end

    _trailFolder = Instance.new("Folder")
    _trailFolder.Name = "DX8_PathVisuals"
    _trailFolder.Parent = Workspace

    local total = #waypoints
    local startColor = Color3.fromRGB(0, 210, 255)  -- Electric Cyan
    local endColor   = Color3.fromRGB(80, 240, 120) -- Emerald Lime

    for i = 1, total do
        local wp = waypoints[i]
        local alpha = (i - 1) / math.max(1, total - 1)
        local currentColor = startColor:Lerp(endColor, alpha)
        local posWithOffset = wp.Position + Vector3.new(0, 0.3, 0)

        local dot = Instance.new("Part")
        dot.Name = "WP_" .. i
        dot.Anchored = true
        dot.CanCollide = false
        dot.CanQuery = false
        dot.Shape = Enum.PartType.Cylinder
        dot.Size = Vector3.new(0.2, 1.4, 1.4)
        dot.Material = Enum.Material.Neon
        dot.Color = currentColor
        dot.Transparency = 0.35
        dot.CFrame = CFrame.new(posWithOffset) * CFrame.Angles(0, 0, math.pi / 2)
        dot.Parent = _trailFolder

        if i == total then
            local sb = Instance.new("SelectionBox")
            sb.Color3 = Color3.fromRGB(255, 215, 0)
            sb.LineThickness = 0.05
            sb.Adornee = dot
            sb.Parent = dot
        end

        if i > 1 then
            local prevPos = waypoints[i - 1].Position + Vector3.new(0, 0.3, 0)
            local dist = (posWithOffset - prevPos).Magnitude
            if dist > 0.5 then
                local trail = Instance.new("Part")
                trail.Name = "Trail_" .. i
                trail.Anchored = true
                trail.CanCollide = false
                trail.CanQuery = false
                trail.Material = Enum.Material.Neon
                trail.Color = currentColor
                trail.Transparency = 0.65
                trail.Size = Vector3.new(0.35, 0.35, dist)
                trail.CFrame = CFrame.new(prevPos, posWithOffset) * CFrame.new(0, 0, -dist / 2)
                trail.Parent = _trailFolder
            end
        end
    end
end

-- ── ADVANCED WALK ENGINE ──────────────────────────────────────────────────────
local function stopWalk()
    _walking = false
    if _walkThread then task.cancel(_walkThread); _walkThread = nil end
    if _stuckConn  then pcall(function() _stuckConn:Disconnect() end); _stuckConn = nil end
    clearPathVisuals()

    local char = LocalPlayer.Character
    local hum  = char and char:FindFirstChildOfClass("Humanoid")
    local hrp  = char and char:FindFirstChild("HumanoidRootPart")
    if hum and hrp then
        pcall(function() hum:MoveTo(hrp.Position) end)
    end
end

local function walkTo(destination, options)
    options = options or {}
    stopWalk()

    local char = LocalPlayer.Character
    local hrp  = char and char:FindFirstChild("HumanoidRootPart")
    local hum  = char and char:FindFirstChildOfClass("Humanoid")
    if not (hrp and hum) then return false end

    _walking = true
    local speed = options.speed or 32
    pcall(function() hum.WalkSpeed = speed end)

    _walkThread = task.spawn(function()
        -- 1. Realistic Ground-Based Path Parameters (No Cliff Climbing)
        -- AgentMaxSlope = 35° forces pathfinding onto roads, trails, and reasonable ground
        -- AgentJumpHeight = 7.0 studs prevents superhuman wall jumps
        local path = PathfindingService:CreatePath({
            AgentRadius          = options.agentRadius or 3.2,
            AgentHeight          = options.agentHeight or 5.0,
            AgentCanJump         = true,
            AgentJumpHeight      = options.agentJumpHeight or 7.0,
            AgentMaxSlope        = options.agentMaxSlope or 35,
            WaypointSpacing      = 5,
        })

        -- 2. Compute Path with retries if initial status is not Success
        local ok = false
        local waypoints = {}
        for attempt = 1, 3 do
            if not _walking then break end
            ok = pcall(function() path:ComputeAsync(hrp.Position, destination) end)
            if ok and path.Status == Enum.PathStatus.Success then
                waypoints = path:GetWaypoints()
                if #waypoints >= 2 then break end
            end
            task.wait(0.2)
        end

        -- Direct fallback if pathfinding status != Success or waypoints < 2
        if not ok or path.Status ~= Enum.PathStatus.Success or #waypoints < 2 then
            hum:MoveTo(destination)
            local arrived = false
            local conn = hum.MoveToFinished:Connect(function() arrived = true end)
            local deadline = os.clock() + 20
            pcall(function()
                while not arrived and _walking and os.clock() < deadline do
                    task.wait(0.1)
                end
            end)
            if conn then conn:Disconnect() end
            stopWalk()
            return
        end

        -- Render path visual trail if enabled
        renderPathVisuals(waypoints)

        -- 3. Anti-Floating Jump State & Multi-Ray Obstacle Scanner
        local lastCheckPos      = hrp.Position
        local lastStuckTime     = os.clock()
        local jumpDebounce      = false
        local consecutiveJumps  = 0
        local lastGroundTime    = os.clock()

        local function triggerAutoJump()
            if jumpDebounce then return end

            -- ANTI-FLOAT RULE 1: NEVER jump if player is in air / freefall!
            -- This completely prevents floating up against invisible walls / ceilings!
            if hum.FloorMaterial == Enum.Material.Air then
                return
            end

            -- ANTI-FLOAT RULE 2: Max 2 consecutive jumps on obstacle, then must be grounded
            if consecutiveJumps >= 2 then
                if os.clock() - lastGroundTime < 0.8 then
                    return -- Wait for ground recovery before jumping again
                end
                consecutiveJumps = 0
            end

            jumpDebounce = true
            consecutiveJumps = consecutiveJumps + 1
            lastGroundTime = os.clock()

            pcall(function()
                hum:ChangeState(Enum.HumanoidStateType.Jumping)
                hum.Jump = true
            end)
            task.delay(0.5, function() jumpDebounce = false end)
        end

        _stuckConn = RegConn(RunService.Heartbeat:Connect(function()
            if not _walking then return end

            local curPos   = hrp.Position
            local moveDir  = hum.MoveDirection
            local lookVec  = (moveDir.Magnitude > 0.1) and moveDir.Unit or hrp.CFrame.LookVector
            local horizVel = Vector3.new(hrp.AssemblyLinearVelocity.X, 0, hrp.AssemblyLinearVelocity.Z).Magnitude

            -- Reset consecutive jumps when standing firmly on ground
            if hum.FloorMaterial ~= Enum.Material.Air and horizVel > 3 then
                consecutiveJumps = 0
                lastGroundTime = os.clock()
            end

            -- Layer 1: Active Velocity Stuck Check (trying to move but speed < 1.5 studs/s for >0.4s)
            if moveDir.Magnitude > 0.1 and horizVel < 1.5 then
                if os.clock() - lastStuckTime > 0.4 then
                    triggerAutoJump()
                    lastStuckTime = os.clock()
                end
            else
                lastStuckTime = os.clock()
            end

            -- Layer 2: Multi-Height & Multi-Angle Obstacle Raycasts
            local rayParams = RaycastParams.new()
            rayParams.FilterDescendantsInstances = {char}
            rayParams.FilterType = Enum.RaycastFilterType.Exclude

            local heights = { 0.4, 1.8 }
            local angles  = { 0, math.rad(25), math.rad(-25) }
            local rayDist = 4.0

            local obstacleAhead = false
            for _, h in ipairs(heights) do
                local origin = curPos + Vector3.new(0, h, 0)
                for _, ang in ipairs(angles) do
                    local dir = (CFrame.Angles(0, ang, 0) * lookVec).Unit
                    local rayRes = Workspace:Raycast(origin, dir * rayDist, rayParams)
                    if rayRes and rayRes.Normal.Y < 0.7 then
                        obstacleAhead = true
                        break
                    end
                end
                if obstacleAhead then break end
            end

            if obstacleAhead and hum.FloorMaterial ~= Enum.Material.Air then
                triggerAutoJump()
            end
        end))

        -- 4. Dynamic Path Blocked Listener
        local blockConn = path.Blocked:Connect(function(blockedIdx)
            if _walking then
                pcall(function()
                    path:ComputeAsync(hrp.Position, destination)
                    if path.Status == Enum.PathStatus.Success then
                        waypoints = path:GetWaypoints()
                        renderPathVisuals(waypoints)
                    end
                end)
            end
        end)

        -- 5. Waypoint Navigation with Deadlock Timeout & Recomputation
        local recomputeCount = 0
        local mainIndex = 2

        while mainIndex <= #waypoints and _walking do
            local wp = waypoints[mainIndex]
            hum:MoveTo(wp.Position)

            if wp.Action == Enum.PathWaypointAction.Jump and hum.FloorMaterial ~= Enum.Material.Air then
                triggerAutoJump()
            end

            local wpArrived = false
            local wpConn = hum.MoveToFinished:Connect(function()
                wpArrived = true
            end)

            local wpDeadline     = os.clock() + 4.0
            local stuckStartTime = os.clock()
            local lastStuckPos   = hrp.Position
            local waypointStuck  = false

            pcall(function()
                while not wpArrived and _walking and os.clock() < wpDeadline do
                    task.wait(0.08)

                    -- Deadlock Check: Moved < 1.5 studs in 1.8 seconds?
                    local movedDist = (hrp.Position - lastStuckPos).Magnitude
                    if movedDist > 1.5 then
                        lastStuckPos   = hrp.Position
                        stuckStartTime = os.clock()
                    elseif os.clock() - stuckStartTime > 1.8 then
                        waypointStuck = true
                        break
                    end
                end
            end)

            if wpConn then wpConn:Disconnect() end

            if waypointStuck then
                recomputeCount = recomputeCount + 1
                print(string.format("[IDV_Pathfinding] Stuck at waypoint %d -> Recomputing alternate path (attempt %d/3)", mainIndex, recomputeCount))

                if recomputeCount >= 3 then
                    print("[IDV_Pathfinding] 3 recomputations failed (invisible wall/boundary) -> Cancelling walk!")
                    stopWalk()
                    return
                end

                -- Recompute alternate path from current position
                local reok = pcall(function() path:ComputeAsync(hrp.Position, destination) end)
                if reok and path.Status == Enum.PathStatus.Success then
                    waypoints = path:GetWaypoints()
                    renderPathVisuals(waypoints)
                    mainIndex = 2 -- Restart waypoints from new route
                else
                    stopWalk()
                    return
                end
            else
                mainIndex = mainIndex + 1
            end
        end

        if blockConn then blockConn:Disconnect() end
        stopWalk()
    end)
    return true
end

-- ── PUBLIC API EXPORT ─────────────────────────────────────────────────────────
local IDV_Pathfinding = {
    WalkTo = walkTo,
    Stop = stopWalk,
    IsWalking = function() return _walking end,
    SetShowPath = function(val)
        _showPath = val
        if not val then clearPathVisuals() end
    end,
}

_G.IDV_Pathfinding = IDV_Pathfinding
print("[IDV_Pathfinding v2.0] Ground Pathing & Anti-Float System Ready")
return IDV_Pathfinding