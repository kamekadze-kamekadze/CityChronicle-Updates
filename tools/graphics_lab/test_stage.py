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
            (project/'diagnostics').mkdir()
            (project/'diagnostics/graphics_diagnostic.tscn').write_text('[gd_scene format=3]')
            # Staging refuses an ordinary checkout to avoid altering production.
            cmd=[sys.executable,str(ROOT/'tools/graphics_lab/stage.py'),str(project),'0'*40]
            self.assertNotEqual(subprocess.run(cmd,capture_output=True).returncode,0)
            (project/'.graphics-lab-staging').touch()
            proc=subprocess.run(cmd,capture_output=True,text=True)
            self.assertEqual(proc.returncode,0,proc.stderr)
            preset=(project/'export_presets.cfg').read_text()
            for expected in ['package/unique_name="org.citychronicle.firstday.graphicscompare"', 'permissions/internet=false','permissions/record_audio=false','permissions/custom_permissions=PackedStringArray()', 'city_graphics_diagnostic','city_graphics_049_candidate','user_data_backup/allow=false','architectures/arm64-v8a=true','package/signed=false']:
                self.assertIn(expected,preset)
            self.assertIn('version/name="0.4.9.6-graphics-compare"',preset)
            self.assertIn('package/name="CityChronicle Graphics Compare"',preset)
            self.assertNotIn('REQUEST_INSTALL_PACKAGES',preset)
            game=(project/'project.godot').read_text()
            self.assertIn('config/custom_user_dir_name="CityChronicleGraphicsCompare"',game)
            self.assertIn('run/main_scene="res://diagnostics/graphics_diagnostic.tscn"',game)
            self.assertIn('renderer/rendering_method.mobile="mobile"',game)
            updater=(project/'updates.gd').read_text()
            self.assertLess(updater.index('if OS.has_feature("city_graphics_diagnostic")'),updater.index('manual.pressed.connect'))
            self.assertIn('func check():\n\tif OS.has_feature("city_graphics_diagnostic"): return',updater)
            self.assertIn('Download/CityChronicle/GraphicsCompare/',(project/'perf/android_report_storage.gd').read_text())
            ident=json.loads((project/'build_identity.json').read_text())
            self.assertEqual(ident['source_commit'],'0'*40)
            self.assertEqual(ident['kind'],'offline-graphics-compare')
    def test_packed_candidates_require_real_script_assets(self):
        from apk import require_candidates
        factors=['night_lights','sun_shadows','vegetation','buildings']
        pack=['assets/diagnostics/optimizations/'+f+'.gdc' for f in factors]
        require_candidates(pack)
        with self.assertRaises(ValueError):
            require_candidates(pack[:-1]+['assets/diagnostics/optimizations/buildings.gd.uid'])
        remap=pack[-1][:-1]+'.remap'
        target='assets/.godot/exported/actual.gdc'
        remap_text=lambda _:b'[remap]\npath="res://.godot/exported/actual.gdc"'
        with self.assertRaises(ValueError):
            require_candidates(pack[:-1]+[remap],remap_text)
        require_candidates(pack[:-1]+[remap,target],remap_text)
if __name__=='__main__':unittest.main()
