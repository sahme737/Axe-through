"""Compose duck_A_game_export.png from the verify_game.py renders (exported OBJs + baked maps)."""
import os, sys
from PIL import Image, ImageDraw, ImageFont
SRC = sys.argv[1] if len(sys.argv) > 1 else '/tmp/duck/ver'
OUT = sys.argv[2] if len(sys.argv) > 2 else '/mnt/project-files/DuckDuckGoal/previews/pro/duck/duck_A_game_export.png'
TEX = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..', '..', 'assets', 'textures', 'pbr')
F = '/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf'; FR = '/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf'
f_title, f_h, f_s, f_t = (ImageFont.truetype(F, 50), ImageFont.truetype(F, 40), ImageFont.truetype(FR, 24), ImageFont.truetype(F, 22))
W, PAD, RH, LBL = 2400, 16, 562, 92
BG, INK, SUB = (244, 247, 249), (26, 40, 56), (92, 108, 124)
S = Image.new('RGB', (W, 110 + 4 * (RH + LBL) + PAD), BG); D = ImageDraw.Draw(S)
D.text((PAD + 8, 26), 'Duck A  -  game export check (exported OBJ pieces + baked maps, sun + ambient)', font=f_title, fill=INK)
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
col = Image.open(os.path.join(TEX, 'Duck3Body_Color.png')).convert('RGBA'); base = Image.new('RGBA', col.size, (255, 200, 16, 255)); base.alpha_composite(col)
nrm = Image.open(os.path.join(TEX, 'Duck3Body_Normal.png')).convert('RGB')
row('Body yellow (255, 200, 16)', '19,506 triangles; part colour under the overlay map, as the game composes it',
    [(load('hero.png'), 1000, '3/4 front'), (load('face.png'), 800, 'face'), (load('blink.png'), w3, 'blink (all eye pieces close onto one line)')])
row('Hats and side', 'Hat3Mohawk, Hat3GogglesStrap, Hat3GogglesLenses (glass shown at 28% opacity)',
    [(load('hats.png'), 1000, 'mohawk + goggles'), (load('side.png'), 800, 'side'), (base.convert('RGB'), w3, 'Duck3Body_Color over yellow')])
row('Team colours and maps', 'Same maps on blue (64, 150, 255) and red (255, 86, 78)',
    [(load('blue.png'), w4, 'blue team'), (load('red.png'), w4, 'red team'), (load('back.png'), w4, 'back'), (nrm, w4, 'Duck3Body_Normal')])
w5 = (W - 1200 - 5 * PAD) // 3
look = Image.new('RGB', (1200, 562))
for i, k in enumerate('LRUD'): look.paste(fit(load('look%s.png' % k), 600, 281), ((i % 2) * 600, (i // 2) * 281))
row('Tester fixes', 'pupil pieces shifted the full LookMax 0.07 left / right / up / down (the game uses 65% of that); blink; wing flap; brows',
    [(look, 1200, 'look 0.07 left, right / up, down: no clipping'), (load('eyeblink.png').crop((0, 0, w5, 562)), w5, 'blink close-up'), (load('flap.png'), w5, 'full flap (0.2 / 0.12)'), (load('brows.png'), w5, 'brows at BrowZ')])
S.save(OUT); print('sheet', S.size)
