//! VISE 1.2.2, SDK ABI 1.10+ (documented append-only C ABI).
//! Gameplay statistics stay on the ViceHook script fiber. The host-owned HUD
//! callback consumes immutable draw commands and checks pause independently.
//! No native calls, injected graphics hooks or background process.
use crate::{render_canvas::{self as rc,Cmd,Tile},ui::Ui,notice_ui as nu};
use std::{ffi::c_void,mem::size_of,sync::{Mutex,OnceLock,atomic::{AtomicBool,AtomicUsize,AtomicU32,Ordering as O}},time::{Instant,Duration},path::Path};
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
type Line=extern "C" fn(*mut c_void,f32,f32,f32,f32,f32,f32,f32,f32,f32);
type MeasurePx=extern "C" fn(*mut c_void,Str,f32,i32,*mut f32,*mut f32);
type TextPx=extern "C" fn(*mut c_void,f32,f32,Str,f32,i32,f32,f32,f32,f32,i32);
type Create=extern "C" fn(*mut c_void,u32,u32)->u32;
type Update=extern "C" fn(*mut c_void,u32,*const u8,usize,u32)->i32;
type Draw=extern "C" fn(*mut c_void,u32,f32,f32,f32,f32,f32,f32,f32,f32)->i32;
type Destroy=extern "C" fn(*mut c_void,u32);
#[repr(C)]struct DrawApi{size:u32,ctx:*mut c_void,width:f32,height:f32,rect:Option<Rect>,rect_outline:usize,line:Option<Line>,previous_to_text_px:[usize;2],text_px:Option<TextPx>,measure_px:Option<MeasurePx>,previous_to_canvas:[usize;3],create:Option<Create>,update:Option<Update>,draw:Option<Draw>,destroy:Option<Destroy>}
static ACTIVE:AtomicBool=AtomicBool::new(false);
static BASE:AtomicUsize=AtomicUsize::new(0);
static BUILD:AtomicU32=AtomicU32::new(0);
static LOG_CTX:AtomicUsize=AtomicUsize::new(0);static LOG_FN:AtomicUsize=AtomicUsize::new(0);
static HANDLE:Mutex<Handle>=Mutex::new(Handle{id:0,generation:0});
static TILES:OnceLock<Vec<Tile>>=OnceLock::new();
struct Frame{stamp:Instant,visible:bool,seq:u64,commands:Vec<Cmd>}
static FRAME:Mutex<Option<Frame>>=Mutex::new(None);
struct Notice{versions:nu::Versions,start:Instant}
static NOTICE:Mutex<Option<Notice>>=Mutex::new(None);
static NOTICE_ART:OnceLock<Vec<u8>>=OnceLock::new();
struct Render{ui:Option<Ui>,probe:Option<Instant>,covered:Option<bool>,canvas:u32,notice_canvas:u32,notice_ready:bool,notice_attempt:bool,notice_versions:Option<nu::Versions>,update_seq:Option<u64>,pixels:Vec<u8>,last_reason:u8,attempt:Option<Instant>,logged_draw:bool}
static RENDER:Mutex<Render>=Mutex::new(Render{ui:None,probe:None,covered:None,canvas:0,notice_canvas:0,notice_ready:false,notice_attempt:false,notice_versions:None,update_seq:None,pixels:Vec::new(),last_reason:255,attempt:None,logged_draw:false});
pub fn active()->bool{ACTIVE.load(O::Acquire)}
fn log(s:&str){let p=LOG_FN.load(O::Acquire);if p!=0{let f:Log=unsafe{std::mem::transmute(p)};f(LOG_CTX.load(O::Relaxed)as *mut c_void,2,view(s.as_bytes()));}}
pub fn load_art(dir:&Path,base:usize,build:u32)->bool{
 if TILES.get().is_none(){
  let p=dir.join("render-tiles.bin");
  let Ok(meta)=std::fs::metadata(&p)else{return false};if meta.len()>32*1024*1024{return false}
  let Some(tiles)=std::fs::read(p).ok().and_then(|b|rc::parse(&b))else{return false};
  let _=TILES.set(tiles);
 }
 if NOTICE_ART.get().is_none(){
  let p=dir.join("notice-card.rgba");let expected=(nu::PX_W*nu::PX_H*4)as u64;
  if std::fs::metadata(&p).is_ok_and(|m|m.len()==expected){
   if let Ok(bytes)=std::fs::read(&p){if bytes.len()as u64==expected{let _=NOTICE_ART.set(bytes);log("BV notice: approved 864x216 RGBA artwork loaded");}}
  }
 }
 if NOTICE_ART.get().is_none(){log("BV notice: approved artwork missing or invalid byte count");}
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
pub fn notice(input:Option<(&nu::Versions,u64)>){
 if let Ok(mut n)=NOTICE.lock(){
  if let Some((versions,elapsed))=input{
   if n.as_ref().map_or(true,|old|old.versions!=*versions){
    let now=Instant::now();
    *n=Some(Notice{versions:versions.clone(),start:now.checked_sub(Duration::from_millis(elapsed)).unwrap_or(now)});
   }
  }else{*n=None;}
 }
}
#[no_mangle]pub unsafe extern "C" fn vise_plugin_init(host:*const Host,info:*mut Info)->Status{
 if host.is_null()||info.is_null(){return 1}
 // Read only the size tag before requiring the entire prefix.
 if (*host).size<size_of::<Host>()as u32||(*host).major!=1||(*host).minor<10{return 3}
 let h=&*host;let Some(register)=h.register else{return 3};
 if active(){return 4}
 *info=Info{size:size_of::<Info>()as u32,major:1,minor:10,name:view(b"Better Vitals"),version:view(b"3.0.1"),author:view(b"SalimLabz")};
 let mut handle=Handle::default();let result=register(h.ctx,on_hud,std::ptr::null_mut(),&mut handle);
 if result!=0||handle.id==0{return if result==0{7}else{result}}
 if let Ok(mut v)=HANDLE.lock(){*v=handle;}
 LOG_CTX.store(h.ctx as usize,O::Release);LOG_FN.store(h.log.map(|v|v as usize).unwrap_or(0),O::Release);
 ACTIVE.store(true,O::Release);
 crate::hook::register_vh_once();
 log("Better Vitals 3.0.1: VISE overlay HUD callback registered; independent pause and freshness gate.");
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
 if let Ok(mut r)=RENDER.lock(){r.canvas=0;r.notice_canvas=0;r.notice_ready=false;r.notice_attempt=false;r.notice_versions=None;r.update_seq=None;r.logged_draw=false;r.ui=None;r.probe=None;r.covered=None;}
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
 if let Ok(n)=NOTICE.try_lock(){if let Some(n)=n.as_ref(){
  let elapsed=n.start.elapsed().as_millis().min(u64::MAX as u128)as u64;
  let a=nu::opacity(elapsed);
  if a<=0.{return}
  let scale=sx.min(sy);let x=d.width-(38.+nu::W-nu::slide(a))*scale;let y=64.*scale;
  if r.notice_versions.as_ref()!=Some(&n.versions){r.notice_versions=Some(n.versions.clone());r.notice_attempt=false;r.notice_ready=false;}
  if !r.notice_ready&&!r.notice_attempt{
   r.notice_attempt=true;
   if let Some(bytes)=NOTICE_ART.get(){
    if r.notice_canvas==0{r.notice_canvas=create(d.ctx,nu::PX_W,nu::PX_H);}
    if r.notice_canvas!=0{if let Some(card)=nu::compose_card(bytes,&n.versions){r.notice_ready=update(d.ctx,r.notice_canvas,card.as_ptr(),card.len(),nu::PX_W*4)!=0;}}
    log(if r.notice_ready{"BV notice: approved artwork canvas uploaded"}else{"BV notice: artwork canvas allocation/upload failed; using styled fallback"});
   }else{log("BV notice: no approved artwork; using styled fallback");}
  }
  let card_drawn=r.notice_ready&&paint(d.ctx,r.notice_canvas,x,y,nu::W*scale,nu::H*scale,1.,1.,1.,a)!=0;
  if !card_drawn {if let (Some(rect),Some(text))=(d.rect,d.text_px){
   // A GPU allocation failure must not silently remove the approved check
   // and border. Keep a visually equivalent backup, not the old generic card.
   rect(d.ctx,x,y,nu::W*scale,nu::H*scale,0.40,0.33,0.45,0.95*a,13.*scale);
   rect(d.ctx,x+1.*scale,y+1.*scale,(nu::W-2.)*scale,(nu::H-2.)*scale,0.12,0.10,0.17,0.97*a,12.*scale);
   rect(d.ctx,x+19.*scale,y+25.*scale,53.*scale,53.*scale,0.83,0.70,0.93,a,10.*scale);
   text(d.ctx,x+45.5*scale,y+40.*scale,view(b"BV"),20.*scale,2,0.15,0.10,0.20,a,1);
   text(d.ctx,x+86.*scale,y+19.*scale,view(b"Better Vitals"),20.*scale,2,0.98,0.95,1.,a,0);
   text(d.ctx,x+87.*scale,y+46.*scale,view(b"Updated successfully"),14.*scale,0,0.80,0.76,0.86,a,0);
   rect(d.ctx,x+391.*scale,y+17.*scale,22.*scale,22.*scale,0.30,0.62,0.50,a,11.*scale);
   rect(d.ctx,x+392.*scale,y+18.*scale,20.*scale,20.*scale,0.15,0.24,0.22,a,10.*scale);
   if let Some(line)=d.line{
    line(d.ctx,x+397.*scale,y+28.*scale,x+401.*scale,y+32.*scale,0.55,0.89,0.78,a,2.*scale);
    line(d.ctx,x+401.*scale,y+32.*scale,x+407.*scale,y+24.*scale,0.55,0.89,0.78,a,2.*scale);
   }
  }}
  if !card_drawn {if let Some(text)=d.text_px{
   let size=nu::font_size(&n.versions)*scale;let tx=x+nu::TEXT_X*scale;let ty=y+nu::TEXT_Y*scale;
   let mut width=n.versions.old.as_bytes().len()as f32*size*0.66;let mut height=0.;
   if let Some(m)=d.measure_px{m(d.ctx,view(n.versions.old.as_bytes()),size,2,&mut width,&mut height);}
   if !width.is_finite()||width<=0.{width=n.versions.old.as_bytes().len()as f32*size*0.66;}
   let ax=tx+width+10.*scale;let cy=ty+7.5*scale;
   let (red,green,blue)=(0.851,0.722,0.961);
   text(d.ctx,tx,ty,view(n.versions.old.as_bytes()),size,2,red,green,blue,a,0);
   if let Some(line)=d.line{
    let thickness=1.7*scale;
    line(d.ctx,ax,cy,ax+19.*scale,cy,red,green,blue,a,thickness);
    line(d.ctx,ax+13.*scale,cy-5.*scale,ax+19.*scale,cy,red,green,blue,a,thickness);
    line(d.ctx,ax+13.*scale,cy+5.*scale,ax+19.*scale,cy,red,green,blue,a,thickness);
   }else{text(d.ctx,ax,ty,view(b"->"),size,2,red,green,blue,a,0);}
   text(d.ctx,ax+29.*scale,ty,view(n.versions.new.as_bytes()),size,2,red,green,blue,a,0);
  }}
 }}

}
#[cfg(test)]mod tests{
 use super::*;
 #[test]fn sdk_x64_prefix_layout(){
  assert_eq!(size_of::<Host>(),168);
  assert_eq!(std::mem::offset_of!(Host,register),152);
  assert_eq!(std::mem::offset_of!(Host,unregister),160);
  assert_eq!(size_of::<Info>(),56);
  assert_eq!(size_of::<DrawApi>(),136);
  assert_eq!(std::mem::offset_of!(DrawApi,line),40);
  assert_eq!(std::mem::offset_of!(DrawApi,measure_px),72);
  assert_eq!(std::mem::offset_of!(DrawApi,create),104);
  assert_eq!(std::mem::offset_of!(DrawApi,draw),120);
 }
}
