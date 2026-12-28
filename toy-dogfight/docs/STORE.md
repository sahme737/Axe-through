# Store page, setup and soft launch

Growth role, 2026-12-28. **[V]** = verified, with a source at the end (Roblox pages were read as copies stored between October and 27 December 2026; look at the live page before acting). **[R]** = our recommendation. **[?]** = could not be checked from here. Nothing here is published, bought or created; each step needs Syed's yes.

## 1. Know this first

- **A new public game does not reach children on day one. [V1]** It is first shown only to age-checked users of 16 and over. To reach 5-8 (Roblox Kids) and 9-15 (Select) it needs 100 unique plays from "highly engaged", age-checked users inside 60 days, a safety review and a full content rating. So our soft launch measures teenagers and adults, not our main audience.
- **The creator account needs [V1]:** age check (government ID at 18+), 2-Step Verification, good standing, and either 2 months in a row of Roblox Plus or Premium, or a one-time 1,000 Robux fee per game. The fee is refunded automatically after 90 days unless the game is taken down for breaking the rules. A 50,000 Robux fast review exists; we don't need it.
- **Chat is off by default for 5-8 and limited for 9-15. [V1]** Never make a feature depend on typing to someone.

## 2. Name (Syed decides)

What "checked" means: web searches that cover Steam, app stores and trademark sites on 2026-12-28. Roblox's and Steam's own search could not be opened from here **[?]**. Before choosing: type the name into Roblox search, Steam, and the UK and US trademark registers. This is not legal advice.

| Idea | Clashes found | View |
|---|---|---|
| **Lights On Squadron** | None. "Lights Out" is a well-known puzzle game | **Our pick.** Says what you do: turn rooms your color. Add "Toy Planes" after it so search understands it |
| **Carpet Squadron** | None | Funny, short, says "tiny planes indoors" |
| **Plastic Aces** | No game; results are plastic playing cards | Good sound. Many plane games use "Aces" |
| **Kitchen Aces** | No game; a "Kitchen Ace" trademark entry, and cooking games fill the results | People may expect cooking |
| **Snap Squadron** | No exact match, but "Snap Ships" is a trademarked building-toy brand | Highest risk of the five. Only after a proper trademark check |

Avoid:
- **Toy Dogfight** (working title): no exact match, but it sits close to *Airfix Dogfighter*, the game that inspired us, and Airfix is a live Hornby trademark. Fine for testing, not for launch.
- **Toybox Aces**: a toy plane game with a Steam page. **House Fighters**: a released game about toy planes in a house. **Tiny Planes**: already on Roblox.
- Never put another game's or brand's name in the title, description or art.

The final name goes in **two** places: `src/shared/Config/Ui.luau` (`Title`) and `src/first/Loading.client.luau` (the two lines "TOY" and "DOGFIGHT").

## 3. Words for the page [R]

Roblox asks for a first sentence that sums up the game, and no keyword stuffing **[V2]**.

**Short (first line, ads, events):**
> Fly toy planes through a giant house and light up every room in your team's color!

**Long:**
> Fly toy planes through a giant house and light up every room in your team's color!
>
> Two teams, six planes each, five minutes. Dive through a light switch and the whole room turns red or blue. Race the model train for the big firework. Chase planes up the chimney, under the sofa and behind the TV.
>
> ✈ BUILD YOUR PLANES: collect parts, snap the pieces together, and fly what you built. Six planes, all earned by playing
> ✈ EVERY MATCH HAS A SURPRISE: a blackout, a golden room or a rocket rush
> ✈ FLY WITH FRIENDS: squads of four always share a team
> ✈ FIND SIX SECRETS hidden in the house
> ✈ MAKE IT YOURS: paints, stickers, trails and propellers
>
> Plays on phone, tablet, computer and gamepad. Empty seats are filled by bots.
> Anything sold is only a look. Nothing you buy makes a plane stronger.

Only promise what is live. Cut the gamepad words if nobody has tested one. Don't write "best", "free Robux", "limited" or codes: Roblox lists "leading with giveaways" as a reason for less exposure **[V3]**.

## 4. Icon and thumbnails

Rules **[V4]**: icon square, at least 512 x 512, and still clear at 150 x 150. Thumbnails 16:9, ideally 1920 x 1080, up to 10. They must show the real game. No firearms pointed at the viewer or another character. Two to five active thumbnails switch on personalization.

All art comes from our own models in the real house, no drawn or emoji art. **[R]**

**Icon**
- **A, first choice:** Sprout big and tilted, three-quarter view, mid-roll through a glowing blue switch ring. The room is half warm red, half blue. No words. Guns not firing.
- **B:** two planes, red and blue, racing side by side at the ring, noses apart, train blurred behind.

**Thumbnails, in order**
1. **The hook:** plane through the ring, the kitchen flips from red to blue. "TURN THE ROOM YOUR COLOR"
2. **The scale:** a tiny plane between chair legs with the kitchen towering over it. No words
3. **The race:** planes chasing the train and its firework. "RACE THE TRAIN"
4. **The build:** a half-built kit on the workbench, one wing snapping on. "BUILD WHAT YOU FLY"
5. **Friends:** four painted planes in formation out of the chimney. "BRING YOUR SQUAD"

Run 1, 2 and 4 first and compare. **Video:** 20 to 30 seconds of real play, ring flip in the first 2 seconds, no voice-over or music with words **[V4]**; three uploads a month. Every sound in it needs Syed's ear first.

## 5. Genre and content rating

**Genre [V5 for the list, R for the choice]:** Shooter, "Deathmatch Shooter" is the nearest true pair (firing ranged weapons at the other team). Second choice: Action, no subgenre. Not "Vehicle Sim", which people open to fly calmly.

**Questionnaire [V6 for the topics, R for the answers].** Syed answers it himself, truthfully, looking at the finished game:

| Topic | Suggested answer | Why |
|---|---|---|
| App type | Game | |
| Violence | Yes: fantastical, animated, unrealistic reaction, **often**, seen directly | Toy planes shoot pellets and burst into parts |
| Against humans or not? | Read the live wording. The targets are toy planes, but **a peg pilot with a face sits in most of them**, and players fly them | If in doubt take the stricter answer |
| Blood, gore, fear, crude humor, language, alcohol, gambling | None | The blackout is moonlight, not a scare |
| Purchases with Robux | No until a product exists, then Yes | |
| Paid random items, paid item trading | No | The level choice is free and shows both looks |
| Social hangout, free-form creation, AI, media sharing, sensitive issue | No | |
| Chat, private servers | Yes, Roblox's own chat and invite-only servers | |

**Expected:** Minimal or **Mild** ("repeated mild violence"). Mild still allows Kids and Select; Moderate would lose ages 5-8 **[V1]**. The questionnaire decides, not us. A wrong rating can get game and account moderated, so redo it after adding products, a weapon or a new room mood **[V6]**.

## 6. Policy check

| Topic | Result |
|---|---|
| Paid random items | **Clean.** Every set lists its contents, no paid currency, parts cannot be bought. The two-look level choice is random but free; odds are only required when Robux are involved **[V7]** |
| Strength for sale | **Clean.** Sets hold only looks, VIP adds looks and a mark, and VIP looks can still be bought with parts |
| Ads | **None in the game; keep it so. [R]** Ads may not urge children to buy or to ask a parent, and may not use "only" or "just" about a price **[V8]**. Use those rules for our own shop words too |
| Social links | **None in the game; keep it so.** Sharing links or invite codes for other sites inside a game is not allowed. Up to three may stand on the store page, where only 16+ see them **[V9]** |
| Group, like or favorite rewards | **None; keep it so. [R]** Roblox's own post on in-game group prompts warns against large rewards for joining **[V10]**. We found no clear official line on likes **[?]**, so don't pay for them |
| Player text | **Clean.** Two boxes exist (squad code, promo code). Neither text is ever shown to anyone else. Squad codes have no vowels. Roblox wants all text we don't control filtered before showing it **[V11]**: plane names or paint text would need that |
| Notifications | Not used. Personal ones go only to 13+ who opted in, and "false time pressure" is banned **[V12]**. Later, for finished things only |
| Honesty | No countdown offers, fake discounts or "limited" looks found. One missed day never breaks a streak. FLY AGAIN is a real choice with HOME beside it |
| Real aircraft | **Fixed 2026-12-28: players see "Puddle"** (the id in the code stays `mallard`). "Mallard" was a twin-engine, high-wing plane with a boat nose; the Grumman Mallard is a real twin-engine, high-wing flying boat of that name. "Comet" is a racer; the de Havilland Comet was a famous racer, though ours looks different |
| Brands | "HOUSE STORM" is one letter from Disney's *Toy Story*, in a toy game, in our biggest letters. Change it. No other toy brand found in the names |

## 7. Setup checklist (Syed, in the Creator Dashboard)

**Before first publish**
- [ ] Final name in both files (section 2)
- [ ] Account: age check, 2-Step Verification, Plus/Premium for 2 months or 1,000 Robux **[V1]**
- [ ] Publish from Studio as **private**. Decide person or group as owner first: group is better if anyone else will ever help **[R]**

**Place and game settings**
- [ ] **Maximum players: 12** per server. The game has exactly 12 seats; more would leave people without a plane. Server fill: Roblox optimized **[R]**
- [ ] **Studio access to API services: on** (Game Settings, Security). Studio needs it to test real saves; live servers save without it
- [ ] Test saves in a separate test copy, not the live game. Never rename `Save.store`: that wipes everyone
- [ ] HTTP requests: off. Third-party teleports and sales: off. The game uses neither **[R]**
- [ ] Devices: phone, tablet, computer; console only after a gamepad test
- [ ] Genre, content rating, description, icon, thumbnails (sections 3 to 5)

**Private servers [V13]:** the game must be public first. Audience, Advanced Settings, Allow private servers. **Leave "Requires Robux" off for the soft launch [R]**: friends playing together help us more than the income. Changing the price later cancels all subscriptions, so set it once.

**Badges, free, optional [V14]:** 512 x 512 image, cropped to a circle. Five a day are free, then 100 Robux each, so make ten over two days. Paste each id in `src/shared/Config/Shop.luau`, `Badges`: `firstDown`, `firstCapture`, `firstPrize`, `down100`, `down1000`, `capture50`, `capture500`, `dodge25`, `win25`, `mvp10`. Medals already earned are awarded on the next visit.

**Things to sell: not in the first soft launch [R].** An id of 0 stays hidden. The game must be published before products can be created. Prices are starting points, not verified.

| Name | Make it a | Price [R] | Paste the id in `Config/Shop.luau` |
|---|---|---|---|
| VIP | Pass | 249 | `Passes.vip.id` |
| Picnic set | Pass | 79 | `Passes.set_picnic.id` |
| Sweet shop set | Pass | 79 | `Passes.set_sweets.id` |
| Kitchen drawer set | Pass | 99 | `Passes.set_kitchen.id` |

- Path: Monetization, then Passes or Developer Products. Use the ⋯ menu, "Copy Asset ID" **[V15]**. Icon at most 512 x 512.
- Roblox advises **passes, not developer products, for things bought once [V15]**, and a set is bought once. So the three sets are passes in the code too: the looks are there while Roblox says the pass is.
- Check in a live private test: buy, leave at once, rejoin, the look is there. Then buy again: refused.
- **Promo codes:** `src/server/Services/Shop.luau`, `Shop.Codes`. Free gifts only, with a real end day if we state one.

## 8. The first ten minutes

**Good:** one FLY button, no pop-ups; flying in seconds; a Rookie to shoot; five short tutorial lines with SKIP; the light-switch moment inside a minute; the first kit piece already affordable after match one; goals and gifts wait until match two.

**Watch**
- **Joining late.** Under 60 s of play there is no finish or win reward. Somebody whose first match has 40 seconds left sees "Play a full match to earn parts" as their first result. Check how often with real data; if common, seat first-timers in a match with more time left.
- **Walls.** Steering on a phone is the biggest risk and today nothing measures it.
- **Loading.** The box may stay up to 25 s. Aim under 8 s on a mid-range phone.
- **Silence.** Every sound is still empty. Do not judge retention before Syed's sounds are in: a silent action game tests worse than it is.

**Reasons to return:** next piece on the home screen, plane of the day, three daily goals, first win, weekly friend goal, secrets, mastery. Enough for the first month; no more needed before launch. New kit or room every 3 to 4 weeks after that.

**Share and invite**
- The moment of the match and the room flip are the clips. A camera-friendly end beat already exists.
- INVITE FRIENDS is hidden inside the SQUAD page. Also show it on results for someone with no friend here, below FLY AGAIN, after their second match, never as a pop-up.
- A squad code works only on the same server. Put it in the invite's launch data (at most 200 characters **[V16]**) so a friend who taps the invite lands in the squad without typing.
- No reward for sending invites. Playing together already pays 10%.

## 9. Soft launch

Opt-in and small, in this order. Move on only when the gate is met.

| Stage | Who | Length | Gate |
|---|---|---|---|
| 0. Studio and private | Syed, his phone, one PC | until fixed | Steering feels good, sounds in, saves survive a rejoin |
| 1. Friends | 6 to 12 invited, a phone in at least half the hands | one evening, one full 6v6 | No blocker; phone at 30 fps or more; most press FLY AGAIN unasked |
| 2. Public, quiet | 16+ only, no ads, nothing for sale | 1 to 2 weeks | 200+ first sessions; the table below out of red |
| 3. Small push | a small ad budget Syed sets; aim for the 100 qualified plays | 2 weeks | 7-day return known; Kids and Select review passed |
| 4. Open | all ages allowed by the rating; looks and VIP on after a week | | Numbers hold with younger players |

**Do not compare week 2 with stage 4:** the audience changes from 16+ to children. Treat stage 4 as a new test.

### Numbers and what each would make us change

Targets are **our starting guesses [R]**, not Roblox figures. Roblox compares a game with similar ones once it has 100+ players a day **[V17]**; then use those instead. Under about 200 first sessions, a share can be off by 7 points either way, so don't act on small moves.

| Number | Where | Green | Red | If red, change |
|---|---|---|---|---|
| Left in the first 60 s | Roblox, first play bounce **[V3]** | < 15% | > 25% | Load time, then the first 10 s of flight |
| Pressed Fly / joined | first-session funnel | > 92% | < 85% | Loading, home screen on small phones |
| Hit someone / pressed Fly | `First` event | > 80% | < 65% | Touch aim help, a slower first target |
| Turned a room / pressed Fly | `First` event | > 70% | < 50% | Ring size, tutorial step 4, arrow |
| Finished a match / pressed Fly | funnel | > 60% | < 45% | Wall crashes first, then being downed too often |
| Wall crashes, first match, phone | `Crashes` | < 8 | > 15 | `steerResponse`, wall help, camera |
| Second match / finished one | funnel | > 65% | < 50% | Results length, bots too strong, the next goal |
| FLY AGAIN / matches finished | `FlyAgain`, `MatchResult` | > 50% | < 30% | Results screen; check it against people who just wait |
| Matches in the first session | `SessionMatch` | 3+ on average | < 2 | Pace to the second plane, variety |
| Next day return | Roblox retention | > 15% | < 8% | Second plane timing, plane of the day |
| 7-day return | Roblox retention | > 5% | < 2% | Weekly goals, new content sooner |
| Win and use per plane | `MatchResult` | 45-55% | > 60%, or one plane > 40% of use | That plane's numbers. Loaners skew use |
| Joined a squad | `SquadJoined` | > 10% | < 4% | Invite place, launch data |
| Frames, memory, crashes | Roblox performance, low-end phone | 30 fps+ | < 25 fps | Quality steps, house detail, trails |
| Likes | store page | > 80% | < 65% | Read comments; fix the top complaint |
| Buyers (stage 4) | Roblox monetization | 1%+ | - | The looks and previews. Never pressure, never power |

**Stop and go back to private** if saves are lost, a purchase is not delivered, or a serious cheat spreads.

### Is the analytics good enough?

Nearly. Covered: first session, matches per session, return days, FLY AGAIN, moments, surprises, secrets, planes, economy, purchases, inside Roblox's limits. Needed first:
1. **The funnel hides drop-off.** If a later step arrives, Roblox marks every earlier step complete **[V18]**. A player who finishes a match without a hit, a room or a kit piece still counts as having done them. Keep only join, fly, match and match2 in the funnel; send hit, capture and piece also as a custom event `First` with the step as its field.
2. **No crash count.** Add `Crashes` per finished or left match, with "first match yes/no" as a field. Roblox gives the operating system breakdown.
3. Nice to have: tutorial finished or skipped, seconds left when a first-timer joined, INVITE pressed, purchase window opened.

Events arrive only from the published game, not from Studio, so check them in stage 1.

## Sources

- V1 [Kids and Select](https://create.roblox.com/docs/en-us/production/publishing/kids-and-select.md), and V2 for the 1,000 Robux figure
- V2 [Publish games and places](https://create.roblox.com/docs/production/publishing/publish-games-and-places)
- V3 [Discovery](https://create.roblox.com/docs/discovery.md), [Discovery FAQ](https://create.roblox.com/docs/en-us/discovery-faq.md)
- V4 [Icons](https://create.roblox.com/docs/production/promotion/game-icons), [Thumbnails](https://create.roblox.com/docs/production/publishing/thumbnails)
- V5 [Genres](https://create.roblox.com/docs/production/publishing/experience-genres)
- V6 [Content maturity](https://create.roblox.com/docs/production/promotion/content-maturity.md), [Ratings](https://en.help.roblox.com/hc/en-us/articles/8862768451604-Content-Maturity-Ratings)
- V7 [Paid random items](https://create.roblox.com/docs/en-us/production/monetization/paid-random-items.md)
- V8 [Advertising Standards](https://en.help.roblox.com/hc/en-us/articles/13722260778260-Advertising-Standards), [Community Standards](https://about.roblox.com/community-standards)
- V9 [Social media links](https://create.roblox.com/docs/production/promotion/social-media-links.md)
- V10 [In-game community prompts, Roblox staff post](https://devforum.roblox.com/t/prompt-players-to-join-communities-from-in-experience/4135599)
- V11 [Text filtering](https://create.roblox.com/docs/ui/text-filtering)
- V12 [Experience notifications](https://create.roblox.com/docs/production/promotion/experience-notifications)
- V13 [Private servers](https://create.roblox.com/docs/en-us/production/monetization/private-servers.md)
- V14 [Badges](https://create.roblox.com/docs/production/publishing/badges.md)
- V15 [Developer products](https://create.roblox.com/docs/en-us/production/monetization/developer-products.md), [Passes](https://create.roblox.com/docs/production/monetization/passes.md)
- V16 [Invite prompts](https://create.roblox.com/docs/production/promotion/invite-prompts)
- V17 [Analytics](https://create.roblox.com/docs/production/analytics.md)
- V18 [Funnel events](https://create.roblox.com/docs/production/analytics/funnel-events)
- Names: [Toybox Aces](https://store.steampowered.com/app/3373080), [House Fighters: Total Mess](https://rawg.io/games/house-fighters-total-mess), [Tiny Planes on Roblox](https://www.destructoid.com/tiny-planes-codes/), [Airfix Dogfighter](https://wikiwand.com/en/articles/Airfix_Dogfighter), [Hornby trademarks](https://trademark.justia.com/owners/hornby-hobbies-limited-49141), [Snap Ships](https://trademark.justia.com/889/77/snap-88977963.html), [Kitchen Ace](https://trademarks.justia.com/883/48/kitchen-88348824.html)
- Aircraft: [DH.88 Comet](https://www.wikipedia.com/wiki/DH.88_Comet). The Grumman Mallard is from general knowledge; no page was opened for it **[?]**
- Dashboard places for maximum players, API services and HTTP requests are from general knowledge **[?]**: labels may have moved
