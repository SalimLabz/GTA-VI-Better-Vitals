"""Render illustrative HUD animations from production textures and Rust state output.
Run: rustc --edition 2021 tools/preview_states.rs -o preview_states
     ./preview_states > states.csv
     python tools/generate-previews.py states.csv
Requires Pillow. No game assets or gameplay capture needed.
"""
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont
import csv, sys, itertools
ROOT = Path(__file__).resolve().parents[1]
ASSET = ROOT / 'payload' / 'BetterVitals'
OUT = ROOT / 'media' / 'v2'
OUT.mkdir(parents=True,exist_ok=True)
S=2
W,H=646,86
TEX={p.stem:Image.open(p).convert('RGBA') for p in ASSET.glob('*.png')}
BG=Image.new('RGBA',(W,H))
for y in range(H):
 for x in range(W):
  f=((x/W)*.3+(y/H)*.7)
  BG.putpixel((x,y),(int(16+6*f),int(18+7*f),int(29+8*f),255))
def frame(row):
 name=row[0]
 t,alpha,hp,ghost,av,ao,gold,sweep,flash,warning,*data=map(float,row[1:])
 im=BG.copy(); ox=24; oy=20; shift=3*ao
 def draw(n,x,y,w,h,a=1):
  if w<=0 or h<=0 or a<=.005:return
  a=min(a,1)
  tx=TEX[n].resize((max(1,round(w*S)),max(1,round(h*S))),Image.Resampling.LANCZOS)
  if a<1:tx.putalpha(tx.getchannel('A').point(lambda k:round(k*a)))
  im.alpha_composite(tx,(ox+round(x*S),oy+round(y*S)))
 def cap(body,end,x,y,w,h,a):
  r=min(w,2);draw(body,x,y,w-r,h,a);draw(end,x+w-r,y,r,h,a)
 fy=2-shift;iy=1-shift;af=alpha*flash
 draw('base',0,-shift,299,21,alpha)
 for i,(g,x,w) in enumerate([('health',1,119),('stamina',120,89),('focus',209,89)]):
  v,split,bonus,dr,icon=data[i*5:i*5+5];v=hp if i==0 else v
  trail=i==0 and (ghost-v)*w>.35
  prefix='gold_'+g if gold and sweep>=1 else g
  if trail:
   if v>0:cap('loss_join','loss',x+w*v,fy,w*(ghost-v),17,af)
   else:draw('loss_full',x,fy,w*ghost,17,af)
  if v>0:
   if gold and 0<sweep<1:
    wipe=v*sweep;b=min(v,split);gb=min(wipe,b)
    draw('gold_'+g+'_join',x,fy,w*gb,17,af)
    rest=w*(b-gb)
    if rest>0:
     if v>split or trail:draw(g+'_sweep_body',x+w*gb,fy,rest,17,af)
     else:cap(g+'_sweep_body',g+'_sweep_right',x+w*gb,fy,rest,17,af)
    if v>split:
     bx=x+w*split;bw=w*(v-split);gp=w*max(0,wipe-split)
     draw('gold_'+g+'_bonus_join',bx,fy,gp,17,af)
     if trail:draw(g+'_bonus_join',bx+gp,fy,bw-gp,17,af)
     else:cap(g+'_bonus_join',g+'_bonus',bx+gp,fy,bw-gp,17,af)
   elif v>split:
    draw(prefix+'_join',x,fy,w*split,17,af)
    if trail:draw(prefix+'_bonus_join',x+w*split,fy,w*(v-split),17,af)
    else:cap(prefix+'_bonus_join',prefix+'_bonus',x+w*split,fy,w*(v-split),17,af)
   else:draw(prefix+('_join' if trail else '_fill'),x,fy,w*v,17,af)
   if v>split:
    if trail:draw('boost_flash_join',x+w*split,fy,w*(v-split),17,af*bonus)
    else:cap('boost_flash_join','boost_flash',x+w*split,fy,w*(v-split),17,af*bonus)
  if i==0 and warning:draw('critical_join' if trail else 'critical_fill',x,fy,w*v,17,alpha*warning)
  if split<.999:draw('notch',max(x,min(x+w-1.25,x+w*split-.625)),fy,1.25,17,af)
  cx=x+w*.5-9.5; ip='gold_'+g if gold and sweep>=.5 else g
  draw(ip+'_icon',cx,iy,19,19,af)
  if i==0 and warning:draw('critical_icon',cx,iy,19,19,alpha*warning)
  elif dr:draw(g+'_loss_icon' if dr<0 else ip+'_gain_icon',cx,iy,19,19,(alpha if dr<0 else af)*icon)
 aa=alpha*ao
 if aa>.005:
  ah=3+shift;ay=22-shift
  draw('armor_track',1.5,ay,118,ah,aa);w=116*av;y=ay+ah/6;h=ah*2/3;x=2.5
  if w<=4:draw('armor_fill',x,y,w,h,aa)
  else:
   draw('armor_left',x,y,2,h,aa);draw('armor_body',x+2,y,w-4,h,aa);draw('armor_right',x+w-2,y,2,h,aa)
 return im.convert('RGB')
with open(sys.argv[1]) as f:
 for name,group in itertools.groupby(csv.reader(f),lambda r:r[0]):
  frames=[frame(row) for row in group]
  # Actual 60 ms samples; independently looping, hold final state briefly.
  sheet=Image.new('RGB',(W*4,H*4))
  for j, k in enumerate(range(0,len(frames),5)):
   if j>=16:break
   sheet.paste(frames[k],((j%4)*W,(j//4)*H))
  pal=sheet.quantize(colors=128,method=Image.Quantize.MEDIANCUT)
  indexed=[fr.quantize(palette=pal,dither=Image.Dither.NONE) for fr in frames]
  indexed[0].save(OUT/(name+'.gif'),save_all=True,append_images=indexed[1:],duration=[60]*(len(indexed)-1)+[700],loop=0,optimize=True,disposal=1)
  if name=='health-loss':
   frames[0].save(OUT/'normal.png')
# Original title banner (not a game logo or screenshot).
cover=Image.new('RGB',(960,248),(15,17,27))
d=ImageDraw.Draw(cover)
for x in range(960):
 for y in range(248):
  q=max(0,1-abs(x-165)/580)*max(0,1-y/265)
  r=max(0,1-abs(x-850)/530)*max(0,1-y/275)
  cover.putpixel((x,y),(int(15+37*q),int(17+26*r),int(27+23*q+31*r)))
font='/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf'
f=ImageFont.truetype(font,46);sm=ImageFont.truetype(font,18)
d.text((480,43),'GTA VI  /  BETTER VITALS',font=f,anchor='mm',fill=(249,240,246))
d.text((480,96),'2.0 STABLE  •  NATIVE RUST',font=sm,anchor='mm',fill=(111,224,208))
im=Image.open(OUT/'normal.png')
cover.paste(im,(157,140))
cover.save(OUT/'banner.png')
