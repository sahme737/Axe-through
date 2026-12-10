# Duckball cinematic trailer: plan

Asked by Syed 2026-12-10: "lets make one similar to the videos i provided. cinematic trailer for our game".
References: `duck duck goal.mp4` (43 s Steam trailer), `clip2_dribble_goal.mp4`, `clip3_pool_mechanics.mp4` (project files, DuckDuckGoal/).

## What the reference does (studied from stills, scene cuts and loudness)
- 0-27 s: gameplay with the HUD, a low chase camera behind the duck, dives under the water, boosts, the ball near the red funnel. Only 3 hard cuts in 37 s: it reads as one flowing match.
- ~21 s: the ball drops into the funnel, big DUNCK! text, BLUE SCORES pill.
- 23-29 s: goal replay with cinematic cameras (crowd, flying duck).
- 29-37 s: slow-motion splash close-up, then the logo with ducks and ball on a blue gradient, call to action.
- Audio: quiet game-sound bed (splashes, boosts) for the first 27 s, then a big music/crowd swell from the replay through the logo (~-12 dB vs ~-28 dB), silence at the end.

## Deliverables
1. `Duckball_trailer_30s.mp4`: Roblox experience-page cut. Roblox caps page videos at about 30 s, allows catalog music, bans voice-over and music with lyrics, and wants the footage to look like the real game (camera work, highlight edits and the game's logo are fine).
2. `Duckball_trailer_full.mp4`: ~45 s cut for YouTube/socials, closer to the reference's full structure.
Both 1920x1080, 30 or 60 fps, H.264 + AAC, in `/mnt/project-files/DuckDuckGoal/trailer/`.

## Shot list (30 s cut; the full cut stretches each act and adds the menu + cosmetics)
| Time | Shot | How we get it |
|---|---|---|
| 0.0-2.0 | Underwater looking up, a duck bursts out of the surface | Trailer shot 5 (underwater) |
| 2.0-4.5 | Low water-skim chase behind a boosting duck, spray | Trailer shot 1 (chase) |
| 4.5-6.5 | Crane over the stadium: dome, crowd, desert | Trailer shot 4 (crane) / 8 (dome fly-in) |
| 6.5-9.0 | Telephoto on the beach ball, ducks swarming | Trailer shot 3 (tele ball cam) |
| 9.0-11.5 | Boost strip race down the wall back into the pool | Trailer shot 1 / 2 |
| 11.5-14.0 | Flying header, 50 % slow motion | 60 fps capture, slowed in the edit |
| 14.0-16.0 | Goal POV: the funnel swallows the ball | Trailer shot 6 (goal cam) |
| 16.0-18.0 | Goal banner + crowd | Game's own goal banner (HUD on in Goal state) |
| 18.0-23.0 | Celebration montage: Quackuuu, Quack Attack, Geyser | Game's celebration cutscenes, forced in turn |
| 23.0-26.5 | Cinematic slow-mo replay of the swallow | Game's own replay |
| 26.5-30.0 | End card: Duckball logo, splash, "PLAY NOW" on blue | Built in the edit from Syed's logo (82491409763030 / logo/duckball_logo_1024.png) |

Audio: game sounds for the first half, the music hit lands on the goal (like the reference), crowd cheer on the banner, music to the end card. Music = one of Syed's two approved tracks (106305358189075 / 85489731488738), recorded from Studio. Claude can't hear: Syed approves the final mix.

## Roll call
| Role | Task |
|---|---|
| Project manager | This plan, acceptance criteria, BACKLOG, sign-off |
| Game designer | Shot list and pacing above (matches the reference's acts) |
| Senior developer | Studio-only server `Trailer` service: spectator mode (InMatch without a duck), clock kept running, celebrations forced in turn; Studio-only remote |
| Builder | No world changes needed |
| UI and VFX | Client `Trailer` director: 9 camera shots, auto director, HUD auto-hide while playing, hotkeys |
| Audio | Music bed + SFX mix from approved sounds only; Syed approves |
| Growth | Roblox page video rules (30 s, no lyrics/voice-over, representative footage), thumbnail frame pick |
| Tester | Code review of the trailer tooling (must be inert outside Studio), then review of the cut |

## Acceptance criteria
- Trailer tooling does nothing in a live server (RunService:IsStudio gate on both sides); CI passes.
- Both cuts exist, 1080p, the 30 s cut is <= 30 s, no lyrics or voice-over, only our game's footage + its logo.
- Follows the reference's acts: gameplay -> build-up -> goal -> celebration/replay -> slow-mo -> logo.
- Syed approves picture and sound.

## Studio controls (Play Solo, Studio only)
- Shift+T: trailer mode on/off (on = spectator, menu hidden, bots play 3v3).
- 1-9: force a shot (1 chase, 2 water skim, 3 tele ball, 4 crane, 5 underwater, 6 goal cam, 7 crowd, 8 dome fly-in, 9 duck hero); 0: auto director.
- H: HUD mode (Auto: hidden while playing, shown for goal/replay/results; On; Off).
- C: celebration to force on the next goal (Cycle, Quackuuu, QuackAttack, Geyser, Off).
- P: hold the current shot (no auto cuts).
