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
// Covering screen identifiers from HUD Manager (MIT), 1.0.2.1.
const COVERING:[u32;9]=[0x01C46AD2,0x72417E17,0x4CE02008,0x81B00DFB,0x4BE46800,0x8BFDEBA1,0xD18A333E,0xA053BDA2,0x85F484DE];
const HASH:[u32;5]=[0x01C46AD2,0x4CE02008,0x2C790E9C,0x3D88F3F5,0x944FA9D9];
#[derive(Default)]
pub struct Ui {base:usize,p:[usize;5],vt:[usize;5],seen:[bool;5],known_table:bool, next:u64,refresh:u64,
    scan:Option<(usize,usize,usize,[usize;5])>, shop:Latch, pub hard:bool,pub explicit_hard:bool,pub soft:bool,pub wheel:bool,pub observed:[Option<bool>;5],pub covered:Option<bool>,pub covering_hash:Option<u32>,last_ok:u64, slow:u8}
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
    // Read the covering-screen table directly, independently of the weapon
    // wheel cache. The table identity and matching entry are checked twice.
    // The upstream screen rule uses the same visibility fields; its layout
    // is not restricted to the legacy component vtable.
    pub(crate) fn covering_screen(&self)->Option<(bool,Option<u32>)>{
        let (p,n)=self.header()?;
        if n>256{return None;}
        let mut table=[0u8;4096];
        if !read(p,&mut table[..n*16]){return None;}
        let mut active=None;
        for (i,e) in table[..n*16].chunks_exact(16).enumerate(){
            let h=u32::from_le_bytes(e[..4].try_into().ok()?);
            if !COVERING.contains(&h){continue;}
            let q=u64::from_le_bytes(e[8..16].try_into().ok()?) as usize;
            if !ptr(q){return None;}
            let bytes=val::<7>(q+0x34)?;
            if val::<16>(p+i*16)?.as_slice()!=e{return None;}
            let bits=u32::from_le_bytes(bytes[..4].try_into().ok()?);
            let mask=u16::from_le_bytes(bytes[4..6].try_into().ok()?);
            if component_visible(bits,mask,bytes[6]){active=Some(h);break;}
        }
        if self.header()!=Some((p,n)){return None;}
        Some((active.is_some(),active))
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
        let cover=self.covering_screen();self.covered=cover.map(|v|v.0);self.covering_hash=cover.and_then(|v|v.1);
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
        self.explicit_hard=self.shop.active||self.covered==Some(true)||v[0]==Some(true);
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


// The precise build and signature gate are shared with Ui::new. These
// fixed addresses/slot layouts are from the upstream MIT HUD Manager.
use crate::native_hud::{HudState,Slot,bonus_flag};
const SLOT_MANAGER:usize=0x078AEED0;
const PANEL:usize=0x074DFAC0;
const PANEL_POINTER:usize=0x09E24E00;
const PANEL_TYPE:usize=0x061C25E0;
const SLOT_IDS:[usize;6]=[34,62,63,60,87,79];
#[derive(Default)]
pub struct NativeHud {base:usize,next:u64,state:HudState}
impl NativeHud {
 pub fn new(ui:&Ui)->Self {
  // A second independent version fingerprint from HUD Manager.
  let base=ui.base;
  if ui.supported()&&val::<12>(base+0x0677FB61)==Some(*b"OceanWaveSim"){Self{base,..Self::default()}}else{Self::default()}
 }
 fn sample(&self)->Option<HudState>{
  let b=self.base;
  let m=pointer(b+SLOT_MANAGER)?;
  let generation=val::<1>(m+0x408)?;
  // One bounded 432-byte pointer table sample; known IDs only.
  let table=val::<432>(m+0x20+8*34)?;
  let mut states=[Slot::Unknown;6];
  for (i,id) in SLOT_IDS.into_iter().enumerate(){
   let offset=(id-34)*8;
   let q=u64::from_le_bytes(table[offset..offset+8].try_into().ok()?) as usize;
   let data=if ptr(q){val::<16>(q)}else{None};
   if let Some(data)=data{
    let number=u32::from_le_bytes(data[12..16].try_into().ok()?);
    if number==id as u32{
     if let Some(s)=Slot::decode(u32::from_le_bytes(data[..4].try_into().ok()?)){states[i]=s;continue;}
    }
   }
   if i!=5{return None;} // navigation is optional upstream
  }
  let panel=b+PANEL;
  let mut bonuses=[None;3];
  if pointer(b+PANEL_POINTER)==Some(panel)&&pointer(panel)==Some(b+PANEL_TYPE){
   if let Some(bytes)=val::<281>(panel+0x60){
    bonuses=[bonus_flag(bytes[0]),bonus_flag(bytes[0xB0]),bonus_flag(bytes[0x118])];
   }
   if pointer(b+PANEL_POINTER)!=Some(panel)||pointer(panel)!=Some(b+PANEL_TYPE){bonuses=[None;3];}
  }
  if pointer(b+SLOT_MANAGER)!=Some(m)||val::<1>(m+0x408)!=Some(generation){return None;}
  Some(HudState{radar:states[0],health:states[1],stamina:states[2],focus:states[3],oxygen:states[4],navigation:states[5],bonuses})
 }
 pub fn tick(&mut self,now:u64)->HudState{
  if self.base==0{return HudState::default();}
  if now>=self.next{
   let t=Instant::now();
   self.state=self.sample().unwrap_or_default();
   if t.elapsed().as_micros()>3000{self.state=HudState::default();self.next=now+750;}else{self.next=now+75;}
  }
  self.state
 }
}
