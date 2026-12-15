using System;
using System.Windows;
using System.Windows.Media;
using System.Windows.Input;
using System.Globalization;
class Wave : FrameworkElement {
    public Audio Track;
    public int A,B,Left,WidthMs;
    public Action Change;
    public Action<int> Seek;
    int mode,anchor;double x0;
    public static SolidColorBrush ColorOf(string hex){var b=(SolidColorBrush)new BrushConverter().ConvertFrom(hex);b.Freeze();return b;}
    static readonly Brush orange=ColorOf("#FF955B"),dim=ColorOf("#545B70"),shade=ColorOf("#402B27"),grid=ColorOf("#414557"),fg=ColorOf("#ACAFBC");
    public Wave(){Cursor=Cursors.Cross; SnapsToDevicePixels=true;}
    public void Full(){Left=A=0;WidthMs=B=Track.Length;InvalidateVisual();}
    public double X(int ms){return 9+(ms-Left)*(ActualWidth-18)/Math.Max(1,WidthMs);}
    int T(double x){return Math.Max(0,Math.Min(Track.Length,(int)Math.Round(Left+(x-9)*WidthMs/Math.Max(1,ActualWidth-18))));}
    public void Zoom(double factor,int center){
        if(Track==null)return;
        int w=Math.Min(Track.Length,Math.Max(100,(int)(WidthMs*factor)));
        Left=Math.Max(0,Math.Min(Track.Length-w,center-(int)((center-Left)*(double)w/WidthMs)));WidthMs=w;InvalidateVisual();
    }
    protected override void OnMouseWheel(MouseWheelEventArgs e){
        if(Track==null)return;
        if(Keyboard.Modifiers==ModifierKeys.Shift){Left=Math.Max(0,Math.Min(Track.Length-WidthMs,Left-Math.Sign(e.Delta)*WidthMs/5));InvalidateVisual();}
        else Zoom(e.Delta>0?0.65:1.55,T(e.GetPosition(this).X));
    }
    protected override void OnMouseLeftButtonDown(MouseButtonEventArgs e){
        if(Track==null)return;
        Keyboard.ClearFocus();x0=e.GetPosition(this).X; anchor=T(x0);
        double da=Math.Abs(x0-X(A)),db=Math.Abs(x0-X(B));
        mode=Math.Min(da,db)<=9?(da<db?1:2):3;CaptureMouse();
    }
    protected override void OnMouseMove(MouseEventArgs e){
        if(Track==null)return;
        double x=e.GetPosition(this).X;
        Cursor=Math.Min(Math.Abs(x-X(A)),Math.Abs(x-X(B)))<=9?Cursors.SizeWE:Cursors.Cross;
        if(!IsMouseCaptured || e.LeftButton!=MouseButtonState.Pressed)return;
        int t=T(x);
        if(mode==1)A=Math.Min(t,B-1);
        else if(mode==2)B=Math.Max(t,A+1);
        else if(Math.Abs(x-x0)>2 && t!=anchor){mode=4;A=Math.Min(t,anchor);B=Math.Max(t,anchor);}
        else return;
        Change();InvalidateVisual();
    }
    protected override void OnMouseLeftButtonUp(MouseButtonEventArgs e){
        if(!IsMouseCaptured)return;ReleaseMouseCapture();
        if(mode==3)Seek(anchor);mode=0;
    }
    protected override void OnRender(DrawingContext dc){
        double w=ActualWidth,h=ActualHeight;
        if(w<30||h<30)return;
        dc.DrawRectangle(Brushes.Transparent,null,new Rect(0,0,w,h));
        double cy=(h-20)*.5;
        if(Track==null){
            for(int i=10;i<w-10;i+=4){
                double v=Math.Pow(Math.Abs(i-w/2)/(w/2),4)*cy*(.28+.57*Math.Abs(Math.Sin(i*2.35)*Math.Cos(i*.044)));
                dc.DrawRectangle(grid,null,new Rect(i,h/2-v,2,2*v+1));
            }return;
        }
        double x1=X(A),x2=X(B),lo=Math.Max(0,x1),hi=Math.Min(w,x2);
        if(hi>lo)dc.DrawRectangle(shade,null,new Rect(lo,0,hi-lo,h-20));
        int step=WidthMs<20000?2:3;
        for(int x=9;x<w-9;x+=step){
            int p=Math.Min(Track.Peaks.Length-1,T(x)/10),q=Math.Min(Track.Peaks.Length,(T(x+step)+9)/10);
            int peak=Track.Peaks[p];for(int i=p+1;i<q;i++)peak=Math.Max(peak,Track.Peaks[i]);
            double v=Math.Max(1,Math.Pow(peak/32768.0,.72)*(cy-9));
            dc.DrawRectangle(x>=x1&&x<=x2?orange:dim,null,new Rect(x,cy-v,step-1,2*v));
        }
        for(int i=0;i<=5;i++){
            int t=Left+(int)(WidthMs*(i/5.0));
            string label=Audio.Stamp(t);if(WidthMs>10000)label=label.Split('.')[0];
            var ft=new FormattedText(label,CultureInfo.InvariantCulture,FlowDirection.LeftToRight,new Typeface("Consolas"),11,fg,VisualTreeHelper.GetDpi(this).PixelsPerDip);
            dc.DrawText(ft,new Point(Math.Max(6,Math.Min(w-ft.Width-6,X(t)-ft.Width/2)),h-17));
        }
        foreach(double x in new[]{x1,x2}){
            if(x<0||x>w)continue;
            dc.DrawRectangle(orange,null,new Rect(x-1,0,2,h-20));
            dc.DrawRoundedRectangle(orange,null,new Rect(x-6,cy-14,12,28),4,4);
            dc.DrawRectangle(shade,null,new Rect(x-1,cy-6,2,12));
        }
    }
}
