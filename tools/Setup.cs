using System;
using System.IO;
using System.Text;
using System.Diagnostics;
using System.Reflection;
using System.Threading.Tasks;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Media;
using System.Windows.Media.Animation;
using System.Windows.Shapes;
using Forms=System.Windows.Forms;

internal sealed class Setup : Window {
    readonly Grid layout = new Grid();
    readonly StackPanel main = new StackPanel();
    readonly StackPanel steps = new StackPanel();
    readonly TextBlock footer = new TextBlock(), brand = new TextBlock();
    readonly Button back = new Button(), next = new Button(), lang = new Button();
    TextBox pathBox; TextBlock pathStatus, progressText, errorText; Border progressFill; StackPanel tasks;
    bool fr, busy, failed; int page, pct; string target="", failure="";
    static Brush B(string hex){return (Brush)new BrushConverter().ConvertFromString(hex);}
    static Brush G(string a,string b){return new LinearGradientBrush((Color)ColorConverter.ConvertFromString(a),(Color)ColorConverter.ConvertFromString(b),35);}
    string L(string en,string french){return fr?french:en;}
    TextBlock T(string s,double size=14,string color="#AAB4C8",bool bold=false){
        return new TextBlock{Text=s,FontSize=size,Foreground=B(color),TextWrapping=TextWrapping.Wrap,FontWeight=bold?FontWeights.SemiBold:FontWeights.Normal};
    }
    void Add(Panel p,UIElement e,double top=0){FrameworkElement f=e as FrameworkElement;if(f!=null)f.Margin=new Thickness(0,top,0,0);p.Children.Add(e);}
    Border Card(UIElement child,string bg="#212333",string border="#423A54",double pad=16){return new Border{Child=child,Background=B(bg),BorderBrush=B(border),BorderThickness=new Thickness(1),CornerRadius=new CornerRadius(10),Padding=new Thickness(pad)};}
    void StyleButton(Button b,bool primary){
        b.Padding=new Thickness(17,10,17,10);b.FontSize=13;b.FontWeight=FontWeights.SemiBold;
        b.Foreground=B(primary?"#282238":"#DCE1EC");b.Background=primary?G("#EDB5CF","#B9A2F5"):B("#222A39");
        var factory=new FrameworkElementFactory(typeof(Border));factory.SetValue(Border.CornerRadiusProperty,new CornerRadius(8));factory.SetValue(Border.BackgroundProperty,new TemplateBindingExtension(Button.BackgroundProperty));factory.SetValue(Border.PaddingProperty,new TemplateBindingExtension(Button.PaddingProperty));
        var presenter=new FrameworkElementFactory(typeof(ContentPresenter));presenter.SetValue(ContentPresenter.HorizontalAlignmentProperty,HorizontalAlignment.Center);presenter.SetValue(ContentPresenter.VerticalAlignmentProperty,VerticalAlignment.Center);factory.AppendChild(presenter);
        var template=new ControlTemplate(typeof(Button));template.VisualTree=factory;
        var hover=new Trigger{Property=UIElement.IsMouseOverProperty,Value=true};hover.Setters.Add(new Setter(UIElement.OpacityProperty,0.87));template.Triggers.Add(hover);
        var disabled=new Trigger{Property=UIElement.IsEnabledProperty,Value=false};disabled.Setters.Add(new Setter(UIElement.OpacityProperty,0.45));template.Triggers.Add(disabled);b.Template=template;
    }
    public Setup(){
        Title="Better Vitals Setup";Width=840;Height=585;MinWidth=750;MinHeight=570;WindowStartupLocation=WindowStartupLocation.CenterScreen;ResizeMode=ResizeMode.CanMinimize;Background=B("#141925");FontFamily=new FontFamily("Segoe UI");
        fr=System.Globalization.CultureInfo.CurrentUICulture.TwoLetterISOLanguageName=="fr";
        target=Detect();Content=layout;layout.RowDefinitions.Add(new RowDefinition{Height=new GridLength(58)});layout.RowDefinitions.Add(new RowDefinition());layout.RowDefinitions.Add(new RowDefinition{Height=new GridLength(71)});layout.ColumnDefinitions.Add(new ColumnDefinition{Width=new GridLength(244)});layout.ColumnDefinitions.Add(new ColumnDefinition());
        var header=new DockPanel{Background=B("#171C28"),LastChildFill=true,Margin=new Thickness(0)};var title=T("BV   Better Vitals Setup",15,"#F0E9FA",true);title.VerticalAlignment=VerticalAlignment.Center;title.Margin=new Thickness(20,0,0,0);StyleButton(lang,false);lang.Margin=new Thickness(0,9,20,9);lang.Click+=(s,e)=>{if(!busy){CapturePath();fr=!fr;ShowPage();}};DockPanel.SetDock(lang,Dock.Right);header.Children.Add(lang);header.Children.Add(title);Grid.SetColumnSpan(header,2);layout.Children.Add(header);
        var aside=new StackPanel{Margin=new Thickness(24,22,22,18)};var backdrop=new Border{Background=G("#463049","#181E2E"),Child=aside,BorderBrush=B("#353344"),BorderThickness=new Thickness(0,1,1,1)};Grid.SetRow(backdrop,1);layout.Children.Add(backdrop);
        Add(aside,T("Better",28,"#F7F1FA",true));Add(aside,T("Vitals",28,"#E3ACD2",true));Add(aside,T("2.1.0   •   SalimLabz",12,"#C1B6D6"),10);Add(aside,steps,24);Add(aside,brand,25);brand.Foreground=B("#A69EB9");brand.FontSize=11;
        var content=new Border{Background=G("#23263A","#141925"),Padding=new Thickness(34,22,34,22),Child=main};main.VerticalAlignment=VerticalAlignment.Center;Grid.SetColumn(content,1);Grid.SetRow(content,1);layout.Children.Add(content);
        var foot=new DockPanel{Background=B("#171D29"),Margin=new Thickness(0),LastChildFill=true};var btns=new StackPanel{Orientation=Orientation.Horizontal,VerticalAlignment=VerticalAlignment.Center,Margin=new Thickness(0,0,25,0)};StyleButton(back,false);StyleButton(next,true);back.Margin=new Thickness(0,0,9,0);btns.Children.Add(back);btns.Children.Add(next);DockPanel.SetDock(btns,Dock.Right);foot.Children.Add(btns);footer.Foreground=B("#9DA7BA");footer.FontSize=11;footer.VerticalAlignment=VerticalAlignment.Center;footer.Margin=new Thickness(25,0,12,0);foot.Children.Add(footer);Grid.SetRow(foot,2);Grid.SetColumnSpan(foot,2);layout.Children.Add(foot);
        back.Click+=(s,e)=>{if(busy)return;CapturePath();if(page==0||page==3)Close();else{page=page==2?1:page-1;failed=false;ShowPage();}};
        next.Click+=(s,e)=>{if(busy)return;if(page==0){page=1;ShowPage();}else if(page==1){CapturePath();if(Valid(target))Install();}else if(page==2&&failed){page=1;failed=false;ShowPage();}else if(page==3)Close();};
        Closing+=(s,e)=>{if(busy)e.Cancel=true;};ShowPage();
    }
    static bool Valid(string p){try{return File.Exists(System.IO.Path.Combine(p,"ViceHook.dll"));}catch{return false;}}
    static string Detect(){string local=Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData);
        try{string h=System.IO.Path.Combine(local,@"GTA VI Better Vitals\installations.txt");if(File.Exists(h)){string[] lines=File.ReadAllLines(h);for(int i=lines.Length-1;i>=0;i--)if(Valid(lines[i]))return lines[i];}}catch{}
        foreach(string name in new[]{"VODKA","Vodka","Larp","Darner"}){string p=System.IO.Path.Combine(local,name,"mods");if(Valid(p))return p;}return System.IO.Path.Combine(local,"VODKA","mods");}
    void CapturePath(){if(page==1&&pathBox!=null)target=pathBox.Text.Trim().Trim('"');}
    void Heading(string label,string title,string sub){Add(main,T(label,11,"#CFB4F4",true));Add(main,T(title,29,"#FAF8FF",true),9);Add(main,T(sub,13),9);}
    void ShowPage(){
        main.Children.Clear();steps.Children.Clear();lang.Content=fr?"FR  /  EN":"EN  /  FR";lang.IsEnabled=!busy;brand.Text=L("Windows x64  •  Better Vitals","Windows x64  •  Better Vitals");
        string[] labels={L("Welcome","Bienvenue"),L("Destination","Destination"),L("Installation","Installation"),L("Complete","Terminé")};
        for(int i=0;i<4;i++){var r=new StackPanel{Orientation=Orientation.Horizontal};var d=new Border{Width=28,Height=28,CornerRadius=new CornerRadius(14),Background=B(i==page?"#D9B8F5":i<page?"#243C40":"#28263B"),BorderBrush=B(i==page?"#E4C9FF":"#564D68"),BorderThickness=new Thickness(1),Child=new TextBlock{Text=i<page?"✓":(i+1).ToString(),Foreground=B(i==page?"#282238":i<page?"#8CE4C6":"#A6A0B7"),FontSize=12,HorizontalAlignment=HorizontalAlignment.Center,VerticalAlignment=VerticalAlignment.Center}};r.Children.Add(d);var t=T(labels[i],13,i==page?"#F6EFFF":"#A8A4B9",i==page);t.Margin=new Thickness(12,0,0,0);t.VerticalAlignment=VerticalAlignment.Center;r.Children.Add(t);Add(steps,r,18);}
        footer.Text=L("Close GTA VI and its launcher before installing.","Fermez GTA VI et son lanceur avant l’installation.");back.Content=page==0?L("Cancel","Annuler"):page==3?L("Close","Fermer"):L("Back","Retour");back.Visibility=page==3?Visibility.Collapsed:Visibility.Visible;back.IsEnabled=!busy;next.IsEnabled=!busy;next.Content=page==0?L("Get started  →","Commencer  →"):page==1?L("Install  →","Installer  →"):page==2?L("Retry","Réessayer"):L("Finish  ✓","Terminer  ✓");
        if(page==0){
            Heading("BETTER VITALS  /  2.1.0",L("A cleaner way to play.","Une interface plus immersive."),L("Your health, stamina and focus — right where you need them.","Votre vie, endurance et concentration, directement sous le radar."));
            var hero=new StackPanel();Add(hero,T(L("Your in-game HUD","Votre HUD en jeu"),12,"#F0E9FA",true));var meters=new Grid();string[] c={"#E7A5BA","#80E2C7","#C1A8FF"},d={"#B87F99","#45A890","#8D78CE"},symbols={"♥","ϟ","◉"};double[] amounts={.86,.70,.92};
            for(int i=0;i<3;i++){meters.ColumnDefinitions.Add(new ColumnDefinition{Width=new GridLength(i==0?1.34:1,GridUnitType.Star)});var meter=new Grid{Height=26,Background=B("#35404E"),Margin=new Thickness(0,0,2,0)};var fill=new Border{Background=G(c[i],d[i]),HorizontalAlignment=HorizontalAlignment.Left};int j=i;meter.SizeChanged+=(s,e)=>fill.Width=Math.Max(0,e.NewSize.Width*amounts[j]);meter.Children.Add(fill);meter.Children.Add(new TextBlock{Text=symbols[i],Foreground=Brushes.White,FontSize=17,HorizontalAlignment=HorizontalAlignment.Center,VerticalAlignment=VerticalAlignment.Center});Grid.SetColumn(meter,i);meters.Children.Add(meter);}
            Add(hero,meters,18);Add(hero,T(L("Health                     Stamina                     Focus","Vie                       Endurance             Concentration"),11,"#C6C0D3"),8);Add(main,Card(hero,"#292538"),22);Add(main,T(L("✓  Automatic updates     ✓  Radar-synchronized HUD","✓  Mises à jour automatiques     ✓  HUD synchronisé au radar"),12,"#A9DCCB"),18);
        }else if(page==1){
            Heading("DESTINATION",L("Choose your game folder.","Choisir le dossier du jeu."),L("Select the mods folder containing ViceHook.dll.","Sélectionnez le dossier mods contenant ViceHook.dll."));
            pathStatus=T("",13,"#9BE7CE",true);Add(main,Card(pathStatus,"#1F2935","#3A5660"),22);
            Add(main,T(L("Installation folder","Dossier d’installation"),12,"#DDE2ED",true),17);
            var row=new DockPanel();var browse=new Button{Content=L("Browse…","Parcourir…")};StyleButton(browse,false);browse.Margin=new Thickness(8,0,0,0);DockPanel.SetDock(browse,Dock.Right);row.Children.Add(browse);pathBox=new TextBox{Text=target,Background=B("#111722"),Foreground=B("#E9E9F2"),BorderBrush=B("#3C465A"),Padding=new Thickness(9),FontFamily=new FontFamily("Consolas"),FontSize=12,VerticalContentAlignment=VerticalAlignment.Center};row.Children.Add(pathBox);Add(main,row,8);pathBox.TextChanged+=(s,e)=>CheckPath();browse.Click+=(s,e)=>{using(var dialog=new Forms.FolderBrowserDialog{Description=L("Select mods folder","Sélectionnez le dossier mods"),ShowNewFolderButton=false}){if(Directory.Exists(target))dialog.SelectedPath=target;if(dialog.ShowDialog()==Forms.DialogResult.OK){string p=dialog.SelectedPath;if(!Valid(p)&&Valid(System.IO.Path.Combine(p,"mods")))p=System.IO.Path.Combine(p,"mods");pathBox.Text=p;}}};CheckPath();
            Add(main,T(L("✓  Existing settings and calibration are preserved. Previous files are backed up.","✓  Les réglages et calibrations sont conservés. Les anciens fichiers sont sauvegardés."),12,"#A9CABB"),16);
        }else if(page==2){
            Heading("INSTALLATION",failed?L("Installation interrupted.","Installation interrompue."):L("Installing Better Vitals.","Installation de Better Vitals."),failed?L("Review the message and retry.","Vérifiez le message puis réessayez."):L("Checking files and applying the update safely.","Vérification et installation sécurisée des fichiers."));
            var p=new StackPanel();progressText=T("",13,"#E2DCEA",true);Add(p,progressText);var track=new Grid{Height=8,Background=B("#343C50")};progressFill=new Border{Background=G("#E7A6BF","#8EDBC3"),HorizontalAlignment=HorizontalAlignment.Left,CornerRadius=new CornerRadius(4),Width=0};track.Children.Add(progressFill);track.SizeChanged+=(s,e)=>UpdateProgress(pct);Add(p,track,13);tasks=new StackPanel();Add(p,tasks,14);Add(main,Card(p,"#1D2332","#3C4355"),23);errorText=T(failure,12,"#FFB5B9");Add(main,errorText,12);UpdateProgress(pct);
        }else{
            Add(main,T("✓",48,"#8CE4C6",true));Heading("BETTER VITALS  /  2.1.0",L("You're all set.","Tout est prêt."),L("Better Vitals is installed and ready to play.","Better Vitals est installé et prêt à jouer."));
            Add(main,Card(T(L("Keep the minimap enabled.\nTurn off Player Vitals in Settings → Interface → Player / Vehicle Status.","Gardez la mini-carte activée.\nDésactivez les jauges natives dans Paramètres → Interface → État du joueur / véhicule."),13,"#DCEEE6"),"#243E3C","#3B7262"),24);Add(main,T(L("Automatic updates are enabled. Enjoy the game!","Les mises à jour automatiques sont actives. Bon jeu !"),12,"#A9CABB"),16);
        }
        main.BeginAnimation(UIElement.OpacityProperty,new DoubleAnimation(.35,1,new Duration(TimeSpan.FromMilliseconds(220))));
    }
    void CheckPath(){CapturePath();bool ok=Valid(target);pathStatus.Text=ok?L("✓  Compatible ViceHook installation detected","✓  Installation ViceHook compatible détectée"):L("Select a folder containing ViceHook.dll","Sélectionnez un dossier contenant ViceHook.dll");pathStatus.Foreground=B(ok?"#9BE7CE":"#FFB5B9");next.IsEnabled=ok;}
    void UpdateProgress(int n){
        pct=Math.Max(pct,n);if(page!=2||progressFill==null)return;progressText.Text=L("Installation progress","Progression")+"     "+pct+"%";
        var parent=progressFill.Parent as Grid;double width=parent==null?0:parent.ActualWidth*pct/100.0;progressFill.BeginAnimation(FrameworkElement.WidthProperty,new DoubleAnimation(width,new Duration(TimeSpan.FromMilliseconds(170))));
        tasks.Children.Clear();string[] a={L("Verify package","Vérifier le paquet"),L("Prepare backup","Préparer la sauvegarde"),L("Apply files","Installer les fichiers"),L("Verify installation","Vérifier l’installation")};int[] limits={33,50,90,100};for(int i=0;i<a.Length;i++)Add(tasks,T((pct>=limits[i]?"✓  ":"○  ")+a[i],12,pct>=limits[i]?"#8CE4C6":"#AAB4C8"),6);
    }
    static void Extract(string resource,string destination){using(Stream source=Assembly.GetExecutingAssembly().GetManifestResourceStream(resource)){if(source==null)throw new IOException("Missing embedded resource: "+resource);using(var dest=File.Create(destination))source.CopyTo(dest);}}
    static string Q(string value){return "\""+value.Replace("\"","\\\"")+"\"";}
    void Install(){
        page=2;busy=true;failed=false;pct=0;failure="";ShowPage();string dest=target;string root=AppDomain.CurrentDomain.BaseDirectory;
        Task.Run(()=>{
            string temp=System.IO.Path.Combine(System.IO.Path.GetTempPath(),"BetterVitalsSetup-"+Guid.NewGuid().ToString("N"));var errors=new StringBuilder();bool ok=false;
            try{
                Directory.CreateDirectory(temp);Extract("SetupBackend.ps1",System.IO.Path.Combine(temp,"SetupBackend.ps1"));Extract("Manager-220.ps1",System.IO.Path.Combine(temp,"Manager-220.ps1"));
                var info=new ProcessStartInfo(System.IO.Path.Combine(Environment.SystemDirectory,@"WindowsPowerShell\v1.0\powershell.exe"),"-NoLogo -NoProfile -NonInteractive -ExecutionPolicy RemoteSigned -File "+Q(System.IO.Path.Combine(temp,"SetupBackend.ps1"))+" -Root "+Q(root.TrimEnd('\\'))+" -Target "+Q(dest.TrimEnd('\\'))){UseShellExecute=false,CreateNoWindow=true,RedirectStandardOutput=true,RedirectStandardError=true};
                using(var p=new Process{StartInfo=info}){p.OutputDataReceived+=(s,e)=>{int n;if(e.Data!=null&&e.Data.StartsWith("BVSTEP ")&&int.TryParse(e.Data.Substring(7),out n))Dispatcher.BeginInvoke(new Action(()=>UpdateProgress(n)));};p.ErrorDataReceived+=(s,e)=>{if(e.Data!=null)lock(errors)errors.AppendLine(e.Data);};p.Start();p.BeginOutputReadLine();p.BeginErrorReadLine();p.WaitForExit();ok=p.ExitCode==0;}
            }catch(Exception e){errors.AppendLine(e.Message);}finally{try{Directory.Delete(temp,true);}catch{}}
            Dispatcher.BeginInvoke(new Action(()=>{busy=false;failed=!ok;if(ok){page=3;}else{failure=errors.Length==0?L("Installation failed. Extract the entire archive and retry.","Échec. Extrayez l’archive complète puis réessayez."):errors.ToString().Trim();}ShowPage();}));
        });
    }
    [STAThread] static int Main(string[] args){try{var app=new Application();var w=new Setup();if(args.Length==1&&args[0]=="--selftest"){for(int i=0;i<4;i++){w.page=i;w.ShowPage();w.fr=!w.fr;w.ShowPage();}return 0;}app.Run(w);return 0;}catch(Exception e){if(args.Length==0)MessageBox.Show(e.Message,"Better Vitals Setup");return 1;}}
}
