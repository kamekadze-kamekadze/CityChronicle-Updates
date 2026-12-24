// Exact pinned Godot native sky input, deterministic SH fitting candidate, NOT equivalent IBL proof.
using System;using System.IO;using System.Linq;using System.Security.Cryptography;using UnityEngine;using UnityEngine.Rendering;using UnityEditor;
namespace City050.Lab.Editor {
public static class NativeSkyIblCandidate {
 [Serializable] public class Map{public string name,sha256,format;public int width,height,bytes;}
 [Serializable] public class Env{public float ambientEnergy,ambientSkyContribution,backgroundEnergy;public int ambientSource,reflectedSource,tonemap;public float[] skyRotation;}
 [Serializable] public class Receipt{public string schema,sourceCommit,traceSHA256,engine,driver,renderMethod;public bool stableAcrossRedraws,tonemapped,measuredPerformance;public int distinctSkyStates,sourceFramesChecked;public Env environment;public Map[] rawMaps;}
 [Serializable] public class Evidence{public string receiptSHA256,traceSHA256,radianceSHA256,irradianceSHA256;public double weightedFitRMSE,maxFitError,maxActualProbeCoefficientError;public string defaultReflectionTexture;public float actualReflectionIntensity;public float ambientEnergy;public string limitation="Native source panoramas, deterministic Unity SH least-squares fit; Godot roughness irradiance and URP diffuse/specular convolution are not equivalent by assumption.";}
 public sealed class Candidate{public Material sky;public Texture2D panorama;public SphericalHarmonicsL2 ambient;public Evidence evidence;}
 static string Hash(byte[] data){using(var h=SHA256.Create())return BitConverter.ToString(h.ComputeHash(data)).Replace("-","").ToLowerInvariant();}
 static float[] Load(string root,Map m){
   Contract.Require(m!=null&&!string.IsNullOrEmpty(m.name)&&Path.GetFileName(m.name)==m.name&&m.format.StartsWith("RGBA32F little endian linear"),"unrecognized native sky map");
   byte[] bytes=File.ReadAllBytes(Path.Combine(root,m.name));Contract.Require(bytes.Length==m.bytes&&bytes.Length==16L*m.width*m.height&&Hash(bytes)==m.sha256&&BitConverter.IsLittleEndian,"sky bytes/hash mismatch");
   var result=new float[bytes.Length/4];Buffer.BlockCopy(bytes,0,result,0,bytes.Length);Contract.Require(result.All(v=>!float.IsNaN(v)&&!float.IsInfinity(v)&&v>=0),"invalid native radiance");return result;
 }
 static double[] Solve(double[,] g,double[] rhs){
   int n=rhs.Length;var a=(double[,])g.Clone();var b=(double[])rhs.Clone();
   for(int i=0;i<n;i++){int pivot=i;for(int j=i+1;j<n;j++)if(Math.Abs(a[j,i])>Math.Abs(a[pivot,i]))pivot=j;
     Contract.Require(Math.Abs(a[pivot,i])>1e-12,"singular SH fit");if(pivot!=i){for(int k=i;k<n;k++){double temp=a[i,k];a[i,k]=a[pivot,k];a[pivot,k]=temp;}double t=b[i];b[i]=b[pivot];b[pivot]=t;}
     double div=a[i,i];for(int k=i;k<n;k++)a[i,k]/=div;b[i]/=div;
     for(int j=0;j<n;j++)if(j!=i){double q=a[j,i];for(int k=i;k<n;k++)a[j,k]-=q*a[i,k];b[j]-=q*b[i];}
   }
   return b;
 }
 static SphericalHarmonicsL2 Fit(float[] native,Map m,float energy,Evidence e){
   int count=m.width*m.height;var dirs=new Vector3[count];var weights=new double[count];var expected=new Color[count];
   for(int y=0;y<m.height;y++){double theta=Math.PI*y/m.height;for(int x=0;x<m.width;x++){double phi=2*Math.PI*x/m.width;int i=y*m.width+x;
      // Godot native raw panorama top row +Y; reflect X exactly once.
      dirs[i]=new Vector3((float)(Math.Sin(phi)*Math.Sin(theta)),(float)Math.Cos(theta),(float)(-Math.Cos(phi)*Math.Sin(theta)));
      weights[i]=Math.Sin(theta);expected[i]=new Color(native[4*i]*energy,native[4*i+1]*energy,native[4*i+2]*energy,1);
   }}
   var basis=new Color[9][];for(int j=0;j<9;j++){var sh=new SphericalHarmonicsL2();sh[0,j]=1;basis[j]=new Color[count];sh.Evaluate(dirs,basis[j]);}
   var gram=new double[9,9];var rhs=new double[3,9];double sumWeight=0;
   for(int i=0;i<count;i++){double w=weights[i];sumWeight+=w;for(int j=0;j<9;j++){double b=basis[j][i].r;for(int k=0;k<9;k++)gram[j,k]+=w*b*basis[k][i].r;for(int c=0;c<3;c++)rhs[c,j]+=w*b*expected[i][c];}}
   var fit=new SphericalHarmonicsL2();for(int c=0;c<3;c++){var q=new double[9];for(int j=0;j<9;j++)q[j]=rhs[c,j];var solved=Solve(gram,q);for(int j=0;j<9;j++)fit[c,j]=(float)solved[j];}
   var actual=new Color[count];fit.Evaluate(dirs,actual);double ss=0,mx=0;for(int i=0;i<count;i++)for(int j=0;j<3;j++){double d=actual[i][j]-expected[i][j];ss+=weights[i]*d*d;mx=Math.Max(mx,Math.Abs(d));}
   e.weightedFitRMSE=Math.Sqrt(ss/(sumWeight*3));e.maxFitError=mx;return fit;
 }
 public static Candidate Prepare(string json,string trace){
   var bytes=File.ReadAllBytes(json);var r=JsonUtility.FromJson<Receipt>(System.Text.Encoding.UTF8.GetString(bytes));
   Contract.Require(r.schema=="district050-native-sky-v1"&&r.sourceCommit==Contract.Control&&r.traceSHA256==trace&&r.engine.StartsWith("4.7.2-stable")&&r.driver=="vulkan"&&r.renderMethod=="mobile"&&r.stableAcrossRedraws&&!r.tonemapped&&!r.measuredPerformance&&r.distinctSkyStates==1&&r.sourceFramesChecked==426&&Math.Abs(r.environment.ambientEnergy-.62f)<.00002f&&r.environment.ambientSkyContribution==1&&r.environment.ambientSource==3&&r.environment.reflectedSource==2&&r.environment.skyRotation.All(v=>v==0),"native sky provenance mismatch");
   var rad=r.rawMaps.Single(x=>x.name=="day-radiance.rgba32f");var irr=r.rawMaps.Single(x=>x.name=="day-irradiance.rgba32f");
   Contract.Require(rad.width==512&&rad.height==256&&irr.width==128&&irr.height==64,"unexpected native sky dimensions");
   var root=Path.GetDirectoryName(Path.GetFullPath(json));var rd=Load(root,rad);var id=Load(root,irr);
   var colors=new Color[rad.width*rad.height];for(int y=0;y<rad.height;y++)for(int x=0;x<rad.width;x++){int i=y*rad.width+x;colors[(rad.height-1-y)*rad.width+x]=new Color(rd[4*i],rd[4*i+1],rd[4*i+2],rd[4*i+3]);}
   var texture=new Texture2D(rad.width,rad.height,TextureFormat.RGBAFloat,false,true){filterMode=FilterMode.Bilinear,wrapModeU=TextureWrapMode.Repeat,wrapModeV=TextureWrapMode.Clamp,name="GodotNativeLinearRadianceCandidate"};
   texture.SetPixels(colors);texture.Apply(false,false);
   var shader=AssetDatabase.LoadAssetAtPath<Shader>("Assets/Lab/Shaders/NativeSkyPanorama.shader");Contract.Require(shader&&shader.isSupported,"native sky sampler unavailable");
   var sky=new Material(shader);sky.SetTexture("_NativeSky",texture);sky.SetVector("_NativeSize",new Vector4(rad.width,rad.height,1f/rad.width,1f/rad.height));
   var ev=new Evidence{receiptSHA256=Hash(bytes),traceSHA256=trace,radianceSHA256=rad.sha256,irradianceSHA256=irr.sha256,ambientEnergy=r.environment.ambientEnergy};
   return new Candidate{sky=sky,panorama=texture,evidence=ev,ambient=Fit(id,irr,r.environment.ambientEnergy,ev)};
 }
 public static void VerifyAfterRender(Candidate c){var actual=RenderSettings.ambientProbe;double err=0;for(int rgb=0;rgb<3;rgb++)for(int i=0;i<9;i++)err=Math.Max(err,Math.Abs(actual[rgb,i]-c.ambient[rgb,i]));c.evidence.maxActualProbeCoefficientError=err;c.evidence.actualReflectionIntensity=RenderSettings.reflectionIntensity;c.evidence.defaultReflectionTexture="not observable through public RenderSettings API; convolution unverified";Contract.Require(err<.00001&&RenderSettings.ambientMode==AmbientMode.Custom&&Math.Abs(RenderSettings.reflectionIntensity-c.evidence.ambientEnergy)<.00001,"native sky candidate settings not retained");}
 public static void Apply(Candidate c){
   RenderSettings.skybox=c.sky;RenderSettings.defaultReflectionMode=DefaultReflectionMode.Skybox;RenderSettings.reflectionIntensity=c.evidence.ambientEnergy;
   RenderSettings.ambientMode=AmbientMode.Custom;RenderSettings.ambientIntensity=1;RenderSettings.ambientProbe=c.ambient;
 }
}
}
