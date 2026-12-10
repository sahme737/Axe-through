# Duck Duck Goal (Roblox)

A Roblox rebuild of Syed's game Duck Duck Goal: rubber ducks play a 3v3 ball game in a stadium pool, knocking a giant beach ball into the other team's funnel goal ("DUNCK!"). The whole game is code, built with Rojo. This folder is its own Rojo project inside the Axe-through repo.

- What the original looked and played like: `docs/VIDEO_BREAKDOWN.md` and `docs/reference/`
- The current milestone's plan: `docs/PLAN_M1.md`
- What's next: `BACKLOG.md`
- Sounds: `docs/SOUNDS.md` (every id is empty until Syed approves it)

## Run it
```
cd duck-duck-goal
rokit install          # rojo, selene, stylua
rojo build default.project.json -o DuckDuckGoal.rbxl
```
Open `DuckDuckGoal.rbxl` in Studio and press Play, or use `rojo serve` with the Studio plugin. CI (the `duck-duck-goal` job in `.github/workflows/ci.yml`) compiles every file, runs selene and builds the place, then uploads it as an artifact.

## Controls
| | PC | Gamepad | Touch |
|---|---|---|---|
| Swim / steer | WASD or arrows (relative to the camera) | Left stick | Thumbstick (left half of the screen) |
| Boost | Shift or left mouse | RT or B | BOOST |
| Jump, then a second jump in the air to dodge | Space | A | JUMP |
| Dive (hold), release to pop out | Q or Ctrl | LT or X | Swipe down on the right half and hold |
| Ball cam on/off | F | Y | Always on (ball cam) |
| Look around (free cam) | Hold right mouse | Right stick | None (touch always uses ball cam) |
| Scoreboard | Hold Tab | Select | Tap "Scoreboard" |

## How it works
- **Server decides the rules** (`src/server`). `ArenaBuilder` builds the stadium from parts at start. `Ducks` spawns a duck per player or bot, owns the boost meters (clients only send "boost on/off") and kickoff placement, and rescues ducks that leave the arena or go far over the speed cap. `Ball` runs the server-owned beach ball (buoyancy, drag, a punchy extra kick on contact, touch history, goal detection). `Bots` gives bots attacker, support and keeper roles. `Match` runs teams, kickoff, the clock, goals, golden-goal overtime and results, and publishes state as attributes on `ReplicatedStorage.Match`.
- **Duck movement** is `src/shared/DuckPhysics.luau`, one module used by both sides. A player's duck is simulated on that player's client (it has network ownership, so control is instant). Bots are simulated on the server. Each step sets one world-space `VectorForce` (buoyancy, water drag, swimming, boost, dive) and an `AlignOrientation`. Jumps and dodges change the velocity directly.
- **Water** is a flat surface at `Config.Arena.Origin.Y` inside the pool outline. Buoyancy is custom, not terrain water: the share of the sphere below the surface pushes up, so a duck floats at `FloatFraction` and pops out fast after a dive. The server's water slab is hidden on each client and replaced by `Water`'s animated tiles (looks only; physics still uses the flat height).
- **Arena shape** is in `src/shared/ArenaGeometry.luau`: a rounded-rectangle pool whose walls curve down into the floor as quarter pipes. The funnel goals sit at the X ends, with their mouths tilted up and inward. A ball whose centre gets `ScoreDepth` into a funnel scores for the other team. The goal at -X is Blue's.
- **Scoring**: goal 100, assist 50, save 50, shot on target 10 (checked by a short flight prediction, shown as "SHOT 62 km/h [predicted]"), touch 2. 1 stud/s is about 1 km/h.
- **Client** (`src/client`): `Input` (keyboard, mouse, gamepad, touch buttons), `DuckControl`, `CameraRig` (ball cam and free cam), `Hud` (score pill, clock, boost dial, feed, countdown, DUNCK banner, scoreboard and results), `Water` (animated wave surface over the pool, pooled splash kits with crown, drops, mist, ripple ring and foam, per-duck and ball wakes, bow spray, boost rooster tails, bubbles; tunables in `Config.Water`), `Effects` (team rings, name tags, ball landing marker, underwater tint), `Crowd` (local duck fans who cheer on goals), `Audio` (silent until ids are approved).
- **Models** are built from parts and SpecialMesh ellipsoids for now (`DuckModel`, `BallModel`, funnels in `ArenaBuilder`), so nothing needs uploading. Generated meshes are on the backlog.
- All tuning (sizes, physics, boost, match rules, points, bot skill, colours, camera) is in `src/shared/Config.luau`.
