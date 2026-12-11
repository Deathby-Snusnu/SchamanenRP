-- SPDX-License-Identifier: MPL-2.0
local _, addon = ...

-- Per-character overrides, compatible with the older class addons.
local reserved = {
    HELP=true, STATUS=true, DEBUG=true, LIST=true, MUSIC=true, AMBIENT=true,
    LANGUAGE=true, LANG=true, CHANNEL=true, CHANCE=true, COOLDOWN=true, RACIAL=true,
}
function addon.HasPersonalTextKey(key)
    local pools = addon.db and addon.db.personalTexts
    return type(key) == "string" and key:match("^[A-Z][A-Z0-9_]*$") ~= nil
        and not reserved[key]
        and type(pools) == "table" and type(pools[key]) == "table"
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
    local pool = addon.db.personalTexts[key]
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
