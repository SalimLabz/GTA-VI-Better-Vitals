//! Nonblocking reader of an isolated helper's anonymous pipe. No capture on game fiber.
use std::{io::Read,os::windows::{io::AsRawHandle,process::CommandExt},path::Path,process::{Child,Command,Stdio},ffi::c_void};
use crate::radar_pixels::Stable;
#[link(name="kernel32")]extern "system"{fn PeekNamedPipe(h:*mut c_void,b:*mut c_void,n:u32,read:*mut u32,available:*mut u32,left:*mut u32)->i32;}
pub struct RadarLink{child:Option<Child>,stable:Stable,last:u64,next:u64,state:u8}
impl RadarLink{
 pub fn new(dir:&Path)->Self{
  let disabled=std::fs::read_to_string(dir.join("settings.ini")).is_ok_and(|s|s.lines().any(|l|l.trim().eq_ignore_ascii_case("radar_visual=0")));
  let child=if disabled{None}else{Command::new(dir.join("radar_reader.exe")).arg(std::process::id().to_string()).stdout(Stdio::piped()).stderr(Stdio::null()).stdin(Stdio::null()).creation_flags(0x08000000).spawn().ok()};
  Self{child,stable:Stable::default(),last:0,next:0,state:0}
 }
 pub fn tick(&mut self,now:u64)->u8{
  if now<self.next{return self.state}self.next=now+50;
  if let Some(pipe)=self.child.as_mut().and_then(|c|c.stdout.as_mut()){
   let mut n=0;let ok=unsafe{PeekNamedPipe(pipe.as_raw_handle().cast(),std::ptr::null_mut(),0,std::ptr::null_mut(),&mut n,std::ptr::null_mut())};
   if ok!=0&&n>0{
    let mut b=[0u8;64];let count=n.min(64) as usize;
    if pipe.read_exact(&mut b[..count]).is_ok(){if n<=64{self.last=now;for v in &b[..count]{self.state=self.stable.push(*v);}}else{self.state=self.stable.push(0);}}
   }else if ok==0{self.state=self.stable.push(0);}
  }
  if now.saturating_sub(self.last)>750{self.state=self.stable.push(0);}
  self.state
 }
}
