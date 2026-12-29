"""Draws panel lines, rivets, camouflage and stencils for the two aircraft as top and side projections."""
import os, math, sys, random
import numpy as np
from PIL import Image, ImageDraw, ImageFont, ImageFilter
from common import WORK, FONTS, work
P = 400                               # pixels per unit
S0, S1, YM = -.2, 10.8, 3.6; Z0, Z1 = -1.4, 2.8
def F(n, px): return ImageFont.truetype(os.path.join(FONTS, n), int(px))
GREY, DARK, PALE, ORANGE = (98, 106, 114), (40, 45, 52), (142, 147, 148), (226, 92, 20)

class Sheet:
    def __init__(s, w, h, top):
        s.w, s.h, s.top = int(w * P), int(h * P), top
        s.line = Image.new("L", (s.w, s.h), 128); s.dl = ImageDraw.Draw(s.line)
        s.col = Image.new("RGB", (s.w, s.h), GREY); s.dc = ImageDraw.Draw(s.col)
    def p(s, a, b): return ((a - S0) * P, ((YM - b) if s.top else (Z1 - b)) * P)
    def pts(s, q): return [s.p(*x) for x in q]
    def seam(s, q, w=5, riv=True, v=20, close=False):
        q = list(q) + ([q[0]] if close else []); pp = s.pts(q); s.dl.line(pp, fill=v, width=w, joint="curve")
        if riv:
            for (ax, ay), (bx, by) in zip(pp, pp[1:]):
                L = math.hypot(bx - ax, by - ay)
                if L < 60: continue
                nx, ny = -(by - ay) / L, (bx - ax) / L
                for i in range(1, int(L / 26)):
                    t = i * 26 / L
                    for k in (-11, 11):
                        x, y = ax + (bx - ax) * t + nx * k, ay + (by - ay) * t + ny * k
                        s.dl.ellipse([x - 2.4, y - 2.4, x + 2.4, y + 2.4], fill=96)
    def hatch(s, a, b, w, h, latch=True, r=.05, tone=0):
        x0, y0 = s.p(a, b); x1, y1 = x0 + w * P, y0 + h * P
        s.dl.rounded_rectangle([x0, y0, x1, y1], r * P, outline=26, width=4, fill=128 + tone)
        if latch:
            for x in (x0 + 16, x1 - 16):
                for y in (y0 + 14, y1 - 14): s.dl.ellipse([x - 4, y - 4, x + 4, y + 4], fill=70)
    def poly(s, q, c): s.dc.polygon(s.pts(q), fill=c)
    def text(s, t, at, size, c, font="SairaStencil.ttf", rot=0, flip=False):
        f = F(font, size * P); b = f.getbbox(t); im = Image.new("L", (b[2] + 8, b[3] + 8)); ImageDraw.Draw(im).text((4, 4), t, font=f, fill=255)
        im = im.crop(im.getbbox())
        if flip: im = im.transpose(Image.FLIP_LEFT_RIGHT)
        im = im.rotate(rot, expand=True, resample=Image.BICUBIC); x, y = s.p(*at)
        s.col.paste(Image.new("RGB", im.size, c), (int(x - im.width / 2), int(y - im.height / 2)), im)
    def save(s, n):
        s.line.filter(ImageFilter.GaussianBlur(.8)).save(work(n + "_line.png")); s.col.save(work(n + "_col.png"))

def both(q): return [q, [(a, -b) for a, b in q]]

def jet(game=False):
    """game=True: the version that is baked for Roblox. Mid grey becomes see-through there (the part's own colour shows),
    darker and lighter fields only shade it, and the coloured bands are separate meshes."""
    global GREY, DARK, PALE, ORANGE; keep = GREY, DARK, PALE, ORANGE; n = "jetgame" if game else "jet"
    if game: GREY, DARK, PALE, ORANGE = (140, 140, 140), (92, 92, 94), (163, 163, 162), (140, 140, 140)
    t = Sheet(S1 - S0, 2 * YM, True); random.seed(4)
    # splinter camouflage, not mirrored on purpose
    for q in ([(3.2, 4), (5.0, .9), (5.7, .75), (6.4, 1.9), (7.9, 4)], [(4.6, -.2), (6.1, -.9), (6.0, -2.4), (6.9, -4), (4.2, -4), (4.4, -1.5)],
              [(1.7, .6), (2.6, -.6), (4.0, -.6), (3.6, .1), (4.2, .7), (2.6, .7)], [(7.3, .6), (8.5, .3), (8.8, -1), (9.4, -1.5), (8.7, -3), (11, -4), (11, .9)],
              [(8.6, 1.1), (9.6, 1.6), (9.3, 3), (11, 3), (11, 1.2)]): t.poly(q, DARK)
    for q in ([(5.3, 1.2), (6.0, 1.75), (6.4, 3.6), (6.9, 3.6), (6.8, 1.5), (6.2, 1.0)], [(6.5, -.9), (7.4, -1.4), (7.3, -3.6), (6.95, -3.6), (6.5, -2.0)], [(5.2, .55), (7.2, .2), (6.0, -.4)]): t.poly(q, PALE)
    t.poly([(-1, 2), (.62, 2), (.62, -2), (-1, -2)], (52, 56, 60))                                 # radome
    t.poly([(.70, 2), (.80, 2), (.80, -2), (.70, -2)], ORANGE)
    t.poly([(1.0, .17), (2.0, .3), (2.0, -.3), (1.0, -.17)], (28, 30, 33))                       # anti-glare
    for s in (1, -1): t.poly([(3.0, 2.95 * s), (12, 2.95 * s), (12, 3.12 * s), (3.0, 3.12 * s)], ORANGE)
    for x in (.62, 1.55, 2.02, 4.25, 4.9, 5.7, 6.5, 7.3, 8.1, 8.75):
        t.seam([(x, 1.25), (x, -1.25)])
    for q in both([(1.55, .22), (4.2, .34), (8.0, .28), (9.0, .16)]) + both([(3.1, .5), (4.6, .98), (7.3, 1.08), (8.8, 1.0)]): t.seam(q)
    # wing: ribs, spars, flap, aileron, leading edge
    LE = lambda y: 4.12 + (y - 1.05) * .92; TE = lambda y: 7.35 + (y - 1.05) * .06
    for s in (1, -1):
        m = lambda q: [(a, b * s) for a, b in q]
        for y in (1.1, 1.62, 2.12, 2.6, 2.95): t.seam(m([(LE(y), y), (TE(y), y)]), 4)
        for f in (.13, .38, .60): t.seam(m([(LE(y) + (TE(y) - LE(y)) * f, y) for y in (1.05, 1.6, 2.2, 2.8, 3.3)]), 4)
        t.seam(m([(6.62, 1.12), (6.62, 2.1), (7.4, 2.1)]), 10, False, 0); t.seam(m([(6.72, 2.14), (6.78, 3.0), (7.5, 3.0)]), 10, False, 0)
        t.hatch(5.35, 1.5 * s + (.0 if s > 0 else .22), .42, .22); t.hatch(5.0, .92 * s + .1, .3, .2); t.hatch(6.0, 2.45 * s + .1, .3, .16)
        t.seam(m([(8.5, 1.35), (9.9, 1.35)]), 4); t.seam(m([(9.0, 1.9), (10.1, 1.9)]), 4); t.seam(m([(8.9, 1.3), (9.75, 2.5)]), 4)
        for x in (7.55, 7.9, 8.25): t.hatch(x, .62 * s + .16, .22, .3, tone=-8)
    t.hatch(4.45, .16, .5, .32); t.hatch(5.15, .13, .36, .26, tone=6); t.hatch(6.0, .15, .4, .3); t.hatch(.95, .1, .4, .2)
    t.text("07", (5.75, 2.36), .52, (228, 226, 216), rot=270); t.text("NO STEP", (6.45, -1.62), .09, (222, 220, 210), "Rajdhani-Bold.ttf", 90); t.text("NO STEP", (6.45, 1.62), .09, (30, 32, 34), "Rajdhani-Bold.ttf", 90)
    t.save(n + "_top")
    for side in ("L", "R"):
        t = Sheet(S1 - S0, Z1 - Z0, False); fl = side == "R"
        t.poly([(-1, 3), (12, 3), (12, -2), (-1, -2)], GREY)
        t.poly([(1.4, -.3), (2.8, .1), (3.6, .9), (4.8, .9), (4.1, .1), (4.9, -.6), (3.0, -.8), (1.6, -.6)], DARK)
        t.poly([(5.8, .8), (6.6, -.1), (7.6, -.8), (9.6, -.8), (9.6, .1), (8.0, .3), (7.4, .8)], DARK)
        t.poly([(7.2, .3), (7.9, .35), (9.2, 1.5), (8.7, 1.8), (7.9, 1.0)], DARK); t.poly([(8.6, .3), (9.6, .3), (9.8, 1.25), (9.2, 1.05)], PALE)
        t.poly([(8.0, 1.78), (11, 1.78), (11, 1.98), (8.0, 1.98)], ORANGE); t.poly([(8.0, 2.02), (11, 2.02), (11, 2.8), (8.0, 2.8)], DARK)
        t.poly([(-1, 2), (.62, 2), (.62, -2), (-1, -2)], (52, 56, 60)); t.poly([(.70, 2), (.80, 2), (.80, -2), (.70, -2)], ORANGE)
        for x in (.62, 1.2, 1.55, 2.02, 2.6, 3.35, 4.25, 4.9, 5.7, 6.5, 7.3, 8.1, 8.75): t.seam([(x, .9), (x, -1)])
        for q in ([(.62, -.02), (3.2, .05)], [(1.2, -.28), (3.2, -.3)], [(3.3, -.33), (8.8, -.25)], [(3.3, .12), (8.6, .16)]): t.seam(q)
        # fin
        for z in (.75, 1.15, 1.7): t.seam([(7.2, z), (10, z)], 4)
        t.seam([(8.55, .5), (9.35, 2.4)], 4); t.seam([(9.02, .75), (9.36, 1.68), (10, 1.68)], 9, False, 0); t.seam([(9.02, .75), (10, .75)], 9, False, 0)
        for a, b, w, h in ((1.3, -.06, .2, .16), (2.1, -.34, .34, .12), (2.72, -.05, .4, .22), (3.55, .02, .5, .24), (4.4, -.02, .32, .26), (5.05, .05, .5, .3), (6.0, .02, .3, .2), (6.75, -.02, .4, .26), (7.5, .05, .4, .22), (2.12, .2, .22, .12)): t.hatch(a, b, w, h, tone=random.choice([-6, 0, 6]))
        t.text("07", (1.20, -.05), .25, (228, 226, 216), flip=fl); t.text("TALON", (5.3, -.12), .17, (228, 226, 216), flip=fl); t.text("07", (8.72, 1.40), .42, (228, 226, 216), flip=fl)
        t.text("DANGER  JET INTAKE", (3.85, -.30), .055, (225, 222, 212), "Rajdhani-Bold.ttf", flip=fl); t.text("RESCUE", (2.35, .13), .06, (225, 222, 212), "Rajdhani-Bold.ttf", flip=fl); t.text("COIN SLOT", (6.2, -.27), .05, (225, 222, 212), "Rajdhani-Bold.ttf", flip=fl)
        t.poly([(3.42, .6), (3.52, .6), (3.52, -.9), (3.42, -.9)], ORANGE)
        t.save(n + "_side" + side)

    GREY, DARK, PALE, ORANGE = keep

def manta(game=False):
    t = Sheet(S1 - S0, 2 * 6.2, True); base, lite = ((140, 140, 140), (163, 163, 162)) if game else ((40, 42, 47), (72, 76, 82))
    global YM; old = YM; YM = 6.2
    t.poly([(-1, 7), (12, 7), (12, -7), (-1, -7)], base)
    for s in (1, -1):
        m = lambda q: [(a, b * s) for a, b in q]
        for q in ([(.5, .3), (4.5, 6.2)], [(1.2, .2), (1.2, 1.0), (2.2, 2.0), (4.2, 2.0)], [(2.2, 2.0), (5.2, 5.6)], [(3.0, 1.0), (3.9, 2.0), (3.6, 3.4), (4.8, 4.4)], [(3.9, .5), (4.4, 1.5), (4.1, 2.6)], [(1.6, .55), (3.4, .55), (3.8, .9), (4.4, .6)]): t.seam(m(q), 4)
        for y in (1.0, 2.0, 2.9, 3.8, 4.6, 5.4): t.seam(m([(y * .62 + .5, y), (5.6, y)]), 4)
        if not game: t.poly(m([(1.0 + .8, 1.7), (2.05, 1.9), (2.4, 1.9), (2.15, 1.7)]), lite)
        t.hatch(2.9, 1.5 * s + .12, .5, .24); t.hatch(3.3, 2.6 * s + .1, .4, .2)
        t.text("MANTA 02" if s > 0 else "NO STEP", (3.6, (2.45 if game else 1.75) * s), .13, (214, 212, 204) if game else (120, 124, 130), "SairaStencil.ttf", 90)
    t.seam([(.2, 0), (5, 0)], 4); t.save("mantagame_top" if game else "manta_top"); YM = old

if __name__ == "__main__": jet(); manta(); jet(True); manta(True)
