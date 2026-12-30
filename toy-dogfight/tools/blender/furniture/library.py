"""The bookcases of the living room and what fills them, and the cupboard under the window.
bay: one bay of the case, 30 wide, back at z = 0; two or three of them side by side make a case. rows: 24 and 13 wide, 10.6 high.
Frames: server/House/Living.luau bookcase(), windows(); Props.books, volumes, bookStack."""
from geo import *
from paint import *
from table import book as lying
SIZE, REACH, METAL, OUT = 1024, 5, False, 40
W, WD = wood((122, 80, 54), 3, .4, .7), wood((86, 54, 38), 3, .5, .6)
BR = enamel((196, 148, 74), 1.5, .3)
GILT = (206, 164, 88)

def bay():
    w, d = 30.0, 15.0; L = [floor(), wall(-40, 0, -4, 70, 110, 0)]
    L.append(rbox((w, 77, 1), .05, WD).at(w / 2, 63.5, .5)); L.append(span(0, 0, 0, w, 24, d + 2, .25, W)); L.append(rbox((w, 1.6, d + 3), .5, W, 2, (4, 1, 1)).at(w / 2, 24.7, d / 2 + 1.5))
    L.append(rbox((w, 3.6, 1.6), .4, W, 1, (3, 1, 1)).at(w / 2, 1.8, d + 2.2)); L.append(rbox((w, .7, 1.2), .3, W).at(w / 2, 4.0, d + 2.0))
    for x in (0, w - .8): u = rbox((.8, 77, d), .1, W, 1, (1, 4, 1)).at(x + .4, 63.5, d / 2); L.append(u)
    for x in (.62, w - .62): L.append(rbox((1.24, 76.4, 1.0), .22, W, 1, (1, 4, 1)).at(x, 63.7, d + .2)); L.append(sweep([(x, 26, d + .72), (x, 101, d + .72)], .22, W, 5, caps="flat"))
    f = front(1.3, 5, 14.9, 23.4, d + 2, 2.2, W, 1.1, .6, 1.4); L += [f, twin(f, 13.8)]; kn = lathe([(0, 0), (.6, 0), (.35, .4), (.35, .9), (.75, 1.3), (.8, 1.7), (.5, 2.1), (0, 2.2)], BR, 12, soft=1).at(13.4, 15, d + 3, rx=90); L += [kn, twin(kn, 3.4)]
    def worn(c, C, R, M, H): k = step(c.n[:, 1], .6, .9) * step(fbm(c.p * (.25, 1, .4), 3, 5), -.1, .4) * .35; return mix(C, (176, 160, 140), k), R + .2 * k, M, H        # dust
    for s in range(1, 6): y = 25.4 + s * 12.7; L.append(rbox((w - 1.6, 1, d - 1.2), .32, W.also(worn), 1, (3, 1, 2)).at(w / 2, y - .5, 1 + (d - 1.4) / 2))
    m = mould(arcs((d - .4, 99.6), (d + .5, 99.8), ("i", d + 1.9, 102.0), (d + 2.2, 102.2), ("o", d + 3.0, 103.2), (d + 3.0, 104.2), (d + 2.6, 104.8), (0, 104.8)), 0, w, W, 0, False); L.append(m); L.append(rbox((w, 1.6, d), .1, WD).at(w / 2, 102.6, d / 2)); q = rbox((w - 2.4, 2.4, .8), .2, W).at(w / 2, 100.8, d - .3); L.append(q); return L

def standing(w, h, d, rgb, seed, kind):
    """one book on its foot, back towards +z, middle of the foot at the origin"""
    base = leather(rgb, .4, .9, .5) if kind % 3 else cloth(rgb, .9, tuple(v * .8 for v in rgb), 5, .85)
    def deco(c, C, R, M, H):
        x, y, z = c.l[:, 0], c.l[:, 1], c.l[:, 2]; top = c.n[:, 1] > .7; pages = top & (np.abs(x) < w / 2 - .22) & (z < d - .62); front_ = z > d - .75; k = y / h
        lines = sum(step(np.abs(k - a), .009, .004) for a in ((.08, .11, .9, .93) if kind % 2 else (.14, .3, .72, .88))); lab = front_ & (k > .56) & (k < .8) & (np.abs(x) < w * .43); word = lab & (np.abs(x) < w * .3) & (np.abs((k * 38) % 1 - .5) < .22) & (k > .6) & (k < .77) & (noise(np.stack([np.floor(k * 38), x * 5, k * 0 + seed], 1), 3) > -.35)
        if kind % 3 == 1: C = mix(C, np.asarray(rgb, F) * .45, lab * .9)
        g = front_ * np.clip(lines + word, 0, 1) * step(fbm(c.p * 1.5, 3, seed), -.5, -.25); C = mix(C, GILT if kind % 4 else (226, 214, 184), g * .92); rib = np.abs((x * 9 + .25 * noise(c.l * (.8, 0, .5), 2)) % 1 - .5) * 2; C = np.where(pages[:, None], np.array((214, 196, 156), F) * (.72 + .3 * rib)[:, None], C); wear = step(np.minimum(k, 1 - k), .03, .0) * front_ * .5; C = mix(C, np.asarray(rgb, F) * .4 + 120, wear); return C, np.where(pages, .95, np.where(g > .5, .34, R)), M, np.where(pages, H - .16 + .03 * rib, H)
    b = min(w * .42, .75); a = np.linspace(math.pi, 0, 7); o = [(w / 2, 0), (-w / 2, 0), (-w / 2, -(d - b * .9))] + [(w / 2 * math.cos(t), -(d - b * .9 + b * math.sin(t))) for t in a[1:-1]] + [(w / 2, -(d - b * .9))]
    p = plate(o[::-1], h, .12, base.also(deco), 1); p.v = np.column_stack([p.v[:, 0], p.v[:, 2] + h / 2, -p.v[:, 1]]); p.l = p.v.copy(); p.seed = seed; q = p.copy(); side = lambda c: (np.abs(c[:, 0]) > w / 2 - .05) | (c[:, 2] < .05); p.drop(side); q.drop(lambda c: ~side(c)); p.solid = q.solid = False; L = [p.set(den=2.0), q.set(den=.55)]
    if kind % 3 == 1:
        for k in (.2, .42, .62, .84): q = sweep([(w / 2 * 1.02 * math.cos(t), h * k, d - b * .9 + b * 1.06 * math.sin(t)) for t in np.linspace(2.9, .24, 5)], .13, base, 4, caps="flat"); q.e = np.full(len(q.v), .5); L.append(q)
    return L

INK = [(118, 44, 38), (52, 74, 112), (58, 92, 72), (166, 124, 62), (98, 62, 42), (204, 186, 146), (138, 68, 38), (84, 68, 100), (72, 76, 82), (118, 44, 38), (84, 102, 76), (178, 152, 104)]
def row(wide, seed):
    r = np.random.default_rng(seed); L = [floor(), wall(-30, 0, -12, 60, 20, -.1), wall(-3, 0, 0, -.4, 12, 10), wall(wide + .4, 0, 0, wide + 3, 12, 10), wall(-3, 11.8, 0, wide + 3, 13, 11)]; x, i = 0.0, 0; last = None
    while x < wide - 1.3:
        w = min(r.uniform(1.6, 3.5), wide - x); h, d = 10.6 * r.uniform(.72, .97), 9.4 * r.uniform(.8, .96); c = INK[int(r.integers(len(INK)))]; c = INK[(INK.index(c) + 1) % len(INK)] if c == last else c; last = c; lean = i > 3 and r.random() < .3 and x < wide - 6
        if lean: q = standing(1.8, h * .93, d, c, seed + i, i); [p.at(x + 1.5, .1, 0, rz=11 + 0) for p in q]; [setattr(p, "v", p.v + (h * .19, .18, 0)) for p in q]; x += 1.8 + h * .2
        else: q = standing(w - .1, h, d, c, seed + i, int(r.integers(12))); [p.at(x + w / 2, 0, 0) for p in q]; x += w
        L += q; i += 1
    return L

def volumes(rgb, seed):
    L = [floor(), wall(-30, 0, -12, 60, 20, -.1), wall(-3, 0, 0, -.4, 12, 10), wall(22.4, 0, 0, 25, 12, 10)]; one = [standing(2.7, 10, 8.6, rgb, seed + i, 1) for i in range(3)]; x = 0
    for i in range(8):
        if i == 5: x += .0
        src = one[i % 3]; X = 1.4 + i * 2.75
        L += [p.at(X, 0, 0) for p in src] if i < 3 else [twin(p, X - 1.4 - (i % 3) * 2.75) for p in src]
    return L

def pile(spec, seed):
    L, y = [floor()], 0
    for i, (w, h, d, c, r, turn) in enumerate(spec):
        for q in lying(w, h, d, c, GILT, seed + i, .05 if i == len(spec) - 1 else 0):
            q.v = q.v @ rot(0, turn).T; L.append(q.at(0, y, 0, ry=r))
        y += h
    return L

def ledge():
    g, gd, ok = painted((74, 102, 88), 2, .5, .45), painted((66, 92, 80), 2, .5, .45), wood((166, 114, 68), 3, .4, .8); w = 23.2; L = [floor(), wall(-30, 0, -4, 60, 60, 0), wall(-20, 0, 0, -.02, 30, 16), wall(w + .02, 0, 0, w + 20, 30, 16)]
    L.append(span(0, 0, 0, w, 28.4, 16.6, .05, gd)); L.append(front(.6, 5, w - .6, 27.6, 16.6, 3, g, 1.2, .7, 1.6)); L.append(rbox((w, 1.6, 18), .55, ok, 2, (4, 1, 2)).at(w / 2, 29.2, 9)); L.append(mould(arcs((16.7, 26.6), ("i", 17.5, 28.2), (17.5, 28.5)), 0, w, g, 0, False)); L.append(rbox((w, 3.8, 1.2), .3, g).at(w / 2, 1.9, 17.1)); L.append(lathe([(0, 0), (.6, 0), (.35, .4), (.35, .9), (.75, 1.3), (.8, 1.7), (.5, 2.1), (0, 2.2)], BR, 12, soft=1).at(w / 2, 25.8 - .7, 17.6, rx=90)); return L

OX, GR = (124, 46, 40), (56, 88, 74)
THINGS = dict(bay=bay, row1=lambda: row(24, 11), row2=lambda: row(24, 47), row3=lambda: row(13, 5), oxblood=lambda: volumes(OX, 7), green=lambda: volumes(GR, 23),
              pile3=lambda: pile([(15, 2.8, 11, INK[1], 5, 90), (14, 2.4, 10, INK[0], -7, 90), (13.2, 2.6, 9.4, INK[3], 4, 90)], 2), pile2=lambda: pile([(10, 2.6, 8, INK[2], 5, 90), (9.2, 2.3, 7.4, INK[6], -6, 90)], 7), ledge=ledge)
