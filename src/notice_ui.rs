//! Shared notification timing and version validation. Presentation only.
use std::ffi::CString;
pub const W:f32=432.;pub const H:f32=108.;
pub const PX_W:u32=1296;pub const PX_H:u32=324;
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
