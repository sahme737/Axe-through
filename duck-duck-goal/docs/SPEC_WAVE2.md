# Wave 2 design spec: level-up features

Owner: game designer. Source: `docs/PLAN_REVIEW_FIXES.md` (Syed's picks, Dec 10) and the expert review. Numbers are grounded in the current code (`Config.Shop.Rewards` ~60 Bread a match, `Config.Match.Length` 180, `Config.Difficulty`, `Config.Juice.Tricks`). "Bread" means the currency under whatever display name wave 1's rename picks; the saved field stays `Bread`.
**Not in scope (phase 2):** friends bonus, invite rewards, private servers, party modes, shop prices.

## Rules for every feature
- The server decides. Clients show Player/Match attributes and send validated, rate-limited requests.
- Every number below goes in `Config.luau` under the named section. Every sound slot is new and EMPTY (`Id = ""`) and gets a row in `docs/SOUNDS.md`.
- Phone: nothing in the bottom-right 30% width x 35% height (BOOST, JUMP, DIVE). Text readable at UIScale 0.5 (smallest text 15 px before scale).
- Kids: nothing names a player negatively. No mid-play popups (meta toasts wait for Goal, Replay or Results). Bots carry a visible **BOT** chip in every mode.
- New saved fields go in through `PlayerData.migrate`: absent means the default, so old saves load unchanged. Schema `VERSION` goes from 1 to 2.

---

## 1. First session (package P5)
**Flow for a new player** (`TutorialDone` false): the welcome card auto-starts after **3 s** (`Session.WelcomeAutoStart` 6 -> 3). One teleport to a reserved Tutorial server, which needs an empty arena. The tutorial is cut to four steps: **Swim+Boost hoop, Bump, Score** (Dive and Jump become in-match tips). The tutorial goal sets `TutorialDone` (the first goal finishes the tutorial) and grants the starter hat. Then comes the real goal sequence and a 3 s "LET'S PLAY!" card. **The same server then switches in place** to `Bots` Easy (`Match.stop/configure/begin`, bots spawn, fresh 3-2-1). No trip home. PLAY AGAIN stays on this server; HOME teleports to a public server.
- If the tutorial is skipped: the starter hat is granted at the end of the first finished match instead.
- **In-match tips** during the first match only, top-centre under the score pill (`FirstSession.Tips`): Dive at 20 s, Jump at 45 s, Bonk at 70 s. Each shows 5 s, uses device-matched text, and is skipped if the player already did it.
- **Starter hat:** `FirstSession.StarterHat = "PropellerCap"`, auto-equipped, with a "NEW HAT!" card on the finish screen.
- **First chest is always an item:** `FirstSession.GuaranteedFirstChest = true`, using the cheapest-weighted `pickChest` with the starter hat already owned. Flag `Flags.FirstChestDone`.
- **Easy until ready:** while `Stats.Matches < 3` and `Stats.Wins == 0`, Vs bots preselects Easy and `Session.DefaultDifficulty` acts as Easy. An Online server fills bots at Easy while any such newbie is in the match (`FirstSession.EasyMatches = 3`).
- **Pay:** `Shop.Rewards.BotDifficultyScale.Easy = 0.7`, `Shop.StartingBread = 250` (new profiles only).
- **Lighting:** the first 3 matches use the Day mood on that client.

**Acceptance criteria:** a fresh account reaches its first Easy kickoff with exactly one teleport. The tutorial counts as done the moment the tutorial goal scores. Skipping the tutorial still gives the hat after match 1. The first chest is an item. A new profile shows 250. Easy pays 0.7x. **Sounds:** `NewItem`.

## 2. Analytics (P1)
New `Services/Analytics.luau`, every call wrapped in a pcall.
- **Onboarding** (`AnalyticsService:LogOnboardingFunnelStepEvent`): 1 Joined, 2 Ready (loading card gone), 3 TutorialStart, 4 SwimBoostDone, 5 BumpDone, 6 TutorialGoal, 7 FirstKickoff, 8 FirstMatchEnd, 9 SecondMatchStart, 10 FirstShopBuy.
- **Match funnel** (`LogFunnelStepEvent`, funnel `Match`, the session id is the match id): Kickoff, FirstTouch, Minute2, FullTime, PlayAgain or Home.
- **Economy** (`LogEconomyEvent`): sources MatchReward, Chest, Quest, Streak, LevelUp, GoldenBall, IAP; sink ShopBuy (item type = item Kind, SKU = item id).
- **Progression** (`LogProgressionCompleteEvent`): each level-up and each ranked tier-up.
- **Custom** (`LogCustomEvent`): MatchEnd (value = goals), Bonk, ClipSaved, QuestReroll.
- **Custom fields on every event:** Field01 `Mode-Difficulty` ("Bots-Easy", "Online-Medium", "Ranked-Pond"), Field02 Device (Phone / Tablet / PC / Console, from the client's one-time `ClientInfo` request validated against that list), Field03 `Bucket` (M1-3 / M4-10 / M11+).

**Acceptance criteria:** events fire in Studio without errors. Growth reviews the event list before launch. **Sounds:** none.

## 3. Results screen, awards, Play of the Game (P1 server, P2 UI, P3 clip playback)
**Timeline** (`Config.Results`; `Match.ResultsTime` 10 -> **25**):

| 0-2.5 s | 2.5-~10 s | Rest |
|---|---|---|
| Banner, team-relative: "YOU WIN!" / "Close one!" (lost by 1) / "Good game!" | **Play of the Game** (best goal of the match, max `PotgMax = 8` s, skippable) with a **SAVE CLIP** pill | 3D podium (winning team's 3 ducks in their cosmetics, MVP raised and spotlit), award cards, personal highlight line, reward and chest card, PLAY AGAIN / HOME |

- **PLAY AGAIN** (big, gold, bottom-left-centre) carries a countdown ring, `PlayAgainCountdown = 15`; at 0 it plays again by itself. **HOME** sits beside it. On reserved servers the next match starts as soon as every human has pressed PLAY AGAIN (`Lobby` action `PlayAgain`, one vote per human). On Online servers it starts when everyone has voted or the countdown ends.
- **Phone layout:** title top-centre, podium centre, award cards in a row under it (up to 3 visible, swipe for more), reward and chest card middle-right (above the reserved corner), buttons bottom-left-centre. ShopUi's reward card moves inside this screen.
- **Play of the Game score** (server, per goal): `ballSpeed + 20 x tricks + 30 buzzer-beater + 25 overtime winner + 15 aerial`. The `Goal` remote gains a 6th argument, `goalId`. New remote `PlayOfGame(goalId, scorer, speedKmh)` at results. Each client keeps a trimmed copy of every goal's recording (at most `Replay.KeepGoals = 8`, about 6 s at 30 Hz) and plays the named one through `Replay.playClip(goalId, onDone)`. If the client doesn't have it (joined late), that section is skipped.
- **SAVE CLIP:** tapping it replays the Play of the Game from the start while capturing video with CaptureService's video capture, then prompts to save to the gallery. Where video capture isn't available (pcall fails or policy blocks it), it takes a screenshot of the podium. The button is hidden when neither works. Growth checks the age policy (Moments are 13+).

### Awards (`Config.Awards`, server `Services/Awards.luau`)
Each award goes to its best qualifier; ties share it. Then every human with no award gets a fallback, so **everyone gets at least one**. Cards show at most 2 per player. Bots can win awards (shown with the BOT chip).

| Id | Card text | Rule (minimum) |
|---|---|---|
| Mvp | MVP | Top score across **both** teams (replaces winners-only MVP) |
| Sharpshooter | "2 goals!" | Most goals (2 or more) |
| Playmaker | "Playmaker" | Most assists (1 or more) |
| Wall | "The Wall" | Most saves (2 or more) |
| TopSpeed | "Top Speed 89 km/h" | Fastest hit (60 km/h or more) |
| SplashStar | "Splash Star" | Most deep-dive bursts (3 or more) |
| SkyDuck | "Sky Duck" | Most aerial touches (2 or more) |
| Magnet | "Ball Magnet" | Most touches (12 or more) |
| Trickster | "Trickster" | Most trick points (40 or more) |
| Dribbler | "Dribble King 4.2 s" | Longest dribble carry (2 s or more) |
| Clutch | "Clutch!" | Scored the winner, an equaliser in the last 30 s, or a buzzer-beater |
| NeverGiveUp | "Never Gave Up" | Losing team, scored or saved in the last 60 s |
| TeamPlayer (fallback) | "12 touches" | 1 or more touches |
| GoodSport (fallback) | "Good Sport" | Everyone else |

**Personal highlight** (one line, the first that matches): "Hat trick!", "You scored the winner!", "Your {n} km/h screamer!", "{n} saves kept it close!", "Your first goal!", "Close one! Rematch?" (lost by 1), "{n} touches. Next one's yours!". Templates live in `Config.Results.Highlights`.

**New per-duck match stats** (Match attributes): `TopHit`, `Bursts`, `Aerials`, `Touches`, `TrickPts`, `DribbleBest`, `LateGoal`.

**Acceptance criteria:** every human sees at least 1 award and a highlight line, including the losing team. The countdown auto-plays-again. HOME works on every server kind. Play of the Game is skipped cleanly when the clip is missing. Nothing sits in the bottom-right. **Sounds:** `AwardPop`, `ResultsWin`, `ResultsLose` (gentle), `CountdownTick`.

## 4. Quack Bonk (P4 server and physics, P3 visuals)
Boost into an **opponent** at closing speed `Bonk.MinSpeed = 55` or more: the victim does a cartoon spin-out with stars, a squeak and a "BONK!" word. No points, no feed row, no quest.

| Config.Bonk | Value |
|---|---|
| RequireBoost | true |
| SpinTime | 0.9 s (2 turns); victim keeps 25% steering (`ControlDuring = 0.25`) and can't boost |
| Knock / KnockUp | 22 / 14 studs/s (a light shove, not a fling) |
| BoostRefund | +15 boost to the victim (a consolation that helps them recover) |
| AttackerCooldown | 3 s |
| VictimImmune | 5 s after any bonk (shown as a faint shimmer) |
| PairCooldown | 10 s, same attacker on the same victim |
| AntiChain | 2 bonks on one victim within 30 s -> 15 s immune |
| KickoffGrace | 3 s after GO |
| NewPlayerShield | players in their first 2 matches can't be bonked |
| Bots | only Hard bots bonk, `BotChance = 0.3` when already on course |

- **Detection:** the attacker's client claims a bonk (`Bonk(victimModel)`). The server checks: both ducks live, opposite teams, attacker's `Boosting` attribute set, distance within the two radii + `ClaimRange = 4.5` + `MaxLag = 10` on server positions, every cooldown, and a limit of 4 claims per second. Bots are checked on the server. The server fires `Bonked(victim, attacker, dir)` to all. The victim's owner applies the spin in `DuckControl`. Not in the tutorial or the replay.

**Acceptance criteria:** a kid can't be bonked more than twice in 30 s. Each spin lasts under 1 s. A forged claim from 20 studs away is rejected. **Sounds:** `Bonk` (exists), `BonkSpin` (squeak and twirl).

## 5. Buzzer-beater (P1 rule, P4 trick)
At 0:00 play goes on if the ball is in the air (its bottom more than `AirborneHeight = 2` above the water) or within `NearGoal = 70` of a mouth and moving toward it at `TowardSpeed = 20` or faster. The Match attribute `Buzzer = true`, the clock flashes 0:00, and a `BUZZER!` chip shows. It ends when the ball lands (in the water for `LandGrace = 0.25` s), a goal scores, or after `MaxTime = 6` s. A goal counts; a tie goes to golden-goal overtime as now. `Feel` credits the trick **BUZZER BEATER +30** when `Buzzer` is true at the goal. Config in `Match.Buzzer`.

**Acceptance criteria:** a ball in the air at 0:00 that then scores counts. A ball that's still on the water ends the match on time. **Sounds:** `Buzzer` (wave 1 slot), `BuzzerBeater` (crowd-roar stinger).

## 6. Comic words, duck expressions, camera flashes, ball heat (P3)
- **Comic words** (`Config.ComicWords`; uses TextFx Title in a pooled BillboardGui, 0.9 s pop, wobble and fade, at most 3 at once (2 on Low), within 160 studs). Triggers: **SPLOOSH!** (dive burst, or the ball landing at 50+), **BONK!** (bonk), **QUACK!** (quack emote, small), **WHOOSH!** (strip ride, own duck only), **GULP!** (ball swallowed). Bright fills: yellow, pink, cyan, with a navy outline. They work with no sound.
- **Duck expressions** (new `Expressions.luau`, client only, on live ducks). Eyes are 2 pupils plus brow and beak parts added by `DuckModel` (flagged `Face`, so replay clones carry the neutral face).

| State | Face | When |
|---|---|---|
| Idle | Blinks every 2.5-5 s; pupils follow the ball within 80 studs (offset clamped) | Default |
| Boost | Determined brows | Boosting |
| Bonked | Spiral eyes + 3 orbiting stars | For SpinTime |
| Scored | Happy ^^ eyes | 2 s after own team scores |
| Conceded | Surprised O beak (never sad) | 1.5 s |
| Results | Winners happy, others determined grin | Podium |

  Squash and stretch: on a jump Y x1.15 for 0.12 s, on landing x0.85, on a hard hit x0.9. On Low quality: blinks and boost brows only.
- **Replay camera flashes** (Syed's pick, replaces the stadium colour flash; `Config.CameraFlash`, run from `Replay`/`Crowd`). Small white starburst sprites with a 0.12 s lens glint pop on random seats inside the replay camera's view: `Rate = 6`/s through the replay, plus a `Burst = 25` over 0.5 s at the touch and at the dunk (Low: 3/s and 10). Safety: each flash covers at most 2% of the screen, at most 4 are visible at once, and nothing full-screen ever strobes (below 3 Hz). No lights.
- **Ball heat comet** (`Config.BallHeat`): after a hit of 100 km/h or more the server sets the ball attribute `Heat = 1`. It decays over 3 s, or drops to 0 below 50 km/h. The client adds a flame-orange-to-pink trail (width 4, lifetime 0.5), embers at 20/s and a rim glow tinted by the last touch's team. Low quality: trail only.
- **Arena moods** (builder sets the values in `Config.Moods.Presets`; Match picks one at each match start and sets the Match attribute `Mood`; the client tweens Lighting, Atmosphere and Bloom). Weights: Day 0.5, Sunset 0.3, Night 0.2. Golden Ball windows force Sunset. Night brightens the ribs, goal glow and floodlights. Low quality at Night: no extra lights. New players see Day (section 1).

**Acceptance criteria:** a bonk or burst shows a word with no audio. Faces blink and track the ball. The replay has flashes, a burst at the dunk and no full-screen strobe. A screamer leaves a comet. Night is readable on a phone. **Sounds:** `CameraFlash` (wave 1 slot, played only on bursts, at most 1 per 0.3 s), `Sploosh` (optional; silent is fine).

## 7. XP, levels, quests, streak (P1 server, P2 UI)
**XP per match** (`Config.Progression.MatchXp`, needs `Shop.Rewards.MinSeconds` and the AFK guard): Played 40, Win 25, Goal 15, Assist 10, Save 10, Shot 3, trick points x0.25, each award 10, `Cap = 180`. A typical match gives about 100. Golden Ball goals give double goal XP.
**Curve:** `Need(L) = min(100 + 40 x (L-1), 1200)`, `MaxLevel = 100`. Level 5 comes at about 7 matches, Level 10 at about 25, Level 20 at about 90.

| Level | Reward |
|---|---|
| 2 | 50 Bread |
| 3 | Name tag **Splash** + Ranked unlocked |
| 4 | 75 Bread |
| 5 | Duck **Bath Bomb** |
| 6, 7, 9 | 100 Bread |
| 8 | Tag **Sunset** |
| 10 | Cowboy Hat (400 Bread if owned) |
| 12, 14 | 150 Bread |
| 15 | Tag **Bubblegum** |
| 20 | Duck **Night Owl** |
| 25 | Tag **Rainbow** |
| 30 | Viking Helmet (600 Bread if owned) |
| 40 | Tag **Galaxy** |
| 50 | Duck **Diamond** |
| Any other | 50 + 10 x floor(L/10) Bread |

The **nameplate** shows a `Lv 12` chip left of the name, in the equipped tag style. Bots show `BOT` instead.
**Name-tag styles** (free and earned, balancing the VIP gold tag): Catalog Kind `Tag`, `Earned = true`. Plain (default), Splash, Streaky, Sunset, Bubblegum, Rainbow, Galaxy. Each is a gradient fill plus stroke colour in `Config.Progression.TagStyles`, equipped with `ShopEquip`.

**Daily quests** (`Config.Quests`). 3 a day (one Easy, one Medium, one Hard), reset at 00:00 UTC. One free reroll a day (same tier). Rewards are automatic: Easy 40 XP + 30 Bread, Medium 60 XP + 50, Hard 90 XP + 80, all three +50 XP. Count in every mode except the tutorial.

| Id | Text | Target | Tier |
|---|---|---|---|
| Play | Play 3 matches | 3 | Easy |
| Touch | Touch the ball 25 times | 25 | Easy |
| Shots | Take 3 shots on goal | 3 | Easy |
| Bursts | Burst out of a deep dive 4 times | 4 | Easy |
| Strips | Ride a boost strip 3 times | 3 | Easy |
| Goals | Score 2 goals | 2 | Medium |
| Assist | Get an assist | 1 | Medium |
| Saves | Make 2 saves | 2 | Medium |
| Tricks | Land 2 tricks | 2 | Medium |
| Aerial | 3 aerial touches | 3 | Medium |
| Screamer | Hit a 100 km/h screamer | 1 | Hard |
| Win | Win a match (any mode) | 1 | Hard |
| Dribble | Land a HEAD DRIBBLE | 1 | Hard |

**Forgiving 7-day streak** (`Config.Streak`). A day counts on the first match finished (60 s or more in it) on a new UTC day. A missed day **pauses** the streak; it never resets. After day 7 it wraps to day 1 and `Cycles` goes up by 1.

| Day | 1 | 2 | 3 | 4 | 5 | 6 | 7 |
|---|---|---|---|---|---|---|---|
| Reward | 50 Bread | 75 XP | 100 Bread | Tag **Streaky** (later cycles: 100 XP) | 150 Bread | 150 XP | Duck **Sunset** (later cycles: 300 Bread) |

**UI (P2):** on Home, a level bar under the logo (top-left), a QUESTS button and streak dots on the left column, and quest cards with a reroll button. In a match, quest ticks and level-ups queue until Goal, Replay or Results: a small top-left chip, then a level-up card in Results.

**Saved data** (`Profile`): `Xp: number`; `Quests = { Day, List = {{Id, Progress, Done}}, Rerolled }`; `Streak = { Count, LastDay, Cycles, Total }`; `Weekly = { Week, Xp }`; `Stats` adds `Assists, Saves, Tricks, Screamers, GoldenGoals`; `Equip.Tag`.
**Attributes:** `Level`, `XpInto`, `XpNeed`, `EquipTag`, `StreakCount`.
**Remotes:** `Progress` client->server (`"Reroll", slot` / `"Board"`; 2 per second); `ProgressUpdate` server->client (quests, streak, unlocks); `LevelUp(level, rewards)`.

**Acceptance criteria:** an old save loads at Level 1 with its items. Rewards are granted once (they're in the save before the toast shows). Missing 3 days and coming back keeps the streak count. The reroll works once a day. **Sounds:** `LevelUp`, `QuestDone`, `StreakDay`, `Unlock`.

## 8. Golden Ball event (P1 server, P3 look)
Schedule (`Config.GoldenBall`, worked out from `os.time()` UTC, so every server agrees): **every 3 hours on the hour (00, 03, 06 ... UTC) for 15 minutes**, plus **Golden Hour on Saturday and Sunday 17:00-19:00 UTC**. A match that kicks off inside a window is golden for the whole match: gold ball skin with sparkles, Sunset mood, goals worth double goal XP, and **+10 Bread per golden goal** (at most 3 a match, outside `Rewards.Cap`). The Home screen shows a "GOLDEN BALL in 1:42:10" chip, or "LIVE!". The Match attribute is `Golden`.

**Acceptance criteria:** the windows match on two servers. A goal counts toward `GoldenGoals` and the Golden Hour duck. **Sounds:** `GoldenStart` (sparkly jingle at kickoff).

## 9. Server crown and weekly board (P1 server, P2/P3 UI)
- **Crown:** the human with the most XP earned this server visit (at least 1 finished match, at least 2 humans on the server; ties go to whoever got there first). Attribute `Crown = true` adds a small crown icon on the nameplate and the Home greeting "Server champ!".
- **Weekly board:** OrderedDataStore `QL_WeeklyXp_<week>` (week = floor((os.time() - 345600) / 604800), so it resets Monday 00:00 UTC). Each player's weekly XP is written at match end, at most once per 60 s per player. Each server reads the top 50 every 300 s and caches it. Display names come from `UserService`. Home BOARD panel: top 50 plus "You: #312". On failure it shows "Board is resting".

**Acceptance criteria:** stays inside the DataStore budget with 8 players. The board shows display names only. **Sounds:** `Crown`.

## 10. Earned duck collection (P1 grants, P2 screen)
Earned only, never sold, never random. Each duck is a Catalog `Color` item with `Earned = true` and `Price = 0`: `Catalog.isFree` must exclude Earned, and `ShopBuy` must refuse it. It's granted into `Owned` when its milestone is checked (at match end and on level-up). Home COLLECTION screen: a 3 x 4 grid; locked ducks show as a silhouette with the milestone text and progress.

| Id | Name | Milestone | Look |
|---|---|---|---|
| PondPal | Pond Pal | Finish the tutorial | teal |
| BathBomb | Bath Bomb | Level 5 | pink, Sparkle |
| SunsetDuck | Sunset | Complete a 7-day streak | orange-pink |
| SplashHero | Splash Hero | 25 career goals | bright cyan |
| Lifeguard | Lifeguard | 30 career saves | red |
| Trickster | Trickster | 50 career tricks | lime Neon |
| GoldenHour | Golden Hour | Score a Golden Ball goal | honey Metal (not VIP gold) |
| Champion | Champion | 25 wins | pearl, Reflectance 0.3 |
| LakeLegend | Lake Legend | Reach Lake tier in Ranked | ice blue, Ice |
| NightOwl | Night Owl | Level 20 | purple Neon |
| Diamond | Diamond | Level 50 | Glass, Reflectance 0.5 |

**Acceptance criteria:** each milestone grants exactly once. Earned ducks can't be bought and don't appear in the chest. **Sounds:** `Unlock`.

## 11. Ranked, light version (P1 server, P5 lobby, P2 card)
The "Competitive (coming soon)" card becomes **RANKED**, unlocked at Level 3. Without cross-server matchmaking it runs on a reserved server like Vs bots: you (or your squad) against bots set by your tier. **Every bot is labelled BOT**, and the loading card says "You + 2 BOTS vs 3 BOTS". Humans on a squad share the highest member's tier. Kind `Ranked` in `Match.configure`.

| Tier | Points | Opponents | Bot teammates |
|---|---|---|---|
| Puddle | 0 | Easy | Medium |
| Pond | 100 | Medium | Medium |
| Lake | 250 | Medium, ReactionDelay 0.15 | Medium |
| River | 450 | Hard | Hard |
| Ocean | 700 | Hard | Hard |
| Legend | 1000 | Hard, Mistake 0.02 | Hard |

**Points** (`Config.Ranked`): Win +20, +1 per goal of margin (up to +3), MVP +5. Loss -8. Your first 5 ranked matches (placements) never lose points. **No demotion:** points never drop below the floor of your best tier. Leaving early counts as a loss. Kid-wellbeing easing (section 12) applies here too. Ranked pays Bread at Hard scale. Saved: `Ranked = { Points, Best, Played }`. Attributes: `RankTier`, `RankPoints`. Nameplate tier icon in Ranked. Tier-up card in Results.

**Acceptance criteria:** points change once per match. You can't drop a tier. Bots are clearly labelled. Ranked is locked below Level 3. **Sounds:** `RankUp`.

## 12. Feel and bots (P4)
- **Client-detected hits** (`Config.Ball.ClientHit`): the owner's client detects its own duck touching the ball (local positions, radii + `TouchRange`) and sends `BallTouch(clientBallPos, duckVel)`. The server accepts if: the server duck is within `MaxLagDistance = 14` of the server ball, the claimed speed is at most `MaxClaimSpeed = 110` and within `SpeedTolerance = 30` of the server-observed speed, the claimed ball position is within 14 of the server ball, `HitCooldown` holds, and there are 12 or fewer claims per second. It then applies the normal kick (`MaxHitSpeed` cap) with the touch credited as now. Server detection stays on for bots and as a fallback, deduped per duck within `HitCooldown`.
- **Air-boost aim assist** (`Config.Duck.AirAssist`): airborne and boosting, with the predicted ball (`Lead = 0.25` s) within `Range = 60` and `Cone = 35°` of the camera aim: blend the aim toward the ball by `Strength = 0.6`, pitch up to `MaxPitch = 55°`.
- **Wall riding** (`Config.Duck.Wall`): the probe runs along the last surface normal (`Probe = 3.2`). At `MinSpeed = 26` or more, `StickAccel = 80` holds the duck on surfaces up to `MaxAngle = 95°`. A jump on the wall pushes along the normal (`JumpNormal = 0.7`) plus up. The duck detaches after `DetachTime = 0.25` s below the speed.
- **Suction grace** (`Config.Goal.SuctionGrace = 0.6`, `SuctionGraceRadius = 70`): when a defender of that goal touches the ball within the radius, that goal's suction is ignored for 0.6 s.
- **Head-dribble trick:** builds on `DribbleCarry`. Carry touches (or the ball resting on the head: its bottom within 1.5 of the duck's top, flat offset 2.5 or less) by the same duck with gaps of `Gap = 0.5` s or less, lasting `HeadDribble.Time = 2.5` s, earn **HEAD DRIBBLE +20** (`Juice.Tricks.HeadDribble`). It feeds the `DribbleBest` stat.
- **Bot rebalance** (`Config.Difficulty`; new fields `ReactionDelay`, `Dives`, `Strips`, `AirBoost`):

| | Easy | Medium | Hard |
|---|---|---|---|
| SpeedScale | 0.68 -> **0.85** | 1 | 1 |
| DodgeChance (header dash) | 0.15 | 1 -> **0.5** | 1 |
| ReactionDelay | **0.45** | **0.25** | **0.08** |
| Dives / Strips / AirBoost | no | no | **yes** |

- **Kid adds:** `Difficulty.Ease = { Lead = 3, SpeedScale = 0.85, MistakeAdd = 0.12 }`: when a team leads by 3 or more and the trailing team has a human, the leading team's bots ease quietly (no UI). `Replay.AutoSkip.ConcededInARow = 2`: after a team concedes 2 goals in a row, its humans skip replays automatically (a "Next kickoff!" pill shows instead) until that team scores. The server sets the attribute `AutoSkipReplay` and counts their skip vote.

**Acceptance criteria:** with 0.15 s of added lag, hits feel instant (Studio). A forged touch from 30 studs away is rejected. The duck rides past 45° and jumps off. A clear from the mouth isn't sucked back in. Easy loses to an average kid, Medium is fair, and Hard visibly dives and flies. **Sounds:** `Squeak`, `DiveIn`, `BurstOut`, `StripWhoosh`, `SuctionHum` (wave 1 slots).

---

## Saved data summary (PlayerData v2; all optional on load)
`Xp`, `Quests`, `Streak`, `Weekly`, `Ranked`, `Equip.Tag` (default "Plain"), `Stats.{Assists, Saves, Tricks, Screamers, GoldenGoals}`, `Flags.{FirstChestDone, StarterHatGiven}`. Earned ducks and tags live in `Owned`. Unknown keys are kept, per the wave 1 fix. New API from P1 for other packages: `PlayerData.grant(player, itemId, source)`, `Progression.addStat(player, stat, n)`, `Analytics.onboarding(player, step)`, `Analytics.event(name, player, value)`.

## New sound slots (all `Id = ""`)
NewItem, AwardPop, ResultsWin, ResultsLose, CountdownTick, BonkSpin, BuzzerBeater, Sploosh, LevelUp, QuestDone, StreakDay, Unlock, GoldenStart, Crown, RankUp. Reused from wave 1: Squeak, DiveIn, BurstOut, StripWhoosh, SuctionHum, Tick, Buzzer, CameraFlash, Bonk. Audio adds the slots and `docs/SOUNDS.md` rows; Syed picks the ids.

## Build packages (disjoint files)
Each package edits only its own files and its own `Config` sections (append new sections at the end of its block; never edit another package's section). Interfaces above are fixed now so packages can build in parallel; callers guard with `if Module.fn then`.

| Package | Owner | Files (exclusive) | Config sections |
|---|---|---|---|
| **P1 Server meta** | Senior dev | `PlayerData`, `Match`, `Shop`, `Net`, `Catalog`; new `Analytics`, `Progression` (XP, quests, streak, collection grants), `Awards`, `Ranked`, `Leaderboard` (crown + weekly), `Events` (Golden Ball, mood pick); `init.server` | Shop (Items/earned ducks/tags, StartingBread, Easy 0.7), Progression, Quests, Streak, Awards, Results.Highlights, Ranked, GoldenBall, Analytics, Match.Buzzer, Match.ResultsTime |
| **P2 Results + HUD/Home UI** | UI and VFX (UI) | `Hud`, `ShopUi`, `Home`, `UiKit`; new `Results` (screen, podium, awards, PLAY AGAIN/HOME, SAVE CLIP), `ProgressUi` (level bar, quests, streak, collection, board, level-up and tier-up cards) | Results (layout/timing), Home additions, Hud additions |
| **P3 VFX** | UI and VFX (VFX) + Builder | `Replay`, `ReplayOverlay`, `Effects` (nameplate chips: level, tag style, crown, BOT, tier), `Crowd` (camera flashes), `Water` (heat trail), `Juice` (bonk visuals), `Celebrations`, `DuckModel` (face parts); new `Expressions`, `ComicWords`, `Moods` | ComicWords, Expressions, CameraFlash, BallHeat, Moods (builder), Effects.Tag additions, Replay.KeepGoals/AutoSkip UI |
| **P4 Feel / physics / bots** | Senior dev 2 | `DuckPhysics`, `DuckControl`, `Input`, `CameraRig`, `Ball`, `Ducks`, `Bots`, `Feel`, `ArenaGeometry` | Duck.AirAssist/Wall, Ball.ClientHit, Goal.SuctionGrace, Difficulty (+Ease), Bonk, Juice.Tricks (HeadDribble, BuzzerBeater) |
| **P5 First session** | Senior dev (or dev 3) | `Session` (+ `PlayRanked` and `PlayAgain` Lobby actions), `Tutorial`, `TutorialUi`, `src/first/*` | Session, Tutorial, FirstSession |
| **Audio** | Audio | `Audio`, `docs/SOUNDS.md` | Sounds |

**Cross-package contracts (attributes and remotes, no shared file edits):** Match attributes `Buzzer`, `Golden`, `Mood`, `Heat` (on the ball); Player attributes `Level`, `XpInto`, `XpNeed`, `EquipTag`, `Crown`, `RankTier`, `RankPoints`, `AutoSkipReplay`, `NewPlayer`, `Boosting`; remotes `Bonk`, `Bonked`, `BallTouch`, `ClientInfo`, `Progress`, `ProgressUpdate`, `LevelUp`, `PlayOfGame`, `Awards` (results payload: per player awards, highlight, XP, rank delta). All of them are declared in `Net.luau` by P1 first, as a 30-minute "interfaces" commit that every package rebases on.

**Order:** P1 interfaces commit, then P1 to P5 in parallel, then merge in order P1, P4, P5, P3, P2, then the tester's full pass (exploits on `Bonk`/`BallTouch`/`Progress`, DataStore budget, phone layout of Results and Home, leaks in pooled words and flashes), then Growth reviews analytics, CaptureService and ranked labelling, then PM sign-off and README/BACKLOG updates.

**Manual Studio playtests (Syed):** hit feel at 0.15 s lag; Bonk fun versus frustration with a kid; how strong wall riding and aim assist feel; the bot difficulty ladder; Night mood on a phone; SAVE CLIP on a real device.
