-- SPDX-License-Identifier: MPL-2.0
local _, addon = ...

-- Optional locale-specific, per-character overrides. Do not initialize,
-- migrate or delete stored maps: missing/malformed values simply fall back.
function addon.GetLocalizedPersonalTexts()
    local db = addon.db
    if type(db) ~= "table" or type(db.personalTextsByLocale) ~= "table" then return nil end
    local lang = addon.GetOutputLanguage and addon.GetOutputLanguage() or db.outputLanguage
    if lang ~= "deDE" and lang ~= "enUS" and lang ~= "frFR" then lang = "deDE" end
    local pools = db.personalTextsByLocale[lang]
    if type(pools) == "table" then return pools end
end

function addon.GetPersonalTextKeys()
    local result = {}
    local function collect(pools)
        if type(pools) ~= "table" then return end
        for key, pool in pairs(pools) do
            if type(key) == "string" and key:match("^[A-Z][A-Z0-9_]*$") and type(pool) == "table" then
                result[key] = true
            end
        end
    end
    collect(addon.db and addon.db.personalTexts)
    collect(addon.GetLocalizedPersonalTexts())
    return result
end

local function readableName(value)
    if type(issecretvalue) == "function" and issecretvalue(value) then return nil end
    if type(value) == "string" and value ~= "" and not value:find("[%c|]") then return value end
end

-- Validate each localized line before random selection. Legacy class pools
-- keep their established rendering and routing unchanged.
local function choosePersonalLine(pool, target, pet)
    if type(pool) ~= "table" then return nil end
    target, pet = readableName(target), readableName(pet)
    local valid = {}
    local function choose(lines, name)
        if type(lines) ~= "table" then return nil end
        valid = {}
        for _, line in ipairs(lines) do
            if type(line) == "string" and not line:find("[%c|]") then
                local missing = line:gsub("%%[%%sp]", ""):find("%", 1, true) ~= nil
                local value = line:gsub("%%([%%a-zA-Z])", function(token)
                    if token == "%" then return "%" end
                    if token == "s" and name then return name end
                    if token == "p" and pet then return pet end
                    missing = true
                    return ""
                end)
                local first, last = value:sub(1,1) == "*", value:sub(-1) == "*"
                local payload = first and last and value:sub(2,-2) or value
                payload = payload:match("^%s*(.-)%s*$")
                if not missing and first == last and payload ~= "" and #payload <= 255
                    and not value:find("[%c|]") and payload:sub(1,1) ~= "/" then
                    valid[#valid+1] = value
                end
            end
        end
        if #valid > 0 then return valid[math.random(#valid)] end
    end
    return choose(pool, target) or (target and choose(pool.ziel, target))
        or choose(pool.gruppe, nil) or choose(pool.ziel, nil)
end

function addon.GetLocalizedPersonalText(key, target, pet)
    local pools = addon.GetLocalizedPersonalTexts()
    return pools and choosePersonalLine(pools[key], target, pet) or nil
end

-- Per-character overrides, compatible with the older class addons.
local reserved = {
    HELP=true, STATUS=true, DEBUG=true, LIST=true, MUSIC=true, AMBIENT=true,
    LANGUAGE=true, LANG=true, CHANNEL=true, CHANCE=true, COOLDOWN=true, RACIAL=true,
}
function addon.HasPersonalTextKey(key)
    local localized = addon.GetLocalizedPersonalTexts()
    local legacy = addon.db and addon.db.personalTexts
    return type(key) == "string" and key:match("^[A-Z][A-Z0-9_]*$") ~= nil
        and not reserved[key]
        and ((localized and type(localized[key]) == "table")
            or (type(legacy) == "table" and type(legacy[key]) == "table"))
end

local function render(line, target)
    if type(line) ~= "string" or line:find("[%c|]") then return nil end
    local missing = false
    local result = line:gsub("%%([%%sp])", function(token)
        if token == "%" then return "%" end
        if token == "s" and target then return target end
        missing = true
        return ""
    end)
    if missing or result:find("[%c|]") then return nil end
    local first, last = result:sub(1,1) == "*", result:sub(-1) == "*"
    if first ~= last then return nil end
    local payload = first and result:sub(2,-2) or result
    payload = payload:match("^%s*(.-)%s*$")
    if payload == "" or #payload > 255 then return nil end
    return result
end

local function choose(pool, target)
    if type(pool) ~= "table" then return nil end
    local valid = {}
    for _, line in ipairs(pool) do
        local text = render(line, target)
        if text then valid[#valid+1] = text end
    end
    if #valid == 0 then return nil end
    return valid[math.random(#valid)]
end

function addon.GetPersonalText(key, target)
    if not addon.HasPersonalTextKey(key) then return nil end
    if type(issecretvalue) == "function" and issecretvalue(target) then target = nil end
    if type(target) ~= "string" or target == "" then target = nil end
    local localized = addon.GetLocalizedPersonalText(key, target)
    if localized then return localized end
    local pools = addon.db.personalTexts
    local pool = type(pools) == "table" and pools[key]
    if type(pool) ~= "table" then return nil end
    if #pool > 0 then
        local text = choose(pool, target)
        if text then return text end
    end
    if target then
        local text = choose(pool.ziel, target)
        if text then return text end
    end
    return choose(pool.gruppe, nil) or choose(pool.ziel, nil)
end
