# Duck Duck Goal: video breakdown

Source: `duck duck goal.mp4` (43 s, 1080p30, with audio), copied from Syed's PC to `/mnt/project-files/DuckDuckGoal/`. Frames and 1-per-second contact sheets are in `reference/`.

## What the game is
A team ball sport played by rubber ducks in a swimming pool arena, in the spirit of car-soccer games but with water physics. Two teams (BLUE vs RED) knock a giant beach ball into the other team's goal. Scoring is called a **DUNK**.

## Timeline of the ad
| Time | What happens |
|---|---|
| 0–12 s | Player duck (yellow, pink mohawk, goggles) swims, boosts, dives under water, pops out; ball is pushed around the pool. Clock 2:46 → 2:35. |
| 12–21 s | Close-ups of the ball near the red goal funnel; duck boosts up a curved ramp, launches into the air and headers the ball. Shot feed shows "SHOT 62 km/h [predicted] +10". |
| 21–23 s | Ball drops into the funnel: big "DUNCK!" text, "BLUE SCORES" pill, score 1–0. |
| 23–35 s | Goal replay with cinematic cameras ("Skip replay" button); red duck flying across the stadium. |
| 35–37 s | Slow-motion splash shot, ducks and ball. |
| 37–43 s | Logo with ducks + ball, "Wishlist on STEAM", gameofducks.com. |

## Mechanics seen
- **Swimming**: ducks float on the water surface, leaving foam wakes and splashes.
- **Boost**: meter 0–100 (round dial bottom-right, orange ring). Drains while boosting (100 → 0 in a few seconds), refills over time and/or on pickups (jumps from 0 to 32/44 after the goal).
- **Diving**: duck goes fully underwater (blue-tinted underwater camera, caustics, bubbles), then surfaces at speed.
- **Jumping / flight**: ducks launch out of the water, boost up the curved wall ramps and fly through the air, hitting the ball mid-air.
- **Ball**: oversized beach ball (about 4–5× a duck), floats and bounces, gets a speed trail when hit hard. Colours change per ball (red/white/blue, yellow/white).
- **Indicators**: glowing ring on the water under each duck (team colour), dashed white circle showing where the ball will land, floating name tags over every duck (team-coloured dot).
- **Goals**: big tilted orange-red funnels ("hoops") mounted on the arena wall at each end, glowing inside with particle swirl. Red team defends the red funnel, blue team the blue one (seen at 23 s).
- **Scoring feed**: bottom-left feed lists shots with speed and points (+10). Points system per player (shots, goals).
- **Match**: 3-minute clock, BLUE vs RED score pill top-centre, "LOCAL MATCH" label. At least 4 ducks seen (Quackles Darwin, butabl on Blue; Mallardonna, Duck Duck Goose on Red), so likely 3v3 or 2v2 with bots.
- **After a goal**: replay from several cameras, skippable, then presumably kickoff.

## Arena and art style
- Round stadium pool, turquoise water with stylized foam, sandy concrete deck, curved quarter-pipe walls.
- Glass cage / dome overhead: thin white-blue glowing ribs and a cable net.
- Stands packed with tiny duck spectators (yellow, red, blue), chevron banner strips in red/yellow/blue around the rim.
- Outside: desert mesas and mountains, blue sky with clouds, floodlight towers, scoreboard screen, chevron light panels.
- Look: bright, saturated, soft PBR (not low-poly), glossy rubber ducks, lots of water VFX (splash sheets, spray, wakes, droplets).
- Ducks: classic rubber-duck shape in different colours (yellow-green, red, pink/purple, orange) with cosmetics: mohawks, goggles, pirate hat.

## UI
- Logo top-left (in-game watermark for the ad).
- Score pill: blue box score, "BLUE", clock, "RED", red box score; "LOCAL MATCH" tag below.
- Boost dial bottom-right with number and "BOOST".
- Shot / event feed bottom-left, "VIEW Scoreboard" button (gamepad prompts, so it is console/PC-first).
- Big 3D-style "DUNCK!" banner + "BLUE SCORES" pill on goals.

## Audio
Music and SFX are present in the video (I can't listen to them, so Syed should describe or pick sounds himself).

## Monetization
None shown: this is a Steam wishlist ad. Cosmetics on ducks (hats, hair, goggles, colours) are the natural Roblox monetization fit.

## Roblox translation notes
- Rocket-League-style physics is the hardest part. Plan: server-owned ball with client-predicted duck movement, network ownership tuned carefully, custom buoyancy rather than Roblox Terrain water.
- Water: a flat animated mesh/plane with custom surface shader-like textures, plus particle splashes; underwater via a camera-height check with ColorCorrection + fog.
- Models to build: rubber duck (+ cosmetics), beach ball, goal funnel, stadium bowl, ramps, glass dome ribs, duck crowd (instanced/billboard), scenery.
