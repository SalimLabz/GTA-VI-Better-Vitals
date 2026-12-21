-- GTA VI Better Vitals 1.2 - Stable: read-only, standalone overlay; never changes the game's HUD.
-- Coordinates normalized to the window; designed for the provided 1920x1080 capture.
-- Design units: pixels at 1920x1080. Entire strip fits the 27px below the radar.
local cfg = { x=34, y=1054, width=299, height=21,
              autoHideCamera=true, autoHidePause=true, autoHideViceMenu=true,
              diagnosticFullTable=false, hideInspection=true, hideConversations=true,
              iconFlashMs=750, iconFlashPeriod=550, iconChange=0.0015,
              inferredExpiryMs=10000, bonusRadius=2.0, bonusFlashMs=2700, bonusFlashPeriod=900,
              smoothMs=130, lossHoldMs=180, lossFadeMs=220, criticalHealth=0.20, criticalPeriod=1200,
              heartbeatEnabled=true, heartbeatVolume=1.00, heartbeatFadeMs=2000,
              reappearFadeMs=160 }
-- Global opacity applied equally to the entire HUD, not to layout or timing.
-- Start at a small nonzero alpha so the return is immediate but never abrupt.
local appearanceOpacity=1
local appearanceSeen,appearanceVisible,appearanceSince=false,false,nil
local function appearance_hidden()
    appearanceVisible=false
    appearanceSince=nil
    appearanceOpacity=1
end
local function appearance_show(now)
    if not appearanceVisible then
        appearanceVisible=true
        appearanceSince=appearanceSeen and now or nil
        appearanceSeen=true
    end
    if appearanceSince and cfg.reappearFadeMs>0 then
        local t=math.max(0,math.min(1,(now-appearanceSince)/cfg.reappearFadeMs))
        local remain=1-t
        appearanceOpacity=1-0.82*remain*remain
        if t>=1 then appearanceSince=nil; appearanceOpacity=1 end
    else appearanceOpacity=1 end
end
local function rect(x,y,w,h,color)
    if w > 0 and h > 0 then
        if appearanceOpacity<1 then
            -- ViceLua packed colors use RRGGBBAA: preserve RGB and scale A.
            color=(color & 0xFFFFFF00) | math.floor((color & 0xFF)*appearanceOpacity+0.5)
        end
        vh.draw.rect(x/1920,y/1080,w/1920,h/1080,color)
    end
end
-- Legacy fallback only: used if local PNG loading is unavailable.
local icons = {
  {"011000110","111101111","111111111","111111111","011111110","001111100","000111000","000010000"},
  {"000011110","000111100","001111000","011111000","001111110","000111100","001110000","001100000","010000000"},
  {"000111000","011000110","110010011","100111001","110010011","011000110","000111000"},
}
local themes = {
  { color=0xEB96BBA8, light=0xFFE0EEFF, dark=0x98566FA8, bonus=0xC6538BA8 },
  { color=0x80E2CFA8, light=0xC8FFF3FF, dark=0x307D78A8, bonus=0x269E95A8 },
  { color=0xB49FF3A8, light=0xE6DCFFFF, dark=0x6451A8A8, bonus=0x8954D8A8 },
}
local function glyph(rows, cx, cy, c)
    local scale = 1.55
    local left, top = cx - #rows[1]*scale/2, cy - #rows*scale/2
    for iy, row in ipairs(rows) do
        for a,b in row:gmatch("()1+()") do
            rect(left+(a-1)*scale,top+(iy-1)*scale,(b-a)*scale,scale,c)
        end
    end
end
-- Original high-resolution RGBA textures, loaded once. No game assets,
-- no newer hook features required. If a texture cannot load, use 0.3 renderer.
local art, textured = {}, false
local names={"health","stamina","focus"}
local function load_art()
    if type(vh.texture)~="function" or type(vh.draw.image)~="function" then
        vh.log("GTA VI Better Vitals: API texture/image indisponible")
        return false
    end
    local assets={"panel","track","critical_fill","critical_icon","loss","notch","critical_join","loss_full","loss_join","boost_flash","boost_flash_join"}
    for _,name in ipairs(names) do
        for _,suffix in ipairs({"icon","fill","join","bonus","bonus_join","loss_icon","gain_icon"}) do
            assets[#assets+1]=name.."_"..suffix
        end
    end
    for _,name in ipairs(assets) do
        -- ViceHook validates a plain filename: subdirectories are forbidden.
        local filename=name..".png"
        local ok,id,why=pcall(vh.texture,filename)
        if not ok or type(id)~="number" or id<0 then
            vh.log("GTA VI Better Vitals: echec texture "..filename.." / "..tostring(ok and (why or id) or id))
            return false
        end
        art[name]=id
    end
    return true
end
textured=load_art()
vh.log(textured and "GTA VI Better Vitals 1.2 - Stable: 32 textures HD chargees" or "GTA VI Better Vitals 1.2 - Stable: textures HD indisponibles, rendu de secours")
local function image(name,x,y,w,h,opacity)
    if w>0 and h>0 then
        vh.draw.image(art[name],x/1920,y/1080,w/1920,h/1080,(opacity or 1)*appearanceOpacity)
    end
end
-- Separate body and fixed-size right cap: resizing the bonus no longer
-- squeezes its horizontal corner radius. The inside join stays flat.
local function capped(body,cap,x,y,w,h,r,opacity)
    local endWidth=math.min(w,r)
    local bodyWidth=w-endWidth
    if bodyWidth>0 then image(body,x,y,bodyWidth,h,opacity) end
    image(cap,x+bodyWidth,y,endWidth,h,opacity)
end
local active = true
local shown, last_frame = {}, nil
local animations={}
local bonusAlerts={}
local iconAlerts={}
local menu_open, hidden_camera, camera_count = false, false, 0
local screen_faded=false
local game_clock, game_changed = nil, nil
local last_read = -1000
local last_ped, stable_since, status = nil, 0, nil
local last_report, errors = -10000, {}
local baselines, peaks = {}, {}
local function number(v)
    return type(v) == "number" and v == v and math.abs(v) < math.huge
end
local function native(name, ...)
    local ok, value = pcall(vh.native, name, ...)
    if ok then return value end
    if not errors[name] then
        errors[name] = true
        vh.log("GTA VI Better Vitals native unavailable: " .. name .. " / " .. tostring(value))
    end
    return nil
end
-- The original gameplay sampler is unchanged. UI detection is separately throttled.
local function fraction(v, max)
    if not number(v) or not number(max) or max <= 0 or v < 0 then return nil end
    return math.max(0, math.min(1, v / max))
end
local function fmt(v)
    return number(v) and string.format("%.2f", v) or "N/A"
end
-- Only existing native getters are used. Lower observed maximum = baseline.
local function capacity(key, maximum)
    if not key or not number(maximum) or maximum<=0 then return nil end
    local base=baselines[key]
    if base==nil then base=vh.store.get(key) end
    if not number(base) or base<=0 or maximum<base-0.01 then
        base=maximum
        vh.store.set(key,base)
    end
    baselines[key]=base
    return base
end
-- Keep a bonus capacity separate from the current amount. A drained
-- reserve is not proof that the bonus ended. A known native maximum
-- takes priority; otherwise keep the highest measured extra capacity.
-- Without an exposed expiry event, an inferred boost is retired only
-- after a stable normal-full plateau (or a reset/calibration).
local function meter(i,value,maximum,base,now)
    if not number(value) or value<0 or not number(base) or base<=0 then
        return nil,1,nil
    end
    local eps=math.max(0.001,base*0.0001)
    local reported=number(maximum) and maximum>0 and math.max(base,maximum) or nil
    local a=peaks[i]
    if not a or a.base~=base then
        a={base=base,peak=base}
        peaks[i]=a
    end
    if reported and reported>base+eps then
        -- A real boosted native maximum supplies the capacity, even
        -- when the current total is zero.
        a.peak=math.max(reported,value)
        a.native=true
        a.normalSince=nil
    elseif reported and a.native then
        -- A previously boosted native maximum explicitly returned to normal.
        a.peak=math.max(base,value)
        a.native=false
        a.normalSince=nil
    else
        a.peak=math.max(a.peak,base,reported or base,value)
        if a.peak>base+eps and math.abs(value-base)<=eps then
            a.normalSince=a.normalSince or now
            if now-a.normalSince>=cfg.inferredExpiryMs then
                a.peak=base
                a.normalSince=nil
            end
        else
            a.normalSince=nil
        end
    end
    local cap=math.max(base,reported or base,a.peak,value)
    -- Display geometry is independent of the recorded bonus capacity.
    -- Depletion keeps the same slope across the threshold: remove only
    -- the notch, never re-normalize the remaining fill mid-depletion.
    local previous,oldFill=a.lastValue,a.lastFill
    local fill,split
    if value>base then
        if not previous or previous<=base then a.visualCap=value
        else a.visualCap=math.max(value,a.visualCap or value) end
        fill,split=fraction(value,a.visualCap),base/a.visualCap
        a.visualFullSince=nil
    else
        split=1
        if not previous or oldFill==nil then fill=value/base
        elseif value<previous then
            -- Preserve the previous fill/point ratio, including when
            -- this sample crosses the notch or skips directly below it.
            fill=oldFill*value/previous
        elseif value>previous then
            -- Recharge from the exact previous position, reaching full
            -- width at the normal maximum before growing any surplus.
            fill=oldFill+(1-oldFill)*(value-previous)/(base-previous)
        else fill=oldFill end
        if value==base then
            -- Once confirmed ordinary-full and stable, recover normal
            -- geometry even if no subsequent recharge sample occurs.
            a.visualFullSince=a.visualFullSince or now
            if cap<=base+eps and now-a.visualFullSince>=cfg.inferredExpiryMs then fill=1 end
        else a.visualFullSince=nil end
        if value==0 then fill=0 end
    end
    fill=math.max(0,math.min(1,fill))
    a.lastValue,a.lastFill=value,fill
    return fill,split,cap
end
-- A refill of an existing reserve is not a new bonus. A flash requires
-- a newly observed increase in capacity, not merely crossing the notch.
local function watch_bonus(i,value,base,cap,now)
    if not number(value) or not number(base) or base<=0 or not number(cap) then
        bonusAlerts[i]=nil; return
    end
    local extra=math.max(0,(value-base)/base)
    local capacity=cap/base
    local a=bonusAlerts[i]
    if not a then
        bonusAlerts[i]={extra=extra,capacity=capacity}
        return
    end
    if capacity<a.capacity-0.001 then a.pending=nil end
    if capacity>a.capacity+0.001 then a.pending=true end
    if extra<=0.001 then a.started=nil
    elseif a.pending then
        if not a.started or now-a.started>=400 then a.started=now end
        a.pending=nil
    end
    a.extra,a.capacity=extra,capacity
end
local function bonus_phase(i,now)
    local a=bonusAlerts[i]
    if not a or not a.started then return 0 end
    local dt=math.max(0,now-a.started)
    if dt>=cfg.bonusFlashMs then a.started=nil; return 0 end
    local fade=math.min(1,(cfg.bonusFlashMs-dt)/600)
    return 0.88*fade*(0.5+0.5*math.cos(dt*2*math.pi/cfg.bonusFlashPeriod))
end
-- Use the same raw samples as the meters. A capacity change alone is
-- not damage or healing. Accumulate tiny changes until they are meaningful.
local function watch_icon(i,value,base,now)
    if not number(value) or value<0 or not number(base) or base<=0 then
        iconAlerts[i]=nil; return
    end
    local a=iconAlerts[i]
    if not a or a.base~=base then
        iconAlerts[i]={base=base,anchor=value}
        return
    end
    local delta=value-a.anchor
    if math.abs(delta)<math.max(0.0001,base*cfg.iconChange) then return end
    local dir=delta<0 and "loss" or "gain"
    if a.dir~=dir or not a.last or now-a.last>=cfg.iconFlashMs then
        a.started=now
    end
    a.dir,a.last,a.anchor=dir,now,value
end
local function icon_phase(i,now)
    local a=iconAlerts[i]
    if not a or not a.last then return nil,0 end
    local remaining=cfg.iconFlashMs-(now-a.last)
    if remaining<=0 then return nil,0 end
    local fade=math.min(1,remaining/250)
    local pulse=0.5+0.5*math.cos((now-a.started)*2*math.pi/cfg.iconFlashPeriod)
    return a.dir,0.88*fade*pulse
end
local function sample(now)
    local ped = native("PLAYER::PLAYER_PED_ID")
    if not ped or native("ENTITY::DOES_ENTITY_EXIST", ped) ~= true then
        last_ped, status = nil, nil
        peaks={}
        return nil
    end
    if ped ~= last_ped then
        last_ped, stable_since, status = ped, now, nil
        peaks={}
    end
    if now - stable_since < 1500 then return nil end
    if native("ENTITY::IS_ENTITY_DEAD", ped) ~= false then peaks={}; return nil end
    local model = native("ENTITY::GET_ENTITY_MODEL", ped)
    local s = {
        health = native("ENTITY::GET_ENTITY_HEALTH", ped),
        healthMax = native("ENTITY::GET_ENTITY_MAX_HEALTH", ped, false),
        stamina = native("PED::_GET_PED_STAMINA", ped),
        staminaMax = native("PED::_GET_PED_MAX_STAMINA", ped),
        focusKey = model and ("focus-" .. tostring(model)) or nil,
    }
    if native("PLAYER::IS_SPECIAL_ABILITY_ENABLED", ped, 0) == true then
        s.focus = native("PLAYER::VI_GET_PLAYER_SPECIAL_ABILITY_AMOUNT", ped, 0)
    end
    if model then
        s.healthKey="normal-health-"..tostring(model)
        s.staminaKey="normal-stamina-"..tostring(model)
        s.healthBase=capacity(s.healthKey,s.healthMax)
        s.staminaBase=capacity(s.staminaKey,s.staminaMax)
    end
    if s.focusKey then s.focusMax = vh.store.get(s.focusKey) end
    s.values,s.splits,s.caps={},{},{}
    s.values[1],s.splits[1],s.caps[1]=meter(1,s.health,s.healthMax,s.healthBase,now)
    s.values[2],s.splits[2],s.caps[2]=meter(2,s.stamina,s.staminaMax,s.staminaBase,now)
    s.values[3],s.splits[3],s.caps[3]=meter(3,s.focus,nil,s.focusMax,now)
    watch_bonus(1,s.health,s.healthBase,s.caps[1],now)
    watch_bonus(2,s.stamina,s.staminaBase,s.caps[2],now)
    watch_bonus(3,s.focus,s.focusMax,s.caps[3],now)
    watch_icon(1,s.health,s.healthBase,now)
    watch_icon(2,s.stamina,s.staminaBase,now)
    watch_icon(3,s.focus,s.focusMax,now)
    return s
end
local function report(s)
    if not s then return "GTA VI Better Vitals: pas de personnage actif stable." end
    return "GTA VI Better Vitals: vie " .. fmt(s.health) .. "/" .. fmt(s.healthMax)
        .. " | endurance " .. fmt(s.stamina) .. "/" .. fmt(s.staminaMax)
        .. " | focus " .. fmt(s.focus) .. "/" .. fmt(s.focusMax)
        .. " | bases vie/endurance "..fmt(s.healthBase).."/"..fmt(s.staminaBase)
        .. " | capacites HUD "..fmt(s.caps and s.caps[1]).."/"..fmt(s.caps and s.caps[2]).."/"..fmt(s.caps and s.caps[3])
end
-- Rounded frame made of non-overlapping horizontal bands, using the
-- same rectangle primitive as 0.2.0 (no extra texture or hook dependency).
local function rounded(x,y,w,h,r,c)
    if w <= 0 or h <= 0 then return end
    r=math.min(r,math.floor(w/2),math.floor(h/2))
    if r<1 then rect(x,y,w,h,c); return end
    for j=0,r-1 do
        local d=r-j-0.5
        local inset=math.ceil(r-math.sqrt(r*r-d*d)-0.25)
        rect(x+inset,y+j,w-2*inset,1,c)
        rect(x+inset,y+h-j-1,w-2*inset,1,c)
    end
    rect(x,y+r,w,h-2*r,c)
end
local function reset_visual()
    shown, last_frame = {}, nil
    animations={}
    bonusAlerts={}
    iconAlerts={}
    for _,a in pairs(peaks) do a.normalSince=nil; a.visualFullSince=nil end
end
local function smooth(i, target, dt)
    if target == nil then shown[i]=nil; return nil end
    if shown[i] == target then return target end
    if shown[i] == nil or cfg.smoothMs<=0 then shown[i]=target
    else
        local v=shown[i]+(target-shown[i])*(1-math.exp(-dt/cfg.smoothMs))
        shown[i]=math.abs(v-target)<0.002 and target or v
    end
    return shown[i]
end
-- Delayed damage indicator (visual only). A capacity change is not damage.
-- For continuous consumption, hold starts once, not again on every sample.
local function animate(i,target,split,dt,now)
    -- Only health uses delayed depletion. Other gauges follow the native sample.
    if i~=1 then shown[i]=target; return target,nil end
    if target==nil then
        animations[i]=nil; shown[i]=nil
        return nil,nil
    end
    local a=animations[i]
    if not a then
        animations[i]={target=target,split=split}
        shown[i]=target
        return target,nil
    elseif a.split<1 and split==1 then
        -- Only remove the notch. Preserve the previous displayed
        -- position and damage trail; crossing it must not refill health.
        a.split=1
    elseif a.split~=split then
        -- Reflow is not damage. New bonus width follows the measured
        -- surplus without a phantom loss strip or delayed notch.
        animations[i]={target=target,split=split}
        shown[i]=target
        return target,nil
    end
    if target<a.target-0.00001 then
        if not a.ghost then
            a.ghost=math.max(a.target,shown[i] or a.target)
            a.untilTime=now+cfg.lossHoldMs
        else
            a.ghost=math.max(a.ghost,a.target,shown[i] or a.target)
        end
    elseif target>a.target+0.00001 then
        a.ghost=nil
    end
    a.target=target
    local visual=smooth(i,target,dt)
    local ghost=a.ghost
    if ghost then
        if now>=a.untilTime then
            ghost=target+(ghost-target)*math.exp(-dt/math.max(1,cfg.lossFadeMs))
            if ghost<=visual+0.003 then ghost=nil end
        end
        a.ghost=ghost
    end
    return visual,ghost
end
local function notch_x(left,w,split)
    return math.max(left,math.min(left+w-1.25,left+w*split-0.625))
end
-- One clock for the red pulse and the heartbeat. Audio is a short
-- one-shot instead of a persistent loop: even if script ticks stop,
-- it cannot keep playing a heartbeat in a paused game indefinitely.
local beat_at, beat_id, recovery_at = nil, nil, nil
local audio_failed=false
local function audio_supported()
    return type(vh.audio)=="table" and type(vh.audio.play)=="function"
        and type(vh.audio.stop)=="function" and type(vh.audio.volume)=="function"
end
local function stop_beat()
    if beat_id~=nil then
        if type(vh.audio)=="table" and type(vh.audio.stop)=="function" then
            pcall(vh.audio.stop,beat_id)
        end
        beat_id=nil
    end
end
local function reset_heartbeat()
    stop_beat()
    beat_at,recovery_at=nil,nil
end
local function period()
    return math.max(1000,cfg.criticalPeriod)
end
local function critical(value)
    return value~=nil and value>0 and value<=cfg.criticalHealth
end
local function play_beat(gain)
    stop_beat()
    if not cfg.heartbeatEnabled or audio_failed or gain<=0 or not audio_supported() then return end
    local ok,id,why=pcall(vh.audio.play,"heartbeat.wav",{volume=gain,loop=false})
    if ok and type(id)=="number" and id>=0 then
        beat_id=id
    else
        audio_failed=true
        vh.log("GTA VI Better Vitals audio: heartbeat indisponible / "..tostring(ok and why or id))
    end
end
local function update_heartbeat(value,now)
    if value==nil or value<=0 then reset_heartbeat(); return end
    local warning=critical(value)
    if warning then
        -- A renewed critical warning starts a new synchronized beat.
        if recovery_at~=nil then reset_heartbeat() end
    elseif beat_at==nil then return
    elseif recovery_at==nil then recovery_at=now end
    local gain=math.max(0,math.min(1,cfg.heartbeatVolume))
    if recovery_at~=nil then
        local t=math.max(0,(now-recovery_at)/math.max(1,cfg.heartbeatFadeMs))
        if t>=1 then reset_heartbeat(); return end
        -- Smoothstep fade, with decreasing gain on any remaining beats.
        gain=gain*(1-t*t*(3-2*t))
        if beat_id~=nil and audio_supported() then
            pcall(vh.audio.volume,beat_id,gain)
        end
    end
    if beat_at==nil or now-beat_at>=period() then
        beat_at=now
        play_beat(gain)
    end
end
-- First thump is near 50 ms; red fill and heart peak together there.
local function warning_phase(i,value,now)
    if i~=1 or not critical(value) then return nil end
    return 0.5+0.5*math.cos((now-(beat_at or now)-50)*2*math.pi/period())
end
local function red_alpha(phase)
    return 0xF8576900+math.floor(255*phase+0.5)
end
-- Every cell is a full-width gauge. The central pictogram is independent
-- from the fill, so it remains centred and visible even at zero.
local function legacy_bar(left,w,value,visual,i,now,split,ghost)
    local y,h=cfg.y,cfg.height
    local t=themes[i]
    local pulse=warning_phase(i,value,now)
    local tx,ty,tw,th=left,y+1.5,w,h-3
    rounded(tx,ty,tw,th,4,0x718E8032)
    local ix,iy,iw,ih=tx,ty+0.5,tw,th-1
    if ghost and visual and (ghost-visual)*iw>0.35 then
        rect(ix+iw*visual,iy,iw*(ghost-visual),ih,0xF2E6D7A6)
    end
    if visual~=nil and visual>0 then
        local filled=iw*visual
        rounded(ix,iy,filled,ih,4,t.dark)
        rounded(ix,iy+1,filled,ih-2,3,t.color)
        if ghost and (ghost-visual)*iw>0.35 then
            local join=math.min(filled,3)
            rect(ix+filled-join,iy+1,join,ih-2,t.color)
        end
        if filled>2 then rect(ix+2,iy+1,filled-4,1,t.light) end
        if visual>split then
            local bw=iw*(visual-split)
            rounded(ix+iw*split,iy+1,bw,ih-2,2,t.bonus)
            local flash=bonus_phase(i,now)
            if flash>0.005 then rounded(ix+iw*split,iy+1,bw,ih-2,2,0xF5FFF000+math.floor(180*flash)) end
        end
        if pulse~=nil then rounded(ix,iy+1,filled,ih-2,3,red_alpha(pulse)) end
    end
    if split<0.999 then
        local nx=notch_x(tx,tw,split)
        rect(nx,ty+0.5,1.25,2.1,0xCAD7CD77)
        rect(nx,ty+th-2.6,1.25,2.1,0xCAD7CD77)
    end
    local cx,cy=left+w/2,y+h/2
    glyph(icons[i],cx+0.6,cy+0.6,0x1B302CA0)
    glyph(icons[i],cx,cy,value==nil and 0xC5D3C480 or t.light)
    if pulse~=nil then glyph(icons[i],cx,cy,red_alpha(pulse))
    else
        local dir,alpha=icon_phase(i,now)
        if alpha>0.005 then
            local tint=dir=="loss" and 0xFF566A00 or math.floor(t.color/256)*256
            glyph(icons[i],cx,cy,tint+math.floor(alpha*255+0.5))
        end
    end
end
local function bar(left,w,value,visual,i,now,split,ghost)
    if not textured then return legacy_bar(left,w,value,visual,i,now,split,ghost) end
    local y,h=cfg.y,cfg.height
    local name=names[i]
    local pulse=warning_phase(i,value,now)
    local tx,ty,tw,th=left,y+1.5,w,h-3
    image("track",tx,ty,tw,th)
    local trailing=ghost and visual and (ghost-visual)*tw>0.35
    if trailing then
        if visual>0 then
            capped("loss_join","loss",tx+tw*visual,ty+0.5,tw*(ghost-visual),th-1,cfg.bonusRadius)
        else
            image("loss_full",tx,ty+0.5,tw*ghost,th-1)
        end
    end
    if visual~=nil and visual>0 then
        local ix,iy,iw,ih=tx,ty+0.5,tw,th-1
        local filled=iw*visual
        -- One image and one draw call: no subpixel seams between caps.
        if visual>split then
            local normalWidth=iw*split
            image(name.."_join",ix,iy,normalWidth,ih)
            local bx,bw=ix+normalWidth,filled-normalWidth
            if trailing then
                image(name.."_bonus_join",bx,iy,bw,ih)
            else
                capped(name.."_bonus_join",name.."_bonus",bx,iy,bw,ih,cfg.bonusRadius)
            end
            local flash=bonus_phase(i,now)
            if flash>0.005 then
                if trailing then
                    image("boost_flash_join",bx,iy,bw,ih,flash)
                else
                    capped("boost_flash_join","boost_flash",bx,iy,bw,ih,cfg.bonusRadius,flash)
                end
            end
        else
            image(name..(trailing and "_join" or "_fill"),ix,iy,filled,ih)
        end
        if pulse~=nil then image(trailing and "critical_join" or "critical_fill",ix,iy,filled,ih,pulse) end
    end
    if split<0.999 then image("notch",notch_x(tx,tw,split),ty+0.5,1.25,th-1) end
    local iconSize=19
    local cx,cy=left+w/2,y+h/2
    local iconX,iconY=cx-iconSize/2,cy-iconSize/2
    image(name.."_icon",iconX,iconY,iconSize,iconSize,value==nil and 0.42 or 1)
    if pulse~=nil then image("critical_icon",iconX,iconY,iconSize,iconSize,pulse)
    else
        local dir,alpha=icon_phase(i,now)
        if alpha>0.005 then image(name.."_"..dir.."_icon",iconX,iconY,iconSize,iconSize,alpha) end
    end
end
-- Build-specific, read-only UI guard based on the VODKA b99f876b
-- mouselook screen checks. Never scan process memory each frame.
-- A cooperative worker permits at most ONE memory read per poll;
-- cache component pointers and refresh the known table periodically.
local ui = {
    enabled=type(vh.mem_read)=="function" and type(vh.game_base)=="function",
    reasons={}, next=0, interval=65, holdUntil=0, clearSince=nil,
    hidden=false, wheel=false, lastState=nil
}
local function ui_ptr(v)
    return type(v)=="number" and v>=0x10000 and v<0x7FFFFFFFFFF0 and v%8==0
end
-- F12 quick context diagnostic, separate from the memory guard.
-- A handle is not necessarily a Lua number (ViceLua uses opaque handles).
local function diagnostic_context(id)
    local context={}
    local function get(name,...)
        coroutine.yield()
        return native(name,...)
    end
    local function scalar(v)
        if type(v)=="boolean" or number(v) then return tostring(v) end
        if type(v)=="string" and v:match("^[%w_%-]+$") and #v<=64 then return v end
        if v==nil then return "nil" end
        return type(v)
    end
    local function probe(label,name,...)
        context[#context+1]=label.."="..scalar(get(name,...))
    end
    local ped=get("PLAYER::PLAYER_PED_ID")
    context[#context+1]="type_ped="..type(ped)
    local valid=ped~=nil and ped~=false and ped~=0 and get("ENTITY::DOES_ENTITY_EXIST",ped)==true
    context[#context+1]="ped_valide="..tostring(valid)
    if valid then
        probe("objet","TASK::IS_PED_RUNNING_TASK_ITEM_INTERACTION",ped,false)
        probe("etat_objet","TASK::GET_ITEM_INTERACTION_STATE",ped)
        probe("scenario","PED::IS_PED_USING_ANY_SCENARIO",ped,false)
        probe("telephone","PED::IS_PED_RUNNING_MOBILE_PHONE_TASK",ped,false)
        probe("conversation_ped","AUDIO::_IS_PED_IN_ANY_CONVERSATION",ped,false)
    end
    local player=get("PLAYER::GET_PLAYER_INDEX")
    if player~=nil and player~=false then
        probe("joueur_actif","PLAYER::IS_PLAYER_PLAYING",player)
    end
    probe("conversation","AUDIO::_IS_ANY_CONVERSATION_PLAYING",false)
    probe("camera_jeu","CAM::IS_GAMEPLAY_CAM_RENDERING")
    probe("visee","CAM::IS_AIM_CAM_ACTIVE")
    probe("cinematique","CAM::IS_CINEMATIC_CAM_RENDERING")
    probe("camera_indice","CAM::IS_GAMEPLAY_HINT_ACTIVE")
    probe("transition_script","CAM::IS_INTERPOLATING_TO_SCRIPT_CAMS")
    probe("fov_jeu","CAM::GET_GAMEPLAY_CAM_FOV")
    probe("fov_rendu","CAM::GET_FINAL_RENDERED_CAM_FOV")
    vh.log("GTA VI Better Vitals DIAG "..id.." CONTEXTE "..table.concat(context," "))
end
local quick={serial=0,next=0,worker=nil}
local function start_quick()
    if quick.worker then vh.notify("GTA VI Better Vitals diagnostic deja en cours"); return end
    quick.serial=quick.serial+1
    local id=quick.serial
    quick.next=0
    quick.worker=coroutine.create(function()
        vh.log("GTA VI Better Vitals DIAG "..id.." DEBUT - contexte rapide")
        diagnostic_context(id)
        vh.log("GTA VI Better Vitals DIAG "..id.." FIN")
        vh.notify("GTA VI Better Vitals diagnostic "..id.." termine")
    end)
end
local function run_quick(now)
    if not quick.worker or now<quick.next then return end
    quick.next=now+50
    local ok,err=coroutine.resume(quick.worker)
    if not ok then
        vh.log("GTA VI Better Vitals DIAG: contexte interrompu ("..tostring(err)..")")
        vh.notify("GTA VI Better Vitals diagnostic interrompu")
        quick.worker=nil
    elseif coroutine.status(quick.worker)=="dead" then quick.worker=nil end
end
local function ui_worker()
    -- Startup base resolved once; never enumerate modules again in gameplay.
    local ok,base=pcall(vh.game_base)
    if not ok or not ui_ptr(base) then
        ui.failure="base du jeu indisponible"; return
    end
    local function read(addr,n)
        coroutine.yield()
        if type(addr)~="number" or addr<0x10000 or addr+n>0x7FFFFFFFFFFF or n<1 or n>4096 then return nil end
        local before=vh.ticks()
        local ok,b=pcall(vh.mem_read,addr,n)
        local elapsed=math.max(0,vh.ticks()-before)
        if ui.diagnosticOnly then
            -- Explicit one-shot diagnostic: slower samples get a longer
            -- rest, not an automatic restart of the continuous guard.
            if elapsed>=30 then ui.interval=500 end
            if elapsed>=100 then ui.failure="diagnostic trop lent"; return nil end
        elseif elapsed>=8 and ui.interval<250 then
            ui.interval=250
            vh.log("GTA VI Better Vitals UI: lecture lente; sondage ralenti a 250 ms")
        end
        if not ui.diagnosticOnly then
            -- Do not permanently lose the wardrobe detector because of a
            -- single scheduling hitch. Keep the cached table and pause
            -- memory polling; an exceptional long stall still stops it.
            if elapsed>=100 then
                ui.failure="lecture trop lente; protection FPS"
                return nil
            elseif elapsed>=30 then
                ui.interval=math.max(ui.interval,250)
                ui.next=math.max(ui.next,vh.ticks()+2500)
                vh.log("GTA VI Better Vitals UI: lecture lente "..elapsed.." ms; protection FPS, reprise dans 2500 ms")
            end
        end
        if ok and type(b)=="string" and #b==n then return b end
        return nil
    end
    local function val(addr,fmt,n)
        local b=read(addr,n)
        if b then return (string.unpack(fmt,b)) end
    end
    -- Unhooked map helper signature from VODKA's supported image.
    local signature=read(base+0x022DAF20,12)
    if signature~=string.char(0x48,0x83,0xEC,0x28,0x48,0x83,0xB9,0xC0,0x01,0,0,0) then
        ui.failure=ui.failure or "signature b99f876b non reconnue"; return
    end
    vh.log("GTA VI Better Vitals UI: signature b99f876b OK; detection ciblee")
    local wanted={
        [0x01C46AD2]="pause",
        [0x4CE02008]="boutique",
        [0x2C790E9C]="roue",
        [0x3D88F3F5]="radar",
        [0x944FA9D9]="hud"
    }
    local order={"pause","boutique","radar","hud","roue"}
    local pointers,knownVT={},{}
    local previousMgr,previousEntries,previousCount,refresh=nil,nil,nil,-100000
    local seen,absent={},{}
    local validated={}
    local shopClear,shopLast=0,nil
    local function set(name,active)
        if name=="boutique" then
            -- A wardrobe transition or missing read is not proof of exit.
            -- Only two definite inactive observations can clear a latch.
            if active==true then
                shopClear=0; shopLast=vh.ticks(); ui.reasons[name]=true
            elseif active==false then
                shopClear=shopClear+1; shopLast=vh.ticks()
                if shopClear>=2 then ui.reasons[name]=nil end
            else
                shopClear=0
                -- If the component cannot be read for a prolonged time,
                -- fail open rather than leaving the HUD hidden forever.
                if shopLast and vh.ticks()-shopLast>=8000 then ui.reasons[name]=nil end
            end
        else
            ui.reasons[name]=active==true or nil
        end
    end
    local function readflag(name,addr,fmt,n)
        local v=val(addr,fmt,n)
        set(name,v~=nil and v~=0)
    end
    local function component(name)
        local p=pointers[name]
        if not ui_ptr(p) then
            if name=="boutique" then
                -- Explicitly absent after a valid table refresh is checked
                -- there, not repeatedly counted as fresh negative reads.
                if not absent[name] then set(name,nil) end
            else set(name,seen[name] and absent[name]) end
            return
        end
        -- One small read includes vtable and visibility flags.
        local b=read(p,0x3B)
        if not b then set(name,nil); pointers[name]=nil; refresh=-100000; return end
        local vt=string.unpack("<I8",b)
        if not ui_ptr(vt) then set(name,nil); return end
        if knownVT[vt]==nil then
            knownVT[vt]=val(vt+0x28,"<I8",8)==base+0x04DF8430
        end
        local valid=knownVT[vt]
        if validated[name]~=valid then
            validated[name]=valid
            vh.log("GTA VI Better Vitals UI composant "..name..": "..(valid and "valide" or "vtable non reconnue"))
        end
        if not valid then set(name,nil); return end
        local vis,mask,state=string.unpack("<I4I2I1",b,0x35)
        local visible=state==2 and mask==0 and ((vis&2)~=0 or (vis&1)==0)
        if name=="radar" or name=="hud" then
            if visible and not seen[name] then
                seen[name]=true
                vh.log("GTA VI Better Vitals UI: "..name.." visible confirme")
            end
            set(name,seen[name] and not visible)
        else set(name,visible) end
    end
    local function refresh_table()
        local mgr=val(base+0x0999ABD8,"<I8",8)
        local header=ui_ptr(mgr) and read(mgr+0x20,10) or nil
        if not header then
            pointers={}; absent={}
            for _,name in ipairs(order) do set(name,nil) end
            refresh=-100000
            return
        end
        local entries,count=string.unpack("<I8I2",header)
        if not ui_ptr(entries) or count<1 or count>4096 then return end
        if mgr==previousMgr and entries==previousEntries and count==previousCount and vh.ticks()-refresh<5000 then return end
        previousMgr,previousEntries,previousCount=mgr,entries,count
        local found={}
        -- Read bounded chunks of the actual HUD table, not a memory scan.
        -- One chunk per poll. No binary-search calls per component/frame.
        for first=0,count-1,256 do
            local n=math.min(256,count-first)
            local data=read(entries+16*first,16*n)
            if not data then refresh=-100000; return end
            for j=0,n-1 do
                local hash,p=string.unpack("<I4xxxxI8",data,16*j+1)
                local name=wanted[hash]
                if name and ui_ptr(p) then found[name]=p end
            end
        end
        pointers=found
        refresh=vh.ticks()
        local list={}
        for _,name in ipairs(order) do
            absent[name]=not pointers[name]
            if pointers[name] then list[#list+1]=name
            else
                if name=="boutique" then set(name,false) else set(name,seen[name] and absent[name]) end
            end
        end
        local desc=table.concat(list,", ")
        if desc~=ui.components then
            ui.components=desc
            vh.log("GTA VI Better Vitals UI composants: "..(desc~="" and desc or "aucun"))
        end
    end
    -- On-demand diagnostics only. The table is already identified by
    -- the build signature; no arbitrary memory scan, no writes. Each
    -- read still yields to the same FPS budget. Logs contain only HUD
    -- hashes and state fields, never process addresses or player data.
    local function snapshot()
        ui.snapshotPending=false; ui.snapshotRunning=true
        ui.snapshotSerial=(ui.snapshotSerial or 0)+1
        local id=ui.snapshotSerial
        vh.log("GTA VI Better Vitals DIAG "..id.." DEBUT - conserver cet ecran")
        vh.log("GTA VI Better Vitals DIAG "..id.." camera="..tostring(native("CAM::IS_GAMEPLAY_CAM_RENDERING"))..
            " faded="..tostring(native("CAM::IS_SCREEN_FADED_OUT")))
        diagnostic_context(id)
        local mgr=val(base+0x0999ABD8,"<I8",8)
        local header=ui_ptr(mgr) and read(mgr+0x20,10) or nil
        local entries,count
        if header then entries,count=string.unpack("<I8I2",header) end
        if not ui_ptr(entries) or not count or count<1 or count>4096 then
            vh.log("GTA VI Better Vitals DIAG "..id.." : table indisponible")
        else
            local limit=math.min(count,128)
            vh.log("GTA VI Better Vitals DIAG "..id.." composants="..count.." lus="..limit.." format=hash:state:mask:vis:vt")
            local data=read(entries,16*limit)
            local rows={}
            if data then
                for j=0,limit-1 do
                    if ui.failure then break end
                    local hash,p=string.unpack("<I4xxxxI8",data,16*j+1)
                    if ui_ptr(p) then
                        local b=read(p,0x3B)
                        if b then
                            local vt=string.unpack("<I8",b)
                            local vis,mask,state=string.unpack("<I4I2I1",b,0x35)
                            local kind=knownVT[vt]
                            if kind==nil and ui_ptr(vt) then
                                kind=val(vt+0x28,"<I8",8)==base+0x04DF8430
                                knownVT[vt]=kind
                            end
                            rows[#rows+1]=string.format("%08X:%02X:%04X:%08X:%s",hash,state,mask,vis,kind==true and "ok" or kind==false and "non" or "?")
                        end
                    end
                    if #rows>=6 or j==limit-1 then
                        if #rows>0 then vh.log("GTA VI Better Vitals DIAG "..id.." "..table.concat(rows," ")) end
                        rows={}
                    end
                end
            else vh.log("GTA VI Better Vitals DIAG "..id.." : lecture table impossible") end
        end
        vh.log("GTA VI Better Vitals DIAG "..id.." FIN")
        ui.snapshotRunning=false
        if not ui.failure then vh.notify("GTA VI Better Vitals diagnostic "..id.." termine") end
    end
    if ui.diagnosticOnly then snapshot(); return end
    while not ui.failure do
        component("boutique")
        component("roue")
        -- The pause flags are adjacent: a single two-byte read.
        local flags=read(base+0x0ABBE2E0,2)
        set("pause-native",flags and (flags:byte(1)~=0 or flags:byte(2)~=0))
        component("pause")
        readflag("frontend",base+0x09848C01,"<I1",1)
        component("boutique")
        readflag("pause-systeme",base+0x07446278,"<I1",1)
        component("radar")
        component("hud")
        readflag("pause-extra",base+0x07453ED0,"<I4",4)
        local modal=val(base+0x09E24DF8,"<I8",8)
        if ui_ptr(modal) then readflag("modal",modal+0x14,"<I4",4)
        else set("modal",false) end
        refresh_table()
        if ui.snapshotPending and not ui.failure then snapshot() end
    end
end
-- Start the inspection session ONLY from the known collectible state.
-- Its lifetime spans alternate item states (e.g. flipping a card).
-- A generic item task cannot start a session, so eating stays visible.
-- No additional memory reads or worker scans.
local inspection={next=0,hidden=false,clearCount=0,holdUntil=0,dialogue=false,dialogueUntil=0,
    freeFov=nil,fovNext=0,entryFov=nil,lastEvidence=0,lastDetail=nil}
local function context_reason(now)
    if not cfg.hideInspection and not cfg.hideConversations then return nil end
    if now>=inspection.next then
        inspection.next=now+200
        local ped=native("PLAYER::PLAYER_PED_ID")
        local valid=ped~=nil and ped~=false and ped~=0 and native("ENTITY::DOES_ENTITY_EXIST",ped)==true
        local state
        if valid and cfg.hideInspection then
            local raw=native("TASK::GET_ITEM_INTERACTION_STATE",ped)
            if number(raw) and raw%1==0 then state=raw%4294967296 end
        end
        if state==0x949C9049 then
            if not inspection.hidden then
                local fov=native("CAM::GET_GAMEPLAY_CAM_FOV")
                -- Camera fallback only if a recent free-play baseline is
                -- different enough to distinguish this inspection.
                if number(fov) and number(inspection.freeFov) and
                    now-inspection.fovNext<=3000 and math.abs(fov-inspection.freeFov)>=1.5 then
                    inspection.entryFov=fov
                else inspection.entryFov=nil end
                inspection.lastDetail=nil
            end
            inspection.hidden=true; inspection.clearCount=0
            inspection.holdUntil=now+600; inspection.lastEvidence=now
        elseif inspection.hidden then
            -- Only query the generic item task while the session is latched.
            -- Its second argument is required by this build.
            local task=valid and native("TASK::IS_PED_RUNNING_TASK_ITEM_INTERACTION",ped,false)
            local fov, cameraHold
            if state==0 and task~=true and inspection.entryFov~=nil then
                fov=native("CAM::GET_GAMEPLAY_CAM_FOV")
                if number(fov) and math.abs(fov-inspection.entryFov)<=1.0 then
                    cameraHold=native("CAM::IS_AIM_CAM_ACTIVE")==false
                end
            end
            local stillInspecting=(state~=nil and state~=0) or task==true or cameraHold==true
            local detail=tostring(state).."/"..tostring(task).."/"..tostring(cameraHold==true)
            if detail~=inspection.lastDetail then
                inspection.lastDetail=detail
                vh.log("GTA VI Better Vitals inspection: etat="..tostring(state).." tache="..tostring(task)..
                    " camera="..tostring(fov).." maintien="..tostring(stillInspecting))
            end
            if stillInspecting then
                inspection.clearCount=0; inspection.holdUntil=now+600; inspection.lastEvidence=now
            elseif state==0 then
                -- Three confirmed inactive polls; a single missed read
                -- cannot end the inspection. Unknown task getter is allowed
                -- when the state itself is explicitly zero.
                inspection.clearCount=inspection.clearCount+1
                if inspection.clearCount>=3 and now>=inspection.holdUntil then
                    inspection.hidden=false
                end
            elseif not valid or now-inspection.lastEvidence>=5000 then
                -- Fail open after prolonged missing data or a missing ped,
                -- never permanently lock the HUD on a failed native.
                inspection.hidden=false
            else
                inspection.clearCount=0
            end
            if not inspection.hidden then
                vh.log("GTA VI Better Vitals inspection: sortie confirmee")
                inspection.entryFov=nil; inspection.lastDetail=nil
            end
        elseif state==0 and now>=inspection.fovNext and not ui.hidden and not next(ui.reasons) then
            -- Sparse (1/s) baseline; no extra per-frame native/reads.
            inspection.fovNext=now+1000
            local fov=native("CAM::GET_GAMEPLAY_CAM_FOV")
            inspection.freeFov=number(fov) and fov or nil
        end
        if cfg.hideConversations and valid and not inspection.hidden then
            local global=native("AUDIO::_IS_ANY_CONVERSATION_PLAYING",false)
            local personal=global==true and native("AUDIO::_IS_PED_IN_ANY_CONVERSATION",ped,false)
            local both=global==true and personal==true
            -- A brief grace period bridges line changes. Aiming always
            -- overrides it. Missing getters fail open rather than hide HUD.
            if both or now<inspection.dialogueUntil then
                local aim=native("CAM::IS_AIM_CAM_ACTIVE")
                if aim~=false or global==nil or (global==true and personal==nil) then
                    inspection.dialogueUntil=0
                elseif both then
                    inspection.dialogueUntil=now+450
                end
            end
            inspection.dialogue=now<inspection.dialogueUntil
        else
            inspection.dialogue=false
            inspection.dialogueUntil=0
        end
    end
    if inspection.hidden then return "inspection-objet" end
    if inspection.dialogue then return "conversation" end
    return nil
end
local function ui_reset()
    ui.worker=nil; ui.reasons={}; ui.next=0; ui.interval=65
    inspection.next=0; inspection.hidden=false; inspection.clearCount=0; inspection.holdUntil=0; inspection.dialogue=false; inspection.dialogueUntil=0
    inspection.freeFov=nil; inspection.fovNext=0; inspection.entryFov=nil; inspection.lastEvidence=0; inspection.lastDetail=nil
    ui.failure=nil; ui.hidden=false; ui.clearSince=nil; ui.holdUntil=0
    ui.lastState=nil; ui.lastReason=nil; ui.wheel=false; ui.components=nil; ui.snapshotPending=false; ui.snapshotRunning=false
    ui.diagnosticOnly=false; ui.resumeGuard=nil; ui.resumeFailure=nil
end
if not ui.enabled then vh.log("GTA VI Better Vitals UI: API memoire non disponible; controles de secours") end
local function wheelException(name)
    return name=="radar" or name=="hud" or name=="pause-extra" or name=="modal"
end
local function ui_hidden(now)
    if not ui.enabled then return false end
    -- Pre-hide on the actual pause/map keys supplied in bindings.ini.
    -- Non-blocking polling; does not consume the input or toggle blindly.
    if type(vh.key_pressed)=="function" then
        local ok,esc=pcall(vh.key_pressed,"ESCAPE")
        local ok2,map=pcall(vh.key_pressed,"M")
        if (ok and esc==true) or (ok2 and map==true) then ui.holdUntil=now+1000 end
    end
    if not ui.failure and now>=ui.next then
        ui.next=now+ui.interval
        if not ui.worker then ui.worker=coroutine.create(ui_worker) end
        local ok,why=coroutine.resume(ui.worker)
        if not ok then ui.failure=tostring(why) end
        if ui.diagnosticOnly and (coroutine.status(ui.worker)=="dead" or ui.failure) then
            local resume,oldFailure,problem=ui.resumeGuard,ui.resumeFailure,ui.failure
            ui_reset()
            ui.enabled=resume
            ui.failure=oldFailure
            if problem then vh.log("GTA VI Better Vitals DIAG: arrete ("..problem..")"); vh.notify("GTA VI Better Vitals diagnostic interrompu") end
        elseif coroutine.status(ui.worker)=="dead" and not ui.failure then ui.failure="sonde terminee" end
        if ui.failure and not ui.diagnosticOnly then
            ui.reasons={}
            vh.log("GTA VI Better Vitals UI: detection avancee arretee ("..ui.failure.."), controles de secours actifs")
        end
    end
    local reason=context_reason(now)
    -- Arms and Items share the game's quick-select component. It is an
    -- allow-list exception, never a reason to hide. Do not override
    -- confirmed pause, wardrobe, inspect, dialogue or manual hide.
    local wheel=ui.reasons.roue==true
    if not reason then
        for name in pairs(ui.reasons) do
            if name~="roue" and not (wheel and wheelException(name)) then
                reason=name; break
            end
        end
    end
    if now<ui.holdUntil then reason=reason or "touche menu" end
    local allowedWheel=wheel and not reason
    if allowedWheel~=ui.wheel then
        vh.log("GTA VI Better Vitals UI: roue "..(allowedWheel and "autorisee" or "fermee"))
    end
    ui.wheel=allowedWheel
    if reason then
        ui.hidden=true; ui.clearSince=nil; ui.lastReason=reason
    elseif ui.hidden then
        ui.clearSince=ui.clearSince or now
        if (ui.wheel and wheelException(ui.lastReason)) or now-ui.clearSince>=300 then
            ui.hidden=false; ui.lastReason=nil
        end
    end
    local state=ui.hidden and "masque" or "jeu"
    if state~=ui.lastState then
        ui.lastState=state
        vh.log("GTA VI Better Vitals UI: "..state..(reason and " ("..reason..")" or ""))
    end
    return ui.hidden
end

local function camera_hidden()
    if not cfg.autoHideCamera then return false end
    local faded=native("CAM::IS_SCREEN_FADED_OUT")
    screen_faded=faded==true
    local gameplay=native("CAM::IS_GAMEPLAY_CAM_RENDERING")
    -- Fail open on an unavailable native; debounce camera transitions.
    local hide=faded==true or gameplay==false
    if hide then camera_count=math.min(2,camera_count+1)
    else camera_count=0 end
    hidden_camera=camera_count>=2
    return hidden_camera
end
local function clock_paused(now)
    if not cfg.autoHidePause or type(vh.game_time)~="function" then return false end
    local ok,t=pcall(vh.game_time)
    if not ok or not number(t) then game_clock,game_changed=nil,nil; return false end
    if t~=game_clock or not game_changed then game_clock,game_changed=t,now end
    return now-game_changed>=350
end
if cfg.autoHideViceMenu and type(vh.on)=="function" then
    pcall(vh.on,"menu_opened",function() menu_open=true; appearance_hidden(); reset_heartbeat() end)
    pcall(vh.on,"menu_closed",function() menu_open=false end)
end
vh.hotkey("F12", function()
    if not cfg.diagnosticFullTable then start_quick(); return end
    if type(vh.mem_read)~="function" or type(vh.game_base)~="function" then
        vh.notify("GTA VI Better Vitals diagnostic indisponible : API memoire absente")
    elseif ui.diagnosticOnly then
        vh.notify("GTA VI Better Vitals diagnostic deja en cours")
    else
        local resume,oldFailure=ui.enabled,ui.failure
        ui_reset()
        ui.enabled=true; ui.diagnosticOnly=true; ui.resumeGuard=resume; ui.resumeFailure=oldFailure
        ui.interval=250; ui.snapshotPending=true
        vh.notify("GTA VI Better Vitals diagnostic : garder cet ecran jusqu a confirmation")
    end
end)
vh.hotkey("F11", function()
    ui.enabled=not ui.enabled and type(vh.mem_read)=="function" and type(vh.game_base)=="function"
    ui_reset()
    vh.notify(ui.enabled and "GTA VI Better Vitals: detection menus activee" or "GTA VI Better Vitals: detection menus avancee arretee")
end)
vh.hotkey("PAGEUP", function()
    active = not active
    if not active then appearance_hidden() end
    reset_heartbeat()
    status, last_ped = nil, nil
    peaks={}
    last_read, last_report = -1000, -10000
    reset_visual()
    game_clock, game_changed = nil, nil
    camera_count, hidden_camera, screen_faded = 0, false, false
    vh.notify(active and "GTA VI Better Vitals active" or "GTA VI Better Vitals masque")
end)
vh.hotkey("PAGEDOWN", function()
    if not active or menu_open or hidden_camera or ui.hidden or not status or not status.focusKey or not number(status.focus) or status.focus <= 0 then
        vh.notify("GTA VI Better Vitals: focus indisponible")
        return
    end
    -- User explicitly confirms the native gauge is full before pressing this key.
    vh.store.set(status.focusKey, status.focus)
    status.focusMax = status.focus
    peaks={}
    for _,kind in ipairs({"health","stamina"}) do
        local key,maximum=status[kind.."Key"],status[kind.."Max"]
        if key and number(maximum) and maximum>0 then
            baselines[key]=maximum
            vh.store.set(key,maximum)
        end
    end
    last_read=-1000
    bonusAlerts={}
    iconAlerts={}
    vh.log(report(status) .. " [calibration utilisateur]")
    vh.notify("GTA VI Better Vitals: focus calibre a " .. fmt(status.focusMax))
end)
vh.on_frame(function()
    if quick.worker then run_quick(vh.ticks()) end
    if not active then
        if ui.diagnosticOnly then ui_hidden(vh.ticks()) end
        appearance_hidden()
        reset_heartbeat(); return
    end
    local now=vh.ticks()
    local dt=last_frame and math.max(0,math.min(100,now-last_frame)) or 0
    last_frame=now
    local paused=clock_paused(now)
    local gameUI=ui_hidden(now)
    local wheel=ui.enabled and ui.wheel
    -- Quick-select may slow/stop game time or change the camera. Its
    -- verified component overrides those two fallbacks, not a black fade.
    local effectivePause=paused and not wheel
    if now-last_read>=50 then
        last_read=now
        camera_hidden()
        if not menu_open and not effectivePause and not (hidden_camera and (not wheel or screen_faded)) and not gameUI then
            local old_ped=last_ped
            status=sample(now)
            if old_ped~=last_ped then reset_visual(); reset_heartbeat() end
            if status and now-last_report>=5000 then
                last_report=now
                vh.log(report(status))
            end
        else status=nil end
    end
    if menu_open or effectivePause or (hidden_camera and (not wheel or screen_faded)) or gameUI or not status then
        appearance_hidden()
        reset_visual()
        reset_heartbeat()
        return
    end
    appearance_show(now)
    local values=status.values
    local healthRatio=fraction(status.health,status.healthBase)
    update_heartbeat(healthRatio,now)
    -- Subtle one-pixel safety margin at either edge of the radar.
    local x,y,w,h=cfg.x,cfg.y,cfg.width,cfg.height
    if textured then image("panel",x,y,w,h)
    else
        rounded(x,y,w,h,4,0x526A5E45)
        rect(x+4,y,w-8,1,0xA6B7AA66)
        rect(x+4,y+h-1,w-8,1,0xA6B7AA55)
    end
    -- Each independent rounded track touches the next at its widest
    -- point; integer boundaries avoid a subpixel gap or overlap.
    local innerX,innerW=x+1,w-2
    -- 40 / 30 / 30, equal integer widths for the two secondary gauges.
    local secondary=math.floor(innerW*0.30+0.5)
    local edges={innerX,innerX+innerW-2*secondary,innerX+innerW-secondary,innerX+innerW}
    for i=1,3 do
        local left,right=edges[i],edges[i+1]
        local value=values[i]
        local split=status.splits[i]
        local visual,ghost=animate(i,value,split,dt,now)
        bar(left,right-left,i==1 and healthRatio or value,visual,i,now,split,ghost)
    end
end)
if type(vh.on_unload)=="function" then pcall(vh.on_unload,reset_heartbeat) end
if not audio_supported() then vh.log("GTA VI Better Vitals audio: API indisponible; alerte visuelle seule") end
vh.log("GTA VI Better Vitals 1.2 - Stable charge et actif (detection menus ciblee; F11 active/desactive; F12 diagnostic rapide; roue autorisee; inspection continue; fondu HUD 160 ms); PAGEUP active/masque; PAGEDOWN calibre jauges normales (focus plein, sans boost).")
