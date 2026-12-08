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
- Docs: README, video breakdown, graphics guide, milestone plan.

The tester's PASS and the Studio playtest for criteria 3 to 13 in PLAN.md are still needed before PM sign-off.

## Next

- Apply the designer's pacing changes once approved: `Zones.WinsGrowth` 3 to 2, `Zones.XpGrowth` 4.2 to 3.6, `Rebirth.BaseLevel` 25 to 30. Then re-check them in a solo playtest.
- Saving: add session locking. Read the old value in `UpdateAsync` so a fast server hop can't overwrite newer data. Add schema versioning.
- Syed picks Creator Store audio IDs in Studio (chop, level up, buy, bank, speed up, rebirth, click, error, music).
- Multiplayer test with 4 or more clients: shared plants, contention in zone 1, trails and auras showing on other players.
- Phone pass in the device emulator (iPhone SE, iPhone 14, iPad): jump button and thumbstick clear, text readable at UIScale 0.5.
- Pad `Touched` debounce check, plus an exploit pass on every remote.

## Later

- Imported meshes and proper icons for axes, trails and auras (`GRAPHICS_GUIDE.md` sections 5 to 8). Custom skybox.
- Truly endless zones: generate zones as needed, or raise `Zones.Count` after a performance check.
- `leaderstats`, global Wins and Rebirth leaderboards, badges (zone 5 and 10, rebirth 1 and 10).
- Publishing: icon and thumbnails captured from the Roblox build (not the old trailer), description, maturity questionnaire, API Services on, fresh `DataStoreName`.
- Monetization (needs a designer spec and a growth review): 2x Wins pass, Auto-Rebirth pass, extra trail slot, +1 Axe pass, Wins packs, 2x XP boost.
- Retention: daily reward, group reward, AnalyticsService funnel (first chop, first bank, first axe, first rebirth).
- Console and gamepad UI support.
