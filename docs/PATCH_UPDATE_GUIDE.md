# Dota 2 Bot Patch Update Guide

This is a step-by-step runbook for quickly updating the bot scripts when Valve releases a new Dota 2 patch. Designed to be followed by a developer or AI assistant without needing to re-read the entire codebase.

**Last updated for:** Patch 7.42a (January 2027) -- items, neutrals, Buff/FretBots data, hero abilities, map/mechanics


---

## How to Check for New Patches

### Data Sources for Patch Detection

| Source | URL | What It Tells You |
|--------|-----|-------------------|
| **Valve Patch List API** | `https://www.dota2.com/datafeed/patchnoteslist?language=english` | Lists all patches with timestamps -- compare latest against what we've updated |
| **Valve Patch Notes API** | `https://www.dota2.com/datafeed/patchnotes?version=X.XX&language=english` | Machine-readable patch data (hero IDs, ability IDs, exact changes) |
| **d2vpkr shops.txt** | `https://raw.githubusercontent.com/dotabuff/d2vpkr/master/dota/scripts/shops.txt` | Current item pool -- diff against aba_item.lua |
| **d2vpkr neutral_items.txt** | `https://raw.githubusercontent.com/dotabuff/d2vpkr/master/dota/scripts/npc/neutral_items.txt` | Current neutral item tiers |
| **Liquipedia** | `https://liquipedia.net/dota2/HERO_NAME` | Ability details, targeting types (verify before trusting patch summaries) |
| **Liquipedia Cheats (Internal Names)** | `https://liquipedia.net/dota2/Cheats` | Authoritative `item_*` internal names for all items, neutral items, and hero code names. Essential for item builds and ability references |
| **Official patch page** | `https://www.dota2.com/patches/X.XX` | Human-readable notes (JS-rendered, use datafeed API instead for programmatic access) |

### Quick Check: Are We Up to Date?

```
1. Fetch https://www.dota2.com/datafeed/patchnoteslist?language=english
2. Compare latest patch version against "Last updated for" at the top of this file
3. If there's a newer patch, fetch its notes and start the update process below
```

### Processing a New Patch (AI Agent Workflow)

To process a new patch, give an AI assistant this prompt:

```
Read docs/PATCH_UPDATE_GUIDE.md and docs/ARCHITECTURE.md first.
Then fetch the patch notes from:
  https://www.dota2.com/datafeed/patchnotes?version=X.XX&language=english

Categorize all changes into:
1. STRUCTURAL (renames, new/removed abilities, targeting changes, new/removed items) → need code changes
2. NUMBER-ONLY (damage/cooldown/duration/cost tweaks) → game API handles automatically, no code changes needed
3. TALENT SWAPS (talents moved between levels) → check hero tTalentTreeList preferences

Then apply the STRUCTURAL changes following the phase-by-phase guide.
For TALENT SWAPS, check BotLib/hero_*.lua talent preferences and swap if needed.
```

### Major vs Minor Patches

- **Major patches (7.41, 7.42)**: Full update needed -- items, abilities, neutrals, map changes. Follow all phases.
- **Minor patches (7.41a, 7.41b)**: Mostly number changes. Focus on:
  - Talent swaps between levels (check `tTalentTreeList`)
  - Ability behavior changes (rare but possible)
  - Item active behavior changes (rare but possible)
  - Number changes are handled automatically by the game API

---

## Quick Start

Given a new patch URL like `https://www.dota2.com/patches/7.42`:

```
1. Fetch patch notes + d2vpkr data       (5 min, parallel)
2. Diff items: added/removed/changed      (5 min)
3. Update aba_item.lua                     (10 min)
4. Update hero item builds                 (15 min)
5. Handle ability renames/reworks          (15 min)
6. Update neutral items                    (10 min)
7. Add active-use logic for new items      (10 min)
8. Verify & commit                         (5 min)
```

---

## Phase 1: Data Gathering (Parallel)

Run all of these simultaneously:

### 1A. Fetch Patch Notes
```
URL: https://www.dota2.com/patches/X.XX
Extract: item changes, ability changes, new heroes, mechanic changes
```

### 1B. Fetch Current Shop Items (Source of Truth for item names)
```
URL: https://raw.githubusercontent.com/dotabuff/d2vpkr/master/dota/scripts/shops.txt
Compare against: bots/FunLib/aba_item.lua sBasicItems/sSeniorItems/sTopItems
Output: list of ADDED items, REMOVED items
```

### 1C. Fetch Current Neutral Items (Source of Truth for neutral tiers)
```
URL: https://raw.githubusercontent.com/dotabuff/d2vpkr/master/dota/scripts/npc/neutral_items.txt
Compare against: bots/Buff/NeutralItems.lua + bots/FretBots/SettingsNeutralItemTable.lua
Output: list of new/removed/moved neutrals per tier
```

### 1D. Verify Ability Names via Liquipedia
For each hero with major ability changes:
```
URL: https://liquipedia.net/dota2/HERO_NAME
Check: exact Q/W/E/R names, whether abilities are learnable vs innate
WARNING: Patch note summaries can be WRONG. Always cross-check.
```

---

## Phase 2: Item Updates

### 2A. Core Item File (`bots/FunLib/aba_item.lua`)

**Add new basic items** to `sBasicItems` (~line 150-197):
```lua
'item_new_component_name',
```

**Add new upgrade items** to `sSeniorItems` (~line 199-234) or `sTopItems` (~line 236-320):
```lua
'item_new_upgrade_name',
```

**Add component definitions** (~line 600-830):
```lua
Item["item_new_upgrade"] = GetItemComponents('item_new_upgrade')[1]
```
> NEVER hardcode component arrays for basic items. NEVER override GetItemComponents unless the API is broken for that specific item.

**Comment out removed items** (don't delete -- keep for reference):
```lua
-- Item['item_removed_name'] removed from game in 7.XX
```

**Update sSellList** if new components replace old ones:
```lua
'item_new_component', 'item_old_component',
```

### 2B. Hero Item Builds (`bots/BotLib/hero_*.lua`)

```bash
# Find all heroes referencing a removed item
grep -rn "item_removed_name" bots/BotLib/
```

Replace with role-appropriate alternatives:
| Hero Role | Good Replacements |
|-----------|-------------------|
| Tank/Offlane | item_pipe, item_crimson_guard, item_heart |
| Caster/Magic | item_bloodstone, item_octarine_core |
| Support | item_glimmer_cape, item_solar_crest |
| Carry/Physical | item_butterfly, item_satanic, item_manta |

Add new items to heroes where they fit (check Liquipedia for item stats to decide):
```lua
sRoleItemsBuyList['pos_X'] = {
    ...,
    "item_new_item",--
    ...,
}
```

### 2C. Support Files

```bash
# Check fallback builds
grep -rn "item_removed_name" bots/FunLib/advanced_item_strategy.lua

# Check map logic
grep -rn "item_removed_name" bots/FunLib/aba_site.lua
```

---

## Phase 3: Ability Updates

### 3A. Find Broken Ability References

```bash
# For each renamed ability:
grep -rn "old_ability_name" bots/BotLib/ bots/FunLib/spell_list.lua bots/FunLib/spell_prob_list.lua bots/FunLib/rubick_hero/
```

### 3B. Handle Renames

Update all 4 locations:
1. `bots/BotLib/hero_[name].lua` -- `GetAbilityByName` calls
2. `bots/FunLib/spell_list.lua` -- ability weight entries
3. `bots/FunLib/spell_prob_list.lua` -- probability entries
4. `bots/FunLib/rubick_hero/[name].lua` -- Rubick spell-steal

Use fallback chains when the exact new name is uncertain:
```lua
local ability = bot:GetAbilityByName('new_name')
                or bot:GetAbilityByName('alt_name')
                or (sAbilityList[N] and bot:GetAbilityByName(sAbilityList[N]))
```

### 3C. Handle Innate Transitions

If a previously-learnable ability became innate (verify on Liquipedia!):

1. **Update build order** -- remove references to the now-missing index:
```lua
-- Before (3 learnable + ult): {1,3,1,2,1,6,1,2,2,2,6,3,3,3,6}
-- After  (2 learnable + ult): {1,2,1,2,1,6,1,2,2,2,6,1,1,1,6}
```

2. **Nil-guard the ability variable**:
```lua
local abilityE = sAbilityList[3] and bot:GetAbilityByName(sAbilityList[3]) or nil
```

3. **Guard the casting block**:
```lua
if abilityE ~= nil then
    castEDesire = X.ConsiderE()
    if castEDesire > 0 then ... end
end
```

4. **Guard the Consider function**:
```lua
function X.ConsiderE()
    if abilityE == nil or not abilityE:IsFullyCastable() then
        return BOT_ACTION_DESIRE_NONE
    end
    ...
end
```

### 3D. Handle Targeting Type Changes (unit→self, unit→no-target, etc.)

Some patches change HOW an ability is cast without renaming it. These are easy to miss.

**Scan for:** patch notes mentioning "now affects self only", "no longer targets allies/enemies", "now a no-target ability", "now an aura"

Examples from 7.41:
- Bloodseeker Bloodrage: was unit-target (ally/enemy), became self-only no-target
- Magnus Empower: was unit-target (self/ally), can no longer target self
- Omniknight Guardian Angel: was point-target, became no-target aura

**How to fix:**
```lua
-- Before (unit-target):
bot:Action_UseAbilityOnEntity(ability, target)
-- After (no-target / self-cast):
bot:Action_UseAbility(ability)
```

Also update the Consider function to stop returning a target if the ability is now self-only.

### 3E. Handle Target Restriction Changes

**Scan for:** "can no longer target self", "can now be used during X", "now allows ability usage"

Examples:
- Magnus Empower: can't target self → remove `bot` from valid targets
- Legion Commander Duel: now allows abilities → remove restrictions on casting during Duel

### 3F. Handle New Abilities Replacing Old Ones (same slot)

When an ability becomes innate AND a new ability takes its learnable slot, you need BOTH:
1. Update the build order (indices shift)
2. Add casting logic for the new ability

Example from 7.41: OD's Essence Flux → innate, new Objurgation ability added.

### 3G. Handle Special Skill Progression Heroes

Some heroes have non-standard skill progression (Meepo, Invoker). Check if ult level requirements changed.

Example: Meepo Divided We Stand levels changed from 3 to 4 max levels.

### 3H. Handle Targeting Changes (generic)

If ability changed from unit-target to point-target (or vice versa):
```lua
-- Old: bot:Action_UseAbilityOnEntity(ability, target)
-- New: bot:Action_UseAbilityOnLocation(ability, location)
```

Rewrite the corresponding `Consider` function to return the correct target type.

### 3I. Audit Existing Item Actives for CHANGED Behavior

When a patch modifies item actives, there are two distinct cases that require different responses:

**When an item active is REMOVED** (item becomes passive-only):
```lua
-- Set ConsiderItemDesire to return DESIRE_NONE so the bot never tries to cast it
X.ConsiderItemDesire["item_xxx"] = function(hItem)
    return BOT_ACTION_DESIRE_NONE  -- 7.XX: active ability removed
end
```

**When an item active CHANGED behavior** (still has an active, but it works differently):
- Do NOT disable it by returning DESIRE_NONE
- UPDATE the casting logic to match the new behavior
- Check if targeting changed (unit-target to self-cast, etc.)
- Check if conditions changed (new cooldown, new resource cost, new effect)

**Example: Bloodstone Bloodpact in 7.41**
Bloodstone's Blood Pact active was CHANGED (not removed) in 7.41 -- it went from a self-damage-for-mana active to a different mechanic. We incorrectly treated it as "active removed" and set it to DESIRE_NONE, which meant bots never used Bloodstone's active at all. The correct fix was to update the casting logic to match the new behavior.

**How to distinguish:**
1. Read the patch notes carefully: "removed" vs "reworked" vs "now does X instead of Y"
2. Check Liquipedia for the item -- if it still lists an active ability, it was CHANGED not removed
3. Check d2vpkr `items.txt` for the item's `AbilityBehavior` field

---

## Phase 4: Neutral Item Updates

### 4A. Update Buff Mode (`bots/Buff/NeutralItems.lua`)

Replace the 5 tier arrays to match d2vpkr `neutral_items.txt`:
```lua
local Tier1NeutralItems = {
    --[[Display Name]]  "item_internal_name",
    ...
}
```

### 4A-2. Tier count changes (7.42: 5 tiers -> 4)

When the number of neutral tiers changes, the tier count is hard-wired in several places. Update all of them together:
- `Buff/NeutralItems.lua`: tier arrays, `tNeutralTiers` (minute / turbo minute per tier) and `enhancementPools`
- `FretBots/SettingsNeutralItemTable.lua`: `tier=` of every item and enhancement
- `FretBots/SettingsDefault.lua`: `maxPerTier`, `timings`, `timingsDefault` (one entry per tier)
- `FretBots/BonusTimers.lua`: `maxTier`, `tiersAwarded`, `tierAwards`, `NeutralStash` (one slot per tier).
  `BonusTimers:IsFindingDone()` indexes `maxPerTier` with the `tierAwards` indices, so a length mismatch breaks it.
- `typescript/post-process/names.ts` (generator name tables for `npm run neutrals`)

Enhancements: `neutral_items.txt` lists per tier a `global` list plus one list per primary attribute. Both Buff and
FretBots pick from global + the hero's attribute list, and upgrade the enhancement once for every lower tier that
also offers it (e.g. Tier 3 Brawny = level 3), matching the in-game levels.

Per-hero neutral preferences (`FretBots/neutrals_data.lua`) and matchups (`FretBots/matchups_data.lua`) come from
Dotabuff via `npm run neutrals` / `npm run matchups` (needs a headless browser). For 7.42 they were copied from
ryndrb's regenerated `Buff/script/*_data.lua`, which use the same format.

### 4B. Update FretBots Mode (`bots/FretBots/SettingsNeutralItemTable.lua`)

Add new items with role weights:
```lua
{name="item_xxx", tier=N, ranged=1, melee=1, roles={1,1,1,1,1}, realName="Display Name"},
```

Role weight guidelines:
- Physical carry item: `ranged=1, melee=3, roles={3,3,1,0,0}`
- Magic/support item: `ranged=1, melee=1, roles={1,1,1,3,3}`
- Tank/offlane item: `ranged=0, melee=2, roles={1,1,3,1,1}`
- Universal: `ranged=1, melee=1, roles={1,1,1,1,1}`

### 4C. Audit EXISTING Item Active Logic for Changed/Removed Actives

**This is commonly missed!** When an item's active ability is REMOVED or fundamentally changed, the existing `ConsiderItemDesire` function will try to cast a non-existent ability.

```bash
# List all items with ConsiderItemDesire functions:
grep -o 'ConsiderItemDesire\["item_[^"]*"\]' bots/ability_item_usage_generic.lua | sort

# Cross-reference with patch notes for items whose active was removed/changed
```

For each item whose active was removed:
```lua
-- Replace with a no-op:
X.ConsiderItemDesire["item_xxx"] = function(hItem)
    return BOT_ACTION_DESIRE_NONE  -- 7.XX: active ability removed
end
```

Examples from 7.41:
- Bloodstone: Blood Pact active removed → passive aura only
- Refresher Orb: still has active but no longer refreshes items (logic OK but add warning comment)

### 4D. Add Active-Use Logic (`bots/ability_item_usage_generic.lua`)

Only for neutral items with ACTIVE abilities. Check Liquipedia for each new neutral item.

```lua
X.ConsiderItemDesire["item_xxx"] = function(hItem)
    local sCastType = 'none'  -- or 'unit' or 'ground'
    -- ... logic ...
    return BOT_ACTION_DESIRE_HIGH, target, sCastType, nil
end
```

---

## Phase 5: New Heroes

If the patch adds a new hero:

1. **Create** `bots/BotLib/hero_[name].lua` -- copy an existing hero with similar role as template
2. **Add to** `bots/FretBots/HeroNames.lua` (all four tables: en, zh, ru, ja; localized names from `https://www.dota2.com/datafeed/herolist?language=schinese` / `japanese`):
```lua
npc_dota_hero_[name] = 'Display Name',
```
3. **Add to** `typescript/bots/FunLib/aba_hero_roles_map.ts` (generates `aba_hero_roles_map.lua`):
```ts
[HeroName.NewHero]: { carry: X, disabler: X, durable: X, ... },
```
4. **Add to** `typescript/bots/FunLib/aba_hero_pos_weights.ts` -- this is what puts the hero in the bots' pick pool (`hero_selection.lua` builds the pool from these weights)
5. **Add abilities to** `bots/FunLib/spell_list.lua`
6. **Add to** `bots/FunLib/aba_chat.lua` (chat names) and the matching role list in `bots/FretBots/RoleUtility.lua`
7. If the hero has a channel that other modes would walk out of, add it to `ConsiderHeroSpecificRoaming` in `bots/mode_roam_generic.lua`
8. `FretBots/matchups_data.lua` / `FretBots/neutrals_data.lua` are scraped (`npm run matchups` / `npm run neutrals`) -- don't hand-write entries. A missing hero is safe: `hero_selection.lua` and `aba_matchups` check for nil, and the only `neutrals_data` lookup (`BonusTimers:GetBestItems`) is reached only from the unused `NeutralItemFindTimer___`
9. If `typescript/bots/ts_libs/dota/heroes.ts` has no enum member for the hero yet, key the TS maps by the unit name (`npc_dota_hero_[name]: ...`) rather than editing the generated lib

Heroes added after 7.42a: Bex & Bogg (`npc_dota_hero_bex`, hero 150).

---

## Phase 6: Map / Mechanic Changes

Some patches change map positions or game mechanics. Watch for:

### Roshan / Tormentor Position Swaps
Patch notes like "Roshan's pit preference has switched" or "Tormentor's spawn preference has switched" mean the **day/night position mapping** inverted.

Files to update:
- **`FunLib/jmz_func.lua`**: `GetCurrentRoshanLocation()`, `GetTormentorLocation()`, `GetTormentorWaitingLocation()` -- swap the day/night return values
- **`FunLib/aba_site.lua`**: Static `roshan` vector (~line 224) -- update to new default position

The coordinate vectors themselves don't change, only which time-of-day maps to which location.

Current rules (7.42a): Roshan is in the top pit (`J.Utils.RadiantRoshanLoc`) before 15:00 and at day, bottom pit (`J.Utils.DireRoshanLoc`) at night. Tormentor is at the bottom-right spot (`RadiantTormentorLoc`) at day, top-left at night; first spawn 15:00. Roshan respawn max shrinks by 1 min per death (`J.IsRoshanAlive`). If Tormentor spots move, also update the per-team waiting spots in `J.GetTormentorWaitingLocation`.

### Other Map Changes
- Rune positions: `FunLib/aba_site.lua` `top_power_rune` / `bot_power_rune`
- Wisdom rune positions: `FunLib/utils.lua` `WisdomRunes`
- Fountain positions: `FunLib/jmz_func.lua` `RadiantFountain` / `DireFountain`
- Watchtower positions: `FunLib/aba_site.lua` `nWatchTower_1` / `nWatchTower_2`

### Timing Changes
- Neutral item tier timings: `Buff/NeutralItems.lua` and `FretBots/NeutralItems.lua`
- Siege creep timing: `mode_laning_generic.lua` or push modes
- Roshan respawn timing: `mode_roshan_generic.lua`

---

## CRITICAL: TypeScript Sources

Some Lua files are **generated from TypeScript** via TSTL. If you edit the Lua output without also editing the `.ts` source, your changes will be **overwritten** on the next TS build.

**Always check:** Does a `.ts` file exist at the same relative path under `typescript/bots/`?

Key TS-generated files that commonly need patch updates:
- `aba_site.ts` → `aba_site.lua` (map positions like Roshan location)
- `advanced_item_strategy.ts` → `advanced_item_strategy.lua` (fallback item builds)
- `spell_prob_list.ts` → `spell_prob_list.lua` (ability cast probabilities)
- `utils.ts` → `utils.lua` (Roshan/fountain coordinates)
- `aba_hero_roles_map.ts` → `aba_hero_roles_map.lua` (hero role scores for new heroes)

**Pure Lua files** (no TS source, edit directly): `jmz_func.lua`, `aba_item.lua`, `aba_skill.lua`, `spell_list.lua`, `ability_item_usage_generic.lua`, all `BotLib/hero_*.lua`, all `Buff/*.lua`, all `FretBots/*.lua`.

See `docs/ARCHITECTURE.md` Section 13 for the complete mapping table.

---

## Verification Checklist

Before committing:

**Items:**
- [ ] `grep` for any remaining references to removed items
- [ ] Every new item in `sTopItems` has a `GetItemComponents` entry
- [ ] Every new neutral item is in BOTH Buff and FretBots files
- [ ] No hardcoded component arrays for basic shop items
- [ ] New active items have `ConsiderItemDesire` functions
- [ ] **EXISTING ConsiderItemDesire functions audited** for items whose active was removed/changed

**Abilities:**
- [ ] `grep` for old ability names that were renamed
- [ ] Ability builds only reference indices that exist in the filtered `sAbilityList`
- [ ] **Targeting type changes** checked (unit→self, unit→no-target, etc.)
- [ ] **Target restriction changes** checked (can't self-target, can use during X)
- [ ] **New abilities replacing innate slots** have casting logic added
- [ ] **Special heroes** checked (Meepo ult levels, Invoker, etc.)

**Game mechanics:**
- [ ] Neutral item tier timings updated if changed
- [ ] Map position changes (Roshan/Tormentor pit swaps) applied
- [ ] TS source files updated for any TS-generated Lua files that were changed
- [ ] Item active CHANGED vs REMOVED: if active changed behavior, update logic -- don't disable it
- [ ] Enchantment system: check if selection rules changed (random vs attribute-based, tier assignments)
- [ ] Shop location changes: check if items moved between shops (main/secret/side)
- [ ] Neutral crafting costs: check if madstone/token costs changed
- [ ] Map objective mechanics: check Wisdom Rune/Lotus Pool timing/value changes

---

## Key Principle: Verify Before You Trust

Patch note summaries (from any source, including AI) can be wrong about:
- Whether an ability is learnable vs. innate
- Exact internal ability names
- Whether items have actives or are passive-only
- Whether an ability's targeting type changed

**Always cross-reference with Liquipedia and d2vpkr before making changes.**
When uncertain, use dynamic `sAbilityList[N]` references with name fallback chains.

## Lessons Learned (7.41)

Things we missed on the first pass and had to fix later:
1. **Ability targeting changes** (Bloodrage self-only, Empower can't self-target) -- we only scanned for renames/innates, not behavior changes
2. **Existing item active logic for changed items** (Bloodstone active removed) -- we added new items but didn't audit old ConsiderItemDesire functions
3. **New abilities replacing old slots** (OD's Objurgation) -- we checked some heroes but not all
4. **Special skill progression** (Meepo ult levels) -- we didn't check non-standard heroes
5. **Patch note inaccuracy** -- issue #129's AI-generated list had wrong info (Lina/Sven innates, "Snakebite", "Reprimand" name). Always verify on Liquipedia.
