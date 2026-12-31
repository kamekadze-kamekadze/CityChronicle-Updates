using UnityEngine;

namespace EverLife.Foundation
{
    // Camera state in lot metres, independent of screen size and input device.
    public sealed class LotView
    {
        public Vector2 Center { get; private set; }
        public float Yaw { get; private set; }
        public float Size { get; private set; }
        public LotView() { Reset(false); }
        public void Reset(bool interior)
        {
            Center = interior ? new Vector2(1.55f, 1.05f) : new Vector2(0f, -.5f);
            Yaw = 27f;
            Size = interior ? 5.2f : 9.4f;
        }
        public void Pan(Vector2 delta, float viewportHeight)
        {
            if (viewportHeight <= 0f) return;
            Vector3 right = Quaternion.Euler(0, -Yaw, 0) * Vector3.right;
            Vector3 forward = Quaternion.Euler(0, -Yaw, 0) * Vector3.forward;
            Vector3 offset = (right * delta.x + forward * delta.y / .637f) * (2f * Size / viewportHeight);
            Center = new Vector2(Mathf.Clamp(Center.x - offset.x, -12f, 12f),
                                 Mathf.Clamp(Center.y - offset.z, -10f, 10f));
        }
        public void Zoom(float ratio)
        {
            if (ratio > 0f) Size = Mathf.Clamp(Size / ratio, 3f, 13f);
        }
        public void Rotate(float degrees) => Yaw = Mathf.Repeat(Yaw + degrees, 360f);

        // Finger twist is opposite to the camera's orbit angle.
        public void RotateGesture(Vector2 previousSpan, Vector2 currentSpan)
            => Rotate(-Vector2.SignedAngle(previousSpan, currentSpan));
    }
}
