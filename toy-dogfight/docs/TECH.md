# Technical contract

Every agent codes against this file. Change it only through the lead. Studs, seconds, degrees. 1 metre = 40 studs. Floor is y = 0. Plane forward is -Z (CFrame.LookVector).

## Shape of the game
- No characters (`CharacterAutoLoads=false`). A player IS a plane. Camera is Scriptable.
- 12 **slots** (1-12): odd = Red (team 1), even = Blue (team 2). A slot holds a player or a bot. Team 0 = nobody.
- Each client simulates **its own** plane with `Shared/Flight` and sends it 20x/s. The server sanity-checks it, keeps 1 s of history, and broadcasts every plane 20x/s. Bots run the same `Shared/Flight` on the server.
- Planes are **not** replicated Parts. Each client builds and moves the models locally (`PlaneModel`), others interpolated 0.12 s behind.
- **The server decides every hit, kill, capture, pickup, reward.** Shots are simulated on the server against rewound positions.
- The house is built once by the server from `Shared/Layout` + `HouseBuilder` into `workspace.House`. Parts with `CanQuery=true` block planes and shots; pure decoration has `CanQuery=false`, all have `CanCollide=false, CanTouch=false, Anchored=true`.

## Files and owners
| Path | Owner |
|---|---|
| `src/shared/Types.luau`, `Net.luau`, `Config/init.luau`, `docs/TECH.md`, `tools/harness/`, `init.*.luau` bootstraps | lead |
| `src/shared/Config/{Flight,Combat,Match,Kits,Goals}.luau` | designer |
| `src/shared/{Flight,Collide,Snapshot,Ballistics,TrainPath,RoomRules}.luau`; `src/server/Services/{Slots,Planes,Weapons,Pickups,Rooms,Train,Match,Bots}.luau`; `tests/` | senior-dev (gameplay) |
| `src/server/Services/{Profile,Kits,Goals,Shop,Analytics,Social}.luau`, `src/shared/{Economy}.luau`, `Config/Shop.luau` | senior-dev (data) with growth |
| `src/client/Controllers/{Input,Pilot,CameraRig,RemotePlanes,Shots}.luau` | senior-dev (client) |
| `src/client/Controllers/{Hud,TouchControls,Home,Hangar,Briefing,Mission,Results,Goals,ShopUi,Settings,Tutorial,Feed}.luau`, `src/client/UiKit.luau`, `src/first/`, `Config/Ui.luau` | ui |
| `src/client/Controllers/{Effects,Ambience,Quality}.luau`, `Config/Effects.luau` | vfx |
| `src/shared/Layout.luau`, `src/server/Services/HouseBuilder.luau`, `src/server/House/*.luau`, Lighting in `default.project.json` | builder |
| `src/shared/{PlaneModel,Paints,TrainModel,PickupModel,MeshKit,Soft,Sculpt}.luau`, `Config/{Models,Casts}.luau`, `tools/blender/` | graphics |
| `src/client/Controllers/Audio.luau`, `Config/Sounds.luau`, `docs/SOUNDS.md` | audio |

Never edit a file you don't own: report the change you need instead. Every file `--!strict`.

## Module shape
Services and controllers return a table with optional `init(ctx)` and `start(ctx)`. The bootstrap calls every `init` in order, then every `start`. `ctx` is a table of all modules by name (`ctx.Match`, `ctx.Hud`), so siblings are reached through `ctx`, never by requiring each other. Shared modules are required directly.

## Replicated state (server writes attributes, clients read)
`ReplicatedStorage.MatchState` (Folder), created by the server bootstrap via `Slots.init`/`Rooms.init`/...
- Attributes on it: `Phase` ("Warmup"|"Playing"|"Finale"|"Results"), `EndsAt` (ServerTimeNow the phase ends), `RedScore`, `BlueScore`, `MatchId`, `RedHome`, `BlueHome` (room ids).
- `Slots/<n>`: `Name`, `UserId` (0 = bot), `Team`, `PlaneId`, `Paint` (id), `Decal` (id), `Trail` (id), `Burst` (id), `Propeller` (id), `Squad` (0 = none), `Alive`, `Health`, `MaxHealth`, `Kills`, `Deaths`, `Assists`, `Captures`, `Score`, `Special` (weapon id or ""), `SpecialAmmo`, `Protected` (spawn protection), `RespawnAt`, `Vip`.
- `Rooms/<RoomId>`: `Owner` (0/1/2), `Progress` (-1 full Red ... +1 full Blue), `Contested` (bool).
- `Pickups/<id>`: `Kind`, `Available`, `RespawnAt`. Positions come from `Layout.Pickups`.
- `Train`: `Active`, `StartedAt`, `HasPrize`.
- Parts drops (from shot-down planes): remote events, not attributes.

## Remotes (`Shared/Net`)
`Net.event(name)`, `Net.unreliable(name)`, `Net.func(name)` return the instance on both sides.

| Name | Kind | Direction | Arguments |
|---|---|---|---|
| `State` | unreliable | C->S | `buffer` from `Snapshot.packOwn(state)` |
| `Snapshot` | unreliable | S->C | `buffer` from `Snapshot.packAll(time, list)` |
| `Fire` | event | C->S | `origin: Vector3, dir: Vector3, shotTime: number` (primary gun) |
| `Special` | event | C->S | `origin, dir, shotTime, targetSlot: number?`. A second press while your firework flies bursts it |
| `Play` | event | C->S | none: join the match from the home screen (client is in the menu until then) |
| `Leave` | event | C->S | none: back to the home screen |
| `Correct` | event | S->C | `CFrame, speed`: server put your plane here (spawn, or rejected movement) |
| `Game` | event | S->C | `kind: string, data: table`, see below |
| `Profile` | event | S->C | full profile view table, whenever it changes |
| `Action` | func | C->S | `name: string, data: table?` -> `{ok: boolean, error: string?, ...}` |

`Game` kinds: `Shot {slot, weapon, origin, dir, id, target?}` · `ShotEnd {id, pos, normal?, hit}` · `Hit {slot, by, damage, pos, weapon}` · `Down {slot, by, weapon, pos, vel, assist?}` · `Spawn {slot, cf}` · `Capture {room, team, slots}` · `Pickup {slot, id, kind}` · `Drop {id, pos, parts}` · `DropTaken {id, slot}` · `Train {state: "coming"|"start"|"taken"|"gone", slot?}` · `RoomEvent {room, kind, on}` · `Phase {phase, endsAt}` · `Results {winner, red, blue, rows, rewards, mvp}` · `Reward {reason, amount, xp}` (sent by `Profile.reward` only) · `Streak {slot, count}` · `Notice {text}` · `Bounce {slot, pos}`.

`Action` names: `GetProfile` · `BuildPiece {planeId}` · `Equip {slot: "Plane"|"Paint"|"Decal"|"Trail"|"Burst"|"Propeller", id}` · `BuyCosmetic {id}` (with parts) · `ClaimGoal {id}` · `ClaimDaily` · `SetSetting {key, value}` · `TutorialDone` · `RedeemCode {code}` · `SquadCreate` -> `{code}` · `SquadJoin {code}` · `SquadLeave` (squad members are put on the same team next match; friends in the server auto-suggest) · `Prompt {product}` (server checks the id is set, then prompts the purchase; receipts handled in `Shop`).

## Shared module APIs
```lua
-- Types.luau exports: PlaneStats, FlightState, FlightInput, WeaponDef, ProfileView, ...
Flight.new(cf: CFrame, speed: number): FlightState
Flight.step(state, input: FlightInput, stats: PlaneStats, dt, cast: Collide.Cast?): Flight.Contact?   -- mutates state; same code on client and server
Collide.cast(from: Vector3, delta: Vector3, radius: number): (Vector3?, Vector3?)                     -- hit position, normal; hits only workspace.House
Collide.blocked(a: Vector3, b: Vector3): boolean
Snapshot.packOwn/unpackOwn/packAll/unpackAll                                                           -- buffers; id, pos, rotation, speed, flags (boost, roll, firing)
Ballistics.aim(origin, dir, targets, weapon): Vector3                                                  -- aim help, used by client and re-checked by server
TrainPath.at(distance): CFrame ; TrainPath.length ; TrainPath.sample(elapsed): {engine, coach1, coach2, prize}
Layout.Rooms / Layout.Shelves / Layout.Pickups / Layout.Switches / Layout.Track / Layout.Nav           -- pure data, see Types
PlaneModel.build(planeId, look): Model            -- PrimaryPart "Body"; parts "Propeller"; Attachments on Body: MuzzleL, MuzzleR, Tail, WingL, WingR, Special, Seat
PlaneModel.pieces(planeId): {PieceInfo}           -- the pieces it bursts into
TrainModel.build(): {engine: Model, coach1: Model, coach2: Model}
PickupModel.build(kind): Model
Economy.*                                          -- pure reward, price and kit maths
```

## Rules agreed after design
- Numbers and exact rules: `docs/DESIGN.md` and `Config/*`. Homes swap every match: use `RedHome`/`BlueHome`, never `Room.home`, for live logic.
- Room events are a pure function of the match clock (`Config.Match.RoomEvents`), so everyone agrees without messages; `RoomEvent` is only a cue. Positions: `Layout.Events`.
- Goal progress: gameplay code calls `ctx.Goals.count(slot, event: Goals.Event, amount?)`; parts and XP go only through `ctx.Profile` (`Profile.reward(player, reason, parts, xp)`).
- `ctx.Slots` is the only place that maps player <-> slot. `Slots.get(n)`, `Slots.of(player)`, `Slots.player(n): Player?`.
- Audio calls each controller must make are listed at the top of `docs/SOUNDS.md`.
- Client own-plane state: `ctx.Pilot.state: FlightState?`, `ctx.Pilot.slot: number?`, `ctx.Pilot.alive(): boolean`; every plane as drawn: `ctx.RemotePlanes.pose(slot): (CFrame?, number speed)`, `ctx.RemotePlanes.model(slot): Model?` (own plane included). Input: `ctx.Input.kind(): "touch"|"mouse"|"gamepad"`, `ctx.Input.read(): FlightInput`, `ctx.Input.setTouch(steer, fire, boost, special, roll)` fed by TouchControls. Camera: `ctx.CameraRig.kick(amount)`, `ctx.CameraRig.mode("fly"|"menu"|"watch")`. Effects: `ctx.Effects.muzzle/impact/hit/burst/...`, called by Shots and by itself from `Game` events. Quality: `ctx.Quality.level(): "Low"|"Medium"|"High"`. Settings: `ctx.Settings.get(key)`.

- `Flight.step(state, input, stats, dt, cast?, wind?)`; `Snapshot.packOwn(state, time, info?)`. `MatchState.Underdog` = trailing team getting help (0 none). `Drop` also carries `floor`, `team`; `DropTaken` slot 0 = faded. `Capture` team 0 = the light went out. Pellets and bands that miss or hit walls send no `ShotEnd`. `Hit.weapon` can be `crash`, `ram`, `fan`. Warmup hits do damage but score nothing.
- More client calls: `Input.poll/firing/takeSpecial/park/stick`, `Pilot.cframe/stats/clock/team/downBy`, `CameraRig.mode("watch", slot?, position?)`, `CameraRig.snap()`, `RemotePlanes.velocity/boosting/rolling/sees/time`.

## Checks
`bash tools/check.sh` compiles, lints, type-checks, builds, and runs `tests/` headlessly in lune, where real `CFrame`/`Instance` types exist. It must end with "All checks passed." Studio is not available to agents: say what has not been seen running.

## Added in the polish pass
New remotes, events and attributes: `docs/POLISH.md`. Also: controller `Haptics` (after Audio); `CameraRig.punch(degrees, seconds)`, `.target()`, `.targetDistance()`; `Input.roll(-1|1)` for the ROLL button; `Input.away()`. A shooter's own hits are shown only by Shots (`Hud.hit`, `Effects.hit`, `Audio.hit`), never from the raw `Hit` event. Effects sends every camera kick. Only Quality writes `Lighting.Brightness`; only Effects writes `Ambient`, `OutdoorAmbient`, `ClockTime`. All broadcasts go through `server/Broadcast`.
More: `Busy` event (C->S, boolean: in the hangar); `Slots/<n>.Parked` (the server holds the plane on its shelf in warmup: Pilot holds still and sends nothing); `Rooms/<id>.LockedUntil`; `Train.OpensAt`; `Game "Blocked"`. Services `Moments`, `Surprises`, `Secrets` are loaded by `Match.init`. `RoomRules.pass(r, team, underdog)` returns `blocked`; `RoomRules.third(redHome, blueHome)`. `EndsAt` can move during warmup and results.

**Pilots (Syed, 2026-12-28):** real players fly as a mini version of their own Roblox avatar; bots keep the peg pilot. `client/Avatars.luau` loads each avatar once, keeps what shows above the cockpit, and seats copies in planes built with `look.rider`. Anything still loading or failed shows the peg pilot. `Parachutes` floats the avatar off when that player goes down. Numbers: `Config.Effects.Avatar`. Avatars never change what can be hit.

**Speed lever and LOCK (2026-12-28):** `FlightInput.throttle` (-1..1, nil = cruise) is read by `Flight.step`. `Input.setThrottle/throttle`, `Input.lock/takeLock`. Controller `Lock` (after CameraRig, before Pilot): `Lock.slot`, `.since`, `.ready()`, `.press()`, `.target()`, `.step(state, dt)`. It only changes where the client aims and steers; `Weapons` checks shots as before, within `AimHelp.serverMax` (`AimHelp.robots` for robots). `Weapons` refills missiles. `RemotePlanes` turns propellers by drawn speed and calls `PlaneModel.blur`.

**Fighting back (docs/FIGHT.md, tests/fight.luau):**
- `Threat` (after Shots; read only): `behind`, `missile`, `rollNow`, `brakeNow`, `fighting`, `losing`, `slowDown`, `on("overshot" | "lost", fn(slot))`. Nobody is told about an enemy's LOCK, so `losing` and "lost" treat whoever was `behind` as holding one. "overshot" and the server's `Moment` "slipped" fill the boost tank; the server allows the extra distance (`Planes.refuel`).
- `Input.airBrake()` starts the air brake (false while it cools down), `Input.braking()`, `Input.brakeCooldown()` seconds left. Flick down on the right side, S twice, C, or gamepad B. `Flight.AirBrake` has its times, `Flight.Handling.brake*` how it flies. The snapshot carries it: `RemotePlanes.braking(slot)`.
- Touch buttons count after `Flight.Input.tapHold` of a still thumb, or when it lets go, so a flick that starts on one presses nothing.
- `Lock.slip(from, dt, position, look, target)`: how far a LOCK has slipped, 0 to 1 (`LockOn.keepTime`, `wallTime`). `Lock.steer()`: how hard the nose leans; nothing against an air brake unless you slow down too (`AirBrake.lockSteer`, `matched`).
- `Lock.sight()`: where locked bullets go. They swing across a plane (`LockOn.sway*`), less with the nose on it, fully against an air brake. Missiles use `Lock.target()`, unlocked shots `AimHelp`: neither swings.

## The missions pivot (2026-12-28)
`docs/MISSIONS.md` section 11 is the contract for bases, targets, batteries, POWER and jobs, and wins over everything above where they differ. New files: `Shared/TargetRules`, services `Targets`, `Bases`, `Toys`, `Batteries`, `Jobs` (gameplay), controller `Things` (client flying, after `RemotePlanes`), `Shared/ToyModel` (graphics), `Config/Missions` (designer). Stage 1 first: everything except jobs.
Client additions: `Things` (targets as drawn: `targets()`, `pose(n)`, `model(n)`), `Input.auto` (AutoFire), `Lock.near`, `Pilot.over` (after a knock-out). `Lock.slot` may hold a target number.
Stage 2: `client/JobProps` (drawn job things, owned by `Things`), `Things.goals`, service `Jobs` (contract notes in its header).

## Loadout, jets and missions on the client (2026-12-29)
- `client/Missiles`: how each missile of the loadout, and what bosses throw, looks and wobbles; the tiny duck that stays on what it hit (8 at most, 7 s); the ice on a plane. `Shots` owns where they fly. `Shots.homes(id)`: this special needs a target (`Lock` and `Hud` ask it).
- `Flight.freeze(state, share)` -> did it take. Only the target speed falls; it melts after `Combat.Slow.time`, a roll that starts shakes it off, `Slow.rest` before the next. Server: robots, and `Hit.slow` for people, whose client freezes its own plane. A `Correct` keeps the ice. `PlaneStats.gunRate` x the pellet's rate, `brakeTurn` instead of `Handling.brakeTurn`, `bombBay` = seconds between two puddings.
- `Ballistics.poppers(weapon, position)`: the six ends of a party bomb, the same on both sides. The server sends nothing for them.
- `client/OpProps` (owned by `Things`, as `JobProps`): the mission's targets (group `op`, 301...), key, pilots and egg on a string, Mother Duck, galleon, Rexy, and the mark before every attack. It reads what the header of `Services/Ops` says and `Shared/OpRules`, nothing else. `client/OpModels`: how those stars are built and move, in `KINDS`; better models go in there.
- `client/BigMoments` (called by `OpProps`): what people film: the fort falls in stages, the ball pit runs out down the aisle with the General on a box lid, the whirlpool and his hat, the lamps going out before Rexy wakes. All worked out from the seconds since `stepDone`.
- `shared/Soft.luau` (rounded kit): swaps Roblox's sharp boxes, drums, wedges and small balls for 37 meshes when a map is built (`Soft.folder`). What planes hit is never swapped except boxes, which stay the same box. How round depends on the size and the material (`CUT`): cardboard, stone, wood and metal stay crisp. Opt out: attribute `Sharp`. Meshes: `tools/blender/soft/kit.py`; what a view costs: `tools/blender/soft/rooms.py`; `tests/soft.luau`.
- `shared/Round.luau` (rings, hoses, shades): finds rods in a row that mean a ring, a hose or a curl, and stacked discs that mean a cone or a dome, however they are drawn, and `Soft.folder` puts one smooth mesh there (`Config/Rounds.luau`, slots `soft_round_*`; one mesh serves everything of nearly the same proportions; without a mesh the parts stay). What planes hit stays as an unseen part. A new or changed ring that has no fitting mesh keeps its parts: `lune run tools/harness/dump_rounds.luau build/rounds.json`, `python3 tools/blender/soft/round.py build/rounds.json build/round`, `paste_ids.py --slots build/round/round.txt`, upload `round.glb` (it holds only the new ones). Casts find the same groups themselves (`dump_cast.luau` writes `curves`, `cast.py` draws them round). `Soft.piece(name)` gives one mesh to code that moves it (the drain).
- `shared/Sculpt.luau` (furniture): one baked mesh instead of the many parts of a thing. In a room file: draw the parts, then `k:sculpt(set, piece, at?, { from = mark, keep = names })`. Parts since the mark go, except what glows, is see-through or has a picture; what planes hit stays as an unseen box. Without ids nothing changes. Meshes and pictures: `tools/blender/furniture/<set>.py`, `python3 bake.py <set>`, then `paste_ids.py --slots`; a new set also goes into `Sculpt.Sets` and `Config/MeshOrder`. `tests/sculpt.luau` checks that solid boxes, lamps and smashables stay.
- **Loading** (`MeshKit.loadServer`, `Config/MeshOrder.luau`): the server fetches 20 meshes at a time, in the order of `MeshOrder`: soft kit and the house, hangar, planes, toys and train, the mission maps, bosses, films. Only the first map is waited for (`MeshOrder.Start`, 6 s for everything together), and only until each mesh has had one answer: one that fails is tried twice more behind the others and serves the next build. A picked mission moves its map to the front (`MeshKit.prefer`), and `Ops` holds the briefing up to `MeshOrder.Mission` seconds for it. `MeshOrder.Furniture` says which hand-made sets a map draws; its casts need exactly those. The parked train is built again when its meshes come late, and so is the house (`Match.renew`, `HouseBuilder.stale`): in the hangar, or in a battle behind the results from the page that shows the hangar, and never while a client says it is in a film or still loading. The menu takes the bench and each plane as soon as their own sets are in (`MeshKit.onReady(fn, sets)`), fetched first (`MeshKit.preload`), in the same frame and place. `tests/mesh_loading.luau`.
- **The loading page** (`src/first/Loading.client.luau` draws it, `client/Fetch.luau` says how far it is, numbers in `Ui.Loading`): stays until the hangar has its meshes, its pictures and your avatar, or for a first flight until the set of the opening film stands; 11 s after the client starts at most (12 if a film hangs). Roblox lights a place only when the camera is there (Studio: 1 s at graphics 21, 4-5 s on Automatic), so the camera stands in the hangar, or at the film's first picture, from the first moment behind the page, and the page waits until it has stood there `Ui.Loading.light` seconds. Attributes of PlayerGui: `UiProgress`, `UiTip`, `UiPicture`, `UiReady`. `PreloadAsync` does nothing for a SurfaceAppearance, so `Fetch.warm(sets)` hangs one thing of every picture before the lens behind something that covers the whole glass: the page, the curtain of a film, the briefing card. `tests/loading.luau`.
- **What need not be drawn** (`client/Lighten.luau`, run by `Quality`, numbers in `Effects.Quality.lighten`): at every level what stands in another room and no opening of `Layout.Openings` shows; on Medium and Low small loose dressing far away and distant lamps; on Low also no "Fine" models, light shafts, Glass or materials on small things, and simple trees. Of the soft light shafts (`SoftLight.beam`) Medium draws the inner two. No more than 8 sheets may lie over each other on any line of sight, or a phone fills the picture again and again: `lune run tools/harness/weigh.luau layers [map]` counts, `tests/lighten.luau` insists. What is needed is worked out once for each 16-stud cell of space, a little each frame for the cell ahead; the next room appears a few parts a frame before you are at its door, and after a jump of the camera all that is in sight is there in the same frame. On High a group goes only after 2 s without need, and small ones never, as switching costs too. In Studio the attribute `NoLighten` = true of workspace shows everything, to compare the frame rate. Only `LocalTransparencyModifier`: a wall you hit is always seen. A new hole in a wall between two rooms must be in `Openings`. A map model that moves needs a `PrimaryPart`. `lune run tools/harness/weigh.luau [map]` counts parts, triangles and kinds per view and level; `tests/lighten.luau`.
- **Casts** (`Config/Casts.luau`, `Sculpt.cast`): shelf goods and room dressing as whole groups. No drawing code: when a map is built, the small parts of the named groups give way to one mesh per entry. Not touched: anything that glows, is see-through, has an attribute or tag, or can be smashed. Solid boxes stay unseen. After moving a prop that is in a cast: `lune run tools/harness/dump_cast.luau build/cast ToyStore Museum Bathroom House`, `python3 bake.py <set>`, `pictures.py --only <skin>`, `paste_ids.py --slots`, upload that set again (otherwise the mesh shows the old place). Casts have no normal picture. A thing that deserves one drawn surface instead of its parts with round edges (swim ring, basin, laundry basket) has a function in `tools/blender/furniture/bespoke.py`.
- **Pictures for phones** (`assets/skins.json`, `tools/blender/pictures.py`): the last step after `bake.py` and before an upload. Sets of one room share a picture (colour 1024 or 2048x1024, roughness and metalness half of that), maps that are practically flat are left out, the UVs in the .glb files move along. After a bake: `python3 tools/blender/pictures.py --only <skin>`, then `paste_ids.py`. After an export of `tools/blender/smooth`: `pictures.py --smooth` (roughness and metalness 512). See it: `BAKED=build/pictures node tools/story/shots.mjs ...`.
- **Team forts** (`MeshKit.SETS`, meshes `tools/blender/furniture/fort.py`): the boxes of `ToyModel`'s `base` become sculpted pieces, one per moving or breaking piece; team colours tint the see-through part of the picture. `tests/forts.luau`.
- Sculpted figures and toys (`tools/blender/smooth`): shapes are distance functions, `build.py <name>` makes few triangles and the four pictures from them, `export.py` the files for upload and `MODELS.txt`, then `paste_ids.py --slots`. **Figures** (`rook`, `maddox`, `hatch`, `young`): `shared/Figures.luau`, one mesh per joint, same joints and poses. **Planes** (`planes.py`): set = plane id, whole or not at all; the picture is see-through where the player's colour shows, so all paints work; decals, hats, propellers, glass stay parts. **Everything else** (`auto.py`; sets `missiles pickups guards rexy tide motherduck keep loot train mission`) is sculpted from the parts it is drawn with: `lune run tools/harness/dump_specs.luau specs.json`, `SMOOTH_SPECS=specs.json`. In the game `MeshKit.build(..., { sculpt = { set, piece, tint } })` puts one mesh where all that moves together was (`MeshKit.cluster`); what glows, is glass or comes with damage stays a part. If you change such a toy's parts, build its set again. Pictures: `lune run tools/harness/dump_smooth.luau out.json <row>`, then `scene.py`; films: `web.py`, `dump_story.luau ... all`, `BAKED=build/furniture:<web folder> node tools/story/shots.mjs`.
- Stickers and patterned paints on the uploaded planes: they are thin parts laid on the measured surface (`Config/Surfaces.luau`, generated: wing patches, the body's radius and shoulders, the nose for shark and flames). After a change to a plane's shape measure again: `lune run tools/harness/dump_places.luau places.json`, `python3 tools/blender/smooth/jets.py ...` for the jets, `python3 tools/blender/smooth/surface.py places.json <build dir> src/shared/Config/Surfaces.luau`, then stylua. `Paints.whole(look)`: outside Battle a bought paint covers the whole plane; teams 1 and 2 keep team colour on wings and tail. `PlaneModel.build(..., { front = true })` turns the wing stickers for a viewer in front (default with `show`). `fine` on a MeshKit list: the roundest shapes of the soft kit. See any combination: `dump_smooth.luau out.json wear:sprout/p_sky/d_smile/h_none/-2/show`, then `scene.py`.
- The limit on the parts of a plane (`PlaneModel.MaxParts`) only takes trim. Everything a player bought is made with `list.bought = true` (hat, sticker, pattern, propeller) and is never left out, on no quality; a plane that wears everything may weigh up to `MostParts`. `tests/models.luau` builds every plane with every paint, sticker and hat and counts.
- A jet with a real player in it has a closed cockpit of parts (`ROOMS` in PlaneModel: tub, sill, seat, hoop, clear dome); a hat that would come through the dome shrinks (`Avatars`, `PlaneModel.HeadRoom`).
- Metal without reflections (graphics levels 1 to 12) is plain white if its picture is bright: `tools/blender/metal.py` darkens it and limits Metalness to 0.6. Last step after any new Color or Metalness of planes, workshop or bosses.
- `client/Controllers/Cutscene` plays the films of `Config/Story` (shots, words, sounds); who acts in them is in `client/Story/*`. In Studio: workspace attribute `Film` = `opening`, `opening 26` or `opening crumbs` jumps there, `FilmStop` = true holds the picture. `tests/story.luau` checks every shot on three screens, `tools/harness/dump_story.luau` + `tools/story/shots.mjs` draw them.
- **Judging light without Studio:** lamps are about ten times as strong in Studio as in `tools/story/shots.mjs`. Put `GAIN=10` before the command to see them as Studio shows them (left out: 1, for shapes and angles only). Measured on 2026-12-30 from a Studio picture of the menu: khaki trousers, colour (118, 100, 70), shown as (172, 145, 124), about 20 studs from the lamps. The old films with it show what the Studio check found: the player's face and white plane burnt out, Maddox and the ship dark. Lamps nearer than about 10 studs may come out too bright, as the falloff of Roblox is not known: aim for light grey on white things there, not for darkness. The menu and the results: `lune run tools/harness/dump_menu.luau out.json home 2 2x1 255,255,255 - 212 talon`, then `GAIN=10 node tools/story/shots.mjs out.json <folder> <node_modules with three>`.
- Map models named in `Ops.Target.model` are hidden or toppled by the client only: a solid part that must open (gate, shutter) is the server's `CanQuery`.
- `Things.way(Things.GOAL)`: the doorway on the way to `MatchState.Op.At`. A new target group needs a line in `Pilot` (`EXTRA`, `STOP`), `Shots` (`ORDER`) and `Missions.Controls` (`lockRank`, `lockLetGo`).
