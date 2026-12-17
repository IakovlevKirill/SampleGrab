using System;
using System.IO;
using System.Linq;
using System.Collections.Generic;

class Analysis {
    public readonly int? Bpm,Rate,Channels;
    public Analysis(string folder,int[] peaks){
        // Read the first filter input, before conversion to the editor's 44.1 kHz stereo.
        string graph=Path.Combine(folder,"source.txt");
        if(File.Exists(graph)){
            var lines=File.ReadAllLines(graph);
            Rate=Field(lines,"sample_rate");
            Channels=Field(lines,"channels");
        }
        Bpm=Tempo(peaks.Take(12000).Select(x=>x/32768.0).ToArray());
    }
    static int? Field(string[] lines,string name){
        string prefix="graphs.graph.0.filters.filter.0.filter_inputs.filter_input.0."+name+"=\"";
        foreach(string line in lines){
            if(!line.StartsWith(prefix,StringComparison.Ordinal) || !line.EndsWith("\""))continue;
            int value;
            if(Int32.TryParse(line.Substring(prefix.Length).TrimEnd('"'),out value) && value>0)return value;
        }
        return null;
    }
    public string Summary {
        get{
            var parts=new List<string>{(Bpm.HasValue?"≈"+Bpm:"—")+" BPM"};
            if(Rate.HasValue)parts.Add(Rate+" "+Lang.T("Гц"));
            if(Channels.HasValue)parts.Add(Channels==1?Lang.T("Моно"):Channels==2?Lang.T("Стерео"):Channels+" "+Lang.T("кан."));
            return String.Join("  ·  ",parts);
        }
    }

    // Correlate attacks in the 10 ms peak envelope at one and two beat intervals.
    public static int? Tempo(double[] peaks){
        if(peaks.Length<400)return null;
        var onset=new double[peaks.Length];
        for(int i=1;i<peaks.Length;i++)onset[i]=Math.Max(0,peaks[i]-peaks[i-1]);
        double energy=onset.Sum(x=>x*x);
        double threshold=0.1*Math.Sqrt(energy/onset.Length);
        if(energy<=0.0001 || onset.Count(x=>x>threshold)<4)return null;
        var corr=new double[190];
        for(int lag=30;lag<190;lag++){
            double sum=0;
            for(int i=lag;i<onset.Length;i++)sum+=onset[i]*onset[i-lag];
            corr[lag]=sum/energy;
        }
        Func<int,double> smooth=k=>corr[k]+0.5*(corr[k-1]+corr[k+1]);
        Func<int,double> score=k=>smooth(k)+0.55*Math.Max(smooth(2*k),Math.Max(smooth(2*k-1),smooth(2*k+1)));
        var lags=Enumerable.Range(32,61);
        int period=lags.OrderByDescending(score).First();
        // A fractional beat period may correlate more strongly every other beat.
        if(period>=64){
            int half=score(period/2)>=score((period+1)/2)?period/2:(period+1)/2;
            if(score(half)>0.83*score(period))period=half;
        }
        double best=score(period);
        if(best<=0.28 || best<=lags.Average(score)*1.65)return null;
        double a=score(period-1),b=score(period+1);
        double shift=Math.Min(0.5,Math.Max(-0.5,0.5*(b-a)/Math.Max(1e-9,2*best-a-b)));
        return (int)Math.Round(6000/(period+shift),MidpointRounding.AwayFromZero);
    }
}
