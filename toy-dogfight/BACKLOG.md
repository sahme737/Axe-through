# Backlog

`[ ]` to do · `[~]` in progress · `[x]` done with evidence. Acceptance criteria are in `docs/PLAN.md`.

## "Smash their base!" (Syed's pivot, 2026-12-28; `docs/MISSIONS.md`)
- [x] Bases, guard toys, smashables, batteries and POWER replace rings and lit rooms (`tests/bases`, `toys`, `targets`, `batteries`)
- [x] Six team jobs (`tests/jobs`)
- [x] Arrow leads through doorways to the first base hit (`tests/arrow`); lock and auto-fire on forts and toys
- [x] Joining late: fresh match for the first person, stronger bases for later ones
- [x] Tester on the whole game with jobs; its two must-fixes are in (bomber gets through, "THEIR BASE" label), a newcomer gets one late job
- [ ] Before publishing: replace the sounds taken from other games or apps (`grep "replace before publishing" src/shared/Config/Sounds.luau`: Ready or Not, Bite By Night, Runker 51, Medal) and check that sounds uploaded by other players play in a published place
- [~] First set of 93 sounds and 4 tracks; Syed swaps by ear (`docs/SOUNDS.md`)
- [x] Fighting that works and is fun (`docs/FIGHT.md`; `tests/fight`, `fight_rules`): people's shots count, 10 hits down a plane, homing missiles, timed roll, air brake, warnings, one message at a time
- [x] Look pass (`docs/LOOK.md`), seen in Studio twice: light, team-coloured planes, garden, house dressing, giant cat, TV cartoon, bigger bursts
- [ ] On a real phone: frame rate (about 29,000 objects), thumbs, markers beside a notch
- [ ] Takedowns are faster than the 2 to 3 a minute we planned (4 to 6 for a scripted pilot): retune after real players
- [ ] Tune with real people: knock-outs with one person or a full lobby are rarer than the half we want (simulated pilots: 1 in 4)

## First version (built 2026-12-27/28; its rings and room scoring are gone)
- [x] Concept, contract, design numbers
- [x] House with three rooms, garden, railway, six secret stunt lines (`tests/house`, `secrets`, `launch`)
- [x] Six planes with kits, mastery looks, train, pickups (`tests/models`)
- [x] Flight, sync, server hits, rooms, train, bots, match flow (`tests/flight`, `combat`, `match`, `flow`)
- [x] Saving, kits, goals, looks, passes (hidden, ids 0), squads, analytics (`tests/profile`, `economy`, `goals`, `shop`, `comeback`)
- [x] Every screen, tutorial, effects, haptics, silent-safe audio
- [x] Three expert reviews and their changes (`docs/POLISH.md`)
- [x] Growth review (`docs/STORE.md`), fixes in
- [x] Tester PASS, headless (2026-12-28)
- [x] First full match in Studio (2026-12-28): no script errors; lighting, splats, switch rings and best pilot fixed
- [x] Speed lever, propellers that show the speed, LOCK with auto-aim, refilling missiles (Syed, 2026-12-28; `tests/lock`). Not yet flown in Studio
- [~] Real players fly as their own mini avatar, with a parachute when shot down (`tests/avatars`). Seen in Studio with a real avatar on all six planes and under the parachute. Still to see there: the later fixes (3D jacket sleeves, tall hats, long hair, Loop seat, locked blue ring) and phone frame rate
- [~] Missions as the main game (Syed, 2026-12-28; `docs/OPS.md`): three missions for up to 3 people on three new maps, bosses, MVP, whole planes and missiles for coins, night workshop menu (Syed picked it), five story films. Built and tested headless; a scripted pilot won all three in Studio. Still to see in Studio with a screen: film shots, map light, menu, frame rate
- [x] Jets, workshop, posters and icons uploaded (private) and in the game (`assets/ids.json`)
- [~] Action-movie version of the story (Syed, 2026-12-29; `docs/SCRIPT.md`): five films re-cut into one story, seen in Studio with music and effects 2026-12-30. Text only, no voices (Syed, 2026-12-30). Still to see in Studio: the last light fixes (flashes in the opening, first shots of Boneyard, wall behind the box in the ending, Hatch's face, searchlight at the Keep)
- [~] Smooth: no more blocks (Syed, 2026-12-29; `docs/SMOOTH.md`): soft kit for everything, sculpted models for figures, planes, props. Syed: "Looks great". All uploaded privately; three Studio checks on 2026-12-30, tester round 13 PASS. Battle with 12 planes on High: 52 fps on average, slowest 1% 24 fps on Syed's laptop. Still to see in Studio: sun shafts over the bath water, vice in the menu. Lighter versions of about 45 big meshes if phones need it
- [ ] Small, from tester round 13: a guard in `tools/harness/init.luau` so that a test that waits in its main part fails instead of ending silently; clear `lampsOf` in `giveBack()` (`Cutscene.luau`); `SoftLight.land` with a start at the floor
- [ ] Still to see in Studio: bench on a phone and the Looks page, undersides and tail bands of the jets in flight, spectator camera 1 in the bathroom, hints beside the General on small phones, the Grizzly gun from a real button
- [ ] Friends who press BATTLE together should land on the same server (`Match.luau`, only matters once the two places exist)
- [ ] Museum sits at its limit of 9,500 instances and has 62 lamps: test on a real phone
- [ ] Legend difficulty: proven winnable only with a pilot who never runs out of planes; needs a real person who dodges
- [ ] Syed's playtest of the new game (`docs/PLAN.md`, playtest list)

## Before launch (each needs Syed's yes)
- [ ] Fix everything from Syed's playtest; retune flight first
- [x] Final name: Pocket Air Force, store title "Pocket Air Force: Jet Dogfight"; logo "Strike" (Syed, 2026-12-30)
- [ ] Settle whether "Air Force" may be used in a game title (`docs/STORE.md`) and search Roblox and the trademark register for the name
- [ ] Sounds and music picked by Syed
- [ ] Mesh uploads, if they beat the part-built models on phones
- [ ] **Store page:** icon, thumbnails, description, age questionnaire, created products and prices
- [ ] **Trailers:** 30 s gameplay trailer and short vertical clips, all from real gameplay
- [ ] Small closed test with friends; check first-session drop-off and phone frame rate

## Later updates
In suggested order; real player data can reorder it.
1. **Bedroom:** bed canyons, desk, toy shelf, night light. New plane kit.
2. **Duels:** 1v1, best of three, in one room.
3. **Garden:** first outdoor map, bigger and faster; pond, shed, washing line.
4. **Seasons:** a themed set of goals and looks, every reward earnable and no loot boxes. Start only when we can keep a steady rhythm.
5. **Attic:** dark and cluttered, beams, dust, skylight. New hazard.
6. **Ranked:** skill-based teams and seasonal ranks. Only when enough players are online for fair, quick matches.

## Ideas, not promised
- More modes (last plane flying, boss toy)
- Two-seater planes with a friend as gunner
- Replays and photo mode
- Player-made paint jobs (needs moderation review)

## Not doing
Real aircraft, armies or insignia · paid power · paid random boxes · blood
