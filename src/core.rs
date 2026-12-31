//! Pure state machine. All times are monotonic milliseconds.
pub const BONUS_NOTCH_WIDTH:f32=2.;
/// No end-of-bar join on a full reserve, including the bonus pulse.
pub fn bonus_flat_end(fill:f32,trail:bool)->bool{trail||fill>=0.999}
/// Never clamp a bonus separator onto an outer border.
pub fn bonus_notch_x(x:f32,w:f32,split:f32)->Option<f32>{
 let pos=w*split;
 if pos.is_finite()&&pos>=3.&&w-pos>=3.{Some(x+pos-BONUS_NOTCH_WIDTH/2.)}else{None}
}
#[cfg(test)]
mod bonus_art_tests{
 use super::*;
 #[test] fn terminal_bonus_has_no_extra_cap(){
  assert!(bonus_flat_end(1.,false));assert!(bonus_flat_end(0.8,true));assert!(!bonus_flat_end(0.8,false));
 }
 #[test] fn notch_does_not_stack_on_outer_edge(){
  assert_eq!(bonus_notch_x(154.,89.,0.75),Some(219.75));
  assert_eq!(bonus_notch_x(154.,89.,1.),None);
  assert_eq!(bonus_notch_x(154.,89.,0.99),None);
  assert_eq!(bonus_notch_x(154.,89.,0.01),None);
  assert_eq!(bonus_notch_x(154.,89.,f32::NAN),None);
 }
}
#[derive(Clone,Copy,Debug,Default)]
pub struct Gauge {
    pub fill:f32, pub split:f32, pub known:bool, pub ratio:f32,
    base:f32, peak:f32, last:f32, last_at:u64, plateau:Option<u64>, refilling:bool,
    alert:Option<u64>, anchor:f32, direction:i8, icon_start:u64, icon_last:u64,
}
impl Gauge {
    pub fn update(&mut self, value:Option<f32>, max:Option<f32>, base:f32, now:u64) {
        let Some(v)=value.filter(|v|v.is_finite()&&*v>=0.) else {self.known=false;return};
        if !base.is_finite()||base<=0. {self.known=false;return}
        let initial=self.base!=base;
        if initial {*self=Self{base,peak:base,last:v,anchor:v,split:1.,..Self::default()};}
        let recovered=!self.known;
        self.known=true;
        let eps=(base*0.0001).max(0.001);
        let old_peak=self.peak;
        if let Some(m)=max.filter(|m|m.is_finite()&&*m>0.&&v<=*m+0.01) {
            // Health/stamina: the native limit remains authoritative during
            // depletion, recovery and bonus expiry. No remembered visual fill.
            self.peak=m;
            self.plateau=None;self.refilling=false;
        }else{
            // Focus: no verified maximum native. Retain the observed boost
            // peak when depleted; a lower current amount is NOT a lower cap.
            self.peak=self.peak.max(base).max(v);
            if recovered||now.saturating_sub(self.last_at)>1500||v>base+eps||v<self.last-eps {
                self.plateau=None;self.refilling=false;
            }else if v>self.last+eps && self.last<base-eps {
                self.refilling=true;self.plateau=None;
            }
            // Conservative inferred expiry: a completed upward refill that
            // remains at the regular maximum, never merely crossing it while
            // draining. This is not a verified native expiry signal.
            if self.peak>base+eps&&self.refilling&&(v-base).abs()<=eps {
                if now.saturating_sub(*self.plateau.get_or_insert(now))>=15_000 {
                    self.peak=base;self.plateau=None;self.refilling=false;
                }
            }else{self.plateau=None;}
        }
        let cap=self.peak.max(eps);
        self.fill=(v/cap).clamp(0.,1.);self.ratio=self.fill;
        self.split=(base/cap).clamp(0.,1.);
        if !initial&&!recovered&&self.peak>old_peak+eps&&self.split<1. {self.alert=Some(now);}
        if self.split>=1.||v<=base {self.alert=None;}
        if recovered{self.anchor=v;self.direction=0;}
        let delta=v-self.anchor;
        if delta.abs()>=(base*0.0015).max(0.0001) {
            let d=if delta<0. {-1}else{1};
            if self.direction!=d||now.saturating_sub(self.icon_last)>=750 {self.icon_start=now;}
            self.direction=d;self.icon_last=now;self.anchor=v;
        }
        self.last=v;self.last_at=now;
    }
    pub fn bonus(&self,now:u64)->f32 {self.alert.map(|t| pulse(now.saturating_sub(t),900)*0.88*((2700u64.saturating_sub(now.saturating_sub(t))) as f32/600.).min(1.)).unwrap_or(0.)}
    pub fn icon(&self,now:u64)->(i8,f32) {
        let r=750u64.saturating_sub(now.saturating_sub(self.icon_last));
        (self.direction,if !self.known||self.direction==0||r==0 {0.}else{pulse(now.saturating_sub(self.icon_start),550)*0.88*(r as f32/250.).min(1.)})
    }
    pub fn icon_for(&self,now:u64,_health:bool)->(i8,f32) {
        // Loss feedback applies to every depletion, independent of reserve.
        self.icon(now)
    }
}
/// Persistent attribute rank establishes progression; a stable larger native
/// maximum alone is insufficient to classify a bonus as a permanent upgrade.
pub fn observe_native_base(base:&mut f32, remembered:&mut Option<i32>,
                           cap:Option<f32>, rank:Option<i32>, blocked:bool)->bool {
    let Some(m)=cap.filter(|v|v.is_finite()&&*v>0.&&*v<10000.) else{return false};
    let rank=rank.filter(|r|(0..=100).contains(r));
    let before=(*base,*remembered);
    if !blocked {
        if *base<=0.||m<*base-0.01 { *base=m; }
        if let Some(r)=rank {
            // First rank observation anchors an existing baseline without
            // absorbing an already-active temporary bonus.
            if remembered.is_some_and(|old|old!=r) {*base=m;}
            *remembered=Some(r);
        }
    }
    before!=(*base,*remembered)
}
pub fn pulse(ms:u64,period:u64)->f32 {0.5+0.5*((ms%period)as f32*std::f32::consts::TAU/period as f32).cos()}
/// Presentation-only critically damped meter interpolation. Uses elapsed time,
/// not frame count, and carries velocity across consecutive native samples.
/// Raw charge, capacity, bonus boundary and icon direction are not altered.
#[derive(Default)]
pub struct MeterVisual { pub value:f32, velocity:f32, target:f32, split:f32, settled_ms:u64, ready:bool }
impl MeterVisual {
    pub fn step(&mut self,g:&Gauge,dt:u64)->f32 {
        self.step_value(g.known.then_some(g.fill),g.split,dt,30.,None)
    }
    pub fn step_value(&mut self,raw:Option<f32>,split:f32,dt:u64,tau:f32,full_deadline:Option<u64>)->f32 {
        let Some(v)=raw.filter(|x|x.is_finite()).map(|x|x.clamp(0.,1.)) else{*self=Self::default();return 0.;};
        if !self.ready||dt>200||(split-self.split).abs()>0.0001 {
            *self=Self{value:v,target:v,split,ready:true,..Self::default()};return v;
        }
        if self.target!=v {self.target=v;self.settled_ms=0;}
        self.settled_ms=self.settled_ms.saturating_add(dt);
        if (v-self.value).abs()<=0.0007||v==1.&&full_deadline.is_some_and(|limit|self.settled_ms>=limit){self.value=v;self.velocity=0.;return v;}
        let old=self.value;
        // Do not continue in the wrong direction after a genuine reversal.
        if (v-old)*self.velocity<0.{self.velocity=0.;}
        let omega=1./tau.max(1.);let t=dt as f32;
        let delta=old-v;let b=self.velocity+omega*delta;let decay=(-omega*t).exp();
        let next=v+(delta+b*t)*decay;
        let next_velocity=(self.velocity-omega*b*t)*decay;
        self.value=next.clamp(old.min(v),old.max(v));
        self.velocity=if self.value==v||self.value!=next{0.}else{next_velocity};
        if (v-self.value).abs()<=0.0007{self.value=v;self.velocity=0.;}
        self.value
    }
}
#[derive(Default)]
pub struct Damage { pub visual:f32,pub ghost:f32, target:f32,split:f32, hold:u64, ready:bool, healing:bool,motion:MeterVisual }
impl Damage {
    pub fn step(&mut self,g:&Gauge,dt:u64,now:u64) {
        if !g.known { *self=Self::default(); return; }
        let v=g.fill;
        if !self.ready||dt>200||(g.split-self.split).abs()>0.0001 {
            *self=Self{visual:v,ghost:v,target:v,split:g.split,ready:true,..Self::default()};
            self.motion.step_value(Some(v),g.split,0,45.,None);return;
        }
        if v<self.target-0.00001 {
            self.healing=false;
            if self.ghost<=self.visual+0.003 {self.hold=now+180;}
            self.ghost=self.ghost.max(self.visual).max(self.target);
        }else if v>self.target+0.00001 {self.healing=true;self.hold=0;}
        self.visual=self.motion.step_value(Some(v),g.split,dt,if self.healing{30.}else{48.},None);
        if self.healing{self.ghost=self.visual;}
        else if now>=self.hold{self.ghost=v+(self.ghost-v)*(-(dt as f32)/220.).exp();}
        if self.ghost<=self.visual+0.003 {self.ghost=self.visual;}
        self.target=v;self.split=g.split;
    }
}
/// Display-only bonus geometry: the native value/capacity always remains unchanged.
#[derive(Clone,Copy,Debug,Default)]
pub struct BonusLayout { pub fill:f32, pub notch:Option<f32> }
#[derive(Clone,Copy,Debug,Default)]
pub struct BonusVisual {
 ready:bool, split:f32, last:f32, current:BonusLayout, direction:i8,
 anchor_raw:f32, anchor_fill:f32, anchor_notch:Option<f32>,
}
impl BonusVisual {
 fn map(&self,v:f32)->BonusLayout {
  let s=self.split;let r=self.anchor_raw;let f=self.anchor_fill;
  let v=v.clamp(0.,1.);
  if s>=0.99999 {return BonusLayout{fill:v,notch:None}}
  // Drain towards the visible boundary, then continue without a notch.
  if self.direction<0 {
   if r>s {
    let n=self.anchor_notch.unwrap_or(s).clamp(0.,1.);
    if v>s {
     let t=((v-s)/(r-s)).clamp(0.,1.);
     let fill=n+(f-n)*t;
     return BonusLayout{fill,notch:(fill>n+0.00001).then_some(n)}
    }
    return BonusLayout{fill:n*v/s,notch:None}
   }
   return BonusLayout{fill:if r>0.00001{(f*v/r).clamp(0.,1.)}else{0.},notch:None}
  }
  if self.direction>0 {
   // Refill from the actual displayed reversal point to the right edge.
   // Above the normal native capacity the bonus grows inwards from the right.
   if r<s {
    if v<=s {
     let t=((v-r)/(s-r)).clamp(0.,1.);
     return BonusLayout{fill:f+(1.-f)*t,notch:None}
    }
    return BonusLayout{fill:1.,notch:Some((1.-(v-s)).max(s))}
   }
   // Reversal while some reserve remains: continuously return to the full layout.
   if r<0.99999 {
    let t=((v-r)/(1.-r)).clamp(0.,1.);
    if self.anchor_notch.is_none()&&f<0.99999 {
     // When recharge starts exactly at an empty bonus boundary,
     // complete the normal display first, without a sudden jump.
     if t<=0.2{return BonusLayout{fill:f+(1.-f)*(t/0.2),notch:None}}
     return BonusLayout{fill:1.,notch:Some(1.-(1.-s)*((t-0.2)/0.8))}
    }
    let n=self.anchor_notch.unwrap_or(1.);
    return BonusLayout{fill:f+(1.-f)*t,notch:Some(n+(s-n)*t)}
   }
   return BonusLayout{fill:1.,notch:Some(s)}
  }
  BonusLayout{fill:v,notch:(v>s).then_some(s)}
 }
 pub fn step(&mut self,raw:f32,split:f32,known:bool,_dt:u64)->BonusLayout {
  if !known||!raw.is_finite()||!split.is_finite()||split<=0.{
   *self=Self::default();return BonusLayout::default()
  }
  let raw=raw.clamp(0.,1.);let split=split.clamp(0.00001,1.);
  // Preserve direction and reversal anchors across render gaps. A frame gap
  // is not a new character, new reserve, or actual depletion.
  if !self.ready||(split-self.split).abs()>0.0001 {
   let current=BonusLayout{fill:raw,notch:(raw>split&&split<0.99999).then_some(split)};
   *self=Self{ready:true,split,last:raw,current,..Self::default()};return current
  }
  if split>=0.99999 {
   self.current=BonusLayout{fill:raw,notch:None};self.last=raw;self.direction=0;return self.current
  }
  let d=if raw>self.last+0.000001{1}else if raw<self.last-0.000001{-1}else{0};
  if d!=0&&d!=self.direction {
   self.direction=d;self.anchor_raw=self.last;self.anchor_fill=self.current.fill;self.anchor_notch=self.current.notch;
  }
  if d!=0 {
   self.current=self.map(raw);
   self.current.fill=self.current.fill.clamp(0.,1.);
   if self.current.notch.is_some_and(|n|n>=self.current.fill-0.00001){self.current.notch=None;}
   self.last=raw;
  }
  self.current
 }
 pub fn layout(&self)->BonusLayout{self.current}
 /// Damage after-image follows the displayed fill scale, without changing its raw timer.
 pub fn ghost(&self,raw:f32)->f32{
  if !self.ready||!raw.is_finite(){return self.current.fill}
  if self.split>=0.99999{return raw.clamp(self.current.fill,1.)}
  if raw<=self.last{return self.current.fill}
  let upper=self.map(raw).fill.max(self.current.fill);
  // A drain mapping is anchored to the last reversal and saturates there.
  upper.clamp(self.current.fill,1.)
 }
}
#[cfg(test)]
mod bonus_motion_tests {
 use super::*;
 #[test]fn approved_full_drain_and_refill(){
  let mut m=BonusVisual::default();
  let s=0.75;
  let q=m.step(1.,s,true,0);assert_eq!(q.notch,Some(s));
  let q=m.step(0.9,s,true,16);assert!((q.fill-0.9).abs()<0.00001);assert_eq!(q.notch,Some(s));
  let q=m.step(s,s,true,16);assert_eq!(q.notch,None);assert_eq!(q.fill,s);
  let q=m.step(0.36,s,true,16);assert!((q.fill-0.36).abs()<0.00001);
  let q=m.step(0.37,s,true,16);assert!(q.fill>0.36&&q.fill<0.4);assert_eq!(q.notch,None);
  let q=m.step(s,s,true,16);assert_eq!(q.fill,1.);assert_eq!(q.notch,None);
  let q=m.step(0.85,s,true,16);assert_eq!(q.fill,1.);assert!((q.notch.unwrap()-0.9).abs()<0.00001);
  let q=m.step(1.,s,true,16);assert_eq!(q.notch,Some(s));
 }
 #[test]fn refill_survives_hitches_and_visibility_gaps(){
  for s in [0.5, 0.6666667, 0.75, 0.85] {
   let mut m=BonusVisual::default();
   m.step(1.,s,true,0);m.step(s*0.5,s,true,16);
   let mut last=m.step(s*0.51,s,true,16);
   for j in 52..=100 {
    // Includes a frame stall, then another discontinuous frame interval.
    let dt=if j==85 {250}else if j==99{1500}else{16};
    let next=m.step(s*j as f32/100.,s,true,dt);
    assert!(next.fill+0.00001>=last.fill);assert_eq!(next.notch,None);last=next;
   }
   assert!((last.fill-1.).abs()<0.00001);
   let mut prior_notch=1.;
   for j in 1..=100{
    let raw=s+(1.-s)*j as f32/100.;
    let next=m.step(raw,s,true,if j%7==0{400}else{16});
    assert_eq!(next.fill,1.);
    let n=next.notch.unwrap();assert!(n<=prior_notch+0.00001);
    assert!(n>=s-0.00001);prior_notch=n;
    // Reading layout when the radar temporarily hides has no effect.
    assert_eq!(m.layout().fill,1.);
   }
   assert!((prior_notch-s).abs()<0.00001);
   let next=m.step(0.98,s,true,500);assert!(next.fill<1.);
  }
 }
 #[test]fn reverse_mid_bonus_and_no_bonus(){
  let mut m=BonusVisual::default();let s=0.75;
  m.step(0.3,s,true,0);m.step(s,s,true,16);let q=m.step(0.85,s,true,16);
  let n=q.notch.unwrap();let q=m.step(0.849,s,true,16);assert!(q.fill<1.&&q.fill>0.98);assert_eq!(q.notch,Some(n));
  let q=m.step(s,s,true,16);assert_eq!(q.notch,None);assert!((q.fill-n).abs()<0.00001);
  let q=m.step(0.4,1.,true,16);assert_eq!(q.fill,0.4);assert_eq!(q.notch,None);
  let q=m.step(0.8,1.,true,16);assert_eq!(q.fill,0.8);assert_eq!(q.notch,None);
  assert_eq!(m.step(0.8,1.,false,16).fill,0.);
 }
}
#[cfg(test)] mod meter_visual_tests {
 use super::*;
 fn gauge(fill:f32,split:f32)->Gauge{Gauge{fill,split,known:true,..Gauge::default()}}
 #[test] fn both_directions_and_exact_endpoints(){
  let mut m=MeterVisual::default();assert_eq!(m.step(&gauge(1.,1.),0),1.);
  for target in [0.4,1.,0.,1.] {let mut prior=m.value;let start=prior;for _ in 0..40{let v=m.step(&gauge(target,1.),16);assert!(v>=start.min(target)&&v<=start.max(target));assert!(if target>start{v>=prior}else{v<=prior});prior=v;}assert_eq!(prior,target);}
 }
 #[test] fn same_elapsed_time_at_30_and_120_hz(){
  let mut a=MeterVisual::default();let mut b=MeterVisual::default();a.step(&gauge(1.,1.),0);b.step(&gauge(1.,1.),0);
  for _ in 0..5{a.step(&gauge(0.1,1.),32);}for _ in 0..20{b.step(&gauge(0.1,1.),8);}assert!((a.value-b.value).abs()<0.0001);
 }
 #[test] fn reversal_split_and_gap_are_safe(){
  let mut m=MeterVisual::default();m.step(&gauge(1.,1.),0);let v=m.step(&gauge(0.2,1.),40);assert!(v>0.2&&v<1.);
  assert!(m.step(&gauge(1.,1.),16)>v);assert_eq!(m.step(&gauge(0.6,0.5),16),0.6);
  assert_eq!(m.step(&Gauge::default(),16),0.);assert_eq!(m.step(&gauge(0.2,1.),16),0.2);assert_eq!(m.step(&gauge(0.9,1.),201),0.9);
 }
 #[test] fn oxygen_visually_full_before_existing_surface_hold_ends(){
  let mut m=MeterVisual::default();m.step_value(Some(0.94),1.,0,27.,Some(120));
  for _ in 0..8{m.step_value(Some(1.),1.,15,27.,Some(120));}assert_eq!(m.value,1.);
  assert_eq!(m.step_value(None,1.,15,27.,Some(120)),0.);
 }
 #[test] fn health_heal_gradual_without_fake_damage_trail(){
  let mut d=Damage::default();d.step(&gauge(0.3,1.),0,0);d.step(&gauge(1.,1.),16,16);
  assert!(d.visual>0.3&&d.visual<1.);assert_eq!(d.ghost,d.visual);
  for t in (32..640).step_by(16){d.step(&gauge(1.,1.),16,t);assert_eq!(d.ghost,d.visual);}assert_eq!(d.visual,1.);
 }
}

// A -1 zone is explicitly absent (observed on the supported build).
// None and other invalid values remain unknown; never invent a maximum.
pub fn armor_capacity(total: f32, maxima: [Option<f32>;6]) -> Option<f32> {
    let cap = maxima.into_iter().try_fold(0., |acc, x| match x {
        Some(-1.) => Some(acc),
        Some(v) if v.is_finite() && (0. ..=10000.).contains(&v) => Some(acc+v),
        _ => None,
    })?;
    (cap>0. && total.is_finite() && total>=0. && total<=cap+0.01).then_some(cap)
}

// Experimental consumption-correlated theme. No assumed gameplay effect duration.
// A short confirmation window bridges inventory and stat updates; a theme stays
// active while a measured effect differs from the pre-consumption snapshot.
#[derive(Clone, Copy, Default, Debug)]
pub struct EffectSnapshot { pub health:Option<f32>, pub stamina:Option<f32>, pub focus_extra:Option<f32>, pub depletion:Option<f32>, pub recharge:Option<f32> }
impl EffectSnapshot {
    pub fn difference(self, base:Self)->u8 {
        let a=[self.health,self.stamina,self.focus_extra,self.depletion,self.recharge];
        let b=[base.health,base.stamina,base.focus_extra,base.depletion,base.recharge];
        let mut flags=0;
        for i in 0..5 {if let (Some(v),Some(w))=(a[i],b[i]) {
            let eps=if i<3 {0.05}else{0.025};
            if v.is_finite()&&w.is_finite()&&if i<3 {v>w+eps}else{(v-w).abs()>eps} {flags|=1<<i;}
        }}
        flags
    }
}
#[derive(Default)]
pub struct Adrenaline { count:Option<i32>, previous:Option<EffectSnapshot>, baseline:Option<EffectSnapshot>, consumed:u64, last_effect:u64, pub gold:bool, pub flags:u8, learned:u8, theme:ThemeAnimation }
impl Adrenaline {
    pub fn sample(&mut self, now:u64, count:Option<i32>, snap:EffectSnapshot) {
        let old=self.count;
        let mut consumed_now=false;
        if let Some(n)=count.filter(|n|(0..=10000).contains(n)) {
            self.count=Some(n);
            if old.is_some_and(|o|n<o) {
                if self.baseline.is_none() {self.baseline=self.previous;}
                self.consumed=now; self.last_effect=now; consumed_now=true;
            }
        }
        if let Some(base)=self.baseline {
            let flags=snap.difference(base);
            if now.saturating_sub(self.consumed)<=4000 {self.learned|=flags;}
            self.flags=flags&self.learned;
            if self.flags!=0 {self.last_effect=now;}
            // Bridge a delayed stat change, then require measurable evidence.
            self.gold=now.saturating_sub(self.consumed)<=4000 || now.saturating_sub(self.last_effect)<=1800;
            if !self.gold {self.baseline=None;self.flags=0;self.learned=0;}
        } else {self.gold=false;self.flags=0;}
        if self.baseline.is_none(){self.previous=Some(snap);}
        self.theme.update(now,self.gold,consumed_now);
    }
    pub fn visual(&self,now:u64)->ThemeVisual {self.theme.visual(now)}
}

// These are display-only transitions; effect detection is unchanged.
pub const GOLD_SWEEP_MS:u64=260;
pub const FLASH_PERIOD_MS:u64=450;
#[derive(Clone, Copy, Debug)]
pub struct ThemeVisual { pub gold:bool, pub sweep:f32, pub flash:f32 }
#[derive(Default)]
struct ThemeAnimation {gold:bool, changed:Option<u64>, sweep:bool}
impl ThemeAnimation {
    fn update(&mut self,now:u64,gold:bool,consumed:bool) {
        if self.gold!=gold {
            self.gold=gold;self.changed=Some(now);self.sweep=gold;
        }else if gold&&consumed {
            // A second dose while gold is already active replays only the pulse.
            self.changed=Some(now);self.sweep=false;
        }
    }
    fn visual(&self,now:u64)->ThemeVisual {
        let Some(t)=self.changed else{return ThemeVisual{gold:self.gold,sweep:if self.gold{1.}else{0.},flash:1.}};
        let dt=now.saturating_sub(t);
        let lead=if self.sweep{GOLD_SWEEP_MS}else{0};
        let sweep=if self.gold {(if self.sweep{dt as f32/GOLD_SWEEP_MS as f32}else{1.}).clamp(0.,1.)}else{0.};
        let dur=FLASH_PERIOD_MS*if self.gold{3}else{2};
        let flash=if dt<lead||dt>=lead+dur{1.}else{
            // Synchronized, smooth dim-and-brighten; never fully hide the gauges.
            let phase=(dt-lead)%FLASH_PERIOD_MS;
            1.-0.45*(std::f32::consts::PI*phase as f32/FLASH_PERIOD_MS as f32).sin().powi(2)
        };
        ThemeVisual{gold:self.gold,sweep,flash}
    }
}
/// Panel remains flush with the original location when unarmored. Reserve
/// three additional vertical pixels only while armor is visible.
pub fn armor_layout(opacity:f32)->(f32,f32,f32){
    let shift=3.*opacity.clamp(0.,1.);
    (shift,1076.-shift,3.+shift)
}

// Armor is a separate native stat, never inferred from health or a fabricated cap.
#[derive(Default)]
pub struct Armor { pub visual:f32, pub opacity:f32, target:f32, valid:bool }
impl Armor {
    pub fn sample(&mut self, value:Option<f32>, capacity:Option<f32>) {
        match (value,capacity) {
            (Some(v),_) if v.is_finite() && v==0. => {self.target=0.;}
            (Some(v),Some(c)) if v.is_finite() && c.is_finite() && v>0. && c>0. && v<=c+0.01 => {
                let fraction=(v/c).clamp(0.,1.);
                if !self.valid || self.opacity==0. {self.visual=fraction;}
                self.target=fraction;self.valid=true;
            }
            _ => {*self=Self::default();}
        }
    }
    pub fn step(&mut self,dt:u64) {
        if !self.valid {return}
        let dt=dt.min(100) as f32;
        self.visual=self.target+(self.visual-self.target)*(-dt/85.).exp();
        if (self.visual-self.target).abs()<0.002 {self.visual=self.target;}
        let desired=if self.target>0. || self.visual>0. {1.}else{0.};
        self.opacity=(desired+(self.opacity-desired)*(-dt/45.).exp()).clamp(0.,1.);
        if self.opacity<0.005 && desired==0. {*self=Self::default();}
    }
}
/// Stabilize uncertain fallback soft flags, while hard states and the wheel
/// are always handled immediately by the existing visibility logic.
#[derive(Default)]
pub struct SoftVisibility { since:Option<u64>, hidden:bool }
impl SoftVisibility{
 pub fn step(&mut self,soft:bool,hard:bool,wheel:bool,now:u64)->bool{
  if hard||wheel||!soft{self.since=None;self.hidden=false;return false}
  if now.saturating_sub(*self.since.get_or_insert(now))>=110{self.hidden=true;}
  self.hidden
 }
}
#[cfg(test)]
mod soft_visibility_tests{
 use super::*;
 #[test]fn no_flicker_on_transient_soft(){let mut f=SoftVisibility::default();for t in (0..1000).step_by(100){assert!(!f.step(true,false,false,t));assert!(!f.step(false,false,false,t+50));}}
 #[test]fn persistent_soft_hides_and_wheel_clears(){let mut f=SoftVisibility::default();assert!(!f.step(true,false,false,0));assert!(!f.step(true,false,false,109));assert!(f.step(true,false,false,110));assert!(!f.step(true,false,true,111));assert!(!f.step(true,true,false,112));assert!(!f.step(true,false,false,113));}
}
#[derive(Default)]
pub struct Reveal { pub hidden:bool, clear:Option<u64>, start:Option<u64>, ever:bool }
impl Reveal {
    pub fn tracked(&mut self,visible:bool)->f32 {self.hidden=!visible;self.clear=None;self.start=None;self.ever=visible;if visible{1.}else{0.}}
    pub fn step(&mut self,hard:bool,soft:bool,wheel:bool,now:u64)->f32 {
        if hard||(soft&&!wheel) {self.hidden=true;self.clear=None;self.start=None;return 0.;}
        if wheel {self.hidden=false;self.clear=None;self.start=None;self.ever=true;return 1.;}
        if self.hidden {
            if now-*self.clear.get_or_insert(now)<250 {return 0.;}
            self.hidden=false;self.start=Some(now);
        }
        if !self.ever {self.ever=true;self.start=Some(now);}
        let t=self.start.map(|s|((now-s)as f32/160.).min(1.)).unwrap_or(1.);
        t*t*(3.-2.*t)
    }
}
#[derive(Default)]
pub struct Latch { pub active:bool,last:u64,clear:Option<u64> }
impl Latch {
    pub fn last_evidence(&self)->u64 {self.last}
    pub fn step(&mut self,evidence:Option<bool>,now:u64,hold:u64,unknown_timeout:u64) {
        match evidence {
            Some(true)=>{self.active=true;self.last=now;self.clear=None;}
            Some(false)=>{if self.active&&now-*self.clear.get_or_insert(now)>=hold {self.active=false;}}
            None=>{self.clear=None;if self.active&&now.saturating_sub(self.last)>=unknown_timeout {self.active=false;}}
        }
    }
}
/// Only the dialogue-driven hide is suppressed by an observed mobile-phone task.
/// Independent pause/menu/inspection/cinematic flags retain their priority.
#[derive(Default)]
pub struct DialogueGate { dialogue:Latch, phone:Latch }
impl DialogueGate {
    pub fn needs_phone(&self, personal:Option<bool>)->bool {
        personal==Some(true)||self.dialogue.active||self.phone.active
    }
    pub fn step(&mut self, evidence:Option<bool>, phone:Option<bool>, aiming:bool, now:u64) {
        self.phone.step(phone,now,750,1500);
        if aiming||self.phone.active {
            self.dialogue=Latch::default();
        }else{
            self.dialogue.step(evidence,now,650,2000);
        }
    }
    pub fn hidden(&self)->bool { self.dialogue.active }
}
/// Visibility rule for the known-build HUD component bytes.
pub fn component_visible(vis:u32,mask:u16,state:u8)->bool {
    state==2 && mask==0 && (vis&2!=0 || vis&1==0)
}
#[cfg(test)] mod tests {
    use super::*;
    #[test] fn phone_dialogue_keeps_hud_visible(){
        let mut d=DialogueGate::default();
        assert!(!d.needs_phone(Some(false)));
        assert!(d.needs_phone(Some(true)));
        d.step(Some(true),Some(true),false,100);
        assert!(!d.hidden());
        d.step(Some(true),Some(false),false,225);
        d.step(Some(true),None,false,350);
        d.step(Some(true),Some(true),false,475);
        assert!(!d.hidden());
        assert!(d.needs_phone(Some(false)));
        // A dropped phone signal has a brief grace period, not a permanent exemption.
        d.step(Some(false),Some(false),false,600);
        d.step(Some(false),Some(false),false,1350);
        assert!(!d.needs_phone(Some(false)));
        d.step(Some(true),Some(false),false,1500);
        assert!(d.hidden());
    }
    #[test] fn phone_gate_preserves_dialogue_and_other_hides(){
        let mut d=DialogueGate::default();
        d.step(Some(true),None,false,0);
        assert!(d.hidden()); // Missing phone native retains prior behaviour.
        d.step(Some(true),Some(true),false,125);
        assert!(!d.hidden());
        let mut reveal=Reveal::default();
        let pause_menu=true;
        assert_eq!(reveal.step(pause_menu||d.hidden(),false,false,125),0.);
        assert_eq!(reveal.step(d.hidden(),true,false,250),0.);
        d.step(Some(true),None,false,1750);
        assert!(d.hidden()); // Unknown calls expire.
        d.step(Some(true),Some(false),true,1875);
        assert!(!d.hidden());
    }

    #[test] fn armor_absent_zones_and_real_log_values(){
        let cap=[Some(-1.),Some(150.),Some(-1.),Some(-1.),Some(-1.),Some(-1.)];
        assert_eq!(armor_capacity(150.,cap),Some(150.));
        assert_eq!(armor_capacity(140.62,cap),Some(150.));
        assert_eq!(armor_capacity(90.117355,cap),Some(150.));
        assert_eq!(armor_capacity(151.,cap),None);
        assert_eq!(armor_capacity(0.,[Some(-1.);6]),None);
        assert_eq!(armor_capacity(90.,[None;6]),None);
        assert_eq!(armor_capacity(90.,[Some(-2.),Some(150.),Some(-1.),Some(-1.),Some(-1.),Some(-1.)]),None);
        assert_eq!(armor_capacity(200.,[Some(75.),Some(150.),Some(-1.),Some(-1.),Some(-1.),Some(-1.)]),Some(225.));
    }
    #[test] fn adrenaline_requires_consumption_and_tracks_effect(){
        let base=EffectSnapshot{health:Some(130.),stamina:Some(44.2),focus_extra:Some(0.),depletion:Some(1.),recharge:Some(1.)};
        let boosted=EffectSnapshot{depletion:Some(0.),..base};
        let mut ad=Adrenaline::default();
        ad.sample(0,Some(3),base);
        ad.sample(1000,Some(3),boosted); assert!(!ad.gold);
        ad.sample(2000,Some(3),base);
        ad.sample(3000,Some(2),boosted); assert!(ad.gold);
        ad.sample(15000,Some(2),boosted); assert!(ad.gold);
        ad.sample(17000,Some(2),base); assert!(!ad.gold);
        ad.sample(18000,Some(1),base);assert!(ad.gold);
        ad.sample(23000,Some(1),base);assert!(!ad.gold);
        ad.sample(24000,Some(5),base);assert!(!ad.gold);
    }
    #[test] fn adrenaline_sweep_then_synchronized_pulses(){
        let mut a=ThemeAnimation::default();
        assert_eq!(a.visual(0).flash,1.);
        a.update(1000,true,true);
        assert_eq!(a.visual(1000).sweep,0.);
        assert!((a.visual(1130).sweep-0.5).abs()<0.0001);
        assert_eq!(a.visual(1130).flash,1.);
        assert_eq!(a.visual(1260).sweep,1.);
        assert!(a.visual(1485).flash<0.56);
        assert_eq!(a.visual(2610).flash,1.);
        a.update(3000,true,true);
        assert_eq!(a.visual(3001).sweep,1.);
        assert!(a.visual(3225).flash<0.56);
        a.update(5000,false,false);
        assert!(!a.visual(5225).gold);
        assert!(a.visual(5225).flash<0.56);
        assert_eq!(a.visual(5900).flash,1.);
        a.update(6000,false,false);assert_eq!(a.visual(6225).flash,1.);
    }
    #[test] fn armor_layout_keeps_gap_and_screen_margin(){
        for n in 0..=100{
            let (shift,y,h)=armor_layout(n as f32/100.);
            assert!((y-(1054.-shift+21.)-1.).abs()<0.001);
            assert!((y+h-1079.).abs()<0.001);
        }
        assert_eq!(armor_layout(1.),(3.,1073.,6.));
        assert_eq!(armor_layout(0.),(0.,1076.,3.));
    }
    #[test] fn armor_real_capacity_and_smooth_drain(){
        let mut a=Armor::default();
        a.sample(Some(30.),Some(60.));a.step(100);assert_eq!(a.visual,0.5);assert!(a.opacity>0.);
        a.sample(Some(12.),Some(60.));a.step(50);assert!(a.visual>0.2 && a.visual<0.5);
        for _ in 0..30 {a.step(100);}assert_eq!(a.visual,0.2);
        a.sample(Some(0.),None);for _ in 0..30 {a.step(100);}assert_eq!(a.opacity,0.);assert_eq!(a.visual,0.);
        a.sample(Some(80.),Some(80.));a.step(100);assert_eq!(a.visual,1.);
    }
    #[test] fn armor_invalid_or_missing_capacity_hides(){
        let mut a=Armor::default();
        for (v,c) in [(Some(60.),None),(Some(200.),Some(100.)),(Some(f32::NAN),Some(100.)),(Some(20.),Some(0.)),(None,Some(100.))] {
            a.sample(Some(40.),Some(100.));a.step(100);a.sample(v,c);a.step(100);
            assert_eq!(a.opacity,0.);assert_eq!(a.visual,0.);
        }
    }
    #[test] fn component_flags(){assert!(component_visible(0,0,2));assert!(component_visible(3,0,2));assert!(!component_visible(1,0,2));assert!(!component_visible(2,1,2));assert!(!component_visible(2,0,1));}
    #[test] fn no_infinite_hide_on_unknown(){let mut l=Latch::default();l.step(Some(true),10,650,5000);l.step(None,4999,650,5000);assert!(l.active);l.step(None,5010,650,5000);assert!(!l.active);}
    #[test] fn repeated_flip_and_reveal(){let mut l=Latch::default();let mut r=Reveal::default();for t in (0..4000).step_by(100){l.step(Some(t%800<400),t,850,5000);assert_eq!(r.step(l.active,false,false,t),0.);}l.step(Some(false),4000,850,5000);l.step(Some(false),4850,850,5000);assert_eq!(r.step(l.active,false,false,4850),0.);assert_eq!(r.step(false,false,false,5100),0.);assert_eq!(r.step(false,false,false,5260),1.);}
    #[test] fn many_boost_samples_never_nan(){let mut g=Gauge::default();for i in 0..10000 {let v=(i%241)as f32/2.;g.update(Some(v),Some(120.),100.,i*50);assert!((0. ..=1.).contains(&g.fill));assert!((0. ..=1.).contains(&g.split));}}
    #[test] fn boost_drain_monotonic() {let mut g=Gauge::default();for (i,v) in [120.,115.,100.,99.,80.,30.,0.].into_iter().enumerate(){g.update(Some(v),Some(120.),100.,i as u64*50);assert!((g.fill-v/120.).abs()<0.0001);assert!((g.split-100./120.).abs()<0.0001);}}
    #[test] fn refill_normal_first(){let mut g=Gauge::default();for v in [120.,80.,20.,40.,80.,100.,110.,120.] {g.update(Some(v),Some(120.),100.,0);assert!((g.fill-v/120.).abs()<0.0001);assert!((g.split-100./120.).abs()<0.0001);}}
    #[test] fn new_bonus_only(){let mut g=Gauge::default();g.update(Some(100.),Some(100.),100.,0);g.update(Some(120.),Some(120.),100.,50);assert!(g.bonus(50)>0.8);g.update(Some(80.),Some(120.),100.,500);g.update(Some(120.),Some(120.),100.,1000);assert_eq!(g.bonus(1000),0.);}
    #[test] fn delayed_damage(){let mut g=Gauge::default();let mut d=Damage::default();g.update(Some(100.),Some(100.),100.,0);d.step(&g,0,0);g.update(Some(60.),Some(100.),100.,50);d.step(&g,50,50);assert!(d.visual>0.6&&d.visual<1.&&d.ghost==1.);for t in (100..2000).step_by(50){d.step(&g,50,t);} assert!((d.visual-0.6).abs()<0.003);}
    #[test] fn menu_wheel_priority_and_fade(){let mut r=Reveal::default();assert_eq!(r.step(true,true,true,0),0.);assert_eq!(r.step(false,true,true,100),1.);assert_eq!(r.step(false,true,true,349),1.);assert_eq!(r.step(false,true,true,350),1.);assert_eq!(r.step(false,true,true,430),1.);assert_eq!(r.step(false,true,true,510),1.);assert_eq!(r.step(true,false,true,520),0.);}
    #[test] fn transient_menu_gap(){let mut l=Latch::default();l.step(Some(true),0,650,5000);l.step(Some(false),100,650,5000);l.step(Some(false),600,650,5000);assert!(l.active);l.step(Some(true),650,650,5000);l.step(Some(false),700,650,5000);l.step(Some(false),1350,650,5000);assert!(!l.active);}
}

// Maxima may decrease after expiry; upward changes need a minute of continuous
// normal evidence. Focus has no verified max getter: never learn from a partial refill.
#[derive(Clone,Copy,Debug,Default)]
pub struct LearnMax { candidate:f32,since:u64,last:u64 }
impl LearnMax {
 pub fn observe(&mut self,base:&mut f32,value:Option<f32>,blocked:bool,now:u64,focus:bool)->bool {
  let Some(v)=value.filter(|v|v.is_finite()&&*v>0.&&*v<10000.) else {*self=Self::default();return false};
  if blocked {*self=Self::default();return false}
  if *base<=0.||(!focus&&v<*base-0.01){*base=v;*self=Self::default();return true}
  if v<=*base+0.01 {*self=Self::default();return false}
  if (v-self.candidate).abs()>0.01||now.saturating_sub(self.last)>1500 {self.candidate=v;self.since=now;}
  self.last=now;
  if now.saturating_sub(self.since)>=60_000 {*base=v;*self=Self::default();true}else{false}
 }
}
#[cfg(test)] mod learn_tests {
 use super::*;
 #[test] fn upgrades_and_boosts(){let mut b=100.;let mut l=LearnMax::default();for t in (0..=70000).step_by(500){assert!(!l.observe(&mut b,Some(140.),true,t,false));}assert_eq!(b,100.);for t in (71000..=131000).step_by(500){l.observe(&mut b,Some(120.),false,t,false);}assert_eq!(b,120.);assert!(l.observe(&mut b,Some(110.),false,132000,false));assert_eq!(b,110.);}
 #[test] fn partial_focus_and_gap(){let mut b=10.;let mut l=LearnMax::default();for t in (0..=90000).step_by(500){l.observe(&mut b,Some(6.),false,t,true);}assert_eq!(b,10.);l.observe(&mut b,Some(15.),false,91000,true);assert!(!l.observe(&mut b,Some(15.),false,160000,true));assert_eq!(b,10.);}
}

// Focus has no verified maximum native. Restore gradual-refill evidence,
// reset on interruptions/boosts, and permit explicit confirmation of native full.
#[derive(Clone,Copy,Debug,Default)]
pub struct FocusRefill {last:Option<f32>,last_at:u64,changed:u64,rises:u8,gain:f32}
impl FocusRefill {
 pub fn observe(&mut self,base:&mut f32,value:Option<f32>,blocked:bool,confirm:bool,now:u64)->bool {
  let Some(v)=value.filter(|v|v.is_finite()&&*v>=0.&&*v<10000.) else {*self=Self::default();return false};
  if blocked {*self=Self::default();return false}
  if confirm&&v>0.01 {*base=v;*self=Self::default();return true}
  if now.saturating_sub(self.last_at)>1500 {*self=Self::default();}
  if let Some(last)=self.last {
   let d=v-last;
   if d>0.001&&d<=(*base*0.15).max(0.1) {self.rises=self.rises.saturating_add(1);self.gain+=d;self.changed=now;}
   else if d.abs()>0.001 {self.rises=0;self.gain=0.;self.changed=now;}
  }
  self.last=Some(v);self.last_at=now;
  if self.rises>=3&&self.gain>=(*base*0.03).max(0.03)&&now.saturating_sub(self.changed)>=5000&&v>0.01&&(v-*base).abs()>0.01 {
   *base=v;*self=Self::default();true
  }else{false}
 }
}
// Explicit menu/invalid player/cinematic context wins. Wheel is a specific
// exception to generic HUD suppression, not to genuine blocking contexts.
pub fn hud_visibility(blocking:bool,generic:bool,inspection:bool,wheel:bool)->(bool,bool) {
 (blocking||(!wheel&&inspection),generic)
}
#[cfg(test)] mod regression_221 {
 use super::*;
 #[test] fn focus_full_below_default_after_refill(){let mut f=FocusRefill::default();let mut b=10.;for i in 0..=10 {f.observe(&mut b,Some(4.+i as f32*0.1),false,false,i*100);}for t in (1100..=6100).step_by(100){f.observe(&mut b,Some(5.),false,false,t);}assert_eq!(b,5.);let mut g=Gauge::default();g.update(Some(5.),None,b,6200);assert_eq!(g.fill,1.);}
 #[test] fn static_partial_does_not_learn_and_confirmation_works(){let mut f=FocusRefill::default();let mut b=10.;for t in (0..=8000).step_by(100){assert!(!f.observe(&mut b,Some(5.),false,false,t));}assert!(f.observe(&mut b,Some(5.),false,true,8100));assert_eq!(b,5.);}
 #[test] fn no_calibration_during_boost(){let mut f=FocusRefill::default();let mut b=10.;assert!(!f.observe(&mut b,Some(15.),true,true,10));assert_eq!(b,10.);}
 #[test] fn wheel_over_generic_suppression_but_not_real_menu(){let (h,s)=hud_visibility(false,true,true,true);assert!(!h&&s);let mut r=Reveal::default();r.step(h,s,true,0);assert_eq!(r.step(h,s,true,160),1.);assert_eq!(hud_visibility(true,true,false,true).0,true);}
 #[test] fn unverified_input_does_not_hide(){let (hard,soft)=hud_visibility(false,false,false,false);assert_eq!((hard,soft),(false,false));let (hard,soft)=hud_visibility(false,false,true,false);assert!(hard&&!soft);}

}

#[cfg(test)]mod tracked_tests{use super::*;#[test]fn visual_visibility_has_no_extra_delay(){let mut r=Reveal::default();assert_eq!(r.tracked(false),0.);assert_eq!(r.tracked(true),1.);assert_eq!(r.step(false,false,false,200),1.);}}

/// Separate estimated Focus capacity from the charge. Manual confirmation
/// wins; an automatic change needs two matching endpoints reached through
/// independent gradual refills, not static readings or a boost.
#[derive(Default)]
pub struct FocusCapacity {
    refill:FocusRefill, candidate:Option<f32>, below_candidate:bool,
}
impl FocusCapacity {
    pub fn observe(&mut self,base:&mut f32,value:Option<f32>,blocked:bool,
                   confirm:bool,now:u64)->bool {
        let Some(v)=value.filter(|v|v.is_finite()&&*v>=0.&&*v<10000.) else {
            *self=Self::default(); return false;
        };
        if blocked { *self=Self::default(); return false; }
        if confirm&&v>0.01 { *base=v; *self=Self::default(); return true; }
        if let Some(c)=self.candidate {
            if v<c-(c*0.03).max(0.03) { self.below_candidate=true; }
            if v>c+(c*0.04).max(0.05) { self.candidate=None; self.below_candidate=false; }
        }
        let mut endpoint=*base;
        let found=self.refill.observe(&mut endpoint,Some(v),false,false,now);
        if !found { return false; }
        if self.candidate.is_some_and(|c|(endpoint-c).abs()<=(c*0.01).max(0.025))&&self.below_candidate {
            *base=endpoint; *self=Self::default(); return true;
        }
        self.candidate=Some(endpoint);self.below_candidate=false;
        false
    }
}
#[cfg(test)] mod regression_229 {
 use super::*;
 fn approx(a:f32,b:f32){assert!((a-b).abs()<0.0001,"{} != {}",a,b);}
 #[test] fn native_max_controls_fill_during_boost_and_after(){
  let mut g=Gauge::default();
  for (i,(v,m,b)) in [(80.,100.,100.),(80.,150.,100.),(130.,150.,100.),(80.,150.,100.),(80.,100.,100.),(80.,120.,100.),(120.,120.,120.)].into_iter().enumerate(){
   g.update(Some(v),Some(m),b,i as u64*100);
   approx(g.fill,v/m);approx(g.split,(b/m).min(1.));
  }
 }
 #[test] fn focus_keeps_bonus_boundary_during_drain_and_refill(){
  let mut g=Gauge::default();
  for (i,v) in [11.,20.,17.,11.,5.5,2.2,11.,17.,20.].into_iter().enumerate(){
   g.update(Some(v),None,11.,i as u64*100);
   let cap=if i==0{11.}else{20.};approx(g.fill,v/cap);approx(g.split,11./cap);
  }
 }
 fn refill(p:&mut FocusCapacity,b:&mut f32,start:u64,from:f32,to:f32)->bool{
  let mut changed=false;
  for i in 0..=10{changed|=p.observe(b,Some(from+(to-from)*i as f32/10.),false,false,start+i*100);}
  for t in (1100..=6500).step_by(100){changed|=p.observe(b,Some(to),false,false,start+t);}
  changed
 }
 #[test] fn stale_twenty_relearns_eleven_only_after_two_refills(){
  let mut p=FocusCapacity::default();let mut b=20.;
  assert!(!refill(&mut p,&mut b,0,9.,11.));approx(b,20.);
  assert!(refill(&mut p,&mut b,7000,9.,11.));approx(b,11.);
 }
 #[test] fn static_partial_and_boost_cannot_change_focus(){
  let mut p=FocusCapacity::default();let mut b=11.;
  for t in (0..100_000).step_by(100){assert!(!p.observe(&mut b,Some(20.),false,false,t));}
  assert!(!p.observe(&mut b,Some(30.),true,true,100_000));approx(b,11.);
  assert!(p.observe(&mut b,Some(5.),false,true,101_000));approx(b,5.);
 }
 #[test] fn focus_progression_relearns_higher_refill_not_static_peak(){
  let mut p=FocusCapacity::default();let mut b=5.;
  assert!(!refill(&mut p,&mut b,0,4.,7.));
  assert!(refill(&mut p,&mut b,7000,4.,7.));approx(b,7.);
 }
}

// Menyoo DX12 documents attribute 33 as Special Max, on a 0..100 scale.
// Existing video at ranks 50, 75 and 100 corroborates the 0.2 units/rank
// conversion. This remains a derived capacity, not a native max getter.
pub fn rank_focus_capacity(rank:Option<i32>)->Option<f32>{
    rank.filter(|r|(1..=100).contains(r)).map(|r|r as f32/5.)
}
#[derive(Default)]
pub struct RankedFocus {pub rank:Option<i32>, manual:Option<f32>}
impl RankedFocus {
    pub fn observe(&mut self,rank:Option<i32>){
        let rank=rank.filter(|r|(0..=100).contains(r));
        if self.rank!=rank{self.manual=None;}
        self.rank=rank;
    }
    pub fn capacity(&self)->Option<f32>{
        rank_focus_capacity(self.rank).map(|cap|self.manual.unwrap_or(cap))
    }
    pub fn confirm(&mut self,v:f32){
        if rank_focus_capacity(self.rank).is_some()&&v.is_finite()&&v>0.01{self.manual=Some(v);}
    }
}
#[cfg(test)] mod ranked_focus_tests {
    use super::*;
    #[test] fn video_levels_and_general_rank(){
        for (r,cap) in [(25,5.),(50,10.),(55,11.),(75,15.),(100,20.)]{assert_eq!(rank_focus_capacity(Some(r)),Some(cap));}
        for r in [None,Some(0),Some(-1),Some(101)]{assert_eq!(rank_focus_capacity(r),None);}
    }
    #[test] fn both_upgrades_and_downgrades_ignore_stale_base(){
        let mut g=Gauge::default();let mut r=RankedFocus::default();
        for (i,(rank,raw,want)) in [(50,10.,1.),(75,7.5,0.5),(75,15.,1.),(100,20.,1.),(25,2.5,0.5),(25,5.,1.)].into_iter().enumerate(){
            r.observe(Some(rank));let b=r.capacity().unwrap();g.update(Some(raw),None,b,i as u64*300);
            assert!((g.fill-want).abs()<0.0001);
        }
    }
    #[test] fn rank_manual_override_is_scoped_and_invalid_read_clears_it(){
        let mut r=RankedFocus::default();r.observe(Some(50));r.confirm(11.);assert_eq!(r.capacity(),Some(11.));
        r.observe(Some(50));assert_eq!(r.capacity(),Some(11.));
        r.observe(Some(75));assert_eq!(r.capacity(),Some(15.));
        r.observe(None);assert_eq!(r.capacity(),None);
        r.observe(Some(50));assert_eq!(r.capacity(),Some(10.));
    }
    #[test] fn ranked_base_preserves_overcharge_then_recovers(){
        let mut g=Gauge::default();let b=rank_focus_capacity(Some(50)).unwrap();
        g.update(Some(15.),None,b,0);assert!((g.split-2./3.).abs()<0.0001);
        g.update(Some(5.),None,b,300);assert!((g.fill-1./3.).abs()<0.0001);assert!((g.split-2./3.).abs()<0.0001);
    }
}

#[cfg(test)] mod regression_2212 {
 use super::*;
 fn eq(a:f32,b:f32){assert!((a-b).abs()<0.0001,"{a} != {b}");}
 #[test] fn three_independent_bonus_cycles(){
   let mut g=[Gauge::default();3];
   let base=[100.,80.,10.];let boosted=[150.,120.,15.];
   for i in 0..3{g[i].update(Some(base[i]),if i<2{Some(base[i])}else{None},base[i],0);}
   for i in 0..3{g[i].update(Some(boosted[i]),if i<2{Some(boosted[i])}else{None},base[i],100);eq(g[i].fill,1.);eq(g[i].split,2./3.);}
   for i in 0..3{g[i].update(Some(base[i]*0.5),if i<2{Some(boosted[i])}else{None},base[i],70_000);eq(g[i].fill,1./3.);eq(g[i].split,2./3.);}
   g[0].update(Some(50.),Some(100.),100.,70_100);eq(g[0].fill,0.5);eq(g[0].split,1.);eq(g[1].split,2./3.);eq(g[2].split,2./3.);
 }
 #[test] fn rank_stable_never_absorbs_long_bonus(){
   let mut base=100.;let mut rank=Some(50);
   for _ in 0..2000{assert!(!observe_native_base(&mut base,&mut rank,Some(150.),Some(50),false));}
   eq(base,100.);
   assert!(observe_native_base(&mut base,&mut rank,Some(120.),Some(75),false));eq(base,120.);
   assert!(observe_native_base(&mut base,&mut rank,Some(90.),Some(25),false));eq(base,90.);
 }
 #[test] fn rank_missing_or_initial_does_not_absorb_bonus(){
   let mut b=100.;let mut r=None;
   assert!(!observe_native_base(&mut b,&mut r,Some(150.),None,false));
   assert!(observe_native_base(&mut b,&mut r,Some(150.),Some(50),false));eq(b,100.);
   assert!(!observe_native_base(&mut b,&mut r,Some(180.),Some(75),true));eq(b,100.);assert_eq!(r,Some(50));
 }
 #[test] fn focus_expiry_only_after_upward_normal_refill(){
   let mut g=Gauge::default();g.update(Some(15.),None,10.,0);
   g.update(Some(10.),None,10.,100);g.update(Some(10.),None,10.,30_000);eq(g.split,2./3.);
   g.update(Some(5.),None,10.,31_000);g.update(Some(9.),None,10.,32_000);g.update(Some(10.),None,10.,33_000);
   for t in (34_000..48_000).step_by(1000){g.update(Some(10.),None,10.,t);eq(g.split,2./3.);}
   g.update(Some(10.),None,10.,47_999);eq(g.split,2./3.);
   g.update(Some(10.),None,10.,48_000);eq(g.split,1.);eq(g.fill,1.);
 }
 #[test] fn loss_icon_warns_at_all_stamina_and_focus_levels(){
   let mut g=Gauge::default();g.update(Some(100.),Some(100.),100.,0);g.update(Some(80.),Some(100.),100.,50);
   assert!(g.icon_for(50,false).1>0.);assert!(g.icon_for(50,true).1>0.);
   g.update(Some(15.),Some(100.),100.,100);assert!(g.icon_for(100,false).1>0.);
   assert_eq!(g.icon_for(900,false).1,0.);
   g.update(Some(20.),Some(100.),100.,1000);assert_eq!(g.icon_for(1000,false).0,1);
 }
 #[test] fn data_gap_keeps_focus_peak_but_rank_change_reanchors(){
   let mut g=Gauge::default();g.update(Some(15.),None,10.,0);g.update(None,None,10.,100);
   g.update(Some(5.),None,10.,200);eq(g.fill,1./3.);eq(g.split,2./3.);
   g.update(Some(7.5),None,15.,300);eq(g.fill,0.5);eq(g.split,1.);
 }
 #[test] fn cap_expiry_changes_scale_without_damage_trail(){
   let mut g=Gauge::default();let mut d=Damage::default();
   g.update(Some(100.),Some(150.),100.,0);d.step(&g,0,0);
   g.update(Some(100.),Some(100.),100.,100);d.step(&g,100,100);
   eq(d.visual,1.);eq(d.ghost,1.);
 }
}

 /// Track normal health from an observed session, never from a saved lower
 /// value or the ambiguous per-ped base native. Rank transitions
 /// distinguish progression where possible; uninterrupted same-rank capacity
 /// increases are treated as temporary reserve after a short confirmation.
 #[derive(Default)]
 pub struct HealthSession {
     normal:Option<f32>, rank:Option<i32>,
     pending:Option<(f32,u64)>, boosted:bool,
 }
 impl HealthSession {
     pub fn update(&mut self,total:Option<f32>,rank:Option<i32>,explicit_boost:bool,now:u64)->Option<f32>{
         let t=total.filter(|v|v.is_finite()&&*v>0.&&*v<10000.)?;
         let r=rank.filter(|r|(0..=100).contains(r));
         let rank_changed=matches!((self.rank,r),(Some(old),Some(new)) if old!=new);
         if r.is_some(){self.rank=r;}
         let Some(base)=self.normal else {
             self.normal=Some(t); return Some(t);
         };
         // A real cap decrease back to normal, or normal progression evidence,
         // establishes a new normal. A consumed adrenaline dose can override
         // otherwise ambiguous progression evidence while the effect is active.
         if t<=base+0.01 || (!explicit_boost && rank_changed){
             self.normal=Some(t); self.pending=None; self.boosted=false;
             return Some(t);
         }
         if self.boosted || explicit_boost {
             self.boosted=true; self.pending=None; return Some(base);
         }
         // The max and rank have different sampling cadences. Allow 450ms for
         // a rank update before treating a stable new cap as a reserve.
         let (candidate,since)=*self.pending.get_or_insert((t,now));
         if (candidate-t).abs()>0.01 {self.pending=Some((t,now));return Some(t);}
         if now.saturating_sub(since)>=450 {
             self.boosted=true;self.pending=None;Some(base)
         }else{Some(t)}
     }
 }
 #[derive(Default)]
 pub struct StartupGate {ready:bool,since:Option<u64>}
 impl StartupGate {
     pub fn ready(&self)->bool{self.ready}
     pub fn step(&mut self,now:u64,valid:bool,loading:Option<bool>,radar:bool,fallback:bool)->bool{
         if self.ready{return true;}
         // Never let an active loading screen pass, even with a false radar hit.
         // Without a visual radar, the fallback requires a positive loading-clear read.
         if !valid||loading==Some(true)||!(radar||(fallback&&loading==Some(false))){
             self.since=None;return false;
         }
         let start=*self.since.get_or_insert(now);
         if now.saturating_sub(start)>=if radar{350}else{1000}{self.ready=true;}
         self.ready
     }
 }
 #[cfg(test)]
 mod health_and_startup_regressions {
     use super::*;

     #[test] fn reported_phantom_health_bonus_startup_50(){
         let mut h=HealthSession::default();let mut g=Gauge::default();
         for now in [0,500,5000,60000]{
             let base=h.update(Some(50.),Some(25),false,now).unwrap();
             g.update(Some(50.),Some(50.),base,now);
             assert_eq!(g.split,1.);assert_eq!(g.fill,1.);
         }
     }
     #[test] fn actual_health_bonus_retained_while_draining_and_after_expiry(){
         let mut h=HealthSession::default();let mut g=Gauge::default();
         h.update(Some(50.),Some(25),false,0);
         assert_eq!(h.update(Some(100.),Some(25),false,100),Some(100.));
         for (n,v) in [100.,50.,23.,100.].into_iter().enumerate(){
             let now=600+n as u64;
             let b=h.update(Some(100.),Some(25),false,now).unwrap();
             g.update(Some(v),Some(100.),b,now);
             assert!((g.split-0.5).abs()<0.0001);assert!((g.fill-v/100.).abs()<0.0001);
         }
         let b=h.update(Some(50.),Some(25),false,1000).unwrap();
         g.update(Some(50.),Some(50.),b,1000);assert_eq!(g.split,1.);
     }
     #[test] fn progression_is_not_bonus_even_if_rank_arrives_late(){
         let mut h=HealthSession::default();
         assert_eq!(h.update(Some(25.),Some(25),false,0),Some(25.));
         assert_eq!(h.update(Some(50.),Some(25),false,100),Some(50.));
         assert_eq!(h.update(Some(50.),Some(50),false,300),Some(50.));
         assert_eq!(h.update(Some(50.),Some(50),false,1000),Some(50.));
         assert_eq!(h.update(Some(60.),Some(75),false,1200),Some(60.));
         assert_eq!(h.update(Some(60.),Some(75),false,1800),Some(60.));
     }
     #[test] fn explicit_adrenaline_and_invalid_native_values(){
         let mut h=HealthSession::default();
         assert_eq!(h.update(None,None,false,0),None);
         assert_eq!(h.update(Some(50.),Some(25),false,100),Some(50.));
         assert_eq!(h.update(Some(75.),Some(25),true,200),Some(50.));
         assert_eq!(h.update(Some(75.),Some(25),false,500),Some(50.));
         assert_eq!(h.update(Some(50.),Some(25),false,1000),Some(50.));
     }
     #[test] fn new_character_starts_with_own_normal_capacity(){
         let mut j=HealthSession::default();let mut l=HealthSession::default();
         j.update(Some(50.),Some(25),false,0);
         assert_eq!(j.update(Some(75.),Some(25),true,500),Some(50.));
         assert_eq!(l.update(Some(25.),Some(25),false,600),Some(25.));
     }
     #[test] fn loading_blocks_radar_false_positive(){
         let mut g=StartupGate::default();
         assert!(!g.step(18000,true,Some(true),true,false));
         assert!(!g.step(22000,true,Some(true),true,false));
         assert!(!g.step(30000,true,Some(false),false,false));
         assert!(!g.step(34000,true,Some(false),true,false));
         assert!(g.step(34350,true,Some(false),true,false));
         // After startup, radio/wheel/dialogue logic remains in charge.
         assert!(g.step(35000,true,None,false,false));
     }
     #[test] fn startup_requires_stable_visual_evidence_or_confirmed_fallback(){
         let mut g=StartupGate::default();
         assert!(!g.step(1,true,None,true,false));
         assert!(!g.step(100,true,None,false,false));
         assert!(!g.step(200,true,None,true,false));
         assert!(!g.step(549,true,None,true,false));
         assert!(g.step(550,true,None,true,false));
         let mut g=StartupGate::default();
         assert!(!g.step(6000,true,None,false,true));
         assert!(!g.step(7000,true,Some(false),false,true));
         assert!(g.step(8000,true,Some(false),false,true));
     }
 }

 // Oxygen reads are session-local and normalized from the two complementary
 // native values. Unknown or invalid data never produces a fabricated meter.
 pub fn oxygen_ratio(underwater:bool,remaining:Option<f32>,consumed:Option<f32>)->Option<f32>{
     if !underwater{return None;}
     let (r,c)=(remaining?,consumed?);
     let total=r+c;
     if !r.is_finite()||!c.is_finite()||!total.is_finite()||r<0.||c<0.||total<=0.||total>100000.{return None;}
     Some((r/total).clamp(0.,1.))
 }
 /// Track oxygen independently of stamina across dive/recovery transitions.
 /// A full reserve in a surfaced frame is held once before restoring stamina.
 #[derive(Clone,Copy,Debug,Default)]
 pub struct OxygenMeter {
     gauge:Gauge, last_sample:u64, last_valid:u64, surface:bool,
     native_high:f32,native_progress:u64, full_since:Option<u64>,
 }
 impl OxygenMeter {
     pub fn observe(&mut self,underwater:Option<bool>,ratio:Option<f32>,now:u64){
         let ratio=ratio.filter(|v|v.is_finite()&&(0. ..=1.).contains(v));
         let dt=now.saturating_sub(self.last_sample).min(300) as f32;
         self.last_sample=now;
         match underwater {
             Some(true)=>{
                 self.surface=false;self.full_since=None;
                 if let Some(v)=ratio{
                     self.last_valid=now;self.gauge.update(Some(v),Some(1.),1.,now);
                 }else if now.saturating_sub(self.last_valid)>600{*self=Self::default();}
             }
             Some(false)=>{
                 self.last_valid=now;
                 if !self.gauge.known{return;}
                 if !self.surface{
                     self.surface=true;self.native_high=self.gauge.fill;
                     self.native_progress=now;self.full_since=None;
                     if self.gauge.fill>=0.9999{self.full_since=Some(now);}
                     // The first surface sample starts the recovery, never jumps to full.
                     return;
                 }
                 if let Some(t)=self.full_since{
                     if now.saturating_sub(t)>=150{*self=Self::default();}
                     return;
                 }
                 if let Some(v)=ratio{
                     if v>self.native_high+0.001{
                         self.native_high=v;self.native_progress=now;
                     }
                 }
                 // Some builds reset or stop providing breath values at the surface.
                 // Prefer progressing native data, but limit visual recovery to the
                 // approximately 3-second full refill observed in the supplied clip.
                 // A missing/stalled signal is bounded by the same visual rate.
                 let target=if ratio.is_none()||now.saturating_sub(self.native_progress)>=900{1.}else{self.native_high};
                 let v=(self.gauge.fill+dt/3000.).min(target.max(self.gauge.fill)).min(1.);
                 self.gauge.update(Some(v),Some(1.),1.,now);
                 if v>=0.9999{
                     self.gauge.update(Some(1.),Some(1.),1.,now);
                     self.full_since=Some(now);
                 }
             }
             None=>{if now.saturating_sub(self.last_valid)>600{*self=Self::default();}}
         }
     }
     // A visible native oxygen slot owns the middle gauge, including surface recovery.
     // The existing bounded recovery remains only when the native slot is hidden
     // (e.g. original player status disabled) and the breath getter is unavailable.
     pub fn observe_native(&mut self,underwater:Option<bool>,ratio:Option<f32>,slot_visible:bool,now:u64){
         if slot_visible {
             if let Some(v)=ratio.filter(|v|v.is_finite()&&(0. ..=1.).contains(v)){
                 self.last_sample=now;self.last_valid=now;self.surface=underwater==Some(false);
                 self.full_since=None;self.native_high=v;self.native_progress=now;
                 self.gauge.update(Some(v),Some(1.),1.,now);
                 return;
             }
         }
         if !slot_visible&&underwater==Some(false)&&self.gauge.known&&self.gauge.fill>=0.9999{
             if self.full_since.is_none(){self.full_since=Some(now);}
         }
         self.observe(underwater,ratio,now);
     }
     pub fn ratio(&self)->Option<f32>{self.gauge.known.then_some(self.gauge.fill)}
     pub fn icon(&self,now:u64)->(i8,f32){self.gauge.icon(now)}
 }
 // HUD visibility is exclusively driven by gameplay context, not a manual toggle.
 pub fn key_flags(key:u32)->u32{
     let _=key;0
 }
 #[cfg(test)]
 mod oxygen_tests {
     use super::*;
     #[test]fn normal_dive_and_surface(){
         assert_eq!(oxygen_ratio(true,Some(20.),Some(0.)),Some(1.));
         assert_eq!(oxygen_ratio(true,Some(10.),Some(10.)),Some(0.5));
         assert_eq!(oxygen_ratio(true,Some(0.),Some(20.)),Some(0.));
         assert_eq!(oxygen_ratio(false,Some(20.),Some(0.)),None);
     }
     #[test]fn invalid_and_unknown(){
         for (r,c) in [(None,Some(0.)),(Some(0.),Some(0.)),(Some(-1.),Some(10.)),(Some(f32::NAN),Some(10.))]{
             assert_eq!(oxygen_ratio(true,r,c),None);
         }
     }
     #[test]fn oxygen_slot_and_pulse_direction(){
         let mut o=OxygenMeter::default();
         assert_eq!(o.ratio(),None);
         o.observe(Some(true),Some(1.),100);assert_eq!(o.ratio(),Some(1.));assert_eq!(o.icon(100).1,0.);
         o.observe(Some(true),Some(0.7),250);assert_eq!(o.icon(250).0,-1);assert!(o.icon(250).1>0.);
         o.observe(Some(true),Some(0.8),400);assert_eq!(o.icon(400).0,1);assert!(o.icon(400).1>0.);
         o.observe(Some(false),Some(1.),550);assert_eq!(o.ratio(),Some(0.8));
         o.observe(Some(false),Some(1.),700);assert!(o.ratio().unwrap()>0.8&&o.ratio().unwrap()<1.);
         assert_eq!(o.icon(700).0,1);
         o.observe(Some(true),Some(0.4),850);assert_eq!(o.ratio(),Some(0.4));assert_eq!(o.icon(850).0,-1);
     }
     #[test]fn surface_hold_until_full_even_if_native_resets(){
         let mut o=OxygenMeter::default();
         o.observe(Some(false),Some(1.),0);assert_eq!(o.ratio(),None);
         o.observe(Some(true),Some(0.),150);
         o.observe(Some(false),Some(1.),300);assert_eq!(o.ratio(),Some(0.));
         for i in 1..20{o.observe(Some(false),Some(1.),300+i*150);assert!(o.ratio().unwrap()<1.);}
         o.observe(Some(false),Some(1.),3300);assert_eq!(o.ratio(),Some(1.));
         o.observe(Some(false),Some(1.),3450);assert_eq!(o.ratio(),None);
     }
     #[test]fn surface_native_progress_and_missing_fallback(){
         let mut o=OxygenMeter::default();
         o.observe(Some(true),Some(0.25),100);
         o.observe(Some(false),Some(0.25),250);
         o.observe(Some(false),Some(0.27),400);
         assert!((o.ratio().unwrap()-0.27).abs()<0.0001);
         o.observe(Some(false),None,550);assert!(o.ratio().unwrap()>0.27);
         for i in 1..=25{o.observe(Some(false),None,550+i*150);}
         assert_eq!(o.ratio(),None);
     }
     #[test]fn full_dive_and_invalid_status_clear(){
         let mut o=OxygenMeter::default();
         o.observe(Some(true),Some(1.),150);
         o.observe(Some(false),Some(1.),300);assert_eq!(o.ratio(),Some(1.));
         o.observe(Some(false),Some(1.),450);assert_eq!(o.ratio(),None);
         o.observe(Some(true),Some(0.3),600);
         o.observe(None,None,1350);assert_eq!(o.ratio(),None);
     }
     #[test]fn no_mod_keyboard_shortcuts(){
         assert_eq!(key_flags(0x21),0); // Page Up is available to other mods.
         assert_eq!(key_flags(0x22),0); // No manual focus calibration.
         assert_eq!(key_flags(0x7B),0);
         assert_eq!(key_flags(0x1b),0);
         assert_eq!(key_flags(0x4d),0);
         assert!((0..=255).all(|key|key_flags(key)==0));
     }
 }



#[cfg(test)]
mod native_oxygen_regressions {
 use super::*;
 #[test] fn surface_waits_for_native_slot() {
  let mut o=OxygenMeter::default();
  o.observe_native(Some(true),Some(0.3),true,0);
  o.observe_native(Some(false),Some(0.5),true,150);
  assert_eq!(o.ratio(),Some(0.5));
  o.observe_native(Some(false),Some(1.),true,300);
  o.observe_native(Some(false),Some(1.),true,900);
  assert_eq!(o.ratio(),Some(1.));
  o.observe_native(Some(false),Some(1.),false,1050);
  assert_eq!(o.ratio(),Some(1.));
  o.observe_native(Some(false),Some(1.),false,1200);
  assert_eq!(o.ratio(),None);
 }
}

// Atlas pixel rectangles are in source pixels (4x). 2px padding on either side.
// Nearest nominal width minimizes relative corner-radius distortion.
pub fn fill_atlas(w:f32)->(f32,f32){
 const WIDTHS:[u32;10]=[8,12,18,26,36,48,64,80,100,120];
 let mut x=2u32;let mut best=(2.,32.);let mut error=f32::INFINITY;
 for n in WIDTHS {
  let e=(w/n as f32-1.).abs();
  if e<error{error=e;best=(x as f32,(n*4)as f32);}
  x+=n*4+4;
 }
 best
}
#[test]
fn continuous_fill_atlas_keeps_width_and_radius(){
 for i in 1..=1200 {
  let w=i as f32/10.;let (sx,sw)=fill_atlas(w);
  assert!(sx>=2.&&sw>=32.&&sw<=480.);
  if w>=8. {assert!((w/(sw/4.)-1.).abs()<=0.25);}
 }
 assert_eq!(fill_atlas(8.),(2.,32.));assert_eq!(fill_atlas(12.),(38.,48.));
}
