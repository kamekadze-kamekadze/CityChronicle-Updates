"""Local fixture test: real git ancestry, fake network and APK/engine. No GitHub writes."""
import json, hashlib, os, shutil, subprocess, tempfile, unittest
from pathlib import Path

HERE = Path(__file__).resolve().parent
APK=b"fixture APK"; REPORT=b"<!doctype html><html>reviewed</html>"
VERSION="0.4.9.2"; CODE=80; TAG=f"v{VERSION}"
REPORT_NAME=f"CityChronicle-{VERSION}-report.html"

FAKE = r'''#!/usr/bin/env python3
import os, sys, json, shutil, subprocess
from pathlib import Path
root=Path(os.environ["FAKE_RELEASE"])
repo=Path(os.environ["FAKE_BARE"])
argv=sys.argv[1:]
name=Path(sys.argv[0]).name
def val(arg): return argv[argv.index(arg)+1]
def state(): return json.loads((root/"meta").read_text())
if name=="gh":
 cmd=argv[1]; tag=argv[2]
 if cmd=="view":
  if not (root/"meta").exists():sys.exit(1)
  if "--json" in argv: print(json.dumps(state()))
 elif cmd=="create":
  assert subprocess.run(["git","--git-dir",str(repo),"show-ref","--verify","refs/heads/ci/release-"+tag],stdout=subprocess.DEVNULL).returncode==0
  assert not (root/"meta").exists()
  root.mkdir(exist_ok=True)
  (root/"meta").write_text(json.dumps({"isDraft":True,"targetCommitish":val("--target")}))
  for x in argv[-2:]:shutil.copyfile(x,root/Path(x).name)
  (root/"creations").write_text("1")
 elif cmd=="download":
  d=Path(val("--dir"))
  for i,x in enumerate(argv):
   if x=="--pattern":shutil.copyfile(root/argv[i+1],d/argv[i+1])
 elif cmd=="edit":
  s=state(); assert s["isDraft"];s["isDraft"]=False
  (root/"meta").write_text(json.dumps(s))
  subprocess.check_call(["git","--git-dir",str(repo),"update-ref","refs/tags/"+tag,s["targetCommitish"]])
 else: raise ValueError(cmd)
elif name=="curl":
 if "-o" in argv:
  assert not state()["isDraft"]
  url=next(x for x in argv if x.startswith("https://github.com/"))
  shutil.copyfile(root/url.rsplit("/",1)[1],val("-o"))
 else:print(json.dumps({"message":json.dumps({"code":78})}))
elif name.startswith("Godot"):
 route,_,_,mode=argv[-4:]
 is_stage=route.startswith("ci/release-")
 with (root/"delivery-tests").open("a") as f:f.write(route+" "+mode+"\n")
 if is_stage and mode=="fallback" and os.environ.get("FAIL_FALLBACK")=="1":sys.exit(42)
else:raise ValueError(name)
'''

class Fixture(unittest.TestCase):
 def setUp(self):
  self.temp=tempfile.TemporaryDirectory(); self.d=Path(self.temp.name)
  self.bare=self.d/"remote.git"; self.work=self.d/"work";self.rel=self.d/"assets";self.signed=self.d/"signed";self.bin=self.d/"bin"
  self.rel.mkdir();self.signed.mkdir();self.bin.mkdir()
  self.env=dict(os.environ,FAKE_RELEASE=str(self.rel),FAKE_BARE=str(self.bare),GITHUB_REF="refs/heads/main",GITHUB_REPOSITORY="kamekadze-kamekadze/CityChronicle-Updates",PATH=str(self.bin)+":"+os.environ["PATH"])
  for n in ["gh","curl","Godot_v4.7.2-stable_linux.x86_64"]:
   p=self.bin/n;p.write_text(FAKE);p.chmod(0o755)
  self.run_cmd("git","init","--bare",str(self.bare),cwd=self.d)
  self.run_cmd("git","init","-b","main",str(self.work),cwd=self.d)
  self.git("config","user.email","fixture@example.test");self.git("config","user.name","fixture")
  self.git("remote","add","origin",str(self.bare))
  self.write("src/game.txt",b"old")
  self.write("CityChronicle.apk",b"legacy")
  self.write("update.json",b'{"message":"{\"code\":78}"}')
  self.write("update-v2.json",json.dumps({"message":json.dumps({"code":79})}).encode())
  self.write("tools/release_ci/publish.sh",(HERE/"publish.sh").read_bytes())
  self.write("tools/release_ci/request.py",b'import sys;print(open(sys.argv[1]).read())')
  self.write("tools/release_ci/verify_apk.py",b'print("fixture APK checked")')
  self.write("tools/release_ci/previous_release.py",b'import sys;open(sys.argv[2],"wb").write(b"old fixture")')
  self.write("tools/release_ci/extract_assets.py",b'import sys, pathlib;pathlib.Path(sys.argv[2]).mkdir()')
  self.write("tools/release_ci/install_engine.sh",b'#!/bin/bash\nmkdir -p "$1"; cp "$(command -v Godot_v4.7.2-stable_linux.x86_64)" "$1/"\n')
  (self.work/"tools/release_ci/install_engine.sh").chmod(0o755)
  self.git("add",".");self.git("commit","-m","baseline")
  self.git("checkout","-b","candidate")
  self.write("src/game.txt",b"new")
  self.write("docs/releases/"+REPORT_NAME,REPORT)
  self.git("add",".");self.git("commit","-m","candidate")
  self.target=self.git("rev-parse","HEAD").strip()
  self.git("push","origin","candidate")
  self.git("checkout","main")
  req={"mode":"release","commit":self.target,"version":VERSION,"code":CODE}
  self.write(".github/citychronicle-release-request.json",json.dumps(req).encode())
  self.git("add",".");self.git("commit","-m","request")
  self.original=self.git("rev-parse","HEAD").strip();self.env["GITHUB_SHA"]=self.original
  self.git("push","origin","main")
  (self.signed/"request.json").write_text(json.dumps(req))
  (self.signed/"CityChronicle.apk").write_bytes(APK)
  (self.signed/"engineering-report.html").write_bytes(REPORT)
  (self.signed/"update-v2.json").write_text(json.dumps({"message":json.dumps({"code":CODE,"version":VERSION,"sha256":hashlib.sha256(APK).hexdigest(),"size":len(APK),"delivery":"github_release"}),"signature":"fixture"}))
 def tearDown(self):self.temp.cleanup()
 def run_cmd(self,*cmd,cwd=None,env=None,check=True):
  r=subprocess.run(cmd,cwd=cwd or self.work,env=env or self.env,text=True,capture_output=True)
  if check and r.returncode: raise AssertionError(f"{cmd}\n{r.stdout}\n{r.stderr}")
  return r
 def git(self,*args):return self.run_cmd("git",*args).stdout
 def write(self,name,data):
  p=self.work/name;p.parent.mkdir(parents=True,exist_ok=True);p.write_bytes(data)
 def main(self):return self.run_cmd("git","--git-dir",str(self.bare),"rev-parse","refs/heads/main").stdout.strip()
 def publish(self, failure=False):
  # Workflow rerun starts with checkout of the original trigger SHA, not newly published main.
  self.git("checkout","--detach",self.original)
  tmp=Path(tempfile.mkdtemp(dir=self.d))
  env=dict(self.env,RUNNER_TEMP=str(tmp),FAIL_FALLBACK="1" if failure else "0")
  return self.run_cmd("bash","tools/release_ci/publish.sh",str(self.work),str(self.signed),env=env,check=False)
 def test_recovery_before_and_after_promotion(self):
  a=self.publish(failure=True)
  self.assertNotEqual(a.returncode,0,(a.stdout,a.stderr))
  self.assertEqual(self.main(),self.original)
  self.assertFalse(json.loads((self.rel/"meta").read_text())["isDraft"])
  b=self.publish()
  self.assertEqual(b.returncode,0,(b.stdout,b.stderr))
  promoted=self.main();self.assertNotEqual(promoted,self.original)
  c=self.publish()
  self.assertEqual(c.returncode,0,(c.stdout,c.stderr));self.assertEqual(self.main(),promoted)
  self.assertEqual((self.rel/"creations").read_text(),"1")
  self.assertIn("main fallback",(self.rel/"delivery-tests").read_text())
 def test_mismatched_asset_never_replaced(self):
  a=self.publish(failure=True);self.assertNotEqual(a.returncode,0)
  corrupted=b"different";(self.rel/"CityChronicle.apk").write_bytes(corrupted)
  b=self.publish()
  self.assertNotEqual(b.returncode,0)
  self.assertEqual(self.main(),self.original)
  self.assertEqual((self.rel/"CityChronicle.apk").read_bytes(),corrupted)
 def test_unreviewed_report_refused_before_release(self):
  (self.signed/"engineering-report.html").write_bytes(b"different")
  r=self.publish();self.assertNotEqual(r.returncode,0);self.assertEqual(self.main(),self.original)
  self.assertFalse((self.rel/"meta").exists())
class ReportFixture(unittest.TestCase):
 def test_reviewed_report_staging(self):
  from report_asset import stage
  with tempfile.TemporaryDirectory() as t:
   root=Path(t);dest=root/"out.html"
   with self.assertRaises(ValueError):stage(root,VERSION,dest)
   p=root/"docs/releases"/REPORT_NAME;p.parent.mkdir(parents=True);p.write_bytes(REPORT)
   stage(root,VERSION,dest);self.assertEqual(dest.read_bytes(),REPORT)
   p.unlink();p.symlink_to(dest)
   with self.assertRaises(ValueError):stage(root,VERSION,dest)
if __name__=="__main__":unittest.main()
