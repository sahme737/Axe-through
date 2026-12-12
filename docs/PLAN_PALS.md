# Plan: Plant Pals (package 2)

Syed, 2026-12-11: "fix the game based on all the things we discussed. Captivating for a young audience, a full loop." The review named four gaps after package 1: nothing to collect, no surprise to wait for, no reason to come back tomorrow, and nothing to do at home but shop. Plant Pals answers all four.

## What it is

1. **Seeds.** Plant monsters drop seeds when beaten (wake-ups 20%, minions 40%, bosses always, and a boss seed is a Royal seed). Every field clear gives one, and so do the free gifts at 2 and 15 minutes and every repeat gift. A seed belongs to the zone it came from: zone 1 seeds grow a Bramble, zone 2 a Lilac, and so on (the ten monsters of `Config.Monsters.Roster`). You carry up to 12.
2. **The greenhouse.** A glass wall, an awning and five pots on the west lawn of the hub. Stand at an empty pot and your oldest seed is planted; stand at a grown one and it hatches. Nothing to press, like the axe pads.
3. **Growing in real time.** The very first seed takes 20 s. After that 110 s for a zone 1 seed up to 290 s for a zone 10 seed, and 15 minutes for a Royal seed. Pots keep growing while you are away, so there is a pal waiting when you come back.
4. **The reveal.** The bud shakes, pops, and a pal jumps out: Common 68%, Rare 23%, Epic 8%, Golden 1%. Royal seeds are Rare 70%, Epic 25%, Golden 5%. After 12 hatches in a row below Epic, the next is Epic at least.
5. **A buddy.** One pal trots behind you, and everyone sees it. It adds Wins: Common 3%, Rare 6%, Epic 12%, Golden 25%. The best pal you hatch becomes your buddy unless you pick another.
6. **The Pal Book.** 10 species in 4 rarities, 40 to find. Every new entry adds 1% XP for good. One you already have pays Wins instead. 5 entries open the fourth pot, 14 the fifth.

Pals, seeds and pots are kept through a rebirth. Nothing here can be bought.

## The full loop now

Chop out in the zones, beat monsters and clear fields for seeds, fly home on a launch pad, bank, buy an axe, plant and hatch, fly back out. Every trip home has something waiting.

## Acceptance criteria

| # | Criterion | How it is checked |
|---|---|---|
| 1 | A new player has a seed by minute 2 and a pal by minute 3 | Gift 1 (2 min) carries a seed, the first monster beaten always drops one, the first seed grows in 20 s. Studio playtest |
| 2 | Seeds, growth, rarity and bonuses are decided on the server; the one remote (`EquipPal`) is checked and rate-limited | Tester |
| 3 | Pots grow while the player is offline and survive a rejoin | `ReadyAt` is `os.time()`, saved. Tester, then Studio with API access |
| 4 | Old saves load unchanged; bad or unknown pal data is dropped, not trusted | Tester (reconcile) |
| 5 | Nothing random is sold; no timers can be skipped with Robux | Growth |
| 6 | The Pals button and Pal Book don't cover the jump button or thumbstick; text rows are at least 22 design px | Tester, then phone emulator |
| 7 | CI passes | GitHub Actions |

## Roll call

| Role | Task |
|---|---|
| Project manager | This plan, acceptance criteria, BACKLOG.md, sign-off |
| Game designer | Rarity weights, grow times, bonuses, pot unlocks, seed sources (`Config.Pals`) |
| Senior developer | `Pals.luau` (seeds, planting, hatching, equip), save fields v5 in `PlayerData`, hooks in `Monsters`, `FieldClear`, `Gifts`, pal multipliers in `Rewards` |
| Builder | The greenhouse in `World.luau`: floor, glass wall, awning, sign, five pots |
| UI and VFX | `PalView` controller: seedlings and pot labels, hatch reveal, followers, Pal Book, Pals button |
| Audio | Five empty slots: Seed, Plant, PalReady, Hatch, HatchRare. Silent until Syed picks them by ear |
| Growth | Earned-only check, odds shown in this plan and the README, new analytics events, retention read |
| Tester | Code review for runtime errors, exploits, leaks and phone layout; manual playtest list |

## Designer notes

- **Pace.** Three pots and two to five minute grow times allow about one hatch every 90 s at the very most, and a seed bag of 12 keeps a session's worth for the next visit.
- **How long the book lasts.** The 10 Commons and most Rares come in the first few sessions. Epics take a week or so of play. Golden pals are the long chase (1 in 100, 1 in 20 from a boss's Royal seed).
- **Balance.** A full book is +40% XP and the best buddy is +25% Wins. An aura or a rebirth is worth more, so pals never replace the shop.
- **Looks.** A pal is the zone's monster at about a third of the size with the angry brows and teeth removed. Rare has tinted accents and sparkles, Epic a tinted body and glowing accents, Golden a shiny gold body. Until the monster meshes are uploaded, every species uses the same round stand-in shape in its zone's colours.

## Growth review

- **Policy.** Random rewards are never sold: seeds come only from play, and grow timers cannot be skipped for Robux. The odds are published above and in the README anyway.
- **Retention.** Pots growing offline plus Royal seeds (15 minutes) give a reason to return the same day and the next. The join banner says when a pal is ready.
- **Social.** Buddies show on every player, so a Golden pal is something other kids see and ask about.
- **Analytics.** New custom events: `SeedFound`, `RoyalSeedFound`, `SeedPlanted` (species), `PalHatched` (rarity), and a `PalBook` progression step per new entry.
- **Later, not now.** A sixth pot or a bigger seed bag could become a game pass because neither is random. Not added without Syed's say.

## Layout

The greenhouse stands on the west lawn, left of the spawn as you face the lane. The Pals button is the fourth button of the left-hand column, under Aura (the right-hand column is full: Daily, Store, the This Server board). Syed asked to see options before layout changes go live: mockups are in the project files (`Axe/previews/package2/`).
