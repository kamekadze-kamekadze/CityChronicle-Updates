#!/usr/bin/env bash
set -eu -o pipefail
here="$(cd "$(dirname "$0")/.." && pwd)"
: "${UNITY_EDITOR:?provide an existing licensed Unity 6000.3.31f1 with Android build support; this script does not install or activate Unity}"
: "${1:?path to reviewed capture-input directory}"
test -x "$UNITY_EDITOR"
cd "$here"
python3 -m unittest discover -s tools
python3 tools/gate.py "$1" --stage
# Never replace files, modify the Godot build or invoke its release workflow.
export CITY050_STAGE_SHA256="$(sha256sum Assets/LabInputs/stage-receipt.json | cut -d' ' -f1)"
export CITY050_LAB_REVISION="$(git rev-parse HEAD)"
test -z "$(git status --porcelain --untracked-files=normal -- .)" || { echo "Uncommitted project source; refusing misleading provenance"; exit 1; }
"$UNITY_EDITOR" -batchmode -nographics -quit -buildTarget Android -projectPath "$here" -executeMethod City050.Lab.Editor.LabBuild.PrepareReviewedAndroid -logFile "$here/private-prepare.log"
"$UNITY_EDITOR" -batchmode -nographics -quit -buildTarget Android -projectPath "$here" -executeMethod City050.Lab.Editor.LabBuild.Build -logFile "$here/private-build.log"
test -s "$here/Builds/CityChronicle-050-UnityLab.apk"
sha256sum "$here/Builds/CityChronicle-050-UnityLab.apk"
