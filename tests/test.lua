local input = arg[1] or "scripts/bettervitals/main.lua"
local now, frame, keys, rects, labels, saved = 0, nil, {}, {}, {}, {}
local ped, health, stamina, focus, dead, available = 11, 80, 60, 13, false, true
local healthMax, staminaMax=100,100
local log = {}
local game, paused, gameplay, faded, camera_available = 0, false, true, false, true
local events = {}
vh = {
 native = function(name, ...)
  if not camera_available and name:match("^CAM::") then error("not available") end
  local values = {
   ["CAM::IS_GAMEPLAY_CAM_RENDERING"]=gameplay,
   ["CAM::IS_SCREEN_FADED_OUT"]=faded,
   ["PLAYER::PLAYER_PED_ID"]=ped,
   ["ENTITY::DOES_ENTITY_EXIST"]=true,
   ["ENTITY::IS_ENTITY_DEAD"]=dead,
   ["ENTITY::GET_ENTITY_MODEL"]=ped+100,
   ["ENTITY::GET_ENTITY_HEALTH"]=health,
   ["ENTITY::GET_ENTITY_MAX_HEALTH"]=healthMax,
   ["PED::_GET_PED_STAMINA"]=stamina,
   ["PED::_GET_PED_MAX_STAMINA"]=staminaMax,
   ["PLAYER::IS_SPECIAL_ABILITY_ENABLED"]=available,
   ["PLAYER::VI_GET_PLAYER_SPECIAL_ABILITY_AMOUNT"]=focus
  }
  assert(name:match("::GET") or name:match("::_GET") or name:match("::IS") or name:match("::DOES") or name:match("::PLAYER_PED_ID") or name:match("::VI_GET"))
  assert(values[name] ~= nil,"unknown or failed native: "..name)
  return values[name]
 end,
 draw={rect=function(...) rects[#rects+1]={...} end,text=function(...) labels[#labels+1]={...} end},
 store={get=function(k) return saved[k] end,set=function(k,v) saved[k]=v end},
 hotkey=function(k,f) keys[k]=f end, on_frame=function(f) frame=f end,
 ticks=function() return now end, game_time=function() return game end,
 on=function(event,fn) events[event]=fn end, notify=function(s) error("Unexpected popup: "..s) end, log=function(s) log[#log+1]=s end
}
saved["focus-111"]=13
dofile(input)
local function advance(ms) now=now+ms; if not paused then game=game+ms end; rects={}; labels={}; frame(); return rects end
local function assertLayout()
 assert(#labels==0,"percentages must not be drawn")
 assert(#rects>0)
end
assert(#advance(0)==0)
advance(1600); assertLayout()
assert(saved["focus-111"]==13)
local function fillWidth(color)
 local width=0
 for _,r in ipairs(rects) do if r[5]==color then width=math.max(width,r[3]) end end
 return width
end
local before=fillWidth(0x80E2CFA8)
assert(before>0)
focus=6.5; stamina=20
advance(50); assertLayout()
local transition=fillWidth(0x80E2CFA8)
assert(math.abs(transition-before/3)<1e-8)
for i=1,20 do advance(50) end
assert(math.abs(fillWidth(0x80E2CFA8)-before/3)<1/1920)
health=15; advance(50); assertLayout()
local function pulseColor()
 local c=nil
 for _,r in ipairs(rects) do
  if math.floor(r[5]/256)==0xF85769 then
   assert(c==nil or r[5]==c,"fill and heart red alpha differs")
   c=r[5]
  end
 end
 return c
end
local c=pulseColor(); assert(c)
advance(300); assert(pulseColor() and pulseColor()~=c)
health=80; advance(50); assert(not pulseColor())
focus=15
advance(50); assertLayout()
available=false
advance(50); assertLayout()
dead=true; assert(#advance(50)==0)
dead=false; ped=22; available=true; assert(#advance(50)==0)
advance(1600); assertLayout()
for _,r in ipairs(rects) do
 assert(r[1]>=32/1920 and r[2]>=1054/1080 and r[1]+r[3]<=334/1920+0.000001 and r[2]+r[4]<=1)
end
-- Automatic hiding and recovery independent of game values.
paused=true; advance(100); assert(#advance(300)==0)
paused=false; advance(50); assertLayout()
gameplay=false; advance(50); assert(#advance(50)==0)
gameplay=true; advance(50); assertLayout()
faded=true; advance(50); assert(#advance(50)==0)
faded=false; advance(50); assertLayout()
events.menu_opened(); assert(#advance(0)==0)
events.menu_closed(); advance(50); assertLayout()
camera_available=false; advance(50); assertLayout()
vh.game_time=nil; advance(500); assertLayout()
-- Fallback rectangles keep RGB and fade their packed alpha channel.
advance(200); local normal=rects[1][5]
events.menu_opened(); assert(#advance(0)==0)
events.menu_closed(); advance(50); assertLayout()
local first=rects[1][5]
assert((first & 0xFFFFFF00)==(normal & 0xFFFFFF00))
assert((first & 255)>0 and (first & 255)<(normal & 255))
advance(80); assert((rects[1][5] & 255)>(first & 255))
advance(80); assert(rects[1][5]==normal)
print("PASS REAPPEAR FALLBACK: RGB preserved and alpha restored")
-- text fallback for older overlay backends
vh.draw.text=nil; advance(50); assert(#rects>0 and #labels==0)
keys.PAGEUP(); assert(#advance(0)==0)
keys.PAGEUP(); assert(#advance(0)==0)
advance(1600); assert(#rects>0)
print("PASS: auto activation, centred icons, no text, smoothing, critical pulse, calibration, invalid focus, death, switch, bounds, pause, camera, menu, missing APIs, text fallback, toggle")
-- Fresh install: establish the usual ten-point capacity without any key.
saved["focus-111"]=nil
ped=11; focus=5; health=80; stamina=60
advance(50); advance(1600)
assert(saved["focus-111"]==nil,"partial focus must not become the full capacity")
focus=8; advance(50); assert(saved["focus-111"]==nil)
focus=10; advance(50); assert(saved["focus-111"]==10)
focus=15; advance(50); assert(saved["focus-111"]==10,"bonus must not replace the base")
print("PASS AUTO CALIBRATION: partial, full, bonus")
