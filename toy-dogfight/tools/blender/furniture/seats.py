"""The chesterfield (with the knitted throw) and the reading chair (with its cushion). Frame: middle on the floor, looking along -z;
client/House/Living.luau, sofa()."""
from geo import *
from paint import *
SIZE, REACH, METAL = 1024, 9, False
OUT = 60
WAL = wood((112, 70, 46), 3, .4, .6)

def chesterfield(w, lift, seats, hide, seam, dense=1.0):
    d, h, y = 36.0, w / 2, lift; L = [floor()]; arm = 8.6
    # turned legs with a brass foot
    k = lift; leg = lathe([(0, .9), (.9, .9), (1.1, 1.6), (1.0, k * .28), (1.5, k * .32), (1.6, k * .36), (1.15, k * .4), (1.5, k * .52), (2.3, k * .66), (2.35, k * .74), (1.7, k * .8), (1.8, k * .84), (2.4, k * .87), (2.5, k), (0, k)], WAL, 14).at(-h + 5, 0, -d / 2 + 4)
    foot = ball((1.35, .95, 1.35), enamel((176, 132, 66), 2, .34), 12, 8).at(-h + 5, .92, -d / 2 + 4)
    L += [leg, foot] + [twin(q, x, 0, z) for q in (leg, foot) for x, z in ((w - 10, 0), (0, d - 8), (w - 10, d - 8))]
    L.append(rbox((w - 1.2, 1.5, d - 1.2), .5, WAL, 1).at(0, y + .1, 0)); L.append(rbox((w - 1.8, 7.0, d - 1.8), 1.3, hide, 2, (8, 1, 3)).at(0, y + 4.1, 0).set(whole=True))
    # seat cushions, sat on for years
    sw = (w - arm * 2) / seats
    for i in range(seats):
        x = -h + arm + (i + .5) * sw; q = rbox((sw - .3, 6.6, d - 10.6), 2.3, hide, 2, (7, 1, 6)); c = q.v.copy(); top = c[:, 1] > 0; u, v = c[:, 0] / (sw / 2), c[:, 2] / ((d - 10.6) / 2)
        c[:, 1] += np.where(top, 1.5 * (1 - np.abs(u).clip(0, 1) ** 2.6) * (1 - np.abs(v).clip(0, 1) ** 2.6) - .9 * np.exp(-((u - .15 * (i - 1)) ** 2 + (v - .15) ** 2) / .16), 0); c[:, 2] -= .9 * (1 - np.abs(u).clip(0, 1) ** 2.4) * (v < -.6) * (1 - np.abs(c[:, 1] / 3.6).clip(0, 1) ** 2); q.v = c; q.at(x, y + 9.9, -d / 2 + 2.0 + (d - 10.6) / 2 - .2); q.seed = 5 + i * 9
        L.append(q); e = [(x + a * (sw / 2 - 1.2), y + 12.55 + .0, -d / 2 + b) for a, b in ((-1, 2.4), (-.5, 1.75), (0, 1.5), (.5, 1.75), (1, 2.4))]; L.append(sweep(e, .27, seam, 6, smooth=3)); L.append(sweep([(a, y + 7.3, b) for a, _, b in e], .27, seam, 6, smooth=3))
    # the back, buttoned deep
    bw = h - arm + .8; rows = [(y + 15.4, 0), (y + 20.8, 1)]; step_ = 8.0 if w > 60 else 7.0; n = int((2 * bw - 3) / step_); knots = [((c - (n - 1 - r) / 2) * step_, yy) for yy, r in rows for c in range(n - r)]
    def dent(x, yy):
        f = np.zeros(len(x)); lines = np.zeros(len(x)); K = np.array(knots); q = np.hypot(x[:, None] - K[:, 0], yy[:, None] - K[:, 1]); near = q.min(1); f = 1.9 * np.exp(-(near / 1.35) ** 1.5) + .95 * np.exp(-(near / 3.4) ** 2)
        # folds between the buttons, and up and down from them
        for (x0, y0) in knots:
            for (x1, y1) in knots:
                if y1 > y0 and abs(abs(x1 - x0) - step_ / 2) < .1: D = np.array([x1 - x0, y1 - y0]); t = np.clip(((x - x0) * D[0] + (yy - y0) * D[1]) / (D @ D), 0, 1); lines = np.maximum(lines, np.exp(-(np.hypot(x - x0 - D[0] * t, yy - y0 - D[1] * t) / .55) ** 1.4))
            lo, hi = (y + 11.5, y0) if y0 == rows[0][0] else (y0, y + 25); t = np.clip(yy, lo, hi); lines = np.maximum(lines, np.exp(-(np.hypot(x - x0, yy - t) / .5) ** 1.4))
        return f, lines
    def fold(c, C, R, M, H): f, g = dent(c.p[:, 0], c.p[:, 1]); a = np.clip(g * .55 + f * .22, 0, 1); return C * (1 - .55 * a)[:, None], R, M, H - .55 * g
    def pad(u, v): x = (v - .5) * 2 * (h - 2.4); yy = y + 11.5 + u * 13.8; f, g = dent(x, yy); return np.stack([x, yy, d / 2 - 11.2 - 1.3 * np.sin(u * math.pi) ** .6 + f + .25 * g + (u - .5) * 1.6 + 2.4 * np.clip((u - .86) / .14, 0, 1) ** 2], 1)
    q = sheet(pad, 14, 60 if w > 60 else 24, hide.also(fold), 0, (14, w - 5)); q.l = q.v[:, [0, 1, 2]].copy(); L.append(q.set(den=1.25 * dense)); bt = ball((.62, .62, .34), hide, 8, 5).at(knots[0][0], knots[0][1], d / 2 - 11.0); L.append(bt); L += [twin(bt, a - knots[0][0], b - knots[0][1], (b - knots[0][1]) * .11) for a, b in knots[1:]]
    # one section for back and arms: up the outside, over the roll. The back
    def scroll(cx, cy, r, foot_y, inner, outer, n=14): a = np.linspace(math.radians(-38), math.radians(222), n); return [(outer, foot_y), ] + [(cx + r * math.cos(t), cy + r * math.sin(t)) for t in a] + [(inner, foot_y)]
    yb = y + 26.4; sec = scroll(d / 2 - 5, yb, 5, y + 5, d / 2 - 10.2, d / 2 - 1.4); b = plate(sec, w - 3, .9, hide, 2); b.v = np.column_stack([b.v[:, 2], b.v[:, 1], b.v[:, 0]]); b.f = b.f[:, ::-1]; b.l = b.v.copy(); L.append(bend(b, 10))
    L.append(sweep([(-bw, y + 21.7 + 1.2, d / 2 - 9.7), (bw, y + 21.7 + 1.2, d / 2 - 9.7)], .3, seam, 6))
    # the arms: a roll, a pleated face with a rosette, tacks
    cx, cy, r = h - 4.6, y + 20, 4.6; so = [(h - 1.0, y + 1.2), (h - 1.0, y + 14.0)] + [(cx + r * math.cos(t), cy + r * math.sin(t)) for t in np.linspace(math.radians(-32), math.radians(214), 16)] + [(h - 8.4, y + 14.5), (h - 8.4, y + 1.2)]
    def pleat(c, C, R, M, H):
        x, yy = np.abs(c.p[:, 0]) - cx, c.p[:, 1] - cy; r_, a = np.hypot(x, yy), np.arctan2(yy, x); f = (c.n[:, 2] < -.6) & (r_ < r - .55); g = np.abs(np.sin(a * 11)) * f * step(r_, .5, 1.6); inn = f & (r_ > r - .85); return C * (1 - .42 * (1 - g) * f * .8)[:, None], R, M, H + .22 * g - .25 * inn
    face = hide.also(pleat); a1 = plate(so, d - 3.2, .75, face, 2).at(0, 0, 0); a1.l = a1.v[:, [2, 1, 0]].copy(); a1 = bend(a1, 5, axis=2); L.append(a1.set(den=1.1)); L.append(twin(a1, flip=0))
    out_ = [(x, yy, -d / 2 + 1.55) for x, yy in so[1:-1]]; out_ = [(h - 1.0, y + 1.6, -d / 2 + 1.55)] + out_ + [(h - 8.4, y + 1.6, -d / 2 + 1.55)]; p1 = sweep(out_, .28, seam, 6, up=(0, 0, 1)); L += [p1, twin(p1, flip=0)]
    ros = ball((.85, .85, .5), enamel((176, 132, 66), 2, .34), 12, 7).at(cx, cy, -d / 2 + 1.3); L += [ros, twin(ros, flip=0)]; tack = ball((.36, .36, .3), enamel((176, 132, 66), 1, .34), 7, 4).at(h - 2.0, y + 13.2, -d / 2 + 1.5); L.append(tack); L += [twin(tack, dx, -dy, 0) for dx, dy in [(0, 2.3 * i) for i in range(1, 6)] + [(-5.4, 2.3 * i) for i in range(6)]]; L += [twin(tack, dx - w + 9.4 * 0, -dy, 0) for dx, dy in [(4.0 + 0, 2.3 * i) for i in range(6)] + [(9.4, 2.3 * i) for i in range(6)]]
    return L

def bend(p, n, axis=0):
    """cut long flat sides so that shade and light can change along them"""
    return p

def sofa():
    hide, seam = leather((150, 82, 46), .85, .8, .44), leather((96, 50, 30), .8, .3, .5); L = chesterfield(112, 18.8, 3, hide, seam)
    # grandmother's throw over the left arm, with a fringe
    a, b = (216, 206, 184), (138, 166, 156); knit = cloth(a, 1.1, b, 3.0, .97, stripes=lambda l: step(np.sin(l[:, 0] * 2 * math.pi / 6), -.15, .15))
    def fn(u, v):
        z = -14.4 + 22 * u + .5 * np.sin(v * 7 + 1); s = v * 38; cx, cy, r = -51.4, 38.8, 5.05; arc = r * math.radians(236); up = 17.0; t = np.clip((s - 3.5) / arc, 0, 1); ang = math.radians(28) + t * math.radians(172); q = np.maximum(s - 3.5 - arc * .73, 0)
        ang = math.radians(20) + np.clip((s - 3) / r, 0, math.radians(165)); x = cx + r * np.cos(ang); y = cy + r * np.sin(ang); a_ = np.maximum(3 - s, 0); d_ = np.maximum(s - 3 - r * math.radians(165), 0); wave = np.sin(z * .9) * .28 + np.sin(z * .43 + 1) * .3; x = x + a_ * .3 - np.minimum(d_, 2) * .12 - wave * np.clip(d_ / 6, 0, 1); y = y - a_ * .95 - d_ * .985; return np.stack([x, y + .12 * np.sin(z * 1.7), z], 1)
    L.append(sheet(fn, 16, 26, knit, .35, (22, 38)).set(den=1.1)); end = fn(np.linspace(.01, .99, 20), np.full(20, .995)); f0 = sweep([tuple(end[0] + (0, .2, 0)), tuple(end[0] + (-.05, -1.1, .1)), tuple(end[0] + (.0, -2.0, -.05))], [.2, .26, .12], cloth(a, .5), 5, caps="flat"); L.append(f0); L += [twin(f0, *(q - end[0])) for q in end[1:]]
    return L

def armchair():
    hide, seam = velvet((148, 104, 62), 1.6), velvet((98, 66, 40), 1); L = chesterfield(46, 7, 1, hide, seam, 1.0); R = rot(-18, 0, math.degrees(.1)); lin = cloth((214, 204, 184), .9, (190, 176, 150), 4, .95, stripes=lambda l: step(np.abs(np.abs(l[:, 1]) - 4.4), .35, .2) * .7 + step(np.abs(np.abs(l[:, 1]) - 3.6), .15, .08) * .7)
    q = rbox((13, 13, 2.4), 1.1, lin, 1, (8, 8, 1)); c = q.v; u, v = (np.abs(c[:, i] / 6.5).clip(0, 1) for i in (0, 1)); c[:, 2] *= 1 + 1.6 * (1 - u ** 2.4) * (1 - v ** 2.4); c[:, 0] *= 1 - .09 * (1 - v ** 2) * u ** 3; c[:, 1] *= 1 - .09 * (1 - u ** 2) * v ** 3; c[:, 2] += .2 * noise(c * .35, 2); q.l = q.v.copy()
    L.append(q.at(0, 26, 3, R=R)); o = round_poly([(-6.3, -6.3), (6.3, -6.3), (6.3, 6.3), (-6.3, 6.3)], .8, 2); o = np.array([(x * (1 - .085 * (1 - (y / 6.3) ** 2) * (abs(x) > 5.9)), y * (1 - .085 * (1 - (x / 6.3) ** 2) * (abs(y) > 5.9)), 0) for x, y in np.array([p for i in range(len(o)) for p in (o[i], (o[i] + o[(i + 1) % len(o)]) / 2)])]); L.append(sweep(o, .22, cloth((150, 112, 74), .5), 5, up=(0, 0, 1), closed=True).at(0, 26, 3, R=R)); return L

THINGS = dict(sofa=sofa, armchair=armchair)
