-- SPDX-License-Identifier: MPL-2.0
local _, addon = ...
local L = addon.Console.L
SLASH_SCHAMANENRP1 = "/shrp"
SLASH_SCHAMANENRP2 = "/schamanenrp"

local function notify(message, level)
    addon.Console.Notify(message, level)
end
addon.Notify = notify
local languages = {de="deDE", en="enUS", fr="frFR", dede="deDE", enus="enUS", frfr="frFR"}
local channels = {SAY=true, YELL=true, AUTO=true, PARTY=true, RAID=true, INSTANCE_CHAT=true}

local function integer(value, maximum, minimum)
    if type(value) ~= "string" or not value:match("^%d+$") then return nil end
    local n = tonumber(value)
    if not n or n ~= math.floor(n) or n < (minimum or 0) or n > maximum then return nil end
    return n
end

local function listKeys(mode)
    if mode ~= "" and mode ~= "racial" and mode ~= "all" then
        notify(L("Benutzung: /shrp list [racial|all]", "Usage: /shrp list [racial|all]", "Utilisation : /shrp list [racial|all]"), "error")
        return
    end
    local found = {}
    local lang = addon.availableLocales[addon.db.outputLanguage] and addon.db.outputLanguage or "deDE"
    local _, rawRace = UnitRace("player")
    local race = addon.NormalizeRace(rawRace)
    local function add(key, origin)
        if type(key) ~= "string" or not key:match("^[A-Z][A-Z0-9_]*$") then return end
        if not found[key] then found[key] = {} end
        found[key][origin] = true
    end
    local function flat(data, origin)
        if type(data) ~= "table" then return end
        for key, lines in pairs(data) do
            if type(lines) == "table" then add(key, origin) end
        end
    end
    for _, locale in ipairs({lang, "deDE"}) do
        local data = addon.localeData[locale]
        if type(data) == "table" then
            if mode ~= "racial" then flat(data.texts, "Faehigkeit") end
            if type(data.racial) == "table" then
                if mode == "all" then
                    for raceKey, pool in pairs(data.racial) do flat(pool, "Volk:" .. raceKey) end
                else
                    flat(data.racial[race], "Volk:" .. race)
                end
            end
        end
    end
    if mode ~= "racial" then
        for key in pairs(addon.GetPersonalTextKeys()) do
            if addon.HasPersonalTextKey(key) then add(key, "Persoenlich") end
        end
    end
    local names = {}
    for key in pairs(found) do names[#names + 1] = key end
    table.sort(names)
    notify(L("Schlüssel (", "Keys (", "Clés (") .. (mode == "" and L("aktuell", "current", "actuel") or mode) .. "): " .. #names)
    if #names == 0 then return end
    -- Split into bounded chat lines rather than printing a huge list.
    for i = 1, #names, 6 do
        local chunk = {}
        for j = i, math.min(i + 5, #names) do
            local key = names[j]
            if mode == "all" then
                local races = 0
                local ability = false
                local personal = found[key].Persoenlich
                for source in pairs(found[key]) do
                    if source == "Faehigkeit" then ability = true
                    elseif source:sub(1, 5) == "Volk:" then races = races + 1 end
                end
                chunk[#chunk + 1] = key ..
                    " [" .. (personal and "P" or "") .. (ability and "F" or "") .. (races > 0 and ("/V" .. races) or "") .. "]"
            else
                chunk[#chunk + 1] = key
            end
        end
        notify(table.concat(chunk, ", "))
    end
end

local function status()
    local db = addon.db
    notify(L("Text ", "Text ", "Texte ") .. db.textChance .. L("% | Cooldown ", "% | Cooldown ", "% | Recharge ") .. db.cooldown ..
        L("s | Volkstexte ", "s | Racial texts ", "s | Textes raciaux ") .. db.racialTextChance .. "%")
    notify(L("Sprache ", "Language ", "Langue ") .. db.outputLanguage .. L(" | Kanal ", " | Channel ", " | Canal ") .. db.chatChannel)
    notify(L("Ambient ", "Ambient ", "Ambiance ") .. (db.ambientEnabled and L("an", "on", "actif") or L("aus", "off", "inactif")) ..
        L(" | Chance ", " | Chance ", " | Chance ") .. db.ambientChance .. L("% | Intervall ", "% | Interval ", "% | Intervalle ") ..
        db.ambientMinInterval .. "-" .. db.ambientMaxInterval .. "s" ..
        L(" | Kampf ", " | Combat ", " | Combat ") .. (db.ambientInCombat and L("an", "on", "actif") or L("aus", "off", "inactif")))
end

local function debug()
    local _, class = UnitClass("player")
    local _, race = UnitRace("player")
    local data = addon.localeData[addon.db.outputLanguage] or addon.localeData.deDE
    local count = 0
    for key in pairs((data and data.texts) or {}) do count = count + 1 end
    notify(L("Bereit=", "Ready=", "Prêt=") .. tostring(addon.ready) ..
        L(" | Klasse=", " | Class=", " | Classe=") .. tostring(class) .. L(" | Volk=", " | Race=", " | Race=") .. tostring(race))
    notify(L("Katalog=", "Catalog=", "Catalogue=") .. count .. " | DB=" .. type(addon.db) ..
        " | RPChatMod=" .. tostring(type(_G.RPChatMod) == "table") ..
        L(" | Ambient vorgemerkt=", " | Ambient pending=", " | Ambiance en attente=") .. tostring(addon.HasPendingAmbient and addon.HasPendingAmbient()))
    notify(L("Cooldown verbleibend=", "Cooldown remaining=", "Recharge restante=") .. math.floor(addon.CooldownRemaining() or 0) .. "s")
end

local function ambient(arguments)
    local action, tail = arguments:match("^(%S+)%s*(.-)$")
    action = action and action:lower() or "test"
    tail = tail or ""
    if action == "test" and tail == "" then
        if not addon.TryAmbient(nil, true) then
            notify(L("Ambient derzeit blockiert (Klasse, Kampf, Cooldown oder Textchance).", "Ambient currently blocked (class, combat, cooldown or text chance).", "Ambiance bloquée (classe, combat, recharge ou chance de texte)."), "warning")
        end
    elseif (action == "on" or action == "off") and tail == "" then
        addon.db.ambientEnabled = action == "on"
        addon.ResetAmbientTimer()
        notify(L("Automatisches Ambient: ", "Automatic ambient: ", "Ambiance automatique : ") .. (addon.db.ambientEnabled and L("an", "on", "actif") or L("aus", "off", "inactif")))
    elseif action == "status" and tail == "" then
        status()
    elseif action == "chance" then
        local n = integer(tail, 100)
        if not n then notify(L("Benutzung: /shrp ambient chance 0-100", "Usage: /shrp ambient chance 0-100", "Utilisation : /shrp ambient chance 0-100"), "error"); return end
        addon.db.ambientChance = n
        notify(L("Ambient-Chance: ", "Ambient chance: ", "Chance ambiante : ") .. n .. "%")
    elseif action == "combat" and (tail == "on" or tail == "off") then
        addon.db.ambientInCombat = tail == "on"
        notify(L("Ambient im Kampf: ", "Ambient in combat: ", "Ambiance en combat : ") .. (addon.db.ambientInCombat and L("an", "on", "actif") or L("aus", "off", "inactif")))
    elseif action == "interval" then
        local a, b = tail:match("^(%d+)%s+(%d+)$")
        local min, max = integer(a, 7200, 30), integer(b, 7200, 30)
        if not min or not max or min > max then
            notify(L("Benutzung: /shrp ambient interval MIN MAX (30-7200s)", "Usage: /shrp ambient interval MIN MAX (30-7200s)", "Utilisation : /shrp ambient interval MIN MAX (30-7200s)"), "error")
            return
        end
        addon.db.ambientMinInterval, addon.db.ambientMaxInterval = min, max
        addon.ResetAmbientTimer()
        notify(L("Ambient-Intervall: ", "Ambient interval: ", "Intervalle ambiant : ") .. min .. "-" .. max .. "s")
    else
        notify("/shrp ambient [test|on|off|status|chance 0-100|combat on/off|interval MIN MAX]", "error")
    end
end

local function help()
    notify("/shrp help | status | debug | list [racial|all]")
    addon.CommandHelp("/shrp")
    notify("/shrp personal chance [0-100]")
    notify(L("/shrp <SCHLÜSSEL> (z.B. LIGHTNING_BOLT), /shrp ambient [test|on|off|status]", "/shrp <KEY> (e.g. LIGHTNING_BOLT), /shrp ambient [test|on|off|status]", "/shrp <CLÉ> (p. ex. LIGHTNING_BOLT), /shrp ambient [test|on|off|status]"))
    notify("/shrp chance 0-100 | cooldown 0-3600 | racial 0-100")
    notify("/shrp ambient chance 0-100 | combat on/off | interval MIN MAX")
    notify("/shrp language deDE|enUS|frFR")
    notify("/shrp channel SAY|YELL|AUTO|PARTY|RAID|INSTANCE_CHAT")
    notify(L("*...* sind /me-Emotes. Passive Talenttexte nur per /shrp, nicht per /cast.", "*...* marks /me emotes. Passive talent texts only via /shrp, not /cast.", "*...* marque les emotes /me. Textes de talents passifs uniquement via /shrp, pas /cast."))
end

local function MusicCommand(argument)
    local command, value = (argument or ""):match("^%s*(%S*)%s*(.-)%s*$")
    command = (command or ""):lower()
    if command == "on" or command == "off" then
        addon.db.musicEnabled = command == "on"
    elseif command == "chance" then
        local n = tonumber(value)
        if not n or n ~= math.floor(n) or n < 0 or n > 100 then
            notify(L("Benutzung: /shrp music chance 0-100", "Usage: /shrp music chance 0-100", "Utilisation : /shrp music chance 0-100"), "error")
            return
        end
        addon.db.musicChance = n
    elseif command ~= "" and command ~= "status" then
        notify(L("Benutzung: /shrp music on|off|status|chance 0-100", "Usage: /shrp music on|off|status|chance 0-100", "Utilisation : /shrp music on|off|status|chance 0-100"), "error")
        return
    end
    notify(L("MusicRP: ", "MusicRP: ", "MusicRP : ") .. (addon.db.musicEnabled and L("an", "on", "actif") or L("aus", "off", "inactif")) .. L(" | Chance ", " | Chance ", " | Chance ") .. tostring(addon.db.musicChance) .. "%")
end

SlashCmdList["SCHAMANENRP"] = function(message)
    local input = (message or ""):match("^%s*(.-)%s*$")
    local command, arg = input:match("^(%S+)%s*(.-)%s*$")
    command, arg = command and command:lower() or "help", arg or ""
    if not addon.ready or type(addon.db) ~= "table" then notify(L("Noch nicht initialisiert.", "Not initialized yet.", "Pas encore initialisé."), "warning"); return end
    if addon.HandlePersonalChanceCommand and addon.HandlePersonalChanceCommand(command, arg, "/shrp") then return end
    if addon.HandleCommandQuery(command, arg, "/shrp") then return end
    if command == "help" or command == "?" then help()
    elseif command == "status" then addon.CommandStatus()
    elseif command == "debug" then addon.CommandDebug("SHAMAN")
    elseif command == "list" then listKeys(arg:lower())
    elseif command == "music" then MusicCommand(arg)
    elseif command == "ambient" then ambient(arg)
    elseif command == "language" or command == "lang" then
        local lang = languages[arg:lower()]
        if not lang then notify(L("Benutzung: /shrp language deDE|enUS|frFR", "Usage: /shrp language deDE|enUS|frFR", "Utilisation : /shrp language deDE|enUS|frFR"), "error"); return end
        addon.db.outputLanguage = lang
        notify(L("Textsprache: ", "Text language: ", "Langue du texte : ") .. lang)
    elseif command == "channel" then
        local ch = arg:upper()
        if not channels[ch] then notify(L("Ungültiger Kanal.", "Invalid channel.", "Canal invalide."), "error"); return end
        addon.db.chatChannel = ch
        notify(L("Kanal: ", "Channel: ", "Canal : ") .. ch .. L(" (Emotes bleiben /me)", " (emotes remain /me)", " (les emotes restent en /me)"))
    elseif command == "chance" or command == "cooldown" or command == "racial" then
        local limit = command == "cooldown" and 3600 or 100
        local n = integer(arg, limit)
        if not n then notify(L("Benutzung: /shrp ", "Usage: /shrp ", "Utilisation : /shrp ") .. command .. " 0-" .. limit, "error"); return end
        local field = command == "chance" and "textChance" or
            (command == "cooldown" and "cooldown" or "racialTextChance")
        addon.db[field] = n
        if field == "textChance" and n == 0 then addon.ResetAmbientTimer() end
        notify(field .. ": " .. n)
    else
        local key = input:upper()
        if not (addon.localeData.deDE.texts or {})[key] and not addon.HasPersonalTextKey(key) then
            notify(L("Unbekannter Fähigkeits-Schlüssel: ", "Unknown ability key: ", "Clé de technique inconnue : ") .. key .. " (/shrp list)", "error")
            return
        end
        addon.TryText(key)
    end
end
