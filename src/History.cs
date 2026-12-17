using System;
using System.IO;
using System.Linq;
using System.Web.Script.Serialization;
using System.Collections.Generic;

class History {
    public class Entry {
        public string Title {get;set;}
        public string Input {get;set;}
        public bool Local {get;set;}
    }
    readonly string file;
    public History(string path){file=path;}
    public List<Entry> Read(){
        if(File.Exists(file)){
            try{
                var items=new JavaScriptSerializer().Deserialize<List<Entry>>(File.ReadAllText(file));
                if(items!=null)return items.Where(x=>x!=null && !String.IsNullOrEmpty(x.Title) && !String.IsNullOrEmpty(x.Input) &&
                    (x.Local?Path.IsPathRooted(x.Input):Audio.CheckLink(x.Input)!=null)).Take(20).ToList();
            }catch(ArgumentException){}catch(InvalidOperationException){}catch(IOException){}catch(UnauthorizedAccessException){}
        }
        return new List<Entry>();
    }
    public void Remember(string input,string title,bool local){
        if(local && String.Equals(input,Path.Combine(Audio.Tools,"Neon Loop.wav"),StringComparison.OrdinalIgnoreCase))return;
        if(!local)input=Audio.CleanLink(input);
        var items=Read();
        items.RemoveAll(x=>String.Equals(x.Input,input,local?StringComparison.OrdinalIgnoreCase:StringComparison.Ordinal));
        items.Insert(0,new Entry{Title=title,Input=input,Local=local});
        Directory.CreateDirectory(Path.GetDirectoryName(file));
        string temp=file+"."+Guid.NewGuid().ToString("N");
        try{
            File.WriteAllText(temp,new JavaScriptSerializer().Serialize(items.Take(20).ToArray()));
            if(File.Exists(file))File.Replace(temp,file,null);else File.Move(temp,file);
        }finally{if(File.Exists(temp))File.Delete(temp);}
    }
    public void Clear(){File.Delete(file);}
}
