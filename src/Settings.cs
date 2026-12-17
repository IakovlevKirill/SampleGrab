using System;
using System.Windows;
using System.Windows.Controls;

partial class App {
    internal class Preferences {
        public Window Dialog;
        public ComboBox Language;
        public CheckBox Automatic,Proxy,Intro;
        public bool Update;
        public Preferences(App editor){
            var panel=new StackPanel{Margin=new Thickness(24)};
            Dialog=new Window{Title=Lang.T("Настройки"),Width=430,SizeToContent=SizeToContent.Height,
                ResizeMode=ResizeMode.NoResize,WindowStartupLocation=WindowStartupLocation.CenterOwner,ShowInTaskbar=false,
                Background=editor.Theme("Panel"),Foreground=editor.Theme("Accent"),FontSize=14,Content=panel};
            var header=new DockPanel{Margin=new Thickness(0,0,0,24)};
            var update=new Button{Content=Lang.T("Обновить"),Height=32,Style=(Style)editor.Win.FindResource(typeof(Button))};
            update.Click+=(s,e)=>{Update=true;Dialog.DialogResult=true;};
            DockPanel.SetDock(update,Dock.Right);
            header.Children.Add(update);
            header.Children.Add(new TextBlock{Text="SampleGrab  ·  "+Release.Current,VerticalAlignment=VerticalAlignment.Center,FontSize=17,FontWeight=FontWeights.SemiBold});
            panel.Children.Add(header);
            var row=new DockPanel();
            Language=new ComboBox{Width=158,Height=28,VerticalContentAlignment=VerticalAlignment.Center,Foreground=editor.Theme("Ink")};
            Language.Items.Add("Русский");
            Language.Items.Add("English");
            Language.SelectedIndex=Options.NextRussian?0:1;
            DockPanel.SetDock(Language,Dock.Right);
            row.Children.Add(Language);
            row.Children.Add(new TextBlock{Text=Lang.T("Язык"),VerticalAlignment=VerticalAlignment.Center});
            panel.Children.Add(row);
            panel.Children.Add(new TextBlock{Text=Lang.T("Язык изменится после перезапуска."),FontSize=12,Foreground=editor.Theme("Soft"),Margin=new Thickness(0,6,0,12)});
            Func<string,bool,CheckBox> add=(title,enabled)=>{
                var box=new CheckBox{Content=Lang.T(title),IsChecked=enabled,Margin=new Thickness(0,13,0,0),Foreground=editor.Theme("Accent")};
                panel.Children.Add(box);
                return box;
            };
            Automatic=add("Проверять обновления при запуске",Release.Automatic(suppressionFile));
            Proxy=add("Использовать HTTP-прокси Windows",Options.UseProxy);
            Intro=add("Показывать заставку",Options.Intro);
            var buttons=new StackPanel{Orientation=Orientation.Horizontal,HorizontalAlignment=HorizontalAlignment.Right,Margin=new Thickness(0,26,0,0)};
            buttons.Children.Add(new Button{Content=Lang.T("Отмена"),IsCancel=true,Style=(Style)editor.Win.FindResource(typeof(Button)),Height=34,Margin=new Thickness(0,0,8,0)});
            var done=new Button{Content=Lang.T("Готово"),IsDefault=true,Style=(Style)editor.Win.FindResource("Primary"),Height=34};
            done.Click+=(s,e)=>Dialog.DialogResult=true;
            buttons.Children.Add(done);
            panel.Children.Add(buttons);
        }
    }

    void ShowSettings(){
        if(job!=null)return;
        var settings=new Preferences(this);
        settings.Dialog.Owner=Win;
        if(settings.Dialog.ShowDialog()!=true)return;
        bool hide=settings.Automatic.IsChecked!=true;
        Release.Suppress(suppressionFile,hide);
        if(hide)startupCheck.Cancel();
        if(!Options.Save(settings.Language.SelectedIndex==0,settings.Proxy.IsChecked==true,settings.Intro.IsChecked==true)){
            Notify(Lang.T("Не удалось сохранить параметры."));
            return;
        }
        ShowProxy(WinProxy.Read());
        if(settings.Update)CheckUpdate(null);
    }
}
