//! CPU composition of mod-owned art. No game calls, capture or hooks.
pub const X:f32=34.;pub const Y:f32=1050.;
pub const W:u32=900;pub const H:u32=90;const SCALE:f32=3.;
pub const COUNT:usize=94;
#[derive(Clone,Copy,Debug,PartialEq)]
pub struct Cmd{pub tile:usize,pub src:Option<[f32;4]>,pub dst:[f32;4],pub alpha:f32}
pub struct Tile{w:usize,h:usize,bgra:Vec<u8>}
pub fn parse(data:&[u8])->Option<Vec<Tile>>{
 if data.len()>32*1024*1024||data.get(..8)?!=b"BVART003"{return None}
 let mut off=8usize;let mut get=|n:usize|{let a=data.get(off..off.checked_add(n)?)?;off+=n;Some(a)};
 let count=u32::from_le_bytes(get(4)?.try_into().ok()?)as usize;
 if count!=COUNT{return None}
 let mut out=Vec::with_capacity(COUNT);
 for _ in 0..count{
  let w=u32::from_le_bytes(get(4)?.try_into().ok()?)as usize;
  let h=u32::from_le_bytes(get(4)?.try_into().ok()?)as usize;
  if w==0||h==0||w>4096||h>1024{return None}
  let bgra=get(w.checked_mul(h)?.checked_mul(4)?)?.to_vec();
  out.push(Tile{w,h,bgra});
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
 #[test]fn alpha_and_channels(){let t=Tile{w:1,h:1,bgra:vec![10,20,200,128]};let mut buf=Vec::new();compose(&[t],&[Cmd{tile:0,src:None,dst:[X,Y,1.,1.],alpha:1.}],&mut buf);assert!((buf[0]as i32-200).abs()<=1);assert!((buf[1]as i32-20).abs()<=1);assert!((buf[2]as i32-10).abs()<=1);assert_eq!(buf[3],128);assert_eq!(buf[12..16],[0,0,0,0]);}
 #[test]fn validates_pack(){assert!(parse(b"bad").is_none());let mut d=b"BVART003".to_vec();d.extend((COUNT as u32).to_le_bytes());for _ in 0..COUNT{d.extend(1u32.to_le_bytes());d.extend(1u32.to_le_bytes());d.extend([0;4]);}assert_eq!(parse(&d).unwrap().len(),COUNT);d.pop();assert!(parse(&d).is_none());}
 #[test]fn ui_freshness(){assert!(allow_draw(true,Some(false),100));assert!(!allow_draw(true,Some(true),1));assert!(!allow_draw(true,None,251));assert!(!allow_draw(false,Some(false),0));}
}
