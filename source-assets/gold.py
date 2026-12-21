"""Generate gold variants of the mod's own textures; no game assets."""
from PIL import Image
from pathlib import Path
p=Path(__file__).resolve().parent.parent/'payload'/'BetterVitals'
for gauge in ('health','stamina','focus'):
 for suffix in ('icon','fill','join','bonus','bonus_join','gain_icon'):
  im=Image.open(p/f'{gauge}_{suffix}.png').convert('RGBA')
  pixels=[]
  for r,g,b,a in im.getdata():
   # Preserve alpha and the dark icon stroke, recolor only the visible bright glyph.
   if suffix.endswith('icon'):
    v=max(r,g,b)
    if v>=65:
     t=v/255; c=(round(255*t),round(210*t),round(102*t))
    else: c=(r,g,b)
   else:
    # Preserve the subtle source gradient and darker bonus segment.
    v=max(r,g,b); t=v/255
    if suffix.startswith('bonus'): c=(round(235*t),round(171*t),round(46*t))
    else: c=(round(255*t),round(205*t),round(91*t))
   pixels.append((*c,a))
  im.putdata(pixels);im.save(p/f'gold_{gauge}_{suffix}.png')
