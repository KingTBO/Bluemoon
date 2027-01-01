# Shared kit for the hero paintings. One family: Today's sky, one disc, one bold motif across it, a low band of land.
# Frame 393x490; on the group page the sheet covers everything under y=326, the title stands at x<110, y 40..240.
import math, random
SKY={'night':['#181C1D','#181C1D','#1E2125'],'dusk':['#181C1D','#4F4064','#986254'],'sunrise':['#9DB4D8','#CCB2A5','#F3B07C'],'day':['#5084B0','#92ABC4','#9BB1C7']}
DISC={'night':('#FFF8DC','#F5D07E',('#FFE9A8',.42,1.65),True),'dusk':('#FFE3A6','#FF9E52',('#FFB56B',.5,2.2),False),'sunrise':('#FFF1C4','#FFB95E',('#FFE2A8',.7,2.3),False),'day':('#FFFDF0','#FFE9A6',('#FFF6D8',.75,2.4),False)}
MUL={'day':((1,1,1),None,0),'sunrise':((1,.92,.86),(.95,.69,.49),.10),'dusk':((.70,.57,.74),(.31,.25,.39),.12),'night':((.36,.43,.74),(.09,.11,.12),.08)}
INK={'day':'#1C2140','sunrise':'#2B2446','dusk':'#1B1733','night':'#0D1128'}
RIM={'day':('#93A2CC',.34),'sunrise':('#F9CDA6',.5),'dusk':('#E9A07E',.45),'night':('#7485C2',.6)}
CX,CY,R=238,196,104
TIMES=['night','dusk','sunrise','day']
def h2r(h): h=h.lstrip('#'); return [int(h[i:i+2],16)/255 for i in (0,2,4)]
def r2h(r): return '#%02X%02X%02X'%tuple(max(0,min(255,round(v*255))) for v in r)
def tone(h,t,keep=0):
    m,to,k=MUL[t]; c=h2r(h); d=[c[i]*m[i] for i in range(3)]
    if to: d=[d[i]+(to[i]-d[i])*k for i in range(3)]
    return r2h([c[i]*keep+d[i]*(1-keep) for i in range(3)])
def mix(a,b,u): A,B=h2r(a),h2r(b); return r2h([A[i]+(B[i]-A[i])*u for i in range(3)])
DEFS='''<filter id="rough" x="-5%" y="-5%" width="110%" height="110%"><feTurbulence type="fractalNoise" baseFrequency=".035" numOctaves="3" seed="4"/><feDisplacementMap in="SourceGraphic" scale="5"/></filter>
<filter id="rough2" x="-5%" y="-5%" width="110%" height="110%"><feTurbulence type="fractalNoise" baseFrequency=".09" numOctaves="2" seed="9"/><feDisplacementMap in="SourceGraphic" scale="2.4"/></filter>
<filter id="rough3" x="-5%" y="-5%" width="110%" height="110%"><feTurbulence type="fractalNoise" baseFrequency=".06" numOctaves="2" seed="2"/><feDisplacementMap in="SourceGraphic" scale="1.3"/></filter>
<filter id="soft" x="-30%" y="-30%" width="160%" height="160%"><feGaussianBlur stdDeviation="2.2"/></filter>'''
def grad(i,a,b,x2=0,y2=1): return f'<linearGradient id="{i}" x1="0" y1="0" x2="{x2}" y2="{y2}"><stop offset="0" stop-color="{a}"/><stop offset="1" stop-color="{b}"/></linearGradient>'
def frame(t,body,extra=''):
    s=SKY[t]
    return f'''<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 393 490" width="393" height="490"><defs>
<linearGradient id="sky" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="{s[0]}"/><stop offset=".55" stop-color="{s[1]}"/><stop offset="1" stop-color="{s[2]}"/></linearGradient>{DEFS}{extra}</defs>
<rect width="393" height="490" fill="url(#sky)"/><g transform="translate(0 30)">{body}</g></svg>'''
import os,base64
REAL=os.environ.get('REAL','')
OUT={'1':'art5','2':'art6'}.get(REAL,'art3')
_B={}
def _uri(n):
    if n not in _B: _B[n]='data:image/jpeg;base64,'+base64.b64encode(open(f'real/{n}.jpg','rb').read()).decode()
    return _B[n]
# the app's own NASA Moon (night) and Sun (dusk, sunrise, day) in place of the painted disc
HALO2={'night':('#DDE6FF',.34,1.75),'dusk':('#FFA45A',.5,2.1),'sunrise':('#FFD9A0',.65,2.2),'day':('#FFF1CC',.7,2.3)}
def disc_real(t,cx=CX,cy=CY,r=R):
    hc,ho,hk=HALO2[t]; n=('moon' if t=='night' else 'sun') if REAL=='1' else ('moon2' if t=='night' else 'sun-'+t)
    if REAL=='2' and t=='night': hc='#FFEFC8'
    return f'''<radialGradient id="halo" gradientUnits="userSpaceOnUse" cx="{cx}" cy="{cy}" r="{r*hk}"><stop offset="0" stop-color="{hc}" stop-opacity="{ho}"/><stop offset=".5" stop-color="{hc}" stop-opacity="{ho*.3:.2f}"/><stop offset="1" stop-color="{hc}" stop-opacity="0"/></radialGradient>
<clipPath id="rd"><circle cx="{cx}" cy="{cy}" r="{r}"/></clipPath>
<circle cx="{cx}" cy="{cy}" r="{r*hk}" fill="url(#halo)"/><image href="{_uri(n)}" x="{cx-r}" y="{cy-r}" width="{2*r}" height="{2*r}" clip-path="url(#rd)" preserveAspectRatio="none"/>'''
def disc(t,cx=CX,cy=CY,r=R):
    if REAL: return disc_real(t,cx,cy,r)
    a,b,(hc,ho,hk),cr=DISC[t]
    c=f'<g fill="#E7BF6C" opacity=".42"><circle cx="{cx-r*.4}" cy="{cy-r*.35}" r="{r*.19}"/><circle cx="{cx+r*.23}" cy="{cy+r*.29}" r="{r*.26}"/><circle cx="{cx-r*.23}" cy="{cy+r*.54}" r="{r*.1}"/><circle cx="{cx+r*.42}" cy="{cy-r*.44}" r="{r*.1}"/><circle cx="{cx-r*.6}" cy="{cy+r*.17}" r="{r*.08}"/></g>' if cr else ''
    return f'''<radialGradient id="halo" gradientUnits="userSpaceOnUse" cx="{cx}" cy="{cy}" r="{r*hk}"><stop offset="0" stop-color="{hc}" stop-opacity="{ho}"/><stop offset=".5" stop-color="{hc}" stop-opacity="{ho*.3:.2f}"/><stop offset="1" stop-color="{hc}" stop-opacity="0"/></radialGradient>
<linearGradient id="dg" x1=".2" y1="0" x2=".8" y2="1"><stop offset="0" stop-color="{a}"/><stop offset="1" stop-color="{b}"/></linearGradient>
<circle cx="{cx}" cy="{cy}" r="{r*hk}" fill="url(#halo)"/><g filter="url(#rough2)"><circle cx="{cx}" cy="{cy}" r="{r}" fill="url(#dg)"/>{c}</g>'''
def stars(t,seed=1,n=16):
    if t not in('night','dusk'): return ''
    R_=random.Random(seed); o=''
    for i in range(n):
        x,y=R_.uniform(8,385),R_.uniform(20,300)
        if math.hypot(x-CX,y-CY)<R+14: continue
        o+=f'<circle cx="{x:.0f}" cy="{y:.0f}" r="{R_.choice([.7,.8,.9,1.1]):.1f}"/>'
    return f'<g fill="#fff" opacity="{.9 if t=="night" else .6}">{o}</g>'
def cr(pts,n=10):
    P=[pts[0]]+list(pts)+[pts[-1]]; out=[]
    for i in range(1,len(P)-2):
        p0,p1,p2,p3=P[i-1],P[i],P[i+1],P[i+2]
        for k in range(n):
            u=k/n; u2=u*u; u3=u2*u
            out.append(tuple(.5*((2*p1[j])+(-p0[j]+p2[j])*u+(2*p0[j]-5*p1[j]+4*p2[j]-p3[j])*u2+(-p0[j]+3*p1[j]-3*p2[j]+p3[j])*u3) for j in (0,1)))
    out.append(tuple(pts[-1])); return out
def along(pts,u,n=10):
    P=cr(pts,n); i=min(int(u*(len(P)-1)),len(P)-2); a,b=P[i],P[i+1]
    return a[0],a[1],math.degrees(math.atan2(b[1]-a[1],b[0]-a[0]))
def brush(pts,w0,w1,col,lift=0,scale=1,op=1,n=10,ease=1.0):
    P=cr(pts,n); m=len(P); L=[];Q=[]
    for i,(x,y) in enumerate(P):
        a=P[max(i-1,0)]; b=P[min(i+1,m-1)]; dx,dy=b[0]-a[0],b[1]-a[1]; d=math.hypot(dx,dy) or 1; nx,ny=-dy/d,dx/d
        w=w0+(w1-w0)*(i/(m-1))**ease; yy=y-w*lift; h=w*scale/2
        L.append((x+nx*h,yy+ny*h)); Q.append((x-nx*h,yy-ny*h))
    return '<path d="M'+' L'.join(f'{x:.1f} {y:.1f}' for x,y in L+Q[::-1])+f'Z" fill="{col}" opacity="{op}"/>'
def bough(t,pts,w0,w1,rim=True,snow=False,ease=1.0):
    o=brush(pts,w0,w1,INK[t],ease=ease)
    if snow: o+=brush(pts,w0,w1,tone('#FFFFFF',t,.8),lift=.34,scale=.5,ease=ease)
    elif rim: o+=brush(pts,w0,w1,RIM[t][0],lift=.3,scale=.26,op=RIM[t][1],ease=ease)
    return o
def leaf(x,y,L,W,ang,col,rib=None,bend=0):
    o=f'<path d="M0 0 Q{L*.45:.1f} {-W+bend:.1f} {L} {bend:.1f} Q{L*.45:.1f} {W+bend:.1f} 0 0Z" fill="{col}"/>'
    if rib: o+=f'<path d="M0 0 Q{L*.5:.1f} {bend*.6:.1f} {L*.94:.1f} {bend:.1f}" stroke="{rib}" stroke-width=".8" fill="none"/>'
    return f'<g transform="translate({x:.1f} {y:.1f}) rotate({ang:.0f})">{o}</g>'
def petals(x,y,n,d,pr,col,rot=0,center=None,cr_=None,dots=None):
    o=''.join(f'<circle cx="{x+d*math.cos(math.radians(rot+360*i/n)):.1f}" cy="{y+d*math.sin(math.radians(rot+360*i/n)):.1f}" r="{pr}" fill="{col}"/>' for i in range(n))
    if center: o+=f'<circle cx="{x:.1f}" cy="{y:.1f}" r="{cr_ or pr*.55}" fill="{center}"/>'
    if dots: o+=''.join(f'<circle cx="{x+d*.75*math.cos(math.radians(rot+36+360*i/n)):.1f}" cy="{y+d*.75*math.sin(math.radians(rot+36+360*i/n)):.1f}" r=".8" fill="{dots}"/>' for i in range(n))
    return o
def rays(x,y,n,L,W,col,rot=0,spread=360,rib=None):
    return ''.join(leaf(x,y,L,W,rot+spread*i/max(n-(0 if spread==360 else 1),1),col,rib) for i in range(n))
def flakes(t,n=26,seed=3,big=2.4):
    R_=random.Random(seed); o=''
    for i in range(n): o+=f'<circle cx="{R_.uniform(4,389):.0f}" cy="{R_.uniform(10,322):.0f}" r="{R_.uniform(.9,big):.1f}"/>'
    return f'<g fill="#fff" opacity="{ {"night":.95,"dusk":.85,"sunrise":.9,"day":.9}[t]}">{o}</g>'
LAND={'winter':('#86A6CC','#6F93BE','#FFFFFF','#4F77A8','#3E6496'),'spring':('#A9CDB6','#8DBBA0','#E6F3D8','#6FA783','#5A946F'),'summer':('#7DB5A2','#62A08C','#CFEBD6','#3E8A74','#2F7763'),'autumn':('#D8B48A','#C69C70','#F7E3C2','#A9744A','#94603A')}
def land(t,season,seed=1):
    a,b,cap,c,d=LAND[season]; R_=random.Random(seed); T=lambda h,k=0: tone(h,t,k)
    ex=grad('far',T(a),T(b))+grad('mid',T(c),T(d))
    if season in('winter','autumn'):
        xs=[-10,44,80,128,170,214,262,312,360,403]; ys=[352,300,326,282,322,298,340,304,342,322]
        ys=[y+R_.uniform(-8,8)+(6 if season=='autumn' else 0) for y in ys]
        far='M'+' L'.join(f'{x} {y:.0f}' for x,y in zip(xs,ys))+' L403 470 L-10 470Z'
        caps=''
        for i in (1,3,5,7):
            x,y=xs[i],ys[i]; caps+=f'M{x} {y:.0f} L{x+40} {y+38:.0f} L{x+18} {y+38:.0f} L{x-4} {y+18:.0f}Z '
        o=f'<path d="{far}" fill="url(#far)"/><path d="{caps}" fill="{T(cap,.55)}" opacity=".88"/>'
        o+=f'<path d="M-10 392 L52 342 L96 370 L150 326 L206 376 L250 352 L300 392 L352 358 L403 390 L403 470 L-10 470Z" fill="url(#mid)"/>'
    else:
        p=[(-10,304)]; x=-10
        while x<403:
            x+=R_.uniform(70,110); p.append((x-R_.uniform(30,50),R_.uniform(256,272))); p.append((x,R_.uniform(292,306)))
        far=f'M{p[0][0]} {p[0][1]}'+''.join(f' Q{p[i][0]:.0f} {p[i][1]:.0f} {p[i+1][0]:.0f} {p[i+1][1]:.0f}' for i in range(1,len(p)-1,2))+' L403 470 L-10 470Z'
        o=f'<path d="{far}" fill="url(#far)"/><path d="M-10 330 C50 300 110 304 168 322 C222 296 290 296 340 318 C366 308 388 308 403 314 L403 470 L-10 470Z" fill="url(#mid)"/>'
    return f'<g filter="url(#rough)">{o}</g>',ex
def blade(pts,W,col,rib=None,veins=0,vc=None,pw=.6):
    P=cr(pts,12); m=len(P); L=[];Q=[]; v=''
    for i,(x,y) in enumerate(P):
        a=P[max(i-1,0)]; b=P[min(i+1,m-1)]; dx,dy=b[0]-a[0],b[1]-a[1]; d=math.hypot(dx,dy) or 1; nx,ny=-dy/d,dx/d; u=i/(m-1)
        h=W/2*math.sin(math.pi*min(1,u*1.02))**pw if 0<u<1 else 0
        L.append((x+nx*h,y+ny*h)); Q.append((x-nx*h,y-ny*h))
        if veins and i%veins==0 and 0<i<m-3:
            j=min(i+3,m-1); (lx,ly),(qx,qy)=(P[j][0]+nx*h*.9,P[j][1]+ny*h*.9),(P[j][0]-nx*h*.9,P[j][1]-ny*h*.9)
            v+=f'<path d="M{lx:.1f} {ly:.1f} L{x:.1f} {y:.1f} L{qx:.1f} {qy:.1f}" stroke="{vc}" stroke-width=".8" fill="none" opacity=".7"/>'
    o='<path d="M'+' L'.join(f'{x:.1f} {y:.1f}' for x,y in L+Q[::-1])+f'Z" fill="{col}"/>'
    if rib: o+='<path d="M'+' L'.join(f'{x:.1f} {y:.1f}' for x,y in P)+f'" stroke="{rib}" stroke-width="1.6" fill="none"/>'
    return o+v
def lobed(x,y,Rr,ang,col,n=5,span=200,k=2.0,p=.7,vein=None,stem=10,stemc=None,extra='',sharp=False):
    pts=[]; tips=[]
    for i in range(n):
        a=(i-(n-1)/2)*span/(n-1); Li=1-.3*abs(i-(n-1)/2)/((n-1)/2); tips.append((a,Li))
    for th in range(-180,181,3):
        r=.24
        for a,Li in tips:
            dd=(th-a)*k
            if abs(dd)<90: r=max(r,Li*((1-abs(dd)/90)**p if sharp else math.cos(math.radians(dd))**p))
        pts.append((math.cos(math.radians(th))*r*Rr,math.sin(math.radians(th))*r*Rr))
    o='<path d="M'+' L'.join(f'{a:.1f} {b:.1f}' for a,b in pts)+f'Z" fill="{col}" {extra}/>'
    if vein: o+=''.join(f'<path d="M0 0 L{math.cos(math.radians(a))*Li*Rr*.86:.1f} {math.sin(math.radians(a))*Li*Rr*.86:.1f}" stroke="{vein}" stroke-width=".8" opacity=".7"/>' for a,Li in tips)
    if stem: o+=f'<path d="M0 0 L{-stem} 0" stroke="{stemc or vein or col}" stroke-width="1.4"/>'
    return f'<g transform="translate({x:.1f} {y:.1f}) rotate({ang:.0f})">{o}</g>'
def save(name,fn):
    for t in TIMES: open(f'{OUT}/{name}-{t}.svg','w').write(fn(t))
def sheet(names,times=('night','day'),out='sheet.html'):
    h='<!doctype html><body style="margin:0;background:#2b2b2b;padding:10px"><style>.t{position:relative;width:393px;height:356px;overflow:hidden;border-radius:6px}.t img{position:absolute;left:0;top:0;width:393px;height:490px}.t .mt{mix-blend-mode:soft-light}.t .gr{opacity:.16}.row{display:flex;gap:8px;margin-bottom:8px}</style><div class="p" data-name="%s" style="width:%dpx">'%(out.replace('.html',''),len(names)*401)
    for t in times:
        h+='<div class="row">'+''.join(f'<div class="t"><img src="{OUT}/{n}-{t}.svg"><img class="mt" src="art/mottle.png" style="opacity:{.5 if t in("night","dusk") else .32}"><img class="gr" src="art/grain.png"></div>' for n in names)+'</div>'
    open(out,'w').write(h+'</div></body>')
