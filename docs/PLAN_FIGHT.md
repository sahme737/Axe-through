# Plan: monster fights (fight pack)

Syed, 2026-12-12: "the monsters aren't all that fun to fight. It's very slow and repetitive... monsters are just standing there", then "maybe we should change the way we fight monsters". He picked **Feel + Boss Brawl** and **Axe Throw + Boss Brawl** on the option cards.

Before: a boss stood in its den, turned to face you and stomped every 5 s. A hit was a tiny wobble and a white flash. A boss took 20 to 55 plants' worth of chopping, so a solo fight could be close to a minute of the same thing.

## What changes

1. **Hits you can feel.** Monsters take 1.6x the ring's damage, so fights are about 40% shorter. Each hit squashes the monster, knocks a minion back a step and throws leaves and chunks.
2. **Stagger breaks.** At 75%, 50% and 25% health a boss falls over dizzy for 3 s. It takes double damage, shows a glowing weak spot on its back, and everyone who helped gets a small Wins burst.
3. **Boss Brawl.** Bosses walk around their den and take turns with three attacks, each drawn on the ground first:
   - **Stomp:** a red ring. Jump.
   - **Charge:** a red arrow. Step out of the lane. The boss is dizzy for 2.6 s after, with its weak spot open.
   - **Thorn balls:** red circles under you, and balls drop in. Run out of them. Only when angry.
4. **Angry at half health.** The boss glows red, walks faster, attacks more often with shorter warnings, and adds thorn balls.
5. **Weak spot.** While the boss is down or dizzy, hits from behind do x3. "HIT ITS BACK!" floats over the spot.
6. **THROW.** A big button next to the jump button (F on a keyboard, X on a gamepad). Your axe ring flies at the nearest monster like boomerangs. It chops every plant along the way and hits the monster for 1.6 s of ring damage, which becomes x3 if you threw from behind a dizzy boss. The cooldown is 4 s, and the ring doesn't chop while the axes are away. With no monster near, the axes fly 26 studs ahead and clear a lane. The button pulses yellow when a monster is in range.

All numbers are in `Config.Fight`. The server picks every target and deals all damage. The only new remote is `Throw`, with no arguments, a 4 s cooldown and the usual checks: alive, not in the hub, not flying, not seeing stars.

## Roll call

| Role | Task |
|---|---|
| PM | This plan, acceptance criteria, BACKLOG |
| Designer | `Config.Fight` numbers: TTK cut, stagger steps, attack gaps and windups, throw damage and cooldown |
| Senior developer | `Monsters.luau` boss state machine, stagger, weak spot, knock; `Chop.strike` / `Chop.ringDamage` refactor; new `Throw.luau` |
| Builder | Not needed: bosses roam within 16 studs of their existing den |
| UI and VFX | `Fight.luau` (THROW button, feedback), `MonsterView.luau` (arrow, circles, falling balls, stars, weak spot, angry tint, debris, squash), `AxeOrbit.throw` |
| Audio | Six empty slots (Throw, Catch, Stagger, Charge, Thorns, WeakHit). They stay silent until Syed picks them by ear |
| Growth | Not needed: nothing sold, no new rewards beyond a small stagger burst |
| Tester | Full review: exploits on the new remote, state machine edge cases (a stagger mid-charge, death mid-wind-up, heal reset), phone layout of the button next to the jump button |

## Acceptance criteria

| # | Criterion |
|---|---|
| 1 | A boss never stands still for more than ~2.5 s while someone fights it (it walks or attacks) |
| 2 | Every boss attack is shown on the ground at least 0.8 s before it lands, and can be dodged (jump, step aside, run out) |
| 3 | Three staggers per boss fight, each with Wins for every helper |
| 4 | THROW never covers the jump button or the thumbstick, works on touch, keyboard and gamepad, and can't be spammed (server cooldown) |
| 5 | A thrown hit can't reach a monster in another zone, behind a closed gate, or one the player can't hurt yet |
| 6 | Minions and wake-ups keep their old bonk; only bosses use the new attacks |
| 7 | CI green; tester PASS |
