# Set 6: polished everyday items that replace the rough set 1 and 2 meshes.
#   item_rock (the rock tool), item_stone, item_stick, item_leaves, item_leather,
#   item_raw_meat, item_cooked_meat
# New names, so the old meshes stay in the place untouched; ItemModels ITEM_MESHES points
# at these and falls back to the old block models if they are not imported.
# Each item is centred on the origin (Meshes.build centres them).
# Run: python3 set6.py   (writes /tmp/models/out6/*.obj)
#      SRC=/tmp/models/out6 DEST=/tmp/models/items6.obj python3 combine5.py
#      PREVIEW=1 python3 set6.py   (also renders /tmp/models/items6.png)
import os, math, random
HERE = os.path.dirname(os.path.abspath(__file__))
os.environ['OUT'] = '/tmp/models/out6/'
_src = open(os.path.join(HERE, 'set3.py')).read().split('# ---------------------------------------------------------------- build everything')[0]
_prev = os.environ.pop('PREVIEW', None)
exec(_src)
PREVIEW = _prev
R = math.radians

def palette(name, cols):
    global MAT
    MAT = {k: mat(f'{name}_{k}', v) for k, v in cols.items()}
    MAT['Bounds'] = mat('Bounds', (255, 0, 255))

def pebble(role, r, loc=(0, 0, 0), squash=(1, 1, 1), rot=(0, 0, 0), noise=0.12, seed=0, sub=1, flat=None):
    """A rounded stone: an icosphere with seeded noise; flat cuts the underside at that z."""
    rng = random.Random(seed)
    bm = bmesh.new(); bmesh.ops.create_icosphere(bm, subdivisions=sub, radius=r)
    for v in bm.verts:
        v.co *= 1 + rng.uniform(-noise, noise)
        if flat is not None and v.co.z < flat * r:
            v.co.z = flat * r + (v.co.z - flat * r) * 0.15
    xform(bm, loc, rot, squash)
    return make(bm, role)

def leaf(role, length, width, loc, yaw, tilt=0.0, bend=0.12, rib=None):
    """A flat pointed leaf along +X with a slight upward curl and an optional midrib."""
    bm = bmesh.new(); n = 7; top = []; bot = []
    for i in range(n + 1):
        t = i / n
        w = width * math.sin(math.pi * min(1, t * 1.08)) * (1 - 0.25 * t)
        z = bend * (t * t)
        top.append(bm.verts.new((t * length, w / 2, z)))
        bot.append(bm.verts.new((t * length, -w / 2, z)))
    for i in range(n):
        bm.faces.new((top[i], top[i + 1], bot[i + 1], bot[i]))
    bmesh.ops.solidify(bm, geom=bm.faces[:], thickness=0.03)
    xform(bm, loc, (tilt, 0, yaw))
    make(bm, role)
    if rib:
        rot = Euler((tilt, 0, yaw)).to_matrix()
        pts = [(V(loc) + rot @ V((t * length * 0.92, 0, bend * t * t + 0.02)), 0.022 * (1 - 0.7 * t)) for t in (0, 0.33, 0.66, 1)]
        tube(rib, pts, sides=4)

# ---------------------------------------------------------------- items

def item_rock():
    # A knapped hand-axe: a teardrop flint, thick at the heel and drawn to a working edge.
    palette('rock', {'Stone': (132, 132, 138)})
    rng = random.Random(31)
    bm = bmesh.new(); bmesh.ops.create_icosphere(bm, subdivisions=1, radius=0.5)
    for v in bm.verts:
        v.co *= 1 + rng.uniform(-0.1, 0.1)
        t = max(0.0, v.co.x) / 0.5           # 0 at the heel, 1 at the tip
        v.co.x *= 1.0 + 0.5 * t
        v.co.y *= 0.8 * (1 - 0.45 * t)
        v.co.z *= 0.62 * (1 - 0.55 * t)
    make(bm, 'Stone')

def item_stone():
    # Two river stones, a big flat one and a rounder small one leaning on it.
    palette('stone', {'Stone': (136, 136, 142), 'Pebble': (112, 112, 120), 'Moss': (96, 140, 70)})
    pebble('Stone', 0.5, (-0.08, 0, -0.06), squash=(1.15, 0.85, 0.5), noise=0.08, seed=41, sub=2, flat=-0.35)
    pebble('Pebble', 0.27, (0.34, 0.06, 0.12), squash=(1, 0.9, 0.8), noise=0.08, seed=42, sub=2)
    pebble('Moss', 0.16, (-0.3, -0.12, 0.16), squash=(1.6, 1.2, 0.3), noise=0.2, seed=43, sub=1)

def item_stick():
    # A bent branch with a knot, a forked twig and two small leaves.
    palette('stick', {'Stick': (128, 90, 56), 'Grain': (204, 170, 118), 'Leaf': (92, 156, 66)})
    tube('Stick', [((-1.05, 0, -0.04), 0.085), ((-0.5, 0.02, 0.03), 0.08), ((0, -0.03, 0.04), 0.075),
                   ((0.5, 0.02, 0), 0.068), ((1.02, 0, 0.05), 0.06)], sides=7, jitter=0.06, seed=51)
    tube('Stick', [((0.25, 0, 0.04), 0.045), ((0.55, 0.12, 0.22), 0.032), ((0.78, 0.2, 0.3), 0)], sides=5)
    pebble('Stick', 0.1, (-0.35, -0.06, 0.06), squash=(1.2, 0.8, 0.8), noise=0.1, seed=52, sub=1)
    gem('Grain', 0.083, (-1.07, 0, -0.04), squash=(0.25, 1, 1))
    gem('Grain', 0.058, (1.04, 0, 0.05), squash=(0.25, 1, 1))
    leaf('Leaf', 0.34, 0.16, (0.74, 0.18, 0.28), R(40), tilt=R(-10))
    leaf('Leaf', 0.28, 0.13, (0.7, 0.16, 0.27), R(110), tilt=R(15))

def item_leaves():
    # A small bundle of three broad leaves with midribs.
    palette('leaves', {'Leaves': (82, 150, 64), 'Light': (110, 176, 80), 'Rib': (58, 108, 46)})
    leaf('Leaves', 1.3, 0.62, (-0.62, -0.08, -0.05), R(8), bend=0.14, rib='Rib')
    leaf('Light', 1.15, 0.56, (-0.5, 0.1, 0.0), R(-22), tilt=R(6), bend=0.18, rib='Rib')
    leaf('Leaves', 1.0, 0.5, (-0.45, 0.0, 0.05), R(34), tilt=R(-6), bend=0.2, rib='Rib')

def item_leather():
    # A rolled hide tied with cord, with a loose flap of the hide's suede side.
    palette('leather', {'Hide': (140, 88, 52), 'Suede': (182, 132, 88), 'Tie': (86, 60, 38)})
    lathe('Hide', [(-0.95, 0.34, 0.3), (-0.6, 0.38, 0.34), (0.0, 0.4, 0.36), (0.6, 0.38, 0.34), (0.95, 0.34, 0.3)],
          nu=10, thick=0, rot=(0, R(90), 0), jitter=0.04, seed=61, cap_top=True)
    for x in (-0.95, 0.95):
        lathe('Suede', [(-0.02, 0.33, 0.29), (0.02, 0.2, 0.18), (0.03, 0.08, 0.07)], nu=10, thick=0,
              loc=(x, 0, 0), rot=(0, R(90 if x > 0 else -90), 0), cap_top=True)
    for x in (-0.5, 0.5):
        lathe('Tie', [(-0.05, 0.41, 0.37), (0.05, 0.41, 0.37)], nu=10, thick=0.03, loc=(x, 0, 0), rot=(0, R(90), 0))
    prism('Suede', [(-0.36, -0.3), (0.3, -0.34), (0.62, -0.5), (0.1, -0.6), (-0.4, -0.52)], 0.04,
          loc=(0, 0, 0), jitter=0.03, seed=62)
    # lay the flap along X under the roll's front
    o = CUR[-1]; o.rotation_euler = (0, 0, R(90)); o.location = (0.1, -0.02, 0.06)

def drumstick(flesh, extra):
    tube('Bone', [((0.55, 0, 0.02), 0.075), ((1.0, 0, 0.03), 0.07)], sides=7)
    for y in (-0.08, 0.08):
        pebble('Bone', 0.1, (1.04, y, 0.03), noise=0.05, seed=71, sub=1)
    lathe(flesh, [(-0.95, 0.06, 0.05), (-0.75, 0.3, 0.26), (-0.35, 0.42, 0.38), (0.05, 0.38, 0.34),
                  (0.4, 0.22, 0.2), (0.62, 0.1, 0.09)], nu=12, thick=0, rot=(0, R(90), 0), jitter=0.05, seed=72)
    extra()

def item_raw_meat():
    palette('raw', {'Flesh': (204, 86, 86), 'Fat': (240, 204, 196), 'Bone': (236, 228, 208)})
    def fat():
        for k, x in enumerate((-0.5, -0.1)):
            lathe('Fat', [(-0.03, 0.43 - 0.03 * k, 0.39 - 0.03 * k), (0.03, 0.43 - 0.03 * k, 0.39 - 0.03 * k)],
                  nu=12, thick=0.02, loc=(x, 0, 0), rot=(0, R(90), 0), az=(200, 340))
    drumstick('Flesh', fat)

def item_cooked_meat():
    palette('cooked', {'Flesh': (156, 84, 44), 'Crust': (104, 52, 28), 'Bone': (236, 228, 208)})
    def marks():
        for x, r in ((-0.55, 0.415), (-0.25, 0.405), (0.05, 0.375)):
            lathe('Crust', [(-0.035, r, r * 0.9), (0.035, r, r * 0.9)], nu=12, thick=0.015,
                  loc=(x, 0, 0), rot=(0, R(90), 0), az=(110, 250))
    drumstick('Flesh', marks)

# ---------------------------------------------------------------- build

for name, fn in (('item_rock', item_rock), ('item_stone', item_stone), ('item_stick', item_stick),
                 ('item_leaves', item_leaves), ('item_leather', item_leather),
                 ('item_raw_meat', item_raw_meat), ('item_cooked_meat', item_cooked_meat)):
    fn(); finish(name, 'item', 'bag')
print('BUILT', sorted(LIB))

if PREVIEW:
    import bpy
    names = sorted(LIB)
    for i, n in enumerate(names):
        for o in LIB[n][1]:
            if o.name.startswith('Bounds'): continue
            c = o.copy(); c.data = o.data; bpy.context.scene.collection.objects.link(c)
            c.location.x += (i % 4) * 3.0; c.location.z -= (i // 4) * 2.4
            c.rotation_euler = (0, 0, R(-25))
    cam = bpy.data.cameras.new('c'); cam.type = 'ORTHO'; cam.ortho_scale = 12.5
    co = bpy.data.objects.new('c', cam); bpy.context.scene.collection.objects.link(co)
    co.location = (4.5, -16, 9); co.rotation_euler = (R(58), 0, 0)
    bpy.context.scene.camera = co
    w = bpy.data.worlds.new('w'); w.color = (0.26, 0.29, 0.34); bpy.context.scene.world = w
    for rot, e in (((0.7, 0.2, 0.4), 3.0), ((1.2, -0.5, -2.0), 1.2)):
        l = bpy.data.lights.new('s', 'SUN'); l.energy = e
        lo = bpy.data.objects.new('s', l); bpy.context.scene.collection.objects.link(lo); lo.rotation_euler = rot
    s = bpy.context.scene; s.render.engine = 'CYCLES'; s.cycles.samples = 24
    s.render.resolution_x = 1400; s.render.resolution_y = 800
    s.render.filepath = '/tmp/models/items6.png'; bpy.ops.render.render(write_still=True)
