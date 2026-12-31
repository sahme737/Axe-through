"""The built sets (build.py) as tools/story/shots.mjs reads them:  python3 web.py <build dir> <out dir> rook maddox ...
Then BAKED=build/furniture:<out dir> node tools/story/shots.mjs ... shows them in a dump made with "all"."""
import json, os, shutil, sys
import numpy as np
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__))); import names as names_; src, dst, *names = sys.argv[1:]; os.makedirs(dst, exist_ok=True)
def person():
    """A stand-in for the player's own Roblox avatar, round like today's: unit boxes, coloured by their parts (dump_story.luau, people3)"""
    out = {}
    def add(key, f, n=40, m=28):                                                              # f(direction) -> point; a ball pulled into shape
        a, b = np.meshgrid(np.linspace(0, 2 * np.pi, n + 1), np.linspace(0, np.pi, m + 1)); d = np.stack([np.sin(b) * np.sin(a), np.cos(b), -np.sin(b) * np.cos(a)], -1); p = f(d); q = np.gradient(p, axis=1); q[:, 0] = q[:, -1] = (p[:, 1] - p[:, -2]) / 2
        N = np.cross(np.gradient(p, axis=0), q); N /= np.maximum(np.linalg.norm(N, axis=-1, keepdims=True), 1e-9); N[0], N[-1] = (0, 1, 0), (0, -1, 0); N *= np.sign((N * d).sum()); i, j = np.meshgrid(np.arange(m), np.arange(n), indexing="ij"); I = np.stack([i, i, i + 1, i, i + 1, i + 1], -1).ravel(); J = np.stack([j, j + 1, j + 1, j, j + 1, j], -1).ravel()
        P, M = p[I, J], N[I, J]; t = P.reshape(-1, 3, 3); w = np.einsum("ij,ij->i", np.cross(t[:, 1] - t[:, 0], t[:, 2] - t[:, 0]), M.reshape(-1, 3, 3).sum(1)) < 0
        P, M = P.reshape(-1, 3, 3), M.reshape(-1, 3, 3); P[w], M[w] = P[w][:, ::-1], M[w][:, ::-1]; out[key] = dict(p=P.ravel().round(5).tolist(), n=M.ravel().round(5).tolist(), u=[0] * (len(I) * 2))
    def box(d, e, s=(1, 1, 1)): e = np.array(e); r = (np.abs(d) ** e[0]).sum(-1) ** (-1 / e[0]); return d * r[..., None] * .5 * np.array(s)
    add("avatar_head_Plain", lambda d: box(d, [3.4]) * np.array((1, 1, 1)) * (1 - .10 * np.clip(-d[..., 1:2], 0, 1) ** 2 * np.array((1, 0, 1))))
    add("avatar_torso_Plain", lambda d: box(d, [4.6], (1, 1.45, 1.04)) * (1 - .12 * np.clip(-d[..., 1:2], 0, 1) * np.array((1, 0, 0))))
    add("avatar_limb_Plain", lambda d: box(d, [3.0], (.98, 1.35, .98)), 28, 20); add("avatar_hand_Plain", lambda d: box(d, [2.6], (.98, 2.2, 1.0)), 28, 20); add("avatar_eye_Plain", lambda d: d * .5, 20, 12)
    def hair(d):                                                                             # a full head of it: strands, a fringe, open at the face (in heads; its box sits .416 up)
        a = np.arctan2(d[..., 0], -d[..., 2]); w = 1 + .022 * np.sin(a * 11 + d[..., 1] * 5) + .016 * np.sin(a * 19 - d[..., 1] * 9); q = box(d, [3.2], (1.13, 1.18, 1.13)) * w[..., None]; face = np.clip((np.cos(a) - .55) / .25, 0, 1); low = -.30 + .52 * face + .045 * np.sin(a * 7 + .8) * face
        k = q[..., 1] < low; q[..., 1] = np.where(k, low, q[..., 1]); q[..., ::2] *= np.where(k, .86, 1)[..., None]; return (q - (0, .416, 0)) / (1.167, .667, 1.167)
    add("avatar_hair_Plain", hair, 90, 60); json.dump(out, open(f"{dst}/avatar.json", "w"), separators=(",", ":"))
person()
for name in names:
    fig = names_.load(name); Z = np.load(f"{src}/{name}.npz"); glow = getattr(fig, "GLOW", {}); out = {}
    for n in fig.PIECES:
        if n + ".v" not in Z: continue
        n, _, sl = n.partition(":"); q = n + (":" + sl if sl else ""); slot = glow[n][0] if n in glow else getattr(fig, "SLOT", {}).get(n, sl or "Baked")
        v, t = Z[q + ".v"].astype(float), Z[q + ".t"]; c = np.cross(v[t[:, 1]] - v[t[:, 0]], v[t[:, 2]] - v[t[:, 0]]); m = np.zeros_like(v)
        for k in range(3): np.add.at(m, t[:, k], c)
        m /= np.maximum(np.linalg.norm(m, axis=1, keepdims=True), 1e-9); lo, hi = v.min(0), v.max(0); size = np.maximum(hi - lo, 1e-6); p = (v - (lo + hi) / 2) / size; m = m * size; m /= np.maximum(np.linalg.norm(m, axis=1, keepdims=True), 1e-9)   # normals: for the unit box, stretched back when drawn
        uv = np.zeros((len(t) * 3, 2)) if n in glow else Z[q + ".uv"].reshape(-1, 2); out[f"{name}_{n}_{slot}"] = {k: np.round(a, 5).ravel().tolist() for k, a in (("p", p[t]), ("n", m[t]), ("u", uv))}
    json.dump(out, open(f"{dst}/{name}.json", "w"), separators=(",", ":"))
    for w in ("Color", "Normal", "Roughness", "Metalness"):
        if os.path.exists(f"{src}/{name}_{w}.png"): shutil.copy(f"{src}/{name}_{w}.png", dst)
    print(name, len(out))
