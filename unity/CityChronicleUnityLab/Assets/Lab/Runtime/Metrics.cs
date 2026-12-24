using System;
using System.Collections.Generic;
using System.Linq;
namespace City050.Lab {
[Serializable] public sealed class Metrics {
 public int n,over33_3,over50,over100;public double fps,p95,p99,low1,max;
 public static Metrics Of(IEnumerable<double> source) {
   var a=source.OrderBy(x=>x).ToArray();
   if(a.Length==0 || a.Any(x=>x<=0||double.IsNaN(x)||double.IsInfinity(x)))throw new ArgumentException("invalid intervals");
   int n=a.Length,k=(int)Math.Ceiling(n*.01);
   return new Metrics{n=n,fps=1000.0*n/a.Sum(),p95=a[(int)Math.Ceiling(n*.95)-1],p99=a[(int)Math.Ceiling(n*.99)-1],
     low1=1000.0*k/a.Skip(n-k).Sum(),max=a[n-1],over33_3=a.Count(x=>x>33.3),over50=a.Count(x=>x>50),over100=a.Count(x=>x>100)};
 }
}
}
