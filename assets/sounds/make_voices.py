"""Makes Tidebound's NPC voice blips (original, synthesized here, no samples).

    python make_voices.py   -> voice_plain.wav, voice_soft.wav, voice_gruff.wav, voice_bubbly.wav

Each is one short blip; the game pitches it per NPC (Sounds.Voices). Upload them in
Studio (Asset Manager > Bulk Import) and paste the ids into Sounds.VoiceWaves.
"""
import math, os, random, struct, wave

RATE = 44100
HERE = os.path.dirname(os.path.abspath(__file__))


def envelope(i, n, attack=0.004, release=0.025):
    t = i / RATE
    length = n / RATE
    a = min(1.0, t / attack)
    r = min(1.0, (length - t) / release)
    return max(0.0, min(a, r))


def render(name, seconds, osc, gain=0.55):
    n = int(RATE * seconds)
    out, phase, lp = [], 0.0, 0.0
    for i in range(n):
        t = i / RATE
        freq, sample, smooth = osc(t, phase)
        phase = (phase + freq / RATE) % 1.0
        lp += (sample - lp) * smooth  # gentle low-pass so the edges don't hiss
        out.append(lp * envelope(i, n) * gain)
    peak = max(abs(s) for s in out) or 1
    with wave.open(os.path.join(HERE, name), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(RATE)
        w.writeframes(b"".join(struct.pack("<h", int(s / peak * 0.85 * 32767)) for s in out))


def plain(t, p):  # square: the classic RPG text blip
    return 520, (1.0 if p < 0.5 else -1.0), 0.35


def soft(t, p):  # triangle: rounder and gentler
    return 470, 4 * abs(p - 0.5) - 1, 0.5


random.seed(7)


def gruff(t, p):  # low buzzy saw with a little grit
    return 230, (2 * p - 1) * 0.85 + (random.random() * 2 - 1) * 0.12, 0.28


def bubbly(t, p):  # sine that slides up quickly: a "bloop"
    return 380 + 900 * min(t / 0.05, 1.0), math.sin(2 * math.pi * p), 0.8


render("voice_plain.wav", 0.06, plain)
render("voice_soft.wav", 0.07, soft)
render("voice_gruff.wav", 0.065, gruff)
render("voice_bubbly.wav", 0.065, bubbly)
