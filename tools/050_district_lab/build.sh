#!/usr/bin/env bash
# Read-only checkout -> disposable staged project -> isolated, signed lab APK.
# No release credentials, no production updater manifest, no remote operation.
set -euo pipefail
umask 077
export PYTHONDONTWRITEBYTECODE=1
root="$(cd "$(dirname "$0")/../.." && pwd)"; out="$(realpath -m "${1:?output directory}")"
godot="${GODOT_BIN:?set pinned Godot binary}"; sdk="${ANDROID_HOME:?}"; bt="$sdk/build-tools/36.0.0"
java="${JAVA_HOME:?}"; tool="$root/tools/050_district_lab"
"$godot" --version | grep -E '^4\.7\.2\.stable\.official\.'
git -C "$root" rev-parse --verify HEAD >/dev/null
base=f26bf72a1bbe7196fbb36dcb94c475a7cb58021f
git -C "$root" diff --exit-code "$base" HEAD -- src ':!src/new_city_050' update.json update-v2.json CityChronicle.apk .github/citychronicle-release-request.json .github/workflows/citychronicle-android-release.yml tools/release_ci >/dev/null
commit="$(git -C "$root" rev-parse HEAD)"
test -z "$(git -C "$root" status --porcelain -- src tools/050_district_lab)" || { echo "Build requires committed diagnostic sources"; exit 2; }
tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
proj="$tmp/project"
mkdir -p "$proj" "$out" "$tmp/xdgconfig/godot"
# Export only committed src: no developer saves, caches or untracked files.
git -C "$root" archive --format=tar HEAD:src | tar -x -C "$proj"
touch "$proj/.district050-staging"; python3 "$tool/stage.py" "$proj" "$commit"
export XDG_CONFIG_HOME="$tmp/xdgconfig" XDG_CACHE_HOME="$tmp/xdgcache" JAVA_HOME="$java" ANDROID_HOME="$sdk" ANDROID_SDK_ROOT="$sdk"
cat > "$XDG_CONFIG_HOME/godot/editor_settings-4.7.tres" <<CONFIG
[gd_resource type="EditorSettings" format=3]
[resource]
export/android/java_sdk_path = "$java"
export/android/android_sdk_path = "$sdk"
CONFIG
run_logged(){ local file="$1"; shift; if ! timeout 900 "$@" >"$out/$file" 2>&1; then tail -80 "$out/$file"; return 1; fi; if grep -Ei 'SCRIPT ERROR|Parse Error|Compilation failed|^ERROR:' "$out/$file"; then return 1; fi; }
run_logged import.log "$godot" --headless --editor --path "$proj" --import
run_logged export.log "$godot" --headless --path "$proj" --export-release 'District 050 Refine' "$tmp/unsigned.apk"
python3 "$tool/apk.py" repair "$tmp/unsigned.apk"
"$bt/zipalign" -f -P 16 4 "$tmp/unsigned.apk" "$tmp/aligned.apk"
# Fresh per-build lab identity; private key never leaves disposable build dir.
openssl rand -hex 32 > "$tmp/pass"
"$java/bin/keytool" -genkeypair -keystore "$tmp/lab.p12" -storetype PKCS12 -storepass:file "$tmp/pass" -alias lab -keyalg RSA -keysize 3072 -validity 365 -dname 'CN=CityChronicle Offline District 050 Refine'
apk="$tmp/CityChronicle-District050Refine.apk"
"$bt/apksigner" sign --ks "$tmp/lab.p12" --ks-pass "file:$tmp/pass" --out "$apk" "$tmp/aligned.apk"
python3 "$tool/apk.py" verify "$apk" --build-tools "$bt" --commit "$commit" > "$tmp/verification.json"
cat "$tmp/verification.json"
cp "$tmp/verification.json" "$out/verification.json"
cp "$apk" "$out/CityChronicle-District050Refine.apk"
