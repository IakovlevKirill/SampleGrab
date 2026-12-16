using System;
using System.Diagnostics;
using System.Globalization;
using System.Reflection;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Media;
using System.Windows.Media.Imaging;
using System.Windows.Threading;

// Draw above the live editor. No initialization or input waits for the animation.
sealed class Opening : FrameworkElement {
    readonly Stopwatch watch=new Stopwatch();
    readonly DispatcherTimer timer=new DispatcherTimer { Interval=TimeSpan.FromMilliseconds(16) };
    readonly BitmapImage field=new BitmapImage();
    readonly Geometry logo=Geometry.Parse("M0,24 L3,12 H8 L5,24 Z M6,30 L12,6 H17 L11,30 Z M12,36 L21,0 H26 L17,36 Z M21,30 L27,6 H32 L26,30 Z M30,24 L33,12 H38 L35,24 Z");
    readonly Brush[] shades=new Brush[32];
    internal double Phase { get; private set; }

    internal Opening(){
        IsHitTestVisible=false;
        ClipToBounds=true;
        using(var source=Assembly.GetExecutingAssembly().GetManifestResourceStream("Signal.png")){
            field.BeginInit();
            field.CacheOption=BitmapCacheOption.OnLoad;
            field.StreamSource=source;
            field.EndInit();
            field.Freeze();
        }
        for(int i=0;i<shades.Length;i++){
            byte v=(byte)(i*255/31);
            shades[i]=new SolidColorBrush(Color.FromRgb(v,v,v));
            shades[i].Freeze();
        }
        timer.Tick+=(s,e)=>Advance(watch.Elapsed.TotalSeconds/1.5);
        Unloaded+=(s,e)=>Finish();
    }
    internal void Start(){
        watch.Restart();
        timer.Start();
    }
    internal void Finish(){
        timer.Stop();
        watch.Stop();
        var parent=Parent as Panel;
        if(parent!=null)parent.Children.Remove(this);
    }
    static double Ease(double x){
        x=Math.Min(1,Math.Max(0,x));
        return x*x*(3-2*x);
    }
    internal void Advance(double t){
        Phase=t;
        if(t>=1){Finish();return;}
        Opacity=1-Ease((t-.76)/.24);
        InvalidateVisual();
    }
    protected override void OnRender(DrawingContext dc){
        double w=ActualWidth,h=ActualHeight,t=Phase,s=Math.Min(w/820,h/600);
        if(s<=0)return;
        dc.DrawRectangle(Brushes.Black,null,new Rect(0,0,w,h));
        double k=Math.Max(w/960,h/720)*1.14;
        dc.DrawImage(field,new Rect(w/2-(426+104*t)*k,h/2-360*k,960*k,720*k));
        dc.PushTransform(new TranslateTransform(w/2,h/2-20*s));
        dc.PushTransform(new ScaleTransform(s,s));
        double close=Ease((t-.69)/.28);
        for(int i=0;i<112;i++){
            double a=2*Math.PI*i/112, angle=a-Math.PI/2+.24*t;
            double pulse=.5+.5*Math.Sin(a*5-11*t)*Math.Cos(a*3+8*t);
            double noise=.5+.5*Math.Sin(89*i+12*t);
            double reach=3+6*pulse+7*noise*noise;
            double open=Ease((t-.075*(1+Math.Cos(a)))/.23);
            double size=open*(1-close);
            for(int j=0;j<reach;j++){
                double r=65+5.25*j+(1-open)*(39+17*noise)+close*(40+30*noise);
                double intensity=(.60+.40*noise)*Math.Min(1,reach-j)*size;
                double dot=1.85*(.7+.3*size);
                dc.DrawEllipse(shades[(int)(31*intensity)],null,new Point(Math.Cos(angle)*r,Math.Sin(angle)*r),dot,dot);
            }
        }
        double gain=Ease(t/.27);
        dc.PushTransform(new ScaleTransform(1+gain*.47,1+gain*.47));
        dc.PushTransform(new TranslateTransform(-19,-18));
        dc.DrawGeometry(shades[(int)(31*gain)],null,logo);
        dc.Pop();dc.Pop();
        var name=new FormattedText("S A M P L E G R A B",CultureInfo.InvariantCulture,FlowDirection.LeftToRight,
            new Typeface("Consolas"),15,shades[(int)(31*Ease((t-.10)/.24))],VisualTreeHelper.GetDpi(this).PixelsPerDip);
        dc.DrawText(name,new Point(-name.Width/2,166));
        dc.Pop();dc.Pop();
    }
}
