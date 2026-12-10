# Sounds for Duck Duck Goal

Only Roblox-licensed audio from the Creator Store is allowed. **Nothing goes live until Syed has heard and approved it.** Every `Id` in `Config.Sounds` / `Config.Music` stays `""` (silent) until then. Claude can't listen to audio, so this page describes what the trailer has and what each slot should sound like.

## What the trailer's audio does (measured from the file, not heard)
- **0 to 26 s (gameplay):** quiet game sound around -30 dB: splashes, hits and boost, with no loud music bed.
- **23 to 24 s (the DUNCK):** a clear jump in loudness, the goal hit plus a cheer.
- **27 to 38 s (replay and logo):** music comes in much louder (around -15 dB), with a strong beat at roughly 160 BPM (or 80 BPM half-time). It's upbeat and energetic, then cuts at the Steam card.

## Slots
| Slot | When it plays | Should sound like | Search terms |
|---|---|---|---|
| `Splash` | A duck lands in or leaves the water fast | A short cartoony water plop or splash, no long tail | `water splash small`, `plop`, `cartoon splash` |
| `BigSplash` | The ball slaps the water, a big landing | A bigger, wetter splash | `water splash big`, `cannonball` |
| `BallHit` | Normal touch on the beach ball | A rubbery "boing" or "bonk" of an inflatable ball | `beach ball`, `rubber ball bounce`, `inflatable hit` |
| `BallHitHard` | A hit over 70 km/h | The same, but punchier, with a whoosh | `ball kick hard`, `punchy hit`, `whoosh hit` |
| `Boost` (loop) | While boosting | A water-jet or motorboat whoosh that loops cleanly | `jet ski`, `water jet`, `boost loop`, `motor boat loop` |
| `Jump` | Jump or dodge | A light spring or "boing", short | `jump cartoon`, `spring boing` |
| `Quack` | The QUACK button / E key (any duck that quacks, 3D) | A friendly rubber-duck squeak or quack | `rubber duck squeak`, `duck quack cartoon` |
| `Goal` | DUNCK! | A stadium horn or arcade "goal" stinger, big and happy | `goal horn`, `stadium horn`, `score fanfare` |
| `CrowdLoop` (loop) | Always, quietly | A stadium crowd murmur | `crowd ambience stadium`, `arena crowd loop` |
| `CrowdCheer` | After a goal | A crowd roar and cheer, 2 to 4 s | `crowd cheer`, `stadium cheer` |
| `Countdown` | 3, 2, 1 | A beep or tick, with the "GO" whistle as the last one | `countdown beep`, `race countdown` |
| `Whistle` | Kickoff and full time, until a horn is picked | A referee whistle | `referee whistle`, `sports whistle` |
| `Horn` | GO after the 3-2-1, and full time | A stadium air horn, Rocket League style | `stadium horn`, `air horn` |
| `CrowdGasp` | A near miss at a goal mouth ("OOOH!") | A crowd "ooooh" gasp, 1 to 2 s | `crowd ooh`, `crowd gasp`, `crowd aww` |
| `Trick` | Our own trick callout (AERIAL!, SCREAMER!...) | A short bright arcade chime or sparkle, not too loud | `arcade bonus`, `sparkle chime`, `combo ding` |
| `Bonk` | A hard bump into another duck | A soft rubbery squeaky bonk | `rubber squeak`, `cartoon bonk`, `squeaky toy` |
| `Emote` | Any duck plays an emote (3D) | A tiny happy pop or whoosh | `pop cartoon`, `ui pop`, `whoosh small` |
| `Underwater` (loop) | While the camera is under water | A muffled underwater ambience with bubbles | `underwater ambience`, `bubbles loop` |
| `Music` | Menus and results, quietly during play | Upbeat, energetic and fun, 150 to 165 BPM (or half-time 80), no vocals | `upbeat sports`, `energetic pop`, `game show`, `fun action` |
| `DunkConfetti` | Confetti Cannon dunk explosion | Two party-popper or cannon pops with a sparkly tail | `party popper`, `confetti cannon`, `celebration pop` |
| `DunkBubbles` | Bubble Burst dunk explosion | One big wet bubble pop, then fizzing | `bubble pop big`, `bubbles burst` |
| `DunkFireworks` | Fireworks dunk explosion | Rocket whistles and bright bangs with crackle | `fireworks`, `firework burst`, `rocket whistle` |
| `ChestOpen` | The free chest opens on the reward card | A short magical reveal sting | `chest open`, `reward reveal`, `treasure` |
| `Purchase` | A shop purchase goes through | A cheerful coin or cash-register ding | `purchase`, `coin collect`, `ka-ching` |
| `TutorialStep` | A tutorial step is done ("NICE!") | A bright, short success chime | `success chime`, `level up short`, `correct answer` |
| `TutorialFinish` | The tutorial is finished | A happy little fanfare, 1 to 2 s | `victory fanfare short`, `win jingle` |
| `UiClick` | Home screen buttons | A soft, bubbly click or pop | `ui click`, `bubble pop small`, `button pop` |
| `UiSwoosh` | A home menu screen slides in | A soft, quick whoosh | `whoosh soft`, `swipe`, `ui transition` |
| `UiInvite` | A squad invite arrives | A friendly two-note notification | `notification`, `invite ding` |

## Next step
The Creator Store can't be reached from Claude's cloud session. The options are for Syed to pick in Studio's Toolbox, or for Claude to search the store in the Claude app's browser on his PC (only with his OK) and put together a preview place with 2 or 3 candidates per slot. Either way, Syed listens and approves before any id goes into `Config.luau`.

## Wave 2 slots (Dec 10, all empty until picked)
| Slot | When it plays | Should sound like | Search terms |
|---|---|---|---|
| `Squeak` | Rubber-duck squeak on every ball hit and bump (signature sound) | A short, high rubber-duck squeak | `rubber duck squeak`, `squeaky toy` |
| `DiveIn` | A duck dives under | A quick gloop/plunge into water | `water plunge`, `dive splash`, `gloop` |
| `BurstOut` | A duck bursts out of the water after a dive | A whooshy splash bursting upward | `water burst`, `splash up`, `geyser` |
| `StripWhoosh` | A duck or the ball rides a boost strip | A fast rising whoosh | `speed whoosh`, `boost pad`, `whoosh rise` |
| `SuctionHum` | Looped near a goal, rising as the ball gets close (warns defenders) | A low vacuum hum that can pitch up | `vacuum loop`, `suction hum`, `machine hum loop` |
| `Tick` | Each of the last 10 seconds of the match | A crisp clock tick | `clock tick`, `timer tick` |
| `Buzzer` | Full-time buzzer at 0:00 | A classic arena buzzer | `buzzer`, `game over buzzer`, `basketball buzzer` |
| `CameraFlash` | Paparazzi camera flashes during goal replays | A short camera shutter click with flash pop | `camera shutter`, `camera flash` |
| `NewItem` | A new hat/item is given (starter hat, chest item) | A sparkly unlock sting | `item unlock`, `reward sparkle` |
| `AwardPop` | Each award badge pops on the results screen | A bright pop or ding | `badge pop`, `award ding` |
| `ResultsWin` | Results screen, your team won | A short victory jingle | `victory jingle`, `win fanfare short` |
| `ResultsLose` | Results screen, your team lost (friendly, not sad) | A cheeky 'aww, next time' jingle | `game over cute`, `try again jingle` |
| `CountdownTick` | Next-kickoff countdown on the results screen | A soft tick | `soft tick`, `ui tick` |
| `BonkSpin` | A duck spins out after a Quack Bonk | A cartoon squeak plus twirl | `cartoon spin`, `dizzy`, `slide whistle` |
| `BuzzerBeater` | A goal scored after 0:00 (buzzer-beater) | A big crowd roar stinger | `crowd roar`, `stadium roar` |
| `Sploosh` | The SPLOOSH comic word on a big splash | A juicy cartoon splash | `cartoon splash`, `sploosh` |
| `LevelUp` | You reach a new level | A rising level-up fanfare | `level up`, `power up` |
| `QuestDone` | A daily quest is completed | A satisfying check/ding | `quest complete`, `task done chime` |
| `StreakDay` | Daily streak reward claimed | A warm coin-sparkle sting | `daily reward`, `coin sparkle` |
| `Unlock` | A collection duck or name-tag style unlocks | A magical unlock shimmer | `unlock`, `magic shimmer` |
| `GoldenStart` | A Golden Ball event starts | A shiny announcement fanfare | `announcement fanfare`, `golden chime` |
| `Crown` | You take the server crown | A regal little trumpet | `crown`, `royal fanfare short` |
| `RankUp` | You go up a ranked tier | A triumphant rank-up sting | `rank up`, `promotion fanfare` |

## Goal celebration slots (Dec 10, all empty until picked)
| Slot | When it plays | Should sound like | Search terms |
|---|---|---|---|
| `CelebShout` | The Quackuuu! duck lands and shouts | A long, triumphant cartoon duck shout or a crowd-style "woooo" (no real person's voice) | `cartoon duck yell`, `goofy yell`, `victory shout cartoon` |
| `CelebQuack` | Each beat of Quack Attack (and the mega quack) | A loud, honking duck quack, punchy | `duck quack loud`, `goose honk`, `cartoon quack` |
| `CelebGeyser` | The geyser blasts the scorer up | A rushing water eruption | `geyser`, `water eruption`, `water jet blast` |
| `CelebWhoosh` | The leap/spin and the geyser launch | A fast rising whoosh | `whoosh fast`, `spin whoosh`, `swoosh rise` |
