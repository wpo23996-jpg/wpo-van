#!/usr/bin/env python3
"""Seven small cartoon sound effects written as 16-bit mono WAV into assets/zt/sfx, from nothing but sine waves and noise."""
import math, os, random, struct, wave

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "zt", "sfx")
os.makedirs(OUT, exist_ok=True)
SR = 22050
random.seed(7)


def write(name, seconds, fn, gain=0.8):
    n = int(SR * seconds)
    data = [fn(i / SR, i / n) for i in range(n)]
    peak = max(1e-6, max(abs(v) for v in data))
    frames = b"".join(struct.pack("<h", int(max(-1.0, min(1.0, v / peak * gain)) * 32767)) for v in data)
    with wave.open(os.path.join(OUT, name), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(frames)
    print(name, n)


def sine(f, t):
    return math.sin(2 * math.pi * f * t)


def noise():
    return random.uniform(-1, 1)


# click: a short pitched pop that drops
write("sfx_click.wav", 0.09, lambda t, u: sine(900 - 500 * u, t) * (1 - u) ** 2, 0.6)
# upgrade: three rising notes, each ringing into the next
def upgrade(t, u):
    v = 0.0
    for k, f in enumerate([523.25, 659.25, 783.99, 1046.5]):
        s = t - k * 0.07
        if s >= 0:
            v += (sine(f, s) + 0.3 * sine(f * 2, s)) * math.exp(-s * 9)
    return v
write("sfx_upgrade.wav", 0.55, upgrade, 0.7)
# swing: filtered noise swelling and falling
state = [0.0]
def swing(t, u):
    state[0] += (noise() - state[0]) * (0.08 + 0.35 * math.sin(math.pi * u))
    return state[0] * math.sin(math.pi * u) ** 1.5
write("sfx_swing.wav", 0.22, swing, 0.55)
# hit: a pan clang, two detuned partials over a thump
write("sfx_hit.wav", 0.2, lambda t, u: (sine(620, t) + 0.6 * sine(1470, t) + 0.4 * sine(2310, t)) * math.exp(-t * 28) + sine(110 - 50 * u, t) * math.exp(-t * 40) + noise() * 0.25 * math.exp(-t * 90), 0.8)
# coin: two bright pings
write("sfx_coin.wav", 0.28, lambda t, u: (sine(1318.5, t) * math.exp(-t * 22) if t < 0.07 else sine(1975.5, t - 0.07) * math.exp(-(t - 0.07) * 14)) * 0.9, 0.5)
# boom: low sweep under decaying noise
low = [0.0]
def boom(t, u):
    low[0] += (noise() - low[0]) * 0.12
    return sine(90 - 55 * u, t) * math.exp(-t * 5) + low[0] * 1.6 * math.exp(-t * 7)
write("sfx_boom.wav", 0.6, boom, 0.9)
# win: a four-note fanfare with a brassy edge
def win(t, u):
    v = 0.0
    for k, (f, start, hold) in enumerate([(523.25, 0.0, 0.14), (659.25, 0.14, 0.14), (783.99, 0.28, 0.14), (1046.5, 0.42, 0.6)]):
        s = t - start
        if 0 <= s:
            env = min(1.0, s * 60) * math.exp(-max(0.0, s - hold) * 6)
            v += (sine(f, s) + 0.5 * sine(f * 2, s) + 0.3 * sine(f * 3, s)) * env
    return v
write("sfx_win.wav", 1.1, win, 0.7)
