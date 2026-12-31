//! CPU composition of mod-owned art. No game calls, capture or hooks.
pub const X:f32=34.;pub const Y:f32=1050.;
pub const W:u32=900;pub const H:u32=90;const SCALE:f32=3.;
pub const COUNT:usize=94;
#[derive(Clone,Copy,Debug,PartialEq)]
pub struct Cmd{pub tile:usize,pub src:Option<[f32;4]>,pub dst:[f32;4],pub alpha:f32}
pub struct Tile{w:usize,h:usize,bgra:Vec<u8>,smooth:Option<Vec<u8>>}
// Icon-only filtering. The HUD displays these tiles at 19 reference pixels.
// Filter in premultiplied BGRA, not straight alpha, to avoid dark/color fringes.
fn icon_tile(i:usize)->bool{
 matches!(i,2|10|15|16|17|22|23|24|29|30|33|38|39|44|45|50|61|62|63)
}
fn kernel(n:usize)->Vec<f32>{
 let sigma=(n as f32/19.*0.30).clamp(0.5,2.1);
 let r=(sigma*2.5).ceil()as i32;
 let mut k:Vec<f32>=(-r..=r).map(|i|(-0.5*(i as f32/sigma).powi(2)).exp()).collect();
 let total=k.iter().sum::<f32>();for v in &mut k{*v/=total;}k
}
fn filter_icon(bgra:&[u8],w:usize,h:usize)->Vec<u8>{
 let kx=kernel(w);let ky=kernel(h);
 let rx=(kx.len()/2)as isize;let ry=(ky.len()/2)as isize;
 let mut tmp=vec![0f32;bgra.len()];
 for y in 0..h{for x in 0..w{
  let d=(y*w+x)*4;
  for (j,&weight) in kx.iter().enumerate(){
   let sx=x as isize+j as isize-rx;
   if sx<0||sx>=w as isize{continue}
   let p=(y*w+sx as usize)*4;
   let a=bgra[p+3]as f32;let f=a/255.;
   for c in 0..3{tmp[d+c]+=bgra[p+c]as f32*f*weight}
   tmp[d+3]+=a*weight;
  }
 }}
 let mut out=vec![0u8;bgra.len()];
 for y in 0..h{for x in 0..w{
  let d=(y*w+x)*4;let mut sum=[0f32;4];
  for (j,&weight) in ky.iter().enumerate(){
   let sy=y as isize+j as isize-ry;
   if sy<0||sy>=h as isize{continue}
   let p=(sy as usize*w+x)*4;
   for c in 0..4{sum[c]+=tmp[p+c]*weight}
  }
  for c in 0..4{out[d+c]=sum[c].round().clamp(0.,255.)as u8;}
 }}
 out
}
fn bilinear(p:&[u8],w:usize,h:usize,u:f32,v:f32)->[f32;4]{
 let x=u.clamp(0.,(w-1)as f32);let y=v.clamp(0.,(h-1)as f32);
 let x0=x.floor()as usize;let y0=y.floor()as usize;
 let x1=(x0+1).min(w-1);let y1=(y0+1).min(h-1);
 let fx=x-x0 as f32;let fy=y-y0 as f32;
 let mut q=[0f32;4];
 for (ix,iy,k) in [(x0,y0,(1.-fx)*(1.-fy)),(x1,y0,fx*(1.-fy)),(x0,y1,(1.-fx)*fy),(x1,y1,fx*fy)]{
  let i=(iy*w+ix)*4;for c in 0..4{q[c]+=p[i+c]as f32*k;}
 }
 q
}
pub fn parse(data:&[u8])->Option<Vec<Tile>>{
 if data.len()>32*1024*1024||data.get(..8)?!=b"BVART003"{return None}
 let mut off=8usize;let mut get=|n:usize|{let a=data.get(off..off.checked_add(n)?)?;off+=n;Some(a)};
 let count=u32::from_le_bytes(get(4)?.try_into().ok()?)as usize;
 if count!=COUNT{return None}
 let mut out=Vec::with_capacity(COUNT);
 for i in 0..count{
  let w=u32::from_le_bytes(get(4)?.try_into().ok()?)as usize;
  let h=u32::from_le_bytes(get(4)?.try_into().ok()?)as usize;
  if w==0||h==0||w>4096||h>1024{return None}
  let bgra=get(w.checked_mul(h)?.checked_mul(4)?)?.to_vec();
  let smooth=if icon_tile(i)&&w<=256&&h<=256{Some(filter_icon(&bgra,w,h))}else{None};
  out.push(Tile{w,h,bgra,smooth});
 }
 if off!=data.len(){return None}Some(out)
}
pub fn compose(tiles:&[Tile],commands:&[Cmd],buf:&mut Vec<u8>){
 buf.resize((W*H*4)as usize,0);buf.fill(0);
 for c in commands{
  let Some(t)=tiles.get(c.tile)else{continue};
  let [x,y,w,h]=c.dst;let [sx,sy,sw,sh]=c.src.unwrap_or([0.,0.,t.w as f32,t.h as f32]);
  if ![x,y,w,h,sx,sy,sw,sh,c.alpha].iter().all(|v|v.is_finite())||w<=0.||h<=0.||sw<=0.||sh<=0.||sx<0.||sy<0.||sx+sw>t.w as f32||sy+sh>t.h as f32{continue}
  let (l,r)=(((x-X)*SCALE).floor().max(0.)as usize,(((x+w-X)*SCALE).ceil()as usize).min(W as usize));
  let (top,bottom)=(((y-Y)*SCALE).floor().max(0.)as usize,(((y+h-Y)*SCALE).ceil()as usize).min(H as usize));
  if l>=r||top>=bottom{continue}
  for py in top..bottom{
   let dy=Y+(py as f32+0.5)/SCALE;
   let ty=((sy+((dy-y)/h).clamp(0.,0.999999)*sh).floor()as usize).min(t.h-1);
   let yc=(((y+h-Y)*SCALE).min(py as f32+1.)-((y-Y)*SCALE).max(py as f32)).clamp(0.,1.);
   for px in l..r{
    let dx=X+(px as f32+0.5)/SCALE;
    let tx=((sx+((dx-x)/w).clamp(0.,0.999999)*sw).floor()as usize).min(t.w-1);
    let xc=(((x+w-X)*SCALE).min(px as f32+1.)-((x-X)*SCALE).max(px as f32)).clamp(0.,1.);
    let si=(ty*t.w+tx)*4;let di=(py*W as usize+px)*4;
    if let Some(ref smooth)=t.smooth{
     let u=sx+((dx-x)/w).clamp(0.,1.)*sw-0.5;
     let v=sy+((dy-y)/h).clamp(0.,1.)*sh-0.5;
     let p=bilinear(smooth,t.w,t.h,u,v);let f=c.alpha.clamp(0.,1.)*xc*yc;
     let a=(p[3]*f).round()as u32;if a==0{continue}
     let inv=255-a;let prev=buf[di+3]as u32;
     for j in 0..3{let src=(p[2-j]*f).round()as u32;buf[di+j]=(src+(buf[di+j]as u32*inv+127)/255).min(255)as u8;}
     buf[di+3]=(a+(prev*inv+127)/255).min(255)as u8;
     continue
    }
    let a=(t.bgra[si+3]as f32*c.alpha.clamp(0.,1.)*xc*yc).round()as u32;
    if a==0{continue}
    let inv=255-a;let prev=buf[di+3]as u32;
    for j in 0..3{buf[di+j]=((t.bgra[si+2-j]as u32*a+buf[di+j]as u32*inv+127)/255).min(255)as u8;}
    buf[di+3]=(a+(prev*inv+127)/255).min(255)as u8;
   }
  }
 }
 for p in buf.chunks_exact_mut(4){let a=p[3]as u32;if a>0&&a<255{for c in &mut p[..3]{*c=((*c as u32*255+a/2)/a).min(255)as u8;}}}
}
pub fn allow_draw(visible:bool,covered:Option<bool>,age_ms:u64)->bool{visible&&covered!=Some(true)&&age_ms<=250}
#[cfg(test)]
mod tests{
 use super::*;
 #[test]fn alpha_and_channels(){let t=Tile{w:1,h:1,bgra:vec![10,20,200,128],smooth:None};let mut buf=Vec::new();compose(&[t],&[Cmd{tile:0,src:None,dst:[X,Y,1.,1.],alpha:1.}],&mut buf);assert!((buf[0]as i32-200).abs()<=1);assert!((buf[1]as i32-20).abs()<=1);assert!((buf[2]as i32-10).abs()<=1);assert_eq!(buf[3],128);assert_eq!(buf[12..16],[0,0,0,0]);}
 #[test]fn validates_pack(){assert!(parse(b"bad").is_none());let mut d=b"BVART003".to_vec();d.extend((COUNT as u32).to_le_bytes());for _ in 0..COUNT{d.extend(1u32.to_le_bytes());d.extend(1u32.to_le_bytes());d.extend([0;4]);}assert_eq!(parse(&d).unwrap().len(),COUNT);d.pop();assert!(parse(&d).is_none());}
 #[test]fn icon_filter_preserves_color_and_smooths_edges(){
  let mut bgra=vec![0;80*80*4];
  for y in 0..80{for x in 0..80{
   let i=(y*80+x)*4;
   if x<40{bgra[i..i+4].copy_from_slice(&[0,0,255,255]);}
   else{bgra[i..i+4].copy_from_slice(&[255,0,0,0]);}
  }}
  let p=filter_icon(&bgra,80,80);
  let edge=(40*80+40)*4;
  assert!(p[edge+3]>0&&p[edge+3]<255);
  assert_eq!(p[edge],0);assert_eq!(p[edge+2],p[edge+3]);
  let q=bilinear(&p,80,80,39.5,40.);
  assert!((q[3]-127.5).abs()<2.);assert_eq!(q[0],0.);assert_eq!(q[2],q[3]);
  let t=Tile{w:80,h:80,bgra,smooth:Some(p)};
  let mut buf=Vec::new();compose(&[t],&[Cmd{tile:0,src:None,dst:[X,Y,19.,19.],alpha:1.}],&mut buf);
  let mid=(28*W as usize+28)*4;
  assert!(buf[mid]>250);assert_eq!(buf[mid+2],0);assert!(buf[mid+3]>0&&buf[mid+3]<255);
 }
 #[test]fn icon_variants_only(){
  assert_eq!((0..COUNT).filter(|&i|icon_tile(i)).count(),19);
  assert!(icon_tile(61)&&icon_tile(62)&&icon_tile(63));
  assert!(!icon_tile(0)&&!icon_tile(18)&&!icon_tile(25)&&!icon_tile(74));
 }
 #[test]fn ui_freshness(){assert!(allow_draw(true,Some(false),100));assert!(!allow_draw(true,Some(true),1));assert!(!allow_draw(true,None,251));assert!(!allow_draw(false,Some(false),0));}
}
