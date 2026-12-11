# Goal celebrations (cutscenes everyone watches)

Asked by Syed, Dec 10: the scorer's chosen celebration plays as a short cinematic for every player,
then it cuts to the goal replay. Players can skip; with more than one person in the match, skipping
needs a majority. Three celebrations: a jump-spin-land shout, the whole team quacking at the other
team, and a third one of ours. Should be a selling point.

## Flow (server decides, clients show)

```
goal ── banner (GoalBanner 1.6 s, ball swallowed, live camera)
     ── chevron wipe "CELEBRATE" ── cutscene (Config.Cutscene.Length, ~4.8 s)   [skip vote 1]
     ── chevron wipe "REPLAY"    ── goal replay (up to ReplayTime)              [skip vote 2]
     ── kickoff
```

- State stays `Goal` during the cutscene; the Match attribute `Cutscene` holds the celebration id
  ("" otherwise). Other systems that hide UI in `Goal` keep working.
- Own goals (no scorer) and `Config.Cutscene.Enabled = false` keep the old flow (4 s banner, replay).
- The server fires `Cutscene(id, scorer, mates, foes, goalSign, team, delay)` just before `Goal`.
  Each client builds the same scene from local clones (live ducks hidden, like the replay), so it
  costs no network traffic while it plays.
- Skip vote: `SkipReplay(phase)` with phase `"Celebrate"` or `"Replay"`. A phase ends when more than
  `Config.Match.SkipShare` (half) of the people who saw the goal vote (solo: one press). Watching the
  replay to the end counts as a vote. `AutoSkipReplay` players are yes votes. The HUD shows
  "Skip celebration · 1/3" from the Match attributes `SkipVotes` / `SkipNeeded`.

## The three celebrations (game designer)

Staged on the water in front of the goal that was scored into, the scorer facing out toward the pool,
the funnel and crowd behind it. Letterbox bars, a team-coloured title card (scorer + move name), one
big shout word at the climax. Bots pick at random; players pick in the shop (CELEBRATE tab, free,
with a TRY IT preview that plays the full cutscene).

1. **Quackuuu!** (`Quackuuu`): swims at the camera, crouches, leaps high with a full spin (slow
   motion at the top), lands with a huge splash, chest out, and shouts "QUACKUUU!". Teammates bob
   and hop beside. Original duck move inspired by a famous shout; no real person's name or likeness.
2. **Quack Attack** (`QuackAttack`): the scoring team lines up face to face with the other team and
   quacks at them three times (beak shockwaves, "QUACK!" words, the other team flinching back),
   then one mega quack blows the other team tumbling into the water.
3. **Geyser Launch** (`Geyser`): the water bubbles, the scorer sinks, and a geyser blasts them into
   the air; a flip at the top in slow motion with a sparkle burst, a belly flop, a giant splash that
   bounces the teammates, and the scorer floats dazed with spinning stars.

## Roll call

| Role | Task |
|---|---|
| PM | This plan; acceptance criteria below; BACKLOG update |
| Game designer | The three moves, timings and camera shots in `Config.Cutscene`; flow timings |
| Senior developer | `Match.scoreGoal` flow, majority skip votes, `Cutscene` remote, Celebration shop kind (save, equip, bots) |
| Builder | Not needed: staged on the existing pool (no new world parts) |
| UI and VFX | `GoalCutscene.luau` (clones, poses, cameras, VFX, letterbox, title card, shout word), skip pill text and vote count, shop tab + TRY IT |
| Audio | Four new empty slots (`CelebShout`, `CelebQuack`, `CelebGeyser`, `CelebWhoosh`) with search terms; Syed previews and picks |
| Growth | Free for everyone now (selling point, not paywall); later premium celebrations fit the shop's looks-only rule |
| Tester | Review for runtime errors, leaks (every clone/hidden part restored on all exits), exploit checks on the vote remote, phone layout |

## Acceptance criteria

- Every goal with a scorer plays that scorer's celebration for every player in the match, then the
  replay. Own goals go straight to the replay.
- Solo: one skip press skips the cutscene (and, pressed again, the replay). With 2+ people a phase
  ends only on a majority; the pill shows the count.
- Live ducks, name tags, team rings and the camera always come back (skip, end, kickoff, leaving to
  the menu, the server moving on early).
- The pick saves, shows in the shop with TRY IT, and bots use random celebrations.
- No sound plays until Syed approves ids. CI passes.
