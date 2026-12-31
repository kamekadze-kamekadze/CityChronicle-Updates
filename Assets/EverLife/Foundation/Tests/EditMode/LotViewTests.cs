using NUnit.Framework;
using UnityEngine;

namespace EverLife.Foundation.Tests
{
    public sealed class LotViewTests
    {
        [Test]
        public void ZoomAndPanClampToPlot()
        {
            var view = new LotView();
            view.Zoom(1000f);
            Assert.That(view.Size, Is.EqualTo(3f));
            view.Zoom(.0001f);
            Assert.That(view.Size, Is.EqualTo(13f));
            view.Pan(new Vector2(100000f, -100000f), 1220f);
            Assert.That(Mathf.Abs(view.Center.x), Is.LessThanOrEqualTo(12f));
            Assert.That(Mathf.Abs(view.Center.y), Is.LessThanOrEqualTo(10f));
        }

        [Test]
        public void RotationAndReset()
        {
            var view = new LotView();
            view.Rotate(400f);
            Assert.That(view.Yaw, Is.EqualTo(67f).Within(.001f));
            view.Reset(true);
            Assert.That(view.Center, Is.EqualTo(new Vector2(1.55f,1.05f)));
            Assert.That(view.Size, Is.EqualTo(5.2f));
            view.Reset(false);
            Assert.That(view.Size, Is.EqualTo(9.4f));
            Assert.That(view.Yaw, Is.EqualTo(27f));
        }

        [Test]
        public void FingerTwistReversesOrbitWithoutChangingButtonRotation()
        {
            var view = new LotView();
            view.RotateGesture(Vector2.right, Vector2.up);
            Assert.That(view.Yaw, Is.EqualTo(297f).Within(.001f));
            view.RotateGesture(Vector2.up, Vector2.right);
            Assert.That(view.Yaw, Is.EqualTo(27f).Within(.001f));
            view.Rotate(45f);
            Assert.That(view.Yaw, Is.EqualTo(72f).Within(.001f));
            view.RotateGesture(Vector2.right, Vector2.right);
            Assert.That(view.Yaw, Is.EqualTo(72f).Within(.001f));
        }

        [Test]
        public void ZeroMovementDoesNotMoveCamera()
        {
            var view = new LotView();
            Vector2 start = view.Center;
            view.Pan(Vector2.zero, 1220f);
            view.Pan(Vector2.one, 0f);
            view.Zoom(0f);
            Assert.That(view.Center, Is.EqualTo(start));
            Assert.That(view.Size, Is.EqualTo(9.4f));
        }
    }
}
