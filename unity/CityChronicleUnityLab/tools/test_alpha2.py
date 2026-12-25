import struct
import json
from pathlib import Path
from tempfile import TemporaryDirectory
from stage_first_playable import stage, CONTROL
import unittest
from build_alpha2 import check_elf
from check_alpha2 import audit


class Alpha2Test(unittest.TestCase):
    def test_coverage(self):
        report = ("data-complete='yes' Игровых интервалов: 50 План: 1.00 "
                  "<pre id='frames'>phase,ms\n" + "1,20\n"*50 + "</pre>")
        self.assertEqual(audit(report)["fps"], 50)
        for bad in (report.replace("yes", "no"), report.replace("1,20\n", "", 1),
                    report.replace("1,20", "1,nan"), report.replace("1.00", "2.00")):
            with self.assertRaises(ValueError):
                audit(bad)
        slow = report.replace("1,20", "1,125", 1).replace("1.00", "1.10")
        self.assertFalse(audit(slow)["secondary_targets"])

    def test_reject_unrecognized_reconstruction(self):
        with TemporaryDirectory() as temp:
            root = Path(temp)
            (root/"Assets").mkdir()
            (root/"bindings.candidate.json").write_text(json.dumps({
                "sourceCommit": CONTROL, "objects": [{}]*158,
                "scope": "render-only-recovered-alpha2"}))
            with self.assertRaisesRegex(ValueError, "Unrecognized"):
                stage(root, root)

    def test_arm64(self):
        elf = bytearray(120)
        elf[:6] = b"\x7fELF\x02\x01"
        struct.pack_into("<H", elf, 18, 183)
        struct.pack_into("<Q", elf, 32, 64)
        struct.pack_into("<HH", elf, 54, 56, 1)
        struct.pack_into("<II6Q", elf, 64, 1, 0, 0, 0, 0, 0, 0, 16384)
        check_elf(elf)
        for offset in (18, 64, 113):
            broken = elf.copy()
            broken[offset] = 0
            with self.assertRaises(ValueError):
                check_elf(broken)
