-- SPDX-License-Identifier: MPL-2.0
local _, addon = ...

-- A missing/invalid setting keeps the historical personal-first behavior.
function addon.GetPersonalTextChance()
    local chance = type(addon.db) == "table" and addon.db.personalTextChance
    if type(chance) ~= "number" or chance ~= chance or chance < 0 or chance > 100
        or chance ~= math.floor(chance) then return 100 end
    return chance
end

-- Selection only: never send chat, bypass a gate or change a pool.
-- In mixed mode, an unavailable preferred source falls back to the other.
function addon.SelectPersonalOrStandard(personal, standard)
    local chance = addon.GetPersonalTextChance()
    if chance == 0 then return standard() end
    if chance == 100 or math.random(100) <= chance then
        local line = personal()
        if line then return line end
        return standard()
    end
    local line = standard()
    if line then return line end
    return personal()
end

-- Multiword command leaves existing custom PERSONAL keys callable.
function addon.HandlePersonalChanceCommand(command, argument, slash)
    if command ~= "personal" then return false end
    local op, value = (argument or ""):match("^%s*(%S*)%s*(.-)%s*$")
    if op:lower() ~= "chance" then return false end
    if type(addon.db) ~= "table" then return true end
    local L = addon.Console.L
    if value ~= "" then
        local chance = tonumber(value)
        if not chance or chance ~= chance or chance < 0 or chance > 100
            or chance ~= math.floor(chance) then
            addon.Notify(L("Benutzung: ", "Usage: ", "Utilisation : ") .. slash .. " personal chance 0-100", "error")
            return true
        end
        addon.db.personalTextChance = chance
    end
    addon.Notify(string.format(L("Persönliche Textpriorität: %d%%", "Personal text priority: %d%%",
        "Priorité des textes personnels : %d%%"), addon.GetPersonalTextChance()))
    return true
end



-- Protected WoW clients may return secret strings for unit names.
-- Use a safe placeholder before comparison or text interpolation.
local function SafeUnitName(unit)
    local name = UnitName(unit)
    if type(issecretvalue) == "function" and issecretvalue(name) then
        return nil -- Never substitute awkward generic target names.
    end
    return name
end

-- Only explicit enemy or friendly actions may interpolate a target.
local targeted = { CHAIN_LIGHTNING=true, EARTH_SHOCK=true, FLAME_SHOCK=true, FROST_SHOCK=true, LAVA_BURST=true, LIGHTNING_BOLT=true, PURGE=true, STORMSTRIKE=true }
local friendly = { ANCESTRAL_SPIRIT=true, CHAIN_HEAL=true, CURE_DISEASE=true, CURE_POISON=true, HEALING_WAVE=true, LESSER_HEALING_WAVE=true, RIPTIDE=true, WATER_BREATHING=true, WATER_WALKING=true }
local function readableTrue(fn, ...)
    if type(fn) ~= "function" then return false end
    local ok, value = pcall(fn, ...)
    if not ok or (type(issecretvalue) == "function" and issecretvalue(value)) then return false end
    return value == true
end
local function targetName(key)
    if not (targeted[key] or friendly[key]) or not readableTrue(UnitExists, "target") then return nil end
    if friendly[key] then
        if not readableTrue(UnitCanAssist, "player", "target") then return nil end
        if type(UnitIsUnit) ~= "function" then return nil end
        local ok, same = pcall(UnitIsUnit, "player", "target")
        if not ok or (type(issecretvalue) == "function" and issecretvalue(same)) or same ~= false then return nil end
    elseif not readableTrue(UnitCanAttack, "player", "target") then return nil end
    if type(UnitName) ~= "function" then return nil end
    local ok, name = pcall(SafeUnitName, "target")
    if not ok or type(name) ~= "string" or name == "" or name:find("[%c|]") then return nil end
    return name
end
local function choose(pool)
    if type(pool) ~= "table" or #pool < 1 then return nil end
    return pool[math.random(#pool)]
end
function addon.BuildText(key)
    if type(key) ~= "string" then return nil end
    local lang = addon.db and addon.db.outputLanguage or "deDE"
    if not addon.availableLocales[lang] then lang = "deDE" end
    local localized = addon.localeData[lang] or addon.localeData.deDE
    local entry = (localized.texts and localized.texts[key]) or
        (addon.localeData.deDE.texts and addon.localeData.deDE.texts[key])
    local target = targetName(key)
    local function personalText()
        local personal = addon.GetPersonalText(key, target)
        if personal then return personal end
    end
    local function standardText()
        if not entry then return nil end
        local music = addon.ChooseMusicText and addon.ChooseMusicText(key)
        if music then return music end
        local pool = target and entry.ziel or entry.gruppe
        if type(pool) ~= "table" or #pool == 0 then pool = entry.gruppe end
        local _, race = UnitRace("player")
        local racial = localized.racial or addon.localeData.deDE.racial
        local raceEntries = racial and racial[addon.NormalizeRace(race)]
        local racePool = raceEntries and raceEntries[key]
        if type(racePool) == "table" and #racePool > 0
            and math.random(100) <= (addon.db.racialTextChance or 40) then
            pool = racePool
        end
        local line = choose(pool)
        if type(line) ~= "string" then return nil end
        if not target and line:find("%s", 1, true) then
            local alternatives = {}
            for _, candidate in ipairs(entry.gruppe or {}) do
                if type(candidate) == "string" and not candidate:find("%s", 1, true) then
                    alternatives[#alternatives + 1] = candidate
                end
            end
            if #alternatives == 0 then return nil end
            line = choose(alternatives)
        end
        return (line:gsub("%%([s%%])", function(token)
            if token == "%" then return "%" end
            return target or ""
        end))
    end
    return addon.SelectPersonalOrStandard(personalText, standardText)
end
function addon.BuildAmbient()
    local function personalText()
        local personal = addon.GetLocalizedPersonalText and addon.GetLocalizedPersonalText("AMBIENT_DEFAULT")
        if personal then return personal end
    end
    local function standardText()
        local lang = addon.db and addon.db.outputLanguage or "deDE"
        if not addon.availableLocales[lang] then lang = "deDE" end
        local data = (addon.localeData[lang] or {}).ambient or addon.localeData.deDE.ambient
        if not data then return nil end
        local _, race = UnitRace("player")
        return choose(data[addon.NormalizeRace(race)] or data.NEUTRAL)
    end
    if addon.SelectPersonalOrStandard then
        return addon.SelectPersonalOrStandard(personalText, standardText)
    end
    return personalText() or standardText()
end
