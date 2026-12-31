using UnityEngine;

namespace EverLife.Foundation
{
    // A single short finger contact is a tap; drag/pinch/UI/cancel never issues movement.
    public sealed class LotTap
    {
        private bool candidate;
        private int finger;
        private Vector2 origin;
        private float began, radiusSquared;
        public void Begin(int id, Vector2 point, float now, float pixels)
        {
            candidate = true; finger = id; origin = point; began = now;
            radiusSquared = pixels * pixels;
        }
        public void Move(int id, Vector2 point)
        {
            if (id != finger || (point-origin).sqrMagnitude > radiusSquared) Cancel();
        }
        public void Cancel() => candidate = false;
        public bool End(int id, Vector2 point, float now)
        {
            Move(id, point);
            bool tapped = candidate && now-began <= .4f && now >= began;
            Cancel();
            return tapped;
        }
    }
}
