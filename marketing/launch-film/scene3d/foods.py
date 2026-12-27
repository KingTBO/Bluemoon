"""3D 食物与筷子（Blender / Cycles）。所有模型都由代码生成，没有用任何外部素材。"""
import bpy, math, random
import numpy as np
from mathutils import Vector, noise

def srgb(h):
    h=h.lstrip('#'); c=[int(h[i:i+2],16)/255 for i in (0,2,4)]
    return tuple(x/12.92 if x<=.04045 else ((x+.055)/1.055)**2.4 for x in c)+(1,)

def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)

def mat(name, color, rough=.5, sss=0, sssr=(1,.5,.3), spec=.5, coat=0, coatr=.05, trans=0, bump=None, sheen=0):
    m=bpy.data.materials.new(name)
    try: m.use_nodes=True
    except Exception: pass
    nt=m.node_tree; b=nt.nodes.get('Principled BSDF')
    b.inputs['Base Color'].default_value=srgb(color) if isinstance(color,str) else color
    b.inputs['Roughness'].default_value=rough
    b.inputs['Subsurface Weight'].default_value=sss
    b.inputs['Subsurface Radius'].default_value=sssr
    b.inputs['Subsurface Scale'].default_value=.12
    b.inputs['Specular IOR Level'].default_value=spec
    b.inputs['Coat Weight'].default_value=coat
    b.inputs['Coat Roughness'].default_value=coatr
    b.inputs['Transmission Weight'].default_value=trans
    b.inputs['Sheen Weight'].default_value=sheen
    if bump:                                      # (scale, strength, detail)
        t=nt.nodes.new('ShaderNodeTexNoise'); t.inputs['Scale'].default_value=bump[0]; t.inputs['Detail'].default_value=bump[2]
        c=nt.nodes.new('ShaderNodeTexCoord'); nt.links.new(c.outputs['Object'],t.inputs['Vector'])
        n=nt.nodes.new('ShaderNodeBump'); n.inputs['Strength'].default_value=bump[1]; n.inputs['Distance'].default_value=.02
        nt.links.new(t.outputs['Fac'],n.inputs['Height']); nt.links.new(n.outputs['Normal'],b.inputs['Normal'])
    return m

def ramp_color(m, scale, stops, detail=4, vec='Object'):
    """底色改成噪声驱动的渐变：stops=[(pos,hex)]"""
    nt=m.node_tree; b=nt.nodes['Principled BSDF']
    t=nt.nodes.new('ShaderNodeTexNoise'); t.inputs['Scale'].default_value=scale; t.inputs['Detail'].default_value=detail
    c=nt.nodes.new('ShaderNodeTexCoord'); nt.links.new(c.outputs[vec],t.inputs['Vector'])
    r=nt.nodes.new('ShaderNodeValToRGB'); e=r.color_ramp.elements
    e[0].position,e[0].color=stops[0][0],srgb(stops[0][1]); e[1].position,e[1].color=stops[-1][0],srgb(stops[-1][1])
    for p,h in stops[1:-1]:
        x=e.new(p); x.color=srgb(h)
    nt.links.new(t.outputs['Fac'],r.inputs['Fac']); nt.links.new(r.outputs['Color'],b.inputs['Base Color'])
    return m

def mesh(name, V, F, m, smooth=True, parent=None):
    me=bpy.data.meshes.new(name); me.from_pydata([tuple(v) for v in V],[],F); me.update()
    if smooth: me.shade_smooth()
    o=bpy.data.objects.new(name,me); bpy.context.collection.objects.link(o)
    if m: me.materials.append(m)
    if parent: o.parent=parent
    return o

def grid_faces(nu,nv,wrap=True):
    F=[]
    for i in range(nu-1):
        for j in range(nv if wrap else nv-1):
            k=(j+1)%nv
            F.append((i*nv+j,i*nv+k,(i+1)*nv+k,(i+1)*nv+j))
    return F

def surf(name, fn, nu, nv, m, parent=None):
    """fn(u,th)->(x,y,z)，u∈[0,1]，绕轴一圈"""
    V=[fn(i/(nu-1),2*math.pi*j/nv) for i in range(nu) for j in range(nv)]
    return mesh(name,V,grid_faces(nu,nv),m,parent=parent)

def lathe(name, prof, m, nv=128, parent=None):
    """prof=[(r,z)]，先做 Catmull-Rom 加密"""
    P=np.array(prof,float); out=[]
    Q=np.vstack([2*P[0]-P[1],P,2*P[-1]-P[-2]])
    for i in range(1,len(Q)-2):
        for t in np.linspace(0,1,8,endpoint=False):
            a,b,c,d=Q[i-1:i+3]
            out.append(.5*((2*b)+(-a+c)*t+(2*a-5*b+4*c-d)*t*t+(-a+3*b-3*c+d)*t**3))
    out.append(P[-1])
    V=[(max(r,0)*math.cos(2*math.pi*j/nv),max(r,0)*math.sin(2*math.pi*j/nv),z) for r,z in out for j in range(nv)]
    return mesh(name,V,grid_faces(len(out),nv),m,parent=parent)

def empty(name='grp'):
    o=bpy.data.objects.new(name,None); bpy.context.collection.objects.link(o); return o

def sphere(name,r,m,loc=(0,0,0),scale=(1,1,1),parent=None,seg=64):
    def f(u,t):
        p=math.pi*u; return (r*math.sin(p)*math.cos(t)*scale[0],r*math.sin(p)*math.sin(t)*scale[1],-r*math.cos(p)*scale[2])
    o=surf(name,f,seg//2,seg,m,parent=parent); o.location=loc; return o

def plate(r=1.55, color='#EFEDE6'):
    return lathe('plate',[(0,.05),(r*.55,.05),(r*.68,.07),(r*.86,.17),(r,.24),(r*1.01,.22),(r*.87,.10),(r*.66,.0),(0,0)],
                 mat('porcelain',color,.18,coat=.6))

# ---------- 食物 ----------
def bao():
    """小笼包：18 道褶，向上收紧、带一点旋"""
    g=empty('bao'); n=18
    def f(u,t):
        if u<.12:
            k=u/.12; R=.80*math.sin(k*math.pi/2); z=.0+.03*(1-k)
            return (R*math.cos(t),R*math.sin(t),z)
        k=(u-.12)/.88
        a=-.38+k*(math.pi/2+.38)
        R=1.0*math.cos(a)**.82 if math.cos(a)>0 else 0
        z=.34+.66*math.sin(a)+.10*max(0,(k-.72)/.28)**1.6
        tw=1.15*max(0,k-.25)**1.5
        amp=.085*np.clip((k-.22)/.45,0,1)**1.3*(1-.35*np.clip((k-.85)/.15,0,1))
        w=n*(t+tw); s=(abs(math.cos(w/2))**.75)         # 圆褶尖谷
        jit=.018*math.sin(3*t+1)+.012*math.sin(7*t+2)
        R=R*(1+jit)+amp*(s-.6)
        z+=amp*.55*(s-.6)
        R=max(R,.035*(1.2-k)+.03*(s))
        if k>.965: z-=.10*((k-.965)/.035)               # 顶上的小旋涡口
        return (R*math.cos(t),R*math.sin(t),z)
    m=mat('dough','#F6E6C8',.34,sss=.55,sssr=(1,.62,.36),coat=.25,coatr=.22,bump=(26,.10,3))
    o=surf('bao',f,150,720,m,parent=g); return g

def tart():
    """蛋挞：酥皮波边 + 焦斑"""
    g=empty('tart')
    m=ramp_color(mat('crust','#D9983F',.5,sss=.15,coat=.15,bump=(38,.5,6)),5,[(.3,'#B9712A'),(.5,'#E0A24A'),(.7,'#F2C878')])
    def f(u,t):
        k=u; w=.045*math.sin(26*t)+.02*math.sin(11*t+1)
        if k<.62:
            q=k/.62; R=.62+.36*q; z=.62*q
            lay=.014*math.sin(q*46); return ((R+w*q+lay)*math.cos(t),(R+w*q+lay)*math.sin(t),z+.03*q*math.sin(13*t))
        q=(k-.62)/.38; a=math.pi*q
        R=.94+.05*math.cos(a)-.05*q; z=.62+.055*math.sin(a)-.16*max(0,q-.5)*2
        return ((R+w*(1-q))*math.cos(t),(R+w*(1-q))*math.sin(t),z+.03*(1-q)*math.sin(13*t))
    surf('crust',f,130,520,m,parent=g)
    c=mat('custard','#F6C342',.16,sss=.5,sssr=(1,.6,.15),coat=.7,coatr=.06)
    ramp_color(c,2.3,[(.30,'#5E2A10'),(.40,'#B7651C'),(.47,'#F0B030'),(.8,'#FBD566')],detail=5)
    def h(u,t):
        R=.92*u; b=.028*noise.noise(Vector((R*math.cos(t)*3,R*math.sin(t)*3,1)))
        return (R*math.cos(t),R*math.sin(t),.535+.05*(1-u*u)+b)
    surf('custard',h,60,160,c,parent=g); return g

def leaf(m,L=.8,W=.24,parent=None,bend=.25):
    V=[];n=24;w=9
    for i in range(n):
        s=i/(n-1); ww=W*math.sin(math.pi*s**.8)**.9*(1-.15*s)
        for j in range(w):
            q=j/(w-1)*2-1
            V.append((s*L,q*ww,bend*math.sin(s*2.2)-.35*ww*(1-abs(q))+.012*math.sin(s*30)*abs(q)))
    F=[(i*w+j,i*w+j+1,(i+1)*w+j+1,(i+1)*w+j) for i in range(n-1) for j in range(w-1)]
    o=mesh('leaf',V,F,m,parent=parent)
    md=o.modifiers.new('s','SOLIDIFY'); md.thickness=.012
    return o

def orange():
    """砂糖橘"""
    g=empty('orange')
    m=mat('peel','#F28A1C',.34,sss=.25,sssr=(1,.35,.05),coat=.35,coatr=.2)
    nt=m.node_tree; b=nt.nodes['Principled BSDF']
    t=nt.nodes.new('ShaderNodeTexVoronoi'); t.inputs['Scale'].default_value=17
    c=nt.nodes.new('ShaderNodeTexCoord'); nt.links.new(c.outputs['Object'],t.inputs['Vector'])
    n=nt.nodes.new('ShaderNodeBump'); n.inputs['Strength'].default_value=.35; n.inputs['Distance'].default_value=.03
    nt.links.new(t.outputs['Distance'],n.inputs['Height']); nt.links.new(n.outputs['Normal'],b.inputs['Normal'])
    def f(u,t):
        p=math.pi*u; R=math.sin(p); z=-.80*math.cos(p)
        d=math.exp(-((math.pi-p)/.22)**2); z-=.13*d
        R*=1+.012*math.cos(9*t)*math.exp(-((math.pi-p)/.6)**2)
        return (R*math.cos(t),R*math.sin(t),z+.80)
    surf('orange',f,110,200,m,parent=g)
    st=mat('stem','#4E6B2A',.6); s=lathe('stem',[(0,0),(.05,.0),(.04,.08),(.055,.16),(0,.17)],st,24,g); s.location=(0,0,1.45)
    gm=mat('leafg','#3F7A2B',.32,sss=.1,coat=.4,coatr=.15)
    for a,L in ((.5,.95),(2.9,.62)):
        l=leaf(gm,L,.25,g); l.location=(0,0,1.52); l.rotation_euler=(0,.12,a)
    return g

def strawberry():
    g=empty('straw')
    m=mat('berry','#D3202A',.2,sss=.35,sssr=(1,.12,.08),coat=.8,coatr=.08)
    ax=lambda s:(.0+.86*(math.sin(math.pi*min(1,s**.62)))**.85*(1-.12*s))
    seeds=[];ga=math.pi*(3-5**.5);N=150
    for i in range(N):
        s=.10+.86*(i/N); seeds.append((s,i*ga))
    def base(s,t):                               # s:0 蒂 → 1 尖
        R=ax(max(s,1e-4)); return Vector((s*2.05-1.0,R*math.cos(t),R*math.sin(t)))
    sv=[base(s,t) for s,t in seeds]
    def f(u,t):
        p=base(u,t); d=min((p-q).length for q in sv)
        n=Vector((0,p.y,p.z)); n=n.normalized() if n.length>1e-6 else Vector((1,0,0))
        return tuple(p-n*.045*math.exp(-(d/.055)**2))
    surf('berry',f,110,180,m,parent=g)
    sm=mat('seed','#F0C65A',.35,coat=.5)
    for (s,t),p in zip(seeds,sv):
        o=sphere('sd',.034,sm,parent=g,scale=(1.5,.8,.8),seg=12); n=Vector((0,p.y,p.z)).normalized(); o.location=p-n*.022
    gm=mat('calyx','#4C8A33',.4,sss=.1,coat=.2)
    for k in range(9):
        l=leaf(gm,.78,.19,g,bend=-.16); a=k*2*math.pi/9
        l.location=(-.96,0,0); l.rotation_mode='QUATERNION'
        d=Vector((.42,math.cos(a),math.sin(a))).normalized(); l.rotation_quaternion=d.to_track_quat('X','Z')
    s=lathe('stem',[(0,0),(.05,0),(.04,.3),(.05,.42),(0,.43)],gm,20,g); s.location=(-.95,0,0); s.rotation_euler=(0,-1.45,0)
    g.location=(0,0,.80); return g

def sesame():
    """麻团"""
    g=empty('sesame'); random.seed(3)
    m=ramp_color(mat('ball','#C98235',.4,sss=.2,coat=.2,bump=(18,.4,4)),4,[(.3,'#A9601F'),(.7,'#DB9A4A')])
    sphere('ball',1,m,(0,0,.95),(1,1,.95),g,96)
    sm=mat('ss','#F3E2BB',.45,coat=.2); N=620; ga=math.pi*(3-5**.5)
    proto=sphere('p',.07,sm,seg=14,scale=(1,.62,.38),parent=g); proto.location=(0,0,-50)
    for i in range(N):
        z=1-2*(i+.5)/N; r=math.sqrt(1-z*z); a=i*ga+random.uniform(-.25,.25)
        n=Vector((r*math.cos(a),r*math.sin(a),z+random.uniform(-.03,.03))).normalized()
        o=bpy.data.objects.new('s',proto.data); bpy.context.collection.objects.link(o); o.parent=g
        o.location=Vector((n.x,n.y,n.z*.95+.95)); o.rotation_mode='QUATERNION'
        q=n.to_track_quat('Z','Y'); from mathutils import Quaternion
        o.rotation_quaternion=q@Quaternion((0,0,1),random.uniform(0,3.14))
    return g

def tanghulu():
    """糖葫芦"""
    g=empty('thl')
    m=mat('haw','#C4141C',.22,sss=.15,sssr=(1,.1,.05),coat=1,coatr=.02)
    sg=mat('sugar','#FF5A4A',.03,trans=.85,coat=1,coatr=.01)
    for i in range(5):
        x=(i-2)*.86; r=.47-.01*i
        def f(u,t,r=r):
            p=math.pi*u; R=r*math.sin(p); z=-r*.93*math.cos(p); d=math.exp(-(p/.25)**2)+math.exp(-((math.pi-p)/.25)**2)
            return (R*math.cos(t),R*math.sin(t),z*(1-.12*d))
        o=surf('haw',f,40,72,m,parent=g); o.location=(x,0,0); o.rotation_euler=(0,math.pi/2,0)
        s=sphere('sg',r*1.055,sg,(x,0,-.012),parent=g,seg=64)
    st=mat('stick','#D8B47A',.6,bump=(30,.3,3)); s=lathe('stick',[(0,-4.6),(.045,-4.55),(.045,2.32),(0,2.36)],st,20,g); s.rotation_euler=(0,math.pi/2,0)
    g.location=(-.2,0,.5); g.rotation_euler=(0,0,.72); return g

def melon():
    """西瓜一角"""
    g=empty('melon'); R=2.0; h=.62; a=.52; n=40
    def slab(r0,r1,m,name):
        V=[];F=[]
        for z in (0,h):
            for r in (r0,r1):
                for i in range(n): 
                    t=-a+2*a*i/(n-1); V.append((r*math.cos(t),r*math.sin(t),z))
        q=lambda z,r,i:(z*2+r)*n+i
        for i in range(n-1):
            F+=[(q(1,0,i),q(1,1,i),q(1,1,i+1),q(1,0,i+1)),(q(0,0,i),q(0,0,i+1),q(0,1,i+1),q(0,1,i)),(q(0,1,i),q(0,1,i+1),q(1,1,i+1),q(1,1,i)),(q(0,0,i),q(1,0,i),q(1,0,i+1),q(0,0,i+1))]
        for i in (0,n-1): F.append((q(0,0,i),q(0,1,i),q(1,1,i),q(1,0,i)))
        o=mesh(name,V,F,m,False,g); return o
    fl=ramp_color(mat('flesh','#E23B3B',.28,sss=.4,sssr=(1,.2,.15),coat=.5,coatr=.12,bump=(14,.35,6)),6,[(.3,'#D32B32'),(.7,'#F0585A')])
    slab(.02,R*.86,fl,'flesh'); slab(R*.86,R*.93,mat('white','#EAF0CF',.4,sss=.3,coat=.3),'w')
    rind=mat('rind','#2F6B2C',.3,coat=.4); slab(R*.93,R,rind,'rind')
    sm=mat('ms','#1A120E',.15,coat=.9)
    random.seed(8)
    for r,k in ((.78,2),(1.1,3),(1.4,4)):
        for i in range(k):
            t=(-.33+.66*(i+.5)/k)+random.uniform(-.04,.04); o=sphere('sd',.062,sm,(r*math.cos(t),r*math.sin(t),h),(1.7,1,.5),g,20); o.rotation_euler=(0,0,t)
    g.location=(.95,.75,0); g.rotation_euler=(0,0,math.pi*1.21); return g

def nigiri():
    g=empty('nigiri'); random.seed(1)
    rm=mat('rice','#F7F4EA',.3,sss=.5,sssr=(1,.9,.8),coat=.3,coatr=.15)
    p=sphere('r',.105,rm,seg=16,scale=(1.75,.8,.8),parent=g); p.location=(0,0,-50)
    from mathutils import Euler
    N=900; ga=math.pi*(3-5**.5)
    for i in range(N):
        z=1-2*(i+.5)/N; r=math.sqrt(1-z*z); a=i*ga
        n=Vector((r*math.cos(a),r*math.sin(a),z)); s=lambda v,e:math.copysign(abs(v)**e,v)
        o=bpy.data.objects.new('g',p.data); bpy.context.collection.objects.link(o); o.parent=g
        o.location=(1.12*s(n.x,.55),.50*s(n.y,.6),.42+.38*s(n.z,.6)); o.rotation_euler=Euler((random.uniform(0,3),random.uniform(-.6,.6),random.uniform(0,3)))
    core=sphere('core',1,rm,(0,0,.42),(1.12,.5,.38),g)
    sm=mat('salmon','#F07A3C',.18,sss=.45,sssr=(1,.35,.15),coat=.8,coatr=.08); nt=sm.node_tree;b=nt.nodes['Principled BSDF']
    c=nt.nodes.new('ShaderNodeTexCoord'); w=nt.nodes.new('ShaderNodeTexWave'); w.wave_type='BANDS'; w.bands_direction='DIAGONAL'; w.inputs['Scale'].default_value=1.25; w.inputs['Distortion'].default_value=1.2; w.inputs['Detail'].default_value=1
    r=nt.nodes.new('ShaderNodeValToRGB'); r.color_ramp.elements[0].position=.80; r.color_ramp.elements[0].color=srgb('#EE6F35'); r.color_ramp.elements[1].position=.97; r.color_ramp.elements[1].color=srgb('#FBD9BE')
    nt.links.new(c.outputs['Object'],w.inputs['Vector']); nt.links.new(w.outputs['Fac'],r.inputs['Fac']); nt.links.new(r.outputs['Color'],b.inputs['Base Color'])
    V=[];nx,ny=70,40
    for i in range(nx):
        for j in range(ny):
            x=i/(nx-1)*2-1; y=j/(ny-1)*2-1
            e=(1-abs(x)**7*.18); yy=y*.64*(1-.10*x**4)
            z=1.16-.07*x*x-.46*abs(y)**2.6-.9*max(0,abs(x)-.80)**1.3+.012*math.sin(9*(x+.4*y))
            V.append((x*1.45*(1-.05*y*y),yy*1.06,z))
    F=[(i*ny+j,(i+1)*ny+j,(i+1)*ny+j+1,i*ny+j+1) for i in range(nx-1) for j in range(ny-1)]
    o=mesh('salmon',V,F,sm,parent=g); d=o.modifiers.new('s','SOLIDIFY'); d.thickness=.16; d.offset=-1; bv=o.modifiers.new('b','BEVEL'); bv.width=.05; bv.segments=4
    g.rotation_euler=(0,0,.5); return g

def donut():
    g=empty('donut'); random.seed(5)
    def tor(R,r,up,wob):
        def f(u,t):
            p=2*math.pi*u; rr=r*(1+wob*noise.noise(Vector((math.cos(t)*1.3,math.sin(t)*1.3,p))))
            return ((R+rr*math.cos(p))*math.cos(t),(R+rr*math.cos(p))*math.sin(t),rr*.85*math.sin(p)+.42)
        return f
    d=ramp_color(mat('dn','#CF9148',.55,sss=.2,bump=(30,.3,5)),3,[(.3,'#B87431'),(.7,'#DDA45C')]); surf('d',tor(.95,.46,0,.03),60,140,d,parent=g)
    gl=mat('glaze','#5A2C1C',.12,sss=.1,coat=1,coatr=.04)
    def f(u,t):
        drip=.32+.20*noise.noise(Vector((math.cos(t)*2.1,math.sin(t)*2.1,4)))
        p=-drip+u*(math.pi+2*drip); rr=.495-.03*(abs(u-.5)*2)**8
        return ((.95+rr*math.cos(p))*math.cos(t),(.95+rr*math.cos(p))*math.sin(t),rr*.87*math.sin(p)+.425)
    surf('gl',f,60,200,gl,parent=g)
    for i in range(90):
        t=random.uniform(0,6.283); p=random.uniform(.35,2.8); c=random.choice(['#F6D5D0','#F2B632','#7FB2D9','#F7F3E8','#E0533F'])
        m=bpy.data.materials.get('sp'+c) or mat('sp'+c,c,.3,coat=.4)
        n=Vector((math.cos(p)*math.cos(t),math.cos(p)*math.sin(t),math.sin(p)*.87)); o=lathe('sp',[(0,-.085),(.026,-.075),(.028,0),(.026,.075),(0,.085)],m,10,g)
        o.location=Vector((.95*math.cos(t),.95*math.sin(t),.425))+n*.505; q=n.to_track_quat('X','Z'); o.rotation_mode='QUATERNION'
        from mathutils import Quaternion; o.rotation_quaternion=q@Quaternion((1,0,0),random.uniform(0,3.1))
    return g

def cookie():
    g=empty('cookie'); random.seed(6)
    m=ramp_color(mat('ck','#C98F4E',.7,bump=(20,.9,8)),3.5,[(.3,'#B0732F'),(.7,'#DDAA66')])
    def f(u,t):
        k=u*1.12; R=min(1,k)*1.22*(1+.02*math.sin(5*t)+.015*math.sin(9*t)); 
        x,y=R*math.cos(t),R*math.sin(t)
        z=.26*(1-min(1,k)**5)+.10*noise.noise(Vector((x*2.2,y*2.2,0)))*(1-min(1,k)**6)+.06*noise.noise(Vector((x*6,y*6,2)))*(1-min(1,k)**6)
        if k>1: z=-.0; R*=.9
        return (x,y,max(z,0)+.02)
    surf('ck',f,90,220,m,parent=g); ch=mat('choc','#3A1D12',.25,coat=.5,coatr=.15)
    for i in range(13):
        a=i*2.4; r=.28+.075*i; r=min(r,1.0); o=sphere('c',random.uniform(.12,.17),ch,(r*math.cos(a),r*math.sin(a),.27),(1,.85,.7),g,24); o.rotation_euler=(random.uniform(-.4,.4),random.uniform(-.4,.4),a)
    return g

def egg():
    g=empty('egg')
    w=mat('ew','#FBF8EE',.25,sss=.5,sssr=(1,.9,.7),coat=.5,coatr=.1)
    def f(u,t):
        E=1.32+.16*math.sin(2*t+.6)+.12*math.sin(3*t+2)+.06*math.sin(5*t)
        k=min(1,u*1.06); R=E*k; z=.13*(1-k**7)+.16*math.exp(-(k/.42)**4)+.02*noise.noise(Vector((R*math.cos(t)*3,R*math.sin(t)*3,0)))
        if u*1.06>1: z=0
        return (R*math.cos(t),R*math.sin(t),z+.01)
    surf('w',f,80,200,w,parent=g)
    sphere('y',.47,mat('yolk','#F59A12',.1,sss=.4,sssr=(1,.45,.05),coat=1,coatr=.03),(.05,.03,.24),(1,1,.62),g,80); return g

def sausage():
    g=empty('saus')
    m=ramp_color(mat('sa','#A8361F',.2,sss=.25,coat=.9,coatr=.08,bump=(10,.12,3)),2.4,[(.3,'#6E1E10'),(.45,'#A8391F'),(.8,'#C9552D')])
    def f(u,t):
        x=(u*2-1)*1.5; e=max(0,1-abs(u*2-1)**9)**.5; R=.40*e
        for c in (-.95,-.45,.05,.55,1.0):       # 斜切口
            d=(x-c-.35*math.cos(t)); up=max(0,math.sin(t)); R-=.085*math.exp(-(d/.055)**2)*up*e
        return (x,R*math.cos(t),R*math.sin(t))
    surf('s',f,300,120,m,parent=g)
    s=lathe('stick',[(0,-2.9),(.05,-2.85),(.05,1.2),(0,1.22)],mat('stick','#D8B47A',.6,bump=(30,.3,3)),20,g); s.rotation_euler=(0,math.pi/2,0)
    g.location=(.25,.0,.42); g.rotation_euler=(0,0,.85); return g

FOODS=dict(bao=bao,tart=tart,orange=orange,strawberry=strawberry,sesame=sesame,tanghulu=tanghulu,melon=melon,nigiri=nigiri,donut=donut,cookie=cookie,egg=egg,sausage=sausage)

def chopstick():
    """一根筷子：方头圆尾，深胡桃木，尾端一截朱漆。沿 +X，尖在原点"""
    L=7.2; n=90; k=32; V=[]
    for i in range(n):
        s=i/(n-1); r=.052+.070*s**.9; sq=min(1,max(0,(s-.42)/.25)); e=min(1,min(s,1-s)/.004+.25)**.5
        for j in range(k):
            t=2*math.pi*j/k; c,sn=math.cos(t),math.sin(t); p=2+4*sq
            rr=r*e/((abs(c)**p+abs(sn)**p)**(1/p)); V.append((s*L,rr*c,rr*sn))
    F=grid_faces(n,k); F.append(tuple(range(k))); F.append(tuple((n-1)*k+j for j in reversed(range(k))))
    m=mat('walnut','#3B2418',.3,coat=.55,coatr=.16); nt=m.node_tree;b=nt.nodes['Principled BSDF']
    c=nt.nodes.new('ShaderNodeTexCoord'); mp=nt.nodes.new('ShaderNodeMapping'); mp.inputs['Scale'].default_value=(.7,14,14)
    t=nt.nodes.new('ShaderNodeTexNoise'); t.inputs['Scale'].default_value=2.2; t.inputs['Detail'].default_value=6
    r=nt.nodes.new('ShaderNodeValToRGB'); r.color_ramp.elements[0].position=.32; r.color_ramp.elements[0].color=srgb('#25140C'); r.color_ramp.elements[1].position=.70; r.color_ramp.elements[1].color=srgb('#6B432A')
    nt.links.new(c.outputs['Object'],mp.inputs['Vector']); nt.links.new(mp.outputs['Vector'],t.inputs['Vector']); nt.links.new(t.outputs['Fac'],r.inputs['Fac'])
    sx=nt.nodes.new('ShaderNodeSeparateXYZ'); nt.links.new(c.outputs['Object'],sx.inputs[0])
    gt=nt.nodes.new('ShaderNodeMath'); gt.operation='GREATER_THAN'; gt.inputs[1].default_value=L*.80; nt.links.new(sx.outputs[0],gt.inputs[0])
    mx=nt.nodes.new('ShaderNodeMix'); mx.data_type='RGBA'; nt.links.new(gt.outputs[0],mx.inputs[0]); nt.links.new(r.outputs[0],mx.inputs[6]); mx.inputs[7].default_value=srgb('#C23A28'); nt.links.new(mx.outputs[2],b.inputs['Base Color'])
    o=mesh('stick',V,F,m); return o

def area(loc,rot_to,size,power,color=(1,1,1),sy=None):
    l=bpy.data.lights.new('a','AREA'); l.energy=power; l.size=size; l.color=color
    if sy: l.shape='RECTANGLE'; l.size_y=sy
    o=bpy.data.objects.new('a',l); bpy.context.collection.objects.link(o); o.location=loc
    o.rotation_euler=(Vector(rot_to)-Vector(loc)).to_track_quat('-Z','Y').to_euler(); return o

def studio(bg, W=1080, H=1440, samples=64, fill=.42, shift=(0,0), dist=16, lens=85, elev=52, key=560):
    s=bpy.context.scene; s.render.engine='CYCLES'; c=s.cycles; c.samples=samples; c.use_denoising=True
    try: c.denoiser='OPENIMAGEDENOISE'
    except Exception: pass
    c.use_adaptive_sampling=True; c.adaptive_threshold=.03; c.max_bounces=6; c.sample_clamp_indirect=4
    s.render.resolution_x=W; s.render.resolution_y=H; s.render.use_persistent_data=True
    s.view_settings.view_transform='Khronos PBR Neutral' if 'Khronos PBR Neutral' in [i.name for i in type(s.view_settings).bl_rna.properties['view_transform'].enum_items] else 'Standard'
    s.render.image_settings.file_format='PNG'; s.render.image_settings.compression=15
    w=bpy.data.worlds.new('w'); s.world=w
    try: w.use_nodes=True
    except Exception: pass
    w.node_tree.nodes['Background'].inputs[0].default_value=(1,1,1,1); w.node_tree.nodes['Background'].inputs[1].default_value=fill
    fm=mat('bg',bg,.75,spec=.15); me=mesh('floor',[(-900,-60,0),(900,-60,0),(900,1500,0),(-900,1500,0)],[(0,1,2,3)],fm,False)
    L=[area((-5,4.5,8),(0,0,.3),4.5,key,(1,.965,.92)), area((6,-3,5),(0,0,.5),6,key*.16,(.88,.94,1)), area((1.5,7,3.2),(0,0,.6),3,key*.30,(1,1,1),1.2)]
    for l in L: l.visible_camera=False
    cam=bpy.data.cameras.new('c'); cam.lens=lens; cam.sensor_fit='VERTICAL'; cam.sensor_height=36
    o=bpy.data.objects.new('c',cam); bpy.context.collection.objects.link(o); s.camera=o
    e=math.radians(elev); t=Vector((0,0,.45)); o.location=t+Vector((0,-math.cos(e)*dist,math.sin(e)*dist)); o.rotation_euler=(t-o.location).to_track_quat('-Z','Y').to_euler()
    cam.shift_x,cam.shift_y=shift; return o
