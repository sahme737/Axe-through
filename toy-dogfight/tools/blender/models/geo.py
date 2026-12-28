"""Small mesh toolkit for the hero models. Works in Roblox axes: x right, y up, -z forward.
A Bag collects faces by (piece, slot); every bag entry becomes one MeshPart."""
import math
from collections import defaultdict


def smooth(points, z):
    """Monotone-ish cubic through (z, value...) rows."""
    if z <= points[0][0]: return points[0][1:]
    if z >= points[-1][0]: return points[-1][1:]
    for i in range(len(points) - 1):
        a, b = points[i], points[i + 1]
        if a[0] <= z <= b[0]:
            t = (z - a[0]) / (b[0] - a[0]); h = b[0] - a[0]
            p = points[i - 1] if i else a; n = points[i + 2] if i + 2 < len(points) else b
            out = []
            for k in range(1, len(a)):
                sl = (b[k] - a[k]) / h
                def slope(l, r):
                    if l is r: return sl
                    return (r[k] - l[k]) / (r[0] - l[0])
                m0, m1 = slope(p, b), slope(a, n)
                t2, t3 = t * t, t * t * t
                out.append((2 * t3 - 3 * t2 + 1) * a[k] + (t3 - 2 * t2 + t) * h * m0 + (-2 * t3 + 3 * t2) * b[k] + (t3 - t2) * h * m1)
            return out


def add(a, b): return (a[0] + b[0], a[1] + b[1], a[2] + b[2])
def sub(a, b): return (a[0] - b[0], a[1] - b[1], a[2] - b[2])
def mul(a, k): return (a[0] * k, a[1] * k, a[2] * k)
def dot(a, b): return a[0] * b[0] + a[1] * b[1] + a[2] * b[2]
def cross(a, b): return (a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0])
def unit(a):
    l = math.sqrt(dot(a, a)); return mul(a, 1 / l)
def basis(axis):
    x = unit(axis); h = (0, 1, 0) if abs(x[1]) < 0.95 else (0, 0, 1)
    z = unit(cross(x, h)); return x, cross(z, x), z


class Bag:
    def __init__(self):
        self.sets = defaultdict(lambda: ([], [], []))  # points, faces, 1 = facing not known
        self.piece = "body"; self.q = 1.0; self.free = 0

    def grid(self, rings, slots, closed=True, caps=(True, True), flip=False):
        """rings: list of point lists; slots: slot name, or a function(ring index) -> name."""
        name = slots if callable(slots) else (lambda i: slots)
        n = len(rings[0])
        used = {}
        def ref(slot, i, j):
            key = (slot, i, j)
            if key not in used:
                vs = self.sets[(self.piece, slot)][0]; used[key] = len(vs); vs.append(rings[i][j])
            return used[key]
        def face(slot, idx):
            idx = list(dict.fromkeys(idx))
            if len(idx) >= 3: self.sets[(self.piece, slot)][1].append(tuple(reversed(idx)) if flip else tuple(idx)); self.sets[(self.piece, slot)][2].append(self.free)
        for i in range(len(rings) - 1):
            s = name(i)
            for j in range(n if closed else n - 1):
                k = (j + 1) % n
                face(s, [ref(s, i, j), ref(s, i, k), ref(s, i + 1, k), ref(s, i + 1, j)])
        if caps[0]: face(name(0), [ref(name(0), 0, j) for j in reversed(range(n))])
        if caps[1]:
            s = name(len(rings) - 2); face(s, [ref(s, len(rings) - 1, j) for j in range(n)])

    def lathe(self, slot, at, axis, profile, segs=20, caps=(False, False)):
        """profile: (distance along axis, radius) from start to end; slot may be a function of ring index."""
        x, y, z = basis(axis)
        rings = []; segs = max(5, int(self.q * min(segs, 6 + max(r for _, r in profile) * 13)))
        for d, r in profile:
            r = max(r, 1e-3)
            rings.append([add(add(at, mul(x, d)), add(mul(y, r * math.cos(a)), mul(z, r * math.sin(a))))
                          for a in [2 * math.pi * j / segs for j in range(segs)]])
        self.grid(rings, slot, caps=caps)

    def tube(self, slot, a, b, r, segs=8, bevel=0.25):
        d = sub(b, a); l = math.sqrt(dot(d, d))
        self.lathe(slot, a, d, [(0, r), (l, r)], segs, (True, True))

    def drum(self, slot, at, axis, dia, length, segs=20, bevel=0.06, caps=(True, True)):
        r = dia / 2; e = min(bevel, r * 0.4, length * 0.4); h = length / 2
        self.lathe(slot, at, axis, [(-h, r - e), (-h + e, r), (h - e, r), (h, r - e)], segs, caps)

    def ball(self, slot, at, size, segs=16, rings=9, rot=None):
        out = []; big = max(size) / 2; segs = max(6, int(self.q * min(segs, 7 + big * 9))); rings = max(4, int(self.q * min(rings, 4 + big * 4)))
        for i in range(rings + 1):
            f = math.pi * i / rings
            ring = []
            for j in range(segs):
                a = 2 * math.pi * j / segs
                p = (size[0] / 2 * max(math.sin(f), 1e-3) * math.cos(a), -size[1] / 2 * math.cos(f), size[2] / 2 * max(math.sin(f), 1e-3) * math.sin(a))
                ring.append(add(at, rot(p) if rot else p))
            out.append(ring)
        self.grid(out, slot, caps=(False, False), flip=True)

    def torus(self, slot, at, axis, R, r, segs=20, sides=8, squash=1.0):
        x, y, z = basis(axis); rings = []; segs = int(self.q * min(segs, 8 + (R + r) * 14)); sides = min(sides, 5 if r < .1 else 6 if r < .15 else 8)
        for i in range(sides + 1):
            b = 2 * math.pi * i / sides
            rings.append([add(add(at, mul(x, r * squash * math.sin(b))), mul(add(mul(y, math.cos(a)), mul(z, math.sin(a))), R + r * math.cos(b)))
                          for a in [2 * math.pi * j / segs for j in range(segs)]])
        self.grid(rings, slot, caps=(False, False))

    def hull(self, slot, rows, segs=20, n=22, square=2.0, x=0.0):
        """Fuselage loft. rows: (z, half width, half height, centre y). slot: name or f(z, angle) is per ring."""
        z0, z1 = rows[0][0], rows[-1][0]; rings = []; zs = []; segs = int(self.q * min(segs, 19)); n = int(self.q * min(n, 13))
        for i in range(n + 1):
            t = i / n; t = (1 - math.cos(math.pi * t)) / 2 * 0.88 + t * 0.12
            z = z0 + (z1 - z0) * t; w, h, y = smooth(rows, z); w = max(w, 1e-3); h = max(h, 1e-3); zs.append(z)
            ring = []
            for j in range(segs):
                a = 2 * math.pi * j / segs; c, s = math.cos(a), math.sin(a)
                ring.append((x + math.copysign(abs(c) ** (2 / square), c) * w, y + math.copysign(abs(s) ** (2 / square), s) * h, z))
            rings.append(ring)
        self.grid(rings, (lambda i: slot((zs[i] + zs[i + 1]) / 2)) if callable(slot) else slot, caps=(True, True))

    def surface(self, stations, slot, section=12):
        """Wing or fin loft. stations: (origin of leading edge, chord dir * chord, up dir, thickness, camber)."""
        rings = []
        half = section // 2
        for le, ch, up, th, camber in stations:
            ring = []
            for j in range(section):
                if j <= half:   # top, leading to trailing
                    c = (1 - math.cos(math.pi * j / half)) / 2; side = 1
                else:
                    c = (1 - math.cos(math.pi * (section - j) / half)) / 2; side = -1
                base = 0.52 * th * (1 - c) ** 0.9 * min(1, (c / 0.09) ** 0.5) + 0.05 * th * (1 - c * 0.4) * min(1, c / 0.03)
                y = side * base + (camber * 4 * c * (1 - c) * (0.92 if side > 0 else -0.08))
                ring.append(add(add(le, mul(ch, c)), mul(up, y)))
            rings.append(ring)
        self.free = 1; self.grid(rings, slot, caps=(True, True)); self.free = 0

    def box(self, slot, at, size, bevel=0.05, rot=None):
        hx, hy, hz = [s / 2 for s in size]; b = min(bevel, hx * 0.6, hy * 0.6, hz * 0.6)
        def rect(x, y): # rounded rectangle, 8 points
            c = b
            return [(x - c, -y), (x, -y + c), (x, y - c), (x - c, y), (-x + c, y), (-x, y - c), (-x, -y + c), (-x + c, -y)]
        rings = []
        for z, k in ((-hz, b * 0.45), (-hz + b * 0.8, 0), (hz - b * 0.8, 0), (hz, b * 0.45)):
            rings.append([add(at, rot((x, y, z)) if rot else (x, y, z)) for x, y in rect(hx - k, hy - k)])
        self.grid(rings, slot, caps=(True, True))
