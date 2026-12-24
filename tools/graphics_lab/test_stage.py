import json, pathlib, subprocess, sys, tempfile, unittest
sys.dont_write_bytecode=True  # CI tests must not dirty the build tool tree.
ROOT=pathlib.Path(__file__).resolve().parents[2]
class StageTest(unittest.TestCase):
    def test_diagnostic_overlay_only(self):
        with tempfile.TemporaryDirectory() as t:
            d=pathlib.Path(t); project=d/'p'; project.mkdir()
            for f in ['project.godot','updates.gd','export_presets.cfg','perf/android_report_storage.gd']:
                (project/f).parent.mkdir(exist_ok=True,parents=True)
                (project/f).write_bytes((ROOT/'src'/f).read_bytes())
            (project/'diagnostics/deep').mkdir(parents=True)
            (project/'diagnostics/deep/live_matrix.tscn').write_text('[gd_scene format=3]')
            # Staging refuses an ordinary checkout to avoid altering production.
            cmd=[sys.executable,str(ROOT/'tools/graphics_lab/stage.py'),str(project),'0'*40]
            self.assertNotEqual(subprocess.run(cmd,capture_output=True).returncode,0)
            (project/'.graphics-lab-staging').touch()
            proc=subprocess.run(cmd,capture_output=True,text=True)
            self.assertEqual(proc.returncode,0,proc.stderr)
            preset=(project/'export_presets.cfg').read_text()
            for expected in ['package/unique_name="org.citychronicle.firstday.livestutterlab"', 'permissions/internet=false','permissions/record_audio=false','permissions/custom_permissions=PackedStringArray()', 'city_graphics_diagnostic','city_graphics_049_candidate','city_live_stutter_lab','user_data_backup/allow=false','architectures/arm64-v8a=true','package/signed=false']:
                self.assertIn(expected,preset)
            self.assertIn('version/name="0.4.9.6-live-stutter-lab"',preset)
            self.assertIn('package/name="CityChronicle Live Stutter Lab"',preset)
            self.assertNotIn('REQUEST_INSTALL_PACKAGES',preset)
            game=(project/'project.godot').read_text()
            self.assertIn('config/custom_user_dir_name="CityChronicleLiveStutterLab"',game)
            self.assertIn('run/main_scene="res://diagnostics/deep/live_matrix.tscn"',game)
            self.assertIn('renderer/rendering_method.mobile="mobile"',game)
            updater=(project/'updates.gd').read_text()
            self.assertLess(updater.index('if OS.has_feature("city_graphics_diagnostic")'),updater.index('manual.pressed.connect'))
            self.assertIn('func check():\n\tif OS.has_feature("city_graphics_diagnostic"): return',updater)
            self.assertIn('Download/CityChronicle/LiveStutterLab/',(project/'perf/android_report_storage.gd').read_text())
            ident=json.loads((project/'build_identity.json').read_text())
            self.assertEqual(ident['source_commit'],'0'*40)
            self.assertEqual(ident['kind'],'offline-live-stutter-lab')
    def test_packed_candidates_require_real_script_assets(self):
        from apk import require_candidates
        from apk import PACKED_REQUIRED
        pack=['assets/'+rel+('c' if rel.endswith('.gd') else '') for rel in PACKED_REQUIRED]
        require_candidates(pack)
        for idx,asset in enumerate(pack):
            with self.subTest(asset=asset), self.assertRaises(ValueError):
                require_candidates(pack[:idx]+pack[idx+1:]+[asset+'.uid'])
        remap='assets/'+PACKED_REQUIRED[-1]+'.remap'
        target='assets/.godot/exported/actual.gdc'
        remap_text=lambda _:b'[remap]\npath="res://.godot/exported/actual.gdc"'
        with self.assertRaises(ValueError):
            require_candidates(pack[:-1]+[remap],remap_text)
        require_candidates(pack[:-1]+[remap,target],remap_text)
if __name__=='__main__':unittest.main()
