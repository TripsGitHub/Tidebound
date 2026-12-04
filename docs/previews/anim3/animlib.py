# Python port of Anim.lua sampling + Appearance grips, for preview renders.
import math, re, json, os
REPO = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), '../../..'))
SRC = open(f'{REPO}/src/client/Anim.lua').read()
Z = (0.0, 0.0, 0.0)
ABSOLUTE = {'RightShoulder', 'RightElbow', 'RightWrist', 'LeftShoulder', 'LeftElbow', 'LeftWrist'}

def _poses(text):
    return {j: tuple(float(x) for x in v.split(',')) for j, v in re.findall(r'(\w+) = V\(([^)]*)\)', text)}

def parse_block(start, end):
    body = SRC[SRC.index(start):SRC.index(end)]
    anims = {}
    for m in re.finditer(r'\n\t(\w+) = \{\n(.*?)\n\t\},', body, re.S):
        keys = []
        for chunk in m.group(2).split('{ t = ')[1:]:
            t = float(re.match(r'[\d.]+', chunk).group(0))
            keys.append((t, _poses(chunk) or None))
        anims[m.group(1)] = keys
    return anims

def table(name, end):
    return _poses(SRC[SRC.index(name):SRC.index(end)])

def add(a, b, k=1.0): return tuple(x + y * k for x, y in zip(a, b))
def lerp(a, b, f): return tuple(x + (y - x) * f for x, y in zip(a, b))

def parse_anims(start, end):
    body = SRC[SRC.index(start):SRC.index(end)]
    anims = {}
    for m in re.finditer(r'\n\t(\w+) = \{\n(.*?)\n\t\},', body, re.S):
        keys = []
        for chunk in m.group(2).split('{ t = ')[1:]:
            t = float(re.match(r'[\d.]+', chunk).group(0))
            keys.append({'t': t, 'pose': _poses(chunk) or None, 'stop': 'stop = true' in chunk})
        anims[m.group(1)] = keys
    return anims

ANIMS = parse_anims('local ANIMS', 'local REACTS')
HOLD = _poses(SRC[SRC.index('local HOLD'):SRC.index('local BLEND_IN')])

def kv(key, j, under, ab):
    p = key['pose']
    if p and j in p: return p[j]
    return under.get(j, Z) if ab else Z

def tan(keys, i, j, under, ab):
    if i == 0 or i == len(keys) - 1 or keys[i]['stop']: return Z
    p, q = keys[i - 1], keys[i + 1]
    a, b = kv(p, j, under, ab), kv(q, j, under, ab)
    return tuple((y - x) / (q['t'] - p['t']) for x, y in zip(a, b))

def sample(keys, under, t, scale=1.0, additive=False):
    n = len(keys)
    if t >= keys[-1]['t'] or t < 0: return under
    i = 0
    while i < n - 2 and t >= keys[i + 1]['t']: i += 1
    a, b = keys[i], keys[i + 1]
    h = b['t'] - a['t']; u = min(1, max(0, (t - a['t']) / h)); u2, u3 = u * u, u * u * u
    h00, h10, h01, h11 = 2*u3 - 3*u2 + 1, u3 - 2*u2 + u, -2*u3 + 3*u2, u3 - u2
    out = dict(under)
    joints = set()
    for k in keys: joints |= set((k['pose'] or {}).keys())
    for j in joints:
        ab = j in ABSOLUTE and not additive
        va, vb = kv(a, j, under, ab), kv(b, j, under, ab)
        ta, tb = tan(keys, i, j, under, ab), tan(keys, i + 1, j, under, ab)
        v = tuple(va[c]*h00 + ta[c]*h10*h + vb[c]*h01 + tb[c]*h11*h for c in range(3))
        out[j] = v if ab else add(under.get(j, Z), v, scale)
    return out

def pose_at(action, t, held=True):
    p = dict(HOLD) if held else {}
    if action: p = sample(ANIMS[action], p, t)
    return p
