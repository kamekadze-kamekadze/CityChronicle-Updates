"""Input-contract checks; no Unity/Android runtime performance claims."""
import unittest, hashlib, json, tempfile
from pathlib import Path
import gate

class GateTests(unittest.TestCase):
    def test_missing_reviewed_label_receipt_fails(self):
        with tempfile.TemporaryDirectory() as d:
            with self.assertRaisesRegex(ValueError,"missing reviewed exact label"):
                gate.verify_exact_labels(Path(d),{}, {}, {"cafe"})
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
    def test_raw_group_cannot_drop_shadow_flags(self):
        node=dict(instances=[dict(gltfNode="CCN00001I0000")],gltfNode="CCN00001",layers=1,castsShadows=1,visibilityRange=[0,0,0,0],visible=True,path="0",gltfIndices=[1],**{"class":"MultiMeshInstance3D"})
        data=gate.raw_map([node]);data["instanceGroups"][0]["castsShadows"]=0
        with self.assertRaisesRegex(ValueError,"instanceGroups"):
            gate.verify_raw([node],data)
    def test_raw_mesh_visibility_required(self):
        node=dict(gltfNode="N",visible=False,path="1",gltfIndices=[7],layers=4,castsShadows=2,**{"class":"MeshInstance3D"})
        data=gate.raw_map([node]);data["initiallyHidden"]=[]
        with self.assertRaisesRegex(ValueError,"initiallyHidden"):
            gate.verify_raw([node],data)
    def test_geometry_receipt_cannot_hide_failed_capture(self):
        with self.assertRaisesRegex(ValueError,"structural"):
            gate.structural({"structuralPass":False,"objects":[["cafe",0]]},{"cafe"})
    def test_geometry_receipt_exact_id_coverage(self):
        with self.assertRaisesRegex(ValueError,"coverage"):
            gate.structural({"structuralPass":True,"objects":[["bus",1]]},{"cafe"})
    def test_stage_copy_tamper_fails(self):
        import gzip
        with tempfile.TemporaryDirectory() as d:
            dst=Path(d); data=b"trace\n"; digest=hashlib.sha256(data).hexdigest()
            b={"tracePath":"frames.jsonl","traceSha256":digest}
            (dst/"bindings.json").write_text(json.dumps(b))
            (dst/"geometry-validation.json").write_bytes(b"tampered")
            with gzip.open(dst/"lab-frames.bytes","wb") as f:f.write(data)
            with self.assertRaisesRegex(ValueError,"digest"):
                gate.make_stage_receipt(dst,b,{"frames.jsonl":digest,"geometry-validation.json":"0"*64})
    def test_stage_copy_verified(self):
        import gzip
        with tempfile.TemporaryDirectory() as d:
            dst=Path(d); data=b"trace\n"; digest=hashlib.sha256(data).hexdigest()
            b={"tracePath":"frames.jsonl","traceSha256":digest}
            (dst/"bindings.json").write_text(json.dumps(b))
            with gzip.open(dst/"lab-frames.bytes","wb") as f:f.write(data)
            receipt=gate.make_stage_receipt(dst,b,{"frames.jsonl":digest})
            self.assertEqual(receipt["traceSha256"],digest)
            self.assertTrue((dst/"stage-receipt.json").is_file())
    def test_order(self):
        with self.assertRaisesRegex(ValueError, "monotonic"):
            gate.order({"tick":1,"t":2}, {"tick":1,"t":3})
if __name__=="__main__": unittest.main()
