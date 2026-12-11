-- SPDX-License-Identifier: MPL-2.0
-- Shared class console contract. Local diagnostics only: never send RP chat.
local _, addon = ...
local function flag(value)
    return value and "an" or "aus"
end
local function pending()
    if type(addon.HasPendingAmbient) ~= "function" then return "unbekannt" end
    return addon.HasPendingAmbient() and "ja" or "nein"
end
local function language()
    return type(addon.GetOutputLanguage) == "function" and addon.GetOutputLanguage()
        or addon.db.outputLanguage
end
local function remaining()
    local getter = addon.GetRemainingCooldown or addon.CooldownRemaining
    if type(getter) ~= "function" then return "unbekannt" end
    local value = getter()
    return type(value) == "number" and (tostring(math.ceil(math.max(0, value))) .. "s") or "unbekannt"
end
local function personalCount()
    local count = 0
    if type(addon.db.personalTexts) == "table" then
        for key, pool in pairs(addon.db.personalTexts) do
            if type(key) == "string" and type(pool) == "table" then count = count + 1 end
        end
    end
    return count
end

function addon.CommandHelp(prefix)
    addon.Notify(prefix .. " help | ? | status | debug | list [racial|all]")
    addon.Notify(prefix .. " chance 0-100 | cooldown 0-3600 | racial 0-100")
    addon.Notify(prefix .. " language/lang deDE|enUS|frFR | channel")
    addon.Notify(prefix .. " ambient on|off|status|test | chance 0-100 | interval MIN MAX | combat on/off")
    addon.Notify(prefix .. " music on|off|status|chance 0-100")
    addon.Notify("chance, cooldown, racial, language/lang und channel ohne Wert zeigen die Einstellung.")
end

function addon.CommandStatus()
    local db = addon.db
    addon.Notify("Status: " .. (addon.ready and "bereit" or "nicht bereit"))
    addon.Notify("Chance: " .. tostring(db.textChance) .. "% | Cooldown: " ..
        tostring(db.cooldown) .. "s | Rest: " .. remaining() ..
        " | Volkstexte: " .. tostring(db.racialTextChance) .. "%")
    addon.Notify("Sprache: " .. tostring(language()) .. " | Kanal: " .. tostring(db.chatChannel))
    addon.Notify("Ambient: " .. flag(db.ambientEnabled) .. " | Chance: " ..
        tostring(db.ambientChance) .. "% | Intervall: " .. tostring(db.ambientMinInterval) ..
        "-" .. tostring(db.ambientMaxInterval) .. "s | Kampf: " ..
        flag(db.ambientInCombat) .. " | Vorgemerkt " .. pending())
    addon.Notify("MusicRP: " .. flag(db.musicEnabled) .. " | Chance: " ..
        tostring(db.musicChance) .. "% | Persoenliche Schluessel: " .. personalCount())
end

function addon.CommandDebug(expectedClass, version)
    addon.CommandStatus()
    local _, class = UnitClass("player")
    local _, race = UnitRace("player")
    addon.Notify("Debug: Version=" .. version .. " | Klasse=" .. tostring(class) ..
        " | Erwartet=" .. expectedClass .. " | Volk=" .. tostring(race))
    addon.Notify("Klassenfilter: " .. (class == expectedClass and "passend" or "Ausgabe gesperrt") ..
        " | RPChatMod=" .. (type(_G.RPChatMod) == "table" and "geladen" or "nicht geladen"))
    local locales = {}
    for _, code in ipairs({"deDE", "enUS", "frFR"}) do
        if type(addon.localeData) == "table" and type(addon.localeData[code]) == "table" then
            locales[#locales+1] = code
        end
    end
    addon.Notify("Sprachdaten: " .. table.concat(locales, ", ") ..
        " | SavedVariables: " .. type(addon.db))
end

-- Returns true only for commands fully handled here. Existing class-specific
-- parsing, language setters, channel validation and ability keys stay intact.
function addon.HandleCommandQuery(command, argument, prefix)
    local fields = {chance="textChance", cooldown="cooldown", racial="racialTextChance",
        channel="chatChannel", language="outputLanguage", lang="outputLanguage"}
    local field = fields[command]
    if field and argument == "" then
        local value = field == "outputLanguage" and language() or addon.db[field]
        addon.Notify(command .. ": " .. tostring(value))
        return true
    end
    if command ~= "racial" then return false end
    local n = argument:match("^%d+$") and tonumber(argument)
    if not n or n < 0 or n > 100 or n ~= math.floor(n) then
        addon.Notify("Benutzung: " .. prefix .. " racial 0-100")
        return true
    end
    addon.db.racialTextChance = n
    addon.Notify("Volkstexte: " .. tostring(n) .. "%")
    return true
end
