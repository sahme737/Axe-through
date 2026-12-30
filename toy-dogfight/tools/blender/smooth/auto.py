"""Sculpts a thing from the list of parts it is drawn with (tools/harness/dump_specs.luau -> specs.json, env SMOOTH_SPECS).
What has the same colour melts together, every edge is round, the colours, wear and dirt go into the pictures. figure(set) gives what
rook.py gives; every piece is drawn about 7 units large whatever its true size (SCALE: units for a stud, export.py divides by it)."""
import json, os
from sdf import *
from rook import metalpaint, leather, flat
import planes as PN
BIG = 7.0
# melt: how far shapes of one colour run into each other, soft: how round an edge is (shares of the smaller side), tris: triangles for the
# largest piece; size: room in the picture
STYLE = dict(
    rexy=dict(melt=.9, cap=.40, soft=.46, lump=.045, tris=1500, least=420, over=dict(Rexy=dict(n=6000, room=.55, fine=2.2), RexyHead=dict(n=4200, room=1.3, fine=2.2), RexyJaw=dict(n=1500), RexyLeg=dict(n=1300), RexyTail1=dict(n=800, room=.5), RexyTail2=dict(n=800, room=.5), RexyTail3=dict(n=800, room=.5), RexyTail4=dict(n=800, room=.45), RexyTail5=dict(n=500, room=.4), RexyTail6=dict(n=600, room=.4),
                   RexyCollar=dict(melt=.35, soft=.25, lump=0, n=2600), RexyPlatesL=dict(melt=.35, soft=.22, lump=0, room=.6), RexyPlatesR=dict(melt=.35, soft=.22, lump=0, room=.6))),
    motherduck=dict(over=dict(MotherDuck=dict(melt=1.6, cap=.55, caps=dict(Orange=.10), n=5200, room=1.2, clean=True, fine=2.0), MotherDuckHat=dict(n=1600, soft=.3))),
    tide=dict(tris=1500, over=dict(Galleon=dict(n=7000, room=1.6, fine=2.0), GalleonMast=dict(n=3800, room=1.1, fine=1.6))),
    guards=dict(tris=1800, soft=.36, over=dict(tank=dict(n=2400), gun=dict(n=1500), boat=dict(n=3600, melt=.12, cap=.05), bomber=dict(n=3600, melt=.1, cap=.05), alarm=dict(n=3000), pilot=dict(n=1700), gunBarrel=dict(n=1100), gunTurret=dict(n=1400), tankTurret=dict(n=1400), alarmKey=dict(n=300, room=.45), boatKey=dict(n=300, room=.45), bomberKey=dict(n=300, room=.45), tankKey=dict(n=300, room=.45), blimpPropeller=dict(n=300, room=.4), bomberPropeller=dict(n=300, room=.4))),
    loot=dict(over=dict(GoldenEgg=dict(n=4200, room=1.3, soft=.35, fine=2.0), ShopKey=dict(n=3200, fine=2.0), Parachute=dict(n=1100))),
    pickups=dict(least=700, soft=.42), missiles=dict(least=800, soft=.26, over=dict(party=dict(n=2200), pickle=dict(n=2400, melt=.7, cap=.35), duck=dict(n=2200, melt=.6, cap=.35))),
    train=dict(tris=1500, melt=.12, cap=.06, soft=.1, skip=[c + "Axle" + str(i) for c in ("engine", "coach", "prize") for i in range(1, 5)], over=dict(engine=dict(n=3600, room=1.4), coach=dict(n=1700), prize=dict(n=1300))),
    keep=dict(least=500, soft=.4),
    mission=dict(least=700, soft=.3, melt=.2, cap=.08, over=dict(lighttower=dict(n=2400), lighthead=dict(n=1800, soft=.24), alarm=dict(n=2400, soft=.2), crane=dict(n=3800, room=1.3, fine=1.9), basket=dict(n=2600, fine=2.0), fin=dict(n=700, room=.9))))
def prim(s, U, soft):
    z = np.array(s["z"], float) * U; c = np.array(s["c"][:3]) * U; R = np.array(s["c"][3:], F).reshape(3, 3); kind = s["s"]; h = z / 2
    if kind == "Ball": f = lambda p: ell(p, c, np.maximum(h, .02), R)
    elif kind == "Cyl":
        r = min(soft * min(z[0], z[1]), .10); f = lambda p: drum(p, c, z[1] / 2, max(h[0], .015), min(r, h[0] * .9, z[1] * .45), R, axis=0)
    elif kind == "Wedge":
        r = min(soft * z.min(), .10 if soft < .3 else .2); n = np.array((0, z[2], -z[1]), F); n = n / np.linalg.norm(n)       # the slope falls towards -Z
        f = lambda p: smax(box(p, c, np.maximum(h, .015), min(r, h.min() * .9), R), local(p, c, R) @ n, min(r, h.min() * .9))
    else: r = min(soft * z.min(), .14 if soft < .3 else .26); f = lambda p: box(p, c, np.maximum(h, .015), min(r, h.min() * .9), R)
    return f, c.astype(F), float(np.linalg.norm(h)), float(z.min())
def union(prims, melt_, cap=.22, lump=0):
    """many shapes, each looked at only where it matters"""
    def f(p):
        d = np.full(len(p), 1e3, F)
        for g, c, R, small in prims:
            k = min(melt_ * small, cap); far = np.sqrt(((p - c) ** 2).sum(1)) - R; m = far < d + k
            if m.all(): d = smin(d, g(p).astype(F), k)
            elif m.any(): d[m] = smin(d[m], g(p[m]).astype(F), k)
        if lump: d = d + lump * fbm(p, 1.7, 3).astype(F)                                    # nothing that grew is quite even
        return d
    return f
def wood(c):
    c = np.array(c, F)
    def f(p, n, ao, e):
        g = noise(p * np.array([7, 7, .8], F), 2.2) + .5 * noise(p * np.array([22, 22, 1.2], F), 2, 3); wear = np.clip((e - .15 + .4 * fbm(p, 9, 3, 5)) * 2, 0, 1); col = c * (1 + .20 * g + .10 * fbm(p, 1.2, 3))[:, None]; return col + (c * 1.35 + 14 - col) * wear[:, None] * .7, np.clip(.62 + .1 * g, .3, .9), np.zeros(len(p), F)
    return f
def cloth(c):
    c = np.array(c, F); return lambda p, n, ao, e: (c * (1 + .12 * fbm(p, 2.2, 4) + .06 * noise(p, 60))[:, None], np.full(len(p), .88, F), np.zeros(len(p), F))
def bone(c):
    c = np.array(c, F)
    def f(p, n, ao, e): v = fbm(p, 2.4, 4); k = np.clip(.5 + .5 * v, 0, 1); col = c * (1 + .10 * v)[:, None]; dirt = np.clip((.80 - ao) * 1.6 + .25 * k, 0, 1); col = col + (np.array((96, 72, 46), F) - col) * dirt[:, None] * .7; hi = np.clip(e * 1.6, 0, 1); return col + (np.array((236, 224, 196), F) - col) * hi[:, None] * .5, .62 + .12 * v, np.zeros(len(p), F)
    return f
def enamel(c, rough):
    """painted tin or plastic: chips on the edges, dirt in the corners"""
    c = np.array(c, F)
    def f(p, n, ao, e):
        v = fbm(p, 1.8, 4); w = fbm(p, 7, 3, 4); chip = np.clip((e - .26 + .5 * fbm(p, 8, 3, 9)) * 3, 0, 1); col = c * (1 + .06 * v)[:, None]; col = col + (np.array((30, 26, 24), F) - col) * (.16 * np.clip(v + .2, 0, 1) + .10 * np.clip(w, 0, 1))[:, None]; lite = c * .7 + 74; return col + (lite - col) * chip[:, None] * .7, np.clip(rough + .12 * v + .05 * w, .16, .9), np.zeros(len(p), F)
    return f
def paint_of(s):
    c, m = s["k"], s["m"]
    if m in ("Metal", "DiamondPlate", "CorrodedMetal", "Foil"): return metalpaint(c, .42 if max(c) < 120 else .32, tuple(min(255, int(x * 1.25 + 26)) for x in c))
    if m in ("Wood", "WoodPlanks"): return wood(c)
    if m in ("Fabric", "Cardboard"): return cloth(c)
    if m == "Leather": return leather(c, .5)
    if m in ("Limestone", "Sandstone", "Concrete"): return bone(c)
    return enamel(c, np.clip(.52 - s["r"] * 1.3, .22, .8))
# ---- by hand: what a row of parts cannot be -----------------------------------------------------------------
ST, FULL = (-19, -16.5, -13, -7, 0, 8, 14, 18.5), (.06, .4, .7, .93, 1, .98, .9, .8); LV, WD = (-4, -.6, 2.8, 6.2, 9.4, 12.4), (2.4, 6, 8.2, 9.3, 9.6, 9.1)   # client/OpArt.luau hull()
from scipy.interpolate import PchipInterpolator as Pch
def hull(specs, U):
    """the Black Tide: one bent hull with planks laid along it, instead of a wall of boxes"""
    keep = [s for s in specs if s["z"][:2] != [12, 11] and not (s["s"] == "Block" and abs(s["z"][2] - 1.1) < .01 and s["z"][1] > 2 and s["slot"] in ("Wood", "WoodDark", "WoodPale", "Oxblood")) and not (1.59 < s["z"][2] < 1.71 and s["z"][1] < .7) and not (s["slot"] == "Rope" and abs(s["z"][0] - 14.3) < .1)]; keep = [{**s, "z": [6.6, .8, 5], "c": [0, 11, -12.4] + s["c"][3:]} if s["z"][0] == 11 and s["slot"] == "WoodPale" else s for s in keep]; full, wide = Pch(ST, FULL), Pch(LV, WD)
    def at(p): q = p / U; z = q[:, 2]; y = q[:, 1] - (z / 19) ** 2 * 1.9; rake = np.where(z < -15, (y - 12) * -.32, np.where(z > 15, (y - 4) * .2, 0)); return q[:, 0], y, z - rake
    def side(p):
        x, y, z = at(p); w = wide(np.clip(y, -4, 12.4)) * full(np.clip(z, -19, 18.5)) + .45; d = np.maximum((np.abs(x) - w) * .72, np.maximum(np.maximum(-4.3 - y, y - 12.5), np.maximum(-19.4 - z, z - 18.9))); d = smax(d, y - 12.5, .5); return (smax(d, -np.maximum(np.maximum((np.abs(x) - w + 1.0) * .72, 10.2 - p[:, 1] / U), np.abs(z) - 17.6), .3) * U).astype(F)      # hollow above the deck
    def strip(y0, h, out):                                                                 # a rail along the side, as far as the stem
        def f(p): x, y, z = at(p); w = wide(np.clip(y, -4, 12.4)) * full(np.clip(z, -19, 18.5)) + .45; a, b = np.abs((np.abs(x) - w) * .8 - out + .3) - .3 - out * .5, np.abs(y - y0) - h; return (np.maximum(smax(a, b, .2), np.maximum(-19.2 - z, z - 18.6)) * U).astype(F)
        return f
    H = 1.13                                                                               # height of a plank
    def lines(p):
        x, y, z = at(p); r = np.floor((y + 4) / H); a = np.abs((y + 4) / H - np.round((y + 4) / H)) * H; o = (z + 40 + r * 3.7) / 8.2; b = np.abs(o - np.round(o)) * 8.2; return np.minimum(a, b).astype(F), r + 13 * np.floor(o + .5)
    def paint(p, n, ao, e):
        x, y, z = at(p); L, plank = lines(p); c = np.zeros((len(p), 3), F) + (70, 48, 36)
        for a, b, col in ((-.6, 2.8, (104, 72, 48)), (6.2, 9.4, (112, 33, 32)), (9.4, 13, (104, 72, 48))): c[(y >= a) & (y < b)] = col
        h = np.sin(plank * 12.9898) * 43758.5; h = h - np.floor(h); c = c * (.78 + .44 * h)[:, None]; g = noise(np.stack([x * .6, y * 5, z * .5], 1).astype(F), 1.6) + .5 * noise(np.stack([x, y * 14, z * .7], 1).astype(F), 1.6, 4); c = c * (1 + .16 * g)[:, None]
        wet = step(-y, 1.2, 3.6); c = c + (np.array((34, 44, 34), F) - c) * (.65 * wet * (.7 + .3 * fbm(p, 4)))[:, None]; c = c * (1 - .72 * np.exp(-(L / .07) ** 2))[:, None]; wear = np.clip((e - .2 + .4 * fbm(p, 6, 3)) * 2, 0, 1); c = c + (np.array((156, 124, 90), F) - c) * wear[:, None] * .5
        nail = np.abs(((z + 40 + np.floor((y + 4) / H) * 3.7) / 8.2 + .5) % 1 - .5) * 8.2; return c, np.clip(.62 - .25 * wet + .1 * g, .2, .9), np.zeros(len(p), F)
    def height(p): L, k = lines(p); x, y, z = at(p); h = np.sin(k * 12.9898) * 43758.5; return U * (-.09 * np.exp(-(L / .06) ** 2) + .05 * (h - np.floor(h)) + .012 * noise(np.stack([x, y * 14, z * .7], 1).astype(F), 1.6, 4))
    return keep, dict(side=side, wale=strip(6.3, .3, .3), rail=strip(12.6, .42, .45)), dict(side=paint, wale=wood((142, 104, 66)), rail=metalpaint((176, 128, 52), .34, (236, 196, 110))), dict(side=height, wale=lambda p: .004 * noise(p, 9), rail=lambda p: .003 * fbm(p, 9, 3))
def sails(specs, U):
    keep = [s for s in specs if s["slot"] not in ("Sail", "SailDark")]; K = [(25, 14.4, 12), (17, 34, 8.6)]
    def uv(q, w, y, h): x, v = q[:, 0] / w, (y - q[:, 1]) / h; return x, v, -.8 - 3.6 * (1 - np.clip(x * 2, -1, 1) ** 2 * .8) * (1 - np.clip(v * 1.7, -1, 1) ** 2 * .7)
    def sheet(p):
        q = p / U; out = []
        for i, (w, y, h) in enumerate(K):
            x, v, z = uv(q, w, y, h); ripple = .10 * np.sin(x * 34 + 2 * v) * (v + .5) + .16 * np.cos(x * 7 * 2 * np.pi) * np.exp(-(v + .5) * 5); hem = h / 2 + .9 + .8 * noise(np.stack([q[:, 0], 0 * x, 0 * x], 1).astype(F), .55, i + 2) + .35 * noise(np.stack([q[:, 0], 0 * x, 0 * x], 1).astype(F), 2.1, i); side = np.abs(q[:, 0]) - w / 2 + .5 * (.25 - v * v) + .25 * noise(np.stack([0 * x, q[:, 1], np.sign(x)], 1).astype(F), .8, 5)
            hx, hy = ((5 - 3) / 7 * w, y - h / 3) if i == 0 else ((1 - 3) / 7 * w, y - h / 3); r = np.sqrt((q[:, 0] - hx) ** 2 + (q[:, 1] - hy) ** 2); a = np.arctan2(q[:, 1] - hy, q[:, 0] - hx); hole = 1.25 + .3 * np.sin(a * 5 + 1) + .18 * np.sin(a * 11)
            d = np.maximum(np.maximum(np.abs(q[:, 2] - z - ripple) - .13, np.maximum(side, np.maximum(y - q[:, 1] - hem, q[:, 1] - y - h / 2 - .3))), hole - r); out.append(d * .6)
        return (np.min(out, axis=0) * U).astype(F)
    def paint(p, n, ao, e):
        q = p / U; i = q[:, 1] > 25; w = np.where(i, 17, 25); f = np.abs(q[:, 0] / w * 7 - np.round(q[:, 0] / w * 7)) * w / 7; y = np.where(i, 34, 14.4); h = np.where(i, 8.6, 12); v = (y - q[:, 1]) / h; g = np.abs((v + .5) * 3 - np.round((v + .5) * 3)) * h / 3
        cell = np.round(q[:, 0] / w * 7 - .5) + 7 * np.floor((v + .5) * 3) + 3 * i; k = np.sin(cell * 12.9898) * 43758.5; k = k - np.floor(k); c = np.array((190, 172, 136), F) * (.80 + .22 * k + .10 * fbm(p, 2, 4))[:, None]; stain = np.clip(fbm(p, 1.1, 4, 8) + .1 + .5 * v, 0, 1); c = c + (np.array((104, 82, 54), F) - c) * (.5 * stain)[:, None]
        seam = np.minimum(f, g); c = c * (1 - .45 * np.exp(-(seam / .07) ** 2))[:, None]; return c, np.full(len(p), .92, F), np.zeros(len(p), F)
    return keep, dict(sheet=sheet), dict(sheet=paint), dict(sheet=lambda p: .003 * noise(p, 40))
def bow(specs, U):
    """the key's ring, round instead of sixteen short rods"""
    gold = metalpaint((206, 158, 66), .32, (255, 224, 108)); return [s for s in specs if abs(s["z"][1] - .85) > .01], dict(bow=lambda p: ring(p, np.array((0, 4.4 * U, 0), F), 2.95 * U, .43 * U, axis=2)), dict(bow=gold), dict(bow=lambda p: .003 * fbm(p, 9, 3))
def shark(specs, U):
    """the fin and the wet back under it: thick in front, thin and torn behind"""
    from scipy.interpolate import CubicSpline
    lead = CubicSpline((0, .35, .7, 1), ((-3.1, -.5), (-1.0, 1.75), (1.35, 3.95), (3.75, 4.95)))(np.linspace(0, 1, 14)); tail = CubicSpline((0, .3, .65, 1), ((3.75, 4.95), (2.95, 3.5), (2.75, 1.4), (3.5, -.5)))(np.linspace(0, 1, 14)[1:]); out = np.concatenate([lead, tail])
    def fin(p):
        q = p / U; d = poly2(q[:, 2], q[:, 1], out); nick = np.sqrt((q[:, 2] - 2.55) ** 2 + (q[:, 1] - 2.3) ** 2) - .30; d = smax(d, -nick, .06); d = smax(d, -(np.sqrt((q[:, 2] - 2.72) ** 2 + (q[:, 1] - 3.2) ** 2) - .13), .04)
        half = .40 * (1 - .10 * np.clip(q[:, 1], -.5, 5)) * np.sqrt(np.clip(-d / 1.1, 0, 1)) + .015; return (smin(np.maximum(d, np.abs(q[:, 0]) - half) * .8, ell(q, (0, -.35, .6), (.95, .72, 4.1)), .45) * U).astype(F)
    def skin(p, n, ao, e):
        q = p / U; v = fbm(p, 1.8, 4); c = np.array((38, 46, 56), F) * (1 + .22 * v)[:, None]; pale = step(q[:, 2], 1.6, 3.4) * .35; c = c + (np.array((86, 98, 108), F) - c) * pale[:, None]
        for a, b in (((-.3, 1.2), (.9, 2.1)), ((0, .8), (1.3, 1.6)), ((.9, 3.0), (1.7, 3.5))):
            a, b = np.array(a), np.array(b); t = np.clip(((q[:, 2] - a[0]) * (b - a)[0] + (q[:, 1] - a[1]) * (b - a)[1]) / ((b - a) @ (b - a)), 0, 1); m = np.exp(-(((q[:, 2] - a[0] - t * (b - a)[0]) ** 2 + (q[:, 1] - a[1] - t * (b - a)[1]) ** 2) / .0022)) * .6; c = c + (np.array((150, 158, 162), F) - c) * m[:, None]
        return c, np.clip(.24 + .08 * v, .12, .5), np.zeros(len(p), F)
    return [], dict(hide=fin), dict(hide=skin), dict(hide=lambda p: .004 * noise(p, 26))
def torch(specs, U):
    """the searchlight itself: a round spun housing with cooling ribs in place of its box; the lens stays a part that shines"""
    green, tin, dark = enamel((74, 88, 60), .38), metalpaint((150, 154, 158), .32, (220, 224, 228)), flat((24, 25, 28), .6); f = lambda g: (lambda p: (g(p / U) * U).astype(F)); sw = lambda p: p[:, [0, 2, 1]]
    house = f(lambda q: cut(loft(sw(q), [(-6.3, 5.95, 5.95), (-4.6, 5.8, 5.8), (-1.5, 5.6, 5.6), (1.6, 4.9, 4.9), (3.6, 3.8, 3.8), (4.8, 2.4, 2.4)], .4), drum(q, (0, 0, -6.6), 5.45, .9, .1, axis=2), .1))
    ribs = f(lambda q: np.min([ring(q, (0, 0, z), r, .30, axis=2) for z, r in ((-3.9, 5.75), (-2.4, 5.66), (-.9, 5.50), (.6, 5.2))], axis=0))
    rim = f(lambda q: np.minimum(ring(q, (0, 0, -6.45), 5.75, .52, axis=2), np.minimum(drum(q, (0, 0, 5.1), 2.1, .5, .2, axis=2), np.min([drum(q, (s * 5.75, 0, 0), 1.3, .7, .2, axis=0) for s in (-1, 1)], axis=0))))
    vent = f(lambda q: np.minimum(np.min([box(q, (0, 5.55, z), (1.7, .5, .22), .12) for z in (-3.15, -1.65, -.15)], axis=0), np.min([ell(q, (6.02 * math.cos(a), 6.02 * math.sin(a), -6.5), (.34, .34, .5)) for a in np.arange(8) * math.pi / 4 + .39], axis=0)))
    return [], dict(house=house, ribs=ribs, rim=rim, vent=vent), dict(house=green, ribs=green, rim=tin, vent=dark), dict(house=lambda p: .003 * fbm(p, 6, 3), rim=lambda p: .003 * fbm(p, 9, 3))
HAND = dict(fin=shark, lighthead=torch, ShopKey=bow, Galleon=hull, GalleonMast=sails)

def figure(name):
    data = json.load(open(os.environ.get("SMOOTH_SPECS", "/tmp/specs.json")))[name]; st = dict(melt=.35, soft=.22, tris=1600, least=260, over={}); st.update(STYLE.get(name, {})); P, PAINT, HEIGHT, BOX, TRIS, SIZE, FINE, SCALE, COL = ({} for _ in range(9)); SLOT = {}
    if name == "mission": data["fin"] = dict(specs=[dict(s="Block", z=[1.95, 6.1, 9.0], c=[0, 2.0, .6, 1, 0, 0, 0, 1, 0, 0, 0, 1], slot="hide", k=[38, 46, 56], m="SmoothPlastic", r=.16)])
    for n in sorted(data):
        if n in st.get("skip", ()): continue
        one = data[n]; o = {**st, **st["over"].get(n, {})}; tint = one.get("tint"); sp = one["specs"]; ext = np.array([np.abs(np.array(s["c"][3:]).reshape(3, 3)) @ (np.array(s["z"]) / 2) for s in sp]); at = np.array([s["c"][:3] for s in sp]); lo, hi = (at - ext).min(0), (at + ext).max(0); U = BIG / (hi - lo).max(); SCALE[n] = U; groups = {}
        extra = HAND[n](sp, U) if n in HAND else None; sp = extra[0] if extra else sp
        for s in sp: groups.setdefault(s["slot"], []).append(s)
        P[n] = {}; area = 0
        for slot, group in groups.items():
            key = f"{n}.{slot}"; P[n][key] = union([prim(s, U, o["soft"]) for s in group], o["melt"], o.get("caps", {}).get(slot, o.get("cap", .22)), o.get("lump", 0)); s = group[0]; COL[key] = s["k"]
            if tint and slot.startswith(tint):
                SLOT[n] = tint; f = PN.tint(None, None, None, .42)
                if slot != tint: g = f; f = lambda p, n_, ao, e, g=g: (lambda c, r, m, a: (c, r, m, np.maximum(a, .22)))(*g(p, n_, ao, e))
                PAINT[key] = f
            else: PAINT[key] = paint_of(s)
            if o.get("clean") and slot != "Ink": PAINT[key] = lambda p, n_, ao, e, c=np.array(s["k"], F): (c * (1 + .03 * fbm(p, 1.5, 3) + .10 * np.clip(-e, 0, .5))[:, None], np.full(len(p), .20, F), np.zeros(len(p), F))
            m = s["m"]
            if m in ("Wood", "WoodPlanks"): HEIGHT[key] = lambda p: .004 * noise(p * np.array([22, 22, 1.2], F), 2, 3)
            elif m == "Limestone": HEIGHT[key] = lambda p: .010 * fbm(p, 5, 4)
            elif m == "Fabric": HEIGHT[key] = lambda p: .003 * noise(p, 45)
            elif m == "Metal": HEIGHT[key] = lambda p: .003 * fbm(p, 9, 3)
        if extra: P[n].update({f"{n}.{k}": v for k, v in extra[1].items()}); PAINT.update({f"{n}.{k}": v for k, v in extra[2].items()}); HEIGHT.update({f"{n}.{k}": v for k, v in extra[3].items()}); COL.update({f"{n}.{k}": (150, 120, 90) for k in extra[1]})
        for k, v in o.get("height", {}).items(): HEIGHT[f"{n}.{k}"] = v
        BOX[n] = (lo * U - .3, hi * U + .3); TRIS[n] = int(o.get("n") or np.clip(o["least"] + 34 * len(sp), o["least"], o["tris"])); SIZE[n] = o.get("room", 1); FINE[n] = o.get("fine", 2.6)
    cols = math.ceil(math.sqrt(len(P) * 1.6)); rows = math.ceil(len(P) / cols); spot = {n: (None, V_((i % cols - (cols - 1) / 2) * 7.6, ((rows - 1) / 2 - i // cols) * 7.0, 0)) for i, n in enumerate(P)}; far = max(cols * 7.6 / 1.5, rows * 7.0) * 3.4  # side by side for look.py
    cams = dict(grid=((-far * .42, far * .85, far * .22), (0, 0, 0), 85), gridb=((far * .42, -far * .85, far * .3), (0, 0, 0), 85))
    return dict(PIECES=P, STAND=rows * 3.6 + 3, FACE=0, CAMS=cams, PAINT=PAINT, HEIGHT=HEIGHT, BOX=BOX, AT=spot, TRIS=TRIS, SIZE=SIZE, FINE=FINE, SCALE=SCALE, SLOT=SLOT, COL=COL, AOR=2.5, AUTO=True, CAGE=.05)
def V_(*a): return np.array(a, float)
