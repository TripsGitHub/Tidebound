# Set 7: smooth, glossy food and crops (and the torch), replacing the block models in
# ItemModels. Rounded, smooth-shaded meshes with UVs, so the game's Marble and gloss
# looks show on them (Meshes.lua reads the material name's ending):
#   ...Marble -> Marble material (soft veins, like a polished fruit skin)
#   ...Gloss  -> SmoothPlastic with a little Reflectance (a wet shine)
#   ...Goo    -> clear glass (slimes)       ...Glow -> Neon
# Names are item_<id>, centred on the origin. Sizes are in studs.
# Run: python3 set7.py   (writes /tmp/models/out7/*.obj)
#      SRC=/tmp/models/out7 DEST=/tmp/models/items7.obj python3 combine5.py
#      PREVIEW=1 python3 set7.py   (also renders /tmp/models/items7.png)
import os, math, random
HERE = os.path.dirname(os.path.abspath(__file__))
os.environ['OUT'] = '/tmp/models/out7/'
_src = open(os.path.join(HERE, 'set3.py')).read().split('# ---------------------------------------------------------------- build everything')[0]
_prev = os.environ.pop('PREVIEW', None)
exec(_src)
PREVIEW = _prev
R = math.radians

def palette(name, cols):
    global MAT
    MAT = {k: mat(f'{name}_{k}', v) for k, v in cols.items()}
    MAT['Bounds'] = mat('Bounds', (255, 0, 255))

# Smooth shading and UVs on everything this set makes (set 3's make is flat shaded).
_make3 = make
FLAT = set()
def make(bm, role):
    if _skip[0]:
        bm.free(); return None
    # Cylindrical UVs in studs: the material texture keeps one scale on every item.
    uv = bm.loops.layers.uv.verify()
    for f in bm.faces:
        for l in f.loops:
            x, y, z = l.vert.co
            l[uv].uv = (math.atan2(y, x) * 0.35 + x * 0.2, z * 0.6 + y * 0.2)
    ob = _make3(bm, role)
    if ob is not None and role not in FLAT:
        for p in ob.data.polygons:
            p.use_smooth = True
    return ob

def sphere(role, r, loc=(0, 0, 0), squash=(1, 1, 1), rot=(0, 0, 0), seg=20, rings=14, deform=None, keep=None):
    """A smooth UV sphere. deform(v) moves each vertex (before squash); keep(face centre)
    picks which faces stay, for splitting one surface into two coloured parts."""
    bm = bmesh.new(); bmesh.ops.create_uvsphere(bm, u_segments=seg, v_segments=rings, radius=r)
    if deform:
        for v in bm.verts:
            v.co = V(deform(V(v.co)))
    if keep:
        gone = [f for f in bm.faces if not keep(f.calc_center_median())]
        bmesh.ops.delete(bm, geom=gone, context='FACES')
    xform(bm, loc, rot, squash)
    return make(bm, role)

def noise3(seed, amp, freq=3.0):
    """Low, smooth lumps: a few sine waves, seeded."""
    rng = random.Random(seed)
    waves = [(V((rng.uniform(-1, 1), rng.uniform(-1, 1), rng.uniform(-1, 1))).normalized() * freq, rng.uniform(0, 6.3)) for _ in range(4)]
    def f(v):
        d = sum(math.sin(v.dot(w) + p) for w, p in waves) / 4
        return v * (1 + amp * d)
    return f

def leaf(role, length, width, loc, yaw, tilt=0.0, bend=0.15):
    """A soft pointed leaf along +X that curls up at the tip."""
    bm = bmesh.new(); n = 8; top = []; bot = []; mid = []
    for i in range(n + 1):
        t = i / n
        w = width * math.sin(math.pi * min(1, t * 1.05)) * (1 - 0.2 * t)
        z = bend * t * t
        top.append(bm.verts.new((t * length, w / 2, z - 0.02)))
        mid.append(bm.verts.new((t * length, 0, z + 0.015)))
        bot.append(bm.verts.new((t * length, -w / 2, z - 0.02)))
    for i in range(n):
        bm.faces.new((top[i], top[i + 1], mid[i + 1], mid[i]))
        bm.faces.new((mid[i], mid[i + 1], bot[i + 1], bot[i]))
    bmesh.ops.solidify(bm, geom=bm.faces[:], thickness=0.025)
    xform(bm, loc, (tilt, 0, yaw))
    return make(bm, role)

def stalk(role, a, b, r0, r1, sides=8):
    return tube(role, [(a, r0), ((V(a) + V(b)) / 2, (r0 + r1) / 2), (b, r1)], sides=sides)

def ring_pts(n, r, z, phase=0.0):
    return [(math.cos(phase + 2 * math.pi * k / n) * r, math.sin(phase + 2 * math.pi * k / n) * r, z) for k in range(n)]

# ---------------------------------------------------------------- fruit

def item_berries():
    # Three plump redberries on one stem, each with a five-point calyx.
    palette('berries', {'BerryMarble': (206, 34, 52), 'BerryDarkMarble': (168, 22, 46), 'Calyx': (78, 150, 58), 'Stem': (96, 70, 44)})
    spots = [((0.0, 0.0, -0.08), 0.33, 'BerryMarble', 1), ((0.4, 0.18, -0.02), 0.29, 'BerryDarkMarble', 2), ((-0.32, 0.24, 0.0), 0.27, 'BerryMarble', 3)]
    for loc, r, role, s in spots:
        sphere(role, r, loc, squash=(1, 1, 1.08), deform=noise3(s, 0.05, 6))
        for k in range(5):
            a = 2 * math.pi * k / 5 + s
            leaf('Calyx', r * 0.55, r * 0.3, (loc[0], loc[1], loc[2] + r * 1.0), a, tilt=R(-25), bend=-0.02)
        stalk('Stem', (loc[0], loc[1], loc[2] + r * 1.02), (0.03, 0.12, 0.42), 0.03, 0.022, sides=6)
    leaf('Calyx', 0.5, 0.28, (0.03, 0.12, 0.4), R(30), tilt=R(10), bend=0.12)

def item_coconut():
    # An egg-round husked coconut with three soft ridges and three dark eyes at the top.
    palette('coconut', {'HuskMarble': (104, 70, 46), 'Eye': (44, 28, 20)})
    def husk(v):
        a = math.atan2(v.y, v.x)
        k = 1 + 0.045 * math.cos(3 * a) * (1 - abs(v.z) / 0.55)
        return noise3(7, 0.04, 5)(V((v.x * k, v.y * k, v.z)))
    sphere('HuskMarble', 0.55, (0, 0, 0), squash=(1, 1, 1.08), deform=husk, seg=24, rings=16)
    for x, y, z in ring_pts(3, 0.13, 0.555, 0.5):
        sphere('Eye', 0.075, (x, y, z), squash=(1, 1, 0.45), seg=10, rings=6)

def item_banana():
    # A curved, five-sided banana: soft edges, a brown stalk and a dark tip.
    palette('banana', {'PeelGloss': (250, 212, 56), 'Stalk': (120, 98, 46), 'Tip': (64, 46, 30)})
    pts = []
    n = 12
    for i in range(n + 1):
        t = i / n
        a = (t - 0.5) * 1.6
        r = 0.08 + 0.2 * math.sin(math.pi * min(1, t * 1.0)) ** 0.7
        pts.append(((math.sin(a) * 1.05, 0, -math.cos(a) * 1.05 + 0.95), r))
    pts[0] = (pts[0][0], 0.07); pts[-1] = (pts[-1][0], 0.06)
    tube('PeelGloss', pts, sides=5, roll=R(18))
    p_end = V(pts[-1][0]); p0 = V(pts[0][0])
    stalk('Stalk', p_end, p_end + V((0.12, 0, 0.18)), 0.065, 0.055, sides=6)
    sphere('Tip', 0.07, tuple(p0), seg=8, rings=6)

def item_mango():
    # A plump kidney-shaped mango: gold at the bottom, a red blush round the shoulder.
    palette('mango', {'SkinMarble': (246, 172, 46), 'BlushMarble': (232, 82, 56), 'Stem': (90, 66, 40), 'Leaf': (70, 146, 64)})
    def kidney(v):
        v = V((v.x + 0.08 * (v.z / 0.5) ** 2 - 0.04, v.y, v.z))
        return noise3(11, 0.03, 4)(v)
    sphere('SkinMarble', 0.5, (0, 0, 0), squash=(0.9, 0.82, 1.18), deform=kidney, keep=lambda c: c.z < 0.08)
    sphere('BlushMarble', 0.5, (0, 0, 0), squash=(0.9, 0.82, 1.18), deform=kidney, keep=lambda c: c.z >= 0.08)
    stalk('Stem', (0.02, 0, 0.56), (0.05, 0, 0.7), 0.035, 0.03, sides=6)
    leaf('Leaf', 0.6, 0.24, (0.05, 0, 0.68), R(10), tilt=R(-20), bend=0.1)

def item_sunfruit():
    # A round, ribbed golden fruit with a star of leaves on top, like a little sun.
    palette('sunfruit', {'RindMarble': (255, 150, 36), 'Crown': (82, 156, 60), 'Stem': (96, 70, 44)})
    def ribs(v):
        a = math.atan2(v.y, v.x)
        k = 1 + 0.06 * math.cos(8 * a) * math.sqrt(max(0, 1 - (v.z / 0.6) ** 2))
        return V((v.x * k, v.y * k, v.z))
    sphere('RindMarble', 0.6, (0, 0, 0), squash=(1, 1, 0.9), deform=ribs, seg=32, rings=16)
    for k in range(6):
        leaf('Crown', 0.32, 0.16, (0, 0, 0.5), 2 * math.pi * k / 6, tilt=R(-15), bend=0.05)
    stalk('Stem', (0, 0, 0.5), (0.02, 0, 0.66), 0.04, 0.03, sides=6)

def item_watermelon():
    # A long round watermelon: dark wavy stripes on light green, and a curled stalk.
    palette('watermelon', {'RindMarble': (110, 178, 78), 'StripeMarble': (34, 96, 40), 'Stalk': (110, 90, 50)})
    def stripe(c):
        a = math.atan2(c.z, c.y)
        return math.sin(9 * a) > 0.25
    shape = dict(squash=(1.3, 1, 1), rot=(0, 0, 0), seg=54, rings=24)
    def along_x(v):
        return V((v.z, v.x, v.y))
    sphere('RindMarble', 0.6, deform=along_x, keep=lambda c: not stripe(c), **shape)
    sphere('StripeMarble', 0.6, deform=along_x, keep=stripe, **shape)
    tube('Stalk', [((0.76, 0, 0.02), 0.04), ((0.86, 0, 0.08), 0.035), ((0.9, 0.04, 0.16), 0.03)], sides=6)

def item_carrot():
    # A tapering carrot with soft growth rings and a full leafy top.
    palette('carrot', {'RootGloss': (242, 128, 36), 'Top': (88, 172, 60), 'TopDark': (64, 140, 48)})
    prof = []
    for k in range(9):
        t = k / 8
        r = 0.27 * (1 - t) ** 0.8 + 0.012
        r *= 1 - 0.04 * (k % 2)
        prof.append((0.55 - t * 1.4, r, r))
    prof.append((-0.88, 0.0, 0.0))
    lathe('RootGloss', list(reversed(prof)) + [], nu=16, thick=0, cap_top=True)
    for k in range(5):
        a = 2 * math.pi * k / 5
        role = 'Top' if k % 2 == 0 else 'TopDark'
        d = V((math.cos(a) * 0.25, math.sin(a) * 0.25, 1)).normalized()
        base = V((0, 0, 0.53))
        tube(role, [(base, 0.03), (base + d * 0.25, 0.025), (base + d * 0.5 + V((math.cos(a) * 0.08, math.sin(a) * 0.08, 0)), 0.0)], sides=5)
        leaf(role, 0.32, 0.2, tuple(base + d * 0.32), a, tilt=R(-50), bend=0.08)

def potato_body(role, seed):
    sphere(role, 0.45, (0, 0, 0), squash=(1.35, 1, 0.82), deform=noise3(seed, 0.08, 4.5), seg=20, rings=12)

def item_potato():
    palette('potato', {'SkinMarble': (192, 150, 96), 'Eye': (124, 90, 56)})
    potato_body('SkinMarble', 21)
    for k, (x, y, z) in enumerate([(0.32, 0.2, 0.18), (-0.25, -0.28, 0.12), (-0.05, 0.3, -0.12), (0.45, -0.12, -0.05)]):
        sphere('Eye', 0.045, (x, y, z), squash=(1, 1, 0.5), seg=8, rings=5)

def item_baked_potato():
    palette('baked_potato', {'SkinMarble': (150, 96, 52), 'Flesh': (250, 230, 168), 'ButterGloss': (255, 226, 110)})
    potato_body('SkinMarble', 22)
    sphere('Flesh', 0.32, (0, 0, 0.26), squash=(1.5, 0.55, 0.35), seg=16, rings=8)
    sphere('ButterGloss', 0.12, (0.02, 0, 0.38), squash=(1.2, 1, 0.5), seg=10, rings=6)

# ---------------------------------------------------------------- mushrooms, fish, dishes

def mushroom(cap_role, spots_role, stem_role):
    lathe(stem_role, [(-0.45, 0.2, 0.2), (-0.3, 0.17, 0.17), (0.0, 0.15, 0.15), (0.2, 0.17, 0.17)], nu=14, thick=0, cap_top=True)
    sphere(cap_role, 0.55, (0, 0, 0.12), squash=(1, 1, 0.62), keep=lambda c: c.z > -0.12, seg=24, rings=14)
    sphere(stem_role, 0.5, (0, 0, 0.12), squash=(1, 1, 0.15), keep=lambda c: c.z < 0, seg=24, rings=10)
    if spots_role:
        for k, (a, el, s) in enumerate([(0.3, 0.9, 0.09), (2.0, 0.7, 0.07), (3.6, 0.8, 0.08), (5.0, 0.6, 0.06), (1.2, 0.45, 0.06), (4.3, 0.4, 0.07), (0, 1.5, 0.08)]):
            x = math.cos(a) * math.cos(el) * 0.55; y = math.sin(a) * math.cos(el) * 0.55; z = 0.12 + math.sin(el) * 0.55 * 0.62
            sphere(spots_role, s, (x, y, z), squash=(1, 1, 0.35), seg=8, rings=5)

def item_mushroom():
    palette('mushroom', {'CapGloss': (204, 52, 46), 'Spot': (250, 244, 226), 'Stem': (238, 228, 204)})
    mushroom('CapGloss', 'Spot', 'Stem')

def item_roast_mushroom():
    palette('roast_mushroom', {'CapGloss': (132, 70, 38), 'Spot': (196, 150, 96), 'Stem': (214, 180, 132)})
    mushroom('CapGloss', 'Spot', 'Stem')

def fish(body, belly, fin, eye, marks=None):
    # Built along X (head at -X), a deep oval body with a forked tail.
    def body_shape(v):
        x = v.x
        k = 1 - 0.55 * max(0, x / 0.7) ** 1.6
        return V((v.x, v.y * k, v.z * k))
    sphere(body, 0.7, (0, 0, 0.02), squash=(1, 0.32, 0.5), deform=body_shape, keep=lambda c: c.z > -0.06, seg=24, rings=14)
    sphere(belly, 0.7, (0, 0, 0.02), squash=(1, 0.32, 0.5), deform=body_shape, keep=lambda c: c.z <= -0.06, seg=24, rings=14)
    flat_fin(fin, [(0.55, 0.02), (0.9, 0.24), (0.8, 0.02), (0.9, -0.2)], 0.05)
    flat_fin(fin, [(-0.25, 0.2), (-0.02, 0.4), (0.25, 0.18)], 0.04)
    for y in (-0.15, 0.15):
        sphere(eye, 0.06, (-0.5, y * 0.95, 0.1), squash=(1, 0.6, 1), seg=10, rings=6)
    if marks:
        marks()

def flat_fin(role, outline, thick):
    # A flat fin in the XZ plane (outline of (x, z) points), thick along Y.
    bm = bmesh.new(); a = []; b = []
    for x, z in outline:
        a.append(bm.verts.new((x, -thick / 2, z))); b.append(bm.verts.new((x, thick / 2, z)))
    n = len(outline)
    bm.faces.new(a); bm.faces.new(list(reversed(b)))
    for i in range(n):
        bm.faces.new((a[i], a[(i + 1) % n], b[(i + 1) % n], b[i]))
    bmesh.ops.triangulate(bm, faces=bm.faces[:], ngon_method='EAR_CLIP')
    FLAT.add(role)
    return make(bm, role)

def item_raw_fish():
    palette('raw_fish', {'ScaleMarble': (96, 146, 196), 'BellyGloss': (226, 234, 238), 'Fin': (70, 112, 160), 'Eye': (20, 20, 24)})
    fish('ScaleMarble', 'BellyGloss', 'Fin', 'Eye')

def item_cooked_fish():
    palette('cooked_fish', {'CrustMarble': (180, 112, 56), 'BellyGloss': (226, 176, 110), 'Fin': (120, 70, 36), 'Eye': (40, 26, 20), 'Grill': (86, 46, 24)})
    def grill():
        for x in (-0.25, 0.0, 0.25):
            box('Grill', (0.05, 0.25, 0.012), loc=(x, 0.0, 0.33 - abs(x) * 0.3), rot=(R(90), R(20), 0))
    fish('CrustMarble', 'BellyGloss', 'Fin', 'Eye', grill)

def item_fruit_salad():
    # A turned wooden bowl heaped with fruit pieces.
    palette('fruit_salad', {'Bowl': (156, 104, 62), 'BowlRim': (184, 134, 86), 'Banana': (250, 220, 90), 'Mango': (246, 160, 50), 'Berry': (190, 34, 56), 'Melon': (238, 84, 84), 'Leaf': (90, 170, 66)})
    lathe('Bowl', [(-0.3, 0.0, 0.0), (-0.3, 0.32, 0.32), (-0.18, 0.55, 0.55), (0.02, 0.7, 0.7), (0.12, 0.72, 0.72)], nu=24, thick=0.06)
    lathe('BowlRim', [(0.1, 0.72, 0.72), (0.16, 0.74, 0.74)], nu=24, thick=0.06)
    rng = random.Random(5)
    picks = [('Banana', 0.14), ('Mango', 0.15), ('Berry', 0.13), ('Melon', 0.16)]
    for k in range(13):
        role, r = picks[k % 4]
        a = rng.uniform(0, 6.28); d = rng.uniform(0, 0.45)
        z = 0.06 + (0.45 - d) * 0.35 + rng.uniform(0, 0.08)
        sq = (1.2, 1, 0.8) if role in ('Mango', 'Melon') else (1, 1, 0.7 if role == 'Banana' else 1)
        sphere(role, r, (math.cos(a) * d, math.sin(a) * d, z), squash=sq, rot=(0, 0, a), seg=10, rings=7)
    leaf('Leaf', 0.35, 0.18, (0.05, 0.05, 0.3), R(40), tilt=R(-15), bend=0.1)

def item_banana_bread():
    # A domed loaf with a cracked sugar top, one slice cut off to show the crumb.
    palette('banana_bread', {'CrustMarble': (156, 94, 46), 'TopGloss': (112, 62, 30), 'Crumb': (226, 182, 118), 'Banana': (250, 222, 120)})
    box('CrustMarble', (1.3, 0.72, 0.5), loc=(0.08, 0, -0.05), bevel=0.12, segs=3)
    sphere('TopGloss', 0.5, (0.08, 0, 0.18), squash=(1.25, 0.72, 0.42), keep=lambda c: c.z > 0.0, seg=24, rings=12)
    box('Crumb', (0.04, 0.62, 0.44), loc=(-0.58, 0, -0.04), bevel=0.06, segs=2)
    for y, z in ((-0.15, 0.0), (0.16, -0.08), (0.02, -0.18)):
        sphere('Banana', 0.06, (-0.605, y, z), squash=(0.3, 1, 1), seg=10, rings=6)

# ---------------------------------------------------------------- slimes and seeds

def slime(name, goo, core, eye='Eye', shine='Shine'):
    palette(name, {goo: SLIME[name][0], core: SLIME[name][1], eye: (22, 22, 26), shine: (255, 255, 255)})
    def drop(v):
        # flatter bottom, a soft peak on top
        z = v.z
        if z < -0.1:
            z = -0.1 + (z + 0.1) * 0.35
        k = 1 + 0.12 * max(0, -v.z) / 0.5
        return V((v.x * k, v.y * k, z + 0.08 * max(0, v.z / 0.5) ** 3))
    sphere(goo, 0.6, (0, 0, 0), squash=(1, 0.95, 0.85), deform=drop, seg=24, rings=14)
    sphere(core, 0.3, (0, 0.02, -0.02), squash=(1, 1, 0.8), seg=12, rings=8)
    for x in (-0.2, 0.2):
        sphere(eye, 0.09, (x, -0.52, 0.12), squash=(0.9, 0.5, 1.2), seg=10, rings=8)
        sphere(shine, 0.03, (x - 0.03, -0.565, 0.17), squash=(1, 0.5, 1), seg=6, rings=4)

SLIME = {
    'item_green_slime': ((112, 212, 90), (66, 150, 52)),
    'item_blue_slime': ((84, 152, 240), (44, 92, 190)),
    'item_pink_slime': ((250, 134, 200), (210, 80, 160)),
    'item_gold_slime': ((255, 208, 64), (255, 170, 30)),
}

def seeds(name, a, b):
    # A little heap of teardrop seeds in the crop's colours.
    palette(name, {'SeedMarble': a, 'SeedDark': b})
    rng = random.Random(len(name))
    spots = [(0, 0, 0.05)] + [(math.cos(k * 1.26) * 0.3, math.sin(k * 1.26) * 0.3, -0.02) for k in range(5)] + [(math.cos(k * 2.1 + 0.5) * 0.15, math.sin(k * 2.1 + 0.5) * 0.15, 0.14) for k in range(3)]
    for k, (x, y, z) in enumerate(spots):
        def tear(v):
            t = (v.x / 0.2 + 1) / 2
            return V((v.x, v.y * (0.4 + 0.6 * t), v.z * (0.4 + 0.6 * t)))
        sphere('SeedMarble' if k % 3 else 'SeedDark', 0.2, (x, y, z), squash=(1, 0.65, 0.4), rot=(rng.uniform(-0.3, 0.3), rng.uniform(-0.3, 0.3), rng.uniform(0, 6.28)), deform=tear, seg=12, rings=8)

# ---------------------------------------------------------------- torch

def item_torch():
    # A carved torch: a tapering round handle, a cord wrap, a pitch-soaked cloth head
    # in a small iron cup. Grip at the origin (tools point along +Z here, +Y in Roblox).
    palette('torch', {'Handle': (120, 82, 50), 'Wrap': (204, 176, 122), 'Cup': (70, 64, 60), 'Cloth': (92, 62, 40), 'EmberGlow': (255, 150, 50)})
    lathe('Handle', [(-1.0, 0.09, 0.09), (-0.2, 0.11, 0.11), (0.6, 0.13, 0.13), (0.95, 0.14, 0.14)], nu=12, thick=0, cap_top=True, jitter=0.03, seed=3)
    for z in (-0.25, -0.15, -0.05):
        lathe('Wrap', [(z - 0.035, 0.125, 0.125), (z + 0.035, 0.125, 0.125)], nu=12, thick=0.02)
    lathe('Cup', [(0.85, 0.15, 0.15), (0.95, 0.24, 0.24), (1.1, 0.27, 0.27)], nu=14, thick=0.03)
    sphere('Cloth', 0.24, (0, 0, 1.12), squash=(1, 1, 0.9), deform=noise3(9, 0.12, 7), seg=14, rings=10)
    sphere('EmberGlow', 0.18, (0, 0, 1.24), squash=(1, 1, 0.6), deform=noise3(10, 0.2, 9), seg=10, rings=6)

# ---------------------------------------------------------------- build

ITEMS = [
    ('item_berries', item_berries), ('item_coconut', item_coconut), ('item_banana', item_banana),
    ('item_mango', item_mango), ('item_sunfruit', item_sunfruit), ('item_watermelon', item_watermelon),
    ('item_carrot', item_carrot), ('item_potato', item_potato), ('item_baked_potato', item_baked_potato),
    ('item_mushroom', item_mushroom), ('item_roast_mushroom', item_roast_mushroom),
    ('item_raw_fish', item_raw_fish), ('item_cooked_fish', item_cooked_fish),
    ('item_fruit_salad', item_fruit_salad), ('item_banana_bread', item_banana_bread),
    ('item_carrot_seeds', lambda: seeds('item_carrot_seeds', (236, 128, 52), (196, 92, 40))),
    ('item_potato_seeds', lambda: seeds('item_potato_seeds', (150, 118, 86), (110, 86, 62))),
    ('item_watermelon_seeds', lambda: seeds('item_watermelon_seeds', (52, 40, 36), (24, 20, 18))),
    ('item_torch', item_torch),
]
for k in SLIME:
    ITEMS.append((k, (lambda k=k: slime(k, 'BodyGoo', 'CoreGlow' if 'gold' in k else 'Core'))))

ONLY = os.environ.get('ONLY')
for name, fn in ITEMS:
    if ONLY and name not in ONLY.split(','):
        continue
    fn(); finish(name, 'item', 'bag')
print('BUILT', sorted(LIB))

if PREVIEW:
    names = sorted(LIB)
    cols = 6
    for i, n in enumerate(names):
        for o in LIB[n][1]:
            if o.name.startswith('Bounds'): continue
            c = o.copy(); c.data = o.data; bpy.context.scene.collection.objects.link(c)
            c.location.x += (i % cols) * 2.4; c.location.z -= (i // cols) * 2.2
            c.rotation_euler = (0, 0, R(-25))
            m = c.data.materials[0]
            bsdf = m.node_tree.nodes['Principled BSDF']
            gloss = any(m.name.endswith(s) for s in ('Gloss', 'Marble', 'Goo'))
            bsdf.inputs['Roughness'].default_value = 0.25 if gloss else 0.7
            if m.name.endswith('Glow'):
                bsdf.inputs['Emission Color'].default_value = bsdf.inputs[0].default_value
                bsdf.inputs['Emission Strength'].default_value = 3
    cam = bpy.data.cameras.new('c'); cam.type = 'ORTHO'; cam.ortho_scale = 15
    co = bpy.data.objects.new('c', cam); bpy.context.scene.collection.objects.link(co)
    co.location = (6.0, -16, 6); co.rotation_euler = (R(62), 0, 0)
    bpy.context.scene.camera = co
    w = bpy.data.worlds.new('w'); w.color = (0.45, 0.4, 0.3); bpy.context.scene.world = w
    for rot, e in (((0.7, 0.2, 0.4), 3.0), ((1.2, -0.5, -2.0), 1.2)):
        l = bpy.data.lights.new('s', 'SUN'); l.energy = e
        lo = bpy.data.objects.new('s', l); bpy.context.scene.collection.objects.link(lo); lo.rotation_euler = rot
    s = bpy.context.scene; s.render.engine = 'CYCLES'; s.cycles.samples = int(os.environ.get('SAMPLES', '24'))
    s.render.resolution_x = 1500; s.render.resolution_y = 1000
    s.render.filepath = '/tmp/models/items7.png'; bpy.ops.render.render(write_still=True)
