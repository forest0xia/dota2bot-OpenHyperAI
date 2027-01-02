# Lobby always uses the default bots

**Status (2027-01-02):** a Dota problem, not a script problem. Only Valve can fix it. Starting the game from the console gets around it: our script loads and plays.

- Our issue: [#181](https://github.com/forest0xia/dota2bot-OpenHyperAI/issues/181)
- Valve's issue: [Dota2-Gameplay #38847](https://github.com/ValveSoftware/Dota2-Gameplay/issues/38847)
- Original console instructions: [discussion #135](https://github.com/forest0xia/dota2bot-OpenHyperAI/discussions/135)

## Symptom

You pick a bot script in the lobby (Workshop or Local Dev Script) and apply, but the game runs default bots. When you reopen the lobby settings, the script is back to Default. It happens with every script. Reinstalling Dota does not help.

## Workaround: start from the console

Paste this into the Dota console as one line:

```
sv_lan 1; dota_bot_practice_script 3246316298; dota_bot_practice_difficulty 4; dota_bot_practice_gamemode 1; dota_bot_practice_start 1; map dota
```

| Command | Meaning |
|---|---|
| `sv_lan 1` | Runs the game as a local network server. Others on the same network can join with `connect <host IP>`. |
| `dota_bot_practice_script 3246316298` | Script for both teams: `3246316298` is our Workshop version, `0` is the local script in `vscripts/bots` (default bots if that folder does not exist). **Do not use `1`**: it means the local script in a lobby, but here Dota treats it as a Workshop ID, gets an empty path and runs default bots. |
| `dota_bot_practice_difficulty 4` | 0 Passive, 1 Easy, 2 Medium, 3 Hard, 4 Unfair |
| `dota_bot_practice_gamemode 1` | Game mode, see below |
| `dota_bot_practice_start 1` | Starts a bot match when the map loads |
| `map dota` | Loads the map. Keep it last: it starts the game with the settings before it. |

Optional, before `map dota`:

- `dota_bot_practice_team 1;` your side: 0 Radiant, 1 Dire, 2 random (not tested yet)
- `sv_cheats 1;` turns on cheats

### Play on Dire

```
sv_lan 1; dota_bot_practice_team 1; dota_bot_practice_script 3246316298; dota_bot_practice_difficulty 4; dota_bot_practice_gamemode 1; dota_bot_practice_start 1; map dota
```

### Steam Launch Options instead of the console

Not tested yet. In Steam, right-click Dota 2 → Properties → Launch Options. Put `+` before each command and leave out the semicolons:

```
+sv_lan 1 +dota_bot_practice_script 3246316298 +dota_bot_practice_difficulty 4 +dota_bot_practice_gamemode 1 +dota_bot_practice_start 1 +map dota
```

- For Dire, add `+dota_bot_practice_team 1` before `+map dota`.
- Every launch of Dota then goes straight into a bot game, until you remove the options.
- Without `+map dota`, Dota should open normally. Type `map dota` in the console when you want a game.

### Game modes

| Number | Mode | Number | Mode |
|---|---|---|---|
| 1 | All Pick | 12 | Least Played |
| 2 | Captains Mode | 16 | Captains Draft |
| 3 | Random Draft | 18 | Ability Draft |
| 4 | Single Draft | 20 | All Random Deathmatch |
| 5 | All Random | 21 | 1v1 Solo Mid |
| 11 | Mid Only | 22 | Ranked All Pick |
| 23 | **Turbo** | | |

The script does not support every mode; see [discussion #72](https://github.com/forest0xia/dota2bot-OpenHyperAI/discussions/72).

### Known limits

- Both teams use the same script.
- **Workshop versions up to 0.7.42 (2026/12/31): Dire bots stay at the fountain** and repeat messages. Console games add the bots only after hero selection, and the script had already saved an empty Dire player list. Fixed in the version dated 2027/01/01; the bots' welcome message shows the version. With an older one, update the Workshop item, or use a local copy of the fixed script (`dota_bot_practice_script 0`).
- The bots are picked by Dota, not by our script, so picks set in `Customize` do not apply.
- A comment in discussion #135 says `!pick HERO` does not work in games started this way.

## How to tell whose fault it is

Start Dota with `-console -condebug`, play, then look in `game/dota/console*.log`:

| Log line | Meaning |
|---|---|
| `CSODOTALobby.bot_radiant: 0`, `bot_dire: 0` and `Initscripting Team 2, UGC: 0` | The lobby asked for default bots. If you did pick a script, this is the problem described here. |
| `UGC: 1` or `UGC: <Workshop ID>`, then `Radiant bot scripting using script path ...` and `LoadScript: ...` | Dota loaded the script. |
| `Radiant bot scripting using script path` with nothing after it, then `LoadScript: /hero_selection.lua not found!` | Console start with `dota_bot_practice_script 1`. Use `0`. |
| The lines above, then `Script Runtime Error` | The script loaded and has a bug. That one is ours. |

## Evidence from 2027-01-02

- A game on 2027-01-01 at 21:32 (UTC+8) worked: `bot_radiant: 1`, and a Workshop ID for Dire. On 2027-01-02 at 22:19 both were 0. Same Dota version both times (client 7052, build 27633763).
- The PC saved the choice correctly: fields 44 (`bot_radiant`) and 45 (`bot_dire`) in `scripts/lobby_settings.txt` held Workshop IDs. The lobby that came back from Valve's servers had 0 in both.
- Valve's servers asked for version 7062 on 2027-01-01 and 7063 on 2027-01-02 (`Version out of date (GC wants 7063, we are 7052)`), while 7052 stayed the newest public client. So the server changed between the working and the failing lobby.
- No script was loaded and there were no script errors, so it is not a crash in our code.
- The reporter of Valve's issue had a working lobby at 11:01 and a failing one at 11:43 on 2027-01-02 (UTC+8), with the same client build. They also report that local map games still load scripts.

Together this points to a change on Valve's servers. That is a conclusion from the logs; Valve has not confirmed it.
