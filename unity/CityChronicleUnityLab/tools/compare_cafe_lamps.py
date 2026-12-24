"""Compare source/Unity cafe local-lamp ablations. All numbers are OUTPUT-referred RGB8, not physical irradiance or FPS."""
import argparse,hashlib,json,math,shutil,subprocess
from pathlib import Path
from compare_preview_png import need,read_png
def read(p):return json.loads(p.read_text(encoding="utf-8-sig"))
def sha(p):return hashlib.sha256(p.read_bytes()).hexdigest()
def rgb(p):
    ff=shutil.which('ffmpeg')
    if not ff:return read_png(p)[0]
    raw=subprocess.check_output([ff,'-v','error','-threads','1','-i',str(p),'-frames:v','1','-f','rawvideo','-pix_fmt','rgb24','-threads','1','-'])
    need(len(raw)==2712*1220*3,"wrong native dimensions");return raw
def effect(on,off):
    n=len(on)//3;sums=[0,0,0];same=changed=0;bins=[0]*511;lum=0.
    for i in range(0,len(on),3):
        r=on[i]-off[i];g=on[i+1]-off[i+1];b=on[i+2]-off[i+2];mx=max(abs(r),abs(g),abs(b));same+=mx==0;changed+=mx>=8
        sums[0]+=r;sums[1]+=g;sums[2]+=b;l=.2126*r+.7152*g+.0722*b;lum+=l;bins[round(l)+255]+=1
    def q(v):
        total=0
        for i,c in enumerate(bins):
            total+=c
            if total>=math.ceil(n*v):return i-255
    return dict(signedMeanRGB=[s/n for s in sums],signedOutputLumaMean=lum/n,medianRoundedLuma=q(.5),p95RoundedLuma=q(.95),pixelsAtLeast8AnyChannel=changed/n,unchangedPixels=same/n)
def compare_dirs(groot,uroot,control,out):
    g=read(groot/'godot-cafe-lamps-aba.json');u=read(uroot/'first_cafe-321-local-lights.json');m=read(uroot/'first_cafe-321.json')
    need(g['restorationMatches'] and g['ablationChangesImage'] and g['renderMethod']=='mobile' and g['driver']=='vulkan' and g['scaling']==1 and g['traceSha256']==u['traceSha256']==m['traceSha256'],'source trace/mode mismatch')
    need(m['nativeGraphAllocationVerified'] and m['repeatedPixelsStable'] and m['cameraTransformVerified'] and m['activeCameraVerified'] and m['graphSamples']==4 and m['graphW']==2712 and m['graphH']==1220,'invalid Unity camera/target')
    gf=g['frames'];uf=u['samples'];need([e['enabledLamps'] for e in uf]==[5,0,5] and [e['activeCafeOmnis'] for e in gf]==[5,0,5],'unexpected light counts')
    need(all(e['tick']==321 and e['target']['cameraTransformVerified'] and e['target']['cameraActiveVerified'] and e['target']['msaaEnum']==2 for e in gf),'wrong source camera/MSAA')
    need(sha(control/'first_cafe-321-source-filmic-candidate.png')==uf[0]['sha256']==uf[2]['sha256']==m['sourceFilmicPngSha256'],'Unity ON differs from original control')
    need(g['pinnedControlSha256']==gf[0]['sha256']==gf[2]['sha256'],'source ON differs from control')
    for e in uf:
        need(e['requestCount']==3 and sha(uroot/e['sourceFilmicPNG'])==e['sha256'] and sha(uroot/e['linearHDR'])==e['linearSha256'],'bad Unity ABA image')
    for e in gf:need(sha(groot/e['png'])==e['sha256'],'bad source ABA image')
    a,b=[rgb(groot/e['png']) for e in gf[:2]];c,d=[rgb(uroot/e['sourceFilmicPNG']) for e in uf[:2]]
    result=dict(scope='same pose, 5 source local lamps A/B/A; display code-value comparison only; not per-pixel radiance, distance proof, heat or FPS',traceSha256=g['traceSha256'],tick=321,godot=effect(a,b),unity=effect(c,d),crossEngineLitMAE=sum(abs(x-y) for x,y in zip(a,c))/len(a),crossEngineWithoutLocalLampsMAE=sum(abs(x-y) for x,y in zip(b,d))/len(b),meanAbsoluteLocalResponseDifference=sum(abs((x-y)-(z-w)) for x,y,z,w in zip(a,b,c,d))/len(a),sourceHDRAvailable=False,unityHDRAvailable=True)
    need(not out.exists(),'will not overwrite evidence');out.write_text(json.dumps(result,indent=2),encoding='utf8')
if __name__=='__main__':
    p=argparse.ArgumentParser()
    for name in ('godot','unity','unityControl','out'):p.add_argument(name,type=Path)
    v=p.parse_args();compare_dirs(v.godot,v.unity,v.unityControl,v.out)
