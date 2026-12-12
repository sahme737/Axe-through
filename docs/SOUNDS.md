# Sound shortlist

Axe Through only uses **Roblox-licensed audio from the Creator Store**, and Syed picks every id in Studio. This page describes what each slot in `Config.Sounds` / `Config.Music` (`src/shared/Config.luau`) should sound like and what to search for. Ids are picked by ear only, in the sound picker place.

## Syed's picks (2026-12-08, chosen by ear)

Chosen in the sound picker place (`tools/soundpicker`: build it with `rojo build tools/soundpicker/default.project.json -o SoundPicker.rbxl`, press Play, audition, Pick, Show picks). To change a sound, add candidates to `tools/soundpicker/src/Candidates.luau`, audition again, and paste the new id into Config.

| Slot | Id | Name |
|---|---|---|
| Music | 1839029058, 139242395374944, 1837386058 | Playlist in order: Happyland (APM) and Playground Adventure (FunziWorld Music), both from Syed's trap game, then Pop It (APM); repeats |
| Chop | 9114559794 | Wood mallet hit (PSE) |
| Bank | 9126073026 | Bright bell ding (PSE) |
| Buy | 99366249808641 | TutorialPurchase_01 (Roblox) |
| LevelUp | 9116422213 | Magic Transformation 17 (PSE) |
| Gem | 9119834602 | Sparkle burst 9 (PSE) |
| Crit | 9113263649 | Balloon Pop 3 (PSE) |
| Combo | 9113867249 | Bright synth hit 2 (PSE) |
| Reward | 9045967401 | Playfully Determined 8-bit tag (APM) |
| Chest | 16480580064 | Roblox 8-bit flourish 02 |
| Rebirth | 9119816710 | Synth power-up rise (PSE) |
| SpeedUp | 9125648134 | Magic zoom up whoosh (PSE) |
| Click | 15675059323 | Roblox UI bright click |
| Error | 9125946536 | Short raspy tone (PSE) |
| RushStart | 9117261163 | Double whistle burst (PSE) |
| RushEnd | 1839997929 | Game show correct answer (APM) |
| BossWake | 9114625030 | Goblin Growl 9 (PSE) |
| MonsterBeaten | 9125640290 | Punchy magic poof (PSE) |
| Stomp | 9114036371 | Cartoon deep impact (PSE) |
| Bonk | 9113438543 | Bike horn squeeze (PSE) |
| Bonked | 9120297827 | Spin swish (PSE) |
| Heal | 9116421827 | Cartoon shimmer (PSE) |
| Gift | 9126076118 | Sparkle burst ding (PSE) |
| QuestDone | 115778296381875 | Syed's own pick |
| FieldClear | 3918093916 | Syed's own pick |
| Overkill | 9116385087 | Magic Burst 5 (PSE) |
| Launch | 9119900977 | Cartoon synth whoosh (PSE) |
| Land | 12222054 | Classic Roblox kerplunk |
| Seed | 9117834431 | Pop Airy 15 (PSE) |
| Plant | 9125539811 | Falling tinkle beeps (PSE) |
| PalReady | 9126073001 | Gentle bell ding (PSE) |
| Hatch | 9125994785 | Squeaky toy (PSE) |
| HatchRare | 9119220836 | Slot Machine 3, jackpot (PSE) |

Round 2 (2026-12-12): the 11 package 1 and 2 slots above, picked by Syed from the round 2 picker (`tools/soundpicker/round2.project.json`) and two ids of his own.

## Rejected first picks (2026-12-08)

Claude filled every slot by title and length without hearing them; Syed played them and none fit (the music sounded like an old jazz record, not game music; coin and monster sounds were off). All ids were removed. New ids must be chosen by ear: Syed listens and picks, never title-only guesses. Avoid these: 1839048285, 127645268874265, 9114624343 and the rest of that set (see git history).

## How to pick and paste

1. In Studio, open **Toolbox > Creator Store > Audio** (or create.roblox.com > Creator Store > Audio).
2. Prefer sounds uploaded by **Roblox** (the licensed sound effects and music library). Any experience can use them. Audio from other creators only works if it is public, so check before you use it.
3. Preview, then copy the id and paste it as `Id = "rbxassetid://<id>"` in the slot below. If a slot is empty, it stays silent.
4. Check every sound in a **published** place. Private or unavailable audio fails silently.
5. Keep the style bright, cartoony and all-ages, like the trailer: plucky, bouncy and short. Avoid gore, screams or realistic violence.

## Slots

| Slot | When it plays | Should sound like | Length | Search terms |
|---|---|---|---|---|
| `Chop` | Every plant broken (up to 12 a second, pitch 0.9 to 1.15) | A short, dry, woody "thok" or leafy snip. It has to sound fine when repeated fast, so no long tail and no reverb. A soft crunch of leaves on top is good. | under 0.25 s | `wood chop`, `wood hit short`, `cartoon chop`, `leaf rustle short`, `branch snap`, `pluck` |
| `LevelUp` | The "LEVEL UP" banner | A bright rising arpeggio or chime, happy and clearly a reward. | 0.6 to 1.5 s | `level up`, `power up`, `achievement chime`, `success arpeggio`, `game reward` |
| `Buy` | Buying an axe, trail or aura | A coin, cash-register or sparkle "ka-ching". It should feel satisfying but be shorter than LevelUp. | 0.3 to 0.8 s | `purchase`, `coins`, `cash register`, `ka-ching`, `shop buy` |
| `Bank` | "Return +N Wins" when you cross into the hub (also Auto-collect) | Coins pouring or a soft jingle, warm and rewarding. Auto-collect plays it often, so keep it gentle. | 0.4 to 1 s | `coins collect`, `coin pickup`, `jingle reward`, `treasure` |
| `SpeedUp` | "Speed x1.4!" every 10 breaks | A quick upward whoosh or zip, energetic, like a combo meter going up. | 0.2 to 0.6 s | `whoosh up`, `swoosh`, `speed boost`, `zip`, `combo` |
| `Rebirth` | A rebirth | The biggest moment: a magical swell, choir pad or shimmering "ascend", but still bright. | 1.5 to 3 s | `magic transform`, `ascend`, `rebirth`, `power up big`, `magic shimmer`, `portal` |
| `Error` | Can't afford it, or a locked item | A soft "bonk" or two-note buzz that is gentle, not harsh. | under 0.4 s | `error soft`, `denied`, `UI error`, `bonk`, `wrong` |
| `Click` | Every UI button | A light pop or tick, very quiet and neutral. | under 0.15 s | `UI click`, `button pop`, `tap`, `bubble pop` |
| `Reward` (new in milestone 2) | Daily reward claim, Wins pack granted | A gift opening: a sparkle burst plus a small fanfare. It can be bigger than Buy. | 0.8 to 2 s | `reward fanfare`, `gift open`, `treasure chest open`, `prize`, `bonus` |
| `Crit` (new in milestone 3) | A crit breaks a plant (orange "CRIT!") | A punchy, bright impact with a little crunch, stronger than Chop but still short. | under 0.4 s | `critical hit`, `impact punchy`, `smash cartoon`, `power hit` |
| `Gem` (new in milestone 3) | A gem flies into you, or a golden plant breaks | A high sparkly "ting", glassy and cheerful. | under 0.5 s | `gem pickup`, `crystal ting`, `sparkle collect`, `diamond` |
| `Chest` (new in milestone 3) | A lucky chest bursts open | A lid pop plus a magical sparkle and short fanfare. | 0.8 to 1.5 s | `chest open`, `treasure open`, `loot reveal`, `magic reveal` |
| `Combo` (new in milestone 3) | Combo milestone banner ("NICE!", "GREAT!") | A quick rising "ding-ding-ding", like a combo meter filling. | 0.4 to 1 s | `combo`, `streak`, `bonus ding`, `arcade bonus` |
| `RushStart` (new in milestone 3) | Golden Rush begins | An exciting race start: horn, whistle or "3-2-1-go" fanfare. | 0.8 to 2 s | `race start`, `whistle start`, `fanfare go`, `event start` |
| `RushEnd` (new in milestone 3) | Golden Rush results podium | A victory fanfare that still sounds fine if you didn't win. | 1 to 2.5 s | `victory fanfare`, `results`, `winner jingle`, `game over happy` |
| `Gift` (new in package 1, empty) | Opening the free gift | A present popping open: ribbon swish plus a happy sparkle. | 0.5 to 1.2 s | `gift open`, `present`, `surprise`, `party pop` |
| `QuestDone` (new in package 1, empty) | A quest finishes | A quick "ta-da" tick-off, shorter than LevelUp. | 0.4 to 1 s | `quest complete`, `task done`, `checkmark`, `success short` |
| `FieldClear` (new in package 1, empty) | A whole field is cleared | A big sweep and cheer: whoosh into a bright fanfare. | 1 to 2 s | `stage clear`, `level complete`, `victory short`, `clear fanfare` |
| `Overkill` (new in package 1, empty) | The first overkill shockwave (at most every 25 s) | A soft, round boom with air in it. Powerful but not scary. | 0.4 to 0.9 s | `shockwave`, `boom soft`, `power wave`, `cartoon explosion soft` |
| `Launch` (new in package 1, empty) | Taking off from a launch pad | A springy "boing" into a rising whoosh. | 0.5 to 1.2 s | `launch`, `spring boing`, `cannon cartoon`, `whoosh up` |
| `Land` (new in package 1, empty) | Landing from a launch | A soft thump with a little dust puff. | under 0.5 s | `land thump`, `soft landing`, `cartoon thud` |
| `Seed` (new in package 2, empty) | A seed pops out of a monster or a cleared field | A tiny, bright "plip" or pop, like a pea shooting out. | under 0.4 s | `pop small`, `plip`, `seed`, `bubble pop cute` |
| `Plant` (new in package 2, empty) | A seed goes into a greenhouse pot | A soft soil "pat" with a little sparkle. | under 0.6 s | `plant seed`, `dirt pat`, `soft thud sparkle` |
| `PalReady` (new in package 2, empty) | A pot finishes growing | A gentle two-note chime, like a kitchen timer but cute. | 0.4 to 0.9 s | `ready chime`, `timer done`, `ding soft`, `notification cute` |
| `Hatch` (new in package 2, empty) | A Common or Rare pal pops out | A cartoon "pop" into a happy squeak or giggle. | 0.5 to 1.2 s | `hatch`, `pop cute`, `creature happy`, `squeak` |
| `HatchRare` (new in package 2, empty) | An Epic or Golden pal pops out (fireworks) | The big one: a pop into a short, sparkling fanfare. | 1 to 2 s | `rare reveal`, `legendary`, `fanfare sparkle`, `jackpot kids` |
| `Throw` (fight pack, empty) | Your axes fly off on a THROW | A spinning whoosh, like a boomerang leaving | 0.3 to 0.7 s | `boomerang`, `whoosh spin`, `throw swish` |
| `Catch` (fight pack, empty) | The axes come back | A light metallic clink or catch | under 0.4 s | `catch`, `clink`, `metal tick` |
| `Stagger` (fight pack, empty) | A boss falls over dizzy | A cartoon fall thud into dizzy birdies | 0.8 to 1.5 s | `dizzy`, `cartoon fall`, `stars spin` |
| `Charge` (fight pack, empty) | A boss charges | A stampede rumble or a running whoosh | 0.5 to 1.2 s | `charge`, `stampede`, `rush whoosh` |
| `Thorns` (fight pack, empty) | Thorn balls land | A few soft, bouncy thumps | 0.3 to 0.8 s | `bouncy thud`, `plop`, `cartoon land` |
| `WeakHit` (fight pack, empty) | Your axes hit the weak spot | A bright, punchy "bonk" with sparkle | under 0.5 s | `critical`, `bonk sparkle`, `power hit` |
| `Orb` (boss fights, empty) | You grab a power orb (GIANT axes) | A rising magic power-up zap | 0.4 to 1 s | `power up`, `magic charge`, `level up zap` |
| `Roar` (boss fights, empty) | A boss gets up into a new phase | A cartoon monster roar, big but not scary | 0.8 to 1.5 s | `cartoon roar`, `monster growl`, `angry plant` |
| `BossFinish` (boss fights, empty) | The slow-mo last hit on a boss | A big impact boom with a whoosh | 0.6 to 1.5 s | `knockout`, `big impact`, `final hit` |
| `GradeS` (boss fights, empty) | The time grade stamps on the card | A stamp thump plus a sparkle ding | under 1 s | `stamp`, `rank up`, `achievement` |
| `Music` (`Config.Music`) | Looping background | An upbeat, light, loopable track: cheerful chiptune, bouncy pop or casual "simulator" music. Tempo around 110 to 130 BPM. No vocals, so it doesn't tire on long sessions. | 1.5 to 3 min loop | `upbeat casual`, `happy loop`, `simulator`, `chiptune happy`, `cartoon adventure`, `playful` |

## Volume notes

- The starting volumes are already in Config: Chop 0.35, SpeedUp 0.45, UI 0.4, rewards 0.6 to 0.7, music 0.25. Adjust them after listening in a playtest with 20 or more chops a second.
- `Chop` uses random pitch (0.9 to 1.15) so repeats don't sound robotic. Pick a sample that still sounds right a little higher or lower.
- If a chosen sound is quieter or louder than the rest, fix it with its `Volume` in Config, never by editing the asset.

## Shortlist for the game-feel pass (milestone 4)

The juice pass makes these the most noticeable slots, so pick them first: `Chop` (now rises in pitch with the combo, so choose a short, clean "thok" that still sounds good up to 1.5x speed), `Bank` (a cash-register "ka-ching" or coin pour; trophies now fly into the counter while it plays), `Crit` (punchy smash), `Combo` (rising arcade ding) and `Rebirth` (big magical swell; fireworks now go off with it). Search the Creator Store audio tab with the terms in the table above, filter to sounds under 2 s, and paste the ids into `Config.Sounds`.
