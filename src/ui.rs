//! Known-build UI observations only. No patches, no arbitrary memory scan.
use crate::core::{Latch,component_visible};
use std::{ffi::c_void,time::Instant};
#[link(name="kernel32")]
extern "system" {fn GetCurrentProcess()->*mut c_void;fn ReadProcessMemory(p:*mut c_void,a:*const c_void,b:*mut c_void,n:usize,read:*mut usize)->i32;}
fn ptr(p:usize)->bool {p>=0x10000&&p<0x7fff_ffff_fff0&&p%8==0}
fn read(a:usize,b:&mut [u8])->bool {
    if a<0x10000||a.checked_add(b.len()).unwrap_or(usize::MAX)>0x7fff_ffff_ffff||b.len()>4096{return false}
    let mut n=0;unsafe{ReadProcessMemory(GetCurrentProcess(),a as _,b.as_mut_ptr().cast(),b.len(),&mut n)!=0&&n==b.len()}
}
fn val<const N:usize>(a:usize)->Option<[u8;N]>{let mut b=[0;N];read(a,&mut b).then_some(b)}
fn pointer(a:usize)->Option<usize>{val::<8>(a).map(|b|u64::from_le_bytes(b) as usize).filter(|p|ptr(*p))}
fn flag<const N:usize>(a:usize)->Option<bool>{val::<N>(a).map(|b|b.iter().any(|x|*x!=0))}
const HASH:[u32;5]=[0x01C46AD2,0x4CE02008,0x2C790E9C,0x3D88F3F5,0x944FA9D9];
#[derive(Default)]
pub struct Ui {base:usize,p:[usize;5],vt:[usize;5],seen:[bool;5],known_table:bool, next:u64,refresh:u64,
    scan:Option<(usize,usize,usize,[usize;5])>, shop:Latch, pub hard:bool,pub explicit_hard:bool,pub soft:bool,pub wheel:bool,pub observed:[Option<bool>;5],last_ok:u64, slow:u8}
impl Ui {
    pub fn new(base:usize,build:u32)->Self {
        if ptr(base)&&build==1794606036&&val::<12>(base+0x022DAF20)==Some([0x48,0x83,0xEC,0x28,0x48,0x83,0xB9,0xC0,1,0,0,0]) {Self{base,..Self::default()}} else {Self::default()}
    }
    pub fn supported(&self)->bool {self.base!=0}
    fn header(&self)->Option<(usize,usize)> {
        let m=pointer(self.base+0x0999ABD8)?;let h=val::<10>(m+0x20)?;
        let p=u64::from_le_bytes(h[..8].try_into().ok()?)as usize;let n=u16::from_le_bytes(h[8..].try_into().ok()?)as usize;
        (ptr(p)&&n>0&&n<=4096).then_some((p,n))
    }
    fn component(&mut self,i:usize)->Option<bool> {
        if self.p[i]==0 {return self.known_table.then_some(false);}
        let b=val::<59>(self.p[i])?;let vt=u64::from_le_bytes(b[..8].try_into().ok()?)as usize;
        if !ptr(vt){return None}
        if self.vt[i]!=vt {
            if pointer(vt+0x28)!=Some(self.base+0x04DF8430){return None}
            self.vt[i]=vt;
        }
        let v=u32::from_le_bytes(b[52..56].try_into().ok()?);let mask=u16::from_le_bytes(b[56..58].try_into().ok()?);
        Some(component_visible(v,mask,b[58]))
    }
    pub fn tick(&mut self,now:u64){
        if self.base==0||now<self.next{return}
        self.next=now+100;let t=Instant::now();
        // One bounded chunk per sample. No partial table is ever published.
        if self.scan.is_none()&&now>=self.refresh {
            self.refresh=now+1500;
            if let Some((p,n))=self.header(){self.scan=Some((p,n,0,[0;5]));}else{self.known_table=false;self.p=[0;5];self.vt=[0;5];}
        }
        if let Some((p,n,mut pos,mut found))=self.scan.take(){
            let size=(n-pos).min(256);let mut data=[0u8;4096];
            if read(p+16*pos,&mut data[..size*16]) {
                for b in data[..size*16].chunks_exact(16){let h=u32::from_le_bytes(b[..4].try_into().unwrap());if let Some(i)=HASH.iter().position(|v|*v==h){let q=u64::from_le_bytes(b[8..16].try_into().unwrap())as usize;if ptr(q){found[i]=q;}}}
                pos+=size;
                if pos==n {if self.header()==Some((p,n)){if self.p!=found {self.vt=[0;5];}self.p=found;self.known_table=true;}}
                else {self.scan=Some((p,n,pos,found));}
            }else{self.known_table=false;self.p=[0;5];self.vt=[0;5];}
        }
        let mut v=[None;5];for i in 0..5 {v[i]=self.component(i);if v[i]==Some(true){self.seen[i]=true;}}
        self.observed=v;
        let b=self.base;
        let a=flag::<2>(b+0x0ABBE2E0);let f=flag::<1>(b+0x09848C01);let s=flag::<1>(b+0x07446278);
        let x=flag::<4>(b+0x07453ED0);let m=pointer(b+0x09E24DF8).and_then(|p|flag::<4>(p+0x14));
        self.shop.step(v[1],now,650,5000);
        self.wheel=v[2]==Some(true);
        self.explicit_hard=self.shop.active||(!self.wheel&&v[0]==Some(true));
        let hard=[a,f,s,v[0]];
        if hard.iter().any(Option::is_some){self.last_ok=now;self.hard=hard.contains(&Some(true))||self.shop.active;}
        else if now.saturating_sub(self.last_ok)>1500 {self.hard=self.shop.active;}
        self.soft=x==Some(true)||m==Some(true)||(3..5).any(|i|self.seen[i]&&v[i]==Some(false));
        // Back off when the host is under load. Preserve the last detection briefly,
        // never permanently disable advanced detection.
        let us=t.elapsed().as_micros();
        if us>3000 {self.slow=self.slow.saturating_add(1);self.next=now+if self.slow>=3{750}else{250};}
        else {self.slow=self.slow.saturating_sub(1);}
    }
}

// Explicit, bounded snapshots of the documented HUD Screen Table only.
// Source: VISE docs/architecture/gta6-scarlett-ecs-reference.md, build 1.0.2.1.
// No engine writes, guesses at field offsets, arbitrary scans, or native calls.
// The user labels the actual rendered radar across snapshots; no hash is
// promoted to a visibility controller based on its name or a single sample.
const SURVEY_MAX:usize=512;
const SURVEY_BATCH:usize=24;
const SURVEY_LIMIT:u32=16;
struct Snapshot {id:u32,p:usize,n:usize,pos:usize,start:u64,rows:String,standard:usize}
pub struct HudSurvey {path:std::path::PathBuf,seq:u32,job:Option<Snapshot>,next:u64,initialized:bool}
impl HudSurvey {
 pub fn new(dir:std::path::PathBuf)->Self{Self{path:dir.join("radar-probe.csv"),seq:0,job:None,next:0,initialized:false}}
 pub fn begin(&mut self,ui:&Ui,now:u64)->&'static str {
  if self.job.is_some(){return "BV radar probe: snapshot already running";}
  if self.seq>=SURVEY_LIMIT{return "BV radar probe: snapshot limit reached; restart game for a new session";}
  if !ui.supported(){return "BV radar probe: unsupported UI build";}
  let Some((p,n))=ui.header() else{return "BV radar probe: UI manager unavailable"};
  if n>SURVEY_MAX{return "BV radar probe: table exceeds safe snapshot limit";}
  if !self.initialized{
    // New session starts only after explicit key. Preserve previous report if possible.
    if self.path.is_file(){let _=std::fs::copy(&self.path,self.path.with_extension("previous.csv"));}
    if std::fs::write(&self.path,"snapshot,elapsed_ms,hash,class,vis_bits,hide_mask,state,visible\n").is_err(){return "BV radar probe: report unavailable";}
    self.initialized=true;
  }
  self.seq+=1;
  self.job=Some(Snapshot{id:self.seq,p,n,pos:0,start:now,rows:String::with_capacity(n*55),standard:0});
  self.next=now;
  "BV radar probe: snapshot started - hold current game state for 4 seconds"
 }
 pub fn tick(&mut self,ui:&Ui,now:u64)->Option<String>{
  if now<self.next{return None}
  let mut j=self.job.take()?;
  self.next=now+100;
  if now.saturating_sub(j.start)>4000||ui.header()!=Some((j.p,j.n)){return Some(format!("BV radar probe: snapshot {} aborted (table changed/timeout)",j.id))}
  let t=Instant::now();
  let count=(j.n-j.pos).min(SURVEY_BATCH);
  let mut data=[0u8;SURVEY_BATCH*16];
  if !read(j.p+j.pos*16,&mut data[..count*16]){return Some(format!("BV radar probe: snapshot {} aborted (table unreadable)",j.id))}
  for entry in data[..count*16].chunks_exact(16){
   if t.elapsed().as_micros()>1500{break}
   let h=u32::from_le_bytes(entry[..4].try_into().unwrap());
   let q=u64::from_le_bytes(entry[8..16].try_into().unwrap())as usize;
   let v=if ptr(q){pointer(q)}else{None};
   // The type predicate is the same already-used known-build predicate.
   // Class name only from the user's supplied Speedometer source (vtable).
   let minimap=v==Some(ui.base+0x0619EBA0);
   let class=if minimap{"minimap_vtable"}else{"standard"};
   if v.and_then(|vt|pointer(vt+0x28))==Some(ui.base+0x04DF8430){
    if let Some(b)=val::<59>(q){
     let vt2=u64::from_le_bytes(b[..8].try_into().unwrap())as usize;
     if Some(vt2)==v {
      let bits=u32::from_le_bytes(b[52..56].try_into().unwrap());
      let mask=u16::from_le_bytes(b[56..58].try_into().unwrap());let state=b[58];
      j.rows.push_str(&format!("{},{},{:08X},{},{},{},{},{}\n",j.id,now-j.start,h,class,bits,mask,state,component_visible(bits,mask,state)as u8));j.standard+=1;
     }else{j.rows.push_str(&format!("{},{},{:08X},changed,,,,\n",j.id,now-j.start,h));}
    }else{j.rows.push_str(&format!("{},{},{:08X},unreadable,,,,\n",j.id,now-j.start,h));}
   }else{j.rows.push_str(&format!("{},{},{:08X},{},,,,\n",j.id,now-j.start,h,if minimap{"minimap_unverified"}else{"other"}));}
   j.pos+=1;
  }
  if t.elapsed().as_micros()>5000{return Some(format!("BV radar probe: snapshot {} aborted (slow read)",j.id))}
  if j.pos<j.n{self.job=Some(j);return None}
  if ui.header()!=Some((j.p,j.n)){return Some(format!("BV radar probe: snapshot {} aborted (table changed)",j.id))}
  // Append only a complete snapshot, with no addresses or player data.
  use std::io::Write;
  match std::fs::OpenOptions::new().append(true).open(&self.path).and_then(|mut f|f.write_all(j.rows.as_bytes())){
   Ok(())=>Some(format!("BV radar probe: snapshot {} complete; {} entries, {} standard components",j.id,j.n,j.standard)),
   Err(_)=>Some(format!("BV radar probe: snapshot {} could not be saved",j.id)),
  }
 }
}

#[cfg(test)]
mod survey_tests {
 use super::*;
 #[test] fn unsupported_build_never_starts_snapshot(){
  let mut s=HudSurvey::new(std::env::temp_dir());
  let ui=Ui::default();
  assert_eq!(s.begin(&ui,0),"BV radar probe: unsupported UI build");
  assert!(s.tick(&ui,0).is_none());
  assert_eq!(s.seq,0);
 }
}
