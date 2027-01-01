from kit import *
from spring import drop
# 立秋 梧桐: one leaf falls and the world knows it is autumn
def liqiu(t):
    T=lambda h,k=0: tone(h,t,k); g,ex=land(t,'autumn',1); b=stars(t,1)+disc(t)+g; R_=random.Random(3)
    cs=[T(c,.68) for c in ('#A9B84E','#C9C052','#DDB245','#D99A3A')]; vn=T('#7A6A2A',.5)
    main=[(410,70),(340,92),(276,80),(214,110)]; tw=[[(330,90),(316,140),(290,170)],[(276,80),(248,104),(230,146)],[(366,84),(380,130),(372,168)]]
    o=bough(t,main,16,3); f=''
    for s in tw: o+=bough(t,s,6,1.8)
    for (x,y,a,r,c) in [(214,116,150,36,1),(286,178,110,38,2),(226,152,120,28,0),(372,176,80,34,3),(320,128,40,30,1),(300,98,-70,24,0),(350,110,150,24,0)]: f+=lobed(x,y,r*1.12,a,cs[c],5,200,1.9,.62,vn,12,vn,sharp=True)
    f+=lobed(176,228,34,25,cs[3],5,200,1.9,.62,vn,12,vn,sharp=True)
    b+=f'<g filter="url(#rough2)">{o}</g><g filter="url(#rough3)">{f}</g>'
    return frame(t,b,ex)
# 处暑 禾乃登: the rice bows, ready
def chushu(t):
    T=lambda h,k=0: tone(h,t,k); g,ex=land(t,'autumn',2); b=stars(t,2)+disc(t)+g; R_=random.Random(5)
    g1=T('#EDBE4A',.72); g2=T('#D9A233',.72); stc=T('#A9A04E',.6); lf=T('#9DB256',.6); o=''
    S=[[(230,345),(236,250),(262,168),(322,140),(356,176)],[(262,345),(256,240),(240,160),(190,128),(156,160)],[(296,345),(310,250),(336,200),(382,196),(398,236)],[(210,345),(204,290),(184,240),(146,232),(128,262)],[(280,345),(286,220),(300,120),(344,84),(376,110)]]
    for s in S:
        o+=brush(s,3.2,1.4,stc); x2,y2,_=along(s,.3); sd=1 if s[-1][0]>s[0][0] else -1
        o+=blade([(x2,y2),(x2-sd*34,y2-40),(x2-sd*70,y2-30)],7,lf)
        for k in range(16):
            u=.62+k*.024; x,y,a=along(s,min(u,.995))
            for d_ in (-1,1): o+=leaf(x,y,9,3.6,a+d_*38+ (20 if d_>0 else -20),g1 if (k+d_)%3 else g2)
    b+=f'<g filter="url(#rough3)">{o}</g>'
    return frame(t,b,ex)
# 白露 鸿雁来: geese come south over dewy grass
def bailu(t):
    T=lambda h,k=0: tone(h,t,k); g,ex=land(t,'autumn',3); b=stars(t,3)+disc(t)+g; R_=random.Random(7)
    ink=INK[t] if t!='night' else '#0B0E20'; gr=T('#8FAE6E',.6); gr2=T('#6F9458',.6); dw=T('#F2FAFF',.85); o=''
    rim=' stroke="#B9C4EC" stroke-width=".9" stroke-opacity=".75" stroke-linejoin="round"' if t=='night' else ''
    def goose(x,y,s): return f'<g transform="translate({x} {y}) scale({s})"><path d="M-14 0 L-5 -2 Q0 -12 12 -15 Q5 -7 4 -1.4 L12 1 Q4 3.4 0 3 Q-6 2.6 -14 0Z" fill="{ink}"{rim}/></g>'
    for i,(x,y) in enumerate([(x_,y_+26) for x_,y_ in [(190,150),(214,136),(238,124),(262,113),(286,103),(310,95),(216,166),(242,180),(268,192)]]): o+=goose(x,y,1.25-.03*i)
    bl=''; dp=''
    for i in range(16):
        x0=R_.uniform(150,392); h=R_.uniform(50,120); sw=R_.uniform(-46,46)
        pts=[(x0,345),(x0+sw*.3,345-h*.6),(x0+sw,345-h)]; bl+=blade(pts,5.4,gr if i%2 else gr2,pw=.45)
        if i%2==0: dp+=drop(x0+sw,345-h+7,1.15,dw)
        if i%3==0: x,y,_=along(pts,.6); dp+=drop(x,y+6,.9,dw)
    b+=f'<g filter="url(#rough3)">{o}{bl}</g>{dp}'
    return frame(t,b,ex)
# 秋分 桂: osmanthus under the fullest moon
def qiufen(t):
    T=lambda h,k=0: tone(h,t,k); g,ex=land(t,'autumn',4); b=stars(t,4)+disc(t)+g; R_=random.Random(9)
    l1=T('#3B8560',.58); l2=T('#2A6A4A',.58); o1=T('#F7A62B',.8); o2=T('#FFCB57',.8)
    main=[(410,150),(336,170),(270,150),(204,178),(150,160)]; tw=[[(336,170),(300,122),(256,104)],[(270,150),(262,204),(226,236)],[(372,160),(384,214),(362,256)],[(230,166),(204,132),(180,122)],[(300,122),(314,100),(304,86)]]
    o=bough(t,main,15,3); f=''
    for s in tw: o+=bough(t,s,6,1.8)
    for s in tw+[main]:
        for u in (.22,.42,.62,.82,.98):
            x,y,a=along(s,u); f+=leaf(x,y,27,8.4,a-58+R_.uniform(-10,10),l1,l2)+leaf(x,y,27,8.4,a+122+R_.uniform(-10,10),l2,l1)
            for k in range(8):
                fx,fy=x+R_.uniform(-9,9),y+R_.uniform(-9,9); f+=petals(fx,fy,4,2.1,1.9,o1 if k%2 else o2,R_.uniform(0,90))
    b+=f'<g filter="url(#rough2)">{o}</g><g filter="url(#rough3)">{f}</g>'
    return frame(t,b,ex)
# 寒露 菊有黄华: the chrysanthemum shows its yellow
def hanlu(t):
    T=lambda h,k=0: tone(h,t,k); g,ex=land(t,'autumn',5); b=stars(t,5)+disc(t)+g
    y1,y2,y3,y4=T('#F4C23A',.8),T('#F9D964',.8),T('#E9A22A',.8),T('#C97A1E',.8); l1=T('#3F8560',.58); l2=T('#2C6C4C',.58); stc=T('#3F704C',.55)
    def mum(x,y,s,rot=0): return rays(x,y,22,37*s,6.6*s,y1,rot)+rays(x,y,16,27*s,6.4*s,y2,rot+9)+rays(x,y,11,17*s,5.6*s,y3,rot+4)+f'<circle cx="{x}" cy="{y}" r="{4.4*s}" fill="{y4}"/>'
    o=brush([(262,345),(258,270),(246,204)],4.4,3,stc)+brush([(330,345),(334,290),(328,250)],4,3,stc)+brush([(300,345),(296,310),(214,268)],3.4,2.4,stc)
    for (x,y,a,r,c) in [(262,290,200,26,l1),(256,262,-20,24,l2),(334,306,-30,24,l1),(330,290,190,22,l2),(250,292,160,20,l2),(300,318,-50,20,l1)]: o+=lobed(x,y,r,a,c,5,170,2.6,1.0,l2 if c==l1 else l1,6)
    o+=mum(246,176,1.25,5)+mum(330,236,.92,12)
    o+=f'<g transform="translate(212 264) rotate(-40)"><path d="M0 6 C-8 2 -7 -8 0 -12 C7 -8 8 2 0 6Z" fill="{y3}"/><path d="M-6 3 C-4 -3 -2 -4 0 -2 C2 -4 4 -3 6 3 C3 7 -3 7 -6 3Z" fill="{l1}"/></g>'
    b+=f'<g filter="url(#rough3)">{o}</g>'
    return frame(t,b,ex)
# 霜降 枫: maple reddened by the first frost
def shuangjiang(t):
    T=lambda h,k=0: tone(h,t,k); g,ex=land(t,'autumn',6); b=stars(t,6)+disc(t)+g; R_=random.Random(11)
    cs=[T(c,.75) for c in ('#D8402A','#E8642F','#F08A3A','#C22F2A')]; vn=T('#8A1F1A',.55); fr=T('#FFFFFF',.85)
    main=[(410,96),(340,84),(276,110),(214,96),(160,116)]; tw=[[(336,84),(310,140),(270,170)],[(276,110),(246,86),(212,86)],[(366,90),(384,140),(370,186)],[(250,104),(230,150),(196,170)]]
    o=bough(t,main,15,3); f=''
    for s in tw: o+=bough(t,s,6,1.8)
    L=[(270,178,120,32,0),(196,178,150,28,1),(160,122,170,26,2),(206,84,200,24,1),(372,194,80,32,3),(312,140,30,26,1),(352,120,-80,20,2),(290,104,-100,22,0),(236,124,60,22,3),(384,128,10,22,0),(306,236,35,28,1)]
    for (x,y,a,r,c) in L: f+=lobed(x,y,r,a,cs[c],7,236,2.3,.8,vn,10 if (x,y)!=(306,236) else 8,vn,extra=f'stroke="{fr}" stroke-width=".9" stroke-opacity=".75"',sharp=True)
    b+=f'<g filter="url(#rough2)">{o}</g><g filter="url(#rough3)">{f}</g>'
    return frame(t,b,ex)
W=[('liqiu',liqiu),('chushu',chushu),('bailu',bailu),('qiufen',qiufen),('hanlu',hanlu),('shuangjiang',shuangjiang)]
if __name__=='__main__':
    for n,f in W: save(n,f)
    sheet([n for n,_ in W],out='autumn.html'); print('ok')
