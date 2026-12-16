"""Make the FBX copy of a library set from its GLB, inside Blender.
GLB-ден FBX нұсқасын Blender арқылы жасайды.

Usage, either way:
    blender -b -P library/tools/blender_fbx.py -- library/humans/ual_mannequin/BalaKod_Human_UAL.glb
    python library/tools/blender_fbx.py library/humans/ual_mannequin/BalaKod_Human_UAL.glb   (pip package "bpy")

Writes <same name>.fbx next to the GLB: mesh + armature + every clip as its own take,
in centimetres-friendly FBX units, ready for Unity (Humanoid or Generic) and Unreal.
"""
import os
import sys

import bpy


def glb_arg():
    args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else sys.argv[1:]
    paths = [a for a in args if a.lower().endswith(".glb")]
    if not paths:
        sys.exit("give the .glb path")
    return os.path.abspath(paths[0])


def main():
    glb = glb_arg()
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.context.scene.render.fps = 30
    bpy.ops.import_scene.gltf(filepath=glb)
    arm = next(o for o in bpy.context.scene.objects if o.type == "ARMATURE")
    actions = sorted(a.name for a in bpy.data.actions)
    # keep every clip (FBX exporter only writes actions it can find; give them a user)
    for act in bpy.data.actions:
        act.use_fake_user = True
        # glTF key times are float32, so the last key can land a hair before its frame
        # (27.99998). Pin each range to whole frames or the exporter drops the last frame.
        start, end = act.frame_range
        act.use_frame_range = True
        act.frame_start = round(start)
        act.frame_end = max(round(end), round(start) + 1)
    out = os.path.splitext(glb)[0] + ".fbx"
    bpy.ops.export_scene.fbx(
        filepath=out,
        use_selection=False,
        apply_scale_options="FBX_SCALE_ALL",
        object_types={"ARMATURE", "MESH"},
        add_leaf_bones=False,
        bake_anim=True,
        bake_anim_use_all_bones=True,
        bake_anim_use_nla_strips=False,
        bake_anim_use_all_actions=True,
        bake_anim_force_startend_keying=True,
        bake_anim_simplify_factor=0.0,
        path_mode="COPY",
        embed_textures=True,
    )
    print(f"wrote {out} with {len(actions)} actions on armature {arm.name}")


main()
