using System;
using System.Collections.Generic;
using UnityEngine;
using UnityEngine.Rendering;

namespace EverLife.Foundation
{
    // Original, deterministic outdoor benchmark. The technical scene remains unchanged.
    public sealed partial class TechnicalLab
    {
        [SerializeField] private bool residentialBenchmark;
        private const string ResidentialWorkload = "residential-v12-toddler";
        private readonly List<Mesh> lotMeshes = new List<Mesh>();
        private Texture2D lotGrain;
        private int lotTriangles, lotBatches;
        private string Workload => residentialBenchmark ? ResidentialWorkload : "technical-v1";

        private void SetLotCamera(Vector2 center, float yaw, float size)
        {
            if (lotCamera == null) return;
            Vector3 target = new Vector3(center.x, .6f, center.y);
            float a = yaw * Mathf.Deg2Rad;
            lotCamera.transform.position = target + new Vector3(23f * Mathf.Sin(a), 19f, -23f * Mathf.Cos(a));
            lotCamera.transform.LookAt(target);
            lotCamera.orthographicSize = size;
        }

        private void RotateLot() { lotView.Rotate(45f); ApplyLotView(); }
        private void ResetLot() { lotView.Reset(inside); ApplyLotView(); BlockGesture(); }

        private void AnimateWorkload(double seconds)
        {
            if (residentialBenchmark)
                SetLotCamera(new Vector2(1.55f, 1.05f), 27f + (float)(seconds % 90d) * 4f, 5.2f);
            else
            {
                float a = (float)(seconds * 0.9d);
                marker.localPosition = new Vector3(Mathf.Cos(a) * 2.8f, 0.4f, Mathf.Sin(a) * 2.8f);
            }
        }

        private void CreateResidentialWorld(Camera camera)
        {
            lotCamera = camera;
            camera.orthographic = true;
            camera.nearClipPlane = 0.1f;
            camera.farClipPlane = 100f;
            camera.clearFlags = CameraClearFlags.SolidColor;
            camera.backgroundColor = new Color(0.69f, 0.79f, 0.83f);
            camera.allowDynamicResolution = false;
            ResetLot();
            var lightObject = GameObject.Find("Directional Light");
            if (lightObject != null && lightObject.TryGetComponent<Light>(out var sun))
            {
                sun.transform.rotation = Quaternion.Euler(47f, -35f, 0f);
                sun.color = new Color(1f, 0.94f, 0.84f);
                sun.intensity = 1.25f;
                sun.shadows = LightShadows.Soft;
            }
            RenderSettings.ambientMode = AmbientMode.Trilight;
            RenderSettings.ambientSkyColor = new Color(0.48f, 0.54f, 0.61f);
            RenderSettings.ambientEquatorColor = new Color(0.36f, 0.40f, 0.42f);
            RenderSettings.ambientGroundColor = new Color(0.27f, 0.29f, 0.23f);

            var root = new GameObject("Residential Lot").transform;
            root.SetParent(transform, false);
            var rng = new System.Random(31003);
            // Tileable procedural surface grain, no imported or licensed textures.
            lotGrain = new Texture2D(64, 64, TextureFormat.RGBA32, true);
            lotGrain.name = "Original surface grain";
            var pixels = new Color32[64 * 64];
            for (int i = 0; i < pixels.Length; i++)
            {
                byte c = (byte)rng.Next(216, 256);
                pixels[i] = new Color32(c, c, c, 255);
            }
            lotGrain.SetPixels32(pixels);
            lotGrain.wrapMode = TextureWrapMode.Repeat;
            lotGrain.filterMode = FilterMode.Trilinear;
            lotGrain.Apply(true, true);

            var groups = new Dictionary<string, LotBatch>();
            LotBatch Group(string name, Color color, float smooth = .15f, bool grain = true, bool shadows = true)
            {
                Material m = ColoredMaterial(baseMaterial, color);
                m.name = name;
                m.SetFloat("_Smoothness", smooth);
                if (grain) m.SetTexture("_BaseMap", lotGrain);
                var b = new LotBatch(m, shadows);
                groups.Add(name, b);
                return b;
            }
            var grass = Group("Lawn", new Color(.37f,.54f,.29f), shadows:false);
            var grassDark = Group("Garden beds", new Color(.30f,.39f,.20f), shadows:false);
            var asphalt = Group("Asphalt", new Color(.27f,.30f,.31f), shadows:false);
            var concrete = Group("Concrete", new Color(.69f,.67f,.60f), shadows:false);
            var cream = Group("Warm plaster", new Color(.88f,.84f,.75f));
            var trim = Group("White trim", new Color(.93f,.91f,.85f));
            var roof = Group("Standing seam roof", new Color(.23f,.27f,.28f), .27f);
            var roofEdge = Group("Roof seams", new Color(.33f,.36f,.36f));
            var wood = Group("Cedar", new Color(.57f,.36f,.20f));
            var woodLight = Group("Cedar highlights", new Color(.70f,.47f,.28f));
            var dark = Group("Charcoal hardware", new Color(.18f,.22f,.23f), .4f);
            var glass = Group("Glazing (opaque preview)", new Color(.27f,.44f,.53f), .78f, false);
            var glassLight = Group("Glazing highlights", new Color(.50f,.65f,.70f), .65f, false);
            var leaf = Group("Tree canopy", new Color(.23f,.43f,.24f));
            var leafLight = Group("Sunlit leaves", new Color(.43f,.58f,.26f));
            var flowers = Group("Flower accents", new Color(.78f,.37f,.28f), .13f, false);
            var soil = Group("Mulch", new Color(.29f,.22f,.16f), shadows:false);
            Vector3 P(float x,float y,float z) => new Vector3(x,y,z);
            bool outdoorObstacles = false;
            void B(LotBatch b,float x,float y,float z,float w,float h,float d)
            {
                b.Box(P(x,y,z),P(w,h,d),Quaternion.identity);
                if(outdoorObstacles && y+h*.5f > .55f && y-h*.5f < 1.65f) BlockFootprint(x,z,w,d);
            }

            // Raised plot, pavement, front drive and sidewalk. Original dimensions in metres.
            B(grass,0,-.18f,0,24,.36f,20);
            B(asphalt,0,-.15f,-12.1f,24,.26f,4.2f);
            B(concrete,0,.03f,-9.6f,24,.12f,1.15f);
            B(concrete,-4.7f,.055f,-5.65f,4.1f,.12f,7.1f);
            B(concrete,1.6f,.06f,-6.5f,1.45f,.13f,4.8f);
            for (int i=0;i<6;i++) B(trim,-10f+i*4,.005f,-12.1f,1.6f,.025f,.09f);

            EmitLotBatches(root, groups);
            exterior = new GameObject("Exterior Shell");
            exterior.transform.SetParent(root, false);
            // Main house and attached lower garage, plaster with cedar facade.
            B(concrete,1.55f,.15f,1.05f,7.85f,.3f,8.0f);
            B(cream,1.55f,1.85f,1.05f,7.4f,3.15f,7.55f);
            B(cream,-4.25f,1.48f,1.15f,4.2f,2.95f,6.1f);
            B(roof,-4.25f,3.04f,1.15f,4.55f,.22f,6.5f);
            B(trim,-4.25f,2.83f,1.15f,4.4f,.12f,6.35f);
            // Gable walls and two sloped roof plates.
            const float cx=1.55f, cy=3.425f, half=3.95f, rise=1.65f, zc=1.05f, depth=8.15f;
            cream.Triangle(P(cx-half+.25f,cy,zc-3.775f),P(cx+half-.25f,cy,zc-3.775f),P(cx,cy+rise,zc-3.775f),Vector3.back);
            cream.Triangle(P(cx-half+.25f,cy,zc+3.775f),P(cx+half-.25f,cy,zc+3.775f),P(cx,cy+rise,zc+3.775f),Vector3.forward);
            float slope=Mathf.Atan2(rise,half)*Mathf.Rad2Deg;
            float slant=Mathf.Sqrt(half*half+rise*rise);
            foreach (int side in new[]{-1,1})
            {
                var rot = Quaternion.Euler(0,0,-side*slope);
                Vector3 center=P(cx+side*half*.5f,cy+rise*.5f+.09f,zc);
                roof.Box(center,P(slant+.1f,.17f,depth),rot);
                for(int n=0;n<11;n++)
                {
                    float t=(n+.5f)*slant/11f-slant*.5f;
                    roofEdge.Box(center+rot*P(t,.11f,0),P(.034f,.04f,depth),rot);
                }
            }
            B(roofEdge,cx,cy+rise+.11f,zc,.19f,.17f,depth);
            B(trim,cx-half,cy-.025f,zc,.13f,.19f,depth);
            B(trim,cx+half,cy-.025f,zc,.13f,.19f,depth);
            B(cream,3.95f,4.2f,2.75f,.63f,1.18f,.75f);
            B(roof,3.95f,4.83f,2.75f,.78f,.13f,.89f);

            // Recess illusion: dark inset, glass panes, relief frames, projecting sill.
            void Window(float x,float y,float z,float w,float h,float yaw)
            {
                var q=Quaternion.Euler(0,yaw,0);
                Vector3 center=P(x,y,z);
                void Part(LotBatch m,float dx,float dy,float dz,float sx,float sy,float sz)
                    => m.Box(center+q*P(dx,dy,dz),P(sx,sy,sz),q);
                Part(dark,0,0,-.015f,w+.12f,h+.12f,.09f);
                Part(glass,0,0,-.075f,w,h,.025f);
                Part(glassLight,-w*.22f,h*.18f,-.092f,w*.36f,h*.40f,.012f);
                for(int side=-1;side<=1;side+=2)
                {
                    Part(trim,side*w*.5f,0,-.12f,.07f,h+.12f,.13f);
                    Part(trim,0,side*h*.5f,-.12f,w+.12f,.07f,.13f);
                }
                Part(trim,0,0,-.12f,.055f,h,.10f);
                Part(trim,0,-h*.5f-.06f,-.19f,w+.26f,.09f,.30f);
            }
            float front=-2.73f, rear=4.83f;
            Window(3.83f,1.86f,front,2.0f,1.55f,0);
            Window(-.65f,1.88f,front,1.12f,1.5f,0);
            Window(1.7f,3.98f,front,.85f,.64f,0);
            Window(5.26f,1.88f,.1f,1.65f,1.4f,-90);
            Window(5.26f,1.88f,2.65f,1.65f,1.4f,-90);
            Window(3.6f,1.78f,rear,2.35f,1.65f,180);
            Window(-.35f,1.78f,rear,1.62f,1.5f,180);
            Window(-6.36f,1.76f,1.8f,1.25f,.9f,90);

            // Feature cedar entry panel, door, porch, columns and steps.
            B(wood,1.1f,1.72f,front-.05f,1.8f,2.75f,.12f);
            for(int i=0;i<12;i++) B(woodLight,.25f+i*.155f,1.72f,front-.123f,.045f,2.69f,.03f);
            B(dark,1.1f,1.38f,front-.17f,1.11f,2.21f,.09f);
            B(wood,1.1f,1.39f,front-.23f,.98f,2.09f,.05f);
            B(glass,1.1f,1.95f,front-.265f,.65f,.69f,.02f);
            B(trim,1.49f,1.26f,front-.29f,.05f,.24f,.06f);
            B(concrete,1.1f,.22f,-3.65f,2.85f,.40f,1.9f);
            B(concrete,1.1f,.11f,-4.65f,2.6f,.19f,.55f);
            B(roof,1.1f,2.98f,-3.72f,3.02f,.16f,1.95f);
            B(wood,-.20f,1.67f,-4.5f,.14f,2.63f,.14f);
            B(wood,2.42f,1.67f,-4.5f,.14f,2.63f,.14f);

            // Garage door: horizontal panels with top glazing.
            B(dark,-4.25f,1.30f,-1.92f,3.55f,2.34f,.09f);
            B(trim,-4.25f,1.30f,-1.99f,3.36f,2.19f,.05f);
            for(int i=0;i<6;i++) B(roofEdge,-4.25f,.38f+i*.34f,-2.03f,3.33f,.035f,.023f);
            for(int i=0;i<4;i++) B(glass,-5.46f+i*.80f,2.13f,-2.045f,.62f,.34f,.03f);

            EmitLotBatches(exterior.transform, groups);
            BlockFootprint(-4.25f,1.15f,4.2f,6.1f); // garage has no walkable interior yet
            BlockFootprint(-.20f,-4.5f,.14f,.14f);
            BlockFootprint(2.42f,-4.5f,.14f,.14f);
            outdoorObstacles = true;
            // Rear terrace and small outdoor dining area.
            B(wood,1.55f,.19f,6.15f,6.8f,.34f,2.85f);
            for(int i=0;i<23;i++) B(woodLight,-1.7f+i*.29f,.37f,6.15f,.022f,.016f,2.75f);
            B(wood,1.8f,1.03f,6.1f,1.68f,.12f,.83f);
            for(int i=0;i<4;i++) B(dark,1.8f+(i%2==0?-.63f:.63f),.67f,6.1f+(i<2?-.28f:.28f),.085f,.62f,.085f);
            for(int side=-1;side<=1;side+=2)
            {
                B(wood,1.8f,.67f,6.1f+side*.83f,.65f,.11f,.58f);
                B(wood,1.8f,.99f,6.1f+side*1.08f,.65f,.65f,.08f);
                for(int i=0;i<4;i++) B(dark,1.8f+(i%2==0?-.23f:.23f),.49f,6.1f+side*.83f+(i<2?-.2f:.2f),.065f,.35f,.065f);
            }

            // Garden boundaries and landscaping.
            for(int side=-1;side<=1;side+=2)
            {
                float x=side*10.6f;
                for(int j=0;j<12;j++) B(wood,x,.60f,-5.8f+j*1.22f,.14f,1.2f,.14f);
                for(int j=0;j<2;j++) B(woodLight,x,.36f+j*.52f,.9f,.09f,.12f,13.4f);
            }
            for(int j=0;j<17;j++) B(wood,-10.6f+j*1.325f,.60f,8.15f,.15f,1.2f,.15f);
            for(int j=0;j<2;j++) B(woodLight,0,.36f+j*.52f,8.15f,21.2f,.12f,.09f);
            B(soil,6.65f,.045f,-3.5f,2.0f,.10f,6.3f);
            B(soil,-8.5f,.045f,4.1f,2.5f,.10f,4.6f);
            B(grassDark,7.7f,.04f,5.8f,4.6f,.08f,2.2f);

            void Tree(float x,float z,float height)
            {
                B(wood,x,height*.30f,z,.25f,height*.6f,.26f);
                for(int j=0;j<6;j++)
                {
                    float a=j*Mathf.PI/3f;
                    float r=height*.19f;
                    leaf.Ellipsoid(P(x+Mathf.Cos(a)*r,height*.70f+(j%2)*.22f,z+Mathf.Sin(a)*r),
                        P(height*.30f,height*.37f,height*.29f));
                }
                leafLight.Ellipsoid(P(x,height*.96f,z),P(height*.32f,height*.36f,height*.32f));
            }
            Tree(-8.4f,-4.1f,3.5f); Tree(8.7f,1.4f,4.15f); Tree(-8.6f,6.15f,4.2f); Tree(8.5f,6.3f,3.65f);
            for(int i=0;i<15;i++)
            {
                float x=6.45f+(float)rng.NextDouble()*.45f;
                float z=-6f+i*.35f;
                (i%2==0?leaf:leafLight).Ellipsoid(P(x,.37f,z),P(.42f,.42f,.40f));
                BlockFootprint(x,z,.84f,.8f);
                if(i%3==0) flowers.Ellipsoid(P(x,.67f,z),P(.15f,.14f,.15f));
            }
            for(int i=0;i<8;i++)
            {
                leafLight.Ellipsoid(P(-9.1f+i*.25f,.46f,3.65f+(i%2)*.55f),P(.45f,.48f,.45f));
                BlockFootprint(-9.1f+i*.25f,3.65f+(i%2)*.55f,.9f,.9f);
            }

            EmitLotBatches(root, groups);
            CreateInterior(root);
            CreateResident(root);
            Debug.Log($"EVERLIFE_RESIDENTIAL_READY triangles={lotTriangles} materialBatches={lotBatches}");
        }

        private void EmitLotBatches(Transform root, Dictionary<string, LotBatch> groups)
        {
            foreach(var pair in groups)
            {
                if (pair.Value.TriangleCount == 0) continue;
                Mesh mesh=pair.Value.Build(pair.Key);
                lotMeshes.Add(mesh);
                var batch = new GameObject(pair.Key,typeof(MeshFilter),typeof(MeshRenderer));
                batch.transform.SetParent(root,false);
                batch.GetComponent<MeshFilter>().sharedMesh=mesh;
                var renderer=batch.GetComponent<MeshRenderer>();
                renderer.sharedMaterial=pair.Value.Material;
                renderer.shadowCastingMode=pair.Value.Shadows?ShadowCastingMode.On:ShadowCastingMode.Off;
                renderer.receiveShadows=true;
                lotTriangles += pair.Value.TriangleCount;
                lotBatches++;
                pair.Value.Clear();
            }
        }

        // Mesh batches use separate vertices per face for flat architectural/foliage normals.
        private sealed class LotBatch
        {
            public readonly Material Material;
            public readonly bool Shadows;
            private readonly List<Vector3> v=new List<Vector3>(), n=new List<Vector3>();
            private readonly List<Vector2> uv=new List<Vector2>();
            private readonly List<int> ix=new List<int>();
            public int TriangleCount => ix.Count/3;
            public LotBatch(Material material,bool shadows) { Material=material; Shadows=shadows; }

            private void Face(Vector3 a,Vector3 b,Vector3 c,Vector3 d,Vector3 normal,bool quad)
            {
                if(Vector3.Dot(Vector3.Cross(b-a,c-a),normal)<0) { var tmp=b; if(quad) { b=d; d=tmp; } else { b=c; c=tmp; } }
                int t=v.Count;
                Vector3 ab=b-a, ad=(quad?d:c)-a;
                float w=ab.magnitude, h=ad.magnitude;
                v.Add(a);v.Add(b);v.Add(c);
                n.Add(normal);n.Add(normal);n.Add(normal);
                uv.Add(Vector2.zero);uv.Add(new Vector2(w,0));uv.Add(new Vector2(quad?w:0,h));
                ix.Add(t);ix.Add(t+1);ix.Add(t+2);
                if(quad)
                {v.Add(d);n.Add(normal);uv.Add(new Vector2(0,h));ix.Add(t);ix.Add(t+2);ix.Add(t+3);}
            }

            public void Triangle(Vector3 a,Vector3 b,Vector3 c,Vector3 outward)
            {
                Vector3 normal=Vector3.Cross(b-a,c-a).normalized;
                if(Vector3.Dot(normal,outward)<0) normal=-normal;
                Face(a,b,c,Vector3.zero,normal,false);
            }

            public void Box(Vector3 center,Vector3 size,Quaternion q)
            {
                Vector3 h=size*.5f;
                Vector3 P(float x,float y,float z)=>center+q*new Vector3(x*h.x,y*h.y,z*h.z);
                void Q(Vector3 a,Vector3 b,Vector3 c,Vector3 d,Vector3 normal)=>Face(a,b,c,d,q*normal,true);
                Q(P(-1,-1,-1),P(-1,1,-1),P(1,1,-1),P(1,-1,-1),Vector3.back);
                Q(P(1,-1,1),P(1,1,1),P(-1,1,1),P(-1,-1,1),Vector3.forward);
                Q(P(-1,-1,1),P(-1,1,1),P(-1,1,-1),P(-1,-1,-1),Vector3.left);
                Q(P(1,-1,-1),P(1,1,-1),P(1,1,1),P(1,-1,1),Vector3.right);
                Q(P(-1,1,-1),P(-1,1,1),P(1,1,1),P(1,1,-1),Vector3.up);
                Q(P(-1,-1,1),P(-1,-1,-1),P(1,-1,-1),P(1,-1,1),Vector3.down);
            }

            public void Ellipsoid(Vector3 center,Vector3 r)
            {
                const int sectors=9, rings=5;
                Vector3 Point(int i,int j)
                {
                    float a=2*Mathf.PI*(j%sectors)/sectors, p=Mathf.PI*i/rings;
                    return center+Vector3.Scale(r,new Vector3(Mathf.Sin(p)*Mathf.Cos(a),Mathf.Cos(p),Mathf.Sin(p)*Mathf.Sin(a)));
                }
                void T(Vector3 a,Vector3 b,Vector3 c)=>Triangle(a,b,c,(a+b+c)/3f-center);
                for(int i=0;i<rings;i++) for(int j=0;j<sectors;j++)
                {
                    Vector3 a=Point(i,j),b=Point(i,j+1),c=Point(i+1,j+1),d=Point(i+1,j);
                    if(i>0) T(a,b,c);
                    if(i<rings-1) T(a,c,d);
                }
            }

            public void Clear() { v.Clear(); n.Clear(); uv.Clear(); ix.Clear(); }

            public int VertexCount => v.Count;
            public void TintFrom(int first,int paletteIndex)
            {
                Vector2 sample=new Vector2((paletteIndex+.5f)/8f,.5f);
                for(int i=first;i<uv.Count;i++) uv[i]=sample;
            }

            public Mesh Build(string name,bool keepReadable=false)
            {
                var mesh=new Mesh {name="Lot "+name, indexFormat=v.Count>65535?IndexFormat.UInt32:IndexFormat.UInt16};
                mesh.SetVertices(v);mesh.SetNormals(n);mesh.SetUVs(0,uv);mesh.SetTriangles(ix,0);mesh.RecalculateBounds();
                if (!keepReadable) mesh.UploadMeshData(true);
                return mesh;
            }
        }
    }
}
