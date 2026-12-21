"""Simulated layout preview using the actual mod textures, not gameplay."""
from PIL import Image,ImageDraw,ImageFont
from pathlib import Path
p=Path(__file__).resolve().parent.parent
a=p/'payload'/'BetterVitals'
S=3
canvas=Image.new('RGBA',(1000,505),(19,25,33,255));d=ImageDraw.Draw(canvas)
font=ImageFont.truetype('/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf',14)
big=ImageFont.truetype('/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf',21)
d.text((24,16),'Better Vitals — Armor & adrenaline',font=big,fill=(234,240,247))
def row(y,title,progress,fl,arm):
 d.text((24,y),title,font=font,fill=(183,197,214))
 ox=43;oy=y+24
 def put(n,x,y,w,h,alpha=1):
  if w<=0:return
  im=Image.open(a/(n+'.png')).convert('RGBA').resize((max(1,round(w*S)),max(1,round(h*S))),Image.Resampling.LANCZOS)
  if alpha!=1:im.putalpha(im.getchannel('A').point(lambda k:round(k*alpha)))
  canvas.alpha_composite(im,(ox+round(x*S),oy+round(y*S)))
 put('base',0,0,299,21)
 for name,x,w,v in [('health',1,119,1),('stamina',120,89,.85),('focus',209,89,.7)]:
  fw=w*v;gw=fw*progress
  if progress==0:put(name+'_fill',x,2,fw,17,fl)
  elif progress==1:put('gold_'+name+'_fill',x,2,fw,17,fl)
  else:
   put('gold_'+name+'_join',x,2,gw,17,fl)
   rem=fw-gw;r=min(rem,2)
   put(name+'_sweep_body',x+gw,2,rem-r,17,fl)
   put(name+'_sweep_right',x+fw-r,2,r,17,fl)
  put(('gold_' if progress>=.5 else '')+name+'_icon',x+w*.5-9.5,1,19,19,fl)
 if arm:
  put('armor_track',1.5,22,118,6);w=116*.63
  put('armor_left',2.5,23,2,4);put('armor_body',4.5,23,w-4,4);put('armor_right',2.5+w-2,23,2,4)
row(58,'Normal • 63% armor',0,1,True)
row(173,'Adrenaline • 130 ms into the 260 ms sweep',.5,1,True)
row(288,'Adrenaline • gold theme / pulse trough',1,.55,True)
row(403,'Effect expired • normal palette',0,1,False)
canvas.convert('RGB').save(p/'Armor-Preview.png')
