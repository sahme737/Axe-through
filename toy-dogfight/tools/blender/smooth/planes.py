"""The propeller planes and the saucer as sculpted models, on the measures of src/shared/PlaneModel.luau (BUILDERS), so that hats, paints,
stickers, guns and hit sizes stay where they are. figure(name) gives what rook.py gives; every piece is in the space of the plane.
A piece has one mesh for each colour the player can change ("wingL:Team", "wingL:Paint"); all else is in the pictures. In the Color
picture the alpha says how much of the player's colour is covered: 0 bare paint, 1 metal, rubber, leather."""
from sdf import *
import pilots as PL
V = lambda *a: np.array(a, float)
def swap(p): return p[:, [0, 2, 1]]                                                      # so that loft runs along the plane
def rod(p, a, b, w, r=None):                                                              # a round bar with soft ends, `w` thick
    a, b = V(*a), V(*b); return cone(p, a, b, w / 2) if r is None else smax(cone(p, a, b, w / 2), 0 * p[:, 0] - 9, .01)
def discz(p, c, dia, wide, r=.04): return drum(p, c, dia / 2, wide / 2, min(r, wide * .45), axis=2)
def discy(p, c, dia, high, r=.04): return drum(p, c, dia / 2, high / 2, min(r, high * .45), axis=1)
def discx(p, c, dia, wide, r=.04): return drum(p, c, dia / 2, wide / 2, min(r, wide * .45), axis=0)
def ball(p, size, c, R=None): return ell(p, c, V(*size) / 2, R)
def pipe(p, a, b, w, wall=.25):
    """an open tube: a barrel, an exhaust"""
    a, b = V(*a), V(*b); u = (b - a) / np.linalg.norm(b - a); L = np.linalg.norm(b - a); q = p - a.astype(F); h = q @ u.astype(F); r = np.sqrt(np.clip((q * q).sum(1) - h * h, 0, None))
    d = np.maximum(r - w / 2, np.maximum(-h, h - L)); d = smax(r - w / 2, np.maximum(-h, h - L), w * .12); return cut(d, np.maximum(r - w / 2 * (1 - wall), L - w * 1.2 - h), w * .05)

class Wing:
    """an aerofoil where PlaneModel's wing() puts its slabs"""
    def __init__(s, side, root, span, rootZ, tipZ, thick, rise, tipAt, camber, **k):
        s.side, s.root, s.span, s.rz, s.tz, s.t, s.rise, s.cut, s.camber = side, root, span, rootZ, tipZ, thick, math.radians(rise), span * tipAt, camber; s.gun = k.get("gun"); s.tag = k.get("tag")
    def uv(s, p):
        x = p[:, 0] * s.side - s.root[0]; y = p[:, 1] - s.root[1]; c, n = math.cos(s.rise), math.sin(s.rise); u, h, z = x * c + y * n, y * c - x * n, p[:, 2]
        f = np.clip(u, 0, s.span) / s.span; l, t = s.rz[0] + (s.tz[0] - s.rz[0]) * f, s.rz[1] + (s.tz[1] - s.rz[1]) * f; w = (s.tz[1] - s.tz[0]) * .475 + .1; k = np.clip((u - s.span) / w, 0, 1.2)
        r = np.sqrt(np.clip(1 - k * k, .0004, 1)); m = l + (t - l) * .46; l, t = m + (l - m) * r, m + (t - m) * r; return u, h, z, l, t, r, u - s.span - w
    def __call__(s, p, grow=0):
        u, h, z, l, t, r, end = s.uv(p); g = (z - l) / (t - l); f = np.clip(g, 0, 1); tt = s.t * (.35 + .65 * r)
        nose = np.sqrt(np.clip(1 - (1 - np.clip(f / .16, 0, 1)) ** 2, 0, 1)); half = tt * .5 * (1.02 - f) ** .85 * nose + .018; mid = -tt * .46 * f
        d = np.maximum(np.abs(h - mid) - half, np.maximum(np.maximum(l - z, z - t), np.maximum(end, -u - (.3 if s.root[0] < .9 else .6))))
        if s.camber > 0:
            bu, br = s.cut * .42, s.cut * .62; zc = (l + t) / 2 - (t - l) * .06; q = np.stack([(u - bu) / br, (h - mid * 1.0) / (s.camber * .97 + .0), (z - zc) / ((t - l) * .45)], 1); k0 = np.sqrt((q * q).sum(1)); d = smin(d, (k0 - 1) * s.camber * .9, .10)
        return d * .85
    def under(s, p):
        u, h, z, l, t, r, end = s.uv(p); f = (z - l) / (t - l); mid = -s.t * .46 * np.clip(f, 0, 1); m = np.maximum(np.maximum(.03 - u, u - s.span * .9), np.maximum(l + .10 - z, z - t + .09))
        return smax(np.maximum(s(p) - .012, h - mid + .01), m, .02)
    def lines(s, p):
        """distance to the nearest gap between its plates; the flap is one of them"""
        u, h, z, l, t, r, end = s.uv(p); f = (z - l) / (t - l); L = t - l; d = np.full(len(p), 9, F); on = (u > .1) & (u < s.span + .1)
        for a in (.33, .62, .90): d = np.minimum(d, np.abs(u - s.span * a) + 9 * ~((f > .05) & (f < .985)))
        d = np.minimum(d, np.abs(f - .24) * L + 9 * ~on); flap = np.maximum(np.maximum(s.span * .40 - u, u - s.span * .93), .74 - f); d = np.minimum(d, np.abs(flap * np.where(np.abs(.74 - f) * L < .1, L, 1)) + 9 * (f > .99)); return d
    def rivets(s, p):
        u, h, z, l, t, r, end = s.uv(p); f = (z - l) / (t - l); step_ = .13; a = u / step_; best = np.full(len(p), 9, F)
        for g in (.21, .27): best = np.minimum(best, np.sqrt(((a - np.round(a)) * step_) ** 2 + ((f - g) * (t - l)) ** 2) + 9 * ((u < .1) | (u > s.span)))
        return best
    def stripe(s, p):
        u, h, z, l, t, r, end = s.uv(p); return np.abs(u - (s.cut + .3) + (z - (l + t) / 2) * math.tan(math.radians(-16)) * -1) - .2
    def pt(s, u, z, lift=0):
        c, n = math.cos(s.rise), math.sin(s.rise); return V(s.side * (s.root[0] + u * c - lift * n), s.root[1] + u * n + lift * c, z)
    def barrel(s, p):
        l = s.rz[0] + (s.tz[0] - s.rz[0]) * s.gun / s.span; return np.minimum(pipe(p, s.pt(s.gun, l + .4, -.02), s.pt(s.gun, l - .55, -.02), .17, .35), np.minimum(cone(p, s.pt(s.gun, l + .5, -.02), s.pt(s.gun, l - .02, -.02), .13, .125), pipe(p, s.pt(s.gun, l - .40, -.02), s.pt(s.gun, l - .57, -.02), .22, .5)))
def ell_rings(c, size, at):
    """plate gaps round a body, one at each z"""
    def f(p): return np.min([np.abs(p[:, 2] - z) for z in at], axis=0).astype(F)
    return f
def ring_rivets(p, c, zs, n):
    a = np.arctan2(p[:, 0] - c[0], p[:, 1] - c[1]) / (2 * np.pi) * n; r = np.sqrt((p[:, 0] - c[0]) ** 2 + (p[:, 1] - c[1]) ** 2); return np.min([np.sqrt(((a - np.round(a)) * 2 * np.pi / n * r) ** 2 + (p[:, 2] - z) ** 2) for z in zs], axis=0).astype(F)

def wheel(p, c, size, wide):
    x, y, z = c; tyre = ring(p, c, size / 2 - wide * .52, wide * .52, axis=0, sq=(1, 1)); q = local(p, c); r = np.sqrt(q[:, 1] ** 2 + q[:, 2] ** 2); a = np.arctan2(q[:, 1], q[:, 2])
    tyre = tyre + .012 * (np.cos(a * 34) > .55) * (r > size / 2 - wide * .38); return tyre
def hub(p, c, size, wide):
    d = discx(p, c, size * .62, wide * 1.02, .05); q = local(p, c); r = np.sqrt(q[:, 1] ** 2 + q[:, 2] ** 2); a = np.arctan2(q[:, 1], q[:, 2])
    side = .10 * step(-r, -size * .27, -size * .10); d = smin(d, discx(p, c, size * .2, wide * 1.35, .04), .05)
    for i in range(5): t = i / 5 * 2 * np.pi; d = cut(d, np.sqrt((q[:, 1] - math.sin(t) * size * .2) ** 2 + (q[:, 2] - math.cos(t) * size * .2) ** 2) - size * .042, .015)
    return d
def leg(p, a, b, w):
    a, b = V(*a), V(*b); m = a + (b - a) * .55; d = cone(p, a, m, w * .62, w * .58); return melt([d, cone(p, m, b, w * .40), ring(p, m, w * .52, w * .12)], .02)

def peg(x, y, z, s):
    """the pilot who flies without a face from outside: the young one's head and shoulders"""
    fig = PL.figure("young"); k = .72 * s; o = V(x, y - .66 * k + .03, z + .03); H, T, G = fig["PIECES"]["head"], fig["PIECES"]["torso"], fig["PIECES"]["goggles"]; R = rot(2, 0, 0); g = V(0, .66, 0) + V(0, .06, -.56); out, paint, height = {}, {}, {}
    def inside(p): return ((p - o.astype(F)) / k).astype(F)
    for src, tag, un in ((H, "h", inside), ({m: T[m] for m in ("jacket", "fleece", "scarf")}, "t", inside), (G, "g", lambda p: local(inside(p), g, R))):
        for m, fn in src.items():
            def f(p, fn=fn, un=un, tag=tag):
                far = np.sqrt(((p - o.astype(F) - V(0, .35 * k, 0).astype(F)) ** 2).sum(1)) - 1.5 * k; d = far + .25; n = far < .25
                if n.any(): d[n] = fn(un(p[n])) * k
                if tag == "t": d = np.maximum(d, o[1] - .62 * k - p[:, 1])
                return d
            out[tag + m] = f; paint[tag + m] = (lambda p, n, ao, e, m=m, un=un: fig["PAINT"][m](un(p), n, ao, e))
            if m in fig["HEIGHT"]: height[tag + m] = (lambda p, m=m, un=un: fig["HEIGHT"][m](un(p)) * k)
    return out, paint, height

# ---- the planes: { piece: { material: shape } }, wings, where the plates meet -----------------------------
def base(p, size, c, seam, z0, z1):
    """the body: the painted front shell over the longer team body, melted into one (PlaneModel hull())"""
    size = V(*size); c = V(*c); front = V(size[0] * 1.06, size[1] * 1.06, size[2] * .62); fc = c - V(0, 0, size[2] * (.5 - .31)); return smin(ell(p, c, size / 2), ell(p, fc, front / 2), .10)
WHO = {}
def plane(fn): WHO[fn.__name__] = fn; return fn

def split(shape, seam, add=None, addt=None):
    """one body, two colours: painted in front of the seam, the team's behind it; a steel band over the joint"""
    paint = lambda p: smax(shape(p), p[:, 2] - seam, .012); team = lambda p: smax(shape(p) + .006, seam - .05 - p[:, 2], .012); bandd = lambda p: smax(shape(p) - .035, np.abs(p[:, 2] - seam) - .075, .02)
    return paint, team, bandd

@plane
def sprout():
    W = dict(root=(.55, -.42), span=3.25, rootZ=(-1.3, .75), tipZ=(-1.25, .65), thick=.3, rise=6, tipAt=.72, camber=.24, gun=1.35)
    body = lambda p: melt([base(p, (2.05, 2.05, 7), (0, 0, .5), 0, 0, 0), ball(p, (1.5, 1.2, 4.6), (0, -.5, -.4)), ball(p, (.5, 1.1, 3.0), (0, .45, 2.5))], .22)
    cowl = lambda p: cut(smin(discz(p, (0, 0, -2.0), 2.14, 1.25, .1), ball(p, (2.14, 2.14, 1.25), (0, 0, -2.6)), .08), discz(p, (0, 0, -3.35), 1.16, 1.3, .1), .06)
    tail = lambda p: melt([fin(p, (0, 1.95, 3.75), (0, .1, 3.35), 1.45, 1.0, .26), plank(p, 3.5, 1.3, .22, (0, .2, 3.35)), ball(p, (.5, .5, 1.6), (0, .15, 3.35))], .14)
    return dict(W=[W], body=body, seam=-.045, cowl=cowl, cowltint="Team", cowlback=-1.36, intake=(0, 0, -3.0, .52), tail=tail, stripes=(.42, 1.0, 3.45), exhaust=[((s * .72, -.72, -1.9), (s * .90, -.98, -.75), .24) for s in (-1, 1)],
                wheels=[(s * 1.48, -1.8, -1.2, 1.15, .42) for s in (-1, 1)], legs=[((s * 1.05, -.42, -.9), (s * 1.42, -1.8, -1.2), .19) for s in (-1, 1)] + [((0, -.3, 3.2), (0, -.8, 3.5), .13)], tailwheel=(0, -.85, 3.5, .46, .2),
                tub=((0, .78, -.1), 1.2, .5), peg=(0, 1.28, 0, 1.0), hoop=((0, .98, -.1), (1.35, 1.6, 2.1)), rings=(-.6, .75, 1.55, 2.4), hull=((0, 0), 26), BIG=1)
@plane
def dart():
    W = dict(root=(.35, -.12), span=3.25, rootZ=(-1.25, .75), tipZ=(.05, .85), thick=.22, rise=3, tipAt=.68, camber=.16, gun=.95)
    body = lambda p: melt([base(p, (1.35, 1.35, 8), (0, 0, .3), 0, 0, 0), ball(p, (1.0, .85, 5), (0, -.3, -.7)), ball(p, (.62, .9, 3.4), (0, .55, 1.35))], .16)
    cowl = lambda p: smax(smin(ball(p, (1.36, 1.36, 3.9), (0, 0, -1.95)), discz(p, (0, 0, -3.0), 1.1, .6, .08), .15), np.maximum(-3.35 - p[:, 2], p[:, 2] + .85), .04)
    def tail(p):
        d = ball(p, (.9, .9, 1.7), (0, .05, 3.6))
        for s in (-1, 1): q = local(p, (s * .75, .85, 3.45), rot(0, 0, s * -40)); d = smin(d, fin(q, (0, 1.35, .35), (0, -1.1, -.05), 1.25, .8, .2), .12)
        return d
    return dict(W=[W], body=body, seam=-.32, cowl=cowl, cowltint="Paint", cowlback=-1.95, tail=tail, stripes=None, exhaust=[((s * .44, .24, -2.1), (s * .78, .26, -1.35), .22) for s in (-1, 1)], scoops=[(s * .55, -.32, -2.2, .34, .5, 1.0) for s in (-1, 1)], nosering=(0, 0, -3.12, 1.14, .46),
                wheels=[(s * 1.0, -1.65, -.7, .72, .24) for s in (-1, 1)], spats=[(s * 1.0, -1.45, -.6) for s in (-1, 1)], legs=[((s * .55, -.25, -.5), (s * .97, -1.4, -.7), .2) for s in (-1, 1)] + [((0, -.2, 3.4), (0, -.45, 3.6), .1)], tailwheel=(0, -.45, 3.6, .36, .16),
                tub=((0, .45, .05), .8, .4), peg=(0, .82, .05, .72), hoop=((0, .6, -.05), (.92, 1.05, 2.3)), hoopz=.35, rings=(-.9, .55, 1.4, 2.4), hull=((0, 0), 18), vtail=1)
@plane
def bumble():
    W = dict(root=(1.0, -.1), span=2.7, rootZ=(-1.5, 1.1), tipZ=(-1.4, 1.0), thick=.52, rise=4, tipAt=.62, camber=.3, gun=1.0)
    body = lambda p: melt([base(p, (3.1, 3.1, 7), (0, .1, .6), 0, 0, 0)], .1)
    cowl = lambda p: cut(smin(discz(p, (0, .1, -2.1), 3.0, .95, .08), smin(discz(p, (0, .1, -2.72), 3.06, .42, .19), ring(p, (0, .1, -2.78), 1.36, .17, axis=2), .05), .05), discz(p, (0, .1, -3.0), 2.42, 1.3, .1), .05)
    def tail(p):
        d = melt([plank(p, 4.6, 1.4, .32, (0, .5, 3.6)), ball(p, (.9, .9, 1.4), (0, .4, 3.85))], .15)
        for s in (-1, 1): d = smin(d, ball(p, (.34, 2.0, 1.75), (s * 2.1, .72, 3.65)), .12)
        return d
    return dict(W=[W], body=body, seam=.06, cowl=cowl, cowltint="Paint", cowlback=-1.62, intake=(0, .1, -2.62, 1.2), radial=(0, .1, -2.86, 5, .42, 1.10, .42), tail=tail, stripes="twin", portholes=[(s * 1.47, .45, .1, .62) for s in (-1, 1)],
                wheels=[(s * 1.6, -2.0, -1.0, 1.5, .62) for s in (-1, 1)], legs=[((s * .95, -.8, -.75), (s * 1.5, -2.0, -1.0), .3) for s in (-1, 1)] + [((0, -.3, 3.1), (0, -.85, 3.3), .16)], tailwheel=(0, -.85, 3.3, .62, .3),
                tub=((0, 1.3, -.85), 1.5, .6), peg=(0, 1.85, -.75, 1.1), hoop=((0, 1.5, -.8), (1.7, 1.75, 2.0)), hoopz=-.75, rings=(-.75, .9, 1.7, 2.7), hull=((0, .1), 34), belt=1.35)
@plane
def loop():
    lo = dict(root=(.5, -.5), span=3.0, rootZ=(-.75, .85), tipZ=(-.75, .85), thick=.24, rise=4, tipAt=.7, camber=0, tag="low"); top = dict(root=(0, 1.75), span=3.75, rootZ=(-1.35, .35), tipZ=(-1.35, .35), thick=.24, rise=2, tipAt=.72, camber=0, gun=1.2)
    body = lambda p: melt([base(p, (1.75, 1.75, 7.2), (0, 0, .55), 0, 0, 0), ball(p, (1.1, .9, 2.8), (0, .55, 1.95))], .2)
    cowl = lambda p: cut(smin(discz(p, (0, 0, -1.75), 1.85, .9, .08), ball(p, (1.85, 1.85, 1.0), (0, 0, -2.18)), .08), discz(p, (0, 0, -2.75), 1.0, .9, .1), .06)
    tail = lambda p: melt([plank(p, 3.3, 1.35, .2, (0, .3, 3.5)), smax(discx(p, (0, .95, 3.65), 1.6, .2, .09), 0 * p[:, 0] - 9, .01), ball(p, (.4, .4, 1.6), (0, .3, 3.4))], .12)
    return dict(W=[top, lo], body=body, seam=-.02, cowl=cowl, cowltint="Paint", cowlback=-1.36, intake=(0, 0, -2.6, .5), heads=(0, 0, -2.05, 5, .7, 1.16, .34), tail=tail, stripes=(.36, .95, 3.65),
                wheels=[(s * 1.3, -1.85, -.9, 1.3, .26) for s in (-1, 1)], woodlegs=[((s * .45, -.7, z), (s * 1.15, -1.85, -.9), .15) for s in (-1, 1) for z in (-1.1, -.1)] + [((0, -.35, 3.2), (0, -.8, 3.8), .16)], axle=((-1.3, -1.85, -.9), (1.3, -1.85, -.9), .12), struts=1,
                rimtub=((0, .72, .55), 1.15, .42), tub=((0, .76, .55), .9, .42), peg=(0, 1.22, .6, 1.0), rings=(-.6, 1.3, 2.2), hull=((0, 0), 22))
@plane
def comet():
    W = dict(root=(.55, -.4), span=3.45, rootZ=(-1.1, 1.25), tipZ=(.35, 1.55), thick=.27, rise=5, tipAt=.68, camber=.22, gun=1.25)
    body = lambda p: melt([base(p, (1.85, 1.85, 7.4), (0, 0, 1.3), 0, 0, 0), ball(p, (.9, 1.3, 3.8), (0, .62, 2.9))], .2)
    cowl = lambda p: smin(discz(p, (0, 0, -2.0), 1.76, 3.0, .08), ball(p, (1.76, 1.76, 2.4), (0, 0, -3.45)), .10)
    def tail(p):
        d = fin(p, (0, 2.62, 4.95), (0, .3, 4.1), 1.9, .85, .24)
        for s in (-1, 1): q = local(p, (0, .28, 0), None); r = np.stack([(p[:, 1] - .28), p[:, 0] * s, p[:, 2]], 1); d = np.minimum(d, fin(r, (0, 1.9, 4.85), (0, .0, 4.15), 1.55, .7, .2))
        return smin(d, ball(p, (.5, .6, 1.8), (0, .3, 4.3)), .15)
    return dict(W=[W], body=body, seam=.727, cowl=cowl, cowltint="Paint", cowlback=-.60, bands=((0, 0, -3.5, 1.80, .18),), scoops=[(0, -.85, -2.3, .8, .7, 2.2)], tail=tail, stripes=(.30, 1.45, 4.68), exhaust=[((s * .6, .32, -2.9 + i * .78), (s * 1.18, .46, -2.42 + i * .78), .32) for s in (-1, 1) for i in range(3)],
                wheels=[(s * 1.4, -1.8, -.5, 1.1, .34) for s in (-1, 1)], legs=[((s * 1.2, -.4, .05), (s * 1.42, -1.8, -.5), .2) for s in (-1, 1)] + [((0, -.2, 4.1), (0, -.65, 4.3), .14)], doors=[(s * 1.62, -1.05, -.25) for s in (-1, 1)], tailwheel=(0, -.65, 4.3, .44, .2),
                tub=((0, .75, 1.6), 1.0, .5), peg=(0, 1.2, 1.65, .85), hoop=((0, .95, 1.5), (1.05, 1.35, 2.2)), hoopz=1.95, rings=(-.05, 1.35, 2.3, 3.3), hull=((0, 0), 24))
@plane
def mallard():
    W = dict(root=(0, 1.12), span=4.3, rootZ=(-1.05, .8), tipZ=(-.95, .7), thick=.32, rise=3, tipAt=.81, camber=.2, gun=.9)
    def body(p):
        d = melt([base(p, (2.1, 2.1, 8.2), (0, 0, .7), 0, 0, 0), ball(p, (1.75, 1.3, 5.6), (0, -.55, -.3)), ball(p, (1.0, 1.0, 2.6), (0, .72, -.1))], .22); keel = cone(p, (0, -1.12, -2.2), (0, -1.16, .9), .05, .05); return smin(d, keel, .12)
    def cowl(p):
        q = mirror(p); d = ball(q, (1.3, 1.3, 3.4), (1.95, 1.18, -.6)); d = smin(d, discz(q, (1.95, 1.18, -1.65), 1.34, .66, .12), .1); return cut(d, discz(q, (1.95, 1.18, -2.15), .92, .7, .08), .05)
    tail = lambda p: melt([fin(p, (0, 1.95, 4.25), (0, -.1, 3.9), 1.7, 1.25, .4), plank(p, 3.9, 1.25, .25, (0, 1.85, 4.15)), ball(p, (.5, .5, 1.7), (0, 1.85, 4.1))], .14)
    return dict(W=[W], body=body, seam=.064, cowl=cowl, cowltint="Team", twin=1, intakes=[(s * 1.95, 1.18, -2.12, .40) for s in (-1, 1)], exhaust=[((s * 1.95, .6, -1.2), (s * 2.05, .53, -.15), .22) for s in (-1, 1)], tail=tail, stripes="tee",
                portholes=[(s * (.97 - i * .02), .22, .3 + i * .72, .46) for s in (-1, 1) for i in (0, 1)], floats=[(s * 1.75, -1.75, -.2) for s in (-1, 1)], legs=[((s * .7, -.3, z), (s * 1.7, -1.5, z2), .17) for s in (-1, 1) for z, z2 in ((-1.1, -1.3), (.8, .9))], axle=((-1.75, -1.6, -.9), (1.75, -1.6, -.9), .13),
                tub=((0, .72, -1.9), 1.15, .5), peg=(0, 1.08, -1.85, .85), hoop=((0, .82, -1.95), (1.4, 1.35, 1.9)), hoopz=-1.75, rings=(-1.0, 1.2, 2.2, 3.2), hull=((0, 0), 26))

def plank(p, span, chord, thick, c):
    """a tailplane in one piece, elliptical, sharp behind"""
    q = local(p, c); u = np.clip(np.abs(q[:, 0]) / (span / 2), 0, .999); ch = chord * np.sqrt(1 - u ** 2.6) + .02; f = q[:, 2] / ch + .5; g = np.clip(f, 0, 1); half = thick * (.5 + .5 * np.sqrt(1 - u * u)) * (.5 * np.sqrt(np.clip(g / .25, 0, 1)) * (1.03 - g) ** .7) + .02
    return np.maximum(np.maximum(np.abs(q[:, 1]) - half, (np.abs(f - .5) - .5) * ch), np.abs(q[:, 0]) - span / 2) * .85
def fin(p, top, foot, c0, c1, thick):
    """an upright fin: chord c0 at its foot, c1 at the top, round corner in front"""
    y = p[:, 1]; t = np.clip((y - foot[1]) / (top[1] - foot[1]), -.1, 1); m = foot[2] + (top[2] - foot[2]) * t; ch = c0 + (c1 - c0) * t; round_ = np.sqrt(np.clip(1 - np.clip((t - .72) / .30, 0, 1) ** 2, .01, 1)); ch = ch * round_; f = (p[:, 2] - m) / ch + .5; g = np.clip(f, 0, 1)
    half = thick * (1 - .35 * np.clip(t, 0, 1)) * (.5 * np.sqrt(np.clip(g / .22, 0, 1)) * (1.03 - g) ** .7) + .02; return np.maximum(np.maximum(np.abs(p[:, 0]) - half, (np.abs(f - .5) - .5) * ch), np.maximum(y - top[1], foot[1] - .12 - y)) * .85

# ---- paint ------------------------------------------------------------------------------------------------
STEEL, GUN, BRASS, RUBBER, LEATHER = (128, 132, 138), (74, 77, 83), (164, 124, 62), (30, 30, 32), (92, 58, 38)
def over(c, a, col, k):
    """lays a colour over what is there; keeps how much of the players paint is covered"""
    k = np.clip(k, 0, 1); na = k + a * (1 - k); s = np.where(na > 1e-4, k / np.maximum(na, 1e-4), 0)[:, None]; return c + (np.array(col, F) - c) * s, na
def tint(lines, rivets, stripe=None, matt=.42):
    """the players colour: bare, with dirt in the gaps, chips on the edges"""
    def f(p, n, ao, edge):
        N_ = len(p); c = np.zeros((N_, 3), F) + 60; a = np.zeros(N_, F); v = fbm(p, 1.6, 4); w = fbm(p * np.array([1, 1, .35], F), 5, 4, 3); R = np.full(N_, matt, F) + .10 * v + .05 * w
        L = lines(p) if lines else np.full(N_, 9, F)
        if stripe is not None: s = stripe(p); k = step(-s, -.012, .012); c, a = over(c, a, (226, 218, 198), k); e = np.exp(-(s / .02) ** 2); c, a = over(c, a, (40, 40, 44), .5 * e)
        c, a = over(c, a, (28, 25, 24), .16 * np.clip(v + .25, 0, 1) + .14 * np.clip(w, 0, 1)); c, a = over(c, a, (26, 24, 24), .22 * np.exp(-(L / .09) ** 2) * (.6 + .4 * w)); c, a = over(c, a, (14, 13, 15), .75 * step(-L, -.019, -.008))
        if rivets: r = rivets(p); c, a = over(c, a, (20, 19, 20), .35 * np.exp(-((r - .026) / .010) ** 2)); c, a = over(c, a, (190, 190, 190), .30 * step(-r, -.022, -.012))
        chip = np.clip((edge - .22 + .55 * fbm(p, 11, 3, 9) - .06) * 3.5, 0, 1); c, a = over(c, a, (150, 150, 152), .85 * chip); M = .85 * chip; R = R + .05 * chip
        c, a = over(c, a, (18, 16, 18), .75 * (1 - ao)); return c, np.clip(R, .2, .9), M, a
    return f
def solid(f):
    def g(p, n, ao, e): c, r, m = f(p, n, ao, e); return c * (.42 + .58 * ao)[:, None], r, m, np.ones(len(p), F)
    return g
def groove(lines, rivets):
    def h(p):
        d = -.012 * np.exp(-(lines(p) / .013) ** 2) if lines else np.zeros(len(p), F)
        return d + (.004 * step(-rivets(p), -.024, -.012) if rivets else 0)
    return h

def figure(who):
    from rook import metalpaint, leather, flat
    k = WHO[who](); P, PAINT, HEIGHT, BOX, TRIS, SIZE = {}, {}, {}, {}, {}, {}
    steel, gun, brass, rubber, hide, black = (solid(f) for f in (metalpaint(STEEL, .34), metalpaint(GUN, .40), metalpaint(BRASS, .32, (226, 196, 130)), flat(RUBBER, .85), leather(LEATHER, .5), flat((12, 12, 14), .85))); wood = solid(lambda p, n, ao, e: (np.array((122, 78, 46), F) * (1 + .22 * noise(p * np.array([9, 1.2, 9], F), 3))[:, None], np.full(len(p), .5, F), np.zeros(len(p), F)))
    PAINT.update(steel=steel, gun=gun, brass=brass, rubber=rubber, hide=hide, black=black, wood=wood); body, seam = k["body"], k["seam"]; (cx, cy), nr = k["hull"]
    fl = lambda p: np.minimum(np.min([np.abs(p[:, 2] - z) for z in k["rings"]], axis=0), np.where((p[:, 2] > k["rings"][0]) & (p[:, 2] < k["rings"][-1]), np.minimum(np.abs(p[:, 1] - cy - .30), np.abs(p[:, 1] - cy + .42)) , 9)).astype(F)
    fr = lambda p: ring_rivets(p, (cx, cy), [z + .055 for z in k["rings"]] + [z - .055 for z in k["rings"]], nr * 2)
    PAINT["skinP"] = PAINT["skinT"] = tint(fl, fr); HEIGHT["skinP"] = HEIGHT["skinT"] = groove(fl, fr); pt0, tm, bd = split(body, seam); cb = k.get("cowlback"); pt = pt0 if cb is None else (lambda p: smax(pt0(p), cb - .22 - p[:, 2], .02)); k["tail"] = (lambda p, t0=k["tail"]: fairing(p, t0, body, .20))
    if who == "comet": pt = lambda p: smax(pt0(p), -1.0 - p[:, 2], .02)
    port = k.get("portholes", ())
    def ports(p, r0): return np.min([ring(p, c[:3], c[3] / 2 - .05, .055, axis=0) if r0 else discx(p, c[:3], c[3] * .82, .15, .04) for c in port], axis=0)
    fus = dict(skinP=pt)
    if port: fus.update(steel=lambda p: ports(p, 1), pane=lambda p: ports(p, 0)); PAINT["pane"] = solid(lambda p, n, ao, e: (np.tile(np.array((44, 70, 84), F), (len(p), 1)) * (1 + .6 * step(p[:, 1] * 1 + p[:, 2] * .5, .2, .7))[:, None], np.full(len(p), .08, F), np.full(len(p), .3, F)))
    P["fuselage:Paint"] = fus; ft = dict(skinT=tm, gun=bd)
    if k.get("belt") is not None: belt = k["belt"]; ft["gun"] = lambda p: np.minimum(bd(p), smax(body(p) - .03, np.abs(p[:, 2] - belt) - .22, .02))
    P["fuselage:Team"] = ft
    # wings
    for side, n in ((-1, "wingL"), (1, "wingR")):
        ws = [Wing(side, **w) for w in k["W"]]; near = lambda p, ws=ws: np.argmin([w(p) for w in ws], axis=0) if len(ws) > 1 else np.zeros(len(p), int)
        def pick(name, ws=ws, near=near):
            def f(p): i = near(p); return np.choose(i, [getattr(w, name)(p) for w in ws]).astype(F)
            return f
        t = dict(); t["w" + n] = lambda p, ws=ws: fairing(p, lambda q: np.min([w(q) for w in ws], axis=0), body, .32); g = [w for w in ws if w.gun]; t["gun"] = lambda p, g=g: np.min([w.barrel(p) for w in g], axis=0)
        if k.get("struts"):
            s = side; t["wood"] = lambda p, s=s: np.min([strut(p, (s * 2.75, -.33, z + .3), (s * 2.75, 1.74, z - .25), .10, .24) for z in (-.5, .2)] + [strut(p, (s * .55, .5, -.75), (s * .75, 1.68, -.85), .09, .2)], axis=0); t["steel"] = lambda p, s=s: np.minimum(cone(p, (s * .7, -.42, 0), (s * 2.7, 1.72, -.4), .036), cone(p, (s * 2.7, -.33, 0), (s * .8, 1.68, -.4), .036))
        fair = lambda p: np.full(len(p), 9, F)
        P[n + ":Team"] = t; PAINT["w" + n] = tint(pick("lines"), pick("rivets")); PAINT["s" + n] = PAINT["m" + n] = lambda p, n_, ao, e, f=PAINT["w" + n]: f(p, n_, np.ones_like(ao), np.zeros_like(e)); HEIGHT["s" + n] = HEIGHT["m" + n] = groove(pick("lines"), None)
        def shell(p, mid, ws=ws, pick=pick):
            i = np.argmin([w(p) for w in ws], axis=0); d = np.min([w(p) for w in ws], axis=0) - (.016 if mid else .012); q = np.choose(i, [w.stripe(p) for w in ws]); u = [w.uv(p) for w in ws]; low = np.choose(i, [-.46 * w.t * np.clip((a[2] - a[3]) / (a[4] - a[3]), 0, 1) - a[1] for w, a in zip(ws, u)]); return smax(d, np.maximum(q + .10 if mid else np.maximum(q, -.145 - q), low - .02), .008).astype(F)
        P[n + ":Stripe"] = {"s" + n: lambda p, shell=shell: shell(p, 0)}; P[n + ":StripeMid"] = {"m" + n: lambda p, shell=shell: shell(p, 1)}; HEIGHT["w" + n] = groove(pick("lines"), pick("rivets"))
        P[n + ":Paint"] = {"u" + n: lambda p, ws=ws: np.min([w.under(p) for w in ws], axis=0)}; PAINT["u" + n] = tint(pick("lines"), None); HEIGHT["u" + n] = groove(pick("lines"), None)
    # tail
    st = k["stripes"]
    def tl(p):
        z = np.abs(p[:, 2] - (4.72 if who == "comet" else 3.88 if who != "mallard" else 4.42)); return z.astype(F)
    if isinstance(st, tuple): ts = lambda p: np.where(np.abs(p[:, 0]) < .22, np.abs(p[:, 1] - (st[1] + st[0] * 1.1)) - .20, 9).astype(F)
    elif st == "twin": ts = lambda p: np.where(np.abs(p[:, 0]) > 1.75, np.abs(p[:, 1] - 1.08) - .20, 9).astype(F)
    elif st == "tee": ts = lambda p: (np.abs(np.abs(p[:, 0]) - 1.1) - .2 + 9 * (p[:, 1] < 1.6)).astype(F)
    else:
        def ts(p): q = mirror(p); u = local(q, (.75, .85, 3.45), rot(0, 0, -40)); return np.where(q[:, 0] > .45, np.abs(u[:, 1] - .57) - .18, 9).astype(F)
    P["tail:Team"] = dict(fin=k["tail"]); PAINT["fin"] = PAINT["finS"] = tint(tl, None); P["tail:Stripe"] = dict(finS=lambda p: smax(k["tail"](p) - .013, ts(p), .008)); HEIGHT["fin"] = groove(tl, None)
    # engine
    cb = k.get("cowlback"); el = (lambda p: np.minimum(np.abs(p[:, 2] - cb + .42), np.where(p[:, 2] < cb, np.abs(p[:, 0]) + 9 * (p[:, 1] < 0) + 9 * (np.abs(p[:, 0]) + p[:, 1] < .4), 9)).astype(F)) if cb is not None else (lambda p: np.abs(p[:, 2] + .7).astype(F)); er = (lambda p: ring_rivets(p, (cx, cy), [cb - .36, cb - .48], nr * 2)) if cb is not None else None
    cowl = k["cowl"]; e = dict(cowl=cowl); PAINT["cowl"] = tint(el, er, None, .36); HEIGHT["cowl"] = groove(el, er); g, s, b = [], [], []
    if cb is not None and who != "dart": g.append(lambda p: smax(cowl(p) - .03, np.abs(p[:, 2] - cb) - .07, .02))
    if who == "dart": g.append(lambda p: smax(cowl(p) - .025, np.abs(p[:, 2] + 1.95) - .06, .02))
    for r in k.get("bands", ()): g.append(lambda p, r=r: smax(discz(p, r[:3], r[3], r[4], .04), 0 * p[:, 0] - 9, .01))
    for a, c, w in k.get("exhaust", ()): s.append(lambda p, a=a, c=c, w=w: pipe(p, a, c, w, .28))
    for i in ([k["intake"]] if "intake" in k else k.get("intakes", [])):
        b.append(lambda p, i=i: discz(p, (i[0], i[1], i[2] + .28), i[3] * 2.25, .12, .03)); g.append(lambda p, i=i: ring(p, (i[0], i[1], i[2] - .02), i[3] * 1.06, .045 * (1 + i[3]), axis=2))
    for key, m in (("radial", s), ("heads", s)):
        if key in k:
            x, y, z, n, r0, r1, w = k[key]
            def cyls(p, x=x, y=y, z=z, n=n, r0=r0, r1=r1, w=w):
                d = np.full(len(p), 9, F)
                for i in range(n):
                    t = i / n * 2 * np.pi; u = V(math.sin(t), math.cos(t), 0); c = V(x, y, z); h = (p - c.astype(F)) @ u.astype(F); d = np.minimum(d, smax(cone(p, c + u * r0, c + u * r1, w / 2) + .014 * (1 + np.sin(h * 95)), h - r1 - .05, .03))
                return smin(d, discz(p, (x, y, z), .8 if key == "radial" else .3, .4, .1), .04)
            m.append(cyls)
    for c in k.get("scoops", ()):
        g.append(lambda p, c=c: cut(ball(p, c[3:6], c[:3]), box(p, (c[0], c[1], c[2] - c[5] * .5), (c[3] * .33, c[4] * .30, c[5] * .3), .05), .03))
    if "nosering" in k: nr_ = k["nosering"]; e["spin"] = lambda p: discz(p, nr_[:3], nr_[3], nr_[4], .06); PAINT["spin"] = gun
    if g: e["gun"] = lambda p: np.min([f(p) for f in g], axis=0)
    if s: e["steel"] = lambda p: np.min([f(p) for f in s], axis=0)
    if b: e["black"] = lambda p: np.min([f(p) for f in b], axis=0)
    P["engine:" + k["cowltint"]] = e
    # wheels, floats
    w = {}; hubs = [c for c in k.get("wheels", ())]; tw = k.get("tailwheel"); gear = "Baked"
    if hubs or tw: w["rubber"] = lambda p: np.min([wheel(p, c[:3], c[3], c[4]) for c in hubs + ([tw] if tw else [])], axis=0)
    st_ = []
    if hubs and not k.get("spats"): st_.append(lambda p: np.min([hub(p, c[:3], c[3], c[4]) for c in hubs], axis=0))
    if k.get("legs"): st_.append(lambda p: np.min([leg(p, a, c, r) for a, c, r in k["legs"]], axis=0))
    if k.get("axle"): a, c, r = k["axle"]; st_.append(lambda p, a=a, c=c, r=r: cone(p, a, c, r / 2))
    if tw: st_.append(lambda p: discx(p, tw[:3], tw[3] * .4, tw[4] * 1.3, .03))
    if k.get("doors"): st_.append(lambda p: np.min([box(p, c, (.04, .475, .3), .035, rot(-18, 0, 0)) for c in k["doors"]], axis=0))
    w["steel"] = lambda p: np.min([f(p) for f in st_], axis=0)
    if k.get("woodlegs"): w["wood"] = lambda p: np.min([strut(p, a, c, r * .62, r * 1.5) for a, c, r in k["woodlegs"]], axis=0)
    if k.get("spats"): gear = "Team"; w["spat"] = lambda p: np.min([cut(smin(ball(p, (.46, .8, 1.7), (c[0], c[1], c[2] + .03)), ball(p, (.34, .5, 1.0), (c[0], c[1] + .25, c[2])), .25), box(p, (c[0], c[1] - .42, c[2] - .1), (.145, .2, .42), .06), .03) for c in k["spats"]], axis=0); PAINT["spat"] = tint(None, None)
    if k.get("floats"):
        gear = "Team"
        def hullf(p, c):
            q = local(p, c); d = ball(q, (1.1, 1.0, 6.4), (0, 0, 0)); d = smax(d, q[:, 1] - .30, .12); d = smin(d, cone(q, (0, -.40, -2.0), (0, -.44, .4), .05), .15); return d
        w["spat"] = lambda p: np.min([smin(hullf(p, c), fin(p - np.array((c[0], 0, 0), F), (0, -.9, 2.75), (0, -1.6, 2.35), .85, .45, .12), .06) for c in k["floats"]], axis=0); fz = lambda p: np.min([np.abs(p[:, 2] - z) for z in (-2.2, -1.0, .2, 1.4)], axis=0).astype(F); PAINT["spat"] = tint(fz, None); HEIGHT["spat"] = groove(fz, None)
        w["gun"] = lambda p: np.min([smax(hullf(p, c) - .02, np.maximum(-1.47 - p[:, 1], np.abs(p[:, 0] - c[0]) - .34), .02) for c in k["floats"]], axis=0)
    P["wheels:" + gear] = w
    # cockpit
    o, dia, high = k["tub"]; c, pp, ph = peg(*k["peg"]); c["black"] = lambda p: discy(p, o, dia, high, .06)
    if "rimtub" in k: o2, d2, h2 = k["rimtub"]; c["hide"] = lambda p: np.minimum(ring(p, (o2[0], o2[1] + h2 / 2, o2[2]), d2 / 2 - .06, .085), discy(p, o2, d2 - .06, h2, .05))
    else: c["hide"] = lambda p: ring(p, (o[0], o[1] + high / 2 - .01, o[2]), dia / 2 - .02, .055)
    if "hoop" in k:
        hc, hs = k["hoop"]; hz = k.get("hoopz", hc[2])
        def hoops(p):
            q = local(p, hc); f = np.sqrt(np.clip(1 - ((hz - hc[2]) / (hs[2] / 2)) ** 2, .1, 1)); r = np.sqrt((q[:, 0] / hs[0]) ** 2 + (q[:, 1] / hs[1]) ** 2) * 2 / f - 1; d = np.sqrt((np.clip(np.abs(r * hs[0] / 2 * f - .01) - .012, 0, None)) ** 2 + np.clip(np.abs(p[:, 2] - hz) - .03, 0, None) ** 2) - .018
            base_ = np.sqrt((np.sqrt((q[:, 0] / hs[0]) ** 2 + (q[:, 2] / hs[2]) ** 2) * 2 - .985) ** 2 * hs[0] ** 2 / 4 + np.clip(np.abs(body(p) - .01) - .012, 0, None) ** 2) - .028 + 9 * (q[:, 1] < -.6); return np.minimum(d, base_)
        c["gun"] = hoops
    P["cockpit:Baked"] = c; PAINT.update({a: solid(b) for a, b in pp.items()}); HEIGHT.update(ph)
    whole = [f for q, d in P.items() if not q.startswith("cockpit") and "Stripe" not in q for m, f in d.items() if m not in ("steel", "wood")]
    lo = V(9, 9, 9); hi = -lo; ALL = (V(-5.2, -2.8, -5.3), V(5.2, 3.1, 5.6))
    for n in P:
        grid = np.stack(np.meshgrid(*[np.arange(a, b, .11) for a, b in zip(*ALL)], indexing="ij"), -1).reshape(-1, 3).astype(F); dd, _ = evaluate(P[n], grid); near_ = grid[dd < .12]; BOX[n] = (near_.min(0) - .2, near_.max(0) + .2)
    TRIS = {n: dict(fuselage=600, wingL=820, wingR=820, tail=620, engine=1350, wheels=1450, cockpit=1350)[n.split(":")[0]] for n in P}; TRIS.update({n: 130 * len(k["W"]) for n in P if "Stripe" in n}); TRIS["wingL:Paint"] = TRIS["wingR:Paint"] = 110 * len(k["W"])
    if who == "loop": TRIS["wingL:Team"] = TRIS["wingR:Team"] = 1500
    if who == "bumble": TRIS["engine:Paint"] = 2400
    if who in ("loop", "bumble"): TRIS = {n: int(t * (.78 if who == "loop" else .89)) for n, t in TRIS.items()}
    CARE = {n: (lambda p, f=P[n]["w" + n.split(":")[0]]: .75 * (np.abs(body(p)) < .16)) for n in ("wingL:Team", "wingR:Team")}; CARE["engine:" + k["cowltint"]] = lambda p: .8 * (np.abs(cowl(p)) < .02)
    CARE["wheels:" + gear] = (lambda p: .75 * (np.abs(w["rubber"](p)) < .02)) if "rubber" in w else (lambda p: np.zeros(len(p)))
    return dict(PIECES=P, CARE=CARE, BOX=BOX, AT={n: (None, V(0, 0, 0)) for n in P}, PAINT=PAINT, HEIGHT=HEIGHT, TRIS=TRIS, SIZE={n: .8 if "Stripe" in n else 1.5 if n.startswith("cockpit") else .7 if n.endswith("Paint") and n.startswith("wing") else 1 for n in P}, FINE={n: 1.4 if n.startswith("cockpit") else 2.2 for n in P}, WORLD=lambda p: np.min([f(p) for f in whole], axis=0), STAND=2.75, AOR=2.5, HIDE=True, PLANE=True, CAMS=dict(p34=((-7.5, 9.5, 4.2), (0, 0, -.2), 62), rear=((8, -10, 4.5), (0, 0, -.2), 62), top=((0, .1, 15), (0, 0, 0), 62), under=((-6, 9, -2.4), (0, 0, -.3), 62), near=((-3.6, 5.4, 1.9), (0, .6, .1), 70), left=((-14, 0, .5), (0, 0, -.2), 62)),
                COL=dict(skinP=(236, 230, 214), skinT=(196, 40, 36), wwingL=(196, 40, 36), wwingR=(196, 40, 36), uwingL=(236, 230, 214), uwingR=(236, 230, 214), fin=(196, 40, 36), swingL=(226, 218, 198), swingR=(226, 218, 198), mwingL=(226, 218, 198), mwingR=(226, 218, 198), finS=(226, 218, 198), cowl=(196, 40, 36) if k["cowltint"] == "Team" else (236, 230, 214), spat=(196, 40, 36), gun=GUN, steel=STEEL, brass=BRASS, rubber=RUBBER, hide=LEATHER, black=(12, 12, 14), wood=(122, 78, 46), pane=(44, 70, 84), spin=GUN,
                         **{a: (200, 150, 110) for a in c if a not in ("black", "hide", "gun")}))
def fairing(p, part, body, k):
    """a part that runs into the body with a soft hollow, as if both were cast in one piece"""
    a = part(p); near = a < k + .15; out = a.copy()
    if near.any(): out[near] = smax(smin(a[near], body(p[near]) + .045, k), a[near] - k * .9, .02)
    return out
def strut(p, a, b, w, d):
    """a wooden strut, drawn out like a wing against the wind"""
    q = p * np.array([1, 1, w / d], F); s = V(1, 1, w / d); return cone(q, V(*a) * s, V(*b) * s, w / 2)

def saucer():
    """the prize for all stars: spun steel, a smoked dome, two ray cannons. Its ring of lamps stays parts, it turns and blinks"""
    from rook import metalpaint, flat
    steel, trim, gun, dark, burnt, brass = (solid(f) for f in (metalpaint((150, 155, 162), .26, (222, 226, 230)), metalpaint((92, 97, 104), .34), metalpaint(GUN, .4), flat((16, 17, 20), .6), metalpaint((104, 74, 58), .4, (150, 110, 84)), metalpaint(BRASS, .3, (226, 196, 130))))
    PAINT = dict(steel=steel, trim=trim, gun=gun, dark=dark, burnt=burnt, brass=brass); HEIGHT = {}; r_ = lambda p: np.sqrt(p[:, 0] ** 2 + p[:, 2] ** 2); an = lambda p, n: np.arctan2(p[:, 0], p[:, 2]) / (2 * np.pi) * n
    dish = lambda p: ball(p, (8.0, 1.5, 8.0), (0, .1, 0))
    def seams(p): a = an(p, 12); return np.minimum(np.abs(a - np.round(a)) * 2 * np.pi / 12 * r_(p) + 9 * (r_(p) < 2.05), np.abs(r_(p) - 2.85)).astype(F)
    def nails(p): a = an(p, 48); return np.min([np.sqrt(((a - np.round(a)) * 2 * np.pi / 48 * r_(p)) ** 2 + (r_(p) - q) ** 2) for q in (3.45, 2.7)], axis=0).astype(F)
    PAINT["skin"] = tint(seams, nails, matt=.30); HEIGHT["skin"] = groove(seams, nails); PAINT["team"] = tint(seams, None, matt=.34); HEIGHT["team"] = groove(seams, None); PAINT["fin"] = tint(None, None)
    def bolts(p): a = an(p, 12) - .5; q = (a - np.round(a)) * 2 * np.pi / 12 * r_(p); return np.sqrt(q * q + (r_(p) - 2.0) ** 2 + (p[:, 1] - .93) ** 2) - .065
    P = {"fuselage:Paint": dict(skin=lambda p: smax(dish(p), np.minimum(.05 - np.abs(p[:, 1] - 0), .36 - r_(p) + 1.6), .02)),
         "fuselage:Team": dict(team=lambda p: np.min([smin(discy(p, (0, .72, 0), 3.7, .52, .10), discy(p, (0, .36, 0), 6.5, .6, .16), .10), discy(p, (0, -.10, 0), 7.92, .44, .2)], axis=0), steel=lambda p: np.min([discy(p, (0, .62, 0), 4.3, .5, .06), discy(p, (0, .34, 0), 6.68, .5, .06)], axis=0), trim=lambda p: smin(discy(p, (0, .82, 0), 3.1, .5, .08), ring(p, (0, 1.06, 0), 1.33, .09), .06), dark=bolts),
         "engine:Baked": dict(steel=lambda p: cut(discy(p, (0, -.66, 0), 3.6, .34, .10), discy(p, (0, -.95, 0), 2.7, .34, .05), .03), burnt=lambda p: np.min([ring(p, (0, -.86, 0), 1.2 - i * .28, .07) for i in range(3)], axis=0), dark=lambda p: np.minimum(discy(p, (0, -.80, 0), 2.7, .1, .03), np.min([box(local(p, (0, -.62, 0), rot(0, i * 30, 0)), (0, -.06, 1.52), (.05, .10, .24), .03) for i in range(12)], axis=0)))}
    for s, n in ((-1, "wingL"), (1, "wingR")):
        x = s * 4.55
        P[n + ":Team"] = dict(fin=lambda p, x=x: cut(smin(cone(p, (x, .16, -.55), (x, .16, 1.2), .30, .30), ball(p, (.6, .6, 1.5), (x, .16, 1.35)), .06), cone(p, (x, .16, 1.9), (x, .16, 2.4), .14, .14), .04), trim=lambda p, s=s: smin(box(p, (s * 3.95, .16, .3), (.62, .11, .45), .09), box(p, (s * 4.2, .16, .3), (.3, .16, .62), .13), .12),
            brass=lambda p, x=x: cone(p, (x, .16, -.7), (x, .16, -2.02), .10, .08), steel=lambda p, x=x: np.min([discz(p, (x, .16, -1.1 - k * .42), .46 - k * .1, .09, .04) for k in (0, 1)] + [discz(p, (x, .16, -.84), .50, .16, .05), ring(p, (x, .16, -2.04), .09, .035, axis=2)], axis=0))
    def tailf(p): q = mirror(p); a = local(q, (1.7, .42, 0), rot(0, 0, -15)); return smin(fin(np.stack([a[:, 0], a[:, 1], p[:, 2]], 1), (0, 1.72, 4.1), (0, -.05, 3.15), 2.3, .6, .26), ball(q, (.5, .34, 2.4), (1.68, .42, 3.05)), .12)
    P["tail:Team"] = dict(fin=tailf, trim=lambda p: np.minimum(cone(mirror(p), (2.16, 2.08, 3.72), (2.16, 2.08, 4.5), .075, .055), box(p, (0, .2, 3.95), (.6, .12, .25), .07)), dark=lambda p: np.min([box(p, (x, .26, 4.0), (.05, .1, .18), .03) for x in (-.4, -.2, 0, .2, .4)], axis=0))
    feet = ((1.9, -.5, -1.2, 2.42, -1.34, -1.52), (-1.9, -.5, -1.2, -2.42, -1.34, -1.52), (0, -.5, 2.1, 0, -1.34, 2.63))
    P["wheels:Baked"] = dict(steel=lambda p: np.min([leg(p, f[:3], (f[3], -1.28, f[5]), .16) for f in feet], axis=0), trim=lambda p: np.min([smin(discy(p, f[3:], .62, .12, .05), ball(p, (.3, .2, .3), (f[3], -1.27, f[5])), .05) for f in feet], axis=0))
    c, pp, ph = peg(0, 1.6, 0, 1.0); c["dark"] = lambda p: discy(p, (0, 1.06, 0), 2.5, .1, .03)
    def ribs(p):
        d = np.full(len(p), 9, F)
        for a in (45, -45): q = local(p, (0, 1.02, 0), rot(0, a, 0)); r = (np.sqrt((q[:, 0] / 1.37) ** 2 + (q[:, 1] / 1.27) ** 2) - 1) * 1.3; d = np.minimum(d, np.maximum(np.sqrt(np.clip(np.abs(r) - .02, 0, None) ** 2 + np.clip(np.abs(q[:, 2]) - .03, 0, None) ** 2) - .015, .95 - p[:, 1]))
        return d
    c["gun"] = ribs; c["seat"] = lambda p: box(p, (0, 1.42, .44), (.36, .46, .07), .07, rot(-12)); P["cockpit:Baked"] = c; PAINT["seat"] = gun; PAINT.update({a: solid(b) for a, b in pp.items()}); HEIGHT.update(ph)
    BOX = {}; grid = np.stack(np.meshgrid(*[np.arange(a, b, .11) for a, b in ((-5.2, 5.2), (-1.8, 3.0), (-4.6, 5.0))], indexing="ij"), -1).reshape(-1, 3).astype(F)
    for n in P: near = grid[evaluate(P[n], grid)[0] < .12]; BOX[n] = near.min(0) - .2, near.max(0) + .2
    whole = [f for q, d in P.items() if not q.startswith("cockpit") for f in d.values()]
    return dict(PIECES=P, BOX=BOX, AT={n: (None, V(0, 0, 0)) for n in P}, PAINT=PAINT, HEIGHT=HEIGHT, TRIS={n: dict(fuselage=1500, wingL=620, wingR=620, tail=700, engine=900, wheels=420, cockpit=1500)[n.split(":")[0]] for n in P}, SIZE={n: 1.4 if n.startswith("cockpit") else 1 for n in P}, FINE={n: 1.4 if n.startswith("cockpit") else 2.2 for n in P}, WORLD=lambda p: np.min([f(p) for f in whole], axis=0), STAND=1.5, AOR=2.5, HIDE=True, PLANE=True, CAGE=.05,
                CAMS=dict(p34=((-7.5, 9.5, 4.2), (0, .3, -.2), 62), rear=((8, -10, 4.5), (0, .3, 0), 62), under=((-6, 9, -4.4), (0, 0, 0), 62)), COL=dict(skin=(168, 174, 180), team=(52, 196, 150), fin=(52, 196, 150), steel=STEEL, trim=GUN, gun=GUN, dark=(16, 17, 20), burnt=(104, 74, 58), brass=BRASS, seat=GUN, **{a: (200, 150, 110) for a in c if a not in ("dark", "gun", "seat")}))
WHO["saucer"] = None
_figure = figure
def figure(who): return saucer() if who == "saucer" else _figure(who)
