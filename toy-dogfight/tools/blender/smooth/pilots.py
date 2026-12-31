"""The pilots of the squad as sculpted figures, on the joints of client/Story/Cast.luau (BONES): Maddox (big, red beard), Hatch (older, grey
moustache, a lined face) and the young one who stands in for a player without an avatar. figure(who) gives what rook.py gives."""
from sdf import *
import rook as RK
K = dict(
    maddox=dict(jaw=1.12, wide=1.03, nose=.052, noselen=0, lines=.5, lip=.013, hollow=.0, bulk=1.04, face="beard", skin=(214, 164, 128), jacket=(80, 88, 58), leather=False, trousers=(88, 77, 60), cap=(70, 46, 36), scarf=(214, 196, 154), hair=(118, 62, 38), iris=(70, 88, 96), brow=.034),
    hatch=dict(jaw=.96, wide=.97, nose=.047, noselen=.02, lines=1.0, lip=.016, hollow=.035, bulk=.97, face="old", skin=(132, 86, 60), jacket=(136, 88, 52), leather=True, trousers=(58, 62, 76), cap=(120, 74, 44), scarf=(206, 146, 44), hair=(150, 146, 142), iris=(70, 44, 26), brow=.026),
    young=dict(jaw=.94, wide=.96, nose=.043, noselen=-.01, lines=.12, lip=.017, hollow=.0, bulk=.97, face="young", skin=(204, 150, 110), jacket=(104, 57, 37), leather=True, trousers=(112, 96, 68), cap=(88, 51, 34), scarf=(170, 32, 32), hair=(58, 38, 28), iris=(86, 66, 40), brow=.025))

def slit(ax, open_):
    u = np.clip((ax - .215) / .112, -1.05, 1.05); bow = np.sqrt(np.clip(1 - u * u, 0, None)); mid = .728 + .012 * u
    return mid - .040 * open_ * bow, mid + .040 * open_ * bow ** .7
EYE, BALL = (.215, .728, -.385), .125

def figure(who):
    k = K[who]; w = k["wide"]; old = k["lines"]
    def face(p):
        q = mirror(p); q[:, 0] /= w; ax, y, z = q.T
        d = ell(q, (0, .74, .03), (.485, .48, .51))
        d = smin(d, box(q, (0, .46, -.14), (.31, .30, .27), .21), .14)
        d = smin(d, cone(q, (.37, .40, .03), (.19 * k["jaw"], .165, -.29), .10 * k["jaw"], .10 * k["jaw"]), .13)
        d = smin(d, ell(q, (0, .15, -.375), (.165 * k["jaw"], .105, .115)), .08)
        d = smin(d, ell(q, (.265, .565, -.335), (.12, .10, .11)), .12)                    # cheeks
        d = smin(d, cone(q, (.28, .62, -.33), (.43, .67, -.10), .075, .07), .09)
        if k["hollow"]: d = cut(d, ell(q, (.43, .40, -.30), (.09, .13, .15)), .11)
        d = smin(d, cone(q, (.07, .865, -.44), (.34, .87, -.27), .07, .075), .09)         # brow bone
        d = cut(d, ell(q, (.215, .735, -.575), (.13, .08, .13), rot(0, -14, 0)), .06)
        lo, up = slit(ax, .80 if who != "hatch" else .72)
        d = smin(d, ell(q, EYE, BALL + .014), .022)
        d = smin(d, tube(q, [(.10, .748, -.488), (.15, .778, -.507), (.215, .790, -.510), (.28, .776, -.488), (.335, .737, -.445)], .0145), .015)
        d = smin(d, tube(q, [(.10, .715, -.483), (.16, .690, -.503), (.23, .686, -.503), (.30, .703, -.468), (.335, .73, -.44)], .009), .016)
        d = cut(d, tube(q, [(.11, .815, -.49), (.17, .835, -.51), (.24, .838, -.505), (.33, .80, -.44)], .003), .02)  # the fold over the lid
        if old > .3: d = cut(d, tube(q, [(.13, .655, -.50), (.19, .632, -.515), (.28, .648, -.47)], .004 * old), .03)
        d = smax(d, -np.maximum(np.maximum(lo - y, y - up), ell(q, EYE, BALL + .035)), .007)
        # nose
        L = k["noselen"]; r = k["nose"]
        d = smin(d, cone(q, (0, .85, -.43), (0, .60 - L, -.485), .055, .095), .05); d = smin(d, cone(q, (0, .85, -.455), (0, .60 - L, -.60), r - .008, r), .05)
        d = smin(d, ell(q, (0, .565 - L, -.605), (r + .014, r, r + .008)), .04); d = smin(d, ell(q, (.068, .555 - L, -.535), (r - .006, r - .006, .055), rot(0, 14, 0)), .03)
        d = cut(d, ell(q, (.034, .517 - L, -.575), (.019, .02, .028), rot(0, 14, 0)), .012)
        # mouth: closed, level, turned down a little at the ends
        d = smin(d, ell(q, (0, .40, -.41), (.19, .15, .125)), .07)
        d = cut(d, tube(q, [(.118, .575, -.52), (.18, .47, -.515), (.215, .36, -.475), (.21, .27, -.44)], .004), .02 + .04 * old)
        d = cut(d, tube(q, [(0, .505, -.55), (0, .41, -.55)], .004), .03); l = k["lip"]
        d = smin(d, tube(q, [(0, .358, -.532), (.055, .362, -.525), (.11, .348, -.500), (.160, .322, -.465)], l), .022)
        d = smin(d, tube(q, [(0, .312, -.525), (.06, .312, -.517), (.11, .313, -.496), (.15, .316, -.468)], l + .004), .022)
        d = cut(d, tube(q, [(0, .336, -.560), (.06, .336, -.548), (.115, .328, -.520), (.165, .310, -.474), (.185, .290, -.46)], .005), .010)
        d = cut(d, tube(q, [(0, .25, -.515), (.07, .255, -.50), (.12, .27, -.475)], .006), .04)
        if old > .3:                                                                       # a life outdoors
            for i in range(3): d = cut(d, tube(q, [(.352, .745 - i * .022, -.415), (.395, .765 - i * .045, -.35)], .0025), .010 * old)
            for i in range(2): d = cut(d, tube(q, [(0, .915 + i * .05, -.52 + i * .012), (.13, .925 + i * .05, -.50 + i * .012), (.25, .915 + i * .05, -.43)], .003), .014 * old)
        d = cut(d, tube(q, [(.034, .85, -.52), (.038, .90, -.52)], .004), .02)
        return d
    def skin(p): return np.minimum(face(p), smin(loft(p, [(-.2, .27, .26, 0, .02), (.35, .25, .25, 0, .04)], .02), cone(mirror(p), (.03, -.1, -.2), (.2, .4, 0), .04, .05), .05))
    def ball_(p): q = mirror(p); q[:, 0] /= w; return ell(q, EYE, BALL)
    def brows(p):
        q = mirror(p); q[:, 0] /= w; b = k["brow"]; sad = .012 if who == "hatch" else 0
        d = tube(q, [(.075, .822 + sad, -.505, b * .8), (.14, .845, -.535, b), (.24, .872, -.515, b), (.33, .862 - sad, -.435, b * .7), (.385, .828 - sad, -.375, b * .3)]); return d - .005 * np.sin((q[:, 0] + q[:, 1] * 1.5) * 120 + 2.4 * noise(p, 13))
    def strands(p, f=60): return .013 * noise(p * np.array([1.5, .33, 1.5], F), 24, 3) + .008 * noise(p * np.array([1.5, .3, 1.5], F), f, 4)
    def whiskers(p):
        q = mirror(p); q[:, 0] /= w; ax, y, z = q.T
        if k["face"] == "beard":
            d = melt([cone(q, (.445, .60, -.03), (.42, .33, -.06), .055, .085), cone(q, (.42, .33, -.06), (.24, .12, -.31), .085, .13), ell(q, (0, .085, -.40), (.24, .17, .17)), ell(q, (.0, -.03, -.39), (.17, .14, .13)), ell(q, (.12, .19, -.44), (.14, .10, .10))], .10)
            d = smin(d, ell(q, (0, .27, -.46), (.15, .10, .085)), .05)                        # his mouth is somewhere under it
            m = melt([cone(q, (.012, .392, -.572), (.12, .352, -.562), .050, .056), cone(q, (.12, .352, -.562), (.235, .235, -.49), .056, .036)], .03)
            d = smin(d, m, .02)
        elif k["face"] == "old":
            d = melt([cone(q, (.014, .400, -.578), (.12, .365, -.575), .044, .056), cone(q, (.12, .365, -.575), (.21, .285, -.52), .056, .038), cone(q, (.21, .285, -.52), (.24, .205, -.475), .038, .016)], .03)
        else: return np.full(len(p), 9, F)
        return d - strands(p)
    def tuft(p):                                                                            # hair under the edge of the cap
        q = mirror(p); q[:, 0] /= w
        d = cone(q, (.462, .72, -.10), (.462, .50, -.09), .045, .03)
        if k["face"] == "young": d = smin(d, tube(p, [(-.24, 1.03, -.43, .03), (-.05, 1.045, -.515, .055), (.13, .985, -.525, .05), (.24, .93, -.49, .02)]), .02)
        return d - strands(p) * .7
    def hat(p):
        q = mirror(p); q[:, 0] /= max(w, .98); ax, y, z = q.T
        d = smin(ell(q, (0, .76, .055), (.555, .525, .565)), cone(q, (.40, .62, .12), (.375, .26, .10), .17, .13), .14); d = smin(d, loft(p, [(.10, .36, .22, 0, .20), (.5, .48, .38, 0, .15)], .08), .10)
        o = ((ax / .435) ** 2.6 + (np.abs(y - .49) / np.where(y > .49, .485, .62)) ** 2.6) ** (1 / 2.6) - 1; o = np.where(z < 0, o * .40, .4)
        return d, np.where(z < .05, o + np.clip(z + .10, 0, 1), .4)
    def cap(p):
        d, o = hat(p); q = mirror(p); ax, y, z = q.T
        for s in (np.abs(p[:, 0]), np.abs(ax - .30 - .1 * np.clip(.8 - y, 0, 1))): d = d - .010 * np.exp(-(s / .022) ** 2) + .010 * np.exp(-(s / .006) ** 2)
        d = d + .006 * np.sin(y * 34 + ax * 20 + 3 * noise(p, 4)) * step(-y, -.45, -.25) + .004 * fbm(p, 9, 2)
        d = smin(d, face(p) - .026, .04); d = smax(d, -o, .03); d = smin(d, np.sqrt((smin(hat(p)[0], face(p) - .026, .04) + .012) ** 2 + o * o) - .024, .012)
        cup = drum(q, (.535, .565, .10), .13, .055, .03, rot(0, 0, 6), axis=0); return smin(d, cup, .03)
    def capmetal(p):
        q = mirror(p); d = np.minimum(ring(q, (.592, .570, .10), .088, .014, rot(0, 0, 6), axis=0), drum(q, (.590, .570, .10), .03, .012, .008, rot(0, 0, 6), axis=0))
        return np.minimum(d, box(q, (.42, .19, -.115), (.012, .045, .035), .010, rot(0, 30, 20)))
    def strap(p):
        q = mirror(p); C = [(.475, .33, .0), (.42, .16, -.12), (.26, .03, -.26), (0, -.005, -.33)]; return tube(q, C, .024)
    HEAD = dict(skin=skin, eye=ball_, hair=lambda p: np.minimum(np.minimum(brows(p), whiskers(p)), tuft(p)), cap=cap, metal=capmetal, belt=strap)
    # goggles: origin between the lenses, the head's middle .58 behind
    def lens(p, r, z=0):
        q = local(mirror(p), (.205, .035, 0), rot(0, -16, 0)); return np.sqrt((q[:, 0] / 1.12) ** 2 + (q[:, 1] / .92) ** 2) - r, q[:, 2] - z
    def frame(p): a, z = lens(p, .152); q = mirror(p); return smin(np.sqrt(a * a + z * z) - .027, cone(p, (-.07, .05, -.005), (.07, .05, -.005), .022), .02)
    def pad(p): a, z = lens(p, .150, .055); return np.sqrt(a * a + (z / 1.3) ** 2) - .045
    def pane(p): a, z = lens(p, .15); return smax(np.abs(z + .022 - .5 * np.clip(a + .15, 0, 1) ** 2) - .014, a, .01)
    def band(p):
        q = local(p, (0, -.03, .585)); r = np.sqrt((q[:, 0] / .572) ** 2 + (q[:, 2] / .625) ** 2) - 1; e = np.abs(np.stack([r * .6, q[:, 1] - .02], 1)) - np.array([.004, .045], F); return np.maximum(np.sqrt((np.clip(e, 0, None) ** 2).sum(1)) - .012, .24 - p[:, 2])
    def side(p): q = mirror(p); return box(q, (.415, .02, .125), (.02, .04, .13), .015, rot(0, 34, 0))
    GOG = dict(metal=frame, belt=lambda p: np.minimum(np.minimum(pad(p), band(p)), side(p)), lens=pane)
    # ---- the jacket ----
    B = k["bulk"]
    def body(p):
        q = mirror(p); ax, y, z = q.T
        d = loft(p, [(-1.17, .545 * B, .455 * B, 0, 0), (-1.08, .60 * B, .50 * B, 0, 0), (-.92, .655 * B, .53 * B, 0, 0), (-.65, .70 * B, .52 * B, 0, .01), (-.38, .725 * B, .48 * B, 0, .02), (-.18, .69 * B, .41 * B, 0, .03), (0, .46, .36, 0, .03), (.1, .3, .3, 0, .03)], .05, 2.35)
        d = smin(d, ell(q, (.30, -.44, -.28), (.29, .25, .16)), .14); a = np.arctan2(p[:, 0], -p[:, 2])
        return d + .015 * step(-y, .62, 1.0) * np.sin(a * 10 + 3 * noise(p, 2.2) + y * 5) * step(y, -1.17, -1.05) + .010 * step(ax, .3, .6) * step(-y, .3, .8) * np.sin(y * 17 + ax * 24 + 3.2 * noise(p, 2.6))
    def jacket(p):
        q = mirror(p); ax, y, z = q.T; b = body(p); d = b
        def lay(m, t=.024, r=.014): return np.maximum(slab(m, b - .004, t, r), z)
        d = np.minimum(d, lay(np.maximum(np.abs(p[:, 0] - .02) - .075, np.abs(y + .62) - .53)))                                # the flap over the zip
        d = np.minimum(d, lay(smax(np.abs(ax - .37) - .165, np.abs(y + .80) - .15, .04))); d = np.minimum(d, lay(smax(np.abs(ax - .37) - .18, np.abs(y + .66 - .10 * np.abs(ax - .37)) - .058, .03), .038))
        d = cut(d, np.maximum(np.abs(np.abs(p[:, 2] - .03) - .0) - .004, .3 - ax) + 9 * (y < -.95), .008)                       # side seam
        return d
    def knit(p):
        a = np.arctan2(p[:, 0], -p[:, 2]); return loft(p, [(-1.24, .535 * B, .445 * B), (-1.16, .565 * B, .47 * B), (-1.08, .555 * B, .46 * B)], .03, 2.3) + .006 * np.sin(a * 60)
    def fleece(p):
        q = mirror(p); ax, y, z = q.T; r, a = RK.polar(p, (0, 0, .03), .86); aa = np.abs(a); h = .06 * step(aa, .8, 2.4)
        c = np.sqrt((r - .46 - .05 * (y + .02)) ** 2 + ((y + .03 - h) / 1.25) ** 2) - .125 - .02 * np.cos(aa); c = smax(c, (.52 - aa) * .5, .08)
        c = smin(c, melt([cone(q, (.27, .0, -.38), (.33, -.22, -.43), .105, .085), cone(q, (.33, -.22, -.43), (.20, -.36, -.475), .085, .045)], .05), .08)
        return c - .018 * noise(p, 13) - .010 * noise(p, 28, 2)
    def metal(p):
        q = mirror(p); b = body(p) - .032; x, y, z = p.T; d = np.maximum(np.maximum(np.sqrt((x - .055) ** 2 + (b + .012) ** 2) - .013, np.abs(y + .66) - .48), z)
        d = np.minimum(d, np.maximum(np.sqrt((q[:, 0] - .37) ** 2 + (y + .665) ** 2 + (b - .008) ** 2) - .024, z))
        return np.minimum(d, cut(box(p, (0, -1.265, -.475 * B), (.12, .085, .03), .02), box(p, (0, -1.265, -.50 * B), (.075, .045, .03), .015), .01))
    def scarf(p):
        a = np.arctan2(p[:, 0], -p[:, 2]); f = .008 * np.sin(a * 9 + p[:, 1] * 40 + 2 * noise(p, 4))
        d = np.minimum(ring(p, (0, .045, .0), .335, .075, rot(7, 0, 3), sq=(1.05, 1)), ring(p, (0, -.055, -.015), .355, .08, rot(-3, 0, -4), sq=(1.05, 1.03)))
        d = smin(d, ell(p, (-.07, -.05, -.40), (.105, .09, .08), rot(0, 0, 14)), .03)                                          # the knot
        x, y, z = p.T
        if who != "hatch":
            u = local(p, (-.13, -.36, 0), rot(0, 0, 9)); m = smax(np.abs(u[:, 0]) - .115 - .10 * np.clip(-.05 - u[:, 1], 0, 1), np.abs(u[:, 1]) - .32, .04)
            d = np.minimum(d, np.maximum(slab(m, np.minimum(body(p), fleece(p)) - .028 + .014 * np.sin(u[:, 0] * 42 + 2 * u[:, 1] * 3), .030, .02), z))
        else: d = smin(d, np.maximum(ell(p, (0, -.17, -.37), (.17, .15, .11)), -1 - z), .05)
        return d + f
    def hips(p): return smin(loft(p, [(-1.52, .44, .37), (-1.40, .54 * B, .44 * B), (-1.22, .53 * B, .44 * B)], .10, 2.2), ell(mirror(p), (.27, -1.42, 0), (.27, .22, .30)), .08)
    def belt(p): return loft(p, [(-1.325, .565 * B, .475 * B), (-1.215, .56 * B, .47 * B)], .02, 2.25)
    TORSO = dict(jacket=jacket, knit=knit, fleece=fleece, scarf=scarf, metal=metal, trousers=hips, belt=belt)
    # ---- arms ----
    def upper(s): return dict(jacket=lambda p: smin(RK.sleeve(p, [(-.78, .20, .20), (-.62, .215, .22), (-.35, .212, .222), (0, .215, .24), (.14, .18, .205), (.25, .09, .10)], .005 + .010 * step(-p[:, 1], .36, .62), 1 + s, 21), ell(p, (0, 0, 0), (.22, .24, .25)), .05))
    def hand(p, s):
        """a leather glove, half closed, its thumb in front"""
        q = p.copy(); q[:, 0] *= s; d = smin(box(q, (0, -.565, -.01), (.085, .115, .135), .07), cone(q, (0, -.40, 0), (0, -.48, 0), .125, .12), .05)
        for i in range(4):
            z = -.105 + i * .071; l = (.95, 1.05, 1, .85)[i]; a, b, c, e = (.01, -.645, z), (-.015, -.645 - .085 * l, z), (-.085, -.70 - .055 * l, z), (-.13, -.665 - .01 * l, z)
            d = smin(d, melt([cone(q, a, b, .043, .042), cone(q, b, c, .042, .039), cone(q, c, e, .039, .033)], .012), .018)
        d = smin(d, melt([cone(q, (-.02, -.50, -.10), (-.065, -.59, -.185), .055, .046), cone(q, (-.065, -.59, -.185), (-.125, -.665, -.175), .046, .038)], .012), .02)
        for i in range(3): d = cut(d, tube(q, [(.085, -.48, -.05 + i * .05), (.09, -.62, -.07 + i * .07)], .004), .018)
        return d
    def fore(s):
        def cloth(p): return smin(RK.sleeve(p, [(-.40, .185, .185), (-.15, .205, .21), (.02, .212, .218), (.17, .14, .14)], .012, 4 + s, 24), ell(p, (0, 0, 0), .21), .04)
        def cuff(p): return ring(p, (0, -.39, 0), .135, .088, sq=(1, 1)) - .014 * noise(p, 15) - .008 * noise(p, 30, 2)
        return dict(jacket=cloth, fleece=cuff, glove=lambda p: hand(p, s))
    def leg(p): return RK.sleeve(p, [(-.80, .20, .21), (-.62, .245, .25), (-.35, .235, .245), (0, .26, .28), (.18, .18, .2)], .013, 2, 18)
    def boot(p):
        d = loft(p, [(-.50, .185, .20, 0, -.02), (-.30, .20, .21, 0, .01), (-.10, .225, .23)], .03); foot = melt([ell(p, (0, -.54, -.15), (.20, .155, .34)), ell(p, (0, -.555, -.38), (.19, .125, .17)), ell(p, (0, -.52, .08), (.18, .17, .16))], .10); d = smin(d, smax(foot, -.655 - p[:, 1], .02), .10)
        d = cut(d, tube(p, [(-.17, -.60, -.33), (-.12, -.47, -.355), (0, -.42, -.36), (.12, -.47, -.355), (.17, -.60, -.33)], .004), .014)
        return d + .010 * step(-p[:, 1], .16, .3) * step(p[:, 1], -.5, -.38) * np.sin(p[:, 1] * 55 + 2.4 * noise(p, 4))
    def laces(p):
        d = None
        for i in range(5):
            y = -.17 - i * .062; z = -.225 - (.0 if i < 3 else (.045 if i == 3 else .11)); e = tube(p, [(-.07, y, z + .02), (0, y - .02 * (-1) ** i, z - .012), (.07, y, z + .02)], .013); d = e if d is None else np.minimum(d, e)
        return d
    def sole(p):
        x, y, z = p.T; m = poly2(np.abs(x), z, [(-.1, -.56), (.10, -.55), (.18, -.45), (.205, -.28), (.165, -.02), (.175, .16), (.12, .25), (-.1, .255)]); return np.minimum(slab(m, y + .655, .028, .014), slab(np.maximum(m, .02 - z), y + .655, .028, .012))
    def cufftop(p): return ring(p, (0, -.11, 0), .175, .082) - .014 * noise(p, 15) - .008 * noise(p, 30, 2)
    SHIN = dict(boot=boot, rubber=sole, fleece=cufftop, scarfless=laces)
    SHIN["laces"] = SHIN.pop("scarfless")
    # ---- paint ----
    def skinpaint(p, n, ao, edge):
        q = mirror(p); q[:, 0] /= w; v = fbm(p, 6, 4); col = np.array(k["skin"], F) * (1 + .07 * v + .04 * noise(p, 60))[:, None]
        def tint(c, a): nonlocal col; col = col + (np.array(c, F) - col) * np.clip(a, 0, 1)[:, None]
        red = np.array(k["skin"], F) * np.array([.98, .62, .55], F); low = np.array(k["skin"], F) * np.array([.52, .46, .46], F)
        tint(red, .26 * np.exp(-(ell(q, (.27, .57, -.44), .001) / .14) ** 2)); tint(red, .34 * np.exp(-(ell(q, (0, .56, -.62), .001) / .085) ** 2))
        tint(red * .82, .60 * (np.maximum(np.abs(p[:, 1] - .335) - .038, np.abs(p[:, 0]) - .15) < 0) * (p[:, 2] < -.44)); tint(low, .40 * np.exp(-(np.clip(ell(q, (.215, .73, -.47), (.13, .06, .12)), 0, None) / .03) ** 2))
        if who != "maddox": tint(low if who == "young" else np.array((150, 140, 134), F), (.16 if who == "young" else .30) * step(p[:, 1], .50, .32) * step(q[:, 2], .0, -.2) * (.6 + .8 * noise(p, 75)))
        return col, .46 + .07 * v, np.zeros(len(p), F)
    def eyepaint(p, n, ao, edge):
        q = mirror(p); q[:, 0] /= w; f = local(q, EYE); f = f / (np.linalg.norm(f, axis=1, keepdims=True) + 1e-9); look = np.array([-.03, -.02, -1], F); look /= np.linalg.norm(look); a = np.degrees(np.arccos(np.clip(f @ look, -1, 1)))
        col = np.tile(np.array((226, 218, 204), F), (len(p), 1)); iris = np.array(k["iris"], F) * (1.0 + .5 * noise(f * 6, 5) + .5 * np.clip((a - 9) / 10, 0, 1))[:, None]
        for c, r, s in ((np.array((30, 24, 22), F), 25, 1.6), (iris, 22.5, 1.5), (np.array((8, 7, 8), F), 10.5, 1.2)): t = step(-a, -(r + s), -(r - s))[:, None]; col = col + (c - col) * t
        hi = np.linalg.norm(local(q, (.215, .728, -.385)) / BALL - np.array([.10, .16, -.98], F), axis=1); t = step(-hi, -.085, -.055)[:, None]; col = col + (255 - col) * t  # a spark of light: life
        shadow = step(q[:, 1], .728 + .042, .728 + .008); return col * (.55 + .45 * shadow)[:, None], np.full(len(p), .12, F), np.zeros(len(p), F)
    def hairpaint(p, n, ao, edge): s = noise(p * np.array([1.5, .3, 1.5], F), 60, 4); return np.array(k["hair"], F) * (1 + .30 * s + .16 * fbm(p, 7) + .5 * np.clip(edge, -.5, 1))[:, None], np.full(len(p), .6, F), np.zeros(len(p), F)
    def woolly(p, n, ao, edge): s = noise(p, 28, 2); return np.array((214, 196, 162), F) * (1 + .12 * s + .35 * np.clip(edge, -1, .5))[:, None], np.full(len(p), .95, F), np.zeros(len(p), F)
    def lenspaint(p, n, ao, edge): q = mirror(p); t = np.clip((p[:, 1] + .17) / .34, 0, 1)[:, None]; return np.array((60, 26, 10), F) + (np.array((236, 150, 56), F) - np.array((60, 26, 10), F)) * t ** 1.6, np.full(len(p), .08, F), np.full(len(p), .35, F)
    def knitpaint(p, n, ao, edge): return RK.coatpaint(np.array(k["jacket"], F) * .55)(p, n, ao, edge)
    def scarfpaint(p, n, ao, edge):
        c, r, m = RK.coatpaint(k["scarf"], .8)(p, n, ao, edge); return c, r, m
    J = RK.leather(k["jacket"], .44) if k["leather"] else RK.coatpaint(k["jacket"], .82)
    PAINT = dict(skin=skinpaint, eye=eyepaint, hair=hairpaint, cap=RK.leather(k["cap"], .42), metal=RK.metalpaint((176, 128, 58), .30, (240, 206, 130)), belt=RK.leather((66, 40, 29), .5), lens=lenspaint, jacket=J, knit=knitpaint, fleece=woolly, scarf=scarfpaint, trousers=RK.coatpaint(k["trousers"], .85),
                 glove=RK.leather((78, 48, 34) if who != "hatch" else (56, 40, 34), .45), boot=RK.leather((50, 35, 30), .34), rubber=RK.flat((26, 22, 22), .8), laces=RK.flat((150, 130, 98), .8))
    grain = lambda p: .0016 * fbm(p, 30, 3); fluff = lambda p: .004 * noise(p, 48) + .0025 * noise(p, 85)
    HEIGHT = dict(cap=grain, glove=grain, boot=grain, belt=grain, jacket=grain if k["leather"] else RK.wool, knit=RK.wool, scarf=RK.wool, trousers=RK.wool, fleece=fluff, hair=lambda p: .0035 * noise(p * np.array([1.5, .3, 1.5], F), 60, 4), skin=lambda p: .0006 * noise(p, 75) + .0008 * noise(p, 36))
    P = dict(torso=TORSO, head=HEAD, goggles=GOG, armL=upper(-1), armR=upper(1), foreL=fore(-1), foreR=fore(1), legL=dict(trousers=leg), legR=dict(trousers=leg), shinL=SHIN, shinR=SHIN)
    BX = dict(torso=((-.95, -1.62, -.75), (.95, .32, .75)), head=((-.72, -.25, -.78), (.72, 1.36, .72)), goggles=((-.75, -.25, -.12), (.75, .25, 1.30)), armL=((-.34, -.88, -.34), (.34, .34, .34)), foreL=((-.33, -.88, -.33), (.33, .3, .33)), legL=((-.36, -.9, -.36), (.36, .3, .36)), shinL=((-.36, -.74, -.64), (.36, .08, .36)))
    for a in ("arm", "fore", "leg", "shin"): BX[a + "R"] = BX[a + "L"]
    V = lambda *a: np.array(a, float); u = math.radians(36); G = V(0, .66, 0) + rot(36, 0, 0) @ V(0, .06, -.58)
    AT = dict(torso=(None, V(0, 0, 0)), head=("torso", V(0, 0, 0)), goggles=("torso", G), armL=("torso", V(-.66, -.24, 0)), armR=("torso", V(.66, -.24, 0)), foreL=("armL", V(0, -.62, 0)), foreR=("armR", V(0, -.62, 0)), legL=(None, V(-.3, -1.42, 0)), legR=(None, V(.3, -1.42, 0)), shinL=("legL", V(0, -.62, 0)), shinR=("legR", V(0, -.62, 0)))
    c = dict(skin=k["skin"], hair=k["hair"], eye=(225, 218, 204), cap=k["cap"], metal=(200, 150, 70), belt=(66, 40, 29), lens=(236, 150, 56), jacket=k["jacket"], knit=tuple(int(x * .55) for x in k["jacket"]), fleece=(214, 196, 162), scarf=k["scarf"], trousers=k["trousers"], glove=(78, 48, 34), boot=(50, 35, 30), rubber=(26, 22, 22), laces=(150, 130, 98))
    return dict(PIECES=P, BOX=BX, AT=AT, STAND=2.72, FACE=.62, COL=c, PAINT=PAINT, HEIGHT=HEIGHT, SAME=dict(legR="legL", shinR="shinL"), POSE={"goggles": (36, 0, 0)},
                TRIS=dict(torso=2300, head=3800, goggles=700, armL=300, armR=300, foreL=540, foreR=540, legL=130, shinL=400), SIZE=dict(head=1.8, goggles=1.1, legL=.6, shinL=.8, foreL=1, foreR=1), FINE=dict(), CARE=dict(head=lambda p: np.clip(.25 + .5 * step(-p[:, 2], .05, .3) * (p[:, 1] < 1.0) * (p[:, 1] > .1), 0, 1)))
