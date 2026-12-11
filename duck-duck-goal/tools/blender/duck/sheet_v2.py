"""Compose the option-A v2 sheet (duck_A_v2.png) from the v2 renders."""
import os, sys
from PIL import Image, ImageDraw, ImageFont
SRC = sys.argv[1] if len(sys.argv) > 1 else '/tmp/duck/final_v2'
OUT = sys.argv[2] if len(sys.argv) > 2 else '/mnt/project-files/DuckDuckGoal/previews/pro/duck/'
REF = '/mnt/project-files/uploads/hearth/a32e011d-2a9f-439b-b929-75a57d2824c4'
F = '/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf'; FR = '/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf'
f_title, f_h, f_s, f_t = (ImageFont.truetype(F, 54), ImageFont.truetype(F, 40), ImageFont.truetype(FR, 24), ImageFont.truetype(F, 22))
W, PAD, RH, LBL = 2400, 16, 562, 92
BG, INK, SUB = (244, 247, 249), (26, 40, 56), (92, 108, 124)
H = 110 + 4 * (RH + LBL) + PAD
S = Image.new('RGB', (W, H), BG); D = ImageDraw.Draw(S)
D.text((PAD + 8, 26), 'Duck A "Trailer match"  -  revision 2 (Blender preview, not in game yet)', font=f_title, fill=INK)
def load(n): return Image.open(os.path.join(SRC, n)).convert('RGB')
def fit(im, w, h):
    r = max(w / im.width, h / im.height); im = im.resize((round(im.width * r), round(im.height * r)), Image.LANCZOS)
    x, y = (im.width - w) // 2, (im.height - h) // 2; return im.crop((x, y, x + w, y + h))
def tag(x, y, t):
    w = D.textlength(t, font=f_t); D.rounded_rectangle((x + 10, y + 10, x + 26 + w, y + 44), 8, fill=(255, 255, 255)); D.text((x + 18, y + 13), t, font=f_t, fill=INK)
y = 110
def row(title, sub, tiles):
    global y
    D.text((PAD + 8, y + 8), title, font=f_h, fill=INK); D.text((PAD + 8 + D.textlength(title, font=f_h) + 28, y + 24), sub, font=f_s, fill=SUB)
    y += LBL - 26; x = PAD
    for im, w, t in tiles:
        S.paste(fit(im, w, RH), (x, y)); tag(x, y, t); x += w + PAD
    y += RH + 26
w3 = W - 1000 - 800 - 4 * PAD; w4 = (W - 5 * PAD) // 4
ref = Image.open(REF).convert('RGB')
row('Model', 'Short chunky scoop bill with a grin, smaller eyes with a soft lid, free wing tip, trailer-style airbrush paint',
    [(load('A_hero.png'), 1000, '3/4 front'), (load('A_side.png'), 800, 'side'), (load('A_front.png'), w3, 'front')])
row('Team and player colours', 'Same mesh and same paint overlay; only the body colour changes',
    [(load(f'A_{c}.png'), w4, c + (' team' if c in ('blue', 'red') else '')) for c in ('blue', 'red', 'green', 'pink')])
row('With mohawk + goggles, next to the trailer', 'Purple inflatable mohawk and pink swim goggles',
    [(load('A_acc.png'), 1000, 'A v2 + hats'), (ref.crop((200, 240, 1100, 1080)), 800, 'trailer reference (Unreal)'), (ref.crop((560, 420, 860, 720)), w3, 'trailer face')])
row('In the pool', 'Floating in teal water as seen in game; face close-up; revision 1 for comparison',
    [(load('A_water.png'), 1000, 'A v2 in pool water'), (load('A_face.png'), 800, 'face close-up'),
     (Image.open(os.path.join(OUT, 'duck_A_hero.png')).convert('RGB'), w3, 'revision 1 (before)')])
S.save(os.path.join(OUT, 'duck_A_v2.png'))
for n, o in (('A_hero', 'duck_A_hero_v2'), ('A_side', 'duck_A_side_v2'), ('A_front', 'duck_A_front_v2'), ('A_face', 'duck_A_face_v2'),
             ('A_acc', 'duck_A_hats_v2'), ('A_water', 'duck_A_water_v2')):
    load(n + '.png').save(os.path.join(OUT, o + '.png'))
print('sheet', S.size)
