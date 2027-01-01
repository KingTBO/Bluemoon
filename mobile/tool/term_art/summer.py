from kit import *
# 立夏 紫藤: wisteria hangs
def lixia(t):
    T=lambda h,k=0: tone(h,t,k); g,ex=land(t,'summer',1); b=stars(t,1)+disc(t)+g; R_=random.Random(4)
    v=[T(c,.7) for c in ('#7C68C8','#9886DC','#B4A6EC','#D2C8F6')]; lf=T('#6FB86A',.6); lf2=T('#4F9C58',.6)
    main=[(410,84),(340,102),(276,86),(214,106),(146,84)]; o=bough(t,main,15,3); f=''
    for u,L in [(.12,86),(.24,136),(.36,100),(.48,160),(.6,116),(.72,146),(.84,94),(.95,64)]:
        x0,y0,_=along(main,u); sw=R_.uniform(-8,8); n=int(L/6.2)
        for k in range(n):
            q=k/(n-1); r=6.6*(1-q*.66); y=y0+8+q*L; xc=x0+sw*q; wd=13*(1-q)**.8+1.5
            for j in range(3 if q<.75 else 1): f+=f'<circle cx="{xc+R_.uniform(-wd,wd):.1f}" cy="{y+R_.uniform(-2,2):.1f}" r="{r*R_.uniform(.8,1.1):.1f}" fill="{v[min(3,int(q*3.4+R_.uniform(0,.9)))]}"/>'
        for sd in (-1,1):
            for k in range(4): f+=leaf(x0+sd*(8+k*9),y0+4+k*3,13,3.8,(20 if sd>0 else 160)+R_.uniform(-14,14)+k*8*sd,lf if k%2 else lf2)
    b+=f'<g filter="url(#rough2)">{o}</g><g filter="url(#rough3)">{f}</g>'
    return frame(t,b,ex)
# 小满 麦: the wheat ears fill
def xiaoman(t):
    T=lambda h,k=0: tone(h,t,k); g,ex=land(t,'summer',2); b=stars(t,2)+disc(t)+g; R_=random.Random(6)
    c1=T('#D3D472',.68); c2=T('#B7BE56',.68); stc=T('#8FB05A',.6); lf=T('#7FA650',.6); o=''
    S=[[(236,345),(232,262),(214,178)],[(262,345),(266,250),(270,150)],[(292,345),(304,262),(330,178)],[(320,345),(344,280),(378,222)],[(210,345),(196,290),(160,236)],[(276,345),(290,240),(306,146)]]
    for s in S:
        o+=brush(s,3,2,stc); x,y,a=along(s,.99); ar=math.radians(a); dx,dy=math.cos(ar),math.sin(ar)
        x2,y2,a2=along(s,.4); o+=blade([(x2,y2),(x2+30*(1 if dx>0 else -1),y2-26),(x2+64*(1 if dx>0 else -1),y2-8)],7,lf)
        for k in range(9):
            px,py=x+dx*k*6.2,y+dy*k*6.2
            for sd in (-1,1):
                o+=leaf(px,py,10.5,4.2,a+sd*26,c1 if (k+sd)%2 else c2)
                tx,ty=px+math.cos(math.radians(a+sd*26))*10,py+math.sin(math.radians(a+sd*26))*10
                o+=f'<path d="M{tx:.1f} {ty:.1f} L{tx+math.cos(math.radians(a+sd*13))*24:.1f} {ty+math.sin(math.radians(a+sd*13))*24:.1f}" stroke="{c2}" stroke-width=".9"/>'
        o+=leaf(x+dx*54,y+dy*54,12,4,a,c1)
    b+=f'<g filter="url(#rough3)">{o}</g>'
    return frame(t,b,ex)
# 芒种 石榴花: pomegranate blossom, "五月榴花照眼明"
def mangzhong(t):
    T=lambda h,k=0: tone(h,t,k); g,ex=land(t,'summer',3); b=stars(t,3)+disc(t)+g; R_=random.Random(8)
    rd=T('#E5432A',.75); og=T('#FF7A45',.78); og2=T('#FFA066',.78); l1=T('#3F9560',.58); l2=T('#2C7A4C',.58)
    main=[(410,176),(340,160),(276,188),(214,168),(156,190)]; tw=[[(336,162),(306,116),(262,96)],[(276,188),(262,236),(226,262)],[(366,168),(382,222),(366,268)],[(220,170),(196,136),(176,124)],[(306,116),(328,98),(352,94)]]
    o=bough(t,main,15,3); f=''
    for s in tw: o+=bough(t,s,6,1.8)
    def flower(x,y,a,s=1):
        return f'<g transform="translate({x:.1f} {y:.1f}) rotate({a:.0f}) scale({s})"><path d="M0 -3.4 C6 -6 13 -6.5 17 -8 L17 8 C13 6.5 6 6 0 3.4Z" fill="{rd}"/>'+''.join(f'<circle cx="{21+dx}" cy="{dy}" r="{r}" fill="{c}"/>' for dx,dy,r,c in [(0,-8,6.5,og),(0,8,6.5,og),(5,0,7.5,og2),(-1,-1,5.5,og),(8,-7,5,og2),(8,7,5,og2)])+'</g>'
    def bud(x,y,a): return f'<g transform="translate({x:.1f} {y:.1f}) rotate({a:.0f})"><path d="M0 -2.4 C5 -5 10 -5 13 -3 L17 0 L13 3 C10 5 5 5 0 2.4Z" fill="{rd}"/></g>'
    for s in tw+[main]:
        for u in (.25,.45,.65,.85):
            x,y,a=along(s,u); f+=leaf(x,y,20,5.6,a-62+R_.uniform(-10,10),l1,l2)+leaf(x,y,20,5.6,a+118+R_.uniform(-10,10),l2,l1)
        x,y,a=along(s,.99); f+=flower(x,y,a+R_.uniform(-20,20),R_.uniform(.9,1.15)) if s is not tw[3] else bud(x,y,a)
    x,y,a=along(main,.5); f+=bud(x,y+4,70)+bud(along(tw[1],.5)[0],along(tw[1],.5)[1],20)
    b+=f'<g filter="url(#rough2)">{o}</g><g filter="url(#rough3)">{f}</g>'
    return frame(t,b,ex)
# 夏至 荷: the lotus stands open
def xiazhi(t):
    T=lambda h,k=0: tone(h,t,k); g,ex=land(t,'summer',4); b=stars(t,4)+disc(t)+g
    p1=T('#FBC4D3',.78); p2=T('#F69DB8',.78); p3=T('#EC7BA0',.78); ye=T('#F3C94E',.8); l1=T('#3C9A78',.58); l2=T('#24745A',.58); stc=T('#2F7A5E',.55)
    def pad(x,y,rx,ry,rot):
        v=''.join(f'<path d="M0 0 L{math.cos(a)*rx*.92:.1f} {math.sin(a)*ry*.92:.1f}" stroke="{l2}" stroke-width=".9" opacity=".8"/>' for a in [i*math.pi/7 for i in range(14)])
        return f'<g transform="translate({x} {y}) rotate({rot})"><ellipse rx="{rx}" ry="{ry}" cy="5" fill="{l2}"/><ellipse rx="{rx}" ry="{ry}" fill="{l1}"/>{v}</g>'
    o=brush([(300,345),(306,300),(300,270)],4,3,stc)+brush([(196,345),(190,300),(186,268)],3.6,3,stc)+brush([(256,345),(252,270),(246,204)],4.4,3,stc)+brush([(340,345),(346,250),(336,168)],3.6,2.6,stc)
    o+=pad(300,262,66,21,-6)+pad(184,262,50,16,8)
    x,y=246,200
    o+=''.join(leaf(x,y,58,17,a,p1) for a in (-150,-120,-90,-60,-30))+''.join(leaf(x,y,48,16,a,p2) for a in (-135,-105,-75,-45))+leaf(x,y,44,14,-172,p2)+leaf(x,y,44,14,-8,p2)+leaf(x,y,30,13,-110,p3)+leaf(x,y,30,13,-70,p3)
    o+=f'<ellipse cx="{x}" cy="{y-9}" rx="9" ry="5" fill="{ye}"/>'
    o+=leaf(336,172,44,15,-84,p3)+leaf(336,172,40,10,-96,p2)
    b+=f'<g filter="url(#rough3)">{o}</g>'
    return frame(t,b,ex)
# 小暑 芭蕉: broad banana leaves in the warm wind
def xiaoshu(t):
    T=lambda h,k=0: tone(h,t,k); g,ex=land(t,'summer',5); b=stars(t,5)+disc(t)+g
    a,c,d=T('#4FAE78',.58),T('#379264',.58),T('#2A7A54',.58); rib=T('#CDEBB6',.6)
    o=blade([(330,350),(350,262),(340,170),(296,96)],58,c,rib,4,d)+blade([(300,350),(270,280),(222,222),(150,196)],52,a,rib,4,c)+blade([(350,350),(384,280),(396,214)],44,d,rib,4,c)+blade([(286,350),(262,250),(230,150),(214,70)],46,d,rib,4,c)+blade([(316,350),(300,300),(262,272),(214,276)],36,a,rib,4,c)
    b+=f'<g filter="url(#rough3)">{o}</g>'
    return frame(t,b,ex)
# 大暑 牵牛花 and, at night, fireflies (腐草为萤)
def dashu(t):
    T=lambda h,k=0: tone(h,t,k); g,ex=land(t,'summer',6); b=stars(t,6)+disc(t)+g; R_=random.Random(10)
    bl=T('#5A68DC',.75); bl2=T('#8E9AF2',.78); wh=T('#FFF6E8',.85); l1=T('#3F9A62',.58); l2=T('#2C7D4E',.58); stc=T('#4F8F55',.55)
    v1=[(322,345),(292,290),(330,236),(276,186),(310,124),(262,92),(232,88)]; v2=[(300,290),(250,262),(214,214),(190,150)]
    o=brush(v1,3.2,1.6,stc)+brush(v2,2.6,1.4,stc)
    def heart(x,y,a,s,c): return f'<g transform="translate({x:.1f} {y:.1f}) rotate({a:.0f}) scale({s})"><path d="M0 0 C-6 -10 -20 -8 -18 4 C-16 14 -4 18 0 28 C4 18 16 14 18 4 C20 -8 6 -10 0 0Z" fill="{c}"/><path d="M0 2 L0 24" stroke="{l2 if c==l1 else l1}" stroke-width=".8"/></g>'
    def glory(x,y,s,rot=0):
        star=' '.join(f'{x+math.cos(math.radians(rot+i*36))*(15 if i%2==0 else 4.5)*s:.1f},{y+math.sin(math.radians(rot+i*36))*(15 if i%2==0 else 4.5)*s:.1f}' for i in range(10))
        return f'<circle cx="{x}" cy="{y}" r="{16*s}" fill="{bl}"/><polygon points="{star}" fill="{bl2}"/><circle cx="{x}" cy="{y}" r="{4.6*s}" fill="{wh}"/>'
    for s in (v1,v2):
        for i,u in enumerate((.15,.3,.45,.6,.75,.9)):
            x,y,a=along(s,u); sd=1 if i%2 else -1; o+=heart(x+sd*10,y,a+sd*70+90,R_.uniform(.62,.86),l1 if i%2 else l2)
    o+=glory(250,176,1.25,10)+glory(326,128,1.0,40)+glory(208,236,.95,0)+glory(330,250,1.1,25)+glory(226,96,.8,15)
    for (x,y,r) in [(196,146,0),(350,96,30)]: o+=f'<g transform="translate({x} {y}) rotate({r})"><path d="M0 0 C-3 -8 -2 -16 1 -22 C4 -16 4 -8 0 0Z" fill="{bl}"/></g>'
    b+=f'<g filter="url(#rough3)">{o}</g>'
    if t in('night','dusk'):
        for i in range(12):
            x,y=R_.uniform(120,385),R_.uniform(60,310)
            if math.hypot(x-CX,y-CY)<R+6: continue
            b+=f'<circle cx="{x:.0f}" cy="{y:.0f}" r="5" fill="#E4FF7A" opacity=".35" filter="url(#soft)"/><circle cx="{x:.0f}" cy="{y:.0f}" r="1.5" fill="#F4FFB8"/>'
    return frame(t,b,ex)
W=[('lixia',lixia),('xiaoman',xiaoman),('mangzhong',mangzhong),('xiazhi',xiazhi),('xiaoshu',xiaoshu),('dashu',dashu)]
if __name__=='__main__':
    for n,f in W: save(n,f)
    sheet([n for n,_ in W],out='summer.html'); print('ok')
