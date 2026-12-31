using System.Collections.Generic;
using UnityEngine;

namespace EverLife.Foundation
{
    // One static ground-floor grid. Cached occupancy, allocation-free breadth-first search.
    public sealed class LotNavigation
    {
        public const float Step = .25f;
        private const float MinX = -10.25f, MinZ = -9.25f;
        private const int Width = 83, Height = 69, Count = Width * Height;
        private readonly bool[] blocked = new bool[Count];
        private readonly int[] parent = new int[Count], queue = new int[Count];
        private readonly List<Vector2> reverse = new List<Vector2>(Count);

        public LotNavigation(IReadOnlyList<Rect> obstacles)
        {
            // Reserve clearance for the actor radius and the full cell, so crossing cell
            // boundaries cannot clip a wall or a piece of furniture.
            const float padding = .20f + Step * .5f;
            for (int i = 0; i < Count; i++)
            {
                Vector2 p = Point(i);
                for (int j = 0; j < obstacles.Count; j++)
                {
                    Rect r = obstacles[j];
                    if (p.x >= r.xMin-padding && p.x <= r.xMax+padding &&
                        p.y >= r.yMin-padding && p.y <= r.yMax+padding)
                    { blocked[i] = true; break; }
                }
            }
        }

        public static Rect Footprint(float x, float z, float w, float d)
            => new Rect(x - w*.5f, z - d*.5f, w, d);

        private static Vector2 Point(int i) => new Vector2(MinX + (i % Width)*Step, MinZ + (i / Width)*Step);
        private static int Cell(Vector2 p)
        {
            // Do not clamp taps far outside the playable parcel.
            if (p.x < MinX-.125f || p.x > MinX+(Width-1)*Step+.125f ||
                p.y < MinZ-.125f || p.y > MinZ+(Height-1)*Step+.125f) return -1;
            int x = Mathf.Clamp(Mathf.RoundToInt((p.x-MinX)/Step), 0, Width-1);
            int z = Mathf.Clamp(Mathf.RoundToInt((p.y-MinZ)/Step), 0, Height-1);
            return z*Width+x;
        }
        public bool IsWalkable(Vector2 p)
        {
            int i = Cell(p);
            return i >= 0 && !blocked[i];
        }

        public bool TryRoute(Vector2 from, Vector2 destination, List<Vector2> route)
        {
            route.Clear();
            int start = Cell(from), goal = Cell(destination);
            if (start < 0 || goal < 0 || blocked[start] || blocked[goal]) return false;
            if (start == goal)
            {
                if ((from-Point(start)).sqrMagnitude > .000001f) route.Add(Point(start));
                return true;
            }
            for (int i = 0; i < Count; i++) parent[i] = -1;
            int read = 0, write = 1;
            queue[0] = start; parent[start] = start;
            while (read < write && parent[goal] == -1)
            {
                int i = queue[read++], x = i%Width, z = i/Width;
                if (x > 0) Visit(i-1, i, ref write);
                if (x < Width-1) Visit(i+1, i, ref write);
                if (z > 0) Visit(i-Width, i, ref write);
                if (z < Height-1) Visit(i+Width, i, ref write);
            }
            if (parent[goal] == -1) return false;
            reverse.Clear();
            for (int i = goal; i != start; i = parent[i]) reverse.Add(Point(i));
            reverse.Add(Point(start));
            if ((from-Point(start)).sqrMagnitude > .000001f) route.Add(Point(start));
            // Keep turns and destination only. All traversed segments remain cardinal.
            for (int i = reverse.Count-2; i >= 0; i--)
            {
                if (i == 0 || reverse[i+1]-reverse[i] != reverse[i]-reverse[i-1])
                    route.Add(reverse[i]);
            }
            return true;
        }

        private void Visit(int next, int from, ref int write)
        {
            if (blocked[next] || parent[next] != -1) return;
            parent[next] = from; queue[write++] = next;
        }
    }
}
