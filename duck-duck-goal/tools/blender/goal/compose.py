"""Build the labelled still sheet and the mp4 loops from rendered frames.

usage: python3 compose.py <stills dir> <anim frames dir> <output dir>
"""
import os
import subprocess
import sys

from PIL import Image, ImageDraw, ImageFont

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import common as C  # noqa: E402

FONT = "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf"
LABELS = {
    "A": "A  Trailer match",
    "B": "B  Heavy whirlpool",
    "C": "C  Jet vortex",
}


def label(img, text, sub=None):
    d = ImageDraw.Draw(img, "RGBA")
    f = ImageFont.truetype(FONT, max(14, img.height // 15))
    w = d.textlength(text, font=f)
    pad = img.height // 45
    d.rounded_rectangle((pad, pad, pad * 3 + w, pad * 3 + f.size), radius=pad, fill=(10, 20, 40, 190))
    d.text((pad * 2, pad * 1.6), text, font=f, fill=(255, 255, 255, 255))
    if sub:
        f2 = ImageFont.truetype(FONT, max(11, img.height // 24))
        w2 = d.textlength(sub, font=f2)
        y = img.height - pad * 3 - f2.size
        d.rounded_rectangle((pad, y, pad * 3 + w2, y + pad * 2 + f2.size), radius=pad, fill=(10, 20, 40, 170))
        d.text((pad * 2, y + pad * 0.7), sub, font=f2, fill=(255, 255, 255, 255))
    return img


def sheet(stills, out):
    cells = [
        [("A_orange_007.png", LABELS["A"], "3 layers: glaze + foam rings + throat"), ("B_orange_007.png", LABELS["B"], "4 layers: swell body + foam arms + lip foam + throat"), ("C_orange_007.png", LABELS["C"], "3 layers: 2 jet sheets + throat, core light")],
        [("A_blue_007.png", "A  blue team", None), ("B_blue_007.png", "B  blue team", None), ("C_blue_007.png", "C  blue team", None)],
        [("D_orange_idle.png", "D  Big Gulp (idle)", "duck head, open bill = goal mouth"), ("D_orange_gulp.png", "D  Big Gulp (GULP!)", "bill snaps shut, eyes bulge, cheeks puff"), ("D_blue_idle.png", "D  blue team", None)],
        [("E_orange.png", "E  Splash Slide", "pool-ring mouth, ball rides the flume to a cannon"), ("E_blue.png", "E  blue team", None), None],
    ]
    w, h, gap = 640, 360, 8
    img = Image.new("RGB", (3 * w + 4 * gap, len(cells) * h + (len(cells) + 1) * gap), (18, 24, 38))
    for r, row in enumerate(cells):
        for c, cell in enumerate(row):
            x, y = gap + c * (w + gap), gap + r * (h + gap)
            if cell is None:
                d = ImageDraw.Draw(img)
                f = ImageFont.truetype(FONT, 20)
                lines = ["Duckball goal options", "", "A-C: whirlpool inside the funnel", "(see goal_A/B/C.mp4 for motion)", "D-E: new goal concepts (stills)", "", "Offline Blender preview built only", "from parts Roblox can do:", "spinning alpha-textured meshes", "+ a few particles. Not in game yet."]
                for i, line in enumerate(lines):
                    d.text((x + 30, y + 40 + i * 28), line, font=f, fill=(225, 232, 245))
                continue
            name, text, sub = cell
            p = os.path.join(stills, name)
            if not os.path.exists(p):
                continue
            im = Image.open(p).convert("RGB").resize((w, h), Image.LANCZOS)
            img.paste(label(im, text, sub), (x, y))
    img.save(os.path.join(out, "goal_options.png"))


def videos(anim, out, tmp="/tmp/goalfx/labelled"):
    os.makedirs(tmp, exist_ok=True)
    for opt in "ABC":
        for f in range(C.FRAMES):
            src = os.path.join(anim, f"{opt}_orange_{f:03d}.png")
            im = Image.open(src).convert("RGB").resize((640, 360), Image.LANCZOS)
            label(im, LABELS[opt]).save(os.path.join(tmp, f"{opt}_{f:03d}.png"))
        subprocess.run(
            ["ffmpeg", "-loglevel", "error", "-y", "-stream_loop", "2", "-framerate", str(C.FPS), "-i", os.path.join(tmp, f"{opt}_%03d.png"),
             "-c:v", "libx264", "-pix_fmt", "yuv420p", "-crf", "18", "-movflags", "+faststart", os.path.join(out, f"goal_{opt}.mp4")],
            check=True,
        )
    ins = []
    for opt in "ABC":
        ins += ["-stream_loop", "2", "-framerate", str(C.FPS), "-i", os.path.join(tmp, f"{opt}_%03d.png")]
    subprocess.run(
        ["ffmpeg", "-loglevel", "error", "-y", *ins, "-filter_complex", "[0][1][2]hstack=3", "-c:v", "libx264", "-pix_fmt", "yuv420p", "-crf", "19",
         "-movflags", "+faststart", os.path.join(out, "goal_options.mp4")],
        check=True,
    )


if __name__ == "__main__":
    stills, anim, out = sys.argv[1:4]
    os.makedirs(out, exist_ok=True)
    sheet(stills, out)
    if os.path.isdir(anim):
        videos(anim, out)
