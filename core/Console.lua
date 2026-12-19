-- SPDX-License-Identifier: MPL-2.0
-- RP suite local console contract v2. Identical standalone implementation in
-- each AddOn; no required dependency, no gameplay events or player chat.
local name, addon = ...
local profiles = {
    RPChatMod       = { "C79C6E", "/rc help" },
    RPControlCenter = { "88CCFF", "/rpconfig" },
    JaegerRP        = { "ABD473", "/jrp help", "HUNTER" },
    PaladinRP       = { "F58CBA", "/prp help", "PALADIN" },
    DruidenRP       = { "FF7D0A", "/drp help", "DRUID" },
    HexerRP         = { "9482C9", "/wrp help", "WARLOCK" },
    MagierRP        = { "69CCF0", "/mrp help", "MAGE" },
    KriegerRP       = { "C79C6E", "/krp help", "WARRIOR" },
    PriesterRP      = { "FFFFFF", "/prrp help", "PRIEST" },
    SchurkenRP      = { "FFF569", "/srp help", "ROGUE" },
    SchamanenRP     = { "58A8FF", "/shrp help", "SHAMAN" },
}
local profile = assert(profiles[name], "Unknown RP console profile")
local console = {}
addon.Console = console

-- UI language is the client locale, NOT the independent RP output language.
-- Unsupported/missing locale retains the suite's traditional German UI.
function console.L(de, en, fr)
    local locale
    if type(GetLocale) == "function" then
        local ok, value = pcall(GetLocale)
        if ok then locale = value end
    end
    if locale == "enUS" or locale == "enGB" then return en end
    if locale == "frFR" then return fr end
    return de
end

local function metadata(getter)
    if type(getter) ~= "function" then return nil end
    local ok, value = pcall(getter, name, "Version")
    if ok and type(value) == "string" and value:match("%S")
        and not value:find("[|%c]") then return value end
    return nil
end

function console.Version()
    local modern = type(C_AddOns) == "table" and C_AddOns.GetAddOnMetadata or nil
    return metadata(modern) or metadata(GetAddOnMetadata) or "?"
end

local function color(rgb, value)
    return "|cff" .. rgb .. tostring(value) .. "|r"
end

function console.Notify(message, level)
    local body = tostring(message)
    if level == "error" then body = color("FF6060", body)
    elseif level == "warning" then body = color("FFD166", body) end
    print(color(profile[1], name .. ":") .. " " .. body)
end

function console.ClassMatches()
    if not profile[3] then return true end
    if type(UnitClass) ~= "function" then return nil end
    local _, class = UnitClass("player")
    if type(class) ~= "string" then return nil end
    return class == profile[3]
end

local shown = false
function console.Login()
    if shown then return end
    shown = true
    local matches = console.ClassMatches()
    -- SavedVariables are available by PLAYER_LOGIN, regardless of handler order.
    -- Only a compatible central addon can opt a character into quiet login.
    local core, saved = _G.RPChatMod, _G.RPChatMod_CharacterDB
    if matches == false and type(core) == "table"
        and type(core.defaults) == "table" and core.defaults.quietLogin == false
        and type(saved) == "table" and saved.quietLogin == true then
        return
    end
    local status = color("A6E3A1", console.L("Geladen", "Loaded", "Chargé"))
    if matches == false then
        status = status .. " · " .. color("C0C0C0", console.L(
            "RP inaktiv (andere Klasse) · Einstellungen verfügbar",
            "RP inactive (other class) · Settings available",
            "RP inactif (autre classe) · Paramètres disponibles"))
    end
    print(color(profile[1], name) .. " " .. console.Version() ..
        " | " .. status .. " | " .. profile[2])
end
