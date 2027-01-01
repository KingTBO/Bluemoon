from kit import *
# 立冬 残荷: withered lotus over first ice
def lidong(t):
    T=lambda h,k=0: tone(h,t,k); g,ex=land(t,'winter',11); b=stars(t,11)+disc(t)+g
    br=T('#8A6A48',.45); br2=T('#6E5238',.45); o=''
    st=[[(150,336),(158,250),(176,168),(214,150)],[(214,336),(222,262),(230,214)],[(268,336),(262,240),(286,150),(330,132)],[(322,336),(318,280),(300,236),(272,228)],[(360,336),(356,268),(366,214)]]
    for s in st: o+=brush(s,5,3,INK[t])+brush(s,5,3,RIM[t][0],lift=.3,scale=.3,op=RIM[t][1])
    def droop(x,y,s,ang,c):  # a dry leaf folded down like a shut umbrella
        return f'<g transform="translate({x} {y}) rotate({ang}) scale({s})"><path d="M0 -4 C16 -2 30 12 34 40 L26 30 L22 46 L14 32 L8 50 L2 34 L-6 48 L-8 30 L-18 42 L-16 24 C-14 8 -8 -2 0 -4Z" fill="{c}"/><path d="M0 -2 L8 48 M0 -2 L22 44 M0 -2 L-8 46 M0 -2 L-16 38" stroke="{INK[t]}" stroke-width=".7" opacity=".45" fill="none"/></g>'
    def pod(x,y,s,ang):
        d=''.join(f'<circle cx="{dx}" cy="{dy}" r="1.5"/>' for dx,dy in [(-6,-1),(0,-2),(6,-1),(-3,2),(3,2)])
        return f'<g transform="translate({x} {y}) rotate({ang}) scale({s})"><path d="M-11 0 L11 0 L6 14 Q0 18 -6 14Z" fill="{br2}"/><ellipse cx="0" cy="0" rx="11" ry="4.6" fill="{br}"/><g fill="{INK[t]}" opacity=".7">{d}</g></g>'
    o+=droop(214,150,1.5,-18,br)+droop(330,132,1.25,24,br2)+droop(272,228,1.0,70,br)+pod(230,214,1.5,-12)+pod(366,214,1.3,14)
    b+=f'<g filter="url(#rough3)">{o}</g>'
    return frame(t,b,ex)
# 小雪 芦苇: reeds in the first light snow
def xiaoxue(t):
    T=lambda h,k=0: tone(h,t,k); g,ex=land(t,'winter',22); b=stars(t,22)+disc(t)+g; R_=random.Random(5)
    cream=T('#EFE3CB',.6); cream2=T('#D9C6A4',.6); lf=T('#B59A6A',.5); o=''
    stems=[[(330,340),(310,240),(262,150),(190,104)],[(300,340),(290,250),(262,186),(214,150)],[(356,340),(344,230),(316,140),(262,84)],[(262,340),(254,280),(230,236),(190,214)],[(382,340),(374,250),(356,180),(322,138)]]
    for s in stems:
        o+=brush(s,2.6,1.2,INK[t])+brush(s,2.6,1.2,RIM[t][0],lift=.3,scale=.3,op=RIM[t][1])
        x,y,a=along(s,.97)
        for k in range(7):
            c=cream if k%2 else cream2
            o+=leaf(x,y,R_.uniform(30,46),R_.uniform(3.2,5),a+R_.uniform(-26,26)+8,c,bend=R_.uniform(3,9))
        x2,y2,a2=along(s,.45); o+=leaf(x2,y2,64,3.4,a2-40,lf,bend=16)+leaf(x2,y2+14,52,3,a2+150,lf,bend=-12)
    b+=f'<g filter="url(#rough3)">{o}</g>'+flakes(t,22,4,2.0)
    return frame(t,b,ex)
# 大雪 松: a pine bough under heavy snow
def daxue(t):
    T=lambda h,k=0: tone(h,t,k); g,ex=land(t,'winter',33); b=stars(t,33)+disc(t)+g; R_=random.Random(8)
    gr=T('#2D6450',.5); gr2=T('#1F4C3C',.5); sn=T('#FFFFFF',.82); o=''
    main=[(410,150),(340,168),(276,160),(204,190),(150,182)]; tw=[[(330,168),(300,214),(256,236)],[(276,160),(250,120),(214,104)],[(356,164),(366,214),(350,256)]]
    tuft=[]
    for s in tw: o+=bough(t,s,8,3,snow=True); tuft+=[along(s,u) for u in (.55,.98)]
    o+=bough(t,main,22,6,snow=True); tuft+=[along(main,u) for u in (.3,.55,.78,.99)]
    n=''
    for (x,y,a) in tuft:
        for k in range(17):
            ang=math.radians(-90+(k-8)*10.5+R_.uniform(-3,3)); L=R_.uniform(20,27)
            n+=f'<path d="M{x:.1f} {y:.1f} L{x+math.cos(ang)*L:.1f} {y+math.sin(ang)*L:.1f}" stroke="{gr if k%2 else gr2}" stroke-width="1.7" stroke-linecap="round"/>'
        n+=f'<path d="M{x-17:.1f} {y-12:.1f} C{x-14:.1f} {y-30:.1f} {x+14:.1f} {y-31:.1f} {x+18:.1f} {y-12:.1f} C{x+10:.1f} {y-17:.1f} {x+4:.1f} {y-11:.1f} {x-2:.1f} {y-16:.1f} C{x-8:.1f} {y-11:.1f} {x-12:.1f} {y-16:.1f} {x-17:.1f} {y-12:.1f}Z" fill="{sn}"/>'
    b+=f'<g filter="url(#rough2)">{o}</g><g filter="url(#rough3)">{n}</g>'+flakes(t,40,6,2.8)
    return frame(t,b,ex)
# 小寒 鹊始巢: the magpie starts its nest
def xiaohan(t):
    T=lambda h,k=0: tone(h,t,k); g,ex=land(t,'winter',44); b=stars(t,44)+disc(t)+g; R_=random.Random(2)
    o=bough(t,[(330,340),(316,262),(282,204),(250,150),(236,84)],20,5)
    for s,w in [([(300,232),(340,190),(372,128),(382,84)],6),([(270,184),(222,160),(176,150),(140,118)],6),([(254,156),(286,116),(300,70)],4),([(214,158),(196,122),(190,92)],3),([(350,172),(384,168),(400,150)],3),([(160,138),(140,150),(118,150)],2.6)]: o+=bough(t,s,w*1.5,2)
    nest=''; nx,ny=262,150
    for k in range(70):
        a=R_.uniform(0,math.pi); rx=R_.uniform(6,30); x1=nx+math.cos(a)*rx*(1 if R_.random()<.5 else -1); y1=ny+R_.uniform(-3,16)*(1-abs(x1-nx)/34)
        L=R_.uniform(10,22); an=R_.uniform(-35,35)
        nest+=f'<path d="M{x1-L/2*math.cos(math.radians(an)):.1f} {y1-L/2*math.sin(math.radians(an)):.1f} L{x1+L/2*math.cos(math.radians(an)):.1f} {y1+L/2*math.sin(math.radians(an)):.1f}" stroke="{T("#6B5138",.45) if k%3 else T("#A5835A",.45)}" stroke-width="1.8" stroke-linecap="round"/>'
    ink='#14172B' if t!='night' else '#0B0E20'; wh=T('#F4F1E8',.8); bl=T('#2C4A9A',.55)
    def magpie(x,y,s,flip=1):
        return f'''<g transform="translate({x} {y}) scale({s*flip} {s})"><path d="M8 -8 L50 8 L47 13 L6 -1Z" fill="{bl}"/><path d="M8 -8 L50 8 L30 2Z" fill="{ink}"/>
<ellipse cx="0" cy="-10" rx="13.5" ry="9" transform="rotate(-22 0 -10)" fill="{ink}"/><ellipse cx="-3" cy="-6.5" rx="8.5" ry="5.6" transform="rotate(-22 -3 -6.5)" fill="{wh}"/>
<ellipse cx="7" cy="-9" rx="11" ry="4.6" transform="rotate(18 7 -9)" fill="{bl}"/><ellipse cx="2" cy="-13.5" rx="6.5" ry="2.6" transform="rotate(-8 2 -13.5)" fill="{wh}"/>
<circle cx="-11" cy="-18.5" r="6.6" fill="{ink}"/><path d="M-16.5 -20.5 L-25 -17.5 L-16.5 -16Z" fill="{ink}"/><circle cx="-13" cy="-20" r=".9" fill="{wh}"/>
<path d="M-3 -2 L-4 3 M2 -2 L2 3" stroke="{ink}" stroke-width="1.3"/></g>'''
    b+=f'<g filter="url(#rough2)">{o}</g><g filter="url(#rough3)">{nest}</g>'+magpie(206,157,1.15)+magpie(352,171,1.0,-1)+flakes(t,12,9,1.8)
    return frame(t,b,ex)
# 大寒 竹: bamboo bent under snow
def dahan(t):
    T=lambda h,k=0: tone(h,t,k); g,ex=land(t,'winter',55); b=stars(t,55)+disc(t)+g; R_=random.Random(4)
    c1=T('#4F9467',.5); c2=T('#3A7A54',.5); c3=T('#2E6646',.5); hi=T('#9FD2A6',.5); sn=T('#FFFFFF',.82); o=''
    def stalk(pts,w):
        P=cr(pts,8); s=''
        for i in range(0,len(P)-1,4):
            seg=P[i:i+5]; d='M'+' L'.join(f'{x:.1f} {y:.1f}' for x,y in seg)
            s+=f'<path d="{d}" stroke="{c1}" stroke-width="{w}" fill="none" stroke-linecap="butt"/><path d="{d}" stroke="{hi}" stroke-width="{w*.22:.1f}" fill="none" transform="translate({-w*.22:.1f} 0)" opacity=".7"/>'
            (x,y),(x2,y2)=seg[0],seg[1]; d_=math.hypot(x2-x,y2-y) or 1; s+=f'<path d="M{x:.1f} {y:.1f} L{x+(x2-x)/d_*2.2:.1f} {y+(y2-y)/d_*2.2:.1f}" stroke="{c3}" stroke-width="{w+2.6}"/>'
        return s
    def spray(x,y,ang,n=4,L=46):
        s=''
        for k in range(n):
            a=ang+(k-(n-1)/2)*24+R_.uniform(-5,5); l=L*R_.uniform(.78,1.1)
            s+=leaf(x,y,l,8,a,c2 if k%2 else c3)+leaf(x,y-2,l*.86,3.6,a,sn)
        return s
    o+=stalk([(316,345),(310,250),(292,150),(250,60),(214,10)],13)+stalk([(356,345),(354,240),(344,150),(322,70),(306,20)],10)+stalk([(270,345),(262,290),(240,240),(200,204)],6)
    tw=[((292,150),(250,166)),((306,222),(262,214)),((344,150),(376,176)),((240,240),(214,262)),((330,96),(286,104)),((352,222),(384,236))]
    for (a,bb) in tw: o+=f'<path d="M{a[0]} {a[1]} L{bb[0]} {bb[1]}" stroke="{c3}" stroke-width="1.6"/>'
    o+=spray(250,166,160)+spray(262,214,150,5)+spray(376,176,40)+spray(214,262,140,3,38)+spray(286,104,170,4,40)+spray(384,236,60,3,34)+spray(200,204,150,3,40)
    b+=f'<g filter="url(#rough3)">{o}</g>'+flakes(t,24,7,2.4)
    return frame(t,b,ex)
W=[('lidong',lidong),('xiaoxue',xiaoxue),('daxue',daxue),('xiaohan',xiaohan),('dahan',dahan)]
if __name__=='__main__':
    for n,f in W: save(n,f)
    sheet([n for n,_ in W],out='winter.html'); print('ok')
