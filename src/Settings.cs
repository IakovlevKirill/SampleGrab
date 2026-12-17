using System;
using System.IO;
using System.Windows;
using System.Windows.Automation;
using System.Windows.Controls;
using System.Windows.Media;

partial class App {
    string page="Editor",editorStatus;
    static string ProxyHint(WinProxy proxy){
        return proxy.Enabled && (proxy.Endpoint==null || proxy.Endpoint.Scheme!="http") ?
            Lang.T("В Windows нет HTTP-прокси. Выключите переключатель для прямого подключения.") :
            Lang.T("Если используете только VPN, оставьте этот переключатель выключенным.");
    }
    TextBlock proxyHint;
    bool collapsed;
    Grid Page{get{return Get<Grid>("Page");}}
    void ConfigurePages(){
        foreach(string name in new[]{"Editor","Recent","Settings"}){
            string id=name;
            Bind(id,()=>Navigate(id));
        }
        Bind("Collapse",()=>{
            if(Win.ActualWidth<890 && Win.WindowState==WindowState.Normal){Win.Width=920;collapsed=false;}
            else collapsed=!collapsed;
            Sidebar();
        });
        Win.SizeChanged+=(s,e)=>Sidebar();
        Get<Grid>("Root").SizeChanged+=(s,e)=>Sidebar();
        Sidebar();
        Navigate("Editor");
    }
    void Sidebar(){
        double width=Get<Grid>("Root").ActualWidth;
        bool compact=collapsed || (width>0 && width<890);
        Get<Border>("Sidebar").Width=compact?62:184;
        foreach(string id in new[]{"Wordmark","EditorText","RecentText","SettingsText"})
            Label(id).Visibility=compact?Visibility.Collapsed:Visibility.Visible;
        Btn("Collapse").Content=compact?"\uE76C":"\uE76B";
        Btn("Collapse").ToolTip=compact?Lang.T("Развернуть меню"):Lang.T("Свернуть меню");
    }
    internal void Navigate(string target){
        if(job!=null)return;
        if(page=="Editor" && target!="Editor"){Stop();editorStatus=status.Text;}
        page=target;
        foreach(string id in new[]{"Editor","Recent","Settings"})SelectButton(id,page==id);
        Label("PageTitle").Text=Label(page+"Text").Text;
        foreach(string id in new[]{"Sources","AudioPage","ExportBar"})
            Get<FrameworkElement>(id).Visibility=page=="Editor"?Visibility.Visible:Visibility.Collapsed;
        Page.Visibility=page=="Editor"?Visibility.Collapsed:Visibility.Visible;
        Page.Children.Clear();
        if(page=="Settings"){SettingsPage();Notify(Lang.T("Изменения сохраняются автоматически."));}
        else if(page=="Recent"){HistoryPage();Notify(Lang.T("Выберите трек, чтобы открыть его снова."));}
        else if(editorStatus!=null){Notify(editorStatus);editorStatus=null;}
    }
    TextBlock Caption(string text,bool small=false){
        return new TextBlock{Text=text,FontSize=small?12:15,FontWeight=small?FontWeights.Normal:FontWeights.SemiBold,
            Foreground=Theme(small?"Soft":"Accent"),TextTrimming=TextTrimming.CharacterEllipsis,VerticalAlignment=VerticalAlignment.Center};
    }
    DockPanel Row(string icon,string title,string hint,FrameworkElement action){
        var row=new DockPanel{Height=60,Margin=new Thickness(16,0,16,0)};
        DockPanel.SetDock(action,Dock.Right);
        row.Children.Add(action);
        row.Children.Add(new TextBlock{Text=icon,FontFamily=new FontFamily("Segoe MDL2 Assets"),FontSize=17,Width=36,VerticalAlignment=VerticalAlignment.Center});
        var labels=new StackPanel{VerticalAlignment=VerticalAlignment.Center,Margin=new Thickness(0,0,12,0)};
        labels.Children.Add(Caption(title));
        if(hint!=null){
            var detail=Caption(hint,true);
            if(action.Name=="ProxyToggle")proxyHint=detail;
            labels.Children.Add(detail);
        }
        row.Children.Add(labels);
        return row;
    }
    void Group(StackPanel stack,string title,params DockPanel[] rows){
        var label=Caption(Lang.T(title),true);
        label.Margin=new Thickness(4,14,0,8);
        stack.Children.Add(label);
        var group=new StackPanel();
        foreach(var row in rows){
            if(group.Children.Count>0)group.Children.Add(new Border{Background=Theme("Line"),Height=1,Margin=new Thickness(52,0,16,0)});
            group.Children.Add(row);
        }
        stack.Children.Add(new Border{Background=Theme("Panel"),BorderBrush=Theme("Line"),BorderThickness=new Thickness(1),CornerRadius=new CornerRadius(10),Child=group});
    }
    void SettingsPage(){
        Page.Children.Clear();
        var stack=new StackPanel{MaxWidth=710};
        Page.Children.Add(new ScrollViewer{Content=stack,VerticalScrollBarVisibility=ScrollBarVisibility.Auto});
        var lang=new ComboBox{Width=140,Height=30,VerticalAlignment=VerticalAlignment.Center,VerticalContentAlignment=VerticalAlignment.Center,Foreground=Theme("Ink")};
        lang.Items.Add("Русский");lang.Items.Add("English");
        lang.SelectedIndex=Options.NextRussian?0:1;
        AutomationProperties.SetName(lang,Lang.T("Язык"));
        Func<string,bool,CheckBox> toggle=(title,on)=>{
            var box=new CheckBox{IsChecked=on,Style=(Style)Win.FindResource("Switch")};
            AutomationProperties.SetName(box,Lang.T(title));
            return box;
        };
        var intro=toggle("Показывать заставку",Options.Intro);
        var proxy=toggle("HTTP-прокси для загрузок и обновлений",Options.UseProxy);
        proxy.Name="ProxyToggle";
        var automatic=toggle("Проверять обновления при запуске",Release.Automatic(suppressionFile));
        var update=new Button{Content=Lang.T("Обновить"),Height=32,Width=110,Style=(Style)Win.FindResource("Primary")};
        update.Click+=(s,e)=>CheckUpdate(null);
        Group(stack,"ИНТЕРФЕЙС",Row("\uE774",Lang.T("Язык"),Lang.T("Язык изменится после перезапуска."),lang),
            Row("\uE7F4",Lang.T("Показывать заставку"),null,intro));
        Group(stack,"СЕТЬ И ОБНОВЛЕНИЯ",Row("\uE701",Lang.T("HTTP-прокси для загрузок и обновлений"),ProxyHint(WinProxy.Read()),proxy),
            Row("\uE895",Lang.T("Проверять обновления при запуске"),null,automatic),
            Row("\uE946",Lang.T("Версия")+"  "+Release.Current,"SampleGrab  ·  Windows x64",update));
        Action save=()=>{
            if(!Options.Save(lang.SelectedIndex==0,proxy.IsChecked==true,intro.IsChecked==true)){
                Notify(Lang.T("Не удалось сохранить параметры."));SettingsPage();return;
            }
            ShowProxy(WinProxy.Read());
            Notify(Lang.T("Изменения сохраняются автоматически."));
        };
        lang.SelectionChanged+=(s,e)=>save();
        intro.Click+=(s,e)=>save();
        proxy.Click+=(s,e)=>{editorStatus=null;save();};
        automatic.Click+=(s,e)=>{
            try{Release.Suppress(suppressionFile,automatic.IsChecked!=true);}
            catch(Exception ex){Error(ex);SettingsPage();return;}
            if(automatic.IsChecked!=true)startupCheck.Cancel();
        };
    }
    void HistoryPage(){
        Page.Children.Clear();
        var items=history.Read();
        var content=new DockPanel();
        Page.Children.Add(content);
        var bar=new DockPanel{Height=42,Margin=new Thickness(0,0,0,12)};
        DockPanel.SetDock(bar,Dock.Top);
        content.Children.Add(bar);
        var clear=new Button{Content=Lang.T("Очистить историю"),IsEnabled=items.Count>0,Height=32};
        clear.Click+=(s,e)=>{history.Clear();HistoryPage();};
        DockPanel.SetDock(clear,Dock.Right);
        bar.Children.Add(clear);
        bar.Children.Add(Caption(Lang.T("Последние треки")+"   ·   "+items.Count+" / 20",true));
        if(items.Count==0){
            var empty=new StackPanel{VerticalAlignment=VerticalAlignment.Center,HorizontalAlignment=HorizontalAlignment.Center};
            var title=Caption(Lang.T("История пуста"));title.HorizontalAlignment=HorizontalAlignment.Center;
            title.Margin=new Thickness(0,0,0,6);
            empty.Children.Add(title);
            empty.Children.Add(Caption(Lang.T("Здесь появятся открытые файлы и ссылки."),true));
            content.Children.Add(empty);
            return;
        }
        var rows=new StackPanel();
        content.Children.Add(new ScrollViewer{Content=rows,VerticalScrollBarVisibility=ScrollBarVisibility.Auto,HorizontalScrollBarVisibility=ScrollBarVisibility.Disabled});
        foreach(var item in items){
            var button=new Button{ToolTip=item.Input,Background=Theme("Panel"),Padding=new Thickness(0),Margin=new Thickness(0,0,0,6)};
            var arrow=Caption("→");arrow.FontSize=20;
            var row=Row(item.Local?"\uE8A5":"\uE71B",item.Title,(item.Local?Lang.T("Файл"):Audio.CheckLink(item.Input))+"  ·  "+item.Input,arrow);
            button.SizeChanged+=(s,e)=>row.Width=Math.Max(0,button.ActualWidth-34);
            button.Content=row;
            button.Click+=(s,e)=>{if(!item.Local)url.Text=item.Input;Open(item.Input,item.Local);};
            rows.Children.Add(button);
        }
    }
}
