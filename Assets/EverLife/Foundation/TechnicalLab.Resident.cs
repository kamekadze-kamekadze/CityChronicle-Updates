using System;
using System.Collections.Generic;
using UnityEngine;

namespace EverLife.Foundation
{
    public sealed partial class TechnicalLab
    {
        private readonly List<Rect> obstacles = new List<Rect>();
        private readonly List<Vector2> residentRoute = new List<Vector2>(64);
        private readonly List<Vector2> routeScratch = new List<Vector2>(64);
        private LotNavigation navigation;
        private Transform resident, hips, leftLeg, rightLeg, leftArm, rightArm, selectionMarker;
        private Vector2 residentPosition, savedResidentPosition;
        private bool residentSelected, savedResidentSelected, savedInside, measuringResident;
        private int routeIndex, residentArrivals;
        private float stride, residentDistance;
        private readonly LotTap residentTap = new LotTap();
        private static readonly Vector2 Spawn = new Vector2(1f, -5.5f);
        private void BlockFootprint(float x,float z,float w,float d)
            => obstacles.Add(LotNavigation.Footprint(x,z,w,d));

        private void CreateResident(Transform parent)
        {
            navigation = new LotNavigation(obstacles);
            if (!navigation.IsWalkable(Spawn)) throw new InvalidOperationException("Resident spawn blocked");
            resident = new GameObject("Resident").transform;
            resident.SetParent(parent,false);
            var jacket = ColoredMaterial(baseMaterial,new Color(.12f,.46f,.49f));
            var trousers = ColoredMaterial(baseMaterial,new Color(.24f,.27f,.32f));
            var skin = ColoredMaterial(baseMaterial,new Color(.74f,.49f,.33f));
            var hair = ColoredMaterial(baseMaterial,new Color(.18f,.12f,.09f));
            var shoes = ColoredMaterial(baseMaterial,new Color(.13f,.16f,.18f));
            var accent = ColoredMaterial(baseMaterial,new Color(.10f,.83f,.58f));

            Transform Node(string name, Transform p, Vector3 v)
            {
                var t = new GameObject(name).transform; t.SetParent(p,false); t.localPosition=v; return t;
            }
            void Shape(string name, Transform parentPart, Material material, Vector3 center, Vector3 radius)
            {
                var batch = new LotBatch(material,true);
                batch.Ellipsoid(center,radius);
                var mesh=batch.Build(name); lotMeshes.Add(mesh);
                var obj=new GameObject(name,typeof(MeshFilter),typeof(MeshRenderer));
                obj.transform.SetParent(parentPart,false);
                obj.GetComponent<MeshFilter>().sharedMesh=mesh;
                obj.GetComponent<MeshRenderer>().sharedMaterial=material;
                lotTriangles+=batch.TriangleCount; lotBatches++;
            }
            hips=Node("Body",resident,Vector3.zero);
            Shape("Jacket",hips,jacket,new Vector3(0,1.12f,0),new Vector3(.23f,.31f,.15f));
            Shape("Waist",hips,trousers,new Vector3(0,.85f,0),new Vector3(.18f,.15f,.13f));
            Shape("Neck",hips,skin,new Vector3(0,1.44f,0),new Vector3(.07f,.09f,.07f));
            Shape("Head",hips,skin,new Vector3(0,1.58f,0),new Vector3(.125f,.16f,.12f));
            Shape("Hair",hips,hair,new Vector3(0,1.68f,-.025f),new Vector3(.13f,.085f,.12f));
            Shape("Nose",hips,skin,new Vector3(0,1.57f,.116f),new Vector3(.035f,.04f,.035f));
            for (int side=-1;side<=1;side+=2)
            {
                Transform leg=Node(side<0?"Left leg":"Right leg",hips,new Vector3(side*.10f,.83f,0));
                Shape("Trouser",leg,trousers,new Vector3(0,-.35f,0),new Vector3(.09f,.36f,.095f));
                Shape("Shoe",leg,shoes,new Vector3(0,-.74f,.05f),new Vector3(.10f,.08f,.145f));
                Transform arm=Node(side<0?"Left arm":"Right arm",hips,new Vector3(side*.23f,1.31f,0));
                Shape("Sleeve",arm,jacket,new Vector3(side*.025f,-.19f,0),new Vector3(.075f,.22f,.075f));
                Shape("Hand",arm,skin,new Vector3(side*.045f,-.42f,0),new Vector3(.065f,.10f,.065f));
                if(side<0) { leftLeg=leg; leftArm=arm; } else { rightLeg=leg; rightArm=arm; }
            }
            selectionMarker=Node("Active resident marker",resident,new Vector3(0,1.99f,0));
            Shape("Selection marker",selectionMarker,accent,Vector3.zero,new Vector3(.12f,.19f,.12f));
            residentPosition=Spawn;
            SetResidentSelected(true);
            PositionResident();
        }

        private void SetResidentSelected(bool enabled)
        {
            residentSelected=enabled;
            if(selectionMarker!=null) selectionMarker.gameObject.SetActive(enabled);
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

        private void PositionResident()
        {
            resident.position=new Vector3(residentPosition.x,GroundHeight(residentPosition),residentPosition.y);
        }

        private bool MoveResidentTo(Vector2 target)
        {
            if(navigation==null || !navigation.TryRoute(residentPosition,target,routeScratch)) return false;
            residentRoute.Clear(); residentRoute.AddRange(routeScratch); routeIndex=0;
            return true;
        }

        private void TapLot(Vector2 screen)
        {
            if(resident==null || lotCamera==null) return;
            Ray ray=lotCamera.ScreenPointToRay(screen);
            if (TryFurniture(ray)) return;
            if (inside || !InHouse(residentPosition))
            {
                Vector3 p=lotCamera.WorldToScreenPoint(resident.position+Vector3.up*.92f);
                if(p.z>0 && (screen-(Vector2)p).sqrMagnitude < Mathf.Pow(Screen.height*.047f,2))
                {
                    SetResidentSelected(!residentSelected);
                    if (!residentSelected && life.Count==0) { residentRoute.Clear(); routeIndex=0; }
                    SetStatus(residentSelected ? "Активный персонаж. Нажми на свободное место." : "Коснись персонажа, чтобы выбрать его.");
                    return;
                }
            }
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
            resumeWalk=routeIndex<residentRoute.Count && life.Count==0;
            if (resumeWalk) walkGoal=residentRoute[residentRoute.Count-1];
            savedResidentPosition=residentPosition; savedResidentSelected=residentSelected; savedInside=inside;
            measuringResident=true; residentDistance=0; residentArrivals=0;
            residentRoute.Clear(); routeIndex=0; residentPosition=Spawn; PositionResident();
            SetResidentSelected(true);
            BeginLifeTrial();
        }

        private void EndResidentBenchmark()
        {
            if(!measuringResident) return;
            measuringResident=false; residentRoute.Clear(); routeIndex=0;
            residentPosition=savedResidentPosition; PositionResident(); SetResidentSelected(savedResidentSelected);
            SetInterior(savedInside);
            FinishLifeTrial();
            if(resumeWalk) MoveResidentTo(walkGoal);
        }

        private void TickResident(float dt)
        {
            if(resident==null) return;
            dt=Mathf.Clamp(dt,0f,.10f);
            bool moving=routeIndex<residentRoute.Count;
            if(moving)
            {
                Vector2 target=residentRoute[routeIndex];
                Vector2 before=residentPosition;
                residentPosition=Vector2.MoveTowards(before,target,1.7f*life.WalkFactor*dt);
                Vector2 moved=residentPosition-before;
                if(moved.sqrMagnitude>.00000001f)
                {
                    resident.rotation=Quaternion.RotateTowards(resident.rotation,
                        Quaternion.LookRotation(new Vector3(moved.x,0,moved.y)),dt*540f);
                    if(measuringResident) residentDistance+=moved.magnitude;
                }
                if((residentPosition-target).sqrMagnitude<.00000001f)
                {
                    routeIndex++;
                    if(routeIndex>=residentRoute.Count && measuringResident) residentArrivals++;
                }
                PositionResident();
            }
            stride+=dt*(moving?9f*life.WalkFactor:2f);
            if(!life.Using)
            {
                float lean=life.Mood==Emotion.Tired ? 9f :
                    life.Mood==Emotion.Sad || life.Mood==Emotion.Embarrassed ? 5f : 0f;
                hips.localRotation=Quaternion.Euler(lean,0f,0f);
                if(life.Napping)
                {
                    hips.localPosition=new Vector3(0f,.16f,-.68f);
                    hips.localRotation=Quaternion.Euler(85f,0f,0f);
                    leftLeg.localRotation=rightLeg.localRotation=Quaternion.identity;
                    leftArm.localRotation=rightArm.localRotation=Quaternion.Euler(12f,0,0);
                    return;
                }
            }
            float swing=moving?Mathf.Sin(stride)*27f:0f;
            leftLeg.localRotation=Quaternion.Euler(swing,0,0);
            rightLeg.localRotation=Quaternion.Euler(-swing,0,0);
            leftArm.localRotation=Quaternion.Euler(-swing*.75f,0,0);
            rightArm.localRotation=Quaternion.Euler(swing*.75f,0,0);
            hips.localPosition=Vector3.up*(moving?Mathf.Abs(Mathf.Sin(stride))*.035f:Mathf.Sin(stride)*.009f);
        }
    }
}
