# Sounds: what Syed needs to choose

## First eight
Pick these first: together they are most of what a fight sounds like. Send each as slot name plus id.

| # | Slot | Listen for | Search the Creator Store for |
|---|---|---|---|
| 1 | `GunOwn` (your pellet) | A tight, dry toy "pop" with no tail. It repeats many times a second, so it must never annoy | `pop short`, `bubble pop dry`, `cork pop small`, `toy cap gun` |
| 2 | `HitMark` (you hit) | A crisp, high tick that feels good. The game raises it 3% per hit in a row, so pick a clean single note | `hit marker`, `tick bright`, `wood block high`, `click high` |
| 3 | `Takedown` (you shoot one down) | A bright "ta-DING!" you would chase again. Everything else drops for a blink so it stands alone | `success ding`, `bell win short`, `arcade bonus ding`, `xylophone two notes` |
| 4 | `HitTaken` (you are hit) | A low, hollow plastic knock. The opposite of number 2, so you never mix them up | `plastic thud`, `hollow plastic hit`, `toy block knock` |
| 5 | `BoostStart` (boost) | A quick puff opening into a whoosh: a push in the back | `boost whoosh`, `whoosh start`, `air burst whoosh` |
| 6 | `Roll` (barrel roll) | One fast twirl of air, light and round | `twirl whoosh`, `fast swoosh`, `swish spin` |
| 7 | `CaptureOurs` (your team lights a room) | A big light-switch *clunk*, then a short proud rise | `light switch big`, `short fanfare up`, `victory sting short` |
| 8 | `RocketWarning` (a rocket is on you) | One short clean beep, mid-high. It repeats faster and higher as the rocket nears, and must cut through all of it on a phone | `lock on beep`, `radar beep`, `beep short` |

**Nothing is chosen yet. Every id is empty and the game is silent until Syed has listened to a sound and said yes.** No agent can hear, so everything here is a brief: what the sound is for and what to search. No candidate ids are listed because none have been looked up yet.

Slots and numbers: `src/shared/Config/Sounds.luau`. Playback: `src/client/Controllers/Audio.luau`.

## How to choose
1. Studio > Toolbox > Creator Store > Audio (or create.roblox.com > Creator Store > Audio).
2. Take sounds published by **Roblox** (its own library, ProSoundEffects, APM Music). Audio from other creators can be private and then fails silently.
3. Search the words in the table and listen on **phone speakers** as well as headphones. Phones lose deep bass, so pick sounds that still read when thin.
4. Send the slot name and id. It goes in as `id = "rbxassetid://<number>"`, with `length` set to the asset's real length (a sound longer than its `length` is cut off).
5. Hear it again in a published test place, in a real fight, before calling it done.

**Style:** toys in a house. Plastic, springs, corks, tin, marbles, wind-up motors, a toy brass band. Bright and funny, never real guns, real explosions, screams or sirens. Short and dry: the game adds distance itself.

## The next few
`EngineOwn`, `EngineOther`, `PlaneBurst`, `MomentMedal` (covers all the Moments), `CaptureTheirs`, `Win`, `UiTap`, and music `Match`.

## Engines and loops
Must loop with no click or audible seam.

| Slot | When | Should feel like | Length | Search words |
|---|---|---|---|---|
| `EngineOwn` | Your plane, all the time | Small wind-up or rubber-band motor purr, warm, not whiny: you hear it for hours. Must sound right from 0.8x to 1.45x speed | 1-4 s loop | `toy motor loop`, `small propeller loop`, `rc plane loop`, `electric fan motor loop` |
| `EngineBoost` | On top of your engine while boosting | Rushing air, light flutter | 1-3 s loop | `wind rush loop`, `air whoosh loop`, `turbine light loop` |
| `EngineOther` | Other planes, from where they are | Same family as yours, a bit buzzier so you can place it by ear | 1-3 s loop | `propeller buzz loop`, `toy plane loop`, `rc airplane` |
| `RocketLoop` | A flying bottle rocket | Fizzing sparkler | 1-2 s loop | `fuse loop`, `sparkler loop`, `fizz loop` |
| `TrainLoop` | The model train | Little electric train clicking over track | 2-6 s loop | `model train loop`, `toy train`, `train track clicks small` |
| `SteamLoop` | Kettle steam | Soft steam hiss | 2-4 s loop | `kettle steam loop`, `steam hiss soft` |
| `FanLoop` | Ceiling fan running | Slow whup-whup | 2-4 s loop | `ceiling fan loop`, `fan whoosh slow` |
| `WindLoop` | Front door open | Gusty draft | 3-6 s loop | `wind gust loop`, `draft wind indoor` |

## Flying

| Slot | When | Should feel like | Length | Search words |
|---|---|---|---|---|
| `BoostStart` | You start boosting | Cork-pop into a whoosh | 0.5 s | `whoosh start`, `boost whoosh`, `cork pop whoosh` |
| `BoostEmpty` | Your boost runs out | Sputter, small wheeze | 0.4 s | `engine sputter short`, `air puff`, `deflate short` |
| `Roll` | You barrel roll | Quick twirl through the air | 0.5 s | `swish spin`, `twirl whoosh`, `fast swoosh` |
| `BounceOwn` | You bump something lightly | Plastic boink, slightly funny | 0.35 s | `plastic bounce`, `toy bonk`, `ping pong hit` |
| `Bounce` | Someone else bumps | The same, plainer | 0.35 s | `plastic knock`, `plastic tap` |
| `CrashOwn` | You hit a wall hard | Plastic crunch and rattle | 0.6 s | `plastic crash small`, `toy drop rattle` |
| `FlyBy` | A plane passes very close | Buzzy whoosh | 0.7 s | `flyby whoosh`, `pass by fast`, `rc plane pass` |
| `Launch` | You take off from the shelf | Spring release and rising whirr | 1 s | `spring launch`, `slingshot launch`, `wind up release` |

## Weapons

| Slot | When | Should feel like | Length | Search words |
|---|---|---|---|---|
| `GunOwn` | Each of your pellets, many a second | Tight toy "pop". No tail at all | under 0.15 s | `pop short`, `cap gun toy`, `pea shooter`, `bubble pop dry` |
| `Gun` | Others' pellets | Lighter, thinner pop | under 0.15 s | `pop small`, `tick pop`, `air pop` |
| `Whiz` | An enemy pellet just misses you | Tiny zip | 0.3 s | `zip by`, `whiz short`, `small swish` |
| `RocketLaunch` | Bottle rocket fired | Fizz and rising whistle | 0.8 s | `bottle rocket launch`, `firework whistle short` |
| `RocketBoom` | It goes off | Party-popper bang, bits scattering | 1.1 s | `party popper`, `cartoon explosion small`, `firecracker pop` |
| `BandTwang` | Rubber band blaster fired | Big elastic twang | 0.35 s | `rubber band twang`, `elastic snap`, `boing short` |
| `BandSnap` | A band lands | Little slap | 0.2 s | `rubber band snap`, `elastic slap` |
| `MarbleDrop` | Marble bomb released | Glassy clink and falling slide | 0.6 s | `marble drop`, `glass marble`, `slide whistle down short` |
| `MarbleBoom` | It bursts | Many marbles scattering on wood | 1.1 s | `marbles spill`, `glass beads scatter`, `marbles floor` |
| `TackDrop` | Tacks left behind | Metal sprinkle | 0.4 s | `pins drop`, `thumbtacks`, `small metal scatter` |
| `TackPop` | Someone hits one | Balloon pop | 0.4 s | `balloon pop`, `pop sharp` |
| `FireworkLaunch` | Train prize fired | Huge fizzing take-off, heard everywhere | 1.2 s | `firework launch`, `rocket whistle rise` |
| `FireworkBoom` | It bursts | Deep pop, then glittering crackle. The biggest bang in the game | 2.2 s | `firework burst crackle`, `firework explosion glitter` |
| `PelletHit` | A pellet hits the house | Dry tick on wood or plastic | 0.12 s | `tick wood`, `plastic tick`, `pebble hit` |
| `PlaneHit` | A pellet hits any plane | Hollow plastic tock | 0.15 s | `plastic hit hollow`, `toy block knock` |

## Your fight
These play loud and clear and must never be confused with each other.

| Slot | When | Should feel like | Length | Search words |
|---|---|---|---|---|
| `HitMark` | You hit someone, as the pellet lands. Climbs 3% per hit in a row, up to 24% | Crisp, high, satisfying tick, one clean note. Heard thousands of times | under 0.12 s | `hit marker`, `tick bright`, `click high` |
| `HitTaken` | You are hit | Lower plastic knock, clearly "ouch" | 0.25 s | `plastic thud`, `hit dull short`, `toy hit` |
| `LowHealth` | You drop to about a third of your health | Two worried toy beeps | 0.8 s | `low battery toy`, `warning beep soft double` |
| `RocketWarning` | A rocket is chasing you: repeats, faster and higher as it nears | One short clean beep. Mid-high, so phones carry it; must cut through everything | under 0.12 s | `beep short`, `radar beep`, `lock on beep` |
| `PlaneBurst` | Any plane bursts | A box of bricks popping apart | 1.2 s | `toy bricks spill`, `plastic pieces scatter`, `toy break apart` |
| `DownOwn` | You are shot down | Comic falling whistle ending in a clatter. Funny, not sad | 1.2 s | `slide whistle down`, `cartoon fall` |
| `Takedown` | You shoot someone down. Everything else drops for 0.2 s. Others' downs have only `PlaneBurst` | Bright two-note "ta-ding!" | 0.7 s | `success ding`, `bell win short`, `toy xylophone two notes` |
| `Assist` | You helped | A softer single note of the same | 0.4 s | `ding soft`, `xylophone note` |
| `Streak` | Several in a row; rises in pitch each time | Quick rising toy brass or xylophone | 1 s | `combo rise`, `xylophone up`, `fanfare tiny` |

## Moments
One family: the same toy instrument, each a step higher and richer than the one before, in this order. Approve only `MomentMedal` and all of them play it, higher each time; give any its own id later. When several land at once only the highest is heard, just after the kill sting.

| Slot | When | Should feel like | Length | Search words |
|---|---|---|---|---|
| `MomentMedal` | A medal, and the family's base note | Small glockenspiel flourish. Must still sound good at 1.8x speed | 0.9 s | `glockenspiel short`, `xylophone flourish`, `achievement small` |
| `MomentSlipped` | Your roll shook off a rocket | Same, with a cheeky swish | 0.7 s | `swish chime`, `whoosh ding` |
| `MomentThread` | A down while nearly beaten yourself | Same, a breath of relief | 0.8 s | `chime relief`, `phew sparkle` |
| `MomentWingmates` | You and a friend together | Two notes in harmony | 0.9 s | `two note chime`, `harmony bell` |
| `MomentPayback` | You got the one who got you | Same, with a wink | 0.9 s | `cheeky sting`, `ta da small` |
| `MomentEnder` | You ended a streak | A stamp and a chime | 0.9 s | `stamp chime`, `impact bell short` |
| `MomentDouble` | Two downs | Two quick rising notes | 0.9 s | `two notes up`, `combo two` |
| `MomentLast` | Capture in the last 10 s | Alarm-clock bell and a rise | 1.1 s | `bell rise short`, `clutch win sting` |
| `MomentTriple` | Three downs | Three quick rising notes | 1.1 s | `three notes up`, `combo three` |
| `MomentStorm` | Four or more: HOUSE STORM | The whole toy band at once | 1.6 s | `mini fanfare big`, `toy band hit`, `epic combo` |

## House surprises and secrets

| Slot | When | Should feel like | Length | Search words |
|---|---|---|---|---|
| `SurpriseWarning` | 5 s before a surprise | "What's that?": a wobbling, rising toy tremble | 1.5 s | `suspense riser short`, `mystery rise`, `marimba tremolo` |
| `SurpriseBlackout` | The lights go out | Big switch off, power sagging, one night-time owl or chime. Magical, not scary | 1.5 s | `power down`, `lights off`, `night chime` |
| `SurpriseGolden` | A room turns gold | Shower of golden sparkle | 1.5 s | `gold shimmer`, `magic sparkle big`, `treasure reveal` |
| `SurpriseRockets` | Rockets for everybody | Fuses lighting, several whistles | 1.5 s | `fireworks whistle several`, `fuse light` |
| `SurpriseEnd` | Back to normal | Soft reverse of the above | 0.8 s | `sparkle down`, `power up soft` |
| `SecretFound` | You flew a secret stunt line | Hush, then a delighted "aha!" of chimes | 1.6 s | `secret found`, `discovery chime`, `puzzle solved` |

## Match

| Slot | When | Should feel like | Length | Search words |
|---|---|---|---|---|
| `CaptureOurs` | Your team takes a room | Big light-switch *clunk*, then a proud rising sting | 1.3 s | `light switch big`, `short fanfare up`, `victory sting short` |
| `CaptureTheirs` | The enemy takes a room | The same *clunk*, then a falling sting. Tell them apart without looking | 1 s | `fail sting short`, `brass down short` |
| `RoomLock` | A taken room locks, just after the capture sting; from its switch | Small padlock snapping shut | 0.35 s | `padlock close`, `lock click`, `latch snap` |
| `RoomUnlock` | The lock runs out: the room can be taken again | The same padlock springing open, brighter, a little "go!" | 0.5 s | `padlock open`, `unlock click`, `latch open` |
| `RoomBlocked` | You fly the ring of a room that is still locked | Soft, dull buzz: "not yet", never a telling-off | 0.3 s | `buzz soft short`, `denied soft`, `wrong gentle` |
| `FireworkRoom` | The firework takes the room it bursts in, over the capture sting | Crackle turning into a shower of sparkles and a proud note | 1.6 s | `firework crackle sparkle`, `magic burst`, `grand reveal short` |
| `Countdown` | Last 3 s of warmup; 10 to 4 before the end | Kitchen-timer tick, wooden | 0.15 s | `wood block`, `clock tick loud`, `kitchen timer tick` |
| `CountdownLast` | 3, 2, 1. Empty: `Countdown`, higher | The same tick with a bell on top | 0.25 s | `timer tick bell`, `countdown beep final` |
| `MatchStart` | The fight begins | Referee whistle or tiny bugle | 1.5 s | `toy bugle`, `whistle start`, `race start horn` |
| `FinaleStart` | Last minute, double points | Alarm clock ring into a drum roll: "now it counts!" | 2 s | `alarm clock ring short`, `drum roll hit`, `final round` |
| `Win` | End beat, your team wins: camera on the best pilot, confetti | Toy marching band triumph. The first 3 s must be the good part | 3-4 s | `victory fanfare`, `marching band win`, `triumph short` |
| `Lose` | End beat, your team loses | Friendly "aww, next time", not gloomy, ends looking up | 2-3 s | `game over light`, `trombone sad short` |
| `Draw` | A tie | A shrug: ends on an unresolved note | 2 s | `neutral jingle`, `result jingle` |
| `TrainWhistle` | The train is coming | Toy train "toot-toot" | 1.8 s | `toy train whistle`, `steam whistle small` |
| `DomePop` | The glass dome over the train's prize pops: the race is on | Big cork out of a bottle and a glassy ring | 0.8 s | `cork pop big`, `glass dome ring`, `bottle pop` |
| `TrainPrize` | Someone grabbed the firework | Latch pop and a sparkle | 1 s | `prize sparkle`, `chest pop`, `item special` |
| `Notice` | A small message appears | Soft blip | 0.4 s | `notification soft`, `blip` |

## Pickups and house changes

| Slot | When | Should feel like | Length | Search words |
|---|---|---|---|---|
| `PickupWeapon` | You get a special | Click-clack, loaded | 0.5 s | `item pickup click`, `toy load`, `equip click` |
| `PickupGold` | You get a gold pickup with double ammo | The `PickupWeapon` click twice, with a golden shimmer | 0.8 s | `gold pickup`, `power up shimmer`, `rare item` |
| `PickupRepair` | You get glue | Squelchy squeeze and a happy note | 0.6 s | `glue squeeze`, `squelch short`, `heal chime` |
| `PartsGrab` | You collect parts | Plastic bricks rattling into a cup. Often repeated | 0.35 s | `plastic pieces pick up`, `lego like click`, `coin plastic` |
| `KettleOn` | Kettle starts steaming | Whistle building up | 1.5 s | `kettle whistle short`, `kettle boil` |
| `FanOn` | Ceiling fan switches on | Pull-cord click and spin-up | 1 s | `pull chain click`, `fan start` |
| `DoorOpen` | Front door blows open | Door bang and a gust | 1.3 s | `door burst open`, `door wind slam` |
| `RoomEventOff` | Any of these ends | Quiet wind-down | 0.6 s | `power down soft`, `wind down short` |

## Menus
UI code plays these with `Audio.play("<slot>")`. One family: wood and plastic taps.

| Slot | When | Should feel like | Length | Search words |
|---|---|---|---|---|
| `UiTap` | Any button | Light plastic click | under 0.1 s | `UI click soft`, `plastic click` |
| `UiHover` | Mouse or gamepad moves to a button | Barely there tick | under 0.08 s | `UI hover`, `tick soft` |
| `UiOpen` / `UiClose` | A panel opens / closes | Drawer slides out / in: a pair | 0.25 s | `drawer slide short`, `UI open`, `paper slide` |
| `UiError` | Not allowed, not enough parts | Soft double knock, not harsh | 0.3 s | `UI error soft`, `denied soft` |
| `UiPlay` | The Play button | Switch flick and propeller spin-up | 0.8 s | `game start whoosh`, `propeller start short` |
| `UiEquip` | Put on a plane or look | Snap into place | 0.3 s | `equip snap`, `click lock` |
| `UiBuy` | A look bought with parts | Parts pouring out, one bright ding | 0.6 s | `purchase ding`, `shop buy` |
| `UiClaim` | A goal or daily reward claimed | Prize box pop and sparkle | 1 s | `reward claim`, `gift open` |
| `UiCount` | Results numbers counting up | Tiny ratchet tick | under 0.08 s | `counter tick`, `ratchet tick` |
| `UiGoalDone` | A daily goal is completed | Stamp on paper and a chime | 0.9 s | `stamp`, `achievement small` |
| `PieceSnap` | SNAP IT ON: a kit piece snaps onto the plane, on results or at the workbench | **The best click in the game.** Deep, crisp plastic snap | 0.4 s | `plastic snap`, `click satisfying`, `toy brick click` |
| `KitDone` | KIT COMPLETE | Proud fanfare over a propeller starting | 3 s | `unlock fanfare`, `new item reveal` |
| `NewBest` | The NEW BEST stamp lands | Rubber stamp thump and a bright ping | 1 s | `stamp thump`, `new record`, `high score` |
| `LevelPick` | You choose a look for a level | Ribbon pulled off a present | 1 s | `gift open`, `ribbon unwrap`, `choose confirm` |
| `LevelUp` | You gain a level | Rising xylophone run | 1.3 s | `level up`, `xylophone glissando` |

## Music
Loops, no vocals, instrumental, light enough to hear a fight over. An empty `Finale` keeps `Match` playing; an empty `Results` uses `Menu`. So one track for `Match` and one for `Menu` is enough to start.

| Track | When | Should feel like | Length | Search words |
|---|---|---|---|---|
| `Menu` | Home screen, workbench | Cosy tinkering: pizzicato, glockenspiel, brushes, 90-105 BPM | 1.5-3 min | `playful pizzicato`, `whimsical curious`, `toy workshop` |
| `Match` | The fight | Cheeky swing or surf chase, 125-140 BPM, not much bass | 2-3 min | `caper chase`, `spy surf playful`, `big band swing light` |
| `Finale` | Last minute | The same mood pushed faster with snare drums, 145-160 BPM | 1-1.5 min | `frantic chase comedy`, `fast swing chase` |
| `Results` | After the match | Relaxed, happy | 0.5-2 min | `happy light loop`, `celebration easy` |

## The mix
- **Buses:** Music, Engines, World, Ui, Alerts, and Key (your downs, Moments, the rocket warning), which nothing ducks. Settings has two sliders: `Music` and `Sfx` (everything but music).
- **Ducking:** the rocket warning halves engines and music. Your own down drops everything else for 0.2 s. Captures and the train push music to a third. Start, finale, win and lose nearly mute it.
- **Voices:** at most 18 short sounds and 7 loops at once, plus music. When full, less important sounds give way: wall ticks first, warnings never to a lesser sound.
- **Crowding:** at most 3 Key, 5 Alerts, 4 menu and 12 world sounds at once.
- **Engines:** yours is always heard; of the others only the nearest few. Pitch follows speed and bends as a plane passes.
- All volumes were set without hearing them. Expect a tuning pass once real sounds are in.
