"""Generate thumbnail JPEG 432x576 untuk aset produk KOPEX STORE.

Jalankan ulang setelah `npm run seed` bila file aset berubah:
    python scripts/make_thumbs.py
"""

from pathlib import Path
from PIL import Image

ROOT = Path(__file__).resolve().parent.parent / "public" / "images" / "kopex_store"
OUT = ROOT / "thumbs"
SIZE = (432, 576)


def main() -> None:
    sources = sorted(p for p in ROOT.glob("*/*.jpg") if "thumbs" not in p.parts)
    total_before = 0
    total_after = 0

    for src in sources:
        target = OUT / src.relative_to(ROOT)
        target.parent.mkdir(parents=True, exist_ok=True)
        with Image.open(src) as img:
            thumb = img.copy()
            thumb.thumbnail(SIZE, Image.Resampling.LANCZOS)
            thumb.convert("RGB").save(target, "JPEG", quality=75, optimize=True)
        total_before += src.stat().st_size
        total_after += target.stat().st_size

    print(f"{len(sources)} thumbnail dibuat di {OUT}")
    print(
        f"Total {total_before / 1024 / 1024:.2f} MB -> "
        f"{total_after / 1024 / 1024:.2f} MB "
        f"({100 * total_after / max(total_before, 1):.0f}%)"
    )


if __name__ == "__main__":
    main()
