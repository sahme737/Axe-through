"""UV-mapped meshes for the v3 pieces (glossy duck, vinyl ball).

A UVMesh is a Mesh plus one UV per vertex. Vertices are split wherever the
UV is discontinuous (chart seams, pole fans); the OBJ writer welds positions
again so every piece stays closed by position index (check.py), while vt and
vn keep their own indices.
"""
from __future__ import annotations

import numpy as np

from smooth import Mesh, vertex_normals


class UVMesh(Mesh):
    def __init__(self, v, f, n=None, uv=None):
        super().__init__(np.asarray(v, float), np.asarray(f, int), None if n is None else np.asarray(n, float))
        self.uv = np.zeros((len(self.v), 2)) if uv is None else np.asarray(uv, float)

    def with_normals(self):
        if self.n is None or len(self.n) != len(self.v):
            self.n = vertex_normals(self.v, self.f)
        return self

    def transform(self, m):
        base = Mesh.transform(self, m)
        return UVMesh(base.v, base.f, base.n, self.uv.copy())

    def flip(self):
        return UVMesh(self.v.copy(), self.f[:, ::-1].copy(), None if self.n is None else -self.n, self.uv.copy())


def uv_merge(*ms: UVMesh) -> UVMesh:
    v, f, n, uv, off = [], [], [], [], 0
    for m in ms:
        m.with_normals()
        v.append(m.v)
        f.append(m.f + off)
        n.append(m.n)
        uv.append(m.uv)
        off += len(m.v)
    return UVMesh(np.vstack(v), np.vstack(f), np.vstack(n), np.vstack(uv))


def to_uv(m: Mesh, uv) -> UVMesh:
    m.with_normals()
    return UVMesh(m.v, m.f, m.n, uv)


def planar_uv(m: Mesh, axes=(0, 1), rect=(0.0, 0.0, 1.0, 1.0)) -> UVMesh:
    """Continuous planar projection onto two world axes, fitted into rect
    (u0, v0, u1, v1) with the aspect kept. For untextured pieces: their UVs
    only need to exist and be sane."""
    m.with_normals()
    p = m.v[:, list(axes)]
    lo, hi = p.min(axis=0), p.max(axis=0)
    s = (hi - lo).max()
    q = (p - lo) / max(s, 1e-9)
    u0, v0, u1, v1 = rect
    uv = np.stack([u0 + q[:, 0] * (u1 - u0), v0 + q[:, 1] * (v1 - v0)], axis=1)
    return UVMesh(m.v, m.f, m.n, uv)


def fix_corner_normals_uv(m: UVMesh, min_dot=0.15) -> UVMesh:
    """Like smooth.fix_corner_normals, carrying the UVs along."""
    m.with_normals()
    v, f, n, uv = m.v.copy(), m.f.copy(), m.n.copy(), m.uv.copy()
    fn = np.cross(v[f[:, 1]] - v[f[:, 0]], v[f[:, 2]] - v[f[:, 0]])
    fn /= np.maximum(np.linalg.norm(fn, axis=1, keepdims=True), 1e-12)
    ev, en, eu = [], [], []
    for k in range(3):
        d = np.einsum("ij,ij->i", fn, n[f[:, k]])
        for i in np.where(d < min_dot)[0]:
            old = n[f[i, k]]
            new = fn[i] if d[i] < -0.2 else fn[i] + old
            ev.append(v[f[i, k]])
            en.append(new / np.linalg.norm(new))
            eu.append(uv[f[i, k]])
            f[i, k] = len(v) + len(ev) - 1
    if ev:
        v, n, uv = np.vstack([v, ev]), np.vstack([n, en]), np.vstack([uv, eu])
    return UVMesh(v, f, n, uv)


def obj_lines_uv(m: UVMesh, name: str, voff=0, toff=0, noff=0):
    """(lines, n_v, n_vt, n_vn): v welded by position, vt and vn welded separately."""
    m = fix_corner_normals_uv(m)
    _, pidx, pinv = np.unique(np.round(m.v, 5), axis=0, return_index=True, return_inverse=True)
    _, tidx, tinv = np.unique(np.round(m.uv, 6), axis=0, return_index=True, return_inverse=True)
    _, nidx, ninv = np.unique(np.round(m.n, 4), axis=0, return_index=True, return_inverse=True)
    pinv, tinv, ninv = pinv.reshape(-1), tinv.reshape(-1), ninv.reshape(-1)
    lines = [f"o {name}", f"g {name}"]
    lines += [f"v {p[0]:.5f} {p[1]:.5f} {p[2]:.5f}" for p in m.v[pidx]]
    lines += [f"vt {t[0]:.6f} {t[1]:.6f}" for t in m.uv[tidx]]
    for q in m.n[nidx]:
        q = q / np.linalg.norm(q)
        lines.append(f"vn {q[0]:.4f} {q[1]:.4f} {q[2]:.4f}")
    lines.append("s 1")
    for a, b, c in m.f:
        lines.append("f " + " ".join(f"{pinv[x] + 1 + voff}/{tinv[x] + 1 + toff}/{ninv[x] + 1 + noff}" for x in (a, b, c)))
    return lines, len(pidx), len(tidx), len(nidx)


def tangents(m: UVMesh):
    """Per-vertex tangent frame (T, B) from UV gradients (MikkTSpace-like:
    per-face dP/du, dP/dv accumulated per vertex, Gram-Schmidt against the
    normal; B keeps its own handedness)."""
    m.with_normals()
    v, f, uv, n = m.v, m.f, m.uv, m.n
    p0, p1, p2 = v[f[:, 0]], v[f[:, 1]], v[f[:, 2]]
    t0, t1, t2 = uv[f[:, 0]], uv[f[:, 1]], uv[f[:, 2]]
    e1, e2 = p1 - p0, p2 - p0
    d1, d2 = t1 - t0, t2 - t0
    det = d1[:, 0] * d2[:, 1] - d2[:, 0] * d1[:, 1]
    r = np.where(np.abs(det) > 1e-14, 1.0 / np.where(det == 0, 1, det), 0.0)
    T = (e1 * d2[:, 1:2] - e2 * d1[:, 1:2]) * r[:, None]
    B = (e2 * d1[:, 0:1] - e1 * d2[:, 0:1]) * r[:, None]
    # weight by UV-space area sign-free magnitude so tiny faces matter less
    Ta, Ba = np.zeros_like(v), np.zeros_like(v)
    for k in range(3):
        np.add.at(Ta, f[:, k], T)
        np.add.at(Ba, f[:, k], B)
    Ta -= np.einsum("ij,ij->i", Ta, n)[:, None] * n
    Ta /= np.maximum(np.linalg.norm(Ta, axis=1, keepdims=True), 1e-12)
    sign = np.sign(np.einsum("ij,ij->i", np.cross(n, Ta), Ba))
    sign[sign == 0] = 1
    Bo = np.cross(n, Ta) * sign[:, None]
    return Ta, Bo
