# Sound shortlist

Axe Through only uses **Roblox-licensed audio from the Creator Store**, and Syed picks every id in Studio. This page describes what each slot in `Config.Sounds` / `Config.Music` (`src/shared/Config.luau`) should sound like and what to search for. It has **no asset ids** on purpose.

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
| `Music` (`Config.Music`) | Looping background | An upbeat, light, loopable track: cheerful chiptune, bouncy pop or casual "simulator" music. Tempo around 110 to 130 BPM. No vocals, so it doesn't tire on long sessions. | 1.5 to 3 min loop | `upbeat casual`, `happy loop`, `simulator`, `chiptune happy`, `cartoon adventure`, `playful` |

## Volume notes

- The starting volumes are already in Config: Chop 0.35, SpeedUp 0.45, UI 0.4, rewards 0.6 to 0.7, music 0.25. Adjust them after listening in a playtest with 20 or more chops a second.
- `Chop` uses random pitch (0.9 to 1.15) so repeats don't sound robotic. Pick a sample that still sounds right a little higher or lower.
- If a chosen sound is quieter or louder than the rest, fix it with its `Volume` in Config, never by editing the asset.
