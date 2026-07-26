-- ============================================================
--  DX8 Hub — Loader
--  Deteksi game via UniverseId (game.GameId), load modul lokal
-- ============================================================

local VERSION  = "1.0"
local HUB_NAME = "DX8"
local BASE_PATH = "DX8/"

-- Setup a Unique Execution ID so cheat loops don't stack on re-execute
shared.DX8_CurrentExecutionID = os.clock()

-- ============================================================
-- GAME REGISTRY — [UniverseId] = path lokal
-- ============================================================
local games = {
    [9065255580] = BASE_PATH .. "Games/REST AREA/REST AREA.lua",                 -- REST AREA: Tempat Pulang
    [3198546127] = BASE_PATH .. "Games/Indo Voice/Indo Voice.lua",               -- Indo Voice / Sawah Indo
    [6739698191] = BASE_PATH .. "Games/Violence District/Violence District.lua", -- Violence District
    [6701277882] = BASE_PATH .. "Games/Fish It/Fish It.lua",                     -- Fish It    
}

-- ============================================================
-- IDs
-- ============================================================
local universeId = game.GameId
local placeId    = game.PlaceId

print(string.format("[%s v%s] PlaceId: %d | UniverseId: %d", HUB_NAME, VERSION, placeId, universeId))

-- ============================================================
-- LOAD LIBRARY
-- ============================================================
local DX8 = loadstring(readfile(BASE_PATH .. "DX8Library/DX8Lib.lua"))()
_G.DX8_Library = DX8

-- ============================================================
-- CREATE WINDOW
-- ============================================================
local MainWin = DX8:CreateWindow({
    Name      = HUB_NAME,
    Community = "DX8 Hub",
    ToggleKey = Enum.KeyCode.RightShift,
})
_G.DX8_MainWindow = MainWin

-- ============================================================
-- LOAD DX8-Main (universal)
-- ============================================================
local function safeLoad(path)
    local ok, err = pcall(function()
        local content = readfile(path)
        if not content or content == "" then
            warn(string.format("[%s] File kosong / tidak ada: %s", HUB_NAME, path))
            return
        end
        local fn, compErr = loadstring(content)
        if not fn then
            warn(string.format("[%s] Compile error — %s: %s", HUB_NAME, path, tostring(compErr)))
            return
        end
        fn()
    end)
    if not ok then
        warn(string.format("[%s] Runtime error — %s: %s", HUB_NAME, path, tostring(err)))
    end
end

safeLoad(BASE_PATH .. "DX8Library/Universal.lua")

-- ============================================================
-- LOAD GAME MODULE
-- ============================================================
local scriptPath = games[universeId]

if scriptPath then
    print(string.format("[%s] Game supported! UniverseId: %d", HUB_NAME, universeId))
    print(string.format("[%s] Loading: %s", HUB_NAME, scriptPath))
    safeLoad(scriptPath)
else
    local msg = string.format(
        "[%s] Game belum didukung!\nPlaceId: %d | UniverseId: %d",
        HUB_NAME, placeId, universeId
    )
    warn(msg)
    DX8:Notify(HUB_NAME, "Game ini belum punya module. UniverseId: " .. universeId, 5)
end

-- ============================================================
-- UNLOAD TAB
-- ============================================================
local unloadTab = MainWin:CreateTab("Unload", "Events")
local unloadSec = unloadTab:AddSection("Unload Script")

unloadSec:AddButton({
    Title       = "Unload",
    Description = "Unload Script?",
    Callback    = function()
        DX8:ShowCustomConfirm(
            "Do you want to Unload Script?",
            function()
                if shared.DX8_Cleanup then pcall(shared.DX8_Cleanup) end

                local containers = {
                    game:GetService("CoreGui"),
                    game:GetService("Players").LocalPlayer
                        and game:GetService("Players").LocalPlayer:FindFirstChild("PlayerGui")
                }
                if gethui then pcall(function() table.insert(containers, gethui()) end) end

                for _, c in ipairs(containers) do
                    if c then
                        for _, gui in ipairs(c:GetChildren()) do
                            if gui:IsA("ScreenGui") and (
                                gui.Name:find("DX8") or
                                gui.Name:find("Hub") or
                                gui.Name:find(HUB_NAME)
                            ) then
                                pcall(function() gui:Destroy() end)
                            end
                        end
                    end
                end

                print(string.format("[%s] Unloaded!", HUB_NAME))
            end,
            {
                YesText = "Yoi, Bro!",
                NoText  = "No no!"
            }
        )
    end
})

unloadSec:AddButton({
    Title       = "Test",
    Description = "Test button",
    Callback    = function()
        DX8:ShowConfirm(
            "Testing",
            function()
                print("Config deleted!")
            end
        )
    end
})

DX8:Notify(HUB_NAME .. " v" .. VERSION, "Loaded! UniverseId: " .. universeId, 4)