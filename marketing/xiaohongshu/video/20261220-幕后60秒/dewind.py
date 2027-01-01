# 去掉气流打在话筒上的「破风」声（只用 numpy；读文件靠 ffmpeg）。
# 用法：python3 dewind.py <录音，双声道> <out.wav 单声道 48 kHz 24 bit>
#
# 道理：手机录音是两个话筒。人声在 1 kHz 以下到两个话筒几乎一模一样（量过，相干度 0.97 到 0.99），
# 气流打在话筒上的声音则是各打各的，两边对不上（「本」「放」「帮」「不」「被」和 APP 的 P 上最明显，相干度掉到 0.5 以下）。
# 所以逐帧、逐频率看两个话筒像不像：像，就一点不动；不像，就按不像的程度压下去，最多压 16 dB。
# 只处理 900 Hz 以下（破风的能量在低频；再往上，人声在两个话筒间本来就不那么一致，不能用这个办法）。
# 900 Hz 以下用两个话筒的平均（各打各的噪声再少 3 dB），1100 Hz 以上只用第一个话筒（两个加起来高频会发虚）。
# 单声道的录音没有第二个话筒可比，原样写出去。
import subprocess, sys, wave
import numpy as np

src, dst = sys.argv[1], sys.argv[2]
SR = 48000
ch = int(subprocess.run(['ffprobe', '-v', 'error', '-select_streams', 'a:0', '-show_entries', 'stream=channels', '-of', 'csv=p=0', src], capture_output=True, text=True).stdout.strip())
raw = subprocess.run(['ffmpeg', '-v', 'error', '-i', src, '-f', 'f32le', '-ar', str(SR), '-'], capture_output=True).stdout
x = np.frombuffer(raw, dtype=np.float32).astype(np.float64).reshape(-1, ch)

def write(y):
    out = wave.open(dst, 'w')
    out.setnchannels(1); out.setsampwidth(3); out.setframerate(SR)
    v = (np.clip(y, -1, 1) * 8388607).astype('<i4')
    out.writeframes(np.ascontiguousarray(v.view(np.uint8).reshape(-1, 4)[:, :3]).tobytes())

if ch < 2:
    write(x[:, 0]); print('单声道录音，没有第二个话筒可比，没有处理'); sys.exit(0)

L, R = x[:, 0], x[:, 1]
N, H = 2048, 512
win = np.hanning(N + 1)[:N]                                   # 周期汉宁窗，4 倍重叠
def stft(v):
    p = np.concatenate([np.zeros(N), v, np.zeros(N)])
    return np.array([np.fft.rfft(p[i:i + N] * win) for i in range(0, len(p) - N + 1, H)])
SL, SR_ = stft(L), stft(R)
f = np.fft.rfftfreq(N, 1 / SR)

def smooth(a, kt=5, kf=5):                                    # 时间 5 帧（约 50 ms）、频率 5 格（约 120 Hz）内取平均
    a = np.apply_along_axis(lambda v: np.convolve(v, np.ones(kt) / kt, 'same'), 0, a)
    return np.apply_along_axis(lambda v: np.convolve(v, np.ones(kf) / kf, 'same'), 1, a)
cross = SL * np.conj(SR_)
coh = np.abs(smooth(cross.real) + 1j * smooth(cross.imag)) / np.sqrt(smooth(np.abs(SL) ** 2) * smooth(np.abs(SR_) ** 2) + 1e-20)

# 相干度 0.9 以上不动；往下越不像压得越多：0.6 约 -8 dB，再往下到底 -16 dB
g = np.clip(coh / 0.9, 0, 1) ** 2.4
g = np.maximum(g, 10 ** (-16 / 20))
quiet = (np.abs(SL) ** 2 + np.abs(SR_) ** 2).sum(1) < 1e-4 * np.percentile((np.abs(SL) ** 2 + np.abs(SR_) ** 2).sum(1), 95)
g[quiet] = 1                                                  # 停顿里本来就是静的，不去碰（底噪的相干度没有意义）
lowpart = np.clip((1100 - f) / (1100 - 900), 0, 1)            # 900 Hz 以下全算，1100 Hz 以上不算
mid = (SL + SR_) / 2
S = lowpart[None, :] * mid * g + (1 - lowpart[None, :]) * SL

y = np.zeros(len(L) + 2 * N)
for i in range(len(S)):
    y[i * H:i * H + N] += np.fft.irfft(S[i], N) * win
y = y[N:N + len(L)] / 1.5                                     # 汉宁窗平方、4 倍重叠的和是 1.5
write(y)

low = f < 900
cut = 20 * np.log10(g[:, low].mean(1))
hit = (cut < -3) & ~quiet
t = np.arange(len(cut)) * H / SR - N / 2 / SR
starts = t[1:][np.diff(hit.astype(int)) == 1]
print(f'破风：压了 {len(starts)} 处，最重的一处平均压 {cut.min():.0f} dB；在（秒）', ' '.join(f'{s:.1f}' for s in starts))
