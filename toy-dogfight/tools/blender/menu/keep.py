"""Trailer poster of Operation Midnight: The Keep exactly as it stands in the game, General Rook over it, one jet coming at us.
  lune run tools/harness/dump_boss.luau $MENU_WORK/keep.json gate open all
  SMOOTH=1 lune run tools/blender/models/dump.luau $MENU_WORK/rook.json general:fist:bust
  BAKED=build/furniture:<web.py folder> SMOOTH_WORK=<build folder> bash run.sh keep.py [samples] [scale %]        -> $MENU_WORK/p_keep.png (render), d_keep.png (distance), keep.png (finished)
  bash run.sh keep.py finish                     -> only the smoke, fire, rain and light on top again"""
from common import *
import json, random, cv2
W, H = 960, 1440
CAM, AIM, LENS = (4.0, -60, 1.5), (.6, 0, 19.2), 37
FAR = 160.0
JET = (4.7, -42.0, 4.5)

def scene():
    import battle; from jet import jet; from general import general
    battle.O[:] = (46, 0, -240); P = battle.P
    parts = [p for p in json.load(open(work("keep.json")))["parts"] if -62 < p["c"][0] < 150 and -300 < p["c"][2] < -198 and p["c"][1] < 126 and not (p["c"][1] > 98 and p["c"][2] > -252 and not 80 < p["c"][0] < 135) and not (p["c"][1] > 95 and 48 < p["c"][0] < 66) and p["t"] < .5 and max(p["z"]) < 90]
    grey = lambda c: [max(q, 14) * f for q, f in zip(c, (.80, .84, .92))]
    def tone(p, c):                                                                     # colder steel, darker planks; what glows stays warm
        if p["m"] == "Neon": return c
        if p["m"] in ("Wood", "WoodPlanks"): return [q * .62 for q in c]
        return grey(c)
    battle.house(parts, lambda w: w, tone, .06)
    m = bpy.data.materials.get("hNeon"); [n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED"][0].inputs["Emission Strength"].default_value = 3.6
    fl = M("wet"); n = fl.noise(fl.coord(), .22, 7, .6); fl.set(col=fl.mix(n, srgb(10, 13, 18), srgb(26, 30, 36)), rough=fl.rng(n, .42, .6, .08, .5), normal=fl.bump(fl.noise(fl.coord(), 1.4, 6), .25, .05)); box("floor", (400, 400, 1), (0, 0, -.5), bevel=0, mat=fl.m)
    random.seed(4); junk = painted("junk", (46, 48, 54), chips=.4, scale=1.5)
    for i in range(46): q = random.uniform(.15, .8); box("junk", (q * 1.6, q, q * .7), (random.uniform(-16, 18), random.uniform(-34, -7), q * .25), [random.uniform(-30, 30) for _ in range(3)], .04, junk)
    # General Rook, waist up, behind his walls. The fire is on one side of him, the night on the other
    world((16, 24, 44), .16)
    general((1.2, 32, 33.5), 14.5, 1.1)
    him = (1.2, 26, 45)
    light("AREA", (-40, 20, 40), him, 70000, (255, 156, 82), 9); light("AREA", (-24, 52, 56), (1.2, 32, 46), 60000, (255, 104, 36), 10); light("AREA", (32, 50, 56), (1.2, 32, 44), 52000, (120, 160, 255), 10); light("AREA", (28, 2, 50), him, 1600, (120, 156, 230), 10)
    light("AREA", (-4, 14, 27), (1, 27, 36), 2000, (255, 128, 52), 7)
    # the fortress: furnace, floodlights from the floor, moon from behind
    light("POINT", P(46, 27, -226), (0, 0, 0), 2600, (255, 138, 48), 1.2); light("AREA", P(46, 26, -228), P(46, 4, -150), 5200, (255, 140, 56), 4)
    for x, to in ((-10, (-14, 60, -236)), (84, (100, 78, -236)), (62, (46, 80, -232))): light("SPOT", P(x, 3, -196), P(*to), 26000, (255, 176, 104), .4, 62, .7)
    light("AREA", (-34, 34, 46), (0, 0, 14), 34000, (110, 150, 255), 22); light("AREA", (34, -30, 34), (2, 0, 14), 13000, (130, 166, 245), 22); light("AREA", (-26, -34, 5), (0, 0, 10), 8000, (255, 138, 62), 8)
    for x, y, z, p in ((-15.5, -7, 1.5, 1500), (14.5, -10, 1.2, 1500), (17, -2, 18, 900)): light("POINT", (x, y, z), (0, 0, 0), p, (255, 116, 36), .8)
    # the jet
    j = stock("jet_fly", lambda: jet(gear=False, burn=1.0)); place(j, JET, (-.33, -.93, -.05), scale=1.36, bank=30)
    light("AREA", (-7, -53, 14), JET, 9000, (206, 222, 255), 6); light("AREA", (-10, -50, 1), JET, 3000, (170, 200, 255), 6); light("AREA", (17, -38, 6), JET, 8000, (255, 146, 66), 4); light("AREA", (3, -30, 15), JET, 7000, (255, 150, 80), 5)
    camera(CAM, AIM, LENS)

def distance(scale):
    """The same picture again, every surface as bright as it is far away."""
    m = M("dist"); c = m.n("ShaderNodeCameraData"); m.nt.nodes.remove(m.b); e = m.n("ShaderNodeEmission"); m.link(m.math("DIVIDE", c.outputs["View Distance"], FAR), e.inputs[0]); m.link(e.outputs[0], m.out.inputs[0])
    s = bpy.context.scene; s.view_layers[0].material_override = m.m; world((255, 255, 255), 1); r = s.render; s.cycles.samples = 4; s.cycles.use_denoising = False; s.view_settings.view_transform = "Raw"; s.view_settings.look = "None"; r.filepath = work("d_keep.png"); r.resolution_percentage = scale; bpy.ops.render.render(write_still=True)

# ---- in front of the lens -------------------------------------------------------------------------------------------
def project(p):
    d = (Vector(p) - Vector(CAM)); q = (Vector(AIM) - Vector(CAM)).to_track_quat("-Z", "Y").inverted(); v = q @ d; f = LENS / 36 * H
    return W / 2 + v.x / -v.z * f, H / 2 - v.y / -v.z * f, -v.z
def fbm(h, w, cell, seed, octaves=6, stretch=(1, 1)):
    g = np.random.default_rng(seed); out = 0; amp = 1; tot = 0
    for o in range(octaves):
        a = max(2, int(h / cell * stretch[1] * 2 ** o) + 3); b = max(2, int(w / cell * stretch[0] * 2 ** o) + 3)
        if a > h * 1.5 or b > w * 1.5: break
        out = out + amp * cv2.resize(g.random((a, b)).astype(np.float32), (w, h), interpolation=cv2.INTER_CUBIC); tot += amp; amp *= .55
    return out / tot
def warp(im, dx, dy):
    h, w = im.shape[:2]; X, Y = np.meshgrid(np.arange(w, dtype=np.float32), np.arange(h, dtype=np.float32)); return cv2.remap(im, X + dx.astype(np.float32), Y + dy.astype(np.float32), cv2.INTER_LINEAR, borderMode=cv2.BORDER_REFLECT)
def smooth(a, b, x): t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)
screen = lambda a, b: 1 - (1 - a.clip(0, 1)) * (1 - b.clip(0, 1))
def blur(a, s): return cv2.GaussianBlur(a.astype(np.float32), (0, 0), s)

def finish():
    rgb = lambda n: cv2.cvtColor(cv2.resize(cv2.imread(work(n)), (W, H), interpolation=cv2.INTER_LANCZOS4), cv2.COLOR_BGR2RGB).astype(np.float32) / 255
    a = rgb("p_keep.png"); d = cv2.resize(cv2.imread(work("d_keep.png"), -1)[..., 0].astype(np.float32) / 65535, (W, H), interpolation=cv2.INTER_AREA) * FAR
    Y, X = np.mgrid[0:H, 0:W].astype(np.float32); rng = np.random.default_rng(7)
    sky = d > 150; behind = lambda k, soft=2: smooth(k - soft, k + soft, d)               # 1 where the picture is further away than k
    # night sky with low cloud: cold on the left, lit by fire on the right and at the skyline
    c = fbm(H, W, 520, 3, 7, (1, 1.5)); c = warp(c, (fbm(H, W, 300, 4) - .5) * 260, (fbm(H, W, 300, 5) - .5) * 160); cl = smooth(.36, .68, c)[..., None]
    warm = np.exp(-(((X - 150) / 520) ** 2 + ((Y - 640) / 420) ** 2))[..., None]; cold = np.array((.030, .052, .095)) + cl * np.array((.075, .105, .16)) * (1 - .4 * Y / H)[..., None]
    s = cold + warm * (.25 + cl) * np.array((.62, .21, .055)); a = a * (1 - sky[..., None]) + s * sky[..., None] if not isinstance(sky, np.ndarray) else a * (1 - blur(sky, .7))[..., None] + s * blur(sky, .7)[..., None]
    # General Rook: one half of him in the night, his coat goes down into the smoke
    him = blur(((d > 76) & ~sky).astype(np.float32), .8); shade = him * smooth(478, 560, X + (Y - 420) * .06) * smooth(700, 560, Y) * .66 + him * smooth(500, 780, Y) * .45
    keep_ = smooth(.45, .75, a[..., 0]) * smooth(.12, .4, a[..., 0] - a[..., 2]) * (np.hypot((X - 560) / 60, (Y - 395) / 30) < 1); a = a * (1 - (shade * (1 - keep_)).clip(0, .8))[..., None]
    # searchlights: from the floor behind the walls, past him on both sides
    n = fbm(H, W, 240, 9, 6, (1, 1)); beams = np.zeros((H, W), np.float32)
    for p, to, k, wide in (((-16, 9, 6), (-90, -160), .62, .070), ((-9, 12, 10), (250, -120), .30, .055), ((16, 9, 8), (1010, -90), .55, .066), ((10, 12, 10), (770, -160), .26, .05)):
        x0, y0, z = project(p); v = np.array((to[0] - x0, to[1] - y0)); L = np.hypot(*v); v /= L; t = (X - x0) * v[0] + (Y - y0) * v[1]; o = np.abs((X - x0) * v[1] - (Y - y0) * v[0]) / (10 + t.clip(0) * wide)
        beams += k * np.exp(-o ** 2 * 1.6) * smooth(-8, 40, t) * np.clip(1.1 - t / L * .85, 0, 1) * (.45 + 1.1 * n) * (behind(z) * (1 - .55 * (~sky)))
    a = screen(a, beams[..., None] * np.array((.80, .88, 1.0)))
    # air: what is further away is paler, more so near the ground
    f = (1 - np.exp(-np.maximum(d.clip(0, 110) - 44, 0) / 190))[..., None] * (.55 + .8 * smooth(500, 1050, Y))[..., None]; side = smooth(0, W, X)[..., None]
    a = a * (1 - f) + f * (np.array((.42, .20, .10)) * (1 - side) + np.array((.13, .19, .31)) * side)
    # smoke: columns behind the walls and across his chest, a low bank before the fortress. Lit from below by the fires
    def column(p, lean, high, w0, seed, k):
        nonlocal a
        x0, y0, z = project(p); t = ((y0 - Y) / high); cx = x0 + lean * t.clip(0) ** 1.3 + (fbm(H, W, 260, seed) - .5) * 190 * t.clip(0, 1); r = w0 * (1 + 3.2 * t.clip(0)); q = fbm(H, W, 190, seed + 1, 7); q = warp(q, (fbm(H, W, 90, seed + 2) - .5) * 90, (fbm(H, W, 90, seed + 3) - .5) * 90)
        m = np.clip(1.25 - ((X - cx) / r) ** 2, 0, 1) * smooth(.30, .62, q) * smooth(-.02, .10, t) * smooth(1.05, .45, t) * k * behind(z); lit = np.exp(-t.clip(0) * 4.2)[..., None]; rim = smooth(.42, .7, q)[..., None]
        col = np.array((.045, .048, .060)) + rim * np.array((.060, .062, .076)) + lit * rim * np.array((.85, .30, .07)); a = a * (1 - m[..., None]) + col * m[..., None]
    fires = [((-11.6, -12, .1), 78, 1), ((13.6, -13, .1), 62, 2), ((14.6, -1, 20.4), 34, 3), ((-9.8, 0, 12.2), 38, 4), ((-5.5, -21, .1), 26, 5)]
    column((-17, 5, 3), -40, 1050, 60, 21, .86); column((18, 6, 16), 90, 820, 42, 31, .84); column((3, 18, 21), 40, 300, 300, 41, .55)
    for (p, h, seed) in fires:                                                             # flames: tongues of noise, white inside
        x0, y0, z = project(p); g = np.random.default_rng(seed); m = np.zeros((H, W), np.float32)
        n1, n2 = fbm(H, W, h * .8, 60 + seed, 5, (1.2, .6)) - .5, fbm(H, W, h * .25, 80 + seed, 4, (1.3, .6)) - .5
        for i in range(9):                                                                 # tongues: a drop with a long tip, pulled about by the noise, the tall ones in the middle
            ox = g.normal(0, .42); hi = h * g.uniform(.75, 1.7) * (1.15 - .55 * abs(ox)); wd = h * g.uniform(.13, .24); t = (y0 + h * .05 * g.uniform(-1, 1) - Y) / hi
            x = X - x0 - ox * h - n1 * h * 1.5 * t.clip(0, 2) - n2 * h * .5 * t.clip(0, 1); prof = np.where(t < .16, np.sqrt((t / .16 + .55).clip(0) / 1.55), (1 - (t - .16) / .84).clip(0) ** .85); m = np.maximum(m, (1 - np.abs(x) / (wd * prof + 1e-3)).clip(0) ** .7 * (1 - .55 * t.clip(0, 1)) * (prof > 0) * g.uniform(.75, 1))
        m = blur(m, .9) * behind(z, 1); fire = np.stack([smooth(0, .42, m), smooth(.10, .95, m) * .66, smooth(.45, 1.05, m) * .46], -1); a = screen(a, fire + blur(fire, h * .10) * .55)
        gl = np.exp(-(((X - x0) / (h * 2.3)) ** 2 + ((Y - y0 + h * .4) / (h * 1.9)) ** 2)); a = screen(a, gl[..., None] * np.array((.46, .16, .035)) * (.4 + .6 * behind(z - 6))[..., None])
    q = warp(fbm(H, W, 420, 51, 7, (1, 2.6)), (fbm(H, W, 200, 52) - .5) * 150, 0 * X); bank = smooth(.40, .72, q) * np.exp(-((Y - 1110) / 95) ** 2) * .62 * behind(48); a = a * (1 - bank[..., None]) + bank[..., None] * (np.array((.40, .21, .12)) * (1 - side) + np.array((.17, .21, .29)) * side)
    # tracers: from the gate guns and the quad mount to where the jet was, and past us
    glow_ = np.zeros((H, W), np.float32); core = glow_.copy()
    def streak(p, q, w, k): x, y = [int(v * 8) for v in p], [int(v * 8) for v in q]; m = np.zeros((H, W), np.float32); cv2.line(m, x, y, 1.0, max(1, int(w)), cv2.LINE_AA, 3); return m * k
    mask = behind((Vector(JET) - Vector(CAM)).length + 3, 1)
    for p, to, cnt, seed in (((-.8, -5.5, 20.6), (-120, 1290), 7, 1), ((.8, -5.5, 20.6), (-60, 1340), 7, 2), ((-15.5, -5, 16), (-120, 1010), 6, 3), ((15, -6.5, 23.5), (1080, 760), 5, 4), ((-15, -5, 17), (420, 330), 5, 5)):
        x0, y0, _ = project(p); g = np.random.default_rng(seed)
        for i in range(cnt):
            t = (i + g.uniform(.1, .7)) / cnt; l = .05 + .05 * t; e = [(x0 + (to[0] - x0) * v, y0 + (to[1] - y0) * v) for v in (t, t + l)]; m = streak(*e, 1 + 3 * t, 1); core = np.maximum(core, m); glow_ = np.maximum(glow_, m)
    core, glow_ = core * mask, glow_ * mask; a = screen(a, (blur(glow_, 9) * 2.4 + blur(glow_, 3) * 1.1)[..., None] * np.array((1, .38, .08))); a = screen(a, blur(core, .8)[..., None] * np.array((1.0, .86, .55)))
    for x, y, _ in (project((-.8, -5.6, 20.6)), project((.8, -5.6, 20.6))):                  # muzzle flash
        r = np.hypot(X - x, Y - y); an = np.arctan2(Y - y, X - x); a = screen(a, (np.exp(-r / (9 + 7 * np.abs(np.cos(an * 2.5 + x)))) * 1.2)[..., None] * np.array((1, .72, .32)))
    # embers, near ones large and soft
    for cnt, r0, r1, soft, k, seed in ((420, .5, 1.3, .5, 1.0, 1), (60, 1.6, 3.0, 1.2, .9, 2), (15, 5, 10, 5, .55, 3)):
        g = np.random.default_rng(seed); m = np.zeros((H, W), np.float32)
        for i in range(cnt):
            x = g.choice([g.normal(190, 170), g.normal(800, 150), g.uniform(0, W)]); y = g.uniform(260, 1400); r = g.uniform(r0, r1); an = g.uniform(-1.2, -.3); l = r * g.uniform(1, 5); m = np.maximum(m, streak((x, y), (x + math.cos(an) * l, y + math.sin(an) * l), r * 2, g.uniform(.4, 1)))
        a = screen(a, blur(m, soft)[..., None] * np.array((1, .50, .13)) * k); a = screen(a, blur(m, soft * 5 + 2)[..., None] * np.array((1, .28, .05)) * k)
    # rain: thin straight threads, three depths
    for cnt, l, w, k, soft, seed in ((900, 34, 1, .16, .5, 1), (260, 80, 1, .22, .7, 2), (42, 190, 2, .16, 1.6, 3)):
        g = np.random.default_rng(seed + 20); m = np.zeros((H, W), np.float32)
        for i in range(cnt): x, y = g.uniform(-60, W + 60), g.uniform(-80, H); q = l * g.uniform(.6, 1.3); m += streak((x, y), (x - q * .13, y + q), w, k * g.uniform(.4, 1))
        a = screen(a, blur(m, soft)[..., None] * np.array((.70, .80, 1.0)))
    w_ = smooth(1195, 1260, Y)[..., None]; g_ = a.mean(2, keepdims=True); a = a * (1 - w_ * .45) + w_ * .45 * g_ * np.array((.92, .98, 1.10)); a = a * (1 - .18 * w_)
    # his eyes burn: the render makes bright orange pale
    e_ = np.maximum(np.exp(-((X - 467) / 26) ** 2 - ((Y - 397) / 13) ** 2), np.exp(-((X - 563) / 26) ** 2 - ((Y - 396) / 13) ** 2)); m = (smooth(.42, .7, a.max(2)) * smooth(.25, .5, e_)); a = a * (1 - m[..., None]) + m[..., None] * np.array((1.0, .56, .10)); a = screen(a, blur(m, 9)[..., None] * np.array((.75, .26, .03)))
    # lens and grade: glow, teal shadows and amber light, dark corners, a clean dark foot, fine grain
    l = a.max(2); hot = a * smooth(.72, 1.0, l)[..., None]; a = screen(a, blur(hot, 7) * .28 + blur(hot, 34) * .30); l = a.mean(2, keepdims=True); a = a + (1 - smooth(0, .42, l)) * np.array((-.012, .002, .018)); a = l + (a - l) * 1.10; a = np.clip(a, 0, 1); a = a * (1 - .20) + .20 * a * a * (3 - 2 * a)
    v = ((X / W - .5) / .72) ** 2 + ((Y / H - .47) / .78) ** 2; a = a * (1 - .42 * smooth(.35, 1.05, v))[..., None] * (1 - .35 * smooth(1220, H, Y))[..., None]; a = a + (rng.normal(0, .011, (H, W, 1)))
    a = a + .35 * (a - cv2.GaussianBlur(a.astype(np.float32), (0, 0), 1.3)); cv2.imwrite(work("keep.png"), cv2.cvtColor((a.clip(0, 1) * 255).astype(np.uint8), cv2.COLOR_RGB2BGR))

if __name__ == "__main__":
    if sys.argv[1:] != ["finish"]:
        k, sc = int(sys.argv[1]) if len(sys.argv) > 1 else 30, int(sys.argv[2]) if len(sys.argv) > 2 else 100
        reset(); scene(); render(work("p_keep.png"), W, H, k, sc, exposure=.0, bounces=4); distance(sc)
    finish()
