-- SPDX-License-Identifier: MPL-2.0
local addon = {}
local langs = {"deDE","enUS","frFR"}
local function load(path) assert(loadfile(path))("SchamanenRP",addon) end
load("locales/Init.lua")
for _,lang in ipairs(langs) do
    for _,file in ipairs({"Texts","Racial","Ambient"}) do
        load("locales/"..lang.."/"..file..".lua")
    end
end
load("music/MusicRP.lua")
local function count(t) local n=0 for _ in pairs(t) do n=n+1 end return n end
local function equalKeys(a,b) for k in pairs(a) do assert(b[k],k) end for k in pairs(b) do assert(a[k],k) end end
local function pool(lines,min,allowTarget)
    assert(type(lines)=="table" and #lines>=min,"pool depth")
    local seen={}
    for _,s in ipairs(lines) do
        assert(type(s)=="string" and #s>0 and #s<=255 and not s:find("[%c|]"),s)
        assert((s:sub(1,1)=="*")==(s:sub(-1)=="*"),s)
        assert(not s:gsub("%%[%%s]",""):find("%%"),s)
        assert(allowTarget or not s:find("%s",1,true),s)
        assert(not seen[s],s);seen[s]=true
    end
end
for _,lang in ipairs(langs) do
    local d=addon.localeData[lang]
    local reference=addon.localeData.deDE
    equalKeys(d.texts,reference.texts)
    equalKeys(d.racial,reference.racial)
    equalKeys(d.ambient,reference.ambient)
    equalKeys(addon.musicRP[lang],addon.musicRP.deDE)
    assert(count(d.texts)==57 and count(d.racial)==5)
    local emotes={}
    for key,entry in pairs(d.texts) do
        pool(entry.gruppe,4,false)
        assert((entry.ziel~=nil)==(reference.texts[key].ziel~=nil),key)
        if entry.ziel then pool(entry.ziel,4,true) end
        for _,s in ipairs(entry.gruppe) do if s:sub(1,1)=="*" then assert(not emotes[s],key.." shares emote with "..tostring(emotes[s]));emotes[s]=key end end
    end
    for race,entries in pairs(d.racial) do
        assert(count(entries)==5)
        equalKeys(entries,reference.racial[race])
        for key,lines in pairs(entries) do assert(d.texts[key],key);pool(lines,2,false) end
    end
    for _,lines in pairs(d.ambient) do pool(lines,4,false) end
    for key,lines in pairs(addon.musicRP[lang]) do assert(d.texts[key]);pool(lines,3,false) end
end
print("SchamanenRP: depth, locale parity, placeholders and content checks passed")
