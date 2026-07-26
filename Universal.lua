-- ============================================================
--  DX8-Main.lua  — Universal Features
--  Fitur-fitur yang berlaku di SEMUA game
--  Fitur game-spesifik ada di Games/<NamaGame>.lua
-- ============================================================

local win = _G.DX8_MainWindow
local DX8 = _G.DX8_Library

if not win or not DX8 then
    warn("[DX8 Error] Window or Library not Ready yet")
    return
end

if shared.DX8_Features_Cleanup then pcall(shared.DX8_Features_Cleanup) end

-- ============================================================
-- #14 Window State — restore last position on load
-- ============================================================
pcall(function() win:LoadState() end)

-- ============================================================
-- #9/#10 Flag System — load saved flags from previous session
-- ============================================================
pcall(function() DX8.Config:LoadFlags("main") end)

-- ============================================================
-- SERVICES
-- ============================================================
local Players           = game:GetService("Players")
local UserInputService  = game:GetService("UserInputService")
local LocalPlayer       = Players.LocalPlayer
local currentScriptID   = shared.DX8_CurrentExecutionID

-- ============================================================
-- FEATURE STATE
-- ============================================================
local autoSprintLoop  = false
local infJumpConn     = nil
local Connections     = {}

local function AddConnection(conn)
    table.insert(Connections, conn)
end

-- ============================================================
-- CLEANUP
-- ============================================================
local function UnloadFeatures()
    autoSprintLoop = false

    if infJumpConn then
        pcall(function() infJumpConn:Disconnect() end)
        infJumpConn = nil
    end

    for _, conn in pairs(Connections) do
        if conn then pcall(function() conn:Disconnect() end) end
    end
    Connections = {}

    pcall(function() DX8.Config:SaveFlags("main") end)
    print("[DX8 Features] Aksi cheat & loop fitur berhasil dibersihkan.")
end
shared.DX8_Features_Cleanup = UnloadFeatures

local originalCleanup = shared.DX8_Cleanup
shared.DX8_Cleanup = function()
    UnloadFeatures()
    if originalCleanup then originalCleanup() end
end

-- ============================================================
-- EVENTS
-- ============================================================
DX8.on("ThemeChanged", function(name)
    DX8:Notify("Tema Berganti", "Tema aktif sekarang: " .. tostring(name), 2)
end)

DX8.on("ConfigLoaded", function(name)
    if name ~= "flags" then
        DX8:Notify("Config Dimuat", "Konfigurasi '" .. tostring(name) .. "' berhasil dimuat.", 2)
    end
end)

DX8.on("ConfigSaved", function(name)
    if name == "main" then
        DX8:Notify("Config Tersimpan", "Semua flag disimpan ke profil 'main'.", 2)
    end
end)

-- ============================================================
-- TABS
-- ============================================================
local mainTab     = win:CreateTab("Main Features", "Home")
local settingsTab = win:CreateTab("Settings", "Settings")

-- ============================================================
-- SECTION: PLAYER
-- ============================================================
local playerSection = mainTab:AddSection("Player")

-- AUTO SPRINT
local sprintToggle = playerSection:AddToggle({
    Title       = "Auto Sprint",
    Default     = DX8.GetFlag("AutoSprint") or false,
    Flag        = "AutoSprint",
    Description = "Jaga WalkSpeed tetap di 25 secara otomatis.",
    Tooltip     = "Aktif = WalkSpeed 25, Mati = WalkSpeed normal.",
    Callback    = function(state)
        autoSprintLoop = state
        if state then
            task.spawn(function()
                while autoSprintLoop and shared.DX8_CurrentExecutionID == currentScriptID do
                    local char = LocalPlayer.Character
                    local hum  = char and char:FindFirstChildOfClass("Humanoid")
                    if hum and hum.WalkSpeed < 25 then hum.WalkSpeed = 25 end
                    task.wait(0.5)
                end
            end)
        else
            local char = LocalPlayer.Character
            local hum  = char and char:FindFirstChildOfClass("Humanoid")
            if hum then hum.WalkSpeed = 16 end
        end
    end
})

-- INFINITE JUMP
playerSection:AddToggle({
    Title       = "Infinite Jump",
    Default     = DX8.GetFlag("InfiniteJump") or false,
    Flag        = "InfiniteJump",
    Description = "Lompat tanpa batas, bahkan di udara.",
    Tooltip     = "Konek ke JumpRequest setiap kali diaktifkan.",
    Callback    = function(state)
        if infJumpConn then infJumpConn:Disconnect() end
        if state then
            infJumpConn = UserInputService.JumpRequest:Connect(function()
                local char = LocalPlayer.Character
                local hum  = char and char:FindFirstChildOfClass("Humanoid")
                if hum then hum:ChangeState("Jumping") end
            end)
            DX8:Notify("Infinite Jump", "Aktif!", 2)
        else
            DX8:Notify("Infinite Jump", "Dimatikan.", 2)
        end
    end
})

-- JUMP POWER
playerSection:AddSlider({
    Title       = "Jump Power",
    Min         = 50,
    Max         = 1000,
    Step        = 10,
    Default     = DX8.GetFlag("JumpPower") or 50,
    Flag        = "JumpPower",
    Description = "Atur kekuatan lompatan (50–1000).",
    Tooltip     = "Klik angka di kanan untuk input manual.",
    Callback    = function(value)
        local char = LocalPlayer.Character
        local hum  = char and char:FindFirstChildOfClass("Humanoid")
        if hum then
            hum.UseJumpPower = true
            hum.JumpPower    = value
        end
    end
})

-- CHANGE USERNAME
playerSection:AddTextBox({
    Title       = "Ganti Username Lokal",
    Placeholder = "Ketik nama baru...",
    Validate    = "Text",
    Flag        = "LocalUsername",
    Description = "Ganti nama lokal (tidak memengaruhi server).",
    Tooltip     = "Perubahan hanya terlihat di client kamu sendiri.",
    Callback    = function(text)
        if text ~= "" then
            DX8:Notify("Username", "Nama lokal diubah ke: " .. text, 3)
        end
    end
})

-- ============================================================
-- SECTION: TELEPORT
-- ============================================================
local tpSection = mainTab:AddSection("Teleport Player")

local function getOnlinePlayers()
    local names = {}
    for _, p in ipairs(Players:GetPlayers()) do
        if p ~= LocalPlayer then table.insert(names, p.Name) end
    end
    if #names == 0 then table.insert(names, "Tidak ada player lain") end
    return names
end

local initialList        = getOnlinePlayers()
local selectedPlayerName = initialList[1] or "Tidak ada player lain"
local playerDropdown

playerDropdown = tpSection:AddDropdown({
    Title       = "Pilih Player",
    List        = initialList,
    Default     = initialList[1],
    Description = "Pilih player target untuk aksi Teleport.",
    Tooltip     = "Klik Refresh untuk update daftar player terbaru.",
    Buttons     = {
        {
            Text     = "Teleport",
            Callback = function(targetName)
                selectedPlayerName = targetName
                if selectedPlayerName == "Tidak ada player lain" or selectedPlayerName == "" then
                    DX8:Notify("Teleport Gagal", "Pilih nama player aktif dulu!", 3)
                    return
                end
                local target    = Players:FindFirstChild(selectedPlayerName)
                local localChar = LocalPlayer.Character
                if target and target.Character and target.Character:FindFirstChild("HumanoidRootPart")
                    and localChar and localChar:FindFirstChild("HumanoidRootPart") then
                    localChar.HumanoidRootPart.CFrame = target.Character.HumanoidRootPart.CFrame * CFrame.new(0, 3, 0)
                    DX8:Notify("Teleport", "Berhasil ke " .. selectedPlayerName, 3)
                else
                    DX8:Notify("Teleport Gagal", "Karakter tidak ditemukan/aktif!", 3)
                end
            end
        },
        {
            Text     = "Refresh",
            Callback = function()
                local updated = getOnlinePlayers()
                playerDropdown:Refresh(updated)
                selectedPlayerName = updated[1] or "Tidak ada player lain"
                DX8:Notify("Refresh", "Daftar player diperbarui.", 2)
            end
        }
    }
})

-- ============================================================
-- TAB: SETTINGS
-- ============================================================
local configSection = settingsTab:AddSection("Config Manager")

configSection:AddButton({
    Title       = "Simpan Config",
    Description = "Simpan semua nilai flag saat ini ke disk.",
    Callback    = function()
        local ok = DX8.Config:SaveFlags("main")
        DX8:Notify(ok and "Config Tersimpan" or "Gagal Simpan",
            ok and "Tersimpan ke profil 'main'." or "Error saat menyimpan.", 3)
    end
})

configSection:AddButton({
    Title       = "Muat Config",
    Description = "Muat flag dari disk.",
    Callback    = function()
        DX8.Config:LoadFlags("main")
        if DX8.GetFlag("AutoSprint") ~= nil then
            sprintToggle:Set(DX8.GetFlag("AutoSprint") == true)
        end
        DX8:Notify("Config Dimuat", "Flag berhasil dimuat dari 'main'.", 3)
    end
})

configSection:AddButton({
    Title       = "Hapus Config",
    Confirm     = true,
    Description = "Hapus profil config 'main' dari disk.",
    Callback    = function()
        DX8.Config:Delete("main")
        DX8:Notify("Config Dihapus", "Profil 'main' dihapus.", 3)
    end
})

-- THEME
local themeSection = settingsTab:AddSection("Tema UI")

themeSection:AddDropdown({
    Title       = "Pilih Tema",
    List        = {"Default", "Dark", "Neon", "Midnight"},
    Default     = "Default",
    Flag        = "ActiveTheme",
    Description = "Ganti tema warna seluruh UI secara langsung.",
    Callback    = function(themeName)
        pcall(function() DX8.Theme:SetTheme(themeName) end)
    end
})

themeSection:AddSlider({
    Title       = "Skala UI (Mobile/PC)",
    Min         = 70,
    Max         = 130,
    Step        = 5,
    Default     = DX8.GetFlag("UIScaleValue") or 100,
    Flag        = "UIScaleValue",
    Description = "Atur ukuran tampilan UI secara bebas (70% hingga 130%).",
    Callback    = function(val)
        pcall(function()
            if win and win.SetScale then
                win:SetScale(val / 100)
            end
        end)
    end
})

-- DEVELOPER
local debugSection = settingsTab:AddSection("Developer")

debugSection:AddButton({
    Title       = "Load Test Feature",
    Description = "Muat modul pengujian UI (Test Feature) untuk mencoba semua komponen & dialog.",
    Callback    = function()
        local testPath = "DX8/Games/Test Feature/Test Feature.lua"
        local ok, content = pcall(readfile, testPath)
        if ok and content and content ~= "" then
            local fn, err = loadstring(content)
            if fn then
                fn()
            else
                DX8:Notify("Error", "Gagal kompilasi Test Feature: " .. tostring(err), 4)
            end
        else
            DX8:Notify("Error", "File Test Feature tidak ditemukan: " .. testPath, 4)
        end
    end
})

debugSection:AddToggle({
    Title       = "Debug Mode",
    Default     = DX8.Debug or true,
    Flag        = "DebugMode",
    Description = "Aktifkan logging DX8 ke Output.",
    Callback    = function(state)
        DX8.Debug = state
        DX8:Notify("Debug Mode", state and "Logging aktif." or "Logging dimatikan.", 2)
    end
})

debugSection:AddLabel({
    Title = "DX8 Library  v" .. (DX8.Version or "?"),
})

-- ============================================================
print("[DX8-Main] Universal features loaded.")
DX8:Notify("DX8 Ready!", "Menu berhasil dimuat. RightShift untuk toggle.", 4)