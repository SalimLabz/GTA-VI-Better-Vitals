// Better Vitals 2.1.0. Independent, click-through Windows HUD.
// Only reads pixels of the foreground game and our own named shared mailbox.
// No injection, no game writes, no hooks, no saved captures, no network.
using System;
using System.IO;
using System.IO.MemoryMappedFiles;
using System.Drawing;
using System.Drawing.Drawing2D;
using System.Drawing.Imaging;
using System.Runtime.InteropServices;
using System.Threading;
using System.Diagnostics;
using System.Windows.Forms;
using System.Collections.Generic;

internal static class RadarRenderer {
 const int Magic=0x42563237, Words=8+64*6, On=1, Hard=2, Soft=4, Wheel=8, External=16;
 const int RW=370,RH=195,TW=280,TH=160,Top=1015;
 static readonly string[] Names={"base","critical_fill","critical_icon","loss","notch","critical_join","loss_full","loss_join","boost_flash","boost_flash_join",
 "health_icon","health_fill","health_join","health_bonus","health_bonus_join","health_loss_icon","health_gain_icon",
 "stamina_icon","stamina_fill","stamina_join","stamina_bonus","stamina_bonus_join","stamina_loss_icon","stamina_gain_icon",
 "focus_icon","focus_fill","focus_join","focus_bonus","focus_bonus_join","focus_loss_icon","focus_gain_icon","armor_track","armor_fill",
 "gold_health_icon","gold_health_fill","gold_health_join","gold_health_bonus","gold_health_bonus_join","gold_health_gain_icon",
 "gold_stamina_icon","gold_stamina_fill","gold_stamina_join","gold_stamina_bonus","gold_stamina_bonus_join","gold_stamina_gain_icon",
 "gold_focus_icon","gold_focus_fill","gold_focus_join","gold_focus_bonus","gold_focus_bonus_join","gold_focus_gain_icon",
 "armor_left","armor_body","armor_right","health_sweep_body","health_sweep_right","stamina_sweep_body","stamina_sweep_right","focus_sweep_body","focus_sweep_right","oxygen_fill","oxygen_icon","oxygen_loss_icon","oxygen_gain_icon","focus_flash_right","focus_normal_right","gold_focus_normal_right","focus_bonus_flash_right","health_normal_right","gold_health_normal_right","stamina_normal_right","gold_stamina_normal_right","oxygen_join","oxygen_right","critical_right"};
 [StructLayout(LayoutKind.Sequential)] struct RECT {public int l,t,r,b;}
 [StructLayout(LayoutKind.Sequential)] struct PT {public int x,y; public PT(int a,int b){x=a;y=b;}}
 [StructLayout(LayoutKind.Sequential)] struct BLEND {public byte op,flags,alpha,format;}
 [StructLayout(LayoutKind.Sequential)] struct BI {public uint size;public int w,h; public ushort planes,bits;public uint compression,image; public int x,y;public uint used,important;}
 [DllImport("kernel32.dll")] static extern uint GetTickCount();
 [DllImport("user32.dll")] static extern bool SetProcessDPIAware();
 [DllImport("user32.dll")] static extern IntPtr GetForegroundWindow();
 [DllImport("user32.dll")] static extern uint GetWindowThreadProcessId(IntPtr h,out uint p);
 [DllImport("user32.dll")] static extern bool GetClientRect(IntPtr h,out RECT r);
 [DllImport("user32.dll")] static extern bool ClientToScreen(IntPtr h,ref PT p);
 [DllImport("user32.dll")] static extern bool IsIconic(IntPtr h);
 [DllImport("user32.dll")] static extern IntPtr GetDC(IntPtr h);
 [DllImport("user32.dll")] static extern int ReleaseDC(IntPtr h,IntPtr dc);
 [DllImport("user32.dll")] static extern bool IsWindowVisible(IntPtr h);
 [DllImport("user32.dll")] static extern bool ShowWindow(IntPtr h,int cmd);
 [DllImport("user32.dll")] static extern bool SetWindowPos(IntPtr h,IntPtr after,int x,int y,int w,int ht,uint flags);
 [DllImport("user32.dll")] static extern bool UpdateLayeredWindow(IntPtr h,IntPtr dst,ref PT pos,ref PT size,IntPtr src,ref PT at,uint key,ref BLEND blend,uint flags);
 [DllImport("gdi32.dll")] static extern IntPtr CreateCompatibleDC(IntPtr dc);
 [DllImport("gdi32.dll")] static extern IntPtr CreateDIBSection(IntPtr dc,ref BI b,uint usage,out IntPtr bits,IntPtr section,uint offset);
 [DllImport("gdi32.dll")] static extern IntPtr SelectObject(IntPtr dc,IntPtr o);
 [DllImport("gdi32.dll")] static extern bool DeleteObject(IntPtr o);
 [DllImport("gdi32.dll")] static extern bool DeleteDC(IntPtr dc);
 [DllImport("gdi32.dll")] static extern bool StretchBlt(IntPtr dest,int x,int y,int w,int h,IntPtr src,int sx,int sy,int sw,int sh,uint rop);
 [DllImport("gdi32.dll")] static extern bool GdiFlush();

 sealed class Layer:Form {
  public Layer(){FormBorderStyle=FormBorderStyle.None;ShowInTaskbar=false;StartPosition=FormStartPosition.Manual;TopMost=true;}
  protected override bool ShowWithoutActivation {get{return true;}}
  protected override CreateParams CreateParams {get{CreateParams p=base.CreateParams;p.ExStyle|=0x00080000|0x00000020|0x00000080|0x08000000;p.Style=unchecked((int)0x80000000);return p;}}
  protected override void WndProc(ref Message m){if(m.Msg==0x84){m.Result=new IntPtr(-1);return;}base.WndProc(ref m);}
 }
 sealed class Surface:IDisposable {
  public IntPtr DC,Bmp,Bits,Old;public Bitmap Image;public int W,H;
  public Surface(IntPtr screen,int w,int h){
   W=w;H=h;DC=CreateCompatibleDC(screen);BI b=new BI{size=40,w=w,h=-h,planes=1,bits=32};
   Bmp=CreateDIBSection(screen,ref b,0,out Bits,IntPtr.Zero,0);
   if(DC==IntPtr.Zero||Bmp==IntPtr.Zero||Bits==IntPtr.Zero){Dispose();throw new InvalidOperationException("DIB unavailable");}
   Old=SelectObject(DC,Bmp);if(Old==IntPtr.Zero||Old==new IntPtr(-1)){Dispose();throw new InvalidOperationException("DIB selection failed");}
   try{Image=new Bitmap(w,h,w*4,PixelFormat.Format32bppPArgb,Bits);}catch{Dispose();throw;}
  }
  public void Dispose(){if(Image!=null){Image.Dispose();Image=null;}if(Old!=IntPtr.Zero&&Old!=new IntPtr(-1)){SelectObject(DC,Old);Old=IntPtr.Zero;}if(Bmp!=IntPtr.Zero){DeleteObject(Bmp);Bmp=IntPtr.Zero;}if(DC!=IntPtr.Zero){DeleteDC(DC);DC=IntPtr.Zero;}}
 }
 struct Draw {public int id;public float x,y,w,h,a;}
 sealed class Frame {public uint stamp;public int flags,count,seq;public Draw[] items=new Draw[64];}
 sealed unsafe class Mail:IDisposable {
  MemoryMappedFile file;MemoryMappedViewAccessor view;int* p; byte* raw;
  public Mail(string name){file=MemoryMappedFile.OpenExisting(name,MemoryMappedFileRights.ReadWrite);view=file.CreateViewAccessor(0,Words*4,MemoryMappedFileAccess.ReadWrite);raw=null;view.SafeMemoryMappedViewHandle.AcquirePointer(ref raw);p=(int*)(raw+view.PointerOffset);if(Read(0)!=Magic){Dispose();throw new InvalidDataException("Mailbox version");}}
  int Read(int i){return Volatile.Read(ref p[i]);}
  public bool Stop{get{return Read(7)!=0;}}
  public void Status(bool ready,int radar){Volatile.Write(ref p[6],(ready?1:0)|(radar<<8));Volatile.Write(ref p[5],unchecked((int)GetTickCount()));}
  static float Float(int n){return *(float*)&n;}
  public bool Get(Frame f){
   int seq=Read(1);if(seq==0||(seq&1)!=0)return false;Thread.MemoryBarrier();
   uint stamp=unchecked((uint)Read(2));int flags=Read(3),count=Read(4);if(count<0||count>64)return false;
   for(int i=0;i<count;i++){int j=8+i*6;f.items[i]=new Draw{id=Read(j),x=Float(Read(j+1)),y=Float(Read(j+2)),w=Float(Read(j+3)),h=Float(Read(j+4)),a=Float(Read(j+5))};}
   Thread.MemoryBarrier();if(Read(1)!=seq)return false;
   f.stamp=stamp;f.flags=flags;f.count=count;f.seq=seq;return true;
  }
  public void Dispose(){if(view!=null){if(raw!=null){view.SafeMemoryMappedViewHandle.ReleasePointer();raw=null;}view.Dispose();view=null;}if(file!=null){file.Dispose();file=null;}}
 }
 sealed class Stable {
  int last,count,unknown;public int State;bool seen;
  public void Reset(){last=count=unknown=State=0;seen=false;}
  public int Push(int raw){
   if(raw==0){last=count=0;if(++unknown>=10){State=0;seen=false;}return State;}
   unknown=0;
   if(raw==last)count=Math.Min(3,count+1);else{last=raw;count=1;}
   if(count>=(raw==1?3:2)){if(raw==2)seen=true;State=seen?raw:0;}return State;
  }
 }
 // The actual minimap has priority over lookalike rectangles in the scene.
 // Only consecutive positive radio cues with absent minimap can enter radio mode.
 sealed class RadioLatch {
  int seen;uint until;
  public bool Push(bool cue,int raw,bool geometry,uint now){
   // A visible radar cancels radio immediately, even for a persistent white rectangle.
   if(!geometry||raw==2){seen=0;until=0;return false;}
   seen=cue&&raw==1?Math.Min(2,seen+1):0;
   if(seen>=2)until=unchecked(now+350);
   return seen>=2||(until!=0&&unchecked((int)(until-now))>0);
  }
 }
 static bool SameDraws(Frame a,Frame b){
  if(a.count!=b.count)return false;
  for(int i=0;i<a.count;i++){Draw x=a.items[i],y=b.items[i];
   if(x.id!=y.id||x.x!=y.x||x.y!=y.y||x.w!=y.w||x.h!=y.h||x.a!=y.a)return false;}
  return true;
 }
 static int Diff(byte[] p,int i,int j){return (Math.Abs(p[i]-p[j])+Math.Abs(p[i+1]-p[j+1])+Math.Abs(p[i+2]-p[j+2]))/3;}
 static readonly int[] Hist=new int[256];
 static int Edge(byte[] p,bool vertical,int i,int l,int r,out float frac){
  int[] hist=Hist;Array.Clear(hist,0,hist.Length);int strong=0;
  for(int j=l;j<r;j++){int a=vertical?(j*RW+i-2)*4:((i-2)*RW+j)*4;int b=vertical?(j*RW+i+2)*4:((i+2)*RW+j)*4;int d=Diff(p,a,b);hist[d]++;if(d>=6)strong++;}
  frac=(float)strong/(r-l);int n=0;for(int z=0;z<256;z++){n+=hist[z];if(n>=(r-l+1)/2)return z;}return 0;
 }
 static bool Line(byte[] p,bool v,int y,int l,int r){
  int best=0;float frac=0;for(int i=y-4;i<=y+4;i++){float f;int e=Edge(p,v,i,l,r,out f);if(e>best){best=e;frac=f;}}
  int[] bg=new int[12];int j=0;for(int i=y-12;i<=y+12;i++){if(Math.Abs(i-y)>=7){float f;bg[j++]=Edge(p,v,i,l,r,out f);}}Array.Sort(bg);
  return best>=12&&frac>=.65&&(best+1)/((bg[5]+bg[6])*.5+1)>=2;
 }
 static int Spread(byte[] p,int w,int h){int min=255,max=0;for(int y=0;y<h;y+=7)for(int x=0;x<w;x+=7)for(int k=0;k<3;k++){int c=p[(y*w+x)*4+k];min=Math.Min(min,c);max=Math.Max(max,c);}return max-min;}
 static int RadarEvidence(byte[] p){if(Spread(p,RW,RH)<8)return -1;
  bool t=Line(p,false,20,50,315),l=Line(p,true,33,40,170),r=Line(p,true,333,40,170);int n=(t?1:0)+(l?1:0)+(r?1:0);
  return n==3?2:(!t&&!r||n<=1)?1:0;
 }
 static int Detect(byte[] p,byte[] top){int raw=RadarEvidence(p);return raw<0?(Spread(top,TW,TH)>=12?1:0):raw;}
 static bool White(byte[] p,int x,int y){int i=((y-20)*TW+x-820)*4;int b=p[i],g=p[i+1],r=p[i+2];return Math.Min(Math.Min(b,g),r)>=185&&Math.Max(Math.Max(b,g),r)-Math.Min(Math.Min(b,g),r)<35;}
 static double WhiteFrac(byte[] p,int l,int t,int r,int b){int n=0;for(int y=t;y<b;y++)for(int x=l;x<r;x++)if(White(p,x,y))n++;return (double)n/((r-l)*(b-t));}
 // Keyboard wheel's paired bright header shapes; only positive evidence, native flag is still primary.
 static bool WheelCue(byte[] p){
  bool key=WhiteFrac(p,949,58,973,83)>.52&&WhiteFrac(p,937,48,985,54)<.20&&WhiteFrac(p,937,86,985,93)<.20;
  bool tab=WhiteFrac(p,866,98,954,104)>.78&&WhiteFrac(p,866,122,954,128)>.78||
           WhiteFrac(p,960,98,1048,104)>.78&&WhiteFrac(p,960,122,1048,128)>.78;
  return key&&tab;
 }
 // Four straight, bright borders of the selected station card, independent of station logo or text.
 static bool RadioWhite(byte[] p,int x,int y){int i=(y*TW+x)*4;int b=p[i],g=p[i+1],r=p[i+2];return Math.Min(Math.Min(b,g),r)>=160&&Math.Max(Math.Max(b,g),r)-Math.Min(Math.Min(b,g),r)<40;}
 static bool RadioEdge(byte[] p,bool horizontal,int start,int end,int lo,int hi){
  for(int j=start;j<end;j++){int n=0;for(int i=lo;i<hi;i++)if(horizontal?RadioWhite(p,i,j):RadioWhite(p,j,i))n++;
   if(n*100>75*(hi-lo))return true;}return false;
 }
 static bool RadioCue(byte[] p){return RadioEdge(p,true,8,18,90,190)&&RadioEdge(p,true,120,133,90,190)&&RadioEdge(p,false,78,89,18,122)&&RadioEdge(p,false,192,204,18,122);}
 // Radio has absolute precedence over a stale weapon-wheel flag.
 static bool ShouldDraw(int flags,int state,bool wheelCue){if((flags&(On|External))!=(On|External)||(flags&Hard)!=0||state==3)return false;
  if((flags&Wheel)!=0||wheelCue)return true;
  if(state==2)return true;if(state==1)return false;return (flags&Soft)==0;
 }
 static Bitmap[] Load(string dir){var a=new Bitmap[Names.Length];try{for(int i=0;i<a.Length;i++){using(var stream=new MemoryStream(File.ReadAllBytes(Path.Combine(dir,Names[i]+".png"))))using(var b=new Bitmap(stream)){a[i]=new Bitmap(b);}}return a;}catch{foreach(var b in a)if(b!=null)b.Dispose();throw;}}
 static bool Finite(float v){return !float.IsNaN(v)&&!float.IsInfinity(v);}
 static void Paint(Bitmap target,Bitmap[] art,Frame f,float sx,float sy){
  using(Graphics g=Graphics.FromImage(target))using(ImageAttributes attr=new ImageAttributes()){
   g.Clear(Color.Transparent);g.CompositingMode=CompositingMode.SourceOver;g.InterpolationMode=InterpolationMode.HighQualityBilinear;g.PixelOffsetMode=PixelOffsetMode.Half;attr.SetWrapMode(WrapMode.TileFlipXY);
   for(int i=0;i<f.count;i++){Draw d=f.items[i];if(d.id<0||d.id>=art.Length||!Finite(d.x)||!Finite(d.y)||!Finite(d.w)||!Finite(d.h)||!Finite(d.a)||d.w<=0||d.h<=0||d.a<=0||d.x<0||d.x+d.w>RW+1||d.y<Top||d.y+d.h>1081)continue;
    float x=d.x*sx,y=(d.y-Top)*sy,w=d.w*sx,h=d.h*sy;
    // Align shared slice boundaries on the render grid. In the 2x surface
    // this is a half-pixel physical grid, preserving subpixel movement.
    if(MeterSlice(d.id)){
     float end=(float)Math.Round((d.x+d.w)*sx,MidpointRounding.AwayFromZero);x=(float)Math.Round(x,MidpointRounding.AwayFromZero);w=end-x;if(w<=0)continue;
    }
    var image=art[d.id];var mat=new ColorMatrix();mat.Matrix33=Math.Min(1,d.a);attr.SetColorMatrix(mat);
    g.DrawImage(image,new PointF[]{new PointF(x,y),new PointF(x+w,y),new PointF(x,y+h)},new RectangleF(0,0,image.Width,image.Height),GraphicsUnit.Pixel,attr);
   }
  }
 }
 static bool MeterSlice(int id){return id==1||id==3||id==5||id==6||id==7||id==8||id==9||(id>=11&&id<=14)||(id>=18&&id<=21)||(id>=25&&id<=28)||(id>=34&&id<=37)||(id>=40&&id<=43)||(id>=46&&id<=49)||(id>=51&&id<=60)||id>=64;}
 // Reuse a tiny 2x HUD buffer; no extra game capture. Downsample once for
 // antialiased subpixel motion and avoid gaps at shared cap/body boundaries.
 static void PaintSmooth(Bitmap target,Bitmap hi,Bitmap[] art,Frame f,float sx,float sy){
  if(hi==null){Paint(target,art,f,sx,sy);return;}
  Paint(hi,art,f,sx*2,sy*2);
  using(var g=Graphics.FromImage(target)){
   g.CompositingMode=CompositingMode.SourceCopy;g.InterpolationMode=InterpolationMode.HighQualityBilinear;g.PixelOffsetMode=PixelOffsetMode.Half;
   using(var attr=new ImageAttributes()){attr.SetWrapMode(WrapMode.TileFlipXY);g.DrawImage(hi,new Rectangle(0,0,target.Width,target.Height),0,0,hi.Width,hi.Height,GraphicsUnit.Pixel,attr);}
  }
 }
 const int RadarIntervalMs=55,RenderIntervalMs=16;
 static long TicksForMs(int ms){return Math.Max(1L,Stopwatch.Frequency*(long)ms/1000L);}
 static bool Due(long now,long deadline){return now>=deadline;}
 static bool Capture(IntPtr screen,Surface s,PT p,int w,int h,int x,int y,int rw,int rh){
  return StretchBlt(s.DC,0,0,s.W,s.H,screen,p.x+(x*w+960)/1920,p.y+(y*h+540)/1080,(rw*w+960)/1920,(rh*h+540)/1080,0x00CC0020)&&GdiFlush();
 }
 static int SelfTest(string dir){
  if(!Due(0,0)||Due(54,55)||!Due(55,55)||RenderIntervalMs>=RadarIntervalMs)return 28;
  int f=On|External;if(ShouldDraw(f|Wheel,3,true)||ShouldDraw(f,3,false)||!ShouldDraw(f,2,false)||ShouldDraw(f,1,false)||!ShouldDraw(f|Wheel,1,false)||ShouldDraw(f|Hard|Wheel,2,true)||!ShouldDraw(f,1,true))return 2;
  var s=new Stable();if(s.Push(1)!=0||s.Push(2)!=0||s.Push(2)!=2||s.Push(1)!=2||s.Push(1)!=2||s.Push(1)!=1||s.Push(2)!=1||s.Push(2)!=2)return 3;
  for(int i=0;i<20;i++){if(s.Push(1)!=2||s.Push(0)!=2||s.Push(1)!=2||s.Push(2)!=2)return 15;}
  for(int i=0;i<9;i++){if(s.Push(0)!=2)return 16;}if(s.Push(0)!=0)return 17;
  s.Reset();if(s.Push(2)!=0||s.Push(2)!=2)return 18;
  var radioTest=new RadioLatch();
  // Regression: any number of matching rectangles cannot hide a visible radar.
  for(uint t=100;t<2000;t+=55)if(radioTest.Push(true,2,true,t))return 19;
  // Actual menu, including reopening, then instant exit on visible radar.
  if(radioTest.Push(true,1,true,2100)||!radioTest.Push(true,1,true,2155)||radioTest.Push(true,2,true,2210))return 22;
  if(radioTest.Push(true,1,true,2300)||!radioTest.Push(true,1,true,2355)||!radioTest.Push(false,0,true,2410)||radioTest.Push(false,0,true,2800))return 23;
  // Uncertain or uncaptured radar never starts a radio latch.
  if(radioTest.Push(true,0,true,2900)||radioTest.Push(true,0,true,2955)||radioTest.Push(true,1,false,3010))return 24;
  var f1=new Frame{count=1};var f2=new Frame{count=1};f1.items[0]=new Draw{id=1,x=2,a=.5f};f2.items[0]=f1.items[0];
  if(!SameDraws(f1,f2))return 20;f2.items[0].a=.6f;if(SameDraws(f1,f2))return 21;
  var p=new byte[RW*RH*4];var top=new byte[TW*TH*4];if(Detect(p,top)!=0)return 4;
  for(int y=20;y<188;y++)for(int x=33;x<334;x++)for(int k=0;k<3;k++)p[(y*RW+x)*4+k]=70;
  if(Detect(p,top)!=2)return 5;Array.Clear(p,0,p.Length);top[2]=80;if(Detect(p,top)!=1)return 6;
  Array.Clear(top,0,top.Length);if(RadioCue(top))return 13;
  for(int y=12;y<=127;y++)for(int x=82;x<=197;x++)if(y==12||y==127||x==82||x==197)for(int k=0;k<3;k++)top[(y*TW+x)*4+k]=230;
  if(!RadioCue(top))return 14;Array.Clear(top,0,top.Length);
  using(Bitmap sample=new Bitmap(4,4)){using(var g=Graphics.FromImage(sample))g.Clear(Color.Red);using(var dest=new Bitmap(370,65,PixelFormat.Format32bppPArgb)){
   var frame=new Frame{count=1};frame.items[0]=new Draw{id=0,x=34,y=1054,w=40,h=20,a=.5f};Paint(dest,new[]{sample},frame,1,1);var c=dest.GetPixel(45,45);if(c.R<220||c.A<115||c.A>140)return 7;}}
  using(Surface dib=new Surface(IntPtr.Zero,370,65))using(Bitmap tile=new Bitmap(4,4)){
   using(var g=Graphics.FromImage(tile))g.Clear(Color.Red);var frame=new Frame{count=1};frame.items[0]=new Draw{id=0,x=34,y=1054,w=40,h=20,a=.5f};
   Paint(dib.Image,new[]{tile},frame,1,1);int idx=(45*370+45)*4;int red=Marshal.ReadByte(dib.Bits,idx+2),alpha=Marshal.ReadByte(dib.Bits,idx+3);
   if(red<115||red>140||alpha<115||alpha>140)return 8;
  }
  string name="Local\\BV228SelfTest-"+Guid.NewGuid().ToString("N");
  using(var map=MemoryMappedFile.CreateNew(name,Words*4))using(var v=map.CreateViewAccessor()){
   v.Write(0,Magic);v.Write(4,1);v.Write(8,123);v.Write(12,On|External);v.Write(16,1);
   v.Write(32,0);v.Write(36,34f);v.Write(40,1054f);v.Write(44,40f);v.Write(48,20f);v.Write(52,.5f);
   using(Mail mail=new Mail(name)){var frame=new Frame();if(mail.Get(frame))return 9;v.Write(4,2);if(!mail.Get(frame)||frame.stamp!=123||frame.count!=1||frame.items[0].x!=34||frame.items[0].a!=.5f)return 10;
    mail.Status(true,2);if(v.ReadInt32(24)!=513||v.ReadInt32(20)==0)return 11;v.Write(28,1);if(!mail.Stop)return 12;}
  }
  if(!String.IsNullOrEmpty(dir)){var art=Load(dir);try{
   using(var dest=new Bitmap(370,65,PixelFormat.Format32bppPArgb))using(var hi=new Bitmap(740,130,PixelFormat.Format32bppPArgb)){
    // Exercise the real packaged normal focus texture at 100%, then its
    // two-part geometry at fractional width. Both endpoints must be rounded.
    var focusFrame=new Frame{count=1};focusFrame.items[0]=new Draw{id=25,x=243,y=1056,w=89,h=17,a=.90f};
    PaintSmooth(dest,hi,art,focusFrame,1,1);
    if(dest.GetPixel(331,41).A>65||dest.GetPixel(331,49).A<100)return 25;
    focusFrame.count=2;focusFrame.items[0]=new Draw{id=26,x=243,y=1056,w=50.3f,h=17,a=.90f};
    focusFrame.items[1]=new Draw{id=65,x=293.3f,y=1056,w=6,h=17,a=.90f};
    PaintSmooth(dest,hi,art,focusFrame,1,1);
    if(dest.GetPixel(298,41).A>65||dest.GetPixel(298,49).A<100)return 26;
    int mid=dest.GetPixel(285,49).A;
    if(Math.Abs(dest.GetPixel(292,49).A-mid)>12||Math.Abs(dest.GetPixel(293,49).A-mid)>12)return 27;
   }
  }finally{foreach(var b in art)b.Dispose();}}
  return 0;
 }
 [STAThread] static int Main(string[] args){
  try{if(args.Length>0&&args[0]=="--selftest")return SelfTest(args.Length>1?args[1]:null);
   if(args.Length!=4)return 1;int pid=int.Parse(args[0]);bool external=args[3]=="1";SetProcessDPIAware();try{File.WriteAllText(Path.Combine(args[2],"renderer.log"),"Better Vitals 2.1.7"+Environment.NewLine);}catch{}
   using(Process parent=Process.GetProcessById(pid))using(Mail mail=new Mail(args[1])){IntPtr screen=GetDC(IntPtr.Zero);if(screen==IntPtr.Zero)return 1;
    Layer layer=null;Surface output=null;Bitmap hi=null;Bitmap[] art=null;bool ready=false,shown=false;
    try{using(Surface radar=new Surface(screen,RW,RH))using(Surface top=new Surface(screen,TW,TH)){
     if(external){try{art=Load(args[2]);layer=new Layer();var handle=layer.Handle;ready=handle!=IntPtr.Zero;}catch{if(layer!=null)layer.Dispose();layer=null;ready=false;}}
     var pixels=new byte[RW*RH*4];var header=new byte[TW*TH*4];var stable=new Stable();var radioLatch=new RadioLatch();Frame current=new Frame(),scratch=new Frame(),painted=new Frame();int lastX=0,lastY=0,lastW=0,lastH=0,slow=0;bool wheelCue=false,wasWheel=false;uint wheelUntil=0;int wheelSeen=0;string priorLog="";int logCount=0;long perfSamples=0,perfRadar=0,perfHeader=0,perfPaint=0,perfSum=0,perfMax=0,perfSlow=0;int perfReports=0;uint perfAt=GetTickCount();
     long nextRadar=0,nextPaint=0;int state=0,slowPaint=0;bool radioActive=false,supersample=true;
     while(!parent.HasExited&&!mail.Stop){
      var timer=Stopwatch.StartNew();Application.DoEvents();
      IntPtr h=GetForegroundWindow();uint owner=0;RECT r;PT pos=new PT(0,0);GetWindowThreadProcessId(h,out owner);
      bool game=h!=IntPtr.Zero&&owner==(uint)pid&&!IsIconic(h)&&GetClientRect(h,out r)&&ClientToScreen(h,ref pos);
      // definite assignment for C# compiler, recapture the rect only for the valid foreground window
      r=new RECT();if(game)game=GetClientRect(h,out r);int w=r.r-r.l,ht=r.b-r.t;
      bool geometry=game&&w>=960&&ht>=540&&w<=7680&&ht<=4320&&Math.Abs(w*9-ht*16)<32;
      long clock=Stopwatch.GetTimestamp();
      bool captured=false,headerCaptured=false;
      if(!geometry){stable.Reset();state=0;wheelSeen=0;wheelCue=false;radioActive=radioLatch.Push(false,0,false,GetTickCount());nextRadar=0;wheelUntil=0;wasWheel=false;}
      else if(Due(clock,nextRadar)){
       // At most the previous 55ms capture rate, even if painting is faster.
       // No catch-up bursts after a slow capture or blocked desktop.
       nextRadar=clock+TicksForMs(RadarIntervalMs);
       var sense=Stopwatch.StartNew();int raw=0;bool cue=false,radio=false;
       if(Capture(screen,radar,pos,w,ht,0,865,370,195)){
        captured=true;Marshal.Copy(radar.Bits,pixels,0,pixels.Length);raw=RadarEvidence(pixels);
        if(raw!=2&&Capture(screen,top,pos,w,ht,820,20,280,160)){
         headerCaptured=true;Marshal.Copy(top.Bits,header,0,header.Length);
         if(raw<0)raw=Spread(header,TW,TH)>=12?1:0;
         cue=WheelCue(header);radio=raw==1&&!cue&&RadioCue(header);
        }
        if(raw<0)raw=0;
       }
       if(sense.ElapsedMilliseconds>100){raw=0;cue=false;radio=false;slow++;}else slow=0;
       nextRadar=Math.Max(nextRadar,Stopwatch.GetTimestamp()+TicksForMs(10));
       state=stable.Push(raw);wheelSeen=cue?Math.Min(2,wheelSeen+1):0;wheelCue=wheelSeen>=1;
       radioActive=radioLatch.Push(radio,raw,captured,GetTickCount());
       if(radioActive){wheelUntil=0;wasWheel=false;state=3;wheelCue=false;wheelSeen=0;}
      }
      if(mail.Get(scratch)){Frame swap=current;current=scratch;scratch=swap;}
      uint wall=GetTickCount();uint age=unchecked(wall-current.stamp);
      bool inWheel=geometry&&!radioActive&&((current.flags&Wheel)!=0||wheelCue);
      if(wasWheel&&!inWheel)wheelUntil=unchecked(wall+180);
      if(state==2)wheelUntil=0;wasWheel=inWheel;
      bool wheelGrace=wheelUntil!=0&&unchecked((int)(wheelUntil-wall))>0;
      // A stale game snapshot can keep the wheel's last values, but never a ghost over another window.
      bool active=ready&&geometry&&current.stamp!=0&&(age<15000||wheelCue)&&current.count>0&&ShouldDraw(current.flags,state,wheelCue||wheelGrace);
      if(active){
       try{int ow=Math.Max(1,(370*w+960)/1920),oh=Math.Max(1,(65*ht+540)/1080);int x=pos.x,y=pos.y+(Top*ht+540)/1080;
        bool resize=output==null||output.W!=ow||output.H!=oh;
        if(resize){if(output!=null)output.Dispose();if(hi!=null){hi.Dispose();hi=null;}output=new Surface(screen,ow,oh);if(supersample){try{hi=new Bitmap(ow*2,oh*2,PixelFormat.Format32bppPArgb);}catch{supersample=false;}}}
        bool moved=lastX!=x||lastY!=y||lastW!=ow||lastH!=oh;
        if((!shown||resize||moved||Due(Stopwatch.GetTimestamp(),nextPaint))&&(!shown||resize||moved||!SameDraws(painted,current))){
         nextPaint=Stopwatch.GetTimestamp()+TicksForMs(RenderIntervalMs);
         var paintTimer=Stopwatch.StartNew();PaintSmooth(output.Image,hi,art,current,w/1920f,ht/1080f);PT dst=new PT(x,y),size=new PT(ow,oh),src=new PT(0,0);BLEND blend=new BLEND{alpha=255,format=1};
         if(!UpdateLayeredWindow(layer.Handle,screen,ref dst,ref size,output.DC,ref src,0,ref blend,2))throw new InvalidOperationException("Layer update failed");
         if(!shown){SetWindowPos(layer.Handle,new IntPtr(-1),x,y,ow,oh,0x0010|0x0040);ShowWindow(layer.Handle,4);shown=true;}
         perfPaint++;
         // Fall back to the original 1x painter if supersampling is costly.
         slowPaint=paintTimer.ElapsedMilliseconds>=8?slowPaint+1:0;
         if(slowPaint>=3&&hi!=null){hi.Dispose();hi=null;supersample=false;}
         painted.count=current.count;Array.Copy(current.items,painted.items,current.count);lastX=x;lastY=y;lastW=ow;lastH=oh;
        }
       }catch{ready=false;}
      }
      if((!active||!ready)&&shown){ShowWindow(layer.Handle,0);shown=false;}
      // Dont switch back to native drawing just because another app took focus.
      // Report desktop-layer ownership independently of foreground visibility.
      bool layerOwned=ready&&(!game||geometry);
      string logState=String.Format("ready={0} geometry={1} radar={2} radio={3} wheelFlag={4} wheelCue={5} draw={6} visible={7}",layerOwned,geometry,state,radioActive,(current.flags&Wheel)!=0,wheelCue,active&&ready,layer!=null&&IsWindowVisible(layer.Handle));
      if(logCount<600&&logState!=priorLog){priorLog=logState;logCount++;try{File.AppendAllText(Path.Combine(args[2],"renderer.log"),DateTime.Now.ToString("HH:mm:ss.fff")+" "+logState+Environment.NewLine);}catch{}}
      // Report current detector state only, never queued historical transitions.
      mail.Status(layerOwned,state);
      long elapsed=timer.ElapsedMilliseconds;perfSamples++;if(captured)perfRadar++;if(headerCaptured)perfHeader++;perfSum+=elapsed;perfMax=Math.Max(perfMax,elapsed);if(elapsed>=10)perfSlow++;
      if(perfReports<24&&unchecked(wall-perfAt)>=15000){
       try{File.AppendAllText(Path.Combine(args[2],"renderer.log"),String.Format("PERF samples={0} radar={1} header={2} average_ms={3:F2} max_ms={4} over10ms={5} paints={6} supersample={7}",perfSamples,perfRadar,perfHeader,(double)perfSum/Math.Max(1,perfSamples),perfMax,perfSlow,perfPaint,supersample)+Environment.NewLine);}catch{}
       perfSamples=perfRadar=perfHeader=perfPaint=perfSum=perfMax=perfSlow=0;perfAt=wall;perfReports++;
      }
      if(slow>=3)break;
      // Wake on the next sensing or drawing deadline, independently. Poll
      // only at the slower prior cadence when no HUD is visible.
      long nowTicks=Stopwatch.GetTimestamp();long remainingRadar=geometry?Math.Max(0,nextRadar-nowTicks):TicksForMs(RadarIntervalMs);
      int renderDelay=active&&ready?Math.Max(1,RenderIntervalMs-(int)timer.ElapsedMilliseconds):RadarIntervalMs;
      int senseDelay=(int)Math.Min(RadarIntervalMs,Math.Max(1L,remainingRadar*1000L/Stopwatch.Frequency));
      Thread.Sleep(Math.Max(1,Math.Min(renderDelay,senseDelay)));
     }
    }}finally{mail.Status(false,0);if(layer!=null){ShowWindow(layer.Handle,0);layer.Dispose();}if(output!=null)output.Dispose();if(hi!=null)hi.Dispose();if(art!=null)foreach(var b in art)b.Dispose();ReleaseDC(IntPtr.Zero,screen);}
   }return 0;
  }catch{return 1;}
 }
}

