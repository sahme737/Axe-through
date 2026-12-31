# Plan: first version

**Goal, in Syed's words:** "a multiplayer Roblox type game where you can fight other people in planes", like Airfix Dogfighter; "very high quality and professional", "captivating for users to play and fun for a long time". Build it all out, with no separate flight test for him first.

**Scope:** three rooms (kitchen, hallway, living room), one mode (6v6 room capture, 5 min, bots fill seats), kits, goals, looks. If time runs short, cut features, never the quality of what ships. Everything else is in `BACKLOG.md`.

**Status 2026-12-28:** wave 0 done, wave 1 in progress. No criterion is signed off. Nothing has been seen running in Roblox.

## Roll call

| Role | Task | Wave |
|---|---|---|
| PM | This plan, backlog, scope, sign-off with evidence | 0, 5 |
| Designer | `DESIGN.md` and gameplay config numbers, with the maths; retune after bot matches | 1, 4 |
| Builder | House layout, three rooms, collisions, flight lines, lighting | 1 |
| Graphics | Planes, kit pieces, train, pickups; optional meshes; store renders later | 1 |
| Senior dev | Flight, sync, hits, match, bots; then saving, kits, goals, shop, social; client controllers; tests | 2 |
| UI | Touch controls, HUD, home, workbench, results, goals, shop, settings, tutorial | 3 |
| VFX | Hits, bursts, trails, capture light, ambience, quality tiers | 3 |
| Audio | Silent-safe playback, mix, candidate briefs in `SOUNDS.md`; every id empty | 3 |
| Tester | Full review and simulated matches; repeats until PASS. Never skipped | 4 |
| Growth | Early: reward pacing and analytics event list. Late: policy, retention and shop verdict | 2, 4 |

The lead owns the contract, harness, bootstraps, commits and all contact with Syed.

## Waves

0. **Foundation** (done): concept, contract, agents, harness, check script.
1. **Design and look** (now): designer, builder and graphics in parallel. *Gate:* numbers final enough to code; Layout data loads; room and plane renders pass the look criteria; designer confirms turn radius fits the built rooms.
2. **Game systems:** gameplay first (Flight, Collide, Snapshot, then Slots, Planes, Weapons, Rooms, Match, Bots), data services alongside. *Gate:* a full bot match runs headlessly from warmup to results and into the next match.
3. **Player experience:** UI, VFX and audio in parallel on the working systems. *Gate:* client boots in the harness and every screen opens and closes.
4. **Prove it:** tester, fixes by file owner, retest until PASS; designer balance pass on bot data; growth verdict, fixes, then retest.
5. **Sign-off:** PM walks every criterion. Lead reports to Syed with the playtest list below.

## Acceptance criteria

Evidence: **T** headless test · **R** render looked at · **C** code or document review · **P** human playtest. Anything marked P stays "unverified in play" until a person has played it, even if its other evidence passes.

**Flight and controls**
- [ ] 1. From pressing Play to flying takes 5 s or less, with no dialog in between. (T, P)
- [ ] 2. The plane self-levels; a light bump bounces, a hard crash hurts; it never gets stuck in or passes through a wall at boost speed. (T, P)
- [ ] 3. Every standard plane can make a U-turn inside the kitchen and living room; the hallway has turn-back spots. Maths in `DESIGN.md`. (T, C)
- [ ] 4. Mouse and keyboard, touch and gamepad each reach fly, fire, boost, roll, special and every menu. (C, P)

**Combat**
- [ ] 5. All six weapons work: pellet gun, bottle rocket, rubber band, marble bomb, thumbtack mines, firework. (T)
- [ ] 6. Time to kill matches `DESIGN.md` within 10% for each plane type; in 6v6 bot matches every plane's share of downs is 48-52% (lone duels may lean: Loop wins turning fights). (T)
- [ ] 7. At 150 ms simulated latency, a shot on target from the shooter's view still hits. (T, P)
- [ ] 8. A roll shakes a homing rocket; aim help is slight and has the same server limits on every device. (T)
- [ ] 9. The nearest enemy is findable from spawn in time for a first hit in the first minute, in most simulated matches. (T, P)

**Match, rooms and bots**
- [ ] 10. Capture, contest, scoring, double points in the last minute, ties and results follow `DESIGN.md`. (T)
- [ ] 11. A team holding no rooms still respawns safely in about 3 s and can come back; simulated trailing teams do sometimes win. (T)
- [ ] 12. The train runs twice a match; its prize is claimed once, or cleaned up if unclaimed. (T)
- [ ] 13. Bots fill to 6v6, use rooms, pickups and shortcuts, do not get stuck over 7 s, and give up seats to humans. (T)
- [ ] 14. Joining or leaving mid-shot, mid-respawn, mid-capture and mid-results leaves no stuck slot, plane or phase. Ten matches in a row run without error. (T)
- [ ] 15. Kettle steam, ceiling fan and front door each change flying, are signalled in advance, and always reset. (T, P)

**Look quality**
- [ ] 16. Each room, rendered from plane height and from two other angles, reads as a real lived-in home with bevels, trims and varied materials: no flat empty boxes, floating parts, gaps or z-fighting. (R)
- [ ] 17. Every plane is recognisable by silhouette at 80 px, glossy and chunky, with visible propeller and panels, built from parts alone. (R)
- [ ] 18. Red and Blue are told apart at fighting distance in every room, by shape or label as well as color. (R, P)
- [ ] 19. Room ownership is obvious from inside the room without reading the HUD. (R, P)
- [ ] 20. No flat sketch, emoji or placeholder art on any screen; no real army, insignia, aircraft model or brand anywhere. (R, C)

**Phone and UI**
- [ ] 21. Left thumb steers, right thumb has only fire, boost and special; nothing overlaps them at 667x375, 844x390 or tablet size, notch included. (T, P)
- [ ] 22. Text is readable at UIScale 0.5; touch targets are at least 44 px. (T, P)
- [ ] 23. HUD shows score, clock, three rooms, health, boost, special, kill feed and damage direction, and keeps the middle of the screen clear. (R, P)
- [ ] 24. Every menu closes by touch, mouse and gamepad; none can trap the player. (T, P)
- [ ] 25. The tutorial can be skipped, is taught in flight, and never returns once done. (T, P)

**Performance**
- [ ] 26. The house is at most 9,000 parts; planes at most 70 each, train 250, pickups 15. (T)
- [ ] 27. A mid-range phone holds 30 fps or better in a 12-plane fight; PC holds 60. (P)
- [ ] 28. Server work for 12 bots with shots averages under 5 ms a tick in the harness; a snapshot stays under 900 bytes. (T)
- [ ] 29. Projectiles, effects and connections are capped or pooled; instance counts return to baseline after ten matches. (T)
- [ ] 30. Effects have High, Medium and Low; phones start on Medium; reduced shake is honoured and nothing flashes the full screen repeatedly. (C, P)

**Exploits**
- [ ] 31. Every remote survives wrong types, NaN, infinity, oversized data and spam without an error or an effect. (T)
- [ ] 32. Teleporting, speeding, flying through walls, firing too fast, or firing from elsewhere is rejected; normal play with lag is not. (T)
- [ ] 33. A client cannot set damage, kills, captures, pickups, parts, goals or ownership. (T, C)

**Saving and money**
- [ ] 34. Parts, kits, looks, goals and settings survive a rejoin; saves retry, autosave and flush on shutdown. (T, P)
- [ ] 35. If loading fails, the player can still play and the old save is never overwritten; two servers cannot write the same profile. (T)
- [ ] 36. No reward, goal, code or purchase is granted twice, including repeated receipts and a leave during saving. (T)
- [ ] 37. Every plane is earned by play. Paid items are looks, VIP or private servers only, with no paid randomness; at id 0 they stay hidden. (T, C)

**Retention**
- [ ] 38. An average player completes a second plane in about three matches; the pacing of every later kit is shown in `DESIGN.md`. (T)
- [ ] 39. Every match, won or lost, ends with visible progress and a clear next goal, and the next match is one press away or automatic. (T, P)
- [ ] 40. Three daily goals, streak, levels, squad and friends bonus work, reset correctly at UTC midnight, and use no fake urgency. (T, C)
- [ ] 41. Planes are side-grades: each has a stated strength and weakness, and the starter stays competitive (see 6). (T)
- [ ] 42. Analytics cover the first session step by step: join, fly, first hit, first capture, match end, kit piece, second match. (C)

**Audio and release**
- [ ] 43. With every sound id empty, the game runs with no error or warning, and each slot has a brief in `SOUNDS.md`. (T, C)
- [ ] 44. `bash tools/check.sh` ends with "All checks passed.", the tester says PASS, growth says PASS. (T)

## Risks

| Risk | What we do |
|---|---|
| Flying feels wrong; agents cannot feel it | All flight numbers in one config; first item on Syed's list; retune from his notes before adding anything |
| Client-flown planes invite cheating, strict checks punish lag | Tolerances from latency tests, gentle correction, both sides tested (32) |
| Part-built house looks boxy or runs badly on phones | Render loop, part budget, quality tiers; meshes only if Syed approves uploads |
| Planes too small or fast to hit in rooms | Designer checks speed, turn and room size against the real Layout before wave 2 |
| Bots feel dull, and early servers are mostly bots | Bots play the objective at several skill levels and are honestly labelled |
| Harness passes, Studio fails | Tester reviews Roblox API use; Syed's list starts with a boot check |
| Silent game feels lifeless | Briefs ready early so Syed can choose sounds in one sitting |
| Many agents, one contract | Only the lead changes `TECH.md`; owners edit only their files |

**Needs Syed's explicit yes:** publishing, uploading meshes or images, sound choices, prices and products, any spending, use of his PC, the final name.

## Playtest list for Syed (one sitting, about 30 minutes, after sign-off)

Setup: Studio with the built place. Start with Output open and copy any red text.
1. **Boot:** press Play. Does the house appear and are you flying within 5 s?
2. **Feel, 5 min:** loops, tight gaps, boost, rolls, hitting walls. Too fast, slow, twitchy or floaty? Does the camera make you queasy?
3. **Fight, two full matches with bots:** is hitting satisfying and fair? Do you know what to do without help? Did you hit their base in the first half minute? Which job was the funniest, which was confusing?
4. **Wrecking:** pop a tank, fly through the cereal, smash plates, power up. Is it funny? Does the auto-aim feel helpful or bossy?
   **Rooms:** best and worst looking spot in each. Try the cabinet tunnel, vent, chimney, steam, fan, front door and train.
5. **Phone, real device, two matches:** thumbs, text, notch, smoothness, heat.
6. **Gamepad, if you have one:** fly and use every menu.
7. **Progress:** build a kit piece, equip a look, claim a goal, leave, rejoin. Is it all still there?
8. **With a friend, two devices:** do shots land where you see the plane? Leave mid-match and rejoin.
9. **Sounds:** choose from the candidates in `docs/SOUNDS.md`.
10. **The real question:** did you want one more match? What would have made you stop?
