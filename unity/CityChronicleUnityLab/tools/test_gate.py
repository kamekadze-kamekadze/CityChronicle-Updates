"""Input-contract checks; no Unity/Android runtime performance claims."""
import unittest, hashlib, json, tempfile
from pathlib import Path
import gate

class GateTests(unittest.TestCase):
    def test_missing_capture(self):
        with tempfile.TemporaryDirectory() as d:
            with self.assertRaisesRegex(ValueError, "missing"):
                gate.inputs(Path(d))
    def test_path_escape(self):
        with tempfile.TemporaryDirectory() as d:
            with self.assertRaisesRegex(ValueError, "relative"):
                gate.checked_file(Path(d), "../elsewhere", "0"*64)
    def test_wrong_digest(self):
        with tempfile.TemporaryDirectory() as d:
            (Path(d)/"world.glb").write_bytes(b"wrong")
            with self.assertRaisesRegex(ValueError, "digest"):
                gate.checked_file(Path(d), "world.glb", "0"*64)
    def test_wrong_control(self):
        h = dict(schema="district050-render-replay-v1",sourceCommit="main",
                 variant="stream",fixedHz=60,width=2712,height=1220)
        with self.assertRaisesRegex(ValueError,"sourceCommit"):
            gate.header(h)
    def test_gap_wrong_transform(self):
        with self.assertRaisesRegex(ValueError,"transform"):
            gate.matrix([0]*16)
    def test_coordinates(self):
        gate.matrix([1,0,0,-2,0,1,0,3,0,0,1,7,0,0,0,1])
    def test_phase_gates(self):
        with self.assertRaisesRegex(ValueError,"park"):
            gate.phases({"street_day","bus_day","cafe_day"})
    def test_duplicate_actor_is_not_another_resident(self):
        with self.assertRaisesRegex(ValueError,"duplicate"):
            gate.unique([{"id":"npc:1"},{"id":"npc:1"}],"id")
    def test_actual_first_visibility_required(self):
        with self.assertRaisesRegex(ValueError,"visibility"):
            gate.clip_coverage({"first_cafe","bus_approach","bus_arrival","day_park"},False)
    def test_order(self):
        with self.assertRaisesRegex(ValueError, "monotonic"):
            gate.order({"tick":1,"t":2}, {"tick":1,"t":3})
if __name__=="__main__": unittest.main()
