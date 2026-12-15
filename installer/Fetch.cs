using System;
using System.IO;
using System.Net;
using System.Threading;
using System.IO.Compression;
using System.Security.Cryptography;

// Used by the setup wizard and by local source builds. Only the pinned
// artifacts below can be installed. No third-party executables live in Git.
class Fetch {
    readonly string url, digest;
    readonly string[] files;
    Fetch(string url,string digest,params string[] files){
        this.url="https://github.com/"+url;this.digest=digest;this.files=files;
    }
    static readonly Fetch[] Packages={
        new Fetch("yt-dlp/yt-dlp/releases/download/2026.12.12/yt-dlp.exe",
            "4ECF269CF8D492DF9A1E5C8B52658A2B531BB18CB7739045229707FA3D8C76B6"),
        new Fetch("denoland/deno/releases/download/v2.9.9/deno-x86_64-pc-windows-msvc.zip",
            "EFDEB5D780FABA02B4AF2DDDAAAE6B360C188F97F0E43774DF56E0240B7AEADE","deno.exe"),
        new Fetch("GyanD/codexffmpeg/releases/download/9.1/ffmpeg-9.1-essentials_build.zip",
            "B9BBBB3ACECE000CBEEC994F856649354E52C773807841E78908374B24D658FD",
            "ffmpeg-9.1-essentials_build/bin/ffmpeg.exe","ffmpeg-9.1-essentials_build/bin/ffprobe.exe")
    };
    sealed class Client:WebClient {
        protected override WebRequest GetWebRequest(Uri address){
            var request=(HttpWebRequest)base.GetWebRequest(address);
            request.Timeout=45000; request.ReadWriteTimeout=45000;request.UserAgent="SampleGrab/1.3";
            return request;
        }
    }
    static bool Valid(string path,string expected){
        if(!File.Exists(path))return false;
        using(var input=File.OpenRead(path))
        using(var sha=SHA256.Create())
            return BitConverter.ToString(sha.ComputeHash(input)).Replace("-","")==expected;
    }
    int Install(string target,string cache,bool useProxy){
        string name=Path.GetFileName(url);
        string cached=Path.Combine(cache,name);
        string temp=Path.Combine(target,name+".download");
        Console.WriteLine(name);
        if(!Valid(temp,digest)){
            if(File.Exists(cached)) File.Copy(cached,temp,true);
            else{
                var proxy=WinProxy.Read(useProxy);
                if(useProxy && (proxy.Endpoint==null || proxy.Endpoint.Scheme!="http"))return 2;
                using(var client=new Client()){
                    client.Proxy=useProxy?new WebProxy(proxy.Endpoint,false):null;
                    for(int i=1;;i++){
                        try{client.DownloadFile(url,temp);break;}
                        catch(WebException){if(i>=5)throw;Thread.Sleep(i*1000);}
                    }
                }
            }
        }
        // Keep a read lock between verification and extraction.
        using(var locked=new FileStream(temp,FileMode.Open,FileAccess.Read,FileShare.Read)){
            if(!Valid(temp,digest))return 3;
            if(files.Length==0)File.Copy(temp,Path.Combine(target,name),true);
            else using(var zip=new ZipArchive(locked,ZipArchiveMode.Read)){
                foreach(string file in files){
                    var entry=zip.GetEntry(file);
                    if(entry==null)throw new InvalidDataException(file);
                    using(var source=entry.Open())
                    using(var dest=File.Create(Path.Combine(target,Path.GetFileName(file))))source.CopyTo(dest);
                }
            }
        }
        File.Delete(temp);
        return 0;
    }
    static int Main(string[] args){
        try{
            if(args.Length!=4 || (args[2]!="proxy" && args[2]!="direct"))return 1;
            WebRequest.DefaultWebProxy=null;
            ServicePointManager.SecurityProtocol=SecurityProtocolType.Tls12;
            string target=Directory.CreateDirectory(args[0]).FullName;
            for(int i=0;i<Packages.Length;i++){
                if(args[3]!="all" && args[3]!=i.ToString())continue;
                int code=Packages[i].Install(target,args[1],args[2]=="proxy");
                if(code!=0)return code;
            }
            return 0;
        }catch(Exception e){Console.Error.WriteLine(e.Message);return 1;}
    }
}
