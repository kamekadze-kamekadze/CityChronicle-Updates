#!/usr/bin/env bash
set -euo pipefail
export JAVA_HOME="${JAVA_HOME_21_X64:?JDK 21 missing}"
export PATH="$JAVA_HOME/bin:$PATH"
sdkmanager --sdk_root="${ANDROID_HOME:?Android SDK missing}" 'platforms;android-36' 'build-tools;36.0.0' 'platform-tools'
test -x "$ANDROID_HOME/build-tools/36.0.0/apksigner"
test -x "$ANDROID_HOME/build-tools/36.0.0/zipalign"
