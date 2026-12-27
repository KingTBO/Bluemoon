import sys,os; sys.path.insert(0,os.path.dirname(__file__)); import foods as f, bpy, time
W,H,S=int(sys.argv[1]),int(sys.argv[2]),int(sys.argv[3]); out=sys.argv[4]; names=sys.argv[5:] or list(f.FOODS)
BG=dict(bao='#15130F',tart='#C6402C',orange='#2F6699',strawberry='#A9C29A',sesame='#E8B33F',tanghulu='#F0C9C2',melon='#1F4B45',nigiri='#D9D3C4',donut='#F1A7A0',cookie='#7FA9C9',egg='#D8542F',sausage='#F0E2BF')
os.makedirs(out,exist_ok=True)
for n in names:
    t=time.time(); f.reset(); f.studio(BG[n],W,H,S,shift=(0,.075),key=900 if n=="bao" else 560); f.FOODS[n]()
    bpy.context.scene.render.filepath=f'{out}/{n}.png'; bpy.ops.render.render(write_still=True); print('DONE',n,round(time.time()-t,1),flush=True)
