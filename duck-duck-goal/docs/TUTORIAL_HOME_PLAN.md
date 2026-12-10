# Tutorial and home screen: plan

Syed's ask (2026-12-10): a very pleasing first-join tutorial that teaches how to play and ends with the
player scoring their first goal and seeing its replay; then a home screen with Play vs bots / Co-op
(each with Easy, Medium, Hard), Play vs real people, and Invite friends. PC and tablet first.

## How the servers are organised

| Server | How you get there | What runs |
|---|---|---|
| **Home / Online** (public server) | Joining the game | Home screen over a slow fly-over of the live match. **Play online** puts you in this server's 3v3 match against real people; bots fill empty spots until people join. |
| **Bots** (reserved server) | Play vs bots or Co-op | You (and your squad) on Blue, bots fill the rest. Red bots play at the picked difficulty. |
| **Tutorial** (reserved server, solo) | First join, or "How to play" on the home screen | The guided lesson, ending in your first goal and its replay. |

Teleports use `TeleportService:TeleportAsync` with `ShouldReserveServer`. A branded loading card is
shown through the teleport (`SetTeleportGui` and `ReplicatedFirst`), so the hop feels like one screen.
**In Studio teleports don't work**, so the server switches its own mode in place instead
(`Config.Session`). The same in-place switch is the fallback when a live teleport fails and the
player is alone on the server.

Saving uses the shop thread's `PlayerData` flags: `TutorialDone`, `Difficulty`.

## Tutorial (designer spec)

Solo, in the real stadium. A card at the top centre shows the step title, one line of how-to text
matched to the device (keyboard, gamepad, touch), and progress dots. Each target is a big glowing
hoop with a pulsing arrow above it; the camera's ball cam aims at the target. Finishing a step plays
a sparkle burst, a "Nice!" pop and moves on. Hints appear if a step takes long.

1. **Welcome**: "Hi! Let's learn to play. It takes about a minute." (auto, 3 s)
2. **Swim** to a hoop on the water.
3. **Boost**: hold boost and zoom to a far hoop (must boost on the way).
4. **Dive**: hold dive to go under a hoop deep in the water, let go to burst out.
5. **Jump** through a hoop in the air (tip: press jump again in the air to dash).
6. **Bump the ball**: the ball drops in front of you.
7. **Score**: push it to the RED goal and jump under it to dunk. The goal's suction is stronger in
   the tutorial and grows if it takes long; after a while the ball is set up right under the goal.
8. **DUNCK!** banner and the goal replay (the real match flow).
9. **Done**: confetti, "You're ready!", then Home. `TutorialDone` is saved; Skip is always available.

## Home screen (designer spec)

Full screen over the stadium fly-over. Left: big logo and a short line. Right: three big cards.
- **Play vs bots**: Easy / Medium / Hard chips, then PLAY.
- **Co-op**: you plus up to two people on this server against bots. Invite people here (they get a
  Join / No card), or invite Roblox friends (Roblox invite prompt, they land in your server and get
  your squad invite). Pick difficulty; the squad leader presses START.
- **Play online**: joins this server's match. Shows how many people are playing.
Bottom row: **How to play** (replays the tutorial) and **Invite friends**. The Bread/SHOP button
(top right) stays usable over the home screen. In a match, a small **Menu** button under the logo
has Home and How to play.

## Home screen redo (round 2, after Syed's playtest)

Syed: "the game menu ... looks very lackluster ... no 3D design, no proper flow of buttons". New
target: a top-Roblox-game menu.
- **3D showroom** behind every menu screen (`MenuStage`): your duck on a turning, glowing podium in
  what you've equipped; on the Vs bots and Co-op screens all three podiums show the rival bots or your squad, floating beach
  balls, spotlights, sparkles, bubbles, a curved sky wall; the camera glides to a shot per screen.
- **Flow**: Main (one big PLAY; How to play, Invite, Customize smaller) -> Modes (three tall cards)
  -> Vs bots (difficulty rows, rivals rise in 3D, START) or Co-op (squad on podiums, invite panel,
  difficulty, START). Online joins straight from its card. BACK on every sub screen.
- **Juice**: keycap buttons (lift on hover, sink on press, ring on click, shine on primary ones),
  staggered spring-in of cards and buttons, slide and fade between screens, sparkle puff when a
  duck lands on a podium.
- Roll call for this round: PM (this section), designer (rival line-ups, shots, colours in
  `Config.Home`), UI and VFX (`Home`, `MenuStage`, `UiKit.chunky`), audio (new empty `UiSwoosh`
  slot), senior dev (no server change), builder (none: the stage is client-local), growth (none:
  no monetization change; CUSTOMIZE only opens the existing shop), tester (review below).
- Acceptance: home opens on Main over the 3D stage; PLAY -> Modes -> Bots/Co-op -> START all work;
  BACK and Backspace/B go back; your equipped hat shows on the podium and updates live; the camera
  returns to the duck camera on entering a match; nothing sits bottom-right in a match.

## Bot difficulty

`Config.Bots.Difficulty.Easy/Medium/Hard`: think rate, aim error, top speed share, boost use, jump
and dunk eagerness, ball lead. Opponents use the picked level; your bot teammates stay Medium. Online
servers use Medium.

## Roll call

| Role | Task |
|---|---|
| PM | This plan, acceptance criteria below, BACKLOG, sign-off |
| Game designer | Tutorial steps, hoop positions, hint timings, difficulty numbers (Config) |
| Senior developer | `Session` (modes, teleports, squads, lobby remote, saving), `Tutorial` (steps, checks), Match join/leave/restart, Bots difficulty, Ball suction scale |
| Builder | Nothing in the arena changes; hoops are client visuals |
| UI and VFX | `Home` (home screen, co-op squad, invites, in-match menu, teleport card), `TutorialUi` (step card, hoops, arrows, bursts, finish), `ReplicatedFirst` loading card |
| Audio | Tutorial chime / step / finish slots added to `Config.Sounds`, empty until Syed approves |
| Growth | Invite prompt use follows Roblox rules (player-initiated only, no rewards for inviting); first-session retention via the tutorial |
| Tester | Review for runtime errors, remote abuse (lobby actions, squad invites), leaks, teleport failures, Studio fallback |

## Acceptance criteria

- A new player sees the welcome card first and the tutorial starts by itself; it can be skipped.
- Each step completes only by doing the move; the last step ends in a real goal, DUNCK banner and
  replay; then the finish card and home. Joining again goes straight to home.
- Home has Play vs bots and Co-op with Easy / Medium / Hard, Play online, How to play, Invite
  friends. Each one works in Studio (in-place) and live (teleport).
- Hard bots score noticeably more than Easy ones.
- The HUD and touch buttons are hidden on the home screen; nothing new sits over the bottom-right.
- All new remotes validate types and are rate-limited; CI passes.
