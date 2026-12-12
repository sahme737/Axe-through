# Punchy boss fights (Brawl Stars style)

Asked by Syed on 2026-12-12. His words: the boss fight "feels very extremely lackluster", and all you do is stand there for over a minute while it dies. He picked brainstorm ideas 1, 2, 3 and 5, with "something similar to Brawl Stars".

## Why it felt slow

- **Weakest in the fight.** The speed chain broke in the plant-free den 2.5 s after the last chop, so every boss fight started at speed x1.
- **Too long.** The zone 3 boss had 6,400 HP against about 138 dps with an Iron Axe and 3 axes, so the fight took 45-60 s with nothing changing.
- **No milestones.** Nothing to grab, no clock and no grade, so winning had no peak.

## What changed

| # | Idea | How it works | Config |
|---|---|---|---|
| 1 | Power kept | A ring hit on a monster counts as chopping. The chain keeps climbing one step every 0.6 s, from x1 to x5 in about 6 s. | `Fight.Power.StepEvery` |
| 2 | Three phases | The boss falls over at 66% and 33% (3 s down, x2 damage, weak spot, Wins burst). When it gets up it roars, pushing nearby players back without damage. Phase 2 is angry: red, faster, thorn balls. Phase 3 is enraged: purple, fastest, 7 thorn balls. | `Fight.Stagger.At`, `Fight.Boss.Roar*`, `Enraged*`, `Thorns.EnragedCount` |
| 3 | Power orbs | Glowing blue orbs pop up 7-15 studs from the boss every 5 s while it is being fought: at most 3, plus 2 on every fall, each lasting 9 s. Running over one gives 5 s of GIANT axes: x2 ring damage, a ring 4 studs wider, and axes 1.8x bigger. | `Fight.Orb` |
| 5 | Big finish | The fight clock starts on the first hit and shows on the boss bar. The last hit plays a hit pause, slow-mo debris, a camera punch and a "K.O.!" banner, then a loot fountain and fireworks. A card then shows the time, the grade (S up to 22 s, A up to 30 s, B up to 45 s, otherwise C) and bonus Wins (80 / 40 / 15 / 0 plants of the zone). | `Fight.Grade` |
| - | Shorter, harder-hitting HP | Boss HP is now 60 / 95 / 120 / 140 plants (zones 3 / 6 / 9 / 12). Fights run 20-30 s once the power, the falls and the orbs come in. | `Monsters.BossHpPlants` |

**Pacing check.** This is a small simulation with an Iron Axe and 3 axes against the zone 3 boss, grabbing an orb every 8 s. Uptime means the share of the fight the ring is touching the boss.

| Uptime | Fight time |
|---|---|
| 50% | 32 s |
| 70% | 24 s |
| 90% | 22 s |

Each phase fights for at least 5 s after its roar (`Fight.Stagger.MinPhaseSeconds`), so one hit can't skip a phase. That makes 22 s about the fastest solo time with this gear: an S needs better axes or a friend.

## Roll call

| Role | Task |
|---|---|
| PM | This plan and its acceptance criteria. BACKLOG updated. |
| Designer | The phase steps, orb timing, grade times, bonus sizes and new boss HP, all in Config. |
| Senior dev | `Chop.keepPower`, the speed reset fix, giant axes in `Chop.ringDamage`. In `Monsters.luau`: phases, `roar`, orbs, the fight clock and the grade in `defeat`. |
| Builder | Not needed: the arena didn't change. |
| UI and VFX | `MonsterView`: orbs, the roar puff, the enraged tint, boss bar notches, timer and phase text. `AxeOrbit`: giant axes. `Fight.luau`: phase, orb and finish moments, and the grade card. |
| Audio | Four empty slots (`Orb`, `Roar`, `BossFinish`, `GradeS`) for Syed to pick by ear. |
| Growth | Earned rewards only. Nothing is sold, and the grade bonus is Wins only. |
| Tester | Review, then fix loop until PASS. |

## Acceptance

- [ ] The speed chain climbs during a boss fight and drops back 2.5 s after the fight stops.
- [ ] The boss falls twice (at 66% and 33%) and roars once into each new phase. Phase 3 is visibly purple and faster.
- [ ] Orbs show, can be picked up, give bigger axes and a wider ring for 5 s, and fizzle out after 9 s.
- [ ] The boss bar shows the notches, the timer and "Phase n/3". The finish card shows the time, grade and Wins, then fades.
- [ ] A typical zone 3 fight lasts 20-30 s.
- [ ] Nothing new covers the jump button or the thumbstick.
