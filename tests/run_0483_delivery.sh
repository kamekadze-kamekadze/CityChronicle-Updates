#!/usr/bin/env bash
set -euo pipefail
repo=$(cd "$(dirname "$0")/.." && pwd)
engine=$(realpath "${1:?Godot 4.7.2 required}")
release=$(realpath "${2:?Directory with signed APK and manifest}")
mode="${3:-preflight}"
case "$mode" in preflight|live) ;; *) echo 'Expected preflight or live' >&2; exit 2;; esac
test -f "$release/update.json"
test -f "$release/CityChronicle.apk"
python3 - "$release" <<'PYMETA'
import hashlib,json,pathlib,sys
folder=pathlib.Path(sys.argv[1]); apk=folder/'CityChronicle.apk'
try:
    outer=json.loads((folder/'update.json').read_bytes())
    msg=json.loads(outer['message'])
    with apk.open('rb') as f:
        digest=hashlib.file_digest(f,'sha256').hexdigest()
    assert msg['version']=='0.4.8.3' and msg['code']==74
    assert msg['size']==apk.stat().st_size and msg['sha256']==digest
except (OSError, KeyError, TypeError, ValueError, AssertionError):
    raise SystemExit("Local manifest does not match 0.4.8.3 / 74 APK size and SHA-256")
PYMETA
root=$(mktemp -d)
server=''
cleanup() {
  if [[ -n "$server" ]]; then kill "$server" 2>/dev/null || :; fi
  rm -rf "$root"
}
trap cleanup EXIT
if (( $(stat -c '%s' "$release/CityChronicle.apk") > 268435456 )); then
  echo 'The published 0.4.8.2 updater refuses APKs larger than 256 MiB' >&2
  exit 2
fi
git -C "$repo" archive v0.4.8.2 src | tar -x -C "$root"
p="$root/src"
sed -i 's/^config\/name=.*/config\/name="CityChronicle-QA-Update-0483"/' "$p/project.godot"
cp "$repo"/tests/update_delivery_0483.gd "$p/"
export XDG_CACHE_HOME="$root/cache" XDG_CONFIG_HOME="$root/config" XDG_DATA_HOME="$root/data"
mkdir -p "$XDG_CACHE_HOME" "$XDG_CONFIG_HOME" "$XDG_DATA_HOME"
checksum=$(sha256sum "$release/CityChronicle.apk" | cut -d' ' -f1)
run(){
  export XDG_DATA_HOME="$root/data/$1"; mkdir -p "$XDG_DATA_HOME"; local name=$1; shift
  if ! timeout 590 "$engine" --headless --audio-driver Dummy --path "$p" --script res://update_delivery_0483.gd -- "$@" >"$root/$name.log" 2>&1; then cat "$root/$name.log"; return 1; fi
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
import http.server,json,pathlib,sys,urllib.parse,shutil
release=pathlib.Path(sys.argv[1])
class Handler(http.server.BaseHTTPRequestHandler):
 def do_GET(self):
  path=urllib.parse.urlsplit(self.path).path
  match path:
   case '/tampered/update.json':
    outer=json.loads((release/'update.json').read_bytes())
    inner=json.loads(outer['message'])
    inner['version']='0.4.8.3-tampered'
    outer['message']=json.dumps(inner,separators=(',',':'))
    body=json.dumps(outer,separators=(',',':')).encode()
    self.send_response(200); self.send_header('Content-Length',str(len(body))); self.end_headers()
    self.wfile.write(body); return
   case '/primary/update.json'|'/fallback/update.json': file=release/'update.json'
   case '/primary/CityChronicle.apk'|'/missing/CityChronicle.apk': file=release/'CityChronicle.apk'
   case _: self.send_error(404);return
  self.send_response(200); self.send_header('Content-Length',str(file.stat().st_size)); self.end_headers()
  with file.open('rb') as source: shutil.copyfileobj(source,self.wfile)
httpd=http.server.ThreadingHTTPServer(('127.0.0.1',0),Handler)
pathlib.Path(sys.argv[2]).write_text(str(httpd.server_port)); httpd.serve_forever()
PY
server=$!
for i in {1..50}; do test ! -e "$root/port" || break; sleep .1; done
url="http://127.0.0.1:$(cat "$root/port")"
run primary "$url/primary/" "$url/fallback/update.json?ref=main" "$checksum"
run fallback "$url/missing/" "$url/fallback/update.json?ref=main" "$checksum"
run tampered "$url/tampered/" "$url/absent/update.json?ref=main" "$checksum" reject-tampered
