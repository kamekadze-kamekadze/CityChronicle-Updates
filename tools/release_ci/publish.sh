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
report_name="CityChronicle-$version-report.html"
sha=$(sha256sum "$signed/CityChronicle.apk" | cut -d' ' -f1)
size=$(stat -c %s "$signed/CityChronicle.apk")
jq -er --arg ver "$version" --arg sha "$sha" --argjson code "$code" --argjson size "$size" '.message|fromjson|select(.version==$ver and .sha256==$sha and .code==$code and .size==$size and .delivery=="github_release")' "$signed/update-v2.json" >/dev/null
python tools/release_ci/verify_apk.py "$signed/CityChronicle.apk" "$version" "$code" --signed
git fetch origin main "$target"
live_main=$(git rev-parse origin/main)
# Preserve the reviewed report, exact candidate blob, and earlier APK. Do not execute HTML.
dir="$RUNNER_TEMP/cc-publish"; mkdir -p "$dir"
git show "$target:docs/releases/$report_name" | cmp - "$signed/engineering-report.html"
cp "$signed/engineering-report.html" "$dir/$report_name"
python tools/release_ci/previous_release.py "$trusted" "$dir/old.apk"
python tools/release_ci/extract_assets.py "$dir/old.apk" "$dir/old-assets"
# Reconstruct the reviewed merge and stage exact signed manifest BEFORE making release public.
git checkout -B ci-publish "$GITHUB_SHA"
base=$(git merge-base HEAD "$target")
git diff --exit-code "$base" "$target" -- .github tools/release_ci tools/sign_release_manifest_049.py CityChronicle.apk update.json update-v2.json
git config user.name "CityChronicle Release CI"
git config user.email "41898282+github-actions[bot]@users.noreply.github.com"
git merge --no-ff --no-commit "$target"
git diff --cached --exit-code -- .github tools/release_ci tools/sign_release_manifest_049.py CityChronicle.apk update.json update-v2.json
tree=$(git write-tree)
[[ "$(git rev-parse "$tree:src")" == "$(git rev-parse "$target:src")" ]]
cp "$signed/update-v2.json" update-v2.json
git add update-v2.json
expected_tree=$(git write-tree)
stage_exists=0
if existing=$(git ls-remote --exit-code --heads origin "refs/heads/$stage"); then
  stage_exists=1
  git fetch origin "refs/heads/$stage"
  stage_sha=$(git rev-parse FETCH_HEAD)
  [[ "$(git show -s --format=%T "$stage_sha")" == "$expected_tree" ]]
  [[ "$(git show -s --format=%P "$stage_sha")" == "$GITHUB_SHA $target" ]]
  # Only the exact original tree, request parent, and reviewed candidate are resumable.
  git reset --hard "$stage_sha"
else
  rc=$?; [[ "$rc" == 2 ]] || exit "$rc"
  [[ "$live_main" == "$GITHUB_SHA" ]]
  git commit -m "Publish verified Android $version (code $code) via v2"
  stage_sha=$(git rev-parse HEAD)
  git push origin "HEAD:refs/heads/$stage"
fi
if [[ "$live_main" != "$GITHUB_SHA" ]]; then
  [[ "$stage_exists" == 1 ]]
  git merge-base --is-ancestor "$stage_sha" "$live_main"
  git show "$live_main:update-v2.json" | cmp - "$signed/update-v2.json"
  git diff --exit-code "$stage_sha" "$live_main" -- update.json CityChronicle.apk
  echo "Promotion already happened; verify exact live manifest without moving main."
fi
# Recover partial publication only if the preexisting tag is tied to this exact
# candidate, and both assets match byte-for-byte. Never replace an existing asset.
if ! gh release view "$tag" --repo "$repo" > /dev/null 2>&1; then
  gh release create "$tag" --repo "$repo" --draft --target "$target" --title "CityChronicle $version" --notes "Android ARM64, verified package, original certificate, upgrade compatibility. Device performance requires physical acceptance." "$signed/CityChronicle.apk" "$dir/$report_name"
fi
meta=$(gh release view "$tag" --repo "$repo" --json isDraft,targetCommitish)
if [[ "$(jq -r .isDraft <<<"$meta")" == true ]]; then
  [[ "$(jq -r .targetCommitish <<<"$meta")" == "$target" ]]
else
  # Public tag must resolve to the reviewed candidate. Accept lightweight or annotated tags.
  refs=$(git ls-remote --tags origin "refs/tags/$tag" "refs/tags/$tag^{}")
  actual=$(awk -v tag="refs/tags/$tag" '$2==tag {raw=$1} $2==tag"^{}" {peeled=$1} END{print peeled?peeled:raw}' <<<"$refs")
  [[ "$actual" == "$target" ]]
fi
mkdir "$dir/release-check"
gh release download "$tag" --repo "$repo" --pattern CityChronicle.apk --pattern "$report_name" --dir "$dir/release-check"
cmp "$dir/release-check/CityChronicle.apk" "$signed/CityChronicle.apk"
cmp "$dir/release-check/$report_name" "$dir/$report_name"
if [[ "$(jq -r .isDraft <<<"$meta")" == true ]]; then
  gh release edit "$tag" --repo "$repo" --draft=false --target "$target"
fi
# Independently confirm anonymous retrieval of both immutable public assets.
curl -fLsS --retry 3 "https://github.com/$repo/releases/download/$tag/CityChronicle.apk" -o "$dir/public.apk"
cmp "$dir/public.apk" "$signed/CityChronicle.apk"
curl -fLsS --retry 3 "https://github.com/$repo/releases/download/$tag/$report_name" -o "$dir/public-report.html"
cmp "$dir/public-report.html" "$dir/$report_name"
# Fixture uses fresh profiles and deliberately sends primary manifest requests to
# a nonexistent resource in fallback mode, forcing the previous updater to use Contents.
export XDG_DATA_HOME="$dir/engine-data" XDG_CONFIG_HOME="$dir/engine-config" XDG_CACHE_HOME="$dir/engine-cache"
mkdir -p "$XDG_DATA_HOME" "$XDG_CONFIG_HOME" "$XDG_CACHE_HOME"
tools/release_ci/install_engine.sh "$dir/engine" runtime
godot="$dir/engine/Godot_v4.7.2-stable_linux.x86_64"
for route in "$stage" main; do
  if [[ "$route" == main ]]; then
   git fetch origin main
   now=$(git rev-parse origin/main)
   if [[ "$now" == "$GITHUB_SHA" ]]; then
    git push origin "$stage_sha:refs/heads/main"
   else
    git merge-base --is-ancestor "$stage_sha" "$now"
    git show "$now:update-v2.json" | cmp - "$signed/update-v2.json"
    git diff --exit-code "$stage_sha" "$now" -- update.json CityChronicle.apk
   fi
  fi
  for mode in primary fallback; do
    profile="$dir/route-${route//\//-}-$mode"
    mkdir -p "$profile/data" "$profile/config" "$profile/cache"
    env -u GH_TOKEN -u GITHUB_TOKEN XDG_DATA_HOME="$profile/data" XDG_CONFIG_HOME="$profile/config" XDG_CACHE_HOME="$profile/cache" timeout 240 "$godot" --headless --path "$dir/old-assets" --script "$trusted/tools/release_ci/verify_delivery.gd" -- "$route" "$code" "$sha" "$mode"
  done
done
curl -fsSL "https://raw.githubusercontent.com/$repo/main/update.json?verify=$code" | jq -er '.message|fromjson|select(.code==78)'
echo "PASS primary and forced Contents fallback on staging/main, exact signed Release and HTML, unchanged legacy bridge."
