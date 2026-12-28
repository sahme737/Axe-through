# Design: rules and numbers

> **Pivot, 2026-12-28: `docs/MISSIONS.md` wins over this file.** No rooms or light rings any more: two bases, toys, smashables, batteries, jobs.

> **2026-12-28, Syed: "speed should be controllable... the fans move slower... a missile lock button... it auto aims".** Built, and it wins over anything older below.
> - **Speed lever.** Any speed from 0.55 to 1.3 of cruise, and it stays where you leave it (slower turns a little tighter). Phone: a lever beside the stick. Keys: W faster, S slower, or the mouse wheel. Gamepad: right stick or d-pad up and down. Steering keys are now A, D and the arrows. Boost still goes past the lever.
> - **Propellers show it:** single blades you can see turning when slow, a blur when fast. Desktop and gamepad also get a speed gauge.
> - **LOCK.** Lights up with an enemy within 180 studs and 60 degrees in front of you, in sight. Pressing it holds them: the nose leans after them, shots within 25 degrees go to their lead point, missiles home on them. Press again for the next enemy, and once you have been through them all it lets go. It breaks when they barrel roll, or after 1.5 s out of sight, range or view. Locked shots go 85% of the way to the lead point. A missile asked for with the enemy more than 33 degrees off the nose waits up to 2.5 s for the nose to come round, so one fired while LOCKED always homes. Phone: LOCK button. Mouse: right button or R. Gamepad: left trigger. The server accepts up to 25 degrees of aim help from people; robots keep 12 and have no lock.
> - **Missiles come back.** People get one 2 s after launch and another 8 s after the Special is empty. Robots do not. Pickups still replace it.
> - Numbers: `Config.Combat.LockOn`, `.Missiles`, `Config.Flight.Handling`. `tests/lock.luau` flies somebody who never aims, only locks and fires: about 170 hits in 71 s, every missile homing.

> **2026-12-28, after Syed played it: "so SO fast... I can't get the planes in line to shoot or go through the circles".** Planes are about 40% slower (Sprout 40 studs/s, boost 58, radius 29, kitchen in 7 s), turn 20% slower, and rockets, wind, train and crash speeds follow. Rings are 17 studs in radius and count 5 beyond the rim. Pellets are 2.2 thick. Aim help is about 12 degrees and 90% on every device. New: `LineUp`, a light pull towards the enemy or ring you are nearly pointing at, which also calms the stick close to it; steering the other way lets go, and a settings switch turns it off. Wall help now works with a mouse too. Robots are all Rookies up to level 3. `tests/average_pilot.luau` flies a clumsy pilot: rings at the first try went from 58% to 100%, shoot-downs in 25 s from 0 of 60 (mouse) and 3% (touch) to about 95%. Tables and simulations below that quote speeds, radii or times are from before this change.

Numbers live in `src/shared/Config/{Flight,Combat,Match,Kits,Goals}.luau`; this file says what they mean and why. If the two disagree, the config wins. Studs, seconds, degrees; 40 studs = 1 m.

"Simulated" means: a throwaway headless program read the real config and flew simple pilots with real turn limits and travelling pellets. It had no furniture, pickups, rolls, room events or train. It checks proportions. It does not prove the game feels good; nobody has flown it yet.

## 1. A match

| Phase | Length | Rules |
|---|---|---|
| Warmup | 12 s; 6 s for somebody alone before their very first match; up to 25 s while a seated person is at the workbench | Fly and shoot; nothing scores, no pickups count. A plane whose pilot is at the workbench stands safely on its shelf |
| Playing | 240 s | Normal scoring |
| Finale | 60 s | Rooms score double. Same respawn, same rules |
| Results | 21 s | 3 s end beat in the winner's colours, then cards: table, MVP, titles, rewards. Next match starts by itself, or 3 s after every seated person pressed FLY AGAIN |

- 12 seats, 6 v 6. Odd seats Red, even seats Blue. Bots fill empty seats.
- At play start scores are 0 and every plane is relaunched at full health with a full boost tank. Home rooms take turns: Kitchen v Living, Hallway v Living, Kitchen v Hallway, then the same with sides swapped. Each home starts lit. The Hallway joins the other two rooms and is the strongest home, so the team facing it starts with the third room lit too; in Kitchen v Living the Hallway starts dark.
- `t` below always means seconds since Playing began; it runs 0 to 300 through the finale.
- Joining late: take a bot's seat on the team with fewer humans, launch at once. Leaving: a bot takes the seat with its score.
- Idle 40 s in play: back to the home screen, a bot takes over. During results and warmup nobody loses a seat: they may be at the workbench.
- Teams change only at results. Friends stay together; otherwise human counts differ by at most 1.

> **Walls (2026-12-28, game review):** people below pilot level 4 bounce off walls without losing health (`Crash.freeLevel`).

## 2. Flying

The plane always flies forward. The stick turns and pitches it, and it levels itself 0.25 s after the stick is centred. Pitch is limited to 65 degrees, so nobody ends upside down. Boost, brake, roll.

| Plane | Speed | Boost | Turn /s | Radius | Radius, boosting | Kitchen (280) | House (720) | Health |
|---|---|---|---|---|---|---|---|---|
| Sprout | 64 | 96 for 2.5 s | 100 | 37 | 65 | 4.4 s | 11.2 s | 100 |
| Dart | 70 | 106 for 2.2 s | 108 | 37 | 66 | 4.0 s | 10.3 s | 76 |
| Bumble | 56 | 84 for 2.5 s | 92 | 35 | 62 | 5.0 s | 12.9 s | 134 |
| Loop | 58 | 86 for 2.0 s | 111 | 30 | 52 | 4.8 s | 12.4 s | 77 |
| Comet | 69 | 110 for 4.0 s | 93 | 43 | 80 | 4.1 s | 10.4 s | 104 |
| Puddle | 61 | 91 for 2.5 s | 96 | 36 | 64 | 4.6 s | 11.8 s | 112 |

Radius = speed / (turn x pi / 180). Boosting turns at 85%.

**Does a fight fit?** Two full Comet circles side by side need 4 x 43 = 172 studs; the kitchen is 200 wide. Every plane can turn around in the 120-wide hallway at cruise (Comet needs 86). Nobody can while boosting except Loop (104), so the hallway punishes holding boost. Pitching 65 degrees up from the floor, Sprout has about 1.9 s to the ceiling.

**Roll:** 0.55 s, 16 studs sideways, 2.4 s cooldown. It breaks a rocket's lock for good and slides out of a pellet stream. Pellets that touch you still hurt.

**Walls:** a touch swings the nose along the wall and pushes the plane clear. It hurts only when speed into the surface is 48 or more: for Sprout, steeper than 48 degrees at cruise or 30 while boosting. Damage goes from 10 at 48 to 35 at 110 studs/s, plus 0.45 s of weak steering. On touch and gamepad, wall help adds up to 45% steering away from a wall 0.55 s ahead; it can be switched off.

## 3. Reading it on a phone

At cruise a plane moves 7 of its own lengths a second and crosses a room in 4 to 5 s: time to see an enemy, turn and shoot. The camera sits 24 studs back and shares only 25% of the lean.

## 4. Shooting

Pellet gun: 10 damage, 8 shots a second, 320 studs/s, 192 studs of range, no ammo or heat.
Time to kill if every pellet hits = (shots - 1) / 8.

| Target | Pellets from Sprout | Perfect | At 40% hits |
|---|---|---|---|
| Dart, Loop | 8 | 0.9 s | 2.4 s |
| Sprout | 10 | 1.1 s | 3 s |
| Comet | 11 | 1.25 s | 3.3 s |
| Puddle | 12 | 1.4 s | 3.6 s |
| Bumble | 14 | 1.6 s | 4.2 s |

**Lead:** against a plane crossing at 64 studs/s, aim ahead by 64/320 = one fifth of the distance.
**Aim help:** when an enemy's lead point is within 12 degrees (11 with a mouse) and 170 studs, the shot closes about 90% of the gap when fired. It never curves later. The server accepts at most 12 degrees of help from robots and 25 from people (LOCK).
**Fairness:** a shot is tested against where you saw the target, up to 0.35 s ago. Beyond that you must lead.

Simulated lone duels (before docs/FIGHT.md, when a Sprout took 15 hits), Sprout against Sprout with no roll, specials or teammates: middle result 18 s for good pilots, 46 s for ordinary ones; most beginner duels had no winner in 90 s. That is why the game leans on specials, teammates and rooms: in simulated 6 v 6 a life lasts 38 s.

## 5. Specials, pickups, wrecks

You carry one kind at a time. A new kind replaces it, the same kind refills it, full ammo leaves the pickup there. Puddle gets 1.5x ammo, rounded up; the firework is always one.

| Id | Ammo | What it does | Answer to it |
|---|---|---|---|
| `rocket` | 2 | Hold the enemy within 16 degrees for 0.55 s to lock; 45 damage; 128 studs/s, 72 degrees/s | Roll, or turn hard late: its radius is 102. The target always sees the lock |
| `band` | 4 | 6 bands of 8 in a 7 degree fan, 84 studs. Up to 48 | Keep your distance |
| `marble` | 3 | Lobbed ahead with your speed + 55, bounces twice, bursts within 14 studs of an enemy or after 2.2 s; 50 in the middle, 15 at the 26-stud rim | Leave the ring; hide behind furniture |
| `tack` | 3 | Left behind you, armed after 0.8 s, 32 damage, stays 18 s. At most 4 per plane | They glint; go round or over |
| `firework` | 1 | Flies up to 1.6 s, press again to burst early. 85 damage within 16 studs, 30 at the 48-stud rim. **The room it bursts in is yours**, paid like a capture and locked for 20 s, even if it was locked | Shoot its carrier: it is lost with them |

- **Gold pickups** in the shortcuts (K1, H1, L1, L2, L3) hold double ammo; L3 is always a rocket.
- Splash never passes through walls and never hurts you or teammates.
- Glue bottles heal 50. A plane at full health leaves them. Respawns: rocket 20 s, glue 18 s, others 15 s.
- A spot with several `kinds` picks one at random, never the same twice running if it has a choice.
- **Wrecks:** a shot-down plane bursts into its kit pieces. One bundle worth 4 parts and 10 health floats there for 14 s, sinking to 14 studs. Either team may grab it; the lost plane's team only after 1 s.
- **Ramming** an enemy costs each 22 health and throws both apart, at most once a second. Teammates pass through each other.
- **Who gets it:** the last hit scores. Anyone else with 20 damage in the last 10 s gets an assist. A crash within 6 s of being hit counts for the last attacker; later, for nobody.
- Friendly fire: never.

## 6. Rooms and switches

Each room has one ring around a light switch. A **pass** is your plane's path crossing the ring's disc, from either side, within its radius + 3 studs. Then 1.5 s before that plane can pass again.

- `Progress` runs from -1 (Red) to +1 (Blue). A pass moves it 1 towards you: **the first pass turns the enemy's light off, the second turns yours on.** A dark room needs one.
- **Locked:** a room that has just turned a colour is shut to the other team for 12 s, 20 s after the firework. Their passes do nothing and buzz. So every capture is worth at least 12 points of light and a moment of rest. A locked golden room still scores triple.
- **Contested** (both teams within 45 studs of the ring) only shows; it no longer halves a pass. Every pass changes something you can see.
- `Owner` becomes a team when progress reaches that team's end. It becomes 0 when an enemy pass brings it to 0 or past. 
- After 10 s without a pass, progress slides 0.1/s back to the owner's end, or to 0 in a dark room.
- A pass by a freshly launched plane counts and ends its protection. A pass on a room that is fully yours does nothing.
- A captured room changes light colour at once, everywhere. That is the clearest signal in the game.

**Capture time:** simulated alone and undefended, the second pass comes 6 to 12 s after the first, so a flip takes one pilot about 10 s, two teammates about 1 s. That is worth a call to a friend.

**For the builder:** ring radius 17; its face looks along a wall, centre 22 to 26 studs from that wall and 35 to 60 high, with 60 clear studs on both sides. Never right beside a doorway.

## 7. Score

Each lit room gives 1 point a second, 2 in the finale. A capture gives 10, a shoot-down 2. Highest score after the finale wins. Ties: more lit rooms, then captures, then shoot-downs, then a draw where both teams get the win reward.

Most a perfect team can get from rooms, before golden rooms and help: 3 x 240 + 3 x 60 x 2 = 1,080.

**Way back.** 120 points behind: your team is the **Underdog** until within 75. Its rooms and captures score double and respawn drops from 3 to 2.2 s. Both teams are told. Passes are never stronger: one off, one on, for everyone. So the way back is to hold rooms, and nobody loses one to a single pass.

Simulated 6 v 6 robot matches of mixed skill:

| Rules | Matches | Middle gap at the end | Leader at 3:00 wins | Leader at 4:00 wins |
|---|---|---|---|---|
| Underdog gets faster respawn only, 8 s lock, third room always dark | 48 | 208 | 79% | 81% |
| Underdog passes count double, 8 s lock, third room as now | 24 | 80 | 50% | 58% |
| **As built** | 48 | 114 | 60% | 67% |

As built, each team scores about 820, a match has 37 captures and 78 shoot-downs, a room stays lit for 17 s (middle value), the lead changes 3.9 times, and the Underdog is helped a third of the time. With the third room always dark, a Hallway home won 22 of 32 matches; as built it won 18 of 32, by 20 points on average. With 48 matches these shares are good to about 7 points either way.

## 8. Launching and coming back

3 s after going down you launch from the nearest room your team lights, measured from where you fell; with none, from home, even if the enemy lit it. Choose a shelf with no enemy within 80 studs, or the one furthest from any enemy. 2.5 s of protection (3.5 s with no rooms), ending when you fire. Launch at 1.2x cruise, full health and boost, no special. While waiting, the camera circles your attacker. A friend or squad mate who launched in the last 3 s: you get the free shelf next to theirs.

## 9. The house changes

All from the clock, so everyone agrees, late joiners too: active when `t >= first` and `(t - first) % every < length`. The cue starts 3 s earlier. Three timetables take turns (`MatchState.Timetable`); only the times differ.

| Event | First, every, lasts: 1 | 2 | 3 | Effect |
|---|---|---|---|---|
| `steam`, Kitchen | 25, 45, 12 | 50, 70, 18 | 15, 55, 12 | A column of radius 24 above the kettle lifts planes 42 studs/s up to height 100 |
| `fan`, Living | 40, 60, 16 | 20, 50, 12 | 65, 75, 20 | Within 75 studs, air swirls at 26 studs/s and pushes down at 10. Touching the blades costs 15 and bounces you |
| `door`, Hallway | 55, 50, 10 | 35, 60, 14 | 30, 40, 8 | Wind from the front door down the hall at 34 studs/s: half a cruise faster or slower |

Wind is added to position, not to the plane's own speed, by the same code on client and server.

**Train.** Leaves at `t` = 70 and 236, called 8 s ahead, 46 studs/s, 29 s a run. The prize rides over the last coach under a glass dome that pops 9 s after the start: a race and a fight, not luck. Then the first plane within 11 studs + its radius takes it. The carrier glows for everyone and cannot take pickups. After 40 s the firework launches itself. The second one opens at 4:05, inside the last minute, so its winner carries the match's biggest move.

**House Surprise.** At `t` = 120, counted in 5 s ahead, one of three. The same never comes twice running, and over nine matches every surprise meets every timetable.

| Kind | Lasts | Rule |
|---|---|---|
| `blackout` | 20 s | Moonlight. Bots see 110 studs instead of 220 |
| `golden` | 30 s | One room scores triple: a dark one or one the trailing team holds; if they hold none and none is dark, any. Bots head for it first |
| `rockets` | 20 s | Every launch and every pickup spot gives rockets; spots refill in 6 s. Glue is gone until it ends |

**Secrets.** Six stunt lines in `Layout.Secrets`. Fly the gates in order from either end, at most 7 s apart, on one launch. Any phase but results. 20 parts once each; all six give the Explorer look.

## 10. What you earn

| | Parts | XP | Player score |
|---|---|---|---|
| Finish | 30 | 70 | |
| Win or draw | +30 | +40 | |
| Shoot-down | 4 | 12 | 100 |
| ...near a switch | | | +50 |
| Assist | 2 | 7 | 50 |
| Pass that moved a room | 2 | 6 | 50 |
| Finishing a capture | +7 | +15 | +100 |
| Train prize | 6 | 15 | 75 |
| Wreck | 4 | | 10 |
| MVP | 15 | 25 | |

- Finish and win need 60 s played and being there at the end. Leave early and you keep only what you did. In-match parts are capped at 160 a match, against farming.
- **MVP:** highest player score on either team; ties by captures, then shoot-downs, then fewer deaths. A person comes before any bot once they have 300 points; below that the highest score wins, so nobody is Best pilot for one pickup.
- **Streaks** without going down: 3 Hat trick +4 parts, 5 High flyer +8, 8 House ace +15. Ending someone's streak of 3 or more: +4 parts, +50 score.
- **Moments** are paid inside the 160 cap too. DOUBLE DOWN +2 parts, TRIPLE +4, HOUSE STORM +8 for the fourth and each after it (each within 6 s of the last); PAYBACK +2 and +50 score (whoever last got you, within 60 s); SLIPPED IT +25 score; BY A THREAD +25 (a down with under 20% health); LAST SECOND +50 (a capture in the last 10 s); WINGMATES +2 parts each (a friend or squad mate hit the same plane in the last 10 s). The best one is the moment of the match; a person's beats a bot's of about the same rank.
- **Titles.** One each, and always true: you were the best of your team at it (ties share). First that fits of Ace (4+ downs), Switch master (2+ captures), Door guard, Best helper, Rocket dodger, Parts collector, Hard to hit (3 times down or fewer in a full match). Else "Good flying".
- **Mercy**, for people only and never shown: 3 times down with no shoot-down or capture of your own, and bots do 60% of their damage to you, one may chase you instead of two, and each launch carries a rocket. Your next down or capture ends it.
- Friend in the server: +10% parts and XP from the match.
- Bots count in full. Nobody is punished for an empty server.

**Pace** (econ simulation at about two thirds of the simulated pilots' results; about 105 parts a match):

| Player | Day 1 | Week 1 | Month 1 |
|---|---|---|---|
| Light, 3 matches on play days | 3 matches, about 460 parts, level 3 | 13, about 2,650, level 7 | 45, about 7,800, level 14 |
| Regular, 4 to 6 | 5, about 1,000, level 5 | 25, about 5,500, level 12 | 89, about 19,600, level 24 |
| Keen, 6 to 8 every day | 8, about 1,300, level 6 | 44, about 8,700, level 16 | 182, about 36,700, level 36 |

**Kits.** Dart 450, Bumble 450, Loop 1,080, Comet 1,800, Puddle 2,880: 6,660 in all. The second plane comes at match 2 or 3 (94% by match 3). A regular player owns every plane in week two, a light one after about a month. All looks: 52,200 parts, several months for anyone.

Pieces are built in order: fuselage, wheels, left wing, right wing, tail, cockpit, engine, propeller. Piece n costs `unit x {4,4,5,5,6,6,7,8}`; for Dart 40, 40, 50, 50, 60, 60, 70, 80. The first match always pays for at least one piece. Several kits may be in progress. The last piece plays the big moment: the propeller spins and the plane flies off the bench.

**Side-grades.** Simulated player score per 6 v 6 match, ordinary pilots: Sprout 1,440, Dart 1,430, Bumble 1,425, Loop 1,560, Puddle 1,275, Comet 1,230. The pilots could not use Puddle's extra specials or Comet's hit and run, so those two should do better in human hands. Loop wins most lone turning fights (about 80%); the answer is to leave the circle. Watch Loop and Comet first when real data comes.

## 11. Looks

47 items in `Kits.Cosmetics`: 14 paints, 10 decals, 9 trails, 7 bursts, 7 propellers. Better ones need a pilot level as well as parts. Wing tips, tail and prop hub always stay team colour. Trails last at most 0.9 s so they never hide a fight. Items with `vip = true` could join a VIP set once Syed creates it; until then they sell for parts like the rest. Trophy gold and the House crown are never sold for money.

## 12. Reasons to return

| When | What |
|---|---|
| Each match | A kit piece or a look closer; a level every match at first, every 5 to 10 later |
| Each day | Three goals (40, 60, 90 parts, +40 for all), sign-in gift 30 to 200 over seven days, +50 for the first win |
| Each week | Three bigger goals (200, 250, 300), Monday to Sunday UTC |
| Each month | Mastery of a plane, five ranks at about 3, 13, 40, 100 and 220 matches; medals; levels to 50 (about 400 matches), then ace stars |
| Skill | Leading, rolls against rockets, late braking, tack placement, steam and wind lines, pickup timing, shortcuts |
| New content, one each 3 to 4 weeks | Bedroom, attic, garden; one kit; seasonal looks that return each year, so nothing pressures children |

One missed day never breaks a sign-in streak; a longer gap steps back three days, not to zero. Day = `floor(UTC time / 86400)`. Everyone on a day gets the same three goals, chosen by day number from those allowed at their level. No swaps in version one. Goals are claimed by hand; unclaimed finished goals are paid at reset.

## 13. First session, second by second

Fresh profile, touch screen. If alone, all enemy bots are Rookies.

| Time | Happens |
|---|---|
| 0:00 | Home: Sprout on the workbench, one big **FLY** button. No pop-ups, no gifts yet |
| 0:03 | FLY. Straight off a shelf at 77 studs/s, protected, heading for open air |
| 0:04 | Step 1, 5 s to read: "Shoot planes, light rooms. Top score wins!" The same aim stays under the score for the first 30 s of every match |
| 0:09 | Step 2, stick ring pulses: "Pull the stick down to climb". Down climbs and up dives on every device; a settings switch turns it round |
| 0:13 | Step 3: "Hold FIRE to shoot enemy planes" with an enemy Rookie flying level ahead inside 100 studs. First hit about here |
| 0:22 | Step 4 when that plane falls, or after 15 s: "Hold BOOST to go faster" |
| 0:28 | Step 5, arrow to the hallway switch: "Fly through the ring to turn on your light" |
| 0:40 | The hallway turns their colour, with the capture banner. This is the game's hook |
| 0:47 | Step 6 at the first pickup: "Tap SPECIAL to use it". Then only hints when they matter |
| 1:10 | Train call: "First plane to the train wins the big firework" |
| about 2:00 | First time down: "Your team's rooms launch you again". Back in 3 s |
| 4:00 | "Last minute! Rooms score double" |
| 5:00 | Results: three rows, their best number first, parts counting up |
| 5:18 | Straight to the workbench once, first match only: two half-built kits, Dart (fast, breaks easily) and Bumble (tough, slow). One tap builds the fuselage. Then **FLY AGAIN** |
| Match 2 end | Daily goals and the sign-in gift appear for the first time |
| Match 2 or 3 end | Second plane finished |

**Tutorial rules.** Steps run in the real match and never pause or block it. Each ends when done or after 15 s. One line at a time, upper middle, at most eight words. Skip is always there. Finishing or skipping both send `TutorialDone` and pay 40 parts once.

One-time hints after that: rocket lock "Rocket! Roll!"; health under 35% "Find glue to repair"; first bad crash "Turn before the wall"; first dark-then-lit capture "One pass off, one pass on"; first Underdog "Your rooms score double".
PC words: "Pull the mouse down to climb", "Click to fire", "Hold Shift to boost", "Press F for special", "Press Q or E to roll". Gamepad: right trigger fires, A boosts, X special, bumpers roll.

## 14. Bots

Same planes, health and flight code as people; robot icon beside the name. They differ only in skill.

| | Rookie | Regular | Sharp |
|---|---|---|---|
| Aim drift | 6 deg | 3.8 | 2.2 |
| Reaction | 0.8 s | 0.5 | 0.3 |
| Turn used | 70% | 86% | 97% |
| Damage to people | 50% | 75% | 90% |
| Rolls from rockets | 10% | 35% | 65% |

The mix follows the average pilot level in the match (`BotTeams`). They think every 0.25 s and take the first that applies:
1. A wall ahead within 0.8 s: turn away. 2. A rocket coming: maybe roll. 3. Health under 40%: nearest glue. 4. Firework in hand: nearest room not theirs, burst near the ring. 5. Train out: two bots per team go. 6. Capturers (two per team, the nearest): nearest room not theirs and not locked for 5 s or more. Defender (one): circle the most threatened lit room. 7. Otherwise: nearest visible enemy within 220 studs, kept for 5 s. 8. Nothing seen: fly the nav points towards the closest enemy.

Never more than two bots chase one person, one under mercy (section 10). A bot waits 3 s when a human teammate is lining up on the same ring, so people get the glory. Bots never fire at protected planes, and never see through walls. Simulated first match, a beginner among Rookies: 8 down, 1 lost; a real first-timer will do worse, and that is the room we left.

## 15. What the HUD shows

Always, readable at UIScale 0.5, nothing under the thumbs:
1. Top centre: both scores, time left, three room lights with names in owner colour. A light pulses when contested and shows a padlock with a countdown while locked.
2. Aim circle. For the best target in range: a lead dot, a name and a small health bar.
3. Own health and boost tank, near the plane rather than in a corner.
4. Special: icon and ammo on its button; an empty button is dim.
5. Edge arrows: switches with distance (nearest two), the prize carrier, teammates in a party.
6. Names over planes: team colour, robot icon for bots; enemies only in sight within 220 studs.

When it happens:
- Hit marker and small damage numbers; an arc showing where a hit came from.
- Rocket lock on you: loud warning with side; "ROLL" lights up until you do.
- Shoot-down, assist, streak and capture banners, one at a time, 1.5 s. Kill feed of three lines.
- Under 35% health: soft edge glow and an arrow to glue.
- Room captured: whole-room light change and "HALLWAY IS RED".
- Train call and countdown; room event cue 3 s ahead; Underdog tag for the team; finale banner and gold timer.
- Down: who got you, seconds left, which room you launch from.
- Protected: shimmer on the plane.
- Parts earned: small "+4", never in the middle.
- Results: win, loss or draw; score; own row lit up; MVP plane turning; parts and XP in rows; goals moved; next kit piece; FLY AGAIN.
- Home: parts, level bar, plane, kit progress, goals with a dot when claimable.

Colour is never the only sign: Red carries a square mark, Blue a round one, on rooms, names and wing tips.

## 16. Tuning order after the first real playtest

1. Can a new phone player steer without hitting walls? (`steerResponse`, `WallHelp`, `Camera`)
2. Time from seeing an enemy to downing one: aim for 5 to 8 s. (pellet `damage`, `AimHelp`)
3. Do people go for switches? Aim for 10 to 25 captures a match. (`capture`, `Capture.step`)
4. Gap at the end under 200 in half the matches. (`Comeback`)
5. Share of matches and score per plane: no plane above 30% use among people who own all six.
