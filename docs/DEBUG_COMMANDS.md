# In-Game Debug Commands

Console, chat and launch commands for testing the bots in a local lobby.

## Setup

- **Lobby:** create a Custom Lobby, server location **Local Host**, and tick **Enable Cheats**.
- **Console:** Settings → Options → Advanced Options → **Enable Console**, then open it with the `\` key.
- **macOS:** if the game crashes right after the horn, see [macOS: crash after the horn](#macos-crash-after-the-horn).
- **Console log:** add `-condebug` to Dota 2's Steam launch options (right-click Dota 2 → Properties → Launch Options). Everything printed to the console, including Lua errors from the bot scripts, is then saved to `game/dota/console.log` in the Dota install folder. Read it after a crash; the last lines usually show what failed.

## Game speed and map (console)

| Command | Effect |
|---|---|
| `sv_cheats 1` | Needed once before most console cheats |
| `host_timescale 4` | Run the game 4× faster (`1` = normal, `0.5` = slow motion). Above ~5 the game gets choppy and bots may act differently |
| `dota_all_vision 1` | See the whole map |
| `dota_creeps_no_spawning 1` | Stop lane creeps spawning |

## Chat cheats (type in all-chat)

| Command | Effect |
|---|---|
| `-startgame` | Skip the pre-game wait |
| `-lvlup 25` | Give your hero 25 levels |
| `-gold 99999` | Give yourself gold |
| `-item item_blink` | Give an item (internal item name) |
| `-refresh` | Refresh health, mana and cooldowns |
| `-respawn` | Respawn your hero |
| `-wtf` / `-unwtf` | No cooldowns or mana cost, on and off |
| `-createhero axe enemy` | Spawn a hero (add `enemy` to put it on the other team) |
| `-spawncreeps` | Spawn a creep wave now |
| `-disablecreepspawn` / `-enablecreepspawn` | Turn creep waves off or on |

## Bot debugging (console)

| Command | Effect |
|---|---|
| `dota_bot_debug_team 2` | Show bot debug overlays for Radiant (`3` = Dire, `0` = off) |
| `dota_bot_select_debug` | Show debug info for the selected unit |
| `dota_bot_debug_grid 1` | Draw the bots' danger and pathing grid on the map |
| `dota_bot_debug_minimap 1` | Show bot info on the minimap |

These are older Valve commands; some may be renamed in newer Dota builds. `find dota_bot` in the console lists the current ones.

## Our bot commands (chat)

| Command | Effect |
|---|---|
| `!pos X` | Swap your role with a bot |
| `!pick hero` / `!ban hero` | Pick or ban a hero (`/all !pick hero` for the enemy team) |
| `!sp en` | Bot language (`en`, `zh`, `ru`, `ja`) |

See the README for the full list.

## Script debug output

- Lua errors always reach the console (and `console.log` with `-condebug`).
- The bots' own `print` lines are dropped unless `DebugMode` is `true` in `typescript/bots/FunLib/utils.ts` (then run `npm run release`). It floods the log and costs FPS, so turn it on only while chasing a specific problem, and off again before committing.
- `host_timescale 4` gets to a mid-game problem much sooner.

## macOS: crash after the horn

Symptom: on Apple Silicon Macs (Dota 2 is x86_64 under Rosetta), a Local Host lobby crashes in pre-game or at 0:00–0:03 game time. It happens with Valve's default bots too. The macOS report shows `EXC_GUARD / GUARD_TYPE_MACH_PORT` (Dota's crash handler hiding the real fault); the real fault is a SIGSEGV in an engine job worker (`libengine2.dylib +0x28d573`) inside `libnetworksystem.dylib`. The console log shows SourceTV (`[HLTV Server] ... Recording SourceTV replay`) running in every crashed game.

**Workaround that worked (M3 Pro, macOS 26.7.5, client 7052, 2027-01-01):**

1. Lobby with **Enable Cheats**.
2. **Wait until the map has loaded and you are in the game.** Commands run in the lobby or during loading don't stick, and SourceTV restarts with every new lobby, so repeat this each game.
3. Paste this one line in the console: `sv_cheats 1;tv_stop true`
   Don't add `dota_creeps_no_spawning 1`: with no lane creeps the bots have nothing to do.
4. Check: `tv_status` says SourceTV is off.

What did **not** help: rebooting, running the commands before the map had loaded, and `dota_creeps_no_spawning 1` without `tv_stop true`. (The first working test also had `dota_creeps_no_spawning 1`; `tv_stop true` alone has not been tested yet; if the crash comes back, report it.)

Reported upstream: ValveSoftware/Dota-2 issues #3568, #3618, #3279; ValveSoftware/Dota2-Gameplay #14959.

## After a crash

1. Read the end of `game/dota/console.log` for Lua errors.
2. On macOS, the crash report is in `~/Library/Logs/DiagnosticReports/dota2-*.ips`. It names the crashing thread: `libvscript` points at the Lua side, `libengine2` at the engine.
3. Replays of local games are saved in `game/dota/replays/` (`auto-<date>-<time>-start-*.dem`); skip to the end to see what was happening.
4. To tell a script bug from a game bug, play the same setup with the Steam Workshop version of the script.
