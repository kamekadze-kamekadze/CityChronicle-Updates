"""Verify a lab-only package; fix duplicate provider authority BEFORE signing."""
import argparse, copy, hashlib, json, os, re, shutil, struct, subprocess, sys, tempfile, zipfile
from pathlib import Path
sys.path.insert(0, str(Path(__file__).resolve().parents[1]/"release_ci"))
from provider_manifest import inspect, attr, chunks, require, FILE_NAME, STARTUP_NAME, ANDROID_NS
from stage import PACKAGE, LABEL, NAMESPACE, SCENE, VERSION

PROD_CERT = "be96e96c08205be0be69260e998b3d82ad2ad9cfebf200840ead7ab94e366a63"
FILE = PACKAGE + ".fileprovider"
# Same size as .fileprovider, so no binary offsets or AXML chunks are changed.
INIT = PACKAGE + ".initprovider"
DENIED = {"INTERNET","RECORD_AUDIO","REQUEST_INSTALL_PACKAGES","MANAGE_EXTERNAL_STORAGE","WRITE_EXTERNAL_STORAGE","READ_EXTERNAL_STORAGE","QUERY_ALL_PACKAGES"}

def manifest(xml, fix=False):
    strings,_,flags,pos,_,es=inspect(xml)
    def one(tag):
        found=[a for name,a in es if name==tag]
        require(len(found)==1,"expected one "+tag); return found[0]
    require(attr(one("manifest"),"package",None)==PACKAGE and attr(one("manifest"),"sharedUserId") is None,"wrong package or shared UID")
    require(attr(one("application"),"allowBackup") is False,"backup must be off")
    perms={attr(a,"name") for n,a in es if n.startswith("uses-permission")}
    require(not ({'android.permission.'+p for p in DENIED} & perms),"forbidden permission in lab APK")
    providers={attr(a,"name"):a for n,a in es if n=="provider"}
    require(len(providers)==sum(n=="provider" for n,_ in es) and set(providers)=={FILE_NAME,STARTUP_NAME},"unexpected providers")
    f=providers[FILE_NAME]; a=providers[STARTUP_NAME]
    require(attr(f,"authorities")==FILE and attr(f,"exported") is False and attr(a,"exported") is False,"provider isolation")
    if attr(a,"authorities")==INIT or attr(a,"authorities")==PACKAGE+".androidx-startup":
        return xml
    require(fix and attr(a,"authorities")==FILE,"duplicate/invalid startup authority")
    _,raw,kind,index=a[(ANDROID_NS,"authorities")]
    require(kind==3 and raw==index and strings[index]==FILE,"unknown encoding")
    uses=[(n,k) for n,attrs in es for k,(_,r,t,v) in attrs.items() if r==index or (t==3 and v==index)]
    require(uses==[("provider",(ANDROID_NS,"authorities"))],"startup authority is aliased")
    offset=struct.unpack_from("<I",xml,pos+28+4*index)[0]
    start=struct.unpack_from("<I",xml,pos+20)[0]
    require(len(FILE)<128 and len(FILE)==len(INIT),"authority length")
    # UTF-16 length header is 2 bytes, UTF-8 has separate one-byte lengths.
    off=pos+start+offset+2; enc='utf-8' if flags & 0x100 else 'utf-16-le'
    old,new=FILE.encode(enc),INIT.encode(enc);require(xml[off:off+len(old)]==old,"string offset mismatch")
    fixed=xml[:off]+new+xml[off+len(old):]
    require(manifest(fixed)==fixed,"failed fix");return fixed

def repair(apk):
    with zipfile.ZipFile(apk) as z:
        require(len(z.namelist())==len(set(z.namelist())),"duplicate ZIP entries")
        require(not any(re.fullmatch(r"META-INF/[^/]+\.(SF|RSA|DSA|EC)",n,re.I) for n in z.namelist()),"refuse signed APK")
        with apk.open('rb') as f:
            f.seek(max(0,z.start_dir-16));require(f.read(16)!=b"APK Sig Block 42","refuse signed APK")
        old=z.read("AndroidManifest.xml");new=manifest(old,True)
        if old==new:return
        with tempfile.NamedTemporaryFile(prefix="manifest-",suffix=".apk",dir=apk.parent,delete=False) as temp: name=temp.name
        try:
            with zipfile.ZipFile(name,"w") as w:
                for m in z.infolist():
                    k=copy.copy(m)
                    if m.filename=="AndroidManifest.xml":w.writestr(k,new)
                    else:
                        with z.open(m) as r,w.open(k,'w') as dst: shutil.copyfileobj(r,dst,1024*1024)
            with zipfile.ZipFile(name) as w:
                require(z.namelist()==w.namelist(),"ZIP order changed")
                require(all((a.file_size,a.CRC,a.compress_type)==(b.file_size,b.CRC,b.compress_type) for a,b in zip(z.infolist(),w.infolist()) if a.filename!="AndroidManifest.xml"),"unrelated assets changed")
                manifest(w.read("AndroidManifest.xml"))
            os.replace(name,apk)
        finally:
            Path(name).unlink(missing_ok=True)

# Require code and both entry scenes rather than .uid names or dangling remaps.
PACKED_REQUIRED = (
    'new_city_050/district.tscn', 'new_city_050/district.gd', 'new_city_050/district_report.gd', 'new_city_050/internal_size_probe.gd',
    'new_city_050/world_stream.gd','new_city_050/population.gd','new_city_050/transport.gd','new_city_050/cafe_interior.gd','new_city_050/district_art.gd','new_city_050/district_play.gd','new_city_050/population_resources.gd',
    'perf/performance_monitor.gd','perf/android_report_storage.gd',
)
def require_candidates(names,read=lambda _:b""):
    entries=set(names)
    for rel in PACKED_REQUIRED:
        base="assets/"+rel
        if base in entries or (base.endswith(".gd") and base+"c" in entries): continue
        require(base+".remap" in entries, "missing packed implementation: "+rel)
        target=re.search(rb'(?m)^path="res://([^"\r\n]+)"',read(base+".remap"))
        require(target and "assets/"+target.group(1).decode("utf8") in entries, "dangling packed implementation: "+rel)

def verify(apk,bt,sha):
    badging=subprocess.check_output([bt/'aapt2','dump','badging',apk],text=True)
    require(f"package: name='{PACKAGE}' versionCode='85' versionName='{VERSION}'" in badging,'wrong lab package')
    require(f"application-label:'{LABEL}'" in badging,'wrong app label')
    certs=subprocess.check_output([bt/'apksigner','verify','--verbose','--print-certs',apk],text=True)
    cert=re.findall(r'Signer #\d+ certificate SHA-256 digest: ([0-9a-f]{64})',certs)
    require(len(cert)==1 and cert[0]!=PROD_CERT and "Verified using v2 scheme (APK Signature Scheme v2): true" in certs,'not a lab-only v2 signature')
    subprocess.run([bt/'zipalign','-c','-P','16','4',apk],check=True)
    with zipfile.ZipFile(apk) as z:
        manifest(z.read('AndroidManifest.xml'))
        names=z.namelist(); require(len(names)==len(set(names)) and all(not n.startswith('/') and '..' not in Path(n).parts for n in names),"invalid ZIP names")
        require(all(not n.lower().endswith(('.p12','.jks','.keystore','.key','.env')) for n in names),"key material in APK")
        libs=[n for n in names if n.startswith("lib/") and n.endswith(".so")]
        require(any(n.endswith('/libgodot_android.so') for n in libs) and all(n.startswith("lib/arm64-v8a/") for n in libs),"wrong ABI")
        for n in libs:
            d=z.read(n);require(d[:6]==b'\x7fELF\x02\x01' and struct.unpack_from('<H',d,18)[0]==183,"non ARM64 ELF")
            off=struct.unpack_from('<Q',d,32)[0];size,count=struct.unpack_from('<HH',d,54)
            align=[struct.unpack_from('<Q',d,off+i*size+48)[0] for i in range(count) if struct.unpack_from('<I',d,off+i*size)[0]==1]
            require(align and min(align)>=16384,"ELF alignment")
        p=z.read("assets/project.binary")
        for val in ['city_050_district_refine',NAMESPACE,SCENE]:
            require(val.encode() in p,"missing packed project setting: "+val)
        require_candidates(names,z.read)
        ident=json.loads(z.read("assets/build_identity.json"))
        require(ident['source_commit']==sha and ident['kind']=='offline-district050-refine',"wrong source identity")
        require(any(n.startswith('assets/new_city_050/district.tscn') for n in names),"packed lab main scene absent")
        require(not any("park_shadow_tree_" in n or "experimental/" in n for n in names),"unaccepted shadow proxy packed")
    with apk.open('rb') as f: digest=hashlib.file_digest(f,'sha256').hexdigest()
    print(json.dumps(dict(package=PACKAGE,version=VERSION,code=85,source_commit=sha,bytes=apk.stat().st_size,sha256=digest,certificate_sha256=cert[0],abi="arm64-v8a",aligned_16k=True,production_certificate=False),indent=2))
if __name__=="__main__":
    p=argparse.ArgumentParser();p.add_argument("action",choices=['repair','verify']);p.add_argument("apk",type=Path);p.add_argument("--build-tools",type=Path);p.add_argument("--commit")
    a=p.parse_args();repair(a.apk) if a.action=="repair" else verify(a.apk,a.build_tools,a.commit)
