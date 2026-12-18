local addon = {}
local env = setmetatable({}, {__index=_G})
env._G=env
local messages,timers,events,console={}, {}, {}, {}
local currentClass,targetKind,clock="SHAMAN","friend",100
env.SlashCmdList={}
env.print=function(s) console[#console+1]=s end
env.GetTime=function() return clock end
env.UnitClass=function() return currentClass,currentClass end
env.UnitRace=function() return "Dwarf","Dwarf" end
env.UnitExists=function() return true end
env.UnitCanAttack=function() return targetKind=="enemy" end
env.UnitCanAssist=function() return targetKind=="friend" or targetKind=="self" end
env.UnitIsUnit=function() return targetKind=="self" end
env.UnitName=function() return "TestTarget" end
env.UnitAffectingCombat=function() return false end
env.issecretvalue=function() return false end
env.C_Timer={After=function(_,f) timers[#timers+1]=f end}
env.C_ChatInfo={SendChatMessage=function(line,ch) messages[#messages+1]={line,ch} end}
env.CreateFrame=function() return {
 RegisterEvent=function(_,e) assert(e=="PLAYER_LOGIN"); events[#events+1]=e end,
 SetScript=function(_,_,f) env.login=f end
} end
env.math=setmetatable({random=function(a,b) if b then return a end return 1 end},{__index=math})
for line in io.lines("SchamanenRP.toc") do
 if line:match("%.lua$") then
  local path=line:gsub("\\","/")
  local f
  if setfenv then f=assert(loadfile(path)); setfenv(f,env)
  else f=assert(loadfile(path,"t",env)) end
  f("SchamanenRP",addon)
 end
end
assert(#events==1 and #messages==0)
env.login()
assert(addon.ready and #messages==0)
addon.db.textChance=100; addon.db.cooldown=0; addon.db.racialTextChance=0
addon.db.ambientChance=100
assert(#timers>0); timers[1](); assert(#messages==0 and addon.HasPendingAmbient())
addon.db.ambientEnabled=false; addon.ResetAmbientTimer()
assert(not addon.HasPendingAmbient())
local command=env.SlashCmdList.SCHAMANENRP
command("help"); command("status"); assert(#messages==0)
local prefix="|cff58A8FFSchamanenRP:|r "
for _, input in ipairs({"channel INVALID", "list invalid", "ambient chance 101",
    "ambient interval 60 30", "ambient invalid", "music chance 101", "music invalid",
    "language invalid", "chance 101", "cooldown 3601", "racial 101", "INVALID"}) do
 command(input)
 assert(console[#console]:find(prefix.."|cffFF6060",1,true)==1, input..": "..console[#console])
end
currentClass="MAGE"; command("ambient test")
assert(console[#console]==prefix.."|cffFFD166Ambient derzeit blockiert (Klasse, Kampf, Cooldown oder Textchance).|r")
currentClass="SHAMAN"
addon.ready=false; command("status")
assert(console[#console]==prefix.."|cffFFD166Noch nicht initialisiert.|r")
addon.ready=true; command("channel SAY")
assert(console[#console]==prefix.."Kanal: SAY (Emotes bleiben /me)")
assert(#messages==0)
assert(addon.BuildText("HEALING_WAVE"):find("TestTarget",1,true))
targetKind="self"; assert(not addon.BuildText("HEALING_WAVE"):find("TestTarget",1,true))
targetKind="enemy"; assert(not addon.BuildText("HEALING_WAVE"):find("TestTarget",1,true))
assert(addon.BuildText("LIGHTNING_BOLT"):find("TestTarget",1,true))
assert(not addon.BuildText("LIGHTNING_SHIELD"):find("TestTarget",1,true))
assert(not addon.BuildText("STONESKIN_TOTEM"):find("TestTarget",1,true))
command("LIGHTNING_BOLT"); assert(#messages==1)
currentClass="MAGE"; command("LIGHTNING_BOLT"); assert(#messages==1)
currentClass="SHAMAN"; addon.db.textChance=0; command("LIGHTNING_BOLT"); assert(#messages==1)
print("SchamanenRP runtime checks passed")
