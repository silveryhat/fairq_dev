#!/usr/bin/env python3
"""
Blender Headless Isometric Cel-Shaded Sprite Renderer (Blender 4.2 - 5.x compatible)
Features:
  - Supports BOTH multi-animation Meshy .glb bundles (1 file per character) AND single-animation .glb files
  - Case/typo-tolerant action mapping; ignores Meshy default 'Running' and 'Walking' when custom 'Walk' exists
  - 2-step cel shading preserving Meshy normal maps & warm hair/skin tones
  - Thin 1.5px #4A3528 outer silhouette + smooth, subtle anti-aliased inner depth-step lines
  - Excludes glTF bone-widget helper meshes (e.g. Meshy Icosphere at z=-1) so shoe soles anchor cleanly at y=434
  - Automatic per-frame XY centering for root-motion walk cycles
  - Oriented tail-only procedural swim bend for static koi fish .glb models

Usage:
  All characters:  blender --background --python blender_render_sprites.py -- --input raw_3d --output raw_renders
  Single pilot:    blender --background --python blender_render_sprites.py -- --only tech_f_01 --overwrite
"""
import argparse
import json
import math
import re
import sys
from collections import defaultdict
from pathlib import Path

import bpy
import numpy as np
from mathutils import Vector

REPO_ROOT = Path(__file__).resolve().parents[2]
OUTLINE_SRGB = np.array([74.0 / 255.0, 53.0 / 255.0, 40.0 / 255.0], dtype=np.float32)  # #4A3528
ISO_PITCH_RAD = math.radians(60.0)        # 30 deg above floor = exact 2:1 dimetric
FRAME_W, FRAME_H = 400, 480               # @2x canvas (200x240 @1x); standing height ~381px, feet at y=434
FRAME_H_WALK = 528                        # @2x walk canvas (+48px bottom margin so striding back shoe never clips)
PX_PER_M_2X = FRAME_H / 1.80              # 266.6667 px/m at @2x (133.3333 px/m at @1x, 400.0 px/m at @3x)
BUST_SIZE = 240                           # @2x 2D roster portrait (120x120 @1x)
MAX_FRAMES_PER_ANIM = 12                  # Keeps sprite sheets compact & <= 24fps smooth
DEPTH_SCALE_MAX_M = 20.0                  # Normalizes View Z Depth cleanly into [0, 1] float EXR

# For -Y-facing Meshy assets:
#   Cam_SE (-45 deg) looks NE so asset faces SE; Cam_SW (+45 deg) looks NW so asset faces SW (X-mirror of Cam_SE).
#   Cam_NW (+135 deg) looks SW so asset faces NW; Cam_NE (-135 deg) looks SE so asset faces NE (X-mirror of Cam_NW).
AZIMUTH_SE_DEG = -45.0
AZIMUTH_SW_DEG = 45.0
AZIMUTH_NW_DEG = 135.0
AZIMUTH_NE_DEG = -135.0

ANGLE_TO_AZIMUTH = {
    "SE": AZIMUTH_SE_DEG,
    "SW": AZIMUTH_SW_DEG,
    "NW": AZIMUTH_NW_DEG,
    "NE": AZIMUTH_NE_DEG,
}
ANGLE_FILE_TOKENS = {"SE": "ang_000_SE", "SW": "ang_090_SW", "NW": "ang_180_NW", "NE": "ang_270_NE"}

# 3D interlocking seating furniture calibrated to 1.65m character scale.
# Each Meshy 7 GLB faces -Y natively (rot_z_deg=0).
FURNITURE_3D_CONFIG = {
    "nail_desk_unit": {
        "target_height_m": 1.19,   # tabletop ~0.72-0.76m, arching LED lamp to 1.19m (~180px @1x)
        "canonical_angle": "SW",
        "category": "work_area",
        "layer_role": "nail_station_desk",
        "footprint_tiles": [1.5, 0.8],
    },
    "nail_client_chair": {
        "target_height_m": 0.86,   # seat ~0.42m, backrest to 0.86m (~88px @1x)
        "canonical_angle": "NE",
        "category": "work_area",
        "layer_role": "nail_station_client_chair",
        "footprint_tiles": [0.8, 0.8],
    },
    "nail_tech_stool": {
        "target_height_m": 0.52,   # rolling stool seat at 0.52m (~64px @1x)
        "canonical_angle": "SW",
        "category": "work_area",
        "layer_role": "nail_station_tech_stool",
        "footprint_tiles": [0.6, 0.6],
    },
    "pedicure_chair_basin": {
        "target_height_m": 1.24,   # throne backrest 1.24m, basin in front (~180px @1x)
        "canonical_angle": "SW",
        "category": "work_area",
        "layer_role": "pedicure_station_chair",
        "footprint_tiles": [1.2, 1.6],
    },
    "pedicure_tech_stool": {
        "target_height_m": 0.38,   # low rolling ottoman stool (~68px @1x)
        "canonical_angle": "SW",
        "category": "work_area",
        "layer_role": "pedicure_station_stool",
        "footprint_tiles": [0.6, 0.6],
    },
    "waiting_massage_chair": {
        "target_height_m": 1.06,   # reclined spa lounge chair (~185px @1x)
        "canonical_angle": "SW",
        "category": "waiting_area",
        "layer_role": "waiting_chair",
        "footprint_tiles": [1.1, 1.5],
    },
}

# Optional per-animation character X-axis pitch (degrees; negative leans backward into a reclined chair).
ANIM_CHAR_PITCH_DEG = {
    "seated_waiting": -18.0,
}

# Optional per-animation upward gaze tilt (degrees around local bone X; negative tilts chin UP),
# distributed smoothly across Spine2 (25%), Neck (35%), and Head (40%) via post-animation COPY_ROTATION constraints.
ANIM_HEAD_TILT_DEG = {
    "seated_work": -36.0,
    "seated_happy": 22.0,
}

# Per-(anim_name, render_angle) Holdout furniture placements in canonical salon world coordinates
# (where the seated character's grounded origin is (0, 0, 0) facing -Y in the target SW or NE view).
# For render_angle="SE" (mirrored to SW at runtime) or "NW" (mirrored to NE at runtime),
# Blender automatically X-mirrors the Holdout furniture so the cutout aligns pixel-for-pixel after mirroring.
STATION_HOLDOUT_CONFIG = {
    # Nail Desk Tech (SW): tech sits on nail_tech_stool facing -Y across nail_desk_unit
    # Raised +5cm (desk & stool at z=-0.05) so wrists and hands rest 100% on top of the tabletop.
    ("seated_work", "SE"): [
        {"id": "nail_tech_stool", "pos": (0.00, 0.14, -0.05), "rot_z_deg": 0.0},
        {"id": "nail_desk_unit", "pos": (0.00, -0.40, -0.05), "rot_z_deg": 0.0},
    ],
    ("seated_happy", "SE"): [
        {"id": "nail_tech_stool", "pos": (0.00, 0.14, -0.05), "rot_z_deg": 0.0},
        {"id": "nail_desk_unit", "pos": (0.00, -0.40, -0.05), "rot_z_deg": 0.0},
    ],
    # Nail Desk Client (NE): client sits on nail_client_chair facing -Y across nail_desk_unit (rotated 180 in NE frame)
    # Raised +9cm onto seat cushion (chair + desk share floor z=-0.09) so full torso & thighs sit cleanly on top.
    ("seated_nail", "NW"): [
        {"id": "nail_client_chair", "pos": (0.00, 0.08, -0.09), "rot_z_deg": 0.0},
        {"id": "nail_desk_unit", "pos": (0.00, -0.46, -0.09), "rot_z_deg": 180.0},
    ],
    # Pedicure Client (SW): client reclines in pedicure_chair_basin facing -Y, raised +5cm (z=-0.23) and shifted
    # +7cm forward toward the tech (basin fy=+0.03) so pants cuffs dip directly into the turquoise water surface.
    ("seated_pedi", "SE"): [
        {"id": "pedicure_chair_basin", "pos": (0.00, 0.03, -0.23), "rot_z_deg": 0.0},
        {"holdout_box": True, "pos": (0.00, -0.39, -0.02), "size": (0.76, 0.72, 0.34)},
    ],
    # Pedicure Tech (NE): tech sits on pedicure_tech_stool facing -Y toward pedicure_chair_basin
    ("seated_work", "NW"): [
        {"id": "pedicure_tech_stool", "pos": (0.00, 0.12, 0.00), "rot_z_deg": 180.0},
        {"id": "pedicure_chair_basin", "pos": (0.00, -1.00, 0.00), "rot_z_deg": 180.0},
    ],
    ("seated_happy", "NW"): [
        {"id": "pedicure_tech_stool", "pos": (0.00, 0.12, 0.00), "rot_z_deg": 180.0},
        {"id": "pedicure_chair_basin", "pos": (0.00, -1.00, 0.00), "rot_z_deg": 180.0},
    ],
    # Waiting Client (SW): client reclines (-18 deg pitch) squarely in the seat pocket of waiting_massage_chair
    ("seated_waiting", "SE"): [
        {"id": "waiting_massage_chair", "pos": (0.00, 0.06, -0.22), "rot_z_deg": 0.0},
    ],
}

ACTION_ALIASES = {
    # Tech animations (9)
    "idle": "idle",
    "walk": "walk",
    "seated_work": "seated_work",
    "seated_happy": "seated_happy",
    "wave": "wave",
    "air_kiss": "air_kiss",
    "airkiss": "air_kiss",
    "balloon": "balloon",
    "tickled": "tickled",
    "tickle": "tickled",
    "dodge": "dodge",
    "dogde": "dodge",
    # Client animations (5)
    "stand_idle": "stand_idle",
    "standing_idle": "stand_idle",
    "seated_nail": "seated_nail",
    "seated_pedi": "seated_pedi",
    "seated_waiting": "seated_waiting",
}

MESHY_DEFAULT_IGNORES = {"running", "walking"}


def clear_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def setup_render(samples=16):
    scene = bpy.context.scene
    ids = [e.identifier for e in scene.render.bl_rna.properties["engine"].enum_items]
    scene.render.engine = "BLENDER_EEVEE" if "BLENDER_EEVEE" in ids else "BLENDER_EEVEE_NEXT"
    scene.render.film_transparent = True
    scene.render.use_freestyle = False
    scene.render.image_settings.file_format = "PNG"
    scene.render.image_settings.color_mode = "RGBA"
    if hasattr(scene.eevee, "taa_render_samples"):
        scene.eevee.taa_render_samples = samples
    scene.view_settings.view_transform = "Standard"

    sun_data = bpy.data.lights.new("SpaSun", type="SUN")
    sun_data.energy = 2.3
    sun_obj = bpy.data.objects.new("SpaSun", sun_data)
    sun_obj.rotation_euler = (math.radians(40), math.radians(-24), math.radians(-12))
    scene.collection.objects.link(sun_obj)

    world = bpy.data.worlds.new("SpaWorld")
    world.use_nodes = True
    bg = world.node_tree.nodes.get("Background")
    if bg:
        bg.inputs[0].default_value = (1.0, 0.97, 0.93, 1.0)
        bg.inputs[1].default_value = 0.55
    scene.world = world


def get_or_create_holdout_mat():
    """ShaderNodeHoldout material (double-sided so X-mirrored furniture cuts out cleanly)."""
    mat = bpy.data.materials.get("FairQ_Holdout")
    if mat:
        return mat
    mat = bpy.data.materials.new("FairQ_Holdout")
    mat.use_nodes = True
    if hasattr(mat, "use_backface_culling"):
        mat.use_backface_culling = False
    nt = mat.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    holdout = nt.nodes.new("ShaderNodeHoldout")
    nt.links.new(holdout.outputs["Holdout"], out.inputs["Surface"])
    return mat


def assign_material_to_meshes(meshes, mat):
    """Replace all material slots on meshes with a single material, returning original slots for restore."""
    saved = []
    for m in meshes:
        orig = [slot.material for slot in m.material_slots]
        saved.append((m, orig))
        if len(m.data.materials) == 0:
            m.data.materials.append(mat)
        else:
            for i in range(len(m.data.materials)):
                m.data.materials[i] = mat
    return saved


def restore_materials(saved):
    for m, orig in saved:
        if not orig:
            m.data.materials.clear()
        else:
            for i, mat in enumerate(orig):
                if i < len(m.data.materials):
                    m.data.materials[i] = mat


def get_or_create_depth_mat():
    """Single-node View Z Depth -> Emission override material (works across Blender 4.2 - 5.x)."""
    mat = bpy.data.materials.get("FairQ_DepthOverride")
    if mat:
        return mat
    mat = bpy.data.materials.new("FairQ_DepthOverride")
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    cam_data = nt.nodes.new("ShaderNodeCameraData")
    div = nt.nodes.new("ShaderNodeMath")
    div.operation = "DIVIDE"
    div.inputs[1].default_value = DEPTH_SCALE_MAX_M
    emis = nt.nodes.new("ShaderNodeEmission")
    emis.inputs["Strength"].default_value = 1.0
    nt.links.new(cam_data.outputs["View Z Depth"], div.inputs[0])
    nt.links.new(div.outputs["Value"], emis.inputs["Color"])
    nt.links.new(emis.outputs["Emission"], out.inputs["Surface"])
    return mat


def find_base_color_tex(nt, bsdf):
    """Walk upstream from Principled BSDF Base Color so normal/roughness maps are never picked by mistake."""
    if bsdf and "Base Color" in bsdf.inputs:
        queue = [lnk.from_node for lnk in bsdf.inputs["Base Color"].links]
        visited = set()
        while queue:
            node = queue.pop(0)
            if node in visited:
                continue
            visited.add(node)
            if node.type == "TEX_IMAGE" and node.image:
                return node
            for inp in node.inputs:
                for lnk in inp.links:
                    queue.append(lnk.from_node)
    skip_tokens = ("normal", "rough", "metal", "ao", "occlusion", "orm", "bump", "height")
    for n in nt.nodes:
        if n.type == "TEX_IMAGE" and n.image:
            if not any(tok in n.image.name.lower() for tok in skip_tokens):
                return n
    return next((n for n in nt.nodes if n.type == "TEX_IMAGE" and n.image), None)


def apply_toon_shader(mesh_obj):
    """Clean 2-step cel shader preserving original hair/skin colors and normal-mapped cloth seams."""
    for slot in mesh_obj.material_slots:
        mat = slot.material
        if not mat or not mat.use_nodes:
            continue
        nt = mat.node_tree
        out_node = next((n for n in nt.nodes if n.type == "OUTPUT_MATERIAL"), None)
        if not out_node:
            continue

        bsdf = next((n for n in nt.nodes if n.type == "BSDF_PRINCIPLED"), None)
        tex_node = find_base_color_tex(nt, bsdf)

        diff = nt.nodes.new("ShaderNodeBsdfDiffuse")
        if bsdf and "Normal" in bsdf.inputs and bsdf.inputs["Normal"].links:
            nt.links.new(bsdf.inputs["Normal"].links[0].from_socket, diff.inputs["Normal"])

        s2rgb = nt.nodes.new("ShaderNodeShaderToRGB")
        ramp = nt.nodes.new("ShaderNodeValToRGB")
        ramp.color_ramp.interpolation = "CONSTANT"
        ramp.color_ramp.elements[0].position = 0.0
        ramp.color_ramp.elements[0].color = (0.80, 0.76, 0.74, 1.0)
        ramp.color_ramp.elements[1].position = 0.32
        ramp.color_ramp.elements[1].color = (1.0, 1.0, 1.0, 1.0)

        mix_mul = nt.nodes.new("ShaderNodeMix")
        mix_mul.data_type = "RGBA"
        mix_mul.blend_type = "MULTIPLY"
        mix_mul.inputs["Factor"].default_value = 1.0
        color_inputs = [s for s in mix_mul.inputs if s.type == "RGBA"]
        color_out = next(s for s in mix_mul.outputs if s.type == "RGBA")

        emis = nt.nodes.new("ShaderNodeEmission")
        if tex_node:
            nt.links.new(tex_node.outputs["Color"], color_inputs[0])
        else:
            base_col = bsdf.inputs["Base Color"].default_value if bsdf else (0.9, 0.85, 0.8, 1.0)
            color_inputs[0].default_value = base_col

        nt.links.new(diff.outputs["BSDF"], s2rgb.inputs["Shader"])
        nt.links.new(s2rgb.outputs["Color"], ramp.inputs["Fac"])
        nt.links.new(ramp.outputs["Color"], color_inputs[1])
        nt.links.new(color_out, emis.inputs["Color"])
        nt.links.new(emis.outputs["Emission"], out_node.inputs["Surface"])


def apply_thin_uniform_outlines(
    png_path: Path,
    depth_exr_path: Path,
    outer_radius_px: float = 1.5,
    step_threshold_m: float = 0.036,
    inner_opacity: float = 0.38,
    holdout_depth_exr_path: Path | None = None,
):
    """
    1. Smooth anti-aliased depth-step filter draws subtle ~1.2px #4A3528 lines ONLY on true >3.6cm overlaps.
    2. Thin outer silhouette contour frames the subject cleanly.
    3. When holdout_depth_exr_path is provided, suppresses outer silhouette pixels where Holdout furniture
       is closer to the camera than the adjacent character pixel (zero outline bleed onto chairs/desks,
       while keeping crisp outlines on body parts in front of furniture like hands on a tabletop).
    """
    img = bpy.data.images.load(str(png_path.resolve()), check_existing=False)
    w, h = img.size
    if w == 0 or h == 0:
        bpy.data.images.remove(img)
        return

    buf = np.empty(w * h * 4, dtype=np.float32)
    img.pixels.foreach_get(buf)
    rgba = buf.reshape((h, w, 4))
    fg_rgb = rgba[:, :, :3].copy()
    fg_a = rgba[:, :, 3]

    char_depth_m = None
    char_valid_d = None

    if depth_exr_path.exists():
        d_img = bpy.data.images.load(str(depth_exr_path.resolve()), check_existing=False)
        d_buf = np.empty(w * h * 4, dtype=np.float32)
        d_img.pixels.foreach_get(d_buf)
        d_rgba = d_buf.reshape((h, w, 4))
        bpy.data.images.remove(d_img)

        depth_m = d_rgba[:, :, 0] * DEPTH_SCALE_MAX_M
        valid_d = (d_rgba[:, :, 3] > 0.5) & (fg_a > 0.25)
        char_depth_m = depth_m
        char_valid_d = valid_d

        if inner_opacity > 0.0:
            safe_d = np.where(valid_d, depth_m, 1e9)
            pad_d = np.pad(safe_d, 1, mode="constant", constant_values=1e9)
            pad_v = np.pad(valid_d, 1, mode="constant", constant_values=False)

            c = safe_d
            raw_step = np.zeros_like(c)
            for dy, dx in ((0, 1), (1, 0), (1, 1), (1, -1)):
                a = pad_d[1 + dy:1 + dy + h, 1 + dx:1 + dx + w]
                b = pad_d[1 - dy:1 - dy + h, 1 - dx:1 - dx + w]
                va = pad_v[1 + dy:1 + dy + h, 1 + dx:1 + dx + w]
                vb = pad_v[1 - dy:1 - dy + h, 1 - dx:1 - dx + w]
                both_in = valid_d & va & vb
                step_ab = np.where(both_in, (c - a) - 1.15 * np.abs(b - c), 0.0)
                step_ba = np.where(both_in, (c - b) - 1.15 * np.abs(a - c), 0.0)
                raw_step = np.maximum(raw_step, np.maximum(step_ab, step_ba))

            raw_line = np.clip((raw_step - step_threshold_m) / 0.030, 0.0, 1.0)
            pad_l = np.pad(raw_line, 1, mode="constant", constant_values=0.0)
            aa_line = (
                raw_line * 0.44
                + (pad_l[0:h, 1:1 + w] + pad_l[2:2 + h, 1:1 + w] + pad_l[1:1 + h, 0:w] + pad_l[1:1 + h, 2:2 + w]) * 0.11
                + (pad_l[0:h, 0:w] + pad_l[0:h, 2:2 + w] + pad_l[2:2 + h, 0:w] + pad_l[2:2 + h, 2:2 + w]) * 0.03
            )
            aa_line = np.clip(aa_line * 1.45, 0.0, 1.0)

            line_alpha = np.where(valid_d, aa_line * inner_opacity, 0.0)
            fg_rgb = fg_rgb * (1.0 - line_alpha[..., None]) + OUTLINE_SRGB[None, None, :] * line_alpha[..., None]

    r_ceil = int(math.ceil(outer_radius_px + 0.75))
    pad_a = np.pad(fg_a, r_ceil, mode="constant", constant_values=0.0)
    dilated = np.zeros_like(fg_a)

    for dy in range(-r_ceil, r_ceil + 1):
        for dx in range(-r_ceil, r_ceil + 1):
            dist = math.hypot(dx, dy)
            weight = min(1.0, max(0.0, outer_radius_px + 0.5 - dist))
            if weight <= 0.0:
                continue
            y0 = r_ceil + dy
            x0 = r_ceil + dx
            shifted = pad_a[y0:y0 + h, x0:x0 + w]
            dilated = np.maximum(dilated, shifted * weight)

    if holdout_depth_exr_path is not None and holdout_depth_exr_path.exists() and char_depth_m is not None:
        h_img = bpy.data.images.load(str(holdout_depth_exr_path.resolve()), check_existing=False)
        h_buf = np.empty(w * h * 4, dtype=np.float32)
        h_img.pixels.foreach_get(h_buf)
        h_rgba = h_buf.reshape((h, w, 4))
        bpy.data.images.remove(h_img)

        holdout_a = np.clip(h_rgba[:, :, 3], 0.0, 1.0)
        holdout_d = np.where(holdout_a > 0.15, h_rgba[:, :, 0] * DEPTH_SCALE_MAX_M, 1e9)

        # Find nearest character depth within the outline dilation radius
        safe_cd = np.where(char_valid_d, char_depth_m, 1e9)
        pad_cd = np.pad(safe_cd, r_ceil, mode="constant", constant_values=1e9)
        min_nb_cd = np.full_like(safe_cd, 1e9)
        for dy in range(-r_ceil, r_ceil + 1):
            for dx in range(-r_ceil, r_ceil + 1):
                if math.hypot(dx, dy) > outer_radius_px + 0.75:
                    continue
                y0 = r_ceil + dy
                x0 = r_ceil + dx
                min_nb_cd = np.minimum(min_nb_cd, pad_cd[y0:y0 + h, x0:x0 + w])

        # Suppress outer silhouette where Holdout furniture is closer to camera than the adjacent character pixel
        furn_in_front = (holdout_a > 0.15) & (holdout_d < (min_nb_cd + 0.015))
        dilated = np.where(furn_in_front, dilated * (1.0 - holdout_a), dilated)

    out_a = fg_a + dilated * (1.0 - fg_a)
    safe_a = np.where(out_a > 1e-6, out_a, 1.0)
    outline_term = (dilated * (1.0 - fg_a))[..., None] * OUTLINE_SRGB[None, None, :]
    out_rgb = (fg_rgb * fg_a[..., None] + outline_term) / safe_a[..., None]
    out_rgb = np.where(out_a[..., None] > 1e-6, np.clip(out_rgb, 0.0, 1.0), 0.0)

    out_rgba = np.dstack([out_rgb, np.clip(out_a, 0.0, 1.0)]).astype(np.float32)
    img.pixels.foreach_set(out_rgba.ravel())
    img.update()
    img.save()
    bpy.data.images.remove(img)


def render_holdout_depth_exr(scene, out_exr: Path, holdout_meshes, char_meshes, depth_mat):
    """Render View Z Depth of ONLY the static Holdout furniture (character hidden) once per station/angle."""
    orig_fmt = scene.render.image_settings.file_format
    orig_mode = scene.render.image_settings.color_mode
    orig_depth = scene.render.image_settings.color_depth
    orig_samples = getattr(scene.eevee, "taa_render_samples", 16)
    saved_hide = [(m, m.hide_render) for m in char_meshes]
    saved_mats = assign_material_to_meshes(holdout_meshes, depth_mat)

    try:
        for m in char_meshes:
            m.hide_render = True
        scene.render.image_settings.file_format = "OPEN_EXR"
        scene.render.image_settings.color_mode = "RGBA"
        scene.render.image_settings.color_depth = "32"
        if hasattr(scene.eevee, "taa_render_samples"):
            scene.eevee.taa_render_samples = 1
        scene.render.filepath = str(out_exr)
        bpy.ops.render.render(write_still=True)
    finally:
        for m, h in saved_hide:
            m.hide_render = h
        restore_materials(saved_mats)
        scene.render.image_settings.file_format = orig_fmt
        scene.render.image_settings.color_mode = orig_mode
        scene.render.image_settings.color_depth = orig_depth
        if hasattr(scene.eevee, "taa_render_samples"):
            scene.eevee.taa_render_samples = orig_samples


def render_color_and_depth(
    scene,
    out_png: Path,
    depth_mat,
    outer_radius_px: float,
    step_threshold_m: float,
    inner_opacity: float,
    char_meshes=None,
    holdout_depth_exr: Path | None = None,
):
    tmp_exr = out_png.with_name(out_png.stem + "_depth_tmp.exr")
    orig_fmt = scene.render.image_settings.file_format
    orig_mode = scene.render.image_settings.color_mode
    orig_depth = scene.render.image_settings.color_depth
    orig_samples = getattr(scene.eevee, "taa_render_samples", 16)
    view_layer = scene.view_layers[0]
    saved_char_mats = None

    try:
        view_layer.material_override = None
        scene.render.image_settings.file_format = "PNG"
        scene.render.image_settings.color_mode = "RGBA"
        scene.render.image_settings.color_depth = "8"
        if hasattr(scene.eevee, "taa_render_samples"):
            scene.eevee.taa_render_samples = orig_samples
        scene.render.filepath = str(out_png)
        bpy.ops.render.render(write_still=True)

        # When Holdout furniture is present, assign depth_mat ONLY to character meshes so Holdout keeps cutting out depth!
        if holdout_depth_exr is not None and char_meshes:
            saved_char_mats = assign_material_to_meshes(char_meshes, depth_mat)
        else:
            view_layer.material_override = depth_mat

        scene.render.image_settings.file_format = "OPEN_EXR"
        scene.render.image_settings.color_mode = "RGBA"
        scene.render.image_settings.color_depth = "32"
        if hasattr(scene.eevee, "taa_render_samples"):
            scene.eevee.taa_render_samples = 1
        scene.render.filepath = str(tmp_exr)
        bpy.ops.render.render(write_still=True)
    finally:
        if saved_char_mats is not None:
            restore_materials(saved_char_mats)
        view_layer.material_override = None
        scene.render.image_settings.file_format = orig_fmt
        scene.render.image_settings.color_mode = orig_mode
        scene.render.image_settings.color_depth = orig_depth
        if hasattr(scene.eevee, "taa_render_samples"):
            scene.eevee.taa_render_samples = orig_samples

    apply_thin_uniform_outlines(
        out_png, tmp_exr,
        outer_radius_px=outer_radius_px,
        step_threshold_m=step_threshold_m,
        inner_opacity=inner_opacity,
        holdout_depth_exr_path=holdout_depth_exr,
    )
    tmp_exr.unlink(missing_ok=True)


def get_renderable_meshes(objs):
    """Exclude glTF bone custom-shape helpers (e.g. Meshy's hidden Icosphere at z=-1) from bounds."""
    custom_shapes = set()
    for o in objs:
        if o.type == "ARMATURE" and o.pose:
            for pb in o.pose.bones:
                if pb.custom_shape is not None:
                    custom_shapes.add(pb.custom_shape)

    meshes = []
    for o in objs:
        if o.type != "MESH":
            continue
        if o in custom_shapes or o.hide_render:
            continue
        if any(col.hide_render for col in o.users_collection):
            continue
        if o.name.startswith("Icosphere") and len(o.data.materials) == 0:
            continue
        meshes.append(o)
    return meshes


def compute_world_bounds(meshes):
    """Measure true deformed mesh vertices of renderable character meshes."""
    bpy.context.view_layer.update()
    deps = bpy.context.evaluated_depsgraph_get()
    mins = Vector((1e9, 1e9, 1e9))
    maxs = Vector((-1e9, -1e9, -1e9))
    for m in meshes:
        ev = m.evaluated_get(deps)
        me = ev.to_mesh()
        if len(me.vertices) > 0:
            coords = np.empty(len(me.vertices) * 3, dtype=np.float32)
            me.vertices.foreach_get("co", coords)
            pts = coords.reshape(-1, 3)
            mat = np.array(ev.matrix_world, dtype=np.float32)
            world_pts = pts @ mat[:3, :3].T + mat[:3, 3]
            mn = world_pts.min(axis=0)
            mx = world_pts.max(axis=0)
            mins = Vector((min(mins.x, float(mn[0])), min(mins.y, float(mn[1])), min(mins.z, float(mn[2]))))
            maxs = Vector((max(maxs.x, float(mx[0])), max(maxs.y, float(mx[1])), max(maxs.z, float(mx[2]))))
        ev.to_mesh_clear()
    return mins, maxs


def setup_root_wrapper(objs, meshes, is_fish=False, scale_override=None):
    """Parent imported roots under FairQ_Root once so action switches never reset scale or cause parent inverse bugs."""
    mins, maxs = compute_world_bounds(meshes)
    if scale_override is not None:
        scale = scale_override
    elif is_fish:
        max_span = max(0.01, maxs.x - mins.x, maxs.y - mins.y, maxs.z - mins.z)
        scale = 0.72 / max_span
    else:
        h = max(0.01, maxs.z - mins.z)
        scale = 1.65 / h

    roots = [o for o in objs if o.parent is None]
    wrapper = bpy.data.objects.new("FairQ_Root", None)
    bpy.context.scene.collection.objects.link(wrapper)
    for r in roots:
        r.parent = wrapper

    wrapper.scale = (scale, scale, scale)
    bpy.context.view_layer.update()
    return wrapper, scale


def ground_wrapper_to_origin(wrapper, meshes):
    """Translate FairQ_Root so the current frame's deformed mesh sits centered at XY=(0,0) with shoe soles at Z=0."""
    mins_s, maxs_s = compute_world_bounds(meshes)
    cx = (mins_s.x + maxs_s.x) * 0.5
    cy = (mins_s.y + maxs_s.y) * 0.5
    wrapper.location.x -= cx
    wrapper.location.y -= cy
    wrapper.location.z -= mins_s.z
    bpy.context.view_layer.update()


def recenter_xy_for_frame(wrapper, meshes):
    """Keep walk animations centered at (0, 0) per frame even if Meshy exported forward root motion."""
    mins, maxs = compute_world_bounds(meshes)
    cx = (mins.x + maxs.x) * 0.5
    cy = (mins.y + maxs.y) * 0.5
    wrapper.location.x -= cx
    wrapper.location.y -= cy
    bpy.context.view_layer.update()


def make_iso_camera(name, azimuth_deg, ortho_scale=1.80, z_target=0.84):
    cam_data = bpy.data.cameras.new(name)
    cam_data.type = "ORTHO"
    cam_data.sensor_fit = "VERTICAL"
    cam_data.ortho_scale = ortho_scale
    cam = bpy.data.objects.new(name, cam_data)
    bpy.context.scene.collection.objects.link(cam)
    dist = 10.0
    az = math.radians(azimuth_deg)
    el = math.radians(30.0)
    cam.location = (
        math.cos(el) * math.sin(az) * dist,
        -math.cos(el) * math.cos(az) * dist,
        z_target + math.sin(el) * dist,
    )
    cam.rotation_euler = (ISO_PITCH_RAD, 0.0, az)
    return cam


def clear_nla_tracks(objs):
    for o in objs:
        if o.animation_data:
            while o.animation_data.nla_tracks:
                o.animation_data.nla_tracks.remove(o.animation_data.nla_tracks[0])


def apply_head_tilt_constraints(objs, tilt_deg: float):
    """Attach post-animation COPY_ROTATION constraints to Spine2/Neck/Head to tilt gaze upward cleanly."""
    if abs(tilt_deg) < 1e-3:
        return [], []
    arm = next((o for o in objs if o.type == "ARMATURE"), None)
    if not arm or not arm.pose:
        return [], []
    created_empties = []
    created_constraints = []
    scene = bpy.context.scene
    for bname, frac in (("mixamorig:Spine2", 0.25), ("mixamorig:Neck", 0.35), ("mixamorig:Head", 0.40)):
        pb = arm.pose.bones.get(bname)
        if not pb:
            continue
        emp = bpy.data.objects.new(f"FairQ_Tilt_{bname}", None)
        scene.collection.objects.link(emp)
        emp.rotation_euler = (math.radians(tilt_deg * frac), 0.0, 0.0)
        con = pb.constraints.new("COPY_ROTATION")
        con.name = "FairQ_HeadTilt"
        con.target = emp
        con.target_space = "WORLD"
        con.owner_space = "LOCAL"
        con.mix_mode = "AFTER"
        created_empties.append(emp)
        created_constraints.append((pb, con))
    bpy.context.view_layer.update()
    return created_empties, created_constraints


def remove_head_tilt_constraints(empties, constraints):
    for pb, con in constraints:
        try:
            pb.constraints.remove(con)
        except Exception as exc:
            print(f"  [WARN] Could not remove head-tilt constraint on {getattr(pb, 'name', 'bone')}: {exc}")
    remove_objects(empties)


def activate_action(objs, act):
    """Switch active Action (supporting Blender 4.4 - 5.3+ Slotted Actions)."""
    for o in objs:
        if o.type == "ARMATURE":
            if not o.animation_data:
                o.animation_data_create()
            o.animation_data.action = act
            if hasattr(o.animation_data, "action_slot") and hasattr(act, "slots") and act.slots:
                suitable = getattr(o.animation_data, "action_suitable_slots", None)
                if suitable and len(suitable) > 0:
                    o.animation_data.action_slot = suitable[0]
                else:
                    obj_slots = [s for s in act.slots if getattr(s, "target_id_type", "") == "OBJECT"]
                    o.animation_data.action_slot = obj_slots[0] if obj_slots else act.slots[0]


def normalize_action_name(raw_name: str) -> str:
    k = re.sub(r"[\s\-]+", "_", raw_name.strip().lower())
    if k in ACTION_ALIASES:
        return ACTION_ALIASES[k]
    k_base = re.sub(r"_\d+$", "", k)
    return ACTION_ALIASES.get(k_base, "")


def resolve_glb_actions(glb_stem: str):
    """Return ordered list of (canonical_anim_name, bpy_action_or_None). Standing idle always sorts first."""
    actions = list(bpy.data.actions)
    if len(actions) <= 1:
        canon = normalize_action_name(glb_stem) or glb_stem.lower()
        return [(canon, actions[0] if actions else None)]

    mapped = []
    seen = set()
    for act in actions:
        low = re.sub(r"[\s\-]+", "_", act.name.strip().lower())
        if low in MESHY_DEFAULT_IGNORES:
            print(f"  [SKIP] '{act.name}' (Meshy default)")
            continue
        canon = normalize_action_name(act.name)
        if not canon:
            print(f"  [WARN] Unrecognized action '{act.name}' — skipped")
            continue
        if canon in seen:
            print(f"  [WARN] Duplicate action for '{canon}' ('{act.name}') — keeping first")
            continue
        seen.add(canon)
        mapped.append((canon, act))
        print(f"  [MAP]  '{act.name}' -> {canon}")

    mapped.sort(key=lambda pair: (0 if pair[0] in ("idle", "stand_idle") else 1, pair[0]))
    return mapped


def render_fish_glb(glb_path: Path, out_dir: Path, overwrite=False):
    clear_scene()
    setup_render()
    depth_mat = get_or_create_depth_mat()
    bpy.ops.import_scene.gltf(filepath=str(glb_path.resolve()))
    objs = list(bpy.context.scene.objects)
    meshes = get_renderable_meshes(objs)
    if not meshes:
        return

    wrapper, _ = setup_root_wrapper(objs, meshes, is_fish=True)
    ground_wrapper_to_origin(wrapper, meshes)

    # Align SimpleDeform BEND's X-axis along the fish's longest horizontal spine (Y for -Y-facing koi)
    mins_f, maxs_f = compute_world_bounds(meshes)
    span_x = maxs_f.x - mins_f.x
    span_y = maxs_f.y - mins_f.y
    bend_rot_z = math.radians(90.0) if span_y >= span_x else 0.0
    bend_origin = bpy.data.objects.new("Fish_Bend_Origin", None)
    bpy.context.scene.collection.objects.link(bend_origin)
    bend_origin.location = (0.0, 0.0, (mins_f.z + maxs_f.z) * 0.5)
    bend_origin.rotation_euler = (0.0, 0.0, bend_rot_z)

    for m in meshes:
        apply_toon_shader(m)
        mod = m.modifiers.new("SwimBend", "SIMPLE_DEFORM")
        mod.deform_method = "BEND"
        mod.deform_axis = "Z"
        mod.origin = bend_origin
        # Lock front 38% (head/whiskers/pectoral fins) and only swish the rear 62% (body + tail fin)
        mod.limits = (0.38, 1.0)
        for fi, ang_deg in enumerate([0, 26, 0, -26], start=1):
            mod.angle = math.radians(ang_deg)
            mod.keyframe_insert(data_path="angle", frame=fi)

    scene = bpy.context.scene
    frames = [1, 2, 3, 4]
    cam_se = make_iso_camera("Cam_SE", AZIMUTH_SE_DEG, ortho_scale=0.90, z_target=0.18)
    cam_nw = make_iso_camera("Cam_NW", AZIMUTH_NW_DEG, ortho_scale=0.90, z_target=0.18)
    scene.render.resolution_x, scene.render.resolution_y = 256, 192

    for ang_name, cam in [("SE", cam_se), ("NW", cam_nw)]:
        scene.camera = cam
        ang_dir = out_dir.resolve() / ang_name
        ang_dir.mkdir(parents=True, exist_ok=True)
        for idx, fr in enumerate(frames, start=1):
            out_file = (ang_dir / f"frame_{idx:02d}.png").resolve()
            if out_file.exists() and not overwrite:
                continue
            scene.frame_set(fr)
            render_color_and_depth(scene, out_file, depth_mat, outer_radius_px=2.0, step_threshold_m=0.030, inner_opacity=0.35)


def import_furniture_normalized(glb_path: Path, target_height_m: float, name_prefix: str = "Furn"):
    """Import a static furniture GLB, scale to target_height_m, and ground its bottom-center at (0, 0, 0)."""
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=str(glb_path.resolve()))
    new_objs = [o for o in bpy.data.objects if o not in before]
    meshes = get_renderable_meshes(new_objs)
    if not meshes:
        return None, [], []

    mins, maxs = compute_world_bounds(meshes)
    h = max(0.01, maxs.z - mins.z)
    scale = target_height_m / h

    roots = [o for o in new_objs if o.parent is None]
    wrapper = bpy.data.objects.new(f"{name_prefix}_Root", None)
    bpy.context.scene.collection.objects.link(wrapper)
    for r in roots:
        r.parent = wrapper

    wrapper.scale = (scale, scale, scale)
    bpy.context.view_layer.update()
    mins_s, maxs_s = compute_world_bounds(meshes)
    wrapper.location = (
        -(mins_s.x + maxs_s.x) * 0.5,
        -(mins_s.y + maxs_s.y) * 0.5,
        -mins_s.z,
    )
    bpy.context.view_layer.update()
    return wrapper, new_objs, meshes


def spawn_holdout_furniture(furn_dir: Path, placements: list[dict], holdout_mat):
    """
    Spawn Holdout furniture meshes in X-mirrored camera space (Cam_SE -> SW, Cam_NW -> NE)
    so that when the character sprite is horizontally mirrored at runtime, the Holdout cutout
    aligns pixel-for-pixel with the canonical SW/NE 3D furniture sprite.
    """
    created_objs = []
    holdout_meshes = []
    for idx, item in enumerate(placements):
        if item.get("holdout_box"):
            fx, fy, fz = item["pos"]
            sx, sy, sz = item["size"]
            bpy.ops.mesh.primitive_cube_add(size=1.0, location=(-fx, fy, fz))
            box = bpy.context.active_object
            box.name = f"HoldoutBox_{idx}"
            box.scale = (sx, sy, sz)
            assign_material_to_meshes([box], holdout_mat)
            created_objs.append(box)
            holdout_meshes.append(box)
            continue

        fid = item["id"]
        cfg = FURNITURE_3D_CONFIG.get(fid)
        glb_path = furn_dir / f"{fid}.glb"
        if not cfg or not glb_path.exists():
            print(f"  [WARN] Missing Holdout furniture GLB: {glb_path}")
            continue
        wrapper, new_objs, meshes = import_furniture_normalized(
            glb_path, cfg["target_height_m"], name_prefix=f"Holdout_{fid}_{idx}"
        )
        if not wrapper:
            continue
        # Parent wrapper under a placement empty so grounding offset is preserved before mirroring/rotating
        holder = bpy.data.objects.new(f"HoldoutHolder_{fid}_{idx}", None)
        bpy.context.scene.collection.objects.link(holder)
        wrapper.parent = holder

        fx, fy, fz = item["pos"]
        rot_z_deg = item.get("rot_z_deg", 0.0)
        # X-mirror across YZ plane so Cam_SE/Cam_NW matches horizontally-mirrored Cam_SW/Cam_NE
        holder.scale = (-1.0, 1.0, 1.0)
        holder.rotation_euler = (0.0, 0.0, -math.radians(rot_z_deg))
        holder.location = (-fx, fy, fz)

        assign_material_to_meshes(meshes, holdout_mat)
        created_objs.extend([holder, wrapper] + new_objs)
        holdout_meshes.extend(meshes)

    bpy.context.view_layer.update()
    return created_objs, holdout_meshes


def remove_objects(objs):
    for o in objs:
        if o and o.name in bpy.data.objects:
            bpy.data.objects.remove(o, do_unlink=True)
    if hasattr(bpy.data, "orphans_purge"):
        bpy.data.orphans_purge(do_recursive=True)


def save_cropped_3x_2x_1x(
    raw_3x_png: Path,
    out_dir: Path,
    asset_id: str,
    angle: str,
    orig_x_3x: float,
    orig_y_3x: float,
    include_3x: bool = False,
):
    """Crop a @3x Blender render tightly with 12px padding, enforce 1:2:3 integer dims, and downsample directly from @3x."""
    img = bpy.data.images.load(str(raw_3x_png.resolve()), check_existing=False)
    w, h = img.size
    buf = np.empty(w * h * 4, dtype=np.float32)
    img.pixels.foreach_get(buf)
    bpy.data.images.remove(img)

    rgba_td = buf.reshape((h, w, 4))[::-1, :, :]  # top-down (y=0 at top)
    ys, xs = np.where(rgba_td[:, :, 3] > 0.04)
    if len(xs) == 0:
        raise RuntimeError(f"Empty render for furniture {asset_id}")

    pad_3x = 12  # 4px @1x
    x0 = max(0, int(xs.min()) - pad_3x)
    y0 = max(0, int(ys.min()) - pad_3x)
    x1 = min(w, int(xs.max()) + 1 + pad_3x)
    y1 = min(h, int(ys.max()) + 1 + pad_3x)

    cw = x1 - x0
    ch = y1 - y0
    # Pad right/bottom by 0..2px so cw, ch are exact multiples of 3
    rem_w = (3 - (cw % 3)) % 3
    rem_h = (3 - (ch % 3)) % 3
    cropped = np.zeros((ch + rem_h, cw + rem_w, 4), dtype=np.float32)
    cropped[:ch, :cw, :] = rgba_td[y0:y1, x0:x1, :]

    w3, h3 = cw + rem_w, ch + rem_h
    base_w, base_h = w3 // 3, h3 // 3
    piv_x_1x = int(round((orig_x_3x - x0) / 3.0))
    piv_y_1x = int(round((orig_y_3x - y0) / 3.0))

    token = ANGLE_FILE_TOKENS[angle]
    asset_dir = out_dir / "furniture" / asset_id
    asset_dir.mkdir(parents=True, exist_ok=True)

    # Downsample each target scale independently from the pristine @3x source to avoid cascaded blur
    flat_3x = cropped[::-1, :, :].ravel()
    target_scales = (3, 2, 1) if include_3x else (2, 1)
    for sc in target_scales:
        tw, th = base_w * sc, base_h * sc
        out_img = bpy.data.images.new(f"{asset_id}_{sc}x", width=w3, height=h3, alpha=True)
        out_img.colorspace_settings.name = "sRGB"
        out_img.pixels.foreach_set(flat_3x)
        out_img.file_format = "PNG"
        if sc != 3:
            out_img.scale(tw, th)
        sfx = f"@{sc}x" if sc > 1 else ""
        out_path = (asset_dir / f"{asset_id}_{token}{sfx}.png").resolve()
        out_img.filepath_raw = str(out_path)
        out_img.save()
        bpy.data.images.remove(out_img)

    print(f"[OK] 3D furniture/{asset_id} [{angle}] -> @1x {base_w}x{base_h}, pivot=({piv_x_1x}, {piv_y_1x})")
    return {
        "file": f"furniture/{asset_id}/{asset_id}_{token}.png",
        "w": base_w,
        "h": base_h,
        "pivot_px": {"x": piv_x_1x, "y": piv_y_1x},
    }


def add_pedicure_water_surface():
    """Add a cel-shaded turquoise spa water plane inside pedicure_chair_basin matching the seated_pedi Holdout water height."""
    bpy.ops.mesh.primitive_plane_add(size=1.0, location=(0.0, -0.48, 0.340))
    water = bpy.context.active_object
    water.name = "Pedicure_Spa_Water"
    water.scale = (0.50, 0.36, 1.0)

    mat = bpy.data.materials.new("FairQ_SpaWater")
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    emis = nt.nodes.new("ShaderNodeEmission")
    emis.inputs["Strength"].default_value = 1.0

    # Cozy soft spa turquoise (#9ED8E8) with subtle organic cel-shaded shimmer (no bullseye rings)
    tex_coord = nt.nodes.new("ShaderNodeTexCoord")
    noise = nt.nodes.new("ShaderNodeTexNoise")
    noise.inputs["Scale"].default_value = 3.2
    noise.inputs["Detail"].default_value = 1.5
    noise.inputs["Roughness"].default_value = 0.35

    ramp = nt.nodes.new("ShaderNodeValToRGB")
    ramp.color_ramp.interpolation = "CONSTANT"
    ramp.color_ramp.elements[0].position = 0.0
    ramp.color_ramp.elements[0].color = (0.38, 0.75, 0.86, 1.0)  # soft spa turquoise
    ramp.color_ramp.elements[1].position = 0.68
    ramp.color_ramp.elements[1].color = (0.56, 0.85, 0.93, 1.0)  # gentle lighter highlight patch

    nt.links.new(tex_coord.outputs["Object"], noise.inputs["Vector"])
    nt.links.new(noise.outputs["Fac"], ramp.inputs["Fac"])
    nt.links.new(ramp.outputs["Color"], emis.inputs["Color"])
    nt.links.new(emis.outputs["Emission"], out.inputs["Surface"])

    water.data.materials.append(mat)
    bpy.context.view_layer.update()
    return water


def render_furniture_glbs(furn_dir: Path, assets_dir: Path, only_set: set[str]):
    """Render 3D interlocking seating GLBs at exact @3x character pixel density and update furniture_manifest.json."""
    manifest_path = assets_dir / "furniture" / "furniture_manifest.json"
    if manifest_path.exists():
        manifest = json.loads(manifest_path.read_text(encoding="utf-8"))
    else:
        manifest = {
            "schema_version": "4.0.0",
            "projection": "dimetric_2_1",
            "tile_size_px": {"width": 256, "height": 128},
            "outline_hex": "#4A3528",
            "assets": {},
        }

    res_3x = 960
    px_per_m_3x = PX_PER_M_2X * 1.5  # 400.0 px/m
    ortho_3x = res_3x / px_per_m_3x  # 2.40 m
    z_target = 0.65

    for asset_id, cfg in FURNITURE_3D_CONFIG.items():
        if only_set and asset_id not in only_set:
            continue
        glb_path = furn_dir / f"{asset_id}.glb"
        if not glb_path.exists():
            print(f"[SKIP] Missing furniture GLB: {glb_path}")
            continue

        clear_scene()
        setup_render()
        depth_mat = get_or_create_depth_mat()
        wrapper, _, meshes = import_furniture_normalized(glb_path, cfg["target_height_m"], name_prefix=asset_id)
        if not wrapper:
            continue
        for m in meshes:
            apply_toon_shader(m)

        if asset_id == "pedicure_chair_basin":
            add_pedicure_water_surface()

        angle = cfg["canonical_angle"]
        az_deg = ANGLE_TO_AZIMUTH[angle]
        scene = bpy.context.scene
        cam = make_iso_camera(f"Cam_{angle}", az_deg, ortho_scale=ortho_3x, z_target=z_target)
        scene.camera = cam
        scene.render.resolution_x = res_3x
        scene.render.resolution_y = res_3x

        tmp_png = (assets_dir / "furniture" / asset_id / f"_tmp_{asset_id}_3x.png").resolve()
        tmp_png.parent.mkdir(parents=True, exist_ok=True)
        # 2.25px @3x == 1.5px @2x matching character outline thickness
        render_color_and_depth(
            scene, tmp_png, depth_mat,
            outer_radius_px=2.25, step_threshold_m=0.045, inner_opacity=0.35,
        )

        orig_x_3x = res_3x * 0.5
        orig_y_3x = res_3x * 0.5 + z_target * math.cos(math.radians(30.0)) * px_per_m_3x
        ang_meta = save_cropped_3x_2x_1x(tmp_png, assets_dir, asset_id, angle, orig_x_3x, orig_y_3x)
        tmp_png.unlink(missing_ok=True)

        manifest["assets"][asset_id] = {
            "category": cfg["category"],
            "layer_role": cfg["layer_role"],
            "footprint_tiles": {"x": cfg["footprint_tiles"][0], "y": cfg["footprint_tiles"][1]},
            "canonical_angles": [angle],
            "angles": {angle: ang_meta},
            "source_3d": True,
        }

    manifest["assets"] = dict(sorted(manifest["assets"].items()))
    manifest_path.write_text(json.dumps(manifest, indent=2), encoding="utf-8")
    print(f"[OK] Updated {manifest_path}")


def compute_2d_char_offset_from_furn(furn_pos_3d: tuple[float, float, float], target_angle: str, z_target: float = 0.84):
    """
    Compute exact @2x (dx, dy) to place character CHAR_PIV (200, 434) relative to furniture pivot
    when furniture is at furn_pos_3d relative to character origin in target_angle ('SW' or 'NE') space.
    """
    fx, fy, fz = furn_pos_3d
    az = math.radians(ANGLE_TO_AZIMUTH[target_angle])
    el = math.radians(30.0)
    # Screen +u (right) and +v (down) projections of furniture relative to character origin
    du = (math.cos(az) * fx + math.sin(az) * fy) * PX_PER_M_2X
    dv = -(-math.sin(el) * math.sin(az) * fx + math.sin(el) * math.cos(az) * fy + math.cos(el) * fz) * PX_PER_M_2X
    # Compensate if character camera used z_target != 0.84 while CHAR_PIV stays fixed at y=434
    z_shift_px = (0.84 - z_target) * math.cos(el) * PX_PER_M_2X
    return (round(-du), round(-dv + z_shift_px))


def print_station_offsets():
    """Print exact @2x pixel offsets derived from STATION_HOLDOUT_CONFIG for 2D station compositing."""
    print("\n=== Exact @2x Character Offsets (char_pos - furn_pos) from STATION_HOLDOUT_CONFIG ===")
    for (anim, render_ang), placements in STATION_HOLDOUT_CONFIG.items():
        target_ang = "SW" if render_ang == "SE" else "NE"
        z_tgt = 0.64 if anim in ("seated_pedi", "seated_waiting") else 0.84
        for item in placements:
            if item.get("holdout_box"):
                continue
            dx, dy = compute_2d_char_offset_from_furn(item["pos"], target_ang, z_target=z_tgt)
            print(f"  {anim} ({target_ang}) relative to {item['id']}: ({dx:+d}, {dy:+d})")


def render_character_glbs(
    category: str,
    char_id: str,
    glb_paths: list[Path],
    output_dir: Path,
    furn_dir: Path,
    overwrite: bool = False,
    anims_filter: set[str] | None = None,
    single_frame: bool = False,
    use_holdout: bool = True,
):
    glb_paths.sort(key=lambda g: (0 if g.stem.lower() in ("idle", "stand_idle") else 1, g.stem.lower()))
    char_scale = None

    for glb_path in glb_paths:
        clear_scene()
        setup_render()
        depth_mat = get_or_create_depth_mat()
        holdout_mat = get_or_create_holdout_mat()
        bpy.ops.import_scene.gltf(filepath=str(glb_path.resolve()))
        objs = list(bpy.context.scene.objects)
        meshes = get_renderable_meshes(objs)
        if not meshes:
            continue

        clear_nla_tracks(objs)
        for m in meshes:
            apply_toon_shader(m)

        action_list = resolve_glb_actions(glb_path.stem)
        if not action_list:
            continue

        scene = bpy.context.scene
        cam_se = make_iso_camera("Cam_SE", AZIMUTH_SE_DEG, ortho_scale=1.80, z_target=0.84)
        cam_nw = make_iso_camera("Cam_NW", AZIMUTH_NW_DEG, ortho_scale=1.80, z_target=0.84)
        wrapper = None

        for anim_name, act in action_list:
            if act:
                activate_action(objs, act)
                f_start, f_end = int(act.frame_range[0]), int(act.frame_range[1])
            else:
                f_start, f_end = scene.frame_start, scene.frame_end

            total = max(1, f_end - f_start + 1)
            sample_count = min(total, MAX_FRAMES_PER_ANIM)
            raw_frames = [int(round(v)) for v in np.linspace(f_start, f_end, sample_count)]
            frames = list(dict.fromkeys(raw_frames))

            # Always measure char_scale on the first action (idle/stand_idle) even if anims_filter skips rendering it
            scene.frame_set(frames[0])
            if wrapper is None:
                wrapper, char_scale = setup_root_wrapper(objs, meshes, is_fish=False, scale_override=char_scale)

            if anims_filter and anim_name not in anims_filter:
                continue

            print(f"[RENDER] {category}/{char_id}/{anim_name}...")
            pitch_deg = ANIM_CHAR_PITCH_DEG.get(anim_name, 0.0)
            wrapper.rotation_euler = (math.radians(pitch_deg), 0.0, 0.0)
            tilt_empties, tilt_cons = apply_head_tilt_constraints(objs, ANIM_HEAD_TILT_DEG.get(anim_name, 0.0))
            ground_wrapper_to_origin(wrapper, meshes)

            # Reclined seated poses extend legs forward (-Y toward camera), dropping feet past y=480 unless camera aims slightly lower.
            # Walk cycles extend the trailing shoe past y=480 at full stride, so use FRAME_H_WALK (528px) while keeping (0,0,0) locked at y=434.
            is_walk = (anim_name == "walk")
            frame_h = FRAME_H_WALK if is_walk else FRAME_H
            ortho_scale = frame_h / PX_PER_M_2X
            el = math.radians(30.0)
            if anim_name in ("seated_pedi", "seated_waiting"):
                z_tgt = 0.64
            elif is_walk:
                z_tgt = 0.84 - (frame_h - FRAME_H) * 0.5 / (math.cos(el) * PX_PER_M_2X)
            else:
                z_tgt = 0.84
            cam_se.data.ortho_scale = ortho_scale
            cam_nw.data.ortho_scale = ortho_scale
            cam_se.location.z = z_tgt + math.sin(el) * 10.0
            cam_nw.location.z = z_tgt + math.sin(el) * 10.0

            scene.render.resolution_x, scene.render.resolution_y = FRAME_W, frame_h
            anim_out_dir = output_dir / category / char_id / anim_name

            render_indices = [len(frames) // 2] if single_frame else list(range(len(frames)))

            for ang_name, cam in [("SE", cam_se), ("NW", cam_nw)]:
                scene.camera = cam
                ang_dir = anim_out_dir.resolve() / ang_name
                ang_dir.mkdir(parents=True, exist_ok=True)

                # Spawn Holdout furniture for this (anim_name, ang_name) if configured
                holdout_objs = []
                holdout_meshes = []
                holdout_depth_exr = None
                placements = STATION_HOLDOUT_CONFIG.get((anim_name, ang_name), []) if use_holdout else []
                if placements:
                    holdout_objs, holdout_meshes = spawn_holdout_furniture(furn_dir, placements, holdout_mat)
                    if holdout_meshes:
                        holdout_depth_exr = (ang_dir / "_holdout_depth_tmp.exr").resolve()
                        render_holdout_depth_exr(scene, holdout_depth_exr, holdout_meshes, meshes, depth_mat)

                try:
                    for fi in render_indices:
                        idx = fi + 1
                        fr = frames[fi]
                        out_file = (ang_dir / f"frame_{idx:02d}.png").resolve()
                        if out_file.exists() and not overwrite:
                            continue
                        scene.frame_set(fr)
                        if is_walk:
                            recenter_xy_for_frame(wrapper, meshes)
                        render_color_and_depth(
                            scene, out_file, depth_mat,
                            outer_radius_px=1.5, step_threshold_m=0.036, inner_opacity=0.38,
                            char_meshes=meshes,
                            holdout_depth_exr=holdout_depth_exr,
                        )
                finally:
                    if holdout_depth_exr is not None:
                        holdout_depth_exr.unlink(missing_ok=True)
                    remove_objects(holdout_objs)

            remove_head_tilt_constraints(tilt_empties, tilt_cons)

            if anim_name == "idle" and category == "techs" and not single_frame:
                bust_abs = (output_dir / "avatars_2d" / f"{char_id}.png").resolve()
                if overwrite or not bust_abs.exists():
                    cam_data = bpy.data.cameras.new("Cam_Bust")
                    cam_data.type = "ORTHO"
                    cam_data.sensor_fit = "VERTICAL"
                    cam_data.ortho_scale = 0.82
                    cam_b = bpy.data.objects.new("Cam_Bust", cam_data)
                    scene.collection.objects.link(cam_b)
                    cam_b.location = (0.0, -4.0, 1.40)
                    cam_b.rotation_euler = (math.radians(90.0), 0.0, 0.0)
                    scene.camera = cam_b
                    scene.frame_set(frames[0])
                    ground_wrapper_to_origin(wrapper, meshes)
                    scene.render.resolution_x, scene.render.resolution_y = BUST_SIZE, BUST_SIZE
                    bust_abs.parent.mkdir(parents=True, exist_ok=True)
                    render_color_and_depth(scene, bust_abs, depth_mat, outer_radius_px=1.4, step_threshold_m=0.036, inner_opacity=0.38)
                    remove_objects([cam_b])


def main():
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    p = argparse.ArgumentParser()
    p.add_argument("--input", type=Path, default=REPO_ROOT / "raw_3d")
    p.add_argument("--output", type=Path, default=REPO_ROOT / "raw_renders")
    p.add_argument("--assets-dir", type=Path, default=REPO_ROOT / "shared/Assets")
    p.add_argument("--only", type=str, default="", help="Comma-separated IDs, e.g. tech_f_01,fish_gold")
    p.add_argument("--anims", type=str, default="", help="Comma-separated animation filter, e.g. seated_nail,seated_pedi")
    p.add_argument("--furniture", action="store_true", help="Render 3D furniture GLBs from raw_3d/furniture/ to shared/Assets/furniture/")
    p.add_argument("--single-frame", action="store_true", help="Render only the middle frame of each animation (fast calibration)")
    p.add_argument("--no-holdout", action="store_true", help="Disable 3D furniture Holdout cutouts for seated animations")
    p.add_argument("--print-offsets", action="store_true", help="Print exact @2x station offsets and exit")
    p.add_argument("--overwrite", action="store_true")
    args = p.parse_args(argv)

    if args.print_offsets:
        print_station_offsets()
        return

    input_dir = args.input.resolve()
    output_dir = args.output.resolve()
    assets_dir = args.assets_dir.resolve()
    furn_dir = input_dir / "furniture"
    print(f"[INFO] Input root:  {input_dir}")
    print(f"[INFO] Output root: {output_dir}")

    only_set = {x.strip() for x in args.only.split(",") if x.strip()}
    anims_filter = {x.strip() for x in args.anims.split(",") if x.strip()} or None

    if args.furniture:
        render_furniture_glbs(furn_dir, assets_dir, only_set)
        print_station_offsets()
        return

    char_groups = defaultdict(list)
    fish_glbs = []

    for glb in sorted(input_dir.rglob("*.glb")):
        parts = glb.relative_to(input_dir).parts
        if parts[0] == "furniture":
            continue
        if parts[0] == "fish":
            if not only_set or glb.stem in only_set:
                fish_glbs.append(glb)
        elif len(parts) == 2:
            category, char_id = parts[0], glb.stem
            if not only_set or char_id in only_set:
                char_groups[(category, char_id)].append(glb)
        elif len(parts) >= 3:
            category, char_id = parts[0], parts[1]
            if not only_set or char_id in only_set:
                char_groups[(category, char_id)].append(glb)

    for (category, char_id), glbs in sorted(char_groups.items()):
        render_character_glbs(
            category, char_id, glbs, output_dir, furn_dir,
            overwrite=args.overwrite,
            anims_filter=anims_filter,
            single_frame=args.single_frame,
            use_holdout=not args.no_holdout,
        )

    for glb in fish_glbs:
        print(f"[RENDER] fish/{glb.stem}...")
        render_fish_glb(glb, output_dir / "fish" / glb.stem, overwrite=args.overwrite)


if __name__ == "__main__":
    main()