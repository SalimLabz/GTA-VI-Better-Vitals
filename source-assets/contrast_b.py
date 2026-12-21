"""Apply the approved option B once to original alpha.6 normal palette assets."""
from PIL import Image
from pathlib import Path
p=Path(__file__).resolve().parent.parent/'payload'/'BetterVitals'
for gauge in ('health','stamina','focus'):
 for suffix in ('fill','join','bonus','bonus_join','sweep_body','sweep_right'):
  f=p/f'{gauge}_{suffix}.png'
  im=Image.open(f).convert('RGBA')
  def transform(r,g,b,a):
   l=.2126*r+.7152*g+.0722*b
   return tuple(max(0,min(255,round(l+(v-l)*1.15))) for v in (r,g,b))+(min(255,round(a*1.22)),)
  im.putdata([transform(*px) for px in im.getdata()])
  im.save(f)
