"""Generates the placeholder sounds (to be replaced by Ashenfor's tracks).
pad.ogg: seamless chord pad loop (36 s); water.ogg: lapping water (24 s); bell.ogg: one bell on D5."""
import numpy as np, subprocess, os
from scipy.signal import butter, lfilter, fftconvolve
SR = 44100
OUT = os.path.join(os.path.dirname(__file__), '..', 'assets', 'audio')
rng = np.random.default_rng(3)
mtof = lambda m: 440 * 2 ** ((m - 69) / 12)
CHORDS = [[38,50,57,61,64,66],[35,47,54,57,61,62],[31,43,50,54,59,61],[33,45,52,54,59,64]]
CH = 9.0; LOOP = CH * len(CHORDS); TAIL = 7.0

def tri(ph): return 2 * np.abs(2 * (ph / (2*np.pi) % 1) - 1) - 1
def lowpass(x, f, o=2): b, a = butter(o, f / (SR/2)); return lfilter(b, a, x)
def bandpass(x, lo, hi): b, a = butter(2, [lo/(SR/2), hi/(SR/2)], btype='band'); return lfilter(b, a, x)
def save(name, st):
    st = st / (np.max(np.abs(st)) + 1e-9) * 0.85
    wav = f'/tmp/{name}.wav'
    import wave
    with wave.open(wav, 'wb') as w:
        w.setnchannels(2); w.setsampwidth(2); w.setframerate(SR)
        w.writeframes((st.T * 32767).astype('<i2').tobytes())
    subprocess.run(['ffmpeg','-y','-loglevel','error','-i',wav,'-c:a','libvorbis','-q:a','6',os.path.join(OUT, name + '.ogg')], check=True)

def reverb(x, secs=4.5, decay=2.4, mix=0.45, seed=0):
    n = int(SR*secs); r = np.random.default_rng(seed)
    ir = r.uniform(-1, 1, n) * (1 - np.arange(n)/n) ** decay
    ir = lowpass(ir, 5000); ir /= np.sqrt(np.sum(ir**2))
    return x * (1-mix) + fftconvolve(x, ir)[:len(x)] * mix * 0.6

# ---- pad ----
N = int(SR * (LOOP + TAIL)); t = np.arange(N) / SR
L = np.zeros(N); R = np.zeros(N)
for ci, chord in enumerate(CHORDS):
    t0 = ci * CH
    for ni, m in enumerate(chord):
        s0 = t0 + ni * 0.12; dur = CH; f = mtof(m)
        idx = (t >= s0) & (t < s0 + dur + 5)
        tt = t[idx] - s0
        env = np.clip(tt / 3.5, 0, 1) * np.where(tt > dur, np.exp(-(tt - dur) * 1.4), 1)
        vol = 0.05 if ni == 0 else 0.022
        for side, det in ((L, -4), (R, 4)):
            ph = 2*np.pi*f*tt
            v = np.sin(ph * 2**(det/1200)) + 0.6*tri(ph * 2**((det+7)/1200)) + np.sin(ph * 2**((det-9)/1200))
            side[idx] += v * env * vol
L = lowpass(L, 1500); R = lowpass(R, 1500)
L = reverb(L, seed=1); R = reverb(R, seed=2)
n = int(SR*LOOP)
for s in (L, R): s[:N-n] += s[n:]          # seamless loop: the tail wraps back to the start
save('pad', np.vstack([L[:n], R[:n]]))

# ---- water ----
n = int(SR * 24); t = np.arange(n) / SR
def water_ch(seed):
    x = np.random.default_rng(seed).uniform(-1, 1, n + SR)
    x = bandpass(x, 250, 900)[SR:]
    mod = 0.55 + 0.25*np.sin(2*np.pi*t/24*3) + 0.2*np.sin(2*np.pi*t/24*7 + seed)
    return x * mod
save('water', np.vstack([water_ch(4), water_ch(5)]))

# ---- bell (D5) ----
n = int(SR * 4.5); t = np.arange(n) / SR; f = mtof(74)
b = sum(a*np.sin(2*np.pi*f*mul*t) * np.exp(-t*(1.1 + mul*0.5)) for mul, a in ((1,1),(2.01,0.25),(3.02,0.08),(4.1,0.03)))
b *= np.clip(t/0.008, 0, 1)
save('bell', np.vstack([b, b]))
print('ok')
