-- ============================================================
--  IDV_esp.lua — Ore & Fishing Hotspot ESP / Chams Module
--  Exposes _G.IDV_ESP: SetOreESP(bool), SetFishingESP(bool), Cleanup()
-- ============================================================

local Workspace         = game:GetService("Workspace")
local Players           = game:GetService("Players")
local RunService        = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local LocalPlayer = Players.LocalPlayer

-- ── GLOBAL CONNECTION HELPER ──────────────────────────────────────────────────
local function RegConn(conn, scope)
    if shared.DX8_RegisterConnection then
        shared.DX8_RegisterConnection(conn, scope)
    end
    return conn
end

-- ── MODULE STATE ──────────────────────────────────────────────────────────────
local _oreESPEnabled     = false
local _fishingESPEnabled = false

local _espFolder         = nil
local _espLoopConn       = nil

-- ── HELPERS: CLEANUP ──────────────────────────────────────────────────────────
local function clearESPVisuals()
    if _espFolder then
        pcall(function() _espFolder:Destroy() end)
        _espFolder = nil
    end
end

-- ── ESP CREATOR HELPERS ───────────────────────────────────────────────────────
local function createESPBox(adornee, text, color, isHotspot)
    if not adornee or not adornee.Parent then return end

    local container = _espFolder
    if not container then return end

    -- 1. Highlight / Chams
    local hl = Instance.new("Highlight")
    hl.Name = "HL_" .. adornee.Name
    hl.Adornee = adornee
    hl.FillColor = color
    hl.FillTransparency = isHotspot and 0.5 or 0.75
    hl.OutlineColor = isHotspot and Color3.fromRGB(255, 215, 0) or Color3.fromRGB(255, 255, 255)
    hl.OutlineTransparency = 0.2
    hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
    hl.Parent = container

    -- 2. BillboardGui Label
    local bb = Instance.new("BillboardGui")
    bb.Name = "BB_" .. adornee.Name
    bb.Adornee = adornee
    bb.Size = UDim2.new(0, 160, 0, 30)
    bb.StudsOffset = Vector3.new(0, isHotspot and 4.5 or 3.5, 0)
    bb.AlwaysOnTop = true
    bb.Parent = container

    local label = Instance.new("TextLabel")
    label.Size = UDim2.new(1, 0, 1, 0)
    label.BackgroundTransparency = 1
    label.Text = text
    label.TextColor3 = color
    label.Font = Enum.Font.GothamBold
    label.TextSize = isHotspot and 14 or 12
    label.TextStrokeColor3 = Color3.new(0, 0, 0)
    label.TextStrokeTransparency = 0.3
    label.Parent = bb
end

-- ── MAIN UPDATE LOOP ──────────────────────────────────────────────────────────
local function updateESP()
    clearESPVisuals()
    if not _oreESPEnabled and not _fishingESPEnabled then return end

    _espFolder = Instance.new("Folder")
    _espFolder.Name = "DX8_ESP_Folder"
    _espFolder.Parent = Workspace

    local char = LocalPlayer.Character
    local hrp  = char and char:FindFirstChild("HumanoidRootPart")
    local pPos = hrp and hrp.Position or Vector3.new(0, 0, 0)

    -- 1. ORE ESP
    if _oreESPEnabled then
        local miningContainer = _G.IDV_Map and _G.IDV_Map.GetMiningContainer and _G.IDV_Map.GetMiningContainer()
        if not miningContainer then
            local main = Workspace:FindFirstChild("Main")
            miningContainer = main and main:FindFirstChild("ActiveMiningStones")
        end

        if miningContainer then
            for _, stone in ipairs(miningContainer:GetChildren()) do
                local stonePos = nil
                if stone:IsA("Model") then
                    stonePos = stone:GetBoundingBox().Position
                elseif stone:IsA("BasePart") then
                    stonePos = stone.Position
                end

                if stonePos then
                    local dist = math.floor((pPos - stonePos).Magnitude)
                    local isHot = stone:GetAttribute("IsHotspot") == true or stone:FindFirstChild("Hotspot") ~= nil
                    local color = isHot and Color3.fromRGB(255, 215, 0) or Color3.fromRGB(150, 215, 255)
                    local title = isHot and string.format("⭐ HOTSPOT ORE (%dm)", dist) or string.format("⛏️ Ore (%dm)", dist)
                    createESPBox(stone, title, color, isHot)
                end
            end
        end
    end

    -- 2. FISHING HOTSPOT ESP
    if _fishingESPEnabled then
        local fishingZone = _G.IDV_Map and _G.IDV_Map.GetFishingZone and _G.IDV_Map.GetFishingZone()
        if not fishingZone then
            local main = Workspace:FindFirstChild("Main")
            fishingZone = main and main:FindFirstChild("FishingZone")
        end

        if fishingZone then
            for idx, part in ipairs(fishingZone:GetChildren()) do
                if part:IsA("BasePart") then
                    local dist = math.floor((pPos - part.Position).Magnitude)
                    local isActive = part:GetAttribute("IsActive") == true or part:FindFirstChild("DX8_Active") ~= nil
                    local color = isActive and Color3.fromRGB(80, 240, 120) or Color3.fromRGB(200, 200, 200)
                    local title = isActive and string.format("🎣 HOTSPOT SPOT #%d (%dm)", idx, dist) or string.format("○ Spot #%d (%dm)", idx, dist)
                    createESPBox(part, title, color, isActive)
                end
            end
        end
    end
end

-- ── START/STOP ESP LOOP ───────────────────────────────────────────────────────
local function refreshLoopState()
    if _oreESPEnabled or _fishingESPEnabled then
        if not _espLoopConn then
            local lastUpdate = 0
            _espLoopConn = RegConn(RunService.Heartbeat:Connect(function()
                if os.clock() - lastUpdate > 1.5 then -- Refresh every 1.5s
                    lastUpdate = os.clock()
                    pcall(updateESP)
                end
            end))
        end
    else
        if _espLoopConn then
            pcall(function() _espLoopConn:Disconnect() end)
            _espLoopConn = nil
        end
        clearESPVisuals()
    end
end

-- ── PUBLIC API ────────────────────────────────────────────────────────────────
local IDV_ESP = {
    SetOreESP = function(val)
        _oreESPEnabled = val
        refreshLoopState()
    end,
    SetFishingESP = function(val)
        _fishingESPEnabled = val
        refreshLoopState()
    end,
    Cleanup = function()
        _oreESPEnabled = false
        _fishingESPEnabled = false
        refreshLoopState()
    end,
}

_G.IDV_ESP = IDV_ESP
print("[IDV_ESP] Ore & Fishing ESP / Chams Module Loaded")
return IDV_ESP