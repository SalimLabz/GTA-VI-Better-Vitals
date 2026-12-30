//! ViceHook 0.18 C ABI, Windows x64 only. All native calls run on its script fiber.
use crate::{core::*,ui::Ui,render_link::{self,Draw,RenderLink}};
use std::cell::RefCell;
use std::{ffi::{c_void,c_char,CString},path::PathBuf,sync::atomic::{AtomicU32,AtomicUsize,Ordering as O},time::Instant};
type Module=*mut c_void;
type Key=extern "C" fn(u32,u16,u8,i32,i32,i32,i32);
type Event=extern "C" fn(*const c_char,*const c_char,*mut c_void);
#[link(name="kernel32")]
extern "system" {fn GetModuleHandleA(n:*const c_char)->Module;fn GetProcAddress(m:Module,n:*const c_char)->*mut c_void;fn GetModuleFileNameW(m:Module,b:*mut u16,n:u32)->u32;}
unsafe fn sym<T:Copy>(n:&[u8])->Option<T>{let m=GetModuleHandleA(b"ViceHook.dll\0".as_ptr().cast());if m.is_null(){return None}let p=GetProcAddress(m,n.as_ptr().cast());if p.is_null()||std::mem::size_of::<T>()!=std::mem::size_of::<Module>(){None}else{Some(std::mem::transmute_copy(&p))}}
macro_rules! api {($($f:ident:$t:ty=$n:literal),+)=>{struct Api{$($f:$t,)+}impl Api{unsafe fn load()->Option<Self>{Some(Self{$($f:sym(concat!($n,"\0").as_bytes())?,)+})}}}}
api!{
 wait:extern "C" fn(u32)="scriptWait",init:extern "C" fn(u64)="nativeInit",push:extern "C" fn(u64)="nativePush64",call:extern "C" fn()->*const u64="nativeCall",
 exists:extern "C" fn(u64)->i32="nativeExists",version:extern "C" fn()->u32="getHookVersion",build:extern "C" fn()->u32="getGameVersion",base:extern "C" fn()->usize="getGameBase",
 log:extern "C" fn(*const c_char)="logLine",view:extern "C" fn()->i32="gameInView",key:extern "C" fn(Key)="keyboardHandlerRegister",
 texture:extern "C" fn(*const c_char)->i32="createTexture",draw:extern "C" fn(i32,f32,f32,f32,f32,f32)="drawImage",preload:extern "C" fn(*const i32,i32)="preloadTextures"
}
const PLAYER:u64=0x6471F11FF69D8A77;const EXISTS:u64=0xD1F0E9882BD42914;const DEAD:u64=0x18AFB44582A4E077;const MODEL:u64=0x6DEF2C9A2589560C;
const HEALTH:u64=0x158C3F087DC97878;const MAX_HEALTH:u64=0x92E8F3C3EA28A89F;const STAMINA:u64=0x76C5574A88A5E358;const MAX_STAMINA:u64=0x49EC11AA34BD501D;
const ARMOR_TOTAL:u64=0x6FC6758E4241EB7C;const ARMOR_MAX_ZONE:u64=0x9B2B5774602469A3;
const INV_ID:u64=0x5C09919CEC2DCB5D;const INV_COUNT:u64=0x0368842118780FA2;const ADRENALINE_ITEM:u64=0x11B52F05;const STAMINA_DEPLETION:u64=0xA65F76A47DA0922A;const STAMINA_RECHARGE:u64=0x09CB540F1897814D;
const UNDERWATER:u64=0xAC66D0CB3FDB7965;const BREATH_REMAINING:u64=0x25E96F6F9C85BA19;const BREATH_CONSUMED:u64=0x086F818A033CB95F;
const LOADING_ACTIVE:u64=0x6F9A64F38E2B40A7; // DLC::GET_IS_LOADING_SCREEN_ACTIVE()->BOOL
const ATTRIBUTE_RANK:u64=0xD6FBF21F5B371DC1;
const ABILITY:u64=0xA062B76B21937A68;const FOCUS:u64=0xCB46515410D66217;
const FOV:u64=0x311391AF095691A5;const AIM:u64=0x46F61F889670BA90;const CINEMA:u64=0xCE552407408387F8;const GAME_CAM:u64=0xB7CB1BED799F158E;const FADED:u64=0x20D007B80AB8D37F;const TIMER:u64=0x582C0998B0981713;
const ITEM:u64=0x390A1492955C235D;const TASK:u64=0x0742F4121381B7F0;
const REQUIRED:[u64;10]=[PLAYER,EXISTS,DEAD,MODEL,HEALTH,MAX_HEALTH,STAMINA,MAX_STAMINA,ABILITY,FOCUS];
static TOGGLE_ENABLED:AtomicU32=AtomicU32::new(1);static MODULE:AtomicUsize=AtomicUsize::new(0);static KEYS:AtomicU32=AtomicU32::new(0);static MENU:AtomicU32=AtomicU32::new(0);static REGISTERED:AtomicU32=AtomicU32::new(0);static SOUND:AtomicU32=AtomicU32::new(0);
static SLOW_OPTIONAL:AtomicU32=AtomicU32::new(0);
extern "C" fn key(k:u32,_:u16,_:u8,_:i32,_:i32,was:i32,up:i32){if was==0&&up==0{match k{0x21=>{if TOGGLE_ENABLED.load(O::Relaxed)!=0{KEYS.fetch_xor(1,O::Relaxed);}},0x22=>{KEYS.fetch_or(4,O::Relaxed);},0x7B=>{KEYS.fetch_or(8,O::Relaxed);},0x1b|0x4d=>{KEYS.fetch_or(2,O::Relaxed);},_=>{}}}}
extern "C" fn opened(_: *const c_char,_:*const c_char,_:*mut c_void){MENU.store(1,O::Relaxed);}
extern "C" fn closed(_: *const c_char,_:*const c_char,_:*mut c_void){MENU.store(0,O::Relaxed);}
#[no_mangle] pub extern "system" fn DllMain(m:Module,reason:u32,_:*mut c_void)->i32 {unsafe{
 if reason==1{MODULE.store(m as usize,O::Relaxed);if let Some(f)=sym::<extern "C" fn(Module,extern "C" fn())>(b"scriptRegister\0"){f(m,run);}}
 else if reason==0{
  render_link::stop_global();
  if REGISTERED.swap(0,O::Relaxed)!=0{if let Some(f)=sym::<extern "C" fn(Key)>(b"keyboardHandlerUnregister\0"){f(key);}}
  if let Some(f)=sym::<extern "C" fn(Module)>(b"scriptUnregister\0"){f(m);}
  // One-shot sounds are automatically stopped by ViceHook on reload.
 }
}1}
thread_local!{static SLOW_LOG:RefCell<Vec<u64>>=RefCell::new(Vec::new());}
impl Api{
 fn raw(&self,id:u64,a:&[u64])->Option<[u64;2]>{
  let t=Instant::now();(self.init)(id);for v in a{(self.push)(*v);}let p=(self.call)();
  let result=if p.is_null(){None}else{Some(unsafe{[*p,*p.add(1)]})};
  let us=t.elapsed().as_micros();
  if us>5000&&SLOW_LOG.with(|v|{let mut seen=v.borrow_mut();if seen.len()>=16||seen.contains(&id){false}else{seen.push(id);true}}){self.message(&format!("BV perf native {id:016X}: {us} us"));}
  result
 }
 fn u(&self,id:u64,a:&[u64])->Option<u64>{self.raw(id,a).map(|v|v[0])}
 fn i(&self,id:u64,a:&[u64])->Option<f32>{self.u(id,a).map(|v|v as i32 as f32)}
 fn f(&self,id:u64,a:&[u64])->Option<f32>{self.u(id,a).map(|v|f32::from_bits(v as u32)).filter(|v|v.is_finite())}
 fn boolean(&self,id:u64,a:&[u64])->Option<bool>{self.u(id,a).map(|v|v as u32!=0)}
 fn message(&self,msg:&str){if let Ok(c)=CString::new(msg){(self.log)(c.as_ptr());}}
}
fn directory()->Option<PathBuf>{let mut b=[0u16;32768];let n=unsafe{GetModuleFileNameW(MODULE.load(O::Relaxed)as Module,b.as_mut_ptr(),b.len()as u32)}as usize;if n==0||n>=b.len(){return None}Some(PathBuf::from(String::from_utf16_lossy(&b[..n])).parent()?.join("BetterVitals"))}
const ASSETS:[&str;75]=["base","critical_fill","critical_icon","loss","notch","critical_join","loss_full","loss_join","boost_flash","boost_flash_join",
 "health_icon","health_fill","health_join","health_bonus","health_bonus_join","health_loss_icon","health_gain_icon",
 "stamina_icon","stamina_fill","stamina_join","stamina_bonus","stamina_bonus_join","stamina_loss_icon","stamina_gain_icon",
 "focus_icon","focus_fill","focus_join","focus_bonus","focus_bonus_join","focus_loss_icon","focus_gain_icon","armor_track","armor_fill",
 "gold_health_icon","gold_health_fill","gold_health_join","gold_health_bonus","gold_health_bonus_join","gold_health_gain_icon",
 "gold_stamina_icon","gold_stamina_fill","gold_stamina_join","gold_stamina_bonus","gold_stamina_bonus_join","gold_stamina_gain_icon",
 "gold_focus_icon","gold_focus_fill","gold_focus_join","gold_focus_bonus","gold_focus_bonus_join","gold_focus_gain_icon",
 "armor_left","armor_body","armor_right",
 "health_sweep_body","health_sweep_right","stamina_sweep_body","stamina_sweep_right","focus_sweep_body","focus_sweep_right","oxygen_fill","oxygen_icon","oxygen_loss_icon","oxygen_gain_icon","focus_flash_right","focus_normal_right","gold_focus_normal_right","focus_bonus_flash_right","health_normal_right","gold_health_normal_right","stamina_normal_right","gold_stamina_normal_right","oxygen_join","oxygen_right","critical_right"];
struct Art([i32;75],RefCell<Vec<Draw>>);
impl Art{
 fn load(a:&Api)->Option<Self>{let mut ids=[0;75];for (i,n) in ASSETS.iter().enumerate(){let p=CString::new(format!("BetterVitals/{}.png",n)).ok()?;ids[i]=(a.texture)(p.as_ptr());if ids[i]<0{a.message(&format!("Better Vitals: cannot load {n}"));return None}}(a.preload)(ids.as_ptr(),75);Some(Self(ids,RefCell::new(Vec::with_capacity(64))))}
 #[inline] fn draw(&self,_a:&Api,id:usize,x:f32,y:f32,w:f32,h:f32,alpha:f32){let alpha=if matches!(id,11..=14|18..=21|25..=28|32|34..=37|40..=43|46..=49|51..=60|65|66|68..=73){alpha*0.90}else{alpha};if w>0.&&alpha>0.005{self.1.borrow_mut().push(Draw{id:id as u32,x,y,w,h,alpha});}}
 fn cap(&self,a:&Api,body:usize,cap:usize,x:f32,y:f32,w:f32,h:f32,alpha:f32){let r=w.min(if matches!(cap,3|8|13|20|27|36|42|48|55|57|59|64..=71|73|74){4.}else{2.});self.draw(a,body,x,y,w-r,h,alpha);self.draw(a,cap,x+w-r,y,r,h,alpha);}
 fn frame(&self,a:&Api,g:&[Gauge;3],d:&Damage,display:[f32;2],armor:&Armor,oxygen:&OxygenMeter,oxygen_display:f32,now:u64,hud_alpha:f32,beat:Option<u64>,theme:ThemeVisual){
  self.1.borrow_mut().clear();
  let (shift,armor_y,armor_h)=armor_layout(armor.opacity);
  let fill_y=1056.-shift;
  let icon_y=1055.-shift;
  let alpha=hud_alpha*theme.flash;
  self.draw(a,0,34.,1054.-shift,299.,21.,hud_alpha);
  for i in 0..3{
   let (x,w)=[(35.,119.),(154.,89.),(243.,89.)][i];
   if i==1{
    if oxygen.ratio().is_some(){
     let r=oxygen_display;
     if r>=0.99999{self.draw(a,60,x,fill_y,w*r,17.,hud_alpha);}else{self.cap(a,72,73,x,fill_y,w*r,17.,hud_alpha);}
     let cx=x+w*0.5-9.5;
     self.draw(a,61,cx,icon_y,19.,19.,hud_alpha);
     let (dir,f)=oxygen.icon(now);
     self.draw(a,if dir<0{62}else{63},cx,icon_y,19.,19.,hud_alpha*f);
     continue;
    }
   }
   let normal=10+7*i;let gold=33+6*i;
   let j=if theme.gold&&theme.sweep>=1.{gold}else{normal};
   let v=if i==0{d.visual}else{display[i-1]};let split=g[i].split;let trail=i==0&&g[i].known&&(d.ghost-v)*w>0.35;
   if trail{if v>0.{self.cap(a,7,3,x+w*v,fill_y,w*(d.ghost-v),17.,alpha);}else{self.draw(a,6,x,fill_y,w*d.ghost,17.,alpha);}}
   if g[i].known&&v>0.{
    if theme.gold&&theme.sweep>0.&&theme.sweep<1. {
     // Replace (rather than overlay) the already-filled area from left to right.
     // The neutral remainder starts with a flat join to avoid transparent seams.
     let wipe=v*theme.sweep;
     let base=v.min(split);
     let gb=wipe.min(base);
     self.draw(a,gold+2,x,fill_y,w*gb,17.,alpha);
     let rest=w*(base-gb);
     if rest>0. {
      let bx=x+w*gb;let body=54+2*i;
      if v>split||trail{self.draw(a,body,bx,fill_y,rest,17.,alpha);}
      else{self.cap(a,body,body+1,bx,fill_y,rest,17.,alpha);}
     }
     if v>split{
      let bx=x+w*split;let bw=w*(v-split);
      let gp=w*(wipe-split).max(0.);
      self.draw(a,gold+4,bx,fill_y,gp,17.,alpha);
      if trail{self.draw(a,normal+4,bx+gp,fill_y,bw-gp,17.,alpha);}
      else{self.cap(a,normal+4,normal+3,bx+gp,fill_y,bw-gp,17.,alpha);}
     }
    }else if v>split {
     self.draw(a,j+2,x,fill_y,w*split,17.,alpha);let bx=x+w*split;let bw=w*(v-split);
     if trail{self.draw(a,j+4,bx,fill_y,bw,17.,alpha);}else{self.cap(a,j+4,j+3,bx,fill_y,bw,17.,alpha);}
    }else if trail{self.draw(a,j+2,x,fill_y,w*v,17.,alpha);}
    else if v>=0.99999{self.draw(a,j+1,x,fill_y,w*v,17.,alpha);}
    else{
     // Consistent 4px end geometry, independent of the current fill length.
     let right=if j==gold{[69,71,66][i]}else{[68,70,65][i]};
     self.cap(a,j+2,right,x,fill_y,w*v,17.,alpha);
    }
    if v>split {
     let bx=x+w*split;let bw=w*(v-split);let f=g[i].bonus(now)*alpha;
     if trail{self.draw(a,9,bx,fill_y,bw,17.,f);}else{self.cap(a,9,67,bx,fill_y,bw,17.,f);}
    }
   }
   let warning=if i==0&&g[i].known&&g[i].ratio>0.&&g[i].ratio<=0.2 {beat.map(|b|pulse((now-b+1150)%1200,1200))}else{None};
   if let Some(p)=warning{if trail{self.draw(a,5,x,fill_y,w*v,17.,hud_alpha*p);}else{self.cap(a,5,74,x,fill_y,w*v,17.,hud_alpha*p);}}
   if g[i].known{if let Some(nx)=bonus_notch_x(x,w,split){self.draw(a,4,nx,fill_y,BONUS_NOTCH_WIDTH,17.,alpha);}}
   let cx=x+w*0.5-9.5;let icon_gold=theme.gold&&theme.sweep>=0.5;
   let icon=if icon_gold{gold}else{normal};
   self.draw(a,icon,cx,icon_y,19.,19.,alpha*if g[i].known{1.}else{0.42});
   if let Some(p)=warning{self.draw(a,2,cx,icon_y,19.,19.,hud_alpha*p);}
   else{let (dir,f)=g[i].icon_for(now,i==0);self.draw(a,if dir<0{normal+5}else if icon_gold{gold+5}else{normal+6},cx,icon_y,19.,19.,if dir<0{hud_alpha*f}else{alpha*f});}
  }
  // 6px outlined armor strip with a dedicated gap and fixed radius ends.
  // Alpha controls the small vertical reservation; no radar coordinate is changed.
  let aa=hud_alpha*armor.opacity;
  if aa>0.005 {
   self.draw(a,31,35.5,armor_y,118.,armor_h,aa);
   let w=116.*armor.visual;let y=armor_y+armor_h/6.;let h=armor_h*2./3.;let x=36.5;
   if w>0.&&w<=4. {self.draw(a,32,x,y,w,h,aa);}
   else if w>4. {
    self.draw(a,51,x,y,2.,h,aa);
    self.draw(a,52,x+2.,y,w-4.,h,aa);
    self.draw(a,53,x+w-2.,y,2.,h,aa);
   }
  }
 }
 fn replay(&self,a:&Api,alpha:f32){
  for d in self.1.borrow().iter(){if d.alpha*alpha>0.005{(a.draw)(self.0[d.id as usize],d.x/1920.,d.y/1080.,d.w/1920.,d.h/1080.,d.alpha*alpha);}}
 }
}
type Play=extern "C" fn(*const c_char,f32,i32)->u32;type Stop=extern "C" fn(u32);type Volume=extern "C" fn(u32,f32);
struct Audio{api:Option<(Play,Stop,Volume)>,beat:Option<u64>,recover:Option<u64>,last_vol:u64}
impl Audio{
 fn new(enabled:bool)->Self{let api=if enabled{unsafe{sym::<Play>(b"audioPlay\0").zip(sym::<Stop>(b"audioStop\0")).zip(sym::<Volume>(b"audioVolume\0")).map(|((p,s),v)|(p,s,v))}}else{None};Self{api,beat:None,recover:None,last_vol:0}}
 fn stop(&mut self){let id=SOUND.swap(0,O::Relaxed);if id!=0{if let Some((_,s,_))=self.api{s(id);}}}
 fn reset(&mut self){self.stop();self.beat=None;self.recover=None;}
 fn step(&mut self,ratio:f32,now:u64){if ratio<=0.{self.reset();return}if ratio<=0.2{if self.recover.is_some(){self.reset();}}else if self.beat.is_none(){return}else if self.recover.is_none(){self.recover=Some(now);}
  let t=self.recover.map(|r|((now-r)as f32/2000.).min(1.)).unwrap_or(0.);if t>=1.{self.reset();return}let gain=1.-t*t*(3.-2.*t);
  if self.beat.map_or(true,|b|now-b>=1200){self.stop();self.beat=Some(now);if let Some((p,_,_))=self.api{let id=p(b"BetterVitals/heartbeat.wav\0".as_ptr().cast(),gain,0);SOUND.store(id,O::Relaxed);if id==0{self.api=None;}}}
  else if t>0.&&now-self.last_vol>=50{self.last_vol=now;if let Some((_,_,v))=self.api{let id=SOUND.load(O::Relaxed);if id!=0{v(id,gain);}}}
 }
}
#[derive(Default)] struct Context{inspect:Latch,cam:Latch,free_fov:Option<f32>,entry_fov:Option<f32>,fov_at:u64,game_time:Option<u64>,changed:u64,black:bool,cinema:bool,paused:bool}
impl Context{
 fn sample(&mut self,a:&Api,p:[u64;2],now:u64,optional:&[bool;6],stable:bool,ui_busy:bool){
  if optional[0]{self.black=a.boolean(FADED,&[])==Some(true);}
  let game=if optional[1]{a.boolean(GAME_CAM,&[])}else{None};
  let cinema=if optional[2]{a.boolean(CINEMA,&[])}else{None};self.cinema=cinema==Some(true);
  self.cam.step(game.map(|v|!v),now,250,1000);
  if optional[3]{if let Some(t)=a.u(TIMER,&[]).map(|v|v as u32 as u64){if self.game_time!=Some(t){self.changed=now;self.game_time=Some(t);}self.paused=now.saturating_sub(self.changed)>=350;}}
  if !stable{return}
  let state=if optional[4]{a.u(ITEM,&p).map(|v|v as u32)}else{None};
  if state==Some(0x949C9049){
   if !self.inspect.active{let f=a.f(FOV,&[]);self.entry_fov=f.filter(|f|self.free_fov.is_some_and(|b|(f-b).abs()>=1.5)&&now.saturating_sub(self.fov_at)<3000);}
   self.inspect.step(Some(true),now,850,5000);
  }else if self.inspect.active{
   let task=if optional[5]{a.boolean(TASK,&[p[0],p[1],0])}else{None};
   let hold=state==Some(0)&&now.saturating_sub(self.inspect.last_evidence())<2000&&self.entry_fov.is_some_and(|e|a.f(FOV,&[]).is_some_and(|v|(e-v).abs()<=1.)&&a.boolean(AIM,&[])==Some(false));
   let actual=state.is_some_and(|v|v!=0)||task==Some(true);
   let evidence=if actual{Some(true)}else if hold{None}else if state==Some(0){Some(false)}else{None};
   self.inspect.step(evidence,now,850,5000);if !self.inspect.active{self.entry_fov=None;}
  }else if state==Some(0)&&!ui_busy&&!self.cinema&&!self.cam.active&&now>=self.fov_at+1000{self.free_fov=a.f(FOV,&[]);self.fov_at=now;}
  // Neither dialogue nor RMB is a reliable radar-hide signal.
 }
}
// Observed maximum changes require continuous, boost-free evidence before promotion.
#[derive(Clone,Copy,Default)]struct Baseline{model:u64,health:f32,stamina:f32,focus:f32,focus_confirmed:bool,ranks:[Option<i32>;2]}
struct Cal{rows:[Baseline;8],legacy:[Baseline;8],dir:PathBuf,dirty:bool,last_save:u64,refill:FocusCapacity,last:[f32;3],blocked_until:u64}
fn calibration_rows(path:&std::path::Path)->[Baseline;8]{
 let mut rows=[Baseline::default();8];
 if let Ok(text)=std::fs::read_to_string(path){for (i,l) in text.lines().take(8).enumerate(){let v:Vec<_>=l.split_whitespace().collect();if matches!(v.len(),4|5|7){if let (Ok(model),Ok(h),Ok(st),Ok(f))=(v[0].parse::<u64>(),v[1].parse::<f32>(),v[2].parse::<f32>(),v[3].parse::<f32>()){if model!=0&&[h,st,f].iter().all(|v|v.is_finite()&&*v>=0.&&*v<=10000.){rows[i]=Baseline{model,health:h,stamina:st,focus:f,focus_confirmed:v.get(4)==Some(&"1"),ranks:[v.get(5),v.get(6)].map(|x|x.and_then(|t|t.parse::<i32>().ok()).filter(|r|(0..=100).contains(r)))};}}}}}rows
}
// 2.2.9's installed updater preserves older files but did not yet know
// calibration-v229.txt. On a direct 2.2.9 upgrade, recover the newest
// manager-owned backup, only when the current calibration file is absent.
fn recover_229(dir:&std::path::Path)->Option<PathBuf>{
 let root=dir.parent()?.parent()?.join("BetterVitals-Backups");
 let newest=std::fs::read_dir(root).ok()?.filter_map(Result::ok)
  .filter(|e|e.file_type().is_ok_and(|t|t.is_dir())).map(|e|e.path()).max()?;
 let assets=newest.join("BetterVitals");
 let marker=std::fs::read_to_string(assets.join("bettervitals-install.json")).ok()?;
 if !marker.contains("2.2.9")||!marker.contains("gta-vi-better-vitals"){return None}
 let path=assets.join("calibration-v229.txt");
 calibration_rows(&path).iter().any(|r|r.model!=0).then_some(path)
}
impl Cal{
 fn new(dir:PathBuf)->Self{
  let legacy=calibration_rows(&dir.join("calibration.txt"));
  let fresh=!dir.join("calibration-v2212.txt").is_file();let old229=dir.join("calibration-v229.txt").is_file();
  let old221=dir.join("calibration-v221.txt").is_file();
  let recovered=if fresh&&!old229{recover_229(&dir)}else{None};
  let source=recovered.clone().unwrap_or_else(||dir.join(if !fresh{"calibration-v2212.txt"}else if old229{"calibration-v229.txt"}else if old221{"calibration-v221.txt"}else{"calibration-v22.txt"}));
  let mut rows=calibration_rows(&source);
  if fresh&&!old229&&!old221&&recovered.is_none(){for row in rows.iter_mut().filter(|r|r.model!=0&&((r.focus-10.).abs()<0.01||r.focus==0.)){if let Some(old)=legacy.iter().find(|r|r.model==row.model&&r.focus>0.&&(r.focus-10.).abs()>0.01){row.focus=old.focus;}}}
  Self{rows,legacy,dir,dirty:fresh,last_save:0,refill:FocusCapacity::default(),last:[0.,0.,10.],blocked_until:0}
 }
 fn reset_focus(&mut self){self.refill=FocusCapacity::default();self.last=[0.,0.,10.];self.blocked_until=0;}
 fn bases(&mut self,model:u64,max:[Option<f32>;2],focus:Option<f32>,boost:bool,confirm:bool,now:u64,ranks:[Option<i32>;2],focus_boost:bool)->[f32;3]{
  let i=self.rows.iter().position(|v|v.model==model).or_else(||self.rows.iter().position(|v|v.model==0)).unwrap_or(0);let r=&mut self.rows[i];
  if r.model!=model{let prior=self.legacy.iter().find(|v|v.model==model&&v.focus>0.).map(|v|v.focus).unwrap_or(10.);*r=Baseline{model,focus:prior,..Baseline::default()};self.dirty=true;}
  if boost{self.blocked_until=now+15_000;}
  let blocked=boost||now<self.blocked_until;
  for (j,(base,m)) in [(&mut r.health,max[0]),(&mut r.stamina,max[1])].into_iter().enumerate(){if observe_native_base(base,&mut r.ranks[j],m,ranks[j],blocked){self.dirty=true;}}
  if r.focus<=0.{r.focus=10.;}
  // No static upward learning for Focus: a long boost is not progression.
  if self.refill.observe(&mut r.focus,focus,blocked||(focus_boost&&!confirm),confirm,now){
   self.dirty=true;r.focus_confirmed=confirm;
  }
  self.last=[r.health,r.stamina,r.focus];self.last
 }
 fn save(&mut self,now:u64){if self.dirty&&now-self.last_save>=5000{self.last_save=now;let t=self.rows.iter().filter(|v|v.model!=0).map(|r|format!("{} {} {} {} {} {} {}\n",r.model,r.health,r.stamina,r.focus,r.focus_confirmed as u8,r.ranks[0].unwrap_or(-1),r.ranks[1].unwrap_or(-1))).collect::<String>();if std::fs::write(self.dir.join("calibration-v2212.txt"),t).is_ok(){self.dirty=false;}}}
}
#[derive(Default)]
struct ArmorProbe {
    next_total:u64, next_zone:u64, refresh:u64, slot:usize, scanning:bool,
    total:Option<f32>, maxima:[Option<f32>;6], cap:Option<f32>,
}
impl ArmorProbe {
    fn sample(&mut self,a:&Api,p:[u64;2],now:u64,armor:&mut Armor){
        // Current total is verified in the alpha.4 gameplay log. Do not poll
        // per-zone values; only refresh maxima incrementally while protected.
        if now>=self.next_total {
            let old=self.total;
            self.total=a.f(ARMOR_TOTAL,&p).filter(|v|(0. ..=60000.).contains(v));
            self.next_total=now+if self.total.is_some_and(|v|v>0.){150}else{350};
            match self.total {
                Some(0.)=>{self.cap=None;self.scanning=false;self.slot=0;armor.sample(Some(0.),None);}
                Some(v) if v>0.=>{
                    if old.is_none_or(|o|o<=0.) || self.cap.is_some_and(|c|v>c+0.01) {
                        self.cap=None;self.scanning=false;self.refresh=now;
                    }
                    if !self.scanning && now>=self.refresh {
                        self.maxima=[None;6];self.slot=0;self.scanning=true;self.next_zone=now;
                    }
                    if let Some(cap)=self.cap {armor.sample(Some(v),Some(cap));}
                    else {armor.sample(None,None);}
                }
                _=>{self.cap=None;self.scanning=false;armor.sample(None,None);}
            }
        } else if self.scanning && now>=self.next_zone {
            self.maxima[self.slot]=a.f(ARMOR_MAX_ZONE,&[p[0],p[1],self.slot as u64]);
            self.slot+=1;self.next_zone=now+100;
            if self.slot==6 {
                self.cap=self.total.and_then(|v|armor_capacity(v,self.maxima));
                armor.sample(self.total,self.cap);
                self.scanning=false;self.refresh=now+2000;
            }
        }

    }
    fn pause(&mut self){if self.scanning{self.scanning=false;self.refresh=0;}}
}

// Session-wide guard: do not retry an optional native after a measured slow call,
// even after a character swap. Cannot interrupt the first in-flight call.
// Keep the original result from that call if valid.
// Aggregate timing across entire script ticks; individual native timers alone
// cannot identify a costly group, UI read or render submission.
#[derive(Default)]
struct TickPerf{next:u64,n:u64,sum:[u128;6],max:[u128;6],slow:u64,reports:u8}
impl TickPerf{
 fn record(&mut self,a:&Api,now:u64,values:[u128;6]){
  self.n+=1;for(i,v)in values.into_iter().enumerate(){self.sum[i]+=v;self.max[i]=self.max[i].max(v);}
  if values[0]>=5000{self.slow+=1;}
  if self.next==0{self.next=now+15000;}
  if now>=self.next&&self.reports<24{
   let avg=self.sum.map(|v|v/self.n.max(1)as u128);
   a.message(&format!("BV perf tick us: n={} avg={avg:?} max={:?} over5ms={} (total,ui,context,vitals,armor,draw_io)",self.n,self.max,self.slow));
   self.n=0;self.sum=[0;6];self.max=[0;6];self.slow=0;self.next=now+15000;self.reports+=1;
  }
 }
}
fn guarded_optional<T>(a:&Api,bit:u32,name:&str,call:impl FnOnce()->Option<T>)->Option<T>{
    if SLOW_OPTIONAL.load(O::Relaxed)&bit!=0{return None}
    let start=Instant::now();
    let result=call();
    let us=start.elapsed().as_micros();
    if us>5000&&SLOW_OPTIONAL.fetch_or(bit,O::Relaxed)&bit==0{
        a.message(&format!("BV perf: {name} took {us} us; suspended until restart"));
    }
    result
}
#[derive(Default)]
struct AdrenalineProbe{
    next:u64, inventory:Option<u64>, state:Adrenaline,
    slot:u8, count:Option<i32>, depletion:Option<f32>, recharge:Option<f32>,
}
impl AdrenalineProbe {
    fn sample(&mut self,a:&Api,p:[u64;2],now:u64,max:[Option<f32>;2],focus:Option<f32>,base:f32,support:[bool;4]){
        if now<self.next{return}
        // Spread the same existing reads across separate samples, instead of
        // synchronously querying inventory and both stamina multipliers in one frame.
        match self.slot{
            0=>{
                if self.inventory.is_none()&&support[0] {
                    self.inventory=guarded_optional(a,1,"INV_ID",||a.u(INV_ID,&p)).map(|v|v as u32 as u64).filter(|v|*v!=0&&*v!=0xffffffff);
                    self.slot=1;self.next=now+75;return
                }
                self.slot=1;
            }
            _=>{}
        }
        match self.slot{
            1=>{
                self.count=if support[1]{self.inventory.and_then(|id|guarded_optional(a,2,"INV_COUNT",||a.u(INV_COUNT,&[id,ADRENALINE_ITEM,0]))).map(|v|v as i32).filter(|v|(0..=10000).contains(v))}else{None};
                self.slot=2;self.next=now+75;
            }
            2=>{
                self.depletion=if support[2]{guarded_optional(a,4,"STAMINA_DEPLETION",||a.f(STAMINA_DEPLETION,&p))}else{None};
                self.slot=3;self.next=now+75;
            }
            _=>{
                self.recharge=if support[3]{guarded_optional(a,8,"STAMINA_RECHARGE",||a.f(STAMINA_RECHARGE,&p))}else{None};
                let snap=EffectSnapshot{health:max[0],stamina:max[1],focus_extra:focus.map(|v|(v-base).max(0.)),depletion:self.depletion,recharge:self.recharge};
                self.state.sample(now,self.count,snap);
                self.slot=0;self.next=now+750;
            }
        }
    }
}

// Draw the English notice directly from the verified receipt. This works even
// when the preceding version of AutoUpdate.ps1 produced a French PNG.
type NoticeRect=extern "C" fn(f32,f32,f32,f32,u32);
type NoticeText=extern "C" fn(*const c_char,f32,f32,f32,u32,i32,i32);
type NoticeFont=extern "C" fn(*const c_char,i32,i32)->i32;
struct UpdateNotice {texture:Option<i32>,draw_api:Option<(NoticeRect,NoticeText,i32)>,version:CString,start:Option<u64>,receipt:PathBuf}
impl UpdateNotice {
 fn load(a:&Api,dir:&std::path::Path)->Option<Self>{
  let receipt=dir.join("update-notice.txt");
  let text=std::fs::read_to_string(&receipt).ok()?;
  let mut v=text.split_whitespace();let old=v.next()?;let new=v.next()?;
  let parts=old.split('.').collect::<Vec<_>>();
  if old==new||new!=env!("CARGO_PKG_VERSION")||v.next().is_some()||!(2..=4).contains(&parts.len())||old.len()>20||parts.iter().any(|p|p.is_empty()||!p.bytes().all(|b|b.is_ascii_digit())){return None}
  let version=CString::new(format!("v{old}  →  v{new}")).ok()?;
  let draw_api=unsafe{sym::<NoticeRect>(b"drawRect\0").zip(sym::<NoticeText>(b"drawTextFont\0"))}.map(|(r,t)|{
   let font=unsafe{sym::<NoticeFont>(b"createFont\0")}.map(|f|f(b"Segoe UI\0".as_ptr().cast(),700,0)).filter(|n|*n>=0).unwrap_or(2);
   (r,t,font)
  });
  let texture=if draw_api.is_none(){
   if !dir.join("update-notice.png").is_file(){return None}
   let path=CString::new("BetterVitals/update-notice.png").ok()?;
   let t=(a.texture)(path.as_ptr());if t<0{return None}
   (a.preload)(&t,1);Some(t)
  }else{None};
  Some(Self{texture,draw_api,version,start:None,receipt})
 }
 fn draw(&mut self,a:&Api,now:u64,visible:bool)->bool{
  if !visible{if self.start.is_some_and(|t|now.saturating_sub(t)>=6500){let _=std::fs::remove_file(&self.receipt);return true}return false}
  let start=*self.start.get_or_insert(now);
  let dt=now.saturating_sub(start);
  if dt>=6500{let _=std::fs::remove_file(&self.receipt);return true}
  let alpha=(dt as f32/250.).min(1.).min((6500-dt)as f32/350.);
  if let Some((rect,text,font))=self.draw_api{
   let color=|rgb:u32,a:f32|(rgb<<8)|((a*alpha*255.).round() as u32);
   rect(0.745,0.060,0.235,0.078,color(0x13171D,0.88));
   rect(0.745,0.060,0.003,0.078,color(0x5BC99C,1.));
   text(b"Better Vitals updated successfully\0".as_ptr().cast(),0.758,0.070,0.018,color(0xEBEFF3,1.),0,font);
   text(self.version.as_ptr(),0.758,0.104,0.021,color(0x5BC99C,1.),0,font);
  }else if let Some(t)=self.texture{(a.draw)(t,1480./1920.,65./1080.,370./1920.,82./1080.,alpha);}
  false
 }
}
extern "C" fn run(){
 let Some(a)=(unsafe{Api::load()})else{return};
 if (a.version)()<0x001200||(a.build)()!=1794606036||REQUIRED.iter().any(|id|(a.exists)(*id)==0){a.message("Better Vitals: unsupported hook or game build; not started.");return}
 let Some(dir)=directory()else{return};let Some(art)=Art::load(&a)else{return};
 crate::updater::start(&dir);
 let mut notice=UpdateNotice::load(&a,&dir);
 let renderer=RenderLink::new(&dir);let mut legacy_radar=if renderer.is_none(){Some(crate::radar_link::RadarLink::new(&dir))}else{None};let mut soft_filter=SoftVisibility::default();let mut prior_radar=0;let mut prior_external=false;
 let settings=std::fs::read_to_string(dir.join("settings.ini")).unwrap_or_default();
 let enabled=!settings.lines().any(|l|l.trim()=="heartbeat=0");
 TOGGLE_ENABLED.store(toggle_enabled(&settings) as u32,O::Relaxed);
 let mut audio=Audio::new(enabled);let mut cal=Cal::new(dir.clone());let mut ui=Ui::new((a.base)(),(a.build)());let mut cx=Context::default();let mut survey=crate::dialogue::DialogueSurvey::new(dir.clone());
 let subtitle_count=unsafe{sym::<extern "C" fn()->i32>(b"hudSubtitleCount\0")};
 // ViceHook current SDK declares 0x6BB86CE0A5ECA795(BOOL), with names differing from the local catalogue.
 // Read both documented boolean argument variants; no interpretation or HUD decision.
 let conversation_supported=(a.exists)(0x6BB86CE0A5ECA795)!=0;
 let optional=[FADED,GAME_CAM,CINEMA,TIMER,ITEM,TASK].map(|id|(a.exists)(id)!=0);
 if [FOV,AIM].iter().any(|id|(a.exists)(*id)==0){a.message("Better Vitals: context natives missing; not started.");return}
 (a.key)(key);REGISTERED.store(1,O::Relaxed);
 unsafe{if let Some(sub)=sym::<extern "C" fn(Module,*const c_char,Event,*mut c_void)->u32>(b"eventSubscribe\0"){sub(MODULE.load(O::Relaxed)as Module,b"menu_opened\0".as_ptr().cast(),opened,std::ptr::null_mut());sub(MODULE.load(O::Relaxed)as Module,b"menu_closed\0".as_ptr().cast(),closed,std::ptr::null_mut());}}
 a.message(if ui.supported(){"GTA VI Better Vitals 2.1.7 loaded (UI signature verified)."}else{"GTA VI Better Vitals Rust: UI signature mismatch; native fallback only."});
 let start=Instant::now();let mut active=true;let mut reveal=Reveal::default();let mut gauges=[Gauge::default();3];let mut damage=Damage::default();let mut focus_visual=MeterVisual::default();let mut stamina_visual=MeterVisual::default();let mut oxygen_visual=MeterVisual::default();
 let mut armor=Armor::default();let armor_supported=[ARMOR_TOTAL,ARMOR_MAX_ZONE].iter().all(|id|(a.exists)(*id)!=0);
 let adrenaline_supported=[INV_ID,INV_COUNT,STAMINA_DEPLETION,STAMINA_RECHARGE].map(|id|(a.exists)(id)!=0);let mut adrenaline=AdrenalineProbe::default();
 let mut armor_probe=ArmorProbe::default();let mut oxygen=OxygenMeter::default();let mut next_oxygen=0;let mut oxygen_supported=[UNDERWATER,BREATH_REMAINING,BREATH_CONSUMED].into_iter().all(|id|(a.exists)(id)!=0);let mut oxygen_diag=0;let mut oxygen_diag_next=0;let mut oxygen_was=false;
 a.message(&format!("Better Vitals Armor: native availability total_and_max={}",armor_supported));
 a.message(&format!("Better Vitals Adrenaline: native availability {:?}",adrenaline_supported));
 let diag=std::fs::read_to_string(dir.join("settings.ini")).map(|s|!s.lines().any(|l|l.trim()=="radar_diagnostic=0")).unwrap_or(true);let mut previous_ui=None;let mut diag_count=0;let mut diag_next=0;let mut focus_diag=None;
 let mut ranked=RankedFocus::default();let mut next_rank=0;let mut native_ranks=[None;2];let mut next_native_rank=0;
 let mut rank_enabled=(a.exists)(ATTRIBUTE_RANK)!=0&&std::fs::read_to_string(dir.join("settings.ini")).map(|s|!s.lines().any(|l|l.trim()=="focus_rank=0")).unwrap_or(true);
 let mut native_rank_enabled=(a.exists)(ATTRIBUTE_RANK)!=0;
 let mut rank_diag=None;let mut rank_diag_count=0;
 let mut health_session=HealthSession::default();
 let mut loading_enabled=(a.exists)(LOADING_ACTIVE)!=0;let mut loading=None;let mut next_loading=0;let mut startup=StartupGate::default();
 a.message(&format!("BV health session tracking active; loading native={loading_enabled}"));
 a.message(&format!("BV Focus: rank-33 capacity reader enabled={rank_enabled}"));
 let mut perf=TickPerf::default();let mut p=[0u64;2];let mut model=0;let mut stable_at=0;let mut valid=false;let mut last=0;let mut next_context=0;let mut next_sample=0;let mut next_max=0;let mut max=[None;2];let mut prehide=0;let mut confirm_until=0;
 loop{
  let tick_start=Instant::now();
  let now=start.elapsed().as_millis()as u64;let dt=now.saturating_sub(last);last=now;
  let keys=KEYS.swap(0,O::Relaxed);
  if keys&1!=0{cal.reset_focus();ranked=RankedFocus::default();next_rank=0;native_ranks=[None;2];next_native_rank=0;rank_diag=None;max=[None;2];health_session=HealthSession::default();next_max=0;active=!active;audio.reset();reveal=Reveal::default();gauges=[Gauge::default();3];damage=Damage::default();focus_visual=MeterVisual::default();stamina_visual=MeterVisual::default();oxygen_visual=MeterVisual::default();armor=Armor::default();armor_probe=ArmorProbe::default();oxygen=OxygenMeter::default();next_oxygen=0;oxygen_was=false;adrenaline=AdrenalineProbe::default();next_context=0;next_sample=0;}
  if keys&2!=0{prehide=now+800;}
  if keys&4!=0{confirm_until=now+1500;}
  if !active{if let Some(r)=&renderer{r.publish(0,&[]);}if let Some(r)=&mut legacy_radar{r.tick(now);}if survey.running(){a.message(&survey.stop(now,"mod_disabled",[false;3]));}(a.wait)(30);continue;}
  let ui_start=Instant::now();ui.tick(now);let ui_us=ui_start.elapsed().as_micros();
  let context_start=Instant::now();
  if now>=next_context {
   next_context=now+125;
   let new=a.raw(PLAYER,&[]).unwrap_or([0;2]);let good=new!=[0;2]&&a.boolean(EXISTS,&new)==Some(true)&&a.boolean(DEAD,&new)==Some(false);
   if new!=p||!good{if !startup.ready(){loading=None;next_loading=0;}confirm_until=0;p=new;stable_at=now;valid=false;model=0;gauges=[Gauge::default();3];damage=Damage::default();focus_visual=MeterVisual::default();stamina_visual=MeterVisual::default();oxygen_visual=MeterVisual::default();armor=Armor::default();armor_probe=ArmorProbe::default();oxygen=OxygenMeter::default();next_oxygen=0;oxygen_was=false;adrenaline=AdrenalineProbe::default();cx=Context::default();cal.reset_focus();ranked=RankedFocus::default();next_rank=0;native_ranks=[None;2];next_native_rank=0;rank_diag=None;audio.reset();reveal=Reveal::default();max=[None;2];health_session=HealthSession::default();next_max=0;next_sample=0;}
   if good&&now.saturating_sub(stable_at)>=1000{if model==0{model=a.u(MODEL,&p).unwrap_or(0) as u32 as u64;next_max=0;}valid=model!=0;}
   cx.sample(&a,p,now,&optional,good,ui.hard||ui.soft);
  }
  let context_us=context_start.elapsed().as_micros();
  let mut wheel=ui.wheel;
  let blocking=!valid||MENU.load(O::Relaxed)!=0||now<prehide||ui.explicit_hard||cx.black||cx.cinema;
  let (mut hard,mut soft)=hud_visibility(blocking,ui.hard||ui.soft||cx.cam.active||cx.paused,cx.inspect.active,wheel);
  soft=soft_filter.step(soft,hard,wheel,now);
  let fallback_hidden=hard||soft;
  let (healthy,external,mut visual_radar)=renderer.as_ref().map(|r|r.status()).unwrap_or((false,false,0));
  if healthy{legacy_radar=None;}else if now>5000&&legacy_radar.is_none(){legacy_radar=Some(crate::radar_link::RadarLink::new(&dir));}
  if let Some(r)=&mut legacy_radar{visual_radar=r.tick(now);}
  if external!=prior_external{a.message(if external{"BV independent renderer ready"}else{"BV independent renderer unavailable; native overlay fallback"});prior_external=external;}
  if visual_radar!=prior_radar{a.message(&format!("BV visual radar: {visual_radar} (0 unavailable, 1 hidden, 2 visible, 3 radio)"));prior_radar=visual_radar;}
  if visual_radar==3{wheel=false;hard=blocking;soft=true;}else if !wheel && visual_radar!=0{hard=blocking;soft=visual_radar==1;}
  if diag&&diag_count<240&&now>=diag_next {let current=(ui.observed,blocking,soft,wheel,cx.inspect.active);if previous_ui!=Some(current){a.message(&format!("BV radar diagnostic: {:?} blocking={} generic={} wheel={} item={}",current.0,blocking,soft,wheel,current.4));previous_ui=Some(current);diag_count+=1;diag_next=now+250;}}
  let visible=(a.view)()!=0;
  let survey_context=[wheel,blocking,soft];
  let survey_safe=visible&&valid&&MENU.load(O::Relaxed)==0;
  if survey.running()&&!survey_safe{a.message(&survey.stop(now,"context_lost",survey_context));}
  if keys&8!=0{
   if survey_safe&&(subtitle_count.is_some()||conversation_supported){a.message(&survey.press(now,survey_context));}
   else{a.message("BV dialogue probe: unavailable or game not ready");}
  }
  if survey_safe{
   use crate::dialogue::Signal;
   if let Some(msg)=survey.tick(now,survey_context,|signal|match signal{
    Signal::Subtitle=>subtitle_count.and_then(|f|{let v=f();(v>=0).then_some(v as i64)}),
    Signal::ConversationFalse|Signal::ConversationTrue=>if conversation_supported{a.u(0x6BB86CE0A5ECA795,&[(signal==Signal::ConversationTrue)as u64]).and_then(|v|match v as u32{0=>Some(0),1=>Some(1),_=>None})}else{None}
   }){a.message(&msg);}
  }

  if !startup.ready()&&valid&&now>=next_loading&&loading_enabled{
   next_loading=now+250;let t=Instant::now();loading=a.boolean(LOADING_ACTIVE,&[]);
   if t.elapsed().as_micros()>5000{loading_enabled=false;loading=None;a.message("BV loading native slow; visual startup gate only");}
  }
  let was_ready=startup.ready();
  let started=startup.step(now,valid&&visible&&!blocking&&!wheel,loading,visual_radar==2,!healthy&&visual_radar==0&&!fallback_hidden&&now.saturating_sub(stable_at)>=5000);
  if started&&!was_ready{a.message("BV startup gate: gameplay HUD confirmed");}
  let alpha=if !started{0.}else if visual_radar!=0&&!blocking&&visible{reveal.tracked(wheel||visual_radar==2)}else{reveal.step(hard||!visible,soft,wheel,now)};
  let vitals_start=Instant::now();
  if started&&now>=next_sample&&!hard&&(!soft||wheel)&&visible {
   next_sample=now+75;
   if now>=next_max||(native_rank_enabled&&now>=next_native_rank){next_max=now+150;max=[a.i(MAX_HEALTH,&[p[0],p[1],0]),a.f(MAX_STAMINA,&p)];
   }
   if native_rank_enabled&&now>=next_native_rank{
    next_native_rank=now+300;
    for (i,attribute) in [30u64,31].into_iter().enumerate(){
     let t=Instant::now();
     native_ranks[i]=a.u(ATTRIBUTE_RANK,&[p[0],p[1],attribute]).map(|v|v as i32).filter(|r|(0..=100).contains(r));
     if t.elapsed().as_micros()>5000{native_rank_enabled=false;native_ranks=[None;2];a.message("BV: slow native capacity rank read; disabled until restart");break;}
    }
   }
   let focus=if a.boolean(ABILITY,&[p[0],p[1],0])==Some(true){a.f(FOCUS,&[p[0],p[1],0])}else{None};
   // ViceHook SDK ATTRIBUTE::GET_ATTRIBUTE_RANK(Entity,int). Only the
   // documented read-only rank for Special Max (33); no guessed memory offsets.
   if rank_enabled&&now>=next_rank&&focus.is_some(){
    next_rank=now+300;
    let t=Instant::now();
    let r=a.u(ATTRIBUTE_RANK,&[p[0],p[1],33]).map(|v|v as i32);
    if t.elapsed().as_micros()>5000{rank_enabled=false;ranked.observe(None);a.message("BV Focus: slow rank read; disabled until restart");}
    else{ranked.observe(r);}
   }
   if now.saturating_sub(stable_at)>=5000 {adrenaline.sample(&a,p,now,max,focus,ranked.capacity().unwrap_or(cal.last[2]),adrenaline_supported);}
   let old_bases=cal.last;
   let focus_boost=gauges[2].known&&gauges[2].split<0.999;
   let confirm=confirm_until>now&&focus.is_some_and(|v|v>0.01)&&!adrenaline.state.gold&&now>=cal.blocked_until;
   if confirm{if let Some(v)=focus{ranked.confirm(v);}}
   // Do not write inferred rank capacity into the old fallback calibration.
   let mut bases=cal.bases(model,max,if ranked.capacity().is_none()||confirm{focus}else{None},adrenaline.state.gold,confirm,now,native_ranks,focus_boost);
   bases[0]=health_session.update(max[0],native_ranks[0],adrenaline.state.gold,now).unwrap_or(0.);cal.last[0]=bases[0];
   if let Some(cap)=ranked.capacity(){bases[2]=cap;}
   if confirm {confirm_until=0;a.message(&format!("BV focus calibration model={model} raw={focus:?} base={}",bases[2]));}
   if diag&&diag_count<240&&focus_diag!=Some((model,bases[2])){focus_diag=Some((model,bases[2]));a.message(&format!("BV focus model={model} raw={focus:?} base={}",bases[2]));diag_count+=1;}
   if old_bases[0]!=bases[0]{damage=Damage::default();}
   let values=[a.i(HEALTH,&p),a.f(STAMINA,&p),focus];
   for (i,v) in values.into_iter().enumerate(){
    let cap=if i<2{max[i]}else{None};
    // Current health can advance one native sample before its cap (e.g. 100/50).
    // Hold the last coherent health display until the next total-cap read.
    if i==0&&matches!((v,cap),(Some(raw),Some(m)) if raw>m+0.01){next_max=0;continue;}
    gauges[i].update(v,cap,bases[i],now);
   }
   let fills=[gauges[0].fill,gauges[1].fill,gauges[2].fill];
   if diag&&rank_diag_count<120&&rank_diag!=Some((model,ranked.rank,max,bases,native_ranks,gauges.map(|g|g.split))){
    rank_diag=Some((model,ranked.rank,max,bases,native_ranks,gauges.map(|g|g.split)));rank_diag_count+=1;
    a.message(&format!("BV vitals model={model} special_max_rank={:?} rank_capacity={:?} raw={values:?} native_max={max:?} base={bases:?} fill={fills:?} splits={:?} native_ranks={native_ranks:?} boost={}",ranked.rank,ranked.capacity(),gauges.map(|g|g.split),adrenaline.state.gold));
   }
   survey.vitals(now,model,values,max,bases,fills,adrenaline.state.gold,survey_context,ranked.rank,ranked.capacity());
  }
  if oxygen_supported&&started&&valid&&visible&&!hard&&(!soft||wheel)&&now>=next_oxygen{
   next_oxygen=now+150;let t=Instant::now();
   let underwater=a.boolean(UNDERWATER,&p);
   let recovering=oxygen.ratio().is_some();
   let (r,c)=if underwater==Some(true)||(underwater==Some(false)&&recovering){(a.f(BREATH_REMAINING,&p),a.f(BREATH_CONSUMED,&p))}else{(None,None)};
   oxygen.observe(underwater,oxygen_ratio(true,r,c),now);
   if t.elapsed().as_micros()>5000{oxygen_supported=false;oxygen=OxygenMeter::default();a.message("BV oxygen: slow read; disabled until restart");}
   if oxygen_diag<60&&(((underwater==Some(true)||recovering)&&(now>=oxygen_diag_next||!oxygen_was&&underwater==Some(true)))||(oxygen_was&&underwater!=Some(true))||(recovering&&oxygen.ratio().is_none())){
    oxygen_diag+=1;oxygen_diag_next=now+1000;a.message(&format!("BV oxygen: underwater={underwater:?} remaining={r:?} consumed={c:?} ratio={:?}",oxygen.ratio()));
   }
   oxygen_was=underwater==Some(true);
  }
  let vitals_us=vitals_start.elapsed().as_micros();let armor_start=Instant::now();
  // Do not probe during startup/menus, or while the regular health gauge is unknown.
  if armor_supported && alpha>=0.99 && gauges[0].known && !hard && (!soft||wheel) && visible && now.saturating_sub(stable_at)>=5000 {
   armor_probe.sample(&a,p,now,&mut armor);
  }else{armor_probe.pause();}
  let armor_us=armor_start.elapsed().as_micros();let draw_start=Instant::now();
  let drawn=alpha>0.&&gauges[0].known;
  let animate=started&&valid&&visible&&!hard&&(!soft||wheel);
  if drawn{armor.step(dt);audio.step(gauges[0].ratio,now);}else{audio.reset();}
  if animate{damage.step(&gauges[0],dt,now);}else{damage=Damage::default();damage.step(&gauges[0],0,now);focus_visual=MeterVisual::default();stamina_visual=MeterVisual::default();oxygen_visual=MeterVisual::default();}
  let display=[stamina_visual.step(&gauges[1],dt),focus_visual.step(&gauges[2],dt)];
  // The existing oxygen state still owns the slot and the 150ms full hold.
  // A separate visual deadline ensures a full blue frame before handoff.
  let oxygen_display=oxygen_visual.step_value(oxygen.ratio(),1.,dt,27.,Some(120));
  if started&&gauges[0].known&&valid{
   art.frame(&a,&gauges,&damage,display,&armor,&oxygen,oxygen_display,now,1.,audio.beat,adrenaline.state.visual(now));
   if !external&&drawn{art.replay(&a,alpha);}
  }else{art.1.borrow_mut().clear();}
  if let Some(r)=&renderer{
   let flags=render_link::ON|(if !started||blocking||!visible{render_link::HARD}else{0})|(if fallback_hidden{render_link::SOFT}else{0})|(if wheel{render_link::WHEEL}else{0})|(if external{render_link::EXTERNAL}else{0});
   r.publish(flags,&art.1.borrow());
  }
  if notice.as_mut().is_some_and(|n|n.draw(&a,now,drawn&&!hard&&!soft&&visible)){notice=None;}
  cal.save(now);
  let draw_us=draw_start.elapsed().as_micros();
  if perf.reports<24{perf.record(&a,now,[tick_start.elapsed().as_micros(),ui_us,context_us,vitals_us,armor_us,draw_us]);}
  (a.wait)(0);
 }
}

#[cfg(test)]
mod calibration_229_tests {
 use super::*;
 #[test]
 fn migration_preserves_prior_file_and_separates_characters(){
  let dir=std::env::temp_dir().join(format!("bv229-cal-{}",std::process::id()));
  let _=std::fs::remove_dir_all(&dir);std::fs::create_dir_all(&dir).unwrap();
  let original="356890461 25 17 20 0\n1066768470 25 17 5 1\n";
  std::fs::write(dir.join("calibration-v221.txt"),original).unwrap();
  let mut c=Cal::new(dir.clone());
  assert_eq!(c.bases(356890461,[Some(25.),Some(17.)],Some(11.),false,false,1000,[None;2],false)[2],20.);
  assert_eq!(c.bases(356890461,[Some(25.),Some(17.)],Some(11.),false,true,1100,[None;2],false)[2],11.);
  c.reset_focus();
  assert_eq!(c.bases(1066768470,[Some(25.),Some(17.)],Some(5.),false,false,1200,[None;2],false)[2],5.);
  c.save(6000);
  assert_eq!(std::fs::read_to_string(dir.join("calibration-v221.txt")).unwrap(),original);
  let rows=calibration_rows(&dir.join("calibration-v2212.txt"));
  assert_eq!(rows[0].focus,11.);assert_eq!(rows[1].focus,5.);
  std::fs::remove_dir_all(dir).unwrap();
 }
}

#[cfg(test)]
mod recovery_2210_tests{
 use super::*;
 #[test]fn newest_229_backup_is_restored_and_existing_file_wins(){
  let root=std::env::temp_dir().join(format!("bv2210-recover-{}",std::process::id()));
  let _=std::fs::remove_dir_all(&root);
  let dir=root.join("mods/BetterVitals");std::fs::create_dir_all(&dir).unwrap();
  std::fs::write(dir.join("calibration-v221.txt"),"12 25 17 20 0").unwrap();
  let backup=root.join("BetterVitals-Backups/20261226-180000-aabbccdd/BetterVitals");
  std::fs::create_dir_all(&backup).unwrap();
  std::fs::write(backup.join("bettervitals-install.json"),r#"{"id":"gta-vi-better-vitals","version":"2.2.9"}"#).unwrap();
  std::fs::write(backup.join("calibration-v229.txt"),"12 25 17 11 1").unwrap();
  let mut c=Cal::new(dir.clone());assert_eq!(c.rows[0].focus,11.);c.save(6000);
  assert_eq!(calibration_rows(&dir.join("calibration-v2212.txt"))[0].focus,11.);
  std::fs::write(dir.join("calibration-v2212.txt"),"12 25 17 12 1 50 50").unwrap();
  assert_eq!(Cal::new(dir).rows[0].focus,12.);
  std::fs::remove_dir_all(root).unwrap();
 }
}

