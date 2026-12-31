"""Icon sheet (white lines on transparent, 4 x 2 fields of 256) and the poster paintings, ready to upload."""
import compose as C, os, glob
from PIL import Image
OUT = os.environ.get("OUT", "/mnt/project-files/ToyDogfight/upload"); WHITE = (255, 255, 255); C.W, C.H = 1024 * C.Z, 512 * C.Z; C.AMB = WHITE
p = object.__new__(C.Page); p.im = Image.new("RGBA", (C.W, C.H), (0, 0, 0, 0)); at = lambda i: (128 + i % 4 * 256, 128 + i // 4 * 256)
for i, (n, k, dx, dy) in enumerate((("hangar", 90, 0, 6), ("missile", 84, 6, -2), ("friends", 92, 0, -14), ("battle", 90, 0, 0), ("coin", 100, 0, 0), ("star", 106, 0, 6), ("gear", 100, 0, 0), ("lock", 100, 0, -14))):
    x, y = at(i); x += dx; y += dy
    if n == "coin": p.coin(x, y, k)
    elif n == "star": C.INK = WHITE; p.poly([(x + k * (1 if j % 2 == 0 else .46) * __import__("math").sin(j * .62832), y - k * (1 if j % 2 == 0 else .46) * __import__("math").cos(j * .62832)) for j in range(10)], (*WHITE, 255))
    else: p.icon(n, x, y, k, WHITE, 13)
os.makedirs(OUT + "/pictures", exist_ok=True); im = p.im.resize((1024, 512), Image.LANCZOS); a = im.getchannel("A"); c = Image.new("RGB", im.size, WHITE); cell = Image.new("RGB", (256, 256), (150, 98, 38)); m = im.crop((0, 256, 256, 512)); cell.paste(m.convert("RGB"), (0, 0), m.getchannel("A").point(lambda v: 255 if v > 250 else 0)); c.paste(cell, (0, 256)); im = c; im.putalpha(a)   # no dark rim: clear pixels keep the colour of their neighbour
im.save(OUT + "/pictures/icons_sheet.png", optimize=True); d = Image.new("RGBA", im.size, (18, 22, 28, 255)); d.alpha_composite(im); d.save(C.work("icons_look.png"))
for a, b in ((("storm", "toystorm"),) if not os.environ.get("NOSTORM") else ()) + (("duck", "rubberduck"), ("bones", "bigbones"), ("battle", "battle")): Image.open(C.work(f"art_{a}.png")).convert("RGB").save(f"{OUT}/pictures/poster_{b}.png", optimize=True)
