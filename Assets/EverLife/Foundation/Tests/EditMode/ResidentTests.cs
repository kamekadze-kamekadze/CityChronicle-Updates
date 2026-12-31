using System.Collections.Generic;
using NUnit.Framework;
using UnityEngine;

namespace EverLife.Foundation.Tests
{
    public sealed class ResidentTests
    {
        [Test]
        public void RoutesAroundFurniture()
        {
            var nav = new LotNavigation(new[]{LotNavigation.Footprint(0,0,2,2)});
            var route = new List<Vector2>();
            var start = new Vector2(-2,0);
            Assert.That(nav.TryRoute(start,new Vector2(2,0),route),Is.True);
            Assert.That(route.Count,Is.GreaterThan(1));
            foreach(var end in route)
            {
                Assert.That(nav.IsWalkable(end),Is.True);
                int n = Mathf.CeilToInt(Vector2.Distance(start,end)/.04f);
                for(int i=1;i<=n;i++) Assert.That(nav.IsWalkable(Vector2.Lerp(start,end,(float)i/n)),Is.True);
                start=end;
            }
            Assert.That(route[route.Count-1],Is.EqualTo(new Vector2(2,0)));
        }

        [Test]
        public void ClosedWallRejectsRouteAndDoorAllowsIt()
        {
            var route = new List<Vector2>();
            var a = new Vector2(0,-2); var b = new Vector2(0,2);
            var shut = new LotNavigation(new[]{LotNavigation.Footprint(0,0,25,.15f)});
            Assert.That(shut.TryRoute(a,b,route),Is.False);
            Assert.That(route,Is.Empty);
            var open = new LotNavigation(new[]{LotNavigation.Footprint(-5.65f,0,10.2f,.15f),
                                               LotNavigation.Footprint(5.65f,0,10.2f,.15f)});
            Assert.That(open.TryRoute(a,b,route),Is.True);
            Assert.That(open.TryRoute(a,new Vector2(3,0),route),Is.False);
            Assert.That(open.TryRoute(a,new Vector2(99,0),route),Is.False);
        }

        [Test]
        public void TapRejectsDragSecondFingerAndCancellation()
        {
            var tap = new LotTap();
            tap.Begin(1,Vector2.zero,0,12);
            Assert.That(tap.End(1,new Vector2(4,4),.15f),Is.True);
            tap.Begin(1,Vector2.zero,1,12);
            tap.Move(1,new Vector2(20,0));
            Assert.That(tap.End(1,Vector2.zero,1.2f),Is.False);
            tap.Begin(1,Vector2.zero,2,12);
            tap.Move(2,Vector2.zero);
            Assert.That(tap.End(1,Vector2.zero,2.1f),Is.False);
            tap.Begin(1,Vector2.zero,3,12);
            tap.Cancel();
            Assert.That(tap.End(1,Vector2.zero,3.1f),Is.False);
            tap.Begin(1,Vector2.zero,4,12);
            Assert.That(tap.End(1,Vector2.zero,4.6f),Is.False);
        }
    }
}
