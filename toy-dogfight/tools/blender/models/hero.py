"""Hero meshes for the six planes, the engine and the coach: python3 tools/blender/models/hero.py
Writes assets/meshes/<set>.obj (one object per kit piece and colour slot, named <set>_<piece>_<slot>)
and refreshes the generated table in src/shared/Config/Models.luau, keeping any ids already filled in.
Shapes follow PlaneModel.luau and TrainModel.luau so decals, glass and propellers still fit."""
import json, math, os, re, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from geo import Bag, add, mul, unit, sub, cross

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "../../.."))
S = (-1, 1)

def rotx(d):
    c, s = math.cos(math.radians(d)), math.sin(math.radians(d)); return lambda p: (p[0], p[1] * c - p[2] * s, p[1] * s + p[2] * c)
def roty(d):
    c, s = math.cos(math.radians(d)), math.sin(math.radians(d)); return lambda p: (p[0] * c + p[2] * s, p[1], -p[0] * s + p[2] * c)

def wing(b, side, root, span, rz, tz, thick, rise, tip_at, camber, gun=None, plain=False):
    b.piece = "wingL" if side < 0 else "wingR"
    r = math.radians(rise); out = (side * math.cos(r), math.sin(r), 0); up = (-side * math.sin(r), math.cos(r), 0)
    o = (root[0] * side, root[1], 0); cut = span * tip_at
    us = [0, cut * 0.35, cut * 0.7, cut, cut + 0.115, cut + 0.285, cut + 0.435, cut + 0.605]
    slots = ["Paint", "Paint", "Paint", "Team", "Stripe", "StripeMid", "Stripe"]
    st = []
    def edge(u):
        f = u / span; return rz[0] + (tz[0] - rz[0]) * f - thick * 0.45, rz[1] + (tz[1] - rz[1]) * f
    for u in us:
        l, t = edge(u); k = math.sqrt(max(0, 1 - ((u - cut * 0.42) / (cut * 0.8)) ** 2)) if u <= cut else 0
        st.append((add(add(o, mul(out, u)), (0, 0, l)), add((0, 0, t - l), mul(up, -thick * 0.36)), up, thick * 1.02, camber * 0.75 * k))
    l, t = edge(span); chord = t - l; mid = (l + t) / 2; reach = span + chord * 0.45 - us[-1]
    for i in range(1, 6):
        a = i / 5 * math.pi / 2; u = us[-1] + reach * math.sin(a); c = chord * max(math.cos(a) ** 0.8, 0.02)
        l0, t0 = edge(min(u, span)); m = (l0 + t0) / 2
        st.append((add(add(o, mul(out, u)), add((0, 0, m - c / 2), mul(up, thick * 0.18 * (c / chord - 1)))), add((0, 0, c), mul(up, -thick * 0.36 * c / chord)), up, thick * max(c / chord, 0.12), 0))
        slots.append("Team")
    b.surface(st, lambda i: slots[i])
    if not plain:  # flap line: a dark groove read as a thin raised strip along the trailing edge
        def p(u, f, lift):
            l, t = edge(u); return add(add(o, mul(out, u)), add((0, 0, l + (t - l) * f), mul(up, lift)))
        b.tube("Trim", p(cut * 0.45, 0.76, -thick * 0.12), p(cut * 0.97, 0.76, -thick * 0.12), 0.035, 6)
    if gun:
        l, _ = edge(gun); g = add(o, mul(out, gun))
        b.lathe("Brass", add(g, (0, -0.02, l + 0.5)), (0, 0, -1), [(0, .1), (0.62, .1), (0.66, .13), (0.88, .13), (0.9, .11), (0.9, .06), (0.8, .06)], 12, (False, True))

def fin(b, root, up, chord_dir, stations, thick, slot_stripes, chordwise_z=True):
    """stations: (height, leading z, chord). Stripe zone given as (h0, h1)."""
    w = cross(up, chord_dir); st = []; hs = []
    for h, z, c in stations:
        st.append((add(add(root, mul(up, h)), mul(chord_dir, z)), mul(chord_dir, c), w, thick * min(1, 0.25 + c), 0)); hs.append(h)
    h0, h1 = slot_stripes
    def slot(i):
        m = (hs[i] + hs[i + 1]) / 2; d = (h1 - h0) / 3
        if h0 < m < h1: return "StripeMid" if h0 + d < m < h1 - d else "Stripe"
        return "Team"
    b.surface(st, slot, section=10)

def fin_oval(b, center, up, height, chord, thick, stripe, lean=0.0, start=-1.0):
    """An oval fin; stripe = centre of the stripe zone along -1..1."""
    d = 0.14; fs = sorted(set([start] + [round(-math.cos(math.pi * i / 10), 3) for i in range(11) if -math.cos(math.pi * i / 10) > start + .05] + [stripe - 1.5 * d, stripe - .5 * d, stripe + .5 * d, stripe + 1.5 * d]))
    fs = [f for f in fs if min(abs(f - s) for s in (stripe - 1.5 * d, stripe - .5 * d, stripe + .5 * d, stripe + 1.5 * d)) > .06 or f in (stripe - 1.5 * d, stripe - .5 * d, stripe + .5 * d, stripe + 1.5 * d)]
    st = []
    for f in fs:
        c = chord * max(math.sqrt(max(0, 1 - f * f)), 0.12); st.append((f * height / 2, -c / 2 + lean * (f + 1) * height / 2, c))
    fin(b, center, up, (0, 0, 1), st, thick, ((stripe - 1.5 * d) * height / 2, (stripe + 1.5 * d) * height / 2))

def stab(b, y, z, span, chord, thick, slot="Team", sweep=0.0):
    st = []
    for i in range(11):
        f = -math.cos(math.pi * i / 10); c = chord * max(math.sqrt(max(0, 1 - f * f)) ** 0.8, 0.05)
        st.append(((f * span / 2, y, z - c / 2 + abs(f) * sweep), (0, 0, c), (0, 1, 0), thick * min(1, .3 + c), 0))
    b.surface(st, slot, section=10)

def pilot(b, x, y, z, s):
    b.ball("Leather", (x, y + .03 * s, z + .04 * s), (.74 * s,) * 3, 14, 8)
    b.ball("Skin", (x, y - .04 * s, z - .09 * s), (.62 * s, .6 * s, .6 * s), 12, 7)
    for q in S:
        b.torus("Brass", (x + q * .16 * s, y + .07 * s, z - .37 * s), (0, 0, 1), .13 * s, .035 * s, 12, 6)
        b.drum("Goggles", (x + q * .16 * s, y + .07 * s, z - .36 * s), (0, 0, 1), .25 * s, .1 * s, 10, .02)
        b.ball("Leather", (x + q * .36 * s, y - .02 * s, z + .02 * s), (.14 * s, .3 * s, .26 * s), 8, 5)
    b.torus("Scarf", (x, y - .33 * s, z), (0, 1, 0), .24 * s, .1 * s, 14, 6)

def wheel(b, x, y, z, size, width):
    R = size / 2; r = size * .21
    b.torus("Rubber", (x, y, z), (1, 0, 0), R - r, r, 22, 8, width / (2 * r) * 1.25)
    b.drum("Hub", (x, y, z), (1, 0, 0), size * .66, width * .9, 18, .05)
    b.drum("Brass", (x, y, z), (1, 0, 0), size * .22, width * 1.25, 10, .03)

def band(b, slot, rows, z, width, lift=.035):
    from geo import smooth
    w0, h0, y0 = smooth(rows, z - width / 2); w1, h1, y1 = smooth(rows, z + width / 2)
    rings = []
    for zz, w, h, y, k in ((z - width / 2, w0, h0, y0, -.02), (z - width / 2 + .02, w0, h0, y0, lift), (z + width / 2 - .02, w1, h1, y1, lift), (z + width / 2, w1, h1, y1, -.02)):
        rings.append([((w + k) * math.cos(a), y + (h + k) * math.sin(a), zz) for a in [2 * math.pi * j / 24 for j in range(24)]])
    b.grid(rings, slot, caps=(False, False))

def oval(size, center, n=9):
    """hull rows for an ellipsoid"""
    out = []
    for i in range(n):
        f = -math.cos(math.pi * i / (n - 1)); r = math.sqrt(max(0, 1 - f * f)); out.append((center[2] + f * size[2] / 2, size[0] / 2 * r, size[1] / 2 * r, center[1]))
    return out

def cowl(b, y, z0, z1, r, x=0, slot="Team", lip="Trim", seg=24):
    """open ring cowling from z0 (front) to z1 (back)"""
    L = z1 - z0
    b.lathe(lip, (x, y, z0), (0, 0, 1), [(.28, r * .66), (.1, r * .68), (.02, r * .73), (0, r * .79), (.03, r * .85)], seg)
    b.lathe(slot, (x, y, z0), (0, 0, 1), [(.03, r * .85), (.1, r * .92), (.22, r * .97), (.42, r), (L * .75, r), (L, r * .97)], seg)
    b.drum("Dark", (x, y, z0 + .3), (0, 0, 1), r * 1.4, .06, seg, .01)

def panel_lines(b, rows, zs):
    for z in zs: band(b, "Trim", rows, z, .05, .012)

def cockpit_ring(b, y, z, rx, rz, slot="Trim"):
    rings = []
    for k in range(7):
        q = 2 * math.pi * k / 6
        rings.append([((rx + .07 * math.cos(q)) * math.cos(a), y + .07 * math.sin(q), z + (rz + .07 * math.cos(q)) * math.sin(a)) for a in [2 * math.pi * j / 20 for j in range(20)]])
    b.grid(rings, slot, caps=(False, False), flip=True)

def sprout():
    b = Bag(); b.piece = "fuselage"; R = 1.025
    rows = oval((2.05, 2.05, 7.0), (0, 0, .5)); b.hull("Paint", rows, 22, 18)
    b.ball("Trim", (0, -.5, .1), (1.5, 1.2, 5.6), 16, 9); band(b, "Team", rows, 1.95, .4); panel_lines(b, rows, (.75, 2.75))
    for s in S: wing(b, s, (.55, -.42), 3.25, (-1.3, .75), (-1.25, .65), .3, 6, .72, .24, 1.35)
    b.piece = "tail"; stab(b, .2, 3.35, 3.5, 1.35, .24); fin_oval(b, (0, .85, 3.45), (0, 1, 0), 2.2, 1.5, .26, .4)
    b.piece = "engine"; cowl(b, 0, -3.0, -1.4, 1.1); b.drum("Brass", (0, 0, -1.35), (0, 0, 1), 2.2, .16, 24, .05)
    for i in range(7):
        a = i / 7 * 2 * math.pi; d = (math.sin(a), math.cos(a), 0); b.tube("Steel", add((0, 0, -2.75), mul(d, .2)), add((0, 0, -2.75), mul(d, .72)), .15, 8)
    b.drum("Brass", (0, 0, -2.9), (0, 0, 1), .5, .4, 14)
    for s in S: b.lathe("Steel", (s * .72, -.72, -1.9), (.14 * s, -.2, 1.2), [(0, .13), (1.1, .13), (1.2, .16), (1.24, .12), (1.1, .1)], 10, (False, True))
    b.piece = "wheels"
    for s in S: b.tube("Steel", (s * 1.15, -.5, -.95), (s * 1.4, -1.75, -1.2), .085, 8); b.tube("Trim", (s * 1.18, -.6, -1.0), (s * 1.3, -1.25, -1.1), .14, 8); wheel(b, s * 1.48, -1.8, -1.2, 1.15, .42)
    b.tube("Steel", (0, -.3, 3.2), (0, -.8, 3.5), .065, 8); b.torus("Rubber", (0, -.85, 3.5), (1, 0, 0), .15, .09, 12, 6)
    b.piece = "cockpit"; b.drum("Dark", (0, .78, -.1), (0, 1, 0), 1.2, .5, 18); pilot(b, 0, 1.28, 0, 1.0); cockpit_ring(b, .92, -.1, .68, 1.04)
    return b

def dart():
    b = Bag(); b.q = 0.95; b.piece = "fuselage"
    rows = oval((1.35, 1.35, 8.0), (0, 0, .3)); b.hull("Paint", rows, 20, 20)
    b.ball("Trim", (0, -.3, 0), (1.0, .85, 6.4), 14, 9); b.ball("Paint", (0, .55, 1.35), (.62, .9, 3.4), 14, 10); band(b, "Team", rows, 1.6, .34); panel_lines(b, rows, (.5, 2.4))
    for s in S: wing(b, s, (.35, -.12), 3.25, (-1.25, .75), (.05, .85), .22, 3, .68, .16, .95)
    b.piece = "tail"
    for s in S:
        t = math.radians(40); fin_oval(b, (s * .75, .85, 3.45), (math.sin(t) * s, math.cos(t), 0), 2.7, 1.3, .22, .42, .12)
    b.ball("Team", (0, .05, 3.6), (.9, .9, 1.5), 16, 9)
    b.piece = "engine"
    rows2 = oval((1.32, 1.32, 3.6), (0, 0, -2.1)); b.hull("Team", rows2, 20, 12); band(b, "Brass", rows2, -1.95, .14); band(b, "Trim", rows2, -3.1, .22)
    for s in S:
        b.lathe("Dark", (s * .55, -.32, -2.7), (0, 0, 1), [(.12, .08), (.02, .12), (0, .16), (.06, .2), (.5, .2), (1.0, .05)], 12)
        for i in range(3): b.lathe("Brass", (s * .5, .22, -2.45 + i * .34), (s * .8, .05, .8), [(0, .08), (.3, .08), (.34, .1), (.34, .06), (.2, .05)], 10, (False, True))
    b.piece = "wheels"
    for s in S:
        b.tube("Trim", (s * .6, -.3, -.5), (s * .95, -1.35, -.7), .1, 8)
        b.hull("Team", [(-1.4, .02, .02, -1.5), (-1.2, .17, .28, -1.47), (-.8, .23, .4, -1.45), (-.2, .19, .32, -1.42), (.3, .02, .02, -1.38)], 14, 10, 2.0, s)
        b.torus("Rubber", (s, -1.65, -.7), (1, 0, 0), .26, .1, 16, 6)
    b.torus("Rubber", (0, -.45, 3.6), (1, 0, 0), .12, .07, 12, 6)
    b.piece = "cockpit"; b.drum("Dark", (0, .45, .05), (0, 1, 0), .8, .4, 16); pilot(b, 0, .82, .05, .72); cockpit_ring(b, .52, -.05, .46, 1.13)
    return b

def bumble():
    b = Bag(); b.q = 0.82; b.piece = "fuselage"
    rows = oval((3.1, 3.1, 7.0), (0, .1, .6)); b.hull("Paint", rows, 24, 18); band(b, "Trim", rows, .95, .55); band(b, "Team", rows, 1.95, .5); panel_lines(b, rows, (.2, 2.8))
    for s in S: b.torus("Brass", (s * 1.5, .45, .1), (1, 0, 0), .26, .07, 16, 6); b.drum("Goggles", (s * 1.48, .45, .1), (1, 0, 0), .48, .1, 14, .02)
    for s in S: wing(b, s, (1.0, -.1), 2.7, (-1.5, 1.1), (-1.4, 1.0), .52, 4, .62, .3, 1.0)
    b.piece = "tail"; stab(b, .5, 3.6, 4.6, 1.4, .34, "Paint")
    for s in S: fin_oval(b, (s * 2.1, .72, 3.65), (0, 1, 0), 2.0, 1.8, .34, .36)
    b.ball("Team", (0, .4, 3.9), (.9, .9, 1.2), 14, 8)
    b.piece = "engine"; cowl(b, .1, -2.95, -1.65, 1.52, seg=28); b.drum("Brass", (0, .1, -1.6), (0, 0, 1), 3.08, .18, 28, .05)
    for i in range(7):
        a = i / 7 * 2 * math.pi; d = (math.sin(a), math.cos(a), 0)
        b.lathe("Steel", add((0, .1, -2.72), mul(d, .35)), d, [(0, .24), (.2, .24), (.22, .29), (.4, .29), (.42, .24), (.6, .24), (.7, .16)], 9, (False, True))
    b.lathe("Brass", (0, .1, -2.6), (0, 0, -1), [(0, .45), (.3, .42), (.5, .28), (.56, .1)], 16, (False, True))
    b.piece = "wheels"
    for s in S: b.tube("Trim", (s * 1.0, -.9, -.8), (s * 1.45, -1.95, -1.0), .15, 10); wheel(b, s * 1.6, -2.0, -1.0, 1.5, .62)
    b.torus("Rubber", (0, -.85, 3.3), (1, 0, 0), .2, .12, 14, 6); b.tube("Steel", (0, -.3, 3.1), (0, -.85, 3.3), .08, 8)
    b.piece = "cockpit"; b.drum("Dark", (0, 1.3, -.85), (0, 1, 0), 1.5, .6, 18); pilot(b, 0, 1.85, -.75, 1.1); cockpit_ring(b, 1.42, -.8, .86, 1.0)
    return b

def loop():
    b = Bag(); b.q = 0.88; b.piece = "fuselage"
    rows = oval((1.75, 1.75, 7.2), (0, 0, .55)); b.hull("Paint", rows, 22, 18); band(b, "Team", rows, 1.9, .36); panel_lines(b, rows, (-.6, 2.8)); b.ball("Trim", (0, .55, 1.9), (1.1, .9, 2.6), 14, 9)
    for s in S:
        wing(b, s, (.5, -.5), 3.0, (-.75, .85), (-.75, .85), .24, 4, .7, 0, plain=True)
        wing(b, s, (0, 1.75), 3.75, (-1.35, .35), (-1.35, .35), .24, 2, .72, 0, 1.2)
        for z in (-.5, .2): b.tube("Wood", (s * 2.75, -.35, z + .3), (s * 2.75, 1.8, z - .25), .085, 8)
        b.tube("Wood", (s * .55, .5, -.75), (s * .75, 1.75, -.85), .075, 8)
        b.tube("Steel", (s * .7, -.35, 0), (s * 2.7, 1.75, -.4), .025, 5); b.tube("Steel", (s * 2.7, -.3, 0), (s * .8, 1.7, -.4), .025, 5)
    b.piece = "tail"; stab(b, .3, 3.5, 3.3, 1.4, .2); fin_oval(b, (0, .95, 3.65), (0, 1, 0), 1.7, 1.65, .2, .3)
    b.piece = "engine"; cowl(b, 0, -2.6, -1.35, .94)
    for i in range(5):
        a = i / 5 * 2 * math.pi; d = (math.sin(a), math.cos(a), 0)
        b.lathe("Brass", add((0, 0, -2.05), mul(d, .7)), d, [(0, .15), (.2, .15), (.22, .2), (.3, .2), (.32, .15), (.38, .15), (.4, .2), (.48, .17)], 10, (True, True))
    b.lathe("Trim", (0, 0, -2.3), (0, 0, -1), [(0, .4), (.2, .36), (.32, .2)], 14, (False, True))
    b.piece = "wheels"
    for s in S:
        for z in (-1.1, -.1): b.tube("Wood", (s * .45, -.7, z), (s * 1.15, -1.85, -.9), .075, 8)
        wheel(b, s * 1.3, -1.85, -.9, 1.3, .26)
    b.tube("Steel", (-1.3, -1.85, -.9), (1.3, -1.85, -.9), .07, 8); b.tube("Wood", (0, -.35, 3.2), (0, -.8, 3.8), .08, 8)
    b.piece = "cockpit"; b.torus("Leather", (0, .93, .55), (0, 1, 0), .5, .1, 18, 8); b.drum("Dark", (0, .74, .55), (0, 1, 0), 1.0, .3, 16); pilot(b, 0, 1.22, .6, 1.0)
    b.tube("Brass", (-.52, .84, -.22), (.52, .84, -.22), .05, 8)
    return b

def comet():
    b = Bag(); b.piece = "fuselage"
    rows = oval((1.85, 1.85, 7.4), (0, 0, 1.3)); b.hull("Paint", rows, 22, 20); band(b, "Team", rows, 3.1, .36); panel_lines(b, rows, (.5, 2.3)); b.ball("Paint", (0, .62, 2.9), (.9, 1.3, 3.8), 14, 10)
    for s in S: wing(b, s, (.55, -.4), 3.45, (-1.1, 1.25), (.35, 1.55), .27, 5, .68, .22, 1.25)
    b.piece = "tail"
    fin(b, (0, .4, 0), (0, 1, 0), (0, 0, 1), [(0, 2.6, 2.6), (.5, 3.1, 2.15), (1.03, 3.6, 1.7), (1.25, 3.8, 1.5), (1.47, 4.02, 1.28), (1.69, 4.25, 1.05), (2.0, 4.6, .68), (2.2, 4.85, .4), (2.27, 5.0, .12)], .28, (1.03, 1.69))
    for s in S:
        st = [((s * x, .27 + x * .05, z), (0, 0, c), (0, 1, 0), th, 0) for x, z, c, th in ((.1, 3.2, 1.9, .2), (.7, 3.75, 1.38, .19), (1.3, 4.25, .92, .16), (1.65, 4.6, .55, .12), (1.8, 4.8, .15, .05))]
        b.surface(st, "Team", 12)
    b.piece = "engine"
    b.lathe("Team", (0, 0, -4.4), (0, 0, 1), [(0, .42), (.15, .52), (.45, .66), (.9, .8), (1.5, .87), (2.4, .89), (3.9, .9)], 24, (True, False))
    b.drum("Trim", (0, 0, -3.55), (0, 0, 1), 1.76, .2, 24, .04); b.drum("Trim", (0, 0, -.62), (0, 0, 1), 1.9, .2, 24, .04)
    b.lathe("Dark", (0, -.85, -3.3), (0, .02, 1), [(.2, .2), (.03, .26), (0, .32), (.06, .38), (.9, .4), (1.7, .25), (2.2, .05)], 14)
    for s in S:
        for i in range(3): b.lathe("Brass", (s * .6, .32, -2.9 + i * .78), (s * .62, .14, .4), [(0, .15), (.55, .15), (.62, .19), (.78, .19), (.8, .16), (.78, .12), (.5, .11)], 12, (False, True))
    b.piece = "wheels"
    for s in S:
        b.tube("Steel", (s * 1.25, -.4, 0), (s * 1.45, -1.7, -.45), .09, 8); b.box("Trim", (s * 1.62, -1.05, -.25), (.1, .95, .6), .04, rotx(-18)); wheel(b, s * 1.4, -1.8, -.5, 1.1, .34)
    b.torus("Rubber", (0, -.65, 4.3), (1, 0, 0), .14, .08, 12, 6); b.tube("Steel", (0, -.2, 4.1), (0, -.65, 4.3), .07, 8)
    b.piece = "cockpit"; b.drum("Dark", (0, .75, 1.6), (0, 1, 0), 1.0, .5, 16); pilot(b, 0, 1.2, 1.65, .85); cockpit_ring(b, .85, 1.5, .52, 1.1)
    return b

def mallard():
    b = Bag(); b.q = 0.76; b.piece = "fuselage"
    rows = oval((2.1, 2.1, 8.2), (0, 0, .7)); b.hull("Paint", rows, 22, 20); b.hull("Trim", oval((1.75, 1.3, 6.8), (0, -.55, .3)), 18, 14, 2.4); band(b, "Team", rows, 2.6, .38); panel_lines(b, rows, (-.6, 1.8))
    for s in S:
        for i in range(3): b.torus("Brass", (s * (.99 - i * .03), .22, .3 + i * .72), (1, 0, 0), .19, .05, 12, 6)
    for s in S: wing(b, s, (0, 1.12), 4.3, (-1.05, .8), (-.95, .7), .32, 3, .81, .2, .9)
    b.piece = "tail"
    fin(b, (0, 0, 0), (0, 1, 0), (0, 0, 1), [(-.2, 3.0, 1.9), (.6, 3.25, 1.6), (1.2, 3.4, 1.4), (1.9, 3.5, 1.3)], .4, (9, 10))
    b.sets[("tail", "Paint")] = b.sets.pop(("tail", "Team"))
    hs = [-1, -.96, -.88, -.76, -.62, -.52, -.42, -.32, -.15, 0, .15, .32, .42, .52, .62, .76, .88, .96, 1]
    st = []
    for f in hs:
        c = 1.3 * max(math.sqrt(max(0, 1 - f * f)) ** .85, .05); st.append(((f * 1.95, 1.85, 4.15 - c / 2), (0, 0, c), (0, 1, 0), .26 * min(1, .3 + c), 0))
    def sl(i):
        m = abs((hs[i] + hs[i + 1]) / 2)
        return "Stripe" if .32 < m < .42 or .52 < m < .62 else "StripeMid" if .42 < m < .52 else "Team"
    b.surface(st, sl, 12); b.ball("Team", (0, 1.85, 4.1), (.6, .6, 1.7), 14, 9)
    b.piece = "engine"
    for s in S:
        x = s * 1.95; b.hull("Team", [(-1.4, .6, .6, 1.18), (-.8, .65, .65, 1.18), (0, .55, .55, 1.18), (.7, .3, .32, 1.18), (1.1, .02, .02, 1.18)], 18, 10, 2.0, x)
        cowl(b, 1.18, -2.02, -1.3, .68, x, "Trim", "Trim", 20)
        for i in range(5):
            a = i / 5 * 2 * math.pi; d = (math.sin(a), math.cos(a), 0); b.tube("Steel", add((x, 1.18, -1.8), mul(d, .1)), add((x, 1.18, -1.8), mul(d, .44)), .1, 6)
        b.lathe("Brass", (x, .6, -1.2), (s * .1, -.05, 1), [(0, .12), (.9, .12), (1.0, .15), (1.02, .11), (.8, .09)], 10, (False, True))
    b.piece = "wheels"
    for s in S:
        x = s * 1.75
        b.hull("Team", [(-3.3, .03, .03, -1.45), (-2.9, .28, .26, -1.6), (-1.8, .5, .46, -1.75), (0, .55, .5, -1.78), (1.6, .4, .36, -1.7), (2.7, .1, .12, -1.55), (2.9, .02, .02, -1.5)], 18, 16, 2.6, x)
        b.hull("Trim", [(-2.6, .02, .02, -1.42), (-1.5, .34, .16, -1.36), (.5, .36, .16, -1.36), (2.2, .02, .02, -1.42)], 14, 8, 2.0, x)
        fin(b, (x, -1.65, 0), (0, 1, 0), (0, 0, 1), [(0, 1.9, .95), (.4, 2.2, .68), (.7, 2.45, .42), (.8, 2.6, .15)], .16, (9, 10))
        b.tube("Steel", (s * .7, -.3, -1.1), (s * 1.7, -1.5, -1.3), .085, 8); b.tube("Steel", (s * .7, -.3, .8), (s * 1.7, -1.5, .9), .085, 8)
    b.tube("Steel", (-1.75, -1.6, -.9), (1.75, -1.6, -.9), .07, 8)
    b.piece = "cockpit"; b.drum("Dark", (0, .72, -1.9), (0, 1, 0), 1.15, .5, 16); pilot(b, 0, 1.08, -1.85, .85); cockpit_ring(b, .78, -1.95, .7, .95)
    return b

# Train ----------------------------------------------------------------------------------------------
G = 1.7
def buffers(b, z, d, y):
    b.box("Plum", (0, y, z), (4.3, .55, .3), .06)
    for s in S: b.lathe("Brass", (s * 1.4, y, z), (0, 0, d), [(0, .22), (.35, .2), (.36, .13), (.5, .13), (.52, .34), (.6, .36), (.68, .2)], 14, (False, True))
    b.tube("Steel", (0, y - .1, z), (0, y - .1, z + d * 1.0), .12, 8)

def engine():
    b = Bag(); b.q = 0.9; b.piece = "engine"
    b.box("Black", (0, 1.85, -.3), (2.5, .8, 11), .1); b.box("Plum", (0, 2.62, -.3), (4.5, .26, 11.2), .1)
    for s in S:
        b.drum("Green", (s * 1.95, 1.75, -4.5), (0, 0, 1), 1.15, 1.6, 18, .08)
        for z in (-5.36, -3.64): b.drum("Brass", (s * 1.95, 1.75, z), (0, 0, 1), 1.24, .16, 18, .05)
    b.lathe("Green", (0, 4.25, -4.4), (0, 0, 1), [(0, 1.6), (.1, 1.65), (4.6, 1.65), (5.2, 1.75), (6.0, 1.8)], 32, (True, True))
    for z in (-2.3, -.5, .9): b.drum("Brass", (0, 4.25, z), (0, 0, 1), 3.44, .14, 32, .04)
    b.lathe("Black", (0, 4.25, -4.3), (0, 0, -1), [(0, 1.7), (.05, 1.75), (1.4, 1.75), (1.52, 1.68), (1.55, 1.5), (1.62, 1.48), (1.8, 1.2), (1.92, .7), (1.95, .1)], 32, (False, True))
    b.drum("Brass", (0, 4.25, -4.3), (0, 0, 1), 3.58, .2, 32, .05)
    for i in range(12):
        a = i / 12 * 2 * math.pi; b.ball("Brass", (1.6 * math.sin(a), 4.25 + 1.6 * math.cos(a), -5.84), (.16, .16, .12), 6, 4)
    b.torus("Brass", (0, 4.25, -6.3), (0, 0, 1), .32, .06, 16, 6); b.tube("Brass", (-.3, 4.25, -6.3), (.3, 4.25, -6.3), .05, 6); b.tube("Brass", (0, 4.25, -6.0), (0, 4.25, -6.4), .1, 8)
    b.lathe("Black", (0, 5.7, -5.05), (0, 1, 0), [(0, .95), (.12, .78), (.35, .58), (.6, .52), (1.4, .5)], 22); b.lathe("Copper", (0, 7.0, -5.05), (0, 1, 0), [(0, .52), (.1, .62), (.35, .72), (.6, .86), (.8, .88), (.86, .82), (.84, .6), (.6, .52)], 22); b.drum("Black", (0, 7.7, -5.05), (0, 1, 0), 1.2, .1, 18, .01)
    b.lathe("Brass", (0, 5.6, -2.9), (0, 1, 0), [(0, 1.0), (.15, .82), (.35, .7), (.8, .7), (1.15, .62), (1.4, .4), (1.5, .08)], 22, (False, True))
    b.lathe("Green", (0, 5.6, -1.1), (0, 1, 0), [(0, .85), (.12, .7), (.3, .6), (.6, .58), (.85, .45), (1.0, .08)], 20, (False, True))
    b.lathe("Brass", (.45, 5.7, .5), (0, 1, 0), [(0, .12), (.5, .1), (.52, .2), (.62, .2), (.66, .16), (1.0, .16), (1.1, .05)], 12, (False, True))
    b.box("Brass", (0, 6.2, -6.0), (.8, .8, .6), .08); b.torus("Brass", (0, 6.2, -6.32), (0, 0, 1), .32, .07, 16, 6); b.drum("Lamp", (0, 6.2, -6.3), (0, 0, 1), .56, .08, 14, .02)
    for s in S:
        b.tube("Brass", (s * 1.72, 5.05, -4.2), (s * 1.72, 5.05, 1.4), .06, 6)
        for z in (-3.8, -1.4, 1.0): b.tube("Brass", (s * 1.4, 4.95, z), (s * 1.72, 5.05, z), .05, 6)
    b.box("Green", (0, 3.95, 3.1), (4.2, 2.5, 3.5), .12); b.box("Brass", (0, 5.2, 3.1), (4.3, .16, 3.6), .06)
    for s in S:
        for z in (1.55, 4.65): b.tube("Green", (s * 1.9, 5.1, z), (s * 1.9, 7.3, z), .21, 12)
        b.torus("Brass", (s * 1.05, 6.35, 1.44), (0, 0, 1), .5, .07, 18, 6); b.drum("Window", (s * 1.05, 6.35, 1.46), (0, 0, 1), .95, .1, 16, .02)
        b.torus("Brass", (s * 2.12, 4.0, 3.1), (1, 0, 0), .66, .08, 22, 6); b.drum("Plum", (s * 2.1, 4.0, 3.1), (1, 0, 0), 1.26, .1, 20, .02); b.box("Brass", (s * 2.14, 4.0, 3.1), (.12, .75, .2), .03)
    b.box("Green", (0, 6.2, 1.55), (3.7, 2.0, .2), .05)
    b.hull("Roof", [(.6, 2.3, .16, 7.36), (.7, 2.4, .24, 7.38), (1.2, 2.4, .7, 7.38), (5.0, 2.4, .7, 7.38), (5.5, 2.4, .24, 7.38), (5.6, 2.3, .16, 7.36)], 24, 14, 2.6)
    b.ball("Leather", (.6, 6.0, 3.0), (1.2, 1.2, 1.15), 16, 9); b.lathe("Black", (.6, 6.35, 3.0), (0, 1, 0), [(0, .6), (.1, .58), (.3, .62), (.38, .5)], 16, (True, True))
    for s in S: b.ball("Leather", (.6 + s * .45, 6.4, 3.05), (.4, .4, .3), 10, 6); b.ball("Black", (.6 + s * .2, 6.12, 2.46), (.12, .14, .08), 6, 4)
    b.box("Green", (0, 3.7, 5.5), (4.0, 2.0, 1.3), .12)
    for i in range(14):
        a = i * 2.4; b.ball("Black", (1.5 * math.cos(a) * (i % 5) / 4.2, 4.75 + .12 * (i % 3), 5.5 + .38 * math.sin(a)), (.85, .7, .7), 7, 5, roty(i * 40))
    for s in S:
        for i in range(5):
            f = i / 4; b.tube("Brass", (s * (.15 + 1.7 * f), 1.25, -6.0), (s * (.05 + 1.75 * f), .35, -7.3 + 1.3 * f), .08, 6)
        b.tube("Brass", (0, .35, -7.35), (s * 1.9, .35, -5.95), .1, 6); b.tube("Brass", (0, 1.25, -6.05), (s * 1.95, 1.25, -5.95), .1, 6)
    buffers(b, -6.0, -1, 2.0)
    return b

def coach():
    b = Bag(); b.piece = "coach"; L = 12.4
    for z in (-3.85, 3.85): b.box("Black", (0, 1.2, z), (3.9, .5, 2.9), .1)
    b.box("Black", (0, 1.75, 0), (3.6, .5, L), .1)
    b.box("Green", (0, 3.0, 0), (4.4, 2.1, L), .3); 
    def upright(slot, w, y0, y1, l, r):  # box with rounded vertical corners
        ring = []
        for cx, cz, a0 in ((1, 1, 0), (-1, 1, 90), (-1, -1, 180), (1, -1, 270)):
            for k in range(5):
                a = math.radians(a0 + k * 22.5); ring.append((cx * (w / 2 - r) + r * math.cos(a), cz * (l / 2 - r) + r * math.sin(a)))
        b.grid([[(x, y, z) for x, z in ring] for y in (y0, y1)], slot, caps=(True, True), flip=True)
    b.sets.pop(("coach", "Green")); upright("Green", 4.4, 1.95, 4.05, L, .5); upright("Cream", 4.3, 4.05, 6.3, L - .1, .5)
    upright("Brass", 4.52, 4.0, 4.16, L + .1, .55); upright("Brass", 4.48, 2.3, 2.4, L + .06, .53); upright("Brass", 4.5, 6.1, 6.26, L + .1, .55)
    for i in range(-2, 3):
        for s in S:
            b.box("Plum", (s * 2.12, 5.12, i * 2.3), (.12, 1.6, 1.74), .05); b.box("Window", (s * 2.16, 5.12, i * 2.3), (.1, 1.24, 1.38), .03); b.box("Cream", (s * 2.2, 5.12, i * 2.3), (.06, 1.24, .1), .02)
    for s in S: b.torus("Brass", (s * 2.22, 3.2, 0), (1, 0, 0), .5, .07, 22, 6); b.drum("Plum", (s * 2.2, 3.2, 0), (1, 0, 0), .95, .1, 20, .02)
    for i in range(5):
        for s in S:
            a, c = math.radians(i * 72), math.radians(i * 72 + 144); b.tube("Brass", (s * 2.27, 3.2 + .36 * math.cos(a), .36 * math.sin(a)), (s * 2.27, 3.2 + .36 * math.cos(c), .36 * math.sin(c)), .045, 5)
    for s in S:
        for i in range(-2, 2): b.tube("Brass", (s * 2.26, 4.4, i * 2.3 + 1.15), (s * 2.26, 5.0, i * 2.3 + 1.15), .05, 6)
    # clerestory roof as one swept section
    prof = [(-2.42, 6.28), (-2.46, 6.42), (-2.36, 6.58), (-1.9, 6.82), (-1.5, 6.95), (-1.42, 7.35), (-1.55, 7.42), (-1.45, 7.55), (-.9, 7.78), (0, 7.88), (.9, 7.78), (1.45, 7.55), (1.55, 7.42), (1.42, 7.35), (1.5, 6.95), (1.9, 6.82), (2.36, 6.58), (2.46, 6.42), (2.42, 6.28)]
    b.grid([[(x, y, z) for x, y in prof] for z in (-L / 2 - .2, L / 2 + .2)], "Roof", caps=(True, True), flip=True)
    for s in S:
        for i in range(-2, 3): b.box("Window", (s * 1.43, 7.15, i * 2.3), (.1, .26, 1.5), .03)
    for z in (-3.4, 0, 3.4): b.lathe("Brass", (0, 7.8, z), (0, 1, 0), [(0, .3), (.2, .28), (.22, .4), (.32, .4), (.42, .12)], 14, (False, True))
    for z in S:
        b.box("Plum", (0, 4.4, z * L / 2), (1.7, 3.2, .2), .06); b.box("Window", (0, 5.2, z * L / 2), (1.0, 1.1, .28), .04); b.tube("Steel", (0, 1.7, z * L / 2), (0, 1.7, z * (L / 2 + .8)), .2, 10); b.ball("Brass", (.6, 4.2, z * (L / 2 + .14)), (.18, .18, .18), 8, 5)
    return b

SETS = {f.__name__: f for f in (sprout, dart, bumble, loop, comet, mallard, engine, coach)}

def finish(b):
    """Consistent outward normals through Blender, triangulated."""
    import bpy, bmesh
    out = {}
    for (piece, slot), (vs, fs, free) in b.sets.items():
        if not fs: continue
        me = bpy.data.meshes.new("x"); me.from_pydata(vs, [], fs); bm = bmesh.new(); bm.from_mesh(me)
        tag = bm.faces.layers.int.new("free"); bm.faces.ensure_lookup_table()
        for f, k in zip(bm.faces, free): f[tag] = k
        bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-4); bmesh.ops.dissolve_degenerate(bm, dist=1e-4, edges=bm.edges)
        bmesh.ops.triangulate(bm, faces=bm.faces)
        # wing strips are built either way round for Blender to find: turn each island so its faces look away from its middle
        bm.normal_update(); bm.faces.ensure_lookup_table(); seen = set()
        for f0 in bm.faces:
            if f0.index in seen or not f0[tag]: continue
            island, todo = [], [f0]; seen.add(f0.index)
            while todo:
                f = todo.pop(); island.append(f)
                for e in f.edges:
                    for g in e.link_faces:
                        if g.index not in seen: seen.add(g.index); todo.append(g)
            area = sum(f.calc_area() for f in island) or 1
            mid = sum((f.calc_center_median() * f.calc_area() for f in island), start=island[0].normal * 0) / area
            if sum(f.normal.dot(f.calc_center_median() - mid) * f.calc_area() for f in island) < 0: bmesh.ops.reverse_faces(bm, faces=island)
        sharp = math.radians(50); bm.normal_update()
        for e in bm.edges: e.smooth = len(e.link_faces) == 2 and e.calc_face_angle(4) < sharp
        bm.to_mesh(me); bm.free()
        verts = [tuple(v.co) for v in me.vertices]; faces = [tuple(p.vertices) for p in me.polygons]; me.polygons.foreach_set("use_smooth", [True] * len(me.polygons))
        normals = [tuple(n.vector) for n in me.corner_normals]; starts = [p.loop_start for p in me.polygons]
        out[(piece, slot)] = (verts, faces, normals, starts); bpy.data.meshes.remove(me)
    return out

def main():
    os.makedirs(f"{ROOT}/assets/meshes", exist_ok=True)
    table = []; render = {}
    for name, make in SETS.items():
        got = finish(make()); tris = 0; lines = [f"# {name}: one object per kit piece and colour slot. Units are studs, -Z is forward."]; vo = no = 1
        for (piece, slot), (vs, fs, ns, st) in sorted(got.items()):
            key = f"{name}_{piece}_{slot}" if name != piece else f"{name}_{slot}"
            tris += len(fs); lines.append(f"o {key}")
            lines += ["v %.4f %.4f %.4f" % v for v in vs]; lines += ["vn %.3f %.3f %.3f" % n for n in ns]
            for f, s0 in zip(fs, st): lines.append("f " + " ".join(f"{v + vo}//{s0 + k + no}" for k, v in enumerate(f)))
            vo += len(vs); no += len(ns)
            lo = [min(v[i] for v in vs) for i in range(3)]; hi = [max(v[i] for v in vs) for i in range(3)]
            table.append((key, name, piece, slot, [hi[i] - lo[i] for i in range(3)], [(hi[i] + lo[i]) / 2 for i in range(3)]))
            render.setdefault(name, []).append({"piece": piece, "slot": slot, "verts": vs, "faces": fs})
        open(f"{ROOT}/assets/meshes/{name}.obj", "w").write("\n".join(lines) + "\n"); print(name, len(got), "meshes", tris, "triangles")
    path = f"{ROOT}/src/shared/Config/Models.luau"; old = open(path).read() if os.path.exists(path) else ""
    ids = dict(re.findall(r'^\t(\w+) = "([^"]*)",', old, re.M))
    v = lambda t: "v3(%s)" % ", ".join(("%.3f" % x).rstrip("0").rstrip(".").replace("-0", "0") if abs(x) < 5e-4 else ("%.3f" % x).rstrip("0").rstrip(".") for x in t)
    with open(path, "w") as f:
        f.write("--!strict\n-- Uploaded mesh ids. Paste an asset id (\"rbxassetid://...\") next to its name; an empty id keeps the version built from parts.\n"
                "-- A kit piece switches over only when every one of its colours has loaded.\n"
                "-- skin: its pictures, a SurfaceAppearance in Shared/Skins. Ids go into assets/ids.json, then: python3 tools/paste_ids.py\n"
                "-- Generated by tools/blender/models/hero.py from the shapes it writes to assets/meshes/*.obj (ids already filled in are kept).\n"
                "export type MeshInfo = { set: string, piece: string, slot: string, size: Vector3, center: Vector3, spin: Vector3?, axis: Vector3?, skin: string? }\nlocal v3 = Vector3.new\n\nlocal Ids: { [string]: string } = {\n")
        for t in table: f.write(f'\t{t[0]} = "{ids.get(t[0], "")}",\n')
        mine = {t[0] for t in table}  # the baked sets (jets, workshop, stand) come from tools/paste_ids.py: keep them
        for k, i in ids.items():
            if k not in mine and k.split("_")[0] not in SETS: f.write(f'\t{k} = "{i}",\n')
        f.write("}\n\nlocal Meshes: { [string]: MeshInfo } = {\n")
        for k, s, p, sl, size, c in table: f.write(f'\t{k} = {{ set = "{s}", piece = "{p}", slot = "{sl}", size = {v(size)}, center = {v(c)} }},\n')
        for k, line in re.findall(r"^(\t(\w+) = \{ set = .*)$", old, re.M):
            if line not in mine and line.split("_")[0] not in SETS: f.write(k + "\n")
        f.write("}\n\n" + old[old.index("-- Toys ---"):])  # the hand-written toy colours and the return
    if len(sys.argv) > 1: json.dump(render, open(sys.argv[1], "w"))

if __name__ == "__main__":
    main()
