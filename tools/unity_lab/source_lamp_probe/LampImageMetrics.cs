using System;
using System.Drawing;
using System.Drawing.Imaging;
using System.Runtime.InteropServices;
using System.Globalization;
using System.IO;
class Metric{
 static byte[] Read(string f) {using(var im=new Bitmap(f)){int w=im.Width,h=im.Height;if(w!=2712||h!=1220)throw new Exception("size mismatch");var d=im.LockBits(new Rectangle(0,0,w,h),ImageLockMode.ReadOnly,PixelFormat.Format24bppRgb);var pixels=new byte[w*h*3];for(int y=0;y<h;y++)Marshal.Copy(IntPtr.Add(d.Scan0,y*d.Stride),pixels,y*w*3,w*3);im.UnlockBits(d);return pixels;}}
 static int Q(long[] hist,double q,long denom){long n=0;for (int i=0;i<hist.Length;i++){n+=hist[i];if(n>=Math.Ceiling(q*denom))return i;} return -1;}
 static void Main(string[] a){CultureInfo.CurrentCulture=CultureInfo.InvariantCulture;var stock=Read(a[0]);var cand=Read(a[1]);var gon=Read(a[2]);var u=Read(a[3]);var goff=Read(a[4]);long[] h0=new long[256],h1=new long[256];long s0=0,s1=0,ch=0,l0=0,l1=0,lg=0,e0=0,e1=0,n=stock.Length;double sy0=0,sy1=0,syg=0;double[] w={.0722,.7152,.2126}; for(int i=0;i<n;i+=3){bool diff=false;for(int k=0;k<3;k++){int j=i+k;int a0=stock[j]-gon[j],a1=cand[j]-gon[j];int ag=gon[j]-goff[j],au=stock[j]-u[j],bu=cand[j]-u[j];s0+=Math.Abs(a0);s1+=Math.Abs(a1);h0[Math.Abs(a0)]++;h1[Math.Abs(a1)]++;l0+=au;l1+=bu;lg+=ag; e0+=Math.Abs(au-ag);e1+=Math.Abs(bu-ag); sy0+=w[k]*au;sy1+=w[k]*bu;syg+=w[k]*ag;if(stock[j]!=cand[j])diff=true;}if(diff)ch++;}
 Console.WriteLine("rgbMAE_stock={0:F6} rgbMAE_candidate={1:F6} abs_channel_p95_stock={2} abs_channel_p95_candidate={3} changedPixels={4} totalPixels={5} stockLampContributionRGB={6:F6} candidateLampContributionRGB={7:F6} godotLampContributionRGB={8:F6} lampResponseMAE_stock={9:F6} lampResponseMAE_candidate={10:F6} stockLampLuma={11:F6} candidateLampLuma={12:F6} godotLampLuma={13:F6}",(double)s0/n,(double)s1/n,Q(h0,.95,n),Q(h1,.95,n),ch,n/3,(double)l0/n,(double)l1/n,(double)lg/n,(double)e0/n,(double)e1/n,sy0/(n/3),sy1/(n/3),syg/(n/3));}}
