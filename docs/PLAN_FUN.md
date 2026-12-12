# Plan: never a dull minute (package 1)

Syed, 2026-12-11: "the first 2 minutes feel very satisfying then I don't like the game anymore. Think from a child's perspective." Then: "fix the game based on all the things we discussed. Captivating for a young audience, a full loop, fun and catchy even for older people."

## Why the fun stopped

`tools/pacing/sim.py --old` plays the old numbers the way an efficient player would. Something new landed about every 9 s in the first 2 minutes, every 55 s by minutes 5 to 13, and every 1.6 minutes after that. The ring got axes at 0:06, 1:05, 5:07 and 21:23. Every upgrade was cancelled by the next zone (HP x4 per zone), there was never a choice, nothing to collect, and the walk home kept getting longer.

## Scope of package 1

1. **A new axe every 2 to 3 minutes.** `Config.AxeMilestones` re-spaced; axes past 8 fly in a second, outer ring that turns the other way.
2. **Overkill.** Plants a hit all but breaks from full health also break from a shockwave 7 studs past the ring. A new axe lets you flatten the zones behind you.
3. **Field clears and stars.** Break every plant of a zone before the first ones grow back: "FIELD CLEARED!", Wins and XP. The first time in each zone pays 5 times more and earns that zone's star (12 to collect, shown over your head).
4. **Free gift timer.** A gift at 2, 5, 10, 15, 25 and 40 minutes of play, then every 15 minutes: Wins, boosts and chests.
5. **Quick quests.** Three small goals at a time, paid the moment they are done and replaced. Every 5th opens a chest.
6. **Launch pads.** A HOME pad in every gate strip flies you to the hub; the hub's pad flies you out to your best zone. Buying stays at the hub pedestals (Syed asked whether a shop menu would kill the trip home: the trip stays, the walk goes).
7. **Rebirth Rush.** Rebirth starts with 60 s of x2 Power so the climb back is the fast part, and a rebirth count shows over your head.
8. **A next-step line** under the Wins counter: "Next: Iron Axe 45/120", or "Iron Axe ready! Head home".

Plant Pals (seeds from monsters that grow into collectable pals) is package 2, planned separately.

## Acceptance criteria

| # | Criterion | How it is checked |
|---|---|---|
| 1 | No more than about 3 minutes between new axes for the first 13 minutes | `tools/pacing/sim.py`: 0:01, 0:09, 0:40, 1:35, 2:37, 4:58, 6:48, 9:48, 13:00 |
| 2 | Something new (axe, zone, purchase, gift, quest) at least once a minute for the first 15 minutes | Sim for axes, zones and purchases; gifts at 2, 5, 10, 15 min; quests take 1 to 2 minutes each. Studio playtest |
| 3 | A player who has just bought an axe flattens the zone two back in one sweep and gets a field-clear reward | Studio playtest |
| 4 | A trip from the best zone to the hub and back takes under 15 s | Flight is 1.6 to 3.2 s each way |
| 5 | Every reward is decided on the server; remotes are checked and rate-limited | Tester |
| 6 | Nothing new covers the jump button or thumbstick; new text is at least 22 design px tall | Tester, then phone emulator |
| 7 | Old saves load and keep everything; new fields survive an old server | Tester (reconcile keeps unknown fields) |
| 8 | CI passes | GitHub Actions |

## Roll call

| Role | Task |
|---|---|
| Project manager | This plan, acceptance criteria, BACKLOG.md, sign-off |
| Game designer | Axe milestones, overkill and field-clear numbers, gift schedule, quest kinds and goals (`Config.luau`), pacing sim |
| Senior developer | `Quests`, `Gifts`, `FieldClear`, `Travel` services; overkill in `Chop`; save fields v4 in `PlayerData`; Rebirth Rush in `Shop` |
| Builder | Launch pads in `World.luau`: one in each gate strip, one in the hub |
| UI and VFX | `Goals` controller (gift pill, quest tracker and panel, banners, rank tags), `Travel` controller (flight), second axe ring, shockwave |
| Audio | Six empty slots: Gift, QuestDone, FieldClear, Overkill, Launch, Land. Silent until Syed picks them by ear |
| Growth | Launch pads vs the Auto-Collect pass, earned-only rewards, new analytics events |
| Tester | Code review for runtime errors, exploits, leaks and phone layout; manual playtest list |

## Designer numbers

- **Axes** at levels 1, 3, 6, 10, 14, 18, 22, 26, 30, 34, 38, 43, 48, 54, 61, 69 (16 at most). Rebirth still needs level 30, so the first rebirth is at 9 axes.
- **Overkill** when one tick of damage is at least half a plant's full HP (`Overkill.Ticks = 2`). That is about two zones behind where you can chop comfortably. Shockwave reach: ring + 7 studs.
- **Field clear**: every plant of the zone down at once (they regrow after 25 s), with at least 20% of them yours inside 40 s. Pays 60 plants of that zone in Wins and XP, at most every 90 s per zone; the first time pays 300 and the star.
- **Gifts** (Wins in plants of your best zone): 60 at 2 min; 120 + x2 Power 60 s at 5; 200 + chest at 10; 300 + x2 Wins 90 s at 15; 500 + chest at 25; 1000 + x2 Power 120 s at 40; then 400 + chest every 15 min. The timer is per visit.
- **Quests**: Chop, ChopZone, Combo, Golden, Bank, Monster, Gem, FieldClear. Goals rise one tier every 6 quests done (4 tiers). Rewards 30 to 80 plants of your best zone in Wins and XP.
- **Launch**: 150 studs/s, 1.6 to 3.2 s, arc 16 to 60 studs, 2 s cooldown after landing.

Farming checks: the zones behind pay half the Wins per zone back, and a zone only has about 170 plants per 25 s, so flattening old zones never beats pushing forward. Field clears have a per-zone cooldown. A "Bank" quest trip only counts with Wins worth 20 plants of your best zone.

## Growth review

- **Launch pads and the Auto-Collect pass (149 R$).** The pass banks every 10 s with no trip at all, which is still better than a 3 s flight plus the walk to the pad, and it keeps the combo going. The pads make the free game fair; they don't replace the pass. Its text stays true.
- **Nothing random is sold.** Gifts, quests, stars and chests are earned only. No new products.
- **Retention.** The gift timer and quests are the session-length levers; stars and rank tags are the show-off. Returning tomorrow still rests on the daily reward until Plant Pals.
- **Analytics.** New custom events: `GiftOpened` (index), `QuestDone` (count), `FieldClear` / `FieldClearFirst` (zone), `LaunchHome`, `LaunchOut`.
- **Policy.** No paid random items, no pressure timers on purchases, all-ages text.

## HUD layout

The gift pill sits right of the Wins counter (top left). The quest tracker sits left of the gear (top right). Both stay in the top band, clear of the thumbstick, the jump button and the centre banners. Syed asked to see layout options before layout changes go live: the mockups are in the project files (`Axe/previews/package1/`), and the layout is one small block in `Goals.luau` if he picks another.
