#!/usr/bin/env bash
set -euo pipefail
repo=$(cd "$(dirname "$0")/.." && pwd)
engine=$(realpath "${1:?Godot 4.7.2 required}")
release=$(realpath "${2:?Directory with signed APK and manifest}")
mode="${3:-preflight}"
root=$(mktemp -d)
git -C "$repo" archive 362efa64e7e2fb379eb0432d64a7bd1b30e2a300 src | tar -x -C "$root"
p="$root/src"
sed -i 's/^config\/name=.*/config\/name="CityChronicle-QA-Update-0463"/' "$p/project.godot"
cp "$repo"/tests/update_delivery_0463.gd "$p/"
export XDG_CACHE_HOME="$root/cache" XDG_CONFIG_HOME="$root/config" XDG_DATA_HOME="$root/data"
mkdir -p "$XDG_CACHE_HOME" "$XDG_CONFIG_HOME" "$XDG_DATA_HOME"
checksum=$(sha256sum "$release/CityChronicle.apk" | cut -d' ' -f1)
run(){
  export XDG_DATA_HOME="$root/data/$1"; mkdir -p "$XDG_DATA_HOME"; local name=$1; shift
  if ! timeout 200 "$engine" --headless --audio-driver Dummy --path "$p" --script res://update_delivery_0463.gd -- "$@" >"$root/$name.log" 2>&1; then cat "$root/$name.log"; return 1; fi
  grep '^PASS' "$root/$name.log"
}
if [ "$mode" = live ]; then
  export CITYCHRONICLE_TEST_HTTPS_PROXY="${https_proxy:-}"
  raw=https://raw.githubusercontent.com/kamekadze-kamekadze/CityChronicle-Updates/main/
  api='https://api.github.com/repos/kamekadze-kamekadze/CityChronicle-Updates/contents/update.json?ref=main'
  run primary "$raw" "$api" "$checksum"
  run fallback "$raw" "$api" "$checksum" check-live-fallback
  exit
fi
python3 - "$release" "$root/port" <<'PY' >"$root/server.log" 2>&1 &
import http.server,pathlib,sys,urllib.parse,shutil
release=pathlib.Path(sys.argv[1])
class Handler(http.server.BaseHTTPRequestHandler):
 def do_GET(self):
  path=urllib.parse.urlsplit(self.path).path
  match path:
   case '/primary/update.json'|'/fallback/update.json': file=release/'update.json'
   case '/primary/CityChronicle.apk'|'/missing/CityChronicle.apk': file=release/'CityChronicle.apk'
   case _: self.send_error(404);return
  self.send_response(200); self.send_header('Content-Length',str(file.stat().st_size)); self.end_headers()
  with file.open('rb') as source: shutil.copyfileobj(source,self.wfile)
httpd=http.server.ThreadingHTTPServer(('127.0.0.1',0),Handler)
pathlib.Path(sys.argv[2]).write_text(str(httpd.server_port)); httpd.serve_forever()
PY
server=$!
trap 'kill "$server" 2>/dev/null || :' EXIT
for i in {1..50}; do test ! -e "$root/port" || break; sleep .1; done
url="http://127.0.0.1:$(cat "$root/port")"
run primary "$url/primary/" "$url/fallback/update.json?ref=main" "$checksum"
run fallback "$url/missing/" "$url/fallback/update.json?ref=main" "$checksum"
