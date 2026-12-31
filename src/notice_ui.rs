//! Shared notification timing and version validation. Presentation only.
use std::ffi::CString;
pub const W:f32=432.;pub const H:f32=108.;
pub const PX_W:u32=864;pub const PX_H:u32=216;
pub const DISPLAY_MS:u64=6500;
pub const TEXT_X:f32=87.;pub const TEXT_Y:f32=69.;
#[derive(Clone,Debug,PartialEq)]
pub struct Versions{pub old:CString,pub new:CString}
pub fn parse(input:&str,current:&str)->Option<Versions>{
 let mut i=input.split_whitespace();let old=i.next()?;let new=i.next()?;
 let parts=old.split('.').collect::<Vec<_>>();
 if old==new||new!=current||i.next().is_some()||!(2..=4).contains(&parts.len())||old.len()>20||parts.iter().any(|p|p.is_empty()||!p.bytes().all(|b|b.is_ascii_digit())){return None}
 Some(Versions{old:CString::new(format!("v{old}")).ok()?,new:CString::new(format!("v{new}")).ok()?})
}
pub fn opacity(dt:u64)->f32{
 if dt>=DISPLAY_MS{return 0.}
 let t=(dt as f32/320.).min(1.).min((DISPLAY_MS-dt)as f32/420.);
 t*t*(3.-2.*t)
}
pub fn slide(alpha:f32)->f32{20.*(1.-alpha.clamp(0.,1.))}
pub fn font_size(versions:&Versions)->f32{
 (17.*(29./(versions.old.as_bytes().len()+versions.new.as_bytes().len()+3)as f32).min(1.)).max(11.)
}
#[cfg(test)]mod tests{
 use super::*;
 #[test]fn validated_ascii_versions_and_graphical_arrow(){
  let v=parse("2.2.4 3.0.0\r\n","3.0.0").unwrap();
  assert_eq!(v.old.as_bytes(),b"v2.2.4");assert_eq!(v.new.as_bytes(),b"v3.0.0");
  assert!(parse("3.0.0 3.0.0","3.0.0").is_none());
  assert!(parse("2.2.? 3.0.0","3.0.0").is_none());
  assert!(parse("2.2.4 3.0.0 extra","3.0.0").is_none());
 }
 #[test]fn smooth_slide_and_fade(){
  assert_eq!(opacity(0),0.);assert_eq!(opacity(320),1.);assert_eq!(opacity(6080),1.);
  assert_eq!(opacity(DISPLAY_MS),0.);assert!(opacity(160)>0.&&opacity(160)<1.);
  assert_eq!(slide(0.),20.);assert_eq!(slide(1.),0.);
 }
}

/// Compose the same approved typeface into the card once per update, rather
/// than asking the renderer for a font it may scale or substitute.
pub fn compose_card(base:&[u8],versions:&Versions)->Option<Vec<u8>>{
 use crate::notice_glyphs as ng;
 if base.len()!=(PX_W*PX_H*4)as usize{return None}
 let mut out=base.to_vec();
 let scale=font_size(versions)/17.;
 let mut x=TEXT_X*2.;let y=TEXT_Y*2.;
 fn dot(out:&mut [u8],x:i32,y:i32,alpha:f32){
  if x<0||y<0||x>=PX_W as i32||y>=PX_H as i32{return}
  let i=((y as u32*PX_W+x as u32)*4)as usize;
  let a=alpha.clamp(0.,1.);let old=out[i+3]as f32/255.;let final_alpha=a+old*(1.-a);
  if final_alpha<=0.{return}
  for (j,&color) in [217.,184.,245.].iter().enumerate(){
   out[i+j]=((color*a+out[i+j]as f32*old*(1.-a))/final_alpha).round()as u8;
  }
  out[i+3]=(final_alpha*255.).round()as u8;
 }
 fn write(out:&mut[u8],s:&[u8],mut x:f32,y:f32,scale:f32)->Option<f32>{
  for c in s{
   let g=ng::get(*c)?;
   let w=(g.width as f32*scale).ceil()as usize;let h=(ng::H as f32*scale).ceil()as usize;
   for iy in 0..h{for ix in 0..w{
    let sx=((ix as f32+0.5)/scale).floor()as usize;
    let sy=((iy as f32+0.5)/scale).floor()as usize;
    if sx<g.width&&sy<ng::H{
     let a=g.alpha[sy*g.width+sx]as f32/255.;
     if a>0.{dot(out,x.round()as i32+ix as i32,y.round()as i32+iy as i32,a);}
    }
   }}
   x+=g.advance*scale;
  }
  Some(x)
 }
 x=write(&mut out,versions.old.as_bytes(),x,y,scale)?+20.;
 // Draw the same geometric arrow with antialiased line coverage.
 let cy=y+15.;let segs=[(x,cy,x+38.,cy),(x+26.,cy-10.,x+38.,cy),(x+38.,cy,x+26.,cy+10.)];
 for iy in (cy-13.).floor()as i32..=(cy+13.).ceil()as i32{
  for ix in (x-3.).floor()as i32..=(x+41.).ceil()as i32{
   let mut distance=f32::MAX;
   for (ax,ay,bx,by) in segs{
    let (vx,vy)=(bx-ax,by-ay);let (dx,dy)=(ix as f32+0.5-ax,iy as f32+0.5-ay);
    let t=((dx*vx+dy*vy)/(vx*vx+vy*vy)).clamp(0.,1.);
    distance=distance.min(((dx-t*vx).powi(2)+(dy-t*vy).powi(2)).sqrt());
   }
   dot(&mut out,ix,iy,(2.2-distance).clamp(0.,1.));
  }
 }
 write(&mut out,versions.new.as_bytes(),x+58.,y,scale)?;
 Some(out)
}
#[cfg(test)]mod card_tests{
 use super::*;
 #[test]fn branded_version_row_is_rasterized_without_changing_logo_title_or_check(){
  let base=vec![0u8;(PX_W*PX_H*4)as usize];let v=parse("2.2.4 3.0.1","3.0.1").unwrap();
  let card=compose_card(&base,&v).unwrap();
  assert_eq!(card.len(),base.len());
  assert!(card.iter().any(|b|*b!=0));
  let row=TEXT_Y as usize*2*PX_W as usize*4;
  assert_eq!(&card[..row],&base[..row]); // all approved static top artwork untouched
  assert_eq!(&card[(PX_H as usize-20)*PX_W as usize*4..],&base[(PX_H as usize-20)*PX_W as usize*4..]);
 }
}
