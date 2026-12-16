#!/usr/bin/env python3
"""Generate examples/mannequin/mannequin.glb: a simple skinned humanoid with
Idle and Walk animations. Everything is generated from code here, so the model
is released under CC0 together with this script (no third-party assets).

Usage:  python3 tools/make_mannequin.py [output.glb]
"""
import json
import math
import struct
import sys

# ---------------------------------------------------------------- skeleton
# name, parent, rest head position (global, metres). Y up, model faces +Z,
# character's left side is +X (glTF convention). Bone names follow Godot's
# SkeletonProfileHumanoid so the model also works with Godot retargeting.
BONES = [
    ("Hips", None, (0.0, 0.95, 0.0)),
    ("Spine", "Hips", (0.0, 1.05, 0.0)),
    ("Chest", "Spine", (0.0, 1.25, 0.0)),
    ("Neck", "Chest", (0.0, 1.48, 0.0)),
    ("Head", "Neck", (0.0, 1.58, 0.0)),
]
for side, s in (("Left", 1.0), ("Right", -1.0)):
    BONES += [
        (side + "Shoulder", "Chest", (0.05 * s, 1.44, 0.0)),
        (side + "UpperArm", side + "Shoulder", (0.18 * s, 1.44, 0.0)),
        (side + "LowerArm", side + "UpperArm", (0.46 * s, 1.44, 0.0)),
        (side + "Hand", side + "LowerArm", (0.72 * s, 1.44, 0.0)),
        (side + "UpperLeg", "Hips", (0.10 * s, 0.90, 0.0)),
        (side + "LowerLeg", side + "UpperLeg", (0.10 * s, 0.50, 0.0)),
        (side + "Foot", side + "LowerLeg", (0.10 * s, 0.09, 0.0)),
        (side + "Toes", side + "Foot", (0.10 * s, 0.03, 0.13)),
    ]
BONE_INDEX = {b[0]: i for i, b in enumerate(BONES)}


def sub(a, b):
    return tuple(x - y for x, y in zip(a, b))


def add(a, b):
    return tuple(x + y for x, y in zip(a, b))


def mul(a, k):
    return tuple(x * k for x in a)


def norm(a):
    l = math.sqrt(sum(x * x for x in a))
    return tuple(x / l for x in a) if l > 1e-9 else (0.0, 0.0, 0.0)


def cross(a, b):
    return (a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0])


# ---------------------------------------------------------------- mesh parts
class Part:
    def __init__(self, material):
        self.material = material
        self.pos, self.nrm, self.joint, self.idx = [], [], [], []

    def add_tri_list(self, verts, norms, tris, bone):
        base = len(self.pos)
        self.pos += verts
        self.nrm += norms
        self.joint += [BONE_INDEX[bone]] * len(verts)
        self.idx += [base + t for t in tris]


def box(part, bone, center, size):
    hx, hy, hz = (s * 0.5 for s in size)
    faces = [
        ((1, 0, 0), [(1, -1, -1), (1, 1, -1), (1, 1, 1), (1, -1, 1)]),
        ((-1, 0, 0), [(-1, -1, 1), (-1, 1, 1), (-1, 1, -1), (-1, -1, -1)]),
        ((0, 1, 0), [(-1, 1, -1), (-1, 1, 1), (1, 1, 1), (1, 1, -1)]),
        ((0, -1, 0), [(-1, -1, 1), (-1, -1, -1), (1, -1, -1), (1, -1, 1)]),
        ((0, 0, 1), [(-1, -1, 1), (1, -1, 1), (1, 1, 1), (-1, 1, 1)]),
        ((0, 0, -1), [(1, -1, -1), (-1, -1, -1), (-1, 1, -1), (1, 1, -1)]),
    ]
    verts, norms, tris = [], [], []
    for n, quad in faces:
        b = len(verts)
        for c in quad:
            verts.append(add(center, (c[0] * hx, c[1] * hy, c[2] * hz)))
            norms.append(n)
        tris += [b, b + 1, b + 2, b, b + 2, b + 3]
    part.add_tri_list(verts, norms, tris, bone)


def ellipsoid(part, bone, center, radii, seg=14, rings=10):
    verts, norms, tris = [], [], []
    for r in range(rings + 1):
        v = math.pi * r / rings
        for s in range(seg + 1):
            u = 2 * math.pi * s / seg
            d = (math.sin(v) * math.cos(u), math.cos(v), math.sin(v) * math.sin(u))
            verts.append(add(center, (d[0] * radii[0], d[1] * radii[1], d[2] * radii[2])))
            norms.append(norm((d[0] / radii[0], d[1] / radii[1], d[2] / radii[2])))
    for r in range(rings):
        for s in range(seg):
            a = r * (seg + 1) + s
            b = a + seg + 1
            tris += [a, a + 1, b, a + 1, b + 1, b]
    part.add_tri_list(verts, norms, tris, bone)


def capsule(part, bone, p0, p1, radius, seg=12, rings=4):
    axis = norm(sub(p1, p0))
    length = math.sqrt(sum(x * x for x in sub(p1, p0)))
    ref = (0, 0, 1) if abs(axis[2]) < 0.9 else (1, 0, 0)
    t1 = norm(cross(axis, ref))
    t2 = cross(axis, t1)
    verts, norms, tris = [], [], []
    # rows: bottom hemisphere, top hemisphere
    rows = []
    for r in range(rings + 1):  # bottom cap from pole to equator
        a = -math.pi / 2 + (math.pi / 2) * r / rings
        rows.append((0.0, a))
    for r in range(rings + 1):  # top cap from equator to pole
        a = (math.pi / 2) * r / rings
        rows.append((length, a))
    for along, a in rows:
        for s in range(seg + 1):
            u = 2 * math.pi * s / seg
            ring = add(mul(t1, math.cos(u)), mul(t2, math.sin(u)))
            n = add(mul(ring, math.cos(a)), mul(axis, math.sin(a)))
            verts.append(add(add(p0, mul(axis, along)), mul(n, radius)))
            norms.append(norm(n))
    for r in range(len(rows) - 1):
        for s in range(seg):
            a = r * (seg + 1) + s
            b = a + seg + 1
            tris += [a, b, a + 1, a + 1, b, b + 1]
    part.add_tri_list(verts, norms, tris, bone)


body = Part(0)
accent = Part(1)
P = {b[0]: b[2] for b in BONES}

box(body, "Hips", (0, 0.93, 0), (0.30, 0.18, 0.19))
box(body, "Spine", (0, 1.13, 0), (0.27, 0.17, 0.17))
box(body, "Chest", (0, 1.34, 0), (0.36, 0.24, 0.21))
capsule(accent, "Neck", (0, 1.46, 0), (0, 1.58, 0), 0.045)
ellipsoid(body, "Head", (0, 1.69, 0.01), (0.095, 0.115, 0.105))
box(accent, "Head", (0, 1.68, 0.105), (0.03, 0.04, 0.04))  # nose shows facing
for side, s in (("Left", 1.0), ("Right", -1.0)):
    capsule(accent, side + "Shoulder", (0.06 * s, 1.43, 0), (0.17 * s, 1.43, 0), 0.05)
    capsule(body, side + "UpperArm", P[side + "UpperArm"], add(P[side + "LowerArm"], (-0.02 * s, 0, 0)), 0.05)
    capsule(body, side + "LowerArm", P[side + "LowerArm"], add(P[side + "Hand"], (-0.02 * s, 0, 0)), 0.04)
    box(accent, side + "Hand", (0.79 * s, 1.44, 0), (0.13, 0.03, 0.08))
    capsule(body, side + "UpperLeg", P[side + "UpperLeg"], (0.10 * s, 0.53, 0), 0.07)
    capsule(body, side + "LowerLeg", P[side + "LowerLeg"], (0.10 * s, 0.11, 0), 0.05)
    box(accent, side + "Foot", (0.10 * s, 0.04, 0.03), (0.09, 0.07, 0.18))
    box(accent, side + "Toes", (0.10 * s, 0.025, 0.16), (0.085, 0.05, 0.07))


# ---------------------------------------------------------------- animations
def quat_axis_angle(axis, deg):
    a = math.radians(deg) * 0.5
    x, y, z = norm(axis)
    return (x * math.sin(a), y * math.sin(a), z * math.sin(a), math.cos(a))


def anim_idle():
    times = [0.0, 1.0, 2.0]
    ch = {}
    breathe = [0.0, 2.5, 0.0]
    ch["LeftUpperArm"] = [quat_axis_angle((0, 0, 1), -72 + b) for b in breathe]
    ch["RightUpperArm"] = [quat_axis_angle((0, 0, 1), 72 - b) for b in breathe]
    ch["LeftLowerArm"] = [quat_axis_angle((0, 1, 0), -10) for _ in times]
    ch["RightLowerArm"] = [quat_axis_angle((0, 1, 0), 10) for _ in times]
    ch["Chest"] = [quat_axis_angle((1, 0, 0), -b) for b in breathe]
    return "Idle", times, ch


def anim_walk():
    n = 9
    T = 1.0
    times = [T * i / (n - 1) for i in range(n)]
    ch = {k: [] for k in ("LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg",
                           "LeftUpperArm", "RightUpperArm", "LeftLowerArm", "RightLowerArm", "Spine")}
    for t in times:
        ph = 2 * math.pi * t / T
        sw = math.sin(ph)
        ch["LeftUpperLeg"].append(quat_axis_angle((1, 0, 0), -28 * sw))
        ch["RightUpperLeg"].append(quat_axis_angle((1, 0, 0), 28 * sw))
        ch["LeftLowerLeg"].append(quat_axis_angle((1, 0, 0), 35 * max(0.0, math.sin(ph + 1.2)) + 5))
        ch["RightLowerLeg"].append(quat_axis_angle((1, 0, 0), 35 * max(0.0, math.sin(ph + 1.2 + math.pi)) + 5))
        down_l = quat_axis_angle((0, 0, 1), -75)
        down_r = quat_axis_angle((0, 0, 1), 75)
        ch["LeftUpperArm"].append(qmul(quat_axis_angle((1, 0, 0), 22 * sw), down_l))
        ch["RightUpperArm"].append(qmul(quat_axis_angle((1, 0, 0), -22 * sw), down_r))
        ch["LeftLowerArm"].append(quat_axis_angle((0, 1, 0), -20))
        ch["RightLowerArm"].append(quat_axis_angle((0, 1, 0), 20))
        ch["Spine"].append(quat_axis_angle((0, 1, 0), 6 * sw))
    return "Walk", times, ch


def qmul(a, b):
    ax, ay, az, aw = a
    bx, by, bz, bw = b
    return (aw * bx + ax * bw + ay * bz - az * by,
            aw * by - ax * bz + ay * bw + az * bx,
            aw * bz + ax * by - ay * bx + az * bw,
            aw * bw - ax * bx - ay * by - az * bz)


# ---------------------------------------------------------------- write glTF
class Builder:
    def __init__(self):
        self.bin = bytearray()
        self.views, self.accessors = [], []

    def blob(self, data, target=None):
        while len(self.bin) % 4:
            self.bin.append(0)
        off = len(self.bin)
        self.bin += data
        v = {"buffer": 0, "byteOffset": off, "byteLength": len(data)}
        if target:
            v["target"] = target
        self.views.append(v)
        return len(self.views) - 1

    def accessor(self, fmt, ctype, gtype, items, target=None, minmax=False):
        data = b"".join(struct.pack(fmt, *(it if isinstance(it, (tuple, list)) else (it,))) for it in items)
        view = self.blob(data, target)
        acc = {"bufferView": view, "componentType": ctype, "count": len(items), "type": gtype}
        if minmax:
            dims = len(items[0])
            acc["min"] = [min(it[d] for it in items) for d in range(dims)]
            acc["max"] = [max(it[d] for it in items) for d in range(dims)]
        self.accessors.append(acc)
        return len(self.accessors) - 1


def main(out):
    b = Builder()
    nodes = []
    for name, parent, head in BONES:
        ph = P[parent] if parent else (0, 0, 0)
        nodes.append({"name": name, "translation": list(sub(head, ph))})
    for i, (name, parent, _h) in enumerate(BONES):
        if parent:
            nodes[BONE_INDEX[parent]].setdefault("children", []).append(i)

    prims = []
    materials = [
        {"name": "MannequinBody", "pbrMetallicRoughness": {"baseColorFactor": [0.86, 0.62, 0.38, 1], "metallicFactor": 0.0, "roughnessFactor": 0.7}},
        {"name": "MannequinJoints", "pbrMetallicRoughness": {"baseColorFactor": [0.22, 0.24, 0.30, 1], "metallicFactor": 0.0, "roughnessFactor": 0.6}},
    ]
    for part in (body, accent):
        attrs = {
            "POSITION": b.accessor("<3f", 5126, "VEC3", part.pos, 34962, minmax=True),
            "NORMAL": b.accessor("<3f", 5126, "VEC3", part.nrm, 34962),
            "JOINTS_0": b.accessor("<4H", 5123, "VEC4", [(j, 0, 0, 0) for j in part.joint], 34962),
            "WEIGHTS_0": b.accessor("<4f", 5126, "VEC4", [(1.0, 0.0, 0.0, 0.0)] * len(part.pos), 34962),
        }
        ind = b.accessor("<I", 5125, "SCALAR", part.idx, 34963)
        prims.append({"attributes": attrs, "indices": ind, "material": part.material})

    ibm = []
    for _n, _p, head in BONES:
        ibm.append((1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0, -head[0], -head[1], -head[2], 1))
    ibm_acc = b.accessor("<16f", 5126, "MAT4", ibm)

    mesh_node = len(nodes)
    nodes.append({"name": "MannequinMesh", "mesh": 0, "skin": 0})
    root_node = len(nodes)
    nodes.append({"name": "Mannequin", "children": [BONE_INDEX["Hips"], mesh_node]})

    animations = []
    for name, times, ch in (anim_idle(), anim_walk()):
        t_acc = b.accessor("<f", 5126, "SCALAR", times, minmax=False)
        b.accessors[t_acc]["min"] = [min(times)]
        b.accessors[t_acc]["max"] = [max(times)]
        samplers, channels = [], []
        for bone, quats in ch.items():
            q_acc = b.accessor("<4f", 5126, "VEC4", quats)
            samplers.append({"input": t_acc, "output": q_acc, "interpolation": "LINEAR"})
            channels.append({"sampler": len(samplers) - 1, "target": {"node": BONE_INDEX[bone], "path": "rotation"}})
        animations.append({"name": name, "samplers": samplers, "channels": channels})

    gltf = {
        "asset": {"version": "2.0", "generator": "Bala Kod make_mannequin.py",
                  "copyright": "CC0 1.0 - generated by tools/make_mannequin.py (Bala Kod)"},
        "scene": 0,
        "scenes": [{"name": "Mannequin", "nodes": [root_node]}],
        "nodes": nodes,
        "meshes": [{"name": "MannequinMesh", "primitives": prims}],
        "materials": materials,
        "skins": [{"name": "MannequinSkin", "joints": list(range(len(BONES))), "inverseBindMatrices": ibm_acc,
                   "skeleton": BONE_INDEX["Hips"]}],
        "animations": animations,
        "buffers": [{"byteLength": 0}],
        "bufferViews": b.views,
        "accessors": b.accessors,
    }
    while len(b.bin) % 4:
        b.bin.append(0)
    gltf["buffers"][0]["byteLength"] = len(b.bin)
    js = json.dumps(gltf, separators=(",", ":")).encode()
    while len(js) % 4:
        js += b" "
    total = 12 + 8 + len(js) + 8 + len(b.bin)
    with open(out, "wb") as f:
        f.write(struct.pack("<III", 0x46546C67, 2, total))
        f.write(struct.pack("<II", len(js), 0x4E4F534A))
        f.write(js)
        f.write(struct.pack("<II", len(b.bin), 0x004E4942))
        f.write(b.bin)
    print("wrote", out, total, "bytes,", len(BONES), "bones,", len(body.pos) + len(accent.pos), "vertices")


if __name__ == "__main__":
    main(sys.argv[1] if len(sys.argv) > 1 else "examples/mannequin/mannequin.glb")
