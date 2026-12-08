"""Generate Android seasonal resources only; never rewrite source artwork.

Requires Pillow in the development environment, not the app dependency graph.
The original misspelled asset names are intentional. Full alpha bounds (including
edge decorations) are fitted inside a 46dp square on the adaptive 108dp canvas:
its diagonal fits inside Android's central 66dp safe circle under every mask.
Legacy artwork fits a centered 88% square; no seasonal artwork is cropped.
"""
from pathlib import Path
from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
RES = ROOT / "android/app/src/main/res"
ASSETS = ROOT / "assets/icons"
ART = {
    "nowruz": ("nowruz_icon.png", "nowruz_icon_forgound.png"),
    "yalda": ("Yalda_icon.png", "yalda_icon_foreground.png"),
    "christmas": ("christmas_icon.png", "christmas_icon_forground.png"),
    "valentines": ("valentines_icon.png", "valentines_icon_forground.png"),
}
DENSITIES = {"mdpi": 1, "hdpi": 1.5, "xhdpi": 2, "xxhdpi": 3, "xxxhdpi": 4}


def fitted(source, canvas_size, extent):
    image = Image.open(source).convert("RGBA")
    bounds = image.getchannel("A").getbbox()
    if not bounds:
        raise ValueError(f"Empty image: {source}")
    image = image.crop(bounds)
    image.thumbnail((extent, extent), Image.Resampling.LANCZOS)
    canvas = Image.new("RGBA", (canvas_size, canvas_size))
    canvas.alpha_composite(image, ((canvas_size - image.width) // 2,
                                   (canvas_size - image.height) // 2))
    return canvas


def generate():
    for key, (legacy, foreground) in ART.items():
        for density, scale in DENSITIES.items():
            legacy_dir = RES / f"mipmap-{density}"
            foreground_dir = RES / f"drawable-{density}"
            legacy_dir.mkdir(parents=True, exist_ok=True)
            foreground_dir.mkdir(parents=True, exist_ok=True)
            size = round(48 * scale)
            fitted(ASSETS / legacy, size, round(size * .88)).save(
                legacy_dir / f"ic_launcher_{key}.png")
            fitted(ASSETS / foreground, round(108 * scale), round(46 * scale)).save(
                foreground_dir / f"ic_launcher_{key}_foreground.png")
        adaptive = RES / "mipmap-anydpi-v26" / f"ic_launcher_{key}.xml"
        adaptive.write_text(
            '<?xml version="1.0" encoding="utf-8"?>\n'
            '<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">\n'
            '    <background android:drawable="@color/ic_launcher_background" />\n'
            f'    <foreground android:drawable="@drawable/ic_launcher_{key}_foreground" />\n'
            '</adaptive-icon>\n', encoding="utf-8")


if __name__ == "__main__":
    generate()
