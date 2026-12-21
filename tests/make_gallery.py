"""Generate original illustrative gallery assets from shipped HUD textures.
Requires Pillow; run from any directory. No game assets are generated.
"""
from pathlib import Path
from PIL import Image,ImageDraw,ImageFont
import math
root=Path(__file__).resolve().parents[1]
# Use the original texture compositor without running its standalone preview.
src=(root/'tests/preview.py').read_text().split('# Illustrative display states')[0]
exec(compile(src,str(root/'tests/preview.py'),'exec'),globals())
root=Path(__file__).resolve().parents[1]
out=root/'media'
out.mkdir(exist_ok=True)
font='/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf'
bold='/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf'
def f(n,heavy=False):return ImageFont.truetype(bold if heavy else font,n)
def canvas(w,h):
 im=Image.new('RGB',(w,h))
 pix=im.load()
 for y in range(h):
  for x in range(w):
   a=x/w;b=y/h
   pix[x,y]=(round(20+19*a+20*b),round(21+10*a+9*b),round(34+22*a-7*b))
 return im
def bar(vals,**kw):
 return render(vals,(55,72,65),**kw).convert('RGB').resize((752,52),Image.Resampling.LANCZOS)
def layout(label,sub,img):
 im=Image.new('RGB',(800,142),'#181827')
 d=ImageDraw.Draw(im);d.text((24,12),label,font=f(18,True),fill='#f0bad1')
 d.text((24,36),sub,font=f(12),fill='#bab9cd')
 im.paste(img,(24,65))
 return im
im=canvas(1000,330);d=ImageDraw.Draw(im)
# Original visual identity: an abstract sunset gradient and colored lines.
for i in range(52):
 x=730+i*2; color=(min(255,215+i//2),max(65,130-i),min(255,160+i))
 d.line((x,30,x+120,270),fill=color,width=2)
d.rectangle((0,0,9,330),fill='#eb8eb4')
d.text((48,35),'GTA VI',font=f(26,True),fill='#ed93b8')
d.text((46,70),'BETTER VITALS',font=f(64,True),fill='#faf0f7')
d.text((50,151),'HEALTH  /  STAMINA  /  FOCUS',font=f(20,True),fill='#92d7ca')
d.text((50,189),'STORY MODE     •     1.3 STABLE',font=f(15),fill='#ccc7e2')
im.paste(bar((1,1,1)),(50,240));im.save(out/'banner.png',optimize=True)
layout('YOUR VITALS, AT A GLANCE','Health  •  Stamina  •  Focus',bar((1,.78,.9))).save(out/'design.png',optimize=True)
frames=[]
for i in range(40):
 t=i/39
 if t<.24: v=1-(t/.24)*.22;split=.78
 elif t<.55: v=.78-((t-.24)/.31)*.40;split=1
 elif t<.78: v=.38+(t-.55)/.23*.62;split=1
 else: v=1;split=1-(t-.78)/.22*.22
 label='BONUS DRAIN' if t<.24 else ('NORMAL DRAIN' if t<.55 else ('NORMAL RECOVERY' if t<.78 else 'BONUS RECOVERY'))
 frames.append(layout(label,'Illustration • fixed width, discreet moving boundary',bar((.86,v,.9),splits=(1,split,1))))
frames[0].save(out/'boost.gif',save_all=True,append_images=frames[1:],duration=90,loop=0,optimize=True)
frames=[]
for i in range(36):
 t=i/35
 v=.84 if t<.16 else .13
 ghost=(.84-(t-.16)/.27*.71) if .16<=t<.43 else None
 pulse=.5+.5*math.cos(i*math.pi/6) if v<=.2 else None
 frames.append(layout('CRITICAL HEALTH' if v<.2 else 'HEALTH STATUS','Illustration • health-only damage trail and critical pulse',bar((v,.9,.83),pulse=pulse,ghosts=(ghost,None,None))))
frames[0].save(out/'critical.gif',save_all=True,append_images=frames[1:],duration=90,loop=0,optimize=True)
frames=[]; full=bar((.8,.89,.76)); blank=Image.new('RGB',full.size,(55,72,65))
for i in range(30):
 t=max(0,min(1,(i-7)/15))
 alpha=0 if i<7 else 1-.82*(1-t)**2
 frames.append(layout('HUD RETURN','Illustration • slowed for clarity (160 ms in game)',Image.blend(blank,full,alpha)))
frames[0].save(out/'reappear.gif',save_all=True,append_images=frames[1:],duration=85,loop=0,optimize=True)
