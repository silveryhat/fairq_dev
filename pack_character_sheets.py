#!/usr/bin/env python3
"""Packs Blender frame sequences into @2x PNG sprite sheets + characters_manifest.json."""
import json
from pathlib import Path
from PIL import Image

ASSETS_ROOT = Path("shared/Assets")
RAW = Path("raw_renders")
OUT_CHAR = ASSETS_ROOT / "characters"
OUT_AV2D = ASSETS_ROOT / "avatars_2d"


def pack_sequence(frames: list[Path], out_png: Path, fps: int = 12) -> dict:
    imgs = [Image.open(p).convert("RGBA") for p in sorted(frames)]
    w, h = imgs[0].size
    sheet = Image.new("RGBA", (w * len(imgs), h), (0, 0, 0, 0))
    for i, im in enumerate(imgs):
        sheet.paste(im, (i * w, 0))
    out_png.parent.mkdir(parents=True, exist_ok=True)
    sheet.save(out_png, optimize=True)
    rel_file = out_png.relative_to(ASSETS_ROOT).as_posix()
    return {"file": rel_file, "frame_w": w, "frame_h": h, "frame_count": len(imgs), "fps": fps}


def main():
    manifest = {
        "schema_version": "5.0.0",
        "format": "png-spritesheet-2x",
        "scale": 2,
        "pivot_px": {"x": 200, "y": 434},
        "fish_pivot_px": {"x": 128, "y": 96},
        "gpu_mirror_rules": {"SW": "mirror_x(SE)", "NE": "mirror_x(NW)"},
        "techs": {},
        "clients": {},
        "fish": {},
        "avatars_2d": {},
    }

    for cat in ("techs", "clients"):
        cat_dir = RAW / cat
        if not cat_dir.exists():
            continue
        for char_dir in sorted(cat_dir.iterdir()):
            if not char_dir.is_dir():
                continue
            manifest[cat][char_dir.name] = {}
            for anim_dir in sorted(char_dir.iterdir()):
                if not anim_dir.is_dir():
                    continue
                manifest[cat][char_dir.name][anim_dir.name] = {}
                for ang in ("SE", "NW"):
                    pngs = sorted((anim_dir / ang).glob("*.png"))
                    if pngs:
                        out_p = OUT_CHAR / cat / char_dir.name / f"{anim_dir.name}_{ang}@2x.png"
                        manifest[cat][char_dir.name][anim_dir.name][ang] = pack_sequence(pngs, out_p, fps=12)

    fish_dir = RAW / "fish"
    if fish_dir.exists():
        for fdir in sorted(fish_dir.iterdir()):
            if not fdir.is_dir():
                continue
            manifest["fish"][fdir.name] = {}
            for ang in ("SE", "NW"):
                pngs = sorted((fdir / ang).glob("*.png"))
                if pngs:
                    out_p = OUT_CHAR / "aquarium" / fdir.name / f"swim_{ang}@2x.png"
                    manifest["fish"][fdir.name][ang] = pack_sequence(pngs, out_p, fps=6)

    av_in = RAW / "avatars_2d"
    if av_in.exists():
        OUT_AV2D.mkdir(parents=True, exist_ok=True)
        for p in sorted(av_in.glob("*.png")):
            if not p.is_file():
                continue
            dest = OUT_AV2D / f"{p.stem}@2x.png"
            Image.open(p).convert("RGBA").save(dest, optimize=True)
            manifest["avatars_2d"][p.stem] = f"avatars_2d/{dest.name}"

    OUT_CHAR.mkdir(parents=True, exist_ok=True)
    manifest_path = OUT_CHAR / "characters_manifest.json"
    manifest_path.write_text(json.dumps(manifest, indent=2), encoding="utf-8")
    print(f"[DONE] Packed sprite sheets -> {manifest_path}")


if __name__ == "__main__":
    main()