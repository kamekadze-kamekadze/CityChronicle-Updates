#!/usr/bin/env bash
# Separate trusted main-only job, no signing secrets. Never execute new candidate code.
set -euo pipefail
export ANDROID_HOME="$RUNNER_TEMP/citychronicle-android-sdk"
export ANDROID_SDK_ROOT="$ANDROID_HOME"
trusted="$(realpath "$1")"; signed="$(realpath "$2")"
cd "$trusted"; repo="kamekadze-kamekadze/CityChronicle-Updates"
[[ "$GITHUB_REF" == refs/heads/main && "$GITHUB_REPOSITORY" == "$repo" ]]
req="$(python tools/release_ci/request.py .github/citychronicle-release-request.json)"
[[ "$(jq -cS . "$signed/request.json")" == "$(jq -cS . <<<"$req")" ]]
[[ "$(jq -r .mode <<<"$req")" == release ]]
version=$(jq -r .version <<<"$req"); code=$(jq -r .code <<<"$req"); target=$(jq -r .commit <<<"$req")
old_code=$(jq -r .message update-v2.json | jq -r .code); (( code > old_code ))
tag="v$version"; stage="ci/release-$tag"
sha=$(sha256sum "$signed/CityChronicle.apk" | cut -d' ' -f1)
size=$(stat -c %s "$signed/CityChronicle.apk")
jq -er --arg ver "$version" --arg sha "$sha" --argjson code "$code" --argjson size "$size" '.message|fromjson|select(.version==$ver and .sha256==$sha and .code==$code and .size==$size and .delivery=="github_release")' "$signed/update-v2.json" >/dev/null
python tools/release_ci/verify_apk.py "$signed/CityChronicle.apk" "$version" "$code" --signed
git fetch origin main "$target"
[[ "$(git rev-parse origin/main)" == "$GITHUB_SHA" ]]
git checkout -B ci-publish origin/main
base=$(git merge-base HEAD "$target")
# Candidate may not edit the trusted release workflow, channel or historical bridge.
git diff --exit-code "$base" "$target" -- .github tools/release_ci tools/sign_release_manifest_049.py CityChronicle.apk update.json update-v2.json
git config user.name "CityChronicle Release CI"
git config user.email "41898282+github-actions[bot]@users.noreply.github.com"
git merge --no-ff --no-commit "$target"
git diff --cached --exit-code -- .github tools/release_ci tools/sign_release_manifest_049.py CityChronicle.apk update.json update-v2.json
tree=$(git write-tree)
[[ "$(git rev-parse "$tree:src")" == "$(git rev-parse "$target:src")" ]]
# Save old published APK, manifest and actual updater BEFORE changing main.
dir="$RUNNER_TEMP/cc-publish"; mkdir -p "$dir"
python tools/release_ci/previous_release.py "$trusted" "$dir/old.apk"
python tools/release_ci/extract_assets.py "$dir/old.apk" "$dir/old-assets"
cp "$signed/update-v2.json" update-v2.json
git add update-v2.json
git commit -m "Publish verified Android $version (code $code) via v2"
# Prepare immutable release, verify full asset before making it available.
if gh release view "$tag" --repo "$repo" >/dev/null 2>&1; then
 echo "Release tag already exists; stop rather than replace published binaries." >&2; exit 9
fi
gh release create "$tag" --repo "$repo" --draft --target "$target" --title "CityChronicle $version" --notes "Android ARM64, verified package, original certificate, upgrade compatibility. Device performance requires physical acceptance." "$signed/CityChronicle.apk"
mkdir "$dir/draft"; gh release download "$tag" --repo "$repo" --pattern CityChronicle.apk --dir "$dir/draft"
cmp "$dir/draft/CityChronicle.apk" "$signed/CityChronicle.apk"
gh release edit "$tag" --repo "$repo" --draft=false --target "$target"
curl -fLsS --retry 3 "https://github.com/$repo/releases/download/$tag/CityChronicle.apk" -o "$dir/public.apk"
cmp "$dir/public.apk" "$signed/CityChronicle.apk"
# Stage exact candidate manifest on separate public branch and use the actual
# previous APK updater to fetch and validate it. Legacy root bridge untouched.
git push origin "HEAD:refs/heads/$stage"
export XDG_DATA_HOME="$dir/engine-data" XDG_CONFIG_HOME="$dir/engine-config" XDG_CACHE_HOME="$dir/engine-cache"
mkdir -p "$XDG_DATA_HOME" "$XDG_CONFIG_HOME" "$XDG_CACHE_HOME"
tools/release_ci/install_engine.sh "$dir/engine" runtime
godot="$dir/engine/Godot_v4.7.2-stable_linux.x86_64"
for route in "$stage" main; do
  if [[ "$route" == main ]]; then
   git fetch origin main
   [[ "$(git rev-parse origin/main)" == "$GITHUB_SHA" ]]
   git push origin HEAD:refs/heads/main
  fi
  profile="$dir/route-${route//\//-}"
  mkdir -p "$profile/data" "$profile/config" "$profile/cache"
  # Actual prior APK is public and trusted; it receives no token or key.
  env -u GH_TOKEN -u GITHUB_TOKEN XDG_DATA_HOME="$profile/data" XDG_CONFIG_HOME="$profile/config" XDG_CACHE_HOME="$profile/cache" timeout 240 "$godot" --headless --path "$dir/old-assets" --script "$trusted/tools/release_ci/verify_delivery.gd" -- "$route" "$code" "$sha"
done
curl -fsSL "https://raw.githubusercontent.com/$repo/main/update.json?verify=$code" | jq -er '.message|fromjson|select(.code==78)'
echo "PASS primary main, backup Contents API, actual previous updater, signed Release, unchanged legacy bridge."
