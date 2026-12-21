"""Build the outlined blue armor indicator at 4x design resolution."""
from pathlib import Path
from PIL import Image, ImageDraw
p=Path(__file__).resolve().parent.parent/'payload'/'BetterVitals'
# 118x6 design px, 1px high-contrast border, dark translucent interior.
track=Image.new('RGBA',(472,24));d=ImageDraw.Draw(track)
d.rounded_rectangle((0,0,471,23),radius=10,fill=(10,29,44,240),outline=(125,209,255,235),width=3)
track.save(p/'armor_track.png')
# Full body with fixed-radius ends, separate flat center and two end caps
# prevent the corners stretching or flattening during depletion.
fill=Image.new('RGBA',(464,16));d=ImageDraw.Draw(fill)
mask=Image.new('L',fill.size);ImageDraw.Draw(mask).rounded_rectangle((0,0,463,15),radius=7,fill=255)
for y in range(16):
 t=y/15
 c=(round(70-42*t),round(212-62*t),round(255-11*t),255)
 d.line((0,y,463,y),fill=c)
fill.putalpha(mask);fill.save(p/'armor_fill.png')
fill.crop((0,0,8,16)).save(p/'armor_left.png')
fill.crop((228,0,236,16)).save(p/'armor_body.png')
fill.crop((456,0,464,16)).save(p/'armor_right.png')
# For the transient gold sweep, crop the neutral fill's center/right
# so the remaining normal region meets the advancing edge with no seam.
for gauge in ('health','stamina','focus'):
 im=Image.open(p/f'{gauge}_fill.png').convert('RGBA');w,h=im.size
 im.crop((w//2-4,0,w//2+4,h)).save(p/f'{gauge}_sweep_body.png')
 im.crop((w-8,0,w,h)).save(p/f'{gauge}_sweep_right.png')
