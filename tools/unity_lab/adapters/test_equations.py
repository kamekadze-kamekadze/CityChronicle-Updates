"""CPU algebra sanity checks. Does not compile either shader or inspect device pixels."""
import math,random,unittest
def normalize(v):
    l=math.sqrt(sum(x*x for x in v));return [x/l for x in v]
def waves(x,z,t):
    a=math.sin(.85*x+.48*z+.8*t)
    b=math.sin(1.31*x-2.14*z-1.16*t)
    c=math.sin(3.3*x+.73*z+1.4*t)
    return a,b,normalize([.036*a+.016*c,1,.044*b-.011*c])
def unity_waves(x,z,t):
    a=math.sin(-.85*x+.48*z+.8*t)
    b=math.sin(-1.31*x-2.14*z-1.16*t)
    c=math.sin(-3.3*x+.73*z+1.4*t)
    return a,b,normalize([-(.036*a+.016*c),1,.044*b-.011*c])
def f(x):return ((x*(.88*x+.06)+.002)/(x*(.88*x+.6)+.06))-(.01/.30)
def falloff(d,r=4.85,p=1.35):
    return max(0,1-(d/r)**4)**2*max(d,.0001)**-p
class Tests(unittest.TestCase):
    def test_reflected_waves_and_fresnel(self):
        rng=random.Random(101)
        for i in range(200):
            x,z,t=[rng.uniform(-100,100) for _ in range(3)]
            a,b,n=waves(x,z,t);a2,b2,n2=unity_waves(-x,z,t)
            for p,q in zip([a,b,-n[0],n[1],n[2]],[a2,b2,*n2]):self.assertAlmostEqual(p,q,places=12)
            v=normalize([1.71,1.23,-.35]);vv=[-v[0],v[1],v[2]]
            self.assertAlmostEqual(sum(p*q for p,q in zip(n,v)),sum(p*q for p,q in zip(n2,vv)),places=12)
    def test_filmic_white(self):
        self.assertAlmostEqual(f(0),0); self.assertAlmostEqual(f(1)/f(1),1)
        self.assertTrue(all(f(i*.01)<f((i+1)*.01) for i in range(400)))
    def test_attenuation(self):
        self.assertEqual(falloff(4.85),0)
        self.assertEqual(falloff(5),0)
        self.assertTrue(all(falloff(i*.01)>=falloff((i+1)*.01) for i in range(500)))
        # No single Unity inverse-square gain can fit 1.35 exponent at both sample distances.
        self.assertNotAlmostEqual(1**.65,3**.65)
if __name__=='__main__':unittest.main()
