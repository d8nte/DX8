-- ============================================================
--  DX8_SaveManager.lua
--  Manajer Konfigurasi & Penyimpanan Fitur
-- ============================================================

local HttpService = game:GetService("HttpService")

local SaveManager = {
    Folder = "dx8_profiles",
    Toggles = {},
    Sliders = {},
}

-- Buat folder profil jika belum ada
local function ensureFolder()
    pcall(function()
        if makefolder then
            makefolder(SaveManager.Folder)
        end
    end)
end

function SaveManager:Init()
    ensureFolder()
end

function SaveManager:BindToggle(name, toggleObj)
    self.Toggles[name] = toggleObj
end

function SaveManager:BindSlider(name, sliderObj)
    self.Sliders[name] = sliderObj
end

function SaveManager:GetConfigs()
    ensureFolder()
    local configs = {}
    local success, files = pcall(function()
        if listfiles then
            return listfiles(self.Folder)
        end
        return {}
    end)
    
    if success and files then
        for _, filePath in ipairs(files) do
            local name = filePath:match("([^/\\]+)%.json$")
            if name then
                table.insert(configs, name)
            end
        end
    end
    return configs
end

function SaveManager:Save(name)
    ensureFolder()
    local data = {
        Toggles = {},
        Sliders = {},
    }
    for k, obj in pairs(self.Toggles) do
        if obj.Get then
            data.Toggles[k] = obj:Get()
        end
    end
    for k, obj in pairs(self.Sliders) do
        if obj.Get then
            data.Sliders[k] = obj:Get()
        end
    end

    local path = self.Folder .. "/" .. name .. ".json"
    local success, err = pcall(function()
        writefile(path, HttpService:JSONEncode(data))
    end)
    return success, err
end

function SaveManager:Load(name)
    local path = self.Folder .. "/" .. name .. ".json"
    if not isfile or not isfile(path) then
        return false, "File tidak ditemukan"
    end

    local success, content = pcall(readfile, path)
    if not success then
        return false, "Gagal membaca file: " .. tostring(content)
    end

    local decodeSuccess, data = pcall(function()
        return HttpService:JSONDecode(content)
    end)
    if not decodeSuccess or type(data) ~= "table" then
        return false, "Format JSON tidak valid"
    end

    -- Terapkan nilai Toggle
    if data.Toggles then
        for k, val in pairs(data.Toggles) do
            local obj = self.Toggles[k]
            if obj and obj.Set then
                pcall(function() obj:Set(val) end)
            end
        end
    end

    -- Terapkan nilai Slider
    if data.Sliders then
        for k, val in pairs(data.Sliders) do
            local obj = self.Sliders[k]
            if obj and obj.Set then
                pcall(function() obj:Set(val) end)
            end
        end
    end

    return true
end

return SaveManager
