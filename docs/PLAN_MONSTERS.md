# Plant monsters (milestone 4)

Syed's ask (2026-12-08): living plant monsters after the first zones, getting bigger and tougher each zone, beatable solo or as a team, each needing an axe tier or a level, so players have a reason to keep chopping and upgrading. Monsters fight back; healing comes from stepping out of the fight, sap drops and nearby friends.

## Design (game designer)

- **Rhythm** (Syed's pick, 2026-12-08: "chop, chop, BOSS" plus surprises). All of it is config only.
  - **Boss gates** in zones 3, 6, 9 and 12 (`BossZones`). A big boss stands in a plant-free den near the far end of the zone. A glowing wall blocks the gate strip after it until that player helps beat the boss (3%+ of the damage). After that, the gate stays open for good (saved in `Profile.BossGates`). Saves from before this, already past a boss zone, get its gate opened. The server pushes anyone past a closed gate back, and nobody can chop plants through a closed gate.
  - **Roaming minions** (3 per zone) in the other zones, from zone 4 on (`MinionFirstZone`, `MinionsInBossZones = false`).
  - **Wake-up plants**: any chopped plant has a 3% chance (`WakeUp.Chance`) to spring alive as a small monster. At most 4 are awake per zone. A wake-up has the HP of 3 plants and gives a reward worth 8 plants, bonks at half strength, and goes back to sleep after 45 s if nobody fights it.
- **Roster and look** (`Config.Monsters.Roster`, one per zone theme). Syed asked on 2026-12-08 for mean, powerful monsters, so the look gets meaner by zone. They are cartoon villains with no gore, so they stay all-ages.
  - **Grumpy** (the first bosses, which Syed said can stay cuter): Bramble (thorn bush), Lilac (blossom tree) and Wheatling (wheat, the first boss).
  - **Mean** (heavy brows, toothy grins, fists): Prickles (cactus), Sniffles (onion) and Cattail Kid (reeds).
  - **Fierce** (fangs, horns, claws, hunched): Gemmy (crystal), Pea Pod, Bouncy (shroom) and Chilly (coral). From zone 7 their pupils glow red (`GlowEyesFromZone`).
  - Bosses are the "King" or "Queen" version with a crown. Size grows by `ScalePerZone` (8%) each zone.
- **Gate (axe or level).** Zone z's monsters need axe tier `Gates[z].Axe` equipped OR level `Gates[z].Level`.
  - Zones 1 and 2 need nothing, so anyone can fight the wake-ups there.
  - Zone 3, the first boss, needs the Iron Axe or Level 8, which is what a new player has by then.
  - Zone 4 needs the Copper Axe or Level 15, and each zone after that needs one axe tier more.
  - Without either, axes clank off, and a "🔒 Needs Copper Axe or Level 15" tag and banner show.
- **HP** is counted in plants of that zone. A minion has the HP of 6 plants. A boss has `BossHpPlants[z]`: 20 plants in zone 3 (about 6.4K HP), then 35, 45 and 55. For the zone-3 boss, an Iron Axe player with 2 axes and Breeze does about 100 damage per second while chopping, so the boss takes about 65 s solo. That needs checking in a playtest.
- **Team-up.** Helpers with at least 3% of the damage (`MinShare`) get at least 50% of the full reward (`MinReward`), and the top damage dealer gets 100%. Everyone also gets +10% per extra helper (`TeamBonusPerHelper`), up to +50%.
- **Rewards.** Wins (pending, banked at the hub) and XP worth 15 plants (minion) or 150 plants (boss), plus a guaranteed gem. A boss also gives a chest and the `BossSlayer` badge. Everything is earned, never sold.
- **Comebacks.** Minions return 30 s after being beaten. A boss returns 90 s after being beaten, with a banner for players who are at its zone and haven't opened its gate yet. An abandoned boss heals 5% per second after 15 s without a hit.
- **Fighting back** (`Config.Combat`). Players have 100 health, separate from the Humanoid, so nobody ever dies.
  - **Minions** lean back with a "❗" for 0.7 s, then bonk anyone still within 6 studs for 8 health, plus 0.75 per zone.
  - **Bosses** rear up while a red ring fills on the ground for 1.1 s, then stomp. Anyone in the ring and on the ground takes 20 health, plus 1 per zone, and gets pushed back. Jumping dodges the stomp.
- **Healing** (Syed picked 1, 2 and 4).
  1. **Catch your breath.** After 4 s without a hit, you heal 12 health per second.
  2. **Sap drops.** A minion drops a sap blob 40% of the time and a boss drops 3. Walking over a blob heals 30. Blobs last 20 s.
  4. **Buddy heal.** Another player within 14 studs makes you heal ×1.5 faster, and 3 per second even mid-fight.
  - **Bonked.** At 0 health you see dizzy stars for 1.6 s, then pop back on the gate strip before that zone with full health and 3 s of shield. You keep all Wins, XP and level.

## Roll call

| Role | Task |
|---|---|
| Project manager | This plan and acceptance criteria; BACKLOG.md; sign-off |
| Game designer | Roster, gates, HP/reward numbers and combat/healing numbers in `Config.Monsters` / `Config.Combat` (above) |
| Senior developer | `Monsters.luau` (spawn, AI, attacks, damage share, rewards), `Health.luau` (health, regen, sap, Bonked), hook in `Chop.luau`, den clearing in `World.luau`, `Monster` remote |
| Builder | Den clearing in each monster zone (World.luau); sap blobs |
| UI and VFX | `MonsterView.luau` (local models, hop/blink/wobble/poof, tags, lock, stomp ring, boss bar, banners), `HealthView.luau` (health bar, buddy heal, low-health glow, dizzy stars, sap numbers) |
| Graphics designer | Monster meshes in the generated low-poly style: `tools/meshgen/monsters.py`, `gen_monsters.py`, `assets/meshes/AxeThroughMonsters.obj`, `src/shared/MonsterMeshData.luau`. Part-built stand-ins until uploaded |
| Audio | New empty slots: BossWake, MonsterBeaten, Stomp, Bonk, Bonked, Heal (Syed picks ids) |
| Growth | Review: rewards earned only, never sold; paid passes (Extra Axe, Turbo Spin, 2x boosts, VIP XP, Premium) apply against monsters too (Syed, 2026-12-08), but gates still need the axe tier or level, BossSlayer badge id to create, kid-safe tone (no death, no scary looks) |
| Tester | Code review for runtime errors, exploits, leaks and phone UI; manual playtest list |

## Acceptance criteria

1. Zones 3, 6, 9 and 12 each have a boss at the far end and a closed gate after it. Zones 4, 5, 7, 8, 10 and 11 have 3 roaming minions. About 1 in 33 chopped plants springs alive anywhere.
1b. Beating a boss opens its gate for everyone who helped (kept after rejoining). Players who didn't help still find it closed and get pushed back if they slip through.
2. Minions wander, walk toward a nearby player, hop, blink and wobble when hit; bosses stay in the den and face players.
3. A player below the gate does no damage and sees the lock tag and a banner; meeting either the axe or the level gate deals damage.
4. A solo player can beat a minion and a boss; two players share the reward by the rule above, and both see "Team of 2!".
5. Minion bonks and boss stomps are telegraphed; jumping avoids a stomp; damage only lands on players in that zone.
6. Health refills after stepping away; sap heals; a buddy nearby shows "Buddy heal" and heals faster.
7. At 0 health: "Bonked!", stars, then back at the zone start with full health, all Wins kept.
8. No errors in Output; the phone layout keeps the health and boss bars clear of the jump button and the race countdown.
9. CI passes (luau-compile, selene, rojo build).

## Manual playtests (Studio, Syed)

- Solo: walk into zone 4 with a weak axe (lock), then with Copper (fight minions, the boss after 60 s, a jump over a stomp, getting Bonked).
- Two clients: team up on a boss (reward split, buddy heal tag), one player below the gate.
- Phone emulator: the health bar, boss bar and banners stay readable and clear.
