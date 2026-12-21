local input = arg[1] or "scripts/vicehud/main.lua"
local now, frame, keys, rects, labels, saved = 0, nil, {}, {}, {}, {}
local images, textures, serial = {}, {}, 0
local ped, health, stamina, focus, dead, available = 11, 80, 60, 13, false, true
local healthMax, staminaMax=100,100
local log = {}
local game, paused, gameplay, faded, camera_available = 0, false, true, false, true
local events = {}
local itemInteraction, opaquePed, interactionState = false, nil, nil
local cameraFov=70
local globalTalk, pedTalk, aiming, audioNativesAvailable=false,false,false,true
vh = {
 texture=function(path)
  -- Real 0.18 API forbids any nested directory or path separator.
  assert(path:match("^[%w_.-]+$") and not path:find("..",1,true),"not a plain filename")
  local f=assert(io.open("scripts/vicehud/"..path,"rb"))
  assert(f:read(8)=="\137PNG\r\n\26\n"); f:close()
  local id=serial; serial=serial+1; textures[id]=path; return id
 end,
 native = function(name, ...)
  if not camera_available and name:match("^CAM::") then error("not available") end
  if not audioNativesAvailable and name:match("^AUDIO::") then error("not available") end
  local values = {
   ["CAM::IS_GAMEPLAY_CAM_RENDERING"]=gameplay,
   ["CAM::IS_SCREEN_FADED_OUT"]=faded,
   ["TASK::IS_PED_RUNNING_TASK_ITEM_INTERACTION"]=itemInteraction,
   ["PED::IS_PED_USING_ANY_SCENARIO"]=false,
   ["PED::IS_PED_RUNNING_MOBILE_PHONE_TASK"]=false,
   ["TASK::GET_ITEM_INTERACTION_STATE"]=interactionState or (itemInteraction and 123 or 0),
   ["AUDIO::_IS_PED_IN_ANY_CONVERSATION"]=pedTalk,
   ["AUDIO::_IS_ANY_CONVERSATION_PLAYING"]=globalTalk,
   ["PLAYER::GET_PLAYER_INDEX"]=0,
   ["PLAYER::IS_PLAYER_PLAYING"]=true,
   ["CAM::GET_GAMEPLAY_CAM_FOV"]=cameraFov,
   ["CAM::GET_FINAL_RENDERED_CAM_FOV"]=itemInteraction and 40 or 70,
   ["CAM::IS_AIM_CAM_ACTIVE"]=aiming,
   ["CAM::IS_CINEMATIC_CAM_RENDERING"]=false,
   ["CAM::IS_GAMEPLAY_HINT_ACTIVE"]=false,
   ["CAM::IS_INTERPOLATING_TO_SCRIPT_CAMS"]=false,
   ["PLAYER::PLAYER_PED_ID"]=opaquePed or ped,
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
  assert(name:match("::_IS") or name:match("::GET") or name:match("::_GET") or name:match("::IS") or name:match("::DOES") or name:match("::PLAYER_PED_ID") or name:match("::VI_GET"))
  assert(values[name] ~= nil,"unknown or failed native: "..name)
  return values[name]
 end,
 draw={image=function(...) images[#images+1]={...} end,rect=function(...) rects[#rects+1]={...} end,text=function(...) labels[#labels+1]={...} end},
 store={get=function(k) return saved[k] end,set=function(k,v) saved[k]=v end},
 hotkey=function(k,f) keys[k]=f end, on_frame=function(f) frame=f end,
 ticks=function() return now end, game_time=function() return game end,
 on=function(event,fn) events[event]=fn end, notify=function(s) log[#log+1]=s end, log=function(s) log[#log+1]=s end
}
dofile(input)
assert(keys.F11 and not keys.F9,"F11 detector, F9 free for FPS counter")
local function advance(ms) now=now+ms; if not paused then game=game+ms end; rects={}; images={}; labels={}; frame(); return images end
local function getImage(path)
 for _,r in ipairs(images) do if textures[r[1]]==path then return r end end
end
local function assertLayout()
 assert(#labels==0,"percentages must not be drawn")
 local cells={}
 for _,r in ipairs(images) do
  if textures[r[1]]=="track.png" then cells[#cells+1]=r end
 end
 assert(#cells==3)
 local panel=getImage("panel.png")
 assert(panel and math.abs(panel[2]*1920-34)<1e-8)
 assert(math.abs((panel[2]+panel[4])*1920-333)<1e-8)
 assert(math.abs(cells[1][2]*1920-35)<1e-8)
 assert(math.abs((cells[3][2]+cells[3][4])*1920-332)<1e-8)
 for i,name in ipairs({"health","stamina","focus"}) do
  local icon=getImage(name.."_icon.png") or (i==1 and getImage("critical_icon.png"))
  assert(icon)
  local count=0
  for _,r in ipairs(images) do
   if textures[r[1]]==name.."_fill.png" then count=count+1 end
  end
  assert(count<=1,"each gauge must be drawn as one uninterrupted texture")
  local track=cells[i]
  local edges={35,154,243,332}
  assert(math.abs(track[2]*1920-edges[i])<1e-8)
  assert(math.abs((track[2]+track[4])*1920-edges[i+1])<1e-8)
  assert(math.abs(track[5]*1080-18)<1e-8)
  local fill=getImage(name.."_fill.png")
  if fill then assert(math.abs((fill[2]-track[2])*1920)<1e-8) end
  assert(math.abs((track[2]+track[4]/2)-(icon[2]+icon[4]/2))<1e-8)
  assert(math.abs((track[3]+track[5]/2)-(icon[3]+icon[5]/2))<1e-8)
 end
end
assert(#advance(0)==0)
advance(1600); assertLayout()
keys.PAGEDOWN(); assert(saved["focus-111"]==13)
assert(serial==32)
assert(getImage("focus_icon.png")[6]==0.42)
assert(table.concat(log," "):find("32 textures HD chargees",1,true))
local function fillWidth(name)
 name=name or "stamina"
 local width=0
 for _,r in ipairs(images) do
  if textures[r[1]]==name.."_fill.png" or textures[r[1]]==name.."_join.png" then width=width+r[4] end
 end
 return width
end
local before=fillWidth("stamina")
assert(before>0 and math.abs(before*1920-89*0.6)<0.01)
focus=6.5; stamina=20
advance(50); assertLayout()
local transition=fillWidth("stamina")
assert(math.abs(transition-before/3)<1e-8)
assert(not getImage("loss.png"),"secondary gauges must not animate damage")
for i=1,20 do advance(50) end
assert(math.abs(fillWidth("stamina")-before/3)<1/1920)
assert(math.abs(fillWidth("focus")*1920-89*0.5)<0.01)
assert(getImage("focus_icon.png")[6]==1)
stamina=100
for i=1,20 do advance(50) end
assert(math.abs(fillWidth("stamina")*1920-89)<0.01)
assertLayout()
health=100; stamina=100; focus=13
for i=1,20 do advance(50) end
assert(math.abs((fillWidth("health")+fillWidth("stamina")+fillWidth("focus"))*1920-297)<0.01)
assertLayout()
health=80; focus=6.5
advance(50)
health=15; advance(50); assertLayout()
local function pulseColor()
 local fill,heart=getImage("critical_fill.png") or getImage("critical_join.png"),getImage("critical_icon.png")
 if not fill then assert(not heart); return nil end
 assert(heart and fill[6]==heart[6],"warning must have identical phase")
 local normal=getImage("health_fill.png") or getImage("health_join.png")
 for i=2,5 do assert(fill[i]==normal[i],"red must cover only the remaining fill") end
 local icon=getImage("health_icon.png")
 for i=2,5 do assert(heart[i]==icon[i],"warning must cover the entire heart") end
 for _,r in ipairs(images) do
  if textures[r[1]]=="track.png" or textures[r[1]]=="panel.png" then
   assert(r[6]==getImage("panel.png")[6],"outline and track must not follow the health pulse")
  end
 end
 return fill[6]
end
local c=pulseColor(); assert(c)
advance(300); assert(pulseColor() and pulseColor()~=c)
for i=1,20 do advance(50); assert(pulseColor()~=nil) end
assert(math.abs(fillWidth("health")*1920-119*0.15)<0.01)
health=20; advance(50); assert(pulseColor()~=nil)
health=21; advance(50); assert(not pulseColor())
health=80; advance(50); assert(not pulseColor())
focus=15
for i=1,20 do advance(50) end
assertLayout()
local function checkBonus(name, normal, total)
 local a,b=getImage(name.."_join.png"),getImage(name.."_bonus.png")
 assert(a and b and not getImage(name.."_fill.png"))
 assert(math.abs(a[4]*1920-normal)<0.3)
 local body=getImage(name.."_bonus_join.png")
 assert(math.abs((a[4]+b[4]+(body and body[4] or 0))*1920-total)<0.3)
 assert(math.abs(b[4]*1920-math.min(2,total-normal))<0.3)
 assert(math.abs(a[2]+a[4]-(body or b)[2])<1e-8)
 if body then assert(math.abs(body[2]+body[4]-b[2])<1e-8) end
end
checkBonus("focus",89*13/15,89)
assert(getImage("focus_icon.png")[6]==1)
healthMax=120; health=120; staminaMax=150; stamina=130
for i=1,20 do advance(50) end
checkBonus("health",119*100/120,119)
checkBonus("stamina",89*100/130,89)
assert(saved["focus-111"]==13)
-- One two-ended notch per boosted gauge; centered on actual capacity boundary.
local marks={}
for _,r in ipairs(images) do if textures[r[1]]=="notch.png" then marks[#marks+1]=r end end
assert(#marks==3)
local expected={35+119*100/120,154+89*100/130,243+89*13/15}
for i,r in ipairs(marks) do
 assert(math.abs((r[2]+r[4]/2)*1920-expected[i])<0.01)
 assert(math.abs(r[4]*1920-1.25)<0.01 and math.abs(r[5]*1080-17)<0.01)
end
focus=14; health=110
for i=1,20 do advance(50) end
checkBonus("focus",89*13/15,89*14/15)
checkBonus("health",119*100/120,119*110/120)
-- Tiny bonus: a compressed rounded cap without a body, never beyond the track.
stamina=100.5; advance(50)
checkBonus("stamina",89*100/130,89*100.5/130)
assert(not getImage("stamina_bonus_join.png"))
focus=13; healthMax=100; health=80; staminaMax=100; stamina=60
for i=1,20 do advance(50) end
assert(not getImage("focus_bonus.png") and not getImage("health_bonus.png") and not getImage("stamina_bonus.png"))
assert(math.abs(fillWidth("focus")*1920-89*13/15)<0.01)
assert(not getImage("notch.png"),"empty reserve must hide the notch immediately")
for i=1,201 do advance(50) end
assert(math.abs(fillWidth("focus")*1920-89)<0.01)
assert(not getImage("notch.png"),"inferred boost expires after stable normal-full plateau")
-- Real damage animates the remaining fill and a temporarily retained loss strip.
health=100
for i=1,30 do advance(50) end
assert(not getImage("loss.png"))
health=50
advance(50)
local ghost=getImage("loss.png")
assert(ghost and ghost[4]>0)
local main=getImage("health_join.png")
assert(main and not getImage("health_fill.png"))
assert(math.abs(main[2]+main[4]-(getImage("loss_join.png") or ghost)[2])<1e-8,"square ends must meet")
assert(main[3]==ghost[3] and main[5]==ghost[5],"same vertical bounds")
assert(math.abs((ghost[2]+ghost[4])*1920-154)<0.01,"ghost starts at old total")
assert(fillWidth("health")*1920>59.5 and fillWidth("health")*1920<119)
advance(50)
assert(math.abs((getImage("loss.png")[2]+getImage("loss.png")[4])*1920-154)<0.01)
advance(50)
advance(50)
local previous=154
for i=1,30 do
 advance(50)
 local g=getImage("loss.png")
 if g then
  local tip=(g[2]+g[4])*1920
  assert(tip<=previous+0.001)
  previous=tip
 end
end
assert(not getImage("loss.png"))
assert(math.abs(fillWidth("health")*1920-59.5)<0.01)
-- A new hit followed by healing drops the obsolete ghost immediately.
health=30; advance(50); assert(getImage("loss.png"))
health=70; advance(50); assert(not getImage("loss.png"))
for i=1,30 do advance(50) end
-- Repeated damage does not indefinitely extend the initial hold.
health=65; advance(50)
for i=1,8 do health=health-3; advance(50) end
local g=getImage("loss.png"); assert(g and (g[2]+g[4])*1920<35+119*0.70-1)
-- A new maximum without surplus leaves the visual normal scale unchanged.
healthMax=120; health=100; advance(50); assert(not getImage("loss.png") and not getImage("notch.png"))
healthMax=100; advance(50); assert(not getImage("loss.png") and not getImage("notch.png"))
health=80; advance(50); assert(getImage("loss.png"))
-- Boosted health also uses a flat right edge during the damage animation.
healthMax=120; health=120; advance(50)
health=110; advance(50)
local bonus=getImage("health_bonus_join.png")
local loss=getImage("loss.png")
assert(bonus and loss and math.abs(bonus[2]+bonus[4]-(getImage("loss_join.png") or loss)[2])<1e-8)
healthMax=100; health=80; advance(50)
print("PASS ANIMATION: hold, decay, real fill, healing, repeated damage, capacity changes, exact notches")
print("PASS BOOST: native max increases, focus peak, bounded segments, consumption, expiry, persistent calibration")
-- Dynamic geometry: hold the notch during depletion of boosted points;
-- collapse it as soon as the amount reaches normal. On the next refill,
-- the notch starts at the right then travels left with actual bonus points.
staminaMax=150; stamina=150; focus=19.5
advance(50)
checkBonus("stamina",89*100/150,89)
checkBonus("focus",89*13/19.5,89)
stamina=125; focus=16.25; advance(50)
checkBonus("stamina",89*100/150,89*125/150)
checkBonus("focus",89*13/19.5,89*16.25/19.5)
stamina=100; focus=13; advance(50)
assert(math.abs(fillWidth("stamina")*1920-89*100/150)<.01)
assert(math.abs(fillWidth("focus")*1920-89*100/150)<.01)
assert(not getImage("notch.png") and not getImage("stamina_bonus.png") and not getImage("focus_bonus.png"))
stamina=20; focus=2.6; advance(50)
assert(math.abs(fillWidth("stamina")*1920-89*20/150)<.01)
assert(math.abs(fillWidth("focus")*1920-89*20/150)<.01)
for i=1,240 do advance(50) end -- being below normal is NOT expiration
stamina=75; focus=9.75; advance(50)
local recovered=20/150+(1-20/150)*55/80
assert(math.abs(fillWidth("stamina")*1920-89*recovered)<.01)
assert(math.abs(fillWidth("focus")*1920-89*recovered)<.01)
assert(not getImage("notch.png"))
stamina=100; focus=13; advance(50)
assert(math.abs(fillWidth("stamina")*1920-89)<.01)
assert(math.abs(fillWidth("focus")*1920-89)<.01)
assert(not getImage("notch.png"))
local previous=89
for _,v in ipairs({101,105,110,125,150}) do
 stamina=v; focus=13*v/100; advance(50)
 checkBonus("stamina",89*100/v,89)
 checkBonus("focus",89*100/v,89)
 assert(fillWidth("stamina")*1920<previous)
 previous=fillWidth("stamina")*1920
 assert(not getImage("boost_flash.png") and not getImage("boost_flash_join.png"),"regeneration of existing boost is not pickup")
end
-- Regression: the total visible fill never reverses during a monotonic
-- depletion, including just above, on, and below the former notch.
local function fullWidth(name)
 local w=fillWidth(name)
 for _,r in ipairs(images) do
  if textures[r[1]]==name.."_bonus.png" or textures[r[1]]==name.."_bonus_join.png" then w=w+r[4] end
 end
 return w*1920
end
healthMax=150; health=150; advance(50)
local lastH,lastS,lastF=fullWidth("health"),fullWidth("stamina"),fullWidth("focus")
for _,v in ipairs({149,125,102,101,100,99,98,75,30,1,0}) do
 health=v; stamina=v; focus=13*v/100
 advance(50)
 local h,s,f=fullWidth("health"),fullWidth("stamina"),fullWidth("focus")
 assert(h<=lastH+1e-8 and s<=lastS+1e-8 and f<=lastF+1e-8,"fill must never rise during depletion")
 assert(math.abs(s-89*v/150)<.01 and math.abs(f-89*v/150)<.01)
 if v<=100 then assert(not getImage("notch.png"),"no notch below ordinary maximum") end
 lastH,lastS,lastF=h,s,f
end
-- Perpendicular recovery/reversal: no jump when sprinting again before
-- normal-full. Resume from the last displayed position, not a new scale.
stamina=40; focus=5.2; advance(50)
local start=fullWidth("stamina")
stamina=39; focus=13*.39; advance(50)
assert(fullWidth("stamina")<start)
stamina=40; focus=5.2; advance(50)
assert(fullWidth("stamina")>89*.38 and fullWidth("stamina")<89*.42)
stamina=100; focus=13; health=100; advance(50)
assert(math.abs(fullWidth("stamina")-89)<.01 and math.abs(fullWidth("focus")-89)<.01)
stamina=150; focus=19.5; advance(50)
healthMax=100; health=80; advance(50)
print("PASS CONTINUITY: all three gauges, dense threshold crossing, zero, reversal, refill")
-- Explicit native max drop: no lingering reserve. Inferred reserve:
-- wait for sustained normal-full evidence. Also test a stamina native
-- which reports the ordinary maximum even while extra points exist.
staminaMax=100; stamina=60; focus=13; advance(50)
assert(math.abs(fillWidth("stamina")*1920-89*60/150)<.01)
for i=1,201 do advance(50) end
stamina=140; advance(50)
checkBonus("stamina",89*100/140,89)
stamina=50; advance(50)
assert(math.abs(fillWidth("stamina")*1920-89*50/140)<.01)
stamina=100; advance(50)
assert(math.abs(fillWidth("stamina")*1920-89)<.01 and not getImage("notch.png"))
stamina=120; advance(50)
checkBonus("stamina",89*100/120,89)
assert(not getImage("boost_flash.png"))
stamina=100; for i=1,202 do advance(50) end
assert(not getImage("stamina_bonus.png") and not getImage("notch.png"))
-- Health crossing the normal threshold keeps its usual damage animation.
healthMax=120; health=120; advance(50)
health=70; advance(50)
assert(not getImage("notch.png") and getImage("loss.png"))
assert(fillWidth("health")*1920>119*70/120 and fillWidth("health")*1920<=119)
healthMax=100; health=80; advance(50)
print("PASS RECHARGE: collapse, full normal width, moving refill notch, real and inferred capacity, no fake pickup")
-- All three pickups: flash stays inside the bonus, not the normal fill.
healthMax=100; health=80; staminaMax=100; stamina=60; focus=6.5
for i=1,60 do advance(50) end
local function flashes()
 local f={}
 for _,r in ipairs(images) do
  if textures[r[1]]=="boost_flash.png" or textures[r[1]]=="boost_flash_join.png" then f[#f+1]=r end
 end
 return f
end
health=90; stamina=90; focus=10
advance(50); assert(#flashes()==0,"ordinary regeneration is not a pickup")
healthMax=120; health=120; staminaMax=125; stamina=125; focus=15
advance(50)
local f=flashes()
assert(#f==6,"three separate two-piece flashes")
local starts={35+119*100/120,154+89*100/125,243+89*13/15}
local ends={154,243,332}
for i=1,3 do
 local a,b=f[i*2-1],f[i*2]
 assert(math.abs(a[2]*1920-starts[i])<0.01)
 assert(math.abs(a[2]+a[4]-b[2])<1e-8)
 assert(math.abs((b[2]+b[4])*1920-ends[i])<0.01)
 assert(a[6]>0.8 and b[6]==a[6])
end
for i=1,9 do advance(50) end
assert(#flashes()==0,"off phase")
for i=1,9 do advance(50) end
assert(#flashes()==6,"second pulse")
for i=1,36 do advance(50) end
assert(#flashes()==0,"flash stops at 2700ms")
for i=1,20 do advance(50) end
assert(#flashes()==0,"steady surplus stays quiet")
-- More points can trigger a new flash, a reduction cannot.
focus=14; advance(50); assert(#flashes()==0)
focus=16; advance(50); assert(#flashes()>0)
focus=13; advance(50); assert(#flashes()==0)
-- Reset at hidden menus, no fictitious pickup at return.
events.menu_opened(); advance(50); events.menu_closed(); advance(50)
assert(#flashes()==0)
healthMax=100; health=80; staminaMax=100; stamina=60; focus=13
for i=1,30 do advance(50) end
print("PASS PICKUP: all gauges, only surplus, phase, expiry, no normal refill, repeat and hide")
-- Directional feedback: all three gauges, real raw changes only.
local function direction(kind)
 for _,name in ipairs({"health","stamina","focus"}) do
  local icon=getImage(name.."_"..kind.."_icon.png")
  assert(icon and icon[6]>0.5,"missing "..name.." "..kind)
  local base=getImage(name.."_icon.png")
  for j=2,5 do assert(base[j]==icon[j],"icon position changed") end
 end
end
health=70; stamina=50; focus=10
advance(50); direction("loss")
local initial=getImage("stamina_loss_icon.png")[6]
for i=1,5 do stamina=stamina-0.1; advance(50) end
assert(not getImage("stamina_loss_icon.png") or getImage("stamina_loss_icon.png")[6]<initial/2,"continuous drain must not restart pulse")
for i=1,20 do advance(50) end
for _,name in ipairs({"health","stamina","focus"}) do assert(not getImage(name.."_loss_icon.png")) end
health=80; stamina=60; focus=13
advance(50); direction("gain")
for i=1,20 do advance(50) end
healthMax=120; staminaMax=120; advance(50)
for _,name in ipairs({"health","stamina","focus"}) do
 assert(not getImage(name.."_gain_icon.png") and not getImage(name.."_loss_icon.png"),"capacity-only change flashed")
end
healthMax=100; staminaMax=100
health=15; advance(50)
assert(getImage("critical_icon.png") and not getImage("health_loss_icon.png"))
health=80; advance(50); assert(getImage("health_gain_icon.png"))
events.menu_opened(); advance(50); health=85; events.menu_closed(); advance(50)
assert(not getImage("health_gain_icon.png"),"stale flash after menu")
health=80; advance(50)
print("PASS ICON: direction, continuous drain, settle, capacity-only, critical priority, menu reset")
available=false
advance(50); assertLayout(); assert(fillWidth("focus")==0)
dead=true; assert(#advance(50)==0)
dead=false; ped=22; available=true; assert(#advance(50)==0)
advance(1600); assertLayout()
for _,r in ipairs(images) do
 assert(r[2]>=34/1920 and r[3]>=1054/1080 and r[2]+r[4]<=333/1920+0.000001 and r[3]+r[5]<=1)
 assert(r[4]>0 and r[5]>0 and r[6]>=0 and r[6]<=1)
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
-- Reappearance fade: common multiplier, no pop or geometry shift.
advance(200); assertLayout()
local stablePanel,stableIcon=getImage("panel.png"),getImage("health_icon.png")
assert(stablePanel[6]==1 and stableIcon[6]==1)
events.menu_opened(); assert(#advance(0)==0)
events.menu_closed(); advance(50); assertLayout()
local p0=getImage("panel.png")[6]
assert(p0>0 and p0<0.3)
assert(math.abs(getImage("health_icon.png")[6]-p0)<1e-8)
advance(40); local p1=getImage("panel.png")[6]
assert(p1>p0 and p1<1)
for j=2,5 do assert(getImage("panel.png")[j]==stablePanel[j]) end
-- Hiding during fade is immediate and restarts the full fade on return.
events.menu_opened(); assert(#advance(10)==0)
advance(1000); assert(#images==0)
events.menu_closed(); advance(50)
assert(math.abs(getImage("panel.png")[6]-p0)<1e-8)
advance(80); assert(getImage("panel.png")[6]>p1 and getImage("panel.png")[6]<1)
advance(80); assert(getImage("panel.png")[6]==1)
advance(200); assert(getImage("panel.png")[6]==1)
print("PASS REAPPEAR: whole HUD fade, immediate hide, no geometry change, restart")
-- Regression check: the expensive path is removed, even when the API
-- exists. Run 600 simulated game frames with the trap armed.
local memory_calls=0
vh.game_base=function() memory_calls=memory_calls+1; return 0x140000000 end
vh.mem_read=function() memory_calls=memory_calls+1; return nil end
for i=1,600 do advance(16); assertLayout() end
assert(memory_calls==0,"game memory scanner must never run")
print("PASS PERF: 600 frames, zero memory/Base API calls")
-- Model the actual VODKA b99f876b UI state. The old clock and camera
-- heuristics deliberately continue reporting gameplay in menus.
local base,mgr,entries,vt,modal=0x140000000,0x200000000,0x200001000,0x200002000,0x200003000
local memory,comp={},{}
local reads,bases,maxreads,lastReadAt=0,0,0,-1
local function write(address,fmt,...)
 local bytes=string.pack(fmt,...)
 for i=1,#bytes do memory[address+i-1]=bytes:sub(i,i) end
end
local signature=string.char(0x48,0x83,0xEC,0x28,0x48,0x83,0xB9,0xC0,0x01,0,0,0)
write(base+0x022DAF20,"c12",signature)
write(base+0x0999ABD8,"<I8",mgr)
local hashes={0x01C46AD2,0x2C790E9C,0x3D88F3F5,0x4CE02008,0x944FA9D9}
write(mgr+0x20,"<I8I2",entries,#hashes)
write(vt+0x28,"<I8",base+0x04DF8430)
write(base+0x09E24DF8,"<I8",modal)
local function visible(h,value)
 write(comp[h]+0x34,"<I4I2I1",value and 2 or 1,0,2)
end
for i,h in ipairs(hashes) do
 comp[h]=0x200010000+i*0x100
 write(entries+16*(i-1),"<I4xxxxI8",h,comp[h])
 write(comp[h],"<I8",vt)
 visible(h,h==0x3D88F3F5 or h==0x944FA9D9)
end
vh.game_base=function() bases=bases+1; return base end
vh.mem_read=function(addr,size)
 assert(size>=1 and size<=4096)
 assert(lastReadAt~=now,"never more than one memory read per frame")
 lastReadAt=now; reads=reads+1
 local out={}
 for i=0,size-1 do out[#out+1]=memory[addr+i] or "\0" end
 return table.concat(out)
end
local key
vh.key_pressed=function(k) if k==key then key=nil; return true end return false end
keys.F11()
local function frames(n) for i=1,n do advance(65) end end
frames(48); assertLayout(); assert(bases==1)
assert(reads<=48)
assert(table.concat(log," "):find("radar visible confirme",1,true))
interactionState=123
frames(6); assertLayout()
interactionState=0x949C9049
frames(6); assert(#images==0,"collectible inspection hides HUD")
frames(6); assert(#images==0)
interactionState=0; frames(4); assert(#images==0,"single transient inspection exit must not flicker")
interactionState=0x949C9049; frames(5); assert(#images==0)
-- Back face with a different nonzero interaction state, held indefinitely.
interactionState=0x12345678
for i=1,100 do advance(65); assert(#images==0,"alternate card state must stay hidden") end
-- A flip can also temporarily expose state zero while the item task is active.
interactionState=0; itemInteraction=true
for i=1,100 do advance(65); assert(#images==0,"active item task must keep inspection hidden") end
interactionState=0x949C9049; frames(5); assert(#images==0)
itemInteraction=false; interactionState=0
local firstReturn
for i=1,18 do
 advance(65)
 if not firstReturn and #images>0 then firstReturn=getImage("panel.png")[6] end
end
assert(firstReturn and firstReturn>0 and firstReturn<0.3,"inspection exit must fade")
assertLayout()
-- Generic item tasks alone never start an inspection.
itemInteraction=true; interactionState=123
frames(20); assertLayout()
itemInteraction=false; interactionState=0
-- A distinct camera can bridge a zero state with a false task predicate.
camera_available=true; frames(25); aiming=false; cameraFov=45; interactionState=0x949C9049
frames(8); assert(#images==0)
interactionState=0
for i=1,100 do advance(65); assert(#images==0,"inspection camera must bridge a zero item state") end
cameraFov=70; frames(18); assertLayout()
assert(table.concat(log," "):find("masque (inspection-objet)",1,true))
-- Dialogue: require global AND personal predicates, and no active aim.
camera_available=true
globalTalk=true; pedTalk=false; frames(12); assertLayout()
globalTalk=false; pedTalk=true; frames(12); assertLayout()
globalTalk=true; aiming=true; frames(12); assertLayout()
aiming=false; frames(8); assert(#images==0,"story dialogue hides HUD")
assert(table.concat(log," "):find("masque (conversation)",1,true))
-- Short line gap must not flicker.
globalTalk=false; frames(3); assert(#images==0)
globalTalk=true; frames(5); assert(#images==0)
aiming=true; frames(12); assertLayout()
aiming=false; frames(8); assert(#images==0)
globalTalk=false; pedTalk=false; frames(15); assertLayout()
-- A failed audio native must never keep the HUD hidden.
globalTalk=true; pedTalk=true; frames(8); assert(#images==0)
audioNativesAvailable=false; frames(12); assertLayout()
audioNativesAvailable=true; globalTalk=false; pedTalk=false; frames(8); assertLayout()
local function hideTest(open,close)
 open(); frames(32)
 assert(#images==0 and #rects==0,"menu must hide HUD even when camera and clock report gameplay")
 frames(20); assert(#images==0)
 close(); frames(32); assertLayout()
end
hideTest(function() write(base+0x0ABBE2E0,"<I1",1) end,function() write(base+0x0ABBE2E0,"<I1",0) end)
hideTest(function() visible(0x01C46AD2,true) end,function() visible(0x01C46AD2,false) end)
hideTest(function() visible(0x4CE02008,true) end,function() visible(0x4CE02008,false) end)
visible(0x4CE02008,true); frames(32); assert(#images==0)
-- Inject just one negative shop observation even across multiple frames.
local realRead=vh.mem_read
local singleFalse=false
vh.mem_read=function(addr,size)
 if addr==comp[0x4CE02008] and not singleFalse then
  singleFalse=true
  visible(0x4CE02008,false)
  local b=realRead(addr,size)
  visible(0x4CE02008,true)
  return b
 end
 return realRead(addr,size)
end
for i=1,36 do advance(65); assert(#images==0,"transient wardrobe flag must not flicker") end
assert(singleFalse); vh.mem_read=realRead
visible(0x4CE02008,false); frames(48); assertLayout()
hideTest(function() visible(0x3D88F3F5,false) end,function() visible(0x3D88F3F5,true) end)
hideTest(function() visible(0x944FA9D9,false) end,function() visible(0x944FA9D9,true) end)
-- A validated HUD component may be removed from the table, not just hidden.
write(mgr+0x20,"<I8I2",entries,#hashes-1)
frames(32); assert(#images==0,"confirmed HUD missing from valid table hides overlay")
write(mgr+0x20,"<I8I2",entries,#hashes)
frames(32); assertLayout()
camera_available=true
keys.F12(); frames(30); assertLayout()
local diag=table.concat(log," ")
assert(diag:find("GTA VI Better Vitals DIAG 1 DEBUT",1,true) and diag:find("GTA VI Better Vitals DIAG 1 FIN",1,true))
assert(diag:find("GTA VI Better Vitals DIAG 1 CONTEXTE type_ped=number ped_valide=true objet=false",1,true))
print("PASS DIAG: quick context, common HUD visibility and disappearance")
-- Weapon wheel and inventory are the same quick-select component.
visible(0x2C790E9C,true); frames(32); assertLayout()
visible(0x3D88F3F5,false); visible(0x944FA9D9,false)
write(base+0x07453ED0,"<I4",1); write(modal+0x14,"<I4",1)
vh.game_time=function() return game end
paused=true; gameplay=false; frames(32); assertLayout()
assert(table.concat(log," "):find("roue autorisee",1,true))
-- A real wardrobe/pause still wins even with a stale wheel flag.
visible(0x4CE02008,true); frames(32); assert(#images==0)
visible(0x4CE02008,false); frames(48); assertLayout()
write(base+0x0ABBE2E0,"<I1",1); frames(32); assert(#images==0)
write(base+0x0ABBE2E0,"<I1",0); frames(32); assertLayout()
faded=true; frames(8); assert(#images==0)
faded=false; frames(8); assertLayout()
paused=false; gameplay=true
write(base+0x07453ED0,"<I4",0); write(modal+0x14,"<I4",0)
visible(0x3D88F3F5,true); visible(0x944FA9D9,true); visible(0x2C790E9C,false)
frames(48); assertLayout()
vh.game_time=nil
hideTest(function() write(modal+0x14,"<I4",1) end,function() write(modal+0x14,"<I4",0) end)
hideTest(function() write(base+0x09848C01,"<I1",1) end,function() write(base+0x09848C01,"<I1",0) end)
key="ESCAPE"; advance(16); assert(#images==0,"pre-hide on pause key")
frames(24); assertLayout()
assert(bases==1,"quick diagnostic must not restart normal worker")
-- Disable with F11: no more memory reads, and old fallback remains.
keys.F11(); local stopped=reads; frames(24); assert(reads==stopped); assertLayout()
-- Unsupported build: one signature check then no further reads.
write(base+0x022DAF20,"c12",string.rep("X",12)); keys.F11()
frames(12); local unsupported=reads; frames(48); assert(reads==unsupported); assertLayout()
keys.F11()
-- A moderate stall pauses memory reads and then resumes the same worker.
write(base+0x022DAF20,"c12",signature)
local fast=vh.mem_read
local once=true
vh.mem_read=function(addr,size)
 local b=fast(addr,size)
 if once then now=now+35; once=false end
 return b
end
keys.F11(); frames(4); local cooling=reads; frames(24); assert(reads==cooling); assertLayout()
frames(90); assert(reads>cooling)
assert(table.concat(log," "):find("reprise dans 2500 ms",1,true))
-- A severe stall still stops further reads.
keys.F11()
vh.mem_read=function(addr,size)
 local b=fast(addr,size); now=now+110; return b
end
keys.F11(); frames(12); local slow=reads; frames(24); assert(reads==slow); assertLayout()
-- Native inspection detection remains functional after memory guard stops.
interactionState=0x949C9049
frames(8); assert(#images==0); assert(reads==slow)
interactionState=0
frames(18); assertLayout(); assert(reads==slow)
assert(table.concat(log," "):find("protection FPS",1,true))
globalTalk=true; pedTalk=true
frames(8); assert(#images==0); assert(reads==slow)
globalTalk=false; pedTalk=false
frames(15); assertLayout(); assert(reads==slow)
vh.mem_read=fast
-- Opaque mock handle: use a table to ensure no numeric assumption.
opaquePed={handle=ped}
itemInteraction,camera_available,interactionState=true,true,nil
keys.F12(); frames(30); assertLayout()
assert(table.concat(log," "):find("GTA VI Better Vitals DIAG 2 FIN",1,true),"diagnostic works after FPS protection")
assert(table.concat(log," "):find("GTA VI Better Vitals DIAG 2 CONTEXTE type_ped=table ped_valide=true objet=true",1,true))
assert(table.concat(log," "):find("etat_objet=123",1,true))
assert(table.concat(log," "):find("fov_rendu=40",1,true))
assert(reads==slow,"quick diagnostic must not read memory when guard stopped")
itemInteraction,opaquePed=false,nil
advance(50); advance(1600); assertLayout()
local afterDiag=reads; frames(24); assert(reads==afterDiag,"normal guard stays stopped")
keys.F11()
print("PASS UI: pause flags, pause/shop/radar/wheel/modal/frontend, immediate key hide, resume, bounded read rate, F11, incompatible build, slow-read protection")

-- A genuinely empty gauge keeps its icon at the centre, full opacity.
stamina=0
for i=1,20 do advance(50) end
assert(fillWidth("stamina")==0 and getImage("stamina_icon.png")[6]==1)
assertLayout()
-- No text rendering dependency.
vh.draw.text=nil; advance(50); assert(#images>0 and #labels==0)
keys.PAGEUP(); assert(#advance(0)==0)
keys.PAGEUP(); assert(#advance(0)==0)
advance(1600); assert(#images>0)
advance(160) -- allow the return fade to finish before checking full-intensity audio pulse
-- Audio API simulated with explicit IDs, gains, and calls.
local plays, gains, stops, serial = {},{}, {},0
vh.audio={
 play=function(name,opts)
  assert(name=="heartbeat.wav" and opts.loop==false)
  assert(opts.volume>=0 and opts.volume<=1)
  serial=serial+1
  plays[#plays+1]={now,opts.volume,serial}
  return serial
 end,
 stop=function(id) stops[#stops+1]=id; return true end,
 volume=function(id,gain) gains[#gains+1]={now,gain,id}; return true end
}
health=80; advance(50)
assert(#plays==0)
health=20; advance(50)
assert(#plays==1 and plays[1][2]==1.00)
assert(pulseColor()>0.9)
for i=1,23 do advance(50) end
assert(#plays==1)
advance(50); assert(#plays==2 and #stops==1)
health=21; advance(50)
assert(not pulseColor() and #gains>0)
for i=1,40 do advance(50) end
assert(#plays==3 and plays[3][2]<1.00 and plays[3][2]>0)
for i=2,#gains do assert(gains[i][2]<=gains[i-1][2]+1e-8) end
local count=#plays
advance(2400); assert(#plays==count)
health=15; advance(50); assert(#plays==count+1)
events.menu_opened(); assert(stops[#stops]==serial)
advance(2400); assert(#plays==count+1)
events.menu_closed(); advance(50); assert(#plays==count+2)
keys.PAGEUP(); assert(stops[#stops]==serial)
advance(2400); assert(#plays==count+2)
keys.PAGEUP(); advance(50); advance(1600); assert(#plays==count+3)
dead=true; advance(50); assert(stops[#stops]==serial)
dead=false; health=80
advance(50)
-- Missing/broken audio never stops visual rendering.
vh.audio.play=function() error("sound failed") end
health=15; advance(50); assertLayout(); assert(pulseColor())
print("PASS AUDIO: threshold, phase, beat interval, fade, menu, death, toggle, audio errors")
print("PASS HD: texture IDs incl zero, bounds, auto activation, centred icons, no text, smoothing, critical pulse, calibration, invalid focus, death, switch, bounds, pause, camera, menu, missing APIs, text fallback, toggle")
