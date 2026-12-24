// Rendering-only helper. Nothing is attached to the scene or accepted automatically.
using System;
using System.Collections.Generic;
using System.IO;
using System.Linq;
using System.Security.Cryptography;
using UnityEngine;
using UnityEngine.Rendering;
using UObject = UnityEngine.Object;

namespace City050.Lab.Editor
{
    public static class SourceMeshAdapter
    {
        [Serializable] public sealed class Receipt { public string rootId, glb; public MeshStream[] meshStreams; public SourceNode[] nodes; }
        [Serializable] public sealed class SourceNode { public string gltfNode; public int meshStream = -1; public int[] surfaceMaterials; public SourceNode[] instances; }
        [Serializable] public sealed class MeshStream { public Surface[] surfaces; public MeshStream shadow; }
        [Serializable] public sealed class Surface
        {
            public int index, vertices; public bool inspected;
            public string originalPositions, originalIndices, vertex_data, index_data, packedFormat;
            public Lod[] lods;
            // JsonUtility cannot read jagged arrays; packed bounds are parsed via an explicit exact-key helper below.
        }
        [Serializable] public sealed class Lod { public double edgeLength; public int indexBytes, count; public string indices; }
        [Serializable] public sealed class Evidence
        {
            public string rootId, node;
            public int surfaces, validatedColourLods, validatedShadowSurfaces, validatedShadowLods;
            public List<string> unresolved = new List<string>();
            public bool rendererParity = false; // Only structural evidence is emitted here.
        }
        public sealed class ColourPlan
        {
            public Mesh imported;
            public readonly Dictionary<int, int[][]> indices = new Dictionary<int, int[][]>();
            public readonly Dictionary<int, double[]> edgeLengths = new Dictionary<int, double[]>();
            public Evidence evidence;
            // selected[i] = -1 for original base, 0..N-1 for the EXACT original surface step.
            // This method does not choose a Godot/Unity screen threshold or change a renderer.
            public Mesh InstantiateVariant(IReadOnlyDictionary<int,int> selected)
            {
                if (imported == null || evidence.unresolved.Count != 0)
                    throw new InvalidOperationException("Incomplete original geometry plan");
                foreach (var item in selected)
                    if (!indices.ContainsKey(item.Key) || item.Value < -1 || item.Value >= indices[item.Key].Length)
                        throw new InvalidDataException("Unknown surface / source LOD step");
                var copy = UObject.Instantiate(imported);
                copy.name = imported.name + "_OriginalGodotIndices";
                foreach (var item in selected)
                    if (item.Value >= 0)
                        copy.SetIndices(indices[item.Key][item.Value], MeshTopology.Triangles, item.Key, false, 0);
                copy.bounds = imported.bounds; // no accidental LOD-specific culling change
                return copy;
            }
        }
        static T[] NonNull<T>(T[] a) => a ?? Array.Empty<T>();
        static byte[] ReadBytes(string root, string relative, string[] extensions)
        {
            if (string.IsNullOrEmpty(relative) || !relative.StartsWith("meshdata/", StringComparison.Ordinal))
                throw new InvalidDataException("Missing original stream");
            string full = Path.GetFullPath(Path.Combine(root, relative));
            string basePath = Path.GetFullPath(Path.Combine(root, "meshdata")) + Path.DirectorySeparatorChar;
            if (!full.StartsWith(basePath, StringComparison.OrdinalIgnoreCase) || !extensions.Contains(Path.GetExtension(full)))
                throw new InvalidDataException("Invalid source stream path");
            byte[] bytes = File.ReadAllBytes(full);
            using (var sha = SHA256.Create())
            {
                var hash = BitConverter.ToString(sha.ComputeHash(bytes)).Replace("-", "").ToLowerInvariant();
                if (hash != Path.GetFileNameWithoutExtension(full)) throw new InvalidDataException("Source stream hash mismatch");
            }
            return bytes;
        }
        static int[] ReadIndices(string root, string relative, int width, int vertexCount)
        {
            if (!BitConverter.IsLittleEndian || (width != 2 && width != 4)) throw new InvalidDataException("Unsupported index representation");
            byte[] b = ReadBytes(root, relative, new[] {".i32le", ".indices", ".godotbuffer"});
            if (b.Length % (3 * width) != 0 || b.Length == 0) throw new InvalidDataException("Invalid triangle bytes");
            int[] result = new int[b.Length / width];
            for (int i = 0; i < result.Length; i++)
            {
                int v = width == 2 ? BitConverter.ToUInt16(b, i*width) : BitConverter.ToInt32(b, i*width);
                if (v < 0 || v >= vertexCount) throw new InvalidDataException("Index outside original vertex stream");
                result[i] = v;
            }
            return result;
        }
        static bool IsFinite(float x) => !float.IsNaN(x) && !float.IsInfinity(x);
        static bool Same(Vector3 a, Vector3 b)
        {
            const float epsilon = 0.000001f;
            return Mathf.Abs(a.x-b.x) <= epsilon && Mathf.Abs(a.y-b.y) <= epsilon && Mathf.Abs(a.z-b.z) <= epsilon;
        }
        static Vector3[] ColourVertices(string capture, Surface s)
        {
            if (!BitConverter.IsLittleEndian) throw new InvalidDataException("Expected little endian");
            byte[] b = ReadBytes(capture, s.originalPositions, new[]{".xyzf32le"});
            if (b.Length != 12L*s.vertices) throw new InvalidDataException("Original vertex count");
            var v = new Vector3[s.vertices];
            for(int i=0;i<v.Length;i++)
            {
                v[i] = new Vector3(-BitConverter.ToSingle(b,i*12), BitConverter.ToSingle(b,i*12+4), BitConverter.ToSingle(b,i*12+8));
                if (!IsFinite(v[i].x)||!IsFinite(v[i].y)||!IsFinite(v[i].z)) throw new InvalidDataException("Invalid vertex");
            }
            return v;
        }
        static bool IsCyclic(int[] perm) => (perm[1] == (perm[0]+1)%3 && perm[2] == (perm[0]+2)%3);
        static readonly int[][] Permutations = {
            new[]{0,1,2},new[]{1,2,0},new[]{2,0,1},
            new[]{2,1,0},new[]{0,2,1},new[]{1,0,2}
        };
        static int[] DeriveMap(Vector3[] original, int[] originalTriangles, Vector3[] imported, int[] importedTriangles, int[][] sourceLods, out bool reversed)
        {
            if (originalTriangles.Length != importedTriangles.Length) throw new InvalidDataException("Base topology counts differ");
            int[] chosen=null; bool chosenReverse=false;
            var necessary = new HashSet<int>(sourceLods.SelectMany(x=>x));
            foreach(int[] permutation in Permutations)
            {
                var map = Enumerable.Repeat(-1,original.Length).ToArray();
                var inverse = new Dictionary<int,int>();
                bool valid=true;
                for(int i=0;i<originalTriangles.Length && valid;i+=3)
                for(int corner=0;corner<3;corner++)
                {
                    int a=originalTriangles[i+corner], b=importedTriangles[i+permutation[corner]];
                    if (b<0 || b>=imported.Length || !Same(original[a],imported[b]) ||
                        (map[a]!=-1 && map[a]!=b) || (inverse.TryGetValue(b,out var prior) && prior!=a))
                    { valid=false; break; }
                    map[a]=b;inverse[b]=a;
                }
                if (!valid) continue;
                // Unreferenced vertices used by a lower LOD need an unambiguous, unused vertex.
                // No position-only approximation, no remapping ambiguous duplicate normals/UVs.
                if (necessary.Any(i=>map[i]<0)) continue;
                bool rev=!IsCyclic(permutation);
                if (chosen!=null && (chosenReverse!=rev || necessary.Any(i=>chosen[i]!=map[i])))
                    throw new InvalidDataException("Ambiguous original vertex mapping");
                chosen=map;chosenReverse=rev;
            }
            if (chosen==null) throw new InvalidDataException("No exact bijective base index/position mapping");
            reversed=chosenReverse;return chosen;
        }
        static void ReverseWinding(int[] indices)
        {
            for(int i=0;i<indices.Length;i+=3){int v=indices[i];indices[i]=indices[i+2];indices[i+2]=v;}
        }
        static void ValidateStep(Surface s,Lod lod,int[] indices)
        {
            if (indices.Length != lod.count || double.IsNaN(lod.edgeLength) || double.IsInfinity(lod.edgeLength) || lod.edgeLength<0)
                throw new InvalidDataException("Invalid LOD metadata");
        }
        public static ColourPlan PrepareColour(Mesh imported,MeshStream stream,string capture,string rootId,string node)
        {
            var result=new ColourPlan{imported=imported,evidence=new Evidence{rootId=rootId,node=node}};
            try
            {
                if (imported==null || stream==null || imported.subMeshCount != NonNull(stream.surfaces).Length)
                    throw new InvalidDataException("Submesh layout mismatch");
                result.evidence.surfaces=stream.surfaces.Length;
                var verts=imported.vertices;
                foreach(Surface s in stream.surfaces)
                {
                    if (!s.inspected || s.index<0 || s.index>=imported.subMeshCount)
                        throw new InvalidDataException("Original surface not inspected");
                    if (NonNull(s.lods).Length==0) continue;
                    if (imported.GetTopology(s.index)!=MeshTopology.Triangles)
                        throw new InvalidDataException("Non-triangle submesh");
                    Vector3[] original=ColourVertices(capture,s);
                    int[] baseIndices=ReadIndices(capture,s.originalIndices,4,s.vertices);
                    int[][] lodIndices=Array.ConvertAll(s.lods,l=>ReadIndices(capture,l.indices,l.indexBytes,s.vertices));
                    bool reversed;
                    int[] map=DeriveMap(original,baseIndices,verts,imported.GetIndices(s.index,true),lodIndices,out reversed);
                    for (int i=0;i<lodIndices.Length;i++)
                    {
                        ValidateStep(s,s.lods[i],lodIndices[i]);
                        lodIndices[i]=Array.ConvertAll(lodIndices[i],n=>map[n]);
                        if(reversed)ReverseWinding(lodIndices[i]);
                        result.evidence.validatedColourLods++;
                    }
                    result.indices.Add(s.index,lodIndices);
                    result.edgeLengths.Add(s.index,Array.ConvertAll(s.lods,l=>l.edgeLength));
                }
            }
            catch(Exception e){result.evidence.unresolved.Add(e.Message);}
            return result;
        }
        public static Dictionary<string,ColourPlan> Prepare(GameObject root,string sidecarPath,string captureDirectory)
        {
            Receipt data=JsonUtility.FromJson<Receipt>(File.ReadAllText(sidecarPath));
            var result=new Dictionary<string,ColourPlan>(StringComparer.Ordinal);
            var all=root.GetComponentsInChildren<Transform>(true).GroupBy(t=>t.name,StringComparer.Ordinal)
                .ToDictionary(g=>g.Key,g=>g.ToArray(),StringComparer.Ordinal);
            foreach(var parent in NonNull(data.nodes))
            foreach(var n in new[]{parent}.Concat(NonNull(parent.instances)))
            {
                if (NonNull(n.surfaceMaterials).Length==0) continue;
                Mesh mesh=null;
                var plan=new ColourPlan{evidence=new Evidence{rootId=data.rootId,node=n.gltfNode}};
                try
                {
                    if (!all.TryGetValue(n.gltfNode,out var nodes)||nodes.Length!=1)
                        throw new InvalidDataException("Missing/ambiguous imported GLB node");
                    var filter=nodes[0].GetComponent<MeshFilter>();var skin=nodes[0].GetComponent<SkinnedMeshRenderer>();
                    if ((filter==null)==(skin==null))throw new InvalidDataException("Ambiguous renderer");
                    mesh=skin?skin.sharedMesh:filter.sharedMesh;
                    if (n.meshStream<0||n.meshStream>=NonNull(data.meshStreams).Length)
                        throw new InvalidDataException("Missing original geometry stream");
                    plan=PrepareColour(mesh,data.meshStreams[n.meshStream],captureDirectory,data.rootId,n.gltfNode);
                    // Shadow proxies intentionally NEVER enabled here. A separate URP caster adapter
                    // needs correct per-surface alpha, two-sided, normal bias and recorded source selection.
                }
                catch(Exception e){plan.evidence.unresolved.Add(e.Message);}
                result.Add(n.gltfNode,plan);
            }
            return result;
        }
        // Packed shadow-only data: format 34896613377 (0x820001001), exact
        // vertex-only compressed UNORM ushort4 storage. Other formats require a separately validated decoder.
        // The caller must supply original packedBounds min/size from the exact receipt, not renderer-derived bounds.
        public static Mesh DecodeShadowSurface(Surface shadow,string capture,Vector3 boundsMin,Vector3 boundsSize,int selectedLod=-1)
        {
            if(!shadow.inspected || shadow.vertices<=0 || !BitConverter.IsLittleEndian)
                throw new InvalidDataException("Shadow representation not inspected");
            Vector3[] vertices;
            if(!string.IsNullOrEmpty(shadow.originalPositions)) vertices=ColourVertices(capture,shadow);
            else
            {
                if(shadow.packedFormat!="34896613377")throw new InvalidDataException("Unknown packed Godot format");
                byte[] b=ReadBytes(capture,shadow.vertex_data,new[]{".godotbuffer"});
                if(b.Length != 8L*shadow.vertices || !IsFinite(boundsSize.x)||!IsFinite(boundsSize.y)||!IsFinite(boundsSize.z) ||
                    boundsSize.x<0||boundsSize.y<0||boundsSize.z<0||!IsFinite(boundsMin.x)||!IsFinite(boundsMin.y)||!IsFinite(boundsMin.z))
                    throw new InvalidDataException("Invalid packed shadow stream or bounds");
                vertices=new Vector3[shadow.vertices];
                for(int i=0;i<vertices.Length;i++)
                {
                    int k=i*8;
                    if(BitConverter.ToUInt16(b,k+6)!=0)throw new InvalidDataException("Unexpected auxiliary lane");
                    Vector3 p=boundsMin+Vector3.Scale(boundsSize,new Vector3(BitConverter.ToUInt16(b,k),BitConverter.ToUInt16(b,k+2),BitConverter.ToUInt16(b,k+4))/65535f);
                    vertices[i]=new Vector3(-p.x,p.y,p.z);
                }
            }
            int[] indices;
            if(selectedLod==-1)indices=ReadIndices(capture,shadow.originalIndices,4,shadow.vertices);
            else
            {
                if(selectedLod<0||selectedLod>=NonNull(shadow.lods).Length)throw new InvalidDataException("Unknown shadow LOD");
                Lod l=shadow.lods[selectedLod];indices=ReadIndices(capture,l.indices,l.indexBytes,shadow.vertices);ValidateStep(shadow,l,indices);
            }
            // Reflecting X changes handedness. The source sequence is clockwise in Godot;
            // this standalone geometry is evidence only; winding must be checked with
            // imported base geometry and Unity's caster before use, not assumed here.
            var mesh=new Mesh{name="OriginalShadowGeometry_Unapproved"};
            if(vertices.Length>65535)mesh.indexFormat=IndexFormat.UInt32;
            mesh.vertices=vertices;mesh.SetIndices(indices,MeshTopology.Triangles,0,true);
            return mesh;
        }
    }
}

