//! Pure policy for the 1.0.2.1 HUD state reader. No operating-system dependencies.
//! Slot and panel layout provenance: pdkomito/hud-manager-gta6 (MIT).
#[derive(Clone, Copy, Debug, Default, PartialEq, Eq)]
pub enum Slot { #[default] Unknown, Visible, Hidden, Fading }
impl Slot {
 pub fn decode(n:u32)->Option<Self>{Some(match n{0=>Self::Unknown,1|4|5=>Self::Visible,2=>Self::Hidden,8|10=>Self::Fading,_=>return None})}
}
#[derive(Clone, Copy, Debug, Default, PartialEq, Eq)]
pub struct HudState {
 pub radar:Slot, pub health:Slot, pub stamina:Slot, pub focus:Slot,
 pub oxygen:Slot, pub navigation:Slot, pub bonuses:[Option<bool>;3],
}
impl HudState{
 pub fn show(self,blocked:bool,wheel:bool)->bool{
  !blocked && self.navigation!=Slot::Visible && self.radar!=Slot::Unknown && (wheel || self.radar==Slot::Visible)
 }
}
pub fn bonus_flag(value:u8)->Option<bool>{match value{0=>Some(false),1=>Some(true),_=>None}}
// Only learn normal capacity when the game explicitly says no bonus is active.
// Unknown never invents a reserve. On starting with a boost already active,
// report the actual total but defer its partition until a baseline is known.
#[derive(Default)]
pub struct NativeBonus { normal:Option<f32>, observed_peak:Option<f32> }
impl NativeBonus {
 pub fn capacities(&mut self,flag:Option<bool>,value:Option<f32>,total:Option<f32>,rank_base:Option<f32>)->Option<(f32,f32)>{
  let valid=|v:&f32|v.is_finite()&&*v>0.&&*v<10000.;
  let total=total.filter(valid);
  let rank_base=rank_base.filter(valid);
  let value=value.filter(|v|v.is_finite()&&*v>=0.&&*v<10000.);
  match flag {
   Some(false)=>{
    let n=total.or(rank_base)?;
    self.normal=Some(n);self.observed_peak=None;Some((n,n))
   }
   Some(true)=>{
    let n=rank_base.or(self.normal);
    let peak=total.or_else(||{
     let p=self.observed_peak.unwrap_or(0.).max(n.unwrap_or(0.)).max(value.unwrap_or(0.));
     (p>0.).then_some(p)
    })?;
    self.observed_peak=Some(peak);
    Some((n.unwrap_or(peak).min(peak),peak))
   }
   None=>{
    // No remembered peak survives an unreadable flag as a visible bonus.
    self.observed_peak=None;let n=total.or(rank_base).or(self.normal)?;
    Some((n,n))
   }
  }
 }
}
#[cfg(test)]
mod tests{
 use super::*;
 #[test]fn slots(){for n in [1,4,5]{assert_eq!(Slot::decode(n),Some(Slot::Visible));}assert_eq!(Slot::decode(0),Some(Slot::Unknown));assert_eq!(Slot::decode(2),Some(Slot::Hidden));assert_eq!(Slot::decode(8),Some(Slot::Fading));assert_eq!(Slot::decode(10),Some(Slot::Fading));assert_eq!(Slot::decode(99),None);}
 #[test]fn invalid_flag_is_not_false(){assert_eq!(bonus_flag(0),Some(false));assert_eq!(bonus_flag(1),Some(true));assert_eq!(bonus_flag(2),None);}
 #[test]fn radar_and_wheel(){let mut s=HudState{radar:Slot::Visible,..Default::default()};assert!(s.show(false,false));assert!(!s.show(true,true));s.radar=Slot::Hidden;assert!(!s.show(false,false));assert!(s.show(false,true));s.navigation=Slot::Visible;assert!(!s.show(false,true));s.navigation=Slot::Unknown;s.radar=Slot::Unknown;assert!(!s.show(false,true));}
 #[test]fn no_phantom_health_bonus(){let mut b=NativeBonus::default();assert_eq!(b.capacities(Some(false),Some(50.),Some(50.),None),Some((50.,50.)));assert_eq!(b.capacities(Some(false),Some(100.),Some(100.),None),Some((100.,100.)));assert_eq!(b.capacities(Some(true),Some(120.),Some(150.),None),Some((100.,150.)));assert_eq!(b.capacities(Some(true),Some(75.),Some(150.),None),Some((100.,150.)));assert_eq!(b.capacities(Some(false),Some(100.),Some(100.),None),Some((100.,100.)));}
 #[test]fn focus_expiry_does_not_wait_15_seconds(){let mut b=NativeBonus::default();assert_eq!(b.capacities(Some(true),Some(20.),None,Some(10.)),Some((10.,20.)));assert_eq!(b.capacities(Some(true),Some(5.),None,Some(10.)),Some((10.,20.)));assert_eq!(b.capacities(Some(false),Some(5.),None,Some(10.)),Some((10.,10.)));}
 #[test]fn loaded_with_boost_no_invented_boundary(){let mut b=NativeBonus::default();assert_eq!(b.capacities(Some(true),Some(150.),Some(150.),None),Some((150.,150.)));assert_eq!(b.capacities(None,Some(140.),Some(150.),None),Some((150.,150.)));}
}
