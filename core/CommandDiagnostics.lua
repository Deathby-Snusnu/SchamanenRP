-- SPDX-License-Identifier: MPL-2.0
-- Shared class console contract. Local diagnostics only: never send RP chat.
local _, addon = ...
local L = addon.Console.L
local function flag(value)
    return value and L("an", "on", "actif") or L("aus", "off", "inactif")
end
local function pending()
    if type(addon.HasPendingAmbient) ~= "function" then return L("unbekannt", "unknown", "inconnu") end
    return addon.HasPendingAmbient() and L("ja", "yes", "oui") or L("nein", "no", "non")
end
local function language()
    return type(addon.GetOutputLanguage) == "function" and addon.GetOutputLanguage()
        or addon.db.outputLanguage
end
local function remaining()
    local getter = addon.GetRemainingCooldown or addon.CooldownRemaining
    if type(getter) ~= "function" then return L("unbekannt", "unknown", "inconnu") end
    local value = getter()
    return type(value) == "number" and (tostring(math.ceil(math.max(0, value))) .. "s") or L("unbekannt", "unknown", "inconnu")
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
    addon.Notify(L("chance, cooldown, racial, language/lang und channel ohne Wert zeigen die Einstellung.",
        "chance, cooldown, racial, language/lang and channel without a value show the setting.",
        "chance, cooldown, racial, language/lang et channel sans valeur affichent le réglage."))
end

function addon.CommandStatus()
    local db = addon.db
    local status = addon.ready and L("bereit", "ready", "prêt") or L("nicht bereit", "not ready", "non prêt")
    if addon.Console.ClassMatches() == false then
        status = status .. L(" | RP inaktiv (andere Klasse)", " | RP inactive (other class)", " | RP inactif (autre classe)")
    end
    addon.Notify(L("Status: ", "Status: ", "État : ") .. status)
    addon.Notify(L("Chance: ", "Chance: ", "Chance : ") .. tostring(db.textChance) .. L("% | Cooldown: ", "% | Cooldown: ", "% | Recharge : ") ..
        tostring(db.cooldown) .. "s" .. L(" | Rest: ", " | Remaining: ", " | Reste : ") .. remaining() ..
        L(" | Volkstexte: ", " | Racial texts: ", " | Textes raciaux : ") .. tostring(db.racialTextChance) .. "%")
    addon.Notify(L("Sprache: ", "Language: ", "Langue : ") .. tostring(language()) ..
        L(" | Kanal: ", " | Channel: ", " | Canal : ") .. tostring(db.chatChannel))
    addon.Notify(L("Ambient: ", "Ambient: ", "Ambiance : ") .. flag(db.ambientEnabled) .. L(" | Chance: ", " | Chance: ", " | Chance : ") ..
        tostring(db.ambientChance) .. "%" .. L(" | Intervall: ", " | Interval: ", " | Intervalle : ") ..
        tostring(db.ambientMinInterval) .. "-" .. tostring(db.ambientMaxInterval) .. "s" ..
        L(" | Kampf: ", " | Combat: ", " | Combat : ") .. flag(db.ambientInCombat) ..
        L(" | Vorgemerkt ", " | Pending ", " | En attente ") .. pending())
    addon.Notify(L("MusicRP: ", "MusicRP: ", "MusicRP : ") .. flag(db.musicEnabled) .. L(" | Chance: ", " | Chance: ", " | Chance : ") ..
        tostring(db.musicChance) .. "%" .. L(" | Persönliche Schlüssel: ", " | Personal keys: ", " | Clés personnelles : ") .. personalCount())
end

function addon.CommandDebug(expectedClass)
    addon.CommandStatus()
    local _, class = UnitClass("player")
    local _, race = UnitRace("player")
    addon.Notify("Debug: Version=" .. addon.Console.Version() ..
        L(" | Klasse=", " | Class=", " | Classe=") .. tostring(class) ..
        L(" | Erwartet=", " | Expected=", " | Attendue=") .. expectedClass ..
        L(" | Volk=", " | Race=", " | Race=") .. tostring(race))
    addon.Notify(L("Klassenfilter: ", "Class filter: ", "Filtre de classe : ") ..
        (class == expectedClass and L("passend", "matches", "compatible")
            or L("Ausgabe gesperrt", "RP blocked", "RP bloqué")) ..
        " | RPChatMod=" .. (type(_G.RPChatMod) == "table" and L("geladen", "loaded", "chargé")
            or L("nicht geladen", "not loaded", "non chargé")))
    local locales = {}
    for _, code in ipairs({"deDE", "enUS", "frFR"}) do
        if type(addon.localeData) == "table" and type(addon.localeData[code]) == "table" then
            locales[#locales+1] = code
        end
    end
    addon.Notify(L("Sprachdaten: ", "Locale data: ", "Données linguistiques : ") .. table.concat(locales, ", ") ..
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
        addon.Notify(L("Benutzung: ", "Usage: ", "Utilisation : ") .. prefix .. " racial 0-100", "error")
        return true
    end
    addon.db.racialTextChance = n
    addon.Notify(L("Volkstexte: ", "Racial texts: ", "Textes raciaux : ") .. tostring(n) .. "%")
    return true
end
