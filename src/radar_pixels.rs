//! Pixel detector for the existing 1920x1080 HUD geometry. No game memory.
pub const W:usize=370;pub const H:usize=195;
#[derive(Clone,Copy,Debug,PartialEq,Eq)]
pub enum Radar { Unknown=0, Hidden=1, Visible=2 }
fn pixel(p:&[u8],x:usize,y:usize)->&[u8]{&p[(y*W+x)*4..(y*W+x)*4+3]}
fn edge(p:&[u8],vertical:bool,i:usize,l:usize,r:usize)->(f32,f32){
 let mut hist=[0u16;256];let mut strong=0;
 for j in l..r{let (a,b)=if vertical{(pixel(p,i-2,j),pixel(p,i+2,j))}else{(pixel(p,j,i-2),pixel(p,j,i+2))};
 let d=(a[0].abs_diff(b[0]) as usize+a[1].abs_diff(b[1])as usize+a[2].abs_diff(b[2])as usize)/3;
 hist[d]+=1;if d>=6{strong+=1;}}
 let mut n=0;let mut median=0;for (i,v) in hist.iter().enumerate(){n+=*v as usize;if n>=(r-l+1)/2{median=i;break}}
 (median as f32,strong as f32/(r-l)as f32)
}
fn line(p:&[u8],v:bool,y:usize,l:usize,r:usize)->bool{
 let mut best=(0.,0.);for i in y-4..=y+4 {let e=edge(p,v,i,l,r);if e.0>best.0{best=e}}
 let mut bg=[0.;12];for (j,i) in (y-12..=y-7).chain(y+7..=y+12).enumerate(){bg[j]=edge(p,v,i,l,r).0;}
 bg.sort_by(f32::total_cmp);
 best.0>=12.&&best.1>=0.65&&(best.0+1.)/((bg[5]+bg[6])*0.5+1.)>=2.
}
pub fn detect(p:&[u8])->Radar{
 if p.len()!=W*H*4{return Radar::Unknown}
 // A flat black/protected/failed desktop capture is not evidence that radar is absent.
 let mut min=255u8;let mut max=0u8;
 for y in (0..H).step_by(7){for x in (0..W).step_by(7){for v in pixel(p,x,y){min=min.min(*v);max=max.max(*v);}}}
 if max-min<8{return Radar::Unknown}
 let t=line(p,false,20,50,315);let l=line(p,true,33,40,170);let r=line(p,true,333,40,170);
 if t&&l&&r {Radar::Visible} else if !t&&!r {Radar::Hidden} else if (t as u8+l as u8+r as u8)<=1{Radar::Hidden}else{Radar::Unknown}
}
#[derive(Default)]pub struct Stable {seen:bool,last:u8,count:u8,state:u8}
impl Stable{
 pub fn push(&mut self,raw:u8)->u8{if raw==0 {self.last=0;self.count=0;self.state=0;return 0}
 if raw==self.last{self.count=self.count.saturating_add(1)}else{self.last=raw;self.count=1}
 if self.count>=2 {if raw==2{self.seen=true}self.state=if self.seen{raw}else{0};}self.state}
}
#[cfg(test)]mod tests{use super::*;
 #[test]fn no_capture_is_unknown(){assert_eq!(detect(&vec![0;W*H*4]),Radar::Unknown);}
 #[test]fn geometry(){let mut p=vec![0;W*H*4];for y in 20..188{for x in 33..334{p[(y*W+x)*4..(y*W+x)*4+3].fill(70);}}assert_eq!(detect(&p),Radar::Visible);}
 #[test]fn debounce_and_arm(){let mut s=Stable::default();for v in [1,1,2]{assert_eq!(s.push(v),0);}assert_eq!(s.push(2),2);assert_eq!(s.push(1),2);assert_eq!(s.push(1),1);assert_eq!(s.push(0),0);}
}
