#!/usr/bin/env bash
set -euo pipefail
# Use exact official SDK packages. Some GitHub hosted images have no sdkmanager
# on PATH; a private per-job SDK avoids dependence on changing runner images.
export ANDROID_HOME="$RUNNER_TEMP/citychronicle-android-sdk"
export ANDROID_SDK_ROOT="$ANDROID_HOME"
export JAVA_HOME="${JAVA_HOME_21_X64:?JDK 21 missing}"
export PATH="$JAVA_HOME/bin:$PATH"
mkdir -p "$ANDROID_HOME/platforms" "$ANDROID_HOME/build-tools"
if [[ -x "$ANDROID_HOME/build-tools/36.0.0/apksigner" && -f "$ANDROID_HOME/platforms/android-36/android.jar" && -x "$ANDROID_HOME/platform-tools/adb" ]]; then exit 0; fi
tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
download(){
 local name="$1" sum="$2"
 curl -fLsS --retry 3 "https://dl.google.com/android/repository/$name" -o "$tmp/$name"
 echo "$sum  $tmp/$name" | sha1sum -c -
}
download platform-36_r02.zip 2c1a80dd4d9f7d0e6dd336ec603d9b5c55a6f576
download build-tools_r36_linux.zip b0b6376977657e8ad9b969bacf4093601da2c6fb
download platform-tools_r37.0.4-linux.zip ea47cb02c83c6194957d618fe62c3d68bccd7f38
unzip -oq "$tmp/platform-36_r02.zip" -d "$ANDROID_HOME/platforms"
unzip -oq "$tmp/build-tools_r36_linux.zip" -d "$ANDROID_HOME/build-tools"
if [[ -d "$ANDROID_HOME/build-tools/android-16" ]]; then mv "$ANDROID_HOME/build-tools/android-16" "$ANDROID_HOME/build-tools/36.0.0"; fi
unzip -oq "$tmp/platform-tools_r37.0.4-linux.zip" -d "$ANDROID_HOME"
test -f "$ANDROID_HOME/platforms/android-36/android.jar"
test -x "$ANDROID_HOME/build-tools/36.0.0/apksigner"
test -x "$ANDROID_HOME/build-tools/36.0.0/zipalign"
test -x "$ANDROID_HOME/platform-tools/adb"
