# Tribe Totem design. Writes src/shared/TotemModel.lua (the parts the game builds) and,
# with `render`, docs/previews/totem/totem.png (a preview drawn from the same parts).
#   python3 docs/previews/totem/totem.py          -> regenerate the Lua module
#   python3 docs/previews/totem/totem.py render   -> also draw the preview (needs Pillow)
# Coordinates are studs: y from the ground up, the carved faces look toward -Z
# (Roblox's front). Shapes: Block, Ball, Cyl (a Roblox cylinder: its axis is X).
# rx, ry, rz in degrees, applied like CFrame.Angles.
import math, os, sys

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", "..", ".."))
SIZE = (7, 24, 7)
P = []

def add(shape, size, pos, rot=(0, 0, 0), col="wood"):
    P.append((shape, size, pos, rot, col))

def mirror(shape, size, pos, rot=(0, 0, 0), col="wood"):
    x, y, z = pos
    rx, ry, rz = rot
    add(shape, size, (x, y, z), (rx, ry, rz), col)
    add(shape, size, (-x, y, z), (rx, -ry, -rz), col)

def ring(y, d=4.7, h=0.55, col="tribe"):
    add("Cyl", (h, d, d), (0, y, 0), (0, 0, 90), col)

# Stone plinth with corner stones.
add("Block", (7, 1, 7), (0, 0.5, 0), col="stone")
add("Block", (5.8, 0.8, 5.8), (0, 1.4, 0), (0, 45, 0), "stone2")
for sx in (-1, 1):
    for sz in (-1, 1):
        add("Block", (1.3, 1.1, 1.3), (sx * 2.9, 1.3, sz * 2.9), (0, 20 * sx * sz, 0), "stone2")
# The pole runs up through every face.
add("Cyl", (20.0, 3.0, 3.0), (0, 11.8, 0), (0, 0, 90), "dark")

# Face 1: the bear, arms wrapped round the pole.
add("Block", (4.4, 5.0, 4.2), (0, 4.6, 0), col="wood")
add("Block", (4.6, 0.8, 1.0), (0, 6.35, -1.9), col="dark")
mirror("Block", (1.15, 0.85, 0.3), (1.0, 5.55, -2.15), col="ink")
mirror("Ball", (0.55, 0.55, 0.55), (1.0, 5.55, -2.3), col="bone")
add("Block", (1.0, 1.6, 1.0), (0, 4.6, -2.35), (-12, 0, 0), "light")
add("Block", (3.0, 0.95, 0.3), (0, 3.2, -2.15), col="ink")
for x in (-1.05, -0.35, 0.35, 1.05):
    add("Block", (0.42, 0.5, 0.2), (x, 3.45, -2.32), col="bone")
mirror("Block", (0.35, 1.5, 0.2), (1.75, 4.7, -2.15), col="tribe")
mirror("Block", (0.35, 1.1, 0.2), (1.35, 4.5, -2.15), col="tribe")
mirror("Block", (1.2, 1.2, 1.0), (1.85, 7.3, 0.2), (0, 0, -20), "dark")
mirror("Block", (0.9, 3.4, 1.3), (2.45, 3.7, -0.5), (0, 0, 6), "dark")
mirror("Block", (1.3, 0.8, 1.1), (1.75, 2.35, -2.2), col="light")
ring(7.55)

# Face 2: the owl, big round eyes and folded wings.
add("Block", (4.2, 4.8, 4.0), (0, 10.4, 0), col="light")
mirror("Cyl", (0.3, 2.15, 2.15), (1.0, 11.2, -2.02), (0, 90, 0), "tribe")
mirror("Ball", (1.7, 1.7, 1.0), (1.0, 11.2, -2.15), col="bone")
mirror("Ball", (0.75, 0.75, 0.5), (1.0, 11.2, -2.62), col="ink")
add("Block", (0.8, 1.5, 1.3), (0, 9.7, -2.25), (18, 0, 0), "bone")
mirror("Block", (2.3, 0.5, 0.45), (1.05, 12.55, -2.05), (0, 0, -16), "dark")
mirror("Block", (0.7, 4.0, 3.3), (2.4, 10.0, 0.2), (0, 0, 8), "dark")
mirror("Block", (0.75, 1.1, 3.35), (2.62, 8.35, 0.2), (0, 0, 8), "tribe")
for x in (-0.9, 0, 0.9):
    add("Block", (0.5, 0.5, 0.2), (x, 8.65, -2.05), (0, 0, 45), "dark")
ring(13.15)

# Face 3: the stern guardian, tongue out.
add("Block", (4.0, 4.6, 3.8), (0, 16.0, 0), col="wood")
add("Block", (4.2, 0.7, 0.9), (0, 17.45, -1.8), col="dark")
mirror("Block", (1.2, 0.5, 0.3), (0.95, 16.8, -1.95), col="ink")
mirror("Ball", (0.42, 0.42, 0.42), (0.95, 16.8, -2.1), col="bone")
add("Block", (0.8, 1.4, 0.8), (0, 16.0, -2.1), col="dark")
add("Block", (2.3, 1.2, 0.3), (0, 14.85, -1.95), col="ink")
add("Block", (1.0, 1.7, 0.3), (0, 14.15, -2.15), (-10, 0, 0), "tribe")
mirror("Block", (0.3, 2.6, 0.2), (1.6, 15.8, -1.95), col="tribe")
mirror("Block", (0.9, 1.6, 0.9), (2.2, 16.4, 0), (0, 0, -10), "light")
ring(18.6)

# Top: the thunderbird, wings spread, crest and a glowing crown.
add("Block", (3.4, 3.0, 3.4), (0, 20.5, 0), col="light")
mirror("Ball", (0.75, 0.75, 0.5), (0.95, 20.95, -1.72), col="ink")
add("Block", (3.6, 0.6, 1.0), (0, 21.85, -1.35), col="tribe")
add("Block", (1.0, 0.9, 2.4), (0, 20.35, -2.5), (-15, 0, 0), "bone")
add("Block", (0.9, 1.0, 0.7), (0, 19.75, -3.5), col="bone")
# Each wing: three broad feather planks fanned out, tribe-painted tips, a carved rib
# along the top and feathers hanging from the long one.
WINGS = ((5.6, 21.4, 24, 1.3), (4.8, 20.5, 8, 1.2), (4.0, 19.6, -9, 1.1))
for i, (L, y, a, h) in enumerate(WINGS):
    r = math.radians(a)
    cx = 1.5 + math.cos(r) * L / 2
    cy = y + math.sin(r) * L / 2
    z = 0.2 + i * 0.25
    mirror("Block", (L, h, 0.6), (round(cx, 2), round(cy, 2), z), (0, 0, a), ("dark", "wood", "light")[i])
    tx = 1.5 + math.cos(r) * (L - 0.55)
    ty = y + math.sin(r) * (L - 0.55)
    mirror("Block", (1.1, h + 0.05, 0.65), (round(tx, 2), round(ty, 2), z), (0, 0, a), "tribe")
    mx = 1.5 + math.cos(r) * (L * 0.45)
    my = y + math.sin(r) * (L * 0.45)
    mirror("Block", (0.35, h + 0.06, 0.66), (round(mx, 2), round(my, 2), z), (0, 0, a), "tribe")
r = math.radians(24)
rib = (1.5 + math.cos(r) * 2.8, 21.4 + math.sin(r) * 2.8 + 0.7)
mirror("Block", (5.4, 0.35, 0.7), (round(rib[0], 2), round(rib[1], 2), 0.2), (0, 0, 24), "ink")
for L, y, a, h in (WINGS[0], WINGS[2]):
    r = math.radians(a)
    tx = 1.5 + math.cos(r) * (L - 0.25)
    ty = y + math.sin(r) * (L - 0.25) - h / 2
    mirror("Block", (0.22, 1.6, 0.22), (round(tx, 2), round(ty - 0.8, 2), 0.3), col="ink")
    mirror("Ball", (0.4, 0.4, 0.4), (round(tx, 2), round(ty - 0.3, 2), 0.3), col="bone")
    mirror("Block", (0.14, 1.1, 0.5), (round(tx, 2), round(ty - 2.0, 2), 0.3), col="tribe")
for x, a in ((-0.8, 15), (0, 0), (0.8, -15)):
    add("Block", (0.5, 2.3, 0.35), (x, 23.0, 0.6), (0, 0, a), "tribe")
add("Ball", (1.3, 1.3, 1.3), (0, 23.3, -0.4), col="glow")


def lua():
    out = [
        "-- The Tribe Totem's carved parts. GENERATED by docs/previews/totem/totem.py: change the",
        "-- design there and re-run it (it also draws docs/previews/totem/totem.png).",
        "-- Each entry: shape, size, position (y from the ground, faces look toward -Z),",
        "-- rotation in degrees (CFrame.Angles order), colour key. \"tribe\" and \"glow\" take the",
        "-- tribe's colour.",
        "local TotemModel = {}",
        "",
        "TotemModel.SIZE = Vector3.new(%g, %g, %g)" % SIZE,
        "",
        "local V = Vector3.new",
        "TotemModel.PARTS = {",
    ]
    for shape, s, p, r, c in P:
        out.append('\t{ "%s", V(%g, %g, %g), V(%g, %g, %g), V(%g, %g, %g), "%s" },' % ((shape,) + tuple(s) + tuple(p) + tuple(r) + (c,)))
    out += [
        "}",
        "",
        "TotemModel.COLOURS = {",
        "\tdark = { Color3.fromRGB(86, 58, 38), Enum.Material.Wood },",
        "\twood = { Color3.fromRGB(140, 98, 60), Enum.Material.Wood },",
        "\tlight = { Color3.fromRGB(184, 140, 92), Enum.Material.Wood },",
        "\tstone = { Color3.fromRGB(96, 94, 90), Enum.Material.Slate },",
        "\tstone2 = { Color3.fromRGB(124, 120, 112), Enum.Material.Slate },",
        "\tbone = { Color3.fromRGB(236, 226, 200), Enum.Material.SmoothPlastic },",
        "\tink = { Color3.fromRGB(30, 24, 20), Enum.Material.SmoothPlastic },",
        "\ttribe = { nil, Enum.Material.SmoothPlastic },",
        "\tglow = { nil, Enum.Material.Neon },",
        "}",
        "",
        "local SHAPES = { Ball = Enum.PartType.Ball, Cyl = Enum.PartType.Cylinder, Block = Enum.PartType.Block }",
        "",
        "-- Builds the carved parts into parent, standing on `ground` (a CFrame at the foot of",
        "-- the totem), scaled by `scale`. Parts are anchored, can't collide and can be clicked",
        "-- (CanQuery) only when `query` is true. Returns the glowing crown.",
        "function TotemModel.build(parent: Instance, ground: CFrame, scale: number, colour: Color3, query: boolean?): BasePart?",
        "\tlocal crown",
        "\tfor _, e in TotemModel.PARTS do",
        "\t\tlocal look = TotemModel.COLOURS[e[5]]",
        "\t\tlocal p = Instance.new(\"Part\")",
        "\t\tp.Name = if e[5] == \"glow\" then \"Crown\" else \"Carving\"",
        "\t\tp.Shape = SHAPES[e[1]]",
        "\t\tp.Size = e[2] * scale",
        "\t\tp.CFrame = ground * CFrame.new(e[3] * scale) * CFrame.Angles(math.rad(e[4].X), math.rad(e[4].Y), math.rad(e[4].Z))",
        "\t\tp.Color = look[1] or colour",
        "\t\tp.Material = look[2]",
        "\t\tp.TopSurface = Enum.SurfaceType.Smooth",
        "\t\tp.BottomSurface = Enum.SurfaceType.Smooth",
        "\t\tp.Anchored = true",
        "\t\tp.CanCollide = false",
        "\t\tp.CanTouch = false",
        "\t\tp.CanQuery = query == true",
        "\t\tp.CastShadow = scale > 0.5",
        "\t\tp.Parent = parent",
        "\t\tif e[5] == \"glow\" then",
        "\t\t\tcrown = p",
        "\t\tend",
        "\tend",
        "\treturn crown",
        "end",
        "",
        "return TotemModel",
        "",
    ]
    path = os.path.join(ROOT, "src", "shared", "TotemModel.lua")
    open(path, "w").write("\n".join(out))
    print("wrote", path, len(P), "parts")


# ---------------------------------------------------------------- preview render
def rot(rx, ry, rz):
    a, b, c = (math.radians(v) for v in (rx, ry, rz))
    X = ((1, 0, 0), (0, math.cos(a), -math.sin(a)), (0, math.sin(a), math.cos(a)))
    Y = ((math.cos(b), 0, math.sin(b)), (0, 1, 0), (-math.sin(b), 0, math.cos(b)))
    Z = ((math.cos(c), -math.sin(c), 0), (math.sin(c), math.cos(c), 0), (0, 0, 1))
    mul = lambda A, B: tuple(tuple(sum(A[i][k] * B[k][j] for k in range(3)) for j in range(3)) for i in range(3))
    return mul(mul(X, Y), Z)

def apply(M, v):
    return tuple(sum(M[i][k] * v[k] for k in range(3)) for i in range(3))

def mesh(shape, s):
    hx, hy, hz = s[0] / 2, s[1] / 2, s[2] / 2
    faces = []
    if shape == "Block":
        v = [(x * hx, y * hy, z * hz) for x in (-1, 1) for y in (-1, 1) for z in (-1, 1)]
        for q in ((0, 1, 3, 2), (4, 6, 7, 5), (0, 4, 5, 1), (2, 3, 7, 6), (0, 2, 6, 4), (1, 5, 7, 3)):
            faces.append([v[i] for i in q])
    elif shape == "Cyl":
        n = 18
        ring_ = [(math.cos(2 * math.pi * i / n) * hy, math.sin(2 * math.pi * i / n) * hz) for i in range(n)]
        for i in range(n):
            a, b = ring_[i], ring_[(i + 1) % n]
            faces.append([(-hx, a[0], a[1]), (-hx, b[0], b[1]), (hx, b[0], b[1]), (hx, a[0], a[1])])
        faces.append([(hx, y, z) for y, z in ring_])
        faces.append([(-hx, y, z) for y, z in reversed(ring_)])
    else:
        n, m = 14, 8
        pt = lambda i, j: (math.cos(2 * math.pi * i / n) * math.sin(math.pi * j / m) * hx, math.cos(math.pi * j / m) * hy, math.sin(2 * math.pi * i / n) * math.sin(math.pi * j / m) * hz)
        for i in range(n):
            for j in range(m):
                faces.append([pt(i, j), pt(i + 1, j), pt(i + 1, j + 1), pt(i, j + 1)])
    return faces

def render(colour=(214, 64, 52), out="totem.png", azim=32, W=900, H=1200):
    from PIL import Image, ImageDraw, ImageFilter
    cols = {"dark": (86, 58, 38), "wood": (140, 98, 60), "light": (184, 140, 92), "stone": (96, 94, 90), "stone2": (124, 120, 112), "bone": (236, 226, 200), "ink": (30, 24, 20), "tribe": colour, "glow": colour}
    a = math.radians(azim)
    eye = (math.sin(a) * 40, 14, -math.cos(a) * 40)
    target = (0, 12, 0)
    sub = lambda p, q: tuple(p[i] - q[i] for i in range(3))
    dot = lambda p, q: sum(p[i] * q[i] for i in range(3))
    cross = lambda p, q: (p[1] * q[2] - p[2] * q[1], p[2] * q[0] - p[0] * q[2], p[0] * q[1] - p[1] * q[0])
    norm = lambda p: tuple(c / math.sqrt(dot(p, p)) for c in p)
    f = norm(sub(target, eye))
    right = norm(cross(f, (0, 1, 0)))
    up = cross(right, f)
    light = norm((-0.5, 0.8, -0.6))
    scale = 46
    tris = []
    for shape, s, p, r, c in P:
        M = rot(*r)
        for face in mesh(shape, s):
            w = [tuple(apply(M, v)[i] + p[i] for i in range(3)) for v in face]
            n = cross(sub(w[1], w[0]), sub(w[2], w[0]))
            if dot(n, n) < 1e-12:
                n = cross(sub(w[2], w[0]), sub(w[3 % len(w)], w[0]))
            n = norm(n)
            centre = tuple(sum(v[i] for v in w) / len(w) for i in range(3))
            if dot(n, sub(eye, centre)) <= 0:
                continue
            depth = dot(sub(centre, eye), f)
            shade = 0.5 + 0.6 * max(0, dot(n, light))
            base = cols[c]
            if c == "glow":
                shade = 1.25
            if c in ("bone", "tribe", "glow"):  # a little gloss on painted parts
                shade += 0.25 * max(0, dot(n, light)) ** 8
            rgb = tuple(min(255, int(ch * shade)) for ch in base)
            pts = []
            for v in w:
                d = sub(v, eye)
                z = dot(d, f)
                k = 40 / z
                pts.append((W / 2 + dot(d, right) * k * scale * 0.5, H * 0.52 - dot(d, up) * k * scale * 0.5))
            tris.append((depth, pts, rgb))
    img = Image.new("RGB", (W, H))
    g = ImageDraw.Draw(img)
    d0 = sub((0, 0, 0), eye)
    gy = H * 0.52 - dot(d0, up) * (40 / dot(d0, f)) * scale * 0.5
    for y in range(H):  # sky to sand
        t = y / H
        g.line([(0, y), (W, y)], fill=(int(150 + 60 * t), int(196 + 20 * t), int(230 - 40 * t)) if y < gy - 120 else (214, 196, 150))
    g.ellipse([W * 0.25, gy - 40, W * 0.75, gy + 40], fill=(190, 170, 128))
    tris.sort(key=lambda t: -t[0])
    for _, pts, rgb in tris:
        g.polygon(pts, fill=rgb, outline=tuple(int(c * 0.82) for c in rgb))
    img = img.filter(ImageFilter.SMOOTH)
    img.save(out)
    print("rendered", out)


if __name__ == "__main__":
    lua()
    if len(sys.argv) > 1 and sys.argv[1] == "render":
        from PIL import Image
        here = os.path.dirname(os.path.abspath(__file__))
        shots = []
        for i, (col, az) in enumerate((((214, 64, 52), 28), ((60, 170, 200), -35), ((240, 210, 60), 90))):
            path = os.path.join(here, "view%d.png" % i)
            render(col, path, az)
            shots.append(Image.open(path))
        sheet = Image.new("RGB", (sum(s.width for s in shots), shots[0].height))
        x = 0
        for s in shots:
            sheet.paste(s, (x, 0))
            x += s.width
        sheet.save(os.path.join(here, "totem.png"))
        for i in range(len(shots)):
            os.remove(os.path.join(here, "view%d.png" % i))
