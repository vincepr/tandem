# /// script
# requires-python = ">=3.10"
# dependencies = ["numpy"]
# ///
"""Makes all sounds from nothing: `uv run tools/sound.py` writes assets/sound/*.wav. A sound is a function named like its file."""
import wave
from pathlib import Path
import numpy as np
RATE = 32000
OUT = Path(__file__).resolve().parents[1] / "assets" / "sound"
ALL = {}
def level(peak):
    def wrap(f): ALL[f.__name__] = (f, peak); return f
    return wrap
def T(s): return np.arange(int(s * RATE)) / RATE
def sweep(t, a, b, k=6): f = b + (a - b) * np.exp(-k * t); return np.sin(2 * np.pi * np.cumsum(f) / RATE)
def noise(t, seed=1): return np.random.default_rng(seed).standard_normal(len(t))
def low(x, hz):
    f = np.fft.rfftfreq(len(x), 1 / RATE); return np.fft.irfft(np.fft.rfft(x) / (1 + (f / hz) ** 4), len(x))
def high(x, hz): return x - low(x, hz)
def notes(hz, each, decay=7, last=0.5):
    n = int(each * RATE); out = np.zeros(int((each * (len(hz) - 1) + last) * RATE))
    for i, h in enumerate(hz):
        t = T(last); s = (np.sin(2*np.pi*h*t) + .35*np.sin(4*np.pi*h*t) + .12*np.sin(6*np.pi*h*t)) * np.exp(-decay*t) * np.minimum(1, t*300)
        out[i*n:i*n+len(s)] += s[:len(out)-i*n]
    return out
@level(.35)
def tap(): t = T(.07); return sweep(t, 900, 500, 60) * np.exp(-60 * t)
@level(.4)
def key(): t = T(.12); return np.sin(2*np.pi*740*t) * np.exp(-30 * t)
@level(.4)
def take(): t = T(.14); return low(noise(t), 1800) * np.exp(-40*t) + .4*sweep(t, 300, 520, 20)*np.exp(-22*t)
@level(.45)
def step(): return notes([523, 784], .07, 14, .25)
@level(.55)
def ready(): return notes([523, 659, 988], .08, 7, .5)
@level(.5)
def wrong(): t = T(.28); return np.sign(np.sin(2*np.pi*130*t)) * .5 * np.exp(-9*t) + np.sin(2*np.pi*92*t)*np.exp(-9*t)
@level(.45)
def fixed(): return notes([392, 587], .09, 10, .35)
@level(.7)
def laser(): t = T(.35); return (sweep(t, 2200, 240, 14) + .3*high(noise(t), 3000)*np.exp(-30*t)) * np.exp(-9*t)
@level(.6)
def mortar(): t = T(.32); return sweep(t, 300, 70, 14)*np.exp(-12*t) + .6*low(noise(t, 21), 1100)*np.exp(-20*t)
@level(.85)
def heavy(): t = T(.9); return sweep(t, 420, 48, 9)*np.exp(-4*t) + .7*low(noise(t), 900)*np.exp(-7*t)
@level(.55)
def fire_foe(): t = T(.45); return (sweep(t, 700, 130, 9) + .5*low(noise(t), 1400)) * np.exp(-8*t)
@level(.95)
def hit(): t = T(.8); return low(noise(t), 700)*np.exp(-6*t)*1.4 + sweep(t, 160, 38, 10)*np.exp(-5*t)
@level(.6)
def hit_foe(): t = T(.5); return low(noise(t, 3), 1300)*np.exp(-10*t) + .7*sweep(t, 260, 60, 12)*np.exp(-8*t)
@level(.5)
def shield(): t = T(.5); return (np.sin(2*np.pi*620*t) + np.sin(2*np.pi*931*t) + .5*np.sin(2*np.pi*1490*t)) * np.exp(-8*t) * (1+.4*np.sin(2*np.pi*31*t))
@level(.4)
def miss(): t = T(.45); return high(low(noise(t, 5), 2600), 500) * np.sin(np.pi*t/.45)**2
@level(.5)
def aimed(): return notes([880, 880], .13, 16, .2)
@level(.7)
def alarm(): t = T(1.2); return np.tanh(2*np.sin(2*np.pi*np.cumsum(np.where((t*2.5) % 1 < .5, 560, 420))/RATE)) * np.minimum(1, (1.2-t)*6)
@level(.6)
def fire(): t = T(.7); return low(noise(t, 8), 1500) * np.sin(np.pi*t/.7) * (1+.6*np.sin(2*np.pi*13*t))
@level(.7)
def broken(): t = T(.6); return np.sign(np.sin(2*np.pi*np.cumsum(180*np.exp(-3*t))/RATE))*.4*np.exp(-5*t) + high(noise(t, 9), 2500)*.4*np.exp(-14*t)
@level(.7)
def down(): return notes([440, 330, 220], .16, 5, .7)
@level(.6)
def lift(): return notes([330, 440, 659], .1, 6, .5)
@level(.55)
def dodge(): t = T(.7); return low(noise(t, 11), 1100)*np.sin(np.pi*t/.7)**2 + .5*sweep(t, 90, 240, 4)*np.exp(-4*t)
@level(.7)
def won(): return notes([392, 523, 659, 784, 1047], .13, 3.5, 1.4)
@level(.7)
def lost(): return notes([392, 370, 294, 196], .28, 2.5, 1.6)
@level(.55)
def coin(): return notes([1319, 1760], .07, 8, .6)
OUT.mkdir(parents=True, exist_ok=True)
for name, (f, peak) in ALL.items():
    x = f(); x = x / (np.abs(x).max() + 1e-9) * peak; n = min(400, len(x)); x[-n:] *= np.linspace(1, 0, n)
    with wave.open(str(OUT / f"{name}.wav"), "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(RATE); w.writeframes((x * 32767).astype("<i2").tobytes())
print(len(ALL), "sounds")
