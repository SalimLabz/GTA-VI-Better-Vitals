//! Single-writer latest-frame mailbox; external renderer does not use game memory.
use std::{ffi::c_void,path::Path,process::{Child,Command,Stdio},os::windows::process::CommandExt,sync::atomic::{AtomicU32,AtomicUsize,Ordering as O}};
pub const MAX:usize=64;const WORDS:usize=8+MAX*6;const MAGIC:u32=0x42563237;
pub const ON:u32=1;pub const HARD:u32=2;pub const SOFT:u32=4;pub const WHEEL:u32=8;pub const EXTERNAL:u32=16;
#[derive(Clone,Copy,Debug)]pub struct Draw{pub id:u32,pub x:f32,pub y:f32,pub w:f32,pub h:f32,pub alpha:f32}
#[link(name="kernel32")]extern "system"{
 fn CreateFileMappingW(h:*mut c_void,sa:*mut c_void,p:u32,hi:u32,lo:u32,n:*const u16)->*mut c_void;
 fn MapViewOfFile(h:*mut c_void,a:u32,hi:u32,lo:u32,n:usize)->*mut c_void;
 fn UnmapViewOfFile(p:*const c_void)->i32;fn CloseHandle(h:*mut c_void)->i32;fn GetTickCount()->u32;fn GetTickCount64()->u64;
}
static MAP:AtomicUsize=AtomicUsize::new(0);
pub fn stop_global(){let p=MAP.swap(0,O::AcqRel);if p!=0{unsafe{(&*(p as *const AtomicU32).add(7)).store(1,O::Release);}}}
pub struct RenderLink{h:*mut c_void,p:*mut AtomicU32,_child:Child,external:bool}
impl RenderLink{
 fn word(&self,i:usize)->&AtomicU32{unsafe{&*self.p.add(i)}}
 pub fn new(dir:&Path)->Option<Self>{
  let settings=std::fs::read_to_string(dir.join("settings.ini")).unwrap_or_default();
  if settings.lines().any(|l|l.trim().eq_ignore_ascii_case("radar_visual=0")){return None}
  let external=!settings.lines().any(|l|l.trim().eq_ignore_ascii_case("external_render=0"));
  let name=format!("Local\\BetterVitals227-{}-{}",std::process::id(),unsafe{GetTickCount64()});
  let wide:Vec<u16>=name.encode_utf16().chain(Some(0)).collect();
  let h=unsafe{CreateFileMappingW(-1isize as *mut c_void,std::ptr::null_mut(),4,0,(WORDS*4)as u32,wide.as_ptr())};if h.is_null(){return None}
  let p=unsafe{MapViewOfFile(h,0x0006,0,0,WORDS*4)} as *mut AtomicU32;
  if p.is_null(){unsafe{CloseHandle(h);}return None}
  for i in 0..WORDS{unsafe{(&*p.add(i)).store(0,O::Relaxed)}}
  unsafe{(&*p).store(MAGIC,O::Release);}
  let child=Command::new(dir.join("radar_renderer.exe")).arg(std::process::id().to_string()).arg(&name).arg(dir).arg(if external{"1"}else{"0"}).stdin(Stdio::null()).stdout(Stdio::null()).stderr(Stdio::null()).creation_flags(0x08000000).spawn();
  match child{Ok(child)=>{MAP.store(p as usize,O::Release);Some(Self{h,p,_child:child,external})},Err(_)=>{unsafe{UnmapViewOfFile(p.cast());CloseHandle(h);}None}}
 }
 pub fn status(&self)->(bool,bool,u8){
  let stamp=self.word(5).load(O::Acquire);let state=self.word(6).load(O::Acquire);
  if stamp==0||unsafe{GetTickCount()}.wrapping_sub(stamp)>600{return (false,false,0)}
  (true,self.external&&state&1!=0,((state>>8)&3)as u8)
 }
 pub fn publish(&self,flags:u32,draws:&[Draw]){
  let seq=self.word(1).load(O::Relaxed).wrapping_add(1)|1;self.word(1).store(seq,O::SeqCst);
  self.word(2).store(unsafe{GetTickCount()},O::Relaxed);
  self.word(3).store(flags,O::Relaxed);
  self.word(4).store(draws.len().min(MAX)as u32,O::Relaxed);
  for (i,d) in draws.iter().take(MAX).enumerate(){
   for (j,v) in [d.id,d.x.to_bits(),d.y.to_bits(),d.w.to_bits(),d.h.to_bits(),d.alpha.to_bits()].into_iter().enumerate(){self.word(8+i*6+j).store(v,O::Relaxed);}
  }
  self.word(1).store(seq.wrapping_add(1),O::SeqCst);
 }
}
impl Drop for RenderLink{fn drop(&mut self){stop_global();unsafe{UnmapViewOfFile(self.p.cast());CloseHandle(self.h);}}}
