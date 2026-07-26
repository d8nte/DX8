-- ============================================================
--  IDV_mapdetector.lua — Dynamic Map Detection for Indo Voice
--  Reads RS.Status.WorldStatus.Map (StringValue) — official game source
--  Exposes _G.IDV_Map with: Current, OnChange, IsMap, IsIsland, IsCity
-- ============================================================

local RS = game:GetService("ReplicatedStorage")

-- ── GLOBAL CONNECTION HELPER ──────────────────────────────────────────────────
local function RegConn(conn, scope)
    if shared.DX8_RegisterConnection then
        shared.DX8_RegisterConnection(conn, scope)
    end
    return conn
end

-- ── MAP REGISTRY ──────────────────────────────────────────────────────────────
-- Map metadata: add new maps here as they're discovered
-- "id"      = the exact string value from RS.Status.WorldStatus.Map
-- "display" = friendly name for UI / logging
-- "type"    = category ("island", "city", "dungeon", etc.)
local MAP_REGISTRY = {
    Map_01 = { id = "Map_01", display = "Island",        type = "island" },
    Map_02 = { id = "Map_02", display = "City",          type = "city"   },
    Map_03 = { id = "Map_03", display = "Desert Island", type = "island" },
    -- Add more maps here as discovered
}

-- ── CONTAINER PATHS (per map) ─────────────────────────────────────────────────
-- For modules that need to know WHERE data lives on each map.
-- "miningContainer" = path to ActiveMiningStones folder
-- "fishingZone"     = path to FishingZone model
local MAP_DATA = {
    -- All current maps appear to share the same RS.Main structure
    -- Override per-map entry if a future map changes the path
    default = {
        miningContainer = function()
            local wsMain = workspace:FindFirstChild("Main")
            if wsMain and wsMain:FindFirstChild("ActiveMiningStones") then
                return wsMain.ActiveMiningStones
            end
            local rsMain = RS:FindFirstChild("Main")
            return rsMain and rsMain:FindFirstChild("ActiveMiningStones")
        end,
        fishingZone = function()
            local wsMain = workspace:FindFirstChild("Main")
            if wsMain and wsMain:FindFirstChild("FishingZone") then
                return wsMain.FishingZone
            end
            local rsMain = RS:FindFirstChild("Main")
            return rsMain and rsMain:FindFirstChild("FishingZone")
        end,
        miningSpawnPoints = function()
            local wsMain = workspace:FindFirstChild("Main")
            if wsMain and wsMain:FindFirstChild("MiningSpawnPoints") then
                return wsMain.MiningSpawnPoints
            end
            local rsMain = RS:FindFirstChild("Main")
            return rsMain and rsMain:FindFirstChild("MiningSpawnPoints")
        end,
    },
    Map_01 = nil,  -- uses default
    Map_02 = nil,  -- uses default
    Map_03 = nil,  -- uses default
}

-- ── INTERNAL STATE ────────────────────────────────────────────────────────────
local _currentMapId   = "unknown"
local _currentMeta    = nil
local _changeHandlers = {}   -- list of { fn, tag }
local _mapValue       = nil  -- the StringValue instance

-- ── HELPERS ───────────────────────────────────────────────────────────────────
local function getMeta(id)
    return MAP_REGISTRY[id] or {
        id      = id,
        display = id,   -- fallback: raw id as display name
        type    = "unknown",
    }
end

local function getDataTable(id)
    return MAP_DATA[id] or MAP_DATA.default
end

local function fireChange(newId, oldId)
    for _, h in ipairs(_changeHandlers) do
        pcall(h.fn, newId, oldId, getMeta(newId))
    end
end

local function applyMap(id)
    if id == _currentMapId then return end
    local oldId = _currentMapId
    _currentMapId = id
    _currentMeta  = getMeta(id)
    print(string.format("[IDV_Map] Map changed: %s -> %s (%s)", oldId, id, _currentMeta.display))
    fireChange(id, oldId)
end

-- ── INIT ─────────────────────────────────────────────────────────────────────
local function init()
    local status = RS:WaitForChild("Status", 10)
    if not status then warn("[IDV_Map] RS.Status not found"); return end
    local worldStatus = status:WaitForChild("WorldStatus", 10)
    if not worldStatus then warn("[IDV_Map] WorldStatus not found"); return end
    _mapValue = worldStatus:WaitForChild("Map", 10)
    if not _mapValue then warn("[IDV_Map] Map StringValue not found"); return end

    applyMap(_mapValue.Value)

    RegConn(_mapValue.Changed:Connect(function(newVal)
        applyMap(newVal)
    end), "persistent")

    print("[IDV_Map] Ready. Map:", _currentMapId, "(" .. getMeta(_currentMapId).display .. ")")
end

task.spawn(init)

-- ── PUBLIC API ────────────────────────────────────────────────────────────────
local IDV_Map = {}

function IDV_Map.Current()
    return _currentMapId
end

function IDV_Map.Meta()
    return _currentMeta or getMeta(_currentMapId)
end

-- Register callback: fn(newId, oldId, meta) — returns disconnect fn
function IDV_Map.OnChange(fn, tag)
    local entry = { fn = fn, tag = tag or "unnamed" }
    table.insert(_changeHandlers, entry)
    return function()
        for i, h in ipairs(_changeHandlers) do
            if h == entry then table.remove(_changeHandlers, i); break end
        end
    end
end

-- Check by id OR type: IDV_Map.IsMap("Map_01") or IDV_Map.IsMap("island")
function IDV_Map.IsMap(query)
    if _currentMapId == query then return true end
    return getMeta(_currentMapId).type == query
end

function IDV_Map.IsIsland() return IDV_Map.IsMap("island") end
function IDV_Map.IsCity()   return IDV_Map.IsMap("city")   end

-- Get a map-specific instance (miningContainer, fishingZone, miningSpawnPoints)
function IDV_Map.GetData(key)
    local data = getDataTable(_currentMapId)
    if not data then return nil end
    local fn = data[key]
    if type(fn) == "function" then return fn() end
    return fn
end

function IDV_Map.GetMiningContainer()   return IDV_Map.GetData("miningContainer")   end
function IDV_Map.GetFishingZone()       return IDV_Map.GetData("fishingZone")        end
function IDV_Map.GetMiningSpawnPoints() return IDV_Map.GetData("miningSpawnPoints")  end

-- ── GLOBAL EXPORT ─────────────────────────────────────────────────────────────
_G.IDV_Map = IDV_Map

print("[IDV_Map] Module initialized")
return IDV_Map