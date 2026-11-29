# 인트로 SOROK 로고 "슈와앙" 소리 (sounds/whoosh.wav)
import numpy as np, wave, os
from scipy.signal import butter, sosfilt, sosfilt_zi
SR = 32000
OUT = os.path.join(os.path.dirname(__file__), '..', 'sounds')
rng = np.random.default_rng(7)
n = int(1.6 * SR); t = np.arange(n) / SR
x = np.zeros(n)
# 1) 바람 가르는 소리: 소음의 중심 높이를 400 → 3200Hz로 끌어올렸다가(0~0.45초) 빠르게 사라짐
nz = rng.standard_normal(n)
blk = 256; y = np.zeros(n); zi = None
for i in range(0, n, blk):
    tt = i / SR
    fc = 400 * (8 ** min(1.0, tt / 0.45)) if tt < 0.45 else 3200 * (0.25 ** min(1.0, (tt - 0.45) / 0.35))
    lo, hi = max(60, fc * 0.55), min(SR / 2 - 100, fc * 1.6)
    sos = butter(2, [lo, hi], btype='bandpass', fs=SR, output='sos')
    if zi is None or zi.shape != sosfilt_zi(sos).shape:
        zi = sosfilt_zi(sos) * 0
    y[i:i + blk], zi = sosfilt(sos, nz[i:i + blk], zi=zi)
env = np.where(t < 0.45, (t / 0.45) ** 2.2, np.exp(-(t - 0.45) / 0.09))
x += y * env * 0.55
# 2) 착지 쿵: 낮은 소리 90 → 40Hz
it = np.clip(t - 0.45, 0, None)
x += np.where(t >= 0.45, np.sin(2 * np.pi * (90 * it - 31 * it * it)) * np.exp(-it / 0.22) * 0.55, 0)
# 3) 반짝: 높은 종소리 두 개가 은은하게
for f, v in [(1568, 0.05), (2093, 0.035), (3136, 0.02)]:
    x += np.where(t >= 0.47, np.sin(2 * np.pi * f * (t - 0.47)) * np.exp(-np.clip(t - 0.47, 0, None) / 0.5) * v, 0)
x = x / max(1e-6, np.abs(x).max()) * 0.85
pcm = (np.clip(x, -1, 1) * 32767).astype('<i2')
with wave.open(os.path.join(OUT, 'whoosh.wav'), 'wb') as w:
    w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR); w.writeframes(pcm.tobytes())
print('whoosh.wav', len(pcm) / SR, 's')
