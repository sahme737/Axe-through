# Operations: the main game (2026-12-28, evening)

Syed, after playing: "game looks great ... besides doing a pvp, we need main stuff to be mission based. where we have to grab and rescue something or destroy a base, defeat an enemy, name it cool missions. where upto 3 people go ... at the end either they succeed or fail the mission. and show who the MVP was". Also: fancy planes "like F15 and B2 bomber" and fancy missiles bought with coins from missions; a full overhaul of the main menu; no more building a plane one piece at a time; more catchy things; rewarding for people with a short attention span. This file wins over MISSIONS.md where they differ. "Smash their base!" 6v6 stays as the second mode, **Battle**.

## 1. Shape (lead's decisions)
- **Operation** = one co-op mission, 3 to 4 minutes, 1 to 3 people. Robots fill the squad to 3 and leave when a person comes. People and wingmen are always team 1 (Red), the enemy is team 2, led by one funny villain with a name, a face and lines.
- One operation = three short steps, each with ONE plain sentence, one arrow, one number, and a big visible payoff. Verbs: smash, grab and bring home, rescue, guard, chase, defeat a boss. Something changes every 20 to 30 seconds.
- Ends in SUCCESS or MISSION FAILED (time out, squad out of spare planes, or the guarded thing broke). Then: stars (1 to 3), MVP with their real avatar and plane, one honest nice line for everyone, coins counting up, what you can now buy, and one big NEXT MISSION button. A failed mission still pays, says how close it was, and TRY AGAIN is one press.
- Three operations to start with, each on its own map (section 6). Three levels per operation: Easy, Hard, Legend (more enemies, tougher boss, more coins). Easy is meant to be won by a 9-year-old alone.
- Nothing is lost by failing, no energy, no waiting, no paid randomness, no fake urgency, no guilt.

## 2. Servers
- `MatchState.Mode`: "Hangar" (nobody flies, menu), "Op", "Battle". `Config/Places.luau`: `Ops = 0`, `Battle = 0` place ids (0 = not set up). The Ops place will have Max Players 3, so Roblox fills squads by itself; the Battle place 12.
- While ids are 0 or in Studio, one server does both: whoever picks first sets the mode. Others see "Sam is flying OPERATION X, 2 of 3: JOIN", or JOIN BATTLE.
- Picking something else than what the server flies: with ids set, a teleport to a new server with the choice in the teleport data; without, JOIN is offered.
- From PLAY to flying: the briefing (map picture, villain, the three steps, squad) covers the map change, under 8 seconds in all, under 3 when the map already stands.

## 3. Things to buy
- Currency is **Coins** everywhere on screen (field stays `parts`). Planes are bought whole. The piece-by-piece workbench, its remotes and words go; built pieces become coins.
- New planes, toys inspired by famous jets, with our own names and no real markings: `talon` "Talon-15" (twin-tail fighter jet), `manta` "Night Manta" (black flying-wing stealth bomber), `grizzly` "Grizzly" (tank buster, big nose gun), `arrow` "Black Arrow" (long, fastest thing in the house), `saucer` "The Saucer" (a tin UFO, never sold: earned with stars). Jets have glowing engines instead of a propeller.
- Missiles are a loadout slot, `Missile`, bought with coins, one equipped: bottle rocket (free), a swarm, a freezer, a bouncing or cluster party bomb, a rubber duck that quacks on its way, one very big slow one. Different, not simply better.
- First new thing after the first mission, first jet within about 5 missions. Robux prices stay hidden (ids 0).
- In Battle a bought thing is a different style, not more power (the balance test stays). In operations a bit of extra punch is fine.

## 4. Main menu
Full overhaul: your plane, big and real, in a real 3D place in the house, with your avatar; one huge PLAY for the next mission; missions as posters with stars; hangar and missiles one tap away; nothing that looks like a form. Must read as a top Roblox game, not a web page.

## 5. Contract for code
- Service `Ops` (gameplay): runs an operation from `Config/Ops.luau` (designer). `Ops.start(id, level, by)`, `Ops.active`, `Ops.step(dt, now)`, `Ops.down(...)`. `Match` keeps the one loop and asks `Ops` who won; `Jobs`, `Bases`, `Targets`, `Toys`, `Bots` are reused and told what is on. In an op no Battle job, timer or base score runs by itself.
- `MatchState.Op` (Folder) attributes: `Id`, `Level` (1-3), `Step`, `Steps`, `Text` (the one sentence), `Have`, `Need`, `At` (Vector3 the arrow points to, or nil), `EndsAt`, `Lives` (spare planes left for the squad), `Share` (health left of the guarded thing or boss), `ShareKind` ("" | "guard" | "boss"), `Boss` (name).
- `Game` kinds: `Op {state = "brief"|"step"|"stepDone"|"boss"|"line", ...}` (`line` = the villain says something: `text`, `mood`), `OpResults {id, level, success, reason, seconds, stars, wasStars, best, rows, mvp, titles, closeness, rewards, unlocks, nextId}`; `rows` as in `Results`.
- `Action` names: `StartOp {id, level}`, `JoinMode`, `StartBattle`, `BuyPlane {id}`, `BuyMissile {id}`, `Equip {slot = "Missile", id}`. All checked and rate-limited by the server.
- `ProfileView` adds `ops: { [id]: {stars: number, best: number, level: number} }`, `missiles` in `owned`, `equipped.Missile`, `opsWon`, `nextOp`.
- Files: `Config/Ops.luau`, `Kits`, `Combat`, `Flight` numbers: designer. `Services/Ops.luau`, `Match`, `Bots`, `Weapons`, `Jobs`: gameplay. `Profile`, `Kits` service, `Shop`, `Economy`, `Goals`: data. `PlaneModel`, `ToyModel`, boss and missile models: graphics. Menu, hangar, briefing, op results: ui. Bosses' movement drawn by `Things`/`JobProps`: client. As in TECH.md, edit only your own files.

## 6. Three operations, three new maps
Syed (8:55 PM): "build out 3 different missions and maps. build it very high quality like our current map is." Each map is its own place with its own light, colours and story, as detailed as the house (docs/LOOK.md rules hold: no Fabric, no slop, every shelf has a story). The house stays the Battle map. The villain is **General Crumbs**, a pompous wind-up toy general who wants all toys to be tidy and boring. Bright, funny, bloodless; toys pop and tumble.

**1. OPERATION TOY STORM. Map `toystore`: a toy shop at night.** Aisles as canyons, glowing shop sign and rainy city lights through the front window, model railway shelf, ball pit, claw machine, giant teddy wall, till, stock room behind a half open roller shutter. *Destroy a base.*
 1. "Smash the 3 searchlights" (toy towers on shelf tops). 2. "Grab the shutter key and bring it to the lock": the shutter rattles up and opens the stock room. 3. "Blow up Fort Crumbs": a cardboard-and-brick fortress of stacked boxes with three weak spots (turrets, gate, core) that open one after another; at the end it collapses and the ball pit net bursts: thousands of colours.

**2. OPERATION RUBBER DUCK. Map `bathroom`: a flooded bathroom, morning sun, steam and soap bubbles.** Water 20 studs deep over the floor and a full bath like a harbour, towels as mountains, shower as a waterfall, mirror cabinet, laundry basket cave, toilet with a whirlpool (kept funny and clean). *Rescue.*
 1. "Pop the 4 bath boats". 2. "Free the 3 pilots from the soap bubbles and fly them to the Mother Duck" (a huge calm rubber duck that quacks and opens its hat). 3. Boss "The Soggy Biscuit", a pirate bath galleon that sails round the tub: cannons, then mast, then hull; at the end somebody pulls the plug and it spins down the drain with a glug.

**3. OPERATION BIG BONES. Map `museum`: a natural history museum at night.** Great hall with a T-Rex skeleton under a glass dome and moon, whale hanging from the ceiling, planets room, mummy corner, balconies, gift shop, blue moonlight against warm display lights. *Grab, then defeat a boss.*
 1. "Smash the 4 alarm boxes". 2. "Grab the Golden Egg and carry it to the crane": the enemy wants it back; dropped, it can be picked up again. 3. The T-Rex skeleton wakes up: boss **Rexy**, stomps round the hall, tries to bite, roars bones, chases whoever has hit it last; hit the glowing collar three times over (three phases), then it sits down like a good dog and wags its tail.

Each step ends with something big and visible happening to the map.

## 7. Contract for maps
- One map stands at a time and can change while the server runs. `Shared/Layout` becomes a facade: `Layout.use(id)` fills the same table in place from `Shared/Maps/<Id>.luau` (`House`, `ToyStore`, `Bathroom`, `Museum`), `Layout.map` is the id, `Layout.onChange(fn)` lets modules rebuild what they worked out from it. Nobody keeps a copy of Layout data made at load time.
- `MatchState.Map` (attribute) says which one; `MapReady` (attribute) turns true when `workspace.House` (always that name) is complete, with `MapParts` = how many parts, so the client knows when it has them all.
- `Shared/Maps/<Id>.luau` returns the fields Layout has now: `Bounds, Rooms, Openings, Shelves, Bases, Toys, Smash, Jobs, Secrets, Pickups, Nav, NavIds, Events, Spectate`, `Track = nil` if there is no train, empty tables for what it lacks, plus `Op` (named positions the operation needs), `Boss` (its path), `Mood` (Lighting numbers, below) and `Menu` (camera views). Room ids are unique per map. Rooms 100 to 160 studs high at most; passages at least 40 wide.
- `src/server/Maps/<Id>/init.luau` returns `build(): Folder` with the same rules as the house: `CanQuery` true only on solid things, all anchored, no collisions or touch, at most 8,400 parts and 9,500 instances, `Kit` and `Props` from `server/House` may be used but never changed. Things that move or break in the operation are models with the names listed in the map file (`Op.models`).
- `Mood`: `{ clock, latitude, ambient, outdoor, brightness, exposure, sky, fog, bloom, tint }`. Studio is brighter than our renders are honest about: the house's values (LOOK.md 2.1) are the reference; a night map is lit by many warm and coloured lamps with readable ambient, never dark. Planes must stand out everywhere.
- The menu does not stand in a map: the **Hangar** is a small set built on the client far away (`client/HangarSet.luau`), always there, so maps can change behind it.

## 8. Review changes
(filled in from the gaming and child psychology reviews)
