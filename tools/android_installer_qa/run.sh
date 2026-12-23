#!/usr/bin/env bash
set -euo pipefail
repo="$(pwd)"
dir="$RUNNER_TEMP/installer-qa"
mkdir -p "$dir" "$dir/project/perf"
export XDG_DATA_HOME="$dir/data" XDG_CONFIG_HOME="$dir/config" XDG_CACHE_HOME="$dir/cache"
mkdir -p "$XDG_CONFIG_HOME/godot"
# SDK and exact pinned engine from the existing checked-in installer tooling.
"$repo/tools/release_ci/install_sdk.sh"
"$repo/tools/release_ci/install_engine.sh" "$dir/engine" build
sdk="$RUNNER_TEMP/citychronicle-android-sdk"; godot="$dir/engine/Godot_v4.7.2-stable_linux.x86_64"
export JAVA_HOME="${JAVA_HOME_21_X64:?}" ANDROID_HOME="$sdk" ANDROID_SDK_ROOT="$sdk"
export PATH="$JAVA_HOME/bin:$PATH"
# Reuse the disposable ADB key that was trusted by this emulator during boot.
export ADB_VENDOR_KEYS="$RUNNER_TEMP/cc-emulator-home/.android/adbkey"
adb="$sdk/platform-tools/adb"
"$adb" start-server
timeout 90 "$adb" wait-for-device
"$adb" devices -l
cat > "$XDG_CONFIG_HOME/godot/editor_settings-4.7.tres" <<CONFIG
[gd_resource type="EditorSettings" format=3]
[resource]
export/android/java_sdk_path = "$JAVA_HOME"
export/android/android_sdk_path = "$sdk"
CONFIG
cd "$dir/project"
cat > project.godot <<'GODOT'
config_version=5
[application]
config/name="CityChronicle Installer QA"
run/main_scene="res://main.tscn"
config/features=PackedStringArray("4.7")
[display]
window/size/viewport_width=720
window/size/viewport_height=1280
window/stretch/mode="canvas_items"
window/handheld/orientation=1
[rendering]
renderer/rendering_method="gl_compatibility"
renderer/rendering_method.mobile="gl_compatibility"
textures/vram_compression/import_etc2_astc=true
GODOT
cat > main.tscn <<'SCENE'
[gd_scene format=3]
[node name="Target" type="Control"]
SCENE
# Same app ID, x86_64 only on the disposable emulator. No production secrets.
cp "$repo/src/export_presets.cfg" export_presets.cfg
python - <<'PY'
from pathlib import Path
p=Path("export_presets.cfg")
s=p.read_text().split("[preset.1]")[0]
s=s.replace('architectures/arm64-v8a=true','architectures/arm64-v8a=false').replace('architectures/x86_64=false','architectures/x86_64=true')
s=s.replace("version/code=82","version/code=101").replace('version/name="0.4.9.4"','version/name="9.9.101"')
s=s.replace('include_filter="prices.json,build_identity.json"','include_filter="fixture.bin,fixture.json"')
s=s.replace('exclude_filter="qa/*,tests/*,reports/*,*.apk,*.bak,*.html,benchmark/ground/normal_4096.jpg"','exclude_filter=""')
s=s.replace('permissions/record_audio=true','permissions/record_audio=false')
s="\n".join(l for l in s.splitlines() if not l.startswith("launcher_icons/") and not l.startswith("splash_screen/icon="))+"\n"
p.write_text(s)
PY
keytool -genkeypair -keystore "$dir/test.p12" -storetype PKCS12 -storepass fixtureonly -keypass fixtureonly -alias fixture -dname "CN=CityChronicle Disposable QA" -keyalg RSA -keysize 2048 -validity 2
sign() {
 python "$repo/tools/release_ci/provider_manifest.py" "$1"
 "$sdk/build-tools/36.0.0/zipalign" -P 16 -f 4 "$1" "$dir/aligned.apk"
 "$sdk/build-tools/36.0.0/apksigner" sign --ks "$dir/test.p12" --ks-pass pass:fixtureonly --key-pass pass:fixtureonly --ks-key-alias fixture --out "$2" "$dir/aligned.apk"
 "$sdk/build-tools/36.0.0/apksigner" verify "$2"
}
"$godot" --headless --editor --path . --import > "$dir/import.log" 2>&1
"$godot" --headless --path . --export-release Android "$dir/target-unsigned.apk" > "$dir/target.log" 2>&1 || { tail -100 "$dir/target.log";exit 1; }
sign "$dir/target-unsigned.apk" "$dir/target.apk"
cp "$dir/target.apk" fixture.bin
python - <<'PY'
import hashlib,json
from pathlib import Path
p=Path("fixture.bin")
p_hash=hashlib.sha256(p.read_bytes()).hexdigest()
Path("fixture.json").write_text(json.dumps(dict(code=101,version="9.9.101",size=p.stat().st_size,sha256=p_hash)))
p=Path("export_presets.cfg")
s=p.read_text().replace("version/code=101","version/code=100").replace('version/name="9.9.101"','version/name="9.9.100"')
p.write_text(s)
PY
cp "$repo/src/updates.gd" "$repo/src/update_key.gd" .
cp "$repo/src/perf/android_apk_installer.gd" "$repo/src/perf/android_bridge_gate.gd" perf/
cp "$repo/tools/android_installer_qa/probe.gd" .
cat > main.tscn <<'SCENE'
[gd_scene load_steps=2 format=3]
[ext_resource type="Script" path="res://probe.gd" id="1"]
[node name="Probe" type="VBoxContainer"]
script = ExtResource("1")
SCENE
"$godot" --headless --editor --path . --import > "$dir/import-probe.log" 2>&1
"$godot" --headless --path . --export-release Android "$dir/probe-unsigned.apk" > "$dir/probe.log" 2>&1 || { tail -100 "$dir/probe.log";exit 1; }
sign "$dir/probe-unsigned.apk" "$dir/probe.apk"
# The emulator is a separately installed SDK only for test, not production export.
"$adb" start-server
timeout 90 "$adb" wait-for-device
"$adb" shell getprop sys.boot_completed
"$adb" shell wm size 720x1280
"$adb" shell wm density 240
"$adb" shell settings put global window_animation_scale 0
"$adb" shell settings put global transition_animation_scale 0
"$adb" shell settings put global animator_duration_scale 0
"$adb" logcat -c
"$adb" install "$dir/probe.apk"
package=org.citychronicle.firstday
"$adb" shell monkey -p "$package" -c android.intent.category.LAUNCHER 1
for i in {1..90}; do
 "$adb" logcat -d > "$dir/logcat.txt"
 grep -q 'INSTALL_QA READY' "$dir/logcat.txt" && break
 sleep 2
done
grep 'INSTALL_QA READY' "$dir/logcat.txt"
# Button is centered in the test-only viewport; use reported actual rectangle.
read -r x y < <(python - "$dir/logcat.txt" <<'PY'
import re,sys
s=open(sys.argv[1]).read()
m=re.search(r'INSTALL_QA READY rect=\[P: \(([-.\d]+), ([-.\d]+)\), S: \(([-.\d]+), ([-.\d]+)\)\] viewport=\(([-.\d]+), ([-.\d]+)\)',s)
if not m: raise SystemExit("Button rectangle unavailable")
x,y,w,h,vw,vh=map(float,m.groups())
print(round((x+w/2)*720/vw),round((y+h/2)*1280/vh))
PY
)
"$adb" shell input tap "$x" "$y"
sleep 4
"$adb" shell dumpsys activity activities > "$dir/permission-activity.txt"
"$adb" logcat -d > "$dir/logcat.txt"
grep 'INSTALL_QA REPORT' "$dir/logcat.txt" | tail -8 || true
grep -E 'mResumedActivity|topResumedActivity' "$dir/permission-activity.txt" | tail -5 || true
# Assert the actual unknown-source settings Activity opened.
if ! grep -E 'mResumedActivity|topResumedActivity' "$dir/permission-activity.txt" | grep -q 'com.android.settings'; then
 echo "FAIL permission settings did not open"; exit 12
fi
# Simulate authorized permission for this disposable emulator only, then return.
"$adb" shell appops set "$package" REQUEST_INSTALL_PACKAGES allow
"$adb" shell input keyevent KEYCODE_BACK
sleep 2
"$adb" shell input tap "$x" "$y"
sleep 6
"$adb" shell dumpsys activity activities > "$dir/installer-activity.txt"
"$adb" logcat -d > "$dir/logcat.txt"
grep 'INSTALL_QA REPORT' "$dir/logcat.txt" | tail -10 || true
grep -E 'mResumedActivity|topResumedActivity' "$dir/installer-activity.txt" | tail -5 || true
# Do not treat dispatch callback alone as success: require Android installer UI.
if ! grep -E 'mResumedActivity|topResumedActivity' "$dir/installer-activity.txt" | grep -Eqi 'packageinstaller|permissioncontroller'; then
 echo "FAIL actual Package Installer is not foreground"; exit 13
fi
# A fresh emulator can overlay its first-use immersive-mode tutorial over the
# installer. Dismiss only that exact Android system tutorial, then require the
# actual package install/update confirmation from the Package Installer.
confirmed=0
for n in {1..10}; do
 "$adb" shell uiautomator dump /sdcard/cc-install.xml
 "$adb" pull /sdcard/cc-install.xml "$dir/install.xml"
 python - "$dir/install.xml" > "$dir/tap.txt" <<'PY'
import sys,re,xml.etree.ElementTree as ET
nodes=list(ET.parse(sys.argv[1]).iter("node"))
for node in nodes:
    text=node.get("text","").strip().lower()
    pkg=node.get("package","")
    kind=None
    if pkg=="android" and text=="got it" and any(n.get("resource-id")=="android:id/immersive_cling_title" for n in nodes):
        kind="tutorial"
    elif ("packageinstaller" in pkg or "permissioncontroller" in pkg) and text in ("install","update") and node.get("enabled")=="true":
        kind="install"
    if kind:
        x1,y1,x2,y2=map(int,re.findall(r"\d+",node.get("bounds","")))
        print(kind,(x1+x2)//2,(y1+y2)//2)
        break
else: print("wait 0 0")
PY
 read -r kind ix iy < "$dir/tap.txt"
 if [[ "$kind" == tutorial ]]; then
  echo "Dismiss first-run Android immersive tutorial"
  "$adb" shell input tap "$ix" "$iy"
 elif [[ "$kind" == install ]]; then
  echo "Confirmed actual Android Package Installer update button"
  "$adb" shell input tap "$ix" "$iy"
  confirmed=1
  break
 fi
 sleep 2
done
if [[ "$confirmed" != 1 ]]; then echo "FAIL Install confirmation button missing"; cat "$dir/install.xml"; exit 13; fi
for i in {1..60}; do
 if "$adb" shell dumpsys package "$package" | grep -q 'versionCode=101 '; then
  echo "PASS actual Android installer UI and same-certificate upgrade 100 -> 101"; exit 0
 fi
 sleep 2
done
echo "FAIL confirmed upgrade did not reach version 101"; exit 14
