# Intro trailer plan: a first-join fly-through on the beat

Owner: PM. Branch `claude/project-thread-sl2ztg`. Syed asked for a "cool and sleek" first-join intro like the one in his trap game, with the same music.

## Goal

The first time someone joins, a ~28 s scripted fly-through of the real world teaches the whole loop, cut to the music's beats, then hands over to the normal camera behind your own character. It can be skipped from second 1 and never plays again once the server has saved that you've seen it.

## How it works (borrowed from the trap game's intro, rebuilt for Axe Through)

- One `BindToRenderStep` director (`src/client/Controllers/Intro.luau`) works out every frame from the trailer clock, so skip, death and the natural end all run the same restore code.
- Music: "Pirate Battle (30)" (`Config.Music.Intro`, id 1842943982, volume 0.35) plays once. The playlist is ducked to silence while it plays and fades back afterwards. The clock syncs to the track's real play position, so cuts land on the beat even if the audio starts late on a phone.
- Beat grid: 141 BPM, first beat at 1.09 s, a bar every 1.70 s, climax from 24.9 s to 27.4 s. Every moment in `Config.Intro` is given as a beat number `n` (time = 1.09 + n x 60/141).
- Actors are client-only and destroyed at the end: a clone of your avatar with its own spinning axe ring (`AxeOrbit.makeRing`), two buddy dummies, and a local zone-3 boss (`MonsterModels.build`). Real plants on the hero's path pop locally (`LocalTransparencyModifier`, chunks, sparkles, `+XP` numbers from `Effects`) and come back at the end.
- While it plays, the HUD ScreenGuis, the CoreGui, movement controls, `CameraRig`, your real character, your real axe ring and the real monsters are hidden or paused locally. All of them come back on every end path.
- Server: `Profile.IntroSeen` (saved, migration-safe), the `IntroSeen` Player attribute, and one remote `IntroDone(skipped)` that can only set the flag to true (validated, rate-limited, once per session). Nothing else is trusted.

## Shot list (beat n, time)

| # | Beats | Time (s) | Shot | Caption |
|---|---|---|---|---|
| 0 | open to 0 | 0 to 1.09 | Fade in from black on a high aerial view of the lane | none |
| 1 | 0 to 8 | 1.09 to 4.49 | Zone 1: your avatar walks into the thorns, three axes orbit and carve a path; chase camera swings round | AXES SPIN / CHOP THE THORNS! |
| 2 | 8 to 12 | 4.49 to 6.20 | Zone 2 close-up: plants pop into chunks and `+XP` numbers, camera pushes in | PLANTS POP / +WINS +XP |
| 3 | 12 to 16 | 6.20 to 7.90 | Same field, camera cranes to top-down; level-up burst, the ring jumps from 3 to 6 axes | LEVEL UP! / MORE AXES! |
| 4 | 16 to 22 | 7.90 to 10.45 | Back at the hub: you walk out of the lane past the return line (beat 20), trophies fly, `+1.2K WINS` | BANK YOUR WINS / AT THE HUB |
| 5 | 22 to 28 | 10.45 to 13.01 | Shop: camera dollies along the axe pedestals; on beat 26 your ring turns into Blaze Axes | BUY STRONGER AXES |
| 6 | 28 to 32 | 13.01 to 14.71 | Hub walkway: you run with a Prism trail and a Galaxy aura, side-tracking camera | TRAILS & AURAS / MORE POWER! |
| 7 | 32 to 44 | 14.71 to 19.81 | Zone 3 boss den: King Wheatling pops up (32); two buddies join (36, "team up"); the boss poofs on 40 and the gate wall fades | BOSS GATES! / BEAT THE BOSS, then TEAM UP! / SHARE THE WINS, then GATE OPEN! / NEXT ZONE! |
| 8 | 44 to 50 | 19.81 to 22.37 | Hub centre, orbiting camera: rebirth on beat 46, fireworks, the ring resets to one big glowing axe | REBIRTH! / PERMANENT POWER! |
| 9 | 50 to 56 | 22.37 to 24.92 | Endless zones: top-down chase as you sprint through zone 5 with 8 Celestial Axes, speed lines | ENDLESS ZONES! / HOW FAR CAN YOU GO? |
| 10 | 56 to 60 | 24.92 to 26.62 | Climax: high wide shot down the lane; title slam with flash, shake, FOV punch and confetti | AXE THROUGH / Chop your way through! |
| 11 | 60 to 64 | 26.62 to 28.32 | Swoop down to your real character; the title fades and the camera lands exactly on CameraRig's starting view | none (hand-off) |

FOV punches on 0, 12, 20, 26, 32, 40, 46, 56; shakes on 12, 40, 46, 56; colour flashes on 0 (white), 12 (gold), 20 (yellow), 40 (white), 46 (purple), 56 (white); speed lines over 50 to 56 and 60 to 64.

## Acceptance criteria

1. CI passes (luau-compile, selene, rojo build); all new code is `--!strict`; tunables (beats, colours, fonts, captions, music) are in `Config.Intro` / `Config.Music.Intro`.
2. First join (IntroSeen false): the trailer plays after the save loads. After it ends or is skipped, the server saves `IntroSeen = true` and it never plays again. Saves from before this update that already have progress count as seen.
3. Server authority: the client can only ask "I finished / skipped". The server validates the argument type, rate-limits, and only ever sets the flag to true.
4. Skip button from second 1: at least 56 px tall, top-right below Roblox's top bar, never bottom-right. Space, Enter, gamepad B or Start also skip.
5. Every end path (natural end, Skip, death or respawn, a setup error) restores: camera (Custom, CameraSubject, field of view, then CameraRig takes over from the same view), controls, HUD ScreenGuis, CoreGui, your character and axe ring, monsters, plants, the gate wall, and the playlist music. Every instance and connection the intro made is destroyed.
6. No yields inside the RenderStepped director; each frame is wrapped in a pcall, and an error ends the intro cleanly.
7. Lite mode: a slow first second (average frame over 1/30 s) drops the buddies, halves the chunks, numbers and speed lines, and skips the UI confetti.
8. Captions stay readable on a phone (minimum 22 px text) and never cover the Skip button.
9. README and BACKLOG are updated.

## Roll call

| Role | Task |
|---|---|
| Project manager | This plan, acceptance criteria, `BACKLOG.md`, sign-off. |
| Game designer | Shot list and captions that teach the loop in the trailer's order (`Config.Intro.Captions`). |
| Senior developer | `PlayerData` IntroSeen flag and migration, `IntroDone` remote, analytics hook; restore-on-every-path logic in the director. |
| Builder | Not needed: the intro films the existing world (hub, shop, zones 1, 2, 3 and 5, boss den, gate). |
| UI and VFX | `Intro.luau` director, `IntroActors.luau` (avatar clone, buddies, boss, trail, aura), `IntroMath.luau`, caption cards, flashes, speed lines, confetti, Skip button. |
| Audio | `Config.Music.Intro` (Syed's track from the trap game); duck and resume the playlist in `Audio.luau`. Chop, LevelUp, Bank, Buy, BossWake, MonsterBeaten and Rebirth reuse the existing sound slots. |
| Growth | Analytics events `IntroDone` / `IntroSkipped` (with the second it was skipped at) to measure drop-off. No monetization. |
| Tester | Review for runtime errors, restore paths, leaks and phone layout; Studio playtest list. |

## Manual playtests (Studio)

- Fresh save (Studio without API access always starts fresh): the intro plays; cuts land on the music's hits; it hands over smoothly to the normal camera; the playlist fades back in.
- Press Skip at 1 s, 10 s and 27 s: the game comes back each time with HUD, controls, camera and music.
- Reset your character mid-intro: it ends cleanly.
- Phone emulator (iPhone SE, iPad): the Skip button is tappable and clear of the top bar; captions are readable.
- With API access on: rejoin after watching it and it doesn't play again.
