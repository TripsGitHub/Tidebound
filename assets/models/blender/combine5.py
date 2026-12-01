# Set 5 and 6: combines /tmp/models/out5/*.obj (set5.py) into relics.obj, imported into
# (SRC=/tmp/models/out6 DEST=/tmp/models/items6.obj for set 6), imported into
# Studio on its own next to the main models (see README).
import bpy, glob, os, math
SRC = os.environ.get('SRC', '/tmp/models/out5')
DEST = os.environ.get('DEST', '/tmp/models/relics.obj')
bpy.ops.wm.read_factory_settings(use_empty=True)
files = sorted(glob.glob(SRC + '/*.obj'))
seen = set(); i = 0
for f in files:
    name = os.path.splitext(os.path.basename(f))[0]
    if name in seen: continue
    seen.add(name)
    before = set(bpy.data.objects)
    bpy.ops.wm.obj_import(filepath=f, up_axis='Y', forward_axis='NEGATIVE_Z')
    new = [o for o in bpy.data.objects if o not in before]
    gx, gy = (i % 6) * 30, (i // 6) * 30
    for o in new:
        o.name = f"{name}__{o.name.split('.')[0]}"
        o.location.x += gx; o.location.y += gy
    i += 1
# Roblox gives each MeshPart one colour, so split any object that uses several materials.
for o in list(bpy.data.objects):
    if len(o.data.materials) > 1:
        bpy.ops.object.select_all(action='DESELECT'); o.select_set(True); bpy.context.view_layer.objects.active = o
        base = o.name
        bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.separate(type='MATERIAL'); bpy.ops.object.mode_set(mode='OBJECT')
        for p in [x for x in bpy.data.objects if x.name == base or x.name.startswith(base + '.')]:
            used = {p.data.materials[poly.material_index].name for poly in p.data.polygons} if p.data.polygons else set()
            mname = sorted(used)[0] if used else 'x'
            import re; p.name = base + '_' + re.sub(r'\.\d+$', '', mname)
for o in bpy.data.objects:
    # drop unused material slots so each part carries exactly one colour
    used = {poly.material_index for poly in o.data.polygons}
    for idx in reversed(range(len(o.data.materials))):
        if idx not in used:
            o.active_material_index = idx
            bpy.context.view_layer.objects.active = o
            bpy.ops.object.material_slot_remove()
bpy.ops.object.select_all(action='SELECT')
for o in bpy.data.objects:
    if o.type=='MESH': o.data.name = o.name
bpy.ops.wm.obj_export(filepath=DEST, export_materials=True, up_axis='Y', forward_axis='NEGATIVE_Z', export_object_groups=True)
print("MODELS", i, sorted(o.name for o in bpy.data.objects))
# Newer Blender writes groups as "<object>_<mesh>"; the game wants just the object name.
path = '/tmp/models/relics.obj'
lines = open(path).read().split('\n')
for i, l in enumerate(lines):
    if l.startswith('g '):
        g = l[2:]; h = (len(g) - 1) // 2
        if len(g) % 2 == 1 and g[:h] == g[h + 1:] and g[h] == '_':
            lines[i] = 'g ' + g[:h]
# Blender numbers repeated names (Leg, Leg.001, ...); the game wants them all called "Leg".
import re as _re
for i, l in enumerate(lines):
    if l.startswith('g '):
        lines[i] = _re.sub(r'\.\d+$', '', l)
open(path, 'w').write('\n'.join(lines))
# Blender writes groups as object_mesh ("a__B_a__B"); keep one copy of the name.
import re
txt = open(DEST).read()
open(DEST, 'w').write(re.sub(r'^g ([A-Za-z0-9_]+__[A-Za-z0-9_]+?)_\1$', r'g \1', txt, flags=re.M))
