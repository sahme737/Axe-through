# Milestone 2 plan: retention, leaderboards and store hooks

Owner: PM. Status: planned. Builds on [`PLAN.md`](PLAN.md) (milestone 1, signed off in code).

## Goal

Ship everything in `BACKLOG.md` that can be done in code without Syed's Roblox account, so that publishing later is just pasting ids. Anything that needs an id the owner creates on the website stays **inert while its id is 0 or ""** and must run without errors.

## Scope

In:
- **(a) leaderstats**: Wins and Rebirths in the player list.
- **(b) Global leaderboards**: Top Wins (lifetime earned) and Top Rebirths via `OrderedDataStore`, shown on two boards in the hub (`SurfaceGui`), refreshed every 60 s, within DataStore budgets.
- **(c) Badges**: zone 5, zone 10, first rebirth, rebirth 10, first axe purchase via `BadgeService`. Ids in Config are 0, and an id of 0 is skipped.
- **(d) Daily reward**: a 7-day streak of Wins, claimed from a HUD button with a popup. The server checks it with `os.time()` and saves it in the profile, which moves to **Profile Version 2 with a migration**.
- **(e) Passes and products, wired but inert**: 2x Wins pass, Auto-collect pass, Wins pack product. Ids are 0. `ProcessReceipt` is idempotent by `PurchaseId`, and the Store button only shows when at least one id is set.
- **(f) Analytics**: onboarding funnel, progression and economy events, all wrapped in `pcall`.
- **(g) `docs/SOUNDS.md`**: what each `Config.Sounds` slot should sound like, plus Creator Store search terms.

Out (needs Syed): publishing, creating badges, passes and products on the website, picking audio ids, importing meshes. Auto-Rebirth, +1 Axe, extra trail slot and 2x XP boost stay in Later.

## Design spec (designer)

Economy reference: a zone-k plant gives `2^(k-1)` Wins (zone 1 = 1, zone 5 = 16, zone 8 = 128, zone 12 = 2048), and the Iron Axe costs 120 (raised from 50 after the Studio playtest). A zone has roughly 150 to 170 plants.

**New profile fields (Version 2):** `WinsEarned` (lifetime Wins credited, never reduced by spending), `BestZone` (the deepest zone with a plant you broke), `DailyStreak`, `LastDailyClaim` (`os.time`), `Receipts` (the last 50 `PurchaseId`s), `Badges` (names of badges awarded) and `Funnel` (funnel steps already logged).

Migration v1 to v2: `WinsEarned = Wins`, `BestZone = 1`, streak 0, and empty lists. Funnel steps the player has already passed (`TotalChopped > 0`, `#OwnedAxes > 1`, `#OwnedTrails > 0`, `Rebirths > 0`) are marked done **without logging them**, so the funnel only counts new players. Write migrations as a chain (`migrations[1]` turns v1 into v2), then `reconcile`. Save `Version = 2`.

**(a) leaderstats**
- `IntValue`s **Wins** (current balance, the same number as the HUD) and **Rebirths**. Wins comes first so the list sorts by it.
- Updated in `PlayerData.sync`.

**(b) Leaderboards**
- Each board shows the top **10**.
- Wins board: ranked by `WinsEarned`, so spending never drops your rank.
- Rebirths board: ranked by `Rebirths`.
- Store names are `DataStoreName .. "_TopWins"` and `.. "_TopRebirths"`, so bumping the save name wipes the boards too. The key is `tostring(UserId)`.
- Values are written as `math.floor(math.min(v, 2^53))`.
- **Writes**: on autosave and on leave, only when the value changed since the last write. A player who has never earned 100 Wins and never rebirthed is not written.
- **Reads**: one `GetSortedAsync(false, 10)` per board every 60 s, that is 2 reads a minute per server.
- Check `DataStoreService:GetRequestBudgetForRequestType` before each call, and skip that cycle if the budget is under 2.
- Names come from `UserService:GetUserInfosByUserIdsAsync` (batched, in a `pcall`, cached per server), showing DisplayName with @username. If it fails, show "Player".
- Without API access, the boards say "Leaderboards turn on when the game is published".
- **Boards**: two stone-framed signs in the trailer style, about 14 wide and 18 tall, at `(-54, 0, 10)` (Wins, gold header 🏆) and `(54, 0, 10)` (Rebirths, purple header 🔄), facing the hub centre.
- Ranks 1, 2 and 3 are coloured gold, silver and bronze. Each row is at least 1.4 studs tall.

**(c) Badges** (each id is 0 until Syed creates them)
- **Zone5**: `BestZone` reaches 5.
- **Zone10**: `BestZone` reaches 10.
- **FirstRebirth**: `Rebirths >= 1`.
- **Rebirth10**: `Rebirths >= 10`.
- **FirstAxe**: the first axe bought on a pad.
- Check the conditions on load as well, so players who already qualify get the badge.
- Add the name to `Badges` only after `AwardBadge` returns true. Wrap it in `pcall` and retry on the next check.

**(d) Daily reward**
- Reward = `Daily.Rewards[day] x zoneWins(BestZone)`. Days are 1 to 7, and after day 7 the streak goes back to day 1.
- The multipliers are 20, 30, 45, 60, 90, 120 and 250.
  - Rewards were scaled x2.5 to { 50, 75, 110, 150, 225, 300, 625 } after the playtest raised the Iron Axe to 120. In zone 1 that is 50 to 625 Wins (day 1 is about 40% of an Iron Axe).
  - At zone 5 on day 2 it is 480 Wins, about a Shadow Axe.
  - At zone 12 on day 7 it is about 512K, about 1.5 clears of zone 12.
- You can claim when `now - LastDailyClaim >= 20 h`. The streak continues if `now - LastDailyClaim < 48 h`, otherwise it resets to day 1. This rolling window avoids timezone and midnight double claims.
- The reward is added to Wins and `WinsEarned`. The **2x Wins pass does not apply**.
- **Remote** `ClaimDaily()` takes no arguments and is rate-limited. The server sends back `DailyClaimed(day, amount)`.
- **Attributes**: `DailyReadyAt` (the `os.time` when the next claim opens), `DailyDay` (the day that claim gives), `BestZone`.
- **HUD**: a 🎁 "Daily" button **top-right under the gear** (x -12, y 64, 78x78). The left column would run into the thumbstick, and bottom-right is the jump button.
  - It shows a red dot when a claim is ready and otherwise counts down ("5h 12m").
  - The popup shows 7 day cards (past days ticked, today highlighted, day 7 large) and a CLAIM button.
  - It opens automatically once per session, 3 s after load, when a claim is ready.

**(e) Passes and products**
- **2x Wins** pass: doubles Wins from breaking plants (counted at the kill, so pending Wins shows the doubled amount). It doesn't apply to the daily reward or Wins packs, and it doesn't change Power or XP.
- **Auto-collect** pass: pending Wins bank by themselves every **10 s** in the lane, with a small "Auto +N Wins" toast in place of the big Return banner. Walking into the hub still banks at once. Pads still need you on them, so the trip home stays part of the loop.
- **Wins pack** product: gives `300 x zoneWins(BestZone)` Wins, about 2 clears of your best zone. That is 300 Wins in zone 1 and 614K in zone 12. It goes to Wins only, **not** `WinsEarned`, so the leaderboard can't be bought.
- **Ownership**: checked on join with `UserOwnsGamePassAsync` (in a `pcall`), plus server `PromptGamePassPurchaseFinished`. The results go into the attributes `HasDoubleWins` and `HasAutoCollect`. An id of 0 means false and no call is made.
- **`ProcessReceipt`**:
  - If the player isn't here or isn't loaded, return NotProcessedYet.
  - If the `PurchaseId` is already in `Receipts`, return Granted. If the profile is still dirty, call `PlayerData.saveNow` first, and return Granted only once that save succeeds.
  - Otherwise grant, record the id (trimmed to 50), and call `saveNow`. Return Granted only on success, otherwise NotProcessedYet.
  - If `CanSave` is false in a live server, return NotProcessedYet and don't grant. Studio without API access can grant (test purchases).
- **Store**: a 💎 "Store" button under Daily (y 154), **only visible when a pass or product id is not 0**.
  - Cards show the benefit text from Config, the real price from `GetProductInfo` (cached; the price is hidden if the call fails), and "Owned" for passes.
  - The client calls `PromptGamePassPurchase` or `PromptProductPurchase`. The server never trusts the client about ownership.

**(f) Analytics** (every call in a `pcall` through one `Analytics.luau` helper, and a no-op when `Analytics.Enabled` is false)
- **Onboarding funnel** (`LogOnboardingFunnelStepEvent`), each step once per player, recorded in `Funnel`: 1 Joined, 2 FirstChop, 3 SecondAxe (Level 5), 4 FirstBank, 5 FirstAxeBought, 6 FirstTrail, 7 FirstRebirth.
- **Progression**: `LogProgressionCompleteEvent(player, "Zones", zone)` each time `BestZone` goes up, and `(player, "Rebirths", n)` on each rebirth.
- **Economy** (`LogEconomyEvent`, currency "Wins"):
  - Sinks: an axe, trail or aura purchase, with the item name as the SKU.
  - Sources: a bank, the daily reward, a Wins pack.
  - Bank sources add up per player and are logged **at most once every 60 s**, which keeps auto-collect from spamming.
- **Custom event**: `DailyClaim` with the streak day as the value.
- Never send names or chat text in custom fields.

## Acceptance criteria

1. CI passes (luau-compile, `selene src`, `rojo build`). Every new file is `--!strict`. Nothing new in `src/shared/Config.luau` uses magic numbers inside services.
2. With every id at 0 and no API access in Studio there are no errors or warnings beyond the existing "DataStores unavailable" one. No badge, pass or product calls are made, the Store button is hidden, and the boards show the offline message.
3. leaderstats show Wins and Rebirths, and they update on bank, purchase and rebirth.
4. **Leaderboards**: there are at most 2 `GetSortedAsync` calls a minute per server, writes happen only on autosave or leave and only when the value changed, budget checks come before calls, and the top 10 render with ranks and names. **[Studio, API on]** Your own entry appears within about 2 minutes.
5. **Badges**: each of the 5 conditions calls `AwardBadge` once (when its id is not 0), already-qualified players get it on load, and failures retry. **[Studio with test ids]**
6. **Daily**:
   - A claim inside 20 h is refused with a toast.
   - Within 48 h the day goes up, after 48 h it resets to 1, and after day 7 it loops to 1.
   - The amount equals the multiplier for the day x `zoneWins(BestZone)`.
   - The remote takes no arguments, is rate-limited, and the claim is saved. **[Studio]** The popup opens automatically, the countdown is correct, and nothing overlaps on iPhone SE.
7. **Migration**: a hand-made v1 save loads as v2 with `WinsEarned = Wins`, the funnel steps already passed are marked done, and the save writes back `Version = 2`. A v2 save loads unchanged.
8. **Receipts**:
   - Processing the same `PurchaseId` twice grants once.
   - Granted is never returned before a successful save in a live server.
   - NotProcessedYet is returned when the player is absent or not loaded.
   - The Wins pack doesn't change `WinsEarned`.
9. **Passes**:
   - 2x Wins doubles only Wins from chopping.
   - Auto-collect banks every 10 s outside the hub.
   - Buying a pass mid-session takes effect at once.
   - The Store button is shown only when an id is not 0.
10. **Analytics**: every call is wrapped in a `pcall`, each funnel step is logged once per player across sessions, and there is no per-plant event.
11. Phones: the Daily and Store buttons and popups don't cover the jump button or thumbstick area. Text is at least 22 design px, and close buttons can be tapped at UIScale 0.5.
12. README covers leaderstats, boards, badges, the daily reward, passes and products, and analytics, including "ids are 0 until set". BACKLOG is updated, and `docs/SOUNDS.md` exists.

## Roll call

| Role | Task this milestone |
|---|---|
| PM | This plan, sign-off against criteria 1 to 12, move the items in BACKLOG to Done or Next, and list the [Studio] playtests for Syed. |
| Game designer | Specs above. Add the Config block (below) to `Config.luau`. Check the daily and pack amounts after Syed's pacing playtest. |
| Senior developer | Profile v2 plus the migration chain and `saveNow`. New services `Leaderboards.luau`, `Badges.luau`, `Daily.luau`, `Monetization.luau` (passes, `ProcessReceipt`, auto-collect), and `Analytics.luau` (helper). leaderstats in PlayerData. `BestZone` and the 2x multiplier in Chop. Hooks in Shop (first axe, first trail, rebirth). New remote `ClaimDaily` and the client events `DailyClaimed` and `Toast` (reused). |
| Builder | Two leaderboard boards in `World.luau` (via a `Models.buildBoard` helper) at the Config positions, styled like the hub stone and signs, with a `SurfaceGui` (`PixelsPerStud` about 40, `LightInfluence` 0) and named `TopWinsBoard` and `TopRebirthsBoard` for the client and server to fill. |
| UI and VFX | Daily button, countdown and popup, plus a burst on claim. Store button and popup (hidden when no ids are set). An "Auto +N" small toast. Phone check (criterion 11). The board `SurfaceGui` rows if they are rendered on the client, otherwise the server fills them. |
| Audio | Add `Config.Sounds.Reward` (empty id) and play it on a daily claim and a pack grant. Write `docs/SOUNDS.md` (done by PM/designer this round; Audio reviews it). |
| Growth | Review below. Write the pass and product names, descriptions and icons brief for Syed to use when he creates them. |
| Tester | Always runs: code review of every changed file (runtime errors, strict gaps, exploits on `ClaimDaily` and receipts, DataStore budget, leaks on PlayerRemoving), the migration test with a fake v1 table, and the phone overlap check. PASS or FAIL for each criterion, fix loop until PASS. |

## Recommended Config block (designer)

```lua
Config.Leaderboards = {
	Size = 10, RefreshSeconds = 60, MinBudget = 2,
	MinWinsToList = 100, -- don't write players below this (and 0 rebirths)
	WinsSuffix = "_TopWins", RebirthsSuffix = "_TopRebirths", -- appended to DataStoreName
	WinsBoardPosition = Vector3.new(-54, 0, 10), RebirthsBoardPosition = Vector3.new(54, 0, 10),
	BoardSize = Vector2.new(14, 18),
}
-- Badge asset ids: create on the Creator Dashboard, paste here. 0 = skipped.
Config.Badges = { Zone5 = 0, Zone10 = 0, FirstRebirth = 0, Rebirth10 = 0, FirstAxe = 0 }
Config.Daily = {
	CooldownHours = 20, StreakWindowHours = 48,
	Rewards = { 20, 30, 45, 60, 90, 120, 250 }, -- x zoneWins(BestZone); loops after day 7
	AutoOpenDelay = 3,
}
-- Ids 0 = inert (Store button hidden). RobuxPrice = the price to set on the website;
-- the UI shows the live price from GetProductInfo, never this number.
Config.Passes = {
	DoubleWins = { Id = 0, RobuxPrice = 199, Mult = 2, Name = "2x Wins", Text = "Double Wins from every plant you chop." },
	AutoCollect = { Id = 0, RobuxPrice = 149, Interval = 10, Name = "Auto-Collect", Text = "Your Wins bank every 10 s. No walking back!" },
}
Config.Products = {
	WinsPack = { Id = 0, RobuxPrice = 29, BestZonePlants = 300, Name = "Wins Pack", Text = "Wins worth 300 plants from your best zone." },
}
Config.ReceiptHistory = 50
Config.Analytics = {
	Enabled = true, EconomyBankInterval = 60,
	Funnel = { "Joined", "FirstChop", "SecondAxe", "FirstBank", "FirstAxeBought", "FirstTrail", "FirstRebirth" },
}
-- in Config.Sounds:
	Reward = { Id = "", Volume = 0.6, PitchMin = 1, PitchMax = 1 },
```

## Growth review (growth)

- **No paid random items.** Nothing sold has a random outcome (no crates or eggs), so the odds-disclosure and regional loot-box rules don't apply. Keep it that way: if a random item for Robux is ever added, it needs published odds and a growth review first.
- **Clear benefits.** The pass and product descriptions on the website must match Config `Text` word for word in meaning: "2x Wins from chopping (not daily rewards or packs)", "Auto-collect banks pending Wins every 10 s". Use no "best", "OP" or "free Robux" wording. Icons must be our own art with no Robux symbol.
- **No pay-to-skip-everything.**
  - The Wins pack scales with your best zone, so it can't buy end-game axes on day one.
  - Packs don't count towards the Wins leaderboard.
  - Nothing skips the rebirth level requirement (Auto-Rebirth stays deferred).
  - 2x Wins speeds up shopping but not chopping power.
  - Everything sold is also reachable for free.
  - There is no product to restore a broken daily streak.
- **Prices.** `RobuxPrice` values are placeholders and recommendations (2x Wins 199, Auto-collect 149, pack 29). Syed sets the real price on the website. The UI must read `GetProductInfo` and never show the Config number as a price. Revisit with real conversion data after 2 weeks.
- **Badges.** Badge creation may cost Robux after the free daily quota. Check the Creator Dashboard. Five meaningful badges, no "Welcome" badge.
- **Analytics.** No personal data in events, and funnel names are stable once live (renaming breaks the charts). Watch the funnel drop at SecondAxe and FirstBank to tune pacing. Target: D1 retention of 20% or more, and 60% or more of joiners reaching FirstBank.
- **Leaderboards.** Show DisplayName with @username (no filtering needed for platform names). Keep test accounts off the boards by bumping `DataStoreName` before launch.
- **Sign-off condition.** The Growth re-check happens when Syed pastes real ids, before the game goes public.

## Sign-off (PM)

- **Studio playtest (on Syed's PC)**: no script errors. Found too-fast early levels, pad labels hidden by the hedge, reversed pad order, small phone buttons and a menu overlapping the bottom bar. All fixed (`Zones.BaseXp` 8, Iron/Copper 120/400, daily rewards x2.5, AlwaysOnTop pad labels with MaxDistance 70, cheapest pad on the left, 88 px side buttons, menus sized by rows).
- **Tester**: round 1 FAIL (3 major, 4 minor), round 2 **PASS**. Its last minor items were fixed (no grants in sessions that can't save, comment fix, docs).
- **CI**: luau-compile, selene and rojo build pass.
- **Growth**: review above stands; nothing is published, every id is 0 so nothing is sold or awarded yet.
- **Needs Syed**: create badges, passes and the Wins Pack on the Creator Dashboard and paste ids; pick sounds (docs/SOUNDS.md); publish with API Services on; 4+ player test.
- **Roll call**: designer (spec, pacing retune), senior dev (services, receipts, saving), builder (boards, shop order), UI/VFX (Daily/Store panels, phone sizes), audio (Reward slot, SOUNDS.md), growth (review), tester (2 rounds) all reported.
