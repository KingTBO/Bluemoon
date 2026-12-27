import os, numpy as np, json
from PIL import Image
Image.MAX_IMAGE_PIXELS=None
A=os.environ.get('APP_ASSETS','../../mobile/assets/')
# --- 月亮：NASA 反照率 + 地形，正面，光从左上
N=920; y,x=np.mgrid[0:N,0:N]; X=(x+.5)/N*2-1; Y=(y+.5)/N*2-1; r2=X*X+Y*Y; ok=r2<1; Z=np.sqrt(np.clip(1-r2,0,1))
al=np.asarray(Image.open(A+'moon_albedo_hi.jpg').convert('RGB'),np.float32)/255; re=np.asarray(Image.open(A+'moon_relief_hi.jpg').convert('L'),np.float32)/255
h,w=re.shape; lat=np.arcsin(np.clip(Y,-1,1)); lon=np.arctan2(X,Z); u=(lon/(2*np.pi)+.5)*w; v=(.5-lat/np.pi)*h
def samp(im,u,v):
    u0=np.floor(u).astype(int);v0=np.floor(v).astype(int);fu=u-u0;fv=v-v0
    g=lambda a,b:im[np.clip(b,0,h-1),a%w]
    if im.ndim==3: fu=fu[...,None];fv=fv[...,None]
    return (g(u0,v0)*(1-fu)+g(u0+1,v0)*fu)*(1-fv)+(g(u0,v0+1)*(1-fu)+g(u0+1,v0+1)*fu)*fv
from PIL import ImageFilter
rl=re-np.asarray(Image.fromarray((re*255).astype('uint8')).filter(ImageFilter.GaussianBlur(40)),np.float32)/255
gx=np.roll(rl,-1,1)-np.roll(rl,1,1); gy=np.roll(rl,-1,0)-np.roll(rl,1,0)
sx=samp(gx,u,v); sy=samp(gy,u,v); c=samp(al,u,v)
shade=1+1.5*(sx*.8-sy*.8); c=np.clip(c,0,1)**.80
lum=c*np.clip(shade,.35,1.8)[...,None]; lum/=np.percentile(lum[ok],97); lum*=(.72+.28*Z**.5)[...,None]
lum=np.clip(lum*np.array([1.02,.985,.93]),0,1.0)**.80
a=np.clip((1-np.sqrt(r2))*N/2+.5,0,1)
Image.fromarray((np.dstack([lum,a])*255).astype('uint8')).save('assets/moon.png')
# --- 团队图标的两条轮廓，存成极坐标半径
im=np.asarray(Image.open(A+'../design/icon.png').convert('RGB'),float)
blue=im[760,500]; paper=im[20,20]; m=(np.abs(im-paper).sum(2)/np.abs(blue-paper).sum())
def bl(px,py):
    x0=int(px);y0=int(py);f=px-x0;g=py-y0; return (m[y0,x0]*(1-f)+m[y0,x0+1]*f)*(1-g)+(m[y0+1,x0]*(1-f)+m[y0+1,x0+1]*f)*g
yy,xx=np.where(m>.5); oc=((xx.min()+xx.max())/2,(yy.min()+yy.max())/2); ic=(535,440)
def ray(c,want_first,n=720):
    out=[]
    for i in range(n):
        t=2*np.pi*i/n; d=np.arange(0,480,.5); s=np.array([bl(c[0]+q*np.cos(t),c[1]+q*np.sin(t)) for q in d])
        out.append(float(d[np.argmax(s>.5)] if want_first else d[len(s)-1-np.argmax(s[::-1]>.5)]))
    return [round(z,1) for z in out]
J=dict(oc=oc,ic=ic,outer=ray(oc,False),inner=ray(ic,True),blue='#%02x%02x%02x'%tuple(int(z) for z in blue),paper='#%02x%02x%02x'%tuple(int(z) for z in paper))
json.dump(J,open('assets/logo.json','w')); print(J['oc'],J['blue'],J['paper'],min(J['inner']),max(J['inner']),min(J['outer']),max(J['outer']))

# --- 太阳：NASA SDO 图
su=np.asarray(Image.open(A+'sun_hi.jpg').convert('RGB'),np.float32)/255
S=samp(su,u,v); q=np.clip((S.mean(2)-.12)/.62,0,1); R=np.array([[.62,.20,.02],[.93,.45,.06],[1,.70,.22],[1,.96,.74]],np.float32); i=np.clip((q*3).astype(int),0,2); t=(q*3-i)[...,None]; S=R[i]*(1-t)+R[i+1]*t; S*=(.62+.38*Z**.6)[...,None]; S=np.clip(S*1.12,0,1)
Image.fromarray((np.dstack([S,a])*255).astype('uint8')).save('assets/sun.png')
