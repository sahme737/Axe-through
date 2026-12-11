"""Contact sheets of the environment assets, for review (not uploaded).

  skybox_faces.jpg     the six sky faces in a cross (Up over Ft, Dn under it; Lf Ft Rt Bk in a row)
  crowd_strips.jpg     the new crowd strips over a stand-coloured background, with the old strip

Run:  python3 tools/blender/env/previews.py <preview_dir> [assets_dir]
"""
import os
import sys
from PIL import Image, ImageDraw

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = sys.argv[1]
ASSETS = sys.argv[2] if len(sys.argv) > 2 else os.path.join(HERE, '..', '..', '..', 'assets')
TEX = os.path.join(ASSETS, 'textures')
os.makedirs(OUT, exist_ok=True)

# skybox cross. With the convention in skybox.py: Up's bottom edge meets Ft, Dn's top edge meets Ft.
C = 384
sheet = Image.new('RGB', (C * 4, C * 3), (24, 24, 28))
place = {'lf': (0, 1), 'ft': (1, 1), 'rt': (2, 1), 'bk': (3, 1), 'up': (1, 0), 'dn': (1, 2)}
draw = ImageDraw.Draw(sheet)
for name, (cx, cy) in place.items():
    im = Image.open(os.path.join(TEX, 'sky', f'sky_{name}.png')).convert('RGB').resize((C, C), Image.LANCZOS)
    sheet.paste(im, (cx * C, cy * C))
    draw.text((cx * C + 8, cy * C + 6), 'Skybox' + name.capitalize(), fill=(255, 255, 255))
sheet.save(os.path.join(OUT, 'skybox_faces.jpg'), quality=90)

# crowd strips, each tiled twice across, on the Trailer look's seat colour
names = ['crowd_row_a.png', 'crowd_ducks_a.png', 'crowd_ducks_b.png', 'crowd_ducks_far.png', 'crowd_ducks_red.png', 'crowd_ducks_blue.png']
names = [n for n in names if os.path.exists(os.path.join(TEX, n))]
row_h = 128 + 30
sheet = Image.new('RGB', (2048, row_h * len(names)), (194, 174, 138))
draw = ImageDraw.Draw(sheet)
for i, n in enumerate(names):
    im = Image.open(os.path.join(TEX, n)).convert('RGBA')
    for k in range(2):
        sheet.paste(im, (k * 1024, i * row_h + 26), im)
    draw.text((8, i * row_h + 6), n + ('  (today)' if n == 'crowd_row_a.png' else ''), fill=(40, 30, 20))
sheet.save(os.path.join(OUT, 'crowd_strips.jpg'), quality=90)
print('wrote previews to', OUT)
