if NeutralItems == nil
then
    NeutralItems = {}
end

local isTierOneDone   = false
local isTierTwoDone   = false
local isTierThreeDone = false
local isTierFourDone  = false
local DOTA_ITEM_NEUTRAL_SLOT = 16

-- 7.42: 4 neutral tiers (was 5). Pools match d2vpkr dota/scripts/npc/neutral_items.txt
-- (each tier has 4 pools of 3 artifacts; the game offers one per pool, bots get one at random from the tier).
-- Timings (start_time): T1 0:00, T2 15:00, T3 30:00, T4 50:00. Turbo uses half of these.
local Tier1NeutralItems = {
    -- pool a
    --[[Chipped Vest]]          "item_chipped_vest",
    --[[Ash Legion Shield]]     "item_ash_legion_shield",
    --[[Possessed Mask]]        "item_possessed_mask",
    -- pool b
    --[[Dormant Curio]]         "item_dormant_curio",
    --[[Red Ledger]]            "item_red_ledger",
    --[[Weighted Dice]]         "item_weighted_dice",
    -- pool c
    --[[Pollywog Charm]]        "item_polliwog_charm",
    --[[Seeds of Serenity]]     "item_seeds_of_serenity",
    --[[Forager's Kit]]         "item_foragers_kit",
    -- pool d
    --[[Kobold Cup]]            "item_kobold_cup",
    --[[Stonefeather Satchel]]  "item_stonefeather_satchel",
    --[[Tumbler's Toy]]         "item_pogo_stick",
}

local Tier2NeutralItems = {
    -- pool a
    --[[Psychic Headband]]      "item_psychic_headband",
    --[[Safety Bubble]]         "item_safety_bubble",
    --[[Metamorphic Mandible]]  "item_metamorphic_mandible",
    -- pool b
    --[[Jidi Pollen Bag]]       "item_jidi_pollen_bag",
    --[[Brick]]                 "item_brick",
    --[[Crippling Crossbow]]    "item_crippling_crossbow",
    -- pool c
    --[[Imp Claw]]              "item_imp_claw",
    --[[Gunpowder Gauntlets]]   "item_gunpowder_gauntlets",
    --[[Defiant Shell]]         "item_defiant_shell",
    -- pool d
    --[[Partisan's Brand]]      "item_partisans_brand",
    --[[Spellslinger]]          "item_spellslinger",
    --[[Mana Draught]]          "item_mana_draught",
}

local Tier3NeutralItems = {
    -- pool a
    --[[Prophet's Pendulum]]    "item_prophets_pendulum",
    --[[Dandelion Amulet]]      "item_dandelion_amulet",
    --[[Idol of Scree'auk]]     "item_idol_of_screeauk",
    -- pool b
    --[[Balmhook]]              "item_balmhook",
    --[[Rattlecage]]            "item_rattlecage",
    --[[Stormcrafter]]          "item_stormcrafter",
    -- pool c
    -- --[[Enchanter's Bauble]]    "item_enchanters_bauble",    -- only boosts enchantment recrafting; useless on a bot
    --[[Ceremonial Robe]]       "item_ceremonial_robe",
    --[[Harmonizer]]            "item_harmonizer",
    -- pool d
    --[[Vile Phial]]            "item_vile_phial",
    --[[Serrated Shiv]]         "item_serrated_shiv",
    --[[Revenant's Brooch]]     "item_revenants_brooch",
}

local Tier4NeutralItems = {
    -- pool a
    --[[Fallen Sky]]            "item_fallen_sky",
    --[[Flicker]]               "item_flicker",
    --[[Minotaur Horn]]         "item_minotaur_horn",
    -- pool b
    --[[Mind Breaker]]          "item_mind_breaker",
    --[[Divine Regalia]]        "item_divine_regalia",
    --[[Witchbane]]             "item_heavy_blade",
    -- pool c
    --[[Helm of the Hivemind]]  "item_helm_of_the_hivemind",
    --[[Dezun Bloodrite]]       "item_dezun_bloodrite",
    --[[Conjurer's Catalyst]]   "item_conjurers_catalyst",
    -- pool d
    --[[Giant's Ring]]          "item_giants_ring",
    --[[Book of the Dead]]      "item_demonicon",
    --[[Riftshadow Prism]]      "item_riftshadow_prism",
}

-- Enhancements per tier, from neutral_items.txt "enhancements": a global list plus one list per
-- primary attribute (0 = Strength, 1 = Agility, 2 = Intelligence, 3 = Universal).
-- An enhancement that also appears in lower tiers is upgraded once per lower tier it appears in
-- (e.g. Tier 3 Brawny is level 3), the same way the game levels it up on recraft.
local enhancementPools = {
    [1] = {
        global = { "item_enhancement_quickened", "item_enhancement_vital" },
        [0] = { "item_enhancement_brawny", "item_enhancement_tough" },
        [1] = { "item_enhancement_alert", "item_enhancement_brawny" },
        [2] = { "item_enhancement_mystical", "item_enhancement_tough" },
        [3] = { "item_enhancement_alert", "item_enhancement_mystical" },
    },
    [2] = {
        global = { "item_enhancement_quickened", "item_enhancement_vital" },
        [0] = { "item_enhancement_brawny", "item_enhancement_tough", "item_enhancement_crude" },
        [1] = { "item_enhancement_alert", "item_enhancement_brawny", "item_enhancement_nimble" },
        [2] = { "item_enhancement_mystical", "item_enhancement_tough", "item_enhancement_keen_eyed" },
        [3] = { "item_enhancement_alert", "item_enhancement_mystical", "item_enhancement_titanic" },
    },
    [3] = {
        global = { "item_enhancement_quickened", "item_enhancement_greedy" },
        [0] = { "item_enhancement_brawny", "item_enhancement_tough", "item_enhancement_crude" },
        [1] = { "item_enhancement_alert", "item_enhancement_brawny", "item_enhancement_nimble" },
        [2] = { "item_enhancement_mystical", "item_enhancement_tough", "item_enhancement_keen_eyed" },
        [3] = { "item_enhancement_alert", "item_enhancement_mystical", "item_enhancement_titanic" },
    },
    [4] = {
        global = { "item_enhancement_timeless", "item_enhancement_evolved", "item_enhancement_fleetfooted", "item_enhancement_vampiric" },
        [0] = { "item_enhancement_hulking" },
        [1] = { "item_enhancement_audacious" },
        [2] = { "item_enhancement_feverish" },
        [3] = { "item_enhancement_manic" },
    },
}

local function GetEnhancementList(tier, nAttribute)
    local pool = enhancementPools[tier]
    if pool == nil then return {} end
    local list = {}
    for _, e in ipairs(pool.global) do table.insert(list, e) end
    local attrList = pool[nAttribute]
    if attrList == nil then
        -- unknown attribute: allow every attribute list
        for a = 0, 3 do
            for _, e in ipairs(pool[a]) do table.insert(list, e) end
        end
    else
        for _, e in ipairs(attrList) do table.insert(list, e) end
    end
    return list
end

-- number of lower tiers in which this enhancement is offered (= extra levels it should have)
local function GetEnhancementUpgradeCount(sName, tier)
    local count = 0
    for t = 1, tier - 1 do
        local pool = enhancementPools[t]
        local found = false
        for _, list in pairs(pool) do
            for _, e in ipairs(list) do
                if e == sName then found = true end
            end
        end
        if found then count = count + 1 end
    end
    return count
end

function NeutralItems:GetRandomEnhanByTier(tier, hero)
    local nAttribute = nil
    if hero ~= nil and hero.GetPrimaryAttribute ~= nil then
        nAttribute = hero:GetPrimaryAttribute()
    end
    local list = GetEnhancementList(tier, nAttribute)
    if #list == 0 then
        return nil  -- No enhancement found for this tier
    end
    return list[math.random(#list)]
end


local tNeutralTiers = {
    { list = Tier1NeutralItems, minute = 0,  turboMinute = 0   },
    { list = Tier2NeutralItems, minute = 15, turboMinute = 7.5 },
    { list = Tier3NeutralItems, minute = 30, turboMinute = 15  },
    { list = Tier4NeutralItems, minute = 50, turboMinute = 25  },
}
-- Exposed so the bot scripts can rank neutral items by tier (see FunLib/aba_item.lua).
NeutralItems.Tiers = tNeutralTiers
local tTierDone = { isTierOneDone, isTierTwoDone, isTierThreeDone, isTierFourDone }

-- Just give out random for now.
-- Will work out a decent algorithm later to better assign suitable items.
function NeutralItems.GiveNeutralItems(TeamRadiant, TeamDire)
    local isTurboMode = Helper.IsTurboMode()
    local fTime = Helper.DotaTime()

    for nTier, tTier in ipairs(tNeutralTiers) do
        local fMinute = isTurboMode and tTier.turboMinute or tTier.minute
        if not tTierDone[nTier] and fTime >= fMinute * 60 then
            GameRules:SendCustomMessage('Bots receiving Tier '..nTier..' Neutral Items...', 0, 0)

            for _, h in pairs(TeamRadiant) do
                NeutralItems.GiveItem(tTier.list[RandomInt(1, #tTier.list)], h, true, nTier)
            end

            for _, h in pairs(TeamDire) do
                NeutralItems.GiveItem(tTier.list[RandomInt(1, #tTier.list)], h, true, nTier)
            end

            tTierDone[nTier] = true
        end
    end
end

function NeutralItems.GiveItem(itemName, hero, bReplace, nTier)
    NeutralItems:RemoveEnhan(hero)
    if hero:HasRoomForItem(itemName, true, true)
    then
        local item = CreateItem(itemName, hero, hero)
        item:SetPurchaseTime(0)

        if NeutralItems.HasNeutralItem(hero)
        and bReplace
        then
            hero:RemoveItem(hero:GetItemInSlot(DOTA_ITEM_NEUTRAL_SLOT))
            NeutralItems:RemoveEnhan(hero)
        end
        hero:AddItem(item)

        local sEnhancement = NeutralItems:GetRandomEnhanByTier(nTier, hero)
        if sEnhancement then
            local enha = CreateItem(sEnhancement, hero, hero)
            for _ = 1, GetEnhancementUpgradeCount(sEnhancement, nTier) do
                enha:UpgradeAbility(true)
            end
            enha:SetPurchaseTime(0)
            hero:AddItem(enha)
        end
    end
end

function NeutralItems:RemoveEnhan(unit)
	for idx = 1, 20 do
		local currentItem = unit:GetItemInSlot(idx)
		if currentItem ~= nil then
			if string.find(currentItem:GetName(), "item_enhancement") then
				unit:RemoveItem(currentItem)
				-- return
			end
		end
	end
end

function NeutralItems.HasNeutralItem(hero)
    if not hero then
        return false
    end

    local item = hero:GetItemInSlot(DOTA_ITEM_NEUTRAL_SLOT)
    if item then
        return true
    end

    return false
end

return NeutralItems