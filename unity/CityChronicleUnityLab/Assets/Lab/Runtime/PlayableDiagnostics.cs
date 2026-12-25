using System;
using System.Collections.Generic;
using System.Globalization;
using System.IO;
using System.Linq;
using System.Text;
using UnityEngine;
using Unity.Profiling;

namespace City050.Lab {
// The strict replay-only LabRunner is a different scene. No world or save state is read/written here.
[DefaultExecutionOrder(1000)]
public sealed class PlayableDiagnostics : MonoBehaviour {
    const int MaxFrames = 2400*120+1024;
    struct Sample {
        public double seconds,probeMs;
        public string pss,thermal;
        public int gc,phase;
        public long managed,allocated,reserved;
    }
    readonly List<Sample> samples=new List<Sample>(482);
    int nextSample,gcStart;
    double first;
    static int Collections(){
        try{return GC.CollectionCount(0);}catch(Exception){return -1;}
    }
    static long Memory(Func<long> read){
        try{long value=read();return value>0?value:-1;}catch(Exception){return -1;}
    }
    void SampleMemory(double seconds){
        double before=Time.realtimeSinceStartupAsDouble;
        int gc=Collections();
        var point=new Sample{seconds=seconds,phase=phase,gc=gcStart<0||gc<gcStart?-1:gc-gcStart,
            managed=Memory(()=>GC.GetTotalMemory(false)),
            allocated=Memory(UnityEngine.Profiling.Profiler.GetTotalAllocatedMemoryLong),
            reserved=Memory(UnityEngine.Profiling.Profiler.GetTotalReservedMemoryLong)};
        Endpoint(out point.pss,out point.thermal);
        point.probeMs=(Time.realtimeSinceStartupAsDouble-before)*1000;
        samples.Add(point);
        nextSample=((int)(seconds/5)+1)*5;
    }
    void MemoryChart(StringBuilder html){
        var points=new List<(double t,double value)>();
        foreach(var sample in samples){
            if(double.TryParse(sample.pss.Split(' ')[0],NumberStyles.Float,Inv,out double mib))
                points.Add((sample.seconds,mib));
        }
        if(points.Count<2 || points.Last().t<=0)return;
        double lo=Math.Floor(points.Min(x=>x.value)),hi=Math.Ceiling(points.Max(x=>x.value))+1;
        html.Append("<p>PSS, МиБ · шкала ").Append(F(lo)).Append("–").Append(F(hi))
            .Append(" · 0–").Append(F(points.Last().t)).Append(" с</p><svg viewBox='0 0 800 164' width='100%' role='img' aria-label='PSS'><polyline fill='none' stroke='#12766e' stroke-width='2' points='");
        foreach(var point in points)
            html.Append(F(800*point.t/points.Last().t)).Append(',').Append(F(162-160*(point.value-lo)/(hi-lo))).Append(' ');
        html.Append("'/></svg>");
    }
    static string MiB(long bytes)=>bytes<0?"н/д":F(bytes/1048576d);
    static readonly CultureInfo Inv = CultureInfo.InvariantCulture;
    struct Row { public double ms; public int phase; }
    readonly List<Row> rows = new List<Row>(MaxFrames);
    readonly List<string> labels = new List<string>();
    readonly FrameTiming[] batch = new FrameTiming[8];
    ulong timingMark;
    double cpu, gpu, start, cutoff, prev, measured, sum;
    int ncpu, ngpu, phase, prevPhase, lastProbe, probeCount, minW, maxW, minH, maxH, minS, maxS;
    long maxDraw, maxTriangles;
    ProfilerRecorder draws, triangles;
    Camera ownedEye, priorEye;
    string mode, started, memoryStart, thermalStart;
    bool seenFirst;
    public bool IsRunning { get; private set; }
    public string Status { get; private set; } = "Готово к замеру";
    public string LastReport { get; private set; } = "";
    int loops;
    public void SetLoops(int count){loops=count;}
    Action resetRoute;
    public void PrepareFrame(double now){
        if(IsRunning && resetRoute!=null && now>=cutoff){
            loops=0;var reset=resetRoute;
            resetRoute=null;
            reset();
        }
    }
    public void BeginSession(string mode, Camera camera, float warmupSeconds=5f,float measuredSeconds=90f,Action reset=null) {
        if(IsRunning) FinishSession("Смена режима: неполный замер");
        if(!camera) { Status="Нет игровой камеры"; return; }
        loops=0;resetRoute=reset;
        this.mode=mode??"Без названия"; rows.Clear(); samples.Clear(); LastReport=""; labels.Clear(); SetPhase("Район");
        prevPhase=phase; seenFirst=false; cpu=gpu=sum=0; ncpu=ngpu=probeCount=0; timingMark=0;
        minW=minH=minS=int.MaxValue; maxW=maxH=maxS=0; maxDraw=maxTriangles=-1;
        ownedEye=camera;priorEye=TargetProbe.eye;TargetProbe.eye=camera;
        lastProbe=TargetProbe.frame;
        Endpoint(out memoryStart,out thermalStart);
        TryRecorder(ref draws,"Draw Calls Count");TryRecorder(ref triangles,"Triangles Count");
        started=DateTime.UtcNow.ToString("o",Inv);
        start=Time.realtimeSinceStartupAsDouble; cutoff=start+Math.Max(0,warmupSeconds); measured=Math.Max(1,measuredSeconds);
        Status="Прогрев"; IsRunning=true;
    }
    static void TryRecorder(ref ProfilerRecorder r,string name) {
        try{r=ProfilerRecorder.StartNew(ProfilerCategory.Render,name,1);}catch(Exception){r=default;}
    }
    public void SetPhase(string label){
        label=string.IsNullOrEmpty(label)?"Район":label;
        if(phase>=0 && phase<labels.Count && labels[phase]==label)return;
        var index=labels.IndexOf(label);
        if(index<0){if(labels.Count>=128){phase=0;return;}index=labels.Count;labels.Add(label);}
        phase=index;
    }
    void LateUpdate(){
        if(!IsRunning)return;
        var now=Time.realtimeSinceStartupAsDouble;
        if(now<cutoff||resetRoute!=null){FrameTimingManager.CaptureFrameTimings();return;}
        if(!seenFirst){seenFirst=true;first=prev=now;gcStart=Collections();SampleMemory(0);prevPhase=phase;Status="Идёт замер";PollTimings(false);return;}
        double ms=(now-prev)*1000d;prev=now;
        if(ms>0){rows.Add(new Row{ms=ms,phase=prevPhase});sum+=ms;}
        prevPhase=phase;
        // TargetProbe only records descriptors for the selected camera; stale data is not a sample.
        int f=TargetProbe.frame;
        if(f!=lastProbe && TargetProbe.eye==ownedEye && f>=Time.frameCount-1 && TargetProbe.w>0 && TargetProbe.h>0 && TargetProbe.samples>0){
            minW=Math.Min(minW,TargetProbe.w);maxW=Math.Max(maxW,TargetProbe.w);
            minH=Math.Min(minH,TargetProbe.h);maxH=Math.Max(maxH,TargetProbe.h);
            minS=Math.Min(minS,TargetProbe.samples);maxS=Math.Max(maxS,TargetProbe.samples);probeCount++;lastProbe=f;
        }
        if(draws.Valid && draws.Count>0)maxDraw=Math.Max(maxDraw,draws.LastValue);
        if(triangles.Valid && triangles.Count>0)maxTriangles=Math.Max(maxTriangles,triangles.LastValue);
        FrameTimingManager.CaptureFrameTimings();
        if(rows.Count%4==0)PollTimings(rows.Count>12);
        double seconds=now-first;
        if(seconds>=nextSample)SampleMemory(seconds);
        if(seconds>=measured) FinishSession("Автоматически: время замера истекло");
        else if(rows.Count>=MaxFrames) FinishSession("Неполный: достигнут лимит буфера");
    }
    void PollTimings(bool accept){
        uint count=FrameTimingManager.GetLatestTimings((uint)batch.Length,batch);
        ulong before=timingMark;
        for(int i=0;i<count;i++){
            var t=batch[i]; if(t.frameStartTimestamp==0 || t.frameStartTimestamp<=before)continue;
            bool duplicate=false;for(int j=0;j<i;j++)if(batch[j].frameStartTimestamp==t.frameStartTimestamp){duplicate=true;break;}
            if(duplicate)continue;
            if(t.frameStartTimestamp>timingMark)timingMark=t.frameStartTimestamp;
            if(!accept)continue;
            if(Positive(t.cpuFrameTime)){cpu+=t.cpuFrameTime;ncpu++;}
            if(Positive(t.gpuFrameTime)){gpu+=t.gpuFrameTime;ngpu++;}
        }
    }
    static bool Positive(double v){return v>0 && !double.IsInfinity(v) && !double.IsNaN(v);}
    void OnApplicationPause(bool paused){if(paused && IsRunning)FinishSession("Прервано: приложение свёрнуто");}
    void OnApplicationFocus(bool focus){if(!focus && IsRunning)FinishSession("Прервано: потеря фокуса");}
    void OnDisable(){if(IsRunning)FinishSession("Прервано: сцена закрыта");}
    static void Endpoint(out string pss,out string thermal){
        pss=thermal="н/д";
#if UNITY_ANDROID && !UNITY_EDITOR
        try{using(var debug=new AndroidJavaClass("android.os.Debug")){
            long kb=debug.CallStatic<long>("getPss");if(kb>0)pss=F(kb/1024d)+" МиБ";
        }}catch(Exception){}
        try{using(var player=new AndroidJavaClass("com.unity3d.player.UnityPlayer"))
            using(var activity=player.GetStatic<AndroidJavaObject>("currentActivity"))
            using(var power=activity.Call<AndroidJavaObject>("getSystemService","power")){
                int value=power.Call<int>("getCurrentThermalStatus");
                string[] names={"NONE","LIGHT","MODERATE","SEVERE","CRITICAL","EMERGENCY","SHUTDOWN"};
                if(value>=0 && value<names.Length)thermal=names[value];
            }
        }catch(Exception){}
#endif
    }
    static string F(double x)=>x.ToString("0.00",Inv);
    static string H(string s)=>System.Net.WebUtility.HtmlEncode(s??"");
    static string Range(int lo,int hi)=>lo==hi?lo.ToString(Inv):lo+"…"+hi;
    static string Optional(long x)=>x<0?"н/д":x.ToString(Inv);
    static void TableRow(StringBuilder b,string label,IEnumerable<double> intervals){
        var a=intervals as double[]??intervals.ToArray(); if(a.Length==0)return;
        var m=Metrics.Of(a);b.Append("<tr><th>").Append(H(label)).Append("</th>");
        foreach(var x in new[]{m.n.ToString(Inv),F(m.fps),F(m.low1),F(m.p95),F(m.p99),F(m.max),
            m.over33_3.ToString(Inv),m.over50.ToString(Inv),m.over100.ToString(Inv)})
            b.Append("<td>").Append(x).Append("</td>");b.Append("</tr>");
    }
    public void FinishSession(string reason="manual"){
        if(!IsRunning)return;IsRunning=false;resetRoute=null;Status="Сохранение HTML...";
        if(draws.Valid)draws.Dispose();if(triangles.Valid)triangles.Dispose();draws=default;triangles=default;
        if(TargetProbe.eye==ownedEye)TargetProbe.eye=priorEye;
        try{
            if(seenFirst && samples[samples.Count-1].seconds<prev-first)SampleMemory(prev-first);
            string pss,thermal;
            if(seenFirst){
                var last=samples[samples.Count-1];pss=last.pss;thermal=last.thermal;
            }else Endpoint(out pss,out thermal);
            string name="CityChronicle-Unity-FPS-"+DateTime.UtcNow.ToString("yyyyMMdd-HHmmss-fffffff",Inv)+".html";
            string html=Html(reason,pss,thermal);
            LastReport=PlayableHtmlStore.Write(name,html);
            Status="Отчёт: "+LastReport;
        }catch(Exception ex){LastReport="";Status="Ошибка записи HTML: "+ex.Message;Debug.LogWarning(Status);}
    }
    string Html(string reason,string pss,string thermal){
        var b=new StringBuilder(4800);
        b.Append("<!doctype html><html lang=ru><meta charset=utf-8><meta name=viewport content='width=device-width,initial-scale=1'><title>CityChronicle Unity: диагностика FPS</title>")
         .Append("<style>body{font:16px system-ui;margin:auto;padding:1rem;max-width:64rem;color:#142639}th,td{padding:.4rem;text-align:right;border-bottom:1px solid #ccd6df}th:first-child{text-align:left}table{border-collapse:collapse}section{overflow-x:auto}small{color:#435662}</style>")
         .Append("<h1>CityChronicle Unity · отчёт FPS</h1><p>").Append(H(mode)).Append(" · ").Append(H(reason)).Append("</p>")
         .Append("<p>Начало UTC: ").Append(H(started)).Append(" · Игровых интервалов: ").Append(rows.Count).Append(" · Время выборки: ").Append(F(sum/1000)).Append(" с. Прогрев задан: ").Append(F(cutoff-start)).Append(" с. План: ").Append(F(measured)).Append(" с.</p>")
         .Append("<p>Платформа: ").Append(H(Application.platform.ToString())).Append(" · Unity ").Append(H(Application.unityVersion)).Append(" · ").Append(H(Application.identifier)).Append(" · ").Append(H(Application.version)).Append(" · ").Append(H(Application.buildGUID)).Append("<br>Устройство: ").Append(H(SystemInfo.deviceModel)).Append(" · ").Append(H(SystemInfo.graphicsDeviceName)).Append(" · ").Append(H(SystemInfo.graphicsDeviceType.ToString())).Append(" / ").Append(H(SystemInfo.graphicsDeviceVersion)).Append("</p>");
        bool complete=seenFirst&&prev-first>=measured&&Math.Abs(sum-(prev-first)*1000)<.01;
        b.Append("<p data-complete='").Append(complete?"yes":"no").Append("'>")
         .Append(complete?"Полный прогон":"Неполный прогон").Append(" · лимит ").Append(MaxFrames)
         .Append(" · полных кругов после прогрева ").Append(loops)
         .Append(" · отсчётов памяти ").Append(samples.Count).Append("</p>");
        if(rows.Count>0){
            b.Append("<section><table><thead><tr><th>Участок</th><th>Кадры</th><th>FPS</th><th>1% Low</th><th>P95 мс</th><th>P99 мс</th><th>Макс. мс</th><th>&gt;33,3</th><th>&gt;50</th><th>&gt;100</th></tr></thead><tbody>");
            TableRow(b,"Весь замер",rows.Select(x=>x.ms));for(int i=0;i<labels.Count;i++){int k=i;TableRow(b,labels[i],rows.Where(x=>x.phase==k).Select(x=>x.ms));}b.Append("</tbody></table></section>");
        }else b.Append("<p>Нет измеренных интервалов; производительность не оценена.</p>");
        MemoryChart(b);
        b.Append("<h2>Память и нагрев</h2><section><table><tr><th>с</th><th>Зона</th><th>PSS</th><th>Unity занято, МиБ</th><th>Резерв, МиБ</th><th>Управляемая, МиБ</th><th>GC 0 с начала</th><th>Статус</th><th>Опрос, мс</th></tr>");
        foreach(var point in samples){
            b.Append("<tr>");
            foreach(var value in new[]{F(point.seconds),H(labels[point.phase]),H(point.pss),MiB(point.allocated),
                MiB(point.reserved),MiB(point.managed),Optional(point.gc),H(point.thermal),F(point.probeMs)})
                b.Append("<td>").Append(value).Append("</td>");
            b.Append("</tr>");
        }
        b.Append("</table></section><details><summary>Интервалы CSV в порядке записи</summary><pre id='frames'>phase,ms\n");
        foreach(var row in rows)b.Append(row.phase).Append(',').Append(row.ms.ToString("F6",Inv)).Append('\n');
        b.Append("</pre></details><p>");
        for(int i=0;i<labels.Count;i++)b.Append(i).Append(" = ").Append(H(labels[i])).Append(" · ");
        b.Append("</p>");
        b.Append("<p>Игровое окно при завершении: ").Append(Screen.width).Append(" × ").Append(Screen.height).Append(". Лимит приложения: ").Append(Application.targetFrameRate).Append(" FPS.<br>Фактическая цель камеры (URP active color descriptor): ");
        if(probeCount>0)b.Append(Range(minW,maxW)).Append(" × ").Append(Range(minH,maxH)).Append(", MSAA ").Append(Range(minS,maxS)).Append("× · наблюдений ").Append(probeCount);
        else b.Append("н/д, настройки качества не подставлены");
        b.Append(".</p><p>CPU Frame Time, среднее: ").Append(ncpu>0?F(cpu/ncpu)+" мс ("+ncpu+")":"н/д").Append(" · GPU Frame Time, среднее: ").Append(ngpu>0?F(gpu/ngpu)+" мс ("+ngpu+")":"н/д")
         .Append(".<br>Draw Calls, максимум: ").Append(Optional(maxDraw)).Append(" · Отрисованные треугольники, максимум: ").Append(Optional(maxTriangles)).Append(" · Отдельный теневой счётчик: н/д.")
         .Append("<br>PSS до прогрева → после замера: ").Append(H(memoryStart)).Append(" → ").Append(H(pss)).Append(". Тепловой статус Android на тех же границах: ").Append(H(thermalStart)).Append(" → ").Append(H(thermal)).Append(".</p>")
         .Append("<small>Время кадра: интервалы LateUpdate без отсечения длинных кадров. FPS = кадры / время, 1% Low = 1000 / среднее медленнейшего 1% (округление количества вверх); P95 и P99 по ближайшему рангу. Счётчики зависаний пересекаются. CPU/GPU Unity FrameTiming поступают с задержкой: уникальные положительные показания по времени источника, не атрибутированы конкретному кадру или локации. Первые 12 измеренных кадров не используются для CPU/GPU, но входят в FPS. Опрос каждые 5 с на ближайшем кадре и на границах, возможны пропуски при зависании. Затраты опроса внутри прогона включены в следующий интервал. GC 0 — количество сборок поколения 0 по API среды, не длительность пауз. CPU Frame Time включает ожидания. Для сравнения CPU и GPU запускайте зоны отдельно. Телеметрия не доказывает причину зависаний, паритет сцены или достижение частоты вне записанного сеанса.</small></html>");
        return b.ToString();
    }
}
internal static class PlayableHtmlStore {
    public static string Write(string name,string html){
#if UNITY_ANDROID && !UNITY_EDITOR
        try{using(var version=new AndroidJavaClass("android.os.Build$VERSION")){
            if(version.GetStatic<int>("SDK_INT")>=29){WriteDownloads(name,html);return "Downloads/CityChronicle/Reports/"+name;}
        }}catch(Exception e){Debug.LogWarning("Downloads недоступны: "+e.Message);}
#endif
        string directory=Path.Combine(Application.persistentDataPath,"Reports");Directory.CreateDirectory(directory);
        string path=Path.Combine(directory,name);
        File.WriteAllText(path,html,new UTF8Encoding(false));return path;
    }
#if UNITY_ANDROID && !UNITY_EDITOR
    static void SetPending(AndroidJavaObject values,int v){
        using(var integer=new AndroidJavaObject("java.lang.Integer",v))values.Call("put","is_pending",integer);
    }
    static void WriteDownloads(string name,string html){
        using(var player=new AndroidJavaClass("com.unity3d.player.UnityPlayer"))
        using(var activity=player.GetStatic<AndroidJavaObject>("currentActivity"))
        using(var resolver=activity.Call<AndroidJavaObject>("getContentResolver"))
        using(var table=new AndroidJavaClass("android.provider.MediaStore$Downloads"))
        using(var collection=table.GetStatic<AndroidJavaObject>("EXTERNAL_CONTENT_URI"))
        using(var values=new AndroidJavaObject("android.content.ContentValues")){
            values.Call("put","_display_name",name);values.Call("put","mime_type","text/html");
            values.Call("put","relative_path","Download/CityChronicle/Reports/");SetPending(values,1);
            using(var uri=resolver.Call<AndroidJavaObject>("insert",collection,values)){
                if(uri==null)throw new IOException("MediaStore.insert returned null.");
                try {
                    using(var stream=resolver.Call<AndroidJavaObject>("openOutputStream",uri)){
                        if(stream==null)throw new IOException("MediaStore.openOutputStream returned null.");
                        try{using(var writer=new AndroidJavaObject("java.io.OutputStreamWriter",stream,"UTF-8")){
                            try{writer.Call("write",html);writer.Call("flush");}finally{writer.Call("close");}
                        }}finally{stream.Call("close");}
                    }
                    // API 29 typed nulls via exact Java signature (not the API 30 Bundle overload).
                    values.Call("clear");SetPending(values,0);
                    if(Mutate(resolver,uri,values)!=1)throw new IOException("MediaStore did not publish report.");
                }catch{try{Mutate(resolver,uri,null);}catch(Exception){}throw;}
            }
        }
    }
    static int Mutate(AndroidJavaObject resolver,AndroidJavaObject uri,AndroidJavaObject values){
        bool update=values!=null;
        using(var declared=new AndroidJavaClass("android.content.ContentResolver")){
            IntPtr id=AndroidJNI.GetMethodID(declared.GetRawClass(),update?"update":"delete",update?
                "(Landroid/net/Uri;Landroid/content/ContentValues;Ljava/lang/String;[Ljava/lang/String;)I":
                "(Landroid/net/Uri;Ljava/lang/String;[Ljava/lang/String;)I");
            var args=new jvalue[update?4:3];args[0].l=uri.GetRawObject();if(update)args[1].l=values.GetRawObject();
            int result=AndroidJNI.CallIntMethod(resolver.GetRawObject(),id,args);
            var error=AndroidJNI.ExceptionOccurred();if(error!=IntPtr.Zero){AndroidJNI.ExceptionClear();AndroidJNI.DeleteLocalRef(error);throw new IOException("MediaStore mutation failed.");}
            return result;
        }
    }
#endif
}
}
