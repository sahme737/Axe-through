"""Pacing simulation for Axe Through (docs/PLAN_FUN.md).

Plays the numbers in src/shared/Config.luau as an efficient player would: always in the
best zone it can chop, banking as soon as the cheapest next axe, trail or aura is
affordable, beating each boss when its gate allows. Prints when each new thing arrives.
A real player is slower, so every gap printed here is the best case.

Keep the tables below in step with Config.luau when prices, HP or milestones change.
It leaves out gifts, quests, field clears, crits beyond their average, and rebirths
(it only reports when the first rebirth opens).

    python3 tools/pacing/sim.py            # new axe milestones
    python3 tools/pacing/sim.py --old      # the trailer's milestones, for comparison
"""
import sys
AX=[(10,0),(25,120),(60,400),(150,500),(380,1600),(950,5000),(2400,16000),(6000,52000),(15000,165000),(37000,530000),(93000,1.7e6),(230000,5.4e6)]
TR=[(1.25,75),(1.5,600),(2,3000),(2.75,15000),(3.75,45000),(5,110000),(7,240000)]
AU=[(1.25,120),(1.6,1200),(2.1,7000),(2.8,35000),(3.8,160000),(5.5,900000)]
MIL=[1,5,12,22,35,55,80,110,150,200,260,330] if '--old' in sys.argv else [1,3,6,10,14,18,22,26,30,34,38,43,48,54,61,69]
GATE={3:(2,8),4:(3,15),5:(4,22),6:(5,30),7:(6,40),8:(7,50),9:(8,62),10:(9,75),11:(10,90),12:(11,110)}
hp=lambda z:20*4**(z-1); xpz=lambda z:8*3.6**(z-1); wz=lambda z:2**(z-1)
xpn=lambda L:50*1.6**(L-1)
axes=lambda L:sum(1 for m in MIL if L>=m)
st=dict(L=1,xp=0,wins=0,axe=0,tr=-1,au=-1,boss=0,reb=0)
t=0;events=[];pend=0
def ev(s):events.append((t,s))
def dps(z):
    p=AX[st['axe']][0]*(TR[st['tr']][0] if st['tr']>=0 else 1)*(1+0.8*st['reb'])
    return p*axes(st['L'])*1.15*1.48  # crit avg
def killrate(z):
    # speed chain avg ~x2.5 once chopping
    R=6.5+0.35*(axes(st['L'])-1)+1.6
    tp=hp(z)/(dps(z)*2.5)
    v=min(25,(R-2.5)/max(tp,1e-9))
    k=2*R*v/20.25
    return k,tp
def can_enter(z):
    if z<=3: return True
    return st['boss']>=max(b for b in (3,6,9,12) if b<z)
def best_zone():
    best=1;bv=0
    for z in range(1,13):
        if not can_enter(z): break
        k,tp=killrate(z)
        if tp>3: continue
        v=k*wz(z)
        if v>bv: best,bv=z,v
    return best
lastz=0;lastaxes=1
nextbuys=[]
while t<60*40:
    z=best_zone()
    if z!=lastz: ev(f"best zone -> {z}");lastz=z
    k,tp=killrate(z)
    dt=1
    xpm=(AU[st['au']][0] if st['au']>=0 else 1)*(1+0.8*st['reb'])
    st['xp']+=k*xpz(z)*xpm*dt; pend+=k*wz(z)*dt
    oldL=st['L']
    while st['xp']>=xpn(st['L']): st['xp']-=xpn(st['L']);st['L']+=1
    if axes(st['L'])>lastaxes: ev(f"+1 axe (total {axes(st['L'])}) at L{st['L']}");lastaxes=axes(st['L'])
    # boss: if in boss zone 3 and gate met, beat it (cost ~ time 20-55 plants)
    for b in (3,6,9,12):
        if st['boss']<b and z>=b-0 and can_enter(b) and (st['axe']+1>=GATE[b][0] or st['L']>=GATE[b][1]):
            ktp=hp(b)/(dps(b))
            if ktp*{3:20,6:35,9:45,12:55}[b] < 120 and z>=b-1:
                t+=ktp*{3:20,6:35,9:45,12:55}[b]; st['boss']=b; ev(f"beat boss {b}")
    # bank when pending covers cheapest next upgrade
    opts=[]
    if st['axe']+1<len(AX): opts.append(('axe',AX[st['axe']+1][1]))
    if st['tr']+1<len(TR): opts.append(('tr',TR[st['tr']+1][1]))
    if st['au']+1<len(AU): opts.append(('au',AU[st['au']+1][1]))
    cheapest=min([c for _,c in opts] or [1e30])
    if st['wins']+pend>=cheapest:
        t+= 2*(58+(z-1)*74)/25  # walk to hub and back
        st['wins']+=pend;pend=0
        bought=True
        while bought:
            bought=False
            for kind,c in sorted(opts,key=lambda x:x[1]):
                if st['wins']>=c:
                    st['wins']-=c
                    if kind=='axe': st['axe']+=1;ev(f"buy axe tier {st['axe']+1}")
                    if kind=='tr': st['tr']+=1;ev(f"buy trail {st['tr']+1}")
                    if kind=='au': st['au']+=1;ev(f"buy aura {st['au']+1}")
                    bought=True
                    opts=[]
                    if st['axe']+1<len(AX): opts.append(('axe',AX[st['axe']+1][1]))
                    if st['tr']+1<len(TR): opts.append(('tr',TR[st['tr']+1][1]))
                    if st['au']+1<len(AU): opts.append(('au',AU[st['au']+1][1]))
                    break
    if st['L']>=30+5*st['reb'] and not st.get('rebflag'):
        ev(f"rebirth available L{st['L']}")
        st['rebflag']=1
    if st['L']!=oldL and st['L'] in (5,8,10,12,15,20,22,25,30): ev(f"level {st['L']}")
    t+=dt
for tt,s in events: print(f"{int(tt//60):2d}:{int(tt%60):02d}  {s}")
