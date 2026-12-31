"""General Rook as a sculpted figure. Same joints, sizes and design as src/shared/GeneralModel.luau, one round surface per joint.
PIECES[joint] = { material: shape }, in the space of the joint."""
from sdf import *

# ---- the face -------------------------------------------------------------------------------------------
def eyeline(ax):
    """the narrow opening between the lids: lower edge, upper edge at a distance ax from the middle"""
    u = np.clip((ax - .2) / .098, -1.05, 1.05); bow = np.sqrt(np.clip(1 - u * u, 0, None)); mid = .962 + .02 * u
    return mid - .031 * bow, mid + .026 * bow ** .7

def face(p):
    q = mirror(p); ax, y, z = q.T
    d = ell(q, (0, .95, .05), (.425, .48, .49))
    d = smin(d, box(q, (0, .74, -.13), (.25, .33, .27), .19), .12)
    d = smin(d, cone(q, (.35, .62, .05), (.165, .355, -.32), .08, .08), .11)              # the edge of the jaw
    d = smin(d, ell(q, (0, .355, -.385), (.165, .105, .10)), .07)                          # chin
    d = cut(d, ell(q, (0, .33, -.505), (.016, .05, .03)), .035)
    d = smin(d, cone(q, (.215, .85, -.365), (.385, .89, -.12), .07, .068), .07)        # cheekbone
    d = cut(d, ell(q, (.375, .625, -.315), (.10, .165, .17), rot(0, 20, 0)), .09)             # hollow under it
    d = smin(d, cone(q, (.06, 1.075, -.425), (.31, 1.09, -.25), .066, .075), .09)            # brow bone
    d = smin(d, ell(q, (0, 1.19, -.29), (.27, .15, .17)), .08)
    d = cut(d, ell(q, (.198, .965, -.535), (.115, .068, .125), rot(0, -14, 0)), .05)       # eye sockets
    d = cut(d, ell(q, (.47, 1.02, -.20), (.06, .12, .12)), .09)                    # temples
    # lids: a ball, opened by a slit
    lid = ell(q, (.2, .965, -.372), .112); lo, up = eyeline(ax)
    d = smin(d, lid, .022)
    d = smin(d, tube(q, [(.105, .993, -.468), (.15, 1.004, -.489), (.21, 1.012, -.487), (.29, 1.0, -.436)], .0125), .014)  # upper lid, heavy
    d = smin(d, tube(q, [(.108, .936, -.455), (.16, .912, -.476), (.23, .912, -.472), (.29, .94, -.436)], .008), .016)
    d = cut(d, tube(q, [(.125, .885, -.49), (.18, .868, -.50), (.26, .878, -.475)], .004), .03)   # bag under the eye
    slit = np.maximum(np.maximum(lo - y, y - up), -.30 - z * 0 + 0 * z + (z + .30))
    d = smax(d, -np.maximum(slit, ell(q, (.2, .965, -.372), .135)), .008)
    # nose
    d = smin(d, cone(q, (0, 1.06, -.405), (0, .80, -.47), .055, .092), .05)               # its broad foot
    d = smin(d, cone(q, (0, 1.05, -.44), (0, .80, -.572), .036, .040), .05)
    d = smin(d, ell(q, (0, .905, -.533), (.038, .07, .04)), .035)                          # a bend: broken once
    d = smin(d, ell(q, (0, .765, -.578), (.052, .042, .05)), .04)
    d = smin(d, ell(q, (.060, .757, -.515), (.034, .036, .052), rot(0, 14, 0)), .035)
    d = cut(d, ell(q, (.031, .722, -.555), (.017, .02, .026), rot(0, 14, 0)), .012)
    d = cut(d, tube(q, [(.095, .775, -.50), (.108, .74, -.485), (.09, .715, -.48)], .004), .018)
    # frown between the brows
    d = cut(d, tube(q, [(.03, 1.045, -.50), (.036, 1.10, -.50), (.028, 1.15, -.475)], .004), .02)
    # mouth: a muzzle, a hard thin line
    d = smin(d, ell(q, (0, .60, -.39), (.16, .125, .10)), .08)
    d = cut(d, tube(q, [(.112, .765, -.50), (.155, .67, -.50), (.182, .56, -.462), (.176, .46, -.43)], .005), .045)  # the fold beside it
    d = cut(d, tube(q, [(0, .72, -.535), (0, .60, -.54)], .004), .03)
    d = smin(d, tube(q, [(0, .539, -.482, .012), (.05, .539, -.476, .013), (.10, .528, -.458, .011), (.165, .496, -.425, .005)]), .022)  # upper lip
    d = smin(d, tube(q, [(0, .511, -.478, .016), (.06, .510, -.471, .016), (.11, .502, -.452, .012), (.155, .488, -.426, .005)]), .022)
    d = cut(d, tube(q, [(0, .445, -.50), (.07, .45, -.485), (.11, .465, -.46)], .006), .035)
    d = cut(d, tube(q, [(0, .5265, -.499), (.06, .5255, -.491), (.11, .515, -.471), (.165, .492, -.434), (.184, .455, -.42)], .0035), .006)
    # ears
    e = local(q, (.435, .885, .06), rot(0, 28, -8)); r2 = np.sqrt((e[:, 1] / .115) ** 2 + (e[:, 2] / .07) ** 2)
    ear = smin(np.sqrt(((r2 - 1) * .075) ** 2 + e[:, 0] ** 2) - .018, ell(q, (.425, .87, .055), (.035, .09, .055)), .02)
    d = smin(d, ear, .025)
    # the old cut, on one side only
    return d + .0045 * np.exp(-(scar(p) / .008) ** 2) - .002 * np.exp(-((scar(p) - .017) / .010) ** 2)
def scar(p):
    C = curve([(-.345, 1.13, 0), (-.30, .99, 0), (-.285, .86, 0), (-.235, .69, 0), (-.225, .60, 0)], 5); q = p.copy(); q[:, 2] = 0; d = None
    for a, b in zip(C, C[1:]): e = cone(q, a, b, 0); d = e if d is None else np.minimum(d, e)
    return np.where((p[:, 2] < -.2) & (np.abs(p[:, 1] - .963) > .062), d, 9)

def mouthpart(p, grow=0.0):
    """what moves when he speaks: lower lip and chin; the cut runs down the fold beside his mouth"""
    ax, y = np.abs(p[:, 0]), p[:, 1]
    up = .5265 - .02 * np.clip(ax - .03, 0, None) - .55 * np.clip(ax - .10, 0, None); side = ax - (.172 + .22 * np.clip(.5 - y, 0, None))
    return np.maximum(np.maximum(y - up, side) - grow, p[:, 2] + .16)

def head_skin(p):
    f = face(p); m = mouthpart(p); hole = np.maximum(np.maximum(.36 - p[:, 1], np.abs(p[:, 0]) - .165), m)       # behind the chin he goes on, a little deeper; behind his lips there is nothing
    return np.minimum(np.maximum(f, -m), np.maximum(f + .016, -hole))

def jaw_skin(p):
    f = face(p); m = mouthpart(p); y = p[:, 1]
    lip = np.maximum(f, m - .006)                                                              # a little over the cut: no crack
    return lip
def jaw_dark(p): return np.maximum(np.maximum(face(p) + .034, mouthpart(p, .12)), p[:, 1] - .60)   # behind the upper lip and the cheeks: dark when he speaks

def neck(p):
    d = loft(p, [(-.15, .30, .28, 0, .02), (.1, .235, .24, 0, .02), (.6, .23, .25, 0, .05)], .02); q = mirror(p)
    return smin(d, cone(q, (.03, -.02, -.23), (.19, .55, -.02), .04, .045), .05)

def hair(p):
    q = mirror(p); ax, y, z = q.T
    d = ell(q, (0, .95, .055), (.447, .47, .51))
    line = np.maximum(z * .2 + .80 - y, -(z + .02) - np.clip(y - 1.05, 0, 1) * .35)       # down to the neck behind, sideburns in front of the ear
    side = np.maximum(np.maximum(np.abs(z + .085) - .035, .80 - y), y - 1.3)
    comb = .006 * np.sin((z * .8 - y * .5) * 90 + 3 * noise(p, 5)) * (np.abs(z) < .8)
    ear = ell(q, (.45, .885, .06), (.08, .118, .075))
    return np.minimum(smax(smax(d + comb, line, .03), -ear, .03), smax(ell(q, (0, .95, .05), (.437, .475, .50)), side, .02))

def rookmark(u, v, w):
    """the emblem flat: a plain tower with three battlements, w wide"""
    P = [(-.5, -.625), (.5, -.625), (.5, -.45), (.38, -.42), (.38, -.31), (.25, -.24), (.21, .16), (.42, .24), (.42, .65), (.24, .65), (.24, .47), (.09, .47), (.09, .65)]
    return poly2(np.abs(u) * 1.0, v, [(x * w, y * w) for x, y in [(-.5, -.625)] + P[1:] + [(-.5, .65)]]) if False else poly2(np.abs(u), v, [(-.2 * w, -.625 * w)] + [(x * w, y * w) for x, y in P[1:]] + [(-.2 * w, .65 * w)])

C = np.array([0, 0, .03])
def polar(p, c=(0, 0, .03), sq=1.0):
    x, z = p[:, 0] - c[0], (p[:, 2] - c[2]) / sq
    return np.sqrt(x * x + z * z), np.arctan2(x, -z)                                     # 0 = front

def cap_steel(p):
    r, a = polar(p); y = p[:, 1]
    d = drum(p, (0, 1.43, .03), .502, .15, .02)
    d = smin(d, drum(p, (0, 1.575, .03), .55, .045, .022), .03)                          # the crown flares
    # battlements with round shoulders
    s = np.pi / 3; b = (a % s) - s / 2; arc = b * .5
    tooth = np.abs(np.stack([arc, (y - 1.665) * 1.0, r - .475], 1)) - (np.array([.165, .125, .066], F) - .022)
    tooth = np.sqrt((np.clip(tooth, 0, None) ** 2).sum(1)) + np.minimum(tooth.max(1), 0) - .022
    d = smin(d, tooth, .02)
    d = cut(d, drum(p, (0, 1.80, .03), .41, .20, .03), .012)                             # hollow on top, like a tower
    d = cut(d, ring(p, (0, 1.515, .03), .507, .007), .012)
    return d
def cap_band(p):
    d = drum(p, (0, 1.355, .03), .533, .062, .022)
    return cut(d, ring(p, (0, 1.355, .03), .54, .006), .012)
def cap_brim(p):
    r, a = polar(p); ax, y, z = np.abs(p[:, 0]), p[:, 1], p[:, 2] - .03
    out = np.sqrt((ax / .56) ** 2 + (z / .80) ** 2)                                      # an ellipse, longer in front
    mid = 1.318 - .36 * np.clip(-z - .43, 0, None) - .28 * np.clip(ax - .1, 0, None) ** 2 * (z < 0)
    e = np.maximum((out - 1) * .6, .47 - r); e = smax(e, z + .12, .06)
    d = slab(e, y - mid, .017, .015)
    rim = np.sqrt(((out - .985) * .6) ** 2 + (y - mid) ** 2) - .02
    return smin(d, smax(rim, z + .13, .03), .012)
def cap_mark(p):
    d2 = rookmark(p[:, 0], p[:, 1] - 1.475, .2); y = p[:, 1]
    r = polar(p)[0] - (.512 + .046 * step(y, 1.49, 1.55) + .022 * step(-y, -1.42, -1.38))
    return np.maximum(slab(d2, r, .022, .011), p[:, 2])

def dark(p):                                                                              # the hollow behind lids and lips
    q = mirror(p)
    return np.minimum(ell(q, (.2, .965, -.355), .105), np.maximum(ell(p, (0, .55, -.30), (.15, .13, .14)), .50 - p[:, 1]))

HEAD = dict(skin=lambda p: np.minimum(head_skin(p), neck(p)), hair=hair, steel=cap_steel, band=cap_band, boot=cap_brim, mark=cap_mark, dark=dark)
JAW = dict(skin=jaw_skin, dark=jaw_dark)
PUPIL = np.array([.196, .974])
def eyeball(q, s):
    r = np.sqrt((q[:, 0] - PUPIL[0]) ** 2 + (q[:, 1] - PUPIL[1]) ** 2); d = np.maximum(np.abs(ell(q, (.2, .965, -.368), .102)) - .008, np.maximum(s, q[:, 2] + .37))
    return np.maximum(d, np.maximum(.0135 - r, .0045 - np.abs(r - .040)))                     # holes: the pupil, the edge of the iris; dark behind them
def eye(p):
    q = mirror(p); lo, up = eyeline(q[:, 0]); s = np.maximum(np.maximum(lo - .006 - q[:, 1], q[:, 1] - up - .006), np.abs(q[:, 0] - .2) - .098)
    return smax(np.abs(ell(q, (.2, .965, -.368), .102)) - .008, np.maximum(s, q[:, 2] + .37), .003) if False else eyeball(q, s)
EYES = dict(eye=eye)

def brow(s):
    """origin GeneralModel.Brow on his side: flesh and a hard grey brow that frown together"""
    def m(p): q = p.copy(); q[:, 0] *= s; return q                                        # outward is +x
    def flesh(p): return tube(m(p), [(-.13, -.012, .028, .028), (-.05, .022, -.008, .048), (.05, .03, .022, .046), (.15, .0, .10, .022)])
    def hairs(p):
        q = m(p); d = tube(q, [(-.13, -.022, .0, .015), (-.06, -.004, -.041, .024), (.04, .014, -.020, .023), (.12, .008, .043, .016), (.165, -.014, .10, .005)])
        return d - .0045 * np.sin((q[:, 0] * .9 + q[:, 1] * 1.6) * 150 + 2 * noise(p, 14))
    return dict(skin=flesh, hair=hairs)

# ---- the coat -------------------------------------------------------------------------------------------
BODY = [(-1.72, .57, .52, 0, 0), (-1.54, .535, .475, 0, 0), (-1.38, .515, .455, 0, 0), (-1.1, .56, .475, 0, .01), (-.75, .68, .50, 0, .02), (-.45, .755, .49, 0, .03), (-.2, .72, .42, 0, .04), (-.04, .52, .34, 0, .04), (.06, .30, .28, 0, .03)]
def body(p):
    q = mirror(p); d = loft(p, BODY, .05, 2.45); ax, y, z = q.T
    d = smin(d, ell(q, (.31, -.46, -.27), (.31, .27, .16), rot(-8, -14, 0)), .14)          # a broad flat chest
    d = smin(d, ell(q, (.36, -.42, .30), (.30, .34, .17)), .12)                          # shoulder blades
    d = cut(d, tube(p, [(0, -.1, .56), (0, -.7, .57), (0, -1.4, .50)], .01), .10)
    # folds: pulled in by the belt, across under the arms
    a = np.arctan2(p[:, 0], -p[:, 2]); low = step(-y, .85, 1.45)
    d = d + .012 * low * np.sin(a * 13 + 2.6 * noise(p, 2.4)) + .009 * step(ax, .35, .65) * step(-y, .35, .8) * np.sin((y * 1.0 + ax * 1.6) * 19 + 3.4 * noise(p, 2.6))
    return d
def chest_coat(p): return body(p)
def lapels(p):
    """two blades of cloth from the shoulders down to the belt; the right one lies over the left"""
    q = mirror(p); ax, y, z = q.T
    m = poly2(ax, y, [(.0, -1.16), (.05, -1.16), (.40, -.62), (.52, -.50), (.44, -.40), (.66, -.28), (.60, -.02), (.10, .04), (.0, -.2)])
    return np.maximum(slab(m, body(p) - .012, .032, .018), z)
def piping(p):
    q = mirror(p); ax, y, z = q.T; B = body(p) - .036; out = None
    for l in ([(.05, -1.15), (.22, -.90), (.40, -.62), (.52, -.50), (.44, -.40)], [(.44, -.40), (.66, -.28), (.655, -.15)]):
        C = np.array([(a, b, 0) for a, b in l]); e = None
        for a, b in zip(C, C[1:]):
            u = b - a; t = np.clip(((ax - a[0]) * u[0] + (y - a[1]) * u[1]) / (u @ u), 0, 1); k = (ax - a[0] - t * u[0]) ** 2 + (y - a[1] - t * u[1]) ** 2; e = k if e is None else np.minimum(e, k)
        out = e if out is None else np.minimum(out, e)
    return np.maximum(np.sqrt(out + B * B) - .016, z)
def fly(p):
    """the front that closes it, with a seam"""
    x, y, z = p.T; m = np.maximum(np.abs(x - .02) - .15 - .10 * np.clip(-y - 1.0, 0, 1), np.abs(y + 1.25) - .5)
    return np.maximum(slab(m, body(p) - .006, .022, .014), z)
def bars(p):
    B = body(p) - .04; d = None
    for i in range(2):
        s = np.stack([p[:, 0] - .02, p[:, 1] + 1.13 + .18 * i, B], 1); e = np.abs(s) - (np.array([.15, .031, .03], F) - .018)
        e = np.sqrt((np.clip(e, 0, None) ** 2).sum(1)) + np.minimum(e.max(1), 0) - .018; d = e if d is None else np.minimum(d, e)
    return np.maximum(d, p[:, 2])
def shoulders(p):
    """wide, a little higher at the points"""
    q = mirror(p); ax, y, z = q.T; t = np.clip((ax - .30) / .87, 0, 1.1); z = z - .02
    half = .38 - .15 * t ** 2.2; m = np.maximum(np.abs(z) - half, np.maximum(ax - 1.17, .34 - ax)); m = smax(np.abs(z) - half, np.maximum(ax - 1.17, .34 - ax), .16)
    top = .085 + .03 * np.sin(t * 2.6) + .15 * t ** 2.2 - .85 * np.clip(np.abs(z) - .05, 0, None) ** 2
    return m, y - top
def plates(p): m, h = shoulders(p); return slab(m, h, .036, .030)
def under(p):
    m, h = shoulders(p); return slab(m + .035, h + .075, .06, .035)
def plate_rim(p): m, h = shoulders(p); return np.sqrt((m + .03) ** 2 + (h - .032) ** 2) - .013
def belt(p):
    d = loft(p, [(-1.63, .585, .525), (-1.54, .58, .52), (-1.45, .565, .505)], .03, 2.3)
    for y in (-1.475, -1.605): d = cut(d, np.maximum(np.abs(p[:, 1] - y) - .003, -(d + .012)), .008)
    return d
def buckle(p):
    d = box(p, (0, -1.54, -.535), (.155, .115, .035), .025); d = cut(d, box(p, (0, -1.54, -.575), (.105, .07, .03), .02), .012)
    return np.minimum(d, box(p, (0, -1.54, -.545), (.02, .09, .035), .015))

def wall(p):
    """the collar: a wall round his neck, open in front. height over its foot, distance through it, angle"""
    r, a = polar(p, (0, 0, .0)); a = np.abs(a); y = p[:, 1]; t = np.clip(y / .8, -.2, 1.1)
    R = .475 + .10 * t + .05 * step(1.35 - a, 0, .8) * t * 1.6; top = .37 + .41 * step(a, .55, 1.75)
    edge = (.60 - a + .22 * np.clip(t, 0, 1)) * .5
    return smax(np.maximum(y - top, -.16 - y), edge, .06), r - R
def collar(p): m, w = wall(p); return slab(m, w - .012, .025, .02)
def collar_in(p): m, w = wall(p); return slab(m + .012, w + .020, .016, .012)
def collar_rim(p): m, w = wall(p); return np.maximum(np.sqrt((m + .004) ** 2 + (w - .004) ** 2) - .0165, -.05 - p[:, 1])

CHEST = dict(coat=chest_coat, coat2=lambda p: np.minimum(np.minimum(lapels(p), fly(p)), np.minimum(collar(p), under(p))), red=lambda p: np.minimum(np.minimum(piping(p), collar_in(p)), collar_rim(p)),
             steel=lambda p: np.minimum(plates(p), bars(p)), steel2=lambda p: np.minimum(plate_rim(p), buckle(p)), boot=belt)

# ---- the skirts of the coat, to the knee, split in front (origin: the belt) ------------------------------
def skirt(p):
    x, y, z = p.T; t = np.clip(-y / 1.31, 0, 1.05); a = np.arctan2(x, -z); aa = np.abs(a)
    fold = np.sin(a * 7 + .5) * .6 + np.sin(a * 11 + 1.3 + 1.2 * t) * .4 + .5 * np.sin(a * 4 + 2)
    back = .03 * np.exp(-((np.pi - aa) / .10) ** 2)                                      # the pleat behind
    R = .50 + .30 * t ** .85 + (.012 + .058 * t) * fold * .8 - back * t * 2
    R = R + .075 * t * np.exp(-((aa - .28) / .25) ** 2)                                   # the front edges fall outward
    r = np.sqrt((x / 1.04) ** 2 + (z / .97) ** 2)
    open_ = .035 + .40 * t ** 1.25                                                         # half the opening, in radians
    hem = -1.31 - .025 * np.cos(a * 3) ; e = smax(np.maximum(hem - y, y - .06), (open_ - aa) * R, .05)
    return e, (r - R) * .92, aa, y - hem
def skirt_out(p): e, w, *_ = skirt(p); return slab(e, w - .010, .024, .018)
def skirt_in(p): e, w, *_ = skirt(p); return slab(e + .010, w + .018, .014, .010)
def skirt_rim(p): e, w, a, h = skirt(p); return np.maximum(np.sqrt((e + .002) ** 2 + w ** 2) - .015, a - .75)
def skirt_hem(p): e, w, a, h = skirt(p); return slab(np.maximum(e, h - .075), w - .014, .026, .016)
COAT = dict(coat=skirt_out, red=lambda p: np.minimum(skirt_in(p), skirt_rim(p)), coat2=skirt_hem)

# ---- the winder on his back -----------------------------------------------------------------------------
def key_base(p): return np.minimum(drum(p, (0, 0, .0), .18, .075, .03, axis=2), cone(p, (0, 0, 0), (0, 0, .16), .055))
def key_wing(p):
    q = mirror(p); d = smin(ell(q, (.155, 0, .19), (.10, .085, .034)), box(q, (0, 0, .19), (.10, .05, .034), .03), .05)
    return cut(d, cone(q, (.165, 0, 0), (.165, 0, .4), .038), .015)
KEY = dict(steel2=key_base, steel=key_wing)

# ---- arms and hands -------------------------------------------------------------------------------------
def sleeve(p, rows, amp, seed, freq=22):
    d = loft(p, rows, .09); y = p[:, 1]; a = np.arctan2(p[:, 0], -p[:, 2])
    return d + amp * np.sin(y * freq + 1.4 * np.sin(a + seed) + 2.2 * noise(p, 3, seed)) * (.6 + .4 * np.cos(a * 1 + seed))
def upper(s):
    def f(p):
        d = sleeve(p, [(-.94, .20, .20), (-.78, .218, .222), (-.45, .212, .222), (-.1, .205, .238), (.10, .19, .225), (.24, .12, .14)], .005 + .010 * step(-p[:, 1], .5, .75), 1 + s)
        return smin(d, ell(p, (0, 0, 0), (.205, .24, .245)), .05)
    return dict(coat=f)

def hand(p, s, pointing):
    """s = 1 right, -1 left; never an open hand"""
    q = p.copy(); q[:, 0] *= s; k = .02
    d = smin(box(q, (0, -.765, -.005), (.155, .135, .095), .07), cone(q, (0, -.60, 0), (0, -.70, 0), .125, .13), .06)
    for i in range(4):
        x = -.118 + i * .079; w = .046 - .004 * (i == 3); drop = .02 * (i in (1, 2))
        kn = (x, -.875 - drop, -.025)
        if pointing and i == 0:
            f = melt([cone(q, kn, (x, -.99, -.075), .047, .044), cone(q, (x, -.99, -.075), (x + .004, -1.075, -.105), .044, .041), cone(q, (x + .004, -1.075, -.105), (x + .008, -1.125, -.150), .041, .036)], .012)
        else:
            f = melt([cone(q, kn, (x, -.955 - drop, -.13), w), cone(q, (x, -.955 - drop, -.13), (x, -.875 - drop, -.215), w, w - .002), cone(q, (x, -.875 - drop, -.215), (x, -.79, -.165), w - .002, w - .008)], .012)
        d = smin(d, f, k)
    t = melt([cone(q, (-.13, -.70, -.04), (-.155, -.79, -.15), .058, .05), cone(q, (-.155, -.79, -.15), (-.085, -.865, -.245) if not pointing else (-.06, -.90, -.215), .05, .046), cone(q, (-.085, -.865, -.245) if not pointing else (-.06, -.90, -.215), (.02, -.885, -.262) if not pointing else (.03, -.915, -.245), .046, .038)], .012)
    d = smin(d, t, .012)
    for i in range(3): d = cut(d, tube(q, [(-.07 + i * .07, -.66, .10), (-.075 + i * .075, -.80, .10)], .004), .02)  # stitching on the back
    return d
def fore(s, pointing):
    def cloth(p): return smin(sleeve(p, [(-.56, .19, .19), (-.40, .185, .185), (-.1, .20, .205), (.02, .205, .21), (.18, .14, .14)], .009, 3 + s, 26), ell(p, (0, 0, .0), .205), .04)
    def cuff(p):
        d = loft(p, [(-.565, .235, .235), (-.42, .222, .222), (-.27, .212, .212)], .025); return cut(d, ring(p, (0, -.305, 0), .218, .004), .012)
    def red(p): return np.minimum(ring(p, (0, -.283, 0), .212, .012), ring(p, (0, -.565, 0), .215, .018))
    def glove(p): return np.minimum(hand(p, s, pointing), loft(p, [(-.68, .15, .13), (-.62, .172, .165), (-.54, .19, .19)], .02))
    return dict(coat=cloth, coat2=cuff, red=red, glove=glove)

# ---- legs -----------------------------------------------------------------------------------------------
def thigh(p): return sleeve(p, [(-.98, .20, .20), (-.86, .21, .21), (-.5, .215, .225), (0, .23, .25), (.2, .17, .18)], .010, 2, 17)
def shaft(p):
    d = loft(p, [(-.62, .165, .18, 0, -.02), (-.45, .175, .185, 0, 0), (-.2, .21, .215, 0, .02), (.0, .215, .215, 0, .005), (.12, .222, .222)], .022)
    foot = melt([ell(p, (0, -.60, -.16), (.175, .13, .33)), ell(p, (0, -.60, -.36), (.165, .11, .15)), ell(p, (0, -.58, .08), (.16, .16, .15))], .10)
    d = smin(d, smax(foot, -.70 - p[:, 1], .02), .10)
    return d + .012 * step(-p[:, 1], .28, .42) * step(p[:, 1], -.62, -.50) * np.sin(p[:, 1] * 62 + 1.5 * np.sin(np.arctan2(p[:, 0], -p[:, 2]) * 2) + 2 * noise(p, 4))
def sole(p):
    x, y, z = p.T; m = poly2(np.abs(x), z, [(-.1, -.51), (.09, -.50), (.16, -.40), (.18, -.25), (.145, 0), (.15, .16), (.10, .235), (-.1, .24)])
    d = slab(m, y + .705, .035, .014); return np.minimum(d, slab(np.maximum(m, .03 - z), y + .705, .035, .012))
def strap(p): return np.minimum(loft(p, [(.03, .228, .228), (.10, .232, .232)], .012), box(p, (.225, .065, 0), (.02, .035, .035), .012))
SHIN = dict(boot=shaft, rubber=sole, steel2=strap)

PIECES = dict(chest=CHEST, coat=COAT, skull=HEAD, jaw=JAW, eyes=EYES, browL=brow(-1), browR=brow(1), armL=upper(-1), armR=upper(1), foreL=fore(-1, False), foreR=fore(1, True),
              legL=dict(trousers=thigh), legR=dict(trousers=thigh), shinL=SHIN, shinR=SHIN)
BOX = dict(chest=((-1.3, -1.8, -.75), (1.3, .95, .75)), coat=((-1.05, -1.45, -1.05), (1.05, .15, 1.05)), key=((-.35, -.3, -.15), (.35, .3, .3)), skull=((-.65, -.2, -.85), (.65, 1.85, .65)), jaw=((-.4, .2, -.62), (.4, .65, -.1)),
           eyes=((-.35, .85, -.52), (.35, 1.08, -.3)), browL=((-.26, -.12, -.12), (.26, .12, .2)), browR=((-.26, -.12, -.12), (.26, .12, .2)), armL=((-.35, -1.05, -.35), (.35, .35, .35)), foreL=((-.35, -1.35, -.4), (.35, .28, .32)),
           legL=((-.35, -1.05, -.35), (.35, .28, .35)), shinL=((-.35, -.8, -.6), (.35, .2, .35)))
for a in ("arm", "fore", "leg", "shin"): BOX[a + "R"] = BOX[a + "L"]
V = lambda *a: np.array(a, float)
AT = dict(chest=(None, V(0, 0, 0)), coat=("chest", V(0, -1.54, 0)), key=("chest", V(0, -.72, .5)), skull=("chest", V(0, 0, 0)), jaw=("skull", V(0, 0, 0)), eyes=("skull", V(0, 0, 0)), browL=("skull", V(-.21, 1.075, -.5)), browR=("skull", V(.21, 1.075, -.5)),
          armL=("chest", V(-.8, -.24, 0)), armR=("chest", V(.8, -.24, 0)), foreL=("armL", V(0, -.78, 0)), foreR=("armR", V(0, -.78, 0)), legL=(None, V(-.32, -1.72, 0)), legR=(None, V(.32, -1.72, 0)), shinL=("legL", V(0, -.86, 0)), shinR=("legR", V(0, -.86, 0)))

SAME = dict(legR="legL", shinR="shinL")                                                   # one shape for both sides
TRIS = dict(chest=2600, coat=1100, skull=5200, jaw=700, eyes=1300, browL=150, browR=150, armL=260, armR=260, foreL=680, foreR=700, legL=90, shinL=330)
def care_skull(p):                                                                        # his face and his sign are looked at closely, the back of his head is not
    front = step(-p[:, 2], .0, .25); sign = step(-np.maximum(np.abs(p[:, 0]) - .12, np.abs(p[:, 1] - 1.475) - .15), -.02, .0) * front
    rim = step(np.sqrt(p[:, 0] ** 2 + (p[:, 2] - .03) ** 2), .50, .54) * (p[:, 1] > 1.28)
    return np.clip(.2 + .75 * rim + .5 * front * (p[:, 1] < 1.28) * (p[:, 1] > .2) + .75 * sign, 0, 1)
def care_chest(p): return np.clip(.3 + .6 * step(p[:, 1], .15, .4), 0, 1)                # the rim of the collar is an outline
CARE = dict(skull=care_skull, chest=care_chest)
SIZE = dict(chest=1.2, skull=1.75, jaw=2.1, browL=2, browR=2, foreL=1.1, foreR=1.1, legL=.6, coat=.8, key=.8)       # share of the picture per surface
GLOW = dict(eyes=("Eye", (255, 150, 36)))
SHADE = dict(skull=face, jaw=face)                                                        # closed, the cut beside his mouth does not show

# ---- paint: colour (0-255), roughness, metalness; height in studs -----------------------------------------
def coatpaint(c, rough=.86):
    def f(p, n, ao, edge):
        v = fbm(p, 3, 4); w = noise(p, 55) * .5 + noise(p, 90) * .5
        k = 1 + .13 * v + .10 * w + .30 * np.clip(edge, 0, 1); col = np.array(c, F) * k[:, None]
        dust = step(-p[:, 1], .7, 1.35)[:, None] * .0; return col * (1 - dust), np.full(len(p), rough, F) + .04 * w, np.zeros(len(p), F)
    return f
def metalpaint(c, rough=.36, bare=(150, 150, 152)):
    def f(p, n, ao, edge):
        v = fbm(p, 6, 4); s = noise(p * np.array([1, 9, 1], F), 14); wear = np.clip((edge - .30 + .35 * fbm(p, 16, 3, 5)) * 2.2, 0, 1)
        col = np.array(c, F) * (1 + .16 * v)[:, None]; col = col + (np.array(bare, F) - col) * wear[:, None] * .75
        return col, np.clip(rough + .12 * v + .05 * s - .08 * wear, .15, .9), np.full(len(p), .85, F)
    return f
def leather(c, rough=.36):
    def f(p, n, ao, edge):
        v = fbm(p, 5, 4); k = 1 + .22 * v + .8 * np.clip(edge - .05, 0, 1); return np.array(c, F) * k[:, None], np.clip(rough + .14 * v + .1 * edge, .15, .9), np.zeros(len(p), F)
    return f
def skinpaint(p, n, ao, edge):
    q = mirror(p); v = fbm(p, 6, 4); col = np.array((152, 136, 123), F) * (1 + .07 * v)[:, None]
    def tint(c, k):
        nonlocal col; col = col + (np.array(c, F) - col) * np.clip(k, 0, 1)[:, None]
    if p[:, 1].max() > .3:
        tint((150, 104, 90), .30 * np.exp(-(ell(q, (.25, .78, -.42), .001) / .13) ** 2)); tint((158, 108, 92), .30 * np.exp(-(ell(q, (0, .77, -.6), .001) / .07) ** 2))
        tint((92, 88, 90), .42 * step(p[:, 1], .74, .56) * step(q[:, 2], .02, -.2) * (1 - .6 * np.exp(-(q[:, 0] / .05) ** 2) * (p[:, 1] > .55)) * (.8 + .2 * noise(p, 70)))      # shaved, grey
        lips = np.maximum(np.abs(p[:, 1] - .523) - .024, np.abs(p[:, 0]) - .15); tint((118, 84, 78), .6 * step(-lips, -.012, .008) * (p[:, 2] < -.44))
        tint((62, 48, 46), .62 * np.exp(-(np.clip(ell(q, (.2, .965, -.45), (.12, .062, .12)), 0, None) / .035) ** 2))                                # deep eyes
        s = scar(p); tint((190, 158, 146), .65 * np.exp(-(s / .014) ** 2)); tint((128, 92, 84), .5 * np.exp(-(s / .005) ** 2))
    return col, .50 + .08 * v - .06 * edge, np.zeros(len(p), F)
def hairpaint(p, n, ao, edge):
    s = noise(p * np.array([1, .35, .35], F), 60); return np.array((72, 72, 77), F) * (1 + .35 * s + .5 * np.clip(edge, 0, 1))[:, None], np.full(len(p), .62, F), np.zeros(len(p), F)
def flat(c, rough=.5, metal=0): return lambda p, n, ao, edge: (np.array(c, F) * (1 + .08 * fbm(p, 8, 3))[:, None], np.full(len(p), rough, F), np.full(len(p), metal, F))
PAINT = dict(skin=skinpaint, hair=hairpaint, steel=metalpaint((78, 81, 89)), steel2=metalpaint((50, 52, 58), .4), band=metalpaint((46, 48, 54), .42), boot=leather((25, 24, 27), .28), glove=leather((29, 28, 31), .42), mark=flat((222, 138, 38), .38),
             dark=flat((9, 7, 8), .9), coat=coatpaint((52, 57, 67)), coat2=coatpaint((35, 38, 46)), red=coatpaint((112, 30, 30), .72), trousers=coatpaint((33, 36, 43)), rubber=flat((13, 13, 14), .8))
wool = lambda p: .0011 * noise(p, 60) + .0008 * noise(p, 110); grain = lambda p: .0012 * fbm(p, 34, 3)
HEIGHT = dict(coat=wool, coat2=wool, red=wool, trousers=wool, boot=grain, glove=grain, skin=lambda p: .0007 * noise(p, 75) + .0008 * noise(p, 38), hair=lambda p: .0022 * noise(p * np.array([1, .3, .3], F), 60), steel=lambda p: .0004 * fbm(p, 22, 3), steel2=lambda p: .0004 * fbm(p, 22, 3))
FINE = dict(eyes=.3)
