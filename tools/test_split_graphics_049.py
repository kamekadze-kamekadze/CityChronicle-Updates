from pathlib import Path
from tempfile import TemporaryDirectory
from zipfile import ZipFile
from hashlib import sha256
import json
import unittest

from split_graphics_049 import inventory

class InventoryTests(unittest.TestCase):
    def test_select_original_assets_and_remap_target_only(self):
        with TemporaryDirectory() as d:
            p=Path(d)/"fixture.apk"
            with ZipFile(p,"w") as z:
                z.writestr("assets/assets/city_original_049/car.glb.import",'[remap]\npath="res://.godot/imported/car-abc.scn"\n')
                z.writestr("assets/.godot/imported/car-abc.scn",b"model")
                z.writestr("assets/assets/city_original_049/motion.res",b"motion")
                z.writestr("assets/main.gdc",b"code")
                z.writestr("assets/project.binary",b"data")
                z.writestr("assets/.godot/imported/shared.ctex",b"shared")
            with ZipFile(p) as z:
                self.assertEqual(inventory(z),{"assets/assets/city_original_049/car.glb.import","assets/.godot/imported/car-abc.scn","assets/assets/city_original_049/motion.res"})
    def test_reject_script_in_pack(self):
        with TemporaryDirectory() as d:
            p=Path(d)/"fixture.apk"
            with ZipFile(p,"w") as z:
                z.writestr("assets/assets/city_original_049/evil.gdc", b"code")
            with ZipFile(p) as z:
                with self.assertRaises(ValueError): inventory(z)

if __name__=="__main__":
    unittest.main()
