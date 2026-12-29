"""Night Manta: black flying wing, our own outline (horned nose like a ray, saw-tooth tail). Nose at s = 0 to -x, 5.6 long, 12.4 wide."""
from common import *
from jet import skin, wheel, lerp

def manta(parent=None, gear=True, burn=0.0, eng=1.28):
    root = empty("manta", parent=parent); hull = skin("mantaskin", "manta", 6.2, side=False, rough=.36, metal=.25, chips=.38)
    dark = plain("mdark", (10, 10, 11), .5)
    LE = lerp([(0, .16), (.12, .04), (.34, .0), (.55, .22), (6.0, 4.42), (6.2, 4.75)])
    TE = lerp([(0, 5.5), (.55, 5.0), (1.55, 4.15), (2.85, 5.15), (4.35, 4.25), (6.0, 5.35), (6.2, 5.1)])
    nv, nc = 420, 90; ys = np.linspace(-6.2, 6.2, nv); cs = .5 * (1 - np.cos(np.linspace(0, math.pi, nc)))
    def g(x, c, w): return math.exp(-((x - c) / w) ** 2)
    def top(x, y, u, L):
        a = abs(y); base = .30 * math.exp(-(a / 2.6) ** 2) + .055; h = base * (4 * u * (1 - u)) ** .62 * (1.25 - .5 * u)
        k = lambda c, w, p: math.exp(-abs((x - c) / w) ** p)
        h += .42 * k(1.95, 1.35, 2.6) * math.exp(-abs(a / .62) ** 3.0) * min(1, u * 6, (1 - u) * 9)                        # crew hump
        h += .27 * k(2.75, 1.0, 4) * math.exp(-abs((a - eng) / .46) ** 4) * min(1, u * 5, (1 - u) * 9)                    # engine humps
        return h
    def bot(x, y, u):
        a = abs(y); return -(.26 * math.exp(-(a / 1.9) ** 4) + .035) * (4 * u * (1 - u)) ** .5
    dih = lambda y: .02 * abs(y) + .035 * max(0, abs(y) - 4.6) ** 2
    T_, B_, w = [], [], []
    for y in ys:
        a = abs(y); l, t = LE(a), TE(a); k = math.sqrt(max(0, 1 - max(0, (a - 6.05) / .15) ** 2)); T_.append([]); B_.append([])
        for u in cs:
            x = l + (t - l) * u; T_[-1].append((x, y, dih(y) + top(x, y, u, t - l) * max(k, .05))); B_[-1].append((x, y, dih(y) + bot(x, y, u) * max(k, .05)))
            w.append(max(0, .42 - u * (t - l) * 5) + max(0, .35 - (1 - u) * (t - l) * 9))
    v = [p for r in T_ for p in r] + [p for r in B_ for p in r]; n = nv * nc; f = []
    for i in range(nv - 1):
        for j in range(nc - 1):
            a = i * nc + j; f.append((a, a + nc, a + nc + 1, a + 1)); f.append((n + a, n + a + 1, n + a + nc + 1, n + a + nc))
    o = mesh("manta", v, f, True, hull, root, w + w); m = o.modifiers.new("w", "WELD"); m.merge_threshold = .005; bpyapply(o); o.data.materials.clear(); o.data.materials.append(hull)
    H = lambda x, y: dih(y) + top(x, y, (x - LE(abs(y))) / (TE(abs(y)) - LE(abs(y))), 0)
    # cockpit band of glass, wrapped round the hump
    pane = plain("mglass", (22, 18, 12), .04, coat=1); bar = painted("mbar", (30, 32, 36), chips=.4)
    A = np.linspace(-.62, .62, 41)
    def band(x0, x1, y0, y1, lift): return np.array([[(x0 + (x1 - x0) * q + .75 * (y0 + (y1 - y0) * r) ** 2, y0 + (y1 - y0) * r, H(x0 + (x1 - x0) * q + .75 * (y0 + (y1 - y0) * r) ** 2, y0 + (y1 - y0) * r) + lift) for r in np.linspace(0, 1, 14)] for q in np.linspace(0, 1, 8)])
    for a, b in ((-.50, -.27), (-.25, -.01), (.01, .25), (.27, .50)): mesh("pane", *rings(band(.86, 1.16, a, b, .006), closed=False, caps=(False, False)), True, pane, root)
    # serrated intakes on the engine humps
    for s in (1, -1):
        q = [(1.72, .95), (1.60, 1.06), (1.76, 1.17), (1.60, 1.28), (1.76, 1.39), (1.60, 1.50), (1.76, 1.62), (2.02, 1.60), (2.02, .97)]
        q = [(x, y + eng - 1.28) for x, y in q]; vv = [(x, y * s, H(x, y) + .008) for x, y in q]; vv = [(x + (dx := 0), y, z) for x, y, z in vv]
        mesh("intake", vv, [tuple(range(len(vv)))], False, dark, root)
        lip = tube("lip", [(x, y * s, H(x, y) + .012) for x, y in q[:7]], .012, bar, root); 
        for c in lip.data.splines: c.type = "POLY"
        if burn:                                                                                       # flat exhausts
            fl = [(4.15 - .55 + a, (1.0 + i * .1) * s, H(3.75, 1.28) * .55 + .03) for a in (0,) for i in range(7)]
        ex = [(3.55, .98), (3.55, 1.58), (3.95, 1.52), (3.95, 1.04)]; ex = [(x, y + eng - 1.28) for x, y in ex]; e0 = eng - 1.28; mesh("exh", *rings(np.array([[(3.40 + q * .42, (y0 + (y1 - y0) * r + e0) * s, H(3.40 + q * .42, y0 + (y1 - y0) * r + e0) + .012) for r in np.linspace(0, 1, 7)] for q in np.linspace(0, 1, 7) for y0, y1 in ((.98 + .06 * q, 1.58 - .06 * q),)]), closed=False, caps=(False, False)), True, glow("mex", (255, 110, 30), 3 * burn) if burn else dark, root)
    if gear:
        leg = painted("mleg", (150, 152, 152), chips=.45); G = -1.05
        for x, y in ((1.35, 0), (3.2, 1.5), (3.2, -1.5)):
            for d in (-.12, .12): wheel(root, (x, y + d, G + .25), .25, .15)
            cyl("ml", .05, .7, (x, y, -.45), (0, 0, 0), .01, 20, leg, root); box("md", (.9, .02, .34), (x + .1, y + .28, -.42), (8, 0, 0), .006, hull, root)
    return root

if __name__ == "__main__":
    reset(); manta()
    f = M("floor"); f.set(col=srgb(70, 72, 76), rough=.35); box("floor", (200, 200, .1), (5, 0, -1.1), bevel=0, mat=f.m)
    world((120, 140, 170), .5); light("AREA", (-4, 6, 7), (3, 0, 0), 1200, (255, 214, 170), 4); light("AREA", (12, -8, 6), (3, 0, 0), 1300, (150, 190, 255), 5)
    camera((-7.5, 6.5, 3.2), (2.4, 0, .1), 45); render(work("manta_front.png"), 1280, 720, 40)
