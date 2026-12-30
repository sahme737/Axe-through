"""Cuts a surface into few flat groups for its picture (much less waste and fewer seams than Blenders smart project)."""
import heapq, numpy as np
def islands(V, T, P, least=.70):
    """groups triangles that look the same way, so that each group lies flat without tearing the picture into crumbs"""
    n = len(T); a = np.cross(V[T[:, 1]] - V[T[:, 0]], V[T[:, 2]] - V[T[:, 0]]); S = [x for x in a]; A = [float(np.linalg.norm(x)) for x in a]; par = list(range(n)); E = {}
    for i, t in enumerate(T):
        for j in range(3): k = (min(t[j], t[j - 1]), max(t[j], t[j - 1])); E.setdefault(k, []).append(i)
    N = [dict() for _ in range(n)]
    for (p, q), f in E.items():
        if len(f) == 2 and P[f[0]] == P[f[1]]: l = float(np.linalg.norm(V[p] - V[q])); i, j = f; N[i][j] = N[i].get(j, 0) + l; N[j][i] = N[j].get(i, 0) + l
    def cost(i, j):
        r = float(np.linalg.norm(S[i] + S[j])) / (A[i] + A[j] + 1e-12); rim = N[i][j] / (min(A[i], A[j]) ** .5 + 1e-9)
        return r, -(r + .10 * min(rim, 2) - .06 * min(A[i], A[j]) ** .5)
    heap = []; ver = [0] * n
    for i in range(n):
        for j in N[i]:
            if i < j: r, c = cost(i, j); heapq.heappush(heap, (c, i, j, 0, 0))
    while heap:
        c, i, j, vi, vj = heapq.heappop(heap)
        if ver[i] != vi or ver[j] != vj or par[i] != i or par[j] != j: continue
        r, _ = cost(i, j); small = min(A[i], A[j])
        if r < (least if small > 2e-3 else least - .25): continue
        par[j] = i; S[i] = S[i] + S[j]; A[i] += A[j]; ver[i] += 1
        for k, l in N[j].items():
            if k == i: continue
            N[i][k] = N[i].get(k, 0) + l; N[k].pop(j, None); N[k][i] = N[i][k]
        N[i].pop(j, None); N[j] = {}
        for k in N[i]: r, c = cost(i, k); heapq.heappush(heap, (c, i, k, ver[i], ver[k]))
    def f(x):
        while par[x] != x: x = par[x]
        return x
    return np.array([f(i) for i in range(n)]), E

def folded(uv, G):
    """groups whose picture lies over itself, or that could not be laid flat"""
    bad = []; order = np.argsort(G, kind="stable"); cuts = np.nonzero(np.diff(G[order]))[0] + 1
    for s in np.split(order, cuts):
        u = uv[s]; d = u[:, 1:] - u[:, :1]; c = d[:, 0, 0] * d[:, 1, 1] - d[:, 0, 1] * d[:, 1, 0]; total = np.abs(c).sum() / 2
        if total < 1e-12 or np.abs(c[np.sign(c) != np.sign(c.sum())]).sum() / 2 > .004 * total: bad.append(int(G[s[0]])); continue
        lo = u.min((0, 1)); k = 90 / (np.ptp(u.reshape(-1, 2), axis=0).max() + 1e-12); q = (u - lo) * k; seen = np.zeros((94, 94), np.int16)
        for t in q:
            a, b = np.floor(t.min(0)).astype(int), np.ceil(t.max(0)).astype(int) + 1; x, y = np.meshgrid(np.arange(a[0], b[0]), np.arange(a[1], b[1])); D = (t[1, 1] - t[2, 1]) * (t[0, 0] - t[2, 0]) + (t[2, 0] - t[1, 0]) * (t[0, 1] - t[2, 1])
            if abs(D) < 1e-9: continue
            p = ((t[1, 1] - t[2, 1]) * (x - t[2, 0]) + (t[2, 0] - t[1, 0]) * (y - t[2, 1])) / D; r = ((t[2, 1] - t[0, 1]) * (x - t[2, 0]) + (t[0, 0] - t[2, 0]) * (y - t[2, 1])) / D
            w = (p > .001) & (r > .001) & (1 - p - r > .001); seen[y[w], x[w]] += 1
        if (seen > 1).sum() > max(3, .004 * (seen > 0).sum()): bad.append(int(G[s[0]]))
    return bad

def stretched(uv, V, T, G):
    """groups with a part that gets far less picture than the rest: it would look blurred"""
    q = V[T]; a = np.linalg.norm(np.cross(q[:, 1] - q[:, 0], q[:, 2] - q[:, 0]), axis=1) + 1e-12; d = uv[:, 1:] - uv[:, :1]; b = np.abs(d[:, 0, 0] * d[:, 1, 1] - d[:, 0, 1] * d[:, 1, 0]); r = np.sqrt(b / a); bad = []; order = np.argsort(G, kind="stable")
    for s in np.split(order, np.nonzero(np.diff(G[order]))[0] + 1):
        if len(s) > 1 and a[s][r[s] < .5 * np.sqrt(b[s].sum() / a[s].sum())].sum() > .06 * a[s].sum(): bad.append(int(G[s[0]]))
    return bad
