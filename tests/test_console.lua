-- SPDX-License-Identifier: MPL-2.0
-- RP suite console contract: offline Lua 5.1 and 5.4.
local profiles = {
    RPChatMod={"/rc help","C79C6E"}, RPControlCenter={"/rpconfig","88CCFF"},
    JaegerRP={"/jrp help","ABD473","HUNTER"}, PaladinRP={"/prp help","F58CBA","PALADIN"},
    DruidenRP={"/drp help","FF7D0A","DRUID"}, HexerRP={"/wrp help","9482C9","WARLOCK"},
    MagierRP={"/mrp help","69CCF0","MAGE"}, KriegerRP={"/krp help","C79C6E","WARRIOR"},
    PriesterRP={"/prrp help","FFFFFF","PRIEST"}, SchurkenRP={"/srp help","FFF569","ROGUE"},
    SchamanenRP={"/shrp help","58A8FF","SHAMAN"},
}
local name, profile
for n, p in pairs(profiles) do
    local f = io.open(n .. ".toc")
    if f then
        local toc = f:read("*a"); f:close()
        assert(toc:find("## Title: " .. n,1,true))
        assert(toc:find("core\\Console.lua",1,true))
        name, profile = n, p
        break
    end
end
assert(name, "Run from the AddOn directory")
local function load(locale, class, modern, legacy)
    local messages = {}
    local env = setmetatable({
        print=function(s) messages[#messages+1]=s end,
        GetLocale=function() return locale end,
        UnitClass=function() return "", class end,
        C_AddOns=modern and {GetAddOnMetadata=modern} or nil,
        GetAddOnMetadata=legacy,
        SendChatMessage=function() error("Player chat is forbidden in console") end,
        C_ChatInfo={SendChatMessage=function() error("Player chat is forbidden in console") end},
    }, {__index=_G})
    env._G=env
    local addon={}
    local f
    if setfenv then f=assert(loadfile("core/Console.lua")); setfenv(f,env)
    else f=assert(loadfile("core/Console.lua","t",env)) end
    f(name,addon)
    return addon.Console,messages,addon,env
end
local function modern(n,key)
    assert(n==name and key=="Version")
    return "9.8.7"
end
local function legacy(n,key)
    assert(n==name and key=="Version")
    return "1.2.3"
end
local function broken() error("metadata unavailable") end
for _, v in ipairs({{"deDE","Geladen","RP inaktiv"},{"enUS","Loaded","RP inactive"},
                     {"enGB","Loaded","RP inactive"},{"frFR","Chargé","RP inactif"},
                     {"esES","Geladen","RP inaktiv"}}) do
    local c, messages=load(v[1],profile[3] or "MAGE",modern,legacy)
    assert(c.Version()=="9.8.7")
    c.Login(); c.Login()
    assert(#messages==1, "Duplicate login notice")
    local expected="|cff"..profile[2]..name.."|r 9.8.7 | |cffA6E3A1"..v[2].."|r | "..profile[1]
    assert(messages[1]==expected,messages[1])
    local other, notes=load(v[1],"OTHER",broken,legacy)
    assert(other.Version()=="1.2.3")
    other.Login()
    assert(#notes==1 and notes[1]:find("1.2.3",1,true))
    if profile[3] then assert(notes[1]:find(v[3],1,true),notes[1])
    else assert(not notes[1]:find(v[3],1,true)) end
    other.Notify("Warning", "warning")
    other.Notify("Error", "error")
    assert(notes[2]=="|cff"..profile[2]..name..":|r |cffFFD166Warning|r")
    assert(notes[3]=="|cff"..profile[2]..name..":|r |cffFF6060Error|r")
    local none=load(v[1],nil,nil,nil)
    assert(none.Version()=="?")
    local invalid=load(v[1],nil,function() return "|cffff0000injected" end,broken)
    assert(invalid.Version()=="?")
    local empty=load(v[1],nil,function() return "" end,legacy)
    assert(empty.Version()=="1.2.3")
end
if profile[3] then
    for _, values in ipairs({{"deDE","Sprache: ","Klassenfilter: "},
            {"enUS","Language: ","Class filter: "},{"frFR","Langue : ","Filtre de classe : "}}) do
        local c, messages, addon, env=load(values[1], "OTHER", modern, legacy)
        addon.Notify=c.Notify
        addon.ready=true
        addon.db={outputLanguage="deDE",textChance=30,cooldown=20,chatChannel="SAY",
            racialTextChance=40,ambientEnabled=true,ambientChance=20,ambientMinInterval=60,
            ambientMaxInterval=120,musicEnabled=false,musicChance=15}
        addon.IsLocaleLoaded=function(code) return code=="deDE" end
        addon.localeData={deDE={}}
        env.UnitRace=function() return "Dwarf","Dwarf" end
        local f
        if setfenv then f=assert(loadfile("core/CommandDiagnostics.lua")); setfenv(f,env)
        else f=assert(loadfile("core/CommandDiagnostics.lua","t",env)) end
        f(name,addon)
        addon.CommandDebug(profile[3])
        local all=table.concat(messages,"\n")
        assert(all:find(values[2],1,true) and all:find(values[3],1,true),all)
        assert(all:find("Version=9.8.7",1,true),all)
        assert(addon.db.outputLanguage=="deDE", "UI locale changed RP language")
        addon.CommandHelp(profile[1]:match("^%S+"))
        for _, line in ipairs(messages) do
            assert(line:find("|cff"..profile[2]..name..":|r ",1,true)==1,line)
        end
    end
end
-- Quiet login is opt-in, safe without the core or with an old core,
-- and does not suppress active/unknown classes, utilities or diagnostics.
for _, locale in ipairs({"deDE","enUS","frFR"}) do
    for _, scenario in ipairs({
        {core=false, saved=true}, {core=true, saved=false},
        {core=true, saved="true"}, {core=true, saved=true, old=true},
        {core=true, saved=true, quiet=true},
    }) do
        for _, class in ipairs({"OTHER", profile[3] or "MAGE", false}) do
            local c, notes, _, env = load(locale,class or nil,modern,legacy)
            if scenario.core then
                env.RPChatMod = {defaults=scenario.old and {} or {quietLogin=false}}
            end
            env.RPChatMod_CharacterDB = {quietLogin=scenario.saved}
            c.Login(); c.Login()
            local hidden = scenario.quiet and profile[3] and class == "OTHER"
            assert(#notes == (hidden and 0 or 1), "Incorrect quiet login visibility")
            c.Notify("Warning", "warning"); c.Notify("Error", "error")
            assert(#notes == (hidden and 2 or 3))
            assert(notes[#notes-1]:find("FFD166Warning",1,true))
            assert(notes[#notes]:find("FF6060Error",1,true))
            assert(env.RPChatMod_CharacterDB.quietLogin == scenario.saved)
        end
    end
end
print(name .. " console contract passed")
