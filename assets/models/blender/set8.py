# Set 8: landmark pieces that replace plain blocks in Landmarks.lua, in the low-poly
# Tidebound style (faceted stone, smooth glossy mushrooms, clear ice):
#   lm_standing_stone  a weathered menhir with a mossy top (Standing Stones, Tide Stones)
#   lm_well_stone      a rounded cobble for the Old Well's ring wall
#   lm_ice_spire       a six-sided ice crystal with two small side crystals (Ice Crown)
#   lm_toadstool       a giant glowing toadstool, stalk and cap (Toadstool Sink)
#   lm_column          a fluted temple column with base and capital (Sunken Temple)
#   lm_column_broken   the same column snapped off, with a jagged top
#   lm_bark            a curved, ridged slab of bark (Hollow Stump wall)
#   lm_pillar          a squared, chipped shrine pillar with a rune slot (Maw Shrine)
# Each piece is centred on the origin; Landmarks.lua fits it to the old block's size.
# Run: python3 set8.py   (writes /tmp/models/out8/*.obj)
#      SRC=/tmp/models/out8 DEST=/tmp/models/landmarks8.obj python3 combine5.py
#      PREVIEW=1 python3 set8.py   (also renders /tmp/models/landmarks8.png)
import os, math, random
HERE = os.path.dirname(os.path.abspath(__file__))
os.environ['OUT'] = '/tmp/models/out8/'
_src = open(os.path.join(HERE, 'set3.py')).read().split('# ---------------------------------------------------------------- build everything')[0]
_prev = os.environ.pop('PREVIEW', None)
exec(_src)
PREVIEW = _prev
R = math.radians

def palette(name, cols):
    global MAT
    MAT = {k: mat(f'{name}_{k}', v) for k, v in cols.items()}
    MAT['Bounds'] = mat('Bounds', (255, 0, 255))

_make3 = make
SMOOTH = set()
def make(bm, role):
    if _skip[0]:
        bm.free(); return None
    uv = bm.loops.layers.uv.verify()
    for f in bm.faces:
        for l in f.loops:
            x, y, z = l.vert.co
            l[uv].uv = ((x + y) * 0.12, z * 0.12)
    ob = _make3(bm, role)
    if ob is not None and role in SMOOTH:
        for p in ob.data.polygons:
            p.use_smooth = True
    return ob

def lumpy(bm, seed, amp, freq):
    rng = random.Random(seed)
    waves = [(V((rng.uniform(-1, 1), rng.uniform(-1, 1), rng.uniform(-1, 1))).normalized() * freq, rng.uniform(0, 6.3)) for _ in range(5)]
    for v in bm.verts:
        d = sum(math.sin(v.co.dot(w) + p) for w, p in waves) / 5
        v.co = v.co * (1 + amp * d)

def slab(role, w, d, h, seed, taper=0.75, bevel=0.35, noise=0.06, lean=0.0, loc=(0, 0, 0)):
    """A tapering, chipped stone block (h tall, centred), bevelled and lumpy."""
    bm = bmesh.new(); bmesh.ops.create_cube(bm, size=1)
    for v in bm.verts:
        t = v.co.z + 0.5
        k = 1 + (taper - 1) * t
        v.co = V((v.co.x * w * k + lean * t * h, v.co.y * d * k, v.co.z * h))
    bmesh.ops.bevel(bm, geom=bm.edges[:], offset=bevel, segments=2, affect='EDGES', profile=0.6)
    bmesh.ops.subdivide_edges(bm, edges=bm.edges[:], cuts=1, use_grid_fill=True)
    lumpy(bm, seed, noise, 0.9)
    xform(bm, loc)
    return make(bm, role)

# ---------------------------------------------------------------- pieces

def lm_standing_stone():
    palette('standing', {'Stone': (140, 136, 128), 'Moss': (96, 132, 66)})
    slab('Stone', 3.2, 2.2, 10.0, 3, taper=0.72, bevel=0.5, noise=0.08, lean=0.04)
    bm = bmesh.new(); bmesh.ops.create_icosphere(bm, subdivisions=2, radius=1)
    for v in bm.verts:
        if v.co.z < -0.1: v.co.z = -0.1 + (v.co.z + 0.1) * 0.2
    lumpy(bm, 5, 0.15, 3)
    xform(bm, (0.35, 0, 4.75), (0, 0, 0), (1.3, 0.95, 0.5))
    make(bm, 'Moss')

def lm_well_stone():
    palette('wellstone', {'Stone': (154, 150, 140)})
    slab('Stone', 5.0, 3.0, 4.5, 7, taper=0.9, bevel=0.6, noise=0.05)

def lm_ice_spire():
    palette('ice', {'IceGem': (176, 224, 246), 'IceCoreGem': (220, 244, 255)})
    def crystal(role, r, h, loc, tilt, yaw, seed):
        rng = random.Random(seed)
        pts = []
        bm = bmesh.new(); rows = []
        for z, k in ((0, 1.0), (h * 0.78, 0.92)):
            rows.append([bm.verts.new((math.cos(a) * r * k * (1 + rng.uniform(-0.05, 0.05)), math.sin(a) * r * k, z)) for a in [i * math.pi / 3 for i in range(6)]])
        tip = bm.verts.new((r * 0.1, 0, h))
        for i in range(6):
            bm.faces.new((rows[0][i], rows[0][(i + 1) % 6], rows[1][(i + 1) % 6], rows[1][i]))
            bm.faces.new((rows[1][i], rows[1][(i + 1) % 6], tip))
        bm.faces.new(list(reversed(rows[0])))
        xform(bm, loc, (tilt, 0, yaw))
        return make(bm, role)
    crystal('IceGem', 1.9, 20, (0, 0, -10), 0, 0, 1)
    crystal('IceCoreGem', 0.9, 9, (1.4, 0.4, -10), R(-24), R(20), 2)
    crystal('IceGem', 0.8, 7, (-1.3, -0.5, -10), R(22), R(-30), 3)

def lm_toadstool():
    SMOOTH.update({'Stalk', 'CapGlow', 'Spot', 'Gills'})
    palette('toadstool', {'Stalk': (230, 218, 190), 'CapGlow': (124, 214, 92), 'Spot': (250, 250, 236), 'Gills': (200, 186, 156)})
    # A gently curving stalk with a skirt, 14 tall, the cap 12 across. Centred.
    pts = []
    for k in range(7):
        t = k / 6
        pts.append(((math.sin(t * 2.4) * 0.8, 0, -9 + t * 13.5), 1.45 - 0.35 * t + (0.4 if k == 0 else 0)))
    tube('Stalk', pts, sides=14)
    lathe('Stalk', [(-1.0, 1.25, 1.25), (-0.6, 1.6, 1.6), (-0.4, 1.2, 1.2)], nu=14, thick=0.12, loc=(math.sin(2.0) * 0.8, 0, 1))
    top = V((math.sin(2.4) * 0.8, 0, 4.5))
    lathe('CapGlow', dome(6.0, 6.0, 0.0, 4.2, nv=7, power=0.7), nu=28, thick=0, cap_top=True, loc=tuple(top))
    lathe('Gills', [(0.0, 6.0, 6.0), (-0.25, 4.0, 4.0), (-0.1, 1.2, 1.2)], nu=28, thick=0, loc=tuple(top))
    rng = random.Random(4)
    for k in range(9):
        a = rng.uniform(0, 6.28); el = rng.uniform(0.25, 1.2)
        x = math.cos(a) * math.cos(el) * 6.0 * 0.98; y = math.sin(a) * math.cos(el) * 6.0 * 0.98
        z = math.sin(el) ** 0.75 * 4.2
        bm = bmesh.new(); bmesh.ops.create_uvsphere(bm, u_segments=10, v_segments=6, radius=0.6 + rng.uniform(0, 0.4))
        xform(bm, (top.x + x, top.y + y, top.z + z), (0, -el + math.pi / 2, a), (1, 1, 0.3))
        make(bm, 'Spot')

def column(broken):
    palette('column', {'Stone': (182, 174, 156), 'Trim': (160, 152, 134)})
    h = 22
    lathe('Trim', [(-h / 2, 2.6, 2.6), (-h / 2 + 1.0, 2.6, 2.6), (-h / 2 + 1.0, 2.25, 2.25), (-h / 2 + 1.5, 2.1, 2.1)], nu=16, thick=0, cap_top=True)
    # A fluted shaft: 16 sides with every other vertex pushed in.
    top = h / 2 - 1.5 if not broken else h * 0.1
    bm = bmesh.new(); rows = []
    for z in (-h / 2 + 1.4, top):
        rows.append([bm.verts.new((math.cos(i * math.pi / 12) * (2.0 if i % 2 == 0 else 1.78), math.sin(i * math.pi / 12) * (2.0 if i % 2 == 0 else 1.78), z)) for i in range(24)])
    for i in range(24):
        bm.faces.new((rows[0][i], rows[0][(i + 1) % 24], rows[1][(i + 1) % 24], rows[1][i]))
    bm.faces.new(list(reversed(rows[0])))
    if broken:
        rng = random.Random(9)
        c = bm.verts.new((0.3, 0.2, top + 1.2))
        for i in range(24):
            rows[1][i].co.z += rng.uniform(-0.6, 1.8) * (0.5 + 0.5 * math.cos(i * math.pi / 12))
            bm.faces.new((rows[1][i], rows[1][(i + 1) % 24], c))
    else:
        bm.faces.new(rows[1])
    make(bm, 'Stone')
    if not broken:
        lathe('Trim', [(h / 2 - 1.6, 2.05, 2.05), (h / 2 - 1.0, 2.5, 2.5), (h / 2 - 1.0, 2.8, 2.8), (h / 2, 2.8, 2.8)], nu=4, thick=0, cap_top=True, offset=45, n=8)

def lm_column():
    column(False)

def lm_column_broken():
    column(True)

def lm_bark():
    palette('bark', {'Bark': (96, 64, 42), 'BarkDark': (72, 48, 32)})
    # A curved slab (part of a 13-stud ring round +Y, which is the side facing the ring's
    # centre in Roblox), 6 wide, 20 tall, with vertical ridges.
    bm = bmesh.new(); cols = 9; rows_n = 6; grid = []
    rng = random.Random(12)
    for r in range(rows_n + 1):
        z = -10 + 20 * r / rows_n
        row = []
        for c in range(cols + 1):
            a = (c / cols - 0.5) * 0.5
            rad = 13 + (0.35 if c % 2 == 0 else -0.1) + rng.uniform(-0.1, 0.1)
            row.append(bm.verts.new((math.sin(a) * rad, 13 - math.cos(a) * rad, z)))
        grid.append(row)
    for r in range(rows_n):
        for c in range(cols):
            bm.faces.new((grid[r][c], grid[r][c + 1], grid[r + 1][c + 1], grid[r + 1][c]))
    bmesh.ops.solidify(bm, geom=bm.faces[:], thickness=2.6)
    # Ragged broken top.
    for v in bm.verts:
        if v.co.z > 9.9:
            v.co.z += math.sin(v.co.x * 1.7) * 1.4 + rng.uniform(-0.6, 0.6)
    make(bm, 'Bark')

def lm_pillar():
    palette('pillar', {'Stone': (90, 86, 90), 'Foot': (46, 42, 46)})
    slab('Stone', 4.0, 4.0, 14.0, 21, taper=0.88, bevel=0.3, noise=0.05, loc=(0, 0, 0.8))
    slab('Foot', 5.6, 5.6, 2.2, 22, taper=0.85, bevel=0.3, noise=0.05, loc=(0, 0, -6.4))

# ---------------------------------------------------------------- build

ITEMS = [('lm_standing_stone', lm_standing_stone), ('lm_well_stone', lm_well_stone), ('lm_ice_spire', lm_ice_spire),
         ('lm_toadstool', lm_toadstool), ('lm_column', lm_column), ('lm_column_broken', lm_column_broken),
         ('lm_bark', lm_bark), ('lm_pillar', lm_pillar)]
ONLY = os.environ.get('ONLY')
for name, fn in ITEMS:
    if ONLY and name not in ONLY.split(','):
        continue
    fn(); finish(name, 'lm', 'bag')
print('BUILT', sorted(LIB))

if PREVIEW:
    names = sorted(LIB)
    for i, n in enumerate(names):
        for o in LIB[n][1]:
            if o.name.startswith('Bounds'): continue
            c = o.copy(); c.data = o.data; bpy.context.scene.collection.objects.link(c)
            c.location.x += i * 16
            m = c.data.materials[0]
            bsdf = m.node_tree.nodes['Principled BSDF']
            if m.name.endswith('Gem'):
                bsdf.inputs['Roughness'].default_value = 0.1
                bsdf.inputs['Transmission Weight'].default_value = 0.7
            if m.name.endswith('Glow'):
                bsdf.inputs['Emission Color'].default_value = bsdf.inputs[0].default_value
                bsdf.inputs['Emission Strength'].default_value = 1.5
    cam = bpy.data.cameras.new('c'); cam.type = 'ORTHO'; cam.ortho_scale = 132
    co = bpy.data.objects.new('c', cam); bpy.context.scene.collection.objects.link(co)
    co.location = (56, -120, 30); co.rotation_euler = (R(78), 0, 0)
    bpy.context.scene.camera = co
    w = bpy.data.worlds.new('w'); w.color = (0.45, 0.5, 0.55); bpy.context.scene.world = w
    for rot, e in (((0.7, 0.2, 0.4), 3.0), ((1.2, -0.5, -2.0), 1.2)):
        l = bpy.data.lights.new('s', 'SUN'); l.energy = e
        lo = bpy.data.objects.new('s', l); bpy.context.scene.collection.objects.link(lo); lo.rotation_euler = rot
    s = bpy.context.scene; s.render.engine = 'CYCLES'; s.cycles.samples = int(os.environ.get('SAMPLES', '24'))
    s.render.resolution_x = 1600; s.render.resolution_y = 600
    s.render.filepath = '/tmp/models/landmarks8.png'; bpy.ops.render.render(write_still=True)
