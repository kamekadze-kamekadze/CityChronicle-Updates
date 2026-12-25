using System;
using System.IO;
using System.Linq;
using UnityEditor;
using UnityEditor.SceneManagement;
using UnityEngine;
using UnityEngine.Rendering;
namespace City050.Lab.Editor {
[InitializeOnLoad]
public static class FirstPlayableSmoke {
 const string Key="city050.firstPlayableSmoke";
 static InteractiveDistrict player; static PlayableDiagnostics diag; static ReplayWorld world; static RenderTexture rt;
 static int stage,settle,sourceTick0;static Vector3 initialPosition; static double begin; static string log="", initialReport; static int cameraRender; static bool failed;
 static readonly string[] keys={"Street-Day","Cafe-Interior","Park-Day","Bus","Street-Night"};
 static readonly string[] pairs={"Street-Original","Street-Cached","Park-Original","Park-Cached"};
 static byte[] original;
 static readonly int[] places={0,1,2,3,0};
 static FirstPlayableSmoke(){EditorApplication.playModeStateChanged+=state=>{if(state==PlayModeStateChange.EnteredPlayMode&&SessionState.GetBool(Key,false)){begin=EditorApplication.timeSinceStartup;stage=-2;EditorApplication.update+=Tick;RenderPipelineManager.endCameraRendering+=Rendered;}};}
 public static void Run(){if(File.Exists(SharedTexturePlayer.ScenePath)){EditorSceneManager.OpenScene(SharedTexturePlayer.ScenePath,OpenSceneMode.Single);}else{FirstPlayableBuild.Prepare();}Directory.CreateDirectory("Builds/FirstLookScreens");SessionState.SetBool(Key,true);EditorApplication.EnterPlaymode();}
 static void Rendered(ScriptableRenderContext ctx,Camera c){if(world&&c==world.eye&&rt&&c.targetTexture==rt)cameraRender++;}
 static void Tick(){if(failed||!EditorApplication.isPlaying)return;
 try {if(EditorApplication.timeSinceStartup-begin>300)throw new TimeoutException("No gameplay progress at stage "+stage);
 if(!player){player=UnityEngine.Object.FindFirstObjectByType<InteractiveDistrict>();if(!player)return;world=player.GetComponent<ReplayWorld>();diag=player.GetComponent<PlayableDiagnostics>();}
 if(!string.IsNullOrEmpty(player.Error)||!string.IsNullOrEmpty(SourceInstanceGroup.FatalReason))throw new Exception(player.Error+" "+SourceInstanceGroup.FatalReason);
 if(!player.Ready)return;
 if(stage==-2){Require(player.AutoRoute&&diag.IsRunning,"No automatic gameplay + diagnostic");Require(player.OriginalAnimationSelected&&!player.PoseCacheExperimentActive,"Cache active during default startup");rt=new RenderTexture(2712,1220,24,RenderTextureFormat.ARGB32){antiAliasing=4};rt.Create();world.eye.targetTexture=rt;TargetProbe.eye=world.eye;TargetProbe.checkAllocation=true;sourceTick0=player.CurrentFrame;stage=-1;return;}
 if(stage==-1){if(player.CycleCompleteCount<1||cameraRender<6)return;log="Editor Vulkan automatic route completed. Actual physical camera attachment "+TargetProbe.physicalW+"x"+TargetProbe.physicalH+" MSAA "+TargetProbe.physicalSamples+"; routeFrames "+world.trace.frames.Length+"; source actors in park "+world.trace.frames.Where(f=>f.segment=="day_park").Max(f=>f.visibleNPC)+".\n";
  Require(TargetProbe.physicalW==2712&&TargetProbe.physicalH==1220&&TargetProbe.physicalSamples==4,"Actual camera target mismatch");
  player.SetNight(false);player.NextTrial();Require(player.AutoRoute&&player.PoseCacheExperimentActive,"Explicit diagnostic control failed to select cache");
  player.StopAutoRoute();Require(!player.AutoRoute&&player.OriginalAnimationSelected&&!player.PoseCacheExperimentActive,"Cache retained after returning to gameplay");
  player.StartAutoRoute();Require(player.AutoRoute&&player.OriginalAnimationSelected&&!player.PoseCacheExperimentActive,"Restart defaulted to rejected cache");
  player.FreezeComparison(0,false);stage=-6;settle=cameraRender;return;}
 if(stage>=-6&&stage<=-3){
  if(cameraRender-settle<5)return;
  int index=stage+6;
  Require(player.PoseCacheExperimentActive==(index%2==1),"Incorrect animation experiment selection");
  var pixels=Capture(pairs[index]);
  if(index%2==0)original=pixels;
  else {
    Require(original.SequenceEqual(pixels),"Cached pose image differs: "+pairs[index]);
    log+=pairs[index]+" identical RGB at source frame "+player.CurrentFrame+"\n";
  }
  stage++;settle=cameraRender;
  if(stage==-2){player.ResumeComparison();player.SetLocation(0);Require(player.OriginalAnimationSelected&&!player.PoseCacheExperimentActive,"Experiment survived return to manual mode");stage=0;}
  else player.FreezeComparison(stage>=-4?2:0,(stage+6)%2==1);
  return;
 }
 if(stage>=0&&stage<keys.Length){
  if(cameraRender-settle<5)return;
  Capture(keys[stage]);
  var f=world.trace.frames[player.CurrentFrame];log+=keys[stage]+": phase="+f.phase+", visibleSourceNPC="+f.visibleNPC+", real actors="+f.actors.Length+", vehicles="+f.vehicles.Length+", rootRenderCount="+cameraRender+"\n";
  if(stage==0){initialPosition=player.PlayerPosition;player.MoveWalker(new Vector2(0,1),new Vector2(3,1),.1f);Require(Vector3.Distance(initialPosition,player.PlayerPosition)>.001f,"Player failed to move");}
  stage++;if(stage<keys.Length){player.SetLocation(places[stage]);player.SetNight(stage==4);settle=cameraRender;}
  else {diag.BeginSession("Editor smoke: not POCO",world.eye,0,2);initialReport=diag.LastReport;}return;}
 if(diag.IsRunning)return;
 Require(!string.IsNullOrEmpty(diag.LastReport)&&File.Exists(diag.LastReport),"No accessible HTML: "+diag.Status+" "+diag.LastReport);var html=File.ReadAllText(diag.LastReport);Require(html.Contains("P95")&&html.Contains("P99")&&html.Contains("data-complete='yes'"),"Not real diagnostics HTML");
 File.Copy(diag.LastReport,"Builds/FirstLookScreens/Editor-Diagnostics.html",true);File.WriteAllText("Builds/FirstLookScreens/smoke.txt",log+"Manual movement + automatic HTML export PASS; screenshots are desktop Editor, not Android.\n");Debug.Log("FIRST_PLAYABLE_SMOKE_OK");Finish(0);
 }catch(Exception e){Debug.LogException(e);Finish(1);}}
 static byte[] Capture(string name){
  var tex=new Texture2D(rt.width,rt.height,TextureFormat.RGB24,false);var before=RenderTexture.active;
  var resolved=RenderTexture.GetTemporary(rt.width,rt.height,0,RenderTextureFormat.ARGB32);Graphics.Blit(rt,resolved);RenderTexture.active=resolved;tex.ReadPixels(new Rect(0,0,rt.width,rt.height),0,0);tex.Apply();RenderTexture.active=before;
  File.WriteAllBytes("Builds/FirstLookScreens/"+name+".png",tex.EncodeToPNG());var bytes=tex.GetRawTextureData();UnityEngine.Object.Destroy(tex);RenderTexture.ReleaseTemporary(resolved);
  return bytes;
 }
 static void Require(bool ok,string msg){if(!ok)throw new Exception(msg);}
 static void Finish(int code){failed=true;SessionState.SetBool(Key,false);EditorApplication.update-=Tick;RenderPipelineManager.endCameraRendering-=Rendered;EditorApplication.Exit(code);}
}}

