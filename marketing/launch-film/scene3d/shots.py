"""动的镜头。用法：python shots.py <镜头> <宽> <采样> <输出目录> <帧...|a-b>"""
import sys,os,math; sys.path.insert(0,os.path.dirname(__file__))
import foods as f, bpy
from mathutils import Vector, Quaternion
shot,W,S,out=sys.argv[1],int(sys.argv[2]),int(sys.argv[3]),sys.argv[4]
fr=[]
for a in sys.argv[5:]:
    if '-' in a: x,y=a.split('-'); fr+=range(int(x),int(y)+1)
    else: fr.append(int(a))
H=W*4//3; os.makedirs(out,exist_ok=True)
cl=lambda x:max(0,min(1,x)); io=lambda x:cl(x)**2*(3-2*cl(x)); out3=lambda x:1-(1-cl(x))**3; in2=lambda x:cl(x)**2.2
BG=dict(bao='#15130F',tart='#C6402C',orange='#2F6699',strawberry='#A9C29A',lay='#15130F')
f.reset(); sc=bpy.context.scene
cam=f.studio(BG[shot],W,H,S,shift=(0,.075) if shot!='lay' else (0,0), key=900 if shot in('bao','lay') else 560, fill=.42)
sc.render.use_motion_blur=True; sc.render.motion_blur_shutter=.55
A=f.chopstick(); B=f.chopstick()
for o in (A,B): o.rotation_mode='QUATERNION'
def aim(o,tip,d,roll=0): o.location=tip; o.rotation_quaternion=Vector(d).normalized().to_track_quat('X','Z')@Quaternion((1,0,0),roll)
def key(o,n):
    o.keyframe_insert('location',frame=n); o.keyframe_insert('rotation_quaternion' if o.rotation_mode=='QUATERNION' else 'rotation_euler',frame=n)
D=Vector((.80,-.52,.42)).normalized(); P=Vector((.545,.838,0))
GEO=dict(bao=(1.0,.42,1.55),tart=(.98,.50,1.5),orange=(1.02,.75,1.5),strawberry=(.80,.80,1.3))
if shot!='lay':
    food=f.FOODS[shot](); home=food.location.copy(); r,z,op=GEO[shot]
    T=dict(bao=(20,31,31,36,39,56)).get(shot,(0,4,4,6,6,12))      # 伸入 起止 / 合拢 起止 / 抬走 起止
    N=T[5]+2
    for n in range(-1,N+1):
        en=out3((n-T[0])/(T[1]-T[0])); c=io((n-T[2])/(T[3]-T[2])); up=in2((n-T[4])/(T[5]-T[4]))
        lift=Vector((5.0,-1.4,5.2))*up; w=op+(r-op)*c
        for o,s in ((A,1),(B,-1)):
            tip=Vector((0,0,z))+P*s*w-D*.42+D*7.5*(1-en)+lift
            tail=Vector((0,0,z))+P*s*.34+D*7.2+D*7.5*(1-en)+lift
            aim(o,tip,tail-tip); key(o,n)
        food.location=home+lift; key(food,n)
else:
    sc.world.cycles_visibility.camera=False
    b=f.area((0,150,15),(0,0,0),170,230000,(1,.46,.18),22); b.visible_camera=False
    lamps=[(o.data,o.data.energy) for o in sc.objects if o.type=='LIGHT' and o!=b]; wb=sc.world.node_tree.nodes['Background'].inputs[1]
    dy=(.15,-.15)
    for n in range(-1,71):
        for i,(o,t0) in enumerate(((A,0),(B,4))):
            p=out3((n-t0)/17); q=in2((n-t0)/13)
            ang=math.radians(-24)*(1-p); hgt=.115+2.6*(1-q)
            cen=Vector((1.5*(1-p),dy[i]-2.6*(1-p),hgt)); d=Vector((math.cos(ang),math.sin(ang),-.0+.16*(1-q)))
            d.normalize(); aim(o,cen-d*3.6,d); key(o,n)
        k=io((n-34)/34); e=math.radians(52+(.6-52)*k); di=26+(11.5-26)*k; t=Vector((0,0,.115))
        cam.location=t+Vector((0,-math.cos(e)*di,math.sin(e)*di)); cam.rotation_euler=(t-cam.location).to_track_quat('-Z','Y').to_euler(); key(cam,n)
        dusk=1-.93*io((n-36)/28)
        for l,e0 in lamps: l.energy=e0*dusk; l.keyframe_insert('energy',frame=n)
        wb.default_value=.42*dusk; wb.keyframe_insert('default_value',frame=n)
import time
for n in fr:
    p=f'{out}/{shot}_{n:03d}.png'
    if os.path.exists(p): continue
    t=time.time(); sc.frame_set(n); sc.render.filepath=p; bpy.ops.render.render(write_still=True); print('DONE',shot,n,round(time.time()-t,1),flush=True)
