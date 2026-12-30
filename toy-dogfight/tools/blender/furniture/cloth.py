"""Curtains: colour and light come from the room, so they have no pictures. drape: five folds, hanging from y = 10, foot at y = 0, 16 wide."""
from geo import *
PLAIN, REACH, SIZE = True, 5, 0
def drape():
    def fn(u, v):
        y = 10 * u ** 1.0; loose = 1 - u ** 3 * .45; a = v * 5 * 2 * math.pi; x = (v - .5) * 16 + .42 * np.sin(a * 2 + 1) * loose; z = (1.0 * np.sin(a) + .28 * np.sin(a * 2.3 + 2 + u * 1.3) + .2 * np.sin(a * .5 + u * 2)) * loose
        return np.stack([x, y, z], 1)
    p = sheet(fn, 4, 50, None, .0, (10, 16)); p.solid = False; return [p, back(p)]
def back(p):
    import copy; q = copy.copy(p); q.v = p.v.copy(); q.f = p.f[:, ::-1]; return q
THINGS = dict(drape=drape)
