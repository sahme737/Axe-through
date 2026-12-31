# Sounds: what Syed needs to choose

## First eight
Choose these first: they are most of what "Smash their base!" sounds like, and four of them also fill in for sounds not chosen yet. Send each as slot name plus id.

| # | Slot | Listen for | Search the Creator Store for |
|---|---|---|---|
| 1 | `GunOwn` (your pellets) | A tight, dry toy "pop" with no tail. It repeats many times a second, so it must never annoy | `pop short`, `bubble pop dry`, `cork pop small`, `toy cap gun` |
| 2 | `HitMark` (you hit) | A crisp, high tick that feels good. It climbs 3% per hit in a row, so pick one clean note | `hit marker`, `tick bright`, `wood block high`, `click high` |
| 3 | `SmashCardboard` (cereal box, crate, popcorn, parcels) | A box bursting with stuff rattling out: the first laugh of the match. Also covers paper things | `cardboard box crush`, `cereal box spill`, `box burst`, `popcorn spill` |
| 4 | `SmashCrockery` (plates, teapot, fruit bowl) | A cartoon clatter of plates, more slapstick than accident. Also covers glass, and a fort toppling | `plates crash cartoon`, `dishes clatter`, `crockery break comedy` |
| 5 | `Battery` (you collect one) | One bright plink. The game plays up to four in a run, higher as the bar fills, so a single clean note again | `coin plink`, `collect ding short`, `marimba note`, `pickup blip` |
| 6 | `PowerUp` (your plane grows) | The best feeling in the match: a wind-up key cranking, then a big happy "ta-daa" | `power up arcade`, `wind up toy then fanfare`, `level up big` |
| 7 | `Takedown` (you shoot a plane down) | A bright "ta-DING!" you would chase again. Everything else drops for a blink | `success ding`, `bell win short`, `arcade bonus ding` |
| 8 | `KnockOut` (a whole base falls) | The longest, silliest crash there is: tins, spoons, plates, and one last wobbling lid | `kitchen crash long`, `cartoon crash pots`, `pan lid wobble`, `everything falls comedy` |

**A first set is in the game (2026-12-28), chosen by name, length and tags. Nobody had listened to it when it went in.** Syed asked for that and swaps what he dislikes by ear. Ids and names: `Sounds.Picks` at the bottom of the config; all from ProSoundEffects, APMOfficial or Roblox. Weakest matches: `EngineOwn`, `TrainLoop`, `RocketBoom`, `BandTwang`, `FireworkBoom`, `KnockOut`, `PlaneBurst`, `Lose`, `UiClose`.

**Syed's own picks (2026-12-28, 5:31 PM):** EngineOwn, EngineOther, TrainLoop, Roll, BounceOwn, Bounce, Launch, GunOwn, Gun, Whiz, RocketLaunch, RocketBoom, PlaneHit, PlaneBurst, DownOwn, marked in the config. Everything else stays as it was until he says so.

**Second round of his picks (2026-12-30, 3:19 PM):** Roll, BounceOwn, Bounce, FortHitTheirs, BreakingTheirs, BreakingOurs, BaseHit, LowHealth, RocketWarning, PlaneBurst, DownOwn, Takedown, MomentMedal, FightStart, UiTap, mission done, mission failed, Streak and MomentStorm (3:36 PM) and the other team's win, marked in the config. **Before publishing, replace the ones taken from other games or apps** (Ready or Not, Bite By Night, Runker 51, Medal: marked in the config; Syed keeps the Call of Duty line and swaps it only if someone claims it), and check that every sound uploaded by another player plays in a published place.

Slots and numbers: `src/shared/Config/Sounds.luau`. Playback: `src/client/Controllers/Audio.luau`.

## How to choose
1. Studio > Toolbox > Creator Store > Audio (or create.roblox.com > Creator Store > Audio).
2. Take sounds published by **Roblox** (its own library, ProSoundEffects, APM Music). Audio from other creators can be private and then fails silently.
3. Search the words in the table and listen on **phone speakers** as well as headphones. Phones lose deep bass, so pick sounds that still read when thin.
4. Send the slot name and id. It goes into `Sounds.Picks` as `{ id, seconds, name }`; a recording longer than its slot is faded out. Loops also get their steady part in `Sounds.LoopParts`.
5. Hear it again in a published test place, in a real fight, before calling it done.

**Style:** toys in a house. Plastic, springs, corks, tin, marbles, wind-up motors, a toy brass band. Bright and funny, never real guns, real explosions, screams or sirens. Short and dry: the game adds distance itself.

## The next few
`RocketWarning`, `HitTaken`, `BaseHit`, `SmashSqueak`, `SmashSpring` (also covers the wind-up toys), `BreakingTheirs` and `BreakingOurs` (also cover jobs won and lost), `EngineOwn`, `EngineOther`, `PlaneBurst`, `MomentMedal` (covers all the Moments), `Win`, `UiTap`, and music `Match`.

## Engines and loops
Must loop with no click or audible seam.

| Slot | When | Should feel like | Length | Search words |
|---|---|---|---|---|
| `EngineOwn` | Your plane, all the time | Small wind-up or rubber-band motor purr, warm, not whiny: you hear it for hours. Its pitch is your speed lever, so it must sound right from 0.65x (slow, lazy putter) to 1.75x (full boost) | 1-4 s loop | `toy motor loop`, `small propeller loop`, `rc plane loop`, `electric fan motor loop` |
| `EngineBoost` | On top of your engine while boosting | Rushing air, light flutter | 1-3 s loop | `wind rush loop`, `air whoosh loop`, `turbine light loop` |
| `EngineOther` | Other planes, from where they are | Same family as yours, a bit buzzier so you can place it by ear | 1-3 s loop | `propeller buzz loop`, `toy plane loop`, `rc airplane` |
| `RocketLoop` | A flying bottle rocket | Fizzing sparkler | 1-2 s loop | `fuse loop`, `sparkler loop`, `fizz loop` |
| `TrainLoop` | The model train | Little electric train clicking over track | 2-6 s loop | `model train loop`, `toy train`, `train track clicks small` |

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
| `FireworkLaunch` | Train prize fired | Huge fizzing take-off, heard everywhere | 1.2 s | `firework launch`, `rocket whistle rise` |
| `FireworkBoom` | It bursts | Deep pop, then glittering crackle. The biggest bang in the game | 2.2 s | `firework burst crackle`, `firework explosion glitter` |
| `PelletHit` | A pellet hits the house | Dry tick on wood or plastic | 0.12 s | `tick wood`, `plastic tick`, `pebble hit` |
| `PlaneHit` | A pellet hits any plane | Hollow plastic tock | 0.15 s | `plastic hit hollow`, `toy block knock` |

## Jets, missiles and missions
Added 2026-12-28 for the operations (docs/OPS.md). **Nobody has heard any of these.** "Now" is what plays today: a pick by name, creator and length, or another slot borrowed at another pitch until this one has its own id. The Creator Store could not be searched directly from the build machine. "Try first" ids came from a web search: their names fit, but **creator and length are not checked, so none is in the game**. Take one only if its page says ProSoundEffects, APM or Roblox. No sound may be named after another game.

| Slot | When | Should feel like | Now | Search words | Try first |
|---|---|---|---|---|---|
| `JetCruise` | Your jet (`Sounds.Jets`: talon, manta, grizzly, arrow), all the time | Smooth turbine hum, a toy's idea of a jet; its pitch is your speed. Loop | `EngineBoost` 0.8x | `jet engine loop`, `turbine hum`, `vacuum cleaner steady` | 9119413354 Spaceship Interior Rocket Engine Constant 1 |
| `JetIdle` | Your jet when slow; free for a jet standing in the hangar | Low lazy whine. Loop | `EngineBoost` 0.55x | `jet idle`, `turbine idle` | |
| `JetBurner` | A jet boosting | Tearing roar over the hum, exciting, not harsh. Loop | `RocketLoop` 0.55x | `afterburner`, `jet roar`, `blowtorch steady` | 9118591689 Rocket Flare Out 4 |
| `JetOther` | Other jets, from where they are | As `JetCruise`, a bit thinner. Loop | `EngineBoost` 0.8x | as `JetCruise` | as `JetCruise` |
| `Quack` | Rubber duck, flying and landing | A REAL rubber duck, two notes, funny every time | `SmashSqueak`, low | `rubber duck squeak`, `duck call`, `duck quack` | |
| `SwarmLaunch`, `SwarmLoop` | The bees go; the bees fly (loop) | A twang, then small angry buzzing | `BandTwang` 1.35x, `EngineOther` 1.7x | `bee swarm`, `insect buzz loop` | 9113752994 Central Core Hive Buzzing Insect Swarm 2 |
| `IceHit` | The ice lolly lands | Glassy crackle, brrr | `SmashGlass` 1.4x | `ice crack`, `freeze crackle` | |
| `PartyBoom` | The party bomb | Party popper and paper horn | `FireworkBoom` 1.2x | `party popper`, `party horn` | |
| `BigLaunch`, `BigBoom` | The big slow one goes; lands | Long whistle; the fattest, silliest boom | `FireworkLaunch` 0.6x, `PlaneBurst` 0.6x | `slide whistle fall`, `cartoon explosion big` | 9125402735 Boom Impact Deep Distant |
| `PuddingSplat` | The pudding lands | One huge wet splat | `PickupRepair` 0.6x | `splat big`, `pie splat`, `jelly drop` | |
| `StepDone` | A mission sentence is done | Short proud fanfare | 1844692556 Game Show fanfare (APM) | `fanfare short` | |
| `BossWarning` | Each boss phase | Two horn blasts: look out! | 9114402205 Dual Air Horns 2 (PSE) | `warning horn` | 9113089195 Alarm Master 23 |
| `BossRoar` | Rexy wakes, and each of his phases | Big, goofy, hollow roar | 9114624343 Goblin Growl 2 (PSE), pitched down | `dinosaur roar`, `creature roar` | 9113985604 Creature Roar Mix Of Animals Gate Creaks 1 |
| `Stomp` | His foot comes down | Deep thump you feel, cups rattle | 9113480915 Body Fall Thud 2 (PSE), low | `giant footstep`, `deep thud` | 9125402735 Boom Impact Deep Distant |
| `Bite` | His jaws shut | Wooden CLACK | `SmashCardboard` 0.6x | `wood clack`, `jaw snap` | 9120906684 Wood Impact 12 |
| `Clank` | The armour of a boss opens or shuts | One heavy iron clank | `PlaneHit` 0.72x | `metal hatch`, `iron door latch` | |
| `ShutHit` | You hit it while it is shut | A dull ping: heard, but clearly not it | `ToyHit` 0.55x | `metal ping dull`, `ricochet toy` | |
| `TailSweep` | Rexy's tail comes round | One huge, slow whoosh | `Roll` 0.55x | `big whoosh`, `heavy swing` | |
| `Cannon` | The galleon throws a sponge | Round toy "thoomp" | `RocketBoom` 0.75x | `toy cannon`, `mortar thump`, `air cannon` | |
| `ShipCreak` | The galleon sails out | Old wood, slow | `JobNobody` 0.5x | `ship creak`, `wood creak slow` | 9120839174 Wood Door Creak Squeak 3 |
| `DrainGlug` | The plug is out | Bathtub glugs, faster at the end. With one 6 s recording keep one row in `Sounds.Payoffs.drain` | `Notice` 0.5x, seven times | `bathtub drain`, `sink gurgle` | |
| `Shutter` | The toy shop's shutter rises | Rattling roll-up door | `BaseStage` 1.2x | `roller shutter`, `garage door` | 9119630175 Steel Door 4 |
| `Alarm` | The egg is lifted, lamps turn | Old hand bell alarm, never a real siren | `FinaleStart` 1.1x | `alarm bell ringing`, `school bell` | 9113083860 Alarm Beeps 1 |
| `BallPour` | Crumbs' fort becomes a ball pit | Thousands of plastic balls | `MarbleBoom` 1.2x, three times | `plastic balls pour`, `ping pong balls falling` | 9125369865 Ball Rolling In Metal Cage |
| `OpWin` | MISSION COMPLETE | Brass, big and short | 1844584698 Winner (APM) | `victory fanfare` | |
| `OpFail` | Mission failed | Funny, not sad: a wobbly trombone with a wink | `Lose` 1.08x | `trombone fail`, `slide whistle down` | |
| `StarSlam` | Each star lands (pitch 1, 1.06, 1.12) | Heavy stamp | 9117969687 Punch Kit Beefy Hit 2 (PSE) | `stamp heavy`, `impact bright` | |
| `Coins` | Coins fly into the next plane | A happy pour of coins | 127645268874265 CoinTransfer_01 (Roblox) | `coins pour` | |
| `Mvp` | The MVP on the podium | The proudest one | `KitDone` | `award fanfare`, `drum roll and hit` | |
| `PlaneStart` | A plane on the menu or in the hangar starts up | Cough, cough, brrrm | `EngineOwn`, first 2 s, 0.9x | `propeller start`, `small engine start` | |

Menu hover and press stay `UiHover` and `UiTap` (Roblox's own). The mission also uses `PickupGold` (you grab the key, pilot or egg), `MomentMedal` (it is brought home), `MomentTriple` (triple pop), `SecretFound` (golden toy) and `FinaleStart` (overtime).

What plays at a step's big moment, and when: `Sounds.Payoffs`. The fort coming down is `KnockOut`; the shop sign has no sound of its own.

**Films** (`Config/Story.luau`): cue any slot by name. Syed picked them by ear, all but `FilmRadio` (0.3 s before every TOWER and ROOK line, by itself), which is provisional. `FilmHit` (title, window) rumbles on for about 4 s and dies away. Music: `FilmDrone` under Rook, from its beginning, faded in and out and never together with `FilmAttack` (tests/story.luau checks); `FilmAttack` from the moment the window breaks, `FilmFinale` when you strike back, `FilmBox` for the last shot of the ending; a track name that does not exist is silence. `Audio.film(nil)` and `Audio.hush()` at the end or on skip.

## Smashing things
Everything that breaks uses one of these. The game changes the pitch per thing, so one good sound serves a whole group. Always funny, never a real accident. When many break at once, at most four play and each extra one is softer; what **you** broke comes first.

| Slot | When | Should feel like | Length | Search words |
|---|---|---|---|---|
| `SmashCardboard` | cereal, parcels, crate, blocks, chess, popcorn | Box bursting, light things rattling out | 0.8 s | `cardboard box crush`, `cereal spill`, `popcorn spill` |
| `SmashCrockery` | plates, teapot, cookie jar, fruit bowl | Slapstick clatter, last plate spinning | 1 s | `plates crash cartoon`, `dishes clatter` |
| `SmashGlass` | vase, lamp, candles, jam jar. Empty: `SmashCrockery`, higher | Light tinkle, no scary shatter | 0.8 s | `glass tinkle small`, `glass clink break light` |
| `SmashPaper` | books, hats, umbrella, plant, cushions. Empty: `SmashCardboard`, higher | Flap, flutter, soft flop | 0.8 s | `paper flutter`, `book drop flop`, `pages flap`, `pillow hit` |
| `SmashSqueak` | rubber duck, teddy, ball | One proud squeak | 0.5 s | `rubber duck squeak`, `squeaky toy` |
| `SmashSpring` | clock, gramophone, globe, watering can | "Boi-oi-oing" with a few loose gears | 1 s | `spring boing`, `cuckoo spring`, `clock break cartoon` |
| `ToyPop` | Wind-up tank, cork gun, toaster, boats. Empty: `SmashSpring`, lower | Wind-up motor lets go, tin pieces fly | 1 s | `wind up toy break`, `tin toy crash`, `spring release` |
| `BlimpPop` | Blimp, bomber | Big balloon: a bang, then a long raspberry as it flies off | 1.6 s | `balloon deflate fly`, `balloon pop big`, `raspberry deflate` |

## Toys and bases

| Slot | When | Should feel like | Length | Search words |
|---|---|---|---|---|
| `Cork` | A toy fires a cork | Bottle cork "thup" | 0.2 s | `cork pop`, `pop gun` |
| `CorkHit` | A cork bops you | Soft "bonk": silly, not a worry | 0.25 s | `bonk soft`, `cartoon bop` |
| `ToyHit` | Your shots hit a toy or a job thing | Tin "tink" | 0.15 s | `tin hit`, `metal tink small` |
| `BaseHit` | Your shots hit their fort | Hollow biscuit-tin "tonk" | 0.25 s | `biscuit tin hit`, `tin box thud` |
| `PillowHit` | The same while it has pillows | "Pff", feathers: you hear that it does less | 0.25 s | `pillow hit`, `soft thud cushion` |
| `BaseStage` | A fort loses a quarter and something topples; lower each time. Empty: `SmashCrockery`, lower | Tins and cotton reels tumbling, a creak | 1.8 s | `stack of cans fall`, `tin tower collapse` |
| `KnockOut` | A base is smashed, for everybody. Win or lose follows 1.5 s later | Endless silly crash, one last wobbling lid | 4-5 s | `kitchen crash long`, `cartoon crash pots`, `pan lid wobble` |

## Batteries and POWER

| Slot | When | Should feel like | Length | Search words |
|---|---|---|---|---|
| `Battery` | You collect batteries: one note each, up to four, higher as the bar fills (1x to 1.6x) | One clean, bright plink | 0.2 s | `coin plink`, `marimba note`, `collect ding short` |
| `PowerUp` | POWER 2, 3, 4, a little higher each time | Key cranking, then "ta-daa!" | 1.3 s | `power up arcade`, `level up big` |
| `PowerMax` | POWER 5. Empty: `PowerUp`, higher | The same with the whole toy band and a ratcheting golden key | 2 s | `power up max`, `epic power up`, `fanfare big short` |

## Calls
One toy-band family, short and clear on a phone: good news goes up, bad news goes down.

| Slot | When | Should feel like | Length | Search words |
|---|---|---|---|---|
| `BreakingTheirs` | THEIR BASE IS BREAKING! | Bright rising brass: "go, go!" | 1.3 s | `short fanfare up`, `charge bugle` |
| `BreakingOurs` | OUR BASE IS BREAKING! | Wobbly falling brass: "uh-oh" | 1.3 s | `uh oh sting`, `brass down short`, `trouble cartoon` |
| `BaseAlarm` | Your base is being hit (at most every 14 s) | Kitchen timer or toy bell going "ding-ding-ding" | 0.8 s | `kitchen timer ring short`, `toy alarm bell` |
| `PillowsUp` | PILLOWS UP! for either team | Several soft "poomf"s | 1 s | `poof several`, `pillow fluff`, `cartoon inflate` |
| `JobComing` | A job is three seconds away | Referee whistle or toy telephone: "listen!" | 1 s | `whistle attention`, `toy phone ring short` |
| `JobWon` | Your team won the job. Empty: `BreakingTheirs`, higher | Happy little "we did it" | 1.3 s | `mission complete short`, `success jingle` |
| `JobLost` | The other team won it. Empty: `BreakingOurs`, higher | Light "aww" | 1.2 s | `fail jingle light`, `aww trombone short` |
| `JobNobody` | TIME'S UP! Empty: `Notice`, lower | A shrug of a "clunk" | 0.6 s | `timer end soft`, `buzzer soft` |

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
| `MomentWrecker` | HOUSE WRECKER: five things in 12 s | A clatter that turns into a tune | 1 s | `clatter chime`, `drum fill cartoon` |
| `MomentDouble` | Two downs | Two quick rising notes | 0.9 s | `two notes up`, `combo two` |
| `MomentSaved` | You saved the day (the pilot, or your base) | Warm rising chime | 1 s | `rescue chime`, `warm success` |
| `MomentLast` | A job won or a base finished in the last 10 s | Alarm-clock bell and a rise | 1.1 s | `bell rise short`, `clutch win sting` |
| `MomentTriple` | Three downs | Three quick rising notes | 1.1 s | `three notes up`, `combo three` |
| `MomentStorm` | Four or more: HOUSE STORM | The whole toy band at once | 1.6 s | `mini fanfare big`, `toy band hit`, `epic combo` |

## Secrets

| Slot | When | Should feel like | Length | Search words |
|---|---|---|---|---|
| `SecretFound` | You flew a secret stunt line | Hush, then a delighted "aha!" of chimes | 1.6 s | `secret found`, `discovery chime`, `puzzle solved` |

## Match

| Slot | When | Should feel like | Length | Search words |
|---|---|---|---|---|
| `Countdown` | Last 3 s of warmup; 10 to 4 before the end | Kitchen-timer tick, wooden | 0.15 s | `wood block`, `clock tick loud`, `kitchen timer tick` |
| `CountdownLast` | 3, 2, 1. Empty: `Countdown`, higher | The same tick with a bell on top | 0.25 s | `timer tick bell`, `countdown beep final` |
| `MatchStart` | The fight begins | Referee whistle or tiny bugle | 1.5 s | `toy bugle`, `whistle start`, `race start horn` |
| `FinaleStart` | LAST MINUTE: hits on bases count double | Alarm clock ring into a drum roll: "now it counts!" | 2 s | `alarm clock ring short`, `drum roll hit`, `final round` |
| `Win` | End beat, your team wins: camera on the best pilot, confetti | Toy marching band triumph. The first 3 s must be the good part | 3-4 s | `victory fanfare`, `marching band win`, `triumph short` |
| `Lose` | End beat, your team loses | Friendly "aww, next time", not gloomy, ends looking up | 2-3 s | `game over light`, `trombone sad short` |
| `Draw` | A tie | A shrug: ends on an unresolved note | 2 s | `neutral jingle`, `result jingle` |
| `TrainWhistle` | The train is coming | Toy train "toot-toot" | 1.8 s | `toy train whistle`, `steam whistle small` |
| `DomePop` | The glass dome over the train's prize pops: the race is on | Big cork out of a bottle and a glassy ring | 0.8 s | `cork pop big`, `glass dome ring`, `bottle pop` |
| `TrainPrize` | Someone grabbed the firework | Latch pop and a sparkle | 1 s | `prize sparkle`, `chest pop`, `item special` |
| `Notice` | A small message appears | Soft blip | 0.4 s | `notification soft`, `blip` |

## Pickups

| Slot | When | Should feel like | Length | Search words |
|---|---|---|---|---|
| `PickupWeapon` | You get a special | Click-clack, loaded | 0.5 s | `item pickup click`, `toy load`, `equip click` |
| `PickupGold` | You get a gold pickup with double ammo | The `PickupWeapon` click twice, with a golden shimmer | 0.8 s | `gold pickup`, `power up shimmer`, `rare item` |
| `PickupRepair` | You get glue | Squelchy squeeze and a happy note | 0.6 s | `glue squeeze`, `squelch short`, `heal chime` |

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
| `PieceSnap` | A plastic piece snaps on (nothing plays it since planes are bought whole) | **The best click in the game.** Deep, crisp plastic snap | 0.4 s | `plastic snap`, `click satisfying`, `toy brick click` |
| `KitDone` | KIT COMPLETE | Proud fanfare over a propeller starting | 3 s | `unlock fanfare`, `new item reveal` |
| `NewBest` | The NEW BEST stamp lands | Rubber stamp thump and a bright ping | 1 s | `stamp thump`, `new record`, `high score` |
| `LevelPick` | You choose a look for a level | Ribbon pulled off a present | 1 s | `gift open`, `ribbon unwrap`, `choose confirm` |
| `LevelUp` | You gain a level | Rising xylophone run | 1.3 s | `level up`, `xylophone glissando` |

## Music
Loops, no vocals, instrumental, light enough to hear a fight over. An empty track plays its `fallback`, so one track for `Match` and one for `Menu` is enough to start.

| Track | When | Should feel like | Length | Search words |
|---|---|---|---|---|
| `Menu`, `Menu2`, `Menu3` | Main menu, hangar; they take turns (`next`) | Cool, cinematic, confident. Syed picked all three (2026-12-30): 1842923656 Halls Of Power (APM), 70604994196808 Adventure Time (8-Bit) by Zombie Commando (DistrokidOfficial, his own find), 1847858233 Alert Message A (APM) | 1.5-4 min | |
| `Match` | The fight | Driving action, steady under gunfire. Now Motivating Forces A, 1847681727, approved by Syed 2026-12-30; spare 1847858822 Bad Mission A | 2-3 min | `driving action drama` |
| `Finale` | Last minute | Faster and urgent from the first beat. Now Save The World A, 1846614281, approved by Syed 2026-12-30; spare 1847683499 Running Faster A | 1-3 min | `synth pulse chase` |
| `Results` | After the match | Calm and proud. Now High Society C, 1848189802, approved by Syed 2026-12-30; spare 1847048361 Flying Eagle B | 1-2 min | `noble french horns` |
| `ToyStore` | Operation Midnight | A shop at night, a raid. Now Night Heist, 1842889775, approved by Syed 2026-12-30 | 2-3 min | `night heist` |
| `Bathroom` | Operation Deep Water | A warship in a storm, no choir. Until chosen: `Match` | 2-3 min | `naval action strings` |
| `Museum` | Operation Boneyard | Eerie, ticking tension. Now Invisible Shield A, 1847858442, approved by Syed 2026-12-30 | 2-3 min | `eerie tension percussion` |
| `Boss` | Any boss phase | The biggest and heaviest, strings and brass. Now Fight For Survival C, 1847792377, approved by Syed 2026-12-30; spare 1846875833 The Shootout (a) | 1.5-3 min | `epic orchestral action` |
| `FilmAttack` | Films, the raid | Heavy, driving action score, on its first beat. Syed picked: 1843530144, Dark Omen | 0.5-1 min | `epic action drums` |
| `FilmFinale` | Films, you strike back | Rising, relentless. Syed picked: 1837823187, This Is the Hour | 0.5-1 min | `epic finale` |
| `FilmDrone` | Films, under Rook | Low and menacing, no beat. Syed picked: 9044041042, Menacing Shadows A | 2:06 | `dark drone` |
| `FilmBox` | Ending, last shot | A music box in the dark. Syed picked: 1840269204, The Music Box | 10 s | `dark music box` |

## The mix
- **Buses:** Music, Engines, World, Smash (everything that breaks), Ui, Alerts, and Key (your downs, POWER UP, Moments, the knock-out, the rocket warning), which nothing ducks. Settings has two sliders: `Music` and `Sfx` (everything but music).
- **Ducking:** the rocket warning halves engines and music. Your own down drops everything else for 0.2 s. POWER UP and the calls push music to a third. Start, last minute, knock-out, win and lose nearly mute it.
- **Voices:** at most 18 short sounds and 7 loops at once, plus music. When full, less important sounds give way: wall ticks first, warnings never to a lesser sound.
- **Crowding:** at most 3 Key, 5 Alerts, 4 menu, 10 world and 4 breaking sounds at once. Every further crash is 28% softer than the one before, so a marble in the breakfast is one big crash and your own hits stay clear.
- **Engines:** yours is always heard; of the others only the nearest few. Pitch follows speed over a wide range (0.65x to 1.75x), so you hear the lever, and bends as a plane passes.
- All volumes were set without hearing them. Expect a tuning pass once real sounds are in.
