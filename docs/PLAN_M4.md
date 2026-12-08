# Milestone 4 plan: kid-friendly monetization and game feel

Owner: PM. Branch `claude/project-thread-c60cks` (restarted from the graphics branch after PR 2 merged). Plant monsters are a separate thread; this milestone keeps clear of plants and the world.

## Goal

Let players support the game without anything that blocks free players, and make every chop feel punchier.

## Scope

In: game passes (2x Wins, Auto-Collect, +1 Axe, VIP, Fast Walk, Turbo Spin), developer products (Wins packs in 3 sizes, 2x Wins boosts for 15 and 5 minutes), cosmetic axe skins (passes), the Premium bonus, an optional rewarded video ad, screen shake, hit-pause, mega-chop slow-mo, flying Wins with a ticking counter, rebirth fireworks, axes that grow with level, chop pitch rising with the combo.

Out: paid random chests (never), "skip zone" (plants physically block you, so a skip would drop players into a zone they can't chop), Robux-only trails and auras (they multiply power, so selling them is pay-to-win; skins cover cosmetics), pets, boss plant, weekly board.

## Acceptance criteria

1. CI passes; new code is `--!strict`; every id is 0 by default and an id of 0 hides that item.
2. Server authority: passes are checked with `UserOwnsGamePassAsync` on join and set on `PromptGamePassPurchaseFinished`; products are granted only in `ProcessReceipt` after a save; the ad reward comes only through `ProcessReceipt` (channel AdReward); `EquipSkin` checks ownership; `RequestAd` is rate-limited with a cooldown.
3. Passes [Studio, test ids]: +1 Axe adds an axe to the ring; VIP shows a gold tag over the head, a [VIP] chat prefix and +20% XP; Fast Walk walks 25% faster without tripping the anti-farm check; Turbo Spin keeps the speed at x2 or more.
4. Products [Studio]: packs pay Wins worth 300/1,500/6,000 best-zone plants; boosts add 15 or 5 minutes of 2x Wins, stack time, survive a rejoin, and show a timer.
5. Skins [Studio]: owned skins equip and unequip from the Store and change only the axe colours.
6. Premium members get x1.1 Wins.
7. Rewarded ad: the Store shows "Watch an ad" only when `GetAdAvailabilityNowAsync` says IsAvailable; completing it grants 5 minutes of 2x Wins; at most one offer per 5 minutes.
8. Juice [Studio]: crits shake the camera a little (at most every 0.4 s) and freeze your axe ring for 50 ms; golden plants shake more; 8+ plants in one tick (or 3 per axe, whichever is more) shows "MEGA CHOP!" with slow-mo debris and an FOV punch (at most every 20 s); the gear button turns shake off; banking flies trophies into the Wins counter, which ticks up; rebirth fires fireworks and a big shake; axes grow up to +50% with level (visual only); the chop sound rises in pitch with the combo.
9. Phones: Store cards stay tappable; nothing new covers the jump button.
10. README, SOUNDS and this plan are up to date.

## Roll call

| Role | Task |
|---|---|
| Project manager | This plan, `BACKLOG.md`, sign-off. |
| Game designer | Prices and perks below; Turbo Spin as the meaning of "Auto-Chop"; dropped skip-zone and paid trails. |
| Senior developer | `Monetization.luau` (passes, products, skins, Premium, ad), profile v3 (`EquippedSkin`, `BoostUntil`), pass effects in `Chop.luau` / `PlayerData.luau` / `Rewards.luau`. |
| Builder | Not needed (no world changes). |
| UI and VFX | Store menu, boost timer, VIP tag and chat prefix, shake / punch in `CameraRig`, hit-pause and growth in `AxeOrbit`, slow-mo and fireworks in `Effects`, flying Wins in `Hud`. |
| Audio | Combo pitch on `Chop`; sound shortlist in `docs/SOUNDS.md`. |
| Growth | Policy and price review (below). |
| Tester | Code review and playtest list. |

## Designer numbers

| Item | Price (R$) | Perk |
|---|---|---|
| 2x Wins pass | 199 | x2 Wins from chopping, gems, combos, chests |
| Auto-Collect pass | 149 | banks every 10 s |
| +1 Axe pass | 249 | one more axe (more damage and a bigger ring) |
| VIP pass | 299 | gold tag, chat prefix, +20% XP |
| Fast Walk pass | 99 | +25% walk speed |
| Turbo Spin pass | 199 | speed chain floor x2 |
| Axe skins | 149 to 199 | look only |
| Wins packs | 29 / 99 / 299 | 300 / 1,500 / 6,000 best-zone plants |
| 2x Wins boosts | 19 (5 min) / 49 (15 min) | stack time, saved |

Prices are what Syed sets on the website; the Store shows the live price.

## Growth review

- No paid random items anywhere; chests stay earned only.
- Nothing is required to progress; every pass speeds up something free players already do. Some passes do add power (+1 Axe, Turbo Spin's x2 floor, 2x Wins also raises board Wins): that is allowed and normal for simulators. We drew the line at selling the trails and auras that free players work toward.
- Bought Wins never count toward the global Wins board (`addWins(..., false)`).
- Rewarded ad follows Roblox rules: opt-in button with a clear reward, reward is a product sold in the Store (Boost5), granted only through ProcessReceipt, never a progress gate. Roblox hides ads from under-13s, so most of our players won't see it, which is expected. Needs the experience to be eligible (public, questionnaire done, 2,000+ monthly visitors) and Boost5 picked as the reward product under Monetization > Ads.
- Premium Payouts need nothing in code; the x1.1 Wins bonus gives Premium players a reason to stay.
- Analytics: product grants log `ProductBought` / `AdRewardGranted`, ads log `AdShown`, packs log IAP economy sources.
