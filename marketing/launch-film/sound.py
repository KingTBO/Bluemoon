"""声音：全部来自 App 已定的「光」这一组（tick / start / goal），按画面时间线摆放。"""
import os, numpy as np, wave, json, sys, subprocess
T=json.loads(sys.argv[1]); out=sys.argv[2]; SR=48000; A=os.environ.get('APP_ASSETS','../../mobile/assets/')+'sounds/'
def rd(n):
    b=subprocess.run(['ffmpeg','-v','error','-i',A+n,'-f','f32le','-ac','2','-ar',str(SR),'-'],capture_output=True).stdout
    return np.frombuffer(b,np.float32).reshape(-1,2)
tick,start,goal=rd('tick.wav'),rd('start.wav'),rd('goal.wav')
N=int((T['end']/30+.1)*SR); mix=np.zeros((N,2),np.float32)
def slow(x,k): i=np.arange(0,len(x)-1,k); f=(i%1)[:,None]; j=i.astype(int); return x[j]*(1-f)+x[j+1]*f
def put(x,fr,g):
    a=int(fr/30*SR); n=min(len(x),N-a); 
    if n>0: mix[a:a+n]+=x[:n]*g
norm=lambda x:x/np.abs(x).max()
tick,start,goal=norm(tick),norm(start),norm(goal)
put(tick,5,.30)
for k in 'BCD': put(slow(tick,.8),T[k],.42)
io=lambda t:t*t*(3-2*t); last=0                      # 时钟快进：每过两分钟一声，越走越密，黑场时一下停住
for q in range(int(T['wall']*8),int(T['black']*8)):
    f=q/8; m=81*io(np.clip((f-T['wall']-4)/(T['black']-8-T['wall']),0,1))
    if int(m/2)>last: last=int(m/2); put(tick,f,.22+.30*m/81)
wood=slow(tick,.34)
put(wood,T['lay']+12.6,.75); put(slow(tick,.40),T['lay']+16.8,.55); put(start,T['lay']+17,.36)
put(goal,T['full']-1,.42)
mix[-int(.3*SR):]*=np.linspace(1,0,int(.3*SR))[:,None]
mix*=.71/max(.71,np.abs(mix).max())
w=wave.open(out,'wb'); w.setnchannels(2); w.setsampwidth(2); w.setframerate(SR); w.writeframes((mix*32767).astype('<i2').tobytes()); w.close(); print('peak',np.abs(mix).max(),'ticks',last)
