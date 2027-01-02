using System.Collections.Generic;
using UnityEngine;

namespace EverLife.Foundation
{
    public sealed partial class TechnicalLab
    {
        private static readonly Vector2 MatPoint=new Vector2(1.5f,-1.25f);
        private static readonly Bounds MatBounds=new Bounds(new Vector3(2.1f,.91f,-1.25f),new Vector3(.76f,1f,1.56f));
        private Transform toddler, playCube;
        private Texture2D playPalette;
        private readonly Transform[] joints=new Transform[5];

        private void CreateToddler(Transform room)
        {
            // The body and all articulated limbs use one material and one mesh.
            playPalette=new Texture2D(8,1,TextureFormat.RGBA32,false);
            playPalette.filterMode=FilterMode.Point;
            playPalette.wrapMode=TextureWrapMode.Clamp;
            playPalette.SetPixels32(new Color32[] {
                new Color32(234,172,124,255), new Color32(92,49,32,255),
                new Color32(247,173,54,255), new Color32(45,109,120,255),
                new Color32(255,244,218,255), new Color32(48,36,39,255),
                new Color32(226,86,67,255), new Color32(130,201,181,255) });
            playPalette.Apply(false,true);
            var cloth=ColoredMaterial(baseMaterial,Color.white);
            cloth.SetTexture("_BaseMap",playPalette);
            toddler=new GameObject("Toddler").transform;
            toddler.SetParent(room,false);
            var body=new LotBatch(cloth,true);
            var weights=new List<BoneWeight>();
            var binds=new Matrix4x4[joints.Length];
            void Joint(int index,string name,Vector3 position)
            {
                var joint=joints[index]=new GameObject(name).transform;
                joint.SetParent(toddler,false);
                joint.localPosition=position;
                binds[index]=joint.worldToLocalMatrix*toddler.localToWorldMatrix;
            }
            void Shape(int joint,int color,Vector3 offset,Vector3 radius)
            {
                int first=body.VertexCount;
                body.Ellipsoid(joints[joint].localPosition+offset,radius);
                body.TintFrom(first,color);
                var w=new BoneWeight { boneIndex0=joint, weight0=1f };
                while (weights.Count<body.VertexCount) weights.Add(w);
            }
            Joint(0,"Torso",Vector3.zero);
            Shape(0,3,Vector3.zero,new Vector3(.113f,.087f,.108f));
            Shape(0,2,new Vector3(0,.141f,0),new Vector3(.13f,.176f,.113f));
            Shape(0,0,new Vector3(0,.407f,0),new Vector3(.156f,.163f,.15f));
            Shape(0,1,new Vector3(0,.49f,-.025f),new Vector3(.165f,.109f,.157f));
            Shape(0,1,new Vector3(.042f,.582f,.006f),new Vector3(.067f,.054f,.062f));
            Shape(0,0,new Vector3(0,.386f,.146f),Vector3.one*.022f);
            Shape(0,4,new Vector3(0,.164f,.105f),Vector3.one*.041f);
            for (int i=0;i<2;i++)
            {
                float side=i==0 ? -1 : 1;
                Shape(0,5,new Vector3(.064f*side,.42f,.135f),Vector3.one*.014f);
                Shape(0,0,new Vector3(.146f*side,.4f,0),new Vector3(.029f,.042f,.035f));
                Joint(i+1,i==0 ? "Left leg" : "Right leg",new Vector3(.064f*side,0,0));
                Shape(i+1,3,new Vector3(0,-.116f,0),new Vector3(.058f,.152f,.066f));
                Shape(i+1,4,new Vector3(0,-.256f,.037f),new Vector3(.062f,.054f,.096f));
                Joint(i+3,i==0 ? "Left arm" : "Right arm",new Vector3(side*.127f,.23f,0));
                Shape(i+3,2,new Vector3(.017f*side,-.077f,0),new Vector3(.049f,.117f,.057f));
                Shape(i+3,0,new Vector3(.025f*side,-.203f,0),Vector3.one*.053f);
            }
            Mesh mesh=body.Build("Toddler",true);
            mesh.bindposes=binds;
            mesh.boneWeights=weights.ToArray();
            lotMeshes.Add(mesh);
            var skin=toddler.gameObject.AddComponent<SkinnedMeshRenderer>();
            skin.sharedMesh=mesh;
            skin.bones=joints;
            skin.rootBone=toddler;
            skin.sharedMaterial=cloth;
            skin.localBounds=new Bounds(new Vector3(0,.14f,0),Vector3.one*1.3f);
            lotTriangles+=body.TriangleCount;
            lotBatches++;
            toddler.gameObject.SetActive(false);

            var cube=new LotBatch(cloth,true);
            cube.Box(Vector3.zero,Vector3.one*.106f,Quaternion.identity);
            cube.TintFrom(0,6);
            EmitLotBatches(room,new Dictionary<string,LotBatch>{{"Coral block",cube}});
            playCube=room.Find("Coral block");
            playCube.localPosition=BlockStart;
        }

        private static readonly Vector3 BlockStart=new Vector3(1.92f,.485f,-1.74f);
        private static readonly Vector3 TowerTop=new Vector3(2.27f,.743f,-1.83f);

        private void PoseToddler(Nursery b)
        {
            if (toddler.gameObject.activeSelf!=b.Toddler) toddler.gameObject.SetActive(b.Toddler);
            Vector3 resting=b.Building==Nursery.Mastery ? TowerTop : BlockStart;
            if (playCube.localPosition!=resting) playCube.localPosition=resting;
            if (!b.Toddler) return;

            bool working=b.Parent>=0 && b.Worked>0;
            bool blocks=working && b.Task==BabyCare.Blocks;
            bool lesson=working && b.Task==BabyCare.Steps;
            bool walk=b.AtMat && (lesson || (b.WalksAlone && b.Parent<0));
            float swing=0, reach=0, bend=0;
            if (!b.AtMat)
            {
                toddler.localPosition=new Vector3(1.56f,1.06f,4.27f);
                toddler.localRotation=Quaternion.AngleAxis(90,Vector3.forward)*Quaternion.AngleAxis(90,Vector3.up);
            }
            else if (walk)
            {
                float t=lesson ? (float)b.Worked : (float)(home[0].Minutes%8);
                float phase=t*Mathf.PI*.5f;
                float stride=Mathf.Sin(phase*4);
                float reachZ=.19f+.068f*b.Walking;
                float z=-1.24f-reachZ*Mathf.Cos(phase);
                toddler.localPosition=new Vector3(2.09f,.74f+.017f*Mathf.Abs(stride),z);
                toddler.localRotation=Quaternion.Euler(0,-90+87*Mathf.Clamp(Mathf.Sin(phase)*3,-1,1),stride*3);
                swing=27*stride;
                reach=b.WalksAlone ? -12 : -60;
                if (measuringResident && lesson && z> -1.11f && toddler.gameObject.activeInHierarchy)
                    trialSteps=true;
            }
            else
            {
                toddler.localPosition=new Vector3(2.1f,.528f,blocks ? -1.35f : -1.18f);
                toddler.localRotation=Quaternion.Euler(0,blocks ? 180 : -90,0);
                bend=-85;
                reach=-55;
                if (blocks)
                {
                    float t=(float)(b.Worked/b.TaskMinutes);
                    float lift=Mathf.Sin(t*Mathf.PI);
                    Vector3 end=b.Building>=Nursery.Mastery-1 ? TowerTop : new Vector3(2.13f,.485f,-1.7f);
                    playCube.localPosition=Vector3.Lerp(BlockStart,end,Mathf.SmoothStep(0,1,t))+Vector3.up*(.27f*lift);
                    reach=-56-50*lift;
                    if (measuringResident && playCube.localPosition.y>.7f && playCube.gameObject.activeInHierarchy)
                        trialBlocks=true;
                }
            }
            joints[1].localRotation=Quaternion.Euler(bend+swing,0,0);
            joints[2].localRotation=Quaternion.Euler(bend-swing,0,0);
            joints[3].localRotation=Quaternion.Euler(reach-swing*.6f,0,0);
            joints[4].localRotation=Quaternion.Euler(reach+swing*.6f,0,0);
        }
    }
}
