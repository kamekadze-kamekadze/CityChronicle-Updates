using System.Collections.Generic;
using UnityEngine;
using UnityEngine.InputSystem.EnhancedTouch;
using UnityEngine.UI;
using FingerTouch = UnityEngine.InputSystem.EnhancedTouch.Touch;
using Phase = UnityEngine.InputSystem.TouchPhase;

namespace EverLife.Foundation
{
    public sealed partial class TechnicalLab
    {
        private readonly LotView lotView = new LotView();
        private Camera lotCamera;
        private GameObject exterior, interior;
        private Text interiorLabel;
        private bool inside, gestureBlocked, touchEnabled;
        private int previousCount, previousFirst = -1, previousSecond = -1;
        private Vector2 previousA, previousB;

        private void ApplyLotView()
        {
            SetLotCamera(lotView.Center, lotView.Yaw, lotView.Size);
        }

        private void SetInterior(bool enabled)
        {
            if (interior == null || exterior == null) return;
            inside = enabled;
            exterior.SetActive(!inside);
            interior.SetActive(inside);
            if (interiorLabel != null) interiorLabel.text = inside ? "Снаружи" : "Интерьер";
            if (lifeViewLabel != null) lifeViewLabel.text = inside ? "Снаружи" : "Интерьер";
            lotView.Reset(inside);
            ApplyLotView();
            BlockGesture();
        }

        private void ToggleInterior()
        {
            if (!capture.Running) SetInterior(!inside);
        }

        private void BlockGesture()
        {
            residentTap.Cancel();
            gestureBlocked = true;
            previousCount = 0;
        }

        private bool InWorld(Vector2 position)
        {
            Rect area = Screen.safeArea;
            if (area.width <= 0 || area.height <= 0 || !area.Contains(position)) return false;
            float y = (position.y - area.yMin) / area.height;
            return y > .225f && y < .875f;
        }

        private void TickLotGesture(bool locked)
        {
            var touches = FingerTouch.activeTouches;
            int count = 0, first = -1, second = -1;
            Vector2 a = default, b = default;
            bool beganOverUi = false, beganSingle = false, ended = false, canceled = false;
            int endedId = -1;
            Vector2 endedPosition = default;
            for (int i = 0; i < touches.Count; i++)
            {
                var t = touches[i];
                if (t.phase == Phase.Canceled) { canceled = true; continue; }
                if (t.phase == Phase.Ended) { ended = true; endedId = t.finger.index; endedPosition = t.screenPosition; continue; }
                if (t.phase == Phase.Began) beganSingle = true;
                if (t.phase == Phase.Began && !InWorld(t.screenPosition)) beganOverUi = true;
                int id = t.finger.index;
                if (count == 0) { first = id; a = t.screenPosition; }
                else if (count == 1)
                {
                    if (id < first) { second = first; b = a; first = id; a = t.screenPosition; }
                    else { second = id; b = t.screenPosition; }
                }
                count++;
            }
            if (canceled) residentTap.Cancel();
            if (count == 0)
            {
                if (!locked && !gestureBlocked && ended && InWorld(endedPosition) &&
                    residentTap.End(endedId,endedPosition,Time.unscaledTime)) TapLot(endedPosition);
                else residentTap.Cancel();
                gestureBlocked = false; previousCount = 0; return;
            }
            if (locked || beganOverUi || count > 2) { BlockGesture(); return; }
            if (gestureBlocked) return;
            if (count != 1 || previousCount > 1 || ended) residentTap.Cancel();
            else if (beganSingle && previousCount == 0 && InWorld(a))
                residentTap.Begin(first,a,Time.unscaledTime,Mathf.Max(8f,Screen.height*.012f));
            else residentTap.Move(first,a);
            // Rebase when fingers change; lifting or adding a finger cannot jump the view.
            if (count == previousCount && first == previousFirst && second == previousSecond)
            {
                if (count == 1) lotView.Pan(a - previousA, Screen.height);
                else
                {
                    lotView.Pan((a + b - previousA - previousB) * .5f, Screen.height);
                    Vector2 oldSpan = previousB - previousA, span = b - a;
                    if (oldSpan.sqrMagnitude > 64f && span.sqrMagnitude > 64f)
                    {
                        lotView.Zoom(span.magnitude / oldSpan.magnitude);
                        lotView.RotateGesture(oldSpan, span);
                    }
                }
                ApplyLotView();
            }
            previousCount = count; previousFirst = first; previousSecond = second;
            previousA = a; previousB = b;
        }

        private void CreateInterior(Transform parent)
        {
            interior = new GameObject("Furnished Cutaway");
            interior.transform.SetParent(parent, false);
            var groups = new Dictionary<string, LotBatch>();
            LotBatch G(string name, Color c)
            {
                var m = ColoredMaterial(baseMaterial, c);
                m.name = name;
                m.SetTexture("_BaseMap", lotGrain);
                var group = new LotBatch(m, true);
                groups.Add(name, group);
                return group;
            }
            var wood = G("Oak floor", new Color(.62f,.44f,.29f));
            var wall = G("Ivory cutaway walls", new Color(.88f,.84f,.76f));
            var tile = G("Stone tile", new Color(.66f,.69f,.67f));
            var fabric = G("Sage upholstery", new Color(.33f,.49f,.42f));
            var white = G("Linen and cabinetry", new Color(.92f,.90f,.83f));
            var dark = G("Dark fixtures", new Color(.17f,.21f,.23f));
            var blue = G("Blue textiles", new Color(.37f,.54f,.65f));
            void B(LotBatch group,float x,float y,float z,float w,float h,float d)
            {
                group.Box(new Vector3(x,y,z),new Vector3(w,h,d),Quaternion.identity);
                if (y+h*.5f > .55f && y-h*.5f < 1.65f) BlockFootprint(x,z,w,d);
            }
            // Same footprint as exterior. Low walls give a readable bird's-eye plan.
            B(wood,1.55f,.19f,1.05f,7.4f,.38f,7.55f);
            B(tile,-.75f,.39f,3.55f,2.7f,.04f,2.5f);
            // The front door has a navigable 1.10 m opening aligned with the porch.
            B(wall,-.80f,.72f,-2.65f,2.70f,.65f,.14f);
            B(wall,3.45f,.72f,-2.65f,3.60f,.65f,.14f);
            B(tile,1.1f,.22f,-3.65f,2.85f,.40f,1.9f);
            B(tile,1.1f,.11f,-4.65f,2.6f,.19f,.55f);
            B(wall,1.55f,.72f,4.75f,7.4f,.65f,.14f);
            B(wall,-2.08f,.72f,1.05f,.14f,.65f,7.4f);
            B(wall,5.18f,.72f,1.05f,.14f,.65f,7.4f);
            // Living room / kitchen at front; bedroom and bath at rear with door gaps.
            B(wall,-.95f,.72f,1.85f,2.25f,.65f,.14f);
            B(wall,3.7f,.72f,1.85f,2.95f,.65f,.14f);
            B(wall,.7f,.72f,3.98f,.14f,.65f,1.56f);
            B(wall,.7f,.72f,2.02f,.14f,.65f,.22f);
            // Sofa and coffee table, TV stand and rug.
            B(blue,3.5f,.41f,-.2f,2.7f,.035f,2.5f);
            B(fabric,4.1f,.70f,-1.62f,1.8f,.55f,.8f);
            B(fabric,4.1f,1.05f,-1.92f,1.8f,.6f,.2f);
            for (int s=-1;s<=1;s+=2) B(fabric,4.1f+s*.85f,.95f,-1.62f,.22f,.52f,.8f);
            B(wood,3.6f,.72f,-.45f,1.2f,.12f,.62f);
            B(dark,3.6f,.56f,-.45f,.85f,.25f,.35f);
            B(wood,3.7f,.65f,1.48f,1.9f,.48f,.44f);
            B(dark,3.7f,1.05f,1.48f,1.35f,.60f,.10f);
            // Kitchen cabinets, worktop, sink and dining table.
            for(int i=0;i<4;i++) B(white,-1.6f,.8f,-2.25f+i*.65f,.62f,.78f,.62f);
            B(dark,-1.6f,1.22f,-1.27f,.68f,.09f,2.64f);
            B(tile,-1.6f,1.28f,-1.27f,.46f,.04f,.46f);
            B(white,-1.62f,1.31f,.55f,.65f,1.76f,.72f);
            B(wood,.2f,1.12f,-.68f,1.2f,.10f,.75f);
            B(dark,.2f,.75f,-.68f,.15f,.7f,.15f);
            for(int s=-1;s<=1;s+=2)
            {
                B(wood,.2f,.69f,-.68f+s*.68f,.48f,.11f,.43f);
                B(wood,.2f,.99f,-.68f+s*.87f,.48f,.62f,.08f);
                B(dark,.2f,.52f,-.68f+s*.68f,.29f,.30f,.29f);
            }
            // Double bed, headboard, pillows and side tables.
            B(wood,3.0f,.65f,3.66f,1.8f,.52f,2.02f);
            B(wood,3.0f,1.10f,4.58f,1.87f,1.12f,.14f);
            B(white,3.0f,.98f,3.66f,1.72f,.24f,1.95f);
            B(blue,3.0f,1.12f,3.35f,1.73f,.08f,1.35f);
            for(int s=-1;s<=1;s+=2)
            {
                B(white,3.0f+s*.43f,1.17f,4.35f,.68f,.14f,.35f);
                if (s>0) B(wood,3.0f+s*1.23f,.69f,4.28f,.48f,.60f,.45f);
            }
            B(white,4.64f,1.28f,2.45f,.70f,1.78f,.86f);
            // Bathroom fixtures.
            B(white,-1.47f,.52f,4.1f,.68f,.24f,1.05f);
            B(dark,-1.47f,1.72f,4.52f,.05f,1.52f,.05f);
            B(dark,-1.47f,2.46f,4.31f,.07f,.06f,.46f);
            B(dark,-1.47f,2.41f,4.09f,.24f,.06f,.24f);
            B(tile,-1.47f,.65f,4.1f,.54f,.04f,.85f);
            B(white,-.4f,.65f,4.36f,.42f,.52f,.62f);
            B(white,-.4f,.99f,4.60f,.43f,.65f,.18f);
            B(white,-1.46f,.80f,2.45f,.65f,.82f,.47f);
            B(tile,-1.46f,1.24f,2.45f,.65f,.07f,.47f);
            // Left bedside table becomes a cot with a clear approach from the foot of the bed.
            B(wood,1.42f,.77f,4.27f,1.12f,.12f,.65f);
            B(white,1.42f,.856f,4.27f,1.02f,.09f,.56f);
            for (int s=-1;s<=1;s+=2)
            {
                B(white,1.42f+s*.525f,.846f,4.27f,.07f,.93f,.645f);
                B(wood,1.42f,1.22f,4.27f+s*.302f,1.08f,.055f,.05f);
                for (int i=-3;i<=3;i++)
                    B(white,1.42f+i*.137f,1.01f,4.27f+s*.302f,.035f,.4f,.035f);
            }
            // Keep the passage to the sofa and the front door open on both sides.
            B(fabric,2.1f,.40f,-1.25f,.76f,.04f,1.56f);
            B(white,2.1f,.422f,-1.25f,.71f,.008f,1.51f);
            B(fabric,2.1f,.427f,-1.25f,.64f,.006f,1.44f);
            BlockFootprint(2.1f,-1.25f,.42f,1.18f);
            B(blue,2.27f,.50f,-1.83f,.14f,.14f,.14f);
            B(wood,2.27f,.63f,-1.83f,.12f,.12f,.12f);
            B(white,2.08f,.49f,-1.84f,.12f,.12f,.12f);
            EmitLotBatches(interior.transform, groups);
            CreateToddler(interior.transform);
            CreateBaby(interior.transform);
            interior.SetActive(false);
        }
    }
}
