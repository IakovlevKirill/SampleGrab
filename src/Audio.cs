using System;
using System.IO;
using System.IO.MemoryMappedFiles;
using System.Globalization;
using System.Runtime.InteropServices;
using System.Diagnostics;
using System.Text;
using System.Linq;
using System.Text.RegularExpressions;
using System.Threading;
using System.Threading.Tasks;
using System.Collections.Generic;
using Microsoft.Win32;

// Capture Windows settings for a single import, including all its fragments.
class WinProxy {
    public readonly Uri Endpoint;
    public readonly bool Enabled;
    public string Label {get{return !Enabled?Lang.T("Прокси · выкл."):Endpoint==null?Lang.T("Прокси Windows · недоступен"):Lang.T("Прокси Windows · ")+Endpoint.Authority;}}
    WinProxy(Uri endpoint,bool enabled=true){Endpoint=endpoint;Enabled=enabled;}
    public static WinProxy Read(){return Read(Options.UseProxy);}
    public static WinProxy Read(bool allowed){
        if(!allowed)return new WinProxy(null,false);
        try {
            using(var key=Registry.CurrentUser.OpenSubKey(@"Software\Microsoft\Windows\CurrentVersion\Internet Settings")){
                if(key!=null && Convert.ToInt32(key.GetValue("ProxyEnable",0))==1)
                    return Parse(key.GetValue("ProxyServer","").ToString());
            }
        }catch(System.Security.SecurityException){}catch(UnauthorizedAccessException){}
        return new WinProxy(null);
    }
    public static WinProxy Parse(string setting){
        string value=setting.Trim();
        if(value.Contains("=")){
            var pair=value.Split(';').Select(p=>p.Trim()).FirstOrDefault(p=>p.StartsWith("https=",StringComparison.OrdinalIgnoreCase));
            value=pair==null?"":pair.Substring(6).Trim();
        }
        Uri u;
        if(value.Length>0 && Uri.TryCreate(value.Contains("://")?value:"http://"+value,UriKind.Absolute,out u)
            && Regex.IsMatch(u.Scheme,@"^(https?|socks[45]|socks5h)$") && u.UserInfo=="" && u.Host!="" && u.Port>0
            && u.Query=="" && u.Fragment=="" && (u.AbsolutePath=="/" || u.AbsolutePath==""))
            return new WinProxy(u);
        return new WinProxy(null);
    }
    public void AddOptions(List<string> args){
        if(!Enabled){args.Add("--proxy");args.Add("");return;}
        if(Endpoint==null)throw new InvalidOperationException(Lang.T("Настройте HTTP-прокси в Windows или выключите его в настройках SampleGrab."));
        args.Add("--proxy");args.Add(Endpoint.GetLeftPart(UriPartial.Authority));
        // Bind only for an explicitly local IPv4 proxy, never for a remote server.
        if(Endpoint.Host=="127.0.0.1"){
            args.Add("--source-address");args.Add("127.0.0.1");
        }
    }
}

class Audio {
    public static readonly string Tools = Path.Combine(AppDomain.CurrentDomain.BaseDirectory,"tools");
    public static string Library = Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.MyMusic),"SampleGrab");
    public string Folder, Pcm, Title, Source;
    public int Length;
    public int[] Peaks;
    public Analysis Stats;
    public const int Rate=44100, Stride=441;
    public static int Frame(int ms){return (int)((long)ms*Rate/1000);}
    public static string Stamp(int t){return String.Format("{0:00}:{1:00}.{2:000}",t/60000,t/1000%60,t%1000);}
    public static int Parse(string s){
        var m=Regex.Match(s.Trim(),@"^(?:(\d{1,3}):)?(\d{1,4})(?:[,.](\d{1,3}))?$");
        if(!m.Success) return -1;
        int sec=int.Parse(m.Groups[2].Value);
        if(m.Groups[1].Success && sec>=60) return -1;
        return (int.Parse("0"+m.Groups[1].Value)*60+sec)*1000+int.Parse(m.Groups[3].Value.PadRight(3,'0'));
    }
    public static string CheckLink(string link){
        Uri u;
        if(!Uri.TryCreate(link,UriKind.Absolute,out u) || (u.Scheme!="https" && u.Scheme!="http") || !u.IsDefaultPort || u.UserInfo!="" || Regex.IsMatch(link,@"[\s""\\]")) return null;
        string host=u.IdnHost.ToLowerInvariant();
        if(TikTokLink(u)!=null)return "TikTok";
        if(Regex.IsMatch(host,@"^((www|m|music)\.)?youtube\.com$|^youtu\.be$")){
            if(host=="youtu.be" ? Regex.IsMatch(u.AbsolutePath,@"^/[\w-]{11}/?$") :
             (u.AbsolutePath=="/watch" && Regex.IsMatch(u.Query,@"[?&]v=[\w-]{11}(&|$)")) || Regex.IsMatch(u.AbsolutePath,@"^/(shorts|embed|live)/[\w-]{11}/?$")) return "YouTube";
        }
        if(Regex.IsMatch(host,@"^((www|m|on|api|api-v2)\.)?soundcloud\.com$|^snd\.sc$") &&
           (host=="on.soundcloud.com" || host=="snd.sc" || Regex.IsMatch(u.AbsolutePath,@"^/[^/]+/(?!sets/)[^/]+")))return "SoundCloud";
        return null;
    }
    static string TikTokLink(Uri u){
        string host=u.IdnHost.ToLowerInvariant();
        bool shortLink=host=="vm.tiktok.com" || host=="vt.tiktok.com";
        if(!shortLink && host!="www.tiktok.com" && host!="tiktok.com" && host!="m.tiktok.com")return null;
        string pattern=shortLink?@"^/[a-zA-Z0-9_]+/?$":@"^/(?:@[\w.-]+/video/[0-9]+|share/video/[0-9]+|t/[a-zA-Z0-9_]+)/?$";
        if(!Regex.IsMatch(u.AbsolutePath,pattern))return null;
        return "https://"+(shortLink?host:"www.tiktok.com")+u.AbsolutePath;
    }
    public static string CleanLink(string input){
        return CheckLink(input)=="TikTok"?TikTokLink(new Uri(input)):input;
    }
    static string Quote(string s){
        return "\""+Regex.Replace(s,@"(\\*)(""|$)",m=>m.Groups[1].Value+m.Groups[1].Value+(m.Groups[2].Value==""?"":"\\\""))+"\"";
    }
    [DllImport("kernel32.dll")]static extern IntPtr CreateJobObject(IntPtr attributes, string name);
    [DllImport("kernel32.dll")]static extern bool AssignProcessToJobObject(IntPtr job,IntPtr process);
    [DllImport("kernel32.dll")]static extern bool TerminateJobObject(IntPtr job,uint code);
    [DllImport("kernel32.dll")]static extern bool CloseHandle(IntPtr handle);
    static void Run(string program,string cwd,CancellationToken cancel,Action<string> line, params string[] args){
        cancel.ThrowIfCancellationRequested();
        var psi=new ProcessStartInfo(Path.Combine(Tools,program+".exe"),String.Join(" ",args.Select(Quote))){
            WorkingDirectory=cwd,UseShellExecute=false,CreateNoWindow=true,RedirectStandardError=true,RedirectStandardOutput=true,
            StandardOutputEncoding=Encoding.UTF8,StandardErrorEncoding=Encoding.UTF8};
        psi.EnvironmentVariables["DENO_NO_UPDATE_CHECK"]="1";
        foreach(string name in new[]{"HTTP_PROXY","HTTPS_PROXY","ALL_PROXY","NO_PROXY"})
            psi.EnvironmentVariables.Remove(name);
        using(var p=new Process{StartInfo=psi}){
            var log=new StringBuilder();
            p.OutputDataReceived+=(s,e)=>{if(e.Data!=null && line!=null)line(e.Data);};
            p.ErrorDataReceived+=(s,e)=>{if(e.Data!=null){if(log.Length>6000)log.Remove(0,3000); log.AppendLine(e.Data);}};
            p.Start();
            IntPtr group=CreateJobObject(IntPtr.Zero,null);
            try{
            bool assigned=group!=IntPtr.Zero && AssignProcessToJobObject(group,p.Handle);
            using(cancel.Register(()=>{try{if(assigned && TerminateJobObject(group,1))return;if(!p.HasExited)p.Kill();}catch{}})){
                p.BeginOutputReadLine(); p.BeginErrorReadLine();
                p.WaitForExit();
                cancel.ThrowIfCancellationRequested();
                if(p.ExitCode!=0){
                    string msg=log.ToString().Trim();
                    if(msg=="") msg=Lang.T("Операция прервана. Проверьте длительность и размер трека.");
                    throw new IOException(msg);
                }
            }
            }finally{if(group!=IntPtr.Zero)CloseHandle(group);}
        }
    }
    static void Download(string dir,string url,string format,WinProxy proxy,CancellationToken ct,Action<string> report){
        var args=new List<string>{
          "--ignore-config","--no-plugin-dirs","--no-playlist","--playlist-items","1","--no-cache-dir",
          "--encoding","utf-8","--js-runtimes","deno:"+Path.Combine(Tools,"deno.exe"),"--ffmpeg-location",Tools,
          "--socket-timeout","15","--retries","4","--extractor-retries","4","--fragment-retries","5",
          "--retry-sleep","extractor:linear=1:4","--retry-sleep","http:linear=1:4","--retry-sleep","fragment:linear=1:4",
          "--abort-on-unavailable-fragments","--newline","--progress-delta","0.3",
          "--match-filter","!is_live & duration <=? 7200","--max-filesize","512M","--no-simulate","--progress",
          "--print-to-file","%(title)s","title.txt","-f",format,"-o","input.%(ext)s"};
        if(CheckLink(url)=="TikTok")args.AddRange(new[]{"--use-extractors","TikTok,vm.tiktok"});
        proxy.AddOptions(args);args.Add("--");args.Add(url);
        Run("yt-dlp",dir,ct,l=>{
            if(l.StartsWith("[download]")) {
                var m=Regex.Match(l,@"\d+([.]\d+)?%");
                if(m.Success) report(Lang.T("Загрузка аудио   ")+m.Value);
            }
            else if(l.Contains("Downloading info JSON") || l.Contains("Downloading webpage"))report(Lang.T("Получаем сведения о записи…"));
            else if(l.Contains("Downloading hls") || l.Contains("Downloading m3u8"))report(Lang.T("Получаем аудиодорожку…"));
        },args.ToArray());
    }
    public static Audio Open(string input,bool local,CancellationToken ct, Action<string> report,WinProxy proxy=null){
        string src=local?Lang.T("Файл"):CheckLink(input);
        if(src==null)throw new ArgumentException(Lang.T("Нужна ссылка на ролик YouTube, TikTok или трек SoundCloud."));
        string dir=Directory.CreateDirectory(Path.Combine(Path.GetTempPath(),"SampleGrab-"+Guid.NewGuid().ToString("N"))).FullName;
        try{
            string file=local?Path.GetFullPath(input):input, title="";
            if(!local){
                proxy=proxy??WinProxy.Read();
                report(Lang.T("Подключение к ")+src+"…  "+proxy.Label);
                // Keep voiceovers and edits by decoding the video mix on TikTok.
                input=CleanLink(input);
                string format=src=="TikTok"?"b":src=="YouTube"?"ba[audio_channels<=2]/ba/b":"ba/b";
                int retries=0;
                bool alternative=false;
                while(true){
                    try{Download(dir,input,format,proxy,ct,report);break;}
                    catch(IOException ex){
                        if(src=="YouTube" && !alternative && Regex.IsMatch(ex.Message,"HTTP Error 403|requested format",RegexOptions.IgnoreCase)){
                            alternative=true;
                            format="ba[ext=m4a][audio_channels<=2]/ba[ext=m4a]/ba";
                            report(Lang.T("Повторная попытка в другом формате…"));
                            continue;
                        }
                        if(retries>=2 || !Regex.IsMatch(ex.Message,@"10048|10054|10060|timed out|connection reset|temporarily unavailable|remote end closed",RegexOptions.IgnoreCase))throw;
                        retries++;
                        report(Lang.T("Соединение прервалось. Повтор ")+retries+Lang.T(" из 2…"));
                        if(ct.WaitHandle.WaitOne(2000*retries))ct.ThrowIfCancellationRequested();
                    }
                }
                file=Directory.GetFiles(dir,"input.*").FirstOrDefault(f=>Regex.IsMatch(f,@"input\.[a-zA-Z0-9]+$")&&!f.EndsWith(".part")&&!f.EndsWith(".ytdl"));
                if(file==null) throw new IOException(Lang.T("Нет аудио. Выберите отдельный трек до 2 часов и 512 МБ, без прямой трансляции."));
                title=File.ReadAllLines(Path.Combine(dir,"title.txt"),Encoding.UTF8).FirstOrDefault();
            }
            if(String.IsNullOrWhiteSpace(title))title=Path.GetFileNameWithoutExtension(file);
            report(Lang.T("Подготовка звуковой волны…"));
            string pcm=Path.Combine(dir,"audio.raw");
            Run("ffmpeg",dir,ct,null,"-nostdin","-v","error","-protocol_whitelist","file,crypto,data","-i",file,"-print_graphs_format","flat","-print_graphs_file","source.txt",
                "-map","0:a:0","-t","7201","-ac","2","-ar","44100","-f","s16le",pcm);
            if(!local)File.Delete(file);
            long frames=new FileInfo(pcm).Length/4;
            if(frames<441 || frames>7200L*Rate) throw new IOException(Lang.T("Нужна запись длиной от 0,01 секунды до 2 часов."));
            int[] peaks=new int[(frames+Stride-1)/Stride];
            using(var f=File.OpenRead(pcm)){
                byte[] b=new byte[Stride*4*128]; int i=0,n;
                while((n=f.Read(b,0,b.Length))>0){
                    ct.ThrowIfCancellationRequested();
                    for(int j=0;j<n;j+=Stride*4){
                        int peak=0,end=Math.Min(n,j+Stride*4);
                        for(int k=j;k<end;k+=2){
                            int v=(short)(b[k]|(b[k+1]<<8)); if(v<0)v=-v;
                            if(v>peak)peak=v;
                        }
                        peaks[i++]=peak;
                    }
                }
            }
            var stats=new Analysis(dir,peaks);
            ct.ThrowIfCancellationRequested();
            return new Audio{Stats=stats,Folder=dir,Pcm=pcm,Title=title.Trim(),Source=src,Length=(int)((frames*1000+Rate-1)/Rate),Peaks=peaks};
        }catch{Clear(dir);throw;}
    }
    public static void Clear(string dir){
        try{if(dir!=null && Path.GetFileName(dir).StartsWith("SampleGrab-")) Directory.Delete(dir,true);}catch{}
    }
    public string Save(int a,int b,bool mp3,CancellationToken ct){
        if(a<0||b<=a||b>Length)throw new ArgumentException(Lang.T("Проверьте границы."));
        Directory.CreateDirectory(Library);
        string name=String.Join("_",Title.Split(Path.GetInvalidFileNameChars())).Trim().TrimEnd('.');
        if(name.Length>65)name=name.Substring(0,65).TrimEnd();
        name=String.Format("{0} [{1} - {2}]",name,Stamp(a).Replace(':','-'),Stamp(b).Replace(':','-'));
        string ext=mp3?".mp3":".wav";
        string tmp=Path.Combine(Library,".sg-"+Guid.NewGuid().ToString("N")+ext);
        try{
            string wav=mp3?Path.Combine(Folder,"clip.wav"):tmp;
            using(var f=File.OpenRead(Pcm))
            using(var w=new BinaryWriter(File.Create(wav))){
                f.Position=Frame(a)*4L;
                int n=(int)Math.Min(f.Length-f.Position,(Frame(b)-Frame(a))*4L);
                w.Write(Encoding.ASCII.GetBytes("RIFF"));w.Write(n+36); w.Write(Encoding.ASCII.GetBytes("WAVEfmt "));
                w.Write(16);w.Write((short)1);w.Write((short)2);w.Write(Rate);w.Write(Rate*4);w.Write((short)4);w.Write((short)16);
                w.Write(Encoding.ASCII.GetBytes("data"));w.Write(n);
                byte[] data=new byte[131072];
                while(n>0){ct.ThrowIfCancellationRequested();int read=f.Read(data,0,Math.Min(data.Length,n));if(read==0)throw new EndOfStreamException();w.Write(data,0,read);n-=read;}
            }
            if(mp3){Run("ffmpeg",Folder,ct,null,"-nostdin","-v","error","-i",wav,"-codec:a","libmp3lame","-b:a","320k",tmp);File.Delete(wav);}
            ct.ThrowIfCancellationRequested();
            string dest=Path.Combine(Library,name+ext);
            for(int i=2;File.Exists(dest);i++)dest=Path.Combine(Library,name+" ("+i+")"+ext);
            File.Move(tmp,dest);return dest;
        }finally{if(File.Exists(tmp))File.Delete(tmp);}
    }
}

// One memory-mapped PCM buffer. WinMM loops at exact frame boundaries.
class MonitorOut : IDisposable {
    [StructLayout(LayoutKind.Sequential, Pack=2)]
    struct Format {public ushort Tag,Channels;public uint Rate,Bytes;public ushort Align,Bits,Extra;}
    [StructLayout(LayoutKind.Sequential)]
    struct Header {public IntPtr Data;public uint Size,Recorded;public IntPtr User;public uint Flags,Loops;public IntPtr Next,Reserved;}
    [StructLayout(LayoutKind.Sequential)]
    struct Position {public uint Type,Value,Other;}
    [DllImport("winmm.dll")]static extern int waveOutOpen(out IntPtr h,int device,ref Format f,IntPtr cb,IntPtr user,int flags);
    [DllImport("winmm.dll")]static extern int waveOutPrepareHeader(IntPtr h,IntPtr p,int size);
    [DllImport("winmm.dll")]static extern int waveOutWrite(IntPtr h,IntPtr p,int size);
    [DllImport("winmm.dll")]static extern int waveOutSetVolume(IntPtr h,uint volume);
    [DllImport("winmm.dll")]static extern int waveOutGetPosition(IntPtr h,ref Position pos,int size);
    [DllImport("winmm.dll")]static extern int waveOutReset(IntPtr h);
    [DllImport("winmm.dll")]static extern int waveOutUnprepareHeader(IntPtr h,IntPtr p,int size);
    [DllImport("winmm.dll")]static extern int waveOutClose(IntPtr h);
    IntPtr handle,header;
    int sz=Marshal.SizeOf(typeof(Header));
    MemoryMappedFile map; MemoryMappedViewAccessor view;
    static void Check(int result){if(result!=0)throw new IOException(Lang.T("Не удалось включить звук. Проверьте устройство вывода Windows (")+result+").");}
    public void SetVolume(int percent){
        if(handle==IntPtr.Zero)throw new ObjectDisposedException("MonitorOut");
        uint level=(uint)Math.Round(Math.Max(0,Math.Min(100,percent))*65535.0/100);
        Check(waveOutSetVolume(handle,level|(level<<16)));
    }
    public void Play(Audio track,int a,int b,bool loop,int volume=100){
        try{
            var fmt=new Format{Tag=1,Channels=2,Rate=44100,Bytes=176400,Align=4,Bits=16};
            Check(waveOutOpen(out handle,-1,ref fmt,IntPtr.Zero,IntPtr.Zero,0));
            SetVolume(volume);
            using(var pcm=new FileStream(track.Pcm,FileMode.Open,FileAccess.Read,FileShare.Read))
                map=MemoryMappedFile.CreateFromFile(pcm,null,0,MemoryMappedFileAccess.Read,null,HandleInheritability.None,true);
            view=map.CreateViewAccessor(0,0,MemoryMappedFileAccess.Read);
            int start=Audio.Frame(a)*4;
            var hdr=new Header{Data=IntPtr.Add(view.SafeMemoryMappedViewHandle.DangerousGetHandle(),start),Size=(uint)(Math.Min(view.Capacity,Audio.Frame(b)*4L)-start),Flags=loop?12u:0u,Loops=loop?UInt32.MaxValue:0};
            header=Marshal.AllocHGlobal(sz);
            Marshal.StructureToPtr(hdr,header,false);
            Check(waveOutPrepareHeader(handle,header,sz)); Check(waveOutWrite(handle,header,sz));
        }catch{Dispose();throw;}
    }
    public int Elapsed(){
        var pos=new Position{Type=1};Check(waveOutGetPosition(handle,ref pos,12));
        if((Marshal.ReadInt32(header,IntPtr.Size*2+8)&1)!=0)return -1;
        return (int)(pos.Type==4?pos.Value/176.4:pos.Type==2?pos.Value/44.1:pos.Value);
    }
    public void Dispose(){
        if(handle!=IntPtr.Zero){waveOutReset(handle);if(header!=IntPtr.Zero)waveOutUnprepareHeader(handle,header,sz);waveOutClose(handle);handle=IntPtr.Zero;}
        if(header!=IntPtr.Zero){Marshal.FreeHGlobal(header);header=IntPtr.Zero;}
        if(view!=null)view.Dispose(); if(map!=null)map.Dispose();
    }
}
