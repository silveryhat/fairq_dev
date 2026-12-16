#!/usr/bin/env python3
"""
Nail Salon FairQ — Furniture & Environment Sprite Post-Processor (v4.1)
Aligned with fairq_app.md & build_assets.py v5.2:
  - Processes canonical locked furniture angles (mirroring SE->SW for shared sconces/slabs)
  - Carves nail_client_chair_backrest overlay so seated clients tuck behind the backrest while legs stay in front of seat/wheels
  - Preserves native RGBA transparency from Nano Banana 3, or strips chroma/white backgrounds with 3px edge despill
  - Scales every furniture item to calibrated @1x pixel widths (matching 256x128 tile grid & ~196px Blender characters)
  - Enforces exact 1:2:3 integer dimensions for @1x/@2x/@3x PNGs
  - Writes shared/Assets/furniture/furniture_manifest.json
"""

import argparse
import json
import re
import sys
from pathlib import Path
from typing import Dict, List, Tuple

import numpy as np
from PIL import Image, ImageChops, ImageDraw, ImageOps

FURNITURE_CATALOG: Dict[str, dict] = {
    "nail_desk_unit": {"category": "work_area", "layer_role": "nail_station_desk", "footprint_tiles": [1.5, 0.8], "canonical": ["SW"]},
    "nail_client_chair": {"category": "work_area", "layer_role": "nail_station_client_chair", "footprint_tiles": [0.8, 0.8], "canonical": ["NE"]},
    "nail_tech_stool": {"category": "work_area", "layer_role": "nail_station_tech_stool", "footprint_tiles": [0.6, 0.6], "canonical": ["SW"]},
    "pedicure_chair_basin": {"category": "work_area", "layer_role": "pedicure_station_chair", "footprint_tiles": [1.2, 1.6], "canonical": ["SW"]},
    "pedicure_tech_stool": {"category": "work_area", "layer_role": "pedicure_station_stool", "footprint_tiles": [0.6, 0.6], "canonical": ["SW"]},
    "pedicure_side_caddy": {"category": "work_area", "layer_role": "static_furniture", "footprint_tiles": [0.6, 0.6], "canonical": ["SW"]},
    "pedicure_platform_module": {"category": "work_area", "layer_role": "floor_riser", "footprint_tiles": [1.0, 1.0], "canonical": ["SW"]},

    "fish_tank_cabinet_base": {"category": "aquarium", "layer_role": "aquarium_back", "footprint_tiles": [2.5, 0.9], "canonical": ["SE"]},
    "fish_tank_glass_front": {"category": "aquarium", "layer_role": "aquarium_front_overlay", "footprint_tiles": [2.5, 0.9], "canonical": ["SE"]},
    "aquarium_plant_cluster": {"category": "aquarium", "layer_role": "aquarium_interior", "footprint_tiles": [0.5, 0.5], "canonical": ["SE"]},

    "waiting_rug_circular": {"category": "waiting_area", "layer_role": "floor_rug", "footprint_tiles": [3.0, 3.0], "canonical": ["SE"]},
    "reception_desk": {
        "category": "waiting_area", "layer_role": "static_furniture", "footprint_tiles": [2.2, 1.3], "canonical": ["SW"],
        "sockets": {"flower_vase": {"local_offset_tiles": [-0.6, 0.2, 0.78]}, "pos_tablet": {"local_offset_tiles": [0.35, -0.1, 0.78]}},
    },
    "reception_flower_vase": {"category": "waiting_area", "layer_role": "counter_prop", "footprint_tiles": [0.5, 0.5], "canonical": ["SE"]},
    "reception_pos_tablet": {"category": "waiting_area", "layer_role": "counter_prop", "footprint_tiles": [0.5, 0.4], "canonical": ["SW"]},
    "waiting_massage_chair": {"category": "waiting_area", "layer_role": "waiting_chair", "footprint_tiles": [1.1, 1.5], "canonical": ["SW"]},

    "wall_sconce_classic": {"category": "wall_fixture", "layer_role": "wall_light", "footprint_tiles": [0.4, 0.4], "canonical": ["SE"], "mirror_to_sw": True},
    "wall_mirror_oval": {"category": "wall_fixture", "layer_role": "wall_decor", "footprint_tiles": [0.8, 0.3], "canonical": ["SE"]},
    "wall_window_sunlit": {"category": "wall_fixture", "layer_role": "wall_window", "footprint_tiles": [1.2, 0.3], "canonical": ["SE"]},
    "wall_frame_botanical_small": {"category": "wall_fixture", "layer_role": "wall_decor", "footprint_tiles": [0.5, 0.2], "canonical": ["SE"]},
    "wall_art_zen": {"category": "wall_fixture", "layer_role": "wall_art", "footprint_tiles": [1.4, 0.2], "canonical": ["SW"]},
    "wall_polish_rack": {"category": "wall_fixture", "layer_role": "wall_decor", "footprint_tiles": [1.3, 0.3], "canonical": ["SW"]},

    "plant_potted_tall_leafy": {"category": "foliage", "layer_role": "corner_plant", "footprint_tiles": [0.8, 0.8], "canonical": ["SE"]},
    "plant_potted_monstera": {"category": "foliage", "layer_role": "corner_plant", "footprint_tiles": [0.8, 0.8], "canonical": ["SE"]},
    "plant_potted_broadleaf": {"category": "foliage", "layer_role": "corner_plant", "footprint_tiles": [0.8, 0.8], "canonical": ["SE"]},

    "floor_tile_oak_plank": {"category": "architecture", "layer_role": "floor_tile", "footprint_tiles": [1.0, 1.0], "canonical": ["SE"]},
    "wall_segment_cream": {"category": "architecture", "layer_role": "wall_tile", "footprint_tiles": [1.0, 0.2], "canonical": ["SE"]},
    "wall_segment_wood_slat": {"category": "architecture", "layer_role": "wall_tile", "footprint_tiles": [1.0, 0.2], "canonical": ["SW"]},
    "floor_slab_edge": {"category": "architecture", "layer_role": "floor_trim", "footprint_tiles": [1.0, 0.2], "canonical": ["SE"], "mirror_to_sw": True},

    "wall_art_seasonal_spring": {"category": "seasonal", "layer_role": "wall_art", "footprint_tiles": [1.4, 0.2], "canonical": ["SW"]},
    "wall_art_seasonal_summer": {"category": "seasonal", "layer_role": "wall_art", "footprint_tiles": [1.4, 0.2], "canonical": ["SW"]},
    "wall_art_seasonal_autumn": {"category": "seasonal", "layer_role": "wall_art", "footprint_tiles": [1.4, 0.2], "canonical": ["SW"]},
    "wall_art_seasonal_winter": {"category": "seasonal", "layer_role": "wall_art", "footprint_tiles": [1.4, 0.2], "canonical": ["SW"]},
    "wall_sconce_firework": {"category": "seasonal", "layer_role": "wall_light", "footprint_tiles": [0.4, 0.4], "canonical": ["SE"], "mirror_to_sw": True},
    "wall_lantern_lunar": {"category": "seasonal", "layer_role": "wall_light", "footprint_tiles": [0.4, 0.4], "canonical": ["SE"], "mirror_to_sw": True},
    "decor_flower_pot_summer": {"category": "seasonal", "layer_role": "floor_decor", "footprint_tiles": [0.7, 0.7], "canonical": ["SE"]},
}

# Calibrated @1x widths (px) matching a 256x128 dimetric tile grid & ~196px tall Blender characters
TARGET_1X_WIDTH: Dict[str, int] = {
    "floor_tile_oak_plank": 256,
    "pedicure_platform_module": 256,
    "floor_slab_edge": 150,
    "wall_segment_cream": 150,
    "wall_segment_wood_slat": 150,
    "nail_desk_unit": 180,
    "nail_client_chair": 94,
    "nail_tech_stool": 64,
    "pedicure_chair_basin": 175,
    "pedicure_tech_stool": 72,
    "pedicure_side_caddy": 66,
    "fish_tank_cabinet_base": 265,
    "fish_tank_glass_front": 265,
    "aquarium_plant_cluster": 58,
    "waiting_rug_circular": 360,
    "reception_desk": 225,
    "reception_flower_vase": 60,
    "reception_pos_tablet": 52,
    "waiting_massage_chair": 185,
    "wall_sconce_classic": 54,
    "wall_sconce_firework": 54,
    "wall_lantern_lunar": 54,
    "wall_mirror_oval": 86,
    "wall_window_sunlit": 136,
    "wall_frame_botanical_small": 60,
    "wall_art_zen": 160,
    "wall_polish_rack": 150,
    "wall_art_seasonal_spring": 160,
    "wall_art_seasonal_summer": 160,
    "wall_art_seasonal_autumn": 160,
    "wall_art_seasonal_winter": 160,
    "plant_potted_tall_leafy": 105,
    "plant_potted_monstera": 100,
    "plant_potted_broadleaf": 100,
    "decor_flower_pot_summer": 94,
}

# Normalized polygon isolating the upright backrest + outer oak shell of nail_client_chair (NE)
# along the backrest/seat crease and strictly above the chrome caster pole.
CLIENT_CHAIR_BACKREST_POLY = [
    (0.000, 0.000),
    (0.560, 0.000),
    (0.548, 0.270),
    (0.562, 0.320),
    (0.578, 0.380),
    (0.598, 0.440),
    (0.618, 0.495),
    (0.628, 0.530),
    (0.622, 0.560),
    (0.600, 0.595),
    (0.555, 0.614),
    (0.495, 0.617),
    (0.435, 0.615),
    (0.350, 0.605),
    (0.240, 0.580),
    (0.140, 0.530),
    (0.060, 0.440),
    (0.000, 0.340),
]

# Narrow central chrome pole below the backrest so the pole overlaps the client's left shoe in front.
CLIENT_CHAIR_POLE_POLY = [
    (0.478, 0.610),
    (0.552, 0.610),
    (0.552, 0.775),
    (0.478, 0.775),
]

# Honey-oak lower seat rim connecting the backrest bottom to the right edge so the client's far/left shoe stays tucked underneath.
CLIENT_CHAIR_SEAT_LIP_POLY = [
    (0.555, 0.540),
    (0.660, 0.560),
    (0.760, 0.555),
    (0.760, 0.595),
    (0.650, 0.615),
    (0.555, 0.618),
]

# Lower water surface + front porcelain rim of pedicure_chair_basin (SW) so client feet submerge inside the water.
PEDI_BASIN_FRONT_POLY = [
    (0.000, 0.650),
    (0.060, 0.665),
    (0.145, 0.695),
    (0.245, 0.675),
    (0.360, 0.670),
    (0.460, 0.695),
    (0.515, 0.720),
    (0.520, 0.999),
    (0.000, 0.999),
]

# Left-side skirt of pedicure_tech_stool (SW) below the seat cushion so the stool hides the tech's far/left foot
# while keeping her bottom on top of the cushion and her near/right leg unobstructed on the floor side.
PEDI_STOOL_FRONT_POLY = [
    (0.000, 0.420),
    (0.280, 0.440),
    (0.500, 0.490),
    (0.680, 0.515),
    (0.680, 1.000),
    (0.000, 1.000),
]

# 6 interlocking seating assets rendered from 3D Meshy 7 GLBs in blender_render_sprites.py
# (using ShaderNodeHoldout for pixel-perfect seated occlusion — no 2D overlay splits needed).
SOURCE_3D_FURNITURE = {
    "nail_desk_unit",
    "nail_client_chair",
    "nail_tech_stool",
    "pedicure_chair_basin",
    "pedicure_tech_stool",
    "waiting_massage_chair",
}

ANGLE_FILE_TOKENS = {"SE": "ang_000_SE", "SW": "ang_090_SW", "NW": "ang_180_NW", "NE": "ang_270_NE"}
VALID_EXTS = {".png", ".webp", ".jpg", ".jpeg"}
ANGLE_REGEX = re.compile(r"^(?P<asset>.+?)(?:_ang_\d{3}|[_-])(?P<angle>SE|SW|NW|NE)$", re.IGNORECASE)
GRID_REGEX = re.compile(r"^(?P<asset>.+?)(?:_grid|_2x2|_turnaround)$", re.IGNORECASE)


def dilate_mask(mask: np.ndarray, radius: int = 1) -> np.ndarray:
    out = mask.copy()
    for _ in range(radius):
        p = np.pad(out, 1, mode="constant", constant_values=False)
        out = (
            p[:-2, :-2] | p[:-2, 1:-1] | p[:-2, 2:] |
            p[1:-1, :-2] | p[1:-1, 1:-1] | p[1:-1, 2:] |
            p[2:, :-2] | p[2:, 1:-1] | p[2:, 2:]
        )
    return out


def detect_bg_mode(rgba: np.ndarray) -> str:
    h, w, _ = rgba.shape
    ps = max(2, min(10, h // 20, w // 20))
    corners = np.concatenate([
        rgba[:ps, :ps].reshape(-1, 4), rgba[:ps, -ps:].reshape(-1, 4),
        rgba[-ps:, :ps].reshape(-1, 4), rgba[-ps:, -ps:].reshape(-1, 4),
    ], axis=0)
    if np.median(corners[:, 3]) < 25:
        return "transparent"
    r, g, b = np.median(corners[:, :3], axis=0) / 255.0
    if g > 0.72 and r < 0.38 and b < 0.38:
        return "green"
    if r > 0.72 and b > 0.72 and g < 0.38:
        return "magenta"
    if r > 0.88 and g > 0.88 and b > 0.88:
        return "white"
    return "solid"


def remove_background_and_despill(img: Image.Image, bg_mode: str = "auto", thresh: int = 48) -> Image.Image:
    rgba_img = img.convert("RGBA")
    arr = np.array(rgba_img)
    detected = detect_bg_mode(arr) if bg_mode == "auto" else bg_mode
    if detected == "transparent":
        return rgba_img

    h, w, _ = arr.shape
    ff_img = rgba_img.copy()
    seeds = [(0, 0), (w - 1, 0), (0, h - 1), (w - 1, h - 1), (w // 2, 0), (w // 2, h - 1), (0, h // 2), (w - 1, h // 2)]
    ff_thresh = 28 if detected == "white" else max(thresh, 52)
    for pt in seeds:
        if ff_img.getpixel(pt)[3] != 0:
            ImageDraw.floodfill(ff_img, pt, (0, 0, 0, 0), thresh=ff_thresh)

    bg_mask = np.array(ff_img)[:, :, 3] == 0
    rgb_f = arr[:, :, :3].astype(np.float32)

    if detected == "green":
        bg_mask |= np.linalg.norm(rgb_f - np.array([0.0, 255.0, 0.0]), axis=2) < 80.0
    elif detected == "magenta":
        bg_mask |= np.linalg.norm(rgb_f - np.array([255.0, 0.0, 255.0]), axis=2) < 88.0

    ring_1 = dilate_mask(bg_mask, 1) & ~bg_mask
    ring_2 = dilate_mask(bg_mask, 2) & ~bg_mask & ~ring_1
    ring_3 = dilate_mask(bg_mask, 3) & ~bg_mask & ~ring_1 & ~ring_2

    alpha_f = arr[:, :, 3].astype(np.float32)
    alpha_f[bg_mask] = 0.0
    r_ch, g_ch, b_ch = rgb_f[:, :, 0], rgb_f[:, :, 1], rgb_f[:, :, 2]

    if detected == "green":
        spill = np.maximum(0.0, g_ch - np.maximum(r_ch, b_ch))
        boundary = ring_1 | ring_2 | ring_3
        g_ch[boundary] = np.minimum(g_ch[boundary], np.maximum(r_ch[boundary], b_ch[boundary]))
        alpha_f[ring_1] *= np.clip(1.0 - (spill[ring_1] / 80.0), 0.0, 1.0)
        alpha_f[ring_2] *= np.clip(1.0 - (spill[ring_2] / 130.0), 0.35, 1.0)
    elif detected == "magenta":
        spill = np.maximum(0.0, np.minimum(r_ch, b_ch) - g_ch)
        boundary = ring_1 | ring_2 | ring_3
        limit = g_ch[boundary] + 6.0
        r_ch[boundary] = np.minimum(r_ch[boundary], limit)
        b_ch[boundary] = np.minimum(b_ch[boundary], limit)
        alpha_f[ring_1] *= np.clip(1.0 - (spill[ring_1] / 70.0), 0.0, 1.0)
        alpha_f[ring_2] *= np.clip(1.0 - (spill[ring_2] / 115.0), 0.30, 1.0)
    elif detected == "white":
        luma = 0.299 * r_ch + 0.587 * g_ch + 0.114 * b_ch
        alpha_f[ring_1] *= np.clip((255.0 - luma[ring_1]) / 60.0, 0.2, 1.0)

    out_arr = np.stack([
        np.clip(r_ch, 0, 255), np.clip(g_ch, 0, 255), np.clip(b_ch, 0, 255), np.clip(alpha_f, 0, 255)
    ], axis=2).astype(np.uint8)
    return Image.fromarray(out_arr, mode="RGBA")


def crop_and_pad(img: Image.Image, padding: int = 4) -> Image.Image:
    arr = np.array(img)
    ys, xs = np.where(arr[:, :, 3] > 12)
    if len(xs) == 0 or len(ys) == 0:
        return img
    cropped = img.crop((int(xs.min()), int(ys.min()), int(xs.max()) + 1, int(ys.max()) + 1))
    if padding <= 0:
        return cropped
    canvas = Image.new("RGBA", (cropped.width + padding * 2, cropped.height + padding * 2), (0, 0, 0, 0))
    canvas.paste(cropped, (padding, padding))
    return canvas


def estimate_furniture_pivot(img: Image.Image, layer_role: str, padding: int) -> Tuple[int, int]:
    arr = np.array(img)
    h, w, _ = arr.shape
    if layer_role in ("floor_tile", "floor_rug"):
        return w // 2, h // 2
    ys, xs = np.where(arr[:, :, 3] > 20)
    if len(xs) == 0:
        return w // 2, h - padding
    y_min, y_max = int(ys.min()), int(ys.max())
    obj_h = max(1, y_max - y_min)
    if layer_role.startswith("wall_"):
        return w // 2, y_max
    bottom_band = ys >= (y_max - max(6, int(obj_h * 0.15)))
    band_xs = xs[bottom_band]
    pivot_x = int((band_xs.min() + band_xs.max()) / 2) if len(band_xs) else w // 2
    base_band = ys >= (y_max - max(10, int(obj_h * 0.25)))
    base_xs = xs[base_band]
    base_w = int(base_xs.max() - base_xs.min()) if len(base_xs) else w
    y_offset = int(np.clip(base_w * 0.22, 6, obj_h * 0.38))
    return pivot_x, max(y_min, y_max - y_offset)


def save_masked_overlay(
    master_img: Image.Image,
    overlay_id: str,
    angle: str,
    layer_role: str,
    footprint_tiles: List[float],
    polys: List[List[Tuple[float, float]]],
    base_w: int,
    base_h: int,
    px: int,
    py: int,
    scales: List[int],
    out_dir: Path,
    max_scale: int,
) -> dict:
    """Slice a foreground occlusion overlay from a canonical furniture sprite using normalized polygon masks."""
    mw, mh = master_img.size
    mask = Image.new("L", (mw, mh), 0)
    dm = ImageDraw.Draw(mask)
    for poly in polys:
        dm.polygon([(int(round(nx * mw)), int(round(ny * mh))) for nx, ny in poly], fill=255)

    overlay_master = master_img.copy()
    alpha = ImageChops.multiply(master_img.getchannel("A"), mask)
    overlay_master.putalpha(alpha)

    overlay_dir = out_dir / "furniture" / overlay_id
    overlay_dir.mkdir(parents=True, exist_ok=True)
    token = ANGLE_FILE_TOKENS[angle]

    for sc in scales:
        img_sc = overlay_master if sc == max_scale else overlay_master.resize((base_w * sc, base_h * sc), Image.Resampling.LANCZOS)
        sfx = f"@{sc}x" if sc > 1 else ""
        img_sc.save(overlay_dir / f"{overlay_id}_{token}{sfx}.png", format="PNG", optimize=True)

    print(f"[OK] furniture/{overlay_id} [{angle} - OVERLAY] -> @1x {base_w}x{base_h}")
    return {
        "category": "work_area",
        "layer_role": layer_role,
        "footprint_tiles": {"x": footprint_tiles[0], "y": footprint_tiles[1]},
        "canonical_angles": [angle],
        "angles": {
            angle: {
                "file": f"furniture/{overlay_id}/{overlay_id}_{token}.png",
                "w": base_w,
                "h": base_h,
                "pivot_px": {"x": px, "y": py},
            }
        },
    }


def discover_furniture(raw_dir: Path, split_grid: bool) -> Dict[str, Dict[str, Image.Image]]:
    discovered: Dict[str, Dict[str, Image.Image]] = {}
    for path in sorted(raw_dir.rglob("*")):
        if not path.is_file() or path.suffix.lower() not in VALID_EXTS:
            continue
        rel, stem = path.relative_to(raw_dir), path.stem
        if split_grid:
            m_grid = GRID_REGEX.match(stem)
            asset_id = m_grid.group("asset") if m_grid else (rel.parts[0] if len(rel.parts) > 1 else stem)
            grid_img = Image.open(path)
            gw, gh = grid_img.size
            hw, hh = gw // 2, gh // 2
            discovered.setdefault(asset_id, {}).update({
                "SE": grid_img.crop((0, 0, hw, hh)),
                "SW": grid_img.crop((hw, 0, gw, hh)),
                "NW": grid_img.crop((0, hh, hw, gh)),
                "NE": grid_img.crop((hw, hh, gw, gh)),
            })
            continue

        if len(rel.parts) >= 2 and stem.upper() in ANGLE_FILE_TOKENS:
            discovered.setdefault(rel.parts[-2], {})[stem.upper()] = Image.open(path)
        else:
            m = ANGLE_REGEX.match(stem)
            if m:
                discovered.setdefault(m.group("asset"), {})[m.group("angle").upper()] = Image.open(path)
            else:
                print(f"[WARN] Skipping unrecognized file: {rel}")
    return discovered


def process_furniture(raw_dir: Path, out_dir: Path, scales: List[int], padding: int, max_size: int, bg_mode: str, thresh: int, split_grid: bool) -> Tuple[dict, List[str]]:
    discovered = discover_furniture(raw_dir, split_grid=split_grid)
    assets_manifest, warnings, max_scale = {}, [], max(scales)

    # Preserve existing 3D-rendered seating furniture entries from furniture_manifest.json
    existing_manifest_path = out_dir / "furniture" / "furniture_manifest.json"
    existing_assets = {}
    if existing_manifest_path.exists():
        try:
            existing_assets = json.loads(existing_manifest_path.read_text(encoding="utf-8")).get("assets", {})
        except Exception:
            existing_assets = {}

    for asset_id, angles_dict in sorted(discovered.items()):
        if asset_id.startswith("aquarium_fish_"):
            continue
        if asset_id in SOURCE_3D_FURNITURE and asset_id in existing_assets and existing_assets[asset_id].get("source_3d"):
            assets_manifest[asset_id] = existing_assets[asset_id]
            print(f"[KEEP] furniture/{asset_id} (3D Blender Holdout asset preserved)")
            continue
        meta = FURNITURE_CATALOG.get(asset_id, {"category": "custom", "layer_role": "static_furniture", "footprint_tiles": [1.0, 1.0], "canonical": ["SE"]})

        if meta.get("mirror_to_sw") and "SE" in angles_dict and "SW" not in angles_dict:
            angles_dict["SW"] = ImageOps.mirror(angles_dict["SE"])

        asset_out = out_dir / "furniture" / asset_id
        asset_out.mkdir(parents=True, exist_ok=True)
        entry = {
            "category": meta["category"],
            "layer_role": meta["layer_role"],
            "footprint_tiles": {"x": meta["footprint_tiles"][0], "y": meta["footprint_tiles"][1]},
            "canonical_angles": meta.get("canonical", list(angles_dict.keys())),
            "angles": {},
        }
        if "sockets" in meta:
            entry["sockets"] = meta["sockets"]

        expected_angles = list(meta.get("canonical", []))
        if meta.get("mirror_to_sw") and "SW" not in expected_angles:
            expected_angles.append("SW")

        for req_ang in expected_angles:
            if req_ang not in angles_dict:
                warnings.append(f"furniture/{asset_id}: missing canonical angle {req_ang}")

        for angle in [a for a in ("SE", "SW", "NW", "NE") if a in angles_dict]:
            cleaned = remove_background_and_despill(angles_dict[angle], bg_mode=bg_mode, thresh=thresh)
            cropped = crop_and_pad(cleaned, padding=padding)

            target_w = TARGET_1X_WIDTH.get(asset_id, 0)
            if target_w > 0:
                ratio = (target_w * max_scale) / max(1, cropped.width)
                cropped = cropped.resize(
                    (target_w * max_scale, max(1, int(round(cropped.height * ratio)))),
                    Image.Resampling.LANCZOS,
                )
            elif max_size > 0 and max(cropped.size) > max_size * max_scale:
                ratio = (max_size * max_scale) / max(cropped.size)
                cropped = cropped.resize(
                    (max(1, int(round(cropped.width * ratio))), max(1, int(round(cropped.height * ratio)))),
                    Image.Resampling.LANCZOS,
                )

            base_w = max(1, cropped.width // max_scale) if max_scale > 1 else cropped.width
            base_h = max(1, cropped.height // max_scale) if max_scale > 1 else cropped.height
            master_w, master_h = base_w * max_scale, base_h * max_scale
            if (cropped.width, cropped.height) != (master_w, master_h):
                cropped = cropped.resize((master_w, master_h), Image.Resampling.LANCZOS)

            base_img = cropped.resize((base_w, base_h), Image.Resampling.LANCZOS) if max_scale > 1 else cropped
            token = ANGLE_FILE_TOKENS[angle]

            for sc in scales:
                img_sc = base_img if sc == 1 else (cropped if sc == max_scale else cropped.resize((base_w * sc, base_h * sc), Image.Resampling.LANCZOS))
                sfx = f"@{sc}x" if sc > 1 else ""
                img_sc.save(asset_out / f"{asset_id}_{token}{sfx}.png", format="PNG", optimize=True)

            b_arr = np.array(base_img)
            if max(b_arr[0, 0, 3], b_arr[0, -1, 3], b_arr[-1, 0, 3], b_arr[-1, -1, 3]) > 5:
                warnings.append(f"furniture/{asset_id} [{angle}]: corner pixel not fully transparent")

            px, py = estimate_furniture_pivot(base_img, meta["layer_role"], padding)
            entry["angles"][angle] = {
                "file": f"furniture/{asset_id}/{asset_id}_{token}.png",
                "w": base_w,
                "h": base_h,
                "pivot_px": {"x": px, "y": py},
            }
            print(f"[OK] furniture/{asset_id} [{angle}] -> @1x {base_w}x{base_h}")

        assets_manifest[asset_id] = entry

    return assets_manifest, warnings


def main() -> int:
    parser = argparse.ArgumentParser(description="Post-process canonical furniture sprites into shared/Assets/furniture/")
    parser.add_argument("--raw-furniture", "--input", dest="raw_furniture", type=Path, default=Path("raw_sprites"))
    parser.add_argument("--output", type=Path, default=Path("shared/Assets"))
    parser.add_argument("--bg", choices=["auto", "green", "magenta", "white", "transparent"], default="auto")
    parser.add_argument("--thresh", type=int, default=48)
    parser.add_argument("--padding", type=int, default=4)
    parser.add_argument("--max-size", type=int, default=0)
    parser.add_argument("--scales", type=str, default="1,2,3")
    parser.add_argument("--split-grid", action="store_true")
    args = parser.parse_args()

    if not args.raw_furniture.exists():
        print(f"[ERROR] Input directory not found: {args.raw_furniture}", file=sys.stderr)
        return 1

    args.output.mkdir(parents=True, exist_ok=True)
    scales = sorted({int(s.strip()) for s in args.scales.split(",") if s.strip()})
    furn_assets, warnings = process_furniture(
        args.raw_furniture, args.output, scales, args.padding, args.max_size, args.bg, args.thresh, args.split_grid
    )

    furn_manifest = {
        "schema_version": "4.0.0",
        "projection": "dimetric_2_1",
        "tile_size_px": {"width": 256, "height": 128},
        "outline_hex": "#4A3528",
        "assets": furn_assets,
    }
    furn_dir = args.output / "furniture"
    furn_dir.mkdir(parents=True, exist_ok=True)
    fm_path = furn_dir / "furniture_manifest.json"
    fm_path.write_text(json.dumps(furn_manifest, indent=2), encoding="utf-8")

    print(f"\n[DONE] Manifest written to: {fm_path}")
    for w in warnings:
        print(f"  [WARN] {w}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
