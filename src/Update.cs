using System;
using System.IO;
using System.IO.Compression;
using System.Linq;
using System.Net;
using System.Reflection;
using System.Security.Cryptography;
using System.Text.RegularExpressions;
using System.Threading;
using System.Web.Script.Serialization;

class Release {
    public class Asset {
        public string name {get;set;}
        public string digest {get;set;}
        public long size {get;set;}
    }
    public string tag_name {get;set;}
    public Asset[] assets {get;set;}
    public static readonly string Current=Assembly.GetExecutingAssembly().GetName().Version.ToString(3);
    static InvalidDataException Invalid(){return new InvalidDataException(Lang.T("Не удалось проверить обновление."));}
    public Asset Package(string current,bool portable){
        if(!Regex.IsMatch(tag_name??"",@"^v[0-9]{1,5}\.[0-9]{1,5}\.[0-9]{1,5}\z"))throw Invalid();
        string version=tag_name.Substring(1);
        if(new Version(version)<=new Version(current))return null;
        string file="SampleGrab-"+version+"-Windows-x64"+(portable?".zip":"-Setup.exe");
        var asset=assets==null?null:assets.FirstOrDefault(x=>x!=null && x.name==file);
        if(asset==null || asset.size<=0 || asset.size>536870912 || !Regex.IsMatch(asset.digest??"",@"^sha256:[0-9a-f]{64}\z"))throw Invalid();
        return asset;
    }
    public bool ShouldOffer(string path){
        return !File.Exists(path) || File.ReadAllText(path)!=tag_name;
    }
    public void MarkOffered(string path){
        try{
            Directory.CreateDirectory(Path.GetDirectoryName(path));
            File.WriteAllText(path,tag_name);
        }catch(IOException){}catch(UnauthorizedAccessException){}
    }
    static void Get(string url,Stream dest,long limit,CancellationToken cancel){
        // A .NET Framework executable built with csc can default to legacy TLS.
        ServicePointManager.SecurityProtocol=SecurityProtocolType.Tls12;
        var request=(HttpWebRequest)WebRequest.Create(url);
        var proxy=WinProxy.Read();
        if(proxy.Enabled && (proxy.Endpoint==null || proxy.Endpoint.Scheme!="http"))
            throw new InvalidOperationException(Lang.T("Включите прокси в Windows или выберите прямое соединение."));
        request.Proxy=proxy.Enabled?new WebProxy(proxy.Endpoint,false):null;
        request.UserAgent="SampleGrab/"+Current;
        request.Timeout=30000;
        request.ReadWriteTimeout=45000;
        using(cancel.Register(request.Abort))
        using(var response=request.GetResponse())
        using(var stream=response.GetResponseStream()){
            if(response.ResponseUri.Scheme!="https" || response.ContentLength>limit)throw Invalid();
            var bytes=new byte[65536];
            int count;
            while((count=stream.Read(bytes,0,bytes.Length))>0){
                cancel.ThrowIfCancellationRequested();
                if(dest.Length+count>limit)throw Invalid();
                dest.Write(bytes,0,count);
            }
        }
    }
    public static Release Latest(CancellationToken cancel){
        using(var data=new MemoryStream()){
            Get("https://api.github.com/repos/IakovlevKirill/SampleGrab/releases/latest",data,2097152,cancel);
            return new JavaScriptSerializer().Deserialize<Release>(System.Text.Encoding.UTF8.GetString(data.ToArray()));
        }
    }
    public static void Verify(Stream stream,Asset asset){
        stream.Position=0;
        using(var sha=SHA256.Create()){
            if(stream.Length!=asset.size || "sha256:"+BitConverter.ToString(sha.ComputeHash(stream)).Replace("-","").ToLowerInvariant()!=asset.digest)throw Invalid();
        }
        stream.Position=0;
    }
    public string Prepare(Asset asset,bool portable,CancellationToken cancel){
        string home=AppDomain.CurrentDomain.BaseDirectory;
        string parent=portable?Directory.GetParent(home.TrimEnd(Path.DirectorySeparatorChar)).FullName:Path.GetTempPath();
        string folder=Path.Combine(parent,"SampleGrab-"+tag_name+"-"+Guid.NewGuid().ToString("N").Substring(0,8));
        Directory.CreateDirectory(folder);
        string file=Path.Combine(folder,asset.name);
        try{
            using(var output=new FileStream(file,FileMode.CreateNew,FileAccess.ReadWrite,FileShare.None)){
                Get("https://github.com/IakovlevKirill/SampleGrab/releases/download/"+tag_name+"/"+asset.name,output,asset.size,cancel);
                Verify(output,asset);
                cancel.ThrowIfCancellationRequested();
                if(!portable)return file;
                // Keep the running portable folder intact. Extract only the expected files.
                using(var zip=new ZipArchive(output,ZipArchiveMode.Read)){
                    foreach(string relative in new[]{"SampleGrab.exe","LICENSE","THIRD_PARTY.md","tools/Neon Loop.wav","tools/ffmpeg.exe","tools/ffprobe.exe","tools/yt-dlp.exe","tools/deno.exe"}){
                        var entry=zip.Entries.FirstOrDefault(e=>e.FullName.Replace('\\','/')=="SampleGrab/"+relative);
                        if(entry==null)throw Invalid();
                        string dest=Path.Combine(folder,relative);
                        Directory.CreateDirectory(Path.GetDirectoryName(dest));
                        entry.ExtractToFile(dest);
                        cancel.ThrowIfCancellationRequested();
                    }
                }
            }
            File.Delete(file);
            string prefs=Path.Combine(home,"preferences.ini");
            if(File.Exists(prefs))File.Copy(prefs,Path.Combine(folder,"preferences.ini"));
            return Path.Combine(folder,"SampleGrab.exe");
        }catch{
            try{Directory.Delete(folder,true);}catch{}
            throw;
        }
    }
}
