# Axe Through (Roblox)

A Roblox rebuild of **Axe Through**: spinning axes orbit you, you chop through zone after zone of thorny plants, level up for more axes, bank Wins back at the hub, buy better axes, trails and auras, and rebirth for permanent power.

Everything (the map, models, UI and effects) is built from code, so the place works without any uploaded assets.

## Run it

1. Install [Rokit](https://github.com/rojo-rbx/rokit), then run `rokit install` in this folder (installs Rojo, Selene, StyLua).
2. Install the Rojo plugin in Roblox Studio.
3. `rojo serve`, open an empty Baseplate in Studio, **delete the Baseplate part**, and click **Connect** in the Rojo plugin.
4. Press **Play**.
   - To test saving, publish the place and enable **Game Settings > Security > Enable Studio Access to API Services**. Without it, the game runs but doesn't save.

Or build a place file: `rojo build -o AxeThrough.rbxl`. CI also builds one and attaches it to each run.

## Controls

- Move: WASD / thumbstick. Walk into the plants: anything inside your axe ring gets chopped.
- Camera: right-drag (or one-finger drag on mobile) or Q / E to turn, mouse wheel or pinch to zoom.
- Walk back into the hub to bank your Wins.
- Step on an axe pad to buy or equip it. Trails, Aura and Rebirth are the buttons on the left.
- The gear (top-right) turns the floating numbers on or off.
- **THROW**: the axe button next to jump (touch), F (keyboard) or X (gamepad) flings your axes at the nearest monster.

## Layout

```
src/shared/      Config (all numbers and colours), Formulas (pure maths), Models (part-built models), Net (remote names),
                 IntroMath (easing and beat-grid helpers for the intro)
src/server/      init.server.luau boots: World (map + plant grid + golden plants), PlayerData (DataStore), Chop (damage loop),
                 Shop (pads, trails, auras, rebirth), Cosmetics (trail + aura on characters),
                 Leaderboards (global boards + leaderstats), Badges, Daily (daily reward),
                 Monetization (passes, Wins pack, receipts), Analytics (funnel + economy events),
                 Rewards (crits, gems, chests, boosts, combo bonuses), Rush (server board, crown, Golden Rush race),
,
                 Quests (quick quests), Gifts (free gift timer), FieldClear (whole-zone clears and stars),
                 Travel (launch pads home and out)
src/client/      init.client.luau boots: Hud (HUD, banners, menus, pad labels), Juice (combo counter, gems, chests,
                 boost timers), Race (server board, Golden Rush countdown and results), AxeOrbit (spinning axes),
                 Effects (chunks, sparkles, numbers), PlantView (hides chopped plants, HP bars),
                 Audio (Config.Sounds hooks), CameraRig (high-angle follow camera),
                 MonsterView (monster models, tags, stomp rings, boss bar), HealthView (health bar, Bonked, sap),
                 Intro (first-join trailer director) with IntroActors (avatar clone, buddies, boss, trail, aura),
                 Goals (gift pill, quest tracker and panel, field-clear banners, rank tags), Travel (launch pad flights)
docs/            VIDEO_BREAKDOWN.md (what the trailer shows), GRAPHICS_GUIDE.md (how to match the look), reference frames
```

## How it works

- **Server decides everything.** Ten times a second the server finds plants inside each player's axe ring (via a spatial grid) and applies `power x trail x rebirth x axes x spins/sec x time` damage. Clients only draw the axes and effects.
- **3D models**: axes, plants, trees, flowers and grass use generated low-poly meshes (`tools/meshgen`, ids in `Config.Meshes`, setup in `docs/MESHES.md`). With no ids set, everything falls back to the original part-built models.
- **Plants are solid**, so higher-HP zones physically block you until you're strong enough. Plants are never re-parented: each plant's `Body` is an invisible box (`Config.World.PlantCollider`, wider than the plant spacing and taller than a jump) so no zone's art can be stepped over or slipped between; the server flips `Alive`/`Hp` attributes and the Body's `CanCollide`, and each client hides plants and draws HP bars locally, which keeps network traffic low.
- **Anti-farm checks**: chopping pauses for a second if a character moves faster than its walk speed allows, axe pads need you standing on them, and saves use a session lock so a quick server hop can't overwrite newer progress.
- **Wins are pending** while you're in the lane and get banked when you cross back into the hub. Leaving the game banks them too.
- **State reaches the client** through attributes on the Player (`Level`, `Xp`, `Wins`, `AxeCount`, ...), and pop-ups through RemoteEvents in `ReplicatedStorage/Remotes`.
- **Instant rewards** (`Rewards.luau`, `Config.Combo/Crit/Drops/Golden`): each chop tick can crit (x5 damage); broken plants can drop a gem (pending Wins) or, at most every 45 s, a chest (banked Wins, a 30 s 2x Power or 2x Wins boost, or a free trail). Chopping in a row builds a combo; milestones (25, 50, 100...) pay bonus Wins. A couple of plants per zone are golden (x10 XP and Wins); when one breaks another turns golden. Everything is rolled on the server; clients get `Drop`/`Combo` events and the `Combo`, `PowerBoostEnds`, `WinsBoostEnds` attributes and only animate. Nothing random is sold.
- **Competing on a server** (`Rush.luau`, `Config.Rush/ServerBoard`): every player's plants chopped since joining is the `ServerChops` attribute, which the board on the right ranks live; with 2+ players the leader wears a crown. Every ~9 minutes a **Golden Rush** runs (20 s warning, 60 s race): each zone gets 10 golden plants and whoever chops the most wins; top 3 and everyone who scored get Wins scaled to their best zone. Race state is in workspace attributes `RushState`/`RushAt`, scores in the `RushScore` attribute, results via the `Rush` remote.
- **Plant monsters** (`Monsters.luau`, `Health.luau`, `Config.Monsters/Combat`, plan in `docs/PLAN_MONSTERS.md`): from zone 4 each monster zone has 3 roaming minions and a boss in a plant-free den at its centre. Axes hurt them through the normal chop tick, but only if the player has that zone's axe tier equipped or its level (`Config.Monsters.Gates`). HP and rewards are counted in plants of that zone. Everyone with 3%+ of the damage shares the reward (at least half, plus +10% per helper). Monsters fight back with telegraphed bonks and boss stomps (jump to dodge). Health is separate from the Humanoid: it refills after 4 s out of the fight, from sap drops, and faster next to a friend; at 0 you are "Bonked!" back to the zone start with everything kept. Each monster is one invisible server box with attributes; clients build and animate the model (`MonsterModels.luau`, meshes from `tools/meshgen/gen_monsters.py`, ids in `Config.MonsterMeshes`).
- **Monster fights** (`Monsters.luau`, `Throw.luau`, client `Fight.luau` / `MonsterView.luau`, `Config.Fight`, plan in `docs/PLAN_FIGHT.md`): monsters take 1.6x ring damage and get knocked back. Bosses roam their den and pick from three attacks drawn on the ground (Stomp ring: jump; Charge arrow: step aside, then the boss is dizzy; Thorn circles from phase 2: run). At 66% and 33% health a boss staggers (3 s, double damage, Wins for helpers); while down or dizzy, hits from behind do x3. Fight state reaches clients as monster attributes `Attack`, `AttackAt`, `ChargeTo`, `Thorns`, `Charging`, `DizzyUntil`, `StaggerUntil`, `Angry` (times are server time). **THROW** (`Throw` remote, 4 s cooldown, `ThrowReady` player attribute): the server picks the nearest monster the player can hurt in their zone, chops plants along the path with `Chop.strike` and hits the monster after the flight; the ring doesn't chop while the axes are away (`Chop.Throwing`). Every client draws the flight (`AxeOrbit.throw`). **Punchy boss fights** (`Config.Fight.Power/Orb/Grade`, plan in `docs/PLAN_BOSS.md`): ring hits on a monster keep the speed chain climbing (`Chop.keepPower`); each stagger starts the next phase and the boss roars up into it (attributes `Phase`, `RoarUntil`, `Angry`, `Enraged`; phase 3 is faster with more thorns). Power orbs (`Orbs` attribute, `id,x,z;...`) give 5 s of GIANT axes (`Monsters.Giant`, player attribute `GiantUntil`; x2 ring damage and reach in `Chop.ringDamage`). The fight clock starts on the first hit (`FightStart`); on defeat the time is graded from `Config.Fight.Grade` with bonus Wins, sent as extra args of the `defeated` event, and `Fight.luau` plays the K.O. finish and grade card.
- **Zone signs** (name and HP over each zone entrance) are fixed world signs; each client fades them out as the camera gets close (`Config.Ui.ZoneSignFadeNear` / `ZoneSignFadeFar`, in studs) so one never covers the screen or the phone buttons.
- **Monetization** (`Monetization.luau`, `docs/PLAN_M4.md`): passes are checked on join and on purchase and kept as session flags (`HasExtraAxe`, `HasVip`... attributes); products are granted only in `ProcessReceipt` after a save, with a receipt history so retries never double-grant; the ad reward arrives the same way. Premium members get `Config.Premium.WinsMult`. Nothing random is sold.
- **Game feel** (`Config.Juice`): crits shake the camera and freeze your axe ring for a beat, golden plants shake harder, 8+ plants in one tick is a "MEGA CHOP!" with slow-mo debris and an FOV punch, banking flies trophies into a ticking Wins counter, rebirth fires fireworks, axes grow with level (visual only), and the chop sound rises with the combo.
- **First-join intro** (`Intro.luau`, `IntroActors.luau`, `IntroMath.luau`, `Config.Intro`, plan and shot list in `docs/PLAN_INTRO.md`): the first time you join, a ~28 s fly-through of the real world plays, cut to the beat of "Pirate Battle (30)" (`Config.Music.Intro`; 141 BPM, first beat 1.09 s, so every moment is a beat number). It shows a clone of your avatar with its own spinning axes chopping real plants (they pop locally and come back), levelling up, banking at the hub, buying an axe, trails and auras, a team boss fight at the zone-3 gate, rebirth, then the "AXE THROUGH" title, and swoops down to exactly the view the normal camera starts with. While it plays, the HUD, CoreGui, controls, `CameraRig`, your real character and axe ring, the real monsters and the playlist (ducked by `Audio.duckMusic`) are paused or hidden. Skip (top-right, from second 1, or Space / Enter / gamepad B) and death end it the same way, and every one of those comes back. A slow first second turns on lite mode (fewer effects). The server keeps `Profile.IntroSeen` (saved; old saves with progress count as seen) and shows it as the `IntroSeen` attribute. The only remote, `IntroDone(skipped, second)`, can do nothing but set it to true (rate-limited, once), and it logs `IntroDone` / `IntroSkipped` analytics events. In Studio without API access, saves start fresh, so the intro plays on every run.
- **Never a dull minute** (package 1, plan in `docs/PLAN_FUN.md`, numbers checked with `python3 tools/pacing/sim.py`):
  - **Axes** arrive at `Config.AxeMilestones` (16 at most). Past `Config.Orbit.InnerRingAxes` the ring splits: 8 turn close in, the rest sweep the full radius the other way. The server's reach is the full radius either way.
  - **Overkill** (`Config.Overkill`): a plant that one tick of your damage all but breaks from full health is also hit by a shockwave `ExtraRadius` studs past the ring (batch flag 4). Strong players flatten the zones behind them.
  - **Field clears** (`FieldClear.luau`, `Config.FieldClear`): `World.ZoneAlive` counts standing plants per zone. When a zone hits 0, everyone who chopped at least `MinShare` of it inside `Window` seconds is paid (once per `Cooldown` per zone). The first clear of a zone pays more and adds it to `Profile.ZoneStars` (the `ZoneStars` attribute; shown as a star count over every player's head).
  - **Free gifts** (`Gifts.luau`, `Config.Gifts`): timed from when the save loads, per visit. The client counts down to the `GiftReadyAt` attribute (server time) and fires `ClaimGift`; the server checks its own clock.
  - **Quick quests** (`Quests.luau`, `Config.Quests`): `Profile.Quests` always holds `Slots` quests. Other services call `Quests.progress(player, kind, amount, zone?)`; a streak quest counts chops in a row since it arrived and `Quests.reset(player, kind)` zeroes it when the streak breaks; a finished quest is paid at once (Wins and XP in plants of your best zone), replaced by a kind you don't have, and every `ChestEvery`th opens a chest. Clients read the `Quests` attribute (`Kind:Goal:Progress:Zone;...`).
  - **Launch pads** (`Travel.luau`, `Config.Launch`): the pads in the world are only markers. Every 0.15 s the server checks who stands on one (positions from `Formulas.homePadPos` and `Config.Launch.HubPadPosition`), picks the landing spot from the player's own save, fires `Launch` so the client plays the arc, and puts the character at the landing spot when the time is up. `World.Flying` pauses chopping and the movement check, and `Health.shield` stops monster hits for the trip.
  - **Rebirth Rush** (`Config.RebirthRush`): a rebirth starts with a timed Power boost.
  - **Next-step line** under the Wins counter: the next axe and how close you are, or "ready! Head home".
- **Plant Pals** (package 2, plan in `docs/PLAN_PALS.md`, numbers in `Config.Pals`):
  - **Seeds** come from beaten monsters (`SeedChance` per kind; a boss seed is Royal), field clears and some free gifts (`GiftDef.Seed`). `Pals.giveSeed` puts one in `Profile.Seeds` (at most `SeedBag`). A seed's species is its zone's monster (`Formulas.palSpecies`).
  - **Greenhouse** (`World.luau`): the pots are markers, like the launch pads. Every 0.2 s `Pals.luau` checks who stands within `StepRadius` of a pot (`Formulas.palPotPos`) and plants the oldest seed or hatches a grown one. `Profile.Pots[slot]` holds `Species`, `Royal`, `Grow` and `ReadyAt` (`os.time()`, so pots grow offline). Pots past the third open with Pal Book entries (`PotEntries`).
  - **Hatching** rolls the rarity on the server: Common 68%, Rare 23%, Epic 8%, Golden 1%; a Royal seed is Rare 70%, Epic 25%, Golden 5%; after `PityHatches` hatches below Epic the next is Epic at least. `Profile.Pals["species_rarity"]` counts them. A new entry adds `BookXpBonus` XP for good (`Rewards.xpMult`); a repeat pays Wins.
  - **Buddy**: `Profile.EquippedPal` follows the player and multiplies Wins (`Formulas.palWinsMult`, inside `Rewards.winsMult`). The `EquipPal` remote only accepts a pal the player owns.
  - **Client** (`PalView.luau`): reads the `Seeds`, `Pots`, `Pals` and `EquippedPal` attributes and the `Pal` remote. It draws each player's own seedlings in the shared pots, the hatch reveal, one follower per player, and the Pal Book (a ViewportFrame per entry, built only while the book is open). Nothing here is sold.
- Tune anything in `src/shared/Config.luau`: zone count, HP growth, XP curve, axe/trail/aura prices, colours.

## Things only you can switch on

Everything below is wired in code but does nothing until you paste an id into `src/shared/Config.luau`:

- **Badges**: create them on the Creator Dashboard, then fill `Config.Badges` (Zone5, Zone10, FirstRebirth, Rebirth10, FirstAxe, BossSlayer).
- **Game passes**: create them on the Creator Dashboard and paste the ids into `Config.Passes` (DoubleWins, AutoCollect, ExtraAxe, Vip, FastWalk, TurboSpin) and `Config.AxeSkins[n].PassId` (cosmetic skins). The Store button appears once any id is set; an item with id 0 is hidden.
- **Developer products**: `Config.Products` (WinsPack, WinsPackBig, WinsPackHuge, Boost15, Boost5). Boosts are saved (`BoostUntil`) so they survive a rejoin.
- **Rewarded ad** (optional): set `Products.Boost5.Id`, then in Creator Hub > Monetization > Ads turn serving on and pick Boost5 as the reward. The Store then shows "Watch an ad" to eligible players (Roblox hides ads from under-13s). Roblox only allows ads in eligible experiences (see `docs/PLAN_M4.md`).
- **Sounds**: see `docs/SOUNDS.md` for what each slot needs; the slots up to milestone 5 are filled with Syed's by-ear picks from the sound picker place (`tools/soundpicker`). Package 1 added six empty slots (Gift, QuestDone, FieldClear, Overkill, Launch, Land) that stay silent until picked by ear. Background music is a playlist (`Config.Music.Tracks`) played in order and repeated. The intro trailer's track is `Config.Music.Intro`. All of the intro's timings are beats on that track's grid, so a new track needs a new `Config.Intro.Music`.
- **Publishing an update that changes the save format** (milestone 4 moved it to v3, package 1 to v4 with quests and field stars): publish with "Migrate To Latest Update" (or shut down old servers) so an old server can't save over new fields like a bought boost. From v3 on, unknown fields are kept, so later updates are safe.
- **Leaderboards and saving** need the place published with API Services enabled. Bump `Config.DataStoreName` before launch to start fresh.

## Not done yet

- Sound asset ids: done (picked by ear, 2026-12-08); re-audition with `tools/soundpicker` to change any.
- Imported meshes and proper icons (see `docs/GRAPHICS_GUIDE.md`).
- Publishing (icon, thumbnails from the Roblox build, description, maturity questionnaire).
