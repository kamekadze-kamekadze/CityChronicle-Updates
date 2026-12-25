// Standalone Mono host for the actual diagnostics code. No Unity render or Android APIs.
using System;
using System.IO;
using System.Reflection;
using City050.Lab;
using UnityEngine;
namespace UnityEngine {
    class DefaultExecutionOrder:Attribute { public DefaultExecutionOrder(int n){} }
    public class MonoBehaviour {}
    public class Camera { public static implicit operator bool(Camera c)=>c!=null; }
    static class Time { public static double realtimeSinceStartupAsDouble; public static int frameCount; }
    static class Application {
        public const int targetFrameRate=60;
        public static string persistentDataPath;
        public const string platform="Synthetic",unityVersion="",identifier="",version="",buildGUID="";
    }
    static class Screen {public const int width=0,height=0;}
    static class SystemInfo { public const string deviceModel="Test",graphicsDeviceName="",graphicsDeviceType="",graphicsDeviceVersion=""; }
    static class Debug {public static void LogWarning(string s){Console.Error.WriteLine(s);}}
    public struct FrameTiming { public ulong frameStartTimestamp; public double cpuFrameTime,gpuFrameTime; }
    static class FrameTimingManager {
        public static void CaptureFrameTimings(){}
        public static uint GetLatestTimings(uint n,FrameTiming[] batch){
            batch[0]=batch[1]=new FrameTiming{frameStartTimestamp=(ulong)Time.frameCount,cpuFrameTime=7};
            return 2;
        }
    }
    namespace Profiling {
        static class Profiler {
            public static long GetTotalAllocatedMemoryLong()=>0;
            public static long GetTotalReservedMemoryLong()=>0;
        }
    }
}
namespace Unity.Profiling {
    enum ProfilerCategory {Render}
    struct ProfilerRecorder {
        public static ProfilerRecorder StartNew(ProfilerCategory c,string s,int n)=>default;
        public bool Valid=>false;
        public int Count=>0;
        public long LastValue=>0;
        public void Dispose(){}
    }
}
static class TargetProbe {public static Camera eye;public static int frame=-1,w=0,h=0,samples=0;}
static class Test {
    static void Check(bool ok,string why){if(!ok)throw new Exception(why);}
    static void Main(string[] args){
        Application.persistentDataPath=args[0];
        var diag=new PlayableDiagnostics();
        var tick=(Action)Delegate.CreateDelegate(typeof(Action),diag,typeof(PlayableDiagnostics).GetMethod("LateUpdate",BindingFlags.Instance|BindingFlags.NonPublic));
        var cam=new Camera();
        foreach(int seconds in new[]{90,300,1200,2400}){
            Time.realtimeSinceStartupAsDouble=0;
            int resets=0;diag.BeginSession("Synthetic <test>",cam,5,seconds,()=>resets++);
            diag.SetPhase("Street");
            int frames=seconds*60;
            for(int i=-300;i<=frames;i++){
                Time.frameCount=i+301;
                Time.realtimeSinceStartupAsDouble=5+i/60d;
                if(i==frames/2)diag.SetPhase("Park");
                diag.PrepareFrame(Time.realtimeSinceStartupAsDouble);tick();
            }
            Check(resets==1&&!diag.IsRunning,"did not finish");
            string html=File.ReadAllText(diag.LastReport);
            Check(html.Contains("data-complete='yes'")&&html.Contains("отсчётов памяти "+(seconds/5+1)+"</p>"),"coverage");
            Check(html.Contains("&lt;test&gt;")&&html.Contains("GPU Frame Time, среднее: н/д"),"encoding or missing GPU");
            Check(html.Contains("7.00 мс ("+(frames/4-3)+")"),"duplicate CPU samples");
            foreach(string phase in new[]{"Street","Park"})
                Check(html.Contains(phase+"</th><td>"+frames/2+"</td><td>60.00"),"phase split");
            Check(html.Split('\n').Length==frames+2,"missing CSV rows");
            Console.WriteLine("PASS "+seconds+" s, "+frames+" intervals");
        }
        diag.BeginSession("aborted",cam,0,90);tick();
        Time.realtimeSinceStartupAsDouble+=.125;tick();diag.FinishSession();
        var partial=File.ReadAllText(diag.LastReport);
        Check(partial.Contains("data-complete='no'")&&partial.Contains("125.000000"),"partial");
        var a=new ResidentProbe();var b=new ResidentProbe();
        a.Advance(1);Check(a.Position(0)>0,"resident movement");
        for(int i=61;i<=144000;i++)a.Advance(i/60d);
        b.Advance(2400);
        Check(a.Ticks==24000&&a.Position(0)==0,"resident ticks");
        for(int i=0;i<100;i++)Check(a.Position(i)==b.Position(i),"resident drift");
        Console.WriteLine("PASS interruption, long frame, deterministic resident ticks");
    }
}
