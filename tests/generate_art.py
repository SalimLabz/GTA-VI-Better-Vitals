"""Generate original anti-aliased HUD textures; no game artwork used."""
from pathlib import Path
from PIL import Image, ImageDraw
import math
OUT=Path(__file__).resolve().parents[1]/"scripts/bettervitals"
OUT.mkdir(exist_ok=True)
S=8
def rgba(s):
    return tuple(bytes.fromhex(s))
def size(w,h): return round(w*S),round(h*S)
def box(b): return tuple(round(v*S) for v in b)
def points(p): return [(round(x*S),round(y*S)) for x,y in p]
def blank(w,h): return Image.new("RGBA",size(w,h))
def save(im,name):
    im.resize((im.width//2,im.height//2),Image.Resampling.LANCZOS).save(OUT/(name+".png"))
def gradient(w,h,top,bottom,r):
    a=blank(w,h); d=ImageDraw.Draw(a); top=rgba(top); bottom=rgba(bottom)
    for y in range(a.height):
        t=y/max(1,a.height-1)
        c=tuple(round(x*(1-t)+z*t) for x,z in zip(top,bottom))
        d.line((0,y,a.width-1,y),fill=c)
    mask=Image.new("L",a.size)
    ImageDraw.Draw(mask).rounded_rectangle((0,0,a.width-1,a.height-1),radius=round(r*S),fill=255)
    from PIL import ImageChops
    a.putalpha(ImageChops.multiply(a.getchannel("A"),mask))
    return a
def bezier(start,*curves):
    result=[start]
    for b,c,d in curves:
        a=result[-1]
        for j in range(1,21):
            t=j/20; u=1-t
            result.append(tuple(u**3*a[k]+3*u*u*t*b[k]+3*u*t*t*c[k]+t**3*d[k] for k in (0,1)))
    return result
def stroke(d,pts,fill,width):
    d.line(points(pts),fill=fill,width=round(width*S),joint="curve")
    for x,y in (pts[0],pts[-1]):
        r=width/2
        d.ellipse(box((x-r,y-r,x+r,y+r)),fill=fill)
# Transparent, single-layer radar-compatible frame: no opaque plate
# under the translucent interior, so background actually shows through.
from PIL import ImageChops, ImageFilter
def glass_frame(w,h,r,border,top,bottom):
    outer=gradient(w,h,border,border,r)
    mask=Image.new("L",outer.size)
    ImageDraw.Draw(mask).rounded_rectangle(box((1,1,w-1,h-1)),radius=round((r-1)*S),fill=255)
    outer.putalpha(ImageChops.multiply(outer.getchannel("A"),ImageChops.invert(mask)))
    interior=gradient(w-2,h-2,top,bottom,r-1)
    outer.alpha_composite(interior,(S,S))
    return outer
panel=glass_frame(299,21,4.5,"A6B7AA66","3D554B45","243D3445")
save(panel,"panel")
# Empty gauge is a soft smoked translucent track, without black inner bevel.
track=glass_frame(99,18,4,"BDD0BE29","9DAFA032","718E8032")
save(track,"track")
# Fill textures use a single image per gauge. No sliced cap joins.
colors=[
 ("health","F7A9CBA8","DF83ABA8","FFE4F0FF"),
 ("stamina","A3F0DEA8","5ED4BFA8","E0FFF7FF"),
 ("focus","C8B6FCA8","A188EBA8","F1EAFFFF"),
]
for name,top,bottom,icon in colors:
    fill=gradient(119 if name=="health" else 89,17,top,bottom,4)
    save(fill,name+"_fill")
    # Complementary ends: flat at the seam, rounded outside.
    w=119 if name=="health" else 89
    bonus_colors={"health":("CD599AA8","A63B76A8"),"stamina":("31BEB0A8","208B80A8"),"focus":("9C68ECA8","7540C2A8")}
    def joined(top,bottom,flat_left):
        a=gradient(w,17,top,bottom,0)
        mask=Image.new("L",a.size)
        md=ImageDraw.Draw(mask)
        md.rounded_rectangle((0,0,a.width-1,a.height-1),radius=4*S,fill=255)
        if flat_left: md.rectangle((0,0,4*S,a.height-1),fill=255)
        else: md.rectangle((a.width-4*S,0,a.width-1,a.height-1),fill=255)
        a.putalpha(ImageChops.multiply(a.getchannel("A"),mask))
        return a
    save(joined(top,bottom,False),name+"_join")
    # Right cap is drawn at a constant 2 px width, not stretched to the
    # whole bonus. The left edge is perfectly flat and the right corners
    # follow a quarter circle with a 2 px radius.
    def right_cap(top,bottom):
        a=gradient(2,17,top,bottom,0)
        mask=Image.new("L",a.size)
        md=ImageDraw.Draw(mask)
        r=a.width
        for y in range(a.height):
            dy=max(0,r-(y+.5),r-(a.height-y-.5))
            edge=math.sqrt(max(0,r*r-dy*dy))
            md.line((0,y,min(r-1,max(0,math.ceil(edge)-1)),y),fill=255)
        a.putalpha(ImageChops.multiply(a.getchannel("A"),mask))
        return a
    save(right_cap(*bonus_colors[name]),name+"_bonus")
    save(gradient(8,17,*bonus_colors[name],0),name+"_bonus_join")
    if name=="health":
        save(joined("FF5064FF","C92039FF",False),"critical_join")
    # Floating pictograms, not dark individual tiles. Keep transparent
    # pixels around the actual glyph and a small soft shadow for contrast.
    badge=blank(20,20)
    d=ImageDraw.Draw(badge)
    col=rgba(icon)
    if name=="health":
        path=bezier((10,5.7),((7.3,1.9),(3.1,4.0),(3.2,7.7)),
            ((3.1,11.0),(6.1,13.3),(10,16.0)),
            ((13.9,13.3),(16.9,11.0),(16.8,7.7)),
            ((16.9,4.0),(12.7,1.9),(10,5.7)))
        d.polygon(points(path),fill=col)
    elif name=="stamina":
        # Clean geometric lightning silhouette, gently rounded vertices.
        p=[(11.9,2.4),(4.9,11.1),(9.3,11.1),(8.2,17.6),(15.3,8.4),(10.9,8.4)]
        d.polygon(points(p),fill=col)
        d.line(points(p+[p[0]]),fill=col,width=round(.55*S),joint="curve")
    else:
        path=bezier((2.8,10),((6.3,4.0),(13.7,4.0),(17.2,10)),
            ((13.7,16.0),(6.3,16.0),(2.8,10)))
        stroke(d,path,col,1.5)
        d.ellipse(box((7.4,7.4,12.6,12.6)),fill=col)
        d.ellipse(box((9.4,8.2,10.6,9.4)),fill=(48,68,58,220))
    shadow=blank(20,20)
    shade=Image.new("RGBA",badge.size,(31,48,42,0))
    edge=badge.getchannel("A").filter(ImageFilter.MaxFilter(2*round(0.52*S)+1))
    shade.putalpha(edge.point(lambda a: round(a*0.87)))
    shadow.alpha_composite(shade)
    shadow.alpha_composite(badge)
    save(shadow,name+"_icon")
    # Overlay only the original pictogram foreground; leave the outline
    # and eye pupil untouched, preserving the existing shape and contrast.
    gain={"health":"FF91BCFF","stamina":"63F6D6FF","focus":"B29AFFFF"}[name]
    for suffix,tint in [("loss","FF566AFF"),("gain",gain)]:
        layer=blank(20,20)
        layer.putdata([rgba(tint) if px==col else (0,0,0,0) for px in badge.getdata()])
        save(layer,name+"_"+suffix+"_icon")
# Red fill matches the pink fill silhouette exactly. Its alpha is
# animated by the same phase as the red heart, never the track.
save(gradient(119,17,"FF5064FF","C92039FF",4),"critical_fill")
# Full-heart overlay, same geometry and outline as the normal icon.
# Use the same heart geometry without the dark badge.
heart=blank(20,20); d=ImageDraw.Draw(heart)
p=bezier((10,5.7),((7.3,1.9),(3.1,4.0),(3.2,7.7)),
    ((3.1,11.0),(6.1,13.3),(10,16.0)),
    ((13.9,13.3),(16.9,11.0),(16.8,7.7)),
    ((16.9,4.0),(12.7,1.9),(10,5.7)))
d.polygon(points(p),fill=(255,76,94,255))
outline=blank(20,20)
edge=Image.new("RGBA",heart.size,(69,29,39,0))
edge.putalpha(heart.getchannel("A").filter(ImageFilter.MaxFilter(2*round(0.52*S)+1)).point(lambda a: round(a*0.87)))
outline.alpha_composite(edge)
outline.alpha_composite(heart)
save(outline,"critical_icon")
# Soft, light depleted strip with a flat join. Transparent centre notch.
save(right_cap("F7FFF0D0","E6F3E4C0"),"boost_flash")
save(gradient(8,17,"F7FFF0D0","E6F3E4C0",0),"boost_flash_join")
save(right_cap("FFE9D5A8","CAAFA5A0"),"loss")
save(gradient(8,17,"FFE9D5A8","CAAFA5A0",0),"loss_join")
save(gradient(119,17,"FFE9D5A8","CAAFA5A0",3),"loss_full")
notch=blank(1.25,17)
d=ImageDraw.Draw(notch)
# Matte, low-contrast ticks: just 1.25 px wide by 2.1 px deep.
for y0,y1 in [(0,2.1),(14.9,17)]:
    d.rounded_rectangle(box((0,y0,1.25,y1)),radius=round(.3*S),fill=(43,55,50,115))
    d.rounded_rectangle(box((.40,y0+.15,1.1,y1-.15)),radius=round(.25*S),fill=(209,220,210,120))
save(notch,"notch")
print("Generated",len(list(OUT.glob("*.png"))),"original RGBA textures")
