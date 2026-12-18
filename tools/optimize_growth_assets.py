"""Convierte los recortes PNG de assets/growth a webp con alpha (alto 1024).

Uso: python tools/optimize_growth_assets.py
"""
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
SRC_DIR = ROOT / "assets" / "growth"
MAX_HEIGHT = 1024
MAX_KB = 300

for n in (1, 2, 3):
    src = SRC_DIR / f"tier{n}_cut.png"
    dst = SRC_DIR / f"tier{n}_cut.webp"
    img = Image.open(src).convert("RGBA")
    if img.height > MAX_HEIGHT:
        w = round(img.width * MAX_HEIGHT / img.height)
        img = img.resize((w, MAX_HEIGHT), Image.LANCZOS)
    for quality in (85, 75, 65):
        img.save(dst, "WEBP", quality=quality)
        kb = dst.stat().st_size / 1024
        if kb <= MAX_KB:
            break
    print(f"{dst.name}: {img.size}, {kb:.0f} KB (q={quality})")
    assert kb <= MAX_KB, f"{dst.name} sigue sobre {MAX_KB} KB"
