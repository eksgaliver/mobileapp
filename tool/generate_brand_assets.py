"""Generates the S.T.A.R.S brand assets from the source artwork.

Run with: python tool/generate_brand_assets.py
"""

from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter

ROOT = Path(__file__).resolve().parent.parent
SOURCE = ROOT / "efd3372c-5567-4be0-b031-27cbff1f8355.jpg"

BG = (8, 8, 10, 255)
ASSETS = ROOT / "assets" / "brand"

# Densities used by Android (mipmap-<density> prefix, scale factor vs mdpi).
DENSITIES = {
    "mdpi": 1.0,
    "hdpi": 1.5,
    "xhdpi": 2.0,
    "xxhdpi": 3.0,
    "xxxhdpi": 4.0,
}


def smoothstep(value: float, low: float, high: float) -> float:
    if value <= low:
        return 0.0
    if value >= high:
        return 1.0
    t = (value - low) / (high - low)
    return t * t * (3 - 2 * t)


def load_source() -> Image.Image:
    image = Image.open(SOURCE).convert("RGB")
    if image.size != (1024, 1024):
        image = image.resize((1024, 1024), Image.LANCZOS)
    return image


def extract_mark(image: Image.Image) -> Image.Image:
    """Turns the artwork into a transparent, tightly cropped silver mark."""
    luminance = image.convert("L")
    alpha = Image.new("L", image.size)
    alpha.putdata([round(255 * smoothstep(v, 22, 78)) for v in luminance.getdata()])

    mark = image.convert("RGBA")
    mark.putalpha(alpha)

    bbox = alpha.point(lambda v: 255 if v > 18 else 0).getbbox()
    mark = mark.crop(bbox)

    # Re-centre inside a square canvas so every consumer can just centre it.
    side = int(max(mark.size) * 1.04)
    canvas = Image.new("RGBA", (side, side), (0, 0, 0, 0))
    canvas.paste(mark, ((side - mark.width) // 2, (side - mark.height) // 2), mark)
    return canvas.resize((1024, 1024), Image.LANCZOS)


def on_black(mark: Image.Image, size: int, coverage: float, glow: bool = True) -> Image.Image:
    """Composites the mark over a black tile (launcher / store icons)."""
    canvas = Image.new("RGBA", (size, size), BG)
    if glow:
        halo = Image.new("RGBA", (size, size), (0, 0, 0, 0))
        ImageDraw.Draw(halo).ellipse(
            (
                size * 0.12,
                size * 0.12,
                size * 0.88,
                size * 0.88,
            ),
            fill=(228, 232, 240, 26),
        )
        halo = halo.filter(ImageFilter.GaussianBlur(size * 0.14))
        canvas = Image.alpha_composite(canvas, halo)

    target = int(size * coverage)
    scaled = mark.resize((target, target), Image.LANCZOS)
    offset = ((size - target) // 2, (size - target) // 2)
    canvas.paste(scaled, offset, scaled)
    return canvas


def on_transparent(mark: Image.Image, size: int, coverage: float) -> Image.Image:
    canvas = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    target = int(size * coverage)
    scaled = mark.resize((target, target), Image.LANCZOS)
    offset = ((size - target) // 2, (size - target) // 2)
    canvas.paste(scaled, offset, scaled)
    return canvas


def write(image: Image.Image, path: Path) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    image.save(path, optimize=True)
    print(f"  {path.relative_to(ROOT)}")


def main() -> None:
    source = load_source()
    mark = extract_mark(source)
    ASSETS.mkdir(parents=True, exist_ok=True)

    print("App assets")
    write(mark.resize((512, 512), Image.LANCZOS), ASSETS / "logo_mark.png")

    print("Android launcher icons")
    res = ROOT / "android" / "app" / "src" / "main" / "res"
    for density, scale in DENSITIES.items():
        legacy = round(48 * scale)
        foreground = round(108 * scale)
        splash = round(104 * scale)

        write(on_black(mark, legacy, 0.86), res / f"mipmap-{density}" / "ic_launcher.png")

        round_icon = on_black(mark, legacy, 0.78)
        mask = Image.new("L", (legacy, legacy), 0)
        ImageDraw.Draw(mask).ellipse((0, 0, legacy - 1, legacy - 1), fill=255)
        round_icon.putalpha(mask)
        write(round_icon, res / f"mipmap-{density}" / "ic_launcher_round.png")

        # Adaptive foreground: the mark must stay inside the 66/108dp safe zone.
        write(on_transparent(mark, foreground, 0.60), res / f"mipmap-{density}" / "ic_launcher_foreground.png")
        write(on_transparent(mark, splash, 0.92), res / f"drawable-{density}" / "splash_logo.png")

    # Default bucket so the launch drawable resolves at any density.
    write(on_transparent(mark, 104, 0.92), res / "drawable" / "splash_logo.png")

    print("iOS app icons")
    ios_icons = {
        "Icon-App-20x20@1x.png": 20,
        "Icon-App-20x20@2x.png": 40,
        "Icon-App-20x20@3x.png": 60,
        "Icon-App-29x29@1x.png": 29,
        "Icon-App-29x29@2x.png": 58,
        "Icon-App-29x29@3x.png": 87,
        "Icon-App-40x40@1x.png": 40,
        "Icon-App-40x40@2x.png": 80,
        "Icon-App-40x40@3x.png": 120,
        "Icon-App-60x60@2x.png": 120,
        "Icon-App-60x60@3x.png": 180,
        "Icon-App-76x76@1x.png": 76,
        "Icon-App-76x76@2x.png": 152,
        "Icon-App-83.5x83.5@2x.png": 167,
        "Icon-App-1024x1024@1x.png": 1024,
    }
    iconset = ROOT / "ios" / "Runner" / "Assets.xcassets" / "AppIcon.appiconset"
    for name, size in ios_icons.items():
        write(on_black(mark, size, 0.86, glow=size >= 120), iconset / name)

    print("Web icons")
    web = ROOT / "web"
    write(on_black(mark, 32, 0.90, glow=False), web / "favicon.png")
    write(on_black(mark, 192, 0.88), web / "icons" / "Icon-192.png")
    write(on_black(mark, 512, 0.88), web / "icons" / "Icon-512.png")
    write(on_black(mark, 192, 0.64), web / "icons" / "Icon-maskable-192.png")
    write(on_black(mark, 512, 0.64), web / "icons" / "Icon-maskable-512.png")

    print("Done.")


if __name__ == "__main__":
    main()