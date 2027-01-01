# Performance (FPS) Guide

Bot scripts run inside the game's server tick on the host machine, so every millisecond of Lua is a millisecond of frame time for the person hosting the lobby. This page records what is expensive, the rules that keep it cheap, and the bugs we already fixed so they don't come back.

Last reviewed: patch 7.42a (version 0.7.42).

## 1. How often code runs

| Entry point | Frequency | Notes |
|---|---|---|
| `GetDesire()` in every `mode_*_generic.lua` | about every 300 ms, **per mode, per bot** | ~15 modes x 10 bots. Cheap checks first, return early. |
| `Think()` of the active mode | every frame, per bot | Only the winning mode runs. |
| `AbilityUsageThink` / `ItemUsageThink` / `ItemPurchaseThink` | every frame, per bot | The repo throttles these to 0.2-2 s; keep the throttle in front of any work. |
| Hero `SkillsComplement()` / `ConsiderX()` | from ability usage think | Runs for every hero; a slow helper in `jmz_func` multiplies by 10. |

There is **one Lua VM per team**. Module-level `local` tables in `FunLib/*` are shared by that team's five bots, which makes them the right place for team-wide caches, and the wrong place for per-bot state.

## 2. What is expensive

- **Unit scans**: `GetUnitList(UNIT_LIST_ALL / ENEMIES / ALLIES)`, `GetNearbyCreeps/Heroes/Towers` with a large radius. Prefer the narrowest list (`UNIT_LIST_ENEMY_HEROES`, `UNIT_LIST_ALLIED_HEROES`).
- **Engine calls on every element** of such a scan: `HasModifier`, `GetLocation`, `GetUnitName`, `CanBeSeen`, distance. Filter with the cheapest test first (IsValid -> team -> distance -> modifiers).
- **String building** (`..`, `tostring`, `string.format`) and `debug.traceback()`, even when the result is thrown away.
- **Table allocation** inside hot loops (garbage collection shows up as frame spikes).

## 3. Rules

1. **Order conditions cheapest-first** and return early. A `GetDesire` that returns `BOT_MODE_DESIRE_NONE` should not have scanned units first.
2. **Hoist loop-invariant work** out of loops (e.g. the bot's own attack damage), but use a per-iteration local if a branch reassigns it, or values leak between iterations.
3. **Share team-wide answers** (enemies near our ancient, inventory networth, team fight state) through a module-level cache with a short TTL (0.5-2 s). Key it by team and parameters. Treat `now < t` (time went backwards, e.g. a new game) as a miss.
4. **Only cache answers that cannot change** for the lifetime of the cache key. A permanent cache on a unit handle (`unit.some_field = ...`) must never store a temporary state.
5. **Throttle by elapsed time, not by the clock value.** `math.floor(DotaTime()) % 2 == 0` is true for a whole second, so everything inside ran on every call during that second.
6. **Debug output**: our `print` override drops everything outside `Utils.DebugMode`, but its arguments are still evaluated. Guard string building and tracebacks with `if Utils.DebugMode then ... end`. `debug` can be nil in the game, so also check `debug` before `debug.traceback()`.
7. **No accidental globals in hero scripts.** A `function HasBlink()` in `BotLib/hero_x.lua` is a global in the team VM: the next hero that defines the same name replaces it, and the old hero now calls a copy that closes over another bot. Use `X.Name` or a forward-declared `local`.
8. **`GetTeamMember(i)` takes the 1-based team slot**, not a player ID. Loop `for i = 1, #GetTeamPlayers(team)`. Passing player IDs (Radiant 0-4, Dire 5-9) silently skips members, and on Dire finds only one.
9. **Don't mutate lists returned by helpers.** Several helpers return cached tables; copy before appending.
10. **TypeScript first.** If a `.lua` file is generated from `typescript/bots/*.ts`, change the TS and run `npm run release`. See ARCHITECTURE.md section 13. Watch TSTL traps:
    - `string.find(...) !== null` is always true (it returns a table). Use `string.find(...)[0] !== undefined`.
    - `arr[j]` with `j` from 1 is off by one in TS (arrays are 0-based there). Use `for (const x of arr)`.

## 4. Fixed so far (don't reintroduce)

| Where | Problem | Fix |
|---|---|---|
| `FunLib/aba_global_overrides.lua` `GetUnitName` | Name looked up and pattern-matched for the bear on every call | Cached on the handle (`_ohaUnitName`), plain find; **not cached in ARDM**, where a player's hero changes |
| `aba_global_overrides.lua` `GetUnitToUnitDistance` | Fetched the target location just to test visibility; built an error string and a traceback for every fogged target | `IsBuilding()`/`CanBeSeen()` test; debug output only in DebugMode |
| `aba_global_overrides.lua` `IsInvulnerable` / `IsMagicImmune` | Went through the `HasModifier` wrapper | Call the original `HasModifier` |
| `jmz_func.lua` `J.IsModeTurbo`, `utils.ts` `IsModeTurbo` | Recomputed each call | Cached once the answer is known |
| `jmz_func.lua` `J.IsSuspiciousIllusion` | Permanently cached `false` for unseen units and `true` for reincarnation / Helm of the Undying / dead heroes, so real heroes counted as illusions all game | Cache only the illusion modifiers; answer transient states per call |
| `jmz_func.lua` `J.HasForbiddenModifier` | Searched nearby heroes before checking modifiers | Modifiers first, search only on a hit |
| `jmz_func.lua` `J.WeAreStronger` | Scanned all units | Hero lists only |
| `jmz_func.lua` `J.GetNearbyHeroes`, `J.IsMeepoClone` | Repeated checks inside the loop | Checked once / cheapest test first |
| `jmz_func.lua` `J.GetEnemiesAroundAncient` | Full enemy-unit scan from several modes' `GetDesire` for every bot | Team cache, 0.5 s |
| `jmz_func.lua` `J.GetInventoryNetworth` | `% 2` clock test rescanned on every call for a second | Rescan at most every 2 s |
| `jmz_func.lua` `J.GetAroundBotUnitList` | Appended `creepList[1]` N times and grew the caller's hero list | Copy, append `creepList[i]` |
| `mode_retreat_generic.lua` `buildContext` | Modifier checks before cheap filters; scan ran for the bear | Cheap filters first; bear skips |
| `mode_farm_generic.lua` | `J.CheckLoneDruid()` ran every call for every hero | Called lazily |
| `FunLib/aba_special_units.lua` | Attack damage recomputed per unit; `CanBeAttacked` before range | Hoisted (per-unit local for reassigned branches); range first |
| 21 `BotLib/hero_*.lua` | Global helper functions shared across the team's heroes | Forward-declared locals |
| `utils.ts`, `aba_site.ts`, `J.IsClosestToDustLocation` | `GetTeamMember(playerId)` | Slot index loops |
| `aba_defend.ts` `GetClosestAllyPos` | Skipped the first wanted position | `for...of` |
| `utils.ts` `GetCachedVars` | Treated a cached `false`/`0` as a miss | `=== undefined` test |

## 5. Ideas not done yet

- `aba_push.ts` `updateBotStateCache` and its time-keyed caches: review TTLs and keys.
- Tormentor mode: return early before the Tormentor spawn time.
- `J.GetHP`: branch on team first.
- Remaining accidental globals outside `BotLib` (run `luac -p -l` / a global-write scan).

## 6. How to check a change

- `npm run release` (builds TS, regenerates Lua, formats), then `luajit -b <file> /dev/null` on every changed `.lua`.
- No in-game profiler is wired up. To measure, wrap a suspect function with `GameTime()` deltas and print under `Utils.DebugMode`, then compare host FPS in a 10-bot lobby with `host_timescale` raised.
