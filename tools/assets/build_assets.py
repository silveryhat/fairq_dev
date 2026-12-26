#!/usr/bin/env python3
"""
Nail Salon FairQ — Unified Hybrid Asset Builder (v5.2)
Aligned with fairq_app.md (FairQ/shared/Assets/ monorepo layout):
  1. Furniture / World / Seasonal (35 static items, locked canonical angles matching shared/concept_salon.png):
     Nano Banana 3 (v1beta native RGBA transparency) -> process_sprites.py (@1x/@2x/@3x PNGs) -> shared/Assets/furniture/
  2. Characters / Clients / Koi Fish / 2D Avatars:
     Nano Banana 3 -> Meshy -> Blender -> pack_character_sheets.py -> shared/Assets/characters/ & avatars_2d/
  3. Asset Validation: Verifies canonical furniture PNGs + character/fish/avatar PNG sprite sheets
"""

import argparse
import json
import os
import subprocess
import sys
import time
from io import BytesIO
from pathlib import Path
from typing import Dict, List, Tuple

from PIL import Image

SCRIPT_DIR = Path(__file__).resolve().parent
REPO_ROOT = SCRIPT_DIR.parents[1]

FURN_PREFIX_TRANSPARENT = (
    "2D cel-shaded vector game asset illustration matching the attached salon reference image's "
    "exact cozy modern nail spa art style. Crisp uniform dark espresso-brown outlines (#4A3528), "
    "clean flat 2-step cel-shading with soft warm highlights from the top-left, zero photorealism, "
    "zero noise. Strict 2:1 dimetric isometric projection (26.565-degree isometric edge angle). "
    "Isolated single object centered with generous margin on a transparent background. "
    "NO room, NO floor planks, NO walls, NO cast floor shadow, NO characters or people, NO text."
)

FURN_PREFIX_CHROMA = (
    "2D cel-shaded vector game asset illustration matching the attached salon reference image's "
    "exact cozy modern nail spa art style. Crisp uniform dark espresso-brown outlines (#4A3528), "
    "clean flat 2-step cel-shading with soft warm highlights from the top-left, zero photorealism, "
    "zero noise. Strict 2:1 dimetric isometric projection (26.565-degree isometric edge angle). "
    "Isolated single object centered with generous margin on a flat, solid, unlit {chroma_desc} background. "
    "NO room, NO floor planks, NO walls, NO cast floor shadow, NO characters or people, NO text."
)

AXIS_DESC = {
    "SE": "its front side facing down-right (SE, long edge running bottom-left to top-right /)",
    "SW": "its front side facing down-left (SW, long edge running top-left to bottom-right \\)",
    "NE": "its front side facing up-right toward the desk (NE, rear/backrest facing bottom-left SW)",
}

# (group, canonical_angle, mirror_sw, chroma_color_fallback, prompt_description)
FURNITURE_ASSETS: Dict[str, Tuple[str, str, bool, str, str]] = {
    # Group: work_area (Locked: Nail Client = NE, Nail Tech = SW, Pedi Chair = SW)
    "nail_desk_unit": ("work_area", "SW", False, "green", "A single modern manicure nail desk positioned exactly like the nail desks in the attached salon reference: long edge running top-left to bottom-right (\\), cream-white rectangular body (#FAF3E8) with honey-oak wood tabletop (#D8B48A), right-end drawers with small brass pulls, small cream wrist cushion centered on top, and sleek white curved arched LED task lamp on the back-left corner. Only the desk and lamp—no chairs."),
    "nail_client_chair": ("work_area", "NE", False, "green", "A single ergonomic cushioned salon client swivel chair positioned on the bottom-left side of a nail desk, facing UP-RIGHT (NE) toward the desk so its curved oatmeal-cream backrest and honey-oak outer back shell face down-left toward the viewer, atop a 5-star caster wheel base."),
    "nail_tech_stool": ("work_area", "SW", False, "green", "A single compact armless rolling nail technician stool with round oatmeal-cream padded cushion (#EFE6D5), subtle seam stitching, short chrome stem, and 5-star caster wheel base."),
    "pedicure_chair_basin": ("work_area", "SW", False, "magenta", "A single luxury spa pedicure throne chair with integrated foot basin facing DOWN-LEFT (SW), matching the pedicure chairs in the reference image. Plush oatmeal-cream leather armchair (#EFE6D5), wide armrests with honey-oak trim, clean white porcelain base housing a recessed foot spa basin filled with pale-aqua water (#BCE6EE) and chrome gooseneck faucet. No people, no front stool, no floor platform."),
    "pedicure_tech_stool": ("work_area", "SW", False, "green", "A single low circular padded cream technician/footrest stool (#EFE6D5) on a short compact base, matching the stools in front of the pedicure basins in the reference image."),
    "pedicure_side_caddy": ("work_area", "SW", False, "green", "A single small square honey-oak wooden salon side caddy cabinet (#C49A6C) facing SW with an open front shelf, holding folded white spa towels and two tiny pastel bottles on top."),
    "pedicure_platform_module": ("work_area", "SW", False, "green", "A single modular low-profile raised honey-oak wood floor platform dais tile (#D8B48A), isometric square slab (~24px thick) with chamfered edge and subtle horizontal wood plank lines."),

    # Group: aquarium (Tank base, glass front, plants; swimming koi fish come from Blender sprite sheets)
    "fish_tank_cabinet_base": ("aquarium", "SE", False, "magenta", "A medium-length freestanding rectangular isometric aquarium stand cabinet with open-top empty glass tank back/rim, long face running bottom-left to top-right (/), facing SE toward the waiting area. Warm medium-oak wood base cabinet (#C49A6C) with two recessed cabinet doors and brass knobs, pale sandy gravel inside the bottom tank rim. NO fish, NO green plants, NO front glare."),
    "fish_tank_glass_front": ("aquarium", "SE", False, "magenta", "Only the translucent pale-aqua glass tank enclosure (#BCE6EE) aligned on the SW-to-NE (/) divider axis, with thin espresso-brown corner frame edges, top water surface line, and crisp diagonal white glass reflection streaks. Empty hollow glass box with NO cabinet below and NO fish."),
    "aquarium_plant_cluster": ("aquarium", "SE", False, "magenta", "A small submerged cluster of bright-green ribbon and fern aquarium plants (#769F63) anchored in three smooth grey-taupe river pebbles."),

    # Group: waiting_area
    "waiting_rug_circular": ("waiting_area", "SE", False, "green", "A single large fluffy white/cream circular area rug (#FAF5EB) viewed in 2:1 isometric projection (flat ellipse) with soft scalloped plush wool perimeter tufts."),
    "reception_desk": ("waiting_area", "SW", False, "green", "A single modern curved C-shaped cream-white reception desk counter (#FAF3E8) matching the reception desk in the reference image, with honey-oak top rim (#D8B48A), curved front facing down-left (SW), and clean empty countertop. No flowers, no tablet, no rug."),
    "reception_flower_vase": ("waiting_area", "SE", False, "magenta", "A single small rounded cream ceramic flower vase overflowing with a cheerful bouquet of pastel pink, coral, and sunny-yellow blooms with sage-green leaves."),
    "reception_pos_tablet": ("waiting_area", "SW", False, "green", "A sleek tilted white/charcoal POS tablet on a compact aluminum counter stand paired beside a tiny white tap-to-pay card terminal."),
    "waiting_massage_chair": ("waiting_area", "SW", False, "green", "A single zero-gravity spa lounge massage chair facing DOWN-LEFT (SW), matching the waiting chairs in the reference image. Sculpted oatmeal-cream leather body (#EFE6D5) in a relaxed semi-reclined curve with pillow headrest, curved padded armrests, and extended footrest."),

    # Group: wall_fixture (Left Wall = SE, Right Wall = SW, Sconces mirrored SE->SW)
    "wall_sconce_classic": ("wall_fixture", "SE", True, "green", "A single wall-mounted brushed-brass curved arm sconce light fixture (#D4AC63) mounted on a left back-wall facing SE, with a warm cream conical lampshade and gentle warm glow."),
    "wall_mirror_oval": ("wall_fixture", "SE", False, "magenta", "A single tall vertical oval salon wall mirror mounted on a left back-wall facing SE, with thin brushed-brass gold frame (#D4AC63) and clean diagonal glass shine."),
    "wall_window_sunlit": ("wall_fixture", "SE", False, "green", "A single tall rectangular framed salon window mounted on a left back-wall facing SE, with warm honey-oak outer frame (#D8B48A), cream 2x3 mullion grid panes, and soft golden sunlit sky glow."),
    "wall_frame_botanical_small": ("wall_fixture", "SE", False, "magenta", "A single small vertical honey-oak framed minimalist sage-green botanical leaf art print on cream matte paper, facing SE."),
    "wall_art_zen": ("wall_fixture", "SW", False, "magenta", "A single large horizontal honey-oak framed Zen botanical print mounted on a right back-wall facing SW, depicting soft sage-green monstera and palm leaves (#769F63) over warm ivory paper."),
    "wall_polish_rack": ("wall_fixture", "SW", False, "magenta", "A single 3-tier honey-oak floating wall display shelf mounted on a right back-wall facing SW, neatly stocked with 20 colorful miniature nail polish bottles."),

    # Group: foliage
    "plant_potted_tall_leafy": ("foliage", "SE", False, "magenta", "A single tall lush tropical indoor spa plant with broad arching green leaves (#769F63) in a rounded matte terracotta-beige pot (#C88A65)."),
    "plant_potted_monstera": ("foliage", "SE", False, "magenta", "A single medium-tall split-leaf Monstera indoor plant (#769F63) in a ribbed warm cream ceramic pot."),
    "plant_potted_broadleaf": ("foliage", "SE", False, "magenta", "A single upright bushy broadleaf indoor ficus/palm spa plant (#769F63) in a warm terracotta pot (#C88A65)."),

    # Group: architecture (active floor tile; walls & floor slab are rendered procedurally in SwiftUI)
    "floor_tile_oak_plank": ("architecture", "SE", False, "magenta", "A single flat isometric 2:1 diamond floor tile of seamless light honey-oak hardwood planks (#D8B48A) with crisp dark espresso plank seam lines."),

    # Group: decor (3 Ông Địa altars + 7 animated corner water fountains, all locked SW)
    "altar_ong_dia_honey_oak": ("waiting_area", "SW", False, "green", "A compact Vietnamese Ông Địa & Thần Tài floor shrine altar in warm honey-oak wood facing SW with tiny porcelain figurines, incense burner, and miniature fruit offerings."),
    "altar_ong_dia_rosewood": ("waiting_area", "SW", False, "green", "A compact Vietnamese Ông Địa & Thần Tài floor shrine altar in rich classic rosewood with gilded trim facing SW, miniature porcelain deities, incense cup, and fruit dish."),
    "altar_ong_dia_cream_walnut": ("waiting_area", "SW", False, "green", "A modern minimalist Vietnamese Ông Địa & Thần Tài floor shrine altar in cream-ivory and warm walnut wood facing SW with tiny porcelain deities and incense cup."),
    "fountain_zen_bamboo": ("waiting_area", "SW", False, "green", "A serene Zen stone and bamboo indoor corner water fountain facing SW with tiered dark river stone basin, green bamboo spout, and smooth pebbles."),
    "fountain_lotus_ceramic": ("waiting_area", "SW", False, "green", "An elegant tiered cream ceramic lotus indoor spa water fountain facing SW with sculpted lotus petals spilling into a scalloped round basin."),
    "fountain_terracotta_urn": ("waiting_area", "SW", False, "green", "A warm Mediterranean terracotta urn indoor spa water fountain facing SW pouring gently into a wide clay pebble catch basin."),
    "fountain_japanese_zen": ("waiting_area", "SW", False, "green", "A Japanese Zen shishi-odoshi bamboo and mossy granite indoor corner water fountain facing SW with tranquil stepped water pools."),
    "fountain_karesansui_waterfall": ("waiting_area", "SW", False, "green", "A Karesansui zen rock garden miniature waterfall indoor corner fountain facing SW with dark slate ledges and raked pale sand accent."),
    "fountain_chinese_bamboo": ("waiting_area", "SW", False, "green", "A traditional Chinese tiered bamboo-and-jade ceramic indoor water fountain facing SW with curved bamboo spouts over river pebbles."),
    "fountain_spinning_ball": ("waiting_area", "SW", False, "green", "A Feng Shui rolling jade-marble spinning water sphere indoor spa fountain facing SW seated on a dark stone pedestal bowl."),

    # Group: seasonal
    "wall_art_seasonal_spring": ("seasonal", "SW", False, "magenta", "A single large horizontal honey-oak framed spring art print facing SW featuring delicate pastel pink cherry blossom branches on warm cream paper."),
    "wall_art_seasonal_summer": ("seasonal", "SW", False, "magenta", "A single large horizontal honey-oak framed summer botanical print facing SW featuring sunlit coastal palms and bright coral/citrus accents on cream paper."),
    "wall_art_seasonal_autumn": ("seasonal", "SW", False, "green", "A single large horizontal honey-oak framed autumn botanical print facing SW featuring warm amber, rust, and golden maple leaves on cream paper."),
    "wall_art_seasonal_winter": ("seasonal", "SW", False, "magenta", "A single large horizontal honey-oak framed winter art print facing SW featuring frosted evergreen pine branches and soft golden starlights on cream paper."),
    "wall_sconce_firework": ("seasonal", "SE", True, "green", "A single festive New Year wall sconce light fixture facing SE shaped as a stylized radiating golden-and-champagne starburst firework in brushed brass (#D4AC63)."),
    "wall_lantern_lunar": ("seasonal", "SE", True, "green", "A single festive Lunar New Year wall-mounted crimson-red and gold silk oval lantern sconce facing SE with a gold tassel and warm inner glow."),
    "decor_flower_pot_summer": ("seasonal", "SE", False, "magenta", "A single cheerful glazed cream/terracotta floor planter overflowing with vibrant coral, sunny-yellow, and magenta summer blooming flowers and green leaves."),
}


def supports_native_transparency(model_id: str) -> bool:
    return "nano-banana-3" in model_id.lower()


def generate_image_with_retry(client, model_id: str, contents: list, image_size: str = "1K", max_retries: int = 4) -> Image.Image:
    from google.genai.types import GenerateContentConfig, ImageConfig

    if supports_native_transparency(model_id):
        img_cfg = ImageConfig(
            aspect_ratio="1:1",
            image_size=image_size,
            background="TRANSPARENT",
        )
    else:
        img_cfg = ImageConfig(aspect_ratio="1:1", image_size=image_size)

    delay = 3.0
    last_err = None
    for attempt in range(1, max_retries + 1):
        try:
            response = client.models.generate_content(
                model=model_id,
                contents=contents,
                config=GenerateContentConfig(
                    response_modalities=["IMAGE"],
                    image_config=img_cfg,
                ),
            )
            if response.candidates and response.candidates[0].content and response.candidates[0].content.parts:
                for part in response.candidates[0].content.parts:
                    if part.inline_data and part.inline_data.data:
                        return Image.open(BytesIO(part.inline_data.data)).convert("RGBA")
            raise RuntimeError("Model returned no image data.")
        except Exception as exc:
            last_err = exc
            if attempt < max_retries:
                print(f"    [RETRY {attempt}/{max_retries - 1}] {exc} — waiting {delay:.0f}s...")
                time.sleep(delay)
                delay *= 2
    raise RuntimeError(f"Failed after {max_retries} attempts: {last_err}")


def resolve_ref_path(ref_arg: Path) -> Path:
    if ref_arg.exists():
        return ref_arg
    fallback = REPO_ROOT / "concept_salon.png"
    if fallback.exists():
        return fallback
    return ref_arg


def run_furniture_pipeline(args, target_ids: List[str], reroll_set: set) -> int:
    try:
        from google import genai
    except ImportError:
        print("[ERROR] Missing google-genai SDK. Run: pip install -r tools/assets/requirements.txt")
        return 1

    api_key = args.api_key or os.environ.get("GEMINI_API_KEY", "")
    if not api_key:
        print("[ERROR] GEMINI_API_KEY is not set (required for furniture generation).")
        return 1

    ref_path = resolve_ref_path(args.ref)
    if not ref_path.exists():
        print(f"[ERROR] Style reference image not found at: {args.ref}")
        print("        Save your salon concept image as 'shared/concept_salon.png'.")
        return 1
    processor = SCRIPT_DIR / "process_sprites.py"
    if not processor.exists():
        print(f"[ERROR] {processor} not found.")
        return 1

    use_transparent = supports_native_transparency(args.model)
    print(f"[INFO] Model: {args.model} (native transparency: {use_transparent}, api_version: v1beta)")
    print(f"[INFO] Style reference: {ref_path}")

    args.raw_furn.mkdir(parents=True, exist_ok=True)
    style_ref = Image.open(ref_path).convert("RGB")
    # Pin v1beta so Nano Banana 3 parameters (e.g. background="TRANSPARENT") are accepted cleanly
    client = genai.Client(api_key=api_key, http_options={"api_version": "v1beta", "timeout": 300_000})

    for asset_id in target_ids:
        if asset_id not in FURNITURE_ASSETS:
            print(f"[WARN] Unknown furniture asset '{asset_id}', skipping.")
            continue
        _, canon_angle, _, chroma_color, subject_desc = FURNITURE_ASSETS[asset_id]
        if use_transparent:
            prefix = FURN_PREFIX_TRANSPARENT
        else:
            chroma_desc = "pure bright magenta (#FF00FF)" if chroma_color == "magenta" else "pure bright neon green (#00FF00)"
            prefix = FURN_PREFIX_CHROMA.format(chroma_desc=chroma_desc)

        out_dir = args.raw_furn / asset_id
        out_dir.mkdir(parents=True, exist_ok=True)

        canon_path = out_dir / f"{canon_angle}.png"
        if args.overwrite or (asset_id, canon_angle) in reroll_set or not canon_path.exists():
            print(f"[GEN] furniture/{asset_id} [{canon_angle} - CANONICAL]...")
            p = f"{prefix}\n\nSubject: {subject_desc}\nExact Camera Orientation: Show the object with {AXIS_DESC[canon_angle]}."
            img = generate_image_with_retry(client, args.model, [p, style_ref], args.size)
            img.save(canon_path)
            time.sleep(0.8)
        else:
            print(f"[SKIP] furniture/{asset_id} [{canon_angle}] already exists.")

    print("\n--- Running process_sprites.py (Calibrated @1x/@2x PNG scaling + manifest) ---")
    return subprocess.run([
        sys.executable, str(processor),
        "--raw-furniture", str(args.raw_furn),
        "--output", str(args.out_dir),
        "--scales", args.scales,
    ]).returncode


def run_character_spritesheet_pipeline() -> int:
    packer = SCRIPT_DIR / "pack_character_sheets.py"
    raw_renders = REPO_ROOT / "raw_renders"
    if not raw_renders.exists():
        print("[INFO] Skipping character packing: 'raw_renders/' not found yet (run Blender step first).")
        return 0
    if not packer.exists():
        print(f"[WARN] 'raw_renders/' exists, but '{packer}' is missing.")
        return 1

    print("\n--- Running pack_character_sheets.py (Packing Blender renders -> shared/Assets/) ---")
    return subprocess.run([sys.executable, str(packer)]).returncode


def validate_all_assets(out_dir: Path) -> int:
    print("\n--- Running Asset Portability & Completeness Validation ---")
    errors, warnings = [], []

    furn_manifest_path = out_dir / "furniture" / "furniture_manifest.json"
    if furn_manifest_path.exists():
        fm = json.loads(furn_manifest_path.read_text(encoding="utf-8"))
        assets = fm.get("assets", {})
        for aid, (_, canon_ang, mirror_sw, _, _) in FURNITURE_ASSETS.items():
            if aid not in assets:
                warnings.append(f"Furniture not yet generated: {aid}")
                continue
            angles = assets[aid].get("angles", {})
            expected = [canon_ang] + (["SW"] if mirror_sw and canon_ang != "SW" else [])
            for ang in expected:
                if ang not in angles:
                    errors.append(f"Missing canonical angle {ang} for furniture/{aid}")
                else:
                    rel_f = out_dir / angles[ang]["file"]
                    rel_2x = rel_f.with_name(rel_f.stem + "@2x" + rel_f.suffix)
                    if not rel_f.exists():
                        errors.append(f"Missing @1x PNG file: {rel_f}")
                    if not rel_2x.exists():
                        errors.append(f"Missing @2x PNG file: {rel_2x}")
        extra_furn = sorted(set(assets.keys()) - set(FURNITURE_ASSETS.keys()))
        for extra in extra_furn:
            warnings.append(f"Unregistered furniture entry in manifest: {extra}")
        print(f"[CHECK] Furniture validated (canonical locked angles, @1x + @2x): {len(assets)}/{len(FURNITURE_ASSETS)} generated.")
    else:
        warnings.append("No shared/Assets/furniture/furniture_manifest.json found yet.")

    char_manifest_path = out_dir / "characters" / "characters_manifest.json"
    if char_manifest_path.exists():
        cm = json.loads(char_manifest_path.read_text(encoding="utf-8"))
        if cm.get("format") not in ("png-spritesheet-2x", "webp_sprite_sheet", "webp-spritesheet-2x"):
            warnings.append(
                "Legacy SVG characters_manifest.json detected. Delete old shared/Assets/characters "
                "and shared/Assets/avatars_2d, then run Blender + pack_character_sheets.py."
            )
        else:
            sheet_count = 0
            for group_key in ("techs", "clients"):
                for char_id, anims in cm.get(group_key, {}).items():
                    for anim_name, angs in anims.items():
                        for ang in ("SE", "NW"):
                            if ang not in angs:
                                warnings.append(f"Missing {ang} sprite sheet for {group_key}/{char_id}/{anim_name}")
                                continue
                            f_path = Path(angs[ang]["file"])
                            if not f_path.exists() and not (out_dir / f_path).exists():
                                errors.append(f"Missing sprite sheet: {f_path}")
                            sheet_count += 1
            for fish_id, angs in cm.get("fish", {}).items():
                for ang in ("SE", "NW"):
                    if ang in angs:
                        f_path = Path(angs[ang]["file"])
                        if not f_path.exists() and not (out_dir / f_path).exists():
                            errors.append(f"Missing fish sprite sheet: {f_path}")
                        sheet_count += 1
            for tech_id, rel_av in cm.get("avatars_2d", {}).items():
                if not isinstance(rel_av, str):
                    continue
                av_path = out_dir / rel_av
                if not av_path.exists():
                    errors.append(f"Missing 2D roster avatar PNG: {av_path}")
            print(
                f"[CHECK] Character & Fish Sprite Sheets validated ({cm.get('format')}): "
                f"{len(cm.get('techs', {}))} techs, {len(cm.get('clients', {}))} clients, "
                f"{len(cm.get('fish', {}))} fish ({sheet_count} sheets checked)."
            )
    else:
        warnings.append("No shared/Assets/characters/characters_manifest.json found yet (run Blender + pack_character_sheets.py).")

    for w in warnings:
        print(f"  [WARN] {w}")
    for e in errors:
        print(f"  [ERROR] {e}")

    return 1 if errors else 0


def main() -> int:
    parser = argparse.ArgumentParser(description="Nail Salon FairQ Unified Hybrid Asset Builder (v5.3)")
    parser.add_argument("--target", choices=["all", "furniture", "characters", "validate"], default="all")
    parser.add_argument("--group", choices=["all", "work_area", "aquarium", "waiting_area", "wall_fixture", "foliage", "architecture", "seasonal"], default="all")
    parser.add_argument("--only", type=str, default="")
    parser.add_argument("--reroll", type=str, default="")
    parser.add_argument("--overwrite", action="store_true")
    parser.add_argument("--ref", type=Path, default=REPO_ROOT / "shared/concept_salon.png")
    parser.add_argument("--raw-furn", type=Path, default=REPO_ROOT / "raw_sprites")
    parser.add_argument("--out-dir", type=Path, default=REPO_ROOT / "shared/Assets")
    parser.add_argument("--model", type=str, default="gemini-nano-banana-3")
    parser.add_argument("--size", choices=["1K", "2K"], default="1K")
    parser.add_argument("--scales", type=str, default="1,2")
    parser.add_argument("--api-key", type=str, default="")
    args = parser.parse_args()

    reroll_set = set()
    if args.reroll.strip():
        for item in args.reroll.split(","):
            if ":" in item:
                a_id, ang = item.strip().split(":", 1)
                reroll_set.add((a_id.strip(), ang.strip().upper()))

    if args.only.strip():
        target_ids = [x.strip() for x in args.only.split(",") if x.strip()]
    elif reroll_set:
        target_ids = sorted({a_id for a_id, _ in reroll_set})
    elif args.group != "all":
        target_ids = [aid for aid, meta in FURNITURE_ASSETS.items() if meta[0] == args.group]
    else:
        target_ids = list(FURNITURE_ASSETS.keys())

    if args.target in ("all", "furniture"):
        rc = run_furniture_pipeline(args, target_ids, reroll_set)
        if rc != 0:
            return rc

    if args.target in ("all", "characters") and not args.only.strip() and not reroll_set and args.group == "all":
        rc = run_character_spritesheet_pipeline()
        if rc != 0:
            return rc

    return validate_all_assets(args.out_dir)


if __name__ == "__main__":
    raise SystemExit(main())