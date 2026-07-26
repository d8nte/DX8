-- ============================================================
--  IDV_autosell.lua — Smart Auto-Sell Engine with Pathfinding
--  Pathfinds & walks to Shop NPC (OreShop or FishShop), sells items,
--  waits for sell validation, and resumes previous activity!
-- ============================================================

local Workspace         = game:GetService("Workspace")
local Players           = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local LocalPlayer = Players.LocalPlayer

-- ── HELPERS: SHOP NPC FINDER ──────────────────────────────────────────────────
local function getShopNPC(shopName)
    local world = Workspace:FindFirstChild("World")
    if not world then return nil end

    local mapVal = ReplicatedStorage:FindFirstChild("Status")
        and ReplicatedStorage.Status:FindFirstChild("WorldStatus")
        and ReplicatedStorage.Status.WorldStatus:FindFirstChild("Map")
    local mapName = mapVal and mapVal.Value or "Map_01"

    local currentMap = world:FindFirstChild(mapName)
    if not currentMap then return nil end

    local assetFolder = currentMap:FindFirstChild("Asset")
    local shopFolder  = assetFolder and assetFolder:FindFirstChild("ShopNPC")

    if shopFolder then
        return shopFolder:FindFirstChild(shopName)
    end
    return nil
end

local function getShopPosition(shopName)
    local npc = getShopNPC(shopName)
    if not npc then return nil end

    if npc:IsA("Model") then
        local primary = npc.PrimaryPart or npc:FindFirstChild("HumanoidRootPart") or npc:FindFirstChildWhichIsA("BasePart")
        if primary then return primary.Position end
        return npc:GetBoundingBox().Position
    elseif npc:IsA("BasePart") then
        return npc.Position
    end
    return nil
end

-- ── SELL FILTER CONSTANTS ─────────────────────────────────────────────────────
local ALL_ORE_TIERS = {
    "Ancient",
    "Mythic",
    "Legend",
    "Epic",
    "Rare",
    "Uncommon",
    "Common"
}

-- ── AUTO SELL ORES ────────────────────────────────────────────────────────────
-- keepList: table/set of tier names to SKIP (not sell). e.g. {"Ancient"=true} or {"Ancient","Mythic"}
-- onComplete: callback(success: bool, serverMsg: string)
local function sellOres(keepList, onComplete)
    -- Support old single-arg call: sellOres(callback)
    if type(keepList) == "function" then
        onComplete = keepList
        keepList   = {}
    end
    keepList = keepList or {}

    -- Normalize: accept both array {"Ancient","Mythic"} and set {Ancient=true}
    local keepSet = {}
    for k, v in pairs(keepList) do
        if type(k) == "number" then
            keepSet[v] = true        -- array form
        else
            keepSet[k] = v           -- set form {name=true}
        end
    end

    -- Build list of tiers to SELL (all tiers NOT in keepSet)
    local tiersToSell = {}
    for _, tier in ipairs(ALL_ORE_TIERS) do
        if not keepSet[tier] then
            table.insert(tiersToSell, tier)
        end
    end

    task.spawn(function()
        local grf           = ReplicatedStorage:FindFirstChild("GameRemoteFunctions")
        local sellAllRemote = grf and grf:FindFirstChild("SellAllOreFunction")

        local shopPos = getShopPosition("OreShop")
        if not shopPos then
            warn("[IDV_AutoSell] OreShop NPC position not found!")
            if onComplete then onComplete(false, "OreShop NPC position not found") end
            return
        end

        -- Pause mining walk while auto-selling
        if _G.Mining and _G.Mining.PauseForSell then
            pcall(_G.Mining.PauseForSell)
        end

        -- 1. Pathfind & walk to OreShop NPC
        print("[IDV_AutoSell] Starting Auto-Sell Ores — selling " .. #tiersToSell .. "/" .. #ALL_ORE_TIERS .. " tiers...")
        if _G.IDV_Pathfinding and _G.IDV_Pathfinding.WalkTo then
            print("[IDV_AutoSell] Pathfinding to OreShop NPC...")
            _G.IDV_Pathfinding.WalkTo(shopPos, { speed = 32 })

            local deadline = os.clock() + 35
            while os.clock() < deadline do
                task.wait(0.2)
                local char = LocalPlayer.Character
                local hrp  = char and char:FindFirstChild("HumanoidRootPart")
                if hrp and (hrp.Position - shopPos).Magnitude <= 12 then break end
                if not _G.IDV_Pathfinding.IsWalking() then break end
            end
            pcall(_G.IDV_Pathfinding.Stop)
        end

        -- 2. Invoke SellAllOreFunction with tier payload
        print("[IDV_AutoSell] Arrived at OreShop. Invoking SellAllOreFunction with " .. #tiersToSell .. " tiers...")
        local success   = false
        local serverMsg = nil

        if sellAllRemote then
            local resTable = nil
            local ok, err = pcall(function()
                resTable = table.pack(sellAllRemote:InvokeServer(tiersToSell))
            end)

            if ok and resTable then
                success   = resTable[1] == true
                serverMsg = type(resTable[2]) == "string" and resTable[2] or (resTable[2] ~= nil and tostring(resTable[2]) or nil)
                print("[IDV_AutoSell] SellAllOreFunction result -> success:", success, "msg:", tostring(serverMsg))
            else
                serverMsg = tostring(err or "Invoke failed")
                print("[IDV_AutoSell] SellAllOreFunction invoke error:", serverMsg)
            end
        else
            serverMsg = "SellAllOreFunction remote not found"
            warn("[IDV_AutoSell] " .. serverMsg)
        end

        -- Wait delay for sell animation / inventory refresh
        task.wait(1.5)

        -- Resume mining engine and auto-walk back to ores
        if _G.Mining and _G.Mining.ResumeAfterSell then
            pcall(_G.Mining.ResumeAfterSell)
        end

        if onComplete then onComplete(success, serverMsg) end
    end)
end

-- ── AUTO SELL FISH ────────────────────────────────────────────────────────────
local function sellFish(onComplete)
    task.spawn(function()
        print("[IDV_AutoSell] Starting Auto-Sell Fish pathfinding workflow...")

        local shopPos = getShopPosition("FishShop")
        if not shopPos then
            warn("[IDV_AutoSell] FishShop NPC position not found!")
            if onComplete then onComplete(false, "FishShop NPC position not found") end
            return
        end

        -- 1. Pathfind & walk to FishShop NPC
        if _G.IDV_Pathfinding and _G.IDV_Pathfinding.WalkTo then
            print("[IDV_AutoSell] Pathfinding to FishShop NPC...")
            _G.IDV_Pathfinding.WalkTo(shopPos, { speed = 32 })

            local deadline = os.clock() + 35
            while os.clock() < deadline do
                task.wait(0.2)
                local char = LocalPlayer.Character
                local hrp  = char and char:FindFirstChild("HumanoidRootPart")
                if hrp and (hrp.Position - shopPos).Magnitude <= 12 then break end
                if not _G.IDV_Pathfinding.IsWalking() then break end
            end
            pcall(_G.IDV_Pathfinding.Stop)
        end

        -- 2. Invoke Sell All Fish Remote
        print("[IDV_AutoSell] Arrived at FishShop. Invoking SellAllFishFunction...")
        local grf           = ReplicatedStorage:FindFirstChild("GameRemoteFunctions")
        local sellAllRemote = grf and grf:FindFirstChild("SellAllFishFunction")

        local success   = false
        local serverMsg = nil

        if sellAllRemote then
            local resTable = nil
            local ok, err = pcall(function()
                resTable = table.pack(sellAllRemote:InvokeServer())
            end)

            if ok and resTable then
                success   = resTable[1] == true
                serverMsg = type(resTable[2]) == "string" and resTable[2] or (resTable[2] ~= nil and tostring(resTable[2]) or nil)
                print("[IDV_AutoSell] SellAllFishFunction result -> success:", success, "msg:", tostring(serverMsg))
            else
                serverMsg = tostring(err or "Invoke failed")
            end
        else
            serverMsg = "SellAllFishFunction remote not found"
        end

        task.wait(1.5)

        if onComplete then
            onComplete(success, serverMsg)
        end
    end)
end

-- ── DEDICATED SHOP & AUTO SELL UI TAB ─────────────────────────────────────────
pcall(function()
    local DX8 = _G.DX8_Library
    local win = _G.DX8_MainWindow
    if not DX8 or not win then return end

    local shopTab    = win:CreateTab("Shop", "Shop & Auto Sell")
    local oreShopSec = shopTab:AddSection("⛏️ Ore Shop & Auto Sell")
    local fishShopSec= shopTab:AddSection("🐟 Fish Shop & Auto Sell")

    -- 1. Ore Shop Section
    oreShopSec:AddButton({
        Title = "💰 Walk & Sell Ores",
        Description = "Pathfind dan berjalan otomatis ke OreShop NPC lalu menjual ore.",
        Callback = function()
            if _G.IDV_AutoSell and _G.IDV_AutoSell.SellOres then
                local keepList = (_G.Mining_CFG and _G.Mining_CFG.KEEP_ORES) or {}
                local keepCount = 0
                for _ in pairs(keepList) do keepCount = keepCount + 1 end
                local msg = keepCount > 0 and ("Menjual ore (tahan " .. keepCount .. " tier)...") or "Menjual semua ore..."
                DX8:Notify("Auto Sell", msg, 3)
                _G.IDV_AutoSell.SellOres(keepList, function(success, serverMsg)
                    if serverMsg and serverMsg ~= "" then
                        local title = success and "Auto Sell Success" or "Auto Sell"
                        DX8:Notify(title, serverMsg, 4)
                    end
                end)
            end
        end
    })

    local ALL_ORE_TIERS = { "Ancient", "Mythic", "Legend", "Epic", "Rare", "Uncommon", "Common" }
    oreShopSec:AddDropdown({
        Title       = "Keep Ore Tiers (Don't Sell)",
        List        = ALL_ORE_TIERS,
        Default     = {},
        Flag        = "ShopKeepOres",
        MultiSelect = true,
        Callback    = function(v)
            if _G.Mining_CFG then _G.Mining_CFG.KEEP_ORES = v end
            if type(v) == "table" and next(v) then
                DX8:Notify("Sell Filter", "Tahan tier: " .. table.concat(v, ", "), 3)
            else
                DX8:Notify("Sell Filter", "Jual semua tier (tidak ada yang ditahan)", 2)
            end
        end
    })

    -- 2. Fish Shop Section
    fishShopSec:AddButton({
        Title = "🚶 Walk & Sell All Fish",
        Description = "Pathfind dan berjalan otomatis ke FishShop NPC lalu menjual semua ikan.",
        Callback = function()
            DX8:Notify("Auto Sell", "Berjalan ke FishShop NPC...", 3)
            if _G.IDV_AutoSell and _G.IDV_AutoSell.SellFish then
                _G.IDV_AutoSell.SellFish(function(success, serverMsg)
                    if serverMsg and serverMsg ~= "" then
                        local title = success and "Auto Sell Fish Success" or "Auto Sell Fish"
                        DX8:Notify(title, serverMsg, 4)
                    end
                end)
            end
        end
    })
end)

-- ── PUBLIC API EXPORT ─────────────────────────────────────────────────────────
local IDV_AutoSell = {
    SellOres     = sellOres,
    SellFish     = sellFish,
    GetOreShop   = function() return getShopPosition("OreShop") end,
    GetFishShop  = function() return getShopPosition("FishShop") end,
}

_G.IDV_AutoSell = IDV_AutoSell
print("[IDV_AutoSell] Pathfinding Auto-Sell Engine Loaded with Dedicated Shop Tab")
return IDV_AutoSell
