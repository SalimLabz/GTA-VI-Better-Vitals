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
# Pulse uses the exact shipped loss/gain icon textures and the game's
# 550 ms oscillation / 88% peak opacity, with the original 750 ms timeout.
def events_for(kind,elapsed,indices=(0,1,2),release=0):
 alpha=.88*(.5+.5*math.cos(elapsed*2*math.pi/550))*min(1,max(0,(750-release)/250))
 return tuple((kind,alpha) if i in indices else None for i in range(3))
def gif(name,frames,ms=90):
 # Weight the small icon regions when building a common palette. This
 # preserves their saturated colors and makes GIF frame deltas compact.
 sample=Image.new('RGB',(800,len(frames)*232))
 for i,fr in enumerate(frames):
  sample.paste(fr,(0,i*232))
  for j,x in enumerate((177,438,661)):
   # Actual icon positions, including padding; enlarge with nearest neighbor.
   crop=fr.crop((x-25,65,x+25,117)).resize((200,90),Image.Resampling.NEAREST)
   sample.paste(crop,(j*200,i*232+142))
 pal=sample.quantize(colors=256,method=Image.Quantize.MEDIANCUT)
 fs=[fr.quantize(palette=pal,dither=Image.Dither.NONE) for fr in frames]
 fs[0].save(out/name,save_all=True,append_images=fs[1:],duration=ms,loop=0,optimize=True)
frames=[]
for i in range(44):
 t=i/43
 if t<.24: v=1-(t/.24)*.22;split=.78
 elif t<.55: v=.78-((t-.24)/.31)*.40;split=1
 elif t<.78: v=.38+(t-.55)/.23*.62;split=1
 else: v=1;split=1-(t-.78)/.22*.22
 loss=t<.55
 label='BONUS DRAIN' if t<.24 else ('NORMAL DRAIN' if t<.55 else ('NORMAL RECOVERY' if t<.78 else 'BONUS RECOVERY'))
 frames.append(layout(label,'Red icon on loss • teal icon on recovery',bar((.86,v,.9),splits=(1,split,1),events=events_for('loss' if loss else 'gain',(i if loss else i-24)*90,(1,)))))
gif('boost.gif',frames)
frames=[]
for i in range(48):
 if i<5: v=.84; ghost=None; pulse=None; events=(None,None,None)
 elif i<27:
  v=.13; ghost=max(.13,.84-(i-5)/10*.71);pulse=.5+.5*math.cos((i-5)*90*2*math.pi/1200);events=(None,None,None)
 else:
  v=.13+.71*min(1,(i-26)/15);ghost=None;pulse=None
  events=events_for('gain',(i-27)*90,(0,),max(0,(i-41)*90))
 label='CRITICAL HEALTH' if v<.2 else ('HEALTH RECOVERY' if i>=27 else 'HEALTH STATUS')
 frames.append(layout(label,'Health-only damage trail • red warning • rose recovery icon',bar((v,.9,.83),pulse=pulse,ghosts=(ghost,None,None),events=events)))
gif('critical.gif',frames)
# Separate full-width demo, keeping all three natural icon colors visible.
frames=[]
for i in range(64):
 if i<6:
  vals=(.95,.94,.92);ev=(None,None,None);label='VITALS'
 elif i<28:
  t=(i-6)/21;vals=(.95-.52*t,.94-.58*t,.92-.64*t)
  ev=events_for('loss',(i-6)*90);label='VITALS DECREASING'
 elif i<34:
  vals=(.43,.36,.28);ev=events_for('loss',(i-6)*90,release=(i-27)*90);label='VITALS DECREASING'
 elif i<56:
  t=(i-34)/21;vals=(.43+.52*t,.36+.58*t,.28+.64*t)
  ev=events_for('gain',(i-34)*90);label='VITALS RECOVERING'
 else:
  vals=(.95,.94,.92);ev=events_for('gain',(i-34)*90,release=(i-55)*90);label='VITALS RECOVERING'
 # Simulate the health-only delayed trail during loss, not on stamina/focus.
 ghost=min(.95,vals[0]+.12) if 6<=i<28 else None
 frames.append(layout(label,'Icons flash red on loss • rose, teal and lavender on recovery',bar(vals,events=ev,ghosts=(ghost,None,None))))
gif('icon-feedback.gif',frames)
frames=[]; full=bar((.8,.89,.76)); blank=Image.new('RGB',full.size,(55,72,65))
for i in range(30):
 t=max(0,min(1,(i-7)/15))
 alpha=0 if i<7 else 1-.82*(1-t)**2
 frames.append(layout('HUD RETURN','Illustration • slowed for clarity (160 ms in game)',Image.blend(blank,full,alpha)))
frames[0].save(out/'reappear.gif',save_all=True,append_images=frames[1:],duration=85,loop=0,optimize=True)
