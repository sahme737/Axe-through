"""What things are made of. A paint gets c: l = position in the piece's own frame (x along the grain), p = in the object, n = normal,
ao = 1 open .. 0 in a corner, e = 1 on a round edge, seed. It gives colour (0..255, as Color3.fromRGB), roughness, metalness and height
(studs, + = out). Nothing is one flat colour: grain, wear on edges, dirt in corners, all at the size of the thing (s = 1: seen from a plane)."""
import numpy as np
F = np.float32
_G = np.random.default_rng(7).random((64, 64, 64)).astype(F)

def noise(p, seed=0):
    q = np.asarray(p, F) + seed * 17.31 + 1000; i = np.floor(q).astype(np.int32); f = (q - i).astype(F); f = f * f * (3 - 2 * f); i &= 63; j = (i + 1) & 63; g = _G; out = 0
    for a in (0, 1):
        for b in (0, 1):
            for c in (0, 1):
                out = out + g[(j if a else i)[:, 0], (j if b else i)[:, 1], (j if c else i)[:, 2]] * (f[:, 0] if a else 1 - f[:, 0]) * (f[:, 1] if b else 1 - f[:, 1]) * (f[:, 2] if c else 1 - f[:, 2])
    return out * 2 - 1
def fbm(p, n=4, seed=0): p = np.asarray(p, F); return sum(noise(p * 2 ** i, seed + i) * .5 ** i for i in range(n)) / (2 - .5 ** (n - 1))
def cells(p, seed=0):
    """distance to the edge of the nearest cell: leather, crackle, cobbles (0 on an edge .. about .5)"""
    q = np.asarray(p, F) + 1000; i = np.floor(q).astype(np.int32); a = np.full(len(q), 9., F); b = a.copy()
    for x in (-1, 0, 1):
        for y in (-1, 0, 1):
            for z in (-1, 0, 1):
                k = i + (x, y, z); m = k & 63; o = np.stack([_G[m[:, 0], m[:, 1], m[:, 2]], _G[(m[:, 1] + 13) & 63, m[:, 2], m[:, 0]], _G[(m[:, 2] + 29) & 63, m[:, 0], m[:, 1]]], 1)
                d = ((k + o - q) ** 2).sum(1); c = d < a; b = np.where(c, a, np.minimum(b, d)); a = np.where(c, d, a)
    return (np.sqrt(b) - np.sqrt(a)).clip(0, 1)
def step(x, a, b): t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)
def mix(a, b, t): t = np.asarray(t, F); return np.asarray(a, F) * (1 - (t[..., None] if t.ndim else t)) + np.asarray(b, F) * (t[..., None] if t.ndim else t)
def col(c, n): return np.repeat(np.asarray(c, F)[None], n, 0)

class Paint:
    def __init__(s, fn): s.fn, s.more = fn, []
    def __call__(s, c):
        C, R, M, H = s.fn(c); n = len(c.l); C = C if C.ndim == 2 else col(C, n); R, M, H = (np.broadcast_to(np.asarray(v, F), (n,)).copy() for v in (R, M, H)); out = [C.copy(), R, M, H]
        for f in s.more: out = list(f(c, *out))
        return out
    def also(s, f): q = Paint(s.fn); q.more = s.more + [f]; return q   # f(c, C, R, M, H) -> the same four, changed

def wood(rgb, s=1, gloss=.42, wear=.5, dark=.62, deep=1):
    """polished wood; the grain runs along l.x"""
    def f(c):
        l = c.l * (1 / s) + c.seed * 3.7; w = fbm(l * (.05, .35, .35), 3, 3); q = l + np.stack([w * 0, w * 2.2, w * 1.6], 1)
        ring = .5 + .5 * np.sin((q[:, 1] * 1.5 + q[:, 2] * 1.1 + fbm(q * (.03, .8, .8), 3, 9) * 5) * 1.7); streak = fbm(l * (.16, 3.4, 3.4), 3, 5) * .5 + .5; pore = noise(l * (.7, 17, 17), 2)
        k = np.clip(.18 + .42 * ring + .5 * streak - .12 * (pore > .45), 0, 1.1); C = mix(np.asarray(rgb, F) * dark, np.asarray(rgb, F) * 1.1, k) * (1 + .1 * fbm(l * .11, 3, 1))[:, None]
        rub = c.e * step(fbm(l * .5, 3, 21), -.2, .35) * wear; C = mix(C, np.minimum(np.asarray(rgb, F) * 1.35 + 14, 245), rub * .55); C = mix(C, np.asarray(rgb, F) * .3, step(c.ao, .62, .2) * .45)
        return C, gloss + .1 * pore * .5 - .06 * ring + .16 * rub + .12 * step(c.ao, .7, .3), 0, (-.012 * step(pore, .3, .7) + .006 * streak) * s * deep
    return Paint(f)

def leather(rgb, s=1, wear=.6, gloss=.5):
    def f(c):
        l = c.l / s; a = np.asarray(rgb, F); big = fbm(l * .06, 4, 2); C = mix(a * .74, a * 1.1, big * .6 + .5); cr = cells(l * 1.15 + fbm(l * .7, 2, 4)[:, None] * .5); fold = np.abs(fbm(l * (.09, .17, .17), 4, 8)) + .05 * step(fbm(l * .05, 2, 31), .1, -.25)
        rub = np.clip(c.e * .8 + step(fbm(l * .16, 3, 12), .12, .5) * .5, 0, 1) * wear; C = mix(C, a * 1.22 + 22, rub * .5); C = mix(C, a * .5, step(cr, .12, 0) * .28 + step(fold, .035, 0) * .3); C = mix(C, a * .36, step(c.ao, .66, .22) * .6)
        return C, gloss + .16 * (1 - step(cr, 0, .2)) - .1 * rub + .1 * big, 0, (.02 * step(cr, 0, .22) - .05 * step(fold, .05, 0)) * s
    return Paint(f)

def cloth(rgb, s=1, second=None, weave=5.5, rough=.95, stripes=None):
    """woven wool or linen; second: the colour of the other thread; stripes(l) -> 0..1 how much of `second`"""
    def f(c):
        l = c.l / s; a = np.asarray(rgb, F); u, v = l[:, 0] * weave, (l[:, 1] + l[:, 2]) * weave; over = np.sin(u * np.pi) * np.sin(v * np.pi); C = col(a, len(l))
        if stripes is not None: C = mix(C, second, stripes(c.l))
        elif second is not None: C = mix(a, second, step(over, -.2, .2) * .5)
        C = C * (.94 + .1 * fbm(l * .2, 4, 3) + .09 * over + .06 * noise(l * 9, 5))[:, None]; C = mix(C, C * 1.12 + 10, np.clip(c.e, 0, 1) * .3); C = C * (1 - .45 * step(c.ao, .7, .25))[:, None]
        return C, rough, 0, (.03 * over + .02 * fbm(l * 1.4, 3, 7)) * s
    return Paint(f)

def velvet(rgb, s=1):
    def f(c):
        l = c.l / s; a = np.asarray(rgb, F); nap = fbm(l * (.14, .3, .3), 4, 6); C = mix(a * .7, a * 1.18, nap * .7 + .5); C = mix(C, a * 1.3 + 16, c.e * .35); C = C * (1 - .5 * step(c.ao, .7, .25))[:, None]
        return C, .86 - .08 * nap, 0, .012 * noise(l * 6, 2) * s
    return Paint(f)

def china(rgb, s=1, rough=.13, tea=.0):
    def f(c):
        l = c.l / s; a = np.asarray(rgb, F); C = col(a, len(l)) * (1 + .025 * fbm(l * .5, 3, 2))[:, None]; k = cells(l * .9 + fbm(l * .5, 2, 5)[:, None] * .4); C = mix(C, a * (.8, .72, .6), step(k, .025, 0) * .22 * step(fbm(l * .3, 2, 8), 0, .4)); C = mix(C, a * (.62, .54, .44), step(c.ao, .6, .2) * .5)
        return C, rough + .05 * np.abs(fbm(l * .7, 3, 9)), 0, .008 * fbm(l * .45, 2, 3) * s
    return Paint(f)

def metal(rgb, rough=.3, s=1, dull=.5, dirt=(58, 44, 30)):
    """brass, copper, steel: bare metal, dull in the corners, rubbed bright on edges"""
    def f(c):
        l = c.l / s; a = np.asarray(rgb, F); t = fbm(l * .5, 4, 4); C = mix(a * .82, a * 1.04, t * .6 + .5); d = np.clip(step(c.ao, .75, .25) * .8 + step(t, .15, .6) * .35, 0, 1) * dull; C = mix(C, dirt, d * .75); C = mix(C, np.minimum(a * 1.18 + 10, 255), c.e * .5)
        sc = noise(l * (1.5, 26, 26), 6); return C, np.clip(rough + .3 * d + .07 * sc + .08 * t - .08 * c.e, .08, .95), 1 - .75 * d, (.004 * sc + .008 * t) * s
    return Paint(f)

def enamel(rgb, s=1, rough=.3, chip=.0, under=(62, 58, 54)):
    """paint, lacquer, bakelite"""
    def f(c):
        l = c.l / s; a = np.asarray(rgb, F); t = fbm(l * .35, 4, 3); C = col(a, len(l)) * (1 + .09 * t)[:, None]; C = mix(C, a * 1.25 + 14, c.e * .28); C = mix(C, a * .4, step(c.ao, .66, .22) * .55); k = step(c.e * .55 + fbm(l * 1.1, 3, 11), .62, .7) * chip; C = mix(C, under, k)
        return C, rough + .08 * t + .3 * k + .15 * step(c.ao, .7, .3), 0, (.006 * noise(l * 2.4, 3) - .02 * k) * s
    return Paint(f)

def painted(rgb, s=1, rough=.5, wear=.6, wood_=(150, 112, 74)):
    """cupboard paint: brush marks along the wood, rubbed through at the edges"""
    def f(c):
        l = c.l / s + c.seed * 2.3; a = np.asarray(rgb, F); b = fbm(l * (.12, 3.2, 3.2), 3, 2); C = col(a, len(l)) * (1 + .07 * b + .06 * fbm(l * .14, 3, 6))[:, None]; C = mix(C, a * 1.16 + 10, c.e * .35)
        k = step(c.e * .6 + fbm(l * .8, 3, 11) * .9, .72, .86) * wear; C = mix(C, wood_, k); C = mix(C, a * .42, step(c.ao, .7, .22) * .6); return C, rough + .06 * b + .2 * k, 0, (.008 * b - .02 * k) * s
    return Paint(f)

def paper(rgb=(226, 210, 176), s=1, pages=0):
    """pages > 0: the cut edge of a book, so many leaves to a stud across l.y"""
    def f(c):
        l = c.l / s; a = np.asarray(rgb, F); t = fbm(l * .3, 4, 3); C = mix(a * (.86, .8, .68), a, t * .8 + .6); h = 0
        if pages: w = l[:, 1] * pages + .8 * fbm(l * (.05, 1.4, .05), 3, 5); g = noise(np.stack([l[:, 0] * .15, w, l[:, 2] * .15], 1), 4) * .6 + np.sin(w * 6.28) * .3; C = C * (1 + .11 * g)[:, None]; h = .035 * g
        C = mix(C, a * (.55, .44, .3), np.clip(step(c.ao, .75, .25) * .7 + c.e * .25, 0, 1)); return C, .92, 0, h * s
    return Paint(f)

def stone(rgb, s=1, rough=.8, rough_h=.04, veins=None, tint=.12):
    def f(c):
        l = c.l / s; a = np.asarray(rgb, F); t = fbm(l * .25, 5, 3); C = col(a, len(l)) * (1 + tint * t + .05 * noise(l * 4, 2))[:, None]; h = rough_h * fbm(l * .9, 4, 8)
        if veins is not None: w = np.abs(fbm(l * .12 + fbm(l * .3, 3, 2)[:, None] * .7, 4, 13)); C = mix(C, veins, step(w, .06, 0) * .55 + step(w, .2, 0) * .14); h = h * .2
        C = mix(C, a * 1.12 + 10, c.e * .35); C = mix(C, a * .4, step(c.ao, .66, .2) * .6); return C, rough + .08 * t, 0, h * s
    return Paint(f)

def wax(rgb=(222, 204, 164)):
    def f(c): t = fbm(c.l * .5, 3, 3); a = np.asarray(rgb, F); return mix(a * (.88, .8, .66), a * 1.05, np.clip(.6 + t * .5 + .2 * c.e, 0, 1.2)), .42 + .06 * t, 0, .03 * fbm(c.l * (.9, .3, .9), 3, 4)
    return Paint(f)

def leaves(rgb, s=1):
    def f(c):
        l = c.l / s; a = np.asarray(rgb, F); k = cells(l * .8); t = fbm(l * .16, 4, 5); C = mix(a * .55, a * 1.2, step(k, 0, .5) * .7 + t * .4 + .15); up = np.clip(c.n[:, 1], -1, 1); C = C * (.92 + .16 * up)[:, None]; C = mix(C, a * (.9, .72, .5), step(fbm(l * .4, 3, 17), .4, .6) * .3); C = C * (.6 + .4 * c.ao)[:, None]
        return C, .86, 0, (.16 * step(k, 0, .45)) * s
    return Paint(f)
