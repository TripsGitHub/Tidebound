# Set 9: NPC role gear (NpcOutfits.lua). Soft, sculpted wearables for the standard
# blocky R15 avatar: hats, hoods, goggles, scarves, capes, aprons, bags, tanks, tools.
#
# Every piece is modelled on a reference blocky R15 rig, then exported centred on the
# body part it's worn on, with an invisible Bounds box (like the armour in set 3):
#   Head (1.2 cube), UpperTorso (2 x 1.6 x 1) or LowerTorso (2 x 0.4 x 1).
# The box is the reference part size times a factor, so in game
#   fit = Meshes.size(name) * part.Size / REF   fits any R15 avatar.
# Axes here: +X the wearer's right, +Y their front, +Z up (Roblox: front is -Z).
# Part roles (materials): NpcOutfits recolours any role per NPC (mostly Main, Gem,
# Lens, Pocket); the rest keep these colours. Gem ends up glass, LampGlow neon.
#
# Run: python3 set9.py                 (writes /tmp/models/out9/*.obj)
#      SRC=/tmp/models/out9 DEST=/tmp/models/gear9.obj python3 combine5.py
#      PREVIEW=1 python3 set9.py        (also renders /tmp/models/gear9.png)
import os, math, random, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy, bmesh
from mathutils import Vector as V, Matrix, Euler
from lib import reset, mat

reset()
OUT = os.environ.get('OUT', '/tmp/models/out9/')
os.makedirs(OUT, exist_ok=True)
PREVIEW = os.environ.get('PREVIEW')

REF = {'Head': (1.2, 1.2, 1.2), 'UpperTorso': (2, 1.6, 1), 'LowerTorso': (2, 0.4, 1)}
AT = {'Head': V((0, 0, 1.4)), 'UpperTorso': V((0, 0, 0)), 'LowerTorso': V((0, 0, -1.0))}

COL = {
    'Main': (176, 140, 92), 'Gem': (90, 210, 200), 'Lens': (80, 180, 190),
    'Leather': (112, 72, 44), 'LeatherDark': (84, 54, 34), 'Strap': (92, 60, 38),
    'Brass': (214, 172, 86), 'Iron': (120, 124, 130), 'Wood': (132, 92, 56),
    'Straw': (214, 178, 112), 'StrawDark': (178, 140, 80), 'Band': (110, 70, 42),
    'Paper': (238, 222, 182), 'Ribbon': (176, 58, 48), 'Rope': (204, 172, 112),
    'Linen': (222, 200, 150), 'Wicker': (176, 128, 70), 'WickerDark': (140, 98, 52),
    'Canvas': (170, 150, 110), 'Pocket': (96, 146, 70), 'Roll': (150, 118, 80), 'Fletch': (236, 232, 220),
    'LampGlow': (255, 226, 150), 'Trim': (60, 52, 46), 'Bounds': (255, 0, 255),
}
MAT = {k: mat('gear_' + k, v) for k, v in COL.items()}
MAT['Bounds'] = mat('Bounds', COL['Bounds'])

CUR = []

def xform(bm, loc=(0, 0, 0), rot=(0, 0, 0), scale=(1, 1, 1)):
    M = Matrix.Translation(V(loc)) @ Euler(rot).to_matrix().to_4x4() @ Matrix.Diagonal((*scale, 1))
    bmesh.ops.transform(bm, matrix=M, verts=bm.verts)

def make(bm, role, sub=2, smooth=True, thick=0.0):
    """bmesh -> object with a subdivision surface (soft, sculpted look). thick: give an
    open surface (brim, cloth) a solid thickness first."""
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    me = bpy.data.meshes.new(role); bm.to_mesh(me); bm.free()
    ob = bpy.data.objects.new(role, me); bpy.context.collection.objects.link(ob)
    me.materials.append(MAT[role])
    for p in me.polygons: p.use_smooth = smooth
    if thick:
        m = ob.modifiers.new('t', 'SOLIDIFY'); m.thickness = thick; m.offset = 0; m.use_even_offset = True
    if sub:
        m = ob.modifiers.new('s', 'SUBSURF'); m.levels = sub; m.render_levels = sub
    CUR.append(ob)
    return ob

# ---------------------------------------------------------------- shapes

def se(a, rx, ry, n=2.0):
    """Superellipse point: n=2 an ellipse, higher is squarer (fits the blocky body)."""
    c, s = math.cos(a), math.sin(a)
    e = 2 / n
    return math.copysign(abs(c) ** e, c) * rx, math.copysign(abs(s) ** e, s) * ry

def lathe(role, prof, nu=24, n=2.0, thick=0.0, cap_top=False, cap_bot=False, loc=(0, 0, 0), rot=(0, 0, 0),
          wave=None, sub=1, az=None):
    """Rings swept round Z. prof: [(z, rx, ry)] bottom to top. wave(a, k) -> dz for ring k.
    az: (from, to) degrees for an open sweep (0 = right, 90 = front)."""
    bm = bmesh.new(); grid = []
    full = az is None
    cols = nu if full else nu + 1
    for k, (z, rx, ry) in enumerate(prof):
        row = []
        for i in range(cols):
            a = 2 * math.pi * i / nu if full else math.radians(az[0] + (az[1] - az[0]) * i / nu)
            x, y = se(a, rx, ry, n)
            dz = wave(a, k) if wave else 0
            row.append(bm.verts.new((x, y, z + dz)))
        grid.append(row)
    for r in range(len(grid) - 1):
        for i in range(nu):
            i2 = (i + 1) % cols if full else i + 1
            bm.faces.new((grid[r][i], grid[r][i2], grid[r + 1][i2], grid[r + 1][i]))
    if cap_top and full:
        c = bm.verts.new((0, 0, prof[-1][0]))
        for i in range(nu): bm.faces.new((grid[-1][i], grid[-1][(i + 1) % nu], c))
    if cap_bot and full:
        c = bm.verts.new((0, 0, prof[0][0]))
        for i in range(nu): bm.faces.new((grid[0][(i + 1) % nu], grid[0][i], c))
    xform(bm, loc, rot)
    return make(bm, role, sub, thick=thick)

def rbox(role, size, loc=(0, 0, 0), rot=(0, 0, 0), bevel=0.3, sub=2, taper=(1, 1)):
    """Rounded box: a bevelled cube smoothed into a soft pillow."""
    bm = bmesh.new(); bmesh.ops.create_cube(bm, size=1)
    for v in bm.verts:
        x, y, z = v.co; t = z + 0.5
        v.co = V((x * (1 + (taper[0] - 1) * t) * size[0], y * (1 + (taper[1] - 1) * t) * size[1], z * size[2]))
    if bevel:
        b = min(size) * bevel
        bmesh.ops.bevel(bm, geom=bm.edges[:], offset=b, segments=2, affect='EDGES', profile=0.5)
    xform(bm, loc, rot)
    return make(bm, role, sub)

def ball(role, r, loc, squash=(1, 1, 1), rot=(0, 0, 0), sub=1):
    bm = bmesh.new(); bmesh.ops.create_icosphere(bm, subdivisions=2, radius=r)
    xform(bm, loc, rot, squash)
    return make(bm, role, sub)

def cyl(role, r, h, loc=(0, 0, 0), rot=(0, 0, 0), sides=16, bevel=0.25, sub=1, r2=None):
    prof = [(-h / 2, r, r), (h / 2, r2 or r, r2 or r)]
    if bevel:
        e = min(r, h) * bevel
        prof = [(-h / 2, r - e, r - e), (-h / 2 + e * 0.3, r, r), (h / 2 - e * 0.3, r2 or r, r2 or r), (h / 2, (r2 or r) - e, (r2 or r) - e)]
    return lathe(role, prof, nu=sides, cap_top=True, cap_bot=True, loc=loc, rot=rot, sub=sub)

def torus(role, R, r, loc=(0, 0, 0), rot=(0, 0, 0), scale=(1, 1, 1), nu=24, nv=8, sub=1):
    bm = bmesh.new(); rows = []
    for i in range(nu):
        a = 2 * math.pi * i / nu; row = []
        for j in range(nv):
            b = 2 * math.pi * j / nv
            row.append(bm.verts.new(((R + r * math.cos(b)) * math.cos(a), (R + r * math.cos(b)) * math.sin(a), r * math.sin(b))))
        rows.append(row)
    for i in range(nu):
        for j in range(nv):
            bm.faces.new((rows[i][j], rows[(i + 1) % nu][j], rows[(i + 1) % nu][(j + 1) % nv], rows[i][(j + 1) % nv]))
    xform(bm, loc, rot, scale)
    return make(bm, role, sub)

def strap(role, pts, w=0.16, t=0.05, sub=1, normal=None):
    """A flat band along a path. Its width lies across the path, flat against the body:
    normal(p) gives the body's outward direction at p (default: away from the Z axis)."""
    bm = bmesh.new(); rows = []
    for k, p in enumerate(pts):
        p = V(p)
        d = (V(pts[min(k + 1, len(pts) - 1)]) - V(pts[max(k - 1, 0)])).normalized()
        nrm = V(normal(p)) if normal else V((p.x, p.y, 0)).normalized()
        nrm = (nrm - d * nrm.dot(d)).normalized()
        side = d.cross(nrm).normalized()
        rows.append([bm.verts.new(p + side * sx * w / 2 + nrm * sy * t / 2) for sx, sy in ((-1, -1), (1, -1), (1, 1), (-1, 1))])
    for k in range(len(rows) - 1):
        for s in range(4):
            bm.faces.new((rows[k][s], rows[k][(s + 1) % 4], rows[k + 1][(s + 1) % 4], rows[k + 1][s]))
    bm.faces.new(list(reversed(rows[0]))); bm.faces.new(rows[-1])
    return make(bm, role, sub)

def tube(role, pts, r=0.05, sides=8, sub=1):
    bm = bmesh.new(); rows = []; prev = None
    for k, p in enumerate(pts):
        p = V(p)
        d = (V(pts[min(k + 1, len(pts) - 1)]) - V(pts[max(k - 1, 0)])).normalized()
        if prev is None:
            ref = V((0, 0, 1)) if abs(d.z) < 0.9 else V((1, 0, 0))
            n1 = d.cross(ref).normalized()
        else:
            n1 = (prev - d * prev.dot(d)).normalized()
        prev = n1; n2 = d.cross(n1)
        rows.append([bm.verts.new(p + (n1 * math.cos(2 * math.pi * s / sides) + n2 * math.sin(2 * math.pi * s / sides)) * r) for s in range(sides)])
    for k in range(len(rows) - 1):
        for s in range(sides):
            bm.faces.new((rows[k][s], rows[k][(s + 1) % sides], rows[k + 1][(s + 1) % sides], rows[k + 1][s]))
    bm.faces.new(list(reversed(rows[0]))); bm.faces.new(rows[-1])
    return make(bm, role, sub)

def panel(role, outline, thick, y, bulge=0.0, loc=(0, 0, 0), rot=(0, 0, 0), sub=1, grid=6):
    """A cloth panel facing +Y: outline is [(x, z)] corners of a quad (bl, br, tr, tl),
    filled with a grid, bowed outwards by bulge in the middle, given thickness."""
    bm = bmesh.new(); vs = []
    (x0, z0), (x1, z1), (x2, z2), (x3, z3) = outline
    for j in range(grid + 1):
        v = j / grid; row = []
        for i in range(grid + 1):
            u = i / grid
            bx = x0 + (x1 - x0) * u; bz = z0 + (z1 - z0) * u
            tx = x3 + (x2 - x3) * u; tz = z3 + (z2 - z3) * u
            x = bx + (tx - bx) * v; z = bz + (tz - bz) * v
            row.append(bm.verts.new((x, y + bulge * math.sin(math.pi * u) * (0.4 + 0.6 * math.sin(math.pi * v)), z)))
        vs.append(row)
    for j in range(grid):
        for i in range(grid):
            bm.faces.new((vs[j][i], vs[j][i + 1], vs[j + 1][i + 1], vs[j + 1][i]))
    xform(bm, loc, rot)
    return make(bm, role, sub, thick=thick)

def buckle(loc, rot=(0, 0, 0), s=0.16):
    rbox('Brass', (s, 0.05, s), loc=loc, rot=rot, bevel=0.2, sub=1)

def torso_n(p):
    """Outward direction from the blocky torso (a rounded box)."""
    x, y = p.x / 1.0, p.y / 0.5
    if abs(x) > abs(y): return (math.copysign(1, x), 0, 0)
    return (0, math.copysign(1, y), 0)

# ---------------------------------------------------------------- export

LIB = {}
HIDDEN = None

def finish(name, part):
    """Join by role, move to the part's centre, add the Bounds box, export."""
    global CUR, HIDDEN
    by = {}
    for o in CUR: by.setdefault(o.name.split('.')[0], []).append(o)
    objs = []
    for role, os_ in by.items():
        for o in os_:  # bake the subdivision before joining
            bpy.context.view_layer.objects.active = o
            for m in list(o.modifiers): bpy.ops.object.modifier_apply(modifier=m.name)
        if len(os_) > 1:
            bpy.ops.object.select_all(action='DESELECT')
            for o in os_: o.select_set(True)
            bpy.context.view_layer.objects.active = os_[0]
            bpy.ops.object.join()
        o = os_[0]; o.name = role; o.data.name = role
        o.data.transform(Matrix.Translation(-AT[part]))
        objs.append(o)
    lo = V((1e9,) * 3); hi = V((-1e9,) * 3)
    tris = 0
    for o in objs:
        tris += sum(len(p.vertices) - 2 for p in o.data.polygons)
        for v in o.data.vertices:
            lo = V(map(min, lo, v.co)); hi = V(map(max, hi, v.co))
    ext = V(map(lambda a, b: max(abs(a), abs(b)), lo, hi))
    rx, ry, rz = REF[part]
    f = (math.ceil((2 * ext.x / rx + 0.04) * 20) / 20, math.ceil((2 * ext.z / ry + 0.04) * 20) / 20, math.ceil((2 * ext.y / rz + 0.04) * 20) / 20)
    size = (rx * f[0], rz * f[2], ry * f[1])
    bm = bmesh.new(); bmesh.ops.create_cube(bm, size=1); xform(bm, scale=size)
    me = bpy.data.meshes.new('Bounds'); bm.to_mesh(me); bm.free()
    bo = bpy.data.objects.new('Bounds', me); bpy.context.collection.objects.link(bo); me.materials.append(MAT['Bounds'])
    objs.append(bo)
    bpy.ops.object.select_all(action='DESELECT')
    for o in objs: o.select_set(True)
    bpy.ops.wm.obj_export(filepath=OUT + name + '.obj', export_selected_objects=True, export_materials=True,
                          up_axis='Y', forward_axis='NEGATIVE_Z', apply_modifiers=True)
    print(f'{name:22s} {part:11s} {tris:6d} tris  factor {f}')
    for o in objs: o.data.transform(Matrix.Translation(AT[part]))  # back on the rig for previews
    if HIDDEN is None:
        HIDDEN = bpy.data.collections.new('lib'); bpy.context.scene.collection.children.link(HIDDEN); HIDDEN.hide_render = True
    for o in objs:
        for c in o.users_collection: c.objects.unlink(o)
        HIDDEN.objects.link(o)
    LIB[name] = objs
    CUR = []

# ---------------------------------------------------------------- head pieces (head centre z=1.4, top z=2.0)

H = 1.4

def gear_cap():
    """A soft flat cap, puffed forward, with a short curved peak and a button."""
    prof = []
    for k in range(7):
        t = k / 6
        z = H + 0.42 + 0.36 * math.sin(t * math.pi / 2) ** 0.8
        r = 0.72 * (1 + 0.1 * math.sin(t * math.pi)) * math.cos(t * math.pi / 2) ** 0.55 + 0.01
        prof.append((z, r, r * 0.98))
    lathe('Main', prof, n=4.5, thick=0.05, cap_top=True, loc=(0, 0.06, 0))
    # Peak: a curved half-disc over the brow.
    bm = bmesh.new(); rows = []
    for j in range(4):
        rr = 0.58 + 0.36 * j / 3; row = []
        for i in range(13):
            a = math.radians(20 + 140 * i / 12)
            row.append(bm.verts.new((math.cos(a) * rr * 1.05, math.sin(a) * rr * 0.9 + 0.08, H + 0.46 - 0.12 * (j / 3) ** 1.5)))
        rows.append(row)
    for j in range(3):
        for i in range(12):
            bm.faces.new((rows[j][i], rows[j][i + 1], rows[j + 1][i + 1], rows[j + 1][i]))
    make(bm, 'Main', thick=0.06)
    ball('Band', 0.07, (0, 0.06, H + 0.8), squash=(1, 1, 0.6))
    lathe('Band', [(H + 0.4, 0.73, 0.73), (H + 0.5, 0.74, 0.74)], n=5, thick=0.03, sub=1)
    finish('gear_cap', 'Head')

def gear_strawhat():
    """Wide floppy straw hat: wavy drooping brim, pinched crown, woven ridges, band."""
    def droop(a, k):
        return -0.16 * (k / 4) ** 1.6 + 0.05 * math.sin(a * 5) * (k / 4)
    brim = [(H + 0.52, 0.62 + 0.21 * k, 0.62 + 0.21 * k) for k in range(5)]
    lathe('Straw', brim, nu=40, wave=droop, thick=0.06)
    crown = []
    for k in range(6):
        t = k / 5
        crown.append((H + 0.5 + 0.5 * t, 0.72 - 0.1 * t ** 2, 0.7 - 0.1 * t ** 2))
    lathe('Straw', crown, nu=32, n=4, thick=0.05, cap_top=True,
          wave=lambda a, k: (-0.08 * math.cos(a - math.pi / 2) ** 2 if k == 5 else 0))
    for z in (0.75, 0.88):
        lathe('StrawDark', [(H + z, 0.715, 0.695), (H + z + 0.025, 0.715, 0.695)], n=4, nu=32, thick=0.012, sub=1)
    lathe('Band', [(H + 0.53, 0.735, 0.715), (H + 0.66, 0.725, 0.705)], n=4, nu=32, thick=0.03, sub=1)
    finish('gear_strawhat', 'Head')

def gear_widehat():
    """A tall wide-brimmed hat (Curio Dealer, merchants): sides turned up a little,
    a dented crown and a band."""
    brim = [(H + 0.52, 0.62 + 0.17 * k, 0.62 + 0.15 * k) for k in range(5)]
    lathe('Main', brim, nu=36, thick=0.06,
          wave=lambda a, k: 0.12 * (k / 4) ** 2 * abs(math.cos(a)) - 0.05 * (k / 4) ** 2 * max(0, math.sin(a)))
    crown = []
    for k in range(7):
        t = k / 6
        crown.append((H + 0.5 + 0.72 * t, 0.7 - 0.08 * t, 0.68 - 0.12 * t))
    lathe('Main', crown, nu=32, n=4.5, thick=0.05, cap_top=True,
          wave=lambda a, k: (-0.1 * max(0, math.sin(a)) ** 2 if k == 6 else 0))
    lathe('Trim', [(H + 0.54, 0.715, 0.695), (H + 0.72, 0.705, 0.68)], n=4.5, nu=32, thick=0.03, sub=1)
    finish('gear_widehat', 'Head')

def gear_hood():
    """A deep hood: a rounded shell over the head, open at the face, with a soft
    point at the back and a cowl down onto the shoulders."""
    bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=28, v_segments=16, radius=1)
    xform(bm, loc=(0, -0.06, H + 0.05), scale=(0.92, 0.94, 0.94))
    face = [v for v in bm.verts if v.co.y > 0.2 and -0.62 + H < v.co.z < H + 0.62 and abs(v.co.x) < 0.58]
    bmesh.ops.delete(bm, geom=face, context='VERTS')
    bottom = [v for v in bm.verts if v.co.z < H - 0.55]
    bmesh.ops.delete(bm, geom=bottom, context='VERTS')
    for v in bm.verts:  # a soft peak, up and back
        if v.co.z > H + 0.5 and v.co.y < 0:
            v.co.z += 0.18 * (v.co.z - H - 0.5) / 0.4 * (-v.co.y / 0.8)
            v.co.y -= 0.12 * (v.co.z - H - 0.5) / 0.4
    make(bm, 'Main', sub=1, thick=0.08)
    # Cowl: drapes from the neck onto the shoulders.
    lathe('Main', [(0.62, 1.02, 0.6), (0.78, 0.92, 0.56), (0.95, 0.74, 0.62)], n=3.2, nu=32, thick=0.07)
    finish('gear_hood', 'Head')

def gear_goggles():
    """Work goggles pushed up on the forehead: a strap round the head, two rounded
    brass frames with lenses."""
    lathe('Strap', [(H + 0.12, 0.635, 0.635), (H + 0.3, 0.635, 0.635)], n=4.5, nu=36, thick=0.04, sub=1)
    for sx in (-1, 1):
        x = sx * 0.27
        rot = (math.radians(90 - 12), 0, 0)
        torus('Brass', 0.19, 0.055, loc=(x, 0.69, H + 0.24), rot=rot, scale=(1.1, 1, 1), nu=24, nv=8)
        cyl('Lens', 0.18, 0.05, loc=(x, 0.67, H + 0.24), rot=rot, sides=20, bevel=0.3)
        cyl('LeatherDark', 0.24, 0.12, loc=(x, 0.62, H + 0.24), rot=rot, sides=20, bevel=0.3)
    rbox('Brass', (0.18, 0.08, 0.07), loc=(0, 0.66, H + 0.24), bevel=0.3, sub=1)
    finish('gear_goggles', 'Head')

def gear_helmet():
    """Miner's helmet: a domed shell with a rim and a glowing lamp at the front."""
    prof = []
    for k in range(7):
        t = k / 6
        prof.append((H + 0.3 + 0.48 * math.sin(t * math.pi / 2), 0.76 * math.cos(t * math.pi / 2) ** 0.6 + 0.01, 0.76 * math.cos(t * math.pi / 2) ** 0.6 + 0.01))
    lathe('Main', prof, n=4, thick=0.06, cap_top=True)
    lathe('Main', [(H + 0.28, 0.78, 0.78), (H + 0.3, 0.94, 0.9)], n=4, nu=28, thick=0.05)
    lathe('Trim', [(H + 0.62, 0.72, 0.72), (H + 0.68, 0.69, 0.69)], n=4, nu=28, thick=0.03, sub=1)
    cyl('Brass', 0.17, 0.16, loc=(0, 0.74, H + 0.55), rot=(math.radians(80), 0, 0), sides=20)
    cyl('LampGlow', 0.13, 0.04, loc=(0, 0.83, H + 0.56), rot=(math.radians(80), 0, 0), sides=20, bevel=0.4)
    finish('gear_helmet', 'Head')

# ---------------------------------------------------------------- torso pieces (UpperTorso: x +-1, y +-0.5, z +-0.8)

def gear_scarf():
    """A neckerchief knotted at the throat with a brass slide, its point on the chest."""
    lathe('Main', [(0.72, 0.62, 0.48), (0.86, 0.6, 0.46), (0.97, 0.52, 0.42)], n=3, nu=32, thick=0.08)
    bm = bmesh.new()
    pts = [(-0.5, 0.53, 0.82), (0.5, 0.53, 0.82), (0, 0.56, 0.18)]
    vs = [bm.verts.new(p) for p in pts]
    bm.faces.new(vs)
    bmesh.ops.subdivide_edges(bm, edges=bm.edges[:], cuts=3, use_grid_fill=True)
    for v in bm.verts:
        v.co.y += 0.05 * math.sin(math.pi * min(1, (0.82 - v.co.z) / 0.64))
    make(bm, 'Main', thick=0.05)
    ball('Main', 0.14, (0, 0.6, 0.74), squash=(1.2, 0.8, 1))
    rbox('Brass', (0.16, 0.06, 0.14), loc=(0, 0.7, 0.72), bevel=0.25, sub=1)
    finish('gear_scarf', 'UpperTorso')

def satchel_strap():
    front = [(0.62, 0.53, 0.82), (0.1, 0.535, 0.25), (-0.45, 0.535, -0.3), (-0.75, 0.53, -0.62)]
    top = [(0.62, -0.53, 0.82), (0.62, -0.3, 0.86), (0.62, 0.3, 0.86), (0.62, 0.53, 0.82)]
    back = [(-0.75, -0.53, -0.62), (-0.45, -0.535, -0.3), (0.1, -0.535, 0.25), (0.62, -0.53, 0.82)]
    up = lambda p: (0, 0, 1) if p.z > 0.84 else torso_n(p)
    strap('Strap', front, normal=torso_n)
    strap('Strap', top, normal=up)
    strap('Strap', back, normal=torso_n)

def gear_satchel():
    """A shoulder satchel: strap from the right shoulder across the chest and back,
    a soft leather bag at the left hip with a flap and a brass buckle."""
    satchel_strap()
    rbox('Leather', (0.7, 0.32, 0.6), loc=(-0.72, 0.68, -0.92), bevel=0.35)
    panel('LeatherDark', [(-1.04, -0.78), (-0.4, -0.78), (-0.38, -0.6), (-1.06, -0.6)], 0.05, 0.84, bulge=0.02, grid=4)
    bm = bmesh.new()
    rows = []
    for j in range(5):
        t = j / 4; row = []
        for i in range(7):
            u = i / 6
            row.append(bm.verts.new((-1.08 + 0.72 * u, 0.62 + 0.24 * math.sin(math.pi / 2 * t), -0.6 - 0.32 * t * (1 - 0.15 * math.sin(math.pi * u)) + 0.08 * (1 - t))))
        rows.append(row)
    for j in range(4):
        for i in range(6):
            bm.faces.new((rows[j][i], rows[j][i + 1], rows[j + 1][i + 1], rows[j + 1][i]))
    make(bm, 'LeatherDark', thick=0.05)
    buckle((-0.72, 0.87, -0.9))
    finish('gear_satchel', 'UpperTorso')

def gear_scroll():
    """A rolled map tucked at the right hip, tied with a red ribbon."""
    rot = (0, math.radians(90 - 25), 0)
    cyl('Paper', 0.14, 0.85, loc=(0.78, 0.62, -0.82), rot=rot, sides=18, bevel=0.2)
    for d in (-0.38, 0.38):
        c = math.cos(math.radians(25)); s = math.sin(math.radians(25))
        torus('Paper', 0.11, 0.04, loc=(0.78 + d * c, 0.62, -0.82 + d * s), rot=(0, math.radians(90 - 25), 0), nu=16, nv=6)
    torus('Ribbon', 0.15, 0.035, loc=(0.78, 0.62, -0.82), rot=rot, nu=18, nv=6)
    finish('gear_scroll', 'UpperTorso')

def gear_belt():
    """A plain leather belt round the waist with a brass buckle."""
    lathe('Strap', [(-0.82, 1.04, 0.54), (-0.66, 1.04, 0.54)], n=6, nu=40, thick=0.05, sub=1)
    rbox('Brass', (0.26, 0.06, 0.22), loc=(0, 0.585, -0.74), bevel=0.25, sub=1)
    rbox('Strap', (0.12, 0.05, 0.16), loc=(0, 0.62, -0.74), bevel=0.25, sub=1)
    finish('gear_belt', 'UpperTorso')

def apron_straps(role):
    for sx in (-1, 1):
        strap(role, [(sx * 0.48, 0.55, 0.55), (sx * 0.52, 0.55, 0.78), (sx * 0.56, 0.2, 0.87), (sx * 0.58, -0.2, 0.87),
                     (sx * 0.6, -0.53, 0.7), (sx * 0.2, -0.535, -0.6)],
              w=0.14, normal=lambda p: (0, 0, 1) if abs(p.y) < 0.45 else torso_n(p))

def gear_apron_bib():
    """Farmer's bib apron: wide cloth panel from chest to knees with a big front
    pocket (recoloured), straps over the shoulders and a waist tie."""
    panel('Main', [(-0.82, -2.05), (0.82, -2.05), (0.5, 0.58), (-0.5, 0.58)], 0.05, 0.56, bulge=0.06, grid=8)
    panel('Pocket', [(-0.5, -1.35), (0.5, -1.35), (0.48, -0.75), (-0.48, -0.75)], 0.05, 0.62, bulge=0.03, grid=4)
    apron_straps('Strap')
    for sx in (-1, 1):
        buckle((sx * 0.46, 0.62, 0.5), s=0.12)
    lathe('Main', [(-0.78, 1.03, 0.535), (-0.66, 1.03, 0.535)], n=6, nu=40, thick=0.04, sub=1)
    finish('gear_apron_bib', 'UpperTorso')

def gear_apron_leather():
    """Blacksmith's leather apron: heavy panel to the knees, rivets, shoulder straps
    and a belt with a buckle."""
    panel('Leather', [(-0.78, -2.1), (0.78, -2.1), (0.52, 0.66), (-0.52, 0.66)], 0.06, 0.56, bulge=0.05, grid=8)
    panel('LeatherDark', [(-0.46, -1.45), (0.46, -1.45), (0.44, -0.95), (-0.44, -0.95)], 0.05, 0.62, bulge=0.02, grid=4)
    apron_straps('Strap')
    for sx in (-1, 1):
        ball('Brass', 0.055, (sx * 0.47, 0.63, 0.58), squash=(1, 0.6, 1))
        for z in (-1.0, -1.4):
            ball('Brass', 0.04, (sx * 0.4, 0.665, z), squash=(1, 0.6, 1))
    lathe('Strap', [(-0.84, 1.05, 0.56), (-0.68, 1.05, 0.56)], n=6, nu=40, thick=0.05, sub=1)
    rbox('Brass', (0.26, 0.06, 0.22), loc=(0, 0.66, -0.76), bevel=0.25, sub=1)
    finish('gear_apron_leather', 'UpperTorso')

def gear_hammer():
    """A smith's hammer through a belt loop at the left hip."""
    x, y = -0.9, 0.66
    cyl('Wood', 0.07, 1.0, loc=(x, y, -1.05), rot=(0, math.radians(-6), 0), sides=12)
    rbox('Iron', (0.5, 0.22, 0.22), loc=(x + 0.03, y, -0.5), bevel=0.25, sub=1)
    cyl('Iron', 0.12, 0.08, loc=(x + 0.3, y, -0.5), rot=(0, math.radians(90), 0), sides=12)
    torus('Strap', 0.1, 0.04, loc=(x + 0.02, y, -0.76), nu=16, nv=6)
    finish('gear_hammer', 'UpperTorso')

def gear_tank():
    """A brass diving tank on the back: dome ends, a valve and a hose over the shoulder,
    a harness with a chest strap and buckle."""
    prof = [(-0.75, 0.0, 0.0), (-0.72, 0.22, 0.22), (-0.62, 0.36, 0.36), (0.45, 0.38, 0.38), (0.62, 0.3, 0.3), (0.72, 0.14, 0.14), (0.74, 0.0, 0.0)]
    lathe('Main', [(z, rx, ry) for z, rx, ry in prof[1:-1]], nu=24, cap_top=True, cap_bot=True, loc=(-0.25, -0.95, 0.05))
    for z in (-0.35, 0.3):
        torus('Strap', 0.39, 0.04, loc=(-0.25, -0.95, z), nu=24, nv=6)
    cyl('Iron', 0.07, 0.2, loc=(-0.25, -0.95, 0.85), sides=12)
    torus('Iron', 0.09, 0.03, loc=(-0.25, -0.95, 0.95), rot=(math.radians(90), 0, 0), nu=14, nv=6)
    tube('LeatherDark', [(-0.25, -0.95, 0.95), (0.0, -0.8, 1.15), (0.5, -0.3, 1.05), (0.72, 0.3, 0.9), (0.6, 0.62, 0.6)], r=0.06, sides=8)
    for sx in (-1, 1):
        strap('Strap', [(sx * 0.5, 0.54, 0.1), (sx * 0.52, 0.54, 0.78), (sx * 0.55, 0.0, 0.88), (sx * 0.55, -0.54, 0.75)],
              w=0.14, normal=lambda p: (0, 0, 1) if abs(p.y) < 0.45 else torso_n(p))
    strap('Strap', [(-0.75, 0.545, 0.1), (0.75, 0.545, 0.1)], w=0.13, normal=torso_n)
    buckle((0, 0.6, 0.1), s=0.18)
    finish('gear_tank', 'UpperTorso')

def gear_rope():
    """A coil of rope hung at the left hip."""
    rng = random.Random(4)
    for k in range(4):
        torus('Rope', 0.3 - 0.015 * k, 0.05, loc=(-0.68, 0.6 + 0.03 * k, -1.0 - 0.02 * k),
              rot=(math.radians(90 + rng.uniform(-10, 10)), math.radians(rng.uniform(-8, 8)), 0), nu=28, nv=8)
    tube('Rope', [(-0.6, 0.66, -1.28), (-0.56, 0.68, -1.48), (-0.6, 0.7, -1.62)], r=0.045)
    rbox('Strap', (0.12, 0.08, 0.3), loc=(-0.68, 0.6, -0.74), bevel=0.3, sub=1)
    finish('gear_rope', 'UpperTorso')

def gear_basket():
    """A woven basket worn on the back: ribs and rows of wicker, a thick rim and
    shoulder straps."""
    c = V((0, -1.02, 0.0))
    for k in range(7):
        z = -0.55 + 0.18 * k
        r = 0.55 + 0.1 * (k / 6)
        torus('Wicker' if k % 2 == 0 else 'WickerDark', r, 0.07, loc=(c.x, c.y, c.z + z), scale=(1.1, 0.75, 1), nu=28, nv=6)
    lathe('WickerDark', [(-0.62, 0.5, 0.36), (0.55, 0.62, 0.45)], nu=28, thick=0.05, cap_bot=True, loc=tuple(c), sub=1)
    for i in range(14):
        a = 2 * math.pi * i / 14
        x0, y0 = math.cos(a) * 0.57 * 1.1, math.sin(a) * 0.57 * 0.75
        x1, y1 = math.cos(a) * 0.68 * 1.1, math.sin(a) * 0.68 * 0.75
        tube('WickerDark', [(c.x + x0, c.y + y0, c.z - 0.6), (c.x + x1, c.y + y1, c.z + 0.6)], r=0.035, sides=6)
    torus('Band', 0.69, 0.08, loc=(c.x, c.y, c.z + 0.66), scale=(1.1, 0.75, 1), nu=32, nv=8)
    for sx in (-1, 1):
        strap('Strap', [(sx * 0.45, 0.54, -0.2), (sx * 0.5, 0.54, 0.78), (sx * 0.52, 0.0, 0.88), (sx * 0.52, -0.55, 0.6)],
              w=0.14, normal=lambda p: (0, 0, 1) if abs(p.y) < 0.45 else torso_n(p))
    finish('gear_basket', 'UpperTorso')

def gear_pack():
    """A traveller's backpack: soft canvas bag, leather flap and buckles, a bedroll on top."""
    rbox('Canvas', (1.3, 0.62, 1.3), loc=(0, -0.86, -0.05), bevel=0.3)
    panel('Leather', [(-0.62, 0.0), (0.62, 0.0), (0.64, 0.62), (-0.64, 0.62)], 0.05, -1.18, bulge=-0.04, grid=5)
    rbox('Leather', (0.9, 0.2, 0.42), loc=(0, -1.18, -0.42), bevel=0.35)
    for sx in (-1, 1):
        buckle((sx * 0.3, -1.22, 0.05), s=0.13)
        strap('Strap', [(sx * 0.48, 0.54, -0.3), (sx * 0.5, 0.54, 0.78), (sx * 0.52, 0.0, 0.88), (sx * 0.52, -0.56, 0.6)],
              w=0.14, normal=lambda p: (0, 0, 1) if abs(p.y) < 0.45 else torso_n(p))
    cyl('Roll', 0.24, 1.5, loc=(0, -0.86, 0.82), rot=(0, math.radians(90), 0), sides=18, bevel=0.3)
    for x in (-0.45, 0.45):
        torus('Strap', 0.25, 0.035, loc=(x, -0.86, 0.82), rot=(0, math.radians(90), 0), nu=18, nv=6)
    finish('gear_pack', 'UpperTorso')

def gear_quiver():
    """A hunter's quiver across the back, arrows with white fletching, a strap over
    the chest."""
    a = math.radians(-28)
    d = V((math.sin(-a), 0, math.cos(a)))
    base = V((0.25, -0.82, -0.55))
    lathe('Leather', [(-0.65, 0.2, 0.18), (0.6, 0.24, 0.2)], nu=18, thick=0.04, cap_bot=True, loc=tuple(base + d * 0.6), rot=(0, a, 0))
    torus('LeatherDark', 0.25, 0.045, loc=tuple(base + d * 1.2), rot=(0, a, 0), scale=(1, 0.85, 1), nu=18, nv=6)
    for i, (ox, oy) in enumerate(((-0.08, 0.04), (0.08, -0.03), (0.0, 0.08))):
        tip = base + d * (1.45 + 0.05 * i) + V((ox, oy, 0))
        tube('Wood', [tuple(tip - d * 0.6), tuple(tip)], r=0.025, sides=6, sub=0)
        for k in range(3):
            r = math.radians(120 * k)
            off = V((math.cos(r) * 0.07, math.sin(r) * 0.07, 0))
            rbox('Fletch', (0.02, 0.1, 0.22), loc=tuple(tip - d * 0.12 + off), rot=(0, a, r + math.pi / 2), bevel=0.3, sub=1)
    strap('Strap', [(-0.62, 0.53, 0.82), (-0.1, 0.535, 0.25), (0.45, 0.535, -0.3), (0.75, 0.53, -0.62)], normal=torso_n)
    strap('Strap', [(-0.62, -0.53, 0.82), (-0.62, 0.0, 0.88), (-0.62, 0.53, 0.82)], normal=lambda p: (0, 0, 1) if abs(p.y) < 0.45 else torso_n(p))
    finish('gear_quiver', 'UpperTorso')

def capelet(length, flare):
    prof = [(0.98, 0.5, 0.38), (0.9, 0.78, 0.5), (0.8, 1.06, 0.58), (0.62, 1.15 + flare * 0.3, 0.63 + flare * 0.2)]
    z = 0.62
    for k in range(1, 4):
        z -= length / 3
        prof.append((z, 1.16 + flare * (0.3 + 0.2 * k), 0.64 + flare * (0.2 + 0.1 * k)))
    return list(reversed(prof))

def gear_cape():
    """A short shoulder cape with a stand-up collar and a gem clasp at the throat."""
    lathe('Main', capelet(0.55, 0.15), n=3.2, nu=40, thick=0.07,
          wave=lambda a, k: (0.05 * math.sin(a * 6) if k == 0 else 0))
    lathe('Main', [(0.86, 0.56, 0.42), (1.08, 0.6, 0.46)], n=3, nu=32, thick=0.06,
          az=(110, 430), sub=2)
    rbox('Brass', (0.26, 0.08, 0.26), loc=(0, 0.66, 0.78), rot=(0, math.radians(45), 0), bevel=0.25, sub=1)
    ball('Gem', 0.1, (0, 0.71, 0.78), squash=(1, 0.6, 1), sub=0)
    finish('gear_cape', 'UpperTorso')

def gear_mantle():
    """A dark mantle (Reaper, Vault Keeper, hermits): layered shoulder guards over a
    cape that falls to the knees at the back, and a gem clasp."""
    lathe('Main', capelet(0.4, 0.2), n=3.4, nu=40, thick=0.08)
    for sx in (-1, 1):
        for k, (dz, s) in enumerate(((0.0, 1.0), (-0.18, 0.88))):
            lathe('Main', [(0.45 + dz, 0.5 * s, 0.6 * s), (0.72 + dz, 0.42 * s, 0.52 * s), (0.85 + dz, 0.2 * s, 0.28 * s)],
                  nu=20, thick=0.06, cap_top=True, loc=(sx * 0.98, 0, 0), rot=(0, sx * math.radians(18), 0))
        lathe('Trim', [(0.44, 0.52, 0.62), (0.5, 0.52, 0.62)], nu=20, thick=0.03, loc=(sx * 0.98, 0, 0), rot=(0, sx * math.radians(18), 0), sub=1)
    panel('Main', [(-1.0, -2.3), (1.0, -2.3), (0.95, 0.6), (-0.95, 0.6)], 0.06, -0.6, bulge=-0.1, grid=8)
    rbox('Trim', (0.26, 0.08, 0.26), loc=(0, 0.66, 0.78), rot=(0, math.radians(45), 0), bevel=0.25, sub=1)
    ball('Gem', 0.1, (0, 0.71, 0.78), squash=(1, 0.6, 1), sub=0)
    finish('gear_mantle', 'UpperTorso')

PIECES = [gear_cap, gear_strawhat, gear_widehat, gear_hood, gear_goggles, gear_helmet,
          gear_scarf, gear_satchel, gear_scroll, gear_belt, gear_apron_bib, gear_apron_leather,
          gear_hammer, gear_tank, gear_rope, gear_basket, gear_pack, gear_quiver, gear_cape, gear_mantle]
for fn in PIECES:
    fn()

# ---------------------------------------------------------------- preview: six outfits on blocky avatars

if PREVIEW:
    SKIN = (246, 204, 48)
    OUTFITS = [  # name, shirt, pants, pieces {name: {role: colour}}
        ('Quest Master', (176, 82, 52), (98, 64, 40), {'gear_cap': {'Main': (196, 160, 104)}, 'gear_scarf': {'Main': (168, 42, 36)}, 'gear_satchel': {}, 'gear_scroll': {}, 'gear_belt': {}}),
        ('Farmer', (86, 134, 62), (98, 64, 40), {'gear_strawhat': {}, 'gear_apron_bib': {'Main': (214, 186, 130)}, 'gear_basket': {}}),
        ('Blacksmith', (82, 56, 40), (110, 110, 112), {'gear_goggles': {'Lens': (60, 40, 30)}, 'gear_apron_leather': {}, 'gear_hammer': {}}),
        ('Pearl Diver', (40, 128, 128), (40, 48, 80), {'gear_goggles': {'Lens': (70, 190, 190)}, 'gear_tank': {'Main': (214, 172, 86)}, 'gear_rope': {}}),
        ('Curio Dealer', (110, 52, 140), (98, 64, 40), {'gear_widehat': {'Main': (112, 50, 140)}, 'gear_cape': {'Main': (112, 50, 140), 'Gem': (80, 210, 200)}, 'gear_satchel': {}}),
        ('Reaper', (48, 44, 50), (40, 38, 44), {'gear_hood': {'Main': (52, 48, 54)}, 'gear_mantle': {'Main': (52, 48, 54), 'Gem': (160, 90, 220)}}),
    ]
    import mathutils
    def body_box(size, loc, rgb, name):
        bm = bmesh.new(); bmesh.ops.create_cube(bm, size=1); xform(bm, loc=loc, scale=size)
        bmesh.ops.bevel(bm, geom=bm.edges[:], offset=0.05, segments=2, affect='EDGES')
        me = bpy.data.meshes.new(name); bm.to_mesh(me); bm.free()
        for p in me.polygons: p.use_smooth = True
        o = bpy.data.objects.new(name, me); bpy.context.collection.objects.link(o)
        me.materials.append(mat(name + str(rgb), rgb)); return o
    def avatar(off, shirt, pants):
        objs = [body_box((2, 1, 1.6), (0, 0, 0), shirt, 'Torso'), body_box((2, 1, 0.4), (0, 0, -1.0), pants, 'Hips'),
                body_box((1.2, 1.2, 1.2), (0, 0, 1.4), SKIN, 'Head')]
        for sx in (-1, 1):
            objs.append(body_box((1, 1, 1.2), (sx * 1.5, 0, 0.2), shirt, 'Arm'))
            objs.append(body_box((1, 1, 0.8), (sx * 1.5, 0, -0.8), SKIN, 'Hand'))
            objs.append(body_box((1, 1, 2), (sx * 0.5, 0, -2.2), pants, 'Leg'))
        for sx in (-1, 1):
            objs.append(body_box((0.1, 0.04, 0.16), (sx * 0.2, 0.6, 1.5), (30, 30, 30), 'Eye'))
        objs.append(body_box((0.36, 0.04, 0.06), (0, 0.6, 1.18), (30, 30, 30), 'Mouth'))
        for o in objs: o.location = off
    for i, (name, shirt, pants, gear) in enumerate(OUTFITS):
        off = V((5.0 - (i % 3) * 5.0, 0, -(i // 3) * 6.4))
        avatar(off, shirt, pants)
        for g, cols in gear.items():
            for o in LIB[g]:
                if o.name.startswith('Bounds'): continue
                c = o.copy(); c.data = o.data.copy(); c.location = off
                bpy.context.scene.collection.objects.link(c)
                if o.name.split('.')[0] in cols:
                    c.data.materials[0] = mat(f'{g}_{o.name}_{i}', cols[o.name.split('.')[0]])
    cam = bpy.data.cameras.new('c'); cam.type = 'ORTHO'; cam.ortho_scale = 17.5
    co = bpy.data.objects.new('c', cam); bpy.context.scene.collection.objects.link(co)
    co.location = (14, 36, 5)
    tg = bpy.data.objects.new('t', None); tg.location = (0, 0, -2.6); bpy.context.scene.collection.objects.link(tg)
    tc = co.constraints.new('TRACK_TO'); tc.target = tg; tc.track_axis = 'TRACK_NEGATIVE_Z'; tc.up_axis = 'UP_Y'
    bpy.context.scene.camera = co
    for e, rot in ((3.2, (50, 10, 150)), (1.2, (60, 0, -30))):
        l = bpy.data.lights.new('s', 'SUN'); l.energy = e; l.angle = 0.3
        lo = bpy.data.objects.new('s', l); lo.rotation_euler = tuple(math.radians(x) for x in rot)
        bpy.context.scene.collection.objects.link(lo)
    w = bpy.data.worlds.new('w'); w.use_nodes = True
    w.node_tree.nodes['Background'].inputs[0].default_value = (0.32, 0.32, 0.34, 1)
    bpy.context.scene.world = w
    s = bpy.context.scene; s.render.engine = 'CYCLES'; s.cycles.samples = int(os.environ.get('SAMPLES', '24'))
    s.view_settings.view_transform = 'Standard'
    s.render.resolution_x = 1500; s.render.resolution_y = 1150
    s.render.filepath = '/tmp/models/gear9.png'; bpy.ops.render.render(write_still=True)
    co.location = (-14, -36, 5)  # and from behind: packs, tanks, baskets, capes
    s.render.filepath = '/tmp/models/gear9-back.png'; bpy.ops.render.render(write_still=True)
