#!/usr/bin/env python3
"""
Nail Salon FairQ — Unified Client-Proportion Anchor-Locked Concept Generator
- Locks ALL 6 Male Techs (tech_m_01..06) onto client_m_01.png proportions/eyes
- Locks ALL 6 Female Techs (tech_f_01..06) onto client_f_02.png proportions/eyes
- Protects the 4 approved Clients (client_f_01, client_f_02, client_m_01, client_m_02) in --keep by default
- Koi Fish lock onto shared/concept_salon.png
"""
import argparse
import os
import shutil
import time
from io import BytesIO
from pathlib import Path
from typing import List

from PIL import Image
from google import genai
from google.genai.types import GenerateContentConfig, ImageConfig

REPO_ROOT = Path(__file__).resolve().parents[2]
MODEL_ID = "gemini-nano-banana-3"
OUT_DIR = REPO_ROOT / "raw_concepts"
ANCHOR_DIR = OUT_DIR / "anchors"

MALE_TECHS = {
    "tech_m_01": (
        "Hair: neat short wavy dark-brown hair (same hairstyle as reference). "
        "Skin & Eyes: warm light-peach skin, dark espresso-brown eyes WITH white sclera and highlight dot. "
        "Outfit: soft sage-green V-neck scrub top and matching full-length scrub pants, clean gray-and-cream sneakers."
    ),
    "tech_m_02": (
        "Hair: neat side-part jet-black hair. "
        "Skin & Eyes: fair warm ivory skin, dark espresso-brown eyes WITH white sclera and highlight dot. "
        "Outfit: muted charcoal-slate V-neck scrub top and matching full-length scrub pants, clean gray-and-cream sneakers."
    ),
    "tech_m_03": (
        "Hair: stylish swept-back chestnut-brown hair with soft volume. "
        "Skin & Eyes: warm golden-olive tan skin, warm hazel-brown eyes WITH white sclera and highlight dot. "
        "Outfit: muted teal V-neck scrub top and matching full-length scrub pants, clean gray-and-cream sneakers."
    ),
    "tech_m_04": (
        "Hair: soft layered bangs/fringe in dark espresso-brown hair. "
        "Skin & Eyes: warm medium-tan skin, dark brown eyes WITH white sclera and highlight dot. "
        "Outfit: soft slate-navy V-neck scrub top and matching full-length scrub pants, clean gray-and-cream sneakers."
    ),
    "tech_m_05": (
        "Hair: short neat cropped taper black hair. "
        "Skin & Eyes: warm caramel-brown skin, deep amber-brown eyes WITH white sclera and highlight dot. "
        "Outfit: warm taupe-sand V-neck scrub top and matching full-length scrub pants, clean gray-and-cream sneakers."
    ),
    "tech_m_06": (
        "Hair: tousled wavy medium-brown hair with soft middle-part bangs. "
        "Skin & Eyes: warm light-peach skin, warm hazel-amber eyes WITH white sclera and highlight dot. "
        "Outfit: soft dusty-eucalyptus mint V-neck scrub top and matching full-length scrub pants, clean gray-and-cream sneakers."
    ),
}

FEMALE_TECHS = {
    "tech_f_01": (
        "Hair: neat low messy bun in warm espresso-brown hair with soft face-framing strands. "
        "Skin & Eyes: warm golden-olive tan skin, warm hazel-brown eyes WITH white sclera and highlight dot. "
        "Outfit: soft sage-green V-neck scrub top and matching full-length scrub pants, clean gray-and-cream sneakers."
    ),
    "tech_f_02": (
        "Hair: smooth chin-length caramel-brown bob haircut with side-swept bangs. "
        "Skin & Eyes: fair warm ivory skin, dark brown eyes WITH white sclera and highlight dot. "
        "Outfit: muted dusty-rose V-neck scrub top and matching full-length scrub pants, clean gray-and-cream sneakers."
    ),
    "tech_f_03": (
        "Hair: long straight jet-black hair with soft front bangs. "
        "Skin & Eyes: warm light-peach skin, dark espresso-brown eyes WITH white sclera and highlight dot. "
        "Outfit: muted slate-blue V-neck scrub top and matching full-length scrub pants, clean gray-and-cream sneakers."
    ),
    "tech_f_04": (
        "Hair: high chestnut-brown ponytail tied with a soft cream scrunchie and wispy bangs. "
        "Skin & Eyes: warm medium-tan skin, deep amber-brown eyes WITH white sclera and highlight dot. "
        "Outfit: warm cream-ivory V-neck scrub top and matching full-length scrub pants, clean gray-and-cream sneakers."
    ),
    "tech_f_05": (
        "Hair: wavy dark-brown shoulder-length hair with soft bangs. "
        "Skin & Eyes: warm light-peach skin, dark espresso-brown eyes WITH white sclera and highlight dot. "
        "Outfit: muted soft-lavender V-neck scrub top and matching full-length scrub pants, clean gray-and-cream sneakers."
    ),
    "tech_f_06": (
        "Hair: cute layered auburn-copper pixie cut. "
        "Skin & Eyes: warm caramel-brown skin, warm hazel-amber eyes WITH white sclera and highlight dot. "
        "Outfit: soft mint-teal V-neck scrub top and matching full-length scrub pants, clean gray-and-cream sneakers."
    ),
}

MALE_CLIENTS = {
    "client_m_01": (
        "Hair: neat short wavy brown hair. "
        "Skin & Eyes: warm light-peach skin, dark espresso-brown eyes WITH white sclera and highlight dot. "
        "Outfit: neat hip-length oatmeal-cream crewneck sweater, slim relaxed khaki-tan pants, clean white-and-taupe sneakers."
    ),
    "client_m_02": (
        "Hair: short side-part black hair. "
        "Skin & Eyes: warm medium-tan skin, deep espresso-brown eyes WITH white sclera and highlight dot. "
        "Outfit: neat tucked-in sage-olive short-sleeve button-up shirt, slim charcoal-gray pants, clean brown loafers."
    ),
}

FEMALE_CLIENTS = {
    "client_f_01": (
        "Hair: shoulder-length wavy chestnut-brown bob hair with soft bangs. "
        "Skin & Eyes: warm golden-olive tan skin, warm hazel-brown eyes WITH white sclera and highlight dot. "
        "Outfit: neat hip-length coral-peach knit top (NOT oversized/baggy), slim cream-ivory ankle trousers, comfortable brown loafers."
    ),
    "client_f_02": "ANCHOR (kept untouched)",
}

KOI_PRESETS = {
    "fish_gold": "Kohaku koi fish, bright orange-red and pearl-white organic koi markings, flowing delicate fins",
    "fish_yellow": "Yamabuki Ogon koi fish, warm golden-yellow metallic scales and delicate translucent fins",
    "fish_blue": "Asagi sky-blue koi fish, soft powder-blue back scales with cream belly and coral-tinted fins",
}

TECH_FROM_CLIENT_PROMPT = (
    "Edit the attached reference character sheet to create a nail salon TECHNICIAN while keeping the EXACT same body proportions and art style. "
    "STRICTLY PRESERVE from the reference image:\n"
    "- Exact same head-to-body ratio, body height, shoulder width, waist height, leg length, and A-pose arm angle\n"
    "- Exact same eye drawing style (same eye shape, lash thickness, white sclera, dark outer iris ring, lighter bottom iris gradient, crisp white highlight dot, eyebrow thickness, tiny nose dot, smile, and smooth soft cheek blush with NO hatch lines)\n"
    "- Exact same open 5-finger hands and ears\n"
    "- Exact same #4A3528 dark espresso-brown line weight, flat 2-step cel-shading, and pure solid white (#FFFFFF) background with zero shadows.\n\n"
    "REPLACE the casual clothes with a clean short-sleeve V-neck spa scrub uniform (with ONLY a single small pocket on the wearer's left chest — "
    "NO ID badge, NO name tag, NO lower hip pockets, NO hanging accessories) and matching full-length scrub pants + sneakers, "
    "using these character details:\n{desc}"
)

CLIENT_F_LOCK_PROMPT = (
    "Edit the attached reference character (Image 1) to create a second female salon client with the EXACT same body height, "
    "head-to-body ratio, waist height, long slim leg length, open 5-finger hands, and exact eye drawing style "
    "(white sclera, dark outer iris ring, lighter bottom iris, white shine dot, smooth soft cheek blush with NO hatch lines). "
    "Pure solid white (#FFFFFF) background, #4A3528 outlines, zero shadows.\n\n"
    "ONLY CHANGE hairstyle, skin/eye tone, and outfit colors/style to:\n{desc}"
)

CLIENT_M_LOCK_PROMPT = (
    "Create a male salon client combining the EXACT male face, eyebrows, and detailed white-sclera eyes of Image 1 "
    "with the EXACT tall body height, waist position, and long slim leg length of Image 2. "
    "STRICTLY keep Image 1's white-sclera eyes (NO solid button eyes, NO cheek hatch lines), Image 2's tall leg proportions, "
    "open 5-finger hands, #4A3528 outlines, and pure solid white (#FFFFFF) background.\n\n"
    "Character details:\n{desc}"
)

KOI_PROMPT = (
    "Clean side-profile illustration of a single stylized cute {desc}, matching the attached salon reference's "
    "cozy cel-shaded art style and #4A3528 dark espresso-brown outlines. Straight horizontal swimming body posture (not curved), "
    "centered on a pure solid white (#FFFFFF) background, NO water, NO bubbles, NO shadows."
)


def load_or_lock_anchor(anchor_name: str, source_rel: Path) -> Image.Image:
    ANCHOR_DIR.mkdir(parents=True, exist_ok=True)
    dst = ANCHOR_DIR / anchor_name
    if not dst.exists():
        if not source_rel.exists():
            raise SystemExit(f"[ERROR] Anchor source missing: {source_rel}")
        shutil.copy2(source_rel, dst)
        print(f"[ANCHOR] Locked {dst} from {source_rel}")
    return Image.open(dst).convert("RGB")


def generate_one(client, ref_imgs: List[Image.Image], prompt: str, out_path: Path, overwrite: bool):
    if out_path.exists() and not overwrite:
        print(f"[SKIP] {out_path}")
        return
    print(f"[GEN] {out_path}...")
    resp = client.models.generate_content(
        model=MODEL_ID,
        contents=[prompt, *ref_imgs],
        config=GenerateContentConfig(
            response_modalities=["IMAGE"],
            image_config=ImageConfig(aspect_ratio="1:1", image_size="1K"),
        ),
    )
    if resp.candidates and resp.candidates[0].content and resp.candidates[0].content.parts:
        for part in resp.candidates[0].content.parts:
            if part.inline_data and part.inline_data.data:
                out_path.parent.mkdir(parents=True, exist_ok=True)
                Image.open(BytesIO(part.inline_data.data)).convert("RGBA").save(out_path)
                return
    raise RuntimeError(f"No image returned for {out_path}")


def main():
    p = argparse.ArgumentParser(description="Nail Salon FairQ Client-Proportion Anchor-Locked Generator")
    p.add_argument("--target", choices=["all", "male_techs", "female_techs", "clients", "fish"], default="all")
    p.add_argument("--overwrite", action="store_true")
    p.add_argument("--only", type=str, default="", help="Comma-separated IDs, e.g. tech_m_01,tech_f_03")
    p.add_argument(
        "--keep",
        type=str,
        default="client_f_01,client_f_02,client_m_01,client_m_02",
        help="IDs never to overwrite (defaults to your 4 approved clients)",
    )
    args = p.parse_args()

    api_key = os.environ.get("GEMINI_API_KEY", "")
    if not api_key:
        raise SystemExit("Set $env:GEMINI_API_KEY first.")
    client = genai.Client(api_key=api_key)

    only_set = {x.strip() for x in args.only.split(",") if x.strip()}
    keep_set = {x.strip() for x in args.keep.split(",") if x.strip()}

    def should_run(cid: str) -> bool:
        if cid in keep_set:
            return False
        return (not only_set) or (cid in only_set)

    if args.target in ("all", "male_techs"):
        cm_anchor = load_or_lock_anchor("master_male_client_anchor.png", OUT_DIR / "clients" / "client_m_01.png")
        for cid, desc in MALE_TECHS.items():
            if should_run(cid):
                generate_one(client, [cm_anchor], TECH_FROM_CLIENT_PROMPT.format(desc=desc), OUT_DIR / "techs" / f"{cid}.png", args.overwrite)
                time.sleep(0.8)

    if args.target in ("all", "female_techs"):
        cf_anchor = load_or_lock_anchor("master_female_client_anchor.png", OUT_DIR / "clients" / "client_f_02.png")
        for cid, desc in FEMALE_TECHS.items():
            if should_run(cid):
                generate_one(client, [cf_anchor], TECH_FROM_CLIENT_PROMPT.format(desc=desc), OUT_DIR / "techs" / f"{cid}.png", args.overwrite)
                time.sleep(0.8)

    if args.target in ("all", "clients"):
        m_anchor = load_or_lock_anchor("master_male_anchor.png", OUT_DIR / "techs" / "tech_m_01.png")
        cf_anchor = load_or_lock_anchor("master_female_client_anchor.png", OUT_DIR / "clients" / "client_f_02.png")
        for cid, desc in FEMALE_CLIENTS.items():
            if cid != "client_f_02" and should_run(cid):
                generate_one(client, [cf_anchor], CLIENT_F_LOCK_PROMPT.format(desc=desc), OUT_DIR / "clients" / f"{cid}.png", args.overwrite)
                time.sleep(0.8)
        for cid, desc in MALE_CLIENTS.items():
            if should_run(cid):
                generate_one(client, [m_anchor, cf_anchor], CLIENT_M_LOCK_PROMPT.format(desc=desc), OUT_DIR / "clients" / f"{cid}.png", args.overwrite)
                time.sleep(0.8)

    if args.target in ("all", "fish"):
        salon_ref = REPO_ROOT / "shared/concept_salon.png"
        if not salon_ref.exists():
            salon_ref = REPO_ROOT / "concept_salon.png"
        if not salon_ref.exists():
            raise SystemExit("[ERROR] Reference image not found at shared/concept_salon.png or concept_salon.png")
        ref_img = Image.open(salon_ref).convert("RGB")
        for fid, desc in KOI_PRESETS.items():
            if should_run(fid):
                generate_one(client, [ref_img], KOI_PROMPT.format(desc=desc), OUT_DIR / "fish" / f"{fid}.png", args.overwrite)
                time.sleep(0.8)

    print("[DONE]")


if __name__ == "__main__":
    main()