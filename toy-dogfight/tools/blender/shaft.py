#!/usr/bin/env python3
"""The one picture of all light in the air (shared/SoftLight.luau): python3 tools/blender/shaft.py <upload>/fixes_3/shaft.png
White; how clear it is says how bright. Strong in the middle, nothing at all four sides, and level there, so that no rim shows. Both ways alike: it does not
matter which side of a picture Roblox lays along a beam. A little noise breaks the steps between 256 levels."""
import sys
import numpy as np
from PIL import Image
N = 256
t = np.abs((np.arange(N) + .5) / N * 2 - 1); t = np.clip((t - 2 / N) / (1 - 4 / N), 0, 1); f = (1 - t ** 2) ** 2  # the outermost pixels are 0: the lens may blend them with the other side
a = np.outer(f, f); rng = np.random.default_rng(7); a = a * 255 + (rng.random((N, N)) + rng.random((N, N)) - 1) * 3 * np.minimum(a * 12, 1)
out = np.full((N, N, 4), 255, np.uint8); out[..., 3] = np.clip(np.round(a), 0, 255); out[[0, 1, -1, -2], :, 3] = 0; out[:, [0, 1, -1, -2], 3] = 0
Image.fromarray(out).save(sys.argv[1], optimize=True)
