using System;
using System.IO;
using System.Reflection;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Threading;
using System.Windows.Media;
using System.Windows.Media.Imaging;

class ImportTest {
    [STAThread] static int Main(string[] args){
        var application=new Application();
        var assembly=Assembly.LoadFrom(Path.GetFullPath(args[0]));
        var type=assembly.GetType("App");
        var app=Activator.CreateInstance(type);
        var win=(Window)type.GetField("Win").GetValue(app);
        var dispatcher=Dispatcher.CurrentDispatcher;
        var body=(FrameworkElement)win.Content;
        body.Measure(new Size(780,553));body.Arrange(new Rect(0,0,780,553));body.UpdateLayout();
        var button=(Button)win.FindName("Load");
        var status=(TextBlock)win.FindName("Status");
        var track=(TextBlock)win.FindName("Track");
        Console.WriteLine(assembly.GetName().Version+" "+((TextBlock)win.FindName("Network")).Text);
        var runner=new DispatcherTimer{Interval=TimeSpan.FromMilliseconds(150)};
        int index=1,failed=0;
        string last="",oldName="";
        bool waiting=false;
        runner.Tick+=(s,e)=>{
            if(last!=status.Text){Console.WriteLine(status.Text);last=status.Text;}
            if((string)button.Content!="Загрузить" && (string)button.Content!="Load")return;
            if(waiting){
                if(oldName==track.Text){Console.WriteLine(status.ToolTip);failed++;}
                else{
                    Console.WriteLine("OK "+track.Text+"  "+((TextBox)win.FindName("End")).Text);
                    body.UpdateLayout();
                    var img=new RenderTargetBitmap(780,553,96,96,PixelFormats.Pbgra32);
                    var encoder=new PngBitmapEncoder();img.Render(body);encoder.Frames.Add(BitmapFrame.Create(img));
                    using(var f=File.Create("verified-"+index+".png"))encoder.Save(f);
                }
                index++;waiting=false;
            }
            if(index==args.Length){runner.Stop();win.Close();dispatcher.BeginInvokeShutdown(DispatcherPriority.Background);return;}
            oldName=track.Text;waiting=true;
            ((TextBox)win.FindName("Url")).Text=args[index];
            button.RaiseEvent(new RoutedEventArgs(Button.ClickEvent));
        };
        runner.Start();Dispatcher.Run();return failed;
    }
}
