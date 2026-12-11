"""Shared numbers for the goal whirlpool previews (studs, same as Config.Goal)."""
import math

R_MOUTH = 17.0  # Config.Goal.MouthRadius
R_THROAT = 7.5  # Config.Goal.ThroatRadius
DEPTH = 16.0  # Config.Goal.Depth
TILT = 30.0  # Config.Goal.Tilt
MOUTH_HEIGHT = 19.0  # Config.Goal.MouthHeight
FLARE = 1.3  # inner profile exponent: 1 = the straight cone, >1 = a trumpet flare
R_UV = 17.5  # planar UV: texture spans [-R_UV, R_UV] looking down the funnel axis
R_DISC = 7.4  # throat vortex disc radius (its own planar UV)

FPS = 20
LOOP_SECONDS = 3.0
FRAMES = int(FPS * LOOP_SECONDS)

PALETTES = {
    "orange": {
        "lip": (0.92, 0.14, 0.012),
        "shell": (0.85, 0.16, 0.025),
        "inner_light": (0.95, 0.24, 0.05),
        "inner_deep": (0.62, 0.05, 0.02),
        "inner_dark": (0.10, 0.012, 0.01),
        "water_light": (1.00, 0.84, 0.64),
        "water_mid": (1.00, 0.52, 0.20),
        "water_deep": (0.90, 0.20, 0.03),
        "foam": (1.00, 0.975, 0.94),
        "glow": (1.00, 0.80, 0.55),
    },
    "blue": {
        "lip": (0.012, 0.15, 0.92),
        "shell": (0.025, 0.17, 0.85),
        "inner_light": (0.05, 0.26, 0.95),
        "inner_deep": (0.02, 0.08, 0.62),
        "inner_dark": (0.008, 0.02, 0.10),
        "water_light": (0.76, 0.92, 1.00),
        "water_mid": (0.22, 0.60, 1.00),
        "water_deep": (0.03, 0.22, 0.90),
        "foam": (0.95, 0.985, 1.00),
        "glow": (0.60, 0.88, 1.00),
    },
}


def radius_at(q: float) -> float:
    """Inner skin radius at axial fraction q (0 = mouth plane, 1 = throat)."""
    q = min(max(q, 0.0), 1.0)
    return R_THROAT + (R_MOUTH - R_THROAT) * (1.0 - q) ** FLARE


def slope_at(q: float) -> float:
    """dr/dz magnitude at q (for normals)."""
    q = min(max(q, 0.0), 0.999)
    return (R_MOUTH - R_THROAT) * FLARE * (1.0 - q) ** (FLARE - 1.0) / DEPTH


def inward_normal(q: float):
    """(dr, dz) unit vector pointing from the inner skin toward the funnel axis / mouth."""
    s = slope_at(q)
    n = math.hypot(1.0, s)
    return (-1.0 / n, s / n)
