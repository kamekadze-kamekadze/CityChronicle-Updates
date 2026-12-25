"""Private build only. Run from the original lab with its Unity installation and capture."""
import hashlib
import os
from pathlib import Path
import re
import shutil
import struct
import subprocess
import sys
from zipfile import ZipFile

PROJECT = Path(__file__).resolve().parents[1]
CAPTURE = PROJECT.parents[2] / "capture"
IMPORT = PROJECT / "Assets/LabImportProbe"
PACKED = IMPORT / "Playable/PackedDistrict.unity"
BUILD = PROJECT / "Builds"
APK = BUILD / "CityChronicle-Unity-Alpha2.apk"


def check_elf(data):
    if data[:6] != b"\x7fELF\x02\x01" or struct.unpack_from("<H", data, 18)[0] != 183:
        raise ValueError("Expected little-endian ARM64 ELF")
    start, = struct.unpack_from("<Q", data, 32)
    size, count = struct.unpack_from("<HH", data, 54)
    segments = [struct.unpack_from("<II6Q", data, start + size*i) for i in range(count)]
    loads = [entry for entry in segments if entry[0] == 1]
    if not loads or any(x[-1] < 16384 or (x[2]-x[3]) % 16384 for x in loads):
        raise ValueError("ELF LOAD segments require 16 KiB alignment")


def verify(apk, tools):
    subprocess.run([tools["apksigner"], "verify", "--verbose", str(apk)], check=True)
    subprocess.run([tools["zipalign"], "-c", "-P", "16", "4", str(apk)], check=True)
    info = subprocess.check_output([tools["aapt"], "dump", "badging", str(apk)]).decode("utf8")
    if not re.search(r"^package: name='org\.citychronicle\.firstday\.unity050lab' versionCode='3' versionName='0\.5\.0\.2'", info):
        raise ValueError("Incorrect lab package or version")
    with ZipFile(apk) as z:
        libs = [name for name in z.namelist() if name.startswith("lib/") and name.endswith(".so")]
        if "lib/arm64-v8a/libil2cpp.so" not in libs or "lib/arm64-v8a/libunity.so" not in libs:
            raise ValueError("Missing Unity IL2CPP libraries")
        for path in libs:
            if not path.startswith("lib/arm64-v8a/"):
                raise ValueError(path)
            check_elf(z.read(path))
    with apk.open("rb") as stream:
        digest = hashlib.sha256()
        for block in iter(lambda: stream.read(1048576), b""):
            digest.update(block)
    print(apk, digest.hexdigest())


def main():
    os.chdir(PROJECT)
    editor = Path(os.getenv("UNITY_EDITOR", ""))
    if not editor.is_file():
        for base in ("C:/Program Files/Unity/Hub/Editor", str(Path.home()/"Unity/Hub/Editor"), "/opt/Unity/Hub/Editor"):
            editor = Path(base)/"6000.3.31f1/Editor"/("Unity.exe" if os.name == "nt" else "Unity")
            if editor.is_file():
                break
    android = editor.parent/"Data/PlaybackEngines/AndroidPlayer"
    tools = {}
    errors = []
    if not editor.is_file() or not android.is_dir():
        errors.append("Unity 6000.3.31f1 + Android Build Support (UNITY_EDITOR)")
    if not PACKED.exists() and not (IMPORT/"Playable/FirstDistrict.unity").exists():
        for path in (CAPTURE/"District050-RenderReplay/bindings.candidate.json", CAPTURE/"exact-labels-472/labels.json"):
            if not path.is_file():
                errors.append(str(path))
    for name in ("aapt", "apksigner", "zipalign"):
        folders = sorted((android/"SDK/build-tools").glob("*"), reverse=True)
        tools[name] = shutil.which(name, path=os.pathsep.join(map(str, folders))) or shutil.which(name)
        if not tools[name]:
            errors.append(name)
    if errors:
        raise SystemExit("Missing build inputs\n" + "\n".join(errors))
    if (android/"OpenJDK/bin").is_dir():
        os.environ["JAVA_HOME"] = str(android/"OpenJDK")
        os.environ["PATH"] = str(android/"OpenJDK/bin")+os.pathsep+os.environ["PATH"]
    BUILD.mkdir(exist_ok=True)

    def run(method, *options):
        log = BUILD/(method+".log")
        subprocess.run([str(editor.resolve()), "-batchmode", *options, "-buildTarget", "Android",
                        "-projectPath", str(PROJECT), "-executeMethod", "City050.Lab.Editor."+method,
                        "-logFile", str(log)], check=True)
        if "6000.3.31f1" not in log.read_text(encoding="utf8", errors="replace"):
            raise SystemExit("Check Unity version in "+str(log))

    if not PACKED.is_file():
        if not (IMPORT/"Playable/FirstDistrict.unity").is_file():
            subprocess.run([sys.executable, "tools/stage_first_playable.py", str(CAPTURE/"District050-RenderReplay"), "."], check=True)
        subprocess.run([sys.executable, "tools/first_playable_image_index.py", str(IMPORT),
                        str(IMPORT/"FirstPlayableInputs/image-index.json")], check=True)
        run("FirstPlayableBuild.Prepare", "-force-vulkan", "-quit")
    previous = APK.stat().st_mtime_ns if APK.exists() else None
    run("SharedTexturePlayer.Build", "-nographics", "-job-worker-count", "2", "-quit")
    if not APK.is_file() or APK.stat().st_mtime_ns == previous:
        raise SystemExit("Fresh APK missing")
    verify(APK, tools)
    run("FirstPlayableSmoke.Run", "-force-vulkan")
    if "FIRST_PLAYABLE_SMOKE_OK" not in (BUILD/"FirstPlayableSmoke.Run.log").read_text(encoding="utf8", errors="replace"):
        raise SystemExit("Smoke test incomplete")


if __name__ == "__main__":
    main()
