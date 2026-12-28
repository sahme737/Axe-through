# Fight better (from the second game review)
Syed, after playing: "should be easier to defeat targets ... since we respawn in 3 secs anyway. should also be skillful to get away and target planes". Young players, mostly phones, tuned for an average or clumsy player.
Targets against robots: 2 to 3 takedowns a minute without LOCK, first one inside 25 s, never 45 s without one; a life lasts 60 s or more. Every attack has a warning, an answer, and a reward for the answer.

## Numbers (Config)
- pellet damage 7 -> 10. Power.plane = {1, 1.05, 1.1, 1.15, 1.2}. damageToPlayers rookie 0.28, regular 0.5, sharp 0.65.
- rocket damage 70, homing 120, radius 5. unchanged speed.
- LockOn.keepTime stays 1.5 for range and angle; new LockOn.wallTime = 0.7 when only a wall is in the way.
- Lock.blind = 0.4: seconds without sight after which a flying missile loses its target for good.
- Roll = { shake = 60 studs }: a roll that STARTS while the missile is inside this shakes it. An earlier roll does nothing lasting.
- AirBrake = { time = 1.2, cooldown = 3, overshoot = 2.5 }. Flight brakeSpeed 0.3, brakeTurn 1.6 (keep speed never under minSpeed).
- Threat = { range = 110, cone = 20, time = 0.5, quiet = 3, closeRange = 35, wideAngle = 60 }.
- HitFeedback.lowHealth 0.5.
- Two team jobs a match, at 80 and 170 s. Remove band, marble and tack pickups from the map (keep the code); rocket and glue stay.
- Corks (fort guns and guard toys) do not shoot at a plane that dealt or took plane damage in the last 4 s.
- Robots under a match with only new pilots (below level 3) never roll or air-brake. ROLL button is offered after the first finished match, not at level 3.

## Client module `src/client/Controllers/Threat.luau` (owner: client flying). Others only read it.
Threat.behind: number?      slot of an enemy that has sat inside range/cone for `time`
Threat.missile: number?     studs to the nearest enemy missile homing on you, else nil
Threat.rollNow: boolean     that missile is inside Roll.shake
Threat.fighting: boolean    locked, locked on to, or hit/hitting within `quiet` seconds
Threat.losing: number       0 to 1, how close the enemy LOCK on you is to letting go (0 when unknown)
Threat.slowDown: boolean    your own locked target is nearer than closeRange and ahead of you, or past wideAngle: "SLOW DOWN!"
Threat.on(kind, fn): kind = "overshot" | "lost": fired once. "slipped" comes from the server as today.
Air brake is `Input.airBrake()` / Input state `brake`; TouchControls: flick DOWN on the right side; keyboard: double-tap S; gamepad: B if free.
Rewards: overshot, slipped -> boost tank full.

## Who owns which files
- server: Config/Combat, Missions, Match, Flight (brake numbers), server services, Robots.
- client flying: Threat, Lock, Input, TouchControls, Pilot, Flight.luau, Config/Ui rollLevel.
- UI: Hud, Feed, Goals, Tutorial, Config/Ui (rest), Settings, Things' name tags.
- VFX: Effects, RemotePlanes, CameraRig, Shots, Audio cues, Haptics.
