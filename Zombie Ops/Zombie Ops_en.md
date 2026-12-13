# Zombie Ops - Control Console Features List

This document lists all features and settings of the two Zombie Ops scripts:

* `ZombieOps.lua`: for missions (combat). ESP, HUD, aimbot, auto fire, weapon/bullet mods, survival assists, auto objectives, and AFK automation.
* `ZombieOpsLobby.lua`: for the lobby. Auto training, auto rebirth, Strength Rush ad watcher, daily/quest/guild/event reward claiming, auto crate opening, and Endless/Raid auto start.

> [!NOTE]
> * Gauntlet and other missions start inside the same lobby server, and ending or leaving switches back to the lobby in place without teleporting.
> * Running the mission script in the lobby also loads the lobby script; in the lobby the mission script waits in the background with no UI, ESP, HUD, or leaderboard. When a mission starts it shows its UI and takes over combat and farming features, then hides again back in the lobby.
> * The scene is detected from its contents (`ZY_Mission` / `ZY_Phase` / shop counter), falling back to PlaceId only if undetected within 10 seconds.
> * When a teleport occurs, the next load is queued automatically (including a 30 s lobby UI fallback reload).
> * Both scripts include an **Executor Environment Check** and a **Pre-Load Gate**: on startup they verify required executor APIs, game version, core module hashes, and critical remotes, pausing with a confirmation window if changes are detected (configurable in Settings, stored in `Tsetingnil_script/ZombieOps/preload_skip.json`).
> * Both scripts include built-in anti-AFK (`LocalPlayer.Idled`). The UI toggle key is **Right Shift**.

---

# Part 1: Mission Script (ZombieOps.lua)

The UI uses Senko UI with 6 tabs plus the theme tab, ordered as "see → aim → shoot → survive → farm → settings":

| # | Tab | Contents |
|---|---|---|
| ① | Visuals | Zombie/player/box ESP, Damage HUD, Header HUD, render engine & style, virtual crosshair, leaderboard (with DPS) |
| ② | Aim | Camera aimbot, silent aim (each with its own range, target line & rules) |
| ③ | Weapon | Auto fire, auto reload, auto melee, weapon mods, bullet mods |
| ④ | Survival | Auto skill (with class profiles), auto dodge, auto objectives/extraction, auto pickup, rescue |
| ⑤ | Automation | Unified AFK automation (Gauntlet / Raid), auto upgrade pick, auto replay, reconnect |
| ⑥ | Settings | Config save/load, import/export, protection (focus / input pause / Pre-Load Gate), language, debug |

---

## ① Visuals
Zombies are rendered on the client from server snapshots. The ESP reads the game's own zombie render records (`ZombieRenderer`), so positions and health match the screen exactly. Other players are read from their characters and player attributes; boxes and crates are read from world drops and automatically exclude items you have already taken.

### ESP Master
* **Enable ESP Master**: toggles all ESP drawings.

### Zombie ESP
* **Enable zombie ESP**: on by default. Top label shows `Level | Name [HP%]`, with distance below the box; allied zombies (Thralls) are excluded from both drawing and the count.
* **Draw** (multi-select chips): `Box`, `Tracer`, `Skeleton`, `Name`, `Distance`, `Health text`, `Health bar` (green to red by remaining health).
* **Zombie max distance**: 100 - 2000 m (default 600 m).
* **Recolor when shootable (VisCheck)**: on by default. Raycasts with the same collision group as the game's bullets and switches to the visible color when shootable; bullet-penetrable objects such as glass do not count as cover.
* **Zombie Color / Visible (shootable) Color**.
* **Zombies in play**: live count of active zombies (excluding Thralls).

### Player ESP
* **Enable player ESP**: on by default. Top label shows `Level | Name [HP]`, with distance below the box; excludes yourself and dead players, and does not apply VisCheck recoloring.
* **Draw** (multi-select chips): `Box`, `Tracer`, `Skeleton` (14 R15 bones), `Name`, `Distance`, `Health text`, `Health bar`, `Weapon (left)`.
* **Player max distance**: 100 - 3000 m (default 1000 m).
* **Player Color** (blue by default).

### Box / Crate ESP
* **Enable box / crate ESP**: on by default; hides items already taken.
* **Draw** (multi-select chips): `Box`, `Tracer`, `Name`, `Distance`.
* **Box types** (multi-select chips): `Event Presents` (Present / Boss Present), `Loot Crates`, `Supply / Cache` (Supply Drop / Upgrade Cache), `Salvage` (all on by default).
* **Box max distance**: 100 - 3000 m (default 1000 m).
* **Present Color / Loot Color / Supply / Salvage Color**.

### Damage HUD
Listens to `HitConfirm("Dealt")` packets and pops up one number per bullet hit beside the crosshair (unmerged), floating upward and fading out.
* **Show bullet damage**: on by default.
* **Numbers shown at once**: 1 - 20 (default 8).
* **Linger time**: 0.5 - 5 s (default 1.5 s).
* **Font size**: 10 - 40 px (default 18 px).
* **Horizontal position**: -800 - 800 px (default 40 px; positive = left of crosshair, negative = right).
* **Vertical offset**: -300 - 300 px (default 0 px; positive = down).
* **Body / Headshot / Kill damage colors** (default white / gold / red).
* **Black backing plate**: on by default; **Plate opacity**: 0 - 1 (default 0.35).
* **Reset to script defaults**: restores all Damage HUD settings.

### Header HUD
* **Show header HUD**: on by default. Shows `👥 player count` on the left and `🧟 zombie count` on the right of the top wave text (`ZY_Hud.Objective`).
* **Font size**: 12 - 60 px (default 28 px).
* **Gap from wave text**: 0 - 200 px (default 24 px).

### Style & Colors
* **Render engine**:
  * `ScreenGui` (default): draws with UI elements (Frame / UIStroke / TextLabel) on a separate connection that never calls game functions, avoiding UI permission downgrades and projecting at draw time with no frame lag.
  * `Drawing API`: uses the executor's Drawing library for higher performance; switching clears the old engine's objects, and executors without Drawing fall back to ScreenGui automatically.
* **Line Thickness**: 1 - 5 px (default 1 px).
* **Opacity**: 0.1 - 1 (default 1.0).
* **Tracer Origin**: top center, screen center, bottom center (default bottom center).

### Virtual Crosshair
* **Enable custom crosshair**: draws a dot at the real crosshair position (projection of the game's aim ray), with adjustable size (2 - 20 px, default 4 px) and color.

### Leaderboard
A custom leaderboard on the right side of the screen, read live from each player's server-replicated attributes (`StatDamage` / `Kills`). Display only, no packets sent.
* **Show leaderboard**: on by default, shown at the middle right of the screen with your own row highlighted in amber.
* **Sort by**: `Damage`, `DPS (last 60s)`, or `Kills` (default Damage).
  * **DPS calculation**: samples per-second `StatDamage` growth over the last 60 seconds using a trimmed mean (drops top and bottom 0.5%, at least 1 sample each when ≥ 10 samples) to filter out extreme spikes.
* **Columns shown** (multi-select dropdown): `Damage`, `Kills`, `DPS` (all on by default; shows player names only if none are selected).
* **Rows shown**: 1 - 12 (default 8).

---

## ② Aim

### Camera Aimbot
Turns the camera with simulated mouse movement so the firing direction matches where you actually aim.
* **Enable Camera Aimbot**.
* **Always On**: skips the hotkey and continuously locks the nearest target in range.
* **Aimbot Hotkey**: when Always On is off, locks only while held (default: right mouse button).
* **Aim Target Part**: `Auto` (tries head → torso → limbs and picks the first reachable part), `Head`, or `Torso`.
* **Smoothing**: 1 - 20 (default 3); 1 locks instantly, higher is slower and more natural.
* **Lead prediction**: on by default; measures on-screen zombie velocity and solves the intercept point from bullet speed.
* **Include acceleration**: on by default; adds acceleration to the lead for turning or accelerating targets.

### Aimbot Range
* **Show Aimbot FOV Circle**: on by default, centered on the real crosshair.
* **Aimbot FOV Radius**: 30 - 600 px (default 180 px).
* **Aimbot Max Distance**: 30 - 600 m (default 250 m).
* **Wall check**: on by default, skips targets behind cover. Auto Fire's Auto aim and Crosshair modes also use this setting.

### Silent Aim
Redirects the bullet (with lead) as it is fired while the camera stays still, and rewrites the direction in the fire packet before it is sent so the packet matches the actual bullet.
* **Enable Silent Aim**.
* **Target Part**: `Auto`, `Head` (default), `Torso`.
* **Hit Chance**: 0 - 100% (default 100%), rolled per shot to decide whether to redirect.
* **Headshot Chance**: 0 - 100% (default 100%), decides head or torso first.
* **Shotgun support**: pellets keep their spread pattern and the whole pattern turns toward the target (with Shotgun pellet focus, every pellet goes straight to the target).

### Silent Aim Range
* **Show Silent Aim FOV**: on by default.
* **Show target line (crosshair → target)**: on by default; draws a line to the target currently locked by Silent Aim or Auto Fire, with customizable **Target line color**.
* **Silent Aim FOV Radius**: 30 - 600 px (default 150 px).
* **Silent Aim Max Distance**: 30 - 800 m (default 300 m, also limited by weapon range).
* **Wall check**: on by default, skips targets behind cover and steers bullets only to exposed parts. Auto Fire's Silent aim mode also uses this setting.

> [!WARNING]
> Whether the server compares the fire packet against bullet hit positions has not been fully tested. This is a medium-high risk feature; use at your own discretion.

---

## ③ Weapon

### Auto Fire
Fires by driving the game's own `autoFire` flag, with a built-in **fire-rate limiter** (respects weapon `RPM × FireRateMul` and pump/bolt-action cycle times so non-automatic weapons don't spam the flag every frame).
* **Enable Auto Fire**: master switch.
* **Auto reload**: on by default (independent switch; works with manual firing too). Reloads via the game's `VirtualInput` when the magazine hits 0 and reserve ammo remains; skips overheat/recharge weapons.
* **Reload between waves**: on by default. Tops up a partly empty magazine during breaks (`ZY_Phase = "Break"`) or within 3 s of a new wave when not firing.
* **Fire mode**:
  * `Auto aim` (default): turns the camera to the target and fires once aligned; uses Camera Aimbot settings (part, smoothing, lead).
  * `Silent aim`: camera stays still, silent aim redirects bullets; uses Silent Aim settings (part, hit chance, headshot chance).
  * `Crosshair`: no aiming, fires only when the crosshair ray touches a zombie.

### Targeting & Range
* **Target selection**:
  * `Auto` (default): near > near & high HP > high HP (distance compared in 10-stud bands; higher HP wins within a band).
  * `High HP first` / `Nearest first`.
* **Show FOV**: on by default, draws the auto fire circle centered on the real crosshair.
* **FOV radius**: 30 - 600 px (default 200 px).
* **360° all around**: disables the FOV so targets behind you and off screen can be picked.
* **Human-like turning**: off by default, **only active in Silent aim mode**. Cosmetic camera turning toward the target (reaction delay, acceleration/deceleration, curved path, stops within 4°, asynchronous without delaying shots; yields to Camera Aimbot).
* **Max turn speed**: 60 - 720 deg/s (default 240).
* **Target distance**: 30 - 600 m (default 250 m).

### Timing
* **Fire delay**: 0 - 300 ms (default 40 ms) after a target is seen.
* **Spawn guard**: 0 - 3 s (default 0.2 s); freshly spawned zombies are ignored for this duration, and zombies rising from or burrowing into the ground are always excluded.
* **Built-in safety checks**:
  * Wall check uses the matching setting on the Aim tab for the active fire mode; with Peek Shot on, a target also passes if a valid origin is found within the offset cap, otherwise it is skipped.
  * Requires brief continuous lock; never fires while reloading or with an empty magazine.

### Auto Melee
* **Enable Auto Melee**: when a zombie is in range, briefly turns toward the nearest zombie and presses the melee key (V / ButtonR3) via the game's `VirtualInput`. Cooldown and swing timing are handled by the game.
* **Melee trigger distance**: 2 - 7 m (default 6 m).
* **Only when the magazine is empty**.

> [!NOTE]
> A melee swing interrupts held gunfire for about 0.4 s.

### Weapon Mods
* **No Recoil (camera)**: replaces the camera controller's recoil and shake functions so the view no longer climbs or shakes; bullet spread is unchanged.
* **No Spread**: zeroes the current weapon's spread values (local only), restored automatically on weapon switch.
* **Shotgun pellet focus**: zeroes shotgun pellet spread and random center offset so all pellets hit the same point at the crosshair; with silent aim every pellet goes straight to the target (local only, restored on weapon switch).
* **Fire while sprinting**: on by default. Resets sprint blend every frame so you can fire at full sprint speed (manual and auto fire).
* **⚠ [EXPERIMENTAL] Peek Shot**: off by default; bullets never pass through walls. When a target is behind cover, searches 26 sphere directions × 40% / 70% / 100% of the offset cap for a valid origin that sees the target with no obstacle from you; never sends a through-wall hit if none is found.
  * **Peek origin offset cap**: 1 - 10 studs (default 4). Hits at a 4-stud offset were 100% accepted in testing; larger caps carry higher risk.

### Bullet Mods

> [!WARNING]
> Both options below are high risk; whether the server checks them is untested.

* **Hitscan**: raises your bullets' speed to 100k so they cover the full range in one frame (instant hit); lead prediction becomes irrelevant.
* **Homing bullets**: on fire, picks a zombie inside a cone ahead of the shot and uses the game bullet system's built-in target field so the bullet curves toward it until hit.
  * **Homing part**: `Auto`, `Head`, `Torso`.
  * **Homing cone**: 3 - 60 degrees (default 20).
  * **Homing max distance**: 30 - 600 m (default 250 m).
  * **Require clear line before homing**: on by default.

---

## ④ Survival

### Auto Skill
When cooldown or charge is ready and conditions are met, presses the skill key through the game's `VirtualInput` (Q = `ButtonL1`, E = `DPadUp`, G = `ButtonR1`). Pauses when downed, in the lobby, picking cards, boardable, or manually aiming.
* **Enable Auto Skill**: master switch.
* **Class Profile**: saves settings separately per class (`Class` attribute) and automatically rebuilds the UI to the active class profile when you switch classes.
  * Individual Q / E / G toggles and min zombie counts (Q 0 - 15 default 1, E 0 - 20 default 4, G 0 - 15 default 1; 0 = use as soon as ready).
  * Built-in class-specific detectors for support and special abilities: teammate low-HP threshold/count, downed/floored priority revive, self-save HP threshold, shield-drone reserve charge for revives (Aegis / Seraph / Medic / Verdant), pressure % trigger (Behemoth), and movement-risk toggles for dash/grapnel skills (Slamfire, off by default).
* **Trigger rules**:
  * **Aim skills at zombie groups**: on by default; briefly aims at the densest visible zombie group for aimed skills and restores the aim ray without turning the camera.
  * **Max throw distance**: 10 - 80 m (default 40 m) so thrown gadgets don't fall short.

### Auto Dodge
Takes over movement when in danger and walks to the nearest safe spot using `Humanoid:Move` (no teleport, no speed change), returning control as soon as you are safe.
* **Enable Auto Dodge**.
* **Dodge telegraphed attacks**: on by default. Reads the game's danger list (blast rings, acid, storms, pounces, boss beams/quakes/stomps, frost breath) and steps into green SAFE circles when present; also handles straight-line telegraph lanes (Goliath / Progenitor), laser-sight shots (Lancer / Spiker), and incoming projectiles.
* **Melee dodge**: `Keep distance` (default, backs off when in attack range), `Only when attacking` (dodges swings), or `Off` (telegraphs only).
* **Dodge rules**:
  * **Extra margin around telegraphs**: 0 - 8 m (default 2 m).
  * **Extra melee gap**: 0 - 10 m (default 2 m).
  * **Override your WASD while dodging**: on by default; when off, holding movement keys disables auto dodge.
  * **Show dodge destination**: on by default (blue circle on screen).

### Mission Objectives / Extraction
Automatically walks to and completes objectives in priority order: **Auto extract (board) > Hold ring > Objective prompts > Objective marker**. Yields movement to Auto Dodge and pauses Auto Pickup while active; pressing WASD pauses for 1 s.
* **Enable Auto Objectives**: master switch.
* **Auto extract (board)**: on by default. Heads to the extraction zone (Board / `ZY_ObjectivePos` / Helipad) as soon as the evac phase begins, then triggers the BOARD button or input once boardable.
* **Hold ring: walk inside**: on by default. Walks inside the hold zone during `ZY_Phase = "Hold"`.
* **Objective prompts: walk over and hold F**: on by default. Finds mission `ProximityPrompt` objects (excluding player revives and loot/supply folders), walks over, and holds for the full duration.
  * **Objective prompt search range**: 20 - 400 m (default 150 m).
* **Follow the objective marker**: off by default. Walks toward `ZY_ObjectivePos` when idle (may walk into zombies).
  * **Marker: stop within**: 3 - 40 m (default 10 m).

### Auto Pickup
* **Enable Auto Pickup**: walks into prompt range and holds for the full duration on supply/ammo drops; walks over proximity items such as loot crates, salvage boxes, and event presents (pathfinding with jumps beyond 5 m, straight walk within 5 m; no teleport). Pauses while pressing WASD.
* **Pickup items**: `Supply / ammo drops` (default on), `Upgrade cache` (pops a card pick; default off), `Loot crates` (boss drops; default on), `Salvage boxes` (mag + health; default on), `Event presents` (map drops; default on).
* **Pickup rules**:
  * **Walk to items**: on by default.
  * **Search radius**: 10 - 300 m (default 80 m).
  * **Don't walk with zombies within**: 0 - 60 m (default 15 m; 0 = ignore).

### Rescue
* **Auto revive teammates**: holds a downed teammate's revive prompt for the full duration when in range (does not move your character; never uses paid self-revive).

---

## ⑤ Automation

### Unified Automation
Shows live status at the top (current mode, wave or raid point progress, and automation state). Settings are saved per player UserId in `Tsetingnil_script/ZombieOps/automation.json` and shared with the lobby script.
* **Enable automation (master)**: enables the selected AFK farm mode.
* **Mode**: `Off`, `Endless (THE GAUNTLET)`, or `Raid (RAID)`.
* **Gauntlet options**:
  * **Restart via**: Solo (`PLAY SOLO`) or Matchmaking (`JOIN QUEUE`).
  * **Target wave**: 5 - 150 in steps of 5 (default 30). Leaves during the break after holding the target wave so the lobby script starts the next run (earned credits are kept); non-reward waves leave immediately, and deaths REPLAY directly from results.
  * **Collect dropped crates before leaving**: on by default. Heads to a crate's landing spot as soon as it spawns (straight walk within 14 m, pathfinding beyond); on reward waves (5, 10, 20, 30…), waits 4 s for drops to spawn and collects them all before leaving.
  * **Max crate wait**: 15 - 180 s (default 60 s); leaves anyway after timeout.
  * **Auto CONTINUE at rest stops**: on by default (every 10 waves `TAKE A BREATHER`), with **CONTINUE delay**: 2 - 15 s (default 3 s).
* **Raid options**:
  * **Stand range (% of point radius)**: 20 - 90% (default 50%). Walks to and stays inside the active raid point, moves to the next as it advances, and replays on results.
  * **Raid difficulty (lobby join)**: `NIGHTMARE` or `EXTINCTION (level 15)`.
* **Shared settings**:
  * **Lobby confirm countdown**: 3 - 60 s (default 10 s); shows a confirm dialog back in the lobby and starts automatically when it ends.
  * **Save**: writes automation settings to `automation.json` and also saves `config.json`.

### Auto Upgrade Pick
Waits for the game's guard and pick delay when an upgrade cache / element crate pops up, then calls the game's own choose function.
* **Enable Auto Upgrade**.
* **Pick rule**: `Rarity first` (default) or `Preference first`.
* **Pick delay**: 0 - 5 s (default 1 s).
* **Preferred cards / Avoid cards**: multi-select chips; earlier clicks have higher priority. Locked legendaries are always picked; if all cards are avoided, the highest-scoring one is still chosen.

### Auto Replay
Waits the configured delay when the results screen shows the REPLAY button and sends the same Replay packet; retries every 4 s on failure, up to 3 times.
* **Enable Auto Replay**.
* **Replay delay**: 0 - 20 s (default 3 s).
* **Only replay after a successful extraction**.
* **Allowed modes** (multi-select chips): `Gauntlet`, `Mission`, `Raid`, `Daily Boss` (default `Gauntlet,Mission`; Tutorial never replays; active Gauntlet/Raid farm bypasses this filter). Displays the current mode and mission key below.

### Reconnect
* **Auto reconnect to lobby on disconnect**: on by default. Watches Roblox's disconnect `ErrorPrompt`, waits for internet connectivity (checks every 5 s, up to 1 minute), re-arms the teleport queue, teleports back to the lobby, and checks at 10, 20, 35, 55, 75, 90, 120, and 150 s (up to 8 retries). If automation is enabled, the lobby confirm dialog resumes automatically.

---

## ⑥ Settings

### Configuration
* **Auto Load Config**: on by default; loads `Tsetingnil_script/ZombieOps/config.json` on startup.
* **Auto Hide UI after load**: off by default. When saved as enabled, minimizes the UI automatically on load (reopen via Right Shift or the floating button).
* **Auto Save Config**: off by default. Checks every 3 s for changes and automatically writes `config.json` and `automation.json`.
* **Save Config / Load Config / Unload Script** (restores all hooks and weapon mods, destroys drawings and UI).

### Import / Export
* **Export config code (copy + save)**: encodes the current config as a `ZO1:` Base64 code, copies it to the clipboard, and writes `Tsetingnil_script/ZombieOps/config_export.txt`.
* **Paste config code / Import pasted config / Import from file**: accepts `ZO1:` codes or raw JSON. Automatically backs up the current config to `Tsetingnil_script/ZombieOps/config_backup.json` before applying, and preserves `Language`, `AutoLoadConfig`, `AutoSaveConfig`, and `AutoEnabled`.

### Protection
* **Focus guard**: on by default. Pauses Camera Aimbot when the ESC menu or chat is open, the game frees the mouse, or the window loses focus.
* **Pause automation on input**: on by default. Pressing or releasing `Shift / W / A / S / D / Ctrl` pauses auto dodge, camera turning, and auto walking (pickup / loot / objectives) for 2 s so you stay in control (auto fire keeps working; notifies up to twice per injection).
* **Pre-Load Gate**: includes a `Skip Pre-Load Gate (not recommended)` toggle and `Enable Check (recommended)` / `Disable Check (not recommended)` buttons, stored in `Tsetingnil_script/ZombieOps/preload_skip.json`.

### Language & Debug
* **Language**: one-click switch between English and Traditional Chinese with immediate UI rebuild; startup language is read from `Tsetingnil_script/keysystem.json`.
* **Debug output**: **Debug log** writes only to the in-UI **Debug Console** (up to 300 lines), never to the game console.
* **Theme tab**: Senko UI's built-in theme library, wallpapers, and appearance settings.

---

# Part 2: Lobby Script (ZombieOpsLobby.lua)

The UI uses Dear-ReGui with 3 tabs: `Main`, `Box`, `Set`. When `keysystem.json` is set to Chinese, it also auto-loads the Traditional Chinese UI translation (`ZombieOps_ZhTW.luau`).

## Main

### Auto Training
* **Enable auto-click training**: speeds up training with auto clicks once you start training on a dumbbell pad (`Curling = true`).
  * Prefers calling the gym's own `Gym.onInput` handler directly (packets, rate limits, and effects are handled by the game); falls back to a 1 s sliding-window `Gym:FireServer("Click")` if unavailable.
  * Automatically skips if you own the "Auto Clicker" pass.
* **Clicks per second**: 1 - 6 (game cap is 6/s).

> [!TIP]
> The game has its own AFK reconnect (after ~18 minutes without real input it reconnects and puts you back on the dumbbell). The script does not interfere with it.

### Auto Rebirth & Strength Rush Ad
* **Enable auto rebirth**: uses the same conditions as the `REBIRTH!` button (strength level meets threshold and below the rebirth cap), sends rebirth, and waits until `Rebirths` actually increments before checking again (8 s timeout). Can be toggled independently from auto training.
* **Auto-watch Strength Rush ad (+20X, auto-close)**: in the lobby, when rush and ad cooldowns are clear, clicks the gym's Watch Ad button (or fires `WatchAd`), clicks play if needed on the CoreGui ad overlay, and waits until the reward (`RushUntil`) is granted (or a 40 s stuck timeout) before clicking close/leave so the reward is not forfeited. Backs off for 10 minutes after 3 failed triggers.

> [!WARNING]
> Rebirthing resets your strength level to 0 in exchange for skill points. If you are already past the threshold when turned on, it rebirths immediately.

### Daily Login & Quest Rewards
* **Auto-claim daily login reward**: claims when `DailyReady` is true (up to 3 tries, 8 s apart).
* **Auto-claim completed challenge / guild quest rewards**: claims completed unclaimed Daily / Weekly / Vault challenges and **Guild Quests** one at a time (up to 3 tries each, 6 s apart).

### Limited-time Event
* **Auto-claim event quest rewards**: claims completed unclaimed event quests while an event is active (up to 3 tries each, 6 s apart).
* **Auto-claim event reward track**: claims unlocked unclaimed reward track tiers once `BellsEarned` reaches the requirement (up to 3 tries each, 6 s apart).

### Automation
Shares `Tsetingnil_script/ZombieOps/automation.json` (per player UserId) with the mission script.
* **Enable automation (master)**: when saved as enabled, returning to the lobby (`ZY_Phase = "Lobby"`) reads `automation.json` and shows a countdown confirm dialog, starting the next run when it ends; resends every 25 s up to 5 times if no response. Nothing is sent during a mission.
* **Auto start when back in the lobby**: dropdown for `Off`, `Endless (THE GAUNTLET)`, or `Raid (RAID)`.
* **Start / Save**: `Start` arms and shows the confirm dialog right away; `Save` writes settings to `automation.json` (simply changing UI toggles/dropdowns does not pop the dialog).
* **Gauntlet settings**:
  * **Start via**: Solo (`PLAY SOLO`) or Matchmaking (`JOIN QUEUE`).
  * **Target wave**: 5 - 150 in steps of 5 (default 30); mission side leaves once held.
* **Raid settings**:
  * **Raid difficulty**: `NIGHTMARE` or `EXTINCTION (level 15)`.
* **Confirm countdown**: 3 - 60 s (default 10 s). Pressing Cancel on an auto-triggered dialog turns the master switch off and saves so it won't auto-start again on the next lobby return.

## Box

### Auto Open Crates
* **Auto-open crates you hold**: only opens crates you already own and never buys any. Only operates at HQ (where the shop counter is).
  * Waits for the crate count to drop (or a 6 s timeout) before opening the next; stops opening a crate type after 3 consecutive timeouts.
  * Opened items and tiers are logged to the debug console.
* **Delay between crates**: 1 - 10 s (default 2 s).
* **Crate types to open**: live table showing held counts and individual switches for `Standard`, `Military`, `Prototype`, `Mutagen`, and `Mythic` crates (all on by default), with total held below.

## Set
* **Language**: one-click switch between English and Traditional Chinese.
* **Theme**: switches the Dear-ReGui theme (default `DarkTheme`).
* **Configuration**: saved to `Tsetingnil_script/ZombieOps/lobby.json` (automation is stored separately in `automation.json`), with manual and auto load.
* **Pre-Load Gate**: `Skip Pre-Load Gate (not recommended)` checkbox and `Enable Check (rec.)` / `Disable Check (not rec.)` buttons, sharing `Tsetingnil_script/ZombieOps/preload_skip.json`.
* **Debug log & Console**: keeps up to 300 lines for training, rebirth, ad, reward, crate, and automation logs.
* **Save Config / Load Config / Unload Script**.
