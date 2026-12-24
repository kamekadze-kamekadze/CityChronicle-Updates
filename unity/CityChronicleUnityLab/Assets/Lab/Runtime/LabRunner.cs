using System;
using System.IO;
using System.Linq;
using System.Collections.Generic;
using System.Diagnostics;
using System.Globalization;
using System.Text;
using UnityEngine;
using UnityEngine.Rendering;
using UnityEngine.Rendering.Universal;
namespace City050.Lab {
public sealed class LabRunner : MonoBehaviour {
 public ReplayWorld world;
 struct Sample {public int i,pass;public long start,end;public double ms;}
 struct Timing {public int received;public FrameTiming data;}
 [Serializable] class Group {public int pass; public string phase; public Metrics metrics;}
 [Serializable] class Report {public string schema="city050-unity-report-v1",scope="render-only; preloaded resources; not live streaming",control,revision,traceSha,bindingsSha,engine,device,driver,api,status,utc,timingScope; public bool migrationAccepted=false;public int width,height,msaa,frameCap,physicalChecks;public long stopwatchHz;public Group[] groups;}
 readonly List<Sample> rows=new List<Sample>();readonly List<Timing> timed=new List<Timing>();readonly FrameTiming[] buffer=new FrameTiming[1];
 readonly HashSet<ulong> stamps=new HashSet<ulong>();string dir; bool running;
 long begin;int index,queued=-1,pass=-1,warm,checks;const int Repetitions=3;
 int mode; // 0: validate/warm, 1: replay, 2: final allocation check, 3: parity captures, 4: done
 public static string Num(double v)=>v.ToString("R",CultureInfo.InvariantCulture);
 void Start(){
    try{
    dir=Path.Combine(Application.persistentDataPath,"GraphicsLab",DateTime.UtcNow.ToString("yyyyMMddTHHmmssfffffffZ"));Directory.CreateDirectory(dir);
    Contract.Require(Application.platform==RuntimePlatform.Android && Application.identifier==Contract.Package,"Android lab player required");
    Contract.Require(SystemInfo.graphicsDeviceType==GraphicsDeviceType.Vulkan,"Vulkan required");
    var urp=GraphicsSettings.currentRenderPipeline as UniversalRenderPipelineAsset;
    Contract.Require(urp && urp.renderScale==1f && urp.msaaSampleCount==4 && urp.supportsMainLightShadows && urp.shadowCascadeCount==4 && urp.shadowDistance==100 && urp.mainLightShadowmapResolution==4096,"URP profile mismatch");
    Application.targetFrameRate=60;QualitySettings.vSyncCount=0;Screen.sleepTimeout=SleepTimeout.NeverSleep;Screen.SetResolution(2712,1220,FullScreenMode.FullScreenWindow);
    world.Bind();Contract.Require(world.trace.frames.Length>=3,"missing frames");
    TargetProbe.eye=world.eye;TargetProbe.checkAllocation=true;world.Apply(0);
    rows.Capacity=world.trace.frames.Length*Repetitions;timed.Capacity=rows.Capacity;running=true;
    WriteDeviceReading("before");
    }catch(Exception ex){Stop(ex);}
 }
 void OnApplicationFocus(bool hasFocus){if(!hasFocus && running)Stop(new Exception("focus lost"));}
 void OnApplicationPause(bool paused){if(paused && running)Stop(new Exception("paused"));}
 void Stop(Exception ex){running=false;TargetProbe.checkAllocation=false;UnityEngine.Debug.LogError(ex.ToString());
    if(dir!=null){File.WriteAllText(Path.Combine(dir,"INCOMPLETE.txt"),ex.ToString());if(rows.Count>0)Save("INCOMPLETE");}}
 void Check(bool physical){
    Contract.Require(Screen.width==2712 && Screen.height==1220 && TargetProbe.frame==Time.frameCount-1 &&
        TargetProbe.w==2712 && TargetProbe.h==1220 && TargetProbe.samples==4,"graph color target is not verified native 2712x1220 MSAA4");
    if(physical){Contract.Require(TargetProbe.physicalFrame==Time.frameCount-1 && TargetProbe.physicalW==2712 &&
       TargetProbe.physicalH==1220 && TargetProbe.physicalSamples==4,"pre-resolve allocation unavailable or mismatched");checks++;}
 }
 void Update(){if(!running)return;try{Step();}catch(Exception ex){Stop(ex);}}
 void Step(){
    long now=Stopwatch.GetTimestamp();
    if(mode==0){
        if(++warm<30)return;Check(true);TargetProbe.checkAllocation=false;
        mode=1;pass=0;index=0;queued=-1;
    }
    if(mode==1){
        if(queued>=0){
            Check(false);rows.Add(new Sample{i=queued,pass=pass,start=begin,end=now,ms=(now-begin)*1000.0/Stopwatch.Frequency});
            if(FrameTimingManager.GetLatestTimings(1,buffer)>0 && buffer[0].frameStartTimestamp!=0 && stamps.Add(buffer[0].frameStartTimestamp))
                timed.Add(new Timing{received=Time.frameCount,data=buffer[0]});
            if(index==world.trace.frames.Length){pass++;index=0;}
            if(pass==Repetitions){mode=2;TargetProbe.checkAllocation=true;world.Apply(0);return;}
        }
        queued=index++;begin=now;world.Apply(queued);FrameTimingManager.CaptureFrameTimings();return;
    }
    if(mode==2){
        Check(true);TargetProbe.checkAllocation=false;WriteDeviceReading("after");mode=3;index=0;StartCoroutine(Screens());return;
    }
 }
 System.Collections.IEnumerator Screens(){
    var end=new WaitForEndOfFrame();string last=null;
    foreach(var f in world.trace.frames){
        if(last!=f.segment){world.Apply(index);yield return end;if(!running)yield break;
            Texture2D tex=new Texture2D(2712,1220,TextureFormat.RGB24,false);
            tex.ReadPixels(new Rect(0,0,2712,1220),0,0);tex.Apply();
            File.WriteAllBytes(Path.Combine(dir,"pose-"+f.tick+".png"),tex.EncodeToPNG());Destroy(tex);last=f.segment;
            yield return null;if(!running)yield break;}
        index++;
    }
    Save("complete-render-only");mode=4;running=false;UnityEngine.Debug.Log("Lab report: "+dir);
 }
 void Save(string status){
    var report=new Report{control=Contract.Control,revision=world.labRevision,traceSha=world.b.traceSha256,bindingsSha=world.bindingsSha,engine=Application.unityVersion,device=SystemInfo.deviceModel,
     driver=SystemInfo.graphicsDeviceVersion,api=SystemInfo.graphicsDeviceType.ToString(),utc=DateTime.UtcNow.ToString("o"),status=status,
     width=TargetProbe.physicalW,height=TargetProbe.physicalH,msaa=TargetProbe.physicalSamples,frameCap=Application.targetFrameRate,physicalChecks=checks,stopwatchHz=Stopwatch.Frequency,
     timingScope="Update-to-Update ordered rendered pose interval; Unity CPU/GPU FrameTiming reported separately by its own source timestamp, not Godot pass times."};
    var groups=new List<Group>();foreach(var rep in rows.GroupBy(x=>x.pass)){groups.Add(new Group{pass=rep.Key,phase="ALL",metrics=Metrics.Of(rep.Select(x=>x.ms))});
      foreach(var g in rep.GroupBy(x=>world.trace.frames[x.i].phase))groups.Add(new Group{pass=rep.Key,phase=g.Key,metrics=Metrics.Of(g.Select(x=>x.ms))});}
    report.groups=groups.ToArray();
    using(var w=new StreamWriter(Path.Combine(dir,"intervals.csv"))){w.WriteLine("pass,tick,source_s,phase,segment,visible_npc,start_monotonic,end_monotonic,interval_ms");
     foreach(var r in rows){var f=world.trace.frames[r.i];w.WriteLine($"{r.pass},{f.tick},{Num(f.t)},{f.phase},{f.segment},{f.visibleNPC},{r.start},{r.end},{Num(r.ms)}");}}
    using(var w=new StreamWriter(Path.Combine(dir,"timings.ndjson"))){foreach(var s in timed){var t=s.data;w.WriteLine("{\"receivedFrame\":"+s.received+",\"sourceTimestamp\":"+t.frameStartTimestamp+",\"cpuFrameMs\":"+Optional(t.cpuFrameTime)+",\"gpuFrameMs\":"+Optional(t.gpuFrameTime)+"}");}}
    File.WriteAllText(Path.Combine(dir,"report.json"),JsonUtility.ToJson(report,true));
 }
 static string Optional(double n)=>n>0 && !double.IsInfinity(n) && !double.IsNaN(n)?Num(n):"null";
 void WriteDeviceReading(string name){
    string pss="null",thermal="null";
    try{var line=File.ReadLines("/proc/self/smaps_rollup").FirstOrDefault(s=>s.StartsWith("Pss:",StringComparison.Ordinal));if(line!=null)pss=long.Parse(line.Split((char[])null,StringSplitOptions.RemoveEmptyEntries)[1]).ToString();}catch(Exception){}
    try{using(var player=new AndroidJavaClass("com.unity3d.player.UnityPlayer"))using(var activity=player.GetStatic<AndroidJavaObject>("currentActivity"))using(var pm=activity.Call<AndroidJavaObject>("getSystemService","power")){int v=pm.Call<int>("getCurrentThermalStatus");if(v>=0 && v<=6)thermal=v.ToString();}}catch(Exception){}
    File.WriteAllText(Path.Combine(dir,name+".json"),"{\"utc\":\""+DateTime.UtcNow.ToString("o")+"\",\"pssKiB\":"+pss+",\"androidThermalStatus\":"+thermal+"}");
 }
}
}
