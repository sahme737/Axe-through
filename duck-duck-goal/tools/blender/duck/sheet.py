"""Compose the labelled options sheet from the final renders."""
import os, sys
from PIL import Image, ImageDraw, ImageFont
SRC = sys.argv[1] if len(sys.argv) > 1 else '/tmp/duck/final'
OUT = sys.argv[2] if len(sys.argv) > 2 else '/mnt/project-files/DuckDuckGoal/previews/pro/duck/'
REF = '/mnt/project-files/uploads/hearth/a32e011d-2a9f-439b-b929-75a57d2824c4'
F = '/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf'; FR = '/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf'
f_title, f_h, f_s, f_t = (ImageFont.truetype(F, 54), ImageFont.truetype(F, 40), ImageFont.truetype(FR, 24), ImageFont.truetype(F, 22))
NAMES = {'A': ('A  Trailer match', 'Slightly open happy bill, painted feather swatches, feathered wing relief'),
         'B': ('B  Clean classic', 'Closed smiling bill, smooth teardrop wing, airbrush only'),
         'C': ('C  Hero', 'Bigger head and eyes, wide grin, bolder two-tone paint')}
W, PAD, RH, LBL = 2400, 16, 562, 92
BG, INK, SUB = (244, 247, 249), (26, 40, 56), (92, 108, 124)
rows = 5
H = 110 + rows * (RH + LBL) + PAD
S = Image.new('RGB', (W, H), BG); D = ImageDraw.Draw(S)
D.text((PAD + 8, 26), 'Duckball  -  duck options (Blender preview, not in game yet)', font=f_title, fill=INK)
def load(n): return Image.open(os.path.join(SRC, n)).convert('RGB')
def fit(im, w, h):
    r = max(w / im.width, h / im.height); im = im.resize((round(im.width * r), round(im.height * r)), Image.LANCZOS)
    x, y = (im.width - w) // 2, (im.height - h) // 2; return im.crop((x, y, x + w, y + h))
def tag(x, y, t):
    w = D.textlength(t, font=f_t); D.rounded_rectangle((x + 10, y + 10, x + 26 + w, y + 44), 8, fill=(255, 255, 255)); D.text((x + 18, y + 13), t, font=f_t, fill=INK)
y = 110
for o in 'ABC':
    D.text((PAD + 8, y + 8), NAMES[o][0], font=f_h, fill=INK); D.text((PAD + 8 + D.textlength(NAMES[o][0], font=f_h) + 28, y + 24), NAMES[o][1], font=f_s, fill=SUB)
    y += LBL - 26
    x = PAD
    S.paste(fit(load(f'{o}_hero.png'), 1000, RH), (x, y)); tag(x, y, '3/4 front'); x += 1000 + PAD
    S.paste(fit(load(f'{o}_side.png'), 800, RH), (x, y)); tag(x, y, 'side'); x += 800 + PAD
    sw, sh = (W - x - PAD - PAD) // 2, (RH - PAD) // 2
    for i, c in enumerate(('blue', 'red', 'green', 'pink')):
        px, py = x + (i % 2) * (sw + PAD), y + (i // 2) * (sh + PAD)
        S.paste(fit(load(f'{o}_{c}.png'), sw, sh), (px, py)); tag(px, py, c + (' team' if c in ('blue', 'red') else ''))
    y += RH + 26
def row(title, sub, tiles):
    global y
    D.text((PAD + 8, y + 8), title, font=f_h, fill=INK); D.text((PAD + 8 + D.textlength(title, font=f_h) + 28, y + 24), sub, font=f_s, fill=SUB)
    y += LBL - 26; x = PAD
    for im, w, t in tiles:
        S.paste(fit(im, w, RH), (x, y)); tag(x, y, t); x += w + PAD
    y += RH + 26
w3 = W - 1000 - 800 - 4 * PAD
row('A with hats', 'Purple inflatable mohawk + pink swim goggles, as in the trailer frame on the right',
    [(load('A_acc.png'), 1000, 'A + mohawk + goggles'), (Image.open(REF).convert('RGB').crop((200, 240, 1100, 1080)), 800, 'trailer reference (Unreal)'),
     (Image.open(REF).convert('RGB').crop((560, 420, 860, 720)), w3, 'trailer face')])
row('Checks', 'Face close-up; the same model decimated to the Roblox budget (body + wings 12k tris, about 19k for the whole duck)',
    [(load('A_face.png'), 1000, 'A face close-up'), (load('A_budget.png'), 800, 'A at game triangle budget'), (load('B_blue.png'), w3, 'B blue, closer')])
os.makedirs(OUT, exist_ok=True)
S.save(os.path.join(OUT, 'duck_options.png'))
for o in 'ABC': load(f'{o}_hero.png').save(os.path.join(OUT, f'duck_{o}_hero.png')); load(f'{o}_side.png').save(os.path.join(OUT, f'duck_{o}_side.png'))
load('A_acc.png').save(os.path.join(OUT, 'duck_A_hats.png'))
print('sheet', S.size)
