"""Contact sheets and HUD-button mock-ups for the icon option renders (PIL only).

  python sheets.py <raw_dir> <out_dir>

<raw_dir>/A and <raw_dir>/B hold the 512 px renders from icons.py. Writes the final
A/<name>.png, B/<name>.png (re-centred, 80% fill, optional glow), sheet_*.png,
hud_buttons_*.png and small_*.png (44 px legibility check) into <out_dir>.
"""
import os
import sys

from PIL import Image, ImageChops, ImageDraw, ImageFilter, ImageFont

NAMES = ["trophy", "rebirth", "trail", "aura", "pals", "gift", "gem", "quests", "gear", "star", "lock", "seed",
         "axe", "crown"]
GLOW = {"aura": (255, 214, 70), "trail": (214, 150, 255)}
FONT = "/usr/share/fonts/opentype/inter/Inter-ExtraBold.otf"
BG = (0x24, 0x18, 0x48)
BUTTONS = [("Rebirth", "rebirth", "#78c8ff", "#286ee6"), ("Trails", "trail", "#be78ff", "#643cdc"),
           ("Aura", "aura", "#ffd250", "#f08c1e"), ("Pals", "pals", "#aaf078", "#3caa46"),
           ("Daily", "gift", "#78ffa0", "#1eaa5a"), ("Store", "gem", "#ffa0dc", "#dc3ca0")]


def hexrgb(h):
    h = h.lstrip("#")
    return tuple(int(h[i:i + 2], 16) for i in (0, 2, 4))


def finalize(src, name):
    """Crop to the alpha box, refit to 80% of 512, add a soft glow where the icon wants one."""
    im = Image.open(src).convert("RGBA")
    box = im.getchannel("A").point(lambda v: 255 if v > 8 else 0).getbbox()
    im = im.crop(box)
    k = 410 / max(im.size)
    im = im.resize((max(1, round(im.width * k)), max(1, round(im.height * k))), Image.LANCZOS)
    out = Image.new("RGBA", (512, 512), (0, 0, 0, 0))
    out.alpha_composite(im, ((512 - im.width) // 2, (512 - im.height) // 2))
    if name in GLOW:
        a = out.getchannel("A").filter(ImageFilter.GaussianBlur(20)).point(lambda v: int(v * 0.55))
        glow = Image.new("RGBA", (512, 512), GLOW[name] + (0,))
        glow.putalpha(a)
        glow.alpha_composite(out)
        out = glow
    return out


def text(draw, xy, s, font, fill=(255, 255, 255), stroke=3, anchor="mm"):
    draw.text(xy, s, font=font, fill=fill, stroke_width=stroke, stroke_fill=(20, 14, 30), anchor=anchor)


def shadowed(icon, size):
    """Icon at `size` px with a soft dark drop shadow so it separates from a same-hue button."""
    ic = icon.resize((size, size), Image.LANCZOS)
    pad = 8
    canvas = Image.new("RGBA", (size + pad * 2, size + pad * 2), (0, 0, 0, 0))
    a = Image.new("L", canvas.size, 0)
    a.paste(ic.getchannel("A"), (pad, pad + max(1, size // 30)))
    a = a.filter(ImageFilter.GaussianBlur(max(1.0, size / 40))).point(lambda v: int(min(255, v * 0.75)))
    sh = Image.new("RGBA", canvas.size, (20, 10, 40, 0))
    sh.putalpha(a)
    canvas.alpha_composite(sh)
    canvas.alpha_composite(ic, (pad, pad))
    return canvas, pad


def sheet(icons, style, path):
    cols, cell, pad = 7, 200, 24
    W, H = cols * cell + pad * 2, 2 * (cell + 30) + pad * 2 + 50
    im = Image.new("RGBA", (W, H), BG + (255,))
    d = ImageDraw.Draw(im)
    title = {"A": "Option A  -  Glossy toy", "B": "Option B  -  Low-poly gem"}[style]
    text(d, (pad + 6, pad + 16), title, ImageFont.truetype(FONT, 30), anchor="lm")
    f = ImageFont.truetype(FONT, 20)
    for i, n in enumerate(NAMES):
        x, y = pad + (i % cols) * cell, pad + 50 + (i // cols) * (cell + 30)
        im.alpha_composite(icons[n].resize((160, 160), Image.LANCZOS), (x + 20, y + 14))
        text(d, (x + cell // 2, y + 196), n, f, stroke=2)
    im.convert("RGB").save(path)


def button(icon, label, top, bot, px, scale):
    """One HUD button: px = logical size (88 or 44), drawn at `scale`."""
    S = px * scale
    ss = 4
    big = Image.new("RGBA", (S * ss, S * ss), (0, 0, 0, 0))
    grad = Image.new("RGBA", (1, 256))
    t, b = hexrgb(top), hexrgb(bot)
    for y in range(256):
        grad.putpixel((0, y), tuple(round(t[c] + (b[c] - t[c]) * y / 255) for c in range(3)) + (255,))
    grad = grad.resize(big.size, Image.BILINEAR)
    mask = Image.new("L", big.size, 0)
    rad = round(S * ss * 0.2)
    bw = round(3 * scale * ss * px / 88) if px < 88 else 3 * scale * ss
    ImageDraw.Draw(mask).rounded_rectangle((0, 0, big.width - 1, big.height - 1), rad, fill=255)
    big.paste((20, 14, 30, 255), (0, 0), mask)
    inner = Image.new("L", big.size, 0)
    ImageDraw.Draw(inner).rounded_rectangle((bw, bw, big.width - 1 - bw, big.height - 1 - bw), rad - bw, fill=255)
    big.paste(grad, (0, 0), inner)
    # glossy top band like the game's buttons
    gl = Image.new("L", big.size, 0)
    ImageDraw.Draw(gl).rounded_rectangle((bw * 2, bw * 2, big.width - 1 - bw * 2, big.height * 0.42), rad - bw * 2, fill=46)
    big.paste((255, 255, 255, 255), (0, 0), ImageChops.multiply(gl, inner))
    im = big.resize((S, S), Image.LANCZOS)
    isz = round(S * 0.66)
    ic, pad = shadowed(icon, isz)
    im.alpha_composite(ic, ((S - isz) // 2 - pad, round(S * 0.04) - pad))
    d = ImageDraw.Draw(im)
    text(d, (S // 2, round(S * 0.81)), label, ImageFont.truetype(FONT, round(S * 0.2)), stroke=max(1, round(S * 0.022)))
    return im


def hud(icons, style, path):
    scale, gap = 2, 24
    W = 6 * 176 + 7 * gap
    H = 60 + 176 + 44 + 110 + 30 + 88 + 40
    im = Image.new("RGBA", (W, H), BG + (255,))
    d = ImageDraw.Draw(im)
    f = ImageFont.truetype(FONT, 22)
    title = {"A": "Option A  -  Glossy toy", "B": "Option B  -  Low-poly gem"}[style]
    text(d, (gap, 30), title + "   (88 px buttons at 2x)", f, anchor="lm", stroke=2)
    for i, (label, name, top, bot) in enumerate(BUTTONS):
        im.alpha_composite(button(icons[name], label, top, bot, 88, scale), (gap + i * (176 + gap), 60))
    # Wins counter: trophy at 52 px (2x) next to the number
    y = 60 + 176 + 34
    tr, pad = shadowed(icons["trophy"], 104)
    im.alpha_composite(tr, (gap - pad, y - pad))
    text(d, (gap + 118, y + 54), "1.68K", ImageFont.truetype(FONT, 68), fill=(255, 221, 51), stroke=6, anchor="lm")
    # phone size: the same buttons at 44 px, shown 1x and 2x
    x0 = gap + 430
    text(d, (x0, y + 4), "phone: 44 px buttons (1x, then 2x)", ImageFont.truetype(FONT, 18), anchor="lm", stroke=2)
    for i, (label, name, top, bot) in enumerate(BUTTONS):
        im.alpha_composite(button(icons[name], label, top, bot, 44, 1), (x0 + i * 52, y + 24))
    y2 = y + 24 + 44 + 16
    for i, (label, name, top, bot) in enumerate(BUTTONS):
        im.alpha_composite(button(icons[name], label, top, bot, 44, 2), (x0 + i * 100, y2))
    im.convert("RGB").save(path)


def small(icons, path):
    """All 14 at 44 px and 22 px on light and dark, for the legibility check."""
    W = 14 * 56 + 16
    im = Image.new("RGBA", (W, 190), BG + (255,))
    ImageDraw.Draw(im).rectangle((0, 95, W, 190), fill=(150, 200, 120, 255))
    for i, n in enumerate(NAMES):
        for row, y in enumerate((8, 103)):
            im.alpha_composite(icons[n].resize((44, 44), Image.LANCZOS), (8 + i * 56, y))
            im.alpha_composite(icons[n].resize((22, 22), Image.LANCZOS), (19 + i * 56, y + 54))
    im = im.resize((im.width * 2, im.height * 2), Image.NEAREST)
    im.convert("RGB").save(path)


def main():
    raw, out = sys.argv[1], sys.argv[2]
    for style in ("A", "B"):
        if not os.path.isdir(os.path.join(raw, style)):
            continue
        os.makedirs(os.path.join(out, style), exist_ok=True)
        icons = {}
        for n in NAMES:
            src = os.path.join(raw, style, n + ".png")
            if os.path.exists(src):
                icons[n] = finalize(src, n)
                icons[n].save(os.path.join(out, style, n + ".png"))
        if len(icons) == len(NAMES):
            sheet(icons, style, os.path.join(out, "sheet_%s.png" % style))
            hud(icons, style, os.path.join(out, "hud_buttons_%s.png" % style))
            small(icons, os.path.join(out, "small_%s.png" % style))


if __name__ == "__main__":
    main()
