#![cfg_attr(windows,windows_subsystem="windows")]
#[path="../radar_pixels.rs"] mod radar_pixels;
#[cfg(not(windows))]fn main(){}
#[cfg(windows)]fn main(){win::run();}
#[cfg(windows)]
mod win{
 use super::radar_pixels::{self,W,H};
 use std::{ffi::c_void,io::{Write,stdout},ptr::null_mut,time::{Duration,Instant}};
 type Handle=*mut c_void;
 #[repr(C)]struct Rect{l:i32,t:i32,r:i32,b:i32}
 #[repr(C)]struct Point{x:i32,y:i32}
 #[repr(C)]struct Bi{size:u32,width:i32,height:i32,planes:u16,bits:u16,compression:u32,image:u32,x:i32,y:i32,used:u32,important:u32}
 #[link(name="kernel32")]extern "system"{fn OpenProcess(a:u32,i:i32,p:u32)->Handle;fn WaitForSingleObject(h:Handle,m:u32)->u32;fn CloseHandle(h:Handle)->i32;}
 #[link(name="user32")]extern "system"{fn SetProcessDPIAware()->i32;fn GetForegroundWindow()->Handle;fn GetWindowThreadProcessId(h:Handle,p:*mut u32)->u32;fn GetClientRect(h:Handle,r:*mut Rect)->i32;fn ClientToScreen(h:Handle,p:*mut Point)->i32;fn GetDC(h:Handle)->Handle;fn ReleaseDC(h:Handle,d:Handle)->i32;fn IsIconic(h:Handle)->i32;}
 #[link(name="gdi32")]extern "system"{fn CreateCompatibleDC(d:Handle)->Handle;fn CreateDIBSection(d:Handle,b:*const Bi,u:u32,p:*mut *mut c_void,s:Handle,o:u32)->Handle;fn SelectObject(d:Handle,o:Handle)->Handle;fn DeleteObject(o:Handle)->i32;fn DeleteDC(d:Handle)->i32;fn StretchBlt(d:Handle,x:i32,y:i32,w:i32,h:i32,s:Handle,sx:i32,sy:i32,sw:i32,sh:i32,rop:u32)->i32;fn GdiFlush()->i32;}
 pub fn run(){unsafe{
  let Some(pid)=std::env::args().nth(1).and_then(|v|v.parse::<u32>().ok())else{return};
  let parent=OpenProcess(0x00100000,0,pid);if parent.is_null(){return}
  SetProcessDPIAware();let screen=GetDC(null_mut());if screen.is_null(){CloseHandle(parent);return}
  let dc=CreateCompatibleDC(screen);
  let bi=Bi{size:40,width:W as i32,height:-(H as i32),planes:1,bits:32,compression:0,image:0,x:0,y:0,used:0,important:0};
  let mut bits=null_mut();let bmp=CreateDIBSection(screen,&bi,0,&mut bits,null_mut(),0);
  if !dc.is_null()&&!bmp.is_null()&&!bits.is_null(){
   let old=SelectObject(dc,bmp);
   if !old.is_null()&&old as isize != -1 {
    let mut out=stdout().lock();let mut slow=0;
    while WaitForSingleObject(parent,125)==258{
     let start=Instant::now();let h=GetForegroundWindow();let mut owner=0;let mut r=Rect{l:0,t:0,r:0,b:0};let mut p=Point{x:0,y:0};
     let mut raw=0;GetWindowThreadProcessId(h,&mut owner);
     if owner==pid&&!h.is_null()&&IsIconic(h)==0&&GetClientRect(h,&mut r)!=0&&ClientToScreen(h,&mut p)!=0{
      let w=r.r-r.l;let ht=r.b-r.t;
      if w>=960&&ht>=540&&w<=7680&&ht<=4320&&(w*9-ht*16).abs()<32{
       let sx=p.x;let sy=p.y+(865*ht+540)/1080;let sw=(370*w+960)/1920;let sh=(195*ht+540)/1080;
       if StretchBlt(dc,0,0,W as i32,H as i32,screen,sx,sy,sw,sh,0x00CC0020)!=0&&GdiFlush()!=0 {
        raw=radar_pixels::detect(std::slice::from_raw_parts(bits.cast::<u8>(),W*H*4)) as u8;
       }
      }
     }
     if start.elapsed()>Duration::from_millis(100){raw=0;slow+=1}else{slow=0}
     if out.write_all(&[raw]).and_then(|_|out.flush()).is_err()||slow>=3{break}
    }
    SelectObject(dc,old);
   }
  }
  if !bmp.is_null(){DeleteObject(bmp);}if !dc.is_null(){DeleteDC(dc);}ReleaseDC(null_mut(),screen);CloseHandle(parent);
 }}
}
