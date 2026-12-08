# Sound shortlist

Axe Through only uses **Roblox-licensed audio from the Creator Store**, and Syed picks every id in Studio. This page describes what each slot in `Config.Sounds` / `Config.Music` (`src/shared/Config.luau`) should sound like and what to search for. On 2026-12-08 Syed asked Claude to fill every slot with a first pick that can be swapped; those picks are listed below.

## Current picks (2026-12-08)

All picks are free assets from Roblox's licensed libraries: **Roblox**, **APMOfficial** (APM Music) and **ProSoundEffects**.
They were chosen by title, creator and length on 2026-12-08 without listening, so play each one in Studio and swap any you don't like.
To swap a sound, put the new id in `Config.Sounds` / `Config.Music` (`src/shared/Config.luau`) as `"rbxassetid://<id>"`.

| Slot | Pick | Name (creator, length) | Backup |
|---|---|---|---|
| Music | 1839048285 | Happy Adventure (APM, ~105 s) | 127049229667267 Whimsical Walk; also 9045966575, 95854834681311, 1847448583, 9046598930 |
| Chop | 9120813044 | Wood Chops Exterior Sharp Cracking Strikes 1 (PSE, 0.5 s), pitched 1.0-1.2 | 9126236679 |
| LevelUp | 9117886786 | Power Up Sweeteners 17 (PSE, 2 s) | 1839901345 |
| Buy | 10066947742 | RBLX UI Purchase (Roblox, ~1 s) | 17208380755 |
| Bank | 127645268874265 | CoinTransfer_01 (Roblox, ~2 s) | 9113849492 |
| SpeedUp | 15674975792 | Roblox_UI_Whoosh_03 (Roblox, ~1 s) | 9125648149 |
| Rebirth | 9116426026 | Magic Transformation 7 (PSE, 5.1 s) | 9116420738 |
| Error | 17208353912 | Roblox GUI - Negative (Roblox) | 1839997989 |
| Click | 15675059323 | Roblox_UI_Bright_Click (Roblox) | 10128760939 |
| Reward | 1845411858 | Top Prize (APM, ~5 s) | 1839997916 |
| Crit | 9117969687 | Punch Kit Beefy Hit 2 (PSE, 1.8 s) | 9113572552 |
| Gem | 9126073001 | Synth Sparkle Tone Ding (PSE, 1.2 s) | 17208319162 |
| Chest | 1844692556 | Game Show fanfare (APM, ~2 s) | 1836473422; chest creak 9120873789 |
| Combo | 9126073064 | Synth Sparkle Tone Ding, short (PSE, 1.1 s) | 12221990 |
| RushStart | 9114402205 | Dual Air Horns 2 (PSE, 1.2 s) | 9114661198 |
| RushEnd | 1844584698 | Winner (APM, ~5 s) | 1836473422 |
| BossWake | 9114624343 | Goblin Growl 2 (PSE, 3 s), pitched up 1.3-1.45 to sound goofier | 9116303194 |
| MonsterBeaten | 9125641003 | Magic Poofs Short Breathy Bursts (PSE, 1.2 s) | 9116406643 |
| Stomp | 9113480915 | Body Fall Thud 2 (PSE, 1.1 s) | 9113343286 |
| Bonk | 12222124 | Short spring sound (Roblox, ~1 s) | 9125994570 |
| Bonked | 9125644661 | Magic Twirling Spinning Chimes (PSE, 2.5 s), stand-in: no dizzy-birds sound exists | 1845384493 |
| Heal | 9116394545 | Magic Glows Soft Chiming Hits 1 (PSE, 2.1 s) | 9116394876 |

Fun extras: slide whistles 9119197896, 9119198140.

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
| `Music` (`Config.Music`) | Looping background | An upbeat, light, loopable track: cheerful chiptune, bouncy pop or casual "simulator" music. Tempo around 110 to 130 BPM. No vocals, so it doesn't tire on long sessions. | 1.5 to 3 min loop | `upbeat casual`, `happy loop`, `simulator`, `chiptune happy`, `cartoon adventure`, `playful` |

## Volume notes

- The starting volumes are already in Config: Chop 0.35, SpeedUp 0.45, UI 0.4, rewards 0.6 to 0.7, music 0.25. Adjust them after listening in a playtest with 20 or more chops a second.
- `Chop` uses random pitch (0.9 to 1.15) so repeats don't sound robotic. Pick a sample that still sounds right a little higher or lower.
- If a chosen sound is quieter or louder than the rest, fix it with its `Volume` in Config, never by editing the asset.

## Shortlist for the game-feel pass (milestone 4)

The juice pass makes these the most noticeable slots, so pick them first: `Chop` (now rises in pitch with the combo, so choose a short, clean "thok" that still sounds good up to 1.5x speed), `Bank` (a cash-register "ka-ching" or coin pour; trophies now fly into the counter while it plays), `Crit` (punchy smash), `Combo` (rising arcade ding) and `Rebirth` (big magical swell; fireworks now go off with it). Search the Creator Store audio tab with the terms in the table above, filter to sounds under 2 s, and paste the ids into `Config.Sounds`.
