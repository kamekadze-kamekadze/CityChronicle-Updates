using System;
using System.Collections.Generic;
using UnityEngine;

namespace City050.Lab {
// Android-only lab scene controller. The untouched source replay remains the automatic camera
// and actor/vehicle driver; the free camera is attached to a separate logical walker.
[RequireComponent(typeof(ReplayWorld))]
public sealed class InteractiveDistrict : MonoBehaviour {
    public bool AutoRoute { get; private set; }
    public bool IsNight { get; private set; }
    public int CurrentFrame { get; private set; } = -1;
    public int CycleCompleteCount { get; private set; }
    public string LocationLabel { get; private set; } = "";
    public bool Ready { get; private set; }
    public Vector3 PlayerPosition => walker;
    public bool startWithDiagnosticRoute = true;
    public string Error { get; private set; }
    static readonly string[] Names = {"Улица", "Кафе «Липа»", "Парк", "Автобус"};
    static readonly Rect[] SourceWalls = {new Rect(-53.95f,-21.6f,11.9f,7.35f),new Rect(-23.45f,-16.41f,10.9f,8.65f),new Rect(14.01f,-19.56f,7.96f,6.4f),new Rect(33.01f,-25.56f,7.96f,6.4f),new Rect(51.01f,-19.56f,7.96f,6.4f)};
    static readonly Vector2[] SourceLamps = {new Vector2(-57,4.55f),new Vector2(-29,-4.55f),new Vector2(-13,4.55f),new Vector2(5,-4.55f),new Vector2(25,4.55f),new Vector2(49,-4.55f),new Vector2(-24,32.25f),new Vector2(2,32.25f),new Vector2(30,32.25f)};
    ReplayWorld world; PlayableDiagnostics diagnostics; Frame[] frames;
    readonly List<int>[] zone = {new List<int>(),new List<int>(),new List<int>(),new List<int>()};
    readonly List<GameObject> bodies = new List<GameObject>();
    Light[] lamps;
    Vector3 walker; float yaw,pitch; int location=-1; double elapsed;
    int left=-1,right=-1; Vector2 moveOrigin,moveInput; bool dragging; Vector2 lastMouse;
    float[] routeTimes; float[][] localTimes; double duration; int sampled=-1;
    static readonly int[] Seconds={90,300,1200,2400};
    static readonly string[] Lengths={"90 с","5 мин","20 мин","40 мин"};
    static readonly string[] Routes={"Весь район","Улица","Парк"};
    static readonly int[] RouteZones={-1,0,2};
    enum Trial { Original, Cached, NoSunShadows, NoFlora, Residents }
    static readonly string[] Trials={"Исходный","Кэш поз","Без теней солнца","Без растений","100 жителей"};
    int lengthIndex,routeIndex;
    Trial trial;
    LightShadows originalShadows;
    SourceInstanceGroup[] groups;
    ResidentProbe residents;
    readonly string[] routeText=new string[4];
    double routeStart;
    // Select the pose path only on mode changes, never during actor/bone processing.
    Action<int> applyPose;
#if UNITY_EDITOR
    public bool PoseCacheExperimentActive=>applyPose?.Target is ReplayWorld.PoseCacheExperiment;
    public bool OriginalAnimationSelected=>ReferenceEquals(applyPose?.Target,world);
#endif
    void SelectOriginalAnimation(){applyPose=world!=null?world.Apply:(Action<int>)null;}
    void SelectPoseCacheExperiment(List<int> selected){applyPose=new ReplayWorld.PoseCacheExperiment(world,selected).Apply;}

    void BeginMeasuredLoop(){
      // Set the first measured camera pose before the first timed render.
      elapsed=0;routeStart=Time.realtimeSinceStartupAsDouble;
      if(residents!=null)residents.Reset();
      UpdatePose();
    }
    void Start(){
      try {
        Application.targetFrameRate=60; QualitySettings.vSyncCount=0; Screen.sleepTimeout=SleepTimeout.NeverSleep;
        world=GetComponent<ReplayWorld>();diagnostics=GetComponent<PlayableDiagnostics>();SelectOriginalAnimation();
        if(world.trace==null)world.Bind();frames=world.trace.frames;
        if(frames==null||frames.Length==0)throw new InvalidOperationException("District replay has no frames.");
        world.eye.aspect=2712f/1220f;
        for(int i=0;i<frames.Length;i++)zone[ZoneOf(frames[i])].Add(i);
        routeTimes=MakeTimes(null);localTimes=new float[4][];
        for(int z=0;z<4;z++){if(zone[z].Count==0)throw new InvalidOperationException("Missing source zone "+Names[z]);localTimes[z]=MakeTimes(zone[z]);}
        for(int i=0;i<world.b.objects.Length;i++)if(world.b.objects[i].role=="actor" && (world.b.objects[i].id=="player" || world.b.objects[i].id.StartsWith("player:",StringComparison.Ordinal)))bodies.Add(world.instances[i]);
        lamps=new Light[SourceLamps.Length];
        for(int i=0;i<lamps.Length;i++){
          var g=new GameObject("District night streetlight "+i);g.transform.SetParent(transform,false);
          g.transform.position=new Vector3(-SourceLamps[i].x,3.8f,SourceLamps[i].y);var l=g.AddComponent<Light>();
          l.enabled=false;l.type=LightType.Point;l.color=new Color(1,.76f,.46f);l.range=10;l.intensity=2;l.shadows=LightShadows.None;lamps[i]=l;
        }
        originalShadows=world.sun.shadows;
        groups=world.Vegetation.ToArray();
        Ready=true;if(startWithDiagnosticRoute)StartAutoRoute();else SetLocation(0);
      } catch(Exception e){SelectOriginalAnimation();Ready=false;Error=e.GetType().Name+": "+e.Message;Debug.LogException(e,this);}
    }
    static int ZoneOf(Frame f){if(f.cafeVisible)return 1;if(f.segment=="day_park")return 2;if(f.phase.StartsWith("bus",StringComparison.Ordinal)||f.segment=="bus_arrival")return 3;return 0;}
    // Source ticks jump between captured segments. Never replay a several-minute gap or
    // assume the latest reduced 15Hz pose package has 60 sampled poses/second.
    float[] MakeTimes(List<int> xs){int n=xs==null?frames.Length:xs.Count;var t=new float[n+1];for(int j=0;j<n;j++){int i=xs==null?j:xs[j];int k=j+1<n?(xs==null?j+1:xs[j+1]):-1;
      float delta=k>=0&&frames[k].segment==frames[i].segment?(frames[k].tick-frames[i].tick)/60f:1f/60f;
      t[j+1]=t[j]+Mathf.Clamp(delta,1f/60f,.125f);}return t;}
    static int At(float[] times,float s){int i=Array.BinarySearch(times,s);return Mathf.Clamp(i>=0?i:~i-1,0,times.Length-2);}
    void ClearInput(){left=right=-1;moveInput=Vector2.zero;dragging=false;}
    void OnDisable(){SelectOriginalAnimation();trial=Trial.Original;}
    void OnApplicationFocus(bool focus){if(!focus)ClearInput();}
    void ResetTrial(){
      world.sun.shadows=originalShadows;
      foreach(var group in groups)group.enabled=true;
      SelectOriginalAnimation();
      residents=null;
    }
    public void StartAutoRoute(){
      if(!Ready)return;
      if(diagnostics&&diagnostics.IsRunning)diagnostics.FinishSession("Смена режима");
      ResetTrial();
      if(trial==Trial.NoSunShadows)world.sun.shadows=LightShadows.None;
      if(trial==Trial.NoFlora)foreach(var group in groups)group.enabled=false;
      int scope=RouteZones[routeIndex];
      if(trial==Trial.Cached)SelectPoseCacheExperiment(scope<0?null:zone[scope]);
      if(trial==Trial.Residents)residents=new ResidentProbe();
      for(int z=0;z<4;z++)routeText[z]="  "+Names[z]+" · "+Lengths[lengthIndex]+" · "+Trials[(int)trial];
      routeStart=Time.realtimeSinceStartupAsDouble;
      AutoRoute=true;CycleCompleteCount=0;sampled=-1;elapsed=0;location=-1;ClearInput();UpdatePose();
      if(diagnostics){
        string mode=Routes[routeIndex]+(IsNight?" · ночь":" · день")+" · "+Trials[(int)trial];
        if(world.b.scope=="render-only-recovered-alpha2")mode+=" · восстановленные модели";
        mode+=" · цикл "+duration.ToString("F3",System.Globalization.CultureInfo.InvariantCulture)+" с";
        if(trial==Trial.NoFlora)mode+=" · выключено групп "+groups.Length;
        if(trial==Trial.NoSunShadows)mode+=" · было "+originalShadows;
        diagnostics.BeginSession(mode,world.eye,5f,Seconds[lengthIndex],BeginMeasuredLoop);
        diagnostics.SetPhase(LocationLabel);
      }
    }
    public void NextTrial(){
      trial=(Trial)(((int)trial+1)%Trials.Length);
      if(trial==Trial.NoFlora&&groups.Length==0)trial=Trial.Residents;
      StartAutoRoute();
    }
    public void StopAutoRoute(){if(!Ready)return;SetLocation(location>=0?location:0);}
    public void SetLocation(int z){if(!Ready)return;if(diagnostics&&diagnostics.IsRunning)diagnostics.FinishSession("manual movement");if(AutoRoute)ResetTrial();trial=Trial.Original;AutoRoute=false;location=Mathf.Clamp(z,0,3);LocationLabel=Names[location];elapsed=0;sampled=-1;ClearInput();UpdatePose();
      // The bus button places the walker at the actual park stop, never in a moving vehicle.
      switch(location){case 1:walker=new Vector3(17.17f,.23f,-9);yaw=180;break;case 2:walker=new Vector3(-29,0,20);yaw=140;break;case 3: var bus=Array.Find(world.instances,o=>o.name=="bus"); if(!bus)throw new InvalidOperationException("Missing original bus."); var bp=bus.transform.position; walker=new Vector3(bp.x-8f,0,bp.z+6f);yaw=Mathf.Atan2(bp.x-walker.x,bp.z-walker.z)*Mathf.Rad2Deg;break;default:walker=new Vector3(27f,0,6f);yaw=-123;break;}pitch=0;ApplyWalker();}
    public void SetNight(bool value){if(!Ready||value==IsNight)return;if(AutoRoute)StopAutoRoute();IsNight=value;sampled=-1;UpdatePose();ApplyWalker();}
    public static bool Walkable(Vector3 p,bool cafe){
      if(cafe)return p.x>=16.2f&&p.x<=19.1f&&p.z>=-11.4f&&p.z<=-8.65f;// central aisle only
      if(p.x< -70 || p.x>70 || p.z< -46 || p.z>36)return false;
      foreach(var w in SourceWalls){if(-p.x>=w.xMin-.28f&&-p.x<=w.xMax+.28f&&p.z>=w.yMin-.28f&&p.z<=w.yMax+.28f)return false;}return true;}
    public void MoveWalker(Vector2 movement,Vector2 look,float dt){if(!Ready||AutoRoute)return;yaw=Mathf.Repeat(yaw+look.x,360);pitch=Mathf.Clamp(pitch-look.y,-65,72);
      var planar=Vector2.ClampMagnitude(movement,1);var step=Quaternion.Euler(0,yaw,0)*new Vector3(planar.x,0,planar.y)*(Mathf.Clamp(dt,0,.1f)*3.6f);
      var p=walker;p.x+=step.x;if(Walkable(p,location==1))walker=p;p=walker;p.z+=step.z;if(Walkable(p,location==1))walker=p;ApplyWalker();}
    void ApplyWalker(){world.eye.transform.SetPositionAndRotation(walker+Vector3.up*1.56f,Quaternion.Euler(pitch,yaw,0));}
    void UpdatePose(){int scope=AutoRoute?RouteZones[routeIndex]:location;var t=scope<0?routeTimes:localTimes[scope];duration=t[t.Length-1];int j=At(t,(float)(elapsed%duration));int i=scope<0?j:zone[scope][j];if(i==sampled)return;
      world.eye.aspect=2712f/1220f;try { applyPose(i); } finally { world.eye.ResetAspect(); }CurrentFrame=sampled=i;
      if(AutoRoute){int z=ZoneOf(frames[i]);if(location!=z){location=z;LocationLabel=Names[z];if(diagnostics&&diagnostics.IsRunning)diagnostics.SetPhase(LocationLabel);}}
      else foreach(var b in bodies)if(b.activeSelf)b.SetActive(false);// first-person body only; never remove resident actors
      foreach(var l in lamps)l.enabled=IsNight&&location!=1;
      if(IsNight){var fog=new Color(.085f,.115f,.18f);world.sun.color=new Color(.51f,.64f,.91f);world.sun.intensity=.22f;world.sun.transform.rotation=Quaternion.Euler(32,-43,0);
        RenderSettings.ambientIntensity=.26f;RenderSettings.fogColor=fog;world.eye.backgroundColor=fog;
        var c=fog.linear;Shader.SetGlobalVector("_City050FogRadiance",new Vector4(c.r,c.g,c.b,RenderSettings.fogDensity));
        var sky=world.sky;if(sky){SetSky(sky,"_SkyTop",new Color(.025f,.055f,.15f));SetSky(sky,"_SkyHorizon",fog);SetSky(sky,"_GroundHorizon",fog);SetSky(sky,"_GroundBottom",new Color(.035f,.045f,.07f));if(sky.HasProperty("_City050SunRadiance"))sky.SetVector("_City050SunRadiance",world.sun.color.linear*world.sun.intensity);}}
    }
    static void SetSky(Material m,string key,Color c){if(m.HasProperty(key)){if(m.shader.name=="City050/ReplaySky")m.SetVector(key,c.linear);else m.SetColor(key,c);}}
#if UNITY_EDITOR
    bool frozen;
    public void FreezeComparison(int zoneId,bool cache){
      if(AutoRoute)StopAutoRoute();
      frozen=true;
      if(cache)SelectPoseCacheExperiment(zone[zoneId]);else SelectOriginalAnimation();
      int frame=zone[zoneId][zone[zoneId].Count/2];
      world.eye.aspect=2712f/1220f;
      try{applyPose(frame);}finally{world.eye.ResetAspect();}
      CurrentFrame=frame;
      sampled=-1;
    }
    public void ResumeComparison(){
      frozen=false;
      SelectOriginalAnimation();
    }
#endif
    void Update(){
#if UNITY_EDITOR
      if(frozen)return;
#endif
      if(!Ready)return;
      try{float dt=Time.unscaledDeltaTime;elapsed+=dt;if(AutoRoute){
        if(SourceInstanceGroup.FatalReason!=null)throw new InvalidOperationException(SourceInstanceGroup.FatalReason);
        double now=Time.realtimeSinceStartupAsDouble;
        elapsed=now-routeStart;
        if(diagnostics)diagnostics.PrepareFrame(now);
        residents?.Advance(elapsed);
        UpdatePose();
        CycleCompleteCount=(int)(elapsed/duration);
        if(diagnostics){
          diagnostics.SetLoops(CycleCompleteCount);
          if(!diagnostics.IsRunning)StopAutoRoute();
        }
        return;
      }
      UpdatePose();ReadInput(dt);}
      catch(Exception e){SelectOriginalAnimation();trial=Trial.Original;Error=e.GetType().Name+": "+e.Message;Ready=false;Debug.LogException(e,this);if(diagnostics&&diagnostics.IsRunning)diagnostics.FinishSession("scene error");}}
    void ReadInput(float dt){Vector2 look=Vector2.zero,keys=Vector2.zero;float h=Mathf.Max(1,Screen.height);
#if ENABLE_LEGACY_INPUT_MANAGER
      for(int i=0;i<Input.touchCount;i++){Touch t=Input.GetTouch(i);var p=t.position;int id=t.fingerId;
        if(t.phase==TouchPhase.Began && p.y < Screen.safeArea.yMax-.20f*h && p.y > Screen.safeArea.yMin+.12f*h){if(p.x<Screen.width*.5f && left<0){left=id;moveOrigin=p;}else if(p.x>=Screen.width*.5f&&right<0)right=id;}
        if(t.phase==TouchPhase.Ended||t.phase==TouchPhase.Canceled){if(id==left){left=-1;moveInput=Vector2.zero;}if(id==right)right=-1;continue;}
        if(id==left)moveInput=Vector2.ClampMagnitude((p-moveOrigin)/(.095f*h),1);if(id==right)look+=t.deltaPosition*(105f/h);}
      if(!Application.isMobilePlatform){keys=new Vector2((Input.GetKey(KeyCode.D)?1:0)-(Input.GetKey(KeyCode.A)?1:0),(Input.GetKey(KeyCode.W)?1:0)-(Input.GetKey(KeyCode.S)?1:0));
        var mouse=(Vector2)Input.mousePosition;if(Input.GetMouseButton(1)){if(dragging)look+=(mouse-lastMouse)*(105f/h);dragging=true;}else dragging=false;lastMouse=mouse;}
#endif
      MoveWalker(keys+moveInput,look,dt);
    }
    GUIStyle button,label;
    void OnGUI(){float scale=Mathf.Max(.55f,Screen.height/620f);var prev=GUI.matrix;GUI.matrix=Matrix4x4.Scale(new Vector3(scale,scale,1));var safe=Screen.safeArea;float x=safe.xMin/scale+6,y=(Screen.height-safe.yMax)/scale+5;
      if(button==null){button=new GUIStyle(GUI.skin.button){fontSize=17};label=new GUIStyle(GUI.skin.box){fontSize=15,alignment=TextAnchor.MiddleLeft};}
      if(!Ready){GUI.Box(new Rect(x,y,650,56),Error??"Подготовка района…",label);GUI.matrix=prev;return;}
      if(GUI.Button(new Rect(x,y,170,43),AutoRoute?"Гулять самому":"Автомаршрут",button)){if(AutoRoute)StopAutoRoute();else StartAutoRoute();}x+=174;
      if(GUI.Button(new Rect(x,y,100,43),IsNight?"На день":"На ночь",button))SetNight(!IsNight);x+=104;
      for(int z=0;z<4;z++){if(GUI.Button(new Rect(x,y,118,43),Names[z],button))SetLocation(z);x+=122;}
      x=safe.xMin/scale+6;y+=46;
      if(GUI.Button(new Rect(x,y,100,40),Lengths[lengthIndex],button)){lengthIndex=(lengthIndex+1)%Seconds.Length;StartAutoRoute();}
      if(GUI.Button(new Rect(x+104,y,150,40),Routes[routeIndex],button)){routeIndex=(routeIndex+1)%Routes.Length;StartAutoRoute();}
      if(GUI.Button(new Rect(x+258,y,190,40),Trials[(int)trial],button))NextTrial();
      GUI.Box(new Rect(x+452,y,330,40),AutoRoute?routeText[location]:"  Слева идти • справа смотреть",label);
      if(diagnostics)GUI.Box(new Rect(x,y+43,Mathf.Min(1040,safe.width/scale-12),28),diagnostics.Status,label);
      GUI.matrix=prev;}
}
}
