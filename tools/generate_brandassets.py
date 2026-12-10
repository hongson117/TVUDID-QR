#!/usr/bin/env python3
"""Generate tvOS layered App Icon & Top Shelf brand assets for TVUDID-QR."""
import json
import os
from PIL import Image, ImageDraw, ImageFont

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), ".."))
OUT = os.path.join(ROOT, "Resources", "Assets.xcassets", "App Icon & Top Shelf Image.brandassets")
os.makedirs(OUT, exist_ok=True)

NAVY = (12, 20, 38)
SLATE = (24, 38, 66)
TEAL = (56, 214, 199)
CYAN = (14, 165, 233)
WHITE = (255, 255, 255)


def load_font(size: int):
    candidates = [
        r"C:\Windows\Fonts\segoeuib.ttf",
        r"C:\Windows\Fonts\arialbd.ttf",
        "/System/Library/Fonts/Supplemental/Arial Bold.ttf",
        "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf",
    ]
    for path in candidates:
        if os.path.exists(path):
            return ImageFont.truetype(path, size)
    return ImageFont.load_default()


def draw_qr_motif(draw: ImageDraw.ImageDraw, x0: int, y0: int, size: int, color, accent):
    cell = max(2, size // 7)
    actual = cell * 7
    ox = x0 + (size - actual) // 2
    oy = y0 + (size - actual) // 2

    def finder(cx: int, cy: int):
        draw.rectangle([ox + cx * cell, oy + cy * cell, ox + (cx + 3) * cell - 1, oy + (cy + 3) * cell - 1],
                       outline=color, width=max(2, cell // 2))
        draw.rectangle([ox + (cx + 1) * cell, oy + (cy + 1) * cell, ox + (cx + 2) * cell - 1, oy + (cy + 2) * cell - 1],
                       fill=accent)

    finder(0, 0)
    finder(4, 0)
    finder(0, 4)

    for gx, gy in [(4, 4), (6, 4), (5, 5), (4, 6), (6, 6), (3, 2), (2, 3), (3, 4)]:
        draw.rectangle([ox + gx * cell, oy + gy * cell, ox + (gx + 1) * cell - 1, oy + (gy + 1) * cell - 1],
                       fill=color)


def make_layers(w: int, h: int):
    # Back layer: opaque deep navy with subtle radial teal glow
    back = Image.new("RGB", (w, h), NAVY)
    bd = ImageDraw.Draw(back)
    cx, cy = w // 2, h // 2
    max_r = int(min(w, h) * 0.65)
    step = max(6, max_r // 24)
    for r in range(max_r, 0, -step):
        factor = 1.0 - (r / max_r)
        c = (
            NAVY[0] + int(10 * factor),
            NAVY[1] + int(34 * factor),
            NAVY[2] + int(42 * factor),
        )
        bd.ellipse([cx - r, cy - r, cx + r, cy + r], fill=c)

    # Middle layer: translucent card frame + viewfinder corners
    mid = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    md = ImageDraw.Draw(mid)
    pad_x = int(w * 0.10)
    pad_y = int(h * 0.14)
    box = [pad_x, pad_y, w - pad_x, h - pad_y]
    radius = max(12, h // 10)
    md.rounded_rectangle(box, radius=radius, fill=(24, 38, 66, 175), outline=TEAL + (220,), width=max(3, w // 90))

    # Front layer: QR glyph on left + "UDID QR" typography on right
    front = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    fd = ImageDraw.Draw(front)
    qr_size = int(h * 0.44)
    qr_x = int(w * 0.17)
    qr_y = (h - qr_size) // 2
    draw_qr_motif(fd, qr_x, qr_y, qr_size, WHITE + (255,), TEAL + (255,))

    f_big = load_font(max(28, int(h * 0.23)))
    f_sub = load_font(max(18, int(h * 0.13)))
    tx = qr_x + qr_size + int(w * 0.06)
    b1 = fd.textbbox((0, 0), "UDID", font=f_big)
    b2 = fd.textbbox((0, 0), "QR · TV", font=f_sub)
    th1 = b1[3] - b1[1]
    th2 = b2[3] - b2[1]
    gap = max(6, h // 28)
    ty = (h - (th1 + gap + th2)) // 2 - b1[1]
    fd.text((tx, ty), "UDID", font=f_big, fill=WHITE + (255,))
    fd.text((tx, ty + th1 + gap), "QR · TV", font=f_sub, fill=TEAL + (255,))

    return back, mid, front


def write_layerstack(name: str, w: int, h: int) -> str:
    stack = os.path.join(OUT, f"{name}.imagestack")
    os.makedirs(stack, exist_ok=True)
    back, mid, front = make_layers(w, h)
    layers = [("Front", front), ("Middle", mid), ("Back", back)]
    layer_refs = []
    for lname, img in layers:
        ldir = os.path.join(stack, f"{lname}.imagestacklayer")
        cdir = os.path.join(ldir, "Content.imageset")
        os.makedirs(cdir, exist_ok=True)
        fn = "Content.png"
        img.save(os.path.join(cdir, fn), "PNG")
        with open(os.path.join(cdir, "Contents.json"), "w", encoding="utf-8") as f:
            json.dump(
                {
                    "images": [
                        {"idiom": "tv", "filename": fn, "scale": "1x"},
                        {"idiom": "tv", "scale": "2x"},
                    ],
                    "info": {"version": 1, "author": "xcode"},
                },
                f,
                indent=2,
            )
        with open(os.path.join(ldir, "Contents.json"), "w", encoding="utf-8") as f:
            json.dump({"info": {"version": 1, "author": "xcode"}}, f, indent=2)
        layer_refs.append({"filename": f"{lname}.imagestacklayer"})

    with open(os.path.join(stack, "Contents.json"), "w", encoding="utf-8") as f:
        json.dump(
            {
                "layers": layer_refs,
                "info": {"version": 1, "author": "xcode"},
                "properties": {"canvasSize": {"width": w, "height": h}},
            },
            f,
            indent=2,
        )
    return f"{name}.imagestack"


def write_topshelf(name: str, w: int, h: int) -> str:
    iset = os.path.join(OUT, f"{name}.imageset")
    os.makedirs(iset, exist_ok=True)
    img = Image.new("RGB", (w, h), NAVY)
    d = ImageDraw.Draw(img)
    d.rectangle([0, 0, max(18, w // 70), h], fill=TEAL)

    qr_box_size = int(h * 0.56)
    qx = int(w * 0.74)
    qy = (h - qr_box_size) // 2
    d.rounded_rectangle(
        [qx - 24, qy - 24, qx + qr_box_size + 24, qy + qr_box_size + 24],
        radius=32,
        fill=SLATE,
        outline=TEAL,
        width=6,
    )
    draw_qr_motif(d, qx, qy, qr_box_size, WHITE, TEAL)

    f_title = load_font(max(64, h // 6))
    f_sub = load_font(max(28, h // 15))
    title = "UDID QR · Apple TV"
    subtitle = "Scan QR to copy your Apple TV hardware UDID instantly"
    bb = d.textbbox((0, 0), title, font=f_title)
    th = bb[3] - bb[1]
    ty = (h - th) // 2 - bb[1] - 28
    d.text((int(w * 0.08), ty), title, font=f_title, fill=WHITE)
    d.text((int(w * 0.08), ty + th + 28), subtitle, font=f_sub, fill=TEAL)

    fn = "shelf.png"
    img.save(os.path.join(iset, fn), "PNG")
    with open(os.path.join(iset, "Contents.json"), "w", encoding="utf-8") as f:
        json.dump(
            {
                "images": [
                    {"idiom": "tv", "filename": fn, "scale": "1x"},
                    {"idiom": "tv", "scale": "2x"},
                ],
                "info": {"version": 1, "author": "xcode"},
            },
            f,
            indent=2,
        )
    return f"{name}.imageset"


def main():
    small = write_layerstack("App Icon - Small", 400, 240)
    large = write_layerstack("App Icon - Large", 1280, 768)
    ts1 = write_topshelf("Top Shelf Image", 1920, 720)
    tsw = write_topshelf("Top Shelf Image Wide", 2320, 720)

    with open(os.path.join(OUT, "Contents.json"), "w", encoding="utf-8") as f:
        json.dump(
            {
                "assets": [
                    {"idiom": "tv", "role": "primary-app-icon", "size": "1280x768", "filename": large},
                    {"idiom": "tv", "role": "primary-app-icon", "size": "400x240", "filename": small},
                    {"idiom": "tv", "role": "top-shelf-image", "size": "1920x720", "filename": ts1},
                    {"idiom": "tv", "role": "top-shelf-image-wide", "size": "2320x720", "filename": tsw},
                ],
                "info": {"version": 1, "author": "xcode"},
            },
            f,
            indent=2,
        )

    parent = os.path.join(os.path.dirname(OUT), "Contents.json")
    with open(parent, "w", encoding="utf-8") as f:
        json.dump({"info": {"version": 1, "author": "xcode"}}, f, indent=2)

    print(f"Generated tvOS brand assets at: {OUT}")


if __name__ == "__main__":
    main()
