# Final masters of the "Light" set for the app: high-pass at 60 Hz, tail cut at -55 dB with a 25 ms fade, levels kept, TPDF dither to 16-bit.
import numpy as np, wave, os, sys
SR=48000
def fftfilt(x, lo):
    N=1<<(len(x)-1).bit_length(); X=np.fft.rfft(x,N); f=np.fft.rfftfreq(N,1/SR)+1e-9
    return np.fft.irfft(X/np.sqrt(1+(lo/f)**4),N)[:len(x)]
src, dst = sys.argv[1], sys.argv[2]; os.makedirs(dst, exist_ok=True)
rng=np.random.default_rng(1)
for fn in sorted(os.listdir(src)):
    w=wave.open(os.path.join(src,fn)); a=np.frombuffer(w.readframes(w.getnframes()),np.int16).reshape(-1,2).T/32768
    peak0=np.abs(a).max()
    a=np.stack([fftfilt(c,60) for c in a])
    env=np.abs(a).max(0); last=np.nonzero(env>env.max()*10**(-55/20))[0][-1]
    a=a[:,:last+1]; f=int(.025*SR); a[:,-f:]*=np.linspace(1,0,f)
    a*=peak0/np.abs(a).max()
    d=(rng.random(a.shape)-rng.random(a.shape))/32768
    pcm=np.clip(np.round((a+d)*32767),-32768,32767).astype(np.int16)
    name=fn.replace('h-','')
    o=wave.open(os.path.join(dst,name),'wb'); o.setnchannels(2); o.setsampwidth(2); o.setframerate(SR); o.writeframes(pcm.T.tobytes()); o.close()
    print(name, '%.2fs'%(a.shape[1]/SR), '%.1f dBFS'%(20*np.log10(peak0)))
