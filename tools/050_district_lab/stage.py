"""Overlay ONLY a disposable project tree for an offline ARM64 profiling APK."""
import json, os, re, sys
from pathlib import Path

PACKAGE = "org.citychronicle.firstday.district050refine"
LABEL = "CityChronicle District 050 Refine"
SCENE = "res://new_city_050/district.tscn"
NAMESPACE = "CityChronicleDistrict050Refine"
VERSION = "0.5.0-district-refine"

def replace_once(value, old, new):
    if value.count(old) != 1: raise ValueError("Expected exactly one baseline setting: " + old)
    return value.replace(old, new, 1)

def stage(dst, commit):
    if not (dst / ".district050-staging").is_file() or dst.resolve() == (Path(__file__).resolve().parents[2] / "src").resolve():
        raise ValueError("Not an isolated graphics lab staging tree")
    if not re.fullmatch(r"[0-9a-f]{40}", commit) or not (dst / SCENE.removeprefix("res://")).is_file(): raise ValueError("Missing commit or diagnostic scene")
    project = dst / "project.godot"
    data = project.read_text()
    for old,new in [
        ('config/name="Городская хроника"', f'config/name="{LABEL}"\nconfig/use_custom_user_dir=true\nconfig/custom_user_dir_name="{NAMESPACE}"'),
        ('run/main_scene="res://startup_0485.tscn"', f'run/main_scene="{SCENE}"'),
        ('renderer/rendering_method="gl_compatibility"', 'renderer/rendering_method="mobile"\nrenderer/rendering_method.mobile="mobile"\nrendering_device/driver.android="vulkan"\nanti_aliasing/quality/msaa_3d=2\nscaling_3d/scale=1.0'),
        ('driver/enable_input=true','driver/enable_input=false'),
    ]: data=replace_once(data,old,new)
    project.write_text(data)
    preset = dst/"export_presets.cfg"
    data = preset.read_text().split('[preset.1]',1)[0]
    for old,new in [
        ('name="Android"', 'name="District 050 Refine"'),
        ('custom_features="city_graphics_049_candidate"', 'custom_features="city_050_district_refine"'),
        ('version/code=84','version/code=85'),
        ('version/name="0.4.9.6"', f'version/name="{VERSION}"'),
        ('package/unique_name="org.citychronicle.firstday"', f'package/unique_name="{PACKAGE}"\npackage/name="{LABEL}"'),
        ('permissions/internet=true','permissions/internet=false'),
        ('permissions/record_audio=true','permissions/record_audio=false'),
        ('permissions/custom_permissions=PackedStringArray("android.permission.REQUEST_INSTALL_PACKAGES")','permissions/custom_permissions=PackedStringArray()')
    ]: data=replace_once(data,old,new)
    if 'package/signed=false' not in data or 'user_data_backup/allow=false' not in data: raise ValueError("Unexpected signing or backup policy")
    preset.write_text(data)
    # Keep original package untouched. In the staged app, skip *all* updater
    # signal hookups, automatic start and public entry points. The Android
    # manifest independently denies network and package-install permission.
    updater=dst/'updates.gd'
    source=replace_once(updater.read_text(), '\tmanual.text = "Скачать через браузер"',
        '\tif OS.has_feature("city_050_district_refine"):\n\t\tset_process(false)\n\t\thide()\n\t\treturn\n\tmanual.text = "Скачать через браузер"')
    for signature in ["func pressed():","func check():","func install():","func _install_verified():","func _try_install(attempt: int, retries: int) -> void:"]:
        source=replace_once(source,signature+'\n',signature+'\n\tif OS.has_feature("city_050_district_refine"): return\n')
    updater.write_text(source)
    store=dst/'perf/android_report_storage.gd'
    store.write_text(replace_once(store.read_text(),'Download/CityChronicle/Reports/','Download/CityChronicle/District050Refine/'))
    (dst/"build_identity.json").write_text(json.dumps(dict(source_commit=commit, ci_run=os.environ.get("GITHUB_RUN_ID", "local"), version=VERSION, version_code=85, kind="offline-district050-refine")))
if __name__ == '__main__': stage(Path(sys.argv[1]),sys.argv[2])
