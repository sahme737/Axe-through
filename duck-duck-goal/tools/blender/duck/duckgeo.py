"""Duck geometry (pure numpy): body/head/wing-relief/eyelids as an implicit surface meshed with
marching cubes; bill halves as lofted thin shells; eye caps.
Blender coords: X right, duck faces -Y, Z up. (Game: x=x, y=z_bl, z=y_bl.)"""
import numpy as np
from skimage import measure

# ---------------------------------------------------------------- helpers
def smin(a, b, k):
    h = np.clip(0.5 + 0.5 * (b - a) / k, 0, 1)
    return b * (1 - h) + a * h - k * h * (1 - h)

def smax(a, b, k):
    return -smin(-a, -b, k)

def sstep(e0, e1, x):
    t = np.clip((x - e0) / (e1 - e0), 0, 1)
    return t * t * (3 - 2 * t)

def catmull_closed(pts, n=48):
    P = np.asarray(pts, float); N = len(P); out = []
    for i in range(N):
        p0, p1, p2, p3 = P[(i - 1) % N], P[i], P[(i + 1) % N], P[(i + 2) % N]
        t = np.linspace(0, 1, n, endpoint=False)[:, None]
        out.append(0.5 * ((2 * p1) + (-p0 + p2) * t + (2 * p0 - 5 * p1 + 4 * p2 - p3) * t * t
                          + (-p0 + 3 * p1 - 3 * p2 + p3) * t ** 3))
    return np.concatenate(out)

# ---------------------------------------------------------------- parameters
BASE = dict(
    side=[(-1.76, 0.02), (-1.55, 0.62), (-0.70, 0.94), (0.30, 0.82), (1.00, 0.68), (1.50, 0.84),
          (1.95, 1.22), (2.08, 0.60), (1.88, -0.15), (1.35, -0.78), (0.50, -1.12), (-0.40, -1.20),
          (-1.20, -1.00), (-1.68, -0.50)],
    centre=0.39,
    wmax=1.54, wyc=-0.25, wfront=(2.2, 1.0), wback=(1.55, 1.45),
    head_c=(0.0, -0.82, 1.56), head_r=(1.02, 1.0, 0.96),
    cheek=True, neck_k=0.11,
    eye_az=33.0, eye_el=15.0, eye_r=0.31, eye_protrude=0.25,
    rim_minor=0.034, rim_k=0.11,
    lid=0.0,            # 0 = rim only; >0 = upper lid covering that fraction of the eyeball top
    lid_tilt=0.0,       # degrees; + = outer corner lower (soft/kind)
    lid_low=0.0,        # lower lid fraction
    wing=True, wing_h=0.13, wing_tips=True,
)

def unit(v):
    v = np.asarray(v, float); return v / np.linalg.norm(v)

def eye_frame(P, sign):
    az, el = np.radians(P['eye_az']), np.radians(P['eye_el'])
    d = np.array([sign * np.sin(az) * np.cos(el), -np.cos(az) * np.cos(el), np.sin(el)])
    hc, hr = np.array(P['head_c']), np.array(P['head_r'])
    R = 1.0 / np.linalg.norm(d / hr)             # ellipsoid radius along d
    r = P['eye_r']
    c = hc + d * (R - r + 2 * r * P['eye_protrude'])
    return c, d, r

# ---------------------------------------------------------------- body field
class Body:
    def __init__(self, P):
        self.P = P
        loop = catmull_closed(P['side'])
        i0, i1 = np.argmin(loop[:, 0]), np.argmax(loop[:, 0])
        self.y0, self.y1 = loop[i0, 0], loop[i1, 0]
        idx = np.arange(len(loop))
        if i0 < i1:
            a = loop[i0:i1 + 1]; b = np.concatenate([loop[i1:], loop[:i0 + 1]])[::-1]
        else:
            a = np.concatenate([loop[i0:], loop[:i1 + 1]]); b = loop[i1:i0 + 1][::-1]
        top, bot = (a, b) if a[:, 1].mean() > b[:, 1].mean() else (b, a)
        self.top = top[np.argsort(top[:, 0])]; self.bot = bot[np.argsort(bot[:, 0])]

    def zt(self, y): return np.interp(y, self.top[:, 0], self.top[:, 1])
    def zb(self, y): return np.interp(y, self.bot[:, 0], self.bot[:, 1])

    def w2(self, y):
        """Half-width squared; goes smoothly negative past the ends so the field stays well behaved."""
        P = self.P; yc = P['wyc']
        uf = np.maximum((yc - y) / (yc - self.y0), 0); ub = np.maximum((y - yc) / (self.y1 - yc), 0)
        a, e = P['wfront']; f = 1 - uf ** a; f = np.sign(f) * np.abs(f) ** e
        a, e = P['wback']; g = 1 - ub ** a; g = np.sign(g) * np.abs(g) ** e
        return P['wmax'] ** 2 * np.where(y < yc, f, g)

    def w(self, y):
        return np.sqrt(np.maximum(self.w2(y), 1e-6))

    def profile(self, ys):
        """Per-slice arrays: centre height, W2, and the ratios W2/hu^2, W2/hd^2 (held constant near/past the tips)."""
        zt, zb = self.zt(ys), self.zb(ys)
        c = zb + self.P.get('centre', 0.45) * (zt - zb)
        W2 = self.w2(ys)
        hu, hd = zt - c, c - zb
        ok = (hu > 0.10) & (hd > 0.10) & (W2 > 0.02)
        Ru = np.interp(ys, ys[ok], (W2 / np.maximum(hu, 1e-6) ** 2)[ok])
        Rd = np.interp(ys, ys[ok], (W2 / np.maximum(hd, 1e-6) ** 2)[ok])
        # centre line continues straight past the tips
        c = np.interp(ys, ys[ok], c[ok])
        return c, W2, Ru, Rd

    def raw(self, X, Y, Z, ys):
        c, W2, Ru, Rd = (a[None, :, None].astype(np.float32) for a in self.profile(ys))
        dz = Z - c
        p = self.P.get('sect_p', 2.5)       # >2 = fuller shoulders / flatter keel
        q = (np.abs(X) ** p + (np.abs(dz) * np.sqrt(np.where(dz > 0, Ru, Rd))) ** p) ** (2.0 / p)
        return -(W2 - q)

def ell_d(X, Y, Z, c, r):
    qx, qy, qz = (X - c[0]), (Y - c[1]), (Z - c[2])
    q = np.sqrt((qx / r[0]) ** 2 + (qy / r[1]) ** 2 + (qz / r[2]) ** 2)
    gq = np.sqrt((qx / r[0] ** 2) ** 2 + (qy / r[1] ** 2) ** 2 + (qz / r[2] ** 2) ** 2)
    return q * (q - 1) / np.maximum(gq, 1e-4)

def wing_height(P, Y, Z):
    """Low-relief wing as feather 'domes' in the side projection (y,z)."""
    H = P['wing_h']
    # (cy, cz, half-len, half-width, angle deg, height scale)
    F = P.get('feathers') or [
        (0.22, 0.00, 1.00, 0.56, 18, 1.00),     # shoulder / covert pad
        (0.98, -0.12, 0.60, 0.21, 14, 1.10),    # lower primary
        (1.04, 0.14, 0.62, 0.21, 24, 1.20),     # mid primary
        (0.94, 0.40, 0.58, 0.20, 36, 1.25),     # top primary
    ]
    h = np.zeros_like(Y)
    for cy, cz, a, b, ang, s in F:
        t = np.radians(ang); ca, sa = np.cos(t), np.sin(t)
        u = (Y - cy) * ca + (Z - cz) * sa; v = -(Y - cy) * sa + (Z - cz) * ca
        # teardrop: narrower toward the tip (+u)
        bb = b * (1 - P.get('wing_taper', 0.30) * np.clip(u / a, -1, 1))
        e2 = (u / a) ** 2 + (v / bb) ** 2
        h = np.maximum(h, H * s * np.clip(1 - e2, 0, 1) ** P.get('wing_pow', 0.6))
    # the leading (front) part melts into the body
    h *= sstep(-0.85, 0.05, Y) * 0.55 + 0.45 * sstep(-0.3, 0.6, Y)
    return h

def build_field(P, res=0.03, parts=('body', 'head', 'wing', 'eyes')):
    lo = np.array([-1.75, -2.15, -1.4]); hi = np.array([1.75, 2.25, 2.8])
    n = np.ceil((hi - lo) / res).astype(int) + 1
    xs = lo[0] + res * np.arange(n[0]); ys = lo[1] + res * np.arange(n[1]); zs = lo[2] + res * np.arange(n[2])
    X, Y, Z = np.meshgrid(xs.astype(np.float32), ys.astype(np.float32), zs.astype(np.float32), indexing='ij')
    B = Body(P)
    g = B.raw(X, Y, Z, ys).astype(np.float32)
    gx, gy, gz = np.gradient(g, res)
    gn = np.sqrt(gx * gx + gy * gy + gz * gz); del gx, gy, gz
    d = g / np.maximum(gn, 0.4); del g, gn
    if 'wing' in parts and P['wing']:
        side = sstep(0.45, 0.8, np.abs(X) / np.maximum(B.w(Y), 1e-3))
        d = d - wing_height(P, Y, Z) * side
        # free feather tips: flattened tapering lobes that leave the body at the back (front stays moulded in)
        for (ax, ay, az), (bx, by, bz), rb in P.get('wing_tips3d', []):
            flat = 0.60
            for sgn in (-1, 1):
                a = np.array([sgn * ax / flat, ay, az]); ab = np.array([sgn * bx / flat, by, bz]) - a
                px, py, pz_ = X / flat - a[0], Y - a[1], Z - a[2]
                t = np.clip((px * ab[0] + py * ab[1] + pz_ * ab[2]) / ab.dot(ab), 0, 1)
                dist = np.sqrt((px - t * ab[0]) ** 2 + (py - t * ab[1]) ** 2 + (pz_ - t * ab[2]) ** 2)
                d = smin(d, (dist - (rb * (1 - t ** 1.6) + 0.07)) * flat, 0.09)
    if 'head' in parts:
        hc, hr = np.array(P['head_c']), np.array(P['head_r'])
        dh = ell_d(X, Y, Z, hc, hr)
        if P['cheek']:
            cc = np.array([0, hc[1] - 0.14, hc[2] - 0.30]); cr = np.array(P.get('cheek_r', (1.0, 0.84, 0.62)))
            dh = smin(dh, ell_d(X, Y, Z, cc, cr), 0.3)
        if 'eyes' in parts:
            for sgn in (-1, 1):
                c, dr, r = eye_frame(P, sgn)
                px, py, pz_ = X - c[0], Y - c[1], Z - c[2]
                al = px * dr[0] + py * dr[1] + pz_ * dr[2]           # along eye axis
                rad = np.sqrt(np.maximum(px * px + py * py + pz_ * pz_ - al * al, 0))
                a0 = r * (1 - 2 * P['eye_protrude'])                 # axial pos of socket circle
                r0 = np.sqrt(max(r * r - a0 * a0, 1e-4))
                tor = np.sqrt((rad - (r0 + 0.02)) ** 2 + (al - a0 + 0.012) ** 2) - P['rim_minor']
                dh = smin(dh, tor, P['rim_k'])
                dist = np.sqrt(px * px + py * py + pz_ * pz_)
                if P['lid'] > 0 or P['lid_low'] > 0:
                    # lid = thin shell over the eyeball, kept above a tilted plane
                    up = np.array([0, 0, 1.0]); up = unit(up - dr * np.dot(up, dr))
                    sd = unit(np.cross(dr, up)) * sgn                  # points to the outer side
                    t = np.radians(P['lid_tilt'])
                    nup = up * np.cos(t) + sd * np.sin(t)
                    hgt = px * nup[0] + py * nup[1] + pz_ * nup[2]
                    sid = px * sd[0] + py * sd[1] + pz_ * sd[2]
                    vis = np.sqrt(max(r * r - a0 * a0, 1e-4))        # half-height of the visible cap
                    arch = P.get('lid_bow', 0.5) * sid * sid / vis   # lid edge is an arch, not a straight ledge
                    shell = dist - (r + P.get('lid_thick', 0.045))
                    if P['lid'] > 0:
                        cut = vis * (1 - 2 * P['lid'])
                        dh = smin(dh, smax(shell, cut - arch - hgt, 0.035), 0.07)
                    if P['lid_low'] > 0:
                        cut = -vis * (1 - 2 * P['lid_low'])
                        dh = smin(dh, smax(shell, hgt - cut - arch, 0.035), 0.07)
                if P.get('socket_cut', True):
                    dh = np.maximum(dh, -(dist - (r + 0.004)))
        for ang, ln, rb, lean in P.get('crest', []):
            a = np.radians(ang); dv = np.array([0, np.sin(a), np.cos(a)])
            R = 1.0 / np.linalg.norm(dv / hr); base = hc + dv * (R - 0.08)
            l2 = np.radians(ang + lean); tip = base + np.array([0, np.sin(l2), np.cos(l2)]) * ln
            ab = tip - base
            px, py, pz_ = X / 0.75 - base[0], Y - base[1], Z - base[2]
            t = np.clip((px * ab[0] + py * ab[1] + pz_ * ab[2]) / ab.dot(ab), 0, 1)
            # curl: bend the spine back as it rises
            dist = np.sqrt((px - t * ab[0]) ** 2 + (py - t * ab[1] - 0.10 * t * t) ** 2 + (pz_ - t * ab[2]) ** 2)
            dh = smin(dh, (dist - (rb * (1 - t) ** 0.9 + 0.06)) * 0.75, 0.10)
        d = smin(d, dh, P['neck_k'])
    return d, lo, res

def build_tips(P, res=0.02):
    """The free wing-tip lobes alone (both sides), as their own closed piece for the game."""
    lo = np.array([-1.6, 0.3, -0.5]); hi = np.array([1.6, 2.3, 1.5])
    n = np.ceil((hi - lo) / res).astype(int) + 1
    xs, ys, zs = (lo[i] + res * np.arange(n[i]) for i in range(3))
    X, Y, Z = np.meshgrid(xs.astype(np.float32), ys.astype(np.float32), zs.astype(np.float32), indexing='ij')
    flat = 0.60
    d = np.full(X.shape, 9.0, np.float32)
    for sgn in (-1, 1):
        ds = None
        for (ax, ay, az), (bx, by, bz), rb in P.get('wing_tips3d', []):
            a = np.array([sgn * ax / flat, ay, az]); ab = np.array([sgn * bx / flat, by, bz]) - a
            px, py, pz_ = X / flat - a[0], Y - a[1], Z - a[2]
            t = np.clip((px * ab[0] + py * ab[1] + pz_ * ab[2]) / ab.dot(ab), 0, 1)
            dist = np.sqrt((px - t * ab[0]) ** 2 + (py - t * ab[1]) ** 2 + (pz_ - t * ab[2]) ** 2)
            di = (dist - (rb * (1 - t ** 1.6) + 0.07)) * flat
            ds = di if ds is None else smin(ds, di, 0.07)
            bury = P.get('tip_bury', 0.0)
            if bury > 0:        # game piece: a root stub straight in toward the body's middle, so a flap never opens a gap
                qx, qy, qz = (X - sgn * (ax - bury)) / flat, Y - ay, Z - az
                t2 = np.clip(sgn * qx / (bury / flat), 0, 1)
                d2 = (np.sqrt((qx - t2 * sgn * bury / flat) ** 2 + qy ** 2 + qz ** 2) - (rb + 0.07)) * flat
                ds = np.minimum(ds, d2)
        d = np.minimum(d, ds)
    return d, lo, res

def mesh_field(d, lo, res):
    v, f, nrm, _ = measure.marching_cubes(d, 0.0, spacing=(res, res, res))
    return v + lo, f

# ---------------------------------------------------------------- bill (thin lofted shells)
BILL = dict(hinge=(0.0, -1.50, 1.20), L=0.93, W=0.63, n=2.6, pitch=5.0, dome=0.40, lip=0.27,
            T_up=0.095, T_lo=0.115, open=20.0, lower_len=0.80, lower_w=0.86, smile=0.30, grin=0.11)

def _disc_grid(N):
    s = np.linspace(-1, 1, N); S, T = np.meshgrid(s, s, indexing='ij')
    # denser toward the rim
    S = np.sign(S) * (1 - (1 - np.abs(S)) ** 1.5); T = np.sign(T) * (1 - (1 - np.abs(T)) ** 1.5)
    dx = S * np.sqrt(1 - T * T / 2); dy = T * np.sqrt(1 - S * S / 2)
    return dx, dy

def _plan(dx, dy, n):
    rho = np.sqrt(dx * dx + dy * dy); phi = np.arctan2(dy, dx)
    c, s = np.cos(phi), np.sin(phi)
    bx = np.sign(c) * np.abs(c) ** (2 / n); by = np.sign(s) * np.abs(s) ** (2 / n)
    return rho, rho * bx, rho * by          # along (-1 base .. 1 tip), lateral (-1..1)

def _grid_faces(N, flip):
    idx = np.arange(N * N).reshape(N, N)
    a, b, c, d_ = idx[:-1, :-1].ravel(), idx[1:, :-1].ravel(), idx[1:, 1:].ravel(), idx[:-1, 1:].ravel()
    q = np.stack([a, b, c, d_], 1)
    return q[:, ::-1] if flip else q

def upper_rim_z(B, u):
    """Height of the bill's mouth line (side view) vs u in 0..1 (base..tip): dips, then a soft upturned lip;
    the corners (small u, where the bill meets the cheeks) are pulled up for the grin."""
    return -0.20 * u + B['lip'] * u ** 3.2 + B['smile'] * np.clip(1 - u / 0.60, 0, 1) ** 1.6

def upper_arch(B, u, la):
    """Dome of the upper bill above its rim: chunky at the face, flattening into the scoop at the tip."""
    return (B['dome'] * (1 - u) ** 1.1 + 0.085) * (1 - np.abs(la) ** 2.4)

def bill_part(B, which, N=72):
    """Returns (verts, quads, inner_mask_per_quad) in duck coords."""
    dx, dy = _disc_grid(N)
    rho, al, la = _plan(dx, dy, B['n'])
    u = (al + 1) / 2
    L, W = B['L'], B['W']
    edge = np.clip(1 - rho ** 6, 0, 1) ** 0.5            # 1 inside, 0 at rim (round thin edge)
    flare = 0.95 + 0.05 * sstep(0.15, 0.75, u)
    # front edge sags in the middle and rises toward the sides: reads as a smile from the front
    grin = B.get('grin', 0.0) * np.abs(la) ** 2 * sstep(0.25, 0.9, u)
    if which == 'upper':
        x = la * W * flare
        yf = u * L
        rim = upper_rim_z(B, u) + grin
        arch = upper_arch(B, u, la)
        ztop = rim + arch + B['T_up'] * 0.5 * edge
        zbot = rim + arch * 0.70 - B['T_up'] * 0.5 * edge
    else:
        ll, lw = B['lower_len'], B['lower_w']
        x = la * W * lw * flare
        yf = u * L * ll
        uu = yf / L
        rim = upper_rim_z(B, uu) + grin * 0.8 - 0.012 + 0.02 * (1 - np.abs(la) ** 2)   # tucks just under the upper rim
        bowl = (0.26 * (1 - u) ** 1.0 + 0.10) * (1 - np.abs(la) ** 2.4)
        roll = (0.55 + 0.75 * rho ** 3) * edge          # thicker toward the rim: a soft rolled lip, thin again at the very edge
        ztop = rim - bowl * 0.55 + B['T_lo'] * 0.5 * roll - 0.02
        zbot = rim - bowl - B['T_lo'] * 0.5 * roll - 0.02
    top = np.stack([x, -yf, ztop], -1).reshape(-1, 3); bot = np.stack([x, -yf, zbot], -1).reshape(-1, 3)
    V = np.concatenate([top, bot])
    qt = _grid_faces(N, False); qb = _grid_faces(N, True) + N * N
    Q = np.concatenate([qt, qb])
    inner = np.concatenate([np.zeros(len(qt), bool), np.ones(len(qb), bool)]) if which == 'upper' \
        else np.concatenate([np.ones(len(qt), bool), np.zeros(len(qb), bool)])
    idx = np.arange(N * N).reshape(N, N); rimmask = np.zeros((N, N), bool)
    rimmask[0, :] = rimmask[-1, :] = rimmask[:, 0] = rimmask[:, -1] = True
    remap = np.arange(2 * N * N); remap[N * N + idx[rimmask]] = idx[rimmask]
    Q = remap[Q]
    ang = np.radians(B['pitch'] + (B['open'] if which == 'lower' else 0.0))
    ca, sa = np.cos(ang), np.sin(ang)
    y, z = V[:, 1].copy(), V[:, 2].copy()
    # rotate about X so the tip (at -y) drops for a positive angle
    V[:, 1] = y * ca - z * sa
    V[:, 2] = z * ca + y * sa
    V += np.array(B['hinge'])
    return V, Q, inner

def cap(c, axis, r, ang_deg, nr=10, ns=40):
    """Spherical cap (radius r about c, centred on axis, half-angle ang)."""
    axis = unit(axis)
    up = np.array([0, 0, 1.0]); e1 = unit(np.cross(axis, up)); e2 = np.cross(axis, e1)
    V = [c + axis * r]; F = []
    for i in range(1, nr + 1):
        a = np.radians(ang_deg) * i / nr
        for j in range(ns):
            p = 2 * np.pi * j / ns
            V.append(c + r * (np.cos(a) * axis + np.sin(a) * (np.cos(p) * e1 + np.sin(p) * e2)))
    for j in range(ns):
        F.append((0, 1 + j, 1 + (j + 1) % ns))
    for i in range(nr - 1):
        for j in range(ns):
            a = 1 + i * ns + j; b = 1 + i * ns + (j + 1) % ns
            F.append((a, a + ns, b + ns)); F.append((a, b + ns, b))
    return np.array(V), np.array(F)
