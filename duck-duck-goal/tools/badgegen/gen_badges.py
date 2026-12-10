"""Badge icons for Duck Duck Goal (512x512 PNG, round art in a square, as Roblox crops badges to a
circle). Run: python3 tools/badgegen/gen_badges.py  ->  assets/badges/<Key>.png
Upload each in Creator Hub when making the badge, then paste the badge id into Config.Badges."""
import math
import os

from PIL import Image, ImageDraw, ImageFont

OUT = os.path.join(os.path.dirname(__file__), "..", "..", "assets", "badges")
FONT = "/usr/share/fonts/opentype/inter/InterDisplay-Bold.otf"
S = 512

BADGES = [
    # key, two lines of text, ring/background colours, accent
    ("FirstSplash", ("FIRST", "SPLASH"), (64, 170, 255), (24, 92, 200), "drops"),
    ("FirstDunk", ("FIRST", "DUNK!"), (255, 140, 60), (200, 70, 30), "ball"),
    ("HatTrick", ("HAT", "TRICK"), (180, 110, 255), (100, 50, 190), "hat"),
    ("Screamer", ("SCREAMER", "100 KM/H"), (255, 92, 140), (190, 30, 90), "streak"),
    ("AerialDunk", ("AERIAL", "DUNK"), (90, 220, 255), (20, 130, 190), "wings"),
    ("FirstWin", ("FIRST", "WIN"), (255, 214, 70), (210, 140, 10), "star"),
    ("HotStreak", ("HOT", "STREAK"), (255, 110, 60), (190, 40, 20), "flame"),
]


def duck(d, cx, cy, s):
    yellow, beak, eye = (255, 222, 60), (255, 140, 40), (30, 30, 40)
    d.ellipse([cx - 1.0 * s, cy - 0.35 * s, cx + 0.9 * s, cy + 0.55 * s], fill=yellow)  # body
    d.ellipse([cx - 0.15 * s, cy - 0.95 * s, cx + 0.65 * s, cy - 0.1 * s], fill=yellow)  # head
    d.polygon([(cx + 0.6 * s, cy - 0.55 * s), (cx + 1.0 * s, cy - 0.45 * s), (cx + 0.6 * s, cy - 0.35 * s)], fill=beak)
    d.ellipse([cx + 0.3 * s, cy - 0.7 * s, cx + 0.44 * s, cy - 0.56 * s], fill=eye)
    d.ellipse([cx - 0.65 * s, cy - 0.1 * s, cx + 0.15 * s, cy + 0.3 * s], fill=(245, 200, 40))  # wing


def accent(d, kind, c):
    w = (255, 255, 255)
    if kind == "drops":
        for x, y in ((150, 150), (360, 140), (390, 210)):
            d.ellipse([x - 16, y - 16, x + 16, y + 16], fill=w)
            d.polygon([(x - 15, y - 4), (x + 15, y - 4), (x, y - 40)], fill=w)
    elif kind == "ball":
        d.ellipse([320, 110, 420, 210], fill=w)
        d.pieslice([320, 110, 420, 210], 200, 260, fill=(255, 80, 80))
        d.pieslice([320, 110, 420, 210], 20, 80, fill=(70, 140, 255))
    elif kind == "hat":
        d.rectangle([215, 95, 300, 160], fill=(30, 30, 40))
        d.rectangle([190, 155, 325, 170], fill=(30, 30, 40))
    elif kind == "streak":
        for i in range(3):
            d.line([(110, 140 + i * 30), (230, 140 + i * 30)], fill=w, width=10)
    elif kind == "wings":
        for sx in (-1, 1):
            pts = [(256 + sx * 70, 170), (256 + sx * 190, 110), (256 + sx * 170, 160), (256 + sx * 200, 175), (256 + sx * 90, 200)]
            d.polygon(pts, fill=w)
    elif kind == "star":
        cx, cy, r1, r2 = 256, 130, 55, 24
        pts = []
        for i in range(10):
            a = -math.pi / 2 + i * math.pi / 5
            r = r1 if i % 2 == 0 else r2
            pts.append((cx + r * math.cos(a), cy + r * math.sin(a)))
        d.polygon(pts, fill=w)
    elif kind == "flame":
        d.polygon([(256, 70), (300, 150), (285, 190), (227, 190), (212, 150)], fill=(255, 230, 80))
        d.polygon([(256, 115), (277, 160), (268, 185), (244, 185), (235, 160)], fill=w)


def make(key, lines, ring, bg, kind):
    img = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    d.ellipse([8, 8, S - 8, S - 8], fill=ring)
    d.ellipse([34, 34, S - 34, S - 34], fill=bg)
    # glossy top highlight
    hl = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    ImageDraw.Draw(hl).ellipse([80, 44, S - 80, 250], fill=(255, 255, 255, 45))
    img = Image.alpha_composite(img, hl)
    d = ImageDraw.Draw(img)
    accent(d, kind, ring)
    duck(d, 240, 275, 85)
    for i, text in enumerate(lines):
        size = 64 if len(text) <= 6 else 48
        f = ImageFont.truetype(FONT, size)
        y = 352 + i * 62
        d.text((S // 2, y), text, font=f, fill=(255, 255, 255), anchor="mm", stroke_width=6, stroke_fill=(30, 36, 86))
    img.save(os.path.join(OUT, key + ".png"))


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    for b in BADGES:
        make(*b)
    print("wrote", len(BADGES), "badge icons to", os.path.normpath(OUT))
