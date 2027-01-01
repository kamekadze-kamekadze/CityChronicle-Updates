using UnityEngine;
using UnityEngine.UI;

namespace EverLife.Foundation
{
    // Two bands in UI coordinates, independent of the screen aspect ratio.
    public sealed class WeddingRings : MaskableGraphic
    {
        protected override void OnPopulateMesh(VertexHelper mesh)
        {
            mesh.Clear();
            var box=rectTransform.rect;
            float radius=Mathf.Min(box.height*.40f,box.width*.245f);
            for (int band=0;band<2;band++)
            {
                Vector2 center=box.center+Vector2.right*((band==0 ? -.67f : .67f)*radius);
                for (int i=0;i<=48;i++)
                {
                    float angle=i*Mathf.PI/24f;
                    Vector2 outer=new Vector2(Mathf.Cos(angle),Mathf.Sin(angle))*radius;
                    int n=mesh.currentVertCount;
                    mesh.AddVert(center+outer,color,Vector2.zero);
                    mesh.AddVert(center+outer*.80f,new Color32(236,167,61,255),Vector2.zero);
                    if (i==0) continue;
                    mesh.AddTriangle(n-2,n-1,n);
                    mesh.AddTriangle(n,n-1,n+1);
                }
            }
        }
    }
}
