# Zombie Ops - Control Console Features List

This document lists all features and settings of the two Zombie Ops scripts:

* `ZombieOps.lua`: for missions (combat). ESP, aimbot, auto fire, weapon mods, survival assists and automation.
* `ZombieOpsLobby.lua`: for the lobby. Auto training, auto rebirth, auto reward claiming, auto crate opening and Gauntlet auto start.

> [!NOTE]
> * Gauntlet and other missions now start inside the same lobby server, and ending or leaving switches back to the lobby in place, with no teleport.
> * Running the mission script in the lobby also loads the lobby script; in the lobby the mission script only waits in the background, with no UI, ESP or leaderboard. When a Gauntlet run starts it shows its UI and takes over ESP, aimbot, farming and the rest, and it hides the UI again back in the lobby.
> * The scene is detected from its contents (`ZY_Mission` / `ZY_Phase` / shop counter), not only the PlaceId.
> * When a teleport does happen (for example into another mission place), the next load is queued automatically.
> * The UI toggle key is **Right Shift**.

---

# Part 1: Mission Script (ZombieOps.lua)

The UI uses Senko UI with 6 tabs plus the theme tab, ordered as "see → aim → shoot → survive → farm → settings":

| # | Tab | Contents |
|---|---|---|
| ① | Visuals | Zombie & player ESP, render engine & style, virtual crosshair, leaderboard |
| ② | Aim | Camera aimbot, silent aim (each with its own range & rules) |
| ③ | Weapon | Auto fire, auto melee, weapon mods, bullet mods |
| ④ | Survival | Auto skill, auto dodge, auto pickup, rescue |
| ⑤ | Automation | Auto upgrade pick, auto replay, Gauntlet farm |
| ⑥ | Settings | Config, focus guard, language, debug |

---

## ① Visuals
Zombies are rendered on the client from server snapshots. The ESP reads the game's own zombie render records (ZombieRenderer) instead of the display-only models in Workspace, so positions and health match exactly what the game shows. Other players are read from their characters and player attributes.

### ESP
* **Enable ESP Master**: toggles all ESP drawings.
* **Draw** (multi-select chips):
  * **Box**: 2D bounding box.
  * **Tracer**: line from the chosen origin to the target's feet.
  * **Skeleton**: head, torso and limb bones (14 R15 bones for players).
  * **Name**: level and name in the label.
  * **Distance**: distance to the target (meters) in the label.
  * **Health**: health bar left of the box (green to red by remaining health), plus health in the label.
* **Label format**: one line above the box, `Level | Name | Distance [HP]`, built from the Name / Distance / Health switches above:
  * Zombies: `Lv.5 | Runner | 23m [80%]` (the game only exposes a health ratio, so it shows a percentage).
  * Players: `Lv.39 | Player name | 23m [118]` (level from the player's Level attribute, HP is the character's current health).
* **Show zombies**: on by default. Turn it off to draw players only; the ESP master switch still controls both.
* **Show other players**: on by default. Draws other players in the player color (blue by default); you and dead players are not drawn, and players don't use VisCheck recoloring.
* **Recolor when shootable (VisCheck)**: raycasts with the same collision group as the game's bullets and switches to the visible color when the target can be hit. Objects bullets pass through (such as glass) don't count as cover.
* **Zombies in play**: shows the current zombie count; allied zombies (Thralls) are excluded from both drawing and the count.

### Style & colors
* **Render engine**:
  * `Drawing API` (default): the executor's Drawing library, faster.
  * `ScreenGui`: draws with UI elements (Frame / UIStroke / TextLabel), for executors without Drawing. It draws in a separate connection that never calls game functions, so the UI permission is not downgraded; projection is done at draw time, so there is no frame of lag.
  * Switching clears the old engine's objects; if the executor has no Drawing, ScreenGui is used automatically.
* **Max Render Distance**: 100 - 2000 m.
* **Line Thickness**: 1 - 5 px.
* **Opacity**: 0.1 - 1.
* **Tracer Origin**: top center, screen center, bottom center.
* **Zombie Color / Visible (shootable) Color / Player Color** (players are blue by default).

### Virtual Crosshair
* Draws a dot at the real crosshair position (the projection of the game's aim ray), with adjustable size (2 - 20 px) and color.

### Leaderboard
A custom leaderboard on the right side of the screen, read live from each player's server-replicated attributes. Display only, no packets sent.
* **Show leaderboard**: shown at the middle right of the screen.
* **Columns**: rank, player name, damage (abbreviated, e.g. 294.2K / 1.2M), kills. Your own row is highlighted in amber.
* **Sort by**: damage or kills.
* **Rows shown**: 1 - 12.

---

## ② Aim

### Camera Aimbot
Turns the camera with simulated mouse movement, so the firing direction matches where you actually aim.
* **Enable Camera Aimbot**.
* **Always On**: skips the hotkey and keeps locking the nearest target in range.
* **Aimbot Hotkey**: when Always On is off, locks only while this key is held (default: right mouse button).
* **Aim Target Part**:
  * `Auto` (whatever is exposed): tries head → torso → limbs and picks the first reachable part.
  * `Head` / `Torso`.
* **Smoothing**: 1 - 20; 1 locks instantly, higher is slower and more natural.
* **Lead prediction**: measures the on-screen zombie velocity and solves the intercept point from the bullet speed; the game hits the interpolated on-screen position.
* **Include acceleration**: adds acceleration to the lead, for targets that are turning or changing speed.

### Aimbot range
* **Show Aimbot FOV Circle**: centered on the real crosshair position.
* **Aimbot FOV Radius**: 30 - 600 px.
* **Aimbot Max Distance**: 30 - 600 m.
* **Wall check**: on by default, skips targets behind cover. Auto Fire's Auto aim and Crosshair modes also use this setting.

### Silent Aim
Redirects the bullet (with lead) as it is fired while the camera stays still, and rewrites the direction in the fire packet before it is sent so the packet matches the actual bullet.
* **Enable Silent Aim**.
* **Target Part**: `Auto`, `Head`, `Torso`.
* **Hit Chance**: 0 - 100%, rolled per shot to decide whether to redirect.
* **Headshot Chance**: 0 - 100%, decides head or torso first.
* **Shotgun support**: pellets keep their original spread pattern and the whole pattern turns toward the target (with Shotgun pellet focus, every pellet goes straight to the target).

### Silent Aim range
* **Show Silent Aim FOV**.
* **Silent Aim FOV Radius**: 30 - 600 px.
* **Silent Aim Max Distance**: 30 - 800 m (also limited by weapon range).
* **Wall check**: on by default, skips targets behind cover and only steers bullets to exposed parts. Auto Fire's Silent aim mode also uses this setting.

> [!WARNING]
> Whether the server compares the fire packet against bullet hit positions has not been fully tested. This is a medium-high risk feature; use at your own discretion.

---

## ③ Weapon

### Auto Fire
Fires by driving the game's own autoFire flag; fire rate and ammo are handled by the game.
* **Enable Auto Fire**: master switch.
* **Fire mode**:
  * `Auto aim` (default): turns the camera to the target and fires once aligned; uses Camera Aimbot on the Aim tab (part, smoothing, lead).
  * `Silent aim`: camera stays still, silent aim redirects the bullets; uses Silent Aim on the Aim tab (part, hit chance, headshot chance).
  * `Crosshair`: no aiming, fires only when the crosshair ray touches a zombie.

### Targeting & Range
* **Target selection**:
  * `Auto`: near > near & high HP > high HP (distance compared in 10-stud bands; higher HP wins within a band).
  * `High HP first` / `Nearest first`.
* **Show FOV**: draws the auto fire range circle centered on the real crosshair.
* **FOV radius**: 30 - 600 px.
* **360° all around**: disables the FOV, so targets behind you and off screen can be picked.
* **Human-like turning**: off by default, **only active when Fire mode is Silent aim**. Purely cosmetic, so you look like a real player turning around:
  * The camera turns toward the current target at a human pace: a reaction delay of about 0.08 - 0.18 s on a new target, gradual acceleration (top speed in about 0.2 s), slowing down near the target, and a slightly curved path on long turns.
  * It only turns toward the rough middle of the target's body and stops within 4°, without aiming precisely.
  * **Asynchronous**: firing never waits for the turn; silent aim still steers the bullets.
  * It does not turn while the camera aimbot is active (the aimbot takes priority).
* **Max turn speed**: 60 - 720 deg/s (default 240).
* **Target distance**: 30 - 600 m.

### Timing
* **Fire delay**: 0 - 300 ms after a target is seen.
* **Spawn guard**: 0 - 3 s (default 0.2 s); freshly spawned zombies are ignored for this long, and zombies still rising out of the ground are always excluded.
* **Built-in safety checks**:
  * Wall check uses the matching setting on the Aim tab for the fire mode. With Peek Shot on, a target also passes if a valid origin is found within the offset cap; otherwise it counts as unhittable and is skipped.
  * A target must stay locked for a short moment, so nothing is fired at in the very frame it spawns.
  * No firing while reloading or with an empty magazine.
* **Built-in auto reload**: when the magazine hits 0 and reserve ammo remains, reloads through the game's own input flow (same as pressing R).

### Auto Melee
* **Enable Auto Melee**: when a zombie is in range, briefly points the crosshair at the nearest one and presses the melee key (V / ButtonR3) through the game's VirtualInput. The game itself sends the melee remote and controls cooldown and swing time.
* **Melee trigger distance**: 2 - 7 m (default 6 m).
* **Only when the magazine is empty**.

> [!NOTE]
> A melee swing interrupts held gunfire for about 0.4 s.

### Weapon Mods
* **No Recoil (camera)**: replaces the camera controller's recoil and shake functions so the view no longer climbs or shakes; bullet spread is unchanged.
* **No Spread**: zeroes the current weapon's spread values (local only), restored automatically on weapon switch.
* **Shotgun pellet focus**: zeroes the shotgun pellet spread and random center offset so every pellet hits the same point at the crosshair; with silent aim every pellet goes straight to the target (local only, restored on weapon switch). Whether the server checks the spread pattern is untested.
* **Fire while sprinting**: on by default. The game normally blocks firing while sprinting; this resets the sprint blend to 0 every frame so you can fire at full sprint speed (manual and auto fire). Whether the server checks this is untested.
* **⚠ [EXPERIMENTAL] Peek Shot**: off by default; bullets never pass through walls. When a target is behind cover, the fire origin moves to a nearby point that can see the target and has no obstacle between it and your position, and the bullet is fired from there.
  * **Origin search**: 26 sphere directions × 40% / 70% / 100% of the offset cap, sides and top of the obstacle first, smallest offset first.
  * **Peek origin offset cap**: 1 - 10 studs (default 4).
  * **The script decides whether to fire**: a target with no valid origin always counts as unhittable — auto fire skips it, and manual fire keeps the original shot (a normal packet that hits the wall). A through-wall hit is never sent.
  * **Tested**: bullets simply passing through the map are rejected by the server (about 7% accepted); hits from a 4-stud origin offset were 100% accepted. A larger cap is more likely to be flagged; keep it within the tested range.

### Bullet Mods

> [!WARNING]
> Both options below are high risk; whether the server checks them is untested.

* **Hitscan**: raises your own bullets' speed to 100k so they cover the whole range in one frame (instant hit); lead prediction becomes irrelevant.
* **Homing bullets**: on fire, picks a zombie inside a cone ahead of the shot and uses the game bullet system's built-in target field so the bullet curves toward it (follows movement, released after a hit).
  * **Homing part**: `Auto`, `Head`, `Torso`.
  * **Homing cone**: 3 - 60 degrees (default 20).
  * **Homing max distance**: 30 - 600 m.
  * **Require clear line before homing**: on by default.

---

## ④ Survival

### Auto Skill
When the cooldown or charge is ready and enough zombies are in range, presses the skill key through the game's own VirtualInput (same path as the mobile buttons). The remotes are sent by the game itself.
* **Enable Auto Skill**.
* **Auto Q skill** (cooldown) / **Auto E ultimate** (charge) / **Auto G gadget** (place / throw): toggled individually.

**Trigger rules**
* **Q / E / G min zombies**: Q 0 - 15 (default 1), E 0 - 20 (default 4), G 0 - 15 (default 1); 0 means use as soon as ready.
* **Zombie detect radius**: 20 - 300 m (default 80 m).
* **Aim skills at zombie groups**: skills that need aiming (airstrike, decoy, grenades, sentry, ...) briefly point the crosshair at the densest zombie group for that press and then restore it; the camera never turns. The aim point needs a clear line, so groups behind walls are ignored.
* **Max throw distance**: 10 - 80 m (default 40 m). Grenades follow the game's arc with no ballistic correction, so only groups within this distance are thrown at.

### Auto Dodge
Takes over movement while in danger and walks to the nearest safe spot using `Humanoid:Move` (same as pressing movement keys): no teleport, no speed change. Control is handed back as soon as you are safe.
* **Enable Auto Dodge**.
* **Dodge telegraphed attacks**: reads the game's own danger list (the source of the on-screen "!" warnings): blast rings, acid, storms, pounce landings, boss beams / quakes / stomps, frost breath. Steps into green SAFE circles when they exist.
  * **Straight-line strikes / charges** (Goliath's rake of line strikes, Progenitor's charge): the game registers these line telegraphs as a big circle with a radius of half the line length; the script reads the telegraph lane on the ground instead and uses its real width, so it only dodges when you stand in the lane and simply steps sideways out of it.
  * **Laser-sight shots** (Lancer, Spiker; a red laser and a beep warn you when targeted): the game registers them as a circle centered on the gun tip with a radius of your distance + 6, which used to be skipped. The script now reads the aiming laser as a line. The laser follows you until it locks (0.35 s before a Lancer shot), so the script starts strafing 0.9 s before the shot; you are already moving when it locks and the round hits where you were. Spiker quills fly slowly (85 studs/s), so incoming ones in flight are side-stepped too.
* **Melee dodge**:
  * `Keep distance` (default): backs off when in attack range.
  * `Only when attacking`: dodges the swing.
  * `Off`: telegraphs only.
  * Attack range = zombie attack reach + body size + extra melee gap. On-screen zombies lag about 0.16 s, so "only when attacking" is often too late for fast zombies; "keep distance" leaves Auto Melee few chances to swing.

**Dodge rules**
* **Extra margin around telegraphs**: 0 - 8 m (default 2 m).
* **Extra melee gap**: 0 - 10 m (default 2 m).
* **Override your WASD while dodging**: on by default; when off, no dodging while you hold movement keys.
* **Show dodge destination**: the blue circle on screen is the current destination.

### Auto Pickup
* **Enable Auto Pickup**:
  * Supply / ammo drops: walks into prompt range, then holds the prompt for its full time (same flow as Auto Revive).
  * Loot crates / salvage boxes: the server detects proximity, so it walks over (the game's pathfinding module with jumps beyond 5 m, straight walk within 5 m; no teleport).
  * Pauses while you press WASD.
* **Pickup items**: supply / ammo drops, upgrade caches (opening pops a card pick; off by default), loot crates (boss drops), salvage boxes (mag + health).

**Pickup rules**
* **Walk to items**: on by default.
* **Search radius**: 10 - 300 m (default 80 m).
* **Don't walk with zombies within**: 0 - 60 m (default 15 m); 0 = ignore.

### Rescue
* **Auto revive teammates**: when a downed teammate's revive prompt is in range, holds it for the full revive time (never instant). Releases when the teammate leaves range, you go down, or the revive finishes. Does not move your character, so walk to the teammate yourself; never uses the paid self-revive.

---

## ⑤ Automation

### Auto Upgrade Pick
When an upgrade cache / element crate pops the card pick, waits the game's 0.9 s guard plus the pick delay, then calls the game's own choose function (same as pressing 1 / 2 / 3).
* **Enable Auto Upgrade**.
* **Pick rule**:
  * `Rarity first` (default): rarity first, then preference within the same rarity.
  * `Preference first`: the preference list outranks rarity.
* **Pick delay**: 0 - 5 s (default 1 s).
* **Preferred cards**: multi-select chips; earlier clicks have higher priority.
* **Avoid cards**: multi-select chips.
* A locked legendary is always taken; if every card is on the avoid list, the highest score is still picked.

### Auto Replay
When a mission / raid / gauntlet ends and the results screen shows the REPLAY button, waits the delay and sends the same Replay packet as the button, starting another run of the same mission and difficulty without returning to HQ.
* **Enable Auto Replay**.
* **Replay delay**: 0 - 20 s (default 3 s).
* **Only replay after a successful extraction**.
* With a party it leaves once everyone pressed or after 12 s; on failure it retries every 4 s, up to 3 times.

### Gauntlet Farm (THE GAUNTLET)
Once the target wave is held, sends LEAVE during the break between waves (credits are paid per held wave and kept when leaving early). Back in the lobby the lobby script shows a confirm window and the next run starts when the countdown ends (every time you return to the lobby, not only the first).
* **Enable Gauntlet farm**.
* **Restart via**: Solo (PLAY SOLO) or Matchmaking (JOIN QUEUE).
* **Target wave**: 5 - 150 in steps of 5 (default 30); leave and restart once held.
  * Only waves 5, 10, 20, 30, 40… drop rewards; non-reward waves such as 15 and 25 leave right after the target is held, without waiting for crates.
  * Reference (game config): vault crate chance 7% at wave 20, 15% at 30, 20% at 40, 26% at 50; holding wave 30 gives a daily 15% chance of a Mythic crate.
* **Collect dropped crates before leaving**: on by default. Boss crates (one per operator) and special zombie drops only count once you walk over them.
  * Heads for a crate's landing spot as soon as it appears, without waiting for it to land or for a break (collects in any phase).
  * Walks straight within 14 m and only uses the pathfinding module beyond that.
  * On a reward target wave it waits 4 s for crates to spawn and only leaves once all are taken; crates that go straight to your inventory need no pickup.
* **Max crate wait**: 15 - 180 s (default 60 s); leaves anyway after that.
* **Auto CONTINUE at rest stops**: on by default. Every 10 waves TAKE A BREATHER waits until someone presses CONTINUE; an AFK run would stall there.
* **CONTINUE delay**: 2 - 15 s (default 3 s).
* **Lobby confirm countdown**: 3 - 60 s (default 10 s); the run starts automatically when it ends.
* **Flow details**:
  * Pressing Cancel in the confirm window turns the farm off, so it no longer auto starts in the lobby.
  * If you die, the results screen REPLAY restarts directly (no HQ trip).
  * REPLAY is not available mid-run, so restarting early always goes through HQ.
  * Farm settings are stored separately in `Tsetingnil_script/ZombieOps/gauntlet.json` (per player UserId) and shared with the lobby script.

### Reconnect

* **Auto reconnect to lobby on disconnect**: on by default. Based on the GTD anti-disconnect logic, it watches Roblox's disconnect ErrorPrompt.
  * When the prompt appears, it waits for the internet to come back (checks every 5 s, up to 1 minute), re-arms the auto-continue queue and teleports back to the lobby.
  * After each teleport it checks whether the prompt is gone after 10, 20, 35, 55, 75, 90, 120 and 150 s, retrying up to 8 times.
  * Mission servers are reserved servers and can't be rejoined in place, so it always returns to the lobby; if the Gauntlet farm is on, the lobby confirm dialog and auto start run as usual.
  * Works in the lobby and in missions (the script stays resident in the lobby). Kicks (e.g. by anti-cheat) also show the prompt and trigger a reconnect.

---

## ⑥ Settings
* **Configuration**:
  * **Auto Load Config**: applies the saved config on startup.
  * **Save Config / Load Config**: writes or reads `Tsetingnil_script/ZombieOps/config.json`.
  * **Unload Script**: restores all hooks and weapon mods and destroys all drawings and the UI.
* **Focus guard**: on by default. Pauses the aimbot features when the ESC menu or chat is open, the game frees the mouse, or the window loses focus.
* **Language**: one-click switch between English and Traditional Chinese; the UI rebuilds immediately. On startup the language is picked from `Tsetingnil_script/keysystem.json`.
* **Debug output**:
  * **Debug log**: shown only in the in-UI Debug Console, never in the game console.
  * **Debug Console**: keeps up to 300 lines.
* **Theme tab**: Senko UI's built-in theme library, wallpapers and appearance settings.

---

# Part 2: Lobby Script (ZombieOpsLobby.lua)

The UI uses Dear-ReGui with 3 tabs: Main, Box, Set.

## Main

### Auto Training
* **Enable auto-click training**: speeds up training with auto clicks once you start training on a dumbbell pad.
  * Calls the gym's own click handler directly, so packets, rate limits and progress bar effects are all handled by the game, and no other input such as weapons or skills is triggered.
  * If you own the "Auto Clicker" pass the game already clicks at full speed, so this feature skips itself.
* **Clicks per second**: 1 - 6 (the game caps it at 6 per second).
* **Usage**: step on a dumbbell pad to start training, then turn the switch on. Moving or jumping ends training.

> [!TIP]
> The game has its own AFK reconnect (after about 18 minutes without real input it reconnects you and puts you back on the dumbbell to keep training). This is a built-in game feature and the script does not interfere with it.

### Auto Rebirth
* **Enable auto rebirth**: uses the same conditions as the game's REBIRTH! button:
  * Strength level has reached the rebirth threshold (level 10 the first time).
  * The rebirth cap (120) has not been reached.
* Rebirths automatically when the conditions are met, and waits until the rebirth count actually increases before checking again, so it is never sent twice.
* Does not require standing on a dumbbell pad and can be toggled separately from auto training.

> [!WARNING]
> Rebirthing resets your strength level to 0 in exchange for skill points. If you are already past the threshold when you turn it on, it rebirths immediately.

### Daily Login Reward
* **Auto-claim daily login reward**: claims the daily reward when it is ready (same as pressing CLAIM); up to 3 tries per reward, 8 s apart.
* **Auto-claim completed challenge rewards**: claims completed but unclaimed daily / weekly / vault challenges one at a time (same as pressing CLAIM); up to 3 tries each, 6 s apart.

### Gauntlet Farm (THE GAUNTLET)
Shares the same `gauntlet.json` settings with the mission script.
* **Start the next run when back in the lobby**: every time you return to the lobby (`ZY_Phase` back to Lobby) it re-reads the farm settings and shows a confirm window, and the run starts when the countdown ends; if nothing happens it resends every 25 s, up to 5 times. Nothing is sent while a run is in progress.
* **Start via**: Solo (PLAY SOLO) or Matchmaking (JOIN QUEUE).
* **Target wave**: 5 - 150 in steps of 5 (default 30); the mission side leaves once it is held.
* **Confirm countdown**: 3 - 60 s (default 10 s).
* Pressing Cancel in the confirm window turns the farm off, so it no longer auto starts in the lobby.

## Box

### Auto Open Crates
* **Auto-open crates you hold**: only opens crates you already own and never buys any. Only works at HQ (where the shop counter is).
  * After each open it waits for that crate's count to drop (or a 6 s timeout) before opening the next; after 3 timeouts in a row on one type, it stops opening that type.
  * The items you get are recorded in the debug log.
* **Delay between crates**: 1 - 10 s (default 2 s).
* **Crate types to open**: a table showing the held count and a switch for each crate type, with live counts and the total held below:
  * Standard, Military, Prototype, Mutagen, Mythic (all on by default).

## Set
* **Language**: one-click switch between English and Traditional Chinese.
* **Theme**: switches the Dear-ReGui theme.
* **Configuration**: saved to `Tsetingnil_script/ZombieOps/lobby.json`, with manual load and auto load.
* **Debug log**: shows training state, click counts, rebirths, reward claims and crate openings.
* **Save Config / Load Config / Unload Script**.
