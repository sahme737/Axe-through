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
| Boost | Shift or left mouse | RT or B | Hold the boost dial (bottom-right) |
| Jump, then a second jump in the air to dodge | Space | A | JUMP (left of the dial) |
| Dive (hold) down to the floor, release to burst out | Q or Ctrl | LT or X | Swipe down on the right half and hold |
| Ball cam on/off | F | Y | Always on (ball cam) |
| Look around (free cam) | Hold right mouse | Right stick | None (touch always uses ball cam) |
| Scoreboard | Hold Tab | Select | Tap "Scoreboard" |

## How it works
- **Server decides the rules** (`src/server`). `ArenaBuilder` builds the stadium from parts at start. `Ducks` spawns a duck per player or bot, owns the boost meters (clients only send "boost on/off") and kickoff placement, and rescues ducks that leave the arena or go far over the speed cap. `Ball` runs the server-owned beach ball (buoyancy, drag, a punchy extra kick on contact, touch history, goal detection). `Bots` gives bots attacker, support and keeper roles. `Match` runs teams, kickoff, the clock, goals, golden-goal overtime and results, and publishes state as attributes on `ReplicatedStorage.Match`.
- **Duck movement** is `src/shared/DuckPhysics.luau`, one module used by both sides. A player's duck is simulated on that player's client (it has network ownership, so control is instant). Bots are simulated on the server. Each step sets one world-space `VectorForce` (buoyancy, water drag, swimming, boost, dive) and an `AlignOrientation`. Jumps and dodges change the velocity directly. Holding dive plunges nose-down to just above the floor (depth from `Geo.groundY`); letting go after a deep dive surges up and bursts out of the water. Boost strips on the curved wall (`Geo.boostStripAt`, `Config.Arena.BoostStrips`) push a duck up the wall.
- **Water** is Roblox terrain water filled by `ArenaBuilder` inside the pool outline up to `Config.Arena.Origin.Y` (`Config.Water` sets its colour, slight transparency (so dives and the floor show), waves and reflectance). Ducks and the ball are in the `Bodies` collision group, which skips `Default`, so terrain water exerts no force; buoyancy is custom: the share of the sphere below the surface pushes up, so a duck floats at `FloatFraction` and pops out fast after a dive. Every raycast sets `IgnoreWater`.
- **Arena shape** is in `src/shared/ArenaGeometry.luau` (numbers in `Config.Arena` / `Config.Goal`): a deep rounded-rectangle pool (floor 24 below the water, dark teal tiles, light-blue lane stripes) whose walls curve into the floor like a bowl. There is no deck: right at the pool edge (grey coping, chrome rail over the waterline) a solid sand quarter pipe rises to vertical and ends at the stand front wall with its chevron strip, and the glass dome (cable net, glowing ribs that run down the sand wall and into the pool) arches over everything from there. An invisible ramp under the lip lets ducks swim out and ride up the wall; an invisible skirt under it slopes to the pool wall so nothing wedges underneath. Four glowing chevron **boost strips** run up the wall at the corners: `Geo.boostStripAt(pos)` gives the push direction and `DuckPhysics` applies `Config.Arena.BoostStrips.Speed`/`Accel`. The funnel goals hang on the wall at the X ends, mouth facing inward and 30° up, lower lip about 6 above the water, throat resting on the slope on an orange base ring; invisible walls close the space under each funnel. Each goal **sucks**: `Geo.goalSuction` pulls a ball in a cone in front of the mouth toward the mouth (fading out at `SuctionRadius`) and inside the funnel toward the throat, so a ball popped up against the goal's front goes in (bots jump under the ball for a dunk). A ball whose centre gets `ScoreDepth` into a funnel scores for the other team. The goal at -X is Blue's. Sparks, glitter rings and sucked-in water streaks spiral into each funnel (emitters the `Crowd` controller orbits; a sparkle texture on the inner skin scrolls inward). `Config.Stadium` holds the stands, chevron strips, crowd and scenery settings; chevron panels carry the `ChevronPanel` tag and flash white on a goal.
- **Scoring**: goal 100, assist 50, save 50, shot on target 10 (checked by a short flight prediction, shown as "SHOT 62 km/h [predicted]"), touch 2. 1 stud/s is about 1 km/h.
- **Client** (`src/client`): `Input` (keyboard, mouse, gamepad; on touch it binds Hud's boost dial and JUMP disc as the buttons), `DuckControl`, `CameraRig` (ball cam and free cam; follows the duck underwater on deep dives), `Hud` (score pill, clock, boost dial, feed, countdown, DUNCK banner, scoreboard and results), `Water` (`diveSplash`, `burst` column on bursting out, boost foam trails, pooled splash kits with a flipbook sheet, droplet streaks, mist, foam ring and foam; `Water.splash(pos, power, big?)` adds a tall column for the ball, per-duck and ball wakes, bow spray, boost rooster tails, bubbles, ball speed trail; tunables in `Config.Water`), `WaterSurface` (drifting foam islands on the water and blob shadows under airborne ducks and the ball), `Effects` (team rings, name tags, ball landing marker, underwater tint, chevron flash on goals, underwater specks; name tags shrink with distance and fade where they cover the ball), `Crowd` (local duck fans who cheer on goals, waving flags, the swirling goal sparks), `Audio` (silent until ids are approved).
- **Models** (`DuckModel`, `BallModel`, funnels in `ArenaBuilder`) use smooth generated meshes once their ids are in `Config.Meshes.Ids` (see Meshes below), and parts plus SpecialMesh ellipsoids until then.
- All tuning (sizes, physics, boost, match rules, points, bot skill, colours, camera) is in `src/shared/Config.luau`.

## Textures
Water, foam, splash, crowd, net and UI images are generated by `tools/texgen/gen_textures.py` into `assets/textures/` and uploaded once in Studio (Asset Manager > Import). Their ids live in `Config.Textures`; `Config.texture(name, fallback)` returns the asset or the fallback, and every effect has a part or built-in fallback while an id is empty.

## Meshes
Smooth models are generated by `tools/meshgen` (Python: `python3 tools/meshgen/gen.py && python3 tools/meshgen/check.py`) into `assets/meshes/*.obj`, and `src/shared/MeshData.luau` records each piece's size and centre. After a one-time Studio import (Bulk Import of the separate OBJs, or the 3D Importer with `DuckDuckGoalMeshes.obj`), paste each piece's Mesh asset id (the imported MeshPart's `MeshId` number, not a Model or package id) into `Config.Meshes.Ids`. Then check in Studio that each MeshPart's `MeshSize` matches `MeshData` (otherwise fix the importer's units or set `Config.Meshes.Scale`), that the duck faces -Z, and that Neon/Glass pieces glow and the ball is visible. `MeshKit` draws a piece with a FileMesh `SpecialMesh` at `origin * CFrame.new(Center)`. A model (duck, a hat, ball, goal) switches from its part-built fallback only when all its pieces have ids. Goal collision always stays part-built; with meshes the collision parts are hidden.
