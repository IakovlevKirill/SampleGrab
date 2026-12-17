using System;
using System.IO;
using System.Windows;
using System.Windows.Media;
using System.Windows.Media.Imaging;
using System.Threading;
using System.Windows.Controls;
using System.Reflection;
using System.Runtime.InteropServices;
using System.Linq;
using System.Windows.Threading;
class UiTest {
    static void CheckOpening(App app){
        var layer=app.AnimateOpening();
        layer.Advance(.48);
        Render(app,"opening.png",(int)app.Win.Width,(int)app.Win.Height);
        layer.Finish();
        if(layer.Parent!=null)throw new Exception("Cannot skip opening");
        layer=app.AnimateOpening();
        var frame=new DispatcherFrame();
        var timer=new DispatcherTimer{Interval=TimeSpan.FromMilliseconds(100)};
        var watch=System.Diagnostics.Stopwatch.StartNew();
        bool intermediate=false;
        timer.Tick+=(s,e)=>{
            if(layer.Phase>0 && layer.Phase<1 && !layer.IsHitTestVisible)
                intermediate=true;
            if(watch.ElapsedMilliseconds>=1650){timer.Stop();frame.Continue=false;}
        };
        timer.Start();
        Dispatcher.PushFrame(frame);
        if(!intermediate || layer.Parent!=null)
            throw new Exception("Startup animation did not settle");
        Console.WriteLine("OK startup animation");
    }
    [DllImport("winmm.dll")]static extern int waveOutGetVolume(IntPtr handle,out uint packed);
    static void CheckVolume(App app,int expected){
        const BindingFlags flags=BindingFlags.NonPublic|BindingFlags.Instance;
        var player=typeof(App).GetField("player",flags).GetValue(app);
        var handle=(IntPtr)typeof(MonitorOut).GetField("handle",flags).GetValue(player);
        uint packed;
        if(waveOutGetVolume(handle,out packed)!=0 || Math.Abs((int)(packed & 65535)-expected*655.35)>300 ||
           Math.Abs((int)(packed>>16)-expected*655.35)>300)throw new Exception("Unexpected preview volume "+packed);
        Console.WriteLine("OK volume "+expected+"% "+packed.ToString("X8"));
    }
    static void Render(App app,string file,int w,int h){
        var ui=(FrameworkElement)app.Win.Content;
        ui.Measure(new Size(w,h));ui.Arrange(new Rect(0,0,w,h));ui.UpdateLayout();
        var img=new RenderTargetBitmap(w,h,96,96,PixelFormats.Pbgra32);
        var encoder=new PngBitmapEncoder();img.Render(ui);encoder.Frames.Add(BitmapFrame.Create(img));
        using(var f=File.Create(file))encoder.Save(f);
    }
    [STAThread] static int Main(string[] args){
        try{
            Audio.Library=Path.GetFullPath("test-output");
            var application=new Application();
            Options.Russian=args.Length>0 && args[0]=="ru";
            Options.UseProxy=false;
            var history=new History(Path.Combine(Audio.Library,"ui-history.json"));
            history.Remember("https://www.tiktok.com/@artist/video/123456789","Loop",false);
            var app=new App(history);
            if((string)((Button)app.Win.FindName("Load")).Content!=(Options.Russian?"Найти":"Find") ||
               ((TextBlock)app.Win.FindName("BrowseCaption")).Text!=(Options.Russian?"Открыть файл":"Open file"))
                throw new Exception("Localization failed");
            Render(app,"initial.png",(int)app.Win.Width,(int)app.Win.Height);
            CheckOpening(app);
            var prompt=app.UpdateDialog("SampleGrab 1.5.0 → v1.6.0",Lang.T("Скачать и запустить установщик обновления?"),true);
            var hide=(CheckBox)prompt.FindName("HideUpdates");
            if(hide.IsChecked!=true || (string)hide.Content!=(Options.Russian?"Больше не показывать":"Don’t show again"))
                throw new Exception("Update preference failed");
            prompt.ContentRendered+=(s,e)=>{hide.IsChecked=false;prompt.DialogResult=false;};
            if(prompt.ShowDialog()!=false || hide.IsChecked!=false)throw new Exception("Update dialog failed");
            var track=Audio.Open(Path.Combine(Audio.Tools,"Neon Loop.wav"),true,CancellationToken.None,Console.WriteLine);
            try{
                if(track.Stats.Bpm!=120 || track.Stats.Rate!=44100 || track.Stats.Channels!=2)
                    throw new Exception("Unexpected analysis "+track.Stats.Summary);
                app.Install(track);app.Wave.A=2000;app.Wave.B=6000;app.OnSelection();
                app.Navigate("Settings");
                Render(app,"settings.png",(int)app.Win.Width,(int)app.Win.Height);
                if(((TextBlock)app.Win.FindName("PageTitle")).Text!=Lang.T("Настройки") || ((Grid)app.Win.FindName("AudioPage")).Visibility!=Visibility.Collapsed)
                    throw new Exception("Settings page failed");
                app.Navigate("Recent");
                Render(app,"history.png",(int)app.Win.Width,(int)app.Win.Height);
                if(((TextBlock)app.Win.FindName("PageTitle")).Text!=Lang.T("История"))throw new Exception("History page failed");
                history.Clear();
                app.Navigate("Editor");
                if(app.Wave.Track!=track || app.Wave.A!=2000 || app.Wave.B!=6000)throw new Exception("Lost selection");
                Render(app,"sample.png",(int)app.Win.Width,(int)app.Win.Height);
                Render(app,"small.png",(int)app.Win.MinWidth,(int)app.Win.MinHeight);
                var file=track.Save(app.Wave.A,app.Wave.B,false,CancellationToken.None);
                var mp3=track.Save(app.Wave.A,app.Wave.B,true,CancellationToken.None);
                if(new FileInfo(mp3).Length<1000)throw new Exception("Invalid MP3 export");
                if(!args.Contains("--no-audio")){
                    var slider=(Slider)app.Win.FindName("Volume");
                    var mute=(Button)app.Win.FindName("Mute");
                    slider.Value=0;
                    ((Button)app.Win.FindName("Play")).RaiseEvent(new RoutedEventArgs(Button.ClickEvent));
                    try {
                        CheckVolume(app,0);
                        slider.Value=17; CheckVolume(app,17);
                        mute.RaiseEvent(new RoutedEventArgs(Button.ClickEvent)); CheckVolume(app,0);
                        var silent=track.Save(app.Wave.A,app.Wave.B,false,CancellationToken.None);
                        if(!File.ReadAllBytes(file).SequenceEqual(File.ReadAllBytes(silent)))throw new Exception("Modified export");
                        mute.RaiseEvent(new RoutedEventArgs(Button.ClickEvent)); CheckVolume(app,17);
                        slider.Value=100; CheckVolume(app,100);
                    }finally{((Button)app.Win.FindName("Stop")).RaiseEvent(new RoutedEventArgs(Button.ClickEvent));}
                }
                var data=App.FileDrop(file);
                if(((string[])data.GetData(DataFormats.FileDrop))[0]!=file||new FileInfo(file).Length!=705644)throw new Exception("Invalid drop");
                Console.WriteLine("OK "+file+" "+String.Join(", ",data.GetFormats()));
            }finally{Audio.Clear(track.Folder);}
            return 0;
        }catch(Exception e){Console.Error.WriteLine(e);return 1;}
    }
}
