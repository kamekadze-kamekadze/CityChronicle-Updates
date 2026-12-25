using System;
using UnityEngine;

namespace City050.Lab {
[Serializable] public class Header {public string sourceCommit,variant,schema; public int width,height,fixedHz;}
[Serializable] public class Rig {public string id; public string[] names; public int[] parents;public float[] rest;}
[Serializable] public class PixelProbe {public float[] unityWorld,godotPixelTopLeft;}
[Serializable] public class CameraPose {public float[] world,projectionGodot;public int cullMask,keepAspect;public float fov,near,far;public PixelProbe probe;}
[Serializable] public class SunPose {public float[] world,color; public float energy;}
[Serializable] public class EnvPose {public float ambientEnergy,fogDensity;public float[] fogColor,skyTop,skyHorizon,groundBottom,groundHorizon;}
[Serializable] public class ActorPose {public string id,rig,binding,clip;public int lod;public bool inFrustum;public float[] world,skeletonWorld,bones;}
[Serializable] public class Part {public string path,indexPath;public float[] local;public bool visible;}
[Serializable] public class VehiclePose {public string id;public float[] world;public Part[] parts;}
[Serializable] public class CellPose {public string id,binding; public int level; public bool visible,farVisible;public float[] world;public Part[] shells,farParts;}
[Serializable] public class LampPose {public float[] world,color; public float energy,range,attenuation;public bool shadows; public string type;}
[Serializable] public class Frame {public float[] cafeWorld,horizonWorld;public LampPose[] lights;public int tick,visibleNPC; public double t;public string phase,segment;public bool cafeVisible;public CameraPose camera;public SunPose sun;public EnvPose environment;public ActorPose[] actors;public VehiclePose[] vehicles;public CellPose[] cells;}
[Serializable] public class Trace {public Header header; public Rig[] rigs; public Frame[] frames;}
[Serializable] public class PartBinding {public string indexPath,nodePath;}
[Serializable] public class ObjectBinding {
    public string id,role,path,sha256,sidecar,sidecarSha256,cellId,rig,skeletonPath;
    public SourceGroupBinding[] instanceGroups;public SourceNodeBinding[] rendererSettings;public string[] initiallyHidden;
    public string[] bonePaths; public float[] placement; public PartBinding[] parts;
}
[Serializable] public class Dependency {public string path,sha256;}
[Serializable] public class Bindings {
    public string schema,sourceCommit,handedness,scope,tracePath,traceSha256,mappingReview,mappingReviewSha256,skyPath,volumePath,headerPath,rigsPath,headerSha256,rigsSha256;
    public ObjectBinding[] objects; public Dependency[] dependencies;
}
public static class Contract {
    public const string Control="3b5d9c4846e669707ceda636c38cb2a28fdb6f9e", Package="org.citychronicle.firstday.unity050lab";
    public static void Require(bool ok,string error){if(!ok)throw new InvalidOperationException(error);}
    public static Color Color4(float[] c){Require(c!=null && c.Length>=3,"missing color");return new Color(c[0],c[1],c[2],c.Length>3?c[3]:1);}
    // Already Unity-space, row-major storage. Do not negate an axis a second time.
    static Matrix4x4 Mat(float[] a,int i){
        Require(a!=null && i+16<=a.Length,"transform length");var m=new Matrix4x4();
        for(int r=0;r<4;r++)for(int c=0;c<4;c++)m[r,c]=a[i+r*4+c]; return m;
    }
    public static void Set(Transform dst,float[] a,bool world=false,int offset=0) {
        var m=Mat(a,offset); if(world && dst.parent!=null)m=dst.parent.worldToLocalMatrix*m;
        Decompose(m).Apply(dst);
    }
    internal struct LocalPose {
        public Vector3 position,scale;
        public Quaternion rotation;
        public void Apply(Transform dst){
            dst.SetLocalPositionAndRotation(position,rotation);
            dst.localScale=scale;
        }
    }
    internal static LocalPose Bone(float[] data,int offset)=>Decompose(Mat(data,offset));
    static LocalPose Decompose(Matrix4x4 m){
        Vector3 x=m.GetColumn(0),y=m.GetColumn(1),z=m.GetColumn(2),p=m.GetColumn(3);
        var scale=new Vector3(x.magnitude,y.magnitude,z.magnitude);
        Require(scale.x>0 && scale.y>0 && scale.z>0,"singular trace transform");if(Vector3.Dot(Vector3.Cross(x,y),z)<0)scale.x=-scale.x;
        return new LocalPose{position=p,rotation=Quaternion.LookRotation(z/scale.z,y/scale.y),scale=scale};
    }
}
}
