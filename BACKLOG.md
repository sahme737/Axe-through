# Backlog

The plan and acceptance criteria are in [`docs/PLAN.md`](docs/PLAN.md).

## Done (milestone 1: playable rebuild)

- The whole map is built from code: a walled hub, the axe shop with pedestals and red/orange/green pads, a lane of 12 zones with the trailer's 10 themes and HP signs at each gate.
- Chopping is decided on the server: orbiting axes, a ring that grows with more axes, solid plants, plant health bars and respawn.
- Levelling (`50 x 1.6^(L-1)`), axe milestones and the speed chain (+0.4 every 10 breaks, resets after 2.5 s).
- Wins are pending in the lane and banked in the hub ("Return +N Wins"), and also banked when you leave.
- Axe pads to buy or equip, the Trails menu (the trailer's 9 trails), Auras, and Rebirth (`1 + 0.8 x rebirths`).
- Saving with a DataStore and autosave on shutdown. The game runs without API access.
- HUD matching the trailer, banners, floating numbers, chunks and sparkles, high-angle camera, lighting and post-processing.
- `Config.Sounds`, `Config.Music` and the Audio controller with hooks, using empty IDs.
- CI: luau-compile, selene, rojo build.
- Designer pacing changes applied: `Zones.WinsGrowth` 2, `Zones.XpGrowth` 3.6, `Rebirth.BaseLevel` 30.
- Session-locked saving (claim on load, refuse foreign locks, no overlapping saves, release on leave), load-status message.
- Anti-farm: chopping pauses on too-fast movement; pad purchases need you on the pad; rebirth needs two taps.
- Plants replicate as attributes (no re-parenting); clients hide them and draw HP bars.
- Phone pass in code: HUD clear of the top bar, UIScale min 0.5, text rows at least 22 design px, pinch zoom.
- Docs: README, video breakdown, graphics guide, milestone plan.

Tester: PASS on round 3 (rounds 1 and 2 failed and were fixed). Code-side sign-off is in PLAN.md; the Studio playtests for criteria 3 to 5, 7, 8, 11 to 13 and 15 are still Syed's.

## Done (milestone 2: online features, see docs/PLAN_M2.md)

- leaderstats, two global leaderboards in the hub, badge hooks, daily streak reward, 2x Wins and Auto-Collect passes, Wins Pack with safe receipts, analytics funnel/economy/progression events, profile v2 migration.
- Studio playtest on Syed's PC and its fixes (pacing, shop labels/order, phone sizes).
- Sound guide (docs/SOUNDS.md).
- Second Studio playtest fixes: unbroken plants now block the player in every zone (invisible 5x12x5 colliders, respawn never traps a player), leaderboards moved off the spawn view, shop labels raised, bigger close buttons on phones.

## Done (milestone 3, batch A: instant rewards and competition, see docs/PLAN_M3.md)

- Combo counter and milestone bonuses, crits, gems, chests (Wins, 2x boosts, free trail), golden plants.
- Live server board with a leader crown, Golden Rush race with countdown, podium and prizes.
- Sound slots: Crit, Gem, Chest, Combo, RushStart, RushEnd (ids still empty).

## Done (milestone 4: monetization and game feel, see docs/PLAN_M4.md)

- Passes: 2x Wins, Auto-Collect, +1 Axe, VIP, Fast Walk, Turbo Spin; cosmetic axe skins; Wins packs (3 sizes); 2x Wins boosts (5 and 15 min, saved); Premium bonus; optional rewarded ad.
- Juice: camera shake, crit hit-pause, mega chop, flying Wins with a ticking counter, rebirth fireworks, growing axes, combo chop pitch.

## Done (milestone 5: plant monsters, see docs/PLAN_MONSTERS.md)

- Boss gates in zones 3, 6, 9 and 12. Beating the boss opens the next zone for good, per player, and is saved. The server pushes players back from closed gates, and nobody can chop through them.
- Roaming minions in the zones between, from zone 4, and wake-up plants: a chopped plant has a 3% chance to spring alive.
- Every monster needs that zone's axe tier or level. All fights are beatable solo, and team-ups share the reward (3%+ damage gets at least half, +10% per helper).
- Monsters fight back with telegraphed bonks and boss stomps you can jump. Health heals when you step away, from sap drops and faster next to a friend. At 0 you are "Bonked!" back to the zone start with nothing lost.
- 10 generated, sculpted smooth-shaded monsters that get meaner by zone, from grumpy to mean to fierce (69 pieces, `tools/meshgen/gen_monsters.py`), with part-built stand-ins until uploaded.
- Health bar, boss bar, lock tags, stomp rings and banners. New empty sound slots: BossWake, MonsterBeaten, Stomp, Bonk, Bonked, Heal.

Tester: PASS on round 3. Rounds 1 and 2 failed and were fixed (HUD overlap, gate-strip exploit, bonk loop, R6 jump check, an anti-cheat bypass, out-ranging bosses).

## Done (first-join intro trailer, see docs/PLAN_INTRO.md)

- ~28 s beat-matched fly-through on "Pirate Battle (30)" (the trap game's intro track) that teaches the loop: chop, pop, level up, bank, shop, trails and auras, boss gate with a team-up, rebirth, title, then a swoop down to the normal camera.
- Client-only actors (avatar clone with its own axe ring, buddies, the zone-3 boss); real plants pop locally and come back. Caption cards, flashes, shakes, FOV punches, speed lines, confetti, and a Skip button from second 1. Lite mode on slow devices.
- Every way it ends restores the camera, controls, HUD, CoreGui, character, monsters, plants and music. `Profile.IntroSeen` and the `IntroDone` remote (sets the flag only, rate-limited), plus `IntroDone` / `IntroSkipped` analytics.

## Done (package 1: never a dull minute, see docs/PLAN_FUN.md)

- Review of why the fun stopped after 2 minutes, with a pacing simulation (`tools/pacing/sim.py`).
- A new axe every 2 to 3 minutes (16 at most), with a second, outer ring past 8 axes.
- Overkill shockwave, field clears with a star per zone, rank tags over heads.
- Free gift timer, three quick quests at a time with a chest every 5th.
- Launch pads home from every gate strip and out to your best zone.
- Rebirth Rush, and a next-step line under the Wins counter.
- Six new empty sound slots: Gift, QuestDone, FieldClear, Overkill, Launch, Land.

## Done (package 2: Plant Pals, see docs/PLAN_PALS.md)

- Seeds from monsters, field clears and free gifts; Royal seeds from bosses.
- A greenhouse in the hub with five pots that grow in real time, also while you are away.
- Hatch reveal with four rarities and a pity rule; the best pal follows you and adds Wins.
- Pal Book: 40 entries, each +1% XP for good; entries open the fourth and fifth pot.
- Five new empty sound slots: Seed, Plant, PalReady, Hatch, HatchRare.

## Done (fight pack: Axe Throw + Boss Brawl, see docs/PLAN_FIGHT.md)
- Monster fights ~40% shorter; hits squash and knock monsters back with debris.
- Bosses stagger at 75/50/25% (down 3 s, double damage, Wins burst for helpers).
- Bosses roam their den with Stomp (jump), Charge (step aside, dizzy after) and Thorn balls (when angry at half health); weak spot on the back x3.
- THROW button (F / gamepad X): axes boomerang at the nearest monster, chopping the path.
- Six fight sound slots are empty until Syed picks them by ear.

## Done (punchy boss fights, Brawl Stars style, see docs/PLAN_BOSS.md)
- Hitting a monster counts as chopping: the speed chain keeps climbing in the boss den.
- Three phases: the boss falls at 66% and 33%, then roars up angry (thorns) and finally enraged (fastest).
- Power orbs pop up around the boss: run over one for 5 s of GIANT axes (x2 damage, wider ring).
- Fight timer on the boss bar; the finish freezes for a K.O., sprays loot and grades the time S/A/B/C with bonus Wins.
- Boss HP raised for ~20-30 s fights (zone 3: 60 plants). Four sound slots (Orb, Roar, BossFinish, GradeS) await Syed's picks.

## Next

- Syed: playtest packages 1 and 2 in Studio (list in the pull request), pick the eleven new sounds by ear, confirm the HUD and greenhouse layouts from the mockups.
- Pals look their best once the monster meshes are uploaded (until then every species is the same round shape in its zone's colours).
- Package 3: one trick per zone (bouncy shrooms, ice, chain-shatter crystals, hidden treasure).
- Package 4: Giant Beanstalk co-op event, friend bonus, titles, shout-outs.

- Playtest the intro in Studio: cuts on the music's hits, the hand-off to the normal camera, Skip at 1 s, 10 s and 27 s, a reset mid-intro, the phone emulator (Skip clear of the top bar, captions readable), and with API access that it plays only once.
- Maybe later: a "Watch intro" button (the HUD has no settings menu yet; the gear only cycles numbers and shake).

- Syed: create the passes, skins and products on the Creator Dashboard and paste ids into Config; set up Ads in Creator Hub once eligible.
- Syed: upload `assets/meshes/AxeThroughMonsters.obj` in Studio and paste the ids into `Config.MonsterMeshes` (docs/MESHES.md); create the BossSlayer badge.
- Playtest monsters: zone-3 boss solo time (~65 s planned), stomp fairness near the den, phone layout of the health and boss bars.

- Syed: create badges, passes and the Wins Pack on the Creator Dashboard; paste ids into Config.
- Sounds picked by ear (2026-12-08); check volumes in a live playtest; publish with API Services on; then re-check saving and leaderboards live.
- Re-time pacing after the XP/price change (first axe ~1 min, first rebirth ~13 min).
- Daily button countdown text and a bigger day-7 card.
- Saving: schema migrations when `Profile.Version` changes; tune the movement check under 200 ms latency.
- Syed picks Creator Store audio IDs in Studio (chop, level up, buy, bank, speed up, rebirth, click, error, music).
- Multiplayer test with 4 or more clients: shared plants, contention in zone 1, trails and auras showing on other players.
- Phone pass in the device emulator (iPhone SE, iPhone 14, iPad): jump button and thumbstick clear, text readable at UIScale 0.5.

- Milestone 3 batch B (pitched, Syed to pick): quick quests and a free gift every few minutes, co-op giant plant, weekly global board, server-wide shout-outs for rebirths and Mythic trails.
- Playtest milestone 3 with 2+ clients: race timing, crown, board readability on phones; re-check pacing with crits and drops on.

## Later

- Imported meshes and proper icons for axes, trails and auras (`GRAPHICS_GUIDE.md` sections 5 to 8). Custom skybox.
- Truly endless zones: generate zones as needed, or raise `Zones.Count` after a performance check.
- `leaderstats`, global Wins and Rebirth leaderboards, badges (zone 5 and 10, rebirth 1 and 10).
- Publishing: icon and thumbnails captured from the Roblox build (not the old trailer), description, maturity questionnaire, API Services on, fresh `DataStoreName`.
- Monetization (needs a designer spec and a growth review): 2x Wins pass, Auto-Rebirth pass, extra trail slot, +1 Axe pass, Wins packs, 2x XP boost.
- Retention: daily reward, group reward, AnalyticsService funnel (first chop, first bank, first axe, first rebirth).
- Console and gamepad UI support.
