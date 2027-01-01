from kit import *
def drop(x,y,s,c,op=.92): return f'<g transform="translate({x:.1f} {y:.1f}) scale({s})"><path d="M0 -6 C3.4 0 4.6 3 0 6.4 C-4.6 3 -3.4 0 0 -6Z" fill="{c}" opacity="{op}"/><circle cx="-1.2" cy="2" r="1" fill="#fff" opacity=".9"/></g>'
# 立春 迎春花: winter jasmine, the flower that "welcomes spring"
def lichun(t):
    T=lambda h,k=0: tone(h,t,k); g,ex=land(t,'spring',1); b=stars(t,1)+disc(t)+g; R_=random.Random(3)
    st=T('#5E9C50',.55); ye=T('#F8CB3A',.72); ye2=T('#F2A922',.72); o=''
    S=[[(400,112),(336,100),(270,140),(222,208),(204,278)],[(400,136),(344,134),(296,180),(268,248),(262,308)],[(400,92),(322,82),(246,100),(186,160),(158,226)],[(400,160),(358,170),(330,216),(320,278),(322,318)],[(400,184),(378,206),(366,252),(368,302)],[(336,100),(304,88),(262,90),(220,108)]]
    for s in S: o+=brush(s,4.2,1.8,st)
    f=''
    for s in S:
        for k in range(11):
            u=.14+k*.08+R_.uniform(-.02,.02); x,y,a=along(s,min(u,.99)); sd=1 if k%2 else -1; x+=sd*R_.uniform(3,7); y+=R_.uniform(-3,3)
            if R_.random()<.72: f+=rays(x,y,6,9.6,3.9,ye,R_.uniform(0,60))+f'<circle cx="{x:.1f}" cy="{y:.1f}" r="2.1" fill="{ye2}"/>'
            else: f+=leaf(x,y,8,2.6,a+sd*50,ye2)
    b+=f'<g filter="url(#rough3)">{o}{f}</g>'
    return frame(t,b,ex)
# 雨水: rain on a branch that is about to leaf
def yushui(t):
    T=lambda h,k=0: tone(h,t,k); g,ex=land(t,'spring',2); b=stars(t,2,8)+disc(t)+g; R_=random.Random(6)
    gr=T('#A8D65E',.6); dr=T('#E4F3FF',.8); o=bough(t,[(410,112),(340,138),(270,128),(200,166),(136,150)],16,3)
    tw=[[(330,138),(300,96),(262,76)],[(262,130),(240,182),(204,214)],[(356,132),(372,176),(364,222)],[(210,160),(190,126),(160,110)]]
    for s in tw: o+=bough(t,s,6,1.6)
    bd=''; dp=''
    for s in tw+[[(410,112),(340,138),(270,128),(200,166),(136,150)]]:
        for u in (.35,.6,.82,.98):
            x,y,a=along(s,u); bd+=leaf(x,y,9,3.4,a-55,gr)+leaf(x,y,8,3,a-120,gr)
        for u in (.3,.55,.8):
            x,y,a=along(s,u)
            if R_.random()<.8: dp+=drop(x+R_.uniform(-3,3),y+R_.uniform(10,16),R_.uniform(.8,1.25),dr)
    rain=''
    for i in range(80):
        x,y=R_.uniform(0,400),R_.uniform(0,330); L=R_.uniform(14,26)
        rain+=f'<path d="M{x:.0f} {y:.0f} l{-L*.22:.1f} {L:.1f}" stroke="#fff" stroke-width="1.1" stroke-linecap="round" opacity="{R_.uniform(.18,.42):.2f}"/>'
    b+=f'<g filter="url(#rough2)">{o}</g><g filter="url(#rough3)">{bd}</g>{dp}{rain}'
    return frame(t,b,ex)
# 惊蛰 桃始华: the peach begins to flower
def jingzhe(t):
    T=lambda h,k=0: tone(h,t,k); g,ex=land(t,'spring',3); b=stars(t,3)+disc(t)+g; R_=random.Random(7)
    pk=T('#F7A3BE',.72); pk2=T('#EE7FA6',.72); dp=T('#D94F80',.7); lf=T('#8FCB5C',.6)
    main=[(140,345),(186,284),(246,240),(296,172),(330,112),(370,84)]
    tw=[[(230,250),(262,262),(300,256)],[(296,172),(250,150),(214,112)],[(318,122),(352,136),(386,128)],[(262,222),(236,196),(196,196)],[(322,124),(300,96),(270,90)]]
    o=bough(t,main,17,3)
    for s in tw: o+=bough(t,s,6,1.6)
    f=''
    for s in tw+[main]:
        for k,u in enumerate((.3,.5,.68,.84,.99) if s is not main else (.32,.45,.6,.74,.86,.95)):
            x,y,a=along(s,u); x+=R_.uniform(-6,6); y+=R_.uniform(-7,5); r=R_.uniform(.85,1.2)
            if R_.random()<.75: f+=petals(x,y,5,4.8*r,4.5*r,pk if R_.random()<.6 else pk2,R_.uniform(0,72),dp,2.4*r,T('#FFE9A8',.8))
            else: f+=f'<circle cx="{x:.1f}" cy="{y:.1f}" r="3.2" fill="{dp}"/>'
            if R_.random()<.5: f+=leaf(x+4,y+3,15,3.6,a+R_.uniform(20,70),lf)
    b+=f'<g filter="url(#rough2)">{o}</g><g filter="url(#rough3)">{f}</g>'
    return frame(t,b,ex)
# 春分 玄鸟至: the swallows are back
def chunfen(t):
    T=lambda h,k=0: tone(h,t,k); g,ex=land(t,'spring',4); b=stars(t,4)+disc(t)+g; R_=random.Random(9)
    ink=INK[t] if t!='night' else '#0B0E20'; wh=T('#F6F0E2',.8); ch=T('#C9573A',.7)
    def swallow(x,y,s,rot):
        return f'''<g transform="translate({x} {y}) rotate({rot}) scale({s})"><path d="M-4 -3 C2 -22 22 -38 48 -44 C32 -28 19 -14 12 -2Z M-4 3 C-2 18 8 34 28 46 C21 28 16 14 12 2Z" fill="{ink}"/>
<path d="M-21 0 C-15 -5.4 2 -5.4 12 -2.4 L42 -13 L23 0 L42 13 L12 2.4 C2 5.4 -15 5.4 -21 0Z" fill="{ink}"/><ellipse cx="-3" cy="1.8" rx="10" ry="2.5" fill="{wh}"/><circle cx="-16.5" cy="1.2" r="2.5" fill="{ch}"/></g>'''
    pk=T('#F9B9CB',.75); pk2=T('#F08DAE',.72); lf=T('#7FBF5E',.6)
    br=[(410,88),(352,106),(300,92),(250,114)]; o=bough(t,br,12,2.4); f=''
    for u in (.2,.38,.55,.72,.9,.99):
        x,y,a=along(br,u)
        for k in range(3):
            dx=R_.uniform(-12,12); L=R_.uniform(16,30); f+=f'<path d="M{x:.1f} {y:.1f} Q{x+dx*.6:.1f} {y+L*.5:.1f} {x+dx:.1f} {y+L:.1f}" stroke="{T("#B8556E",.5)}" stroke-width="1" fill="none"/>'
            f+=petals(x+dx,y+L+3,5,4.2,4.2,pk if k%2 else pk2,R_.uniform(0,72),T('#FFE9A8',.8),1.8)
        f+=leaf(x,y,17,4.6,a-150+R_.uniform(-20,20),lf)+leaf(x,y,15,4.2,a-40+R_.uniform(-20,20),lf)
    pet=''.join(f'<ellipse cx="{R_.uniform(120,380):.0f}" cy="{R_.uniform(120,300):.0f}" rx="3" ry="2" fill="{pk}" transform="rotate({R_.uniform(0,180):.0f})" opacity=".0"/>' for i in range(0))
    b+=f'<g filter="url(#rough2)">{o}</g><g filter="url(#rough3)">{f}{swallow(196,196,1.25,-14)}{swallow(306,246,.9,16)}</g>'
    return frame(t,b,ex)
# 清明 柳: willow in new leaf
def qingming(t):
    T=lambda h,k=0: tone(h,t,k); g,ex=land(t,'spring',5); b=stars(t,5)+disc(t)+g; R_=random.Random(12)
    kk=.86 if t=='night' else .62; lf=T('#C9E86A',kk); lf2=T('#A3D04A',kk); stc=T('#7FA048',.74 if t=='night' else .5)
    main=[(410,86),(352,90),(300,106),(246,88),(190,96),(140,76)]; o=bough(t,main,15,3)
    s=''
    for i,u in enumerate([.1,.17,.25,.32,.4,.47,.55,.62,.7,.78,.86,.94]):
        x0,y0,_=along(main,u); L=[130,206,166,236,190,226,156,212,134,180,116,140][i]; sw=R_.uniform(-18,8); x1,y1=x0+sw,y0+L; cx_,cy_=x0+R_.uniform(-4,8),y0+L*.5
        s+=f'<path d="M{x0:.1f} {y0:.1f} Q{cx_:.1f} {cy_:.1f} {x1:.1f} {y1:.1f}" stroke="{stc}" stroke-width="2.3" fill="none" stroke-linecap="round"/>'
        n=int(L/11)
        for k in range(1,n+1):
            v=k/(n+.4); px=(1-v)**2*x0+2*(1-v)*v*cx_+v*v*x1; py=(1-v)**2*y0+2*(1-v)*v*cy_+v*v*y1; sd=1 if k%2 else -1
            s+=leaf(px,py,13.5*R_.uniform(.8,1.15),3.6,90-sd*R_.uniform(28,46),lf if R_.random()<.65 else lf2)
    b+=f'<g filter="url(#rough2)">{o}</g><g filter="url(#rough3)">{s}</g>'
    return frame(t,b,ex)
# 谷雨 牡丹: the peony opens
def guyu(t):
    T=lambda h,k=0: tone(h,t,k); g,ex=land(t,'spring',6); b=stars(t,6)+disc(t)+g; R_=random.Random(5)
    p1=T('#F9B4CC',.75); p2=T('#F08AB0',.75); p3=T('#E15E93',.75); p4=T('#C9417C',.75); ye=T('#F6C544',.8); gr=T('#3B8A62',.55); gr2=T('#2C7050',.55); stc=T('#3F6F4A',.5)
    def peony(x,y,Rr,rot=0):
        o=petals(x,y,8,Rr*.62,Rr*.44,p1,rot)+petals(x,y,7,Rr*.40,Rr*.38,p2,rot+20)+petals(x,y,6,Rr*.22,Rr*.28,p3,rot+40)+f'<circle cx="{x}" cy="{y}" r="{Rr*.2:.1f}" fill="{p4}"/>'
        o+=''.join(f'<circle cx="{x+math.cos(a)*Rr*.1:.1f}" cy="{y+math.sin(a)*Rr*.1:.1f}" r="1.5" fill="{ye}"/>' for a in [i*math.pi/3 for i in range(6)])+f'<circle cx="{x}" cy="{y}" r="1.5" fill="{ye}"/>'
        return o
    def tri(x,y,ang,s=1,c=gr): s*=1.5; return leaf(x,y,30*s,8*s,ang,c,gr2 if c==gr else gr)+leaf(x,y,24*s,7*s,ang-38,c)+leaf(x,y,24*s,7*s,ang+38,c)
    o=brush([(300,345),(292,270),(250,200)],5,3.4,stc)+brush([(352,345),(350,290),(334,250)],4.4,3,stc)+brush([(262,345),(240,310),(212,280)],3.4,2.4,stc)
    o+=tri(294,296,200,1.2)+tri(290,280,-20,1.1,gr2)+tri(350,310,-30,1.0)+tri(346,300,190,.9,gr2)+tri(240,310,150,1.0,gr2)+tri(276,250,215,.9)+tri(226,296,-60,.8)
    o+=peony(246,176,56,10)+peony(332,234,38,30)
    o+=f'<g transform="translate(210 274) rotate(-30)"><path d="M0 8 C-9 2 -8 -10 0 -14 C8 -10 9 2 0 8Z" fill="{p3}"/><path d="M-7 4 C-5 -4 -2 -6 0 -3 C2 -6 5 -4 7 4 C4 9 -4 9 -7 4Z" fill="{gr}"/></g>'
    b+=f'<g filter="url(#rough3)">{o}</g>'
    return frame(t,b,ex)
W=[('lichun',lichun),('yushui',yushui),('jingzhe',jingzhe),('chunfen',chunfen),('qingming',qingming),('guyu',guyu)]
if __name__=='__main__':
    for n,f in W: save(n,f)
    sheet([n for n,_ in W],out='spring.html'); print('ok')
