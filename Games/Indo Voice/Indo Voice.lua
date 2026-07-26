-- ============================================================
--  Games/Indo Voice.lua
--  DX8 Module — Indo Voice (Game Utama) - FIXED VERSION
--  Fitur spesifik Indo Voice:
--    - Love System (Auto Love All, Dynamic Love, Love Stats)
--  UniverseId: [Indo Voice universe id]
-- ============================================================

if shared.DX8_INDOVOICE_Cleanup then
    pcall(shared.DX8_INDOVOICE_Cleanup)
end

local win = _G.DX8_MainWindow
local DX8 = _G.DX8_Library

if not win or not DX8 then
    warn("[DX8 Indo Voice] Window atau Library tidak ditemukan.")
    return
end

-- ============================================================
-- SERVICES
-- ============================================================
local Players           = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local LocalPlayer       = Players.LocalPlayer
local currentScriptID   = shared.DX8_CurrentExecutionID

-- ============================================================
-- LOVE REMOTE — cek ketersediaan
-- ============================================================
local loveFn = nil
do
    local ok, result = pcall(function()
        local remotes = ReplicatedStorage:WaitForChild("GameRemoteFunctions", 3)
        if remotes then loveFn = remotes:WaitForChild("GiveLoveFunction", 3) end
    end)
    if not ok or not loveFn then
        warn("[DX8 Indo Voice] GiveLoveFunction tidak tersedia di game ini.")
    end
end

-- ============================================================
-- STATE
-- ============================================================
local autoGiveLove       = false
local autoDynamicLove    = false
local processedPlayers   = {}
local dynamicFailedCount = {} -- FIX: Mencegah spam remote jika terjadi error berulang
local sentCount          = 0
local failedCount        = 0
local likedCount         = 0
local loveDelay          = 1
local loveSessionID      = 0
local loveToggle         = nil
local loveDelayBox       = nil

local Connections = {}
local function AddConnection(conn) table.insert(Connections, conn) end

-- FIX: Bersihkan cache data player jika mereka keluar server (rejoin handling)
AddConnection(Players.PlayerRemoving:Connect(function(player)
    processedPlayers[player.Name] = nil
    dynamicFailedCount[player.Name] = nil
end))

-- ============================================================
-- CLEANUP
-- ============================================================
local function Cleanup()
    autoGiveLove    = false
    autoDynamicLove = false
    loveSessionID   = loveSessionID + 1

    for _, conn in pairs(Connections) do
        if conn then pcall(function() conn:Disconnect() end) end
    end
    Connections = {}

    print("[DX8 Indo Voice] Module di-unload.")
end
shared.DX8_INDOVOICE_Cleanup = Cleanup

local prevCleanup = shared.DX8_Cleanup
shared.DX8_Cleanup = function()
    Cleanup()
    if prevCleanup then prevCleanup() end
end

-- ============================================================
-- HELPERS
-- ============================================================
local function getAllLoveTargets()
    local targets = {}
    for _, p in ipairs(Players:GetPlayers()) do
        if p ~= LocalPlayer then table.insert(targets, p) end
    end
    return targets
end

local function sendLove(targetPlayer)
    if not loveFn then return "failed", "fitur tidak tersedia di game ini" end
    if not targetPlayer or targetPlayer == LocalPlayer then return "failed", "self" end
    local ok, result, msg = pcall(function() return loveFn:InvokeServer(targetPlayer) end)
    if not ok then return "failed", tostring(result) end
    if result == false then
        if typeof(msg) == "string" then
            if string.find(msg, "once per day") or string.find(msg, "Try again tomorrow") then
                return "failed", "sudah di-love hari ini"
            else
                -- FIX: "Something went wrong" sekarang dianggap murni gagal agar bisa dicoba lagi
                return "failed", msg 
            end
        end
        return "failed", "unknown"
    end
    return "success", "love terkirim"
end

-- ============================================================
-- TAB
-- ============================================================
local ivTab    = win:CreateTab("Indo Voice", "Home")
local loveSec  = ivTab:AddSection("Love System")

-- ============================================================
-- LOVE STATS PANEL — StatCard v2 (3-across grid)
-- ============================================================
local _GREEN = Color3.fromRGB(80,  220, 120)
local _RED   = Color3.fromRGB(220, 90,  90)
local _BLUE  = Color3.fromRGB(100, 195, 255)

local statTotal  = loveSec:AddStatCard({ Icon = "👥", Title = "Total",  Default = "0", Color = _BLUE  })
local statSent   = loveSec:AddStatCard({ Icon = "♥",  Title = "Sent",   Default = "0", Color = _GREEN })
local statFailed = loveSec:AddStatCard({ Icon = "✗",  Title = "Failed", Default = "0", Color = _RED   })

-- Wire the 3 cards into a single-row 3-across grid
local _lv_cframe = statTotal:GetFrame().Parent

local _lv_gw = Instance.new("Frame")
_lv_gw.Name                   = "LoveStatGrid"
_lv_gw.Size                   = UDim2.new(1, -4, 0, 60)
_lv_gw.BackgroundTransparency = 1
_lv_gw.BorderSizePixel        = 0
_lv_gw.Parent                 = _lv_cframe

local _lv_gl = Instance.new("UIGridLayout")
_lv_gl.CellSize            = UDim2.new(0.333, -4, 0, 54)
_lv_gl.CellPadding         = UDim2.new(0, 5, 0, 0)
_lv_gl.FillDirection       = Enum.FillDirection.Horizontal
_lv_gl.HorizontalAlignment = Enum.HorizontalAlignment.Center
_lv_gl.SortOrder           = Enum.SortOrder.LayoutOrder
_lv_gl.Parent              = _lv_gw

local function _lv_mv(comp, order)
    local f = comp:GetFrame(); f.LayoutOrder = order; f.Parent = _lv_gw
end
_lv_mv(statTotal, 1); _lv_mv(statSent, 2); _lv_mv(statFailed, 3)

-- Status bar (hand-built; UIFactory is DX8Lib-internal)
local _lv_TMGR = shared.DX8_Theme
local function _lv_tc(t) return (_lv_TMGR and _lv_TMGR:Get(t)) or Color3.new(1, 1, 1) end

local _lv_sb = Instance.new("Frame")
_lv_sb.Name             = "LoveStatusBar"
_lv_sb.Size             = UDim2.new(1, -4, 0, 22)
_lv_sb.BackgroundColor3 = _lv_tc("BgPanelDark")
_lv_sb.BorderSizePixel  = 0
_lv_sb.Parent           = _lv_cframe
local _lv_sc = Instance.new("UICorner"); _lv_sc.CornerRadius = UDim.new(0, 5); _lv_sc.Parent = _lv_sb

local _lv_statusLbl = Instance.new("TextLabel")
_lv_statusLbl.Size                  = UDim2.new(1, -10, 1, 0)
_lv_statusLbl.Position              = UDim2.new(0, 8, 0, 0)
_lv_statusLbl.BackgroundTransparency = 1
_lv_statusLbl.Text                  = "● Idle"
_lv_statusLbl.TextColor3            = _lv_tc("TextDim")
_lv_statusLbl.Font                  = Enum.Font.GothamBold
_lv_statusLbl.TextSize              = 10
_lv_statusLbl.TextXAlignment        = Enum.TextXAlignment.Left
_lv_statusLbl.Parent                = _lv_sb

-- Compatibility shim — all existing loveStats:X() calls work unchanged
local _STATE_COLORS = {
    idle    = function() return _lv_tc("TextDim")  end,
    running = function() return _lv_tc("Accent")   end,
    done    = function() return _GREEN              end,
    error   = function() return _RED               end,
}
local _STATE_DOTS = { idle = "●", running = "◉", done = "✓", error = "✗" }

local loveStats = {
    SetTotal  = function(_, n)
        statTotal:Set(n)
    end,
    AddSent   = function(_)
        statSent:Add(1)
        statSent:Flash(_GREEN)
    end,
    AddFailed = function(_)
        statFailed:Add(1)
        statFailed:Flash(_RED)
    end,
    SetStatus = function(_, text, state)
        local colorFn = _STATE_COLORS[state]
        _lv_statusLbl.Text      = (_STATE_DOTS[state] or "●") .. " " .. tostring(text)
        _lv_statusLbl.TextColor3 = colorFn and colorFn() or _lv_tc("TextDim")
    end,
    Reset = function(_)
        statTotal:Reset(); statSent:Reset(); statFailed:Reset()
        _lv_statusLbl.Text      = "● Idle"
        _lv_statusLbl.TextColor3 = _lv_tc("TextDim")
    end,
}

-- ============================================================
-- LOVE DELAY
-- ============================================================
loveDelayBox = loveSec:AddTextBox({
    Title       = "Love Delay (detik)",
    Placeholder = tostring(loveDelay),
    Default     = tostring(DX8.GetFlag("LoveDelay") or loveDelay),
    Validate    = "Number",
    Flag        = "LoveDelay",
    Description = "Jeda antar kiriman love (contoh: 1.5).",
    Tooltip     = "Nilai minimum 0 detik.",
    Callback    = function(text)
        local num = tonumber(text)
        if num and num >= 0 then
            loveDelay = num
            DX8:Notify("Love Delay", "Delay diset ke " .. num .. " detik", 2)
        else
            DX8:Notify("Input Salah", "Masukkan angka valid", 2)
        end
    end
})

if DX8.GetFlag("LoveDelay") then
    loveDelay = tonumber(DX8.GetFlag("LoveDelay")) or 1
    loveDelayBox:Set(tostring(loveDelay))
end

-- ============================================================
-- AUTO LOVE ALL
-- ============================================================
loveToggle = loveSec:AddToggle({
    Title       = "Auto Love All",
    Default     = false,
    Flag        = "AutoLove",
    Description = "Kirim love ke semua player di server secara otomatis.",
    Tooltip     = "Proses player satu per satu sesuai delay yang diset.",
    Callback    = function(state)
        autoGiveLove  = state
        loveSessionID = loveSessionID + 1
        local currentSession = loveSessionID

        loveDelayBox:SetEnabled(not state)

        if state then
            processedPlayers = {}
            likedCount = 0; sentCount = 0; failedCount = 0
            loveStats:Reset()

            local allTargets = getAllLoveTargets()
            loveStats:SetTotal(#allTargets)
            loveStats:SetStatus("Memulai scan " .. #allTargets .. " player...", "running")
            DX8:Notify("Auto Love", "Memulai antrean " .. #allTargets .. " player...", 3)

            task.spawn(function()
                -- Phase 1: Scan siapa yang valid/sudah limit hari ini
                loveStats:SetStatus("Scanning...", "running")
                local unlovedTargets = {}

                for _, p in ipairs(getAllLoveTargets()) do
                    if not autoGiveLove or loveSessionID ~= currentSession then break end
                    
                    if not processedPlayers[p.Name] then
                        local ok, result, msg = pcall(function() return loveFn:InvokeServer(p) end)
                        if ok and result == false and typeof(msg) == "string" then
                            if string.find(msg, "once per day") or string.find(msg, "Try again tomorrow") then
                                processedPlayers[p.Name] = true; failedCount += 1; loveStats:AddFailed()
                            else
                                -- Gagal karena alasan lain masuk ke antrean tembak ulang
                                table.insert(unlovedTargets, p)
                            end
                        elseif ok and result ~= false then
                            processedPlayers[p.Name] = true; sentCount += 1; loveStats:AddSent()
                        else
                            table.insert(unlovedTargets, p)
                        end
                        loveStats:SetTotal(#getAllLoveTargets())
                        
                        -- FIX: Jeda scan dinaikkan ke 0.25 detik agar tidak memicu proteksi spam/rate-limit remote
                        task.wait(0.25)
                    end
                end

                -- FIX: Pengecekan akhir Phase 1 disesuaikan agar tidak langsung mematikan script jika scan awal gagal/terlewat
                if #unlovedTargets == 0 and sentCount == 0 and failedCount == 0 then
                    loveStats:SetStatus("Scan gagal/Player kosong, mencoba ulang...", "running")
                    unlovedTargets = getAllLoveTargets()
                end

                if #unlovedTargets == 0 and (sentCount > 0 or failedCount > 0) then
                    loveStats:SetStatus("Semua player sudah di-love hari ini!", "done")
                    DX8:Notify("Auto Love", "Semua player sudah di-love hari ini!", 4)
                    autoGiveLove = false
                    if loveToggle then loveToggle:Set(false) end
                    loveDelayBox:SetEnabled(true)
                    return
                end

                -- Phase 2: Kirim loop utama
                loveStats:SetStatus("Kirim ke " .. #unlovedTargets .. " player...", "running")

                while autoGiveLove and loveSessionID == currentSession and shared.DX8_CurrentExecutionID == currentScriptID do
                    local targets = getAllLoveTargets()
                    loveStats:SetTotal(#targets)

                    local targetPlayer = nil
                    for _, p in ipairs(targets) do
                        if not processedPlayers[p.Name] then targetPlayer = p; break end
                    end

                    if not targetPlayer then
                        loveStats:SetStatus("Selesai · " .. sentCount .. " sent · " .. failedCount .. " failed", "done")
                        DX8:Notify("Auto Love Selesai", "Semua player berhasil diproses!", 4)
                        autoGiveLove = false
                        if loveToggle then loveToggle:Set(false) end
                        loveDelayBox:SetEnabled(true)
                        break
                    end

                    loveStats:SetStatus("Proses: " .. targetPlayer.Name, "running")
                    local status, detail = sendLove(targetPlayer)
                    print(string.format("[LOVE] %s → %s (%s)", targetPlayer.Name, status, detail))

                    if loveSessionID ~= currentSession or shared.DX8_CurrentExecutionID ~= currentScriptID then break end

                    processedPlayers[targetPlayer.Name] = true

                    if status == "success" then
                        likedCount += 1; sentCount += 1
                        loveStats:AddSent()
                        if targetManager then targetManager:Set(sentCount) end
                        if targetLoveProgressBar then
                            if targetLoveGoal > 0 then
                                local pct = math.clamp((sentCount / targetLoveGoal) * 100, 0, 100)
                                targetLoveProgressBar:SetPercent(pct, string.format("%d/%d", sentCount, targetLoveGoal))
                            else
                                targetLoveProgressBar:SetStatus(tostring(sentCount) .. " sent")
                            end
                        end
                        DX8:Notify("♥ Love Terkirim", targetPlayer.Name .. " · " .. detail, 2)
                    else
                        failedCount += 1
                        loveStats:AddFailed()
                        DX8:Notify("✗ Gagal", targetPlayer.Name .. " · " .. detail, 2)
                    end

                    local waitTime = loveDelay
                    while waitTime > 0 and loveSessionID == currentSession and autoGiveLove
                        and shared.DX8_CurrentExecutionID == currentScriptID do
                        task.wait(0.1); waitTime -= 0.1
                    end
                end
            end)
        else
            loveStats:SetStatus("Idle · dihentikan", "idle")
            DX8:Notify("Auto Love", "Fitur dimatikan.", 2)
            loveDelayBox:SetEnabled(true)
        end
    end
})

-- ============================================================
-- AUTO LOVE DYNAMIC (FIXED SYNTAX)
-- ============================================================
loveSec:AddToggle({
    Title       = "Auto Love Dynamic",
    Default     = false,
    Flag        = "AutoLoveDynamic",
    Description = "Background scanner — kirim love ke player baru yang join.",
    Tooltip     = "Scan ulang tiap 10 detik.",
    Callback    = function(state)
        autoDynamicLove = state
        if state then
            loveStats:SetStatus("Dynamic · aktif", "running")
            DX8:Notify("Dynamic Love", "Background scanner aktif.", 3)
            task.spawn(function()
                while autoDynamicLove and shared.DX8_CurrentExecutionID == currentScriptID do
                    local targets = getAllLoveTargets()
                    loveStats:SetTotal(#targets)
                    for _, p in ipairs(targets) do
                        if not autoDynamicLove then break end
                        
                        if not processedPlayers[p.Name] then
                            -- Batasi percobaan jika terjadi error eksternal konstan agar tidak membanjiri antrean remote
                            dynamicFailedCount[p.Name] = dynamicFailedCount[p.Name] or 0
                            
                            if dynamicFailedCount[p.Name] < 3 then
                                local status, detail = sendLove(p)
                                if status == "success" then
                                    processedPlayers[p.Name] = true
                                    sentCount += 1; loveStats:AddSent()
                                    if targetManager then targetManager:Set(sentCount) end
                                    if targetLoveProgressBar then
                                        if targetLoveGoal > 0 then
                                            local pct = math.clamp((sentCount / targetLoveGoal) * 100, 0, 100)
                                            targetLoveProgressBar:SetPercent(pct, string.format("%d/%d", sentCount, targetLoveGoal))
                                        else
                                            targetLoveProgressBar:SetStatus(tostring(sentCount) .. " sent")
                                        end
                                    end
                                    DX8:Notify("♥ Dynamic", p.Name .. " · love terkirim!", 2)
                                elseif string.find(detail or "", "hari ini") then -- FIX: Kata 'omissions' sudah dihapus
                                    processedPlayers[p.Name] = true
                                    failedCount += 1; loveStats:AddFailed()
                                else
                                    -- Jika error lain (lag/rate-limit), naikkan counter gagal sementara
                                    dynamicFailedCount[p.Name] = dynamicFailedCount[p.Name] + 1
                                end
                                task.wait(loveDelay)
                            else
                                -- Jika sudah 3x gagal total, masukkan ke daftar terproses untuk dilewati sementara
                                processedPlayers[p.Name] = true
                                failedCount += 1; loveStats:AddFailed()
                            end
                        end
                    end
                    loveStats:SetStatus("Dynamic · standby...", "idle")
                    task.wait(10)
                end
                loveStats:SetStatus("Dynamic · dimatikan", "idle")
            end)
        else
            autoDynamicLove = false
            loveStats:SetStatus("Dynamic · dimatikan", "idle")
            DX8:Notify("Dynamic Love", "Dimatikan.", 2)
        end
    end
})

-- ============================================================
-- TARGET LOVE SYSTEM
-- ============================================================
local targetLoveGoal = 0
local targetLoveProgressBar = nil
local targetManager = nil

local targetSec = ivTab:AddSection("Target Love System")

targetLoveProgressBar = targetSec:AddProgressBar({
    Title   = "Target Love Progress",
    Default = 0,
    Status  = "Unlimited",
})

targetManager = DX8:CreateTarget({
    Goal = 0,
    OnReach = function(current, goal)
        autoGiveLove = false
        autoDynamicLove = false
        if loveToggle then loveToggle:Set(false) end
        if loveDelayBox then loveDelayBox:SetEnabled(true) end
        if targetLoveProgressBar then
            targetLoveProgressBar:SetStatus("GOAL REACHED! 🎉")
            targetLoveProgressBar:SetColor(Color3.fromRGB(80, 220, 120))
        end
        DX8:Notify("🎯 Target Reached!", string.format("Target %d love di Indo Voice telah tercapai! Auto Love dihentikan.", goal), 5)
    end
})

targetSec:AddSlider({
    Title       = "Target Love Count (0 = Unlimited)",
    Min         = 0,
    Max         = 200,
    Step        = 5,
    Default     = 0,
    Flag        = "IV_TargetLove",
    Description = "Set target jumlah love yang dikirim. Auto Love akan otomatis mati jika tercapai.",
    Callback    = function(val)
        targetLoveGoal = val
        targetManager:SetGoal(val)
        if val <= 0 then
            targetLoveProgressBar:Reset()
            targetLoveProgressBar:SetStatus(tostring(sentCount) .. " sent")
            targetLoveProgressBar:SetColor(Color3.fromRGB(150, 211, 246))
        else
            local pct = math.clamp((sentCount / val) * 100, 0, 100)
            targetLoveProgressBar:SetPercent(pct, string.format("%d/%d", sentCount, val))
        end
    end
})

targetSec:AddButton({
    Title       = "↺ Reset Target Counter",
    Description = "Reset hitungan progress target love ke 0.",
    Callback    = function()
        sentCount = 0
        targetManager:Reset()
        targetLoveProgressBar:Reset()
        if targetLoveGoal > 0 then
            targetLoveProgressBar:SetStatus(string.format("0/%d", targetLoveGoal))
        else
            targetLoveProgressBar:SetStatus("0 sent")
        end
        DX8:Notify("Target System", "Hitungan progress target love di-reset ke 0.", 2)
    end
})

-- ============================================================
-- LOAD MAP DETECTOR MODULE
-- ============================================================
local mapDetectorPath = "DX8/Games/Indo Voice/IDV_mapdetector.lua"
pcall(function()
    local content = readfile(mapDetectorPath)
    if content and content ~= "" then
        local fn, compErr = loadstring(content)
        if fn then fn() else warn("[DX8 Indo Voice] Gagal kompilasi IDV_mapdetector.lua: " .. tostring(compErr)) end
    end
end)

-- ============================================================
-- LOAD PATHFINDING MODULE
-- ============================================================
local pathfindingPath = "DX8/Games/Indo Voice/IDV_pathfinding.lua"
pcall(function()
    local content = readfile(pathfindingPath)
    if content and content ~= "" then
        local fn, compErr = loadstring(content)
        if fn then fn() else warn("[DX8 Indo Voice] Gagal kompilasi IDV_pathfinding.lua: " .. tostring(compErr)) end
    end
end)

-- ============================================================
-- LOAD ESP MODULE
-- ============================================================
local espPath = "DX8/Games/Indo Voice/IDV_esp.lua"
pcall(function()
    local content = readfile(espPath)
    if content and content ~= "" then
        local fn, compErr = loadstring(content)
        if fn then fn() else warn("[DX8 Indo Voice] Gagal kompilasi IDV_esp.lua: " .. tostring(compErr)) end
    end
end)

-- ============================================================
-- LOAD AUTO-SELL MODULE
-- ============================================================
local autoSellPath = "DX8/Games/Indo Voice/IDV_autosell.lua"
pcall(function()
    local content = readfile(autoSellPath)
    if content and content ~= "" then
        local fn, compErr = loadstring(content)
        if fn then fn() else warn("[DX8 Indo Voice] Gagal kompilasi IDV_autosell.lua: " .. tostring(compErr)) end
    end
end)

-- ============================================================
-- LOAD FISHING MODULE
-- ============================================================
local fishingPath = "DX8/Games/Indo Voice/IDV_fishing.lua"
pcall(function()
    local content = readfile(fishingPath)
    if content and content ~= "" then
        local fn, compErr = loadstring(content)
        if fn then fn() else warn("[DX8 Indo Voice] Gagal kompilasi IDV_fishing.lua: " .. tostring(compErr)) end
    end
end)

-- ============================================================
-- LOAD MINING MODULE
-- ============================================================
local miningPath = "DX8/Games/Indo Voice/IDV_mining.lua"
pcall(function()
    local content = readfile(miningPath)
    if content and content ~= "" then
        local fn, compErr = loadstring(content)
        if fn then fn() else warn("[DX8 Indo Voice] Gagal kompilasi IDV_mining.lua: " .. tostring(compErr)) end
    end
end)

-- ============================================================
DX8:Notify("Indo Voice", "Module Indo Voice loaded!", 3)