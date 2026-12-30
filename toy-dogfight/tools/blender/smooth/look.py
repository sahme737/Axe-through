"""Quick look at the shapes themselves: python3 look.py <figure> out.png [--pose stand] [--pieces a,b] [--h .012] [--cams front,side,back,face]"""
import argparse, math, sys, time, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__))); sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "../menu"))
from sdf import *
import names as names_
import bpy, bmesh
from mathutils import Matrix, Vector
from multiprocessing import Pool
ap = argparse.ArgumentParser(); ap.add_argument("figure"); ap.add_argument("out"); ap.add_argument("--pieces", default=""); ap.add_argument("--h", type=float, default=.014); ap.add_argument("--cams", default="front,side,back"); ap.add_argument("--pose", default="stand"); ap.add_argument("--w", type=int, default=520); ap.add_argument("--hh", type=int, default=760); ap.add_argument("--jaw", type=float, default=0); ap.add_argument("--face", default="calm")
A = ap.parse_args(); fig = names_.load(A.figure); names = A.pieces.split(",") if A.pieces else list(fig.PIECES)
if A.pieces and hasattr(fig, "AUTO"): fig.AT.update({n: (None, np.array(((i - (len(names) - 1) / 2) * 7.6, 0, 0))) for i, n in enumerate(names)}); fig.CAMS.update(grid=((-9 * len(names), 20 * max(1, len(names) * .7), 6), (0, 0, 0), 62)); fig.STAND = 4.5
COL = dict(skin=(142, 126, 114), hair=(74, 74, 78), steel=(74, 77, 84), steel2=(48, 50, 56), band=(48, 50, 56), boot=(24, 23, 26), mark=(216, 132, 36), dark=(8, 7, 8), coat=(52, 57, 66), coat2=(36, 39, 47), red=(104, 30, 30), glove=(26, 25, 28), trousers=(34, 37, 44), rubber=(12, 12, 13), eye=(255, 150, 36)); COL.update(getattr(fig, "COL", {}))
def make(n):
    v, f = surface(fig.PIECES[n], *fig.BOX[n], A.h * getattr(fig, "FINE", {}).get(n, .6 if n in ("skull", "jaw", "browL", "browR", "eyes", "head", "foreL", "foreR") else 1)); return n, v, f, evaluate(fig.PIECES[n], v)[1]
def R_(x, y, z): return Matrix([list(map(float, r)) for r in rot(x, y, z)]).to_4x4()
def pose(name):
    J = {n: Matrix() for n in fig.AT}
    P = dict(stand=dict(skull=(-4, 0, 0), armL=(-20, -122, -14), armR=(-20, 122, 14), foreL=(70, 0, 0), foreR=(70, 0, 0)), rest=dict(armL=(0, 0, -8), armR=(0, 0, 8), foreL=(10, 0, 0), foreR=(10, 0, 0)),
             fist=dict(chest=(-5, 0, 0), skull=(-10, 0, 0), armR=(-20, 122, 14), foreR=(70, 0, 0), armL=(34, -26, -12), foreL=(92, 0, 0)), point=dict(chest=(3, -12, 0), skull=(4, 12, 0), armL=(-20, -122, -14), foreL=(70, 0, 0), armR=(50, -10, 8), foreR=(42, 0, 0)), none={})[name]
    for n in J:
        if n in P: J[n] = R_(*P[n])
    f = dict(calm=(0, 8), angry=(-.035, 19), shocked=(.085, -3), scared=(.06, -17))[A.face]
    for n, a in getattr(fig, "POSE", {}).items(): J[n] = R_(*a)
    if "browL" in J: J["browL"] = Matrix.Translation((0, f[0], 0)) @ R_(0, 0, -f[1]); J["browR"] = Matrix.Translation((0, f[0], 0)) @ R_(0, 0, f[1])
    if "jaw" in J: J["jaw"] = Matrix.Translation((0, -.13 * A.jaw, 0))
    W = {}
    def w(n):
        if n not in W: on, at = fig.AT[n]; W[n] = (w(on) if on else Matrix()) @ Matrix.Translation(at) @ J[n]
        return W[n]
    return {n: w(n) for n in fig.AT}
if __name__ == "__main__":
    t = time.time()
    with Pool(4) as pool: got = pool.map(make, names, 1)
    print("shapes", round(time.time() - t, 1), "s", {n: len(f) for n, v, f, k in got}, flush=True)
    from common import *
    reset(); mats = {}
    def mat(k):
        if k not in mats: mats[k] = glow(k, COL[k], 1.8) if k == "eye" and A.figure == "rook" else plain(k, COL[k], *{"gun": (.4, .9), "brass": (.35, .9), "spin": (.4, .9), "steel": (.35, .9), "steel2": (.38, .9), "band": (.38, .9), "skin": (.5, 0), "boot": (.3, 0), "glove": (.42, 0), "mark": (.4, 0)}.get(k, (.75, 0)))
        return mats[k]
    W = pose(A.pose); Q = Matrix(((1, 0, 0, 0), (0, 0, -1, 0), (0, 1, 0, 0), (0, 0, 0, 1)))
    for n, v, f, k in got:
        o = mesh(n, v, f, True); M_ = list(fig.PIECES[n])
        for m in M_: o.data.materials.append(mat(m))
        o.data.polygons.foreach_set("material_index", k[f[:, 0]].astype(np.int32)); o.matrix_world = Q @ W[n]
    st = getattr(fig, "STAND", 3.3)
    mesh("floor", [(-30, -30, -st), (30, -30, -st), (30, 30, -st), (-30, 30, -st)], [(0, 1, 2, 3)], mat=plain("fl", (110, 104, 98), .8)); world((150, 160, 180), .5)
    if hasattr(fig, "AUTO"): light("AREA", (-20, 30, 26), (0, 0, 0), 16000, (255, 240, 220), 14); light("AREA", (26, 10, 8), (0, 0, 0), 5000, (170, 200, 255), 14); light("AREA", (6, -26, 20), (0, 0, 0), 12000, (255, 220, 190), 10)
    light("AREA", (-4, 5, 4), (0, 0, .2), 420, (255, 240, 220), 3); light("AREA", (5, 2, 2), (0, 0, 0), 120, (170, 200, 255), 3); light("AREA", (2, -5, 4), (0, 0, 0), 500, (255, 220, 190), 2)
    fc = getattr(fig, "FACE", .85); C_ = dict(front=((-.8, 12, .3), (0, 0, -.75), 70), side=((-12, 1.5, .3), (0, 0, -.75), 70), back=((4, -11, 1.2), (0, 0, -.75), 70), face=((-1.1, 5.2, fc + .15), (0, 0, fc), 110), profile=((-5.3, .6, fc), (0, 0, fc), 110), three=((-3.4, 4.2, fc + .1), (0, 0, fc), 110), hand=((-2, 6, .2), (0, -.4, -.7), 110), low=((-1.5, 5, -.6), (0, 0, .6), 80)); C_.update(getattr(fig, "CAMS", {}))
    from PIL import Image
    ims = []
    for c in A.cams.split(","):
        a, b, l = C_[c]; camera(a, b, l); render(A.out + "." + c + ".png", A.w, A.hh, 24, threads=4); ims.append(Image.open(A.out + "." + c + ".png").convert("RGB"))
    s = Image.new("RGB", (A.w * len(ims), A.hh))
    for i, m in enumerate(ims): s.paste(m, (i * A.w, 0))
    s.save(A.out); [os.remove(A.out + "." + c + ".png") for c in A.cams.split(",")]
