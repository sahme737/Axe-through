# Duckball end card: blue radial gradient, logo pops in with a bounce, splash droplets, CTA pill.
import sys, math, random, subprocess
from PIL import Image, ImageDraw, ImageFont, ImageFilter
import numpy as np
W,H,FPS = 1920,1080,60
DUR = float(sys.argv[2]) if len(sys.argv)>2 else 3.5
out = sys.argv[1]
logo = Image.open('/mnt/project-files/DuckDuckGoal/logo/duckball_logo_original.png').convert('RGBA')
font = ImageFont.truetype('../fonts/LilitaOne-Regular.ttf', 64)
# background
yy,xx = np.mgrid[0:H,0:W]
d = np.sqrt(((xx-W/2)/(W*0.62))**2 + ((yy-H*0.45)/(H*0.75))**2)
d = np.clip(d,0,1)[...,None]
inner = np.array([62,150,235]); outer = np.array([10,34,98])
bg = Image.fromarray((inner*(1-d)+outer*d).astype(np.uint8),'RGB')
random.seed(7)
drops = [(random.choice([-1,1])*random.uniform(0.42,0.6), random.uniform(0.3,1.0), random.uniform(3,9), random.uniform(0.6,1.3)) for _ in range(40)]
def ease_back(t):
    c1=1.70158; c3=c1+1
    return 1 + c3*(t-1)**3 + c1*(t-1)**2
ffm = subprocess.Popen(['ffmpeg','-y','-loglevel','error','-f','rawvideo','-pix_fmt','rgb24','-s',f'{W}x{H}','-r',str(FPS),'-i','-','-c:v','libx264','-crf','14','-preset','medium','-pix_fmt','yuv420p',out], stdin=subprocess.PIPE)
lw = 1180
for i in range(int(DUR*FPS)):
    t = i/FPS
    f = bg.copy()
    k = min(t/0.55,1.0)
    s = ease_back(k) if k<1 else 1.0
    s = s*(1+0.012*math.sin(t*2.2))
    w = max(4,int(lw*s)); h = max(2,int(logo.height*w/logo.width))
    lg = logo.resize((w,h), Image.LANCZOS)
    if k<1:
        a = lg.getchannel('A').point(lambda v: int(v*min(1,k*2.5)))
        lg.putalpha(a)
    cx, cy = W//2, int(H*0.43)
    # soft shadow
    sh = Image.new('RGBA', lg.size, (0,0,0,0)); sh.putalpha(lg.getchannel('A').point(lambda v: v*90//255))
    sh = sh.filter(ImageFilter.GaussianBlur(18))
    f.paste((0,0,30), (cx-w//2+10, cy-h//2+22), sh)
    f.paste(lg, (cx-w//2, cy-h//2), lg)
    # droplets burst from behind the logo
    dr = ImageDraw.Draw(f, 'RGBA')
    if t>0.15:
        tt = t-0.15
        for (dx,sp,sz,life) in drops:
            if tt>life: continue
            x = cx + dx*lw + (1 if dx>0 else -1)*260*(tt/life)**0.7
            y = cy + 60 - sp*520*tt + 700*tt*tt
            al = int(230*(1-tt/life))
            dr.ellipse([x-sz,y-sz*1.25,x+sz,y+sz*1.25], fill=(225,245,255,al))
    # CTA pill
    if t>1.0:
        a = min(1,(t-1.0)/0.35); rise = int(30*(1-a))
        txt = 'PLAY NOW ON ROBLOX'
        tw = dr.textlength(txt, font=font)
        pw, ph = tw+110, 104
        px, py = W/2-pw/2, H*0.80-ph/2+rise
        layer = Image.new('RGBA',(W,H),(0,0,0,0)); ld = ImageDraw.Draw(layer)
        ld.rounded_rectangle([px,py+8,px+pw,py+ph+8], radius=52, fill=(8,20,70,int(150*a)))
        ld.rounded_rectangle([px,py,px+pw,py+ph], radius=52, fill=(255,200,40,int(255*a)), outline=(255,255,255,int(255*a)), width=6)
        ld.text((W/2, py+ph/2+2), txt, font=font, fill=(40,30,10,int(255*a)), anchor='mm')
        f.paste(layer,(0,0),layer)
    # fade from white at the start (cut from the action), fade out at the end
    arr = np.asarray(f).astype(np.float32)
    if t<0.12: arr = arr + (255-arr)*(1-t/0.12)
    if t>DUR-0.4: arr = arr*max(0,(DUR-t)/0.4)
    ffm.stdin.write(arr.astype(np.uint8).tobytes())
ffm.stdin.close(); ffm.wait()
