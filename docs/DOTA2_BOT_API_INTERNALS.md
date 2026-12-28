# Dota 2 Bot VM & Server VScript Internals

Technical reference for undocumented, under-documented, and version-sensitive behavior in Dota 2's bot scripting engine (`server.dll`, verified against **Patch 7.42**). Pairs with [docs/ARCHITECTURE.md](ARCHITECTURE.md) when debugging engine edge cases, vector-targeted abilities, mode overrides, or cross-VM limitations.

---

## 1. Two Isolated Lua Virtual Machines

Dota 2 executes Lua in **two strictly separated scripting environments** inside `server.dll`:

| Aspect | Bot VM (`CDOTA_Bot_Script`) | Server VScript (`CScriptVM`) |
|--------|-----------------------------|------------------------------|
| **Loaded Scripts** | `bots/bot_*.lua`, `bots/hero_selection.lua`, `bots/team_desires.lua`, `bots/item_purchase_*.lua`, `bots/ability_item_usage_*.lua`, `bots/mode_*_*.lua` | Custom/lobby/cheat scripts loaded via `script_reload_code` (e.g. `bots/FretBots.lua`, `bots/Buff/Buff.lua`) |
| **Root Helper** | `GetScriptDirectory()` returns active bot folder (`"bots"`) | `GetScriptDirectory` is **undefined** unless shimmed (`Buff.lua` shims to `"bots"`) |
| **Unit Handle Type** | `CDOTA_Bot_Script` (`GetBot()`) | `CDOTA_BaseNPC` / `CDOTA_BaseNPC_Hero` (`EntIndexToHScript`, `PlayerResource`) |
| **Order Issuance** | Restricted to queued/immediate `Action_*` methods | Full `ExecuteOrderFromTable` + `GameRules:GetGameModeEntity():SetExecuteOrderFilter` |
| **World / Entity Queries** | Bot fog-of-war filtered globals (`GetUnitList`, `GetNeutralSpawners`) | Unfiltered server entities (`Entities:FindAllByClassname`, `FindUnitsInRadius`, `GetGroundHeight`) |
| **Communication** | One-way observation (game state changes made by VScript are visible to Bot VM) | Cannot be `require()`d directly from Bot VM; shares no Lua state/upvalues |

### Implication for Architecture
- Bot VM scripts **cannot** call `ExecuteOrderFromTable`, `SetExecuteOrderFilter`, `ToggleAltCast`, `FindUnitsInRadius`, or `Entities:*`.
- Features requiring server privileges (FretBots stat/XP/neutral grants, neutral item roll/distribution, and **vector-targeted ability injection**) live in `bots/FretBots/` and `bots/Buff/`, loaded in Server VScript context (`sv_cheats 1; script_reload_code bots/FretBots` or `bots/Buff/buff`).

---

## 2. All 32 `EDOTABotMode` Override Slots

During `CDOTA_Bot::Init`, the engine iterates `mode = 0..31` over `EDOTABotMode`, resolves each lowercase enum name via `GetBotModeName(mode)`, and if that C++ mode object exists on the bot, loads `mode_<lower>_generic.lua` (or hero-specific `mode_<lower>_<hero>.lua`) into `BotModeScriptScope`.

| ID | Engine Mode Name | Lua Override Filename (`bots/`) | Lua Constant | Status / Notes |
|---:|---|---|---|----|
| 0 | `NONE` | `mode_none_generic.lua` | `BOT_MODE_NONE` | Default idle slot |
| 1 | `LANING` | `mode_laning_generic.lua` | `BOT_MODE_LANING` | Active override in OHA |
| 2 | `ATTACK` | `mode_attack_generic.lua` | `BOT_MODE_ATTACK` | Active override in OHA |
| 3 | `ROAM` | `mode_roam_generic.lua` | `BOT_MODE_ROAM` | Active override in OHA |
| 4 | `RETREAT` | `mode_retreat_generic.lua` | `BOT_MODE_RETREAT` | Active override in OHA |
| 5 | `SECRET_SHOP` | `mode_secret_shop_generic.lua` | `BOT_MODE_SECRET_SHOP` | Active override in OHA |
| 6 | `SIDE_SHOP` | `mode_side_shop_generic.lua` | `BOT_MODE_SIDE_SHOP` | NOT invoked by Dota 2 7.42 (0 ticks across 4 matches since Side Shops were removed); Tormentor moved to Slot 26 (`mode_outpost_generic.lua`) |
| 7 | `RUNE` | `mode_rune_generic.lua` | `BOT_MODE_RUNE` | Active override in OHA; hosts Runes, Wisdom Shrines, and Lotus Pools (`FunLib/aba_lotus.lua`) |
| 8 | `PUSH_TOWER_TOP` | `mode_push_tower_top_generic.lua` | `BOT_MODE_PUSH_TOWER_TOP` | Active override in OHA |
| 9 | `PUSH_TOWER_MID` | `mode_push_tower_mid_generic.lua` | `BOT_MODE_PUSH_TOWER_MID` | Active override in OHA |
| 10 | `PUSH_TOWER_BOT` | `mode_push_tower_bot_generic.lua` | `BOT_MODE_PUSH_TOWER_BOT` | Active override in OHA |
| 11 | `DEFEND_TOWER_TOP` | `mode_defend_tower_top_generic.lua` | `BOT_MODE_DEFEND_TOWER_TOP` | Active override in OHA |
| 12 | `DEFEND_TOWER_MID` | `mode_defend_tower_mid_generic.lua` | `BOT_MODE_DEFEND_TOWER_MID` | Active override in OHA |
| 13 | `DEFEND_TOWER_BOT` | `mode_defend_tower_bot_generic.lua` | `BOT_MODE_DEFEND_TOWER_BOT` | Active override in OHA |
| 14 | `ASSEMBLE` | `mode_assemble_generic.lua` | `BOT_MODE_ASSEMBLE` | Active override in OHA |
| 15 | `ASSEMBLE_WITH_HUMANS` | `mode_assemble_with_humans_generic.lua` | `BOT_MODE_ASSEMBLE_WITH_HUMANS` | Undocumented constant |
| 16 | `TEAM_ROAM` | `mode_team_roam_generic.lua` | `BOT_MODE_TEAM_ROAM` | Active override in OHA |
| 17 | `FARM` | `mode_farm_generic.lua` | `BOT_MODE_FARM` | Active override in OHA |
| 18 | `DEFEND_ALLY` | `mode_defend_ally_generic.lua` | `BOT_MODE_DEFEND_ALLY` | Active override in OHA |
| 19 | `EVASIVE_MANEUVERS` | `mode_evasive_maneuvers_generic.lua` | `BOT_MODE_EVASIVE_MANEUVERS` | Active override in OHA |
| 20 | `ROSHAN` | `mode_roshan_generic.lua` | `BOT_MODE_ROSHAN` | Active override in OHA |
| 21 | `ITEM` | `mode_item_generic.lua` | `BOT_MODE_ITEM` | Active override in OHA |
| 22 | `WARD` | `mode_ward_generic.lua` | `BOT_MODE_WARD` | Active override in OHA |
| 23 | `COMPANION` | `mode_companion_generic.lua` | — | No Lua `BOT_MODE_*` constant exported |
| 24 | `TUTORIAL_BOSS` | `mode_tutorial_boss_generic.lua` | — | Used in scripted tutorials |
| 25 | `MINION` | `mode_minion_generic.lua` | — | Default minion handling |
| 26 | `OUTPOST` | `mode_outpost_generic.lua` | `BOT_MODE_OUTPOST` | Active in OHA (`BOT_MODE_OUTPOST = 26`); hosts Tormentor (`FunLib/aba_tormentor.lua`) alongside Outpost capture |
| 27 | `BOT_CHALLENGE_MODE_ENDGAME` | `mode_bot_challenge_mode_endgame_generic.lua` | — | Engine slot present |
| 28 | `WATCHER` | `mode_watcher_generic.lua` | — | C++ `Think` exists; no `GetDesire` export / Lua constant |
| 29 | `WISDOM_SHRINE` | `mode_wisdom_shrine_generic.lua` | — | Engine mode (`CDOTA_BotMode_WisdomShrine`); NOT script-loaded by Dota 2 (handled via `mode_rune_generic.lua`) |
| 30 | `LOTUS_POOL` | `mode_lotus_pool_generic.lua` | — | Engine mode (`CDOTA_BotMode_LotusPool`); NOT script-loaded by Dota 2 (`ability_lotus_pool` is `PASSIVE` 350u ring; handled via `FunLib/aba_lotus.lua` inside `mode_rune_generic.lua`) |
| 31 | `DEWARD` | `mode_deward_generic.lua` | — | Engine mode (`CDOTA_BotMode_Deward`); no Lua `BOT_MODE_*` constant |

### Mode Slot Gotchas
- **Missing Lua constants for modes 28–31**: Calling `bot:GetActiveMode()` returns numeric `29`, `30`, or `31` even though no `BOT_MODE_WISDOM_SHRINE` / `BOT_MODE_LOTUS_POOL` / `BOT_MODE_DEWARD` globals exist. Guard numeric values (`>= 28`) or provide Lua fallback definitions when writing mode checks.
- **Map objective overrides in OHA**: Because Dota 2 7.42 does not invoke slots 6 (`SIDE_SHOP`), 29 (`WISDOM_SHRINE`), or 30 (`LOTUS_POOL`), `mode_rune_generic.lua` handles Wisdom Shrines and Lotus Pools (via `FunLib/aba_lotus.lua`), while `mode_outpost_generic.lua` (`BOT_MODE_OUTPOST = 26`) handles Tormentor (via `FunLib/aba_tormentor.lua`) alongside Outpost capture.

---

## 3. Vector-Targeted Abilities (`DOTA_UNIT_ORDER_VECTOR_TARGET_POSITION`)

### Why Bot VM Fails Alone
In `CDOTA_Bot_Script`, only two positional/unit cast constructors exist:
- `Action_UseAbilityOnLocation(hAbility, vLocation)` -> `DOTA_UNIT_ORDER_CAST_POSITION` (`5`)
- `Action_UseAbilityOnEntity(hAbility, hUnit)` -> `DOTA_UNIT_ORDER_CAST_TARGET` (`6`)

Neither Bot VM action accepts a second vector endpoint. When a bot casts an ability with `DOTA_ABILITY_BEHAVIOR_VECTOR_TARGETING` from Bot VM alone, `m_vVectorTargetPosition` remains unset/stale.

### Engine Vector Order Contract
In `DOTA_ExecuteOrders`, human clients transmit two paired orders for vector-targeted casts:
1. **`OrderType = 30` (`DOTA_UNIT_ORDER_VECTOR_TARGET_POSITION`)** with `AbilityIndex` and `Position = endPos` (plus `TargetIndex` for unit-target spells).
   - For point-vector abilities (`pangolier_swashbuckle`, `void_spirit_aether_remnant`, `dark_seer_wall_of_replica`, `disruptor_kinetic_fence`, `windrunner_gale_force`, etc.) and most unit-vector abilities (`marci_companion_run`, `tusk_walrus_kick`, `enraged_wildkin_hurricane`), the handler writes `Position` (world endpoint) into the ability's vector-target field.
   - **Important distinction (`muerta_dead_shot`)**: When `TargetIndex` is provided on `OrderType = 30`, `CDOTA_Ability_Muerta_DeadShot` automatically computes `Position - TargetEntity:GetAbsOrigin()` and stores the relative direction vector; if `TargetIndex` is omitted, it writes raw `Position` directly without subtracting `TargetAbsOrigin`. Passing `TargetIndex` whenever the incoming order is `CAST_TARGET` (`6`) keeps both paths correct.
2. **`OrderType = 5` (`CAST_POSITION`)** or **`OrderType = 6` (`CAST_TARGET`)** immediately executes using the vector endpoint just stored.

### How `bots/FretBots/VectorTargeting.lua` Bridges It
- Loaded automatically by `bots/FretBots.lua` and `bots/Buff/Buff.lua` via `VectorTargeting:Initialize()`.
- Registers a single `SetExecuteOrderFilter` callback guarded by `rawget(_G, '__OHA_VECTOR_FILTER_REGISTERED')`.
- **Standard Practice Lobby `GetGameModeEntity() == nil` & `CDOTABaseGameMode::ctor` Freeze Pitfall (CRITICAL, verified in Patch 7.42 `server.dll`)**:
  - Standard `dota` maps do **not** include a `dota_base_game_mode` entity by default (unlike Turbo's `CDOTATurboGameMode` or Workshop custom games), so `GameRules:GetGameModeEntity()` initially returns `nil`. Calling `SpawnEntityFromTableSynchronous('dota_base_game_mode', { targetname = 'oha_dota_base_game_mode' })` binds `CDOTABaseGameMode` to `GameRules->m_hGameModeEntity` (`+0x488`), enabling `SetExecuteOrderFilter` in ordinary Practice/Local lobbies (Note: bot orders arriving through the filter can carry `issuer_player_id_const = -1` alongside a valid bot `unit:GetPlayerOwnerID()`).
  - **HOWEVER**, `CDOTABaseGameMode::CDOTABaseGameMode()` (`0x181761660`) initializes **`m_bBotThinkingEnabled` (`+0x501`) = `0`** and **`m_bTowerBackdoorProtectionEnabled` (`+0x500`) = `0`** (as well as `m_bDefaultRuneSpawnLogic` `+0x5b4 = 0` and `m_bEnableFreeCourierMode` `+0x5b5 = 0`). Once `m_hGameModeEntity` is non-NULL, `CDOTAGamerules::ShouldBotsThink()` (`0x1818b75b1`..`0x1818b7628`) and the tower backdoor enforcers (`0x1818fdfa0`, `0x18190f140`) read `+0x501` and `+0x500` **unconditionally** even in standard Dota modes — immediately freezing every bot on the map and stripping backdoor protection from all towers/barracks/Ancients! (Other custom fields like Glyph/Scan cooldowns, Free Courier, and Pause are gated by `((m_iGameMode - 15) & 0xFFFFFFFB) == 0`, i.e., Custom/Event only.)
  - Whenever `VectorTargeting:Initialize()` spawns `dota_base_game_mode` (or detects a previously spawned OHA base mode across reloads), it **must** immediately restore standard Dota 2 defaults via `SetBotThinkingEnabled(true)`, `SetTowerBackdoorProtectionEnabled(true)`, `SetUseDefaultDOTARuneSpawnLogic(true)`, and `SetFreeCourierModeEnabled(true)` without altering pre-existing mode entities such as Turbo (`CDOTATurboGameMode`) or Workshop custom games.
- **Logging note**: In FretBots mode, `bots/FretBots/Debug.lua` shadows global `print` to a no-op when `isDebug == false` while preserving `Debug.orig_print` (`VectorTargeting:Initialize()` uses `Debug.orig_print or print` so its single startup confirmation remains visible in console logs).
- **Human safety**: Checks `PlayerResource:IsFakeClient(playerID)` on both `unit:GetPlayerOwnerID()` and `issuer_player_id_const`, immediately returning `true` unchanged for real human players.
- **Filter table layout gotcha**: `filterTable.units` keys generated by C++ `ExecuteOrderFilter` are **decimal strings** (`"0"`, `"1"`, ...) rather than Lua 1-based integers (`units["0"] or units[0] or units[1]`).
- **`TargetIndex = 0` requirement on `OrderType = 30`**: In `server.dll`, `Script_ExecuteOrderFromTable` defaults omitted `TargetIndex` to `-1` (`0xFFFFFFFF`), while the `OrderType = 30` (`DOTA_UNIT_ORDER_VECTOR_TARGET_POSITION`) validator allows `TargetIndex == 0` or `1 <= TargetIndex <= 0x3FFF` and rejects `-1` with `Error 7 ("Target entity index is out of range")`. Point-targeted (`CAST_POSITION`) vector orders **must** explicitly pass `TargetIndex = 0`.
- **Synchronous re-entry & `Queue = false`**: Emits `ExecuteOrderFromTable` with `OrderType = 30`, `TargetIndex = targetEnt or 0`, `Position = endPos`, and `Queue = false` right before returning `true` for the original `CAST_POSITION`/`CAST_TARGET` order, protected by a per-`(unitIndex, abilityIndex)` `dispatching` guard. Using `Queue = false` binds `SetVectorTargetPosition` on the ability without stalling queued (`ActionQueue_*`) orders.

### All 7.42 `VECTOR_TARGETING` Abilities Supported
- **Unit-targeted (`UNIT_TARGET | VECTOR_TARGETING`)**: `muerta_dead_shot`, `marci_companion_run`, `brewmaster_fire_pull`, `enraged_wildkin_hurricane`, `tusk_walrus_kick`, `item_muertas_gun`
- **Point-targeted (`POINT | VECTOR_TARGETING`)**: `pangolier_swashbuckle`, `dark_seer_wall_of_replica`, `void_spirit_aether_remnant`, `disruptor_kinetic_fence`, `windrunner_gale_force`, `clinkz_burning_army`, `broodmother_sticky_snare`, `magnataur_greater_shockwave`, `shadow_shaman_serpentine` (`tinker_deploy_turrets` became `POINT | AOE` in 7.42)

---

## 4. `Action_UseAbility` Order-Type Bitmask & Traps

When Bot VM executes `Action_UseAbility(hAbility)`, `server.dll` does **not** blindly send `DOTA_UNIT_ORDER_CAST_NO_TARGET` (`8`). Instead it inspects ability state and `DOTA_ABILITY_BEHAVIOR` 64-bit flags in priority order:

1. **Consumable / eatable flag** -> emits `OrderType = 41` (`DOTA_UNIT_ORDER_CONSUME_ITEM`).
2. **`DOTA_ABILITY_BEHAVIOR_TOGGLE` (`bit 9`, `0x200`)** -> emits `OrderType = 9` (`DOTA_UNIT_ORDER_CAST_TOGGLE`).
3. **`DOTA_ABILITY_BEHAVIOR_AUTOCAST` (`bit 12`, `0x1000`)** (when toggle flag is set) -> emits `OrderType = 20` (`DOTA_UNIT_ORDER_CAST_TOGGLE_AUTO`).
4. **`DOTA_ABILITY_BEHAVIOR_ALT_CASTABLE` (`bit 40`, `0x10000000000`)** -> emits `OrderType = 40` (`DOTA_UNIT_ORDER_CAST_TOGGLE_ALT`) **before** `NO_TARGET` is checked.
5. **`DOTA_ABILITY_BEHAVIOR_NO_TARGET` (`bit 2`, `0x4`)** -> emits `OrderType = 8` (`DOTA_UNIT_ORDER_CAST_NO_TARGET`).

### `ALT_CASTABLE` Pitfall (`NO_TARGET | ALT_CASTABLE`)
- Because `CDOTA_Bot::CastAbilityNoTarget` (`server.dll` `0x182b915ba..0x182b915f2`) tests `bt rax, 0x28` (`DOTA_ABILITY_BEHAVIOR_ALT_CASTABLE`, bit 40) **before** `test al, 0x4` (`DOTA_ABILITY_BEHAVIOR_NO_TARGET`, bit 2) — and unlike `AUTOCAST` (`0x182b915ac`), omits any toggle-flag guard — calling `Action_UseAbility` on any ability bearing **both** flags (statically in KV or dynamically via `GetBehavior()`) unconditionally emits `DOTA_UNIT_ORDER_CAST_TOGGLE_ALT` (`40`) instead of `CAST_NO_TARGET` (`8`).
- **Affected Patch 7.42 abilities**:
  - **Static KV**: `templar_assassin_trap`, `visage_stone_form_self_cast`, `visage_summon_familiars_stone_form`, `courier_go_to_secretshop`.
  - **Dynamic `GetBehavior()` (`visage_summon_familiars`, verified in Patch 7.42 `server.dll` + live headless probe)**: Even though `visage_summon_familiars` KV only lists `NO_TARGET | IMMEDIATE`, `CDOTA_Ability_Visage_SummonFamiliars::GetBehavior()` (`0x181b677e0`) queries `GetSpecialValue("in_formation")`; because Patch 7.42 deprecated all three Visage facets (`visage_faithful_followers`, `visage_sepulchre`, `visage_gold_assumption`), `in_formation` is always `0` and `GetBehavior()` dynamically ORs `0x10000000000` (`ALT_CASTABLE`, returning signed 32-bit overflow `-2147483648` to Bot VM Lua). Consequently, `bot:Action_UseAbility(SummonFamiliars)` only toggles alt-cast state (0 Familiars spawned, 0 mana/CD spent) and **cannot summon Familiars in pure Bot VM** — `hero_visage.lua` must avoid wasting skill points/talents/items/ticks on Familiars in Bot VM.
- Meanwhile, **Bot VM (`CDOTA_Bot_Script`) exposes zero Alt-Cast methods** (`ToggleAltCast`, `SetAltCastState`, `GetAltCastState`, and `ShouldAltCast` exist only on Server VScript's `CDOTABaseAbility`). Consequently, `NO_TARGET | ALT_CASTABLE` abilities cannot be reliably cast directly via `Action_UseAbility` without a Server VScript order rewrite (`SetExecuteOrderFilter`).

### Aghanim's Scepter / Shard Modal Upgrades
- Abilities/upgrades that put the hero into a modal selection wait modifier (`modifier_item_aghanims_scepter_wait_for_upgrade_selected` / `modifier_item_aghanims_shard_wait_for_upgrade_selected`, such as Invoker's 7.41+ Scepter/Shard upgrades) expect a `DOTA_CM_ChooseAghanimUpgrade` client message from Panorama UI.
- **Bot VM has zero client-message UI APIs** to pick a choice, leaving bots stuck holding the wait modifier or wasting gold. Always guard such items out of bot buy lists (`hero_invoker.lua` skips `item_ultimate_scepter` / `item_aghanims_shard`).

---

## 5. Missing Constants & Undocumented Bot VM APIs

### Missing `debug` Stdlib in Bot VM (and Non-Tools Server VScript) (CRITICAL)
Valve's **Bot VM (`CDOTA_Bot_Script`) does NOT load Lua's `debug` standard library** (`_G.debug == nil`), and in non-`-tools` local Practice lobbies **Server VScript also runs with `_G.debug == nil`**.
- Any unguarded `debug.traceback()` or `debug.getinfo()` call (e.g., fallback error paths in `aba_role.ts` / `aba_global_overrides.lua`, or `xpcall` error formatters in `Timers.lua`) immediately throws `attempt to index global 'debug' (a nil value)`.
- In Bot VM, when the engine's `lua_pcall` error reporter fails similarly, the console suppresses the underlying message and logs `[VScript] Script Runtime Error: error in error handling` on every tick until the 10-message limit squelches output.
- In local Practice lobbies (`sv_lan 1` / `-insecure`), `CreateHTTPRequest(...)` also returns `nil` (available only in Workshop Custom Games), so callers like `bots/FretBots/Chat.lua` must nil-check `request`.
- Always guard traceback calls:
```lua
if debug and debug.traceback then print("Stack Trace:", debug.traceback()) end
```

### Missing `ATTRIBUTE_ALL` Constant (CRITICAL)
Bot VM registers only:
```lua
ATTRIBUTE_INVALID   = -1
ATTRIBUTE_STRENGTH  = 0
ATTRIBUTE_AGILITY   = 1
ATTRIBUTE_INTELLECT = 2
```
**`ATTRIBUTE_ALL` does NOT exist in Bot VM Lua.** Universal heroes (`DOTA_ATTRIBUTE_ALL`) return integer **`3`** from `bot:GetPrimaryAttribute()`. Comparing against `ATTRIBUTE_ALL` evaluates `== nil` (`false`). Always check numerically:
```lua
local ATTRIBUTE_ALL = 3
if unit:GetPrimaryAttribute() == ATTRIBUTE_ALL then ... end
```

### Undocumented Bot VM Globals Present at Runtime
- **Handle / Projectile resolution**: `GetBotByHandle(nHandle)`, `GetLinearProjectileByHandle(nHandle)`, `GetUnitPotentialValue(unit, vLoc, fRadius)`
- **Pathing / Avoidance**: `GeneratePath(vStart, vEnd, tAvoidZones, fnDone)`, `AddConditionalAvoidanceZone(vLoc, fRadius, fnActive)`
- **Map / Couriers / Runes**: `GetCourierForPlayer(nPlayerID)`, `COURIER_ACTION_RETURN_STASH_ITEMS`, `GetShrine(nTeam, nIndex)`, `GetOutpost(...)`, `GetShrineCooldown(hShrine)`, `IsShrineHealing(hShrine)`, `GetRuneTimeSinceSeen(nRune)`, `GetAllTrees()`, `GetTimeOfDay()`, `GetWorldBounds()`, `GetGameStateTimeRemaining()`, `RemapVal(...)`
- **Additional `UNIT_LIST_*` & `RUNE_*` constants**: `UNIT_LIST_ALLIED_OTHER`, `UNIT_LIST_ENEMY_OTHER`, `UNIT_LIST_THINKERS`, `RUNE_WATER`, `RUNE_XP`, `RUNE_SHIELD`, `DIFFICULTY_NPX`, `GAME_STATE_PLAYER_DRAFT`, `BOT_MODE_ASSEMBLE_WITH_HUMANS`, `BOT_MODE_OUTPOST` (`26`), `BOT_MODE_RUNE` (`7`), `ABILITY_TARGET_TEAM_BOTH`
- **Callbacks / HTTP / Debug**: `InstallDamageCallback`, `InstallCastCallback`, `InstallCourierDeathCallback`, `InstallRoshanDeathCallback`, `InstallChatCallback`, `CreateLocalHostHTTPRequestBotVM(sUrl)`, `DebugDrawLine`, `DebugDrawText`

### Undocumented `CDOTA_Bot_Script` / Ability Methods
- **Talents**: `bot:GetTalent(nSlot, nLevel)` (returns talent ability handle)
- **Path Actions**: `Action_MovePath(tWaypoints)`, `ActionPush_MovePath(tWaypoints)`, `ActionQueue_MovePath(tWaypoints)`, `ActionPush_Delay(fTime)`, `ActionQueue_Delay(fTime)`, plus `ActionPush_*` / `ActionQueue_*` variants of move/attack/cast/rune/item/drop/tree actions
- **Damage & Regeneration Queries**: `GetHealthRegenPerStr()`, `GetManaRegenPerInt()`, `IsSpeciallyUndeniable()`, `TimeSinceDamagedByHero(hHero)`, `TimeSinceDamagedByPlayer(nID)`, `TimeSinceDamagedByTower()`, `TimeSinceDamagedByCreep()`
- **Ability**: `hAbility:GetCooldown()` (base cooldown; documented scripts only listed `GetCooldownTimeRemaining()`)

---

## 6. `MODIFIER_STATE_COMMAND_RESTRICTED` Bot Freeze & Lifestealer Infest Internals

Verified against Patch 7.42 `server.dll` disassembly **and** live headless Dota 2 probes:

### Engine Call Chain While Infested (`CDOTA_Team::Think` Hard Gate!)
1. **`CDOTA_Ability_Life_Stealer_Infest::OnSpellStart`**:
   - Applies `modifier_life_stealer_infest` to Lifestealer (`bot`) and `modifier_life_stealer_infest_effect` to the host. **No dummy/proxy unit is spawned.**
   - **`CDOTA_Modifier_Life_Stealer_Infest::CheckState` (bitmask `0x208904187`)** sets 10 states on Lifestealer: `ROOTED (0)`, `DISARMED (1)`, `ATTACK_IMMUNE (2)`, `INVISIBLE (7)`, `INVULNERABLE (8)`, `UNSELECTABLE (14)`, **`COMMAND_RESTRICTED (20 / 0x14)`**, `NO_HEALTH_BAR (23)`, `NO_UNIT_COLLISION (27)`, `OUT_OF_GAME (33 / 0x21)`.
   - `OnCreated` unhides `life_stealer_consume` on `bot`, hides `life_stealer_infest` + Q/W/E, and copies the host's `AbsOrigin` onto Lifestealer every tick (auto-destroying if the host dies).
   - **Creep hosts (`(m_nUnitType & 3) == 0`)**: Applies `modifier_life_stealer_infest_creep`, converting the creep and adding a copy of `life_stealer_consume` directly onto the creep.
   - **Scepter enemy-hero hosts (`bot:HasScepter()`)**: Applies `modifier_life_stealer_infest_enemy_hero` with a fixed **4.0s server-side timer** (`infest_duration_enemy = 4`) whose `OnDestroy` automatically removes `modifier_life_stealer_infest` and triggers exit burst — **no Bot VM `Consume` call is needed**.
2. **Critical Engine Gate in `CDOTA_Team::Think` (`0x182c58f81..0x182c58f95`)**:
   - Before invoking `bot->Think()` (`vtable[+0x10]` = `CDOTA_Bot::Think`), `CDOTA_Team::Think` tests **`(hero->m_nUnitState64 >> 0x14) & 1`** (bit 20 = `MODIFIER_STATE_COMMAND_RESTRICTED`, at `[hero + 0xf68]`):
     ```asm
     mov  eax, DWORD PTR [rax + 0xf68]   ; m_nUnitState64
     shr  rax, 0x14                      ; bit 20 = MODIFIER_STATE_COMMAND_RESTRICTED
     test al, 1
     jne  0x182c58f9f                    ; SKIP bot->Think() COMPLETELY!
     call QWORD PTR [rax + 0x10]         ; CDOTA_Bot::Think()
     ```
   - Because `CDOTA_Bot::Think()` is skipped entirely while `MODIFIER_STATE_COMMAND_RESTRICTED` is active:
     - **Zero bot-owned Lua callbacks fire** while infested (`bot_generic.Think`, `AbilityUsageThink`, `ItemUsageThink`, `AbilityLevelUpThink`, `CourierUsageThink`, `BuybackUsageThink`, and every `mode_*_generic.lua` are 100% frozen).
     - **There is no `ActionImmediate_UseAbility` API**: every `Action_UseAbility` / `ActionPush_UseAbility` / `ActionQueue_UseAbility` queues onto `CDOTA_Bot`'s action queue (`0x182bc87f0`), which is ONLY drained inside `CDOTA_Bot::Think()`. Even queuing `bot:Action_UseAbility(botConsume)` from `MinionThink` sits unexecuted until the host dies (firing stale on frame 1 post-exit with `"Ability is hidden"`).
     - **Allied hero hosts**: Another allied bot cannot issue orders to Lifestealer either (`CDOTA_Bot_Script::Action_UseAbility` @ `0x182c034c0` rejects any entity that isn't `GetCurrentBot()` or in `m_vecMinions` via `0x182bbdeb0`). Lifestealer is **permanently trapped until the allied hero dies** (10–15+ minutes in real matches).
     - **Creep hosts are ALSO broken in Bot VM**: Although the creep's own minion controller (`0x182cfba80`) still invokes Lifestealer's `MinionThink(hMinionUnit)`, Lifestealer's `CDOTA_Bot::UpdateMinionList` is frozen by `CDOTA_Team::Think`, so the newly-infested creep is **never added to `Lifestealer->m_vecMinions`**. Every `hMinionUnit:Action_UseAbility(hConsume)` and `hMinionUnit:Action_MoveToLocation(...)` fails `0x182bbdeb0` with:
       `'CDOTA_Bot_Script::Action_UseAbility' called on an entity (...) that isn't the currently running bot or its minions!`
       Trapping Lifestealer for ~45s inside lane creeps or **indefinitely inside neutral creeps** (Lv3 Infest has `creep_max_hp_drain_pct_per_second = 0.0`).
3. **Required Bot-Script Design**:
   - **Never cast Infest on allied heroes or creeps in Bot VM.**
   - **Only cast Infest on enemy heroes with Aghanim's Scepter (`bot:HasScepter()`)**, where `modifier_life_stealer_infest_enemy_hero` guarantees a clean 4.0s server-side auto-exit (disarm + 4 attacks + 2× regen + AoE burst) without needing Bot VM `Consume`.

---

## 7. Bex & Bogg (`npc_dota_hero_bex`, Patch 7.42a) Engine Contracts

Verified directly against Patch 7.42a `pak01_dir.vpk` and `server.dll` (`HeroID = 150`, `HeroOrderID = 128`):

- **`bex_shriek` dynamic `GetBehavior()` flip (`CDOTA_Ability_Bex_Shriek` @ `0x181be0920`)**:
  - Outside `modifier_bex_howling_mass`: KV behavior is `POINT | AOE | DONT_RESUME_MOVEMENT | DONT_RESUME_ATTACK` (NOT `CHANNELLED` — `bot:IsChanneling()` returns `false`!). Must cast with `Action_UseAbilityOnLocation`. Applies `modifier_bex_shriek` (`MODIFIER_STATE_DISARMED` + horizontal motion lock) and swaps with `bex_shriek_stop`. Move orders rotate the cone smoothly at `70 deg/s` via `OnOrder` without cancelling; only `bex_shriek_stop` (or stun/silence) cancels early.
  - Inside `modifier_bex_howling_mass`: `GetBehavior()` dynamically returns `0x02040024` (`NO_TARGET | AOE | DONT_RESUME_MOVEMENT | DONT_RESUME_ATTACK`)! Must cast with `Action_UseAbility(Shriek)` (calling `Action_UseAbilityOnLocation` fails!). Applies `modifier_bex_shriek_radial` (550u 360° AoE) with zero movement/cast restriction.
- **`bex_howling_mass` & `bex_engorge` (`CDOTA_Modifier_Bex_HowlingMass` @ `0x181bd4f70`, `0x181bd3e40`)**:
  - `modifier_bex_howling_mass` sets `CheckState` bitmask `0x00000008_08000002`: `MODIFIER_STATE_DISARMED` (bit 1), `MODIFIER_STATE_NO_UNIT_COLLISION` (bit 27), and `MODIFIER_STATE_FLYING_FOR_PATHING_PURPOSES_ONLY` (bit 35). Because Bex is disarmed, `mode_attack_generic.lua` must move directly on top of targets (`Action_MoveToLocation`) rather than calling `Action_AttackUnit`.
  - Swallowed enemies carry **`modifier_bex_engorge_victim`** (runtime C++ name — tooltip strings mistakenly reference `modifier_bex_howling_mass_victim`), while Bex carries **`modifier_bex_engorge`**. Moving `> 425` units in `0.05s` (`break_distance = 425`) ejects victims early — **never cast Blink Dagger while `modifier_bex_engorge` is active**.
- **`bex_eldritch_grasp` cast filter (`0x181be0c80`)**:
  - Rejects couriers (`#dota_hud_error_cant_cast_on_courier`) and units already carrying `modifier_bex_eldritch_grasp` (`dota_hud_error_eldritch_grasp_already_applied`). Instant `0.0s` cast point; valid anchors include self, allied heroes, allied towers, `npc_dota_bex_cosmic_horror`, `npc_dota_bex_cosmic_horror_lesser`, and `npc_dota_bex_tendril`.
- **`bex_madness` stack tracking (`CDOTA_Modifier_Bex_Madness_Tracker` @ `0x181bd7030`)**:
  - Accumulated Madness (`1..99`) is readable via `unit:GetModifierStackCount(unit:GetModifierByName('modifier_bex_madness_tracker'))`; triggered forced friendly-fire state (`2.5s`, `+1.0s` Lv25 left talent) is `modifier_bex_madness_debuff` (strong-dispellable only).
