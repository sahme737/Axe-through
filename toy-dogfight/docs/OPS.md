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
- New planes, toys inspired by famous jets, with our own names and no real markings: `talon` "Talon-7" (twin-tail fighter jet), `manta` "Night Manta" (black flying-wing stealth bomber), `grizzly` "Grizzly" (tank buster, big nose gun), `arrow` "Dark Arrow" (long, fastest thing in the house), `saucer` "The Saucer" (a tin UFO, never sold: earned with stars). Jets have glowing engines instead of a propeller.
- Missiles are a loadout slot, `Missile`, bought with coins, one equipped: bottle rocket (free), a swarm, a freezer, a bouncing or cluster party bomb, a rubber duck that quacks on its way, one very big slow one. Different, not simply better.
- First new thing after the first mission, first jet within about 5 missions. Robux prices stay hidden (ids 0).
- In Battle a bought thing is a different style, not more power (the balance test stays). In operations a bit of extra punch is fine.

## 4. Main menu
Full overhaul: your plane, big and real, in a real 3D place in the house, with your avatar; one huge PLAY for the next mission; missions as posters with stars; hangar and missiles one tap away; nothing that looks like a form. Must read as a top Roblox game, not a web page.

## 5. Contract for code
- Service `Ops` (gameplay): runs an operation from `Config/Ops.luau` (designer). `Ops.start(id, level, by)`, `Ops.active`, `Ops.step(dt, now)`, `Ops.down(...)`. `Match` keeps the one loop and asks `Ops` who won; `Jobs`, `Bases`, `Targets`, `Toys`, `Bots` are reused and told what is on. In an op no Battle job, timer or base score runs by itself.
- `MatchState.Op` (Folder) attributes: `Id`, `Level` (1-3), `Step`, `Steps`, `Text` (the one sentence), `Have`, `Need`, `At` (Vector3 the arrow points to, or nil), `EndsAt`, `Lives` (spare planes left for the squad), `Share` (health left of the guarded thing or boss), `ShareKind` ("" | "hold" | "boss"), `Boss` (name), `Open` (false = the boss's weak point is shut, true = open, nil = no turns in this phase), `OpenAt` (server time of the next change), `Crumbs` (where the General stands). The full list is the header of `Services/Ops.luau`.
- **Turns:** only the target of the phase shuts; turrets, planes and toys always take the whole hit. A hit on something shut still takes 10%, and the shooter's `TargetHit` has `shut = true`: the client answers with a dull ping and "CRACK IT!". Every phase starts open. Shut lasts `rhythm.shut` (4 s); every hit of a person takes `Rules.crack` (0.25 s) off, never below `Rules.shutLeast` (2.6 s), so it always gets its attacks in. `OpenAt` moves with it.
- **Approach:** a new phase that opens and shuts waits for you: its open time (8 to 9 s) runs from the first hit of a person, or after `Rules.approach` (6 s). `OpenAt` says the latest moment and jumps forward with that hit.
- **Piece:** at half its health every target loses a small piece, once: `Op {state = "chunk", n, pos, small = true}`. Batteries fall only from what a boss phase opens and shuts. It is a piece that flies off; the model itself does not change.
- **Mercy** (`Ops.Mercy`, Easy only, never announced): 12 s without a hit of a person on what there is to hit, and the targets are hit in a ring 40% wider, with 40% more aim help, until the next hit. Attribute `Mercy` = 1.4 or nil. While it is on, wingmen may finish the last bit, if a person has hit something in this step.
- **Easier on Easy:** `Target.easy = {health, radius}` takes the place of both on level 1 (turrets, core, mast, hull, collars). `OpRules.grow` does it on server and client; what is drawn stays the same size.
- **Chunk:** when it has lost `most` in one opening, `Op {state = "chunk", n, pos, left}`: a big piece flies off target `n`, a bundle of 3 batteries falls, it snaps shut. `left` = share of the boss's health.
- **Twists:** `MatchState.Op.Twist` = `nil` or an id, set before `Op {state = "brief", twist}` and also in `OpResults.twist`. The words are in `Config.Ops.Twists` (`id`, `name`, `text`), or `Twist.get(id)` of `Shared/Twist`. Show name and text in the briefing, no odds, no timer. The table is in section 9.
- **Guarding:** `Op {state = "hold", text, name, seconds, at}` as it begins, then `ShareKind = "hold"` with `Share` from 0 to 1. People who join late read the attributes. It ends by itself; planes shot down make it quicker.
- **The tail:** `Op {state = "attack", kind = "sweep", range, radius, low, high}` hits everybody within `range` who is not in front of him, between `low` and `high` above the floor.
- `Game` kinds: `Op {state = "brief"|"step"|"stepDone"|"boss"|"line", ...}` (`line` = the villain says something: `text`, `mood`), `OpResults {id, level, success, reason, seconds, stars, wasStars, best, rows, mvp, titles, closeness, rewards, unlocks, nextId}`; `rows` as in `Results`.
- `Action` names: `StartOp {id, level}`, `JoinMode`, `StartBattle`, `BuyPlane {id}`, `BuyMissile {id}`, `Equip {slot = "Missile", id}`. All checked and rate-limited by the server.
- `ProfileView` adds `ops: { [id]: {stars: number, best: number, level: number} }`, `missiles` in `owned`, `equipped.Missile`, `opsWon`, `nextOp`.
- **Results:** those who flew choose what comes next. Somebody who presses or joins during the results gets a seat and flies along; their own wish counts once the crew has left, or has done nothing for 20 s.
- **Other servers:** `StartOp` and `StartBattle` may answer `away = true`. `Travel {away = true, text}`: it failed and is tried once more; `away = false`: they stay, show `text`. `Arrived {mode}`: came with a wish and is seated. A wish waits until the save has loaded. A Battle server always goes back to Battle.
- **Idle:** nothing pressed for 75 s: a `Notice`; 90 s: the seat goes (`Config.Match.Seating`; 240 s while their client shows a film or has no map yet).
- Files: `Config/Ops.luau`, `Kits`, `Combat`, `Flight` numbers: designer. `Services/Ops.luau`, `Match`, `Bots`, `Weapons`, `Jobs`: gameplay. `Profile`, `Kits` service, `Shop`, `Economy`, `Goals`: data. `PlaneModel`, `ToyModel`, boss and missile models: graphics. Menu, hangar, briefing, op results: ui. Bosses' movement drawn by `Things`/`JobProps`: client. As in TECH.md, edit only your own files.

### Saving side (built; these are the exact calls)
- `Profile.finishOp(player, {id, level, success, stars, seconds, step, closeness (0-1, whole mission), mvp, score, planeId, eligible, airtime, golden, story})` once per person -> `{rewards, unlocks (kind op|level|plane|look|afford), wasStars, best, newBest, newStars, nextId, nextLevel}`. `MatchId` must change for every mission, also on TRY AGAIN. `Phase` is "Playing" in missions.
- `Profile.opOpen(player, id, level)` -> ok, reason. `Profile.opHelp(player, id, level)` -> fails in a row, furthest step. In flight an op pays nothing; the end pays, the golden toy too (`golden` = it was found while they were in the squad). A fail pays in full from `Ops.Pay.fullFrom` seconds flown (`airtime`), before that by its square. `story` = joined late and did too little (`Ops.Late`): no coins, but the win counts with one star.
- `Analytics.opStart(id, level, people)`, `Analytics.opStep(id, level, step)` once per squad. `Kits.equipped(player).Missile` and `.Hat` are copied to the slot.
- Actions: `BuyPlane {id}`, `BuyMissile {id}` -> `{id, parts}`, then `Equip {slot, id}`; `TryPlane {planeId}` lends any priced plane for one whole mission or battle, once a day for each plane; `ClaimDaily` is a flat 60.
- View: `ops[id] = {stars, best, level, byLevel, fails}`, `opsWon`, `opStars`, `nextOp`, `nextLevel`. Gone: `kits, testFlights, streak, dailyDay, firstWinReady, weekResetAt`. The free plane of the day goes too (TRY covers it); free picks stay. Weekly goals and MVP coins are gone everywhere.

## 6. Three operations, three new maps
*Step order of 2 and 3: section 8, gaming review 1, and `Config/Ops`.*
Syed (8:55 PM): "build out 3 different missions and maps. build it very high quality like our current map is." Each map is its own place with its own light, colours and story, as detailed as the house (docs/LOOK.md rules hold: no Fabric, no slop, every shelf has a story). The house stays the Battle map. The villain is **General Crumbs**, a pompous wind-up toy general who wants all toys to be tidy and boring. Bright, funny, bloodless; toys pop and tumble.

**1. OPERATION TOY RAID. Map `toystore`: a toy shop at night.** Aisles as canyons, glowing shop sign and rainy city lights through the front window, model railway shelf, ball pit, claw machine, giant teddy wall, till, stock room behind a half open roller shutter. *Destroy a base.*
 1. "Smash the 3 searchlights" (toy towers on shelf tops). 2. "Grab the shutter key and bring it to the lock": the shutter rattles up and opens the stock room. 3. "Blow up Fort Crumbs": a cardboard-and-brick fortress of stacked boxes with three weak spots (turrets, gate, core) that open one after another; at the end it collapses and the ball pit net bursts: thousands of colours.

**2. OPERATION RUBBER DUCK. Map `bathroom`: a flooded bathroom, morning sun, steam and soap bubbles.** Water 20 studs deep over the floor and a full bath like a harbour, towels as mountains, shower as a waterfall, mirror cabinet, laundry basket cave, toilet with a whirlpool (kept funny and clean). *Rescue.*
 1. "Pop the 4 bath boats". 2. "Free the 3 pilots from the soap bubbles and fly them to the Mother Duck" (a huge calm rubber duck that quacks and opens its hat). 3. Boss "The Soggy Biscuit", a pirate bath galleon that sails round the tub: cannons, then mast, then hull; at the end somebody pulls the plug and it spins down the drain with a glug.

**3. OPERATION BIG BONES. Map `museum`: a natural history museum at night.** Great hall with a T-Rex skeleton under a glass dome and moon, whale hanging from the ceiling, planets room, mummy corner, balconies, gift shop, blue moonlight against warm display lights. *Grab, then defeat a boss.*
 1. "Smash the 4 alarm boxes". 2. "Grab the Golden Egg and carry it to the crane": the enemy wants it back; dropped, it can be picked up again. 3. The T-Rex skeleton wakes up: boss **Rexy**, stomps round the hall, tries to bite, roars bones, chases whoever has hit it last; hit the glowing collar three times over (three phases), then it sits down like a good dog and wags its tail.

Each step ends with something big and visible happening to the map.

### Places every operation map must name (designer; builders pick the numbers)
In `Shared/Maps/<Id>.luau`. **Every `Op` value is a list `{ Vector3 }`, also when it holds one**, in the order given. A point is the middle of the thing. "Free r" = clear of solid parts for that radius, except the thing's own model. Everything a plane shoots or touches must be seen from at least two sides, and reached with 60 clear studs to fly in and out.

| Map | `Op` key | How many | What, and what it needs |
|---|---|---|---|
| all | `start` | 1 | The middle of the squad's launch place; the 6 or more `Shelves` of that room are within 60 of it, facing the first step |
| all | `enemies` | 6 | In the air, free 12, where enemy planes appear: spread over the map, out of sight of `start`, at least 120 from it |
| all | `crumbs` | 1 | Where General Crumbs stands and shouts: high, easy to see, never in the line of fire. Free 6 |
| all | `finish` | 1 | Where the closing camera looks: the biggest payoff of the map |
| all | `golden` | 6 or more | Hiding places of the golden toy (one a mission): free 12, off the direct way, seen from one side at least, half of them within 60 of a step's place |
| `ToyStore` | `tower` | 1 | First flight: a tower of blocks 3 s straight ahead of `start` (110 to 130), before the first searchlight. It bursts when flown through; its model `BlockTower` is not solid |
| | `tv` | 1 | Shop television with Crumbs on it, seen from between `tower` and the first light. Part `Screen` in model `ShopTv` |
| | `lights` | 3 | Searchlight heads on shelf tops, hit radius 8. In order: the first 60 to 100 past `tower`, room to topple like a tree; the second stands beside the claw machine and falls into it; the third is seen together with the shop sign. 100 to 180 apart |
| | `key` | 1 | Where it hangs, free 14 and 60 clear above (it comes down on a parachute), 120 to 220 from the lock |
| | `lock` | 1 | The big keyhole beside the shutter: carried within 25 it counts, so free 25 in front |
| | `shutter` | 1 | Middle of the closed shutter; its hole at least 60 wide, 45 high |
| | `turrets` | 3 | On the fort, hit radius 8 |
| | `gate` | 1 | Fort gate, hit radius 12, seen from the shutter |
| | `core` | 1 | Behind the gate, hit radius 14, planes can fly past or over it: 40 clear on two sides |
| | `net` | 1 | Middle of the ball pit net |
| `Bathroom` | `boats` | 8 or more | Closed loop on the flood water (y = water surface), free 8. Four boats sail it evenly spaced |
| | `bubbles` | 3 | **Step 1 now.** In the air, free 14 (bubble radius 9), 90 to 200 from the duck. The first 90 to 130 from `start` in plain sight, the last in the basket cave or shower |
| | `duck` | 1 | The Mother Duck's open hat: carried within 30 it counts |
| | `plug` | 1 | The bath plug and the whirl over it |
| | `chain` | 1 | Middle of the ring on the plug chain: 28 across inside, free 14, somebody flies through it at the end |
| `Museum` | `alarms` | 4 | **Step 2 now.** Alarm boxes, hit radius 8, one per area; the first near the crane, the last in the great hall, where Rexy wakes |
| | `egg` | 1 | **Step 1 now.** On its stand, 90 to 140 from `start` in plain sight, 150 to 260 from the crane. The glass is shot off first |
| | `crane` | 1 | The crane's basket: within 25 it counts |
| | `sleep` | 1 | On the floor under the middle of the T-Rex's hips, where it stands asleep |
| | `sit` | 1 | On the floor, where it sits down at the end: its loop's nearest point, seen from `finish`; the pillar his tail knocks over (`TailPillar`) within 30 of it |

**`Boss = { path = { Vector3 }, clear = number }`**: a closed loop (the last point joins the first), 8 to 24 points, 15 to 50 apart, no corner sharper than 60 degrees. `ToyStore`: `nil`, the fort stands still. `Bathroom`: on the bath's water, clear 18 to the sides and 55 up, loop 250 to 450 long (the bath must be that big: at least 200 x 90 inside). `Museum`: on the floor of the great hall, clear 24 to the sides and 60 up, loop 300 to 500 long, passing `sleep` and `sit`. Planes need 50 clear all round a boss.

**`Op.models = { [name] = "ModelName" }`** is the one entry of `Op` that is not a list. Each is a Model in the map folder with a PrimaryPart; numbered ones end in 1, 2, 3 in the order of their list. "Goes" = the client hides it or moves it, so nothing else hangs on it.

| Map | Models the builder makes | Made by graphics, not by the map (leave the place empty) |
|---|---|---|
| `ToyStore` | `Searchlight1-3` (part `Head` turns; topples), `ShutterLock`, `Shutter` (goes up; solid until then, and Nav links through it are listed in `Op.gated`), `FortTurret1-3`, `FortGate`, `FortCore`, `FortShell` (everything else of the fort, comes down), `PitNet`, `BlockTower`, `ShopTv`, `ShopSign` (dark until step 1 is done), `ClawMachine` | Key, General Crumbs |
| `Bathroom` | `BathPlug`, `PlugChain`, `BathWater`, `FloodWater`, `Shower` | Mother Duck, boats, bubbles with pilots, the galleon |
| `Museum` | `Alarm1-4` (part `Lamp` blinks), `EggGlass` (pops when shot), `TailPillar`, `Crane` (part `Hook` lifts), `RexyStand` (rope and sign) | Egg, Rexy asleep and awake |

`Op.gated = { { fromNavName, toNavName } }`: Nav links that are shut until the shutter is up (`ToyStore` only). Guards: 4 to 8 `Toys` of kind `gun` and `tank` (lanes) near the later steps, never within 100 of `start`; 15 to 28 `Smash`; 4 to 6 `Pickups`, kinds `glue` and `rocket`. Flying time matters more than size: from `start` to the first target 3 s, between any two places in one step 3 to 6 s, at 40 studs a second.

## 7. Contract for maps
- One map stands at a time and can change while the server runs. `Shared/Layout` becomes a facade: `Layout.use(id)` fills the same table in place from `Shared/Maps/<Id>.luau` (`House`, `ToyStore`, `Bathroom`, `Museum`), `Layout.map` is the id, `Layout.onChange(fn)` lets modules rebuild what they worked out from it. Nobody keeps a copy of Layout data made at load time.
- `MatchState.Map` (attribute) says which one; `MapReady` (attribute) turns true when `workspace.House` (always that name) is complete, with `MapParts` = how many parts, so the client knows when it has them all.
- `Shared/Maps/<Id>.luau` returns the fields Layout has now: `Bounds, Rooms, Openings, Shelves, Bases, Toys, Smash, Jobs, Secrets, Pickups, Nav, NavIds, Events, Spectate`, `Track = nil` if there is no train, empty tables for what it lacks, plus `Op` (named positions the operation needs), `Boss` (its path), `Mood` (Lighting numbers, below) and `Menu` (camera views). Room ids are unique per map. Rooms 100 to 160 studs high at most; passages at least 40 wide.
- `src/server/Maps/<Id>/init.luau` returns `build(): Folder` with the same rules as the house: `CanQuery` true only on solid things, all anchored, no collisions or touch, at most 8,400 parts and 9,500 instances, `Kit` and `Props` from `server/House` may be used but never changed. Things that move or break in the operation are models with the names listed in the map file (`Op.models`).
- `Mood`: `{ clock, latitude, ambient, outdoor, brightness, exposure, sky, fog, bloom, tint }`. Studio is brighter than our renders are honest about: the house's values (LOOK.md 2.1) are the reference; a night map is lit by many warm and coloured lamps with readable ambient, never dark. Planes must stand out everywhere.
- The menu does not stand in a map: the **Hangar** is a small set built on the client far away (`client/HangarSet.luau`), always there, so maps can change behind it.

## 8. Review changes
### From the child psychology review (decided by the lead: all of these are in)
1. **Spare planes:** Easy never fails from lost planes, only from time or the guarded thing. Hard and Legend: each player has their own number.
2. **Help that starts by itself:** 20 s without progress: the arrow pulses and a wingman shows the way; 40 s: the target weakens. After one fail on Easy: 30 s more; after two: start at the last step reached. Said kindly ("Help is here!"), never "easy mode"; full stars stay possible.
3. **Pace:** first hit within 10 s, first smash within 25 s. Steps 45 to 75 s, boss up to 90 s.
4. **Words:** at most 6 per instruction, 8 per villain line, reading age 7, an icon for each step; villain lines never overlap an instruction. A test counts them.
5. **Results in three beats, 10 s or less:** outcome (what you did, how close, one tip), MVP 3 s then an equal card with one true title for each, coins and ONE next goal ("Talon-7: 2 more missions", always true). At most 25 words visible at once. Nothing starts by itself: NEXT, TRY AGAIN and HOME wait for a press. After every third mission one calm line: "Great flying! All saved."
6. **MVP** counts carrying, guarding and helping as well as damage. Robots never win it and never take the last hit. It pays no extra coins. No table of worst numbers, never who used up the planes.
7. **Failing pays at least 60%** of a win for the same steps. The villain is relieved, he never mocks.
8. **First missile after mission 1, win or fail; first jet by mission 5 even with two fails.**
9. **No streaks:** the rising 7-day streak, "First win today" and the FLY AGAIN countdown go. A flat welcome gift that is the same after a day or a month. At most three goals, never shown as missed.
10. **Surprises are free and unannounced:** a golden toy, a villain accident, a hidden room. No odds, no "almost won", nothing on offer after a fail.
11. Four picture calls instead of chat: Help! Follow me! Nice! Thanks!
12. Rexy leaves a person alone after 8 s and an escape arrow always shows.

### From the gaming review (decided: these are in)
1. **Three different openings.** Toy Raid: smash searchlights. **Rubber Duck: 1. free the 3 pilots and bring them to the Mother Duck** (freed pilots hang on a string behind your plane, one trip can bring all; the bath boats shoot soap), **2. pop the 4 bath boats, 3. the galleon.** **Big Bones: 1. grab the Golden Egg and carry it to the crane (taking it sets off the alarm), 2. smash the 4 alarm boxes, 3. Rexy wakes.** This replaces the order in section 6.
2. Carriers keep guns and boost. A dropped thing waits 15 s where it fell.
3. **Easy at time zero:** 30 s of overtime with one more wingman, once; then it is a failure like any other.
4. **First visit: no menu.** A new player flies at once in the toy store, "Drag to steer": 3 s block tower to fly through that bursts; 8 s Crumbs on a shop television "WHO is making that MESS?"; 14 s first searchlight topples like a tree; 25 s two slow robots cross in front; 40 s the second light falls into the claw machine, batteries, POWER UP; 55 s first free missile with the target locked; 70 s third light, the shop sign flickers on, STEP 1 DONE!; 80 s the key comes down on a parachute. The menu is first seen after that mission. The server's first map is therefore `toystore`. The old tutorial goes.
5. Briefing: none on the first flight, 3 s and skippable later (longer only while the map is still coming).
6. Only Coins and Stars show before 5 missions; weekly goals, mastery and medals wait.
7. **End screen, 12 s, NEXT works from second 3, a tap skips ahead:** 0-2 the world celebrates, MISSION COMPLETE!; 2-4 stars slam in (finished; quick; nobody lost a plane, on Easy: found the golden toy); 4-6 MVP standing on the wing (alone: YOUR BEST MOMENT); 6-8 one true compliment each; 8-10 coins fly into a picture of the next plane; 10-12 what you can get now, NEXT MISSION. Failed: "Rexy had 12% left!", coins, TRY AGAIN in one press with the same squad.
8. **Money:** first mission 200 coins, first missile (the duck) 150, later missions 220 to 280, Talon-7 1,000.
9. **Catchy things:** the duck missile leaves a tiny duck sitting on what it hit; Crumbs comments on what happens (three crashes, boss at 10%, long idle); rescued toys stay in your hangar and wave; TRY any locked plane free for one mission step or 30 s; one golden toy hidden per map, new spot each run, +50 coins; squad finisher TRIPLE POP! (three people or wingmen hit the boss within 2 s); funny hats for planes from stars (teacup, traffic cone, more); a HIDE BUTTONS button for filming; in the menu a WANTED poster of Crumbs you can throw a pie at.
10. **The three moments people film**, all drawn by the client, no physics:
    - Toy Raid: Fort Crumbs falls, half speed for 1 s, the ball pit net bursts, balls pour down the aisle towards you, Crumbs surfs past on a box lid; the balls stay on the floor through the end screen.
    - Rubber Duck: somebody flies through the ring on the plug chain; the ship spins faster, everyone is tugged round harmlessly, silence, one glug, the hat floats up.
    - Big Bones: lights die one by one, two eyes glow, the roar shakes the camera. At the end he sits, wags, his tail knocks over a pillar, and you may land on his head.
11. Menu: your plane fills 40% of the screen with its engine running, a tap makes it do a trick; the next plane stands half lit behind it with the coins still needed; JOIN shows the friend's face; at most four buttons (Hangar, Missiles, Friends, Battle) and a small gear.
12. If a map takes over 8 s on a phone, let people fly while its far half is still coming (measure first).

## 9. Numbers: what they are and why (designer)
Everything is in `Config/Ops`, `Kits`, `Combat`, `Flight`; this is only the reasoning. No child has played any of it yet: times are from robots.

**Length.** Measured on the real server through the remotes (test pilots of `tests/lib/ace.luau`; seconds flown, payoffs add 14 to 18):

| Easy, one person + 2 wingmen | Perfect aim | Clumsy (9 degrees off, fires 40% of the time, no boost) | Boss, clumsy |
|---|---|---|---|
| Toy Raid | 82 to 122 | 114 to 188 | 60 to 122 |
| Rubber Duck | 102 to 121 | 127 to 234 | 53 to 115 |
| Big Bones | 85 to 125 | 129 to 182 | 54 to 86 |

Neither pilot dodges, rolls or shoots at planes, so these are the slow end. On Hard the perfect one takes 126 to 181 s and loses 2 to 5 planes; the clumsy one mostly fails: Hard is for people who dodge. Limit on Easy 5 minutes, then overtime; "quick" is 175 s, between the two pilots.

**Where the time comes from: things happening, not health.** Health alone cannot do it: a perfect pilot does 80 a second, a clumsy one 15.
1. **Bosses take turns** (`Phase.rhythm`). Every phase starts open, 8 to 9 s: he is out of breath, no attacks, shoot! Then shut for 4 s, or less if you keep hitting (CRACK IT!, at least 2.6 s): he attacks, hits do 10%. A chunk flies off and he snaps shut as soon as he has lost `most` of the phase's health, so the best pilot needs two or three turns a phase too. Used by gate, core, mast, hull and all three collars. Turrets and cannons are always open: three moving targets are enough.
2. **Guard it** (`Step.hold`). What you brought needs 15 to 25 s to work (shutter, Mother Duck, crane) while enemy planes come. A bar fills up; every plane shot down saves 4 s; nobody can fail it.
3. **New planes with every phase** (`Wave.phase`), not by the clock. In phases 2 and 3 of every boss also two **baits**: they fly in front of you and never shoot. They do not count against `Levels.enemies` (Easy 3); 6 enemy planes at once at most.
4. **Twists** (`Ops.Twists`). Whoever starts a mission they have won before on that level gets one, from a shuffled bag of their own: all five before one comes again. Stars, time and pay stay as they are.

| `Twist` | Name | Line | What it does |
|---|---|---|---|
| `rockets` | ROCKET PARTY | Missiles come back at once! | the next missile after 3 s |
| `ducks` | QUACK ATTACK | Every missile is a duck! | everybody fires ducks, robots carry one too |
| `turbo` | TURBO | Your boost never runs out! | the squad's tank stays full |
| `tiny` | TINY PLANES | Twice the planes, half the size! | up to 6 at once, drawn half as big, hit size 75%, half the health and damage |
| `gold` | GOLD RUSH | Find 3 golden toys! | `Golden`, `Golden2`, `Golden3`; 20 coins each at the end, in place of the usual 50 for one |

**Rexy's attacks reach people where they fly** (his collar is at 38): `tail`, everybody beside and behind him from 14 to 62 above the floor within 66; `bite`, a lunge of 70 studs to where you would be if you just flew on; `bones`, three at a time to 170; the stomp now reaches 30 high. Each is announced 1.1 to 1.4 s before (x 1.3 on Easy). A pilot who never dodges is hit by about one in seven.

**Closeness** (0 to 1, for fail coins and "Rexy had 12% left!") covers the whole mission: `Ops.Closeness` weights 25, 25, 50% by step.

**Coins.** Win = (140 / 210 / 300 + 10 a star, + 40 / 60 / 100 the first time on this level, + 10 for each star not had before) x 1, 1.1, 1.2 for operation 1, 2, 3, to the nearest 5. Easy, first time: 200, 220, 240 with one star; 240, 265, 290 with three. A repeat: 85% of the base + 10 a star.

| | Coins | First two things |
|---|---|---|
| Operation 1, won or not | 150 to 200 | Quackers (150) at once |
| Third mission flown, won or not | + 375 | Talon-7 (1,000) |
| Any two of the first five lost, one star in the rest | 1,225 at least, 1,150 needed | the jet by mission 5 in all ten cases |
| No fails, one star each | 1,035 for the three missions, + about 125 (first flight, levels, medals), 1,150 needed | the jet after mission 3, about minute 16 |

**Shop, in the order of price.** Quackers 150, bees 400, Dart 450, Bumble 450, lolly 700, Talon-7 1,000, Loop 1,100, party bomb 1,200, Grizzly 1,500, Comet 1,800, pickle 2,000, Night Manta 2,400, Puddle 2,800, Dark Arrow 3,500 = 19,450. 42 looks = 52,200. By stars: hats at 2, 4, 6, 9, 12, 18, 22, 27; The Saucer at 15.

**How long** (simulated, 5.25 minutes a mission with the screens round it, a little more since the bosses take turns, about 255 coins a mission with goals, gift, levels and a golden toy now and then):

| Player | All planes and missiles | Everything | Longest wait while planes are left |
|---|---|---|---|
| good | 69 missions, 6 h | 263 missions, 23 h | 2 missions |
| average | 71 missions, 6 h | 280 missions, 25 h | 2 missions |
| weak | 69 missions, 6 h | 285 missions, 25 h | 2 missions |

"New" = a thing bought, a new star or a level. After all planes are bought only the dear looks are left, and up to 13 missions can pass between two new things: that is where operation 4, new hats and new missiles must come in. The three daily goals and mastery (not counted here) fill part of it.

**New planes against the old six, guns only** (`tools/balance.luau duel`, regular robots, 336 duels each): Talon-7 45%, Night Manta 46%, Grizzly 57% (then made 2% weaker), Dark Arrow 44%, The Saucer 47%. The signatures of Manta and Saucer are not in these numbers, because robots do not know them; Grizzly's half rate was imitated with half damage.

**Missiles against the bottle rocket** (70 damage, back in 8 s)

| | Better | Worse |
|---|---|---|
| Quackers | turns twice as tightly, follows for 6 s | 56 studs/s: most boosts outrun it, everybody hears it |
| Angry bees | 5 x 17, some always sting | one roll loses them all, weak on one hit |
| Ice lolly | 40% slower for 2.5 s, back in 7 s | 32 damage |
| Party bomb | 45 + up to 27, six pops for forts and bosses | does not home |
| The Big Pickle | 95 and a 28-stud burst | 44 studs/s and hardly turns: only hits who is not looking; back in 12 s |

## 10. The story and its cutscenes (Syed, 9:27 PM)
Syed: "we add a slight cutscene outlining what the purpose of the mission is and how it came about ... we are all enjoying a quiet evening in the house with our character faces. We get sneak attacked by them. Some of our allies fall. We need to take revenge by destroying their base. Seems like a fun edgy twist with a bit of comedy since its all inside a house."
- **Opening, "The Quiet Evening" (**30 s**: Syed, 9:28 PM, 10 to 15 s is not enough to lay the groundwork; about 9 s of peace, 12 s of attack, 9 s of Crumbs and take-off; once, before the first flight; replays from settings):** golden evening in the house's living room. The player's real avatar and the squad's avatars (or named robot pilots) as minis on the sofa arm: one stirs a teacup bigger than they are, one fishes in the goldfish bowl, a radio plays. The teacup starts to tremble, rings in the tea. Engines. General Crumbs' squadron bursts through the curtains; a runway of dominoes falls, the tea goes up like a geyser. Two allies scramble, are hit, float down on parachutes and are carried off in a jam jar. Crumbs, on the mantelpiece, with the Golden Egg under his arm: "This house is MINE now." Your avatar puts the helmet on, visor down, engine starts: cut straight into flight. Edgy and funny, nobody is hurt: planes break, people parachute, get caught.
- **Before each mission (about 20 s, once per mission, then a 3 s version):** Toy Raid: a torn shop receipt in the wreck, the shop at night, searchlights, the fort, "He launches again at dawn". Rubber Duck: the jam jar friends on the galleon's plank, Crumbs in a bathrobe. Big Bones: Crumbs puts the Golden Egg in a museum display, behind him the T-Rex skeleton; an eye socket glints. After the third win: 10 s epilogue, back on the sofa, tea again, Crumbs behind bars of a hamster cage; far away a music box starts to play.
- Rules: SKIP from the first second (one tap, any person skips only for themselves; from second 3 the button says FLY NOW, and the trail ends by itself once the map is there, after 3 s at the earliest), 6 words per line and at most 5 lines, always understandable without reading, film bars are not used (they cover phones), real film cuts: 8 to 10 shots in the opening, 5 to 7 before a mission, slow push-ins, one shake. It runs on the client while the map loads. In a squad all three real avatars appear. Look: cinematic light, not cartoon (Syed: "very kiddish" about the first menu).
- Built as data in `Config/Story.luau` (shots, camera, actors, moves, lines), played by `client/Controllers/Cutscene.luau`. `ProfileView.settings.seen` (or a field of the data owner's choice) remembers what was seen. With `Map` = house the opening plays in the real living room.
