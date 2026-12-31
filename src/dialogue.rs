//! Finite, opt-in telemetry only. No influence on HUD visibility.
//! Subtitle count is cumulative; conversation variants are raw observations.
use std::{path::PathBuf,io::Write};
const DURATION:u64=60_000;
const PERIOD:u64=250;
const SESSIONS:u8=2;
const MARKS:u8=16;
#[derive(Clone,Copy,Debug,PartialEq,Eq)]
pub enum Signal{Subtitle,ConversationFalse,ConversationTrue}
impl Signal{
 pub fn name(self)->&'static str{match self{Self::Subtitle=>"subtitle_count",Self::ConversationFalse=>"conversation_6bb_arg0",Self::ConversationTrue=>"conversation_6bb_arg1"}}
}
#[derive(Default)]
struct Schedule{running:bool,start:u64,next:u64,session:u8,marker:u8,phase:usize}
impl Schedule{
 fn press(&mut self,now:u64)->bool{
  if self.running{if self.marker<MARKS{self.marker+=1;return true}return false}
  if self.session>=SESSIONS{return false}
  self.session+=1;self.marker=1;self.start=now;self.next=now;self.phase=0;self.running=true;true
 }
 fn expired(&self,now:u64)->bool{self.running&&now.saturating_sub(self.start)>=DURATION}
 fn due(&mut self,now:u64)->Option<Signal>{
  if !self.running||self.expired(now)||now<self.next{return None}
  self.next=now.saturating_add(PERIOD);
  let s=[Signal::Subtitle,Signal::ConversationFalse,Signal::ConversationTrue][self.phase];
  self.phase=(self.phase+1)%3;Some(s)
 }
}
pub struct DialogueSurvey{path:PathBuf,s:Schedule,rows:String,initialized:bool,next_vitals:u64}
impl DialogueSurvey{
 pub fn new(dir:PathBuf)->Self{Self{path:dir.join("dialogue-probe.csv"),s:Schedule::default(),rows:String::with_capacity(24_000),initialized:false,next_vitals:0}}
 pub fn running(&self)->bool{self.s.running}
 fn row(&mut self,now:u64,event:&str,signal:&str,value:&str,us:u128,ctx:[bool;3]){
  use std::fmt::Write as _;
  let _=writeln!(self.rows,"{},{},{},{},{},{},{},{},{},{}",self.s.session,now.saturating_sub(self.s.start),self.s.marker,event,signal,value,us,ctx[0]as u8,ctx[1]as u8,ctx[2]as u8);
 }
 pub fn press(&mut self,now:u64,ctx:[bool;3])->String{
  let was=self.s.running;
  if !self.s.press(now){return "BV dialogue probe: session or marker limit reached".into()}
  if !was{self.rows.clear();self.next_vitals=now;}
  self.row(now,"mark","","",0,ctx);
  if was{format!("BV dialogue probe: marker {}",self.s.marker)}else{"BV dialogue probe: recording 60 seconds; F12 marks actual radar changes".into()}
 }
 // Record values already read by the regular HUD; no new native calls.
 pub fn vitals(&mut self,now:u64,model:u64,value:[Option<f32>;3],max:[Option<f32>;2],base:[f32;3],fill:[f32;3],boost:bool,ctx:[bool;3],focus_rank:Option<i32>,rank_capacity:Option<f32>){
  if !self.running()||now<self.next_vitals{return}
  self.next_vitals=now+1000;
  self.row(now,"vitals","model",&model.to_string(),0,ctx);
  self.row(now,"vitals","boost",&(boost as u8).to_string(),0,ctx);
  self.row(now,"vitals","focus_special_max_rank",&focus_rank.map(|v|v.to_string()).unwrap_or_default(),0,ctx);
  self.row(now,"vitals","focus_rank_capacity",&rank_capacity.map(|v|v.to_string()).unwrap_or_default(),0,ctx);
  for (i,name) in ["health","stamina","focus"].iter().enumerate(){
   for (label,v) in [("raw",value[i]),("base",Some(base[i])),("fill",Some(fill[i])),("native_max",if i<2{max[i]}else{None})]{
    self.row(now,"vitals",&format!("{name}_{label}"),&v.map(|n|n.to_string()).unwrap_or_default(),0,ctx);
   }
  }
 }
 pub fn stop(&mut self,now:u64,reason:&str,ctx:[bool;3])->String{
  if !self.s.running{return "BV dialogue probe: inactive".into()}
  self.row(now,"stop",reason,"",0,ctx);self.s.running=false;
  let result=(||->std::io::Result<()>{
   if !self.initialized{
    if self.path.is_file(){let _=std::fs::copy(&self.path,self.path.with_extension("previous.csv"));}
    std::fs::write(&self.path,"session,elapsed_ms,marker,event,signal,value,call_us,wheel,blocking,soft\n")?;
    self.initialized=true;
   }
   std::fs::OpenOptions::new().append(true).open(&self.path)?.write_all(self.rows.as_bytes())
  })();
  if result.is_ok(){format!("BV dialogue probe: saved ({reason})")}else{"BV dialogue probe: could not save; check folder permissions".into()}
 }
 pub fn tick(&mut self,now:u64,ctx:[bool;3],mut read:impl FnMut(Signal)->Option<i64>)->Option<String>{
  if !self.running(){return None}
  if self.s.expired(now){return Some(self.stop(now,"complete",ctx))}
  let sig=self.s.due(now)?;
  let t=std::time::Instant::now();let value=read(sig);let us=t.elapsed().as_micros();
  self.row(now,"sample",sig.name(),&value.map(|v|v.to_string()).unwrap_or_default(),us,ctx);
  if us>5000{let msg=self.stop(now,"slow_read",ctx);self.s.session=SESSIONS;return Some(msg)}
  // An absent SDK export or native is represented by an empty value, never by false.
  None
 }
}
#[cfg(test)]
mod tests{
 use super::*;
 #[test]fn opt_in_and_staggered(){let mut s=Schedule::default();assert_eq!(s.due(0),None);assert!(s.press(10));assert_eq!(s.due(10),Some(Signal::Subtitle));assert_eq!(s.due(259),None);assert_eq!(s.due(260),Some(Signal::ConversationFalse));assert_eq!(s.due(510),Some(Signal::ConversationTrue));assert_eq!(s.due(510),None)}
 #[test]fn deadline_and_markers(){let mut s=Schedule::default();s.press(0);assert!(s.press(500));assert_eq!(s.marker,2);assert!(!s.expired(59_999));assert!(s.expired(60_000));assert_eq!(s.due(60_000),None);}
 #[test]fn session_limit(){let mut s=Schedule::default();assert!(s.press(0));s.running=false;assert!(s.press(1));s.running=false;assert!(!s.press(2));}
 #[test]fn report_contains_marks_and_samples(){
  let dir=std::env::temp_dir().join(format!("bv-dialogue-test-{}",std::process::id()));
  let _=std::fs::create_dir_all(&dir);let mut p=DialogueSurvey::new(dir.clone());
  assert!(p.tick(0,[false;3],|_|panic!("inactive")).is_none());
  p.press(10,[false;3]);p.tick(10,[false;3],|_|Some(42));p.press(20,[false;3]);
  p.tick(60_010,[false;3],|_|panic!("expired"));
  let report=std::fs::read_to_string(dir.join("dialogue-probe.csv")).unwrap();
  assert!(report.contains("1,0,1,sample,subtitle_count,42,"));
  assert!(report.contains("1,10,2,mark,"));
  assert!(report.contains("stop,complete,"));
  let _=std::fs::remove_dir_all(dir);
 }
 #[test]fn marker_limit(){let mut s=Schedule::default();s.press(0);for _ in 1..MARKS{assert!(s.press(1));}assert!(!s.press(1));assert_eq!(s.marker,MARKS);}
}
