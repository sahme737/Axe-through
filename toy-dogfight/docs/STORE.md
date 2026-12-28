# Store page, setup and soft launch

Rewritten 2026-12-28 for **"Smash their base!"** (`docs/MISSIONS.md`). Rings and lighting rooms are gone.

Growth role, 2026-12-28. **[V]** = verified, with a source at the end (Roblox pages were read as copies stored between October and 27 December 2026; look at the live page before acting). **[R]** = our recommendation. **[?]** = could not be checked from here. Nothing here is published, bought or created; each step needs Syed's yes.

## 1. Know this first

- **A new public game does not reach children on day one. [V1]** It is first shown only to age-checked users of 16 and over. To reach 5-8 (Roblox Kids) and 9-15 (Select) it needs 100 unique plays from "highly engaged", age-checked users inside 60 days, a safety review and a full content rating. So our soft launch measures teenagers and adults, not our main audience.
- **The creator account needs [V1]:** age check (government ID at 18+), 2-Step Verification, good standing, and either 2 months in a row of Roblox Plus or Premium, or a one-time 1,000 Robux fee per game. The fee is refunded automatically after 90 days unless the game is taken down for breaking the rules. A 50,000 Robux fast review exists; we don't need it.
- **Chat is off by default for 5-8 and limited for 9-15. [V1]** Never make a feature depend on typing to someone.

## 2. Name (Syed decides)

"Checked" means web searches on 2026-12-28 for the exact words, which reach Steam pages, itch.io and trademark sites. Roblox's and Steam's own search could not be opened from here **[?]**. Before choosing, type the name into Roblox search, Steam, and the UK and US trademark registers. This is not legal advice.

| Idea | Clashes found | View |
|---|---|---|
| **Breakfast Squadron** | None | **Our pick.** Planes plus flying toast in two words, and it's funny. As the title: "Breakfast Squadron: Smash Their Base" |
| **Biscuit Tin Bash** | None with these words. Several small games use "Biscuit" with "Battle" or "Brawl" | The fort is a biscuit tin and you bash it. Very British; US children say "cookie" |
| **Wind-Up Wings** | No game. Results are real wind-up flying birds | Pretty and clear about toy planes, but says nothing about smashing |

Avoid:
- **Toy Dogfight** (working title): too close to *Airfix Dogfighter*, and Airfix is a live Hornby trademark. Fine for testing, not for launch. No name with "Dogfighter", no box art in the style of a real kit brand.
- **Toybox Aces**: a toy plane game with a Steam page. **House Fighters**: a released game about toy planes in a house. **Tiny Planes**: already on Roblox.
- The older ideas about lights ("Lights On Squadron") no longer fit.
- Never put another game's, toy's or cereal's name in the title, description or art.

The final name goes in **two** places: `src/shared/Config/Ui.luau` (`Title`) and `src/first/Loading.client.luau` (the two lines "TOY" and "DOGFIGHT").

## 3. Words for the page [R]

Roblox asks for a first sentence that sums up the game, and no keyword stuffing **[V2]**.

**Short (first line, ads, events):**
> Fly a toy plane, wreck the breakfast and smash the other team's silly fort!

**Long:**
> Fly a toy plane, wreck the breakfast and smash the other team's silly fort!
>
> Two teams live in one giant house. Each has a fort made from a biscuit tin and cotton reels. Smash theirs before they smash yours!
>
> ✈ SMASH EVERYTHING: cereal boxes, teapots, stacks of plates. Out fly batteries
> ✈ POWER UP: grab batteries, get fatter pop-guns and a big golden wind-up key
> ✈ POP THE TOYS: wind-up tanks and cork guns guard every fort
> ✈ DO SILLY JOBS TOGETHER: guard the toaster, steal the plan, save the pilot from the jam jar
> ✈ BUILD SIX PLANES from parts you earn, then paint them your way
> ✈ BRING FRIENDS: a squad of four always flies on the same team
>
> Matches take under five minutes. Play on phone, tablet or computer. Robots fill the empty seats.
> Every plane is earned by playing. Nothing on sale makes you stronger.

- Only promise what is live. If jobs are switched off (`JOBS` in `Config/Goals.luau`), cut the jobs line.
- Add gamepad once somebody has tested one. Until something is on sale, cut the words from "Nothing on sale".
- Say "smash", "pop" and "silly". Leave out "war", "bomb", "kill", "army" and "tank battle", also in ads and tags.
- Don't write "best", "free Robux", "limited" or codes: Roblox lists "leading with giveaways" as a reason for less exposure **[V3]**.

## 4. Icon and thumbnails

Rules **[V4]**: icon square, at least 512 x 512, and still clear at 150 x 150. Thumbnails 16:9, ideally 1920 x 1080, up to 10. They must show the real game. No firearms pointed at the viewer or another character. Two to five active thumbnails switch on personalization.

**Look:** our own models, bright, everything with eyes. The reference is `previews/toys/toys_showcase.png` in the project files: the right mood, but it is a studio render, not the game. Take thumbnails in the real kitchen and living room; a posed scene in the game is fine. **[R]**

**Icon.** At 150 px only three things survive, so use three: a face, a plane, a mess. No words.
- **A, first choice:** the red fort's tin fills the frame, its smile turned to a shocked "O", lid popping off, popcorn and cereal flying out. A blue plane banks away in front, big, with the golden wind-up key on its back.
- **B:** the toaster with its worried toast, mid-jump, a red plane swerving round it.
- **C:** the wind-up tank with its big eyes, seen from the side, looking up at a plane.
- Cork guns and tank barrels point sideways or up, never at the viewer or at a pilot.

**Thumbnails, in order**
1. **The goal:** a fort falling apart on the kitchen table, planes in both colors around it. "SMASH THEIR BASE!"
2. **The laugh:** a plane bursts through a cereal box, plates sliding off one by one, teapot staring. "WRECK THE BREAKFAST!"
3. **POWER:** the same plane plain and at POWER 5, fat pop-guns and gold key. "POWER UP!"
4. **The jobs:** the pilot waving in the jam jar while two planes race for him. "SAVE THE PILOT!"
5. **The scale:** a tiny plane between chair legs, the fort far above on the table. No words

Run 1, 2 and 4 first and compare. **Video:** 20 to 30 seconds of real play: something breaks in the first 2 seconds, a base falls in the last 5. No voice-over or music with words **[V4]**; three uploads a month. Every sound in it needs Syed's ear first.

**Things to keep clean in the art**
- The fort badges are plain faces. Keep them white on red or blue, one square, one round, never a yellow circle: the yellow smiley is a trademark used on toys **[V19]**.
- The blimp carries three red tubes under its basket that can read as dynamite. Leave them out of store art, or turn them into something silly.
- The duck, blocks, boat and train are generic. Keep letters, logos and brand colors off cereal boxes and blocks.

## 5. Genre and content rating

**Genre [V5 for the list, R for the choice]:** Action, no subgenre. The match is now won by smashing a fort, not by shooting people, and both "Deathmatch Shooter" and "Battlegrounds & Fighting" say otherwise. Second choice: Shooter, no subgenre. Not "Vehicle Sim", which people open to fly calmly.

**Questionnaire [V6 for the topics, R for the answers].** Syed answers it himself, truthfully, looking at the finished game:

| Topic | Suggested answer | Why |
|---|---|---|
| App type | Game | |
| Violence | **Yes**: fantastical, animated, unrealistic reaction, **often**, seen directly | Planes shoot pop-guns, corks, marbles and firework rockets. Things burst into parts and come back. Never answer "No" because it's cute |
| Against humans or not? | Read the live wording. Targets are planes, wind-up tanks, cork guns and a fort. But **peg people with faces** fly the planes, stand on the forts and sit in the jam jar | Nobody is shown hurt: downed planes return in 3 s. If in doubt take the stricter answer |
| Smashing household things | Not a topic of its own. Mention it under violence if a free text box asks | Plates and cereal, no weapons on people, no real damage shown |
| Real weapons, armies, war | None | Corks, a wind-up key, googly eyes. No flags, ranks or insignia of any country |
| Blood, gore, language, alcohol, gambling | None | |
| Fear | None | The blackout is gone |
| Crude humor | None | Jam, popcorn and feathers don't count. Keep burps out of the sounds or this answer changes |
| Purchases with Robux | No until a pass exists, then Yes | |
| Paid random items, paid item trading | No | The level choice is free and shows both looks |
| Social hangout, free-form creation, AI, media sharing, sensitive issue | No | |
| Chat, private servers | Yes, Roblox's own chat and invite-only servers | |

**Expected:** Minimal or **Mild** ("repeated mild violence"). Mild still allows Kids and Select; Moderate would lose ages 5-8 **[V1]**. The questionnaire decides, not us. A wrong rating can get game and account moderated, so redo it after adding passes, a weapon or a new kind of job **[V6]**.

## 6. Policy check

| Topic | Result |
|---|---|
| Paid random items | **Clean.** Every set lists its contents, no paid currency, parts cannot be bought. The two-look level choice is random but free; odds are only required when Robux are involved **[V7]** |
| Strength for sale | **Clean.** Passes give looks only, all at id 0 and hidden. POWER comes from batteries picked up in the match, is gone after it, and must never be sold, started higher or doubled for Robux |
| Ads | **None in the game; keep it so. [R]** Ads may not urge children to buy or to ask a parent, and may not use "only" or "just" about a price **[V8]**. Use those rules for our own shop words too |
| Social links | **None in the game; keep it so.** Sharing links or invite codes for other sites inside a game is not allowed. Up to three may stand on the store page, where only 16+ see them **[V9]** |
| Group, like or favorite rewards | **None; keep it so. [R]** Roblox's own post on in-game group prompts warns against large rewards for joining **[V10]**. We found no clear official line on likes **[?]**, so don't pay for them |
| Player text | **Clean.** Two boxes exist (squad code, promo code). Neither text is ever shown to anyone else. Squad codes have no vowels. Roblox wants all text we don't control filtered before showing it **[V11]**: plane names or paint text would need that |
| Notifications | Not used. Personal ones go only to 13+ who opted in, and "false time pressure" is banned **[V12]**. Later, for finished things only |
| Honesty | No countdown offers, fake discounts or "limited" looks found. One missed day never breaks a streak. Both teams see "PILLOWS UP!". **Hidden from players:** robots go easier on someone having a bad match. Fair for a children's game, but never claim every match is even |
| Armies | **Clean.** Tanks and guns are wind-up toys with eyes, teams are Red and Blue, no country, rank or insignia. Keep it so in store text, looks and codes |
| Real aircraft | **Fixed 2026-12-28: players see "Puddle"** (the id in the code stays `mallard`). "Mallard" was a twin-engine, high-wing plane with a boat nose; the Grumman Mallard is a real twin-engine, high-wing flying boat of that name. "Comet" is a racer; the de Havilland Comet was a famous racer, though ours looks different |
| Brands | The callout that sounded like a Disney film is now "HOUSE STORM". No toy or food brand found in the names. Fort faces: see section 4 |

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

**Badges, free, optional [V14]:** 512 x 512 image, cropped to a circle. Five a day are free, then 100 Robux each, so make twelve over three days. Paste each id in `src/shared/Config/Shop.luau`, `Badges`. Medals already earned are awarded on the next visit.

| Id in the code | Badge name [R] | How (must match `Config/Goals.luau`) | Picture |
|---|---|---|---|
| `firstDown` | First Pop | Shoot down 1 plane | A plane in pieces |
| `firstKo` | Fort Flattener | Your hit finishes a base | The tin with its lid flying |
| `firstJob` | Team Player | Win 1 team job | The pilot in the jam jar |
| `firstPrize` | Train Catcher | Win the train race | The train and its firework |
| `smash1000` | House Wrecker | Smash 1,000 household things | Cereal box, mouth open |
| `toy500` | Toy Popper | Pop 500 enemy toys | The wind-up tank, dizzy |
| `job50` | Always Helping | Win 50 team jobs | The toaster |
| `down100` | Sharp Shooter | Shoot down 100 planes | One golden cork |
| `down1000` | Sky Boss | Shoot down 1,000 planes | Crown of corks |
| `dodge25` | Barrel Roller | Roll away from 25 rockets | A plane upside down |
| `win25` | Winning Habit | Win 25 matches | The red and blue flags |
| `mvp10` | Star Pilot | Be MVP 10 times | Peg pilot with a star |

Make the first four on day one: a new player can earn them all in the first evening.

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

**Good:** one FLY button, no pop-ups. Launched straight at something breakable. Eight words of teaching in all: "Drag to steer", "Hold FIRE!", "Smash their base!". On a phone the plane shoots by itself while locked. ROLL waits until level 3. Robots leave a newcomer alone for 45 s. The first kit piece is affordable after match one.

**What could make people leave, biggest first [R]**

| Risk | Why | What we would do |
|---|---|---|
| **Steering on a phone** | Walls everywhere, small screen | Watch `Crashes`; steering speed, wall help |
| **Silence** | Every sound is still empty. A smash without a crash isn't funny | No public stage before Syed's sounds are in |
| **Too much at once** | Two bars, clock, marker, job line, POWER, corks, planes | Hold jobs back in the very first match, or call only one |
| **Funny once** | The fourth toaster is not a surprise | Six jobs in a shuffled bag. New reactions are cheap: add two smashables a month |
| **"My shots did nothing"** | A base has thousands of health, one hit barely moves the bar | Pieces fall at 75, 50 and 25%; show "you: 8% of it" on results |
| **The strong get stronger** | POWER 5 does 1.4 times the damage to planes, and a downed player drops batteries | Never lose a step (already so); pillows; watch `MatchEnd` gaps |
| **Playing alone wins too easily** | Among Rookies one person nearly always wins | Right for match 1 to 3; the robot mix must stiffen after that |
| **Joining late** | Under 60 s of play there is no finish or win reward | Seat a first-timer in a match with more time left |
| **Loading** | The box may stay up to 25 s | Under 8 s on a mid-range phone |

**Reasons to return:** next piece on the home screen, plane of the day, three daily goals, first win, weekly friend goal, mastery, and secrets from level 4. Enough for the first month. After that a new job or room every 3 to 4 weeks; a new job costs less and changes more.

**Share and invite**
- The clip is the fort falling: popcorn in the kitchen, feathers in the living room, with the smasher's name on screen. Keep the last hit in view.
- INVITE shows on results from the second match on, for someone with no friend here. A friend who taps it lands in the squad. Good; never make it a pop-up.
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
| Hit a plane / pressed Fly | `First`, hit | > 80% | < 65% | Touch aim help, a slower first target |
| Broke a household thing / pressed Fly | `First`, smash | > 95% | < 85% | The launch direction and FIRE hint. This is the easiest thing in the game |
| Hit the enemy base / pressed Fly | `First`, baseHit | > 75% | < 55% | The arrow, the way through the house, tutorial step 3 |
| Matches ended by a fallen base | `MatchEnd` | 40-60% | < 25% or > 75% | Base health (`Base.tune`, `Base.seat`) |
| Gap at the end over 40% | `MatchEnd` | < 10% | > 25% | Pillows, trailing-team jobs. Matches with one person distort this until gap 3 below is closed |
| Jobs that end with nobody winning | `Job` | < 25% | > 45% per job | That job's length, health or marker; drop it if it stays red |
| POWER at the end | `Power` | most at 3 to 5 | half at 1 or 2 | Batteries per wreck (`wreck`), hint |
| Finished a match / pressed Fly | funnel | > 60% | < 45% | Wall crashes first, then being downed too often |
| Wall crashes, first match, phone | `Crashes` | < 8 | > 15 | Steering speed, wall help, camera. Flying through a smashable is not a crash |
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

### The first week, day by day

| Day | Look at | Decide |
|---|---|---|
| 1 | Errors, lost saves, frame rate on phones, left in the first 60 s | Stay open or go back to private |
| 2 | `First`: smash and baseHit; `Crashes` on phones | One change to steering or the first launch, not both |
| 3 | Finished a match, second match, FLY AGAIN | Results screen, match length |
| 4 | `MatchEnd`: fallen bases, length, gap | Base health |
| 5 | `Job` by kind: how often nobody wins | Fix or rest the weakest job |
| 6 | Watch five strangers play without helping. Ask: "What were you trying to do?" and "What was funny?" | Whether the goal is clear and the joke lands. No number shows this |
| 7 | Next day return, matches in the first session, comments | Go on, or another week |

Change one thing at a time and leave it for two days.

### Is the analytics good enough?

**Yes for stages 1 and 2.** The funnel now holds only steps nobody can skip, first times are their own event, and wall crashes, match ends, jobs and POWER are counted, inside Roblox's limits. Three gaps, one small change each, wanted before stage 2:
1. **`First` does not say how fast.** Its value is the number of matches finished before. The design tunes "time to first smash" and "base hit in minute one" first, so send seconds since FLY as well. `src/server/Services/Analytics.luau`, `Analytics.step`.
2. **`Job` does not say whether the owner won.** It sends only "Team" or "Nobody", so an unfair bomber or toaster looks fine. Send owner, other team or nobody. `Analytics.job`, called from `Jobs.luau`.
3. **`MatchEnd` does not say how many people played.** One person among Rookies gives lopsided results by design, and we can't filter those out. Add the number of people as its third field. `Analytics.matchEnd`.

`MatchEnd` and `Job` are sent once per server in one player's name: count them, never split them by device or age. Nice to have: tutorial skipped, seconds left when a first-timer joined, INVITE pressed.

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
- V19 [Smiley Company trademarks](https://trademark.justia.com/owners/the-smiley-company-sprl-2579936) (search listing, page not opened)
- Names: [Toybox Aces](https://store.steampowered.com/app/3373080), [House Fighters: Total Mess](https://rawg.io/games/house-fighters-total-mess), [Tiny Planes on Roblox](https://www.destructoid.com/tiny-planes-codes/), [Airfix Dogfighter](https://wikiwand.com/en/articles/Airfix_Dogfighter), [Hornby trademarks](https://trademark.justia.com/owners/hornby-hobbies-limited-49141), biscuit-named games such as [Biscuit Battle](https://manpreetdev.itch.io/biscuit-battle)
- Aircraft: [DH.88 Comet](https://www.wikipedia.com/wiki/DH.88_Comet). The Grumman Mallard is from general knowledge; no page was opened for it **[?]**
- Dashboard places for maximum players, API services and HTTP requests are from general knowledge **[?]**: labels may have moved
