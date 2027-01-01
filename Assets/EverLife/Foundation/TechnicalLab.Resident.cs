using System;
using System.Collections.Generic;
using UnityEngine;

namespace EverLife.Foundation
{
    public sealed partial class TechnicalLab
    {
        private readonly List<Rect> obstacles = new List<Rect>();
        private sealed class Actor
        {
            public Transform resident, hips, leftLeg, rightLeg, leftArm, rightArm, selectionMarker;
            public Vector2 residentPosition;
            public List<Vector2> residentRoute=new List<Vector2>(64);
            public int routeIndex, arrivals;
            public float stride, distance;
            public bool jobWalking;
            public double jobStartNeed;
            public bool Moving => routeIndex<residentRoute.Count;
            public Actor ForTrial(Vector2 spawn) => new Actor {
                resident=resident, hips=hips, leftLeg=leftLeg, rightLeg=rightLeg, leftArm=leftArm,
                rightArm=rightArm, selectionMarker=selectionMarker, residentPosition=spawn };
            public void Stop() { jobWalking=false; residentRoute.Clear(); routeIndex=0; }
        }
        private Actor[] actors={new Actor(),new Actor()};
        private Actor[] savedActors;
        private Actor active => actors[home.Selected];
        private readonly List<Vector2> routeScratch = new List<Vector2>(64);
        private LotNavigation navigation;
        private bool residentSelected, savedResidentSelected, savedInside, measuringResident;
        private float residentDistance => actors[0].distance;
        private int residentArrivals => actors[0].arrivals;
        private readonly LotTap residentTap = new LotTap();
        private static readonly Vector2 Spawn = new Vector2(1f, -5.5f);
        private void BlockFootprint(float x,float z,float w,float d)
            => obstacles.Add(LotNavigation.Footprint(x,z,w,d));

        private void CreateResident(Transform parent)
        {
            navigation = new LotNavigation(obstacles);
            for (int i=0;i<actors.Length;i++)
                BuildActor(parent,actors[i],i);
            SetResidentSelected(true);
        }

        private void BuildActor(Transform parent,Actor a,int index)
        {
            a.residentPosition=index==0 ? Spawn : Household.SecondSpawn;
            if (!navigation.IsWalkable(a.residentPosition)) throw new InvalidOperationException("Resident spawn blocked");
            a.resident = new GameObject(index==0 ? "Resident" : "Resident 2").transform;
            a.resident.SetParent(parent,false);
            bool alice=home.Tree[index].female;
            var jacket = ColoredMaterial(baseMaterial,index==0 ? new Color(.12f,.46f,.49f) : new Color(.80f,.32f,.16f));
            var trousers = ColoredMaterial(baseMaterial,new Color(.24f,.27f,.32f));
            var skin = ColoredMaterial(baseMaterial,new Color(.74f,.49f,.33f));
            var hair = ColoredMaterial(baseMaterial,alice ? new Color(.28f,.135f,.075f) : new Color(.51f,.31f,.16f));
            var shoes = ColoredMaterial(baseMaterial,new Color(.13f,.16f,.18f));
            var accent = ColoredMaterial(baseMaterial,new Color(.10f,.83f,.58f));

            Transform Node(string name, Transform p, Vector3 v)
            {
                var t = new GameObject(name).transform; t.SetParent(p,false); t.localPosition=v; return t;
            }
            void Attach(string name, Transform parentPart, LotBatch batch)
            {
                var mesh=batch.Build(name); lotMeshes.Add(mesh);
                var obj=new GameObject(name,typeof(MeshFilter),typeof(MeshRenderer));
                obj.transform.SetParent(parentPart,false);
                obj.GetComponent<MeshFilter>().sharedMesh=mesh;
                obj.GetComponent<MeshRenderer>().sharedMaterial=batch.Material;
                lotTriangles+=batch.TriangleCount; lotBatches++;
            }
            void Shape(string name, Transform parentPart, Material material, Vector3 center, Vector3 radius)
            {
                var batch = new LotBatch(material,true);
                batch.Ellipsoid(center,radius);
                Attach(name,parentPart,batch);
            }
            a.hips=Node("Body",a.resident,Vector3.zero);
            Shape("Jacket",a.hips,jacket,new Vector3(0,1.12f,0),
                alice ? new Vector3(.204f,.31f,.144f) : new Vector3(.23f,.31f,.15f));
            Shape("Waist",a.hips,trousers,new Vector3(0,.85f,0),new Vector3(.18f,.15f,.13f));
            Shape("Neck",a.hips,skin,new Vector3(0,1.44f,0),new Vector3(.07f,.09f,.07f));
            Shape("Head",a.hips,skin,new Vector3(0,1.58f,0),new Vector3(.125f,.16f,.12f));
            if (alice)
            {
                // A swept fringe, side locks and high bun share one mesh and material.
                var style=new LotBatch(hair,true);
                style.Ellipsoid(new Vector3(0,1.678f,-.015f),new Vector3(.14f,.095f,.139f));
                style.Ellipsoid(new Vector3(0,1.58f,-.079f),new Vector3(.143f,.147f,.088f));
                style.Ellipsoid(new Vector3(-.052f,1.665f,.081f),new Vector3(.082f,.05f,.046f));
                for (int side=-1;side<=1;side+=2)
                    style.Ellipsoid(new Vector3(side*.115f,1.57f,.018f),new Vector3(.031f,.112f,.054f));
                style.Ellipsoid(new Vector3(0,1.758f,-.113f),new Vector3(.098f,.094f,.095f));
                Attach("Chestnut bun",a.hips,style);
            }
            else Shape("Hair",a.hips,hair,new Vector3(0,1.68f,-.025f),new Vector3(.13f,.085f,.12f));
            Shape("Nose",a.hips,skin,new Vector3(0,1.57f,.116f),new Vector3(.035f,.04f,.035f));
            for (int side=-1;side<=1;side+=2)
            {
                Transform leg=Node(side<0?"Left leg":"Right leg",a.hips,new Vector3(side*.10f,.83f,0));
                Shape("Trouser",leg,trousers,new Vector3(0,-.35f,0),new Vector3(.09f,.36f,.095f));
                Shape("Shoe",leg,shoes,new Vector3(0,-.74f,.05f),new Vector3(.10f,.08f,.145f));
                Transform arm=Node(side<0?"Left arm":"Right arm",a.hips,new Vector3(side*(alice ? .205f : .23f),1.31f,0));
                Shape("Sleeve",arm,jacket,new Vector3(side*.025f,-.19f,0),new Vector3(.075f,.22f,.075f));
                Shape("Hand",arm,skin,new Vector3(side*.045f,-.42f,0),new Vector3(.065f,.10f,.065f));
                if(side<0) { a.leftLeg=leg; a.leftArm=arm; } else { a.rightLeg=leg; a.rightArm=arm; }
            }
            a.selectionMarker=Node("Active resident marker",a.resident,new Vector3(0,1.99f,0));
            Shape("Selection marker",a.selectionMarker,accent,Vector3.zero,new Vector3(.12f,.19f,.12f));
            PositionResident(a);
        }

        private void SetResidentSelected(bool enabled)
        {
            residentSelected=enabled;
            for (int i=0;i<actors.Length;i++)
                actors[i].selectionMarker.gameObject.SetActive(enabled && home.Selected==i);
        }

        private void SelectMember(int index)
        {
            if (home.Select(index))
            {
                if (measuringResident) memberSwitches++;
                else lifeDirty=true;
            }
            SetResidentSelected(true);
        }

        private void SwitchResident(int index)
        {
            if (measuringResident || (uint)index>=actors.Length) return;
            SelectMember(index);
            if (!inside && InHouse(active.residentPosition)) SetInterior(true);
            SetStatus(Names[index]+" · Выбери действие или место на участке.");
            RefreshLifeHud();
        }

        private static bool InHouse(Vector2 p) => p.x > -2.15f && p.x < 5.25f && p.y > -2.73f && p.y < 4.83f;

        // Height of the existing flat ground and raised platforms. No terrain physics yet.
        private static float GroundHeight(Vector2 p)
        {
            if(InHouse(p)) return .40f;
            if(Mathf.Abs(p.x-1.1f)<1.43f && p.y>=-4.60f && p.y<=-2.70f) return .42f;
            if(Mathf.Abs(p.x-1.1f)<1.30f && p.y>=-4.93f && p.y<=-4.60f) return .205f;
            if(Mathf.Abs(p.x-1.55f)<3.4f && p.y>=4.83f && p.y<=7.57f) return .36f;
            if(Mathf.Abs(p.x+4.7f)<2.05f && p.y>=-9.2f && p.y<=-2.1f) return .115f;
            if(Mathf.Abs(p.x-1.6f)<.725f && p.y>=-8.9f && p.y<=-4.1f) return .125f;
            return 0f;
        }

        private static void PositionResident(Actor a)
        {
            var p=a.residentPosition;
            a.resident.position=new Vector3(p.x,GroundHeight(p),p.y);
        }

        private bool MoveResidentTo(Vector2 target) => Route(active,target);
        private bool Route(Actor a,Vector2 target)
        {
            if(navigation==null || !navigation.TryRoute(a.residentPosition,target,routeScratch)) return false;
            a.residentRoute.Clear(); a.residentRoute.AddRange(routeScratch); a.routeIndex=0;
            return true;
        }

        private void TapLot(Vector2 screen)
        {
            if(lotCamera==null || measuringResident) return;
            Ray ray=lotCamera.ScreenPointToRay(screen);
            int best=-1;
            float radius=Mathf.Pow(Screen.height*.047f,2);
            for (int i=0;i<actors.Length;i++)
            {
                var a=actors[i];
                if (!inside && InHouse(a.residentPosition)) continue;
                Vector3 p=lotCamera.WorldToScreenPoint(a.resident.position+Vector3.up*.92f);
                float d=(screen-(Vector2)p).sqrMagnitude;
                if (p.z>0 && d<radius) { best=i; radius=d; }
            }
            if (best>=0) { SwitchResident(best); return; }
            if (TryFurniture(ray)) return;
            if(!residentSelected) return;

            var ground=new Plane(Vector3.up,Vector3.zero);
            if(!ground.Raycast(ray,out float distance)) return;
            Vector3 hit=ray.GetPoint(distance);
            Vector2 target=new Vector2(hit.x,hit.z);
            // Correct projection when the point lies on a raised floor/platform.
            float height=GroundHeight(target);
            if(height>0 && new Plane(Vector3.up,Vector3.up*height).Raycast(ray,out distance))
            { hit=ray.GetPoint(distance); target=new Vector2(hit.x,hit.z); }
            if(!inside && InHouse(target)) { SetStatus("Открой интерьер, чтобы указать место в доме."); return; }
            if(PlayerWalk(target)) SetStatus("Персонаж идёт к выбранному месту.");
        }

        private void PrepareResidentBenchmark()
        {
            savedActors=actors; savedResidentSelected=residentSelected; savedInside=inside;
            measuringResident=true;
            actors=new[]{actors[0].ForTrial(Spawn),actors[1].ForTrial(Household.SecondSpawn)};
            BeginLifeTrial();
        }

        private void EndResidentBenchmark()
        {
            if(!measuringResident) return;
            FinishLifeTrial();
            actors=savedActors; savedActors=null;
            measuringResident=false;
            SetResidentSelected(savedResidentSelected);
            SetInterior(savedInside);
            for(int i=0;i<actors.Length;i++)
            {
                ClearPose(actors[i]);
                if (home[i].Using) PoseFor(actors[i],LifeSession.NeedFor(home[i].Job(0)));
            }
            RefreshLifeHud();
        }

        private void TickResident(Actor a,LifeSession person,float dt)
        {
            if(a.resident==null) return;
            dt=Mathf.Clamp(dt,0f,.10f);
            bool moving=a.routeIndex<a.residentRoute.Count;
            if(moving)
            {
                Vector2 target=a.residentRoute[a.routeIndex];
                Vector2 before=a.residentPosition;
                a.residentPosition=Vector2.MoveTowards(before,target,1.7f*person.WalkFactor*dt);
                Vector2 moved=a.residentPosition-before;
                if(moved.sqrMagnitude>.00000001f)
                {
                    a.resident.rotation=Quaternion.RotateTowards(a.resident.rotation,
                        Quaternion.LookRotation(new Vector3(moved.x,0,moved.y)),dt*540f);
                    if(measuringResident) a.distance+=moved.magnitude;
                }
                if((a.residentPosition-target).sqrMagnitude<.00000001f)
                {
                    a.routeIndex++;
                    if(a.routeIndex>=a.residentRoute.Count && measuringResident) a.arrivals++;
                }
                PositionResident(a);
            }
            a.stride+=dt*(moving?9f*person.WalkFactor:2f);
            if(!person.Using)
            {
                float lean=person.Mood==Emotion.Tired ? 9f :
                    person.Mood==Emotion.Sad || person.Mood==Emotion.Embarrassed ? 5f : 0f;
                a.hips.localRotation=Quaternion.Euler(lean,0f,0f);
                if(person.Napping)
                {
                    a.hips.localPosition=new Vector3(0f,.16f,-.68f);
                    a.hips.localRotation=Quaternion.Euler(85f,0f,0f);
                    a.leftLeg.localRotation=a.rightLeg.localRotation=Quaternion.identity;
                    a.leftArm.localRotation=a.rightArm.localRotation=Quaternion.Euler(12f,0,0);
                    return;
                }
            }
            float swing=moving?Mathf.Sin(a.stride)*27f:0f;
            a.leftLeg.localRotation=Quaternion.Euler(swing,0,0);
            a.rightLeg.localRotation=Quaternion.Euler(-swing,0,0);
            a.leftArm.localRotation=Quaternion.Euler(-swing*.75f,0,0);
            a.rightArm.localRotation=Quaternion.Euler(swing*.75f,0,0);
            a.hips.localPosition=Vector3.up*(moving?Mathf.Abs(Mathf.Sin(a.stride))*.035f:Mathf.Sin(a.stride)*.009f);
        }
    }
}
