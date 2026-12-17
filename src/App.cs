using System;
using System.IO;
using System.Reflection;
using System.Threading;
using System.Threading.Tasks;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Input;
using System.Windows.Media;
using System.Windows.Markup;
using System.Windows.Threading;
using System.Windows.Shell;
using System.Diagnostics;
using System.Text.RegularExpressions;
using Microsoft.Win32;

[assembly:AssemblyTitle("SampleGrab")]
[assembly:AssemblyVersion("1.5.0.0")]
class App {
    public Window Win;
    public Wave Wave=new Wave();
    TextBox url,start,end;
    TextBlock status;
    Border drag;
    FrameworkElement marker;
    MonitorOut player;
    Slider volume;
    int lastVolume=80;
    bool volumeChanged;
    static readonly string volumeFile=Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData),"SampleGrab","volume.txt");
    readonly History history=new History(Path.Combine(Path.GetDirectoryName(volumeFile),"history.json"));
    DispatcherTimer clock=new DispatcherTimer{Interval=TimeSpan.FromMilliseconds(25)};
    readonly CancellationTokenSource startupCheck=new CancellationTokenSource();
    static readonly string suppressionFile=Path.Combine(Path.GetDirectoryName(volumeFile),"hide-update-prompts.txt");
    CancellationTokenSource job;
    bool closed,loop=true,mp3,updating,exporting,dragging;
    int position,playStart;
    Point? pressed;
    string saved;
    T Get<T>(string id) where T:class{return Win.FindName(id) as T;}
    Button Btn(string id){return Get<Button>(id);}
    TextBlock Label(string id){return Get<TextBlock>(id);}
    void Bind(string id,Action a){Btn(id).Click+=(s,e)=>a();}
    Audio Track{get{return Wave.Track;}}
    Brush Theme(string key){return (Brush)Win.FindResource(key);}
    void SelectButton(string id,bool selected){
        var button=Btn(id);
        if(selected){
            button.Background=Theme("Accent");
            button.Foreground=Theme("Ink");
        }else{
            button.ClearValue(Control.BackgroundProperty);
            button.ClearValue(Control.ForegroundProperty);
        }
    }
    [STAThread] public static void Main(){
        try{
            var app=new Application();
            var main=new App();
            app.DispatcherUnhandledException+=(s,e)=>{main.Error(e.Exception);e.Handled=true;};
            app.Run(main.Win);
        }catch(Exception e){MessageBox.Show(e.Message,"SampleGrab");}
    }
    public App(){
        using(var stream=Assembly.GetExecutingAssembly().GetManifestResourceStream("Main.xaml"))
            Win=(Window)XamlReader.Parse(Lang.Xaml(stream));
        Win.Loaded+=OnFirstLoad;
        WindowChrome.SetWindowChrome(Win,new WindowChrome{CaptionHeight=0,ResizeBorderThickness=new Thickness(5),GlassFrameThickness=new Thickness(0),CornerRadius=new CornerRadius(0)});
        start=Get<TextBox>("Start");end=Get<TextBox>("End");url=Get<TextBox>("Url");status=Label("Status");drag=Get<Border>("Drag");
        volume=Get<Slider>("Volume");
        try{
            int value;
            if(File.Exists(volumeFile)&&Int32.TryParse(File.ReadAllText(volumeFile),out value)&&value>=0&&value<=100)
                volume.Value=value;
        }catch(IOException){}catch(UnauthorizedAccessException){}
        ApplyVolume();
        volume.ValueChanged+=(s,e)=>{volumeChanged=true;ApplyVolume();};
        volume.PreviewMouseWheel+=(s,e)=>{volume.Value+=Math.Sign(e.Delta)*5;e.Handled=true;};
        Bind("Mute",()=>volume.Value=volume.Value>0?0:lastVolume);
        var host=Get<Grid>("WaveHost");host.Children.Add(Wave);
        marker=new Border{Width=3,Background=Brushes.White,BorderBrush=Brushes.Black,BorderThickness=new Thickness(1,0,1,0),IsHitTestVisible=false,HorizontalAlignment=HorizontalAlignment.Left,Margin=new Thickness(0,0,0,20),Visibility=Visibility.Hidden};
        host.Children.Add(marker);
        Wave.Change=OnSelection; Wave.Seek=Seek;
        Wave.SizeChanged+=(s,e)=>UpdatePosition();
        Wave.MouseWheel+=(s,e)=>UpdatePosition();
        Win.Closing+=(s,e)=>{
            startupCheck.Cancel();
            if(job!=null){e.Cancel=true;closed=true;job.Cancel();Notify(Lang.T("Завершение…"));return;}
            Stop();if(Track!=null)Audio.Clear(Track.Folder);
            if(volumeChanged){
                try{
                    Directory.CreateDirectory(Path.GetDirectoryName(volumeFile));
                    File.WriteAllText(volumeFile,((int)volume.Value).ToString());
                }catch(IOException){}catch(UnauthorizedAccessException){}
            }
        };
        Get<DockPanel>("Header").MouseLeftButtonDown+=(s,e)=>{if(e.ClickCount==2)Win.WindowState=Win.WindowState==WindowState.Maximized?WindowState.Normal:WindowState.Maximized;else Win.DragMove();};
        Bind("Update",()=>CheckUpdate(null));
        Btn("Update").ToolTip=Lang.T("Проверить обновления")+" · "+Release.Current;
        Bind("Recent",ShowHistory);
        Bind("Pin",()=>{Win.Topmost=!Win.Topmost;SelectButton("Pin",Win.Topmost);});
        Bind("Folder",()=>{Directory.CreateDirectory(Audio.Library);Process.Start(new ProcessStartInfo("explorer.exe","\""+Audio.Library+"\""){UseShellExecute=false});});
        Bind("Minimize",()=>Win.WindowState=WindowState.Minimized);Bind("Exit",()=>Win.Close());
        url.TextChanged+=(s,e)=>Label("Hint").Visibility=url.Text==""?Visibility.Visible:Visibility.Hidden;
        url.KeyDown+=(s,e)=>{if(e.Key==Key.Enter){e.Handled=true;FromLink();}};
        Bind("Paste",()=>{url.Text=Clipboard.GetText().Trim();url.Focus();url.CaretIndex=url.Text.Length;});
        Bind("Load",()=>{if(job!=null)job.Cancel();else FromLink();});
        Bind("Browse",()=>{
            var d=new OpenFileDialog{Filter=Lang.T("Аудио и видео|*.wav;*.mp3;*.m4a;*.ogg;*.opus;*.flac;*.aac;*.webm;*.mp4;*.mkv;*.mov;*.aiff;*.wma|Все файлы|*.*")};
            if(d.ShowDialog(Win)==true)Open(d.FileName,true);
        });
        Bind("Demo",()=>Open(Path.Combine(Audio.Tools,"Neon Loop.wav"),true));
        Win.PreviewDragOver+=(s,e)=>{e.Effects=!dragging && job==null && e.Data.GetDataPresent(DataFormats.FileDrop)?DragDropEffects.Copy:DragDropEffects.None;e.Handled=true;};
        Win.PreviewDrop+=(s,e)=>{var files=e.Data.GetData(DataFormats.FileDrop) as string[];if(!dragging&&job==null&&files!=null&&files.Length>0)Open(files[0],true);e.Handled=true;};
        Bind("Plus",()=>Zoom(.55));Bind("Minus",()=>Zoom(1.82));Bind("Fit",()=>{Wave.Full();OnSelection();});
        Bind("Play",Toggle);Bind("Stop",()=>{Stop();position=Wave.A;UpdatePosition();});
        Bind("Loop",()=>{bool playing=player!=null;Stop();loop=!loop;Refresh();if(playing){position=Wave.A;Toggle();}});
        Bind("Wav",()=>Format(false));Bind("Mp3",()=>Format(true));Bind("Save",()=>Export(false));
        foreach(TextBox box in new[]{start,end}){
            box.LostKeyboardFocus+=(s,e)=>Commit();
            box.KeyDown+=(s,e)=>{if(e.Key==Key.Enter){Commit();Btn("Play").Focus();e.Handled=true;}};
            box.MouseWheel+=(s,e)=>{
                int delta=Math.Sign(e.Delta)*(Keyboard.Modifiers==ModifierKeys.Shift?1:10);
                if(box==start)Wave.A=Math.Max(0,Math.Min(Wave.B-1,Wave.A+delta));
                else Wave.B=Math.Max(Wave.A+1,Math.Min(Track.Length,Wave.B+delta));
                OnSelection();e.Handled=true;
            };
        }
        Win.PreviewKeyDown+=(s,e)=>{
            if(e.Key==Key.V && Keyboard.Modifiers==ModifierKeys.Control && !(Keyboard.FocusedElement is TextBox) && job==null){
                url.Text=Clipboard.GetText().Trim();url.Focus();url.CaretIndex=url.Text.Length;e.Handled=true;
            }
            if(e.Key==Key.Escape&&job!=null){job.Cancel();e.Handled=true;}
            if(e.Key==Key.Space && !(Keyboard.FocusedElement is TextBox) && Track!=null && job==null){if(!e.IsRepeat)Toggle();e.Handled=true;}
        };
        drag.MouseLeftButtonDown+=(s,e)=>{Btn("Save").Focus();pressed=e.GetPosition(drag);drag.CaptureMouse();};
        drag.LostMouseCapture+=(s,e)=>{if(Mouse.LeftButton==MouseButtonState.Pressed)pressed=null;};
        drag.MouseLeftButtonUp+=(s,e)=>{drag.ReleaseMouseCapture();if(pressed.HasValue)Notify(Lang.T("Удерживайте левую кнопку и тяните панель в Playlist."));pressed=null;};
        drag.MouseMove+=(s,e)=>{
            if(pressed.HasValue&&e.LeftButton==MouseButtonState.Pressed&&(e.GetPosition(drag)-pressed.Value).Length>4){
                pressed=null;drag.ReleaseMouseCapture();Export(true);
            }
        };
        clock.Tick+=(s,e)=>Tick();
        Label("Network").MouseLeftButtonUp+=(s,e)=>{
            if(job!=null)return;
            string question=Options.UseProxy?Lang.T("Отключить прокси и загружать по прямому соединению?"):
                Lang.T("Разрешить SampleGrab использовать прокси Windows для загрузок? Параметры Windows не изменятся.");
            if(MessageBox.Show(Win,question,"SampleGrab",MessageBoxButton.YesNo,MessageBoxImage.Question,MessageBoxResult.No)==MessageBoxResult.Yes){
                if(!Options.SetProxy(!Options.UseProxy))Notify(Lang.T("Не удалось сохранить параметры."));
                ShowProxy(WinProxy.Read());
            }
        };
        ShowProxy(WinProxy.Read());
        Win.Activated+=(s,e)=>{if(job==null)ShowProxy(WinProxy.Read());};
        Refresh();Notify(Lang.T("Откройте один трек или видео, которое разрешено скачивать."));
    }
    void OnFirstLoad(object sender,RoutedEventArgs e){
        Win.Loaded-=OnFirstLoad;
        var opening=SystemParameters.ClientAreaAnimation?AnimateOpening():null;
        CheckAtLaunch(opening);
    }
    internal Opening AnimateOpening(){
        var layer=new Opening();
        Get<Grid>("Root").Children.Add(layer);
        MouseButtonEventHandler click=(s,e)=>layer.Finish();
        KeyEventHandler key=(s,e)=>layer.Finish();
        Win.PreviewMouseDown+=click;
        Win.PreviewKeyDown+=key;
        layer.Unloaded+=(s,e)=>{
            Win.PreviewMouseDown-=click;
            Win.PreviewKeyDown-=key;
        };
        layer.Start();
        return layer;
    }
    void ShowProxy(WinProxy proxy){
        Label("Network").Text=proxy.Label;
        Label("Network").Cursor=Cursors.Hand;
        Label("Network").ToolTip=Lang.T("Нажмите, чтобы изменить разрешение на прокси Windows.");
    }
    void Zoom(double scale){
        int center=Wave.Left+Wave.WidthMs/2;
        if(scale<1&&Wave.B-Wave.A<Wave.WidthMs)center=(Wave.A+Wave.B)/2;
        Wave.Zoom(scale,center);UpdatePosition();
    }
    void Notify(string msg){status.Text=msg;status.ToolTip=msg;status.Foreground=Theme("Soft");Label("Signal").Text="■";}
    void ReportImport(string msg){
        Notify(msg);
        Label("Stage").Text=msg;
        var progress=Get<ProgressBar>("Progress");
        var match=Regex.Match(msg,@"(\d+(?:\.\d+)?)%$");
        progress.IsIndeterminate=!match.Success;
        if(match.Success)progress.Value=Double.Parse(match.Groups[1].Value,System.Globalization.CultureInfo.InvariantCulture);
    }
    void Error(Exception ex){
        if(ex is OperationCanceledException){Notify(Lang.T("Отменено"));return;}
        string t=ex.Message;
        string friendly=t;
        if(t.Contains("10048"))friendly=Lang.T("Windows 10048 · Нет свободного порта. Повторите через минуту.");
        else if(t.Contains("10061"))friendly=Lang.T("Соединение отклонено. Проверьте, запущен ли прокси.");
        else if(Regex.IsMatch(t,"proxy|timed out|resolve|connection|network",RegexOptions.IgnoreCase))friendly=Lang.T("Ошибка подключения. Подробности при наведении.");
        else if(Regex.IsMatch(t,"403|401|sign in|bot|forbidden|private",RegexOptions.IgnoreCase))friendly=Lang.T("Сервис ограничил доступ. Попробуйте другую публичную ссылку или откройте файл.");
        else if(Regex.IsMatch(t,"404|unavailable",RegexOptions.IgnoreCase))friendly=Lang.T("Запись недоступна. Проверьте ссылку и доступ к ней в браузере.");
        else if(t.Contains("Error opening")||t.Contains("Invalid data")||t.Contains("matches no streams"))friendly=Lang.T("Не удалось прочитать аудиодорожку. Попробуйте другой файл.");
        else if(t.Contains("ERROR:"))friendly=Lang.T("Ошибка загрузки. Подробности при наведении на сообщение.");
        Notify(friendly);status.ToolTip=t;status.Foreground=Theme("Accent");Label("Signal").Text="[!]";
    }
    void Refresh(){
        bool idle=job==null,ok=idle&&Track!=null;
        foreach(string id in new[]{"Paste","Browse","Url","Demo","Recent","Update"})Get<UIElement>(id).IsEnabled=idle;
        foreach(string id in new[]{"Fit","Minus","Plus","Controls","WaveHost","ExportBar"})Get<UIElement>(id).IsEnabled=ok;
        drag.Opacity=ok?1:.48;
        Get<FrameworkElement>("Intro").Visibility=Track==null&&idle?Visibility.Visible:Visibility.Collapsed;
        Get<FrameworkElement>("Loading").Visibility=!idle&&!exporting?Visibility.Visible:Visibility.Collapsed;
        Get<FrameworkElement>("WaveHost").Opacity=idle||exporting?1:.14;
        Btn("Load").Content=idle?Lang.T("Найти"):Lang.T("Отмена");
        Btn("Load").ToolTip=idle?Lang.T("Загрузить аудио по ссылке YouTube, TikTok или SoundCloud"):Lang.T("Отменить операцию");
        SelectButton("Loop",loop);
        SelectButton("Wav",!mp3);
        SelectButton("Mp3",mp3);
        Label("DragText").Text=exporting?Lang.T("Создаём файл…"):Lang.T("Перетащите в FL Studio");
    }
    bool Portable{get{return !File.Exists(Path.Combine(AppDomain.CurrentDomain.BaseDirectory,"unins000.exe"));}}
    async void CheckAtLaunch(Opening opening){
        if(!Release.Automatic(suppressionFile))return;
        var token=startupCheck.Token;
        try{
            var release=await Task.Run(()=>Release.Latest(token));
            if(release.Package(Release.Current,Portable)==null || !Release.Automatic(suppressionFile))return;
            while((opening!=null && opening.Parent!=null) || !Win.IsActive || job!=null || player!=null || Mouse.LeftButton==MouseButtonState.Pressed)
                await Task.Delay(750,token);
            if(!token.IsCancellationRequested && Release.Automatic(suppressionFile))CheckUpdate(release);
        }catch(Exception){
            // Offline startup stays silent. The manual check reports network errors.
        }
    }
    internal Window UpdateDialog(string title,string prompt,bool suppressed){

        var panel=new StackPanel{Margin=new Thickness(22)};
        var dialog=new Window{Title="SampleGrab",WindowStartupLocation=WindowStartupLocation.CenterOwner,
            Width=440,SizeToContent=SizeToContent.Height,ResizeMode=ResizeMode.NoResize,ShowInTaskbar=false,
            Background=Theme("Panel"),Foreground=Theme("Accent"),FontSize=14,Content=panel};
        panel.Children.Add(new TextBlock{Text=title,FontSize=17,FontWeight=FontWeights.SemiBold});
        panel.Children.Add(new TextBlock{Text=prompt,TextWrapping=TextWrapping.Wrap,Margin=new Thickness(0,12,0,16)});
        var hide=new CheckBox{Content=Lang.T("Больше не показывать"),Foreground=Theme("Accent"),IsChecked=suppressed};
        panel.Children.Add(hide);
        var buttons=new StackPanel{Orientation=Orientation.Horizontal,HorizontalAlignment=HorizontalAlignment.Right,Margin=new Thickness(0,22,0,0)};
        var later=new Button{Content=Lang.T("Позже"),IsCancel=true,Style=(Style)Win.FindResource(typeof(Button)),Height=34,Margin=new Thickness(0,0,8,0)};
        var apply=new Button{Content=Lang.T("Обновить"),Style=(Style)Win.FindResource("Primary"),Height=34};
        apply.Click+=(s,e)=>dialog.DialogResult=true;
        buttons.Children.Add(later);
        buttons.Children.Add(apply);
        panel.Children.Add(buttons);
        dialog.Loaded+=(s,e)=>later.Focus();
        NameScope.SetNameScope(dialog,new NameScope());
        dialog.RegisterName("HideUpdates",hide);
        return dialog;
    }
    bool ConfirmUpdate(string title,string prompt){
        var dialog=UpdateDialog(title,prompt,!Release.Automatic(suppressionFile));
        dialog.Owner=Win;
        var hide=(CheckBox)dialog.FindName("HideUpdates");
        bool approved=dialog.ShowDialog()==true;
        Release.Suppress(suppressionFile,hide.IsChecked==true);
        return approved;
    }
    async void CheckUpdate(Release pending){
        if(job!=null)return;
        startupCheck.Cancel();
        Stop();
        job=new CancellationTokenSource();
        var token=job.Token;
        Refresh();
        if(pending==null)ReportImport(Lang.T("Проверяем обновления…"));
        bool launched=false;
        try{
            bool portable=Portable;
            var release=pending??await Task.Run(()=>Release.Latest(token));
            token.ThrowIfCancellationRequested();
            var asset=release.Package(Release.Current,portable);
            if(asset==null){
                string current="SampleGrab "+Release.Current+"  ·  "+Lang.T("У вас последняя версия");
                Notify(current);
                if(!Release.Automatic(suppressionFile) && MessageBox.Show(Win,Lang.T("Включить проверку обновлений при запуске?"),current,
                    MessageBoxButton.YesNo,MessageBoxImage.Question,MessageBoxResult.No)==MessageBoxResult.Yes)
                    Release.Suppress(suppressionFile,false);
                return;
            }
            string prompt=portable?Lang.T("Скачать и запустить новую версию в соседней папке?"):Lang.T("Скачать и запустить установщик обновления?");
            prompt+="\n"+Lang.T("Редактор закроется. Текущее выделение не сохранится.");
            string title="SampleGrab "+Release.Current+" → "+release.tag_name+" ("+(asset.size/1000000)+" MB)";
            if(!ConfirmUpdate(title,prompt)){
                Notify(Lang.T("Обновление доступно по кнопке «Обновить»."));return;
            }
            ReportImport(Lang.T("Загружаем обновление…"));
            string file=await Task.Run(()=>release.Prepare(asset,portable,token));
            token.ThrowIfCancellationRequested();
            string args=portable?"":"/LANG="+(Options.Russian?"ru":"en")+(Options.UseProxy?" /TASKS=proxy":"");
            Process.Start(new ProcessStartInfo(file,args){UseShellExecute=true,WorkingDirectory=Path.GetDirectoryName(file)});
            launched=true;
        }catch(Exception e){
            if(token.IsCancellationRequested)Notify(Lang.T("Отменено"));else Error(e);
        }finally{
            Finish();
            if(launched && !closed)Win.Close();
        }
    }
    void ShowHistory(){
        var menu=new ContextMenu{PlacementTarget=Btn("Recent"),Placement=System.Windows.Controls.Primitives.PlacementMode.Bottom};
        foreach(var entry in history.Read()){
            var title=Regex.Replace(entry.Title,@"\s+"," ");
            if(title.Length>52)title=title.Substring(0,52)+"…";
            var row=new MenuItem{Header=new TextBlock{Text=title+"   ·   "+(entry.Local?Lang.T("Файл"):Audio.CheckLink(entry.Input))},ToolTip=entry.Input};
            row.Click+=(s,e)=>{
                if(!entry.Local)url.Text=entry.Input;
                Open(entry.Input,entry.Local);
            };
            menu.Items.Add(row);
        }
        if(menu.Items.Count==0)menu.Items.Add(new MenuItem{Header=Lang.T("История пуста"),IsEnabled=false});
        else{
            menu.Items.Add(new Separator());
            var clear=new MenuItem{Header=Lang.T("Очистить историю")};
            clear.Click+=(s,e)=>history.Clear();
            menu.Items.Add(clear);
        }
        menu.IsOpen=true;
    }
    void FromLink(){string link=url.Text.Trim();if(!link.Contains("://"))link="https://"+link;Open(link,false);}
    void Finish(){
        job.Dispose();job=null;exporting=false;Refresh();
        if(closed)Win.Close();
    }
    async void Open(string input,bool local){
        if(job!=null)return;
        Stop();job=new CancellationTokenSource();var current=job;ReportImport(Lang.T("Открываем запись…"));Refresh();
        var progress=new Progress<string>(m=>{if(job==current)ReportImport(m);});
        try{
            var proxy=WinProxy.Read();ShowProxy(proxy);
            var audio=await Task.Run(()=>Audio.Open(input,local,current.Token,((IProgress<string>)progress).Report,proxy));
            if(Track!=null)Audio.Clear(Track.Folder);
            Install(audio);
            if(local)url.Clear();
            try{history.Remember(input,audio.Title,local);}
            catch(IOException){Notify(Lang.T("Не удалось сохранить историю."));}
            catch(UnauthorizedAccessException){Notify(Lang.T("Не удалось сохранить историю."));}
        }catch(Exception ex){Error(ex);}finally{Finish();if(!closed&&Track!=null)Btn("Play").Focus();}
    }
    public void Install(Audio audio){
        Wave.Track=audio;Wave.Full();OnSelection();
        Label("Track").Text=audio.Title;
        Label("Stats").Text=audio.Stats.Summary;
        Label("Stats").Visibility=Visibility.Visible;
        Label("Track").ToolTip=audio.Source+"  ·  "+audio.Title;
        Notify(audio.Source+Lang.T("   ·   Пробел — слушать выделение. Тяните за края, чтобы уточнить границы."));Refresh();
    }
    void Format(bool value){if(mp3!=value){mp3=value;saved=null;Refresh();Notify(mp3?Lang.T("MP3   ·   320 кбит/с"):Lang.T("WAV   ·   44,1 кГц   ·   16 бит   ·   стерео"));}}
    void Commit(){
        if(updating||Track==null||job!=null)return;
        int a=Audio.Parse(start.Text),b=Audio.Parse(end.Text);
        if(a<0||b<=a||b>Track.Length){Notify(Lang.T("Введите время в пределах записи. Например, 01:23.450 или 83,45."));ShowTimes();return;}
        if(Wave.A!=a||Wave.B!=b){Wave.A=a;Wave.B=b;OnSelection();}
    }
    void ShowTimes(){
        updating=true;start.Text=Audio.Stamp(Wave.A);end.Text=Audio.Stamp(Wave.B);Label("Span").Text=Audio.Stamp(Wave.B-Wave.A);updating=false;
    }
    public void OnSelection(){
        Stop();saved=null;position=Wave.A;ShowTimes();Wave.InvalidateVisual();UpdatePosition();
    }
    void UpdatePosition(){
        if(Track==null)return;
        double x=Wave.X(position);
        marker.Visibility=x>=0&&x<=Wave.ActualWidth?Visibility.Visible:Visibility.Hidden;
        marker.RenderTransform=new TranslateTransform(x-1.5,0);
        Label("Position").Text=Audio.Stamp(position)+"  /  "+Audio.Stamp(Track.Length);
    }
    void Stop(){
        clock.Stop();if(player!=null){player.Dispose();player=null;}
        Btn("Play").Content="\uE768";
    }
    void Seek(int ms){
        bool playing=player!=null;Stop();
        if(ms<Wave.A||ms>=Wave.B){Wave.A=0;Wave.B=Track.Length;OnSelection();}
        position=Math.Min(ms,Wave.B-1);UpdatePosition();Btn("Play").Focus();if(playing)Toggle();
    }
    void ApplyVolume(){
        int v=(int)volume.Value;
        if(v>0)lastVolume=v;
        Btn("Mute").Content=v==0?"\uE74F":v<34?"\uE993":v<67?"\uE994":"\uE995";
        Btn("Mute").ToolTip=v==0?Lang.T("Вернуть звук"):Lang.T("Выключить звук");
        Label("VolumeText").Text=v+"%";
        if(player!=null){
            try{player.SetVolume(v);}catch(Exception ex){Stop();Error(ex);}
        }
    }
    void Toggle(){
        if(player!=null){Stop();return;}
        try{
            if(position<Wave.A||position>=Wave.B)position=Wave.A;
            playStart=position;
            player=new MonitorOut();player.Play(Track,playStart,Wave.B,loop&&playStart==Wave.A,(int)volume.Value);
            Btn("Play").Content="\uE769";clock.Start();
        }catch(Exception e){Stop();Error(e);}
    }
    void Tick(){
        if(player==null)return;
        try{
            int t=player.Elapsed();
            if(t<0){Stop();position=Wave.A;if(loop)Toggle();}
            else position=playStart+t%(Wave.B-playStart);
            UpdatePosition();
        }catch(Exception ex){Stop();Error(ex);}
    }
    public static DataObject FileDrop(string file){return new DataObject(DataFormats.FileDrop,new string[]{file});}
    async void Export(bool move){
        if(job!=null||Track==null)return;
        try{
            if(!File.Exists(saved)){
                Stop();exporting=true;job=new CancellationTokenSource();Refresh();
                Notify(move?Lang.T("Удерживайте кнопку мыши до готовности файла…"):Lang.T("Сохраняем в папку с сэмплами…"));
                int a=Wave.A,b=Wave.B;
                try{saved=await Task.Run(()=>Track.Save(a,b,mp3,job.Token));}
                finally{Finish();}
            }
            if(closed)return;
            Notify(Lang.T("Сохранено   ·   ")+saved);
            if(move){
                if(Mouse.LeftButton==MouseButtonState.Pressed){
                    dragging=true;
                    try{DragDrop.DoDragDrop(drag,FileDrop(saved),DragDropEffects.Copy);}
                    finally{dragging=false;}
                }
                else Notify(Lang.T("Файл готов. Перетащите панель ещё раз."));
            }
        }catch(Exception ex){Error(ex);}
    }
}
