# Dota 2 Bot Architecture Guide

This document is the single source of truth for understanding, maintaining, and updating the dota2bot-OpenHyperAI codebase. It is designed so that a developer (or AI assistant) can quickly make targeted updates without re-scanning the entire repository.

Last verified against: **Patch 7.41a** (March 2026)

---

## Table of Contents

1. [Directory Structure](#1-directory-structure)
2. [Naming Conventions](#2-naming-conventions)
3. [Hero Bot Files](#3-hero-bot-files)
4. [Skill / Ability System](#4-skill--ability-system)
5. [Item System](#5-item-system)
6. [Neutral Item System](#6-neutral-item-system)
7. [Item Active-Use System](#7-item-active-use-system)
8. [Bot Behavior Modes](#8-bot-behavior-modes)
9. [FretBots (Enhanced Difficulty)](#9-fretbots-enhanced-difficulty)
10. [Customization System](#10-customization-system)
11. [Patch Update Checklist](#11-patch-update-checklist)
12. [External Data Sources](#12-external-data-sources)
13. [Common Pitfalls](#13-common-pitfalls)

---

## 1. Directory Structure

```
vscripts/
├── bots/                              # Main bot logic (Workshop folder 3246316298)
│   ├── bot_generic.lua                # Bot initialization entry point
│   ├── hero_selection.lua             # Hero picking/banning logic
│   ├── item_purchase_generic.lua      # Item purchasing state machine
│   ├── ability_item_usage_generic.lua # Ability casting + item active-use logic (~8000 lines)
│   ├── mode_*_generic.lua             # Behavior modes (laning, farm, push, retreat, etc.)
│   │
│   ├── BotLib/                        # all hero-specific files (one per hero)
│   │   ├── hero_abaddon.lua
│   │   ├── hero_axe.lua
│   │   └── ... (hero_[internal_name].lua)
│   │
│   ├── FunLib/                        # Core utility libraries
│   │   ├── jmz_func.lua              # Main aggregator (loads all sub-libraries as J.*)
│   │   ├── aba_item.lua              # Item lists, components, sell/buy logic
│   │   ├── aba_skill.lua             # Ability slot reading, skill build system
│   │   ├── aba_role.lua              # Role/position assignment (pos 1-5)
│   │   ├── aba_hero_roles_map.lua    # Hero role scores (carry/support/initiator/etc.)
│   │   ├── aba_site.lua              # Map positioning, farm timing, location logic
│   │   ├── spell_list.lua            # Ability weight database (all heroes)
│   │   ├── spell_prob_list.lua       # Ability probability weights
│   │   ├── advanced_item_strategy.lua # Fallback item builds by position
│   │   ├── aba_chat.lua              # Chatbot + item/hero name localization
│   │   ├── aba_minion.lua            # Minion/summon control
│   │   ├── aba_special_units.lua     # Special unit interactions
│   │   ├── morphling_utility.lua     # Morphling replicate helper
│   │   └── rubick_hero/              # Rubick spell-steal hero-specific logic
│   │       ├── beastmaster.lua
│   │       └── ...
│   │
│   ├── Buff/                          # Buff mode (enhanced neutral items)
│   │   └── NeutralItems.lua           # Neutral item tier lists + distribution logic
│   │
│   ├── FretBots/                      # Enhanced difficulty mode
│   │   ├── SettingsDefault.lua        # Default difficulty settings
│   │   ├── SettingsNeutralItemTable.lua # Neutral item configs with role weights
│   │   ├── HeroNames.lua             # Hero name localizations (en/zh/ru/ja)
│   │   ├── NeutralItems.lua          # Neutral item distribution timing/logic
│   │   └── matchups_data.lua         # Hero matchup database
│   │
│   ├── Customize/                     # User customization
│   │   ├── general.lua               # Global settings (bans, picks, difficulty)
│   │   └── hero/                     # Per-hero overrides
│   │       └── viper.lua             # Example
│   │
│   └── ts_libs/                       # TypeScript-generated constants
│       └── dota/heroes.lua           # HeroName enum
│
├── typescript/                        # TypeScript source (compiles to Lua)
├── game/                              # Valve default setup + permanent customization
└── docs/                              # Developer documentation (this file)
```

---

## 2. Naming Conventions

| Element          | Format                          | Example                              |
|------------------|---------------------------------|--------------------------------------|
| Hero internal    | `npc_dota_hero_[name]`          | `npc_dota_hero_crystal_maiden`       |
| Hero file        | `hero_[name].lua`               | `hero_crystal_maiden.lua`            |
| Ability          | `[hero]_[ability]`              | `crystal_maiden_crystal_nova`        |
| Item             | `item_[name]`                   | `item_black_king_bar`                |
| Modifier         | `modifier_[source]_[name]`      | `modifier_item_blink_dagger_cd`      |
| Talent           | `special_bonus_[type]_[value]`  | `special_bonus_hp_250`               |
| Position         | `pos_[1-5]`                     | `pos_1` (carry), `pos_5` (hard sup)  |

**Important:** These names are set by Valve and can change between patches. Always verify against [d2vpkr](https://github.com/dotabuff/d2vpkr) or in-game.

---

## 3. Hero Bot Files

Each file in `BotLib/hero_[name].lua` follows this exact structure:

```lua
-- 1. IMPORTS
local J = require(GetScriptDirectory()..'/FunLib/jmz_func')
local sAbilityList = J.Skill.GetAbilityList(bot)   -- Dynamic slot reading

-- 2. TALENT BUILD
local tTalentTreeList = {
    ['t25'] = {0, 10},   -- 0=left talent, 10=right talent
    ['t20'] = {10, 0},
    ['t15'] = {0, 10},
    ['t10'] = {10, 0},
}

-- 3. ABILITY BUILD ORDER
local tAllAbilityBuildList = {
    {1,2,1,2,1,6,1,2,2,2,6,3,3,3,6},  -- Indices into sAbilityList
}
-- 1-5 = regular abilities (filtered, no innates), 6 = ultimate (always)

-- 4. ITEM BUILDS BY POSITION
sRoleItemsBuyList['pos_1'] = { "item_tango", "item_phase_boots", ... }
sRoleItemsBuyList['pos_2'] = { ... }
-- ... pos_3 through pos_5

-- 5. SELL LIST
X['sSellList'] = { "item_quelling_blade", ... }

-- 6. ABILITY REFERENCES
local abilityQ = bot:GetAbilityByName('hero_ability_q')
-- or: local abilityQ = bot:GetAbilityByName(sAbilityList[1])

-- 7. SKILLS COMPLEMENT (ability casting logic)
function X.SkillsComplement()
    -- Priority-ordered ability usage
end

-- 8. CONSIDER FUNCTIONS (one per ability)
function X.ConsiderQ()
    return desire, target
end
```

### Key Rules

- **`tAllAbilityBuildList` indices are NOT slot numbers.** They index into the filtered `sAbilityList` built by `aba_skill.lua`. Index 1 = first non-innate ability, 6 = ultimate.
- **If an ability becomes innate** (non-learnable) in a patch, it is filtered out of `sAbilityList` and all higher indices shift down. The build order MUST be updated.
- **Use `sAbilityList[N]` for ability references** when possible (resilient to renames). Only use hardcoded `GetAbilityByName('hero_ability_name')` when you need to check specific modifiers or special logic.
- **When unsure about an ability name after a rename**, chain fallbacks:
  ```lua
  local ability = bot:GetAbilityByName('new_name')
                  or bot:GetAbilityByName('old_name')
                  or (sAbilityList[N] and bot:GetAbilityByName(sAbilityList[N]))
  ```

---

## 4. Skill / Ability System

**Core file:** `FunLib/aba_skill.lua`

### GetAbilityList(bot) -- Dynamic Slot Reader

1. Iterates slots 0-10 via `bot:GetAbilityInSlot(slot)`
2. Filters out:
   - `generic_hidden` (placeholder slots) -- except inserts as placeholder if not slot 0
   - Abilities with `DOTA_ABILITY_BEHAVIOR_NOT_LEARNABLE` AND `IsHidden()` (innates)
   - Talent abilities (slots 10+)
3. Places ultimate abilities at index **6** in the returned `sAbilityList`
4. Regular abilities get sequential indices 1, 2, 3, ...

### GetSkillList() -- Build Order Resolver

Takes `sAbilityList` + `nAbilityBuildList` (the `{1,2,1,...}` array) and produces the final skill-up sequence. References `sAbilityList[nAbilityBuildList[i]]` to get the actual ability name.

### Implications for Patch Updates

- If an ability **moves from learnable to innate**: the ability disappears from `sAbilityList`, indices shift, and the build order breaks. You must update `tAllAbilityBuildList` to only reference existing indices.
- If an ability is **renamed**: `GetAbilityByName('old_name')` returns nil. Update all references.
- If an ability's **targeting type changes** (e.g., unit-target to point-target): Update the `Action_UseAbilityOnEntity` / `Action_UseAbilityOnLocation` calls.

### Modifier files

- `FunLib/spell_list.lua` -- Ability weight database keyed by `npc_dota_hero_[name]`. Used for generic ability evaluation.
- `FunLib/spell_prob_list.lua` -- Probability weights for ability casting decisions.
- `FunLib/rubick_hero/[hero].lua` -- Rubick spell-steal logic per hero. Must be updated if ability names change.

---

## 5. Item System

**Core file:** `FunLib/aba_item.lua` (~830 lines)

### Item Lists (order of importance)

| List Name        | Purpose                                    | Line Range |
|------------------|--------------------------------------------|------------|
| `sBasicItems`    | Basic shop components (branches, boots...) | ~150-197   |
| `sSeniorItems`   | Mid-tier items (blink, arcane boots...)    | ~199-234   |
| `sTopItems`      | All finished items the bot can buy         | ~236-320   |
| `sSellList`      | Item pairs: "if you buy X, sell Y"         | ~391-450   |
| `sNeedDebugItemList` | Items that need special use-logic      | ~18-155    |
| `sNotSellItemList` | Items the bot should never sell           | ~486-530   |
| `tEarlyItem`     | Early-game consumables/stat items          | ~322-345   |

### Item Component System

Each item has a component definition:
```lua
Item['item_bfury'] = GetItemComponents('item_bfury')[1]
```

- `GetItemComponents()` is a **Valve API** that returns the current game's recipe.
- **Use this for all upgrade items.** It auto-updates when the game client patches.
- Only hardcode component arrays when the API returns wrong data (rare): `item_phase_boots`, `item_power_treads`, `item_ultimate_scepter`.
- **NEVER** hardcode component arrays for basic shop items (items with no sub-components like `item_splintmail`, `item_shawl`). They are leaf nodes.

### Item Purchase Flow

`item_purchase_generic.lua`:
1. Loads hero's `sBuyList` from the BotLib file
2. Processes in reverse order (highest priority first)
3. Checks if the bot already owns the item
4. Breaks items into components via the component definitions
5. Purchases components from the correct shop (main/secret/side)
6. Auto-sells items from `sSellList` when inventory is full

### Self-Defined Items ("Outfits")

Some heroes use virtual item names like `item_sven_outfit` that map to real items via `tDefineItemRealName` (~line 842+). These represent early-game item bundles.

---

## 6. Neutral Item System

Neutral items are handled by **two separate systems** depending on the game mode.

### Buff Mode (`Buff/NeutralItems.lua`)

- Defines `Tier1NeutralItems` through `Tier5NeutralItems` arrays
- Items are distributed to bots based on game time
- Simple random selection from the tier pool
- Includes enhancement items (enchantments) per tier

### FretBots Mode (`FretBots/SettingsNeutralItemTable.lua` + `FretBots/NeutralItems.lua`)

- More sophisticated role-aware item distribution
- Each item has: `name`, `tier`, `ranged` weight, `melee` weight, `roles` array `{pos1,pos2,pos3,pos4,pos5}`
- `GetBotDesireForItem()` scores items based on attack type + role + tier
- Timing system with difficulty scaling and variance

### Updating Neutral Items

When Valve rotates the neutral item pool:
1. Check `https://raw.githubusercontent.com/dotabuff/d2vpkr/master/dota/scripts/npc/neutral_items.txt` for the current tier lists
2. Update both `Buff/NeutralItems.lua` and `FretBots/SettingsNeutralItemTable.lua`
3. Comment out removed items (keep for reference), add new ones
4. Items that moved tiers: remove from old tier, add to new tier
5. For FretBots, assign sensible role weights based on item type:
   - Physical damage: `roles={3,3,1,0,0}` (carry/mid)
   - Magic/support: `roles={1,1,1,3,3}` (support)
   - Tank: `roles={1,1,3,1,1}` (offlane)
   - Universal: `roles={1,1,1,1,1}`

---

## 7. Item Active-Use System

**Core file:** `ability_item_usage_generic.lua` (~8000 lines)

Every item with an active ability has a `ConsiderItemDesire` function:

```lua
X.ConsiderItemDesire["item_name"] = function(hItem)
    -- Return: desire, target, castType, motive
    -- desire: BOT_ACTION_DESIRE_NONE / _MODERATE / _HIGH
    -- castType: 'unit' | 'ground' | 'none' (self-cast)
    return BOT_ACTION_DESIRE_NONE
end
```

### Adding a New Active Item

1. Find a similar existing item as a template
2. Add the function near similar items in the file
3. Common patterns:
   - **Self-cast buff** (BKB, Mask of Madness): `sCastType = 'none'`, check combat conditions
   - **Unit-target ally** (Glimmer Cape, Mekansm): iterate `hAllyList`, check HP/danger
   - **Unit-target enemy** (Orchid, Abyssal): check `botTarget` validity and range
   - **Ground-target AoE** (Pipe, Shiva's): check enemy count in range
   - **Urn-like** (heal or damage): check charges, target ally for heal / enemy for damage

### Helper Functions Used

- `J.GetNearbyHeroes(bot, range, isEnemy, mode)` -- Get heroes in range
- `J.IsValid(unit)` / `J.IsValidHero(unit)` -- Validity checks
- `J.IsInRange(unit1, unit2, range)` -- Distance check
- `J.CanCastOnNonMagicImmune(unit)` / `J.CanCastOnMagicImmune(unit)` -- Immunity checks
- `J.IsRetreating(bot)` / `J.IsGoingOnSomeone(bot)` -- Behavior checks
- `J.GetHP(unit)` / `J.GetMP(unit)` -- Health/mana percentage (0-1)
- `J.IsDisabled(unit)` -- Stun/root/silence check
- `bot:HasModifier('modifier_name')` -- Buff/debuff check

---

## 8. Bot Behavior Modes

Located in `mode_*_generic.lua` files:

| File                         | Purpose                        |
|------------------------------|--------------------------------|
| `mode_laning_generic.lua`    | Early laning, last-hitting     |
| `mode_farm_generic.lua`      | Jungle/creep farming           |
| `mode_roam_generic.lua`      | Solo ganking                   |
| `mode_team_roam_generic.lua` | Group ganking                  |
| `mode_attack_generic.lua`    | General attacking              |
| `mode_retreat_generic.lua`   | Defensive retreat              |
| `mode_defend_tower_*.lua`    | Tower defense (top/mid/bot)    |
| `mode_push_tower_*.lua`      | Tower pushing                  |
| `mode_roshan_generic.lua`    | Roshan hunt                    |
| `mode_rune_generic.lua`      | Rune pickup                    |
| `mode_ward_generic.lua`      | Ward placement                 |
| `mode_outpost_generic.lua`   | Outpost control                |
| `mode_assemble_with_humans_generic.lua` | Tormentor (moved from `mode_side_shop_generic.lua`, which the game no longer evaluates; `J.IsDoingTormentor` checks `BOT_MODE_ASSEMBLE_WITH_HUMANS`) |
| `mode_item_generic.lua`      | Disables item pick-up mode for Meepo clones / Tempest Double only |
| `mode_side_shop_generic.lua` | Stub (returns 0)               |

These files generally don't need updating for item/ability patches, only for game mechanic changes (e.g., timing changes, map changes).

### Defend desire: base-threat priority

Defend desire lives in `typescript/bots/FunLib/aba_defend.ts` (`GetDefendDesireHelper`).

- **Base-threat priority (#176).** The base panic (2+ enemy heroes on our high ground, or an enemy hero within 2200 of the Ancient with no defender there, for the closest support) is evaluated before every dampener. While it is active, the bot on the threatened lane skips the close-enemy cap, the team-push exit, the last-seen-enemy bail-out, the building gates and the recently-hit cut, and the panic floor (0.94-0.96) is applied last. No panic for a bot below `BASE_PANIC_MIN_HP` (0.3, the retreat mode's low-HP threshold) or when the enemy heroes there outnumber all our living heroes by `BASE_PANIC_OUTNUMBERED` (2); then the normal dampeners apply and retreat mode decides. A bot that dropped below 0.3 rejoins only at `BASE_PANIC_REJOIN_HP` (0.45), so it doesn't flip between retreating and diving back in. During a base threat, the DefendThink leash pulls a bot back to the Ancient only when no enemy hero is within `BASE_PANIC_LEASH_FREE_RADIUS` (900) of it; a bot already fighting keeps fighting where it is. The panic is recomputed every call, so normal defend behavior returns when the enemies leave (the `baseThreatUntil` Ancient leash expires after `BASE_THREAT_HOLD`, 4 s).

### Push desire: lane choice and the vs-human group cap

Push desire lives in `typescript/bots/FunLib/aba_push.ts` (`GetPushDesireHelper`); the constants are at the top of that file.

- **One team decision.** `TeamPush` in `aba_push.ts` holds the lane, the member bots, the phase (`gather`, `go`, `finish`) and the start time. Only `StartTeamPush` creates it and only `UpdateTeamPush` changes or ends it, with one of six reasons: `outmatched`, `base`, `human`, `stuck`, `late`, `ping over`. The comment above the type lists which long-running state wins. Against flip-flops: starting needs more HP, heroes and strength than going on; being too weak must last `PUSH_DOUBT_TIME` (2 s) and can't end a push younger than `PUSH_MIN_TIME` (6 s); after an end no group push starts for `PUSH_REST_TIME` (40 s; 15 s when far ahead), which also gives the lanes time to be farmed. `stuck` means no progress (`GetPushProgress`: lane buildings, tier 4 towers, Ancient health) for `PUSH_STUCK_TIME` (120 s). After `outmatched`, the members with enemies next to them retreat together for `PUSH_FALL_BACK_TIME` (6 s, `J.IsFallingBack`, read by the retreat mode at 0.95, above every push desire). `base` means 2+ enemy heroes near our Ancient, or `J.Utils.IsOurAncientUnderAttack()`: it can be hit and an enemy hero or 4+ creeps are next to it. The defend mode uses the same check to stop ignoring the base while the team pushes. Define a global `LabPrint(line)` to log every start, phase change and end as `[P]time,team,event,phase,lane,members`; nothing is printed otherwise.
- **Who pushes.** When the enemy team has no humans, from `GATHER_START_TIME` (10 min) on only the team decision makes pushes: `GATHER_SIZE` (4) bots, carry last, meet `GATHER_WAIT_OFFSET` (1300) behind the wave, go when enough are there for the enemies who may show up, and give up after `PUSH_GATHER_TIME` (45 s). With equal heroes alive, a lane past its first tower needs `GATHER_MIN_NETWORTH` (0.9) of the enemy net worth, and the tier 4 towers `GATHER_MIN_NETWORTH_BASE` (1.1). The others farm; with nothing to do they stay behind the wave of their own lane. All 5 go for the base in the late game or with `Force_Group_Push_Level`. With enemy humans this starts at `PUSH_CAP_END_TIME` (35 min, Turbo 22); before that there is no gathering: bots start as before, 3 on one lane become a push, and the group cap below decides its size.
- **Hold.** Members keep `GROUP_DESIRE` (0.7), or `GROUP_FIGHT_DESIRE` (0.4) while an enemy hero is close, so attack and retreat modes can take over for the fight. They stay members during it. Meepo clones and Tempest Doubles share their hero's player id, so they follow the push only with enough HP of their own and within `GROUP_LEASH` (4000).
- **Finish (#137, #159, #180).** `GetFinishLane` compares the healthy bots of the team with the living enemies, plus those who respawn before we arrive. With `FINISH_MARGIN` (2) more heroes, one less with `PUSH_AHEAD_NETWORTH` (1.2) times their net worth, or none with mega creeps or a hittable Ancient, one lane gets `FINISH_DESIRE` (0.92). Only a base race we would lose (`IsLosingBaseRace`) or a human's call stops it, or being stuck with `FINISH_STUCK_ENEMIES` (3) or more enemies alive; when the enemies return it becomes a normal push. A bot without an ally or a wave waits below the high ground while an enemy may be back within `FINISH_CLIMB_MARGIN` (15 s). Respawn times are not readable for enemies, so they are estimated from the level.
- **Commitment.** Other modes read the decision through `J.IsCommittedToPush(bot)` (member) and `J.IsFinishingGame(bot)`. Farm, runes, outposts, wards, secret shop, Roshan, Tormentor, roam, T1/T2 defence, the idle relocation and TP scrolls that leave the push check it. A new mode that can pull a bot away should check it too. Retreat, dodging and nearby fights don't.
- **Pings.** A human ping on an enemy building calls the bots within `PING_PUSH_RANGE` (6000) for `PING_PUSH_TIME` (30 s) at `PING_PUSH_DESIRE` (0.9), or `GROUP_FIGHT_DESIRE` in a fight. Each ping counts once and danger pings never start a push. A ping is dropped when its push can't start or ends `outmatched` or `base`; ping again to retry.
- **Backdoor protection.** Only `modifier_backdoor_protection_active` counts as protected (`HasBackdoorProtect`). Protected buildings are the last choice of target, not a reason to leave.
- **Orders.** `GetPushDesireHelper` gives no orders; attacks belong in `PushThink`.
- **Lane choice (#114, #164).** `WhichLaneToPush` is team-wide and cached for `PUSH_LANE_CACHE_TTL` (1 s). The group bonuses (Aegis, networth, level, hero-count lead) apply only on that lane. An early/mid-game core also gets them on its own assigned lane when the enemy wave there is within `LANE_WAVE_DEEP_RATIO` (0.4) of the Ancient-to-Ancient distance on our side and no enemy hero is seen within `LANE_WAVE_CLEAR_RADIUS` (1600). Every other lane gets the low fallback (mid `VeryLow`, side lanes 0.02).
- **Group cap vs humans (#114).** Applies only when the enemy team has `PUSH_CAP_MIN_HUMANS`..`PUSH_CAP_MAX_HUMANS` (1-2) humans: all-bot games and 3+ human stacks are unchanged. Window: from `StartToPushTime` (16 min, measured on the doubled Turbo clock, so 8 real minutes in Turbo, where the earlier "no pushes vs humans" hold ends) to `PUSH_CAP_END_TIME` (35 min) / `PUSH_CAP_END_TIME_TURBO` (22 min), real game time. Once `PUSH_CAP_MAX_OTHER_BOTS` (3) other allied bots are in that lane's push mode, the bot's max push desire for it drops to `PUSH_CAP_DESIRE` (0.25). A bot already pushing the lane counts only pushers with a lower player id, so a 4+ group sheds the extra bots instead of all leaving at once. No cap when we have 1+ more heroes alive, the lane's enemy T3 is down, or both enemy T4s are down. Pushing bots per lane are shared through a 0.5 s team cache.
- **Enemy glyph.** Glyph is not treated as backdoor protection (`HasBackdoorProtect` ignores it). While a building within `GLYPH_NEAR_RADIUS` (1600) of a pushing bot is glyphed, `HoldForGlyph` in `PushThink` keeps the bot there: it attacks enemy heroes when we are stronger (under tower fire only to finish one off), clears creeps it can hit from outside tower range, and otherwise waits on the lane `GLYPH_HOLD_DISTANCE` (950) from the towers. It does not apply below `GLYPH_HOLD_MIN_HP` (0.3) or when outnumbered nearby. The team push lane is kept until the glyph ends. `J.IsHoldingForGlyph(bot)` is true meanwhile (only in push or team roam mode) and blocks TP scrolls, the idle-bot relocation, the core's stray-creep target in team roam, and T1/T2 defend desire; high ground, base threats and human defend pings still win.

---

## 9. FretBots (Enhanced Difficulty)

FretBots mode gives bots unfair advantages (extra gold, XP, stats) for challenging gameplay.

Key files:
- `FretBots/SettingsDefault.lua` -- Bonus values (gold, XP multipliers)
- `FretBots/HeroNames.lua` -- Hero name localizations for chat
- `FretBots/matchups_data.lua` -- Hero matchup database (14876 lines)
- `FretBots/NeutralItems.lua` -- Item distribution with timing/difficulty scaling

---

## 10. Customization System

### General Settings (`Customize/general.lua`)
```lua
Customize = {
    Enable = true,
    Localization = "en",
    Ban = {},
    Radiant_Heros = {'Random', 'Random', 'Random', 'Random', 'Random'},
    Dire_Heros = {'Random', 'Random', 'Random', 'Random', 'Random'},
    Allow_Repeated_Heroes = false,
}
```

### Per-Hero Overrides (`Customize/hero/[name].lua`)
```lua
return {
    Enable = true,
    AbilityUpgrade = {1,2,1,2,1,6,...},  -- Custom skill build
    Talent = {t10={0,10}, ...},           -- Custom talents
    PurchaseList = {"item_...", ...},      -- Custom item build
    SellList = {"item_...", ...},          -- Custom sell list
}
```

Loaded by `J.SetUserHeroInit()` in each hero file. Permanent customization goes in `game/Customize/` to survive workshop updates.

`FunLib/custom_loader.lua` loads `game/Customize/general` first and falls back to `bots/Customize/general` only when that file is missing or fails to load. So once `vscripts/game/Customize/general.lua` exists (the Windows installer creates it), edits to `bots/Customize/general.lua` have no effect. `hero_selection.lua` prints a `[WARN]` for `Radiant_Heros` / `Dire_Heros` entries that are not supported hero internal names, and for customized picks it has to replace (banned, repeated, or over the weak-hero cap).

---

## 11. Patch Update Checklist

When a new Dota 2 patch drops, follow these steps in order:

### Step 1: Gather Data (parallel)

- [ ] Fetch patch notes from `https://www.dota2.com/patches/X.XX`
- [ ] Fetch current shop items from `https://raw.githubusercontent.com/dotabuff/d2vpkr/master/dota/scripts/shops.txt`
- [ ] Fetch current neutral items from `https://raw.githubusercontent.com/dotabuff/d2vpkr/master/dota/scripts/npc/neutral_items.txt`
- [ ] Cross-check ability/item names against **Liquipedia** (`https://liquipedia.net/dota2/HERO_NAME`) -- patch note summaries can be inaccurate about exact internal names

### Step 2: Update Shop Items (`FunLib/aba_item.lua`)

- [ ] `sBasicItems` list: Add new basic components
- [ ] `sSeniorItems` list: Add/remove mid-tier items
- [ ] `sTopItems` list: Add all new purchasable items
- [ ] Component definitions: Add `GetItemComponents('item_name')[1]` for new upgrade items
- [ ] `sSellList`: Add sell-pair entries for new components replacing old ones
- [ ] Comment out (don't delete) removed items with `-- removed from game` note

### Step 3: Update Hero Item Builds (`BotLib/hero_*.lua`)

- [ ] `grep` for removed item names across all BotLib files
- [ ] Replace with appropriate alternatives based on hero role
- [ ] Add new items to suitable hero builds

### Step 4: Handle Ability Changes

- [ ] **Renames**: `grep` for old `GetAbilityByName('old_name')` calls, update to new names
- [ ] **Replaced abilities**: Rewrite casting logic if targeting changed
- [ ] **Innate transitions**: If a previously-learnable ability became innate:
  - Update `tAllAbilityBuildList` (remove references to the now-missing index)
  - Add nil guards for the ability variable
  - Comment out the Consider function for that ability
- [ ] Update `spell_list.lua`, `spell_prob_list.lua`, `rubick_hero/*.lua`
- [ ] **Always verify against Liquipedia** -- patch note summaries can be wrong

### Step 5: Add Item Active-Use Logic (`ability_item_usage_generic.lua`)

- [ ] For each new item with an ACTIVE ability, add a `ConsiderItemDesire` function
- [ ] Check Liquipedia for targeting type (unit/ground/self-cast)
- [ ] Copy a similar existing item as a template
- [ ] Passive-only items don't need logic here

### Step 6: Update Neutral Items

- [ ] `Buff/NeutralItems.lua`: Update all 5 tier arrays
- [ ] `FretBots/SettingsNeutralItemTable.lua`: Update with role weights
- [ ] Add `ConsiderItemDesire` for new neutral items with active abilities
- [ ] Comment out removed neutrals, add new ones, move items between tiers

### Step 7: Update Support Files

- [ ] `FunLib/advanced_item_strategy.lua`: Replace removed items in fallback builds
- [ ] `FunLib/aba_site.lua`: Update `HasItem()` checks for removed items
- [ ] `FretBots/HeroNames.lua`: Add new heroes (if any)
- [ ] `FunLib/aba_hero_roles_map.lua`: Add role scores for new heroes

### Step 8: New Heroes (if any)

- [ ] Create `BotLib/hero_[name].lua` following existing hero file template
- [ ] Add to `FretBots/HeroNames.lua`
- [ ] Add to `FunLib/aba_hero_roles_map.lua`
- [ ] Add abilities to `spell_list.lua`

---

## 12. External Data Sources

| Source | URL | Purpose |
|--------|-----|---------|
| **d2vpkr shops.txt** | `https://raw.githubusercontent.com/dotabuff/d2vpkr/master/dota/scripts/shops.txt` | Authoritative item internal names |
| **d2vpkr neutral_items.txt** | `https://raw.githubusercontent.com/dotabuff/d2vpkr/master/dota/scripts/npc/neutral_items.txt` | Current neutral item pool by tier |
| **d2vpkr npc_heroes.txt** | `https://raw.githubusercontent.com/dotabuff/d2vpkr/master/dota/scripts/npc/npc_heroes.txt` | Hero ability slot definitions |
| **Liquipedia** | `https://liquipedia.net/dota2/HERO_NAME` | Ability details, targeting, descriptions |
| **Official patch notes** | `https://www.dota2.com/patches/X.XX` | Patch change summary |
| **Valve Bot API docs** | `https://docs.moddota.com/lua_bots/` | Bot scripting API reference |

### Trust Hierarchy

1. **d2vpkr** (extracted game data) > **Liquipedia** (community-maintained) > **patch notes** (summaries, can have errors)
2. **Always verify ability names** before editing code. Patch note summaries (even AI-generated ones) can be wrong about whether an ability is innate vs. learnable, or about exact internal names.
3. When in doubt, use **dynamic `sAbilityList[N]` references** instead of hardcoded ability names.

---

## 13. TypeScript to Lua (TSTL) Relationship

Some Lua files in `bots/FunLib/` are **generated from TypeScript** via TSTL. When editing these files, you **MUST also update the TypeScript source** or changes will be overwritten on next build.

### TS-Generated Files (edit the `.ts` source, not the `.lua` output)

| Generated Lua File | TypeScript Source |
|---------------------|-------------------|
| `FunLib/aba_site.lua` | `typescript/bots/FunLib/aba_site.ts` |
| `FunLib/utils.lua` | `typescript/bots/FunLib/utils.ts` |
| `FunLib/advanced_item_strategy.lua` | `typescript/bots/FunLib/advanced_item_strategy.ts` |
| `FunLib/aba_push.lua` | `typescript/bots/FunLib/aba_push.ts` |
| `FunLib/aba_defend.lua` | `typescript/bots/FunLib/aba_defend.ts` |
| `FunLib/global_cache.lua` | `typescript/bots/FunLib/global_cache.ts` |
| `FunLib/aba_role.lua` | `typescript/bots/FunLib/aba_role.ts` |
| `FunLib/aba_hero_roles_map.lua` | `typescript/bots/FunLib/aba_hero_roles_map.ts` |
| `FunLib/spell_prob_list.lua` | `typescript/bots/FunLib/spell_prob_list.ts` |
| `FunLib/aba_buff.lua` | `typescript/bots/FunLib/aba_buff.ts` |
| `Customize/general.lua` | `typescript/bots/Customize/general.ts` |
| `ts_libs/dota/heroes.lua` | `typescript/bots/ts_libs/dota/heroes.ts` |

### Pure Lua Files (edit directly)

These files have NO TypeScript source -- edit the Lua directly:
- `FunLib/jmz_func.lua` (core functions, hand-written Lua)
- `FunLib/aba_item.lua` (item definitions)
- `FunLib/aba_skill.lua` (skill system)
- `FunLib/spell_list.lua` (ability weights)
- `FunLib/aba_chat.lua` (chatbot)
- `ability_item_usage_generic.lua` (item active-use logic)
- `item_purchase_generic.lua` (purchase logic)
- All `BotLib/hero_*.lua` files
- All `Buff/*.lua` files
- All `FretBots/*.lua` files (except those with `.ts` counterparts)

### How to Check

If unsure whether a Lua file is TS-generated, look for the TSTL marker pattern at the top:
```lua
-- Generated by TSTL
```
Or check if a corresponding `.ts` file exists in `typescript/bots/` at the same relative path.

### jmz_func.d.ts

`typescript/bots/FunLib/jmz_func.d.ts` is a **type declaration file** for the hand-written `jmz_func.lua`. It provides TypeScript type information but does NOT generate any Lua. If you add new functions to `jmz_func.lua` that TS files need to call, add declarations here.

---

## 14. Common Pitfalls

### 1. Hardcoding component arrays for basic items
**Wrong:** `Item['item_splintmail'] = { 'item_chainmail', 'item_blades_of_attack' }`
**Right:** Just add `item_splintmail` to `sBasicItems`. It's a leaf item with no sub-components.

### 2. Overriding GetItemComponents with hardcoded arrays
`GetItemComponents()` is a game API that returns correct data once the client updates. Only hardcode when the API is known to return wrong data (very rare).

### 3. Trusting patch note summaries for ability names
Patch notes use display names ("Summon Razorback"), but the code needs internal names (`beastmaster_call_of_the_wild_razorback` or `beastmaster_summon_razorback`). These can differ. Always verify on Liquipedia or d2vpkr.

### 4. Forgetting to update multiple files for ability renames
An ability rename requires updates in:
- `BotLib/hero_[name].lua` (GetAbilityByName + Consider function)
- `FunLib/spell_list.lua` (ability weights)
- `FunLib/spell_prob_list.lua` (probability weights)
- `FunLib/rubick_hero/[name].lua` (Rubick spell-steal logic)

### 5. Assuming innate = removed
Innate abilities are NOT removed. They still exist in the game but are `NOT_LEARNABLE`. They are filtered out of `sAbilityList` by `aba_skill.lua`. The ability can still apply modifiers that other code checks for (`bot:HasModifier(...)`).

### 6. Not nil-guarding ability references
When referencing `sAbilityList[N]` where N might not exist (because an ability became innate), always guard:
```lua
local abilityE = sAbilityList[3] and bot:GetAbilityByName(sAbilityList[3]) or nil
if abilityE ~= nil then ... end
```

### 7. Editing FretBots but not Buff (or vice versa)
Neutral items exist in TWO files. Always update both `Buff/NeutralItems.lua` AND `FretBots/SettingsNeutralItemTable.lua`.

### 8. Adding items to sTopItems but not GetItemComponents
Every item in `sTopItems` that is an upgrade item needs a corresponding `GetItemComponents` entry, or the purchase system won't know how to buy it.

### 9. Hot-path code that costs FPS
Helpers in `FunLib/` run from every bot's `GetDesire`/`Think`, so small costs multiply by 10 bots and ~15 modes. Cheap checks first, share team-wide answers, cache only answers that can't change, throttle by elapsed time, and never define global functions in hero scripts. Full rules and the list of fixed bugs: [PERFORMANCE.md](PERFORMANCE.md).
