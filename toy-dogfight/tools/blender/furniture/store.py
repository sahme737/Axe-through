"""The toy store: a bay of the long shelves, the helter-skelter, the claw machine, the model railway's mountain; The Keep: crate, gatehouse,
its tower and the command post. Frames: server/Maps/ToyStore (Shelves shelf(), Plaza, Edges railway(), Back fort()).
bay: 36 long from z = 0 to 36, x across; crate: 30 x 24 x 28, foot at the origin; the other pieces stand where their groups have them."""
from geo import *
from paint import *
SIZE, REACH, METAL, OUT = 1024, 9, True, 90
OAKD, OAK = wood((112, 76, 54), 3, .4, .9), wood((150, 104, 64), 3, .42, .8)
BR, TIN = metal((206, 158, 78), .32, 2, .7), metal((168, 170, 174), .36, 2, .6)
CORAL, CREAM, TEAL, MUST, PLUM, NIGHT = (168, 82, 62), (206, 192, 160), (48, 100, 102), (196, 146, 66), (104, 64, 80), (44, 50, 70)

def cut(size, paint):
    """a board seen from afar: 44 triangles, its worn edges are in the picture"""
    from cast import solid
    return solid(dict(s="Block", z=list(size)), paint)
def bay():
    L = [floor(), ghost(rbox((1, 80, 40), 0, None).at(0, 40, 18))]; L.append(cut((22, 5, 36), OAKD).at(0, 2.5, 18))
    def worn(c, C, R, M, H): k = step(np.abs(c.p[:, 0]), 9.4, 12) * step(fbm(c.p * (.5, 1, .12), 3, 4), -.2, .5) * (c.n[:, 1] > -.3) * .5; return mix(C, (176, 134, 92), k), R + .08 * k, M, H
    for y in (6, 27, 50, 72): b = cut((24, 1.3, 36.04), OAKD.also(worn)).at(0, y - .6, 18); b.drop(lambda c: (c[:, 2] < .02) | (c[:, 2] > 35.98)); L.append(b)
    up = []
    for z in (.4, 35.6):
        q = cut((25, 74, .82), OAKD).at(0, 37, z); L.append(q)
    for s in (-1, 1):
        for y in (6, 27, 50): r = cut((.55, 1.8, 36), BR).at(s * 12.25, y - .8, 18); L.append(r)
        tk = [((214, 204, 178), 5.5, 6, 4), ((180, 84, 62), 16, 6, -3), ((214, 204, 178), 27, 6, 2), ((214, 204, 178), 9, 27, -5), ((214, 204, 178), 24, 27, 3), ((214, 204, 178), 12, 50, 3), ((180, 84, 62), 30, 50, -4)]
        for i, (rgb, z, y, a) in enumerate(tk):
            def price(c, C, R, M, H): x, v = c.l[:, 0], c.l[:, 1]; k = (np.abs(v) < .34) & (np.abs(x) < 1.15) & (noise(np.stack([x * 4, x * 0 + i, x * 0], 1), 2) > -.25); return mix(C, (52, 42, 38), k * .85), R, M, H
            q = cut((3.4, 1.7, .14), paper(rgb).also(price)); q.v = q.v @ rot(0, 90 * s, 0).T @ rot(a, 0, 0).T; L.append(q.at(s * 12.62, y - .8, z).set(den=1.8))
        o = [(8, 71.9), (12.2, 71.9), (12.2, 69.8), (11.4, 69.2), (10.4, 70.6), (9.2, 71.2)]
    f = lathe([(0, 0), (.9, 0), (1.0, .3), (.6, .8), (1.3, 1.6), (1.5, 2.5), (1.1, 3.4), (.4, 3.9), (0, 4.1)], BR, 12, soft=1)
    f.at(-11, 73.8, 35.2); L.append(f); L.append(twin(f, 22)); return L

def planks(rgbs, h=3.47):
    """painted boards lying on each other; rgbs(c) -> colour of each point"""
    base = painted((200, 200, 200), 3, .55, .9, (134, 104, 76))
    def f(c):
        C, R, M, H = base(c); y = c.p[:, 1] / h; i = np.floor(y); u = y - i; g = step(np.minimum(u, 1 - u) * h, .04, .28); t = noise(np.stack([i * 3.1, i * 0 + c.seed, i * 0], 1), 4); C = C * rgbs(c) / 200.; return C * ((.95 + .14 * t) * (.45 + .55 * g))[:, None], R, M, H + .12 * g
    return Paint(f)
def tower():
    A = 24.0; L = [floor()]; cols = np.array([CORAL, (172, 160, 134), TEAL, (186, 173, 144)], F)
    for s in range(8):
        y0 = 31.2 if s % 4 == 0 else 0
        def band(c, s=s): return cols[(s + np.floor(c.p[:, 1].clip(0, 103.9) / 10.4).astype(int)) % 4]
        q = rbox((19.95, 104 - y0, 2.4), .3, planks(band), 1, (1, 6, 1), grain=0).at(0, (104 + y0) / 2, A, ry=0); q.v = q.v @ rot(0, s * 45).T; q.seed = 3 + s * 7; L.append(q)
    cr, night = painted(CREAM, 3, .5, .7), enamel(NIGHT, 4, .5)
    for s in range(8):
        a = math.radians((s + .5) * 45); r = A / math.cos(math.pi / 8) + .5; y0 = 31.2 if s % 4 in (0, 3) else 0; p = sweep([(math.sin(a) * r, y0, math.cos(a) * r), (math.sin(a) * r, 104, math.cos(a) * r), (math.sin(a) * r, 131, math.cos(a) * r)], 1.45, cr, 9, caps="flat"); L.append(p)
    rail = [(math.sin(math.radians((s + .5) * 45)) * 26.6, 109, math.cos(math.radians((s + .5) * 45)) * 26.6) for s in range(8)]; L.append(sweep(rail, .75, BR, 8, closed=True))
    L.append(lathe([(0, 33.3), (23.6, 33.3), (23.6, 35.2), (0, 35.2)], night, 8, a0=22.5, a1=382.5)); L.append(lathe([(0, 102.4), (26.6, 102.4), (27, 103), (26.6, 104.3), (0, 104.3)], OAK, 24)); L.append(lathe([(0, 129.8), (26.6, 129.8), (27.4, 130.4), (27.4, 131.8), (0, 131.8)], night, 32))
    # the hat: a striped cone that swings out, a scalloped edge below it
    def stripe(c, C, R, M, H): a = np.arctan2(c.p[:, 0], c.p[:, 2]); k = (np.sin(a * 8) > 0); C = np.where(k[:, None], np.array(CORAL, F), np.array(CREAM, F)) * (C / 200.); g = step(np.abs(np.sin(a * 8)), 0, .10); return C * (.6 + .4 * g)[:, None], R, M, H + .1 * g
    st = painted((200, 200, 200), 3, .5, .6).also(stripe); L.append(lathe([(28.6, 131.2), (28.9, 131.7), (28.2, 132.3), (22, 134.2), (15.5, 137.2), (9.6, 141), (5, 144.8), (2.2, 147), (0, 147.4)], st, 48))
    n = 96; va = [(math.sin(i * 2 * math.pi / n) * 28.5, 131.4, math.cos(i * 2 * math.pi / n) * 28.5) for i in range(n)]; lo = [(x * 1.005, 128.9 + 1.5 * abs(math.cos(i * math.pi / 6)) ** .7, z * 1.005) for i, (x, _, z) in enumerate(va)]; V = np.array(va + lo); T = []
    for i in range(n): j = (i + 1) % n; T += [(i, j + n, j), (i, i + n, j + n)]
    v = Prim(V, T, st); v.solid = False
    a_, b_, c_ = (v.v[v.f[:, i]] for i in range(3)); v.f = v.f if (np.cross(b_ - a_, c_ - a_) * a_ * (1, 0, 1)).sum() > 0 else v.f[:, ::-1]; L.append(v); L.append(ball(2.6, BR, 16, 11).at(0, 148.6, 0)); L.append(lathe([(0, 0), (.9, 0), (.4, 1), (0, 4)], BR, 8).at(0, 150.8, 0))
    # sockets under the hat, dead bulbs among them
    gl = china((168, 168, 172), 1, .2); s0 = b0 = None
    for side in range(8):
        for i in (-1, 0, 1):
            p = rot(0, side * 45) @ np.array((i * 6.4, 131.0, 25.8))
            q = lathe([(0, 0), (1.15, 0), (1.3, .5), (1.0, .9), (0, .9)], BR, 9) if s0 is None else twin(s0); q.v = (s0v if s0 is not None else q.v).copy() + p
            if s0 is None: s0v = q.v - p; s0 = q
            L.append(q)
            if (side * 3 + i) % 3:
                q = ball(1.1, gl, 9, 6) if b0 is None else twin(b0); q.v = (b0v if b0 is not None else q.v).copy() + p - (0, .6, 0)
                if b0 is None: b0v = q.v - p + (0, .6, 0); b0 = q
                L.append(q)
    # the way in and the way out
    ar = [(-10.4, 0), (-10.4, 27)] + [(10.4 * math.cos(t), 27 + 3.6 * math.sin(t)) for t in np.linspace(math.pi, 0, 9)[1:-1]] + [(10.4, 27), (10.4, 0)]
    for s in (-1, 1): L.append(sweep([(x, y, s * 25.4) for x, y in ar], .95, BR, 8, up=(0, 0, 1), caps="flat"))
    # the slide: a trough, twice round
    n = 60; P = [(math.sin(t) * 28.6, 103.4 + (15.4 - 103.4) * i / n, math.cos(t) * 28.6) for i in range(n + 1) for t in [math.radians(225) + (1 - i / n) * 4 * math.pi]]; P += [(-20.6, 14.2, -26), (-20.9, 13.2, -32), (-21, 12.8, -37.4)]; sec = [(-3.7, 2.2), (-3.2, 2.7), (-2.7, 2.2), (-2.3, .55), (0, .05), (2.3, .55), (2.7, 2.2), (3.2, 2.7), (3.7, 2.2), (3.1, -.45), (0, -.95), (-3.1, -.45)]
    def slidy(c, C, R, M, H): s_ = np.abs(c.l[:, 1]); k = step(s_, 2.45, 2.6); C = mix(C, np.asarray(CORAL, F) * (C.mean(1, keepdims=True) / 150), k); run = (s_ < 1.7) * step(fbm(c.l * (.02, 1.2, .5), 3, 3), -.2, .4) * .35; return mix(C, (226, 192, 128), run), R - .15 * run, M, H
    sl = sweep(P, 1, enamel(MUST, 3, .36, .5, (120, 104, 86)).also(slidy), section=sec); sl.solid = False; sl.crease = 60; L.append(sl)
    for i in range(3, n, 5): x, y, z = P[i]; r = math.hypot(x, z); L.append(sweep([(x * 24.6 / r, y - 5.4, z * 24.6 / r), (x * 27.4 / r, y - 3, z * 27.4 / r), (x * 29.6 / r, y - .8, z * 29.6 / r)], .55, TIN, 6, smooth=2, caps="flat"))
    for a in ((-24, 12.4, -35.5), (-18, 12.4, -35.5)): L.append(rod(a, (a[0], 0, a[2]), .5, TIN, 7))
    return L

def claw():
    h = 27.0; bd = enamel(PLUM, 4, .3, .5, (128, 116, 108)); ink = enamel((46, 44, 48), 3, .5); L = [floor()]
    def art(c, C, R, M, H):
        nx = np.abs(c.n[:, 0]) > .7; u = np.where(nx, c.p[:, 2], c.p[:, 0]); y = c.p[:, 1] - 11.4; side = (np.abs(c.n[:, 1]) < .4); ray = np.sin(np.arctan2(y + 9, u) * 22) > 0; C = mix(C, (150, 84, 82), ray * side * .5); fr = side & ((np.abs(np.abs(u) - 23.4) < .35) & (np.abs(y) < 7.6) | (np.abs(np.abs(y) - 7.4) < .35) & (np.abs(u) < 23.6)); C = mix(C, (206, 158, 82), fr * .9)
        for x0, r in ((-15, 3.4), (15, 3.4), (-7.5, 2), (7.5, 2)): q, a = np.hypot(u - x0, y), np.arctan2(y, u - x0); C = mix(C, (222, 178, 92), (q < r * (.62 + .38 * np.cos(a * 5 - math.pi / 2))) * side * .95)
        return C, R, M, H
    L.append(rbox((54, 19, 54), 1.6, bd.also(art), 2, (4, 2, 4)).at(0, 11.6, 0)); L.append(rbox((55.6, 3, 55.6), .7, ink).at(0, 1.5, 0)); L.append(rbox((55.8, 1.8, 55.8), .75, BR, 2).at(0, 21.2, 0))
    L.append(rbox((49, .6, 49), .2, cloth((92, 62, 84), 1.4)).at(0, 22, 0)); po = rbox((3, 50, 3), .9, BR, 2, (1, 2, 1)).at(-25.5, 47, -25.5); L.append(po); L += [twin(po, 51), twin(po, 0, 0, 51), twin(po, 51, 0, 51)]
    # crown, open in the middle
    o = round_poly([(-27, -27), (27, -27), (27, 27), (-27, 27)], 2.4, 3); i_ = round_poly([(-18, -18), (18, -18), (18, 18), (-18, 18)], 2.4, 3); n = len(o); rings = [(o * .985, 71.8), (o, 72.4), (o, 79.6), (o * .985, 80.6), (o * .95, 81.0), (i_ * 1.02, 81.0), (i_, 80.6), (i_, 72.2), (i_ * 1.02, 71.8), (o * .985, 71.8)]; V = np.concatenate([np.column_stack([q[:, 0], np.full(n, y), q[:, 1]]) for q, y in rings]); T = []
    for a in range(len(rings) - 1):
        for j in range(n): x, y = a * n + j, a * n + (j + 1) % n; T += [(x, x + n, y + n), (x, y + n, y)]
    p = Prim(V, T, bd); p.solid = False; p.crease = 50; p.e = np.repeat([0, .8, 0, .9, .3, 0, .9, 0, 0, 0], n) * .8; L.append(p)
    for y in (72.2, 81.0): f = [(x, y, z) for x, z in o]; L.append(sweep(f, .55, BR, 6, closed=True))
    so = lathe([(0, 0), (1.2, 0), (1.3, .4), (.9, .8), (0, .8)], BR, 8)
    first = None
    for i in range(4):
        for j in range(8):
            q = so if first is None else twin(so); 
            if first is None: first = so.v.copy()
            q.v = (first @ rot(90).T + (-24.5 + j * 7, 76 if j % 7 == 0 else 72.4, 27.3)) @ rot(0, i * 90).T; L.append(q)
    # the claw, on its rail
    L.append(rbox((48, 1.4, 2), .4, TIN).at(0, 70, -9)); L.append(rbox((6, 3, 5), .8, ink, 2).at(12, 69, -9)); L.append(rod((12, 69, -9), (12, 60, -9), .45, TIN, 7)); L.append(lathe([(0, 57.6), (2.8, 57.6), (3.5, 58.4), (3.5, 60), (2.6, 61.2), (1.0, 61.8), (.9, 63.4), (0, 63.4)], BR, 18, soft=1).at(12, 0, -9)); pr = sweep([(2.2, 58.4, 0), (5.4, 57.4, 0), (6.8, 54, 0), (5.6, 51, 0), (2.6, 49.2, 0)], [.8, .75, .7, .6, .35], TIN, 7, smooth=3); v0 = pr.v.copy()
    for i in range(3): q = pr if i == 0 else twin(pr); q.v = v0 @ rot(0, i * -120).T + (12, 0, -9); L.append(q)
    # the desk with stick and buttons, on the boulevard side; the drawer where prizes should come out
    D = rot(0, 90); at = np.array((27, 18, 8)); d = [rbox((26, 5, 7), 1.0, ink, 2).at(0, -1, 3, rx=12), lathe([(1.5, 0), (1.3, .6), (.7, .9), (0, .9)], ink, 12).at(-6, 1.2, 4), sweep([(-6, 1.4, 4), (-6.6, 6.6, 4.5)], .5, TIN, 7), ball(1.75, enamel(CORAL, 1, .18), 14, 9).at(-7, 8, 4.7), lathe([(0, 0), (2.5, 0), (2.5, .4), (1.95, .6), (1.9, 1.2), (1.5, 1.5), (0, 1.6)], enamel(MUST, 1, .22), 16).at(4, 1.0, 4), lathe([(0, 0), (1.6, 0), (1.6, .3), (1.2, .5), (1.1, 1), (0, 1.2)], enamel((104, 156, 128), 1, .22), 14).at(9.4, 1.0, 4)]; L += [q.at(*at, R=D) for q in d]
    L.append(rbox((15, 11, 1.4), .6, BR, 2).at(-13, 9, 27.2)); L.append(rbox((12.4, 8.4, .8), .3, ink).at(-13, 9, 27.8)); L.append(sweep([(-17, 6.4, 28.2), (-17, 6.4, 29.3), (-9, 6.4, 29.3), (-9, 6.4, 28.2)], .4, BR, 6, caps="flat")); return L

def mountain():
    """papier-mache: x 154 .. 240, z -86 .. 0, y from 35.8; the tunnel (r 16 about x 196.5, y 54) goes right through"""
    X0, X1, Z0, Z1 = 153.5, 240.0, -86.0, -1.0; nx, nz = 46, 46; gx, gz = np.linspace(X0, X1, nx + 1), np.linspace(Z0, Z1, nz + 1); GX, GZ = np.meshgrid(gx, gz, indexing="ij"); s_ = lambda x, a, b: step(x, a, b)
    box = lambda x0, x1, z0, z1, h: np.where((GX > x0 - 1.0) & (GX < x1 + 1) & (GZ > z0 - 1) & (GZ < z1 + 1.0), h, 36.); B = np.maximum.reduce([box(164, 179, -84, -20, 75), box(214, 240, -84, -20, 79), box(168, 238, -81, -24, 85), box(182, 230, -78, -36, 98), box(179, 214, -84, -20, 75)])
    from scipy.ndimage import gaussian_filter
    n = lambda f, s, o=4: fbm(np.stack([GX.ravel() * f, GZ.ravel() * f, GX.ravel() * 0], 1), o, s).reshape(GX.shape); peak = lambda x, z, h, w: h * np.exp(-(np.hypot(GX - x, GZ - z) / w) ** 1.15)
    S = np.maximum.reduce([96 + peak(198, -58, 24, 13) , 94 + peak(220, -68, 21, 11), 82 + peak(178, -72, 20, 10)]) * 1.0; S = 36 + (S - 36) * s_(GX, 154, 176) ** .75 * s_(GZ, -2, -40) ** .8 * s_(GZ, -92, -76) ; ridge = 1 - np.abs(n(.055, 6, 4)) * 2; H = np.maximum(gaussian_filter(np.maximum(S + 6 * ridge * s_(S, 40, 60), B), .75), B) + 2.2 * n(.16, 3, 3) * s_(S, 37, 50)
    foot = 36 + 24 * s_(GZ, 0, -19) * (.55 + .5 * n(.05, 11)) + 20 * s_(GX, 153, 166) * (.6 + .5 * n(.06, 12)); H = np.maximum(H, foot); H = np.where((GX < 163.2) & (np.abs(GZ + 53) < 5.5), np.minimum(H, 55.6), H)   # the ledge in front of the hermit's window
    H = np.where((GX <= X0 + .1) | (GZ >= Z1 - .1) | (GZ <= Z0 + .1), 35.6, H)
    V = np.column_stack([GX.ravel(), H.ravel(), GZ.ravel()]); T = []; m = nz + 1
    for i in range(nx):
        for j in range(nz):
            cx, cz = (gx[i] + gx[i + 1]) / 2, (gz[j] + gz[j + 1]) / 2
            if 179.5 < cx < 213.5 and (cz > -20.5 or cz < -84.6): continue
            a, b, c, d = i * m + j, (i + 1) * m + j, (i + 1) * m + j + 1, i * m + j + 1; T += [(a, c, b), (a, d, c)] if (i + j) % 2 else [(a, d, b), (b, d, c)]
    def land(c):
        p = c.p; y, up = p[:, 1], c.n[:, 1]; t = fbm(p * .16, 4, 3); rock = mix((104, 96, 92), (152, 142, 134), np.clip(.5 + t + .25 * np.sin(y * .9 + 5 * fbm(p * .05, 2, 8)), 0, 1)); grass = mix((82, 104, 60), (122, 138, 78), np.clip(.5 + 1.2 * fbm(p * .5, 3, 5), 0, 1)); C = mix(rock, grass, step(up + .4 * t + (60 - y) * .012, .36, .62) * step(y + 14 * t, 82, 62)); sn = step(up + .5 * t + (y - 96) * .022, .52, .74) * step(y + 9 * t, 82, 90); C = mix(C, (214, 224, 238), sn)
        crinkle = np.abs(fbm(p * .55, 3, 12)); return C * (.62 + .38 * c.ao)[:, None], .9 - .25 * sn, 0, (.35 * step(crinkle, 0, .12) + .1 * noise(p * 1.6, 3)) * (1 - .7 * sn)
    LA = Paint(land); q = Prim(V, T, LA); q.solid = False; q.crease = 38; q.set(den=1.25); L = [floor(35.7), q]
    # the wall with the hole in it, both ends, and the inside of the tunnel
    from scipy.interpolate import RegularGridInterpolator as RG
    top = RG((gx, gz), H); cut = lambda s: next(z for z in (gz[::-1] if s > 0 else gz) if (z <= -20.4 if s > 0 else z >= -84.7)); face = lambda z, s: (lambda u, v: np.stack([178.4 + 36.4 * v, (lambda x: (lambda lo, hi: lo + (hi - lo) * u)(np.where(np.abs(x - 196.5) < 16, 54 + np.sqrt((16 ** 2 - (x - 196.5) ** 2).clip(0)), 36), np.maximum(top(np.column_stack([x.clip(X0, X1), np.full(len(x), cut(s))])) + .9, 71)))(178.4 + 36.4 * v), z + s * 1.2 * np.sin(u * 3.0) * noise(np.stack([v * 9, u * 3, u * 0], 1), 3)], 1))
    for z, s in ((-20.4, 1), (-84.4, -1)):
        p = sheet(face(z, s), 6, 24, LA); a, b, c = (p.v[p.f[:, i]] for i in range(3)); p.f = p.f if np.cross(b - a, c - a)[:, 2].sum() * s > 0 else p.f[:, ::-1]; L.append(p.set(whole=True))
    skip = [i for i in range(nx) if 179.5 < (gx[i] + gx[i + 1]) / 2 < 213.5]; zf = next(z for z in gz if z > -21.5)
    for x, s in ((gx[skip[0]], 1), (gx[skip[-1] + 1], -1)):         # the sides of the cutting in front of the tunnel
        p = sheet(lambda u, v, x=x: (lambda z: np.stack([x + 0 * u, 35.6 + (np.maximum(top(np.column_stack([np.full(len(z), x), z])), 35.6) - 35.6) * u, z], 1))(zf + (Z1 - zf) * v), 5, 11, LA); a, b, c = (p.v[p.f[:, i]] for i in range(3)); p.f = p.f if np.cross(b - a, c - a)[:, 0].sum() * s > 0 else p.f[:, ::-1]; L.append(p.set(whole=True))
    br = stone((120, 92, 80), 3, .9, .12, tint=.3); 
    def tube(u, v): t = math.pi * v; r = 15.9 + .3 * noise(np.stack([u * 9, v * 6, u * 0], 1), 2); return np.stack([196.5 - r * np.cos(t), 54 + np.where((v > 0) & (v < 1), r * np.sin(t), -18), -84.2 + 63.8 * u], 1)
    p = sheet(tube, 5, 16, br); a, b, c = (p.v[p.f[:, i]] for i in range(3)); N = np.cross(b - a, c - a); p.f = p.f if (N * (np.array((196.5, 54, 0)) - a) * (1, 1, 0)).sum() > 0 else p.f[:, ::-1]; L.append(p.set(whole=True, den=.6))
    # firs
    fr = foliage_((66, 98, 62)); tr = None; r = np.random.default_rng(3); H0 = lambda x, z: float(top([(np.clip(x, X0, X1), np.clip(z, Z0, Z1))])[0])
    for x, z, s in [(159.5, -14, 1.1), (160.4, -40, 1), (159, -47, .8), (161, -64, 1.1), (159.6, -75, .9), (172, -8, 1), (177, -6, .8), (219, -7, 1), (228, -9, 1.2), (234, -8, .9), (168, -50, 1), (169, -72, 1), (166, -10, .75), (175, -14, 1.05), (223, -13, .85), (163, -31, 1.1), (170, -36, .8), (237, -16, 1.1)]:
        if tr is None: tr = [lathe([(0, 0), (3.6, -.2), (3.3, .5), (1.4, 3.4), (2.7, 3.2), (2.4, 3.8), (1.0, 6), (1.9, 5.9), (1.6, 6.5), (0, 9.6)], fr, 9), lathe([(0, -3), (.6, -3), (.5, .4), (0, .4)], OAKD, 6)]; tv = [q.v.copy() for q in tr]; tr[0].solid = False; w = tr
        else: w = [twin(q) for q in tr]
        for q, v in zip(w, tv): q.v = v @ rot(r.uniform(-5, 5), r.uniform(0, 360)).T * s + (x, H0(x, z) + 1.6, z); q.whole = True; L.append(q)
    return L
def foliage_(rgb):
    def f(c): a = np.asarray(rgb, F); k = cells(c.l * 1.6, 3); up = c.n[:, 1]; return mix(a * .5, a * 1.25, np.clip(step(k, 0, .4) * .7 + up * .3 + .1, 0, 1)) * (.6 + .4 * c.ao)[:, None], .9, 0, .16 * step(k, 0, .4)
    return Paint(f)

PLANK, DARK = wood((126, 98, 72), 3, .7, 1.0), wood((94, 68, 48), 3, .65, 1.0)
def crate():
    w, h, d = 30.0, 24.0, 28.0; L = [floor(), cut((w - .6, h - .6, d - .6), DARK).at(0, h / 2, 0)]; fr = None
    for f in range(4):                                             # boards on the four sides
        W, D = (w, d) if f % 2 == 0 else (d, w); ps = []; r = np.random.default_rng(f)
        for i in range(5): y = 2.4 + (i + .5) * (h - 4.8) / 5; q = cut((W - .4, (h - 4.8) / 5 - .28, .9), PLANK).at(0, y, D / 2 - .5, rz=r.uniform(-.35, .35)); q.seed = 2 + i * 5 + f * 11; ps.append(q)
        for y in (1.3, h - 1.3): ps.append(cut((W + 1, 2.5, 1.0), DARK).at(0, y, D / 2 + .05))
        for s in (-1, 1): ps.append(cut((2.4, h - 5, .9), DARK).at(s * (W / 2 - 1.2), h / 2, D / 2 + .3))
        nl = ball((.34, .34, .2), metal((96, 92, 88), .5, 1), 6, 4).at(-W / 2 + 1.2, 1.4, D / 2 + .55); ps.append(nl); ps += [twin(nl, a, b) for a, b in ((W - 2.4, 0), (0, h - 2.7), (W - 2.4, h - 2.7), (W / 2 - 1.2, 0), (W / 2 - 1.2, h - 2.7))]; R = rot(0, f * 90)
        for q in ps: q.v = q.v @ R.T
        L += ps
    for i in range(6): L.append(cut((w - .2, .9, d / 6 - .3), PLANK).at(0, h - .3, -d / 2 + (i + .5) * d / 6)); L[-1].seed = 40 + i
    return L

def steel(rgb, w=9.0, h=8.0, rust=.5):
    """riveted plates: seams, rows of rivets, rust that runs down from them"""
    b = metal(rgb, .42, 3, .5, (74, 48, 34))
    def f(c, C, R, M, H):
        n = np.abs(c.n); x = np.where(n[:, 0] > np.maximum(n[:, 2], n[:, 1]), c.p[:, 2], c.p[:, 0]); y = np.where(n[:, 1] > .7, c.p[:, 2], c.p[:, 1]); j = np.floor(y / h); u, v = (x / w + (j % 2) * .5) % 1, y / h - j; i = np.floor(x / w + (j % 2) * .5); e = np.minimum(np.minimum(u, 1 - u) * w, np.minimum(v, 1 - v) * h); seam = step(e, .02, .16); du, dv = np.minimum(u, 1 - u) * w - .75, np.minimum(v, 1 - v) * h - .75; ru, rv = ((u * w) % 1.8) - .9, ((v * h) % 1.6) - .8; riv = np.minimum(np.hypot(du, rv), np.hypot(dv, ru)); r_ = step(riv, .34, .16) * (e < 1.3); t = noise(np.stack([i * 2.7, j * 1.9, i * 0], 1), 4)
        k = step(fbm(c.p * (.3, .08, .3), 4, 9) + .25 * (1 - seam), .12, .5) * rust; C = C * ((.92 + .16 * t) * (.5 + .5 * seam))[:, None]; C = mix(C, (122, 74, 46), k * .8); C = mix(C, np.minimum(np.asarray(rgb, F) * 1.5, 240), r_ * .35); return C, np.clip(R + .1 + .35 * k, 0, .95), M * .35 * (1 - .8 * k), H + .1 * seam + .14 * r_
    return b.also(f)
GUN, PLATE, RUST = steel((104, 110, 118)), steel((128, 134, 140), 7, 7), steel((132, 96, 72), 8, 8, 1)
IR = metal((88, 92, 98), .5, 2, .5).also(lambda c, C, R, M, H: (C, R, M * .4, H))
def slit(x, y, z, w, ry=0):
    L = [rbox((w + 2.4, 1.3, 1.2), .35, IR).at(0, 1.6, 0), rbox((w + 2.4, 1.1, 1.2), .35, IR).at(0, -1.8, 0), rbox((1.3, 4.6, 1.2), .35, IR).at(-w / 2 - .6, 0, 0), rbox((1.3, 4.6, 1.2), .35, IR).at(w / 2 + .6, 0, 0), rbox((w + 3, .8, 2.8), .3, IR).at(0, 2.7, 1, rx=8)]
    return [q.at(x, y, z, ry=ry) for q in L]
def gatehouse():
    """piers and lintel over the gate; middle of the gate on the floor"""
    L = [floor()]
    for s in (-1, 1):
        L.append(rbox((9, 52, 17), .7, GUN, 2, (1, 4, 1), grain=1).at(s * 19, 26, 0)); L.append(rbox((10.4, 3.2, 18.4), .8, RUST, 2).at(s * 19, 1.6, 0)); L.append(rbox((1.8, 48, 1.4), .4, TIN, grain=1).at(s * 15.4, 26.5, 9)); L.append(rbox((10.2, 2, 18), .6, IR, 2).at(s * 19, 50.4, 0))
        b = ball((.95, .95, .7), TIN, 10, 6).at(s * 21.4, 8, 8.7); L.append(b); L += [twin(b, 0, i * 12) for i in range(1, 4)]
        L.append(lathe([(0, 0), (2.7, 0), (2.7, .7), (2.3, 1), (0, 1)], IR, 14).at(s * 19, 45, 10)); L += [sweep([(s * 19 + a, 45.6, 10 + c), (s * 19 + a, 48.6, 10 + c), (s * 19, 50.4, 10)], .22, IR, 5, smooth=2) for a, c in ((2.3, 0), (-2.3, 0), (0, 2.3))]
        # a brace, bent in the corner
        L.append(plate(curve([(s * 14.4, 40), (s * 14.0, 46), (s * 11, 50), (s * 6, 52)], 4).tolist() + [(s * 14.4, 52)], 9, .5, IR, 1))
    o = round_poly([(-24.5, 52), (24.5, 52), (24.5, 63), (21.5, 66), (-21.5, 66), (-24.5, 63)], 1.4, 3); L.append(plate(o, 19, .8, steel((84, 89, 96)), 2)); L.append(rbox((51, 2, 21), .7, PLATE, 2).at(0, 66.4, 0))
    for x in (-18, -9, 0, 9, 18): L.append(rbox((5.4, 4.6, 19), .8, GUN, 2).at(x, 69.2, 0))
    return L
def keep():
    """the tower on the right: middle at x = 0, z = 0 (the game: 60, -4), from y = 27"""
    L = [floor(27, 24)]
    def block(y0, y1, w0, d0, w1, d1, paint):
        q = rbox((2, y1 - y0, 2), 0, paint, 1, (1, 4, 1)); V, T, E = [], [], []; k = 5; o = lambda w, d: round_poly([(-w / 2, -d / 2), (w / 2, -d / 2), (w / 2, d / 2), (-w / 2, d / 2)], 1.3, 2); n = len(o(w0, d0))
        for i in range(k + 1): t = i / k; P = o(w0 + (w1 - w0) * t, d0 + (d1 - d0) * t); V += [(x, y0 + (y1 - y0) * t, z) for x, z in P]
        for i in range(k):
            for j in range(n): a, b = i * n + j, i * n + (j + 1) % n; T += [(a, a + n, b + n), (a, b + n, b)]
        p = Prim(V, T, paint); p.crease = 40; p.solid = False; return p
    L.append(block(27, 53, 29.4, 27.4, 28.6, 26.6, PLATE)); L.append(block(53, 79.6, 26.6, 24.6, 25.6, 23.6, GUN))
    for y, w in ((53, 33), (79.6, 33)): L.append(rbox((w, 2.4, 30), .8, IR, 2).at(0, y, 0))
    for s in (-1, 1): L.append(sweep([(s * 14.8, 27, 13.6), (s * 13.6, 53, 12.9), (s * 12.9, 78.4, 12.3)], 1, IR, up=(0, 0, 1), section=[(-1.5, -1), (1.5, -1), (1.5, .6), (1.1, 1), (-1.1, 1), (-1.5, .6)]))
    rv = ball((.8, .8, .5), TIN, 9, 5).at(-14.6, 31, 14.7); L.append(rv); L += [twin(rv, (.0 if s < 0 else 29.2) + (1 if s < 0 else -1) * i * .36, i * 9, -.24 * i) for s in (-1, 1) for i in range(6) if s > 0 or i]
    L.append(rbox((12, 15, .9), .35, RUST).at(10, 38, 14.1, rz=-4)); L.append(rbox((9, 7, .9), .3, PLATE).at(-7, 45, 13.9, rz=3)); 
    for x in (-13, -4.5, 4.5, 13): L.append(rbox((4.6, 3.4, 1.8), .6, IR, 2).at(x, 82, -13.6))
    lad = [sweep([(x, 27, -14.6), (x, 80, -13.4)], .5, TIN, 6) for x in (-3, 3)]; L += lad; r = rod((-3, 31, -14.5), (3, 31, -14.5), .4, TIN, 6); L.append(r); L += [twin(r, 0, i * 5, .1 * i) for i in range(1, 10)]; return L
def post():
    """the command post: middle at x = 0, z = -17"""
    L = [rbox((30, 27, 13), .9, steel((82, 87, 94), 7.5, 9), 2).at(0, 79, -17), rbox((26, 12, 1), .4, RUST).at(0, 72, -10.4), rbox((33.4, 2.2, 17.4), .9, PLATE, 2).at(0, 93, -16.5)] + slit(0, 88, -10.2, 23)
    for s in (-1, 1): L.append(rbox((2.4, 66, 2.4), .6, IR, 1, (1, 3, 1), grain=1).at(s * 13, 33, -20)); L += slit(s * 15.4, 84, -17, 7, s * 90)
    for y in (18, 42): L.append(sweep([(-13, y, -20), (13, y + 20, -20)], .7, IR, 6)); L.append(sweep([(13, y, -20), (-13, y + 20, -20)], .7, IR, 6))
    f = [(s * 15, 94, z) for s, z in ((-1, -24), (-1, -10), (1, -10), (1, -24))]; L += [rod(p, (p[0], 100, p[2]), .5, TIN, 6) for p in f]; L.append(sweep([(p[0], 100, p[2]) for p in f], .5, TIN, 6)); L.append(rod((13, 94, -22), (13, 124, -22), .55, TIN, 7)); L += [rod((9 + i, 106 + i * 6, -22), (17 - i, 106 + i * 6, -22), .3, TIN, 5) for i in range(3)]
    L.append(lathe([(0, 94), (1.6, 94), (1.2, 95), (.9, 100), (0, 100)], IR, 10).at(-10, 0, -20)); d = lathe([(0, 0), (2.4, .3), (4.4, 1.3), (5.6, 2.8), (5.8, 2.8), (5.7, 3.1), (5.4, 3.1), (4.2, 1.8), (2.2, .8), (0, .5)], TIN, 22); d.at(-10.6, 101, -19, rx=66, rz=10); L.append(d); L.append(sweep([(-10.8, 101.6, -18), (-11.4, 103.8, -13)], .35, IR, 6)); return L
def dense(fn, k):
    def f():
        L = fn()
        for p in L: p.set(den=p.den * k)
        return L
    return f
THINGS = dict(bay=dense(bay, 1.15), tower=dense(tower, 1.25), claw=claw, mountain=mountain, crate=crate, gatehouse=gatehouse, keep=keep, post=post)
