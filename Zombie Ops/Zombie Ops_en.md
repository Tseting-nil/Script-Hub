# Zombie Ops - ESP & Aimbot Console Features List

This document lists all features and configuration settings of the two Zombie Ops scripts:

* `ZombieOps.lua`: for missions (combat). ESP, aimbot, silent aim, auto fire and weapon modifications.
* `ZombieOpsLobby.lua`: for the lobby. Auto training and auto rebirth.

> [!NOTE]
> Each script detects where it is running: the mission script does not load without the zombie renderer module, and the lobby script does not load without the Gym module.
> The UI toggle key is **Right Shift**.

---

# Part 1: Mission Script (ZombieOps.lua)

## 1. Visuals (ESP)
Zombies are rendered on the client from server snapshots. The ESP reads the game's own zombie render records (ZombieRenderer) instead of the display-only models in Workspace, so positions and health match exactly what the game shows.

* **Enable ESP Master**: Toggle all ESP drawings on or off.
* **Draw**: Multi-select chips for:
  * **Box**: 2D bounding box around zombies.
  * **Tracer**: Line from the selected origin to the zombie's feet.
  * **Skeleton**: Head, torso and limb lines.
  * **Name**: Zombie type and level (e.g. `Runner Lv.5`).
  * **Distance**: Distance to the target in meters.
  * **Health**: Health bar beside the box, shifting from green to red.
* **Recolor When Shootable (VisCheck)**:
  * Raycasts with the same collision group as the game's bullets; shootable targets switch to the visible color (default: green).
  * Glass and other objects bullets pass through are not treated as cover.
* **Ally Filter**: Your own allied zombies (Thralls) are excluded automatically.

### Leaderboard
A custom leaderboard on the right side of the screen, reading each player's server-synced attributes live. Display only, sends no packets.
* **Show leaderboard**: On by default; shown centered on the right edge.
* **Columns**: rank, player name, damage (abbreviated, e.g. 294.2K / 1.2M), kills. Your own row is highlighted amber.
* **Sort by**: Damage (default) or Kills.
* **Rows shown**: 1–12.

---

## 2. Aimbot (Camera Aimbot)
Turns the camera with simulated mouse movement, so the fire direction always matches where you are actually aiming.

* **Enable Camera Aimbot**: Toggle the aimbot.
* **Always On**: Skip the hotkey and keep locking onto the nearest target in range.
* **Aimbot Hotkey**: Aim only while holding this key when Always On is off (default: right mouse button).
* **Aim Target Part**:
  * `Auto` (whatever is exposed): Tries Head → Torso → limbs and picks the first part that can be hit.
  * `Head`.
  * `Torso`.
* **Lead Prediction**: Measures the on-screen movement speed of the zombie and solves the intercept point from bullet speed; the game registers hits against the interpolated on-screen position.
* **Include Acceleration**: Adds acceleration to the lead, for turning or speeding-up targets.
* **Smoothing**: 1 to 20. 1 locks instantly; higher values move slower and more naturally.
* **Show Aimbot FOV Circle**: Circle centered on the **real crosshair position**.
* **Aimbot FOV Radius**: 30 - 600 px.
* **Aimbot Max Distance**: 30 - 600 m.
* **Wall Check**: On by default; skips targets behind cover. Auto Fire in *Auto aim* and *Crosshair* mode also follows this setting.

---

## 3. Silent Aim
Redirects bullets as they are fired without moving the camera, and rewrites the direction in the fire packet so it matches the actual bullet.

* **Enable Silent Aim**: Toggle silent aim.
* **Target Part**: `Auto`, `Head`, `Torso`.
* **Hit Chance**: 0 - 100%, rolled per shot to decide whether the bullet is redirected.
* **Headshot Chance**: 0 - 100%, decides head or torso first when the part is `Head`.
* **Shotgun Support**: Multiple pellets keep their spread pattern and are rotated toward the target as a whole.
* **Show Silent Aim FOV**: Draw the range circle.
* **Silent Aim FOV Radius**: 30 - 600 px.
* **Silent Aim Max Distance**: 30 - 800 m (also limited by weapon range).
* **Wall Check**: On by default; skips targets behind cover and only redirects toward exposed parts. Auto Fire in *Silent aim* mode also follows this setting.

> [!WARNING]
> Whether the server compares the fire packet with bullet hit positions has not been tested. Medium-high risk; use at your own discretion.

---

## 4. Auto Fire
A separate tab. Fires by driving the game's own auto-fire flag; fire rate and ammo are handled by the game.

* **Enable Auto Fire**: Master switch.
* **Fire Mode**:
  * `Auto aim` (default): The camera turns to the target and fires once aligned; uses the Aimbot tab's part, smoothing and lead settings.
  * `Silent aim`: The camera stays still while silent aim redirects bullets; uses the Silent Aim tab's part, hit chance and headshot chance settings.
  * `Crosshair`: No aiming; fires only when the crosshair ray touches a zombie.
* **Target Selection**:
  * `Auto`: near > near & high HP > high HP (distance compared in 10-stud bands; within a band, higher HP first).
  * `High HP first`.
  * `Nearest first`.
* **Show FOV**: Draw the auto-fire range circle around the real crosshair.
* **FOV Radius**: 30 - 600 px.
* **360°**: Disables the FOV; targets behind you or off-screen can be picked.
* **Target Distance**: 30 - 600 m.
* **Fire Delay**: 0 - 300 ms between seeing a target and firing.
* **Spawn Guard**: 0 - 3 s (default 0.2 s). Newly spawned zombies are ignored for this long; zombies still rising from the ground are always excluded.
* **Built-in Safety Checks**:
  * The wall check follows the tab of the selected fire mode (Auto aim / Crosshair → Aimbot tab, Silent aim → Silent Aim tab); with Peek Shot on, targets for which a valid offset origin exists also pass, and targets with none are treated as unhittable (auto fire skips them). The target must stay locked for a short moment, so it never fires on a single frame at spawn.
  * Does not fire while reloading or with an empty magazine.
* **Built-in Auto Reload**: When the magazine hits 0 and you have reserve ammo, reloads through the game's own input path (same as pressing R).

---

## 5. Misc
* **Virtual Crosshair**: Draws a dot at the real crosshair position (the projection of the game's aim ray); adjustable size and color.
* **No Recoil**: Replaces the camera controller's recoil and shake functions; no more camera kick or shake.
* **No Spread**: Zeroes the current weapon's spread values (local only); original values are restored on weapon switch.
* **⚠ [EXPERIMENTAL] Peek Shot**: Off by default. The bullet does not pass through walls. When a target is behind cover, the fire origin is moved to a nearby point that has a clear line to the target (and nothing between it and your real position), so the bullet is fired from there with the origin always in legitimate line of sight.
  * **Origin search**: 26 directions on a sphere × 40% / 70% / 100% of the *Peek origin offset cap*, going around the sides and top of obstacles first, smallest offset first. Cap set by slider (1–10 studs, default 4).
  * **The script decides whether it can fire**: a target with no valid origin is treated as unhittable — auto fire skips it (holds), and manual fire is left unchanged (the bullet hits the wall as a normal packet). A through-wall hit that the server would flag is never sent.
  * **Tested**: letting bullets pass through the map is rejected by the server (~7% confirmed); a 4-stud origin offset is confirmed 100%. A larger cap is more likely to exceed the server's allowed distance and be flagged, so keep it within the tested range. Use at your own discretion.
* **Shotgun Pellet Focus**: Zeroes the shotgun pellet spread and the random center offset so every pellet hits the same point at the crosshair; with silent aim every pellet goes straight to the target (local only, restored on weapon switch). Whether the server checks the spread pattern is untested.
* **Fire While Sprinting**: On by default. The game normally blocks firing while sprinting; this resets the sprint blend to 0 every frame so you can fire at full sprint speed (manual and auto fire). Whether the server checks for firing while sprinting is untested.
* **Auto Revive Teammates**: When a downed teammate's revive prompt is in range, holds it for the full revive time (uses the game's prompt hold, never instant); releases when the teammate leaves range, you go down, or the revive completes. Does not move your character; walk to the teammate yourself. Never uses the paid self-revive.

---

## 6. Settings
* **Render**:
  * Max Render Distance: 100 - 2000 m.
  * Line Thickness: 1 - 5 px.
  * Opacity.
  * Tracer Origin: Top Center, Screen Center, Bottom Center.
* **Colors**: Zombie color, visible (shootable) color.
* **Focus Guard**: Global protection. Pauses the camera aimbot, silent aim, auto fire, auto reload and auto revive while the ESC menu is open, chat is focused, the game frees the mouse, or the window loses focus.
* **Language**: Switch between Traditional Chinese and English with immediate UI reload.
* **Auto-detect Language**: Reads `Tsetingnil_script/keysystem.json` at startup.
* **Configuration**:
  * **Save Config**: Writes to `Tsetingnil_script/ZombieOps/config.json`.
  * **Load Config**: Manually reload the saved configuration.
  * **Auto Load Config**: Apply the saved configuration on startup.
* **Debug Log**: Shown only in the in-UI Debug Console, never in the game console.
* **Unload Script**: Restores all hooks and weapon modifications, removes all drawings and closes the UI.

---

# Part 2: Lobby Script (ZombieOpsLobby.lua)

## 1. Auto Training
* **Enable Auto-click Training**: Clicks for you once you start training on a weight mat.
  * Calls the Gym's own click handler directly, so the packet, rate limit and progress bar effects are all handled by the game, without triggering weapon, ability or other button actions.
  * The game caps clicks at 6 per second.
  * If you own the Auto Clicker pass the game already clicks at full speed, so this is skipped.
* **Clicks per Second**: 1 - 6.
* **How to use**: Walk onto a weight mat and start training, then turn this on. Moving or jumping ends training.

> [!TIP]
> The game has its own AFK reconnect: after about 18 minutes without real input it reconnects you and puts you back on the weights. This is a built-in game feature and the script leaves it alone.

## 2. Auto Rebirth
* **Enable Auto Rebirth**: Uses the same conditions as the game's REBIRTH! button:
  * Strength level has reached the rebirth threshold (level 10 the first time).
  * You are below the rebirth cap (120).
* Rebirths automatically when eligible (same as pressing REBIRTH! and confirming), then waits for your rebirth count to actually increase before checking again, so it never sends duplicates.
* Does not require standing on a mat; it can be toggled separately from auto training.

> [!WARNING]
> Rebirth resets your strength level to 0 in exchange for skill points. If you are already at the threshold when you turn this on, it rebirths immediately.

## 3. Settings
* **Language**: Switch between Traditional Chinese and English.
* **Configuration**: Saved to `Tsetingnil_script/ZombieOps/lobby.json`, with manual and automatic loading.
* **Debug Log**: Shows training state, click count and rebirth events.
* **Unload Script**: Stops all features and closes the UI.
