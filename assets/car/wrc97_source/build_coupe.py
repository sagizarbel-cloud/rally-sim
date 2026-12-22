"""1997 Impreza WRC • true-size coupe profile. Builds the exterior and optional separate cockpit. Blender 4.3.2, no external assets or Python modules.
Run in a fresh Blender process. This script replaces the open scene.
blender -b --factory-startup --python build_coupe.py -- ./out
Optional arguments after the output path are --quick or --no-render.
Geometry is constructed in body coordinates, metres, Blender +Y forward, Z up.
"""

import bpy
import sys
import json
import struct
from pathlib import Path
from math import sin, cos, sqrt, pi, radians
from mathutils import Vector as V
from mathutils.bvhtree import BVHTree

args = sys.argv[sys.argv.index("--") + 1 :] if "--" in sys.argv else []
dest = Path(args[0] if args and not args[0].startswith("--") else ".").resolve()
dest.mkdir(exist_ok=True, parents=True)
bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
scene.unit_settings.system = "METRIC"
scene.unit_settings.scale_length = 1


def material(name, col, metal=0, rough=0.4, alpha=1, colors=False):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    m.diffuse_color = (*col, alpha)
    bs = m.node_tree.nodes.get("Principled BSDF")
    for k, v in [("Base Color", (*col, 1)), ("Metallic", metal), ("Roughness", rough), ("Alpha", alpha)]:
        bs.inputs[k].default_value = v
    if alpha < 1:
        if hasattr(m, "surface_render_method"):
            m.surface_render_method = "BLENDED"
        else:
            m.blend_method = "BLEND"
    if colors:
        vc = m.node_tree.nodes.new("ShaderNodeVertexColor")
        vc.layer_name = "Tint"
        m.node_tree.links.new(vc.outputs[0], bs.inputs["Base Color"])
    return m


P = material("Livery", (0.005, 0.038, 0.336), 0.42, 0.235)
F = material("Flare", (0.004, 0.029, 0.264), 0.38, 0.265)
G = material("Glass", (0.065, 0.145, 0.21), 0.32, 0.105, 0.2)
T = material("Trim", (0.006, 0.008, 0.012), 0.08, 0.42)
M = material("Metal", (0.20, 0.245, 0.29), 0.8, 0.285)
L = material("Lights", (1, 1, 1), 0.29, 0.195, colors=True)
R = material("Rubber", (0.012, 0.014, 0.017), 0, 0.56)
A = material("Gold", (0.78, 0.392, 0.067), 0.65, 0.315)
ice = (0.56, 0.698, 0.84)
frost = (0.18, 0.238, 0.32)
white = (0.88, 0.91, 0.96)
orange = (1, 0.205, 0.006)
red = (0.64, 0.006, 0.009)
wine = (0.215, 0.002, 0.005)
badge = (0.015, 0.052, 0.27)
Y = (0, 1, 0)
X = (1, 0, 0)
Z = (0, 0, 1)


def span(a, b, n):
    return [a + (b - a) * i / n for i in range(n + 1)]


def mix(a, b, t):
    return a * (1 - t) + b * t


def smooth(x):
    x = max(0, min(1, x))
    return (3 - 2 * x) * x * x


def lerp(keys, x):
    for (a, b), (c, d) in zip(keys, keys[1:]):
        if x <= c:
            return mix(b, d, max(0, (x - a) / (c - a)))
    return keys[-1][1]


def circle(n):
    return [2 * pi * i / n for i in range(n)]


def reset():
    global verts, faces, info
    verts = []
    faces = []
    info = []


def add(p):
    verts.append(tuple(p))
    return len(verts) - 1


def face(ids, m, guide=None, sm=False, col=white):
    ids = list(dict.fromkeys(ids))
    if len(ids) < 3:
        return
    a, b, c = [V(verts[i]) for i in ids[:3]]
    norm = (b - a).cross(c - a)
    if guide is not None:
        if callable(guide):
            guide = guide((a + c) / 2)
        if norm.dot(V(guide)) < 0:
            ids = ids[::-1]
    faces.append(ids)
    info.append((m, sm, col))


def grid(rows, m, guide=None, sm=True, wrap=False, col=white, close=False):
    ids = [[add(v) for v in row] for row in rows]
    for i in range(len(ids) - 1 + int(close)):
        a, b = ids[i], ids[(i + 1) % len(ids)]
        for j in range(len(a) - 1 + int(wrap)):
            k = (j + 1) % len(a)
            face([a[j], a[k], b[k], b[j]], m(i, j) if callable(m) else m, guide, sm, col)
    return ids


def finish(name, materials):
    me = bpy.data.meshes.new(name)
    me.from_pydata(verts, [], faces)
    for m in materials:
        me.materials.append(m)
    if L in materials:
        vc = me.color_attributes.new(name="Tint", type="FLOAT_COLOR", domain="CORNER")
    for p, (m, sm, col) in zip(me.polygons, info):
        p.material_index = materials.index(m)
        p.use_smooth = sm
        if L in materials:
            for i in p.loop_indices:
                vc.data[i].color = (*col, 1) if m == L else (1, 1, 1, 1)
    assert not me.validate(verbose=True)
    me.update()
    obj = bpy.data.objects.new(name, me)
    scene.collection.objects.link(obj)
    return obj


def basis(n):
    n = V(n).normalized()
    u = V((0, 0, 1)) if abs(n.z) < 0.85 else V((0, 1, 0))
    u = u.cross(n).normalized()
    return u, n.cross(u), n


def tube(path, r, m, n=5, loop=False, col=white):
    pts = list(map(V, path))
    rows = []
    for i, p in enumerate(pts):
        d = (pts[(i + 1) % len(pts)] if loop or i + 1 < len(pts) else p) - (
            pts[i - 1] if loop or i else p
        )
        if not i:
            u, v, w = basis(d)
        else:
            w = d.normalized()
            v = w.cross(u).normalized()
            u = v.cross(w)
        rows.append([p + (u * cos(a) + v * sin(a)) * r for a in circle(n)])
    ids = grid(rows, m, None, True, True, col, loop)
    if not loop:
        face(ids[0][::-1], m, col=col)
        face(ids[-1], m, col=col)


def turn(o, axis, prof, m, n=32, col=white, caps=False, loop=False, sm=True):
    # Profiles run from back to front along the axis, then back down the bore.
    u, v, w = basis(axis)
    ids = grid(
        [[V(o) + w * d + (u * cos(a) + v * sin(a)) * r for a in circle(n)] for d, r in prof],
        m,
        None,
        sm,
        True,
        col,
        loop,
    )
    if caps:
        face(ids[0][::-1], m, col=col)
        face(ids[-1], m, col=col)


def disk(o, axis, r, d, m, n=24, col=white):
    turn(o, axis, [(-d / 2, r), (d / 2, r)], m, n, col, True)


def rounded(poly, r=0.01, n=3):
    out = []
    for i, p in enumerate(poly):
        p = V(p)
        a = V(poly[i - 1]) - p
        b = V(poly[(i + 1) % len(poly)]) - p
        d = min(a.length * 0.46, b.length * 0.46, r)
        out.extend(
            [p + a.normalized() * d * (1 - t) ** 2 + b.normalized() * d * t * t for t in span(0, 1, n)]
        )
    return out


def rect(cx, cy, w, h):
    return [
        (cx - w / 2, cy - h / 2),
        (cx + w / 2, cy - h / 2),
        (cx + w / 2, cy + h / 2),
        (cx - w / 2, cy + h / 2),
    ]


def plate(poly, fn, m, r=0.01, h=0.005, col=white, n=3, scale=0.97):
    # fn maps local plane coordinates and outward distance to a panel
    points = rounded(poly, r, n) if r else list(map(V, poly))
    c = sum(points, V((0, 0))) / len(points)
    rings = [[fn(*c.lerp(p, k), z) for p in points] for k, z in [(1, 0), (0.998, 0.6 * h), (scale, h)]]
    sign = 1
    a, b, c0 = map(V, [fn(*c, 0), fn(c.x + 0.01, c.y, 0), fn(c.x, c.y + 0.01, 0)])
    if (b - a).cross(c0 - a).dot(V(fn(*c, 0.01)) - a) < 0:
        sign = -1
    ids = grid([row[::sign] for row in rings], m, None, True, True, col)
    face(ids[0][::-1], m, col=col)
    mid = add(fn(*c, h))
    for i, j in enumerate(ids[-1]):
        face([mid, ids[-1][i - 1], j], m, None, True, col)


def finebox(o, size, m, r=0.01):
    x, y, z = o
    w, d, h = size
    plate(rect(x, y, w, d), lambda a, b, k: (a, b, z - h / 2 + k), m, r, h, scale=0.98)


reset()


AX, TRACK_HALF, HUB = 1.26, 0.755, -0.09
us = span(-1, 1, 36)


# Longitudinal hard points in metres. Profile from the side-on works car.
def belt(y):
    return lerp(
        [
            (-1.84, 0.526),
            (-1.46, 0.537),
            (-0.72, 0.521),
            (0.35, 0.492),
            (0.89, 0.476),
            (1.26, 0.46),
            (1.58, 0.418),
            (1.84, 0.362),
        ],
        y,
    )


def panelx(y, z):
    d = abs(abs(y) - AX)
    base = lerp(
        [
            (-0.21, 0.777),
            (-0.13, 0.801),
            (0.13, 0.814),
            (0.168, 0.821),
            (0.18, 0.818),
            (0.2, 0.819),
            (0.34, 0.812),
            (0.44, 0.793),
            (0.55, 0.762),
        ],
        z,
    )
    return mix(base, 0.885 - 0.014 * smooth((z - 0.25) / 0.15), 1 - smooth((d - 0.22) / 0.355)) * (
        1 - 0.065 * smooth((z - belt(y) + 0.09) / 0.09) * smooth((0.58 - d) / 0.23)
    )


def flank(s, y, z, o=0):
    return (s * (panelx(y, z) + o), y, z)


def edge(y):
    return panelx(y, belt(y))


for s in [-1, 1]:
    N = (s, 0, 0)
    for a, b in [(-1.84, -1.650), (-0.870, 0.870), (1.650, 1.84)]:
        ys = span(a, b, 32 if a > -1 else 8)
        grid(
            [
                [
                    flank(s, y, z)
                    for z in [
                        -0.21,
                        -0.13,
                        0.13,
                        0.168,
                        0.18,
                        0.2,
                        0.34,
                        belt(y) - 0.065,
                        belt(y) - 0.028,
                        belt(y),
                    ]
                ]
                for y in ys
            ],
            P,
            N,
        )
    for sign in [-1, 1]:
        cy = sign * AX
        rise = 0.427 if sign > 0 else 0.398
        arc = (
            [(-0.390, -0.12), (-0.390, 0)]
            + [(-0.390 * cos(t), rise * sin(t)) for t in span(0, pi, 32)[1:]]
            + [(0.390, -0.12)]
        )
        band = []
        for j, (dy, dz) in enumerate(arc):
            y = cy + dy
            z = HUB + dz
            if j not in (0, len(arc) - 1):
                band.append(
                    [flank(s, y, mix(z, belt(y), t)) for t in [0, 0.08, 0.21, 0.42, 0.63, 0.81, 0.94, 1]]
                )
        grid(band, P, N)

        def looppt(dy, dz, w, h):
            return (s * w, cy + dy * (1 + h / 0.390), HUB + dz * (1 + h / rise if dz > 0 else 1))

        grid(
            [
                [looppt(dy, dz, w, h) for dy, dz in arc]
                for w, h in [(0.877, 0.037), (0.889, 0.023), (0.895, 0.008), (0.893, 0), (0.866, 0)]
            ],
            F,
            N,
        )
        inner = 0.396 if sign > 0 else 0.54
        grid(
            [[looppt(dy, dz, w, 0) for dy, dz in arc] for w in [0.867, inner]],
            T,
            lambda v: (0, cy - v.y, HUB - v.z),
        )
        face([add(looppt(dy, dz, inner, 0)) for dy, dz in arc], T, N)
        plate(
            rect(0.776, -0.293, 0.243, 0.231),
            lambda x, z, d: (s * x, cy - 0.405 + 0.14 * (z + 0.2) - d, z),
            T,
            0.015,
            0.008,
        )
    # sill, seam, shut lines and hardware
    grid(
        [
            [
                (s * w, y, z)
                for w, z in [
                    (0.776, -0.122),
                    (0.82, -0.142),
                    (0.85, -0.198),
                    (0.85, -0.225),
                    (0.77, -0.226),
                    (0.74, -0.2),
                ]
            ]
            for y in [-0.869, 0.869]
        ],
        F,
        N,
    )
    for y in [-0.456, 0.776]:
        tube([flank(s, y + 0.031 * (0.48 - z), z, 0.002) for z in span(-0.134, belt(y), 18)], 0.0036, T)
    tube([flank(s, y, -0.126, 0.004) for y in span(-0.44, 0.78, 15)], 0.003, T)
    tube([flank(s, y, 0.175, 0.002) for y in span(-0.92, 0.92, 30)], 0.0028, F)
    for y, z, w, h, m, c, o in [
        (-0.313, 0.392, 0.185, 0.055, T, white, 0.004),
        (-0.313, 0.401, 0.168, 0.027, P, white, 0.014),
        (0.925, 0.348, 0.083, 0.032, L, orange, 0.005),
    ]:
        plate(rect(y, z, w, h), lambda a, b, d: flank(s, a, b, d + o), m, 0.014, 0.009, c)
    finebox((s * 0.773, 0, 0.133), (0.034, 1.73, 0.604), T, 0.015)
finebox((0, 0, -0.209), (1.55, 1.74, 0.035), T)
finebox((0, 0.86, 0.109), (1.55, 0.022, 0.634), T, 0.009)
finebox((0, 0.663, -0.198), (1.46, 0.392, 0.038), T, 0.006)
finebox((0, -1.37, 0.145), (1.04, 0.036, 0.587), T)


# Bumper cross sections and crowned deck surfaces. Common end station.
def nose(a, z):
    return (
        lerp(
            [
                (-0.21, 2.14),
                (-0.184, 2.145),
                (-0.156, 2.144),
                (0.035, 2.145),
                (0.058, 2.17),
                (0.095, 2.164),
                (0.113, 2.114),
                (0.14, 2.099),
                (0.29, 2.071),
                (0.4, 1.99),
            ],
            z,
        )
        if a > 0
        else lerp(
            [
                (-0.21, 2.07),
                (-0.13, 2.149),
                (0.09, 2.17),
                (0.123, 2.162),
                (0.154, 2.103),
                (0.4, 2.088),
                (0.51, 2.04),
            ],
            z,
        )
    )


def end(a, u, z, d=0):
    w = panelx(1.84 * a, z)
    return (u * w, a * (1.84 + (nose(a, z) - 1.84) * max(0, 1 - abs(u) ** 3.4) ** 0.42 + d), z)


def top(a, u):
    return end(
        a,
        u,
        belt(a * 1.84)
        + (0.024 if a > 0 else 0.016) * (1 - u * u)
        - (0.062 if a > 0 else 0.034) * (1 - u**8),
    )


def deck(x, y):
    return belt(y) + 0.023 * (1 - (x / edge(y)) ** 2)


for a in [-1, 1]:
    start = 0.89 if a > 0 else -1.46
    zs = [-0.21, -0.184, -0.156, -0.13, 0.035, 0.058, 0.09, 0.095, 0.113, 0.123, 0.14, 0.154, 0.23, 0.29]
    if a < 0:
        zs += [0.4, 0.465]
    grid([[end(a, u, z) for u in us] for z in zs] + [[top(a, u) for u in us]], P, (0, a, 0))
    grid(
        [[(u * edge(y), y, deck(u * edge(y), y)) for u in us] for y in span(start, a * 1.84, 13)]
        + [[top(a, u) for u in us]],
        P,
        Z,
    )
    grid([[end(a, u, -0.21) for u in us], [(u * 0.8, 1.68 * a, -0.21) for u in us]], T, Z)
    tube([end(a, u, 0.113 if a > 0 else 0.154, 0.002) for u in us], 0.004, T)
    for s in [-1, 1]:
        tube(
            [(s * 0.646, y, deck(0.646, y) + 0.001) for y in span(start, a * 1.84, 15)]
            + [top(a, s * 0.79)],
            0.0035,
            T,
        )


# Coupe greenhouse with shared boundaries for the glass, posts and roof.
def fore(t):
    return 0.89 - 0.665 * t + 0.06 * sin(pi * t)


def aft(t):
    return -1.46 + 0.689 * t - 0.052 * sin(pi * t)


def rail(s, k, t, d=0):
    y = mix(aft(t), fore(t), k)
    return (
        s * (mix(edge(y), 0.636, t) + 0.018 * sin(pi * t) + d),
        y,
        mix(belt(y), 0.884 + 0.033 * sin(pi * k) ** 0.72, t),
    )


def roof(u, k):
    x, y, z = rail(1, k, 1)
    return (x * u, y, z + 0.043 * (1 - u * u))


def screen(a, u, t):
    x, y, z = rail(1, int(a > 0), t)
    return (u * x, y + a * 0.052 * (1 - u * u) * sin(pi * t), z + (0.023 + 0.02 * t) * (1 - u * u))


ts = [0, 0.042, 0.068, 0.19, 0.35, 0.5, 0.7, 0.82, 0.878, 0.918, 0.942, 1]
ks = [
    0,
    0.052,
    0.119,
    0.153,
    0.19,
    0.26,
    0.33,
    0.38,
    0.415,
    0.46,
    0.50,
    0.54,
    0.61,
    0.69,
    0.77,
    0.84,
    0.91,
    0.955,
    0.98,
    1,
]
grid([[roof(u, k) for u in us] for k in ks], P, Z)
for a in [-1, 1]:
    grid(
        [[screen(a, u, t) for u in us] for t in ts],
        lambda i, j: P if j in (0, 35) or i == 10 else T if j in (1, 34) or i in (0, 9) else G,
        (0, a, 1),
    )
    tube([screen(a, u, 0.045) for u in us], 0.007, T)
    for s in [-1, 1]:
        tube([screen(a, s * 0.936, t) for t in ts], 0.009, T)
for s in [-1, 1]:

    def sideglass(i, j):
        if j < 2 or j >= 17 or i >= 10:
            return P
        if j in (2, 16) or i in (0, 9) or j == 7:
            return T
        return G

    # Keep the door pillar in a constant longitudinal plane.
    def post(k, t):
        if k in (0.38, 0.415):
            return ((-0.504 if k == 0.38 else -0.429) + 0.066 * t - aft(t)) / (fore(t) - aft(t))
        return k

    grid([[rail(s, post(k, t), t) for k in ks] for t in ts], sideglass, (s, 0, 0))
    tube([rail(s, k, 0, 0.003) for k in ks], 0.009, T)
    tube([rail(s, k, 1, 0.001) for k in ks], 0.007, F)
    tube([(s * 0.761, 0.655, 0.506), (s * 0.848, 0.633, 0.532), (s * 0.909, 0.614, 0.548)], 0.023, T, 9)
    for m, y, w, h, d in [(T, 0.57, 0.19, 0.111, 0.104), (M, 0.566, 0.162, 0.084, 0.006)]:
        plate(
            rect(0.905, 0.565, w, h),
            lambda x, z, b: (s * x, y + b + 0.059 * ((x - 0.905) / 0.1) ** 2, z),
            m,
            0.035,
            d,
        )
for x in [-0.56, 0.112]:
    tube(
        [
            screen(1, x + t, 0.081 + t * 0.06)[0:2] + (screen(1, x + t, 0.081 + t * 0.06)[2] + 0.009,)
            for t in span(-0.29, 0.28, 10)
        ],
        0.005,
        T,
    )
for s in [-1, 1]:
    for j in range(3):
        plate(
            rect(s * 0.471, 1.195 + j * 0.069, 0.154, 0.047),
            lambda x, y, d: (x, y, deck(x, y) + d + 0.001),
            T,
            0.014,
            0.004,
        )
        tube(
            [
                (x, 1.218 + j * 0.069, deck(x, 1.218 + j * 0.069) + 0.006)
                for x in span(s * 0.40, s * 0.54, 7)
            ],
            0.007,
            F,
        )
# Return seams on both bumpers. Rear deck lock, rolled lower lip and deck breaks.
for a in [-1, 1]:
    z = 0.113 if a > 0 else 0.154
    for s in [-1, 1]:
        tube([flank(s, y * a, z, 0.002) for y in span(1.664, 1.84, 9)], 0.003, T)
        tube([flank(s, y * a, z - 0.024, 0.002) for y in span(1.664, 1.84, 9)], 0.004, F)
    tube([end(a, u, z - 0.024, 0.0001) for u in us], 0.004, F)
tube([end(-1, u, -0.116, 0.001) for u in us], 0.008, F)
for s in [-1, 1]:
    tube([end(-1, s * 0.401, z, 0.004) for z in span(0.155, 0.489, 15)] + [top(-1, 0.401 * s)], 0.003, T)
tube([end(-1, u, 0.156, 0.004) for u in span(-0.401, 0.401, 20)], 0.004, T)
disk((0, -2.105, 0.385), Y, 0.017, 0.011, M, 18)
disk((0, -2.112, 0.385), Y, 0.01, 0.004, T, 16)


# bonnet ram-air scoop, with a rolled rim, dark throat and dividers
def scoop(u, t):
    x = u * mix(0.284, 0.259, t)
    y = 0.974 + 0.306 * t + 0.022 * (1 - u * u) * t
    return (
        x,
        y,
        deck(x, y) - 0.003 + (0.003 + 0.044 * smooth(t * 0.94)) * (1 - 0.12 * u * u - 0.87 * u**12),
    )


grid([[scoop(u, t) for u in us] for t in span(0, 1, 10)], P, Z)
grid(
    [[scoop(u, 1) for u in us], [(x, y, deck(x, y) - 0.005) for x, y, z in [scoop(u, 1) for u in us]]],
    T,
    Y,
    False,
)
tube([scoop(u, 1) for u in us], 0.007, P, 8)
for u in [-0.52, 0, 0.52]:
    x, y, z = scoop(u, 1)
    tube([(x, y, deck(x, y)), (x, y, z)], 0.006, F)


# Fascia details follow the taper of the nose and rear quarters.


# Lens layout measured from a datum on the bumper.
def fascia(s, x, z, d=0):
    h = 0.121 + 0.89 * z if s > 0 else 0.171 + z
    return end(s, x / panelx(s * 1.84, h), h, d)


def patch(s, x0, x1, z0, z1, d, m, col=white, slant=0, tilt=0, rad=0.01, step=12):
    def row(k):
        left = x0 + slant * k
        right = x1 - slant * k
        inset = (
            (1 if x1 > x0 else -1)
            * rad
            * (1 - sqrt(max(0, 1 - max(0, 1 - min(k, 1 - k) * (z1 - z0) / rad) ** 2)))
        )
        return [
            fascia(s, x, mix(z0, z1, k) + tilt * (x - x0), d)
            for x in span(left + inset, right - inset, step)
        ]

    rows = [row(k) for k in ([0, 0.15, 0.5, 0.85, 1] if step > 4 else [0, 0.5, 1])]
    grid(rows, m, (0, s, 0), True, False, col)
    line = (
        rows[0] + [row[-1] for row in rows[1:-1]] + rows[-1][::-1] + [row[0] for row in rows[1:-1]][::-1]
    )
    grid([line, [(x, y - s * (d + 0.002), z) for x, y, z in line]], m, None, True, True, col)
    return line


# trapezoidal upper grille
g = patch(1, -0.303, 0.303, 0.008, 0.171, 0.012, T, slant=-0.047, rad=0.025, step=24)
tube(g, 0.009, F, 6, True)
for z in span(0.027, 0.152, 6):
    w = 0.276 + z * 0.265
    tube([fascia(1, x, z, 0.015) for x in span(-w, w, 5)], 0.0045, M, 4)
for x in span(-0.26, 0.26, 16):
    tube([fascia(1, x, z, 0.014) for z in [0.021, 0.095, 0.161]], 0.004, T, 4)


# oval emblem and six pinpoints
def oval(x, y, z, w, h, m, col):
    face(
        [
            add((x + w * cos(a), fascia(1, 0, z, 0.025 + y - 2.061)[1], 0.121 + 0.89 * z + h * sin(a)))
            for a in circle(28)
        ],
        m,
        Y,
        False,
        col,
    )


oval(0, 2.061, 0.103, 0.074, 0.039, M, white)
oval(0, 2.062, 0.103, 0.066, 0.031, L, badge)
for x, z, r in [
    (-0.028, 0.112, 0.014),
    (0.009, 0.12, 0.005),
    (0.038, 0.107, 0.005),
    (-0.008, 0.09, 0.005),
    (0.019, 0.095, 0.005),
    (0.041, 0.088, 0.004),
]:
    oval(x, 2.063, z, r, r * 0.55, L, ice)
# lower intake, cooling fins and front chin
line = patch(1, -0.461, 0.461, -0.348, -0.109, 0.006, T, slant=0.036, rad=0.028, step=24)
tube(line, 0.009, F, 6, True)
for z in span(-0.31, -0.135, 13):
    tube([fascia(1, x, z, 0.009) for x in span(-0.386, 0.386, 4)], 0.0037, M, 4)
for x in span(-0.364, 0.364, 8):
    tube([fascia(1, x, z, 0.013) for z in [-0.319, -0.21, -0.124]], 0.005, T, 4)
tube([end(1, u, -0.199) for u in us], 0.014, T, 8)
for a in [-1, 1]:

    def section(lo, hi, z0, z1, d, m, col=white, sl=0, tilt=0, rad=0.01, step=10, s=1):
        return patch(s, a * lo, a * hi, z0, z1, d, m, col, a * sl, a * tilt, rad, step)

    surround = section(0.317, 0.806, 0.003, 0.166, 0.012, T, sl=0.026, tilt=0.067, rad=0.032, step=22)
    tube(surround, 0.006, T, 6, True)
    # Two reflector bays in each rectangular headlamp, fluted lenses and corner light
    section(0.337, 0.675, 0.014, 0.155, 0.018, L, frost, 0.021, 0.060, 0.015)
    for j in range(14):
        x = 0.35 + 0.0228 * j
        z = 0.025 + (x - 0.35) * 0.06
        h = 0.116
        color = [ice, white, ice, frost, ice, white, white, ice, frost, ice, white, ice, frost, ice][j]
        section(x, x + 0.021, z, z + h, 0.022, L, color, 0.003, 0.02, 0.004, 2)
    section(0.675, 0.79, 0.037, 0.175, 0.021, L, ice, 0.016, 0.043, 0.015, 7)
    for x in [0.702, 0.726, 0.75, 0.772]:
        tube([fascia(1, a * x, z, 0.023) for z in [0.054, 0.11, 0.164]], 0.003, L, 5, col=white)
    for z in [0.047, 0.131]:
        tube(
            [fascia(1, a * x, z + 0.061 * (x - 0.35), 0.024) for x in span(0.371, 0.644, 9)],
            0.003,
            L,
            4,
            col=frost,
        )
    tube([fascia(1, a * 0.676, z, 0.023) for z in [0.02, 0.11, 0.18]], 0.005, T, 6)
    section(0.692, 0.802, -0.188, -0.107, 0.011, T, sl=0.004, rad=0.016)
    section(0.7, 0.794, -0.178, -0.116, 0.016, L, orange, 0.004, 0.013, 0.016, 5)
    for z in [-0.217, -0.262, -0.307]:
        section(0.694, 0.793, z, z + 0.028, 0.012, T, sl=0.004, rad=0.009, step=4)
    # round lamps in bumper pockets
    o = fascia(1, a * 0.574, -0.226, 0)
    axis = V((a * 0.21, 1, 0.018)).normalized()
    turn(
        o, axis, [(-0.026, 0.118), (0.005, 0.124), (0.013, 0.117), (0.015, 0.101), (0.01, 0.094)], P, 40
    )
    turn(o, axis, [(0.01, 0.103), (0.015, 0.098), (0.016, 0.089), (0.009, 0.077)], T, 40)
    turn(o, axis, [(0.012, 0.087), (0.018, 0.084), (0.018, 0.078), (0.015, 0.074)], M, 36)
    turn(
        o,
        axis,
        [(0.012, 0.077), (0.018, 0.073), (0.022, 0.058), (0.024, 0.036), (0.024, 0.009)],
        L,
        36,
        ice,
        True,
    )
    for k in range(-4, 5):
        x = 0.015 * k
        h = sqrt(0.069**2 - x * x)
        tube(
            [
                V(o) + V((x, 0, z)) + axis * (0.025 - 0.21 * a * x - 0.006 * (x * x + z * z) / 0.005)
                for z in span(-h, h, 4)
            ],
            0.0018,
            L,
            4,
            col=white,
        )
    # Rear light clusters with segmented lower band
    section(0.35, 0.823, 0.01, 0.261, 0.012, T, sl=0.008, rad=0.058, step=20, s=-1)
    section(0.363, 0.813, 0.117, 0.246, 0.018, L, red, 0.014, 0.006, 0.038, 18, -1)
    section(0.365, 0.803, 0.028, 0.112, 0.017, L, wine, 0.004, 0, 0.018, 16, -1)
    section(0.381, 0.492, 0.046, 0.102, 0.021, L, ice, 0.002, 0, 0.008, 6, -1)
    section(0.631, 0.796, 0.045, 0.105, 0.021, L, orange, 0.006, 0, 0.02, 8, -1)
    for z in [0.145, 0.174, 0.203]:
        tube([fascia(-1, a * x, z, 0.02) for x in span(0.389, 0.782, 9)], 0.0024, L, 4, col=wine)

for s in [-1, 1]:
    plate(
        [(-1.966, 0.524), (-1.683, 0.532), (-1.86, 0.763), (-2.131, 0.786)],
        lambda y, z, d: (s * (0.662 + d + 0.105 * (z - 0.52)), y, z),
        P,
        0.026,
        0.057,
    )
    plate(
        rect(0.687, -1.824, 0.11, 0.323),
        lambda x, y, d: (s * x, y, deck(x, y) - 0.006 + d),
        P,
        0.035,
        0.023,
    )
wing = [
    (-1.835, 0.731),
    (-1.848, 0.751),
    (-1.935, 0.771),
    (-2.142, 0.787),
    (-2.146, 0.767),
    (-1.936, 0.737),
    (-1.848, 0.721),
]
ids = grid(
    [[(x, y, z + 0.013 * (x / 0.755) ** 4) for y, z in wing] for x in span(-0.755, 0.755, 18)],
    P,
    None,
    True,
    True,
)
for i in [0, -1]:
    face(ids[i], P, X)
patch(-1, -0.277, 0.277, 0.012, 0.157, 0.009, T, rad=0.028)
turn(
    (0.57, -2.024, -0.179), (0, -1, 0), [(0, 0.057), (0.142, 0.057), (0.142, 0.05), (0.057, 0.05)], M, 24
)
disk((0.57, -2.15, -0.179), Y, 0.049, 0.003, T)
print("limits", [(min(verts, key=lambda v: v[i]), max(verts, key=lambda v: v[i])) for i in range(3)])
body = finish("WRC97 Coupe", [P, F, G, T, M, L])
# Unchanged legacy wheel for clearance tests and renders only. It is never exported.
reset()
origin = (0, 0, 0)
turn(
    origin,
    X,
    [
        (-0.108, 0.222),
        (-0.125, 0.236),
        (-0.13, 0.267),
        (-0.129, 0.294),
        (-0.12, 0.319),
        (-0.102, 0.334),
        (-0.083, 0.337),
        (0.083, 0.337),
        (0.102, 0.334),
        (0.12, 0.319),
        (0.129, 0.294),
        (0.13, 0.267),
        (0.125, 0.236),
        (0.108, 0.222),
    ],
    R,
    40,
    loop=True,
)
# Staggered tread blocks on the contact band
for s in [-1, 1]:
    for a in circle(28):
        blocks = []
        for r in [0.332, 0.34]:
            ids = []
            for x, t in [(0.004, 0), (0.091, 0.042), (0.091, 0.178), (0.004, 0.138)]:
                b = t + a + (0.03 if s < 0 else 0)
                ids.append(add((s * x, r * cos(b), r * sin(b))))
            blocks.append(ids)
        face(blocks[1], R, lambda v: (0, v.y, v.z))
        for j in range(4):
            face([blocks[0][j - 1], blocks[0][j], blocks[1][j], blocks[1][j - 1]][::s], R)
turn(
    origin,
    X,
    [
        (-0.121, 0.225),
        (-0.117, 0.233),
        (-0.102, 0.233),
        (-0.096, 0.213),
        (0.096, 0.213),
        (0.102, 0.233),
        (0.117, 0.233),
        (0.121, 0.225),
        (0.114, 0.207),
        (-0.114, 0.207),
    ],
    A,
    32,
    loop=True,
)
disk(origin, X, 0.179, 0.088, R, 32)
disk(origin, X, 0.074, 0.174, A, 20)
for s in [-1, 1]:
    # shoulder bead
    turn(origin, (s, 0, 0), [(0.128, 0.291), (0.13, 0.296), (0.127, 0.3)], R, 28)
    turn(origin, (s, 0, 0), [(0.082, 0.078), (0.107, 0.069), (0.11, 0.058)], A, 20, caps=True)
    disk((s * 0.111, 0, 0), X, 0.027, 0.009, R, 12)
    disk((s * 0.116, 0, 0), X, 0.021, 0.006, A, 12)
    for a in circle(5):

        def spoke(x, y, z):
            return (s * x, y * cos(a) - z * sin(a), y * sin(a) + z * cos(a))

        outline = [
            (-0.041, 0.048),
            (0.041, 0.048),
            (0.031, 0.116),
            (0.035, 0.187),
            (0.054, 0.212),
            (-0.054, 0.212),
            (-0.035, 0.187),
            (-0.031, 0.116),
        ]
        rings = []
        for d, k in [(0.056, 1), (0.098, 1), (0.109, 0.78)]:
            rings.append([spoke(d + 0.01 * sin((z - 0.05) * pi / 0.17), y * k, z) for y, z in outline])
        ii = grid([row[::s] for row in rings], A, None, False, True)
        face(ii[-1], A, (s, 0, 0))
        face(ii[0], A, (-s, 0, 0))
        disk(spoke(0.11, 0.025, 0.036), X, 0.012, 0.008, R, 8)
wheel = finish("Gravel • 5 spoke", [R, A])
print("WHEEL", sum(len(p.vertices) - 2 for p in wheel.data.polygons), flush=True)


def write(obj, name):
    bpy.ops.object.select_all(action="DESELECT")
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    path = dest / (name + ".glb")
    bpy.ops.export_scene.gltf(
        filepath=str(path),
        export_format="GLB",
        use_selection=True,
        export_yup=True,
        export_apply=True,
        export_materials="EXPORT",
        export_image_format="AUTO",
        export_normals=True,
        export_tangents=False,
        export_animations=False,
        export_cameras=False,
        export_lights=False,
        export_texcoords=False,
    )
    data = path.read_bytes()
    assert struct.unpack_from("<4sII", data) == (b"glTF", 2, len(data))
    lng = struct.unpack_from("<I", data, 12)[0]
    doc = json.loads(data[20 : 20 + lng])
    assert len(doc["meshes"]) == len(doc["nodes"]) == 1
    assert not set(doc["nodes"][0]).intersection(["matrix", "scale", "rotation", "translation"])
    ps = doc["meshes"][0]["primitives"]
    assert all(p.get("mode", 4) == 4 for p in ps)
    acc = doc["accessors"]
    nv = sum(acc[p["indices"]]["count"] for p in ps) // 3
    mats = [m["name"] for m in doc["materials"]]
    lo, hi = [
        [func(acc[p["attributes"]["POSITION"]][key][i] for p in ps) for i in range(3)]
        for key, func in [("min", min), ("max", max)]
    ]
    if name == "body_wrc97":
        assert abs(lo[2] + 2.17) < 1e-5 and abs(hi[2] - 2.17) < 1e-5 and abs(hi[1] - 0.96) < 1e-5
        glass = doc["materials"][mats.index("Glass")]
        assert (
            glass["alphaMode"] == "BLEND"
            and abs(glass["pbrMetallicRoughness"]["baseColorFactor"][3] - 0.2) < 1e-5
        )
        assert set(mats) == {"Livery", "Flare", "Glass", "Trim", "Lights", "Metal"}
        assert any("COLOR_0" in p["attributes"] and mats[p["material"]] == "Lights" for p in ps)
    elif name == "wheel":
        assert all("normalTexture" not in m for m in doc["materials"])
        assert all(
            abs(hi[i] - r) < 1e-5 and abs(lo[i] + r) < 1e-5 for i, r in enumerate([0.13, 0.34, 0.34])
        )

    def xyz(v):
        return "(" + ", ".join(f"{x:.5f}" for x in v) + ")"

    result = [
        name + ".glb",
        f"{nv:,} triangles   |   {len(ps)} surfaces   |   {len(data):,} bytes",
        ", ".join(mats),
        f"GLB / Godot    min {xyz(lo)}    max {xyz(hi)}",
        f"Blender        min {xyz([lo[0], -hi[2], lo[1]])}    max {xyz([hi[0], -lo[2], hi[1]])}",
    ]
    print(*result, sep="\n", flush=True)
    assert nv <= (50000 if name == "body_wrc97" else 9000) and len(ps) == len(mats)
    return result


report = [
    "IMPREZA WRC97   /   TRUE-SIZE BODY",
    "Blender " + bpy.app.version_string + "   •   glTF 2.0 binary   •   metres   •   XYZ",
    "Bounds and triangle counts read from the exported GLB accessors.",
    "",
]
report += write(body, "body_wrc97")


def tree(obj, glass=False, delta=(0, 0, 0), yaw=0):
    from mathutils import Matrix

    rot = Matrix.Rotation(radians(yaw), 3, "Z")
    me = obj.data
    me.calc_loop_triangles()
    return BVHTree.FromPolygons(
        [rot @ v.co + V(delta) for v in me.vertices],
        [tuple(t.vertices) for t in me.loop_triangles if (me.materials[t.material_index] == G) == glass],
        all_triangles=True,
    )


opaque = tree(body)
glazing = tree(body, True)
eye = V((-0.35, -0.16, 0.72))
count = 0
for h in range(-15, 36, 5):
    for v in [-7, -5, 0, 5, 10]:
        direction = V(
            (sin(radians(h)) * cos(radians(v)), cos(radians(h)) * cos(radians(v)), sin(radians(v)))
        )
        if (
            opaque.ray_cast(eye, direction, 4)[0] is None
            and glazing.ray_cast(eye, direction, 4)[0] is not None
        ):
            count += 1
        else:
            print("Edge ray", h, v, opaque.ray_cast(eye, direction, 4)[0])
print("Sightlines", count, flush=True)
mounts = [(x, y, HUB) for x in (-TRACK_HALF, TRACK_HALF) for y in (-AX, AX)]
hits = [len(opaque.overlap(tree(wheel, delta=p))) for p in mounts]
print("Wheel overlaps", hits, flush=True)
# Test exact cockpit part extents in Blender axes, including the tilted dash.
from mathutils import Matrix


def check_box(center, size, angle=0):
    rot = Matrix.Rotation(radians(angle), 3, "X")
    corners = [
        V(center) + rot @ V((x * size[0] / 2, y * size[1] / 2, z * size[2] / 2))
        for x in (-1, 1)
        for y in (-1, 1)
        for z in (-1, 1)
    ]
    bb = BVHTree.FromPolygons(
        corners, [(0, 1, 3, 2), (4, 6, 7, 5), (0, 4, 5, 1), (2, 3, 7, 6), (0, 2, 6, 4), (1, 5, 7, 3)]
    )
    return len(opaque.overlap(bb)) + len(glazing.overlap(bb))


cockpit = [check_box((s * 0.61, -0.26, 0.8), (0.05, 1.0, 0.05)) for s in [-1, 1]]
cockpit += [
    check_box((0, -0.72, 0.8), (1.22, 0.05, 0.05)),
    check_box((0, 0.42, 0.47), (1.5, 0.44, 0.14), 12),
    check_box((-0.35, 0.33, 0.515), (0.34, 0.16, 0.10), 16),
]
cockpit += [check_box((s * 0.35, -0.55, 0.44), (0.42, 0.20, 0.50)) for s in [-1, 1]]
print("Cabin intersections", cockpit, flush=True)

steer = [
    (p[0], yaw)
    for p in mounts
    if p[1] > 0
    for yaw in range(-40, 41, 5)
    if opaque.overlap(tree(wheel, delta=p, yaw=yaw))
]
print("Front steering intersections", steer, flush=True)
assert not steer and not any(cockpit) and not any(hits)
report += [
    "",
    "FIT CHECKS  /  Blender coordinates",
    "Origin at centre of physics box. +Y forward in Blender maps to -Z in Godot.",
    "Wheel axle X. Centres (±0.755, ±1.26, -0.09). Tyre radius 0.34, width 0.26.",
    "At-rest wheel intersections (all four mounts)  " + str(sum(hits)),
    f"{count}/55 sightlines through Glass with no opaque hit from (-0.35, -0.16, 0.72).",
    "Yaw -15° to +35° in 5° steps. Pitch -7°, -5°, 0°, 5°, 10°. ",
    "Both front wheels clear the shell at rest height from -40° to +40° yaw in 5° steps.",
    "Static geometry checks. Full suspension travel and M1 frame time have not been measured.",
    "Glass uses BLEND at 0.2 alpha. The paint is plain, with vertex tints confined to Lights.",
    "The exterior uses one identity-transform mesh. No textures or normal maps. The previews instance four wheels.",
    "Length 4.340 m. Body 1.770 m. Flares 1.790 m. Width with mirrors 2.000 m.",
    "The hollow shell has door cards, a floor and a firewall. The game supplies the cockpit.",
    "References   github.com/sagizarbel-cloud/rally-sim/tree/claude/project-thread-4h1o93/models/WRX_STi_pictures",
    "",
    "INSTALL",
    "Add body_wrc97.glb to res://assets/car/. Keep the existing body.glb and wheel.glb. Run Godot --headless --path . --import.",
    "Select WRC97 real (body_profile = 1) and use_imported_body = true. Select Legacy to return to the prior body.",
    "",
    "REBUILD",
    "blender -b --factory-startup --python build_coupe.py -- ./out",
]
(dest / "WRC97_fit.txt").write_text("\n".join(report) + "\n", encoding="utf8")


# Separate optional interior. The instrument face is deliberately left to dashboard.gd.
# Blender +Y points through the windscreen. Steering rotates about local Godot Z.
def empty(label, xyz, angle=0, parent=None):
    obj = bpy.data.objects.new(label, None)
    scene.collection.objects.link(obj)
    obj.parent = parent
    obj.location = xyz
    obj.rotation_euler.x = radians(angle)
    obj.empty_display_size = 0.025
    return obj


cab = empty("WRC97_Cockpit", (0, 0, 0))
socket = empty("WRC97_ClusterSocket", (-0.35, 0.25, 0.554), -24, cab)
column = empty("WRC97_Column", (-0.35, -0.014, 0.436), -26, cab)
S = material("Charcoal", (0.012, 0.014, 0.019), 0, 0.78)
B = material("Brushed", (0.265, 0.286, 0.317), 0.73, 0.295)
L = material("CabinColour", (1, 1, 1), 0.19, 0.42, colors=True)
coal = (0.004, 0.006, 0.009)
slate = (0.028, 0.034, 0.043)
royal = (0.006, 0.033, 0.223)
scarlet = (0.68, 0.009, 0.002)
gold = (1, 0.46, 0.012)
ivory = (0.79, 0.79, 0.72)
ny = (0, -1, 0)
reset()


def front(x, y, z, w, h, d, mat=S, tint=white, r=0.009):
    plate(rect(x, z, w, h), lambda a, b, k: (a, y - k, b), mat, r, d, tint, 2)


def panel(x, y, z, w, h, d, tint):
    front(x, y, z, w, h, d, L, tint)


def fastener(x, y, z):
    disk((x, y, z), ny, 0.004, 0.003, B, 6)


# Shaped scuttle with rolled upper edge tapering toward each door.
cross = [
    (0.78, 0.322),
    (0.805, 0.40),
    (0.75, 0.461),
    (0.593, 0.489),
    (0.419, 0.514),
    (0.322, 0.513),
    (0.282, 0.498),
    (0.261, 0.47),
    (0.258, 0.403),
    (0.276, 0.337),
    (0.333, 0.298),
    (0.648, 0.288),
]
ends = grid(
    [
        [(x, y + 0.064 * (abs(x) / 0.746) ** 4, z - 0.029 * (abs(x) / 0.746) ** 4) for y, z in cross]
        for x in span(-0.746, 0.746, 20)
    ],
    S,
    None,
    True,
    True,
)
for a in [0, -1]:
    face(ends[a], S, X)
tube(
    [
        (x, 0.267 + 0.064 * (abs(x) / 0.746) ** 4, 0.406 - 0.029 * (abs(x) / 0.746) ** 4)
        for x in span(-0.74, 0.74, 20)
    ],
    0.004,
    L,
    6,
    col=slate,
)
# Driver binnacle, with a genuine open centre in front of the game display.


def pod(x, z, depth):
    return socket.location + socket.rotation_euler.to_matrix() @ V((x, -depth, z)) * 0.8


bezel = rounded(rect(0, 0, 0.342, 0.189), 0.026, 5)
grid(
    [
        [pod(u * sc, v * sc, d) for u, v in bezel]
        for sc, d in [
            (1.10, -0.145),
            (1.16, -0.087),
            (1.14, -0.026),
            (1.09, 0.002),
            (1.02, 0.003),
            (1, -0.009),
            (1, -0.078),
        ]
    ],
    S,
    None,
    True,
    True,
)
tube([pod(x, z, 0.003) for x, z in bezel], 0.003, L, 6, True, slate)
for sx in [-1, 1]:
    for sy in [-1, 1]:
        disk(
            pod(0.175 * sx, 0.084 * sy, 0.004),
            socket.rotation_euler.to_matrix() @ V(ny),
            0.0038,
            0.003,
            B,
            8,
        )


# Column quick-release in line with the pivot.
def colpt(x, y, z):
    return column.location + column.rotation_euler.to_matrix() @ V((x, y, z))


axis = column.rotation_euler.to_matrix() @ V(Y)
turn(
    colpt(0, 0, 0),
    axis,
    [
        (0.001, 0.041),
        (0.026, 0.046),
        (0.036, 0.042),
        (0.071, 0.043),
        (0.078, 0.051),
        (0.239, 0.055),
        (0.275, 0.047),
    ],
    S,
    24,
    caps=True,
)
for y, r, m in [(0.033, 0.046, B), (0.052, 0.046, L), (0.067, 0.046, B)]:
    disk(colpt(0, y, 0), axis, r, 0.008, m, 24, gold)
# Three slatted dash vents and demister slots.
for x, z, y, w in [
    (-0.051, 0.449, 0.247, 0.089),
    (0.051, 0.449, 0.247, 0.089),
    (0.642, 0.435, 0.276, 0.111),
    (-0.642, 0.435, 0.276, 0.111),
]:
    front(x, y + 0.045, z, w + 0.014, 0.092, 0.047, L, slate, 0.018)
    front(x, y, z, w, 0.076, 0.004, L, coal, 0.009)
    for row in range(-2, 3):
        tube(
            [(x - w * 0.43, y - 0.005, z + 0.012 * row), (x + w * 0.43, y - 0.005, z + 0.012 * row)],
            0.003,
            L,
            5,
            col=slate,
        )
    front(x, y - 0.004, z, 0.018, 0.008, 0.006, B, r=0.002)
for x in [-0.45, 0, 0.45]:
    plate(
        rect(x, 0.593, 0.232, 0.044),
        lambda a, b, d: (a, b, 0.491 - 0.12 * (b - 0.593) + d),
        L,
        0.008,
        0.003,
        coal,
        2,
    )
# Navigator instrument recess and passenger grab handle
front(0.359, 0.273, 0.404, 0.394, 0.167, 0.024, L, slate, 0.028)
front(0.359, 0.249, 0.411, 0.347, 0.117, 0.006, L, coal, 0.021)
tube(
    [
        (0.221, 0.239, 0.427),
        (0.221, 0.18, 0.416),
        (0.241, 0.16, 0.409),
        (0.473, 0.16, 0.409),
        (0.493, 0.18, 0.416),
        (0.493, 0.239, 0.427),
    ],
    0.012,
    S,
    10,
)
for x in [0.19, 0.538]:
    for z in [0.347, 0.461]:
        fastener(x, 0.246, z)
# Vertical console with two banks of toggles, fuse lamps and a rotary master switch.
panel(0, 0.299, 0.235, 0.253, 0.319, 0.071, slate)
panel(0, 0.227, 0.247, 0.229, 0.281, 0.006, coal)
for i in [-1, 0, 1]:
    x = i * 0.072
    disk((x, 0.214, 0.35), ny, 0.029, 0.018, B, 20)
    disk((x, 0.202, 0.35), ny, 0.025, 0.018, L, 16, scarlet if i == -1 else slate)
    tube([(x - 0.008, 0.192, 0.34), (x + 0.008, 0.192, 0.36)], 0.003, L, 5, col=ivory)
for z in [0.273, 0.216]:
    for j in range(8):
        x = (j - 3.5) * 0.026
        disk((x, 0.219, z), ny, 0.009, 0.006, B, 8)
        tube([(x, 0.218, z), (x, 0.198, z + 0.008 * (-1 if j % 3 else 1))], 0.0036, B, 6)
        disk((x, 0.218, z + 0.021), ny, 0.004, 0.006, L, 8, scarlet if j % 3 else gold)
for x in [-0.103, 0.103]:
    for z in [0.119, 0.37]:
        fastener(x, 0.218, z)
panel(0, 0.217, 0.144, 0.184, 0.043, 0.011, slate)
for x in [-0.073, 0.073]:
    disk((x, 0.198, 0.144), ny, 0.013, 0.018, S, 14)
panel(0, 0.205, 0.144, 0.092, 0.021, 0.003, coal)
# Gear lever boot, lever, handbrake, cable and tunnel
finebox((0, -0.196, -0.108), (0.235, 1.28, 0.21), S, 0.04)
turn(
    (0, 0.031, -0.014),
    Z,
    [
        (0, 0.089),
        (0.021, 0.089),
        (0.029, 0.068),
        (0.045, 0.072),
        (0.055, 0.045),
        (0.079, 0.03),
        (0.086, 0.017),
    ],
    S,
    24,
    caps=True,
)
tube(
    [(0.133 + 0.009 * cos(t), 0.226 + 0.009 * sin(t), 0.39 - t * 0.0036) for t in span(0, 22 * pi, 148)],
    0.0028,
    S,
    5,
)
# Main hoop, diagonal rear stays, side impact bars, A pillars and roof bars.
for s in [-1, 1]:
    tube(
        [
            (s * 0.676, -0.78, -0.2),
            (s * 0.656, -0.79, 0.695),
            (s * 0.623, -0.784, 0.786),
            (s * 0.597, -0.78, 0.825),
            (s * 0.52, -0.78, 0.837),
            (0, -0.78, 0.837),
        ],
        0.022,
        B,
        10,
    )
    tube(
        [
            (s * 0.621, -0.78, 0.785),
            (s * 0.604, 0.199, 0.842),
            (s * 0.624, 0.305, 0.778),
            (s * 0.682, 0.716, 0.441),
            (s * 0.702, 0.79, -0.199),
        ],
        0.02,
        B,
        10,
    )
    tube([(s * 0.67, -0.763, 0.783), (s * 0.601, -1.353, 0.172)], 0.021, B, 8)
    tube([(s * 0.669, -0.764, 0.215), (s * 0.695, 0.705, -0.169)], 0.02, B, 8)
    tube([(s * 0.669, -0.764, -0.16), (s * 0.691, 0.701, 0.226)], 0.019, B, 8)
    tube([(s * 0.621, -0.65, 0.795), (s * 0.604, 0.198, 0.837)], 0.024, S, 10)
    # door pull and inset release
    tube(
        [
            (s * 0.76, 0.029, 0.338),
            (s * 0.704, 0.027, 0.267),
            (s * 0.707, -0.153, 0.205),
            (s * 0.76, -0.182, 0.214),
        ],
        0.013,
        S,
        8,
    )
    tube([(s * 0.747, 0.131, 0.368), (s * 0.747, 0.258, 0.368)], 0.009, B, 8)
tube([(-0.64, -0.784, 0.77), (0.62, -0.784, -0.152)], 0.021, B, 10)
tube([(-0.65, -0.772, 0.42), (0.65, -0.772, 0.42)], 0.021, B, 10)
tube([(-0.603, 0.188, 0.848), (0.603, 0.188, 0.848)], 0.02, B, 10)
# Formed shell seats with wraparound shoulders, harness slots, seat pads and webbing.
for s in [-1, 1]:
    cx = 0.35 * s
    prof = [
        (-0.177, 0.195, -0.362, 0.147),
        (-0.06, 0.216, -0.393, 0.164),
        (0.116, 0.212, -0.407, 0.146),
        (0.28, 0.186, -0.439, 0.105),
        (0.408, 0.23, -0.481, 0.141),
        (0.492, 0.229, -0.514, 0.155),
        (0.545, 0.16, -0.53, 0.096),
        (0.639, 0.141, -0.556, 0.069),
        (0.725, 0.132, -0.57, 0.042),
        (0.746, 0.096, -0.57, 0.024),
    ]
    rows = []
    for z, w, y, bow in prof:
        rows.append([(cx + w * u, y + bow * u**4, z) for u in span(-1, 1, 12)])
    grid(rows, S, (0, 1, 0.25))
    grid([[(x, y - 0.026, z) for x, y, z in row] for row in rows], L, (0, -1, -0.25), True, col=coal)
    for idx in [0, -1]:
        tube([row[idx] for row in rows], 0.017, L, 8, col=royal if s == -1 else slate)
        grid(
            [
                [row[idx] for row in rows],
                [(row[idx][0], row[idx][1] - 0.026, row[idx][2]) for row in rows],
            ],
            S,
            X,
        )
    tube(rows[-1], 0.014, S, 6)
    plate(
        rect(cx, -0.183, 0.416, 0.484),
        lambda x, y, k: (x, y, -0.19 + k + 0.075 * (y + 0.19)),
        S,
        0.058,
        0.095,
        n=4,
    )
    for a in [-1, 1]:
        tube(
            [
                (cx + a * 0.191, -0.333, -0.056),
                (cx + a * 0.203, -0.15, -0.035),
                (cx + a * 0.194, 0.004, -0.041),
            ],
            0.05,
            S,
            10,
        )
        panel(cx + 0.078 * a, -0.474, 0.461, 0.074, 0.055, 0.008, slate)
        grid(
            [
                [(cx + 0.086 * a + dx, y, z) for dx in [-0.025, 0.025]]
                for y, z in [
                    (-0.77, 0.412),
                    (-0.467, 0.468),
                    (-0.388, 0.393),
                    (-0.251, 0.13),
                    (-0.127, 0.012),
                ]
            ],
            L,
            ny,
            False,
            col=royal,
        )
    disk((cx, -0.122, 0.012), Y, 0.035, 0.025, L, 16, scarlet)
    for z in [0.659, 0.392, 0.24, 0.112]:
        front(cx, -0.257 - 0.43 * z, z, 0.207 if z > 0.6 else 0.26, 0.114, 0.058, S, r=0.029)
static = finish("WRC97_Interior", [S, B, L])
static.parent = cab
# Wheel geometry is at a local pivot. The game drives spin around its local Z axis after import.
reset()
rim = 0.137
tube([(rim * cos(a), 0, rim * sin(a)) for a in circle(56)], 0.0155, S, 12, True)
tube([(rim * sin(a), 0, rim * cos(a)) for a in span(-0.064, 0.064, 5)], 0.0166, L, 12, col=gold)
for a in [0, pi, -pi / 2]:

    def spoke(u, v, k):
        return (u * cos(a) - v * sin(a), 0.022 - 0.15 * u - k, u * sin(a) + v * cos(a))

    plate(
        [(0.026, -0.026), (0.13, -0.012), (0.14, 0.012), (0.031, 0.025)],
        spoke,
        L,
        0.006,
        0.006,
        slate,
        2,
    )
    for u in [0.071, 0.092, 0.112]:
        disk(spoke(u, 0, 0.0065), ny, 0.0055, 0.001, L, 10, coal)
disk((0, 0.011, 0), ny, 0.046, 0.022, L, 32, slate)
disk((0, -0.002, 0), ny, 0.024, 0.009, S, 24)
for a in circle(6):
    disk((0.035 * cos(a), -0.001, 0.035 * sin(a)), ny, 0.0042, 0.004, B, 6)
panel(0, -0.007, 0, 0.028, 0.006, 0.002, gold)
for a in [-1, 1]:
    disk((a * 0.107, 0, 0.023), ny, 0.012, 0.012, S, 12)
    disk((a * 0.107, -0.008, 0.023), ny, 0.008, 0.006, L, 12, scarlet if a == -1 else gold)
steering = finish("WRC97_Steering", [S, B, L])
controls = []


def moving(name, loc):
    obj = finish("WRC97_" + name, [S, B, L])
    obj.parent = cab
    obj.location = loc
    controls.append(obj)


reset()
tube([(0, 0, -0.019), (0, 0, 0.15)], 0.01, B, 14)
turn(
    (0, 0, 0.137),
    Z,
    [(0, 0.015), (0.013, 0.029), (0.035, 0.032), (0.052, 0.023), (0.054, 0.015)],
    L,
    24,
    slate,
    True,
)
disk((0, 0, 0.192), Z, 0.015, 0.002, B, 16)
moving("Shifter", (0, 0.031, 0.065))
reset()
tube([(0, 0, 0), (0, 0.078, 0.182), (0, 0.108, 0.259)], 0.013, B, 12)
tube([(0, 0.059, 0.142), (0, 0.108, 0.259)], 0.019, S, 16)
disk((0, 0.11, 0.264), (0, 0.4, 1), 0.009, 0.017, L, 14, scarlet)
disk((0, 0, 0), X, 0.022, 0.049, B)
moving("Handbrake", (0.079, -0.284, 0.006))
for name, x, w, h in [
    ("Clutch", -0.505, 0.078, 0.09),
    ("Brake", -0.366, 0.084, 0.09),
    ("Throttle", -0.24, 0.062, 0.131),
]:
    reset()
    disk((0, 0, 0), X, 0.016, 0.067, B, 14)
    tube([(0, 0, 0), (0, -0.021, -0.174), (0, -0.097, -0.291), (0, -0.107, -0.321)], 0.012, S, 8)

    def pad(a, z, d):
        return a, -0.112 + 0.26 * z - d, z - 0.321

    plate(rect(0, 0, w, h), pad, B, 0.011, 0.008)
    for i in [-1, 0, 1]:
        for j in range(5):
            z = (j - 2) * h * 0.166
            disk(pad(i * w * 0.26, z, 0.008), ny, 0.005, 0.003, S, 8)
    moving(name, (x, 0.568, 0.286))

report += write(steering, "steering_wrc97")
bpy.ops.object.select_all(action="DESELECT")
for part in (cab, static, column, *controls, socket):
    part.select_set(True)
bpy.context.view_layer.objects.active = cab
path = dest / "cockpit_wrc97.glb"
bpy.ops.export_scene.gltf(
    filepath=str(path),
    export_format="GLB",
    use_selection=True,
    export_yup=True,
    export_apply=True,
    export_materials="EXPORT",
    export_image_format="AUTO",
    export_animations=False,
    export_tangents=False,
    export_texcoords=False,
)
data = path.read_bytes()
doc = json.loads(data[20 : 20 + struct.unpack_from("<I", data, 12)[0]])
interior_tris = (
    sum(doc["accessors"][p["indices"]]["count"] for me in doc["meshes"] for p in me["primitives"]) // 3
)
assert {n["name"] for n in doc["nodes"]} == {
    obj.name for obj in [cab, static, column, *controls, socket]
}
steering.parent = column
print("Glass overlaps", len(tree(static).overlap(glazing)))
assert not tree(static).overlap(glazing)
assert not tree(static).ray_cast(eye, V((0, 1, 0)), 5)[0]
print("Interior triangles", interior_tris, flush=True)
report += [
    "",
    "OPTIONAL COCKPIT    /    cockpit_wrc97.glb",
    f"{interior_tris:,} triangles in six meshes. Charcoal, Brushed, CabinColour.",
    "WRC97_ClusterSocket supplies the live gauge position and tilt. WRC97_Steering spins under WRC97_Column.",
    "The instrument display and shift lights are generated at runtime by the existing game scripts.",
]
(dest / "WRC97_fit.txt").write_text("\n".join(report) + "\n", encoding="utf8")

# Studio is constructed after export. All four wheels share the exported mesh.
if "--no-render" not in args:
    static.hide_render = steering.hide_render = False
    for i, p in enumerate(mounts):
        inst = wheel if i == 0 else wheel.copy()
        if i:
            scene.collection.objects.link(inst)
        inst.location = p
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    fast = "--quick" in args
    scene.cycles.samples = 4 if fast else 36
    scene.cycles.use_denoising = False
    scene.cycles.adaptive_threshold = 0.012
    scene.cycles.max_bounces = 5
    scene.cycles.transparent_max_bounces = 6
    scene.cycles.sample_clamp_indirect = 4
    scene.render.resolution_x = 1600
    scene.render.resolution_y = 940
    scene.render.resolution_percentage = 55 if fast else 80
    scene.render.image_settings.file_format = "PNG"
    scene.view_settings.view_transform = "AgX"
    scene.view_settings.look = "AgX - Medium High Contrast"
    scene.world = bpy.data.worlds.new("Studio")
    scene.world.use_nodes = True
    bg = scene.world.node_tree.nodes.get("Background")
    bg.inputs[0].default_value = (0.37, 0.445, 0.63, 1)
    bg.inputs[1].default_value = 0.52
    bpy.ops.mesh.primitive_plane_add(size=200, location=(0, 0, -0.4301))
    bpy.context.object.data.materials.append(material("Stage", (0.185, 0.21, 0.257), 0.03, 0.61))

    def aim(ob, target=(0, 0, 0.17)):
        ob.rotation_euler = (V(target) - ob.location).to_track_quat("-Z", "Y").to_euler()

    def area(loc, w, h, energy, color=(1, 1, 1)):
        bpy.ops.object.light_add(type="AREA", location=loc)
        ob = bpy.context.object
        ob.data.shape = "RECTANGLE"
        ob.data.size = w
        ob.data.size_y = h
        ob.data.energy = energy
        ob.data.color = color
        aim(ob)

    area((-3, 3.5, 5), 5, 3, 550, (1, 0.94, 0.87))
    area((1, -3, 4.2), 5, 1.6, 680, (0.78, 0.87, 1))
    area((4, 2, 2.8), 2, 4, 410)
    area((-4, -2, 2), 1, 4, 220, (0.85, 0.91, 1))
    area((0, 4, 0.9), 4, 0.6, 95)
    bpy.ops.object.camera_add()
    camera = scene.camera = bpy.context.object
    for name, loc in [
        ("rear", (-5.3, -7.4, 2.18)),
        ("front_three_quarter", (-5.9, 6.95, 2.05)),
        ("side", (-8, 0, 0.265)),
    ]:
        camera.location = loc
        camera.data.lens = 61
        camera.data.type = "ORTHO" if name == "side" else "PERSP"
        camera.data.ortho_scale = 5.08
        aim(camera, (0, 0.08, 0.225) if name != "side" else (0, 0, 0.265))
        scene.render.resolution_y = 820 if name == "side" else 940
        scene.render.filepath = str(dest / ("WRC97_" + name + ".png"))
        bpy.ops.render.render(write_still=True)
    # Optional preview uses a JSON capture of the actual Godot cluster meshes.
    # Camera, lamps, gauge numerals and fixture readings do not enter either GLB.
    shot = Path(__file__).resolve().parent / "instruments.json"
    if shot.exists():
        static.hide_render = steering.hide_render = False
        snapshot = json.loads(shot.read_text())
        colors = {}

        def lit(color):
            c = tuple(color)
            if c not in colors:
                m = material("Gauge", c, 0, 0.8)
                shader = m.node_tree.nodes.get("Principled BSDF")
                shader.inputs["Emission Color"].default_value = (*c, 1)
                shader.inputs["Emission Strength"].default_value = 1.8
                colors[c] = m
            return colors[c]

        reset()
        for xyz, idx, rgb in snapshot["parts"]:
            base = len(verts)
            verts.extend(xyz)
            if not idx:
                idx = list(range(len(xyz)))
            for j in range(0, len(idx), 3):
                face([base + i for i in reversed(idx[j : j + 3])], lit(rgb))
        dial = finish("Instrument sample", list(colors.values()))
        for txt, p, h, rgb in snapshot["texts"]:
            font = bpy.data.curves.new("Mark", "FONT")
            font.body = txt
            font.align_x = font.align_y = "CENTER"
            font.size = h * 1.16
            font.offset = 0.00007
            mark = bpy.data.objects.new("Legend", font)
            scene.collection.objects.link(mark)
            font.materials.append(lit(rgb))
            mark.location = p
            mark.rotation_euler.x = radians(66)

        def fill(pos, target, w, h, energy, color):
            area(pos, w, h, energy, color)
            aim(bpy.context.object, target)

        fill((0.01, -0.32, 0.82), (0, 0.3, 0.25), 0.64, 0.21, 7, (0.85, 0.905, 1))
        fill((-0.62, -0.15, 0.65), (-0.25, 0.22, 0.37), 0.25, 0.38, 1.5, (1, 0.92, 0.82))
        fill((0.58, 0.01, 0.68), (0.05, 0.25, 0.15), 0.22, 0.36, 2.1, (0.75, 0.9, 1))
        fill((-0.36, 0.17, 0.126), (-0.36, 0.46, -0.06), 0.23, 0.12, 1.5, (1, 0.94, 0.88))
        camera.data.type = "PERSP"
        camera.data.clip_start = 0.012
        scene.view_settings.exposure = 0.42
        scene.render.resolution_y = 900
        scene.cycles.samples = 5 if fast else 32
        fill((0.05, -0.02, 0.48), (0.03, -0.1, 0.128), 0.12, 0.15, 1.4, (1, 0.93, 0.84))
        for label, pos, target, focal in [
            ("cockpit", (-0.05, -0.57, 0.737), (-0.117, 0.40, 0.354), 20.8),
            ("levers", (0.005, -0.265, 0.655), (0.02, -0.043, 0.082), 24),
            ("pedals", (-0.356, 0.032, 0.061), (-0.37, 0.47, -0.009), 31),
            ("eye", (-0.35, -0.16, 0.72), (-0.35, 0.46, 0.498), 13.5),
        ]:
            camera.location = pos
            camera.data.lens = focal
            aim(camera, target)
            scene.render.filepath = str(dest / ("WRC97_" + label + ".png"))
            bpy.ops.render.render(write_still=True)
