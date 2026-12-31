//! VISE 1.2.2, SDK ABI 1.10+ (documented append-only C ABI).
//! Gameplay statistics stay on the ViceHook script fiber. The host-owned HUD
//! callback consumes immutable draw commands and checks pause independently.
//! No native calls, injected graphics hooks or background process.
use crate::{render_canvas::{self as rc,Cmd,Tile},ui::Ui};
use std::{ffi::c_void,mem::size_of,sync::{Mutex,OnceLock,atomic::{AtomicBool,AtomicUsize,AtomicU32,Ordering as O}},time::Instant,path::Path};
type Status=i32;
#[repr(C)]#[derive(Clone,Copy,Default)]struct Handle{id:u32,generation:u32}
#[repr(C)]#[derive(Clone,Copy)]struct Str{data:*const u8,len:usize}
fn view(s:&[u8])->Str{Str{data:s.as_ptr(),len:s.len()}}
type Log=extern "C" fn(*mut c_void,i32,Str);
type Callback=extern "C" fn(*mut c_void,*const DrawApi);
type Register=extern "C" fn(*mut c_void,Callback,*mut c_void,*mut Handle)->Status;
type Unregister=extern "C" fn(*mut c_void,Handle)->Status;
#[repr(C)]pub struct Host{size:u32,major:u16,minor:u16,ctx:*mut c_void,log:Option<Log>,before_hud:[usize;16],register:Option<Register>,unregister:Option<Unregister>}
#[repr(C)]pub struct Info{size:u32,major:u16,minor:u16,name:Str,version:Str,author:Str}
type Rect=extern "C" fn(*mut c_void,f32,f32,f32,f32,f32,f32,f32,f32,f32);
type TextPx=extern "C" fn(*mut c_void,f32,f32,Str,f32,i32,f32,f32,f32,f32,i32);
type Create=extern "C" fn(*mut c_void,u32,u32)->u32;
type Update=extern "C" fn(*mut c_void,u32,*const u8,usize,u32)->i32;
type Draw=extern "C" fn(*mut c_void,u32,f32,f32,f32,f32,f32,f32,f32,f32)->i32;
type Destroy=extern "C" fn(*mut c_void,u32);
#[repr(C)]struct DrawApi{size:u32,ctx:*mut c_void,width:f32,height:f32,rect:Option<Rect>,previous_to_text_px:[usize;4],text_px:Option<TextPx>,previous_to_canvas:[usize;4],create:Option<Create>,update:Option<Update>,draw:Option<Draw>,destroy:Option<Destroy>}
static ACTIVE:AtomicBool=AtomicBool::new(false);
static BASE:AtomicUsize=AtomicUsize::new(0);
static BUILD:AtomicU32=AtomicU32::new(0);
static LOG_CTX:AtomicUsize=AtomicUsize::new(0);static LOG_FN:AtomicUsize=AtomicUsize::new(0);
static HANDLE:Mutex<Handle>=Mutex::new(Handle{id:0,generation:0});
static TILES:OnceLock<Vec<Tile>>=OnceLock::new();
struct Frame{stamp:Instant,visible:bool,seq:u64,commands:Vec<Cmd>}
static FRAME:Mutex<Option<Frame>>=Mutex::new(None);
#[derive(Clone)]struct Notice{version:Vec<u8>,alpha:f32}
static NOTICE:Mutex<Option<Notice>>=Mutex::new(None);
struct Render{ui:Option<Ui>,probe:Option<Instant>,covered:Option<bool>,canvas:u32,update_seq:Option<u64>,pixels:Vec<u8>,last_reason:u8,attempt:Option<Instant>,logged_draw:bool}
static RENDER:Mutex<Render>=Mutex::new(Render{ui:None,probe:None,covered:None,canvas:0,update_seq:None,pixels:Vec::new(),last_reason:255,attempt:None,logged_draw:false});
pub fn active()->bool{ACTIVE.load(O::Acquire)}
fn log(s:&str){let p=LOG_FN.load(O::Acquire);if p!=0{let f:Log=unsafe{std::mem::transmute(p)};f(LOG_CTX.load(O::Relaxed)as *mut c_void,2,view(s.as_bytes()));}}
pub fn load_art(dir:&Path,base:usize,build:u32)->bool{
 if TILES.get().is_none(){
  let p=dir.join("render-tiles.bin");
  let Ok(meta)=std::fs::metadata(&p)else{return false};if meta.len()>32*1024*1024{return false}
  let Some(tiles)=std::fs::read(p).ok().and_then(|b|rc::parse(&b))else{return false};
  let _=TILES.set(tiles);
 }
 BASE.store(base,O::Release);BUILD.store(build,O::Release);true
}
pub fn publish(commands:&[Cmd],visible:bool){
 if let Ok(mut f)=FRAME.lock(){
  if let Some(old)=f.as_mut(){
   old.stamp=Instant::now();
   if old.visible!=visible||old.commands.as_slice()!=commands{old.seq=old.seq.wrapping_add(1);old.visible=visible;old.commands.clear();old.commands.extend_from_slice(commands);}
  }else{*f=Some(Frame{stamp:Instant::now(),visible,seq:1,commands:commands.to_vec()});}
 }
}
pub fn notice(version:&[u8],alpha:f32){if let Ok(mut n)=NOTICE.lock(){*n=if alpha>0.{Some(Notice{version:version.to_vec(),alpha})}else{None};}}
#[no_mangle]pub unsafe extern "C" fn vise_plugin_init(host:*const Host,info:*mut Info)->Status{
 if host.is_null()||info.is_null(){return 1}
 // Read only the size tag before requiring the entire prefix.
 if (*host).size<size_of::<Host>()as u32||(*host).major!=1||(*host).minor<10{return 3}
 let h=&*host;let Some(register)=h.register else{return 3};
 if active(){return 4}
 *info=Info{size:size_of::<Info>()as u32,major:1,minor:10,name:view(b"Better Vitals"),version:view(b"2.2.3"),author:view(b"SalimLabz")};
 let mut handle=Handle::default();let result=register(h.ctx,on_hud,std::ptr::null_mut(),&mut handle);
 if result!=0||handle.id==0{return if result==0{7}else{result}}
 if let Ok(mut v)=HANDLE.lock(){*v=handle;}
 LOG_CTX.store(h.ctx as usize,O::Release);LOG_FN.store(h.log.map(|v|v as usize).unwrap_or(0),O::Release);
 ACTIVE.store(true,O::Release);
 crate::hook::register_vh_once();
 log("Better Vitals 2.2.3: VISE overlay HUD callback registered; independent pause and freshness gate.");
 0
}
#[no_mangle]pub unsafe extern "C" fn vise_plugin_shutdown(host:*const Host){
 ACTIVE.store(false,O::Release);
 if !host.is_null()&&(*host).size>=size_of::<Host>()as u32{
  if let (Some(unregister),Ok(mut h))=((*host).unregister,HANDLE.lock()){if h.id!=0{unregister((*host).ctx,*h);*h=Handle::default();}}
 }
 LOG_FN.store(0,O::Release);
 if let Ok(mut f)=FRAME.lock(){*f=None;}
 if let Ok(mut n)=NOTICE.lock(){*n=None;}
 // Host owns its canvas resources and tears them down with its overlay.
 if let Ok(mut r)=RENDER.lock(){r.canvas=0;r.update_seq=None;r.logged_draw=false;r.ui=None;r.probe=None;r.covered=None;}
}
extern "C" fn on_hud(_:*mut c_void,draw:*const DrawApi){
 if !active()||draw.is_null(){return}
 if unsafe{(*draw).size}<size_of::<DrawApi>()as u32{return}
 let d=unsafe{&*draw};if !d.width.is_finite()||!d.height.is_finite()||d.width<=0.||d.height<=0.{return}
 let (Some(create),Some(update),Some(paint))=(d.create,d.update,d.draw)else{return};
 let Ok(mut r)=RENDER.try_lock()else{return};
 if r.ui.is_none(){let base=BASE.load(O::Acquire);let build=BUILD.load(O::Acquire);if base!=0&&build!=0{let u=Ui::new(base,build);if u.supported(){r.ui=Some(u);}}}
 if r.probe.map_or(true,|t|t.elapsed().as_millis()>=50){
  r.covered=r.ui.as_ref().and_then(|u|u.covering_screen()).map(|v|v.0);r.probe=Some(Instant::now());
 }
 let Ok(guard)=FRAME.try_lock()else{return};let Some(f)=guard.as_ref()else{return};
 let age=f.stamp.elapsed().as_millis().min(u64::MAX as u128)as u64;
 let reason=if r.covered==Some(true){1}else if age>250{2}else if !f.visible{3}else{0};
 if reason!=r.last_reason{r.last_reason=reason;log(match reason{1=>"BV drawable HUD: hidden by native covering screen",2=>"BV drawable HUD: hidden because gameplay tick is stale",3=>"BV drawable HUD: hidden by gameplay state",_=>"BV drawable HUD: live snapshot visible"});}
 if !rc::allow_draw(f.visible,r.covered,age){return}
 let Some(tiles)=TILES.get()else{return};
 if r.canvas==0{
  if r.attempt.is_some_and(|t|t.elapsed().as_millis()<1000){return}
  r.attempt=Some(Instant::now());r.canvas=create(d.ctx,rc::W,rc::H);r.update_seq=None;
  if r.canvas==0{log("BV drawable HUD: VISE canvas unavailable; no legacy overlay activated");return}
 }
 let seq=f.seq;
 let cmds=(r.update_seq!=Some(seq)).then(||f.commands.clone());
 drop(guard);
 if let Some(cmds)=cmds{
  rc::compose(tiles,&cmds,&mut r.pixels);
  if update(d.ctx,r.canvas,r.pixels.as_ptr(),r.pixels.len(),rc::W*4)==0{return}
  r.update_seq=Some(seq);
 }
 let sx=d.width/1920.;let sy=d.height/1080.;
 let ok=paint(d.ctx,r.canvas,rc::X*sx,rc::Y*sy,300.*sx,30.*sy,1.,1.,1.,1.);
 if ok!=0&&!r.logged_draw{r.logged_draw=true;log("BV drawable HUD: first VISE canvas drawn");}
 if let (Ok(n),Some(rect),Some(text))=(NOTICE.try_lock(),d.rect,d.text_px){if let Some(n)=n.as_ref(){let a=n.alpha;rect(d.ctx,0.745*d.width,0.060*d.height,0.235*d.width,0.078*d.height,0.075,0.09,0.114,0.88*a,0.);rect(d.ctx,0.745*d.width,0.060*d.height,0.003*d.width,0.078*d.height,0.357,0.788,0.612,a,0.);text(d.ctx,0.758*d.width,0.070*d.height,view(b"Better Vitals updated successfully"),18.*sy,0,0.92,0.94,0.95,a,0);text(d.ctx,0.758*d.width,0.104*d.height,view(&n.version),21.*sy,0,0.357,0.788,0.612,a,0);}}
}
#[cfg(test)]mod tests{
 use super::*;
 #[test]fn sdk_x64_prefix_layout(){
  assert_eq!(size_of::<Host>(),168);
  assert_eq!(std::mem::offset_of!(Host,register),152);
  assert_eq!(std::mem::offset_of!(Host,unregister),160);
  assert_eq!(size_of::<Info>(),56);
  assert_eq!(size_of::<DrawApi>(),136);
  assert_eq!(std::mem::offset_of!(DrawApi,create),104);
  assert_eq!(std::mem::offset_of!(DrawApi,draw),120);
 }
}
