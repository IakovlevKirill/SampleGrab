using System;
using System.IO;
using System.Threading;
using System.Windows;
class CheckApp {
    static void Assert(bool b){if(!b)throw new Exception("Test failed");}
    [STAThread] static int Main(string[] args){
        try{
            Audio.Library=Path.GetFullPath("test-output");
            var argsList=new System.Collections.Generic.List<string>();
            WinProxy.Read(false).AddOptions(argsList);
            Assert(argsList.Count==2 && argsList[0]=="--proxy" && argsList[1]=="");
            bool blocked=false;
            try{WinProxy.Parse("").AddOptions(argsList);}catch(InvalidOperationException){blocked=true;}
            Assert(blocked);
            Assert(WinProxy.Parse("127.0.0.1:8888").Endpoint.Port==8888);
            Assert(WinProxy.Parse("http=a:4242;https=proxy.example:1234").Endpoint.Host=="proxy.example");
            Assert(WinProxy.Parse("http://x:y@localhost:1234").Endpoint==null);
            Assert(WinProxy.Parse("").Endpoint==null);
            Assert(Audio.Parse("1:07.53")==67530 && Audio.Parse("00:60")==-1);
            Assert(Audio.CheckLink("https://music.youtube.com/watch?v=aqz-KE-bpKQ&list=1")=="YouTube");
            Assert(Audio.CheckLink("https://youtu.be/aqz-KE-bpKQ?t=10")=="YouTube");
            Assert(Audio.CheckLink("https://soundcloud.com/artist/song")=="SoundCloud");
            Assert(Audio.CheckLink("https://soundcloud.com.example.org/test/song")==null);
            Assert(Audio.CheckLink("file:///C:/test.mp3")==null);
            Assert(Audio.CheckLink("https://youtube.com@bad.test/watch?v=aqz-KE-bpKQ")==null);
            foreach(string link in new[]{"https://www.tiktok.com/@artist.name/video/123456789?is_from_webapp=1", "https://vm.tiktok.com/ZTR45GpSF/", "https://vt.tiktok.com/ZSe4FqkKd", "https://tiktok.com/t/ZTRC5xgJp", "https://m.tiktok.com/share/video/1234"})
                Assert(Audio.CheckLink(link)=="TikTok" && !Audio.CleanLink(link).Contains("?"));
            foreach(string link in new[]{"https://www.tiktok.com/@artist", "https://www.tiktok.com/@abc/live", "https://vm.tiktok.com.evil.test/ABC", "https://www.tiktok.com/@a/video/123/extra", "https://evil@vm.tiktok.com/ABC", "https://tiktok.com/music/123", "https://vm.tiktok.com/a/b"})
                Assert(Audio.CheckLink(link)==null);
            Assert(Analysis.Tempo(new double[600])==null && Analysis.Tempo(new double[30])==null);
            foreach(int bpm in new[]{90,100,128,150,160}){
                var pulse=new double[2000];
                for(int i=1;i<=25;i++)pulse[(int)Math.Round(i*6000.0/bpm,MidpointRounding.AwayFromZero)]=1;
                Assert(Math.Abs((Analysis.Tempo(pulse)??0)-bpm)<=2);
            }
            var asset=new Release.Asset{name="SampleGrab-1.10.0-Windows-x64.zip",size=3,digest="sha256:ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad"};
            var release=new Release{tag_name="v1.10.0",assets=new[]{asset}};
            string offered=Path.Combine(Path.GetTempPath(),Guid.NewGuid()+".txt");
            try{
                Assert(Release.Automatic(offered));
                Release.Suppress(offered,false);
                Assert(Release.Automatic(offered));
                Release.Suppress(offered,true);
                Assert(!Release.Automatic(offered) && release.Package("1.5.0",true)!=null);
                Release.Suppress(offered,false);
                Assert(Release.Automatic(offered));
            }finally{File.Delete(offered);}
            var serializer=new System.Web.Script.Serialization.JavaScriptSerializer();
            var parsed=serializer.Deserialize<Release>(serializer.Serialize(release));
            Assert(parsed.Package("1.9.9",true).digest==asset.digest);
            parsed.assets[0].name="SampleGrab-1.10.0-Windows-x64-Setup.exe";
            Assert(parsed.Package("1.9.9",false).size==3);
            Assert(release.Package("1.9.9",true)==asset && release.Package("1.10.0",true)==null);
            Release.Verify(new MemoryStream(System.Text.Encoding.UTF8.GetBytes("abc")),asset);
            bool rejected=false;
            try{Release.Verify(new MemoryStream(new byte[3]),asset);}catch(InvalidDataException){rejected=true;}
            Assert(rejected);
            var history=new History(Path.Combine(Path.GetTempPath(),Guid.NewGuid()+".json"));
            try{
                for(int i=1;i<=23;i++)history.Remember("https://vm.tiktok.com/ABC"+i,"Трек "+i,false);
                history.Remember("https://vm.tiktok.com/ABC10?share=1","Updated",false);
                var items=history.Read();
                Assert(items.Count==20 && items[0].Title=="Updated" && items.FindAll(x=>x.Input=="https://vm.tiktok.com/ABC10").Count==1);
                history.Remember(Path.Combine(Audio.Tools,"Neon Loop.wav"),"Demo",true);
                Assert(history.Read()[0].Title=="Updated");
                history.Clear();
                Assert(history.Read().Count==0);
            }finally{history.Clear();}
            foreach(string path in args){
                var audio=Audio.Open(path,File.Exists(path),CancellationToken.None,Console.WriteLine);
                try{
                    Console.WriteLine(audio.Source+" "+audio.Title+" "+audio.Length);
                    string wav=audio.Save(123,1623,false,CancellationToken.None);
                    Assert(new FileInfo(wav).Length==264644);
                    Console.WriteLine(wav);
                    Console.WriteLine(audio.Save(123,1623,true,CancellationToken.None));
                    if(audio.Source==Lang.T("Файл")){
                        using(var player=new MonitorOut()){
                            player.Play(audio,123,223,true);
                            Thread.Sleep(260);
                            Console.WriteLine("Loop position "+player.Elapsed());
                            Assert(player.Elapsed()>100);
                        }
                    }
                }finally{Audio.Clear(audio.Folder);}
            }
            return 0;
        }catch(Exception e){Console.Error.WriteLine(e);return 1;}
    }
}
