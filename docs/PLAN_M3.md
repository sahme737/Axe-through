# Milestone 3 plan: instant rewards and side-by-side competition

Owner: PM. Status: built, in test. Branch: `claude/project-thread-c60cks` (off the graphics branch; this work stays out of models, materials and lighting).

## Goal

Make the first minutes feel rewarding every few seconds for young players on phones, and give players on the same server a reason to race each other. Syed was pitched nine ideas; this is batch A (the recommended first round): combos and crits, lucky drops and chests, golden plants, a live server board, and Golden Rush races.

## Scope

In: combo counter and milestone bonuses, crits, gems, chests with boosts or a free trail, golden plants, live server board with a leader crown, Golden Rush race with prizes, sound slots for the new moments.

Out (later batches, see `BACKLOG.md`): quests and timed free gifts, co-op giant plant, weekly global board, server-wide shout-outs, trading (skipped: scam risk with young players).

## Acceptance criteria

1. **CI** passes; every new file is `--!strict`.
2. **Server authority**: crits, drops, chest rewards, boosts, golden status, combo bonuses, race scores and prizes are decided on the server. No new client-to-server remotes.
3. **Combo** [Studio]: from 5 chops in a row a "COMBO xN" counter shows above the level bar and pops as it grows; it resets 2.5 s after the last chop (also below 10 chops). At 25/50/100/200/400/800 a word banner ("NICE!", "GREAT!", ...) pays pending Wins.
4. **Crits** [Studio]: about 1 tick in 8 deals 5x damage; plants broken by a crit show an orange "CRIT!" number and a bigger burst.
5. **Gems** [Studio]: about 3% of breaks pop a gem that flies into the player and adds pending Wins (worth 10 plants of that zone).
6. **Chests** [Studio]: at most one per 45 s per player; a chest drops, wobbles, opens and shows a banner: Wins (banked at once), a 30 s 2x Power or 2x Wins boost with an on-screen timer, or rarely the cheapest trail you don't own.
7. **Golden plants** [Studio]: 2 per zone glow gold with sparkles and a star; worth 10x XP and Wins; when one breaks another plant in the same zone turns golden.
8. **Server board** [Studio, 2+ clients]: right side, under Daily/Store, shows the top 3 by plants chopped since joining plus your own place; tap to fold. With 2+ players the leader wears a crown over their head.
9. **Golden Rush** [Studio, 2+ clients]: first one 2 min after the server starts, then about every 9 min: 20 s warning, 60 s race with 10 golden plants per zone, countdown at the top, board switches to race scores, results podium at the end; top 3 get Wins worth 300/150/75 best-zone plants, everyone else who scored gets 25. With fewer than 2 players on the server everyone who scored gets the 25 (no free 1st place solo).
10. **Phones** [device emulator]: nothing new covers the jump button or thumbstick; text rows are at least 20 design px.
11. **Audio**: new `Config.Sounds` slots (Crit, Gem, Chest, Combo, RushStart, RushEnd) are silent while empty.
12. **README** and `docs/SOUNDS.md` describe the new systems.

## Roll call

| Role | Task |
|---|---|
| Project manager | This plan, acceptance criteria, `BACKLOG.md`, sign-off. |
| Game designer | Numbers in `Config.Combo`, `Config.Crit`, `Config.Drops`, `Config.Golden`, `Config.Rush`, `Config.ServerBoard` (below). |
| Senior developer | `Rewards.luau`, `Rush.luau`, golden plants in `World.luau`, hooks in `Chop.luau`, new remotes in `Net.luau`. |
| Builder | Not needed: no world changes (the chest and gem are small local effect models). Graphics thread owns the look. |
| UI and VFX | `Juice.luau` (combo, boosts, gems, chests), `Race.luau` (board, countdown, podium), crit/golden effects in `Effects.luau`, golden tint in `PlantView.luau`. |
| Audio | Six new empty sound slots and their hooks; `docs/SOUNDS.md` rows. Syed picks the ids. |
| Growth | Review: all rewards are earned, none sold, so no paid-random-item rules apply. Race prizes and chests add Wins, so watch economy analytics ("Chest", "GoldenRush" sources). |
| Tester | Code review of every changed file; manual playtest list. |

## Design numbers (designer)

- **Combo bonuses and chest Wins** are paid in plants of the zone being chopped (`zoneWins(zone) x BonusPlants`), so they scale with progress and farming zone 1 never beats pushing forward. Crossing two milestones in one tick pays both. 25 chops takes a few seconds in zone 1, so the first "NICE!" lands in the first minute.
- **Crit** 12% per 0.1 s tick at 5x: average damage +48%. Balanced by the fact that earlier zones were tuned to feel slow at the wall; it mostly makes the wall break sooner in bursts, which feels good. Lower `Crit.Mult` if pacing gets too fast.
- **Gems** 3% x 10 plants = +30% Wins from chopping on average. **Chests** at most every 45 s; the 0.4% chance means roughly one every 1 to 3 minutes of steady chopping.
- **Golden plants** 2 per zone (about 1% of a zone's 168 plants) x10 rewards: a small average gain, a big "found one!" moment.
- **Golden Rush** gives every zone the same number of golden plants, so a new player in zone 1 has as many targets as a veteran in zone 9. Prizes are in best-zone plants so they matter to everyone.
- Rush prizes are banked Wins and count toward the global Wins board (they are earned by playing).
