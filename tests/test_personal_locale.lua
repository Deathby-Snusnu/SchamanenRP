-- SPDX-License-Identifier: MPL-2.0
-- Offline contract for optional per-character, per-output-language pools.
local profile
for _, n in ipairs({"RPChatMod","JaegerRP","PaladinRP","DruidenRP","HexerRP","MagierRP","KriegerRP","PriesterRP","SchurkenRP","SchamanenRP"}) do
    local f=io.open(n..".toc")
    if f then f:close(); profile=n; break end
end
assert(profile, "Run from the AddOn directory")
local function instance()
    local empty={texts={},racial={},generalTexts={},classTexts={},raceTexts={},raceClassTexts={}}
    local app={db={outputLanguage="deDE",personalTexts={TEST_CHARACTER={"legacy"}},personalTextsByLocale={
        deDE={TEST_CHARACTER={"de"},ONLY_DE={"only"}},
        enUS={TEST_CHARACTER={"en"},ONLY_EN={"english"}},
        frFR={TEST_CHARACTER={gruppe={"fr"}}},
    }}, availableLocales={deDE=true,enUS=true,frFR=true},
        localeData={deDE=empty,enUS=empty,frFR=empty},spellTargets={}}
    app.GetOutputLanguage=function() return app.db.outputLanguage end
    app.GetPlayerRaceToken=function() return "Dwarf" end
    app.GetLocalePoolExact=function() return nil end
    local env=setmetatable({
        UnitExists=function() return false end, UnitName=function() return "Target" end,
        UnitClass=function() return "", "MAGE" end, UnitRace=function() return "", "Dwarf" end,
        UnitCanAttack=function() return false end, UnitCanAssist=function() return false end,
        issecretvalue=function(x) return x=="SECRET" end,
        SendChatMessage=function() error("Personal text selection must not send") end,
        DoEmote=function() error("Personal text selection must not trigger native emotes") end,
    },{__index=_G})
    env.CreateFrame=function() return {SetScript=function() end} end
    env.math=setmetatable({random=function(a,b)
        if not a then return math.random() end
        if not app.testRoll then
            if b then return math.random(a,b) end
            return math.random(a)
        end
        if b then return a+(app.testRoll-1)%(b-a+1) end
        return 1+(app.testRoll-1)%a
    end},{__index=math})
    env._G=env
    local function load(path)
        local f
        if setfenv then f=assert(loadfile(path)); setfenv(f,env)
        else f=assert(loadfile(path,"t",env)) end
        f(profile,app)
    end
    local f=io.open("core/PersonalTexts.lua")
    if f then f:close(); load("core/PersonalTexts.lua") end
    load("core/Text.lua")
    
    load("music/MusicRP.lua")
    load("core/Music.lua")
    app.NormalizeRace=function(race) return race end
    return app
end
local app=instance()
for _, pair in ipairs({{"deDE","de"},{"enUS","en"},{"frFR","fr"}}) do
    app.db.outputLanguage=pair[1]
    assert(app.BuildText("TEST_CHARACTER")==pair[2], profile.." wrong locale "..pair[1])
end
app.db.outputLanguage="deDE"
assert(app.GetPersonalTextKeys().ONLY_DE and not app.GetPersonalTextKeys().ONLY_EN)
local locales=app.db.personalTextsByLocale
local legacy=app.db.personalTexts
locales.deDE.TEST_CHARACTER={false,"","%s","%p","%q","/say invalid","|cffff0000bad","bad\nline",string.rep("x",256),"*broken"}
assert(app.BuildText("TEST_CHARACTER")=="legacy",profile.." missing fallback")
assert(app.db.personalTexts==legacy and app.db.personalTextsByLocale==locales)
locales.deDE.TEST_CHARACTER={ziel={"Hallo %s"},gruppe={"100%% bereit"}}
assert(app.GetLocalizedPersonalText("TEST_CHARACTER","Ziel")=="Hallo Ziel")
assert(app.GetLocalizedPersonalText("TEST_CHARACTER","SECRET")=="100% bereit")
assert(app.BuildText("TEST_CHARACTER")=="100% bereit")
locales.deDE.TEST_CHARACTER={"*handelt.*"}
if profile=="RPChatMod" then
    assert(app.BuildText("TEST_CHARACTER")=="legacy","No additional RPChatMod /me")
else
    assert(app.BuildText("TEST_CHARACTER")=="*handelt.*")
end
app.db.personalTextsByLocale={deDE="bad"}
assert(app.BuildText("TEST_CHARACTER")=="legacy")
app.db.personalTextsByLocale="bad"
assert(app.BuildText("TEST_CHARACTER")=="legacy")
local other=instance()
other.db={outputLanguage="deDE",personalTexts={TEST_CHARACTER={"other"}}}
assert(other.BuildText("TEST_CHARACTER")=="other")
assert(app.BuildText("TEST_CHARACTER")=="legacy")
assert(other.db.personalTextsByLocale==nil)
print(profile.." personal locale contract passed")

-- Ambient and MusicRP use the existing localized pools, without sending chat.
local personal=instance()
local pools=personal.db.personalTextsByLocale
local function ambient(category)
    return personal.BuildAmbient(category)
end
for _, data in pairs(personal.localeData) do data.ambient={Dwarf={"ambient standard"},NEUTRAL={"ambient standard"}} end
local category=nil
assert(ambient(category)=="ambient standard")
pools.deDE.AMBIENT_DEFAULT={"ambient de"}
pools.enUS.AMBIENT_DEFAULT={"ambient en"}
pools.frFR.AMBIENT_DEFAULT={"ambient fr"}

assert(ambient(category)=="ambient de")
personal.db.outputLanguage="enUS"
assert(ambient(category)=="ambient en")
personal.db.outputLanguage="frFR"
assert(ambient(category)=="ambient fr")
pools.frFR.AMBIENT_DEFAULT={"%s","%p","%q","/say invalid"}
assert(ambient(category)=="ambient standard")

personal.db.outputLanguage="deDE"
local key="TEST_MUSIC"
personal.musicRP.deDE[key]={"music standard"}
personal.musicRP.enUS[key]={"music english standard"}

pools.deDE.MUSIC_TEST_MUSIC={"music de"}
pools.enUS.MUSIC_TEST_MUSIC={"music en"}
personal.db.musicEnabled=false
personal.db.musicChance=100
assert(personal.ChooseMusicText(key)==nil)
personal.db.musicEnabled=true
personal.db.musicChance=0
assert(personal.ChooseMusicText(key)==nil)
personal.db.musicChance=100
assert(personal.ChooseMusicText(key)=="music de")
personal.db.outputLanguage="enUS"
assert(personal.ChooseMusicText(key)=="music en")
pools.enUS.MUSIC_TEST_MUSIC={"%s","%q","/say invalid"}
assert(personal.ChooseMusicText(key)=="music english standard")
personal.db.outputLanguage="frFR"
assert(personal.ChooseMusicText(key)=="music standard")
-- The ordinary personal text remains ahead of MusicRP.
pools.frFR.TEST_MUSIC={"normal personal"}
pools.frFR.MUSIC_TEST_MUSIC={"music fr"}
assert(personal.BuildText(key)=="normal personal")
assert(other.db.personalTextsByLocale==nil)
print(profile.." personal Ambient/MusicRP contract passed")

-- Optional personal-first weighting: endpoints, mixed choices, missing pools,
-- invalid settings, independent saved variables, and command validation.
local mixed=instance()
local mixkey="TEST_MIX"
local mp=mixed.db.personalTextsByLocale.deDE
mp[mixkey]={"personal normal"}
mixed.localeData.deDE.texts[mixkey]={gruppe={"standard normal"}}
local standard=true
mixed.GetLocalePoolExact=function(_, section, ...)
    if standard and (section=="texts" or section=="generalTexts" or section=="Abilities") then
        if (...)==mixkey then return {"standard normal"} end
    end
end

assert(mixed.GetPersonalTextChance()==100)
assert(mixed.BuildText(mixkey)=="personal normal")
mixed.db.personalTextChance=0
assert(mixed.BuildText(mixkey)=="standard normal")
mixed.db.personalTextChance=50
mixed.testRoll=50
assert(mixed.BuildText(mixkey)=="personal normal")
mixed.testRoll=51
assert(mixed.BuildText(mixkey)=="standard normal")
standard=false
mixed.localeData.deDE.texts[mixkey]=nil
assert(mixed.BuildText(mixkey)=="personal normal")
mixed.db.personalTextChance=0
assert(mixed.BuildText(mixkey)==nil)
standard=true
mixed.localeData.deDE.texts[mixkey]={gruppe={"standard normal"}}
mp[mixkey]=nil
mixed.testRoll=1
mixed.db.personalTextChance=50
assert(mixed.BuildText(mixkey)=="standard normal")
mp[mixkey]={"personal normal"}
for _, invalid in ipairs({"bad", -1, 101, 1.5, 0/0}) do
    mixed.db.personalTextChance=invalid
    assert(mixed.GetPersonalTextChance()==100)
    assert(mixed.BuildText(mixkey)=="personal normal")
end
local notifications={}
mixed.Console={L=function(de) return de end}
mixed.Notify=function(msg) notifications[#notifications+1]=msg end
assert(mixed.HandlePersonalChanceCommand("personal","chance 35","/test"))
assert(mixed.db.personalTextChance==35)
assert(mixed.HandlePersonalChanceCommand("personal","chance","/test"))
assert(mixed.HandlePersonalChanceCommand("personal","chance 101","/test"))
assert(mixed.HandlePersonalChanceCommand("personal","chance 2.5","/test"))
assert(mixed.db.personalTextChance==35 and #notifications==4)
assert(not mixed.HandlePersonalChanceCommand("personal","","/test"))
assert(other.db.personalTextChance==nil)
print(profile.." personal priority normal/command contract passed")

-- Reuse the pre-existing real runtime Ambient/MusicRP fixtures.
personal.db.outputLanguage="deDE"
personal.db.personalTextChance=0
personal.testRoll=1
assert(ambient(category)=="ambient standard")
personal.db.personalTextChance=100
assert(ambient(category)=="ambient de")
personal.db.personalTextChance=50
assert(ambient(category)=="ambient de")
personal.testRoll=100
assert(ambient(category)=="ambient standard")
personal.db.musicEnabled=true
personal.db.musicChance=100
personal.db.personalTextChance=0
assert(personal.ChooseMusicText(key)=="music standard")
personal.db.personalTextChance=100
assert(personal.ChooseMusicText(key)=="music de")
personal.db.personalTextChance=50
personal.testRoll=1
assert(personal.ChooseMusicText(key)=="music de")
personal.testRoll=100
assert(personal.ChooseMusicText(key)=="music standard")
personal.db.musicChance=25
personal.db.personalTextChance=100
assert(personal.ChooseMusicText(key)==nil)
personal.db.musicEnabled=false
personal.db.musicChance=100
assert(personal.ChooseMusicText(key)==nil)
print(profile.." personal priority Ambient/MusicRP contract passed")
