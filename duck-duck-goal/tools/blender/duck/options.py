"""Per-option parameters (A trailer match, B clean classic, C hero)."""
import copy
import duckgeo as G
import paint

BEAK = (255, 134, 30); MOUTH = (176, 46, 30); NOSTRIL = (204, 84, 16)
PAINT_Y, PAINT_Z, PAINT_X = paint.PAINT_Y, paint.PAINT_Z, paint.PAINT_X
NAMES = {'A': 'Trailer match', 'B': 'Clean classic', 'C': 'Hero'}

TIPS = [((0.96, 0.95, 0.20), (0.70, 1.72, 0.46), 0.24),      # mid feather: leaves the body just past the relief
        ((0.90, 0.85, 0.44), (0.60, 1.50, 1.00), 0.26)]      # top feather: free tip, rises above the back line

def params(opt):
    P = copy.deepcopy(G.BASE)
    if opt == 'A':
        P.update(lid=0.17, lid_tilt=0.0, iris_ang=33, pupil_ang=21, gaze_out=0.5, wing_tips3d=TIPS, wmax=1.45)   # wmax 1.45: fits the v3 width (3.0)
    elif opt == 'B':
        P.update(lid=0.11, lid_tilt=0.0, wing_h=0.12, iris_ang=34, pupil_ang=23, gaze_out=0.5,
                 wing_pow=0.40, wing_taper=0.55, feathers=[(0.38, 0.06, 1.10, 0.54, 20, 1.0)])
    elif opt == 'C':
        P.update(lid=0.12, lid_tilt=0.0, eye_r=0.33, iris_ang=34, pupil_ang=22, wing_h=0.15, gaze_out=0.45,
                 shine_ang=9.5, head_r=(1.05, 1.03, 0.98), wing_tips3d=TIPS)
    return P

def bill(opt):
    B = copy.deepcopy(G.BILL)
    if opt == 'B': B.update(open=2.5, smile=0.34, lower_w=0.97, lower_len=0.94)
    if opt == 'C': B.update(open=20.0, smile=0.30, W=0.65)
    return B

def paint_images(opt):
    return paint.ensure(opt)

def paint_colours(rgb):
    if tuple(rgb) == (255, 200, 16):          # yellow: trailer palette (pale yellow + orange)
        return (255, 236, 150), (250, 134, 20)
    return paint.paint_colours(rgb)
