"""Recorta el fondo de las ilustraciones de tiers (assets/growth) con rembg + isnet-anime.

Genera assets/growth/tierN_cut.png con fondo transparente.
Uso: python tools/cut_growth_bg.py
"""
from pathlib import Path

from PIL import Image
from rembg import new_session, remove

ROOT = Path(__file__).resolve().parent.parent
SRC_DIR = ROOT / "assets" / "growth"

session = new_session("isnet-anime")

for n in (1, 2, 3):
    src = SRC_DIR / f"tier{n}.webp"
    dst = SRC_DIR / f"tier{n}_cut.png"
    img = Image.open(src)
    out = remove(img, session=session)
    out.save(dst)
    print(f"{dst.name}: {out.size}, modo {out.mode}")
