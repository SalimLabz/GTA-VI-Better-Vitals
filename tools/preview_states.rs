// Offline simulation using the production Rust state machine. No game calls.
#[path = "../src/core.rs"] mod core;
use core::*;
fn ramp(t:u64,a:u64,b:u64,x:f32,y:f32)->f32{x+(y-x)*((t.saturating_sub(a) as f32/(b-a) as f32).clamp(0.,1.))}
fn main(){
 let names=["health-loss","health-recovery","stamina-drain","stamina-recovery","focus-drain","focus-recovery","bonus-gain","bonus-drain","bonus-refill","critical-health","armor","adrenaline-on","adrenaline-off","hud-reveal"];
 for name in names {
  let mut gs=[Gauge::default();3];let mut damage=Damage::default();let mut armor=Armor::default();
  let mut adrenaline=Adrenaline::default();let mut reveal=Reveal::default();
  let base=EffectSnapshot{health:Some(100.),stamina:Some(100.),focus_extra:Some(0.),depletion:Some(1.),recharge:Some(1.)};
  let effect=EffectSnapshot{depletion:Some(0.5),..base};
  let mut beat=0;
  let age=if name=="adrenaline-off"{8000}else{0};
  if age>0 {adrenaline.sample(0,Some(2),base);adrenaline.sample(100,Some(1),effect);adrenaline.sample(7000,Some(1),effect);}
  for step in 0..76{
   let t=step*60;let now=t+age;
   let(mut vals,mut maxima)=([100.,100.,100.],[100.,100.,100.]);
   match name{
    "health-loss"=>{vals[0]=if t<900{100.}else if t<2400{53.}else{27.};}
    "health-recovery"=>vals[0]=ramp(t,700,3000,27.,100.),
    "stamina-drain"=>vals[1]=ramp(t,500,3100,100.,20.),
    "stamina-recovery"=>vals[1]=ramp(t,500,3100,20.,100.),
    "focus-drain"=>vals[2]=ramp(t,500,3100,100.,20.),
    "focus-recovery"=>vals[2]=ramp(t,500,3100,20.,100.),
    "bonus-gain"=>{if t>=720{vals=[125.,125.,125.];maxima=[125.;3];}}
    "bonus-drain"=>{maxima=[125.;3];vals=[ramp(t,700,3500,125.,65.);3];}
    "bonus-refill"=>{maxima=[125.;3];vals=[ramp(t,700,3500,64.,125.);3];}
    "critical-health"=>{vals[0]=if t<600{45.}else{14.};beat=t/1200*1200;}
    "armor"=>{armor.sample(Some(if t<400{0.}else{ramp(t,1600,3700,150.,0.)}),Some(150.));}
    _=>{}
   }
   for i in 0..3{gs[i].update(Some(vals[i]),Some(maxima[i]),100.,now);}
   damage.step(&gs[0],60,now);armor.step(60);
   if name=="adrenaline-on" {
    adrenaline.sample(now,Some(if t<720{2}else{1}),if t<720{base}else{effect});
   }else if name=="adrenaline-off"{
    adrenaline.sample(now,Some(1),if t<720{effect}else{base});
   }
   let theme=adrenaline.visual(now);
   let alpha=if name=="hud-reveal"{reveal.step(t>=720&&t<2100,false,false,now)}else{1.};
   print!("{name},{t},{alpha},{},{},{},{},{},{},{},{}",damage.visual,damage.ghost,armor.visual,armor.opacity,theme.gold as u8,theme.sweep,theme.flash,if name=="critical-health"&&t>=600{pulse((t-beat+1150)%1200,1200)}else{0.});
   for g in &gs {let (dir,fl)=g.icon(now);print!(",{},{},{},{},{}",g.fill,g.split,g.bonus(now),dir,fl);}
   println!();
  }
 }
}
