"""Check that the GLB, BVH and FBX copies of a set play the same motion, inside Blender.
Үш пішім (GLB, BVH, FBX) бірдей қозғалыс беретінін Blender ішінде тексереді.

Usage:
    python library/tools/verify.py library/humans/ual_mannequin        (pip package "bpy")
    blender -b -P library/tools/verify.py -- library/humans/ual_mannequin

For every clip it samples 5 moments (start, 1/4, 1/2, 3/4, end) and compares the world
position of every bone head against the GLB. Fails (exit 1) if any bone is off by more
than TOLERANCE metres. Prints the worst bone per format.
"""
import json
import math
import os
import sys

import bpy

TOLERANCE = 0.005  # 5 mm
FPS = 30


def set_dir():
    args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else sys.argv[1:]
    if not args:
        sys.exit("give the set folder, e.g. library/humans/ual_mannequin")
    return os.path.abspath(args[0])


def fresh():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.context.scene.render.fps = FPS
    bpy.context.scene.render.fps_base = 1.0


def armature():
    return next(o for o in bpy.context.scene.objects if o.type == "ARMATURE")


def assign(obj, action):
    if obj.animation_data is None:
        obj.animation_data_create()
    obj.animation_data.action = action
    slots = getattr(action, "slots", None)
    if slots and len(slots) and getattr(obj.animation_data, "action_slot", None) is None:
        obj.animation_data.action_slot = slots[0]


DEFORM = None  # names of bones that move the mesh; set after the GLB import


def deform_bones(arm):
    """Bones that carry skin weights. Helper bones (IK targets, foot-roll
    controls) move no vertices; some rigs scale them to zero, which BVH cannot
    store, so they are left out of the comparison."""
    names = set()
    for o in bpy.context.scene.objects:
        if o.type != "MESH" or not any(m.type == "ARMATURE" and m.object == arm for m in o.modifiers):
            continue
        used = {g.group for v in o.data.vertices for g in v.groups if g.weight > 0}
        names |= {vg.name for vg in o.vertex_groups if vg.index in used}
    return names & {b.name for b in arm.data.bones}


def heads(obj, frame, only=True):
    scene = bpy.context.scene
    whole = math.floor(frame)
    scene.frame_set(whole, subframe=frame - whole)
    mw = obj.matrix_world
    return {pb.name: (mw @ pb.head).copy() for pb in obj.pose.bones if not only or DEFORM is None or pb.name in DEFORM}


def sample_times(length):
    frames = round(length * FPS)
    return sorted({round(frames * k / 4) / FPS for k in range(5)})


def compare(ref, got, label, worst):
    common = set(ref) & set(got)
    if len(common) < len(ref) * 0.9:
        raise SystemExit(f"{label}: only {len(common)} of {len(ref)} bones found")
    for b in common:
        d = (ref[b] - got[b]).length
        if d > worst[0]:
            worst[:] = [d, label, b]


def main():
    folder = set_dir()
    info = json.load(open(os.path.join(folder, "clips.json")))
    name = info["set"]
    clips = {c["name"]: c for c in info["clips"]}

    # reference: the GLB as Blender imports it
    fresh()
    bpy.ops.import_scene.gltf(filepath=os.path.join(folder, name + ".glb"))
    arm = armature()
    global DEFORM
    DEFORM = deform_bones(arm)
    helpers = sorted(b.name for b in arm.data.bones if b.name not in DEFORM)
    print(f"Comparing {len(DEFORM)} skin-weighted bones; left out {len(helpers)} helper bones: {', '.join(helpers) or 'none'}")
    acts = {a.name: a for a in bpy.data.actions}
    missing = [c for c in clips if c not in acts]
    if missing:
        raise SystemExit(f"GLB: clips missing in Blender: {missing[:5]}")
    ref = {}
    for cname, c in clips.items():
        act = acts[cname]
        assign(arm, act)
        start = act.frame_range[0]
        ref[cname] = {t: heads(arm, start + t * FPS) for t in sample_times(c["length"])}
        # length check: Blender's frame range must match the manifest
        got_len = (act.frame_range[1] - act.frame_range[0]) / FPS
        if abs(got_len - c["length"]) > 1.5 / FPS and c["length"] > 0:
            raise SystemExit(f"GLB {cname}: length {got_len:.3f}s, manifest says {c['length']}s")
    print(f"GLB: {len(ref)} clips imported, {len(arm.pose.bones)} bones")

    ok = True
    # Sources: clips copied as they are must move exactly like the source files they came from
    # (this proves the bone renaming of a second rig loses nothing).
    spec = json.load(open(os.path.join(folder, "spec.json")))
    root_dir = os.path.abspath(os.path.join(folder, "..", "..", ".."))
    for sid in spec.get("import_all", []):
        src = spec["sources"][sid]
        names = [c for c, v in clips.items() if v["kind"] == "original" and v.get("source", sid) == sid]
        fresh()
        bpy.ops.import_scene.gltf(filepath=os.path.join(root_dir, src["file"]))
        s_arm = armature()
        s_acts = {a.name: a for a in bpy.data.actions}
        bone_map = src.get("bone_map") or {}
        worst = [0.0, "", ""]
        checked = 0
        for cname in names:
            if cname not in s_acts:
                continue
            assign(s_arm, s_acts[cname])
            start = s_acts[cname].frame_range[0]
            for t, r in ref[cname].items():
                got = {bone_map.get(k, k): v for k, v in heads(s_arm, start + t * FPS, only=False).items()}
                got = {k: v for k, v in got.items() if k in DEFORM}
                compare({k: v for k, v in r.items() if k in got}, got, f"source {sid} {cname} t={t:.2f}", worst)
            checked += 1
        print(f"Source {sid}: {checked} clips, worst {worst[0] * 1000:.2f} mm ({worst[1]}, {worst[2]})")
        ok &= worst[0] <= TOLERANCE

    # BVH: one file per clip, frame 1 = time 0
    worst = [0.0, "", ""]
    for cname, c in clips.items():
        fresh()
        bpy.ops.import_anim.bvh(
            filepath=os.path.join(folder, "bvh", cname + ".bvh"), global_scale=0.01, frame_start=1,
            rotate_mode="NATIVE", axis_forward="-Z", axis_up="Y", update_scene_fps=False,
            update_scene_duration=False, use_fps_scale=False)
        b = armature()
        if c.get("scales_bones"):
            continue  # BVH has no scale channel; the file must load, the motion is not compared
        for t, r in ref[cname].items():
            compare(r, heads(b, 1 + t * FPS), f"BVH {cname} t={t:.2f}", worst)
    scaled = [n for n, c in clips.items() if c.get("scales_bones")]
    print(f"BVH: {len(clips)} clips, worst {worst[0] * 1000:.2f} mm ({worst[1]}, {worst[2]})"
          + (f"; loaded but not compared (scale, which BVH cannot store): {', '.join(scaled)}" if scaled else ""))
    ok &= worst[0] <= TOLERANCE

    # FBX: the whole set, one take per clip
    fbx = os.path.join(folder, name + ".fbx")
    if os.path.exists(fbx):
        fresh()
        bpy.ops.import_scene.fbx(filepath=fbx, use_anim=True, ignore_leaf_bones=False, automatic_bone_orientation=False)
        f = armature()
        by_clip = {}
        for a in bpy.data.actions:
            by_clip[a.name.split("|")[-1]] = a
        missing = [c for c in clips if c not in by_clip]
        if missing:
            raise SystemExit(f"FBX: clips missing: {missing[:5]} (found e.g. {list(by_clip)[:3]})")
        worst = [0.0, "", ""]
        for cname, c in clips.items():
            act = by_clip[cname]
            assign(f, act)
            start = act.frame_range[0]
            for t, r in ref[cname].items():
                compare(r, heads(f, start + t * FPS), f"FBX {cname} t={t:.2f}", worst)
        print(f"FBX: {len(clips)} clips, worst {worst[0] * 1000:.2f} mm ({worst[1]}, {worst[2]})")
        ok &= worst[0] <= TOLERANCE
    else:
        print("FBX: no file, skipped")

    print("PASS" if ok else f"FAIL (tolerance {TOLERANCE * 1000:.0f} mm)")
    sys.exit(0 if ok else 1)


main()
