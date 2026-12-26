import json
from pathlib import Path
from PIL import Image, ImageOps

REPO_ROOT = Path(__file__).resolve().parents[2]
ASSETS = REPO_ROOT / "shared/Assets"
furn_manifest = json.loads((ASSETS / "furniture/furniture_manifest.json").read_text(encoding="utf-8"))["assets"]
char_manifest = json.loads((ASSETS / "characters/characters_manifest.json").read_text(encoding="utf-8"))
CHAR_PIV = (char_manifest["pivot_px"]["x"], char_manifest["pivot_px"]["y"])

def load_furn_2x(asset_id, angle):
    meta = furn_manifest[asset_id]["angles"][angle]
    p1x = ASSETS / meta["file"]
    p2x = p1x.with_name(p1x.stem + "@2x.png")
    img = Image.open(p2x).convert("RGBA")
    return img, (meta["pivot_px"]["x"] * 2, meta["pivot_px"]["y"] * 2)

def load_char_2x(cat, cid, anim, angle):
    src_ang = {"SE": "SE", "NW": "NW", "SW": "SE", "NE": "NW"}[angle]
    mirror = angle in ("SW", "NE")
    meta = char_manifest[cat][cid][anim][src_ang]
    sheet = Image.open(ASSETS / meta["file"]).convert("RGBA")
    idx = meta["frame_count"] // 2  # middle frame so ease-in poses are settled
    fw, fh = meta["frame_w"], meta["frame_h"]
    frame = sheet.crop((idx * fw, 0, (idx + 1) * fw, fh))
    if mirror:
        frame = ImageOps.mirror(frame)
    return frame, CHAR_PIV

canvas = Image.new("RGBA", (1800, 920), (250, 243, 232, 255))

def paste_at(img, piv, xy):
    canvas.alpha_composite(img, (int(xy[0] - piv[0]), int(xy[1] - piv[1])))

# 1. NAIL STATION (Left): Pure 3D Holdout compositing — zero 2D overlay splits or hand masks!
desk_pos = (420, 480)
tech_pos = (desk_pos[0] + 75, desk_pos[1] - 49)
stool_pos = (tech_pos[0] + 26, tech_pos[1] - 2)
client_pos = (desk_pos[0] - 87, desk_pos[1] + 23)
cchair_pos = (client_pos[0] - 15, client_pos[1] + 28)

paste_at(*load_furn_2x("nail_tech_stool", "SW"), stool_pos)
paste_at(*load_furn_2x("nail_desk_unit", "SW"), desk_pos)
paste_at(*load_char_2x("techs", "tech_f_01", "seated_work", "SW"), tech_pos)
paste_at(*load_furn_2x("nail_client_chair", "NE"), cchair_pos)
paste_at(*load_char_2x("clients", "client_f_01", "seated_nail", "NE"), client_pos)

# 2. PEDICURE STATION (Center): Pure 3D Holdout compositing!
pedi_pos = (1020, 500)
pedi_client_pos = (pedi_pos[0] - 6, pedi_pos[1] - 4)
pedi_tech_pos = (pedi_pos[0] - 189, pedi_pos[1] + 94)
pstool_pos = (pedi_tech_pos[0] - 23, pedi_tech_pos[1] + 11)

paste_at(*load_furn_2x("pedicure_platform_module", "SW"), (pedi_pos[0], pedi_pos[1] + 25))
paste_at(*load_furn_2x("pedicure_chair_basin", "SW"), pedi_pos)
paste_at(*load_char_2x("clients", "client_m_01", "seated_pedi", "SW"), pedi_client_pos)
paste_at(*load_furn_2x("pedicure_tech_stool", "SW"), pstool_pos)
paste_at(*load_char_2x("techs", "tech_f_01", "seated_work", "NE"), pedi_tech_pos)

# 3. WAITING CHAIRS (Right): Pure 3D Holdout compositing!
w1_pos = (1540, 360)
paste_at(*load_furn_2x("waiting_massage_chair", "SW"), w1_pos)
paste_at(*load_char_2x("clients", "client_f_02", "seated_waiting", "SW"), (w1_pos[0] - 11, w1_pos[1] + 1))

w2_pos = (1540, 680)
paste_at(*load_furn_2x("waiting_massage_chair", "SW"), w2_pos)
paste_at(*load_char_2x("clients", "client_m_02", "seated_waiting", "SW"), (w2_pos[0] - 11, w2_pos[1] + 1))

out_path = REPO_ROOT / "client_stations_test.png"
canvas.save(out_path)
print(f"[OK] Saved {out_path}")
