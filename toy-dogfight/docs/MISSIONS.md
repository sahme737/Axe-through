# Missions: "Smash their base!"

The pivot of 2026-12-28. This file wins over `DESIGN.md` and `POLISH.md`. Numbers: `Config/Missions.luau`; if the two disagree, the config wins. Studs, seconds. `t` = seconds since Playing began. "Model" = a throwaway simulation described in section 7: it checks proportions, not fun.

## 1. The game
Two teams of toy planes live in a house. Red's home is one room, Blue's another (Kitchen and Living, swapping every match). In each stands a silly fort built from a biscuit tin, cotton reels and a big book: one on the kitchen table, one on the sofa. Smash theirs before they smash yours. On the way you pop wind-up tanks and cork guns, wreck the family's breakfast, and collect the **batteries** that fly out: every 10 make your plane POWER UP, five levels a match. Every minute somebody shouts a job: guard the bomber, steal the plan, save the pilot from the jam jar, stop the toaster. First fort to fall ends the match with a mess. Otherwise the healthier fort wins at 4:30. Two numbers matter, both always on screen: the two **base bars** (the score) and **my POWER**. There are no points to read during play.

| Time | What an average player feels |
|---|---|
| 0:00 | Off a shelf at home. Arrow to their base. A cereal box goes POP on the way |
| 0:45 | First POWER UP: fat pop-guns. First job, at 0:40 (a newcomer alone with robots gets just one: the boats, at 1:35) |
| 1:30 | POWER 3. First fight round a base; a fort starts to lean |
| 2:35 | Third job. One bar is lower: its base grows pillows |
| 3:30 | LAST MINUTE: hits on bases count double. Everyone turns up |
| 4:10 to 4:30 | Half the matches: a base falls, five seconds of flying breakfast. The rest: time, the healthier fort wins |

## 2. Match
- Phases stay: Warmup (as now), Playing 210 s, Finale 60 s, Results. Homes `{Kitchen, Living}`, sides swapped every match. The Hallway belongs to nobody.
- Winner: the base that still stands; at time up the higher share of health. Equal to 0.1%: more planes shot down, then more toys popped, then a draw (both get the win reward).
- **Launch** at home at the start, and whenever your base was hit in the last 5 s. Otherwise from a Hallway shelf on your own half (sign of the shelf's x = side of your home; x = 0 serves both). A defender is home at once, an attacker is back in the fight 5 to 6 s after launching instead of 11. Respawn 3 s, always. Existing protection and `enemyClear` rules stay.

## 3. Bases
- Health is one number, equal for both, set when play starts: the sum over the 12 seats of person 1250, Rookie 95, Regular 166, Sharp 245 (people count as n^0.93). Somebody joining later raises it; the bars keep their share. Players see a bar, never the number. This is what makes a match last the same with 1 person or 12.
- The server then tunes itself between matches (`Base.tune`): fallen before 3:15, x1.2 next time; weakest base above 35% at the end, x0.85; within 0.5 to 2.

| What costs a base health | How much |
|---|---|
| Direct hits: damage x `Power.things` | Special weapons x2; x2 in the last minute; x0.5 while it has pillows |
| A plane of theirs goes down ("they had to buy a new one") | 0.55% minus 0.025% per person in the match, at least 0.25% |
| A guard toy of theirs pops | 0.5% |
| A job | 8% (section 6) |

- So everything that breaks on their side moves one bar. A shoot-down shows a small base icon with a minus flying to that bar.
- **Looks:** `ToyModel` "base" with `ToyModel.stage` 1, 2, 3 at 75%, 50%, 25%: each time something topples with a crash. At 25% everyone reads "THEIR BASE IS BREAKING!" / "OUR BASE IS BREAKING!".
- **Pillows, the way back:** a team 20 points of the bar behind gets cushions puffed up round its base (feathers fly when hit) and direct hits count half until it is within 10. Both teams see it: "PILLOWS UP!". No other hidden help.
- Bases cannot be hurt in Warmup or Results. Your own base ignores your shots. Planes bounce off it as off any wall.
- **Knock-out:** at 0 the phase becomes Results at once. 5 s: the fort comes apart (`ToyModel.split`), and out of the tin comes far too much stuff: cereal, spoons and a rain of popcorn in the kitchen, cushions and a snowstorm of feathers in the living room. "BASE SMASHED!", the smasher's name, winners may keep flying and shooting (nobody can be hurt), confetti in their colour. Then the usual cards.

## 4. Toys and smashables
| Toy | Where | Health | Shoots | Back after | Batteries |
|---|---|---|---|---|---|
| Wind-up tank, 2 per home | Crawls along a lane on the floor, 8 studs/s | 84 = 12 pellets | A cork every 2.4 s within 90 | 25 s | 3 |
| Cork gun, 2 per home | Stands | 112 = 16 | A cork every 1.6 s within 110 | 30 s | 3 |
| Blimp, 1, nobody's | Drifts down the Hallway, 10 studs/s | 280 = 40 | Never | 45 s | 6, both teams may pop it |

- Size: `ToyModel` tank and popgun at `scale` 1.3: 16 and 13 studs long. A plane's 9-stud wing was about 28 px, so a tank is about 50 px at the same distance. Hit radii are bigger than the models on purpose.
- **Corks:** 5 damage, 70 studs/s, aimed at where you ARE. In 100 studs a crossing plane has moved 57, so anyone turning is missed and only a straight run at the gun gets bopped. Never below 30% of a plane's health, half damage to people under level 3, at most two toys on one plane, silent for the first 12 s, never at a protected plane or through a wall. Blocked sight stops them. They credit nobody.
- Guard toys belong to the team whose home it is. Teammates' shots pass through them.
- **Smashables:** 28 household things, nobody's: 21 health (3 pellets), hit radius 7, 1 battery, back after 30 s when no plane is within 30 studs. **Flying into one smashes it too** and costs nothing, except while protected (you pass through). Flying into a toy does 40 to it once a second, and nothing to you.
- Splash works on all of them (damage by distance to the surface). A broken thing is a client show: pieces, sound, reaction, then a pop-in when it returns. No physics on the server.
- `HOUSE WRECKER` moment: 5 smashables in 12 s.

| Kind | Reaction | Kind | Reaction |
|---|---|---|---|
| `cereal` | Box spins, flakes shower | `fruitbowl`, `crate` | Fruit or carrots bounce |
| `plates` | Stack wobbles, slides off one by one | `can`, `umbrella` | Squirts water / umbrellas open and float |
| `teapot`, `cookies` | Whistles, steam lifts the lid / cookies roll | `lamp` | Shade hops, light blinks, sits back crooked |
| `duck` | Squeaks, shoots up like a cork | `books`, `chess`, `blocks` | Topple in a row |
| `popcorn` | Lid flies, popcorn fountain | `teddy`, `cushion` | Backflip / feathers |
| `vase` | Flowers go up, land upside down | `clock`, `gramophone` | Cuckoo and spring / tune runs down |
| `parcels`, `hats`, `ball` | Burst open / fly off / pings round | `globe`, `candles`, `plant` | Spins mad / roll / drops leaves |

## 5. Batteries and POWER
The match collectible is **batteries**. Not "bolts": that sounds like Parts, the money. Batteries are gone after the match.
- A bundle pops up 14 studs from what broke (hangs at 18 or higher), lives 14 s, collected within 16 studs + plane radius: the line you shot along flies you through it. Anyone may take it.
- A shot-down plane drops 2 + its POWER (3 to 7). It loses at most 5, only from the bar it is filling. **A POWER step is never lost.**
- 10 batteries = POWER UP, up to 5 (40 in all). At POWER 5 bundles still pay goals.
- Robots get half of each bundle and stop at POWER 3. A person's very first match starts with 5.

| POWER | Gun against planes | All damage to things | Missiles per refill | You see |
|---|---|---|---|---|
| 1 | x1 (15 hits, 1.75 s) | x1 | 1 | Plain plane |
| 2 | x1.1 (13, 1.5 s) | x1.25 | 1 | Fat pop-guns, cotton-reel pods, fat tracers |
| 3 | x1.2 (12, 1.4 s) | x1.5 | 2 | Brass nose ring |
| 4 | x1.3 (11, 1.25 s) | x1.75 | 2 | Twin kazoo boosters |
| 5 | x1.4 (11, 1.25 s) | x2 | 3 | Big gold wind-up key turning on its back |

The look is `look.toys` = POWER (0 at POWER 1). Hits and seconds are for a perfect stream on a Sprout (100 health). Speed, turning and health never change.
**Pace:** 4 smashables + 2 downs or bundles stolen at 3.5 + 1.5 toys at 3 + a job every other minute = 4 + 7 + 4.5 + 2 = 17 a minute, minus about 2 lost = 15. POWER 2 at 0:40, 3 at 1:20, 4 at 2:00, 5 at 2:40. A weak player at half that: POWER 2 at 1:20, 4 at 4:00. If playtests show 5 before 2:00, lower `wreck` first.

## 6. Jobs
Called at `t` = 40, 95, 150, 205, each 3 s ahead ("coming"): one line, one marker, one at a time, all over by 258. A newcomer's first match has only the boats, at 95. Drawn from a shuffled bag of six; none twice until all have been. Winning moves **8% of a base** and gives everyone on the winning team 4 batteries.
**Attack** jobs belong to the team whose base is lower (equal: random). That is the second way back.

| Job | Kind | Text, own / other team | Rules |
|---|---|---|---|
| `bomber` | attack | Guard our bomber! / Pop their bomber! | A fat wind-up bomber flies from the owner's room to the other base in 30 s. Health 12% of a base; only one robot hunts it (with two it was popped every time). Arrives: drops one huge marble, 8% |
| `plan` | carry | Steal their plan! Fly it home! | A blueprint hangs over EACH base. Touch the enemy's, fly within 30 studs of your base. First home wins and ends it: a loose brick is on the plan, 8% off theirs |
| `jar` | carry | Smash the jar! Save the pilot! | A jam jar hangs mid-Hallway with a toy pilot waving in it. Health 3%, both may shoot. Broken, the pilot floats: first to touch takes him home and he **repairs 8% of your base**. Waits until both bases are below 92% |
| `boats` | race | Pop the most boats! | A paddling pool in the Hallway: six boats circle a big duck, seven targets. First team to 4 (or most after 35 s). The pool tips over their base, 8% |
| `toaster` | attack | Guard our toaster! / Stop their toaster! | A toaster at the owner's home fires a slice at the other base at 7, 12 ... 42 s, 3 s in the air, 1% each. Health 5%. Slices in the air still land. Stopped before the fifth slice: the others won |
| `train` | carry | Catch the train! Grab the firework! | The existing train, dome and firework. Burst within 48 studs of their base: 8%, instead of its normal base damage. It goes off by itself when the job ends |

- **Carrying:** you glow for everyone, cannot boost, may shoot. Shot down, it hangs there 8 s: your team may take it on, an enemy touch sends the plan back. The pilot can be taken by either team; after 8 s he is back mid-Hallway.
- Nobody wins at the end of the time: "TIME'S UP!", nothing moves. Winners of a stopped attack job get batteries, no base change.
- Contribution (`jobHelp`): hit, popped, carried, or flew within 80 studs of it for 5 s.
- Visible every time: the thing flies to the base, the base jumps, bits fall or are glued back, the bar flashes.

## 7. Does a match last as intended?
**Direct damage per plane.** Real `Flight` code, a Sprout attacking a point in the open: 11 to 14 passes in 120 s, one every 9 s. Pellets 56 a second x share of time firing x hits:

| Pilot | Firing x hits | Pellets/s | + missile 45 x 2 per 9 s | At POWER 3 |
|---|---|---|---|---|
| Weak | 14% x 45% | 3.5 | about half hit: 8.5 | 13 |
| Average | 21% x 70% | 8.4 | 17.4 | 26 |
| Good | 28% x 85% | 13.4 | 23.4 | 35 |
| Rookie / Regular robot | 15% x 17% / 24% x 32% | 1.4 / 4.2 | none | 1.8 / 5.3 (robots: POWER 2) |

**One team, 2 average people + 4 Regulars, base 15,600.** A person is over the target about a third of the time, a robot 40%. Per second: 2 x 26 x 0.33 + 4 x 5.3 x 0.4 = 25.6, or 1,540 a minute. 3.5 minutes + one double minute = 5.5 x 1,540 = 8,470, less a few pillows = **about 50%**. Shoot-downs 52 (2 x 14 + 4 x 6) x 0.45% = **23%**. Toys 16 x 0.5% = **8%**. Two jobs, some of them repairs or saves = **14%**. Together 95%: right at the edge of falling.

**Model**, 2,000 matches per line, mixed skills:

| Lobby | Fallen base | Middle length of those | Middle gap at the end | Gap over 40% | Leader at half time loses |
|---|---|---|---|---|---|
| 1 person, 11 Rookies | 46% | 4:04 | 34% | 40% | 7% |
| 4 people, 8 Rookies | 41% | 4:11 | 15% | 4% | 23% |
| 4 people, 8 Regulars | 46% | 4:13 | 13% | 3% | 24% |
| 8 people, 4 Regulars | 50% | 4:12 | 13% | 3% | 25% |
| 12 people | 47% | 4:14 | 13% | 2% | 22% |

Without pillows, gaps over 40% go from 3% to 10%. The earliest fall was 3:03. With base health a quarter too low, 84% fall; a third too high, 13%: that is why `tune` exists. Alone among Rookies the person nearly always wins: right for the first matches, and the robot mix stiffens with level. The model has no house, no aim, no jobs in detail, and guesses how often people go for a base. First real data replaces it. Shooting people now decides about a fifth of the bar by itself, plus the batteries, plus who wins the jobs. It was 5 to 9%.

## 8. Places
Checked against the real house: every point clear of solid parts for its size unless noted, all bases in plain sight from their door, hatch, arch, gallery and duct, no nav link or launch line within 6 of a fort. The builder checks again and may move anything by up to 10; more needs the designer. `y` is the centre; the surface is in brackets.

| | Kitchen | Living |
|---|---|---|
| Base box, half 17 x 13 x 12 (`ToyModel` at scale 0.65) | (-205, 43, 14) [30, table, inside the rails]. Move teacup, milk and bread | (224, 44.4, 27) [31.4, sofa seat]. Teddy and one pillow move over |
| From the Hallway opening | 145 studs from the door | 165 from the arch |
| Gun 1, 2 | (-150, 37, 14) table; (-172, 46, -86) counter, for the mixer | (242, 24, -22) coffee table; (330, 54, 0) mantel, for the clock |
| Tank lane 1 | (-285, 8, -47) to (-110, 8, -47) | (112, 8, -52) to (225, 8, -52) |
| Tank lane 2 | (-290, 8, 80) to (-170, 8, 80) | (150, 8, 86) to (280, 8, 86) |
| Toaster (radius 7) | (-106, 46, -87) counter by the hatch | (73, 58, -85) on the piano by the gallery |
| Plan (radius 8) | (-205, 72, 14) | (224, 74, 27) |

Hallway: blimp (radius 13) (0, 68, -80) to (0, 68, 40). Jar and pilot (radius 14 / 8) hang at (0, 60, 0), where the light ring was. Pool centre (0, 0, -90), radius 26; boats at height 6 on a circle of 17, duck in the middle.
Bomber route (radius 10, clear): (-128,66,24) (-62,62,34) (-38,62,26) (0,62,8) (38,62,0) (62,62,0) (116,64,0) (170,66,8); the other way (116,64,0) ... (-128,66,24) (-160,64,20). 306 and 283 studs, both in 30 s, so 10 studs/s.

**Smashables** (S = the solid prop stands there already: hide it while broken, its wall stays; hit radius 13 for the globe, 11 for the floor lamp)
- Kitchen: `cereal` (-172,37,14), `plates` (-222,43,-88), `teapot` (-291,43,-87), `duck` (-327,43,58) sink, `popcorn` (-318,46,0) range, `fruitbowl` (-216,42,94), `cookies` (-331,43,-66), `can` (-146,42,94), `vase` (-78,42,70), `crate` (-74,14,-14)
- Hallway: `hats` (-53,82,-103), `lamp` (51,41,-105), `umbrella` (-49,14,-142) S, `vase` (-54,38,-60), `parcels` (0,8,-136), `clock` (43,66,-133) S, `ball` (50,8,140) S, `plant` (-48,62,142)
- Living: `lamp` (334,62,-90) S, `cushion` (262,40,28), `books` (207,24,-24) S, `globe` (364,40,98) S, `blocks` (258,8,-66), `teddy` (190,40,28), `gramophone` (80,46,65), `candles` (72,57,-66), `chess` (312,35,84), `popcorn` (188,27,-85)

## 9. Robots, newcomers, playing alone
- First 20 s: robots go only for toys, smashables and bases. After that each team has roles: 2 base, 1 toys, 2 job (no job: fight), 1 fight; one of them turns home while the base is under fire. Roles are kept 20 s. They fly through one smashable in five on the way. Aim, turn and tiers stay. All other bot rules (glue, walls, stuck) stay; capture, defend and train roles go.
- **Newcomer** = pilot level 1 or 2 (about the first two matches). Robots leave them alone for 45 s unless shot by them, then one at a time, no missiles. Corks half. Existing Mercy, rookie robots and soft walls stay.
- Alone: same rules. Your team's robots take the jobs you ignore, so nothing stalls, but a Rookie does a twelfth of an average person's damage: you decide the match.

## 10. Controls and the first minute
- **Phone, level 1 and 2:** stick, speed lever, FIRE, LOCK, MISSILE, BOOST. ROLL appears at level 3 with "Tap ROLL to dodge!". Its space stays empty until then. Q, E and bumpers always work. No button names "special": it says MISSILE (or what you carry).
- **AutoFire** (setting "Shoot when locked", on by default for touch, off for mouse and gamepad): fires by itself while something is LOCKED, within 170 studs, in sight and within 20 degrees of the nose. Never missiles. FIRE still works.
- **LOCK** also takes job things, toys and the enemy base, never smashables. Lowest wins: distance + 2.5 x degrees + (job -30, plane 0, toy 60, base 120). It lets go at 25 studs from a toy and 50 from a base, so nobody is steered into a wall. Aim help works on all, choosing plane, job, toy, base, smashable in that order inside the cone.
- **Newcomer, first 20 s:** launched at the nearest smashable. "Drag to steer" (3 words, ends after 1 s of steering), "Hold FIRE!" (ends when something breaks), "Smash their base!" with the arrow (ends at the first hit on it). 8 words in all; the longest takes 20 s and none blocks anything. LOCK, MISSILE, BOOST, batteries: one hint each, the first time each is useful.

**HUD, in this order of size:** two base bars with fort icons and the clock between them, top centre · the one marker: job if there is one, else their base (arrow at the edge, distance, icon) · job line under the bars · my POWER with 10 battery pips by my health bar · boost as now. Gone from the HUD: room chips, padlocks, points, ring arrows, Underdog, surprise names, event timers, train line.

## 11. Contract
`Snapshot`, `Fire`, `Special`, `State` stay as they are. New ids: **target numbers**. 1-12 planes, 101 Red base, 102 Blue base, 110+i `Layout.Toys`, 140+i `Layout.Smash`, 201 bomber, 202 toaster, 203 jar, 211-217 boats. `Special.targetSlot`, `Lock.slot` and `ShotEnd.hit` may hold any of them.

**Types** (`Types.luau`)
```lua
export type Target = { n: number, id: string, group: "base" | "toy" | "smash" | "job", kind: string, room: string,
	position: Vector3, to: Vector3?, half: Vector3?, radius: number } -- `to`: other end of its lane; `half`: a box
export type BaseSpot = { room: string, cf: CFrame, half: Vector3, plan: Vector3, toaster: Vector3 }
```
`Layout.Bases {BaseSpot}`, `Layout.Toys`, `Layout.Smash` `{Target}` (n filled in by `TargetRules`), `Layout.Jobs { hook, pool, route = {Vector3} }`.

**`Shared/TargetRules.luau`** (pure, same on both sides): `list`, `byNumber[n]`, `team(target, redHome)` (0, 1, 2), `at(target, serverTime): Vector3` (lanes: there and back at the toy's speed, from server time alone, also while broken), `bomber(ownerHome, elapsed): CFrame`, `boat(i, elapsed): Vector3`, `slice(ownerHome, k, elapsed): Vector3?`, `sweep(target, from, to, radius, time): number?` (box or sphere), `power(batteries): (level, into)`, `baseHealth(seats): number`.

**How shots hit things.** Server decides. In `Weapons.make`, a straight shot asks `Targets.near(from, dir, length, team)` once for the things within radius + 15 of its line; `advance` sweeps only those (usually none to three), nearest of plane, thing and wall wins. A shot that ends on a wall inside a thing's volume + 2 studs hits the thing (forts and S props are solid). Rockets, marbles and fireworks test all targets in reach each step; splash uses distance to the surface. No rewind for things: they are still or slow. Rockets home on `TargetRules.at`; range, cone and sight are checked, no lock time.
**On the wire:** a pellet that hits a thing sends **no** `ShotEnd`; every client ends the tracer with the same `sweep`. Only the shooter gets `TargetHit`, gathered to at most 10 a second per target.

**State:** `MatchState`: `RedBase`, `BlueBase` (1 to 0, in steps of 0.001, at most 4 writes a second), `Pillows` (team or 0; replaces `Underdog`), `BaseHitAt1/2`. `RedScore`, `BlueScore` become the bars in whole percent, for old readers.
`MatchState.Targets`: one attribute per target id: 0 broken, 1 to 4 quarters of health left. Written only when it changes.
`MatchState.Job`: `Kind` ("" = none), `State` ("coming" | "on"), `Owner`, `StartsAt`, `EndsAt`, `Share` (health left, 1 to 0), `Carrier1`, `Carrier2` (slot flying Red's / Blue's grab; `jar` uses 1), `At1`, `At2` (Vector3 while it hangs), `Red`, `Blue` (boats popped, slices landed).
`Slots/<n>`: new `Batteries` (0 to 40), `Power` (1 to 5), `Toys`, `Smashed`, `BaseDamage` (percent, one decimal), `Jobs`. `Captures` goes.

| `Game` event | To | Fields |
|---|---|---|
| `TargetHit` | shooter | `n, damage, pos, shot` (last shot id) |
| `TargetDown` | all | `n, by, how` ("shot" \| "splash" \| "ram"), `pos` |
| `Drop`, `DropTaken` | all | as now, `batteries` instead of `parts` |
| `PowerUp` | all | `slot, power` |
| `Job` | all | `kind, state` ("coming" \| "start" \| "taken" \| "dropped" \| "back" \| "slice" \| "end"), `owner, slot?, pos?, winner?` (0 nobody), `helpers?` {slot} |
| `BaseDown` | all | `team, by, how` |
| `Results` | each | adds `ko: boolean`; `red`, `blue` = percent left; rows add `toys, smashed, base, power, jobs`, drop `captures` |
| `Shot` | all | a cork: `slot = 0, weapon = "cork", from = n` |

Gone: `Capture`, `Blocked`, `RoomEvent`. Late joiners: all state is on attributes; `Drop` replays as now.

**Services** (gameplay senior-dev; loaded by `Match.init` like Moments; every `reset()` in `Match.clearField`)
- `Targets`: `near(...)`, `hurt(n, by, amount, weapon, pos, shot?)`, `heal`, `up(n)`, `health(n)`, `spawn(target, health, team)`, `remove(n)`, `step` (returns, ramming). Applies `Power.things`, sends the events, calls the owner below.
- `Bases`: `start(seats)`, `share(team)`, `hit(team, by, amount, weapon)`, `chip(team, share, by, why)`, `mend(team, share)`, `underFire(team)`. Pillows, stages, knock-out -> `Match.finish(winner, by)`.
- `Toys`: aims and fires corks through `Weapons.cork(n, dir)`. `Batteries`: `drop(count, pos, team?)`, `give(slot, count)`, `lost(slot)`, `power(slot)`; takes the wreck bundles over from `Pickups`.
- `Jobs`: `step`, `kind`, `touch(slot)`, `down(slot)`, `boostAllowed(slot)`, `burst(pos, by)`. `Match.STEPS`: Bots, Planes, Targets, Toys, Jobs, Train, Pickups, Batteries, Weapons, Bases, Secrets.

| Owner | Files and changes |
|---|---|
| lead | `Types`, `Config/init` (Missions), bootstraps, `TECH.md` |
| senior-dev gameplay | New: `TargetRules`, the five services, `tests/{targets,bases,batteries,jobs}`. Change: `Weapons` (things, corks, missiles by POWER), `Match` (phases, winner, results rows, player score), `Rooms` (30 lines: owners = homes, no rings), `Planes` (launch rule, `Match.downed` -> `Bases.chip`), `Bots` (roles), `Train` (started by Jobs), `Pickups`, `Moments`, `Slots` stats |
| senior-dev data | `Goals`, `Profile` (records `score, downs, base, streak, damage`), `Economy`, `Analytics`; move `Missions.Daily/Weekly/Medals/Parts/Xp` into `Config/Goals` in the same change |
| senior-dev client | New controller `Things` (draws and animates targets, job things, batteries; `Things.targets()` for LOCK and aim help). `Lock`, `Shots` (tracers end on things), `Pilot` (line-up, carrier cannot boost), `Input` (AutoFire) |
| ui | `Hud`, `TouchControls`, `Tutorial`, `Feed`, `Results`, `Settings`, `Home`, `Config/Ui` |
| vfx | `Effects`: reactions, stage collapses, pillows, knock-outs, POWER UP; room lamps stay in home colours |
| builder | `Layout`, `House/*`: the places of section 8, hoops out, kettle stays |
| graphics | `ToyModel.luau` has most of it. Still to make: `battery` (instead of `bolt`), `blimp`, `plan`, `slice`, `pool`, `pillows` for the base, a pilot for `jamjar`, and the smashables no model or prop covers yet (`vase`, `can`, `hats`, `parcels`, `cookies`, `teddy`, `blocks`, `chess`, `candles`, `gramophone`). `clock` in the Hallway is the grandfather clock |
| audio | Rows in `SOUNDS.md` for every reaction and call; ids stay empty until Syed approves |

New analytics: `MatchEnd` (KO or time, length, gap), `Job` (kind, won or nobody), `Power` reached, first `smash`, `baseHit`, `battery`.

## 12. What happens to what we have
| System | Verdict | Note |
|---|---|---|
| Light rings, capture, locks, room score | **Delete** | Hoops out of the house. `RoomRules.roomAt`, `clock`, `homes`, `shelf` stay |
| Underdog, golden room, blackout, rocket rush | **Delete** | Pillows and trailing-team jobs do the work; `Surprises.luau` goes |
| Steam, fan wind, door gust | **Hide** | No push and no blade damage. Kettle puffs, fan turns, as decoration. Steam could return as a job |
| Train, firework | **Reuse** | Runs only as a job. `Config.Match.Train.runs` ignored |
| Pickups | **Keep** | The "better weapons on the way". Thumbtacks out of `kinds` (least understood, nobody aims them) |
| Wreck parts | **Reuse** | Same bundle, batteries inside |
| Weapons, missiles, LOCK, speed lever, line-up, Mercy, streaks | **Keep** | Missile refill by POWER |
| Moments | **Keep** | `last` = won a job or finished a base in the last 10 s; new `wrecker`, `ko`, `saved` |
| Secrets | **Hide** until level 4 | Still count if found; tab and hints appear then |
| Goals, medals | **Replace** the room ones | Lists in `Missions.luau` |
| Kits, looks, shop, gifts, squads, loaner, mastery | **Keep** | Mastery = player score / 150 |
| Player score | **Reuse** | Table, MVP and mastery only; `Missions.Score`. MVP ties: base damage, then downs, then fewer deaths. `MvpLeast` stays 300 |
| Titles | **Reuse** | Switch master -> "Base basher" (`base` 5+), Door guard stays, Parts collector -> "House wrecker" (`smashed` 15+) |
| Results | **Reuse** | Two forts, then your best of: shot down, base %, smashed, toys, jobs |
| Tutorial, old goal line | **Replace** | Section 10 |

**Pay.** An average match: 45 for playing, 14 downs 28, 6 assists 12, 3 toys 6, 8% of a base 8, 2 jobs 12, moments 6 = 117 parts (was about 105). Dart costs 450, so under four matches, or two to three with the first gifts, as before. XP about 219 (was 200).

## 13. Done when
**A headless test can show**
1. Twelve robots play 20 matches: no faults, every match ends in 180 to 270 s of play, at least one knock-out and one time-up.
2. Base health for given seats; planes, toys, jobs, finale, pillows and special each change it by exactly the config; both bars equal at start; no damage in Warmup, Results or to your own.
3. A clumsy pilot (`tests/average_pilot`) breaks a smashable within 10 s of a home launch, pops a tank in one or two passes, hits the base within 60 s and reaches POWER 2 within 90 s.
4. Corks: a circling Sprout is hit by under 20%; no plane ever drops below 30% from corks alone; robots do not hurt a level 1 person in the first 45 s.
5. Batteries: a down takes at most 5 and never a step; robots stop at 3; damage per POWER as in the table.
6. Each job: won by either side, timed out, carrier shot down, carrier leaves, owner's base falls meanwhile, late joiner sees it. The bag never repeats early. Attack jobs go to the lower base.
7. Wire: with 12 planes firing at things, reliable events per client are not above today's plane-only fight; `Targets` writes only on change.
8. Layout: every place clear, forts visible from their openings, lanes and route clear for their radius, 12 launches never start inside anything.
9. Client: no ROLL below level 3; AutoFire only when locked, near and in front; no text from the old game left (`ring`, `room`, `light`, `Underdog`); goal texts have their events counted.
10. Server step under 4 ms on average with everything running.

**Only people can show:** Is the first minute clear without reading? Are toys easy to hit on a small phone? Is it funny the third time? Do both teams go to the jobs? Is 4:30 too long or too short? Does POWER 5 feel great and fair to face? Can you see an enemy or a target nearly always?

## 14. Build order
**Stage 1, already a game:** delete rings, rooms and surprises; bases with bars, stages, pillows, one knock-out each; tanks, guns, blimp; 28 smashables (8 best reactions first: cereal, plates, popcorn, duck, teapot, books, cushion, fruit bowl; the rest burst plainly); batteries and POWER; launch rule; robots without job roles; new HUD, controls, tutorial, goals, results. Goals and texts about jobs stay out until stage 2 (`m_job`, `w_job`, `firstJob`, `job50`). Until jobs exist base health is x `Base.withoutJobs` (0.85: jobs are 14% of the damage). Syed plays it.
**Stage 2, jobs:** `bomber`, `plan`, `jar`; Syed plays; then `boats`, `toaster`, `train`. Health back to full.
**Stage 3, polish:** all reactions and sounds, moments, analytics, tuning from real matches in this order: time to first smash, share who hit a base in minute one, knock-out share, gap, POWER at the end.
