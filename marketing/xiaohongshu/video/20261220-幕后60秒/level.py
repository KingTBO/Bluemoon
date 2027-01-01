import subprocess,numpy as np,sys
src,dst=sys.argv[1],sys.argv[2]
# 片中秒、录音起止（同 film.html 的 VOICE）
V=[[1.2,3.44,8.28],[6.9,9.77,15.11],[12.7,16.29,18.16],[15.8,19.87,21.17],[18.7,22.37,24.45],[21.3,25.72,26.92],[24.3,28.12,29.74],[28.0,30.78,32.85],[33.5,34.25,39.52],[43.0,37.97,40.11]]
sr=48000
raw=subprocess.run(['ffmpeg','-v','error','-i',src,'-f','f32le','-ac','1','-ar',str(sr),'-'],capture_output=True).stdout
x=np.frombuffer(raw,np.float32).copy()
def lvl(seg):
  f=seg[:len(seg)//480*480].reshape(-1,480);r=np.sqrt((f**2).mean(1)+1e-12);db=20*np.log10(r);g=db>db.max()-20
  return 10*np.log10(np.mean(r[g]**2))
segs=[];
for at,a,b in V:
  s=int((at-.12)*sr);e=int((at+b-a+.3)*sr);segs.append((s,e,lvl(x[s:e])))
med=np.median([l for *_,l in segs])
g=np.ones_like(x)
for s,e,l in segs:
  gain=10**((med-l)/20);print(round(l-med,1));g[s:e]=gain
# smooth gain changes (50 ms) so no step
k=int(.05*sr);g=np.convolve(g,np.ones(k)/k,'same')
y=(x*g).astype(np.float32)
subprocess.run(['ffmpeg','-y','-v','error','-f','f32le','-ar',str(sr),'-ac','1','-i','-','-c:a','pcm_s24le',dst],input=y.tobytes())
