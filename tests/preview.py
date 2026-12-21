"""Offline composition of actual PNGs at the HUD's reference coordinates.
Background is illustrative; no text is drawn in the HUD.
"""
from pathlib import Path
from PIL import Image,ImageDraw,ImageFont
import random, math
root=Path(__file__).resolve().parents[1]
art=root/'scripts/vicehud'
fontpath='/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf'
def render(values,base,pulse=None,splits=(1,1,1),ghosts=(None,None,None),flashes=(0,0,0),events=(None,None,None)):
    # A varied backdrop demonstrates transparency rather than faking a game screenshot.
    random.seed(40)
    bg=Image.new('RGBA',(301,21))
    for y in range(21):
        for x in range(301):
            d=4*math.sin(x/12+y/5)+3*math.sin(x/4)+random.uniform(-3,3)
            bg.putpixel((x,y),tuple(max(0,min(255,round(c+d))) for c in base)+(255,))
    hud=bg.resize((1204,84),Image.Resampling.BICUBIC)
    def put(n,x,y,w,h,opacity=1):
        if w<=0 or h<=0:return
        a=Image.open(art/(n+'.png')).resize((max(1,round((x+w)*4)-round(x*4)),max(1,round((y+h)*4)-round(y*4))),Image.Resampling.LANCZOS)
        if opacity!=1: a.putalpha(a.getchannel("A").point(lambda x: round(x*opacity)))
        hud.alpha_composite(a,(round(x*4),round(y*4)))
    def capped(body,cap,x,y,w,h,r=2,opacity=1):
        e=min(w,r)
        put(body,x,y,w-e,h,opacity)
        put(cap,x+w-e,y,e,h,opacity)
    put('panel',1,0,299,21)
    for i,(name,v) in enumerate(zip(['health','stamina','focus'],values)):
        edges=[2,121,210,299]; left=edges[i]; w=edges[i+1]-left
        tx=left; tw=w
        put('track',tx,1.5,tw,18)
        f=tw*v
        trailing=ghosts[i] is not None and (ghosts[i]-v)*tw>0.35
        if trailing:
            if v>0: capped("loss_join","loss",tx+f,2,tw*(ghosts[i]-v),17)
            else: put("loss_full",tx,2,tw*ghosts[i],17)
        if v>splits[i]:
            normal=tw*splits[i]
            put(name+'_join',tx,2,normal,17)
            if trailing: put(name+'_bonus_join',tx+normal,2,f-normal,17)
            else: capped(name+'_bonus_join',name+'_bonus',tx+normal,2,f-normal,17)
            if flashes[i]>.005:
                if trailing: put('boost_flash_join',tx+normal,2,f-normal,17,flashes[i])
                else: capped('boost_flash_join','boost_flash',tx+normal,2,f-normal,17,opacity=flashes[i])
        else:
            put(name+('_join' if trailing else '_fill'),tx,2,f,17)
        if i==0 and pulse is not None: put('critical_join' if trailing else 'critical_fill',tx,2,f,17,pulse)
        if splits[i]<.999:
            put('notch',max(tx,min(tx+tw-1.25,tx+tw*splits[i]-.625)),2,1.25,17)
        put(name+'_icon',left+w/2-9.5,1,19,19)
        if i==0 and pulse is not None: put('critical_icon',left+w/2-9.5,1,19,19,pulse)
        elif events[i]:
            kind,alpha=events[i]
            put(name+'_'+kind+'_icon',left+w/2-9.5,1,19,19,alpha)
    return hud
# Illustrative display states, not a reconstruction of any game menu.
font=ImageFont.truetype('/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf',20)
bold=ImageFont.truetype(fontpath,22)
def draw():
    out=Image.new("RGB",(1244,280),"#171c23")
    d=ImageDraw.Draw(out)
    d.text((20,12),"Jeu — ViceHUD visible (design 0.6.24 inchangé)",font=bold,fill="#e1e9e5")
    out.paste(render([.85,1,.75],(49,62,54),splits=(1,.72,1)),(20,45))
    d.text((20,148),"Menu détecté — affichage et alerte sonore désactivés",font=bold,fill="#e1e9e5")
    d.rectangle((20,180,1223,263),fill="#30343e")
    return out
draw().save(root.parent/'ViceHUD-0.6.28-preview.png')
