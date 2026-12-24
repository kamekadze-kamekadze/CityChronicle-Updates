"""Unit tests for convention errors that can hide behind a symmetric street shot."""
import unittest
from pack_trace import project, mat, Invalid
class Contract(unittest.TestCase):
    def test_rotated_camera_reprojection(self):
        # Identity native camera -> Unity/glTFast look toward -Z, with right=-X.
        c={'world':[-1,0,0,7,0,1,0,2,0,0,-1,-3,0,0,0,1],
           'fov':90,'probe':{'unityWorld':[6,3,-5],'godotPixelTopLeft':[1250,250]}}
        h={'width':2000,'height':1000}
        self.assertLess(project(c,h),1e-10)
        c['world'][0]=1
        self.assertGreater(project(c,h),450)
    def test_behind_camera(self):
        c={'world':[1,0,0,0,0,1,0,0,0,0,1,0,0,0,0,1], 'fov':66,
           'probe':{'unityWorld':[1,1,-3],'godotPixelTopLeft':[33,44]}}
        with self.assertRaises(Invalid):project(c,{'width':2712,'height':1220})
    def test_no_missing_rows_or_nan(self):
        for bad in ([], [0]*16, [float('nan')]+[0]*14+[1]):
            with self.assertRaises(Invalid):mat(bad,'bad')
if __name__=='__main__':unittest.main()
