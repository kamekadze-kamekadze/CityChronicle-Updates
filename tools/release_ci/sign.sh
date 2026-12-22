#!/usr/bin/env bash
# This job runs only trusted main scripts, never candidate executables.
set -euo pipefail
export ANDROID_HOME="$RUNNER_TEMP/citychronicle-android-sdk"
export ANDROID_SDK_ROOT="$ANDROID_HOME"
umask 077
trusted="$(realpath "$1")"; unsigned="$(realpath "$2")"; out="$(realpath -m "$3")"; mkdir -p "$out"
req="$(python "$trusted/tools/release_ci/request.py" "$trusted/.github/citychronicle-release-request.json")"
[[ "$(jq -cS . "$unsigned/request.json")" == "$(jq -cS . <<<"$req")" ]]
version=$(jq -r .version <<<"$req"); code=$(jq -r .code <<<"$req")
export JAVA_HOME="${JAVA_HOME_21_X64:?}"; export PATH="$JAVA_HOME/bin:$PATH"
sdk="${ANDROID_HOME:?}/build-tools/36.0.0"
secret_dir="$(mktemp -d)"; trap 'rm -rf "$secret_dir"' EXIT
key="$secret_dir/original.p12"; password="$secret_dir/password.txt"
printf '%s' "${CITYCHRONICLE_KEYSTORE_B64:?}" | base64 -d > "$key"
printf '%s' "${CITYCHRONICLE_KEYSTORE_PASSWORD:?}" > "$password"
unset CITYCHRONICLE_KEYSTORE_B64 CITYCHRONICLE_KEYSTORE_PASSWORD
cert=$(openssl pkcs12 -in "$key" -passin "file:$password" -clcerts -nokeys 2>/dev/null | openssl x509 -noout -fingerprint -sha256 | cut -d= -f2 | tr -d : | tr 'A-F' 'a-f')
[[ "$cert" == be96e96c08205be0be69260e998b3d82ad2ad9cfebf200840ead7ab94e366a63 ]]
python "$trusted/tools/release_ci/verify_apk.py" "$unsigned/unsigned.apk" "$version" "$code"
"$sdk/zipalign" -f -P 16 4 "$unsigned/unsigned.apk" "$secret_dir/aligned.apk"
"$sdk/apksigner" sign --ks "$key" --ks-pass "file:$password" --ks-type PKCS12 --ks-key-alias androiddebugkey --out "$out/CityChronicle.apk" "$secret_dir/aligned.apk"
python "$trusted/tools/release_ci/verify_apk.py" "$out/CityChronicle.apk" "$version" "$code" --signed
python "$trusted/tools/sign_release_manifest_049.py" --apk "$out/CityChronicle.apk" --version "$version" --code "$code" --delivery github_release --key "$key" --password-file "$password" --output "$out/update-v2.json"
if [[ "$(jq -r .mode <<<"$req")" == release ]]; then
  test -f "$unsigned/engineering-report.html"
  cp "$unsigned/engineering-report.html" "$out/engineering-report.html"
fi
echo "$req" > "$out/request.json"
echo "Verified original signing certificate and signed manifest; secrets isolated."
