#!/usr/bin/env python3
"""Packs Blender frame sequences into @2x WebP sprite sheets + characters_manifest.json (non-destructive merge)."""
import json
from pathlib import Path
from PIL import Image

REPO_ROOT = Path(__file__).resolve().parents[2]
ASSETS_ROOT = REPO_ROOT / "shared/Assets"
RAW = REPO_ROOT / "raw_renders"
OUT_CHAR = ASSETS_ROOT / "characters"
OUT_AV2D = ASSETS_ROOT / "avatars_2d"

# Unused client animations excluded from the mobile bundle (clients only sit at stations / waiting chairs)
SKIPPED_CLIENT_ANIMS = {"stand_idle", "walk"}
WEBP_QUALITY = 90


def pack_sequence(frames: list[Path], out_webp: Path, fps: int = 12) -> dict:
    imgs = [Image.open(p).convert("RGBA") for p in sorted(frames)]
    w, h = imgs[0].size
    sheet = Image.new("RGBA", (w * len(imgs), h), (0, 0, 0, 0))
    for i, im in enumerate(imgs):
        sheet.paste(im, (i * w, 0))
    out_webp.parent.mkdir(parents=True, exist_ok=True)
    sheet.save(out_webp, format="WEBP", quality=WEBP_QUALITY, method=6, exact=True)
    rel_file = out_webp.relative_to(ASSETS_ROOT).as_posix()
    return {"file": rel_file, "frame_w": w, "frame_h": h, "frame_count": len(imgs), "fps": fps}


def load_existing_manifest(manifest_path: Path) -> dict:
    default = {
        "schema_version": "5.0.0",
        "format": "webp_sprite_sheet",
        "scale": 2,
        "pivot_px": {"x": 200, "y": 434},
        "fish_pivot_px": {"x": 128, "y": 96},
        "gpu_mirror_rules": {"SW": "mirror_x(SE)", "NE": "mirror_x(NW)"},
        "techs": {},
        "clients": {},
        "fish": {},
        "avatars_2d": {},
    }
    if not manifest_path.exists():
        return default
    try:
        loaded = json.loads(manifest_path.read_text(encoding="utf-8"))
        for k, v in default.items():
            loaded.setdefault(k, v)
        loaded["format"] = "webp_sprite_sheet"
        return loaded
    except Exception as exc:
        print(f"[WARN] Could not parse existing characters_manifest.json ({exc}); starting fresh.")
        return default


def main():
    OUT_CHAR.mkdir(parents=True, exist_ok=True)
    manifest_path = OUT_CHAR / "characters_manifest.json"
    manifest = load_existing_manifest(manifest_path)

    for cat in ("techs", "clients"):
        cat_dir = RAW / cat
        if not cat_dir.exists():
            continue
        for char_dir in sorted(cat_dir.iterdir()):
            if not char_dir.is_dir():
                continue
            char_entry = manifest[cat].setdefault(char_dir.name, {})
            for anim_dir in sorted(char_dir.iterdir()):
                if not anim_dir.is_dir():
                    continue
                if cat == "clients" and anim_dir.name in SKIPPED_CLIENT_ANIMS:
                    continue
                anim_entry = char_entry.setdefault(anim_dir.name, {})
                for ang in ("SE", "NW"):
                    pngs = sorted((anim_dir / ang).glob("*.png"))
                    if pngs:
                        out_p = OUT_CHAR / cat / char_dir.name / f"{anim_dir.name}_{ang}@2x.webp"
                        anim_entry[ang] = pack_sequence(pngs, out_p, fps=12)

    fish_dir = RAW / "fish"
    if fish_dir.exists():
        for fdir in sorted(fish_dir.iterdir()):
            if not fdir.is_dir():
                continue
            fish_entry = manifest["fish"].setdefault(fdir.name, {})
            for ang in ("SE", "NW"):
                pngs = sorted((fdir / ang).glob("*.png"))
                if pngs:
                    out_p = OUT_CHAR / "aquarium" / fdir.name / f"swim_{ang}@2x.webp"
                    fish_entry[ang] = pack_sequence(pngs, out_p, fps=6)

    av_in = RAW / "avatars_2d"
    if av_in.exists():
        OUT_AV2D.mkdir(parents=True, exist_ok=True)
        for p in sorted(av_in.glob("*.png")):
            if not p.is_file():
                continue
            dest = OUT_AV2D / f"{p.stem}@2x.png"
            Image.open(p).convert("RGBA").save(dest, optimize=True)
            manifest["avatars_2d"][p.stem] = f"avatars_2d/{dest.name}"

    manifest_path.write_text(json.dumps(manifest, indent=2), encoding="utf-8")
    print(f"[DONE] Packed WebP sprite sheets (merged) -> {manifest_path}")


if __name__ == "__main__":
    main()
