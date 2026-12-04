# Preview renders for the swing animations and tool grips (Blender bpy, CPU Cycles).
# animlib.py ports Anim.lua sampling; GRIPS mirrors Appearance.lua. Usage:
#   JOBS='[{"name":"x","tool":"club","action":"slash","times":[0,0.13,0.2],"views":["front2","side"]}]' python3 render.py
# fk.py / ik.py: forward kinematics and a small solver used to pick the swing key angles.
# Preview renderer: R15 dummy + held tool, poses from Anim.lua (spline port), grips from GRIPS.
import sys, os, math, json
sys.path.insert(0, os.path.dirname(__file__))
import importlib, animlib
import bpy
from mathutils import Matrix, Vector
from PIL import Image, ImageDraw

REPO = animlib.REPO
OUT = os.environ.get('OUT', '/tmp/anim3')
os.makedirs(OUT, exist_ok=True)

C4 = Matrix(((1, 0, 0, 0), (0, 0, -1, 0), (0, 1, 0, 0), (0, 0, 0, 1)))
def T(p): return Matrix.Translation(Vector(p))
def R(v):
    x, y, z = (math.radians(a) for a in v)
    return Matrix.Rotation(x, 4, 'X') @ Matrix.Rotation(y, 4, 'Y') @ Matrix.Rotation(z, 4, 'Z')
RIG = {
    'LowerTorso': (None, 'Root', (0, 2.1, 0), (0, 2.1, 0), (2, 0.4, 1)),
    'UpperTorso': ('LowerTorso', 'Waist', (0, 2.3, 0), (0, 3.1, 0), (2, 1.6, 1)),
    'Head': ('UpperTorso', 'Neck', (0, 3.9, 0), (0, 4.5, 0), (1.2, 1.2, 1.2)),
    'RightUpperArm': ('UpperTorso', 'RightShoulder', (1.5, 3.75, 0), (1.5, 3.3, 0), (1, 1.169, 1)),
    'RightLowerArm': ('RightUpperArm', 'RightElbow', (1.5, 2.8, 0), (1.5, 2.3, 0), (1, 1.05, 1)),
    'RightHand': ('RightLowerArm', 'RightWrist', (1.5, 1.85, 0), (1.5, 1.7, 0), (1, 0.3, 1)),
    'LeftUpperArm': ('UpperTorso', 'LeftShoulder', (-1.5, 3.75, 0), (-1.5, 3.3, 0), (1, 1.169, 1)),
    'LeftLowerArm': ('LeftUpperArm', 'LeftElbow', (-1.5, 2.8, 0), (-1.5, 2.3, 0), (1, 1.05, 1)),
    'LeftHand': ('LeftLowerArm', 'LeftWrist', (-1.5, 1.85, 0), (-1.5, 1.7, 0), (1, 0.3, 1)),
    'RightUpperLeg': ('LowerTorso', 'RightHip', (0.5, 2.0, 0), (0.5, 1.55, 0), (1, 1.217, 1)),
    'RightLowerLeg': ('RightUpperLeg', 'RightKnee', (0.5, 1.2, 0), (0.5, 0.75, 0), (1, 1.193, 1)),
    'RightFoot': ('RightLowerLeg', 'RightAnkle', (0.5, 0.3, 0), (0.5, 0.15, -0.05), (1, 0.3, 1.1)),
    'LeftUpperLeg': ('LowerTorso', 'LeftHip', (-0.5, 2.0, 0), (-0.5, 1.55, 0), (1, 1.217, 1)),
    'LeftLowerLeg': ('LeftUpperLeg', 'LeftKnee', (-0.5, 1.2, 0), (-0.5, 0.75, 0), (1, 1.193, 1)),
    'LeftFoot': ('LeftLowerLeg', 'LeftAnkle', (-0.5, 0.3, 0), (-0.5, 0.15, -0.05), (1, 0.3, 1.1)),
}
Z = (0, 0, 0)
def world(pose):
    out = {}
    for name, (parent, joint, pivot, centre, size) in RIG.items():
        base = out[parent] if parent else T(pose.get('RootPos', Z))
        out[name] = base @ T(pivot) @ R(pose.get(joint, Z)) @ T(tuple(-c for c in pivot))
    return out

bpy.ops.wm.read_factory_settings(use_empty=True)
sc = bpy.context.scene
MATS = {}
def mat(rgb):
    key = tuple(rgb)
    if key in MATS: return MATS[key]
    m = bpy.data.materials.new(str(key)); m.use_nodes = True
    m.node_tree.nodes['Principled BSDF'].inputs['Base Color'].default_value = (*[(c / 255) ** 2.2 for c in rgb], 1)
    m.node_tree.nodes['Principled BSDF'].inputs['Roughness'].default_value = 0.8
    MATS[key] = m; return m

def mesh_obj(name, verts, faces, rgb):
    me = bpy.data.meshes.new(name); me.from_pydata(verts, [], faces); me.update()
    o = bpy.data.objects.new(name, me); sc.collection.objects.link(o); o.data.materials.append(mat(rgb)); return o

CUBE_V = [(x, y, z) for x in (-.5, .5) for y in (-.5, .5) for z in (-.5, .5)]
CUBE_F = [(0, 1, 3, 2), (4, 6, 7, 5), (0, 4, 5, 1), (2, 3, 7, 6), (0, 2, 6, 4), (1, 5, 7, 3)]
def box(name, rgb): return mesh_obj(name, CUBE_V, CUBE_F, rgb)

# ---- body
SKIN, SHIRT, PANTS = (204, 142, 105), (196, 110, 52), (150, 84, 40)
body = []
for name, (_, _, _, centre, size) in RIG.items():
    o = box(name, SKIN if name in ('Head', 'RightHand', 'LeftHand') else PANTS if 'Leg' in name or 'Foot' in name else SHIRT)
    body.append((o, name, centre, size))
face = box('face', (30, 20, 20))  # a nose block so front is obvious

# ---- tools: list of (verts_in_roblox_model_space, faces, rgb) with grip at origin, +Y along tool
def obj_groups(path, model):
    vs = []; cur = None; groups = {}
    for line in open(path):
        if line.startswith('v '): vs.append(tuple(map(float, line.split()[1:4])))
        elif line.startswith(('g ', 'o ')): cur = line.split()[1]
        elif line.startswith('f ') and cur and cur.startswith(model + '__'):
            idx = [int(tok.split('/')[0]) - 1 for tok in line.split()[1:]]
            groups.setdefault(cur, []).append(idx)
    return vs, groups

def mesh_tool(path, model, centre, colors):
    vs, groups = obj_groups(path, model)
    bounds = groups.pop(model + '__Bounds', None)
    pts = [vs[i] for f in (bounds or [f for g in groups.values() for f in g]) for i in f]
    lo = [min(p[c] for p in pts) for c in range(3)]; hi = [max(p[c] for p in pts) for c in range(3)]
    org = ((lo[0] + hi[0]) / 2, (lo[1] + hi[1]) / 2 if centre else lo[1], (lo[2] + hi[2]) / 2)
    parts = []
    for g, faces in groups.items():
        used = sorted({i for f in faces for i in f}); remap = {i: k for k, i in enumerate(used)}
        verts = [tuple(vs[i][c] - org[c] for c in range(3)) for i in used]
        role = g.split('__')[1]
        parts.append((verts, [tuple(remap[i] for i in f) for f in faces], colors.get(role, (150, 150, 160))))
    return parts

def boxes_tool(spec):
    parts = []
    for size, cf, rgb in spec:
        M = cf @ Matrix.Diagonal((*size, 1))
        verts = [tuple(M @ Vector(v)) for v in CUBE_V]
        parts.append((verts, CUBE_F, rgb))
    return parts

def ang(x=0, y=0, z=0): return R((x, y, z))
SWORD = boxes_tool([
    ((0.22, 0.85, 0.22), T((0, 0.3, 0)), (70, 46, 30)), ((0.3, 0.26, 0.3), T((0, -0.22, 0)), (128, 128, 136)),
    ((0.95, 0.18, 0.28), T((0, 0.8, 0)), (128, 128, 136)), ((0.19, 2.3, 0.1), T((-0.09, 2.04, 0)), (226, 120, 40)),
    ((0.17, 2.3, 0.1), T((0.09, 2.04, 0)), (250, 200, 150)), ((0.255, 0.255, 0.1), T((0, 3.19, 0)) @ ang(z=45), (226, 120, 40))])
BOW = boxes_tool([((0.24, 0.62, 0.3), T(Z), (122, 74, 42))] + [
    ((0.17, 0.3, 0.2), T((0, y, 0.62 * (y / 1.35) ** 2)), (150, 108, 66)) for y in [i / 10 * 1.35 for i in range(-10, 11) if i]] + [
    ((0.035, 2.65, 0.035), T((0, 0, 0.72)), (236, 230, 214))])
CROSSBOW = boxes_tool([
    ((0.26, 0.7, 0.34), T((0, -0.3, 0.25)) @ ang(x=-18), (104, 72, 45)), ((0.3, 0.3, 2.4), T((0, 0.1, -0.35)), (141, 101, 64)),
    ((0.34, 0.42, 0.7), T((0, 0.02, 1.1)), (104, 72, 45)), ((2.3, 0.15, 0.2), T((0, 0.05, -1.5)), (200, 200, 210)),
    ((0.07, 0.07, 1.7), T((0, 0.42, -0.75)), (178, 136, 92)), ((0.14, 0.14, 0.26), T((0, 0.42, -1.65)), (90, 90, 90))])
M = f'{REPO}/assets/models/'
TOOLS = {
    'sword': ('slash', SWORD),
    'club': ('slash', mesh_tool(M + 'club.obj', 'club', False, {'Wood': (122, 64, 40), 'Wrap': (86, 58, 38)}) if False else None),
    'harvester': ('chop', mesh_tool(M + 'tidebound_models.obj', 'harvester_metal', True, {'Handle': (104, 72, 45), 'Plate': (206, 210, 218), 'Trim': (120, 124, 134), 'Accent': (70, 120, 210), 'Strap': (88, 58, 38)})),
    'soul_sword': ('slash', mesh_tool(M + 'relics.obj', 'relic_soul_sword', True, {'Blade': (40, 44, 70), 'SoulGlow': (130, 235, 255), 'Grip': (30, 30, 40), 'Guard': (70, 74, 96)})),
    'scythe': ('slash', mesh_tool(M + 'relics.obj', 'relic_reaper_scythe', True, {'Blade': (40, 44, 70), 'SoulGlow': (130, 235, 255), 'Shaft': (34, 30, 36)})),
    'cleaver': ('slash', mesh_tool(M + 'relics.obj', 'relic_ember_cleaver', True, {'Blade': (30, 30, 38), 'EmberGlow': (255, 120, 30), 'Grip': (70, 46, 30), 'Iron': (128, 128, 136)})),
    'fang': ('slash', mesh_tool(M + 'relics.obj', 'relic_fang_blade', True, {'Bone': (236, 226, 206), 'Chitin': (90, 46, 72), 'Grip': (70, 46, 30)})),
    'titan': ('chop', mesh_tool(M + 'relics.obj', 'relic_titan_harvester', True, {'Handle': (104, 72, 45), 'Iron': (60, 64, 74), 'DiamondGem': (170, 236, 240)})),
    'golem': ('chop', mesh_tool(M + 'relics.obj', 'relic_golem_harvester', True, {'Handle': (104, 72, 45), 'Basalt': (44, 36, 34), 'LavaGlow': (255, 110, 30)})),
    'bow': ('shoot', BOW),
    'crossbow': ('shoot', CROSSBOW),
}
# club.obj groups are 'o Wood' style; load directly
def club_parts():
    vs = []; cur = None; groups = {}
    for line in open(M + 'club.obj'):
        if line.startswith('v '): vs.append(tuple(map(float, line.split()[1:4])))
        elif line.startswith('o '): cur = line.split()[1]
        elif line.startswith('f '): groups.setdefault(cur, []).append([int(t.split('/')[0]) - 1 for t in line.split()[1:]])
    pts = [vs[i] for g in groups.values() for f in g for i in f]
    lo = [min(p[c] for p in pts) for c in range(3)]; hi = [max(p[c] for p in pts) for c in range(3)]
    org = ((lo[0] + hi[0]) / 2, lo[1], (lo[2] + hi[2]) / 2)
    out = []
    for g, faces in groups.items():
        used = sorted({i for f in faces for i in f}); remap = {i: k for k, i in enumerate(used)}
        out.append(([tuple(vs[i][c] - org[c] for c in range(3)) for i in used], [tuple(remap[i] for i in f) for f in faces], (122, 64, 40) if g == 'Wood' else (86, 58, 38)))
    return out
TOOLS['club'] = ('slash', club_parts())
ROCK = boxes_tool([((0.9, 0.72, 0.81), T((0, 0.3, 0)) @ ang(17, 29, 11), (128, 128, 133))])
TOOLS['rock'] = ('chop', ROCK)

GRIPS = json.loads(os.environ.get('GRIPS', '{}')) or {
    # style: (yaw, tilt, roll-about-length)
    'slash': (-35, -105, 90), 'chop': (-25, -110, 0), 'shoot': (0, -90, 0)}  # same as Appearance.lua GRIPS
GRIP_FOR = {'scythe': (-20, -55, 90)}  # Appearance.lua GRIP_FOR.reaper_scythe

tool_objs = {}
for name, (style, parts) in TOOLS.items():
    objs = [mesh_obj(f'{name}{k}', v, f, rgb) for k, (v, f, rgb) in enumerate(parts)]
    tool_objs[name] = (style, objs)

ground = mesh_obj('ground', [(-30, -30, 0), (30, -30, 0), (30, 30, 0), (-30, 30, 0)], [(0, 1, 2, 3)], (110, 150, 70))

cam = bpy.data.objects.new('Cam', bpy.data.cameras.new('Cam')); sc.collection.objects.link(cam); sc.camera = cam
cam.data.lens = 35
VIEWS = {  # roblox-space camera positions (character faces -Z)
    'front': ((3.5, 4.2, -11), (0.6, 3.0, 0)),
    'front2': ((6, 3.2, -13), (0.3, 3.4, -1)),
    'side': ((12, 3.6, -1.5), (0, 3.0, -1.2)),
    'back': ((5, 7.5, 11), (0.5, 3.0, -1)),
}
def rb(p): return Vector((p[0], -p[2], p[1]))
sc.render.engine = 'CYCLES'; sc.cycles.device = 'CPU'; sc.cycles.samples = int(os.environ.get('SAMPLES', '6')); sc.cycles.use_denoising = False
sc.cycles.max_bounces = 2
sun = bpy.data.objects.new('Sun', bpy.data.lights.new('Sun', 'SUN')); sc.collection.objects.link(sun)
sun.data.energy = 3.0; sun.rotation_euler = Vector((0.3, -0.8, 0.9)).normalized().to_track_quat('Z', 'Y').to_euler()
sc.render.resolution_x, sc.render.resolution_y = int(os.environ.get('W', 320)), int(os.environ.get('H', 300))
sc.world = bpy.data.worlds.new('W'); sc.world.use_nodes = True
bg = sc.world.node_tree.nodes['Background']; bg.inputs[0].default_value = (0.55, 0.7, 0.9, 1); bg.inputs[1].default_value = 1.0
sc.render.image_settings.file_format = 'PNG'

def place(pose, tool, grip_override=None):
    W = world(pose)
    for o, name, centre, size in body:
        o.matrix_world = C4 @ W[name] @ T(centre) @ Matrix.Diagonal((*size, 1))
    face.matrix_world = C4 @ W['Head'] @ T((0, 4.45, -0.65)) @ Matrix.Diagonal((0.3, 0.3, 0.2, 1))
    for n, (style, objs) in tool_objs.items():
        show = n == tool
        for o in objs: o.hide_render = not show
        if show:
            yaw, tilt, roll = grip_override or GRIP_FOR.get(tool) or GRIPS[style]
            hand = W['RightHand'] @ T((1.5, 1.7, 0))
            g = hand @ T((0, -0.15 + 0.1, 0)) @ R((0, yaw, 0)) @ R((tilt, 0, 0)) @ R((0, roll, 0)) @ Matrix.Diagonal((1.3, 1.3, 1.3, 1))
            for o in objs: o.matrix_world = C4 @ g

def shot(path, view):
    p, at = VIEWS[view]
    cam.location = rb(p); cam.rotation_euler = (rb(at) - rb(p)).to_track_quat('-Z', 'Y').to_euler()
    sc.render.filepath = path; bpy.ops.render.render(write_still=True)

def sheet(frames, path, cols, label_list):
    ims = [Image.open(f) for f in frames]; w, h = ims[0].size
    rows = (len(ims) + cols - 1) // cols
    out = Image.new('RGB', (w * cols, h * rows), 'white'); d = ImageDraw.Draw(out)
    for k, im in enumerate(ims):
        x, y = (k % cols) * w, (k // cols) * h; out.paste(im, (x, y)); d.text((x + 4, y + 4), label_list[k], fill=(0, 0, 0))
    out.save(path)

if __name__ == '__main__':
    jobs = json.loads(os.environ['JOBS'])  # [{name, tool, action, times, views, held}]
    for job in jobs:
        frames, labels = [], []
        for view in job['views']:
            for t in job['times']:
                pose = animlib.pose_at(job.get('action'), t, job.get('held', True))
                place(pose, job['tool'], job.get('grip'))
                f = f"{OUT}/_{job['name']}_{view}_{t:.3f}.png"; shot(f, view); frames.append(f); labels.append(f"{view} {job.get('action') or 'hold'} t={t:.2f}")
        sheet(frames, f"{OUT}/{job['name']}.png", len(job['times']), labels)
        print('SHEET', job['name'])
