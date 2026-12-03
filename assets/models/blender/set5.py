# Set 5: relics, the held-back endgame items (see src/shared/Release.lua).
#   soul_sword, soul_sword_2, soul_reaver, reaper_scythe   (the Reaper)
#   ember_cleaver, fang_blade, titan_harvester, golem_harvester, warden_pack  (the Blacksmith)
#   star_shard, abyss_pearl, ancient_rune                  (Aqua materials)
#   harvester_aqua, armour_aqua_* (helmet chest pauldron hip thigh boot)  (Aqua gear, the Fish)
# Tools have the grip at the origin, pointing up (+Z in Blender, +Y in Roblox).
# Relic parts are named by what they are, each with its own fixed colour; parts whose
# material name ends in "Glow" become Neon in the game and "Gem" becomes Glass
# (Meshes.lua LOOKS). Aqua armour and harvester use the tier roles (Plate, Trim,
# Accent, Strap) so Tiers.paint recolours them like every other tier.
# Run: python3 set5.py   (writes /tmp/models/out5/*.obj, then relics.obj via combine5.py)
#      PREVIEW=1 python3 set5.py   (also renders docs/previews/relics.png)
import os, sys, math
HERE = os.path.dirname(os.path.abspath(__file__))
os.environ.setdefault('OUT', '/tmp/models/out5/')
_src = open(os.path.join(HERE, 'set3.py')).read().split('# ---------------------------------------------------------------- build everything')[0]
_prev = os.environ.pop('PREVIEW', None)
exec(_src)
PREVIEW = _prev

def palette(name, cols):
    global MAT
    MAT = {k: mat(f'{name}_{k}', v) for k, v in cols.items()}
    MAT['Bounds'] = mat('Bounds', (255, 0, 255))

R = math.radians

# ---------------------------------------------------------------- the Reaper

SOUL = {'Grip': (34, 30, 42), 'Wrap': (70, 64, 88), 'Guard': (62, 66, 86), 'Blade': (44, 48, 74),
        'SoulGlow': (120, 236, 255), 'SoulGem': (190, 250, 255), 'Shaft': (40, 34, 40)}

def soul_blade(level):
    palette('soul', SOUL)
    tube('Grip', [((0, 0, -0.15), 0.11), ((0, 0, 0.85), 0.11)], sides=8)
    for z in (0.08, 0.32, 0.56, 0.8):
        lathe('Wrap', [(z - 0.04, 0.13, 0.13), (z + 0.04, 0.13, 0.13)], nu=8, thick=0.02)
    gem('SoulGlow', 0.13 + 0.02 * level, (0, 0, -0.27), squash=(1, 1, 1.25), sub=1)
    # Guard: swept-back wings that grow with each upgrade.
    w = 0.42 + 0.12 * level
    for sx in (-1, 1):
        tube('Guard', [((0, 0, 0.9), 0.1), ((sx * w * 0.6, 0, 0.98), 0.08), ((sx * w, 0, 1.18 + 0.08 * level), 0.05),
                       ((sx * (w + 0.08), 0, 1.38 + 0.12 * level), 0)], sides=5, flat=0.6)
        if level >= 2:
            tube('SoulGlow', [((sx * w * 0.7, 0, 1.02), 0.04), ((sx * (w + 0.2), 0, 1.5), 0.03), ((sx * (w + 0.12), 0, 1.85), 0)], sides=5)
    box('Guard', (0.34, 0.24, 0.2), (0, 0, 0.93), bevel=0.04)
    gem('SoulGem', 0.08, (0, -0.13, 0.93), squash=(1, 0.5, 1.2))
    # Blade: a long, slightly curved dark blade, a glowing edge down one side.
    L = 2.7 + 0.3 * level
    spine = [(0, 0, 1.0)]
    for k in range(1, 7):
        t = k / 6
        spine.append((0.12 * math.sin(t * math.pi * 0.9) * (1 + level * 0.4), 0, 1.0 + L * t))
    outline = []
    for k, (x, _, z) in enumerate(spine):
        t = k / 6
        wdt = (0.2 - 0.05 * t) if k < 6 else 0
        outline.append((x - wdt, z))
    back = [(x + (0.16 - 0.08 * k / 6), z) for k, (x, _, z) in enumerate(spine[:-1])]
    pts = outline + list(reversed(back))
    # prism works in the YZ plane: use (y=x) and rotate 90 deg about Z afterwards.
    ob = prism('Blade', [(p[0], p[1]) for p in pts], 0.07, edge=set(range(1, 7)))
    ob.rotation_euler = (0, 0, R(90)); bpy.context.view_layer.objects.active = ob
    edge = prism('SoulGlow', [(x - 0.2 + 0.05 * k / 6 - 0.03, z) for k, (x, _, z) in enumerate(spine[:-1])] +
                 [(spine[-1][0], spine[-1][2] + 0.02)] +
                 list(reversed([(x - 0.2 + 0.05 * k / 6 + 0.05, z) for k, (x, _, z) in enumerate(spine[:-1])])), 0.05)
    edge.rotation_euler = (0, 0, R(90))
    for o in (ob, edge):
        o.select_set(True)
    bpy.ops.object.select_all(action='DESELECT')
    for o in (ob, edge):
        o.select_set(True); bpy.context.view_layer.objects.active = o
        bpy.ops.object.transform_apply(rotation=True)

def reaper_scythe():
    palette('soul', SOUL)
    tube('Shaft', [((0, 0, -0.9), 0.1), ((0.04, 0, 1.0), 0.11), ((-0.02, 0, 2.6), 0.105), ((0.02, 0, 3.8), 0.1)], sides=7, jitter=0.05, seed=2)
    for z in (-0.4, 0.1, 0.6):
        lathe('Wrap', [(z - 0.12, 0.13, 0.13), (z + 0.12, 0.13, 0.13)], nu=8, thick=0.02)
    gem('SoulGlow', 0.16, (0, 0, -1.02), squash=(1, 1, 1.3), sub=1)
    box('Guard', (0.36, 0.36, 0.42), (0.02, 0, 3.78), bevel=0.05)
    gem('SoulGem', 0.1, (0.02, -0.18, 3.78), squash=(1, 0.5, 1))
    # The blade: a long crescent sweeping out and down from the top of the shaft.
    outer, inner = [], []
    for k in range(9):
        t = k / 8
        a = R(10 + 150 * t)
        r_out = 1.9 - 0.15 * t
        outer.append((0.02 - math.sin(a) * 0.0 + math.cos(R(90) - a * 0.9) * r_out * 0.0 - r_out * math.sin(a * 0.55) , 3.85 + r_out * math.cos(a * 0.55) - 1.9))
    pts_out = []
    pts_in = []
    for k in range(10):
        t = k / 9
        # A curve from the shaft top out to the tip, hanging down.
        x = -0.15 - 2.2 * t
        z = 3.95 + 0.55 * math.sin(t * math.pi * 0.85) - 0.9 * t * t
        wdt = 0.5 * (1 - t) ** 0.7 + 0.02
        pts_out.append((x, z))
        pts_in.append((x + 0.12 * t, z - wdt))
    blade = prism('Blade', pts_out + list(reversed(pts_in)), 0.07, edge=set(range(len(pts_out), len(pts_out) * 2)))
    glow = prism('SoulGlow', [(x + 0.12 * (k / 9), z - (0.5 * (1 - k / 9) ** 0.7 + 0.02) + 0.06) for k, (x, z) in enumerate(pts_out)] +
                 list(reversed([(x + 0.12 * (k / 9), z - (0.5 * (1 - k / 9) ** 0.7 + 0.02) - 0.02) for k, (x, z) in enumerate(pts_out)])), 0.05)
    for o in (blade, glow):
        bpy.ops.object.select_all(action='DESELECT')
        o.rotation_euler = (0, 0, R(90)); o.select_set(True); bpy.context.view_layer.objects.active = o
        bpy.ops.object.transform_apply(rotation=True)

# ---------------------------------------------------------------- the Blacksmith

def ember_cleaver():
    palette('ember', {'Grip': (70, 46, 30), 'Iron': (96, 96, 104), 'Blade': (34, 32, 40), 'EmberGlow': (255, 122, 34), 'SunGem': (255, 200, 80)})
    tube('Grip', [((0, 0, -0.15), 0.12), ((0, 0, 0.85), 0.12)], sides=8)
    gem('Iron', 0.16, (0, 0, -0.25), sub=1)
    box('Iron', (0.95, 0.28, 0.22), (0, 0, 0.92), bevel=0.05, taper=(0.8, 1))
    gem('SunGem', 0.11, (0, -0.14, 0.92), squash=(1, 0.5, 1), sub=1)
    # A broad cleaver: straight back, a wide curved belly, a squared tip.
    out = [(-0.12, 1.0), (-0.16, 1.6), (-0.14, 2.4), (-0.1, 3.2), (0.1, 3.4), (0.55, 3.3), (0.7, 2.7), (0.66, 1.9), (0.48, 1.25), (0.22, 1.02)]
    b = prism('Blade', out, 0.16, edge={4, 5, 6, 7, 8})
    crack = prism('EmberGlow', [(0.12, 1.15), (0.2, 1.7), (0.14, 2.2), (0.26, 2.7), (0.22, 3.1), (0.3, 3.1), (0.34, 2.7), (0.22, 2.2), (0.28, 1.7), (0.2, 1.15)], 0.18)
    for o in (b, crack):
        bpy.ops.object.select_all(action='DESELECT')
        o.rotation_euler = (0, 0, R(90)); o.select_set(True); bpy.context.view_layer.objects.active = o
        bpy.ops.object.transform_apply(rotation=True)

def fang_blade():
    palette('fang', {'Grip': (90, 46, 72), 'Chitin': (60, 34, 52), 'Bone': (236, 226, 206), 'FangGlow': (210, 120, 255)})
    tube('Grip', [((0, 0, -0.15), 0.12), ((0, 0, 0.88), 0.12)], sides=8, jitter=0.05, seed=3)
    for z in (0.12, 0.42, 0.72):
        lathe('Chitin', [(z - 0.05, 0.145, 0.145), (z + 0.05, 0.145, 0.145)], nu=7, thick=0.03)
    for sx in (-1, 1):
        tube('Chitin', [((0, 0, 0.92), 0.12), ((sx * 0.35, 0, 0.98), 0.1), ((sx * 0.6, 0, 0.82), 0.06), ((sx * 0.68, 0, 0.6), 0)], sides=5)
    gem('FangGlow', 0.1, (0, 0, -0.24), sub=1)
    # The fang itself: a curved, tapering tusk, round at the root.
    tube('Bone', [((0, 0, 0.9), 0.24), ((0.05, 0, 1.6), 0.25), ((0.18, 0, 2.4), 0.21), ((0.38, 0, 3.1), 0.15), ((0.62, 0, 3.6), 0.07), ((0.8, 0, 3.85), 0)],
         sides=7, flat=0.55, roll=math.pi / 2)
    for k, z in enumerate((1.25, 1.75, 2.25)):
        lathe('FangGlow', [(z - 0.03, 0.2 - k * 0.02, 0.12), (z + 0.03, 0.2 - k * 0.02, 0.12)], nu=8, thick=0.02, loc=(0.03 + k * 0.06, 0, 0))

def harvester_relic(name, cols, head):
    palette(name, cols)
    tube('Handle', [((0, 0, -0.28), 0.13), ((0, 0, 1.6), 0.125), ((0, 0, 3.0), 0.12)], sides=7)
    lathe('Wrap', [(-0.15, 0.15, 0.15), (0.85, 0.15, 0.15)], nu=8, thick=0.03)
    head()

def titan_harvester():
    def head():
        box('Iron', (2.0, 0.5, 0.6), (0, 0, 2.62), bevel=0.08)
        box('Iron', (0.6, 0.62, 0.8), (0, 0, 2.62), bevel=0.06)
        for sx in (-1, 1):
            shard('DiamondGem', (sx * 1.0, 0, 2.62), (sx, 0, 0.15), 0.5, 0.26, sides=5, seed=sx + 3)
            gem('DiamondGem', 0.2, (sx * 1.1, 0, 2.62), squash=(0.8, 1.4, 1.6), sub=1)
        gem('MoonGlow', 0.14, (0, -0.33, 2.62), squash=(1, 0.5, 1), sub=1)
    harvester_relic('titan', {'Handle': (90, 62, 40), 'Wrap': (60, 64, 74), 'Iron': (62, 66, 78), 'DiamondGem': (176, 238, 246), 'MoonGlow': (150, 255, 236)}, head)

def golem_harvester():
    def head():
        # A rough block of basalt split by glowing lava veins, with a chunky pick.
        box('Basalt', (1.1, 0.72, 0.86), (0, 0, 2.62), bevel=0.12, jitter=0.1, seed=9, segs=2)
        tube('Basalt', [((0, 0.32, 2.62), 0.32), ((0, 0.78, 2.58), 0.24), ((0, 1.12, 2.36), 0)], sides=5, jitter=0.12, seed=4)
        tube('Basalt', [((0, -0.32, 2.62), 0.33), ((0, -0.62, 2.64), 0.3), ((0, -0.78, 2.64), 0.22)], sides=6, jitter=0.08, seed=5)
        for pts in (
            [((-0.56, -0.2, 2.95), 0.035), ((-0.57, 0.0, 2.7), 0.04), ((-0.57, 0.15, 2.5), 0.035), ((-0.56, 0.3, 2.3), 0.03)],
            [((0.56, -0.25, 2.35), 0.035), ((0.57, 0.0, 2.6), 0.04), ((0.57, 0.2, 2.9), 0.03)],
            [((-0.3, -0.37, 3.06), 0.035), ((0.0, -0.37, 3.07), 0.04), ((0.32, -0.37, 3.05), 0.03)],
        ):
            tube('LavaGlow', pts, sides=5)
        gem('LavaGlow', 0.13, (0, -0.8, 2.64), squash=(1, 0.6, 1), sub=1)
    harvester_relic('golem', {'Handle': (70, 52, 40), 'Wrap': (44, 36, 34), 'Basalt': (48, 40, 38), 'LavaGlow': (255, 110, 30)}, head)

def warden_pack():
    palette('warden', {'Stone': (78, 74, 100), 'Strap': (56, 44, 52), 'Band': (120, 112, 150), 'CrystalGlow': (200, 150, 255), 'CrystalGem': (170, 120, 240)})
    box('Stone', (1.5, 0.8, 1.7), (0, 0, 0), bevel=0.14, segs=2)
    box('Band', (1.56, 0.86, 0.14), (0, 0, 0.45), bevel=0.03)
    box('Band', (1.56, 0.86, 0.14), (0, 0, -0.5), bevel=0.03)
    gem('CrystalGlow', 0.28, (0, -0.46, 0.0), squash=(0.8, 0.5, 1.2), sub=1)
    for k, (x, z, l) in enumerate(((-0.45, 0.9, 0.7), (0.0, 0.95, 0.95), (0.42, 0.88, 0.6), (-0.2, 0.92, 0.5))):
        shard('CrystalGem', (x, 0.05, z - 0.1), (x * 0.4, 0.1, 1), l, 0.16, sides=5, seed=k)
    for sx in (-1, 1):
        tube('Strap', [((sx * 0.5, 0.42, 0.85), 0.08), ((sx * 0.55, 0.5, 0.0), 0.08), ((sx * 0.5, 0.42, -0.85), 0.08)], sides=4, flat=0.4)

# ---------------------------------------------------------------- Aqua materials

def star_shard():
    palette('star', {'StarGlow': (255, 226, 120), 'StarGem': (255, 246, 210), 'Rock': (70, 66, 90)})
    gem('Rock', 0.45, (0, 0, -0.35), squash=(1.2, 1, 0.45), sub=1)
    shard('StarGlow', (0, 0, -0.3), (0.1, 0, 1), 1.5, 0.3, sides=5, seed=1)
    for k, (dx, dy, l) in enumerate(((0.8, 0.2, 0.9), (-0.7, 0.3, 0.8), (0.2, -0.8, 0.7), (-0.3, -0.6, 0.6))):
        shard('StarGem', (dx * 0.25, dy * 0.25, -0.3), (dx, dy, 1.1), l, 0.17, sides=4, seed=k + 2)

def abyss_pearl():
    palette('pearl', {'Shell': (52, 60, 84), 'ShellInner': (150, 170, 196), 'PearlGem': (60, 40, 110), 'PearlGlow': (160, 120, 255)})
    lathe('Shell', [(-0.35, 0.05, 0.05), (-0.3, 0.7, 0.6), (-0.15, 0.85, 0.75), (-0.05, 0.88, 0.78)], nu=12, thick=0.06, az=(200, 340), n=2.0, jitter=0.05, seed=2)
    lathe('ShellInner', [(-0.3, 0.05, 0.05), (-0.25, 0.65, 0.55), (-0.12, 0.8, 0.7)], nu=12, thick=0.02, az=(0, 360))
    lathe('Shell', [(-0.05, 0.88, 0.78), (0.15, 0.85, 0.75), (0.45, 0.6, 0.55), (0.6, 0.1, 0.1)], nu=12, thick=0.06, az=(200, 340), jitter=0.05, seed=3,
          rot=(R(-35), 0, 0), loc=(0, 0.45, -0.2))
    gem('PearlGem', 0.42, (0, 0, 0.05), sub=2)
    gem('PearlGlow', 0.12, (0.15, -0.3, 0.25), sub=1)

def ancient_rune():
    palette('rune', {'Stone': (124, 118, 104), 'StoneDark': (88, 84, 76), 'RuneGlow': (120, 255, 220)})
    box('Stone', (1.0, 0.32, 1.35), (0, 0, 0), bevel=0.1, jitter=0.06, seed=4, segs=2)
    box('StoneDark', (0.84, 0.05, 1.18), (0, -0.16, 0.0), bevel=0.02)
    for (y, z, w, h, r) in ((0, 0.25, 0.08, 0.6, 0), (0, 0.32, 0.5, 0.08, 0), (0.1, -0.22, 0.4, 0.08, 30), (-0.12, -0.32, 0.3, 0.07, -25)):
        box('RuneGlow', (w, 0.06, h), (y, -0.2, z), rot=(0, R(r), 0))
    gem('RuneGlow', 0.08, (0, -0.2, -0.05), squash=(1, 0.4, 1))

# ---------------------------------------------------------------- Aqua (tidecaller) style

AQUA = {'Plate': (28, 64, 150), 'Trim': (232, 190, 80), 'Accent': (120, 255, 220), 'Strap': (30, 34, 60), 'Handle': (60, 54, 60)}

def fin(role, base, up, length, width, sx=1):
    b = V(base); u = V(up).normalized()
    side = V((sx, 0, 0))
    prism(role, [(0, 0), (width * 0.3, length * 0.5), (width * 0.1, length), (-width * 0.4, length * 0.45)], 0.05,
          loc=b)

def helmet_aqua():
    lathe('Plate', dome(0.68, 0.7, -0.15, 0.85, nv=6, power=0.55), nu=16, thick=0.06)
    lathe('Trim', [(-0.2, 0.7, 0.72), (-0.08, 0.7, 0.72)], nu=16, thick=0.05)
    # A fin crest front to back and two swept ear fins.
    prism('Accent', [(-0.55, 0.55), (-0.3, 0.95), (0.1, 1.05), (0.55, 0.85), (0.7, 0.55), (0.3, 0.7), (-0.2, 0.62)], 0.06)
    for sx in (-1, 1):
        tube('Trim', [((sx * 0.68, 0.05, 0.05), 0.06), ((sx * 0.86, 0.25, 0.25), 0.05), ((sx * 0.95, 0.5, 0.55), 0)], sides=5)
    gem('Accent', 0.11, (0, -0.68, 0.32), squash=(1, 0.5, 1.2), sub=1)
    # Open face: a visor band.
    lathe('Trim', [(0.05, 0.71, 0.73), (0.12, 0.71, 0.73)], nu=16, thick=0.04, az=(200, 340))

def chest_aqua():
    lathe('Plate', [(-0.78, 1.04, 0.56), (-0.2, 1.08, 0.6), (0.4, 1.12, 0.62), (0.8, 0.98, 0.56)], nu=16, n=2.6, thick=0.07)
    # Overlapping scale rows across the front.
    for row, z in enumerate((-0.5, -0.15, 0.2)):
        for k in range(5 - row % 2):
            x = (k - (4 - row % 2) / 2) * 0.36
            gem('Trim' if (k + row) % 2 else 'Plate', 0.17, (x, -0.6, z), squash=(1.1, 0.35, 0.9))
    gem('Accent', 0.2, (0, -0.66, 0.5), squash=(1, 0.45, 1.1), sub=1)
    lathe('Trim', [(0.72, 1.0, 0.58), (0.82, 0.98, 0.57)], nu=16, n=2.6, thick=0.05)

def pauldron_aqua():
    lathe('Plate', dome(0.62, 0.62, 0.05, 0.55, nv=5, power=0.6), nu=12, thick=0.06, loc=(0.1, 0, 0.0))
    lathe('Trim', [(0.0, 0.64, 0.64), (0.1, 0.64, 0.64)], nu=12, thick=0.04, loc=(0.1, 0, 0))
    for k in range(3):
        tube('Accent', [((0.25 + k * 0.12, 0, 0.45 - k * 0.1), 0.07), ((0.55 + k * 0.15, 0, 0.75 - k * 0.12), 0.04), ((0.7 + k * 0.17, 0, 0.9 - k * 0.15), 0)], sides=4)

def hip_aqua():
    lathe('Plate', [(-0.2, 1.06, 0.56), (0.2, 1.04, 0.55)], nu=16, n=2.6, thick=0.06)
    # Scale tassets hanging at the front and back: rounded plates, not spikes.
    for sy in (-1, 1):
        for k in range(4):
            x = (k - 1.5) * 0.46
            gem('Trim' if k % 2 else 'Plate', 0.26, (x, sy * 0.58, -0.28), squash=(0.9, 0.22, 1.25))
    gem('Accent', 0.12, (0, -0.6, 0.05), squash=(1, 0.4, 1), sub=1)

def thigh_aqua():
    lathe('Plate', [(-0.55, 0.5, 0.5), (0.0, 0.54, 0.54), (0.5, 0.56, 0.56)], nu=12, thick=0.05)
    for z in (-0.3, 0.1):
        lathe('Trim', [(z - 0.04, 0.56, 0.56), (z + 0.04, 0.56, 0.56)], nu=12, thick=0.03)
    gem('Accent', 0.08, (0, -0.56, 0.3), squash=(1, 0.4, 1))

def boot_aqua():
    lathe('Plate', [(-0.6, 0.55, 0.55), (0.0, 0.52, 0.52), (0.55, 0.55, 0.55)], nu=12, thick=0.05)
    lathe('Trim', [(0.45, 0.57, 0.57), (0.55, 0.57, 0.57)], nu=12, thick=0.03)
    box('Strap', (0.95, 1.25, 0.32), (0, -0.25, -0.75), bevel=0.1)
    for sx in (-1, 1):
        tube('Accent', [((sx * 0.5, 0.1, 0.2), 0.06), ((sx * 0.68, 0.3, 0.45), 0.04), ((sx * 0.72, 0.45, 0.6), 0)], sides=4)

def harvester_aqua():
    tube('Handle', [((0, 0, -0.28), 0.13), ((0, 0, 1.6), 0.125), ((0, 0, 3.0), 0.12)], sides=7)
    lathe('Strap', [(-0.15, 0.15, 0.15), (0.85, 0.15, 0.15)], nu=8, thick=0.03)
    # A trident-like head: a wide gold crescent with three coral prongs.
    lathe('Trim', [(2.9, 0.2, 0.2), (3.1, 0.2, 0.2)], nu=8, thick=0.04)
    tube('Plate', [((-0.75, 0, 3.55), 0.07), ((-0.6, 0, 3.15), 0.11), ((0, 0, 3.0), 0.14), ((0.6, 0, 3.15), 0.11), ((0.75, 0, 3.55), 0.07)], sides=6)
    for x, l in ((-0.75, 0.55), (0, 0.9), (0.75, 0.55)):
        shard('Accent', (x, 0, 3.5 if x else 3.05), (x * 0.15, 0, 1), l, 0.12, sides=4, seed=int(x * 10) + 3)

# ---------------------------------------------------------------- build

for name, fn in (('soul_sword', lambda: soul_blade(0)), ('soul_sword_2', lambda: soul_blade(1)), ('soul_reaver', lambda: soul_blade(2)),
                 ('reaper_scythe', reaper_scythe), ('ember_cleaver', ember_cleaver), ('fang_blade', fang_blade),
                 ('titan_harvester', titan_harvester), ('golem_harvester', golem_harvester)):
    fn(); finish('relic_' + name, 'relic', 'tool')
for name, fn in (('warden_pack', warden_pack), ('star_shard', star_shard), ('abyss_pearl', abyss_pearl), ('ancient_rune', ancient_rune)):
    fn(); finish('relic_' + name, 'relic', 'bag')
FAMILY['aqua'] = AQUA
use('aqua')
G = globals()
PIECES = ('helmet', 'chest', 'pauldron', 'hip', 'thigh', 'boot')
for piece in PIECES:
    G[f'{piece}_aqua'](); finish(f'armour_aqua_{piece}', 'aqua', 'armour', PIECE_PART[piece])
harvester_aqua(); finish('harvester_aqua', 'aqua', 'tool')
json.dump(BOUNDS, open(OUT + 'bounds.json', 'w'), indent=1)
print('BUILT', len(LIB), sorted(LIB))

if PREVIEW:
    # One row of every relic on a dark ground, lit from the front.
    scene = bpy.context.scene
    names = sorted(LIB)
    for i, n in enumerate(names):
        fam, objs = LIB[n]
        for o in objs:
            if 'Bounds' in o.name:
                continue
            c = o.copy(); c.data = o.data.copy(); scene.collection.objects.link(c)
            c.location.x += (i % 7) * 4.2; c.location.z -= (i // 7) * 5.5
    bpy.ops.object.light_add(type='SUN', rotation=(R(50), R(10), R(-30))); bpy.context.object.data.energy = 3.5
    bpy.ops.object.camera_add(location=(12.6, -40, -3.5), rotation=(R(90), 0, 0))
    cam = bpy.context.object; cam.data.type = 'ORTHO'; cam.data.ortho_scale = 31
    scene.camera = cam
    world = bpy.data.worlds.new('w'); world.use_nodes = True
    world.node_tree.nodes['Background'].inputs[0].default_value = (0.08, 0.1, 0.14, 1)
    world.node_tree.nodes['Background'].inputs[1].default_value = 0.8
    scene.world = world
    scene.render.engine = 'CYCLES'; scene.cycles.device = 'CPU'; scene.cycles.samples = int(os.environ.get('SAMPLES', '16'))
    scene.render.resolution_x, scene.render.resolution_y = 1600, 1000
    scene.render.filepath = os.environ.get('PREVIEW_OUT', '/tmp/models/relics.png')
    bpy.ops.render.render(write_still=True)
    print('PREVIEW', scene.render.filepath)
