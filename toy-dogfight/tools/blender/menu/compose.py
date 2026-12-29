"""Lays the interface over the renders: python3 compose.py a|b. Drawn at double size, then halved. Every size below is in 1920x1080 pixels."""
from common import WORK, FONTS, work
import sys, os, numpy as np, cv2
from PIL import Image, ImageDraw, ImageFont, ImageFilter
from paint import F
OUT = "/mnt/project-files/ToyDogfight/previews/ui/menu3"; Z = 2; W, H = 1920 * Z, 1080 * Z
INK, SOFT, AMB, NIGHT = (240, 236, 226), (168, 172, 174), (242, 142, 34), (12, 15, 19)
MONO = lambda s: F("Michroma.ttf", s * Z); COND = lambda s: F("Oswald.ttf", s * Z, 600); TXT = lambda s: F("Rajdhani-Bold.ttf", s * Z)

class Page:
    def __init__(s, raw, grade):
        a = np.asarray(Image.open(raw).convert("RGB").resize((1920, 1080), Image.LANCZOS)).astype(np.float32) / 255; s.im = Image.fromarray((grade(a).clip(0, 1) * 255).astype(np.uint8)).resize((W, H), Image.LANCZOS).convert("RGBA")
    def layer(s): l = Image.new("RGBA", (W, H), (0, 0, 0, 0)); return l, ImageDraw.Draw(l)
    def put(s, l): s.im = Image.alpha_composite(s.im, l)
    def poly(s, q, c, line=None, lw=2):
        l, d = s.layer(); q = [(x * Z, y * Z) for x, y in q]; d.polygon(q, fill=c)
        if line: d.line(q + q[:2], fill=line, width=int(lw * Z), joint="curve")
        s.put(l)
    def glasspanel(s, x, y, w, h, a=150, cut=0, line=(255, 255, 255, 46), blur=10):
        """Frosted dark panel: a Roblox frame with a gradient (the blur itself is only in this picture)."""
        q = [(x, y), (x + w - cut, y), (x + w, y + cut), (x + w, y + h), (x + cut, y + h), (x, y + h - cut)] if cut else [(x, y), (x + w, y), (x + w, y + h), (x, y + h)]; s.poly(q, (*NIGHT, a), line, 1)
    def line(s, q, c=(255, 255, 255, 90), w=1.0): l, d = s.layer(); d.line([(x * Z, y * Z) for x, y in q], fill=c, width=max(1, int(w * Z)), joint="curve"); s.put(l)
    def text(s, t, x, y, f, c=INK, anchor="ls", track=0, shadow=0, stroke=0):
        l, d = s.layer(); x *= Z; y *= Z; n = sum(d.textlength(ch, font=f) + track * Z for ch in t) - track * Z if track else d.textlength(t, font=f)
        x -= n * {"l": 0, "m": .5, "r": 1}[anchor[0]]; col = c if len(c) == 4 else (*c, 255)
        if anchor[1] == "m": b = d.textbbox((0, 0), t.upper(), font=f, anchor="ls"); y -= (b[1] + b[3]) / 2
        x0 = x
        if track:
            for ch in t: d.text((x, y), ch, font=f, fill=col, anchor="ls", stroke_width=int(stroke * Z)); x += d.textlength(ch, font=f) + track * Z
        else: d.text((x, y), t, font=f, fill=col, anchor="ls")
        if shadow:
            sh = Image.new("RGBA", (W, H), (0, 0, 0, 0)); sh.putalpha(l.getchannel("A").filter(ImageFilter.GaussianBlur(shadow * Z)).point(lambda v: min(255, int(v * 1.1)))); s.put(sh)
        s.put(l); return x0 / Z, n / Z
    def shade(s, fn):
        y, x = np.mgrid[0:270, 0:480]; a = fn(x / 480, y / 270).clip(0, 1); m = Image.fromarray((a * 255).astype(np.uint8)).resize((W, H), Image.BICUBIC); l = Image.new("RGBA", (W, H), (8, 10, 14, 0)); l.putalpha(m); s.put(l)
    def star(s, x, y, r, on):
        q = [(x + (r if i % 2 == 0 else r * .46) * np.sin(i * np.pi / 5), y - (r if i % 2 == 0 else r * .46) * np.cos(i * np.pi / 5)) for i in range(10)]; s.poly(q, (*AMB, 255) if on else (0, 0, 0, 110), None if on else (230, 226, 216, 170), 1.2)
    def coin(s, x, y, r):
        l, d = s.layer(); X, Y, R_ = x * Z, y * Z, r * Z; d.ellipse([X - R_, Y - R_, X + R_, Y + R_], fill=(148, 96, 36, 255)); d.ellipse([X - R_ * .92, Y - R_ * .96, X + R_ * .92, Y + R_ * .86], fill=(232, 176, 88, 255)); d.ellipse([X - R_ * .74, Y - R_ * .74, X + R_ * .74, Y + R_ * .74], fill=(196, 134, 54, 255))
        k = R_ * .60; q = [(0, -1), (.13, -.6), (.17, -.2), (.95, .35), (.95, .52), (.17, .32), (.13, .62), (.42, .85), (.42, .98), (0, .88)]; d.polygon([(X + a * k, Y + b * k) for a, b in q + [(-a, b) for a, b in q[::-1]]], fill=(250, 214, 140, 255)); s.put(l)
    def icon(s, n, x, y, k, c=INK, w=2.4):
        l, d = s.layer(); P = lambda q: [((x + a * k) * Z, (y + b * k) * Z) for a, b in q]; L = lambda q, cl=False: d.line(P(q + (q[:2] if cl else [])), fill=(*c, 255), width=int(w * Z), joint="curve"); A = lambda cx, cy, r, a, b: L([(cx + r * np.cos(np.radians(t)), cy + r * np.sin(np.radians(t))) for t in np.linspace(a, b + (14 if b - a == 360 else 0), 40)])
        if n == "hangar": A(0, .1, .95, 180, 360); L([(-.95, .1), (-.95, .8)]); L([(.95, .1), (.95, .8)]); L([(-1.15, .8), (1.15, .8)]); L([(0, -.42), (.09, 0), (.55, .32), (.55, .42), (.09, .32), (.06, .55), (0, .5), (-.06, .55), (-.09, .32), (-.55, .42), (-.55, .32), (-.09, 0)], True)
        if n == "missile":
            r = lambda q: [((a - b) * .7071, (a + b) * .7071) for a, b in q]; L(r([(0, -1.2), (.2, -.8), (.2, .7), (-.2, .7), (-.2, -.8)]), True); L(r([(.2, .15), (.6, .7), (.6, 1.0), (.2, .7)])); L(r([(-.2, .15), (-.6, .7), (-.6, 1.0), (-.2, .7)])); L(r([(-.2, -.62), (.2, -.62)])); L(r([(0, .9), (0, 1.25)]))
        if n == "friends": A(-.32, -.42, .36, 0, 360); L([(-1.05, .8), (-1.0, .35), (-.7, .12), (.06, .12), (.36, .35), (.41, .8)], True); A(.52, -.34, .30, -130, 110); L([(.45, .14), (.78, .14), (1.02, .34), (1.07, .8), (.62, .8)])
        if n == "battle": A(0, 0, .78, 0, 360); [L([(a * .5, b * .5), (a * 1.12, b * 1.12)]) for a, b in ((1, 0), (-1, 0), (0, 1), (0, -1))]; d.ellipse([(x - .09 * k) * Z, (y - .09 * k) * Z, (x + .09 * k) * Z, (y + .09 * k) * Z], fill=(*AMB, 255))
        if n == "gear": A(0, 0, .34, 0, 360); L([((.98 if i % 4 < 2 else .72) * np.cos(np.radians(i * 11.25 - 5.6)), (.98 if i % 4 < 2 else .72) * np.sin(np.radians(i * 11.25 - 5.6))) for i in range(32)], True)
        if n == "lock": L([(-.6, -.1), (.6, -.1), (.6, .8), (-.6, .8)], True); A(0, -.1, .4, 180, 360)
        s.put(l)
    def poster(s, name, x, y, w, on=True, crop=None, rot=0):
        im = Image.open(work(("poster_" if not crop else "art_") + name + ".png")).convert("RGB"); h = int(w * 1.5)
        if crop and crop[2] > w * 1.5: k = im.height * w / crop[2]; im = im.crop((int((im.width - k) * .45), 0, int((im.width - k) * .45 + k), im.height)); h = crop[2]
        elif crop: h = crop[2]; top = crop[0]; hh = im.width * h / w; im = im.crop((0, int(top * im.height), im.width, int(top * im.height + hh)))
        im = im.resize((int(w * Z), int(h * Z)), Image.LANCZOS)
        if not on: a = np.asarray(im).astype(float); g = a.mean(2, keepdims=True); im = Image.fromarray(((g + (a - g) * .55) * .62).astype(np.uint8))
        sh = Image.new("L", (W, H), 0); ImageDraw.Draw(sh).rectangle([(x + 6) * Z, (y + 12) * Z, (x + w + 6) * Z, (y + h + 14) * Z], fill=190); l = Image.new("RGBA", (W, H), (0, 0, 0, 0)); l.putalpha(sh.filter(ImageFilter.GaussianBlur(18 * Z))); s.put(l); s.im.paste(im, (int(x * Z), int(y * Z)))
        l, d = s.layer(); d.rectangle([x * Z, y * Z, (x + w) * Z - 1, (y + h) * Z - 1], outline=(255, 255, 255, 60 if on else 36), width=2)
        if on: d.rectangle([(x - 7) * Z, (y - 7) * Z, (x + w + 7) * Z, (y + h + 7) * Z], outline=(*AMB, 255), width=int(2.5 * Z))
        s.put(l); return h
    def thumb(s, name, words, x, y, w, stars, h=None):
        h = h or int(w * 1.5); s.poster(name, x, y, w, False, (.10, 0, h)); k = h * 11 // 20; s.shadebox(x, y + h - k, w, k)
        for i, t in enumerate(words): s.text(t, x + w / 2, y + h - 16 - (len(words) - 1 - i) * 46, COND(42), INK, "ms", 0, 5)
        for i in range(3): s.star(x + w / 2 + (i - 1) * 36, y + 30, 14, i < stars)
    def play(s, x, y, w, h, size, cut=26):
        g = Image.new("L", (W, H), 0); ImageDraw.Draw(g).rectangle([x * Z, y * Z, (x + w) * Z, (y + h) * Z], fill=110); l = Image.new("RGBA", (W, H), (*AMB, 0)); l.putalpha(g.filter(ImageFilter.GaussianBlur(34 * Z)).point(lambda v: int(v * .55))); s.put(l)
        q = [(x + cut, y), (x + w, y), (x + w, y + h - cut), (x + w - cut, y + h), (x, y + h), (x, y + cut)]; m = Image.new("L", (W, H), 0); ImageDraw.Draw(m).polygon([(a * Z, b * Z) for a, b in q], fill=255); yy = np.linspace(0, 1, int(h * Z))[:, None, None]; c = np.array((250, 162, 52)) * (1 - yy) + np.array((222, 108, 18)) * yy; c = np.broadcast_to(c, (int(h * Z), int(w * Z), 3)).copy(); c *= 1 + .05 * (np.asarray(Image.effect_noise((int(w * Z) // 40, int(h * Z)), 60).resize((int(w * Z), int(h * Z)))).astype(float) / 128 - 1)[..., None]
        f = Image.new("RGB", (W, H)); f.paste(Image.fromarray(c.clip(0, 255).astype(np.uint8)), (int(x * Z), int(y * Z))); l = f.convert("RGBA"); l.putalpha(m); s.put(l); s.line([(x + cut, y + 1.5), (x + w, y + 1.5)], (255, 226, 170, 230), 2.5); s.line([(x, y + h - 2), (x + w - cut, y + h - 2)], (120, 48, 4, 200), 4)
        f = MONO(size); d = ImageDraw.Draw(s.im); tw = d.textlength("PLAY", font=f) / Z + 3 * size * .12; tri = size * .62; x0 = x + (w - tw - tri - size * .5) / 2; cy = y + h / 2; s.poly([(x0, cy - tri * .62), (x0 + tri, cy), (x0, cy + tri * .62)], (28, 16, 8, 255)); s.text("PLAY", x0 + tri + size * .5, cy, f, (28, 16, 8), "lm", size * .12, stroke=2.4)
    def levels(s, x, y, w, h, sel=1):
        s.glasspanel(x, y, w, h, 165); k = w / 3
        for i, t in enumerate(("EASY", "HARD", "LEGEND")):
            on = i == sel
            if on: s.poly([(x + i * k, y), (x + i * k + k, y), (x + i * k + k, y + h), (x + i * k, y + h)], (*INK, 236)); s.poly([(x + i * k, y + h - 5), (x + i * k + k, y + h - 5), (x + i * k + k, y + h), (x + i * k, y + h)], (*AMB, 255))
            if i == 2: s.icon("lock", x + i * k + 26, y + h / 2 - 4, 13, SOFT, 2.6)
            s.text(t, x + i * k + k / 2 + (16 if i == 2 else 0), y + h / 2, TXT(36), NIGHT if on else (SOFT if i == 2 else INK), "mm", 1.5)
    def money(s, x1, y):
        s.glasspanel(x1 - 480, y, 480, 68, 150, 14); s.star(x1 - 436, y + 35, 18, True); s.text("4", x1 - 404, y + 35, TXT(44), INK, "lm"); s.line([(x1 - 338, y + 16), (x1 - 338, y + 52)]); s.coin(x1 - 296, y + 34, 21); s.text("1,286", x1 - 264, y + 35, TXT(44), INK, "lm"); s.line([(x1 - 84, y + 16), (x1 - 84, y + 52)]); s.icon("gear", x1 - 42, y + 34, 20, SOFT, 2.8)
    def entries(s, x, y, w, h, gap=0):
        for i, (n, t) in enumerate((("hangar", "HANGAR"), ("missile", "MISSILES"), ("friends", "FRIENDS"), ("battle", "BATTLE"))):
            a = x + i * (w + gap); s.glasspanel(a, y, w, h, 150); s.icon(n, a + w / 2, y + h * .38, h * .21, INK, 3.2); s.text(t, a + w / 2, y + h * .82, TXT(35), INK, "mm", .5)
            if n == "hangar": s.poly([(a + w - 22, y), (a + w, y), (a + w, y + 22)], (*AMB, 255))
    def tag(s, at, elbow, name, price, have):
        x, y = elbow; s.glasspanel(x - 20, y - 98, 374, 168, 170, 14); l, d = s.layer(); d.ellipse([(at[0] - 5) * Z, (at[1] - 5) * Z, (at[0] + 5) * Z, (at[1] + 5) * Z], fill=(*AMB, 255)); d.ellipse([(at[0] - 11) * Z, (at[1] - 11) * Z, (at[0] + 11) * Z, (at[1] + 11) * Z], outline=(*AMB, 200), width=2 * Z); s.put(l); x, y = elbow; r = x + 330
        s.line([at, (at[0], y + 70)], (*INK, 220), 1.6); s.line([(x, y), (r, y)], (*INK, 220), 1.6); s.text("NEXT", x, y - 58, TXT(34), AMB, "ls", 2, 5); s.text(name, x, y - 16, MONO(32), INK, "ls", .5, 6); s.coin(x + 18, y + 34, 17); s.text(price, x + 46, y + 35, TXT(40), INK, "lm", 0, 5); s.poly([(x + 150, y + 28), (r, y + 28), (r, y + 33), (x + 150, y + 33)], (255, 255, 255, 70)); s.poly([(x + 150, y + 28), (x + 150 + (r - x - 130) * have, y + 28), (x + 150 + (r - x - 130) * have, y + 33), (x + 150, y + 33)], (*AMB, 255))
    def save(s, n): 
        s.im.convert("RGB").resize((693, 390), Image.LANCZOS).save(work("phone_" + n)); s.im.convert("RGB").resize((1920, 1080), Image.LANCZOS).save(os.path.join(OUT, n)); print(n)

def film(tint, con=1.1, bloom=.25, vig=.35, th=.72):
    def f(a):
        b = cv2.GaussianBlur(np.maximum(a - th, 0) / (1 - th), (0, 0), 22) + .6 * cv2.GaussianBlur(np.maximum(a - th, 0) / (1 - th), (0, 0), 70); a = 1 - (1 - a) * (1 - (b * bloom).clip(0, 1)); l = a.mean(2, keepdims=True); a = a + (np.array(tint[0]) * (1 - l) ** 2 + np.array(tint[1]) * l ** 2); a = .42 + (a - .42) * con
        y, x = np.mgrid[-1:1:1080j, -1:1:1920j]; a = a * (1 - vig * np.clip(x * x * .55 + y * y * .6 - .15, 0, 1))[..., None]; a = a + .10 * (a - cv2.GaussianBlur(a.astype(np.float32), (0, 0), 1.4)) * 4; return a + np.random.default_rng(1).normal(0, .007, (1080, 1920, 1))
    return f

def option_a():
    p = Page(work("raw_a.png"), film(((-.004, .0, .014), (.02, .004, -.02)), 1.12))
    p.shade(lambda x, y: .62 * np.clip((x - .60) / .22, 0, 1) ** 1.4 + .55 * np.clip((y - .74) / .26, 0, 1) * (1 - np.clip((x - .3) / .4, 0, 1)))
    p.money(1848, 40); X, Y, L, R_ = 1448, 132, 1244, 1848; p.poster("duck", X, Y, 400); p.thumb("storm", ("TOY", "RAID"), L, Y - 7, 180, 3, 301); p.thumb("bones", ("BIG", "BONES"), L, Y + 306, 180, 0, 301)
    for i in range(3): p.star(X + 34 + i * 44, Y + 38, 18, i < 1)
    p.levels(L, 760, R_ - L, 70, 1); p.play(L, 850, R_ - L, 166, 74)
    p.text("TALON-7", 74, 832, MONO(44), INK, "ls", 1, 8); p.line([(74, 852), (404, 852)], (*AMB, 255), 3); p.entries(72, 876, 176, 140, 10)
    p.tag(*TAG_A, "NIGHT MANTA", "2,400", .54); p.save("option_A.png")

def option_b():
    p = Page(work("raw_b.png"), film(((-.006, .0, .016), (.02, .002, -.016)), 1.12))
    p.shade(lambda x, y: .78 * np.clip((.34 - x) / .34, 0, 1) ** .9 + .55 * np.clip((x - .74) / .2, 0, 1) + .45 * np.clip((y - .84) / .16, 0, 1))
    p.text("OPERATION", 78, 318, MONO(34), AMB, "ls", 6, 6); p.text("RUBBER", 72, 478, F("Oswald.ttf", 158 * Z, 700), INK, "ls", 0, 14); p.text("DUCK", 72, 638, F("Oswald.ttf", 158 * Z, 700), INK, "ls", 0, 14)
    for i in range(3): p.star(96 + i * 50, 690, 20, i < 1)
    p.levels(76, 726, 540, 70, 1); p.play(76, 816, 540, 166, 70); p.money(1848, 40)
    y = 138
    for n, t, st in (("duck", ("RUBBER DUCK",), 1), ("storm", ("TOY RAID",), 3), ("bones", ("BIG BONES",), 0)):
        on = n == "duck"; p.poster(n, 1498, y, 350, on, (dict(duck=.20, storm=.17, bones=.33)[n], 0, 216)); p.shadebox(1498, y + 120, 350, 96); p.text(t[0], 1516, y + 200, COND(42), INK if on else (206, 206, 200), "ls", 0, 4)
        for i in range(3): p.star(1716 + 26 + i * 36, y + 30, 14, i < st)
        y += 236
    p.entries(1112, 876, 176.5, 140, 10); p.text("TALON-7", 660, 992, MONO(40), INK, "ls", 1, 8); p.line([(660, 1012), (960, 1012)], (*AMB, 255), 3); p.tag(*TAG_B, "NIGHT MANTA", "2,400", .54); p.save("option_B.png")
def shadebox(s, x, y, w, h):
    g = np.zeros((H, W), np.uint8); g[int(y * Z):int((y + h) * Z), int(x * Z):int((x + w) * Z)] = (np.linspace(0, 1, int(h * Z)) ** .8 * 215).astype(np.uint8)[:, None]; l = Image.new("RGBA", (W, H), (6, 8, 12, 0)); l.putalpha(Image.fromarray(g)); s.put(l)
Page.shadebox = shadebox
TAG_A = ((1040, 380), (850, 190)); TAG_B = ((1405, 622), (1116, 240))
if __name__ == "__main__": dict(a=option_a, b=option_b)[sys.argv[1]]()
