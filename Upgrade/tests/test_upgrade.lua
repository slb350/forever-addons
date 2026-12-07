-- Unit tests for Upgrade? (WoW Forever)

-- Helper to register a mock item quickly
local function addItem(link, def)
  mock.items[link] = def
end

-- ============================================================================
-- 1. SPEC DETECTION TESTS
-- ============================================================================

test("Detects Fury Warrior from 3-tree C_Traits layout", function()
  local ns = freshAddon(function()
    mock.playerClass = "WARRIOR"
    mock.playerLevel = 60
    mock.traitTrees = {
      { treeID = 1, nodes = { { id = 101, ranks = 17, name = "Impale" } } },
      { treeID = 2, nodes = { { id = 201, ranks = 34, name = "Bloodthirst" } } },
      { treeID = 3, nodes = {} },
    }
  end)
  local state = ns.Spec.GetCurrent()
  eq(state.spec.key, "fury", "spec key")
  eq(state.source, "C_Traits", "source")
  eq(state.treePoints[1], 17, "arms pts")
  eq(state.treePoints[2], 34, "fury pts")
end)

test("Detects Protection Paladin from single-tree C_Traits + GetGroupDisplayInfoByTreeID", function()
  local ns = freshAddon(function()
    mock.playerClass = "PALADIN"
    mock.playerLevel = 60
    mock.traitTrees = {
      {
        treeID = 10,
        groups = {
          { groupID = 1001, orderIndex = 1 },
          { groupID = 1002, orderIndex = 2 },
          { groupID = 1003, orderIndex = 3 },
        },
        nodes = {
          { id = 1, ranks = 11, groupIDs = { 1001 }, name = "Divine Intellect" },
          { id = 2, ranks = 31, groupIDs = { 1002 }, name = "Holy Shield" },
          { id = 3, ranks = 9, groupIDs = { 1003 }, name = "Benediction" },
        },
      },
    }
  end)
  local state = ns.Spec.GetCurrent()
  eq(state.spec.key, "protection", "prot paladin detected")
  eq(state.treePoints[2], 31, "prot group points")
end)

test("Distinguishes Feral Bear from Feral Cat via talent nodes", function()
  local nsBear = freshAddon(function()
    mock.playerClass = "DRUID"
    mock.playerLevel = 60
    mock.traitTrees = {
      { treeID = 1, nodes = {} },
      {
        treeID = 2,
        nodes = {
          { id = 1, ranks = 5, name = "Thick Hide" },
          { id = 2, ranks = 3, name = "Feral Instinct" },
          { id = 3, ranks = 3, name = "Survival of the Fittest" },
          { id = 4, ranks = 1, name = "Frenzied Regeneration" },
        },
      },
      { treeID = 3, nodes = { { id = 5, ranks = 11, name = "Furor" } } },
    }
  end)
  eq(nsBear.Spec.GetCurrent().spec.key, "feral_bear", "feral bear")

  local nsCat = freshAddon(function()
    mock.playerClass = "DRUID"
    mock.playerLevel = 60
    mock.traitTrees = {
      { treeID = 1, nodes = {} },
      {
        treeID = 2,
        nodes = {
          { id = 1, ranks = 3, name = "Predatory Strikes" },
          { id = 2, ranks = 2, name = "Blood Frenzy" },
          { id = 3, ranks = 3, name = "Sharpened Claws" },
          { id = 4, ranks = 2, name = "Savage Fury" },
        },
      },
      { treeID = 3, nodes = {} },
    }
  end)
  eq(nsCat.Spec.GetCurrent().spec.key, "feral_cat", "feral cat")
end)

test("Falls back to Classic GetTalentTabInfo when C_Traits is empty", function()
  local ns = freshAddon(function()
    mock.playerClass = "PRIEST"
    mock.playerLevel = 60
    mock.traitTrees = {}
    mock.classicTalents = {
      { spent = 13, talents = { { name = "Meditation", rank = 3 } } },
      { spent = 0, talents = {} },
      { spent = 38, talents = { { name = "Shadowform", rank = 1 } } },
    }
  end)
  local state = ns.Spec.GetCurrent()
  eq(state.spec.key, "shadow", "shadow priest")
  eq(state.source, "ClassicTalents", "classic fallback")
end)

test("Uses class default spec at level 5 with 0 talent points", function()
  local ns = freshAddon(function()
    mock.playerClass = "MAGE"
    mock.playerLevel = 5
    mock.traitTrees = {}
  end)
  local state = ns.Spec.GetCurrent()
  eq(state.spec.key, "frost", "default mage spec")
  truthy(state.isDefault, "marked default")
  eq(ns.Spec.GetMode(state.level), "leveling", "auto leveling mode")
end)

test("Per-character spec override works and ignores invalid cross-class keys", function()
  local ns = freshAddon(function()
    mock.playerClass = "SHAMAN"
    mock.playerLevel = 60
    mock.traitTrees = {
      { treeID = 1, nodes = { { id = 1, ranks = 31, name = "Elemental Mastery" } } },
      { treeID = 2, nodes = {} },
      { treeID = 3, nodes = {} },
    }
  end)
  eq(ns.Spec.GetCurrent().spec.key, "elemental", "auto elemental")

  ns.HandleSlash("spec enhancement")
  eq(ns.Spec.GetCurrent().spec.key, "enhancement", "override enhancement")
  eq(ns.Spec.GetCurrent().source, "override", "override source")

  -- Cross-class bogus override falls back to talent auto-detection
  ns.charDb.specOverride = "feral_bear"
  ns.Spec.Invalidate()
  eq(ns.Spec.GetCurrent().spec.key, "elemental", "ignores non-shaman override")
end)

-- ============================================================================
-- 2. PARSER TESTS (FOREVER STATS, TOOLTIPS, ENCHANTS, PROCS)
-- ============================================================================

test("Parses Forever unified % stats, weapon DPS/speed, and skips enchants", function()
  local ns = freshAddon()
  local link = "|Hitem:1001|h[Forever Greatsword]|h"
  addItem(link, {
    id = 1001,
    name = "Forever Greatsword",
    equipLoc = "INVTYPE_2HWEAPON",
    classID = 2,
    subClassID = 8,
    stats = {
      ITEM_MOD_STRENGTH_SHORT = 20,
      ITEM_MOD_HIT_RATING_SHORT = 20, -- should NOT double count tooltip 2.0% Hit
    },
    lines = {
      { type = 22, leftText = "Forever Greatsword" },
      { type = 0, leftText = "120 - 180 Damage", rightText = "Speed 3.50" },
      { type = 0, leftText = "(42.9 damage per second)" },
      { type = 0, leftText = "+20 Strength" },
      { type = 15, leftText = "+15 Strength" }, -- permanent enchant (should be ignored)
      { type = 45, leftText = "Equip: Increases your hit chance by 2.0%." },
      { type = 45, leftText = "Equip: Increases your expertise by 1.5%." },
      { type = 45, leftText = "Equip: Improves critical strike chance by 1.0%." },
    },
  })

  local parsed = ns.Parser.ParseItem(link, mock.items[link].lines, true)
  eq(parsed.stats.STR, 20, "enchant excluded")
  near(parsed.stats.DPS, 42.9, 0.01, "weapon DPS")
  near(parsed.stats.SPEED, 3.50, 0.01, "weapon speed")
  near(parsed.stats.HIT, 2.0, 0.01, "hit % without double counting rating")
  near(parsed.stats.EXPERTISE, 1.5, 0.01, "expertise %")
  near(parsed.stats.CRIT, 1.0, 0.01, "crit %")
  falsy(parsed.hasUnscoredEffect, "no unscored proc")

  local withEnchant = ns.Parser.ParseItem(link, mock.items[link].lines, false)
  eq(withEnchant.stats.STR, 35, "enchant included when ignoreEnchants=false")
end)

test("Handles Spell Power + Healing without double-counting and applies Forever 1/3 rule", function()
  local ns = freshAddon(function()
    mock.playerClass = "PRIEST"
    mock.playerLevel = 60
  end)

  -- Item A: +30 Spell Damage and Healing (Blizzard GetItemStats sets both to 30)
  local spLink = "|Hitem:2001|h[Mageblade]|h"
  addItem(spLink, {
    id = 2001, name = "Mageblade", equipLoc = "INVTYPE_WEAPONMAINHAND", classID = 2, subClassID = 15,
    stats = { ITEM_MOD_SPELL_DAMAGE_DONE_SHORT = 30, ITEM_MOD_SPELL_HEALING_DONE_SHORT = 30 },
  })
  local spItem = ns.Parser.ParseItem(spLink, nil, true)
  eq(spItem.stats.SP, 30, "SP=30")
  eq(spItem.stats.HEAL, nil, "HEAL not duplicated when equal to SP")

  local holySpec = ns.Weights.GetSpec("PRIEST", "holy")
  local holyWeights = ns.Weights.GetEffectiveWeights(holySpec, "raid")
  local holySpScore = ns.Scorer.ScoreItem(spItem, holySpec, holyWeights)
  near(holySpScore, 31.5, 0.1, "healer scores 30 SP once (not 60)")

  -- Item B: Pure +60 Healing item
  local healLink = "|Hitem:2002|h[Healer Mace]|h"
  addItem(healLink, {
    id = 2002, name = "Healer Mace", equipLoc = "INVTYPE_WEAPONMAINHAND", classID = 2, subClassID = 4,
    lines = {
      { type = 45, leftText = "Equip: Increases healing done by spells and effects by up to 60." },
    },
  })
  local healItem = ns.Parser.ParseItem(healLink, nil, true)
  local shadowSpec = ns.Weights.GetSpec("PRIEST", "shadow")
  local shadowWeights = ns.Weights.GetEffectiveWeights(shadowSpec, "raid")
  local shadowScore = ns.Scorer.ScoreItem(healItem, shadowSpec, shadowWeights)
  near(shadowScore, 60 * 0.33, 0.1, "shadow gets Forever ~1/3 SP from pure healing gear")
end)

test("Flags pure proc/on-use trinkets as unscored", function()
  local ns = freshAddon(function()
    mock.playerClass = "WARRIOR"
    mock.playerLevel = 60
  end)
  local trinket = "|Hitem:3001|h[Hand of Justice]|h"
  addItem(trinket, {
    id = 3001, name = "Hand of Justice", equipLoc = "INVTYPE_TRINKET", classID = 4, subClassID = 0,
    lines = {
      { type = 22, leftText = "Hand of Justice" },
      { type = 46, leftText = "Equip: 2% chance on melee hit to gain 1 extra attack." },
    },
  })
  local res = ns.Scorer.Evaluate(trinket, mock.items[trinket].lines, false)
  eq(res.status, "unscored", "pure proc trinket marked unscored")
  truthy(res.hasUnscoredEffect, "hasUnscoredEffect set")
end)

-- ============================================================================
-- 3. SCORER & SLOT COMPARISON TESTS
-- ============================================================================

test("Compares rings against the weaker equipped ring", function()
  local ns = freshAddon(function()
    mock.playerClass = "ROGUE"
    mock.playerLevel = 60
    mock.traitTrees = {
      { treeID = 1, nodes = {} },
      { treeID = 2, nodes = { { id = 1, ranks = 31, name = "Adrenaline Rush" } } },
      { treeID = 3, nodes = {} },
    }
  end)
  local goodRing = "|Hitem:4001|h[Great Ring]|h"
  local weakRing = "|Hitem:4002|h[Weak Ring]|h"
  local newRing = "|Hitem:4003|h[Mid Ring]|h"

  addItem(goodRing, { id = 4001, name = "Great Ring", equipLoc = "INVTYPE_FINGER", classID = 4, subClassID = 0, stats = { ITEM_MOD_AGILITY_SHORT = 25 } })
  addItem(weakRing, { id = 4002, name = "Weak Ring", equipLoc = "INVTYPE_FINGER", classID = 4, subClassID = 0, stats = { ITEM_MOD_AGILITY_SHORT = 8 } })
  addItem(newRing, { id = 4003, name = "Mid Ring", equipLoc = "INVTYPE_FINGER", classID = 4, subClassID = 0, stats = { ITEM_MOD_AGILITY_SHORT = 16 } })

  mock.equipped[11] = goodRing
  mock.equipped[12] = weakRing

  local res = ns.Scorer.Evaluate(newRing, nil, false)
  eq(res.status, "upgrade", "beats weaker ring")
  eq(res.slotNote, "Ring 2", "compared against Ring 2")
  near(res.pctDiff, 100.0, 0.5, "+100% upgrade over 8 Agi ring")
end)

test("Compares 2H weapon against combined MH + OH score", function()
  local ns = freshAddon(function()
    mock.playerClass = "WARRIOR"
    mock.playerLevel = 60
    mock.traitTrees = {
      { treeID = 1, nodes = { { id = 1, ranks = 31, name = "Mortal Strike" } } },
      { treeID = 2, nodes = {} },
      { treeID = 3, nodes = {} },
    }
  end)
  local mh = "|Hitem:5001|h[MH Sword]|h"
  local oh = "|Hitem:5002|h[OH Shield]|h"
  local twoH = "|Hitem:5003|h[Big 2H]|h"

  addItem(mh, { id = 5001, name = "MH Sword", equipLoc = "INVTYPE_WEAPON", classID = 2, subClassID = 7, stats = { ITEM_MOD_DAMAGE_PER_SECOND_SHORT = 35, ITEM_MOD_STRENGTH_SHORT = 10 } })
  addItem(oh, { id = 5002, name = "OH Shield", equipLoc = "INVTYPE_SHIELD", classID = 4, subClassID = 6, stats = { ITEM_MOD_STRENGTH_SHORT = 10 } })
  addItem(twoH, { id = 5003, name = "Big 2H", equipLoc = "INVTYPE_2HWEAPON", classID = 2, subClassID = 8, stats = { ITEM_MOD_DAMAGE_PER_SECOND_SHORT = 60, ITEM_MOD_STRENGTH_SHORT = 25 } })

  mock.equipped[16] = mh
  mock.equipped[17] = oh

  local res = ns.Scorer.Evaluate(twoH, nil, false)
  eq(res.status, "upgrade", "2H beats MH+OH")
  eq(res.slotNote, "MH + OH", "reports MH + OH comparison")
end)

test("Enforces armor/weapon usability and level-40 Plate unlock", function()
  local nsMage = freshAddon(function()
    mock.playerClass = "MAGE"
    mock.playerLevel = 60
  end)
  local plateChest = "|Hitem:6001|h[Plate Chest]|h"
  addItem(plateChest, { id = 6001, name = "Plate Chest", equipLoc = "INVTYPE_CHEST", classID = 4, subClassID = 4, stats = { ITEM_MOD_INTELLECT_SHORT = 30 } })
  eq(nsMage.Scorer.Evaluate(plateChest, nil, false).status, "unusable", "mage cannot wear plate")

  local nsWar = freshAddon(function()
    mock.playerClass = "WARRIOR"
    mock.playerLevel = 35
  end)
  addItem(plateChest, { id = 6001, name = "Plate Chest", equipLoc = "INVTYPE_CHEST", classID = 4, subClassID = 4, stats = { ITEM_MOD_STRENGTH_SHORT = 20 } })
  local resWar = nsWar.Scorer.Evaluate(plateChest, nil, false)
  eq(resWar.status, "empty", "warrior can save plate for 40")
  truthy(resWar.usableAt40, "flagged usable at 40")
end)

test("Tapers Hit weight above raid cap at level 60", function()
  local ns = freshAddon(function()
    mock.playerClass = "MAGE"
    mock.playerLevel = 60
    mock.traitTrees = {
      { treeID = 1, nodes = {} },
      { treeID = 2, nodes = { { id = 1, ranks = 31, name = "Combustion" } } },
      { treeID = 3, nodes = {} },
    }
  end)
  local spec = ns.Spec.GetCurrent().spec
  local underCap = ns.Weights.GetEffectiveWeights(spec, "raid", { hit = 10, expertise = 0 }, true)
  local overCap = ns.Weights.GetEffectiveWeights(spec, "raid", { hit = 17, expertise = 0 }, true)
  truthy(overCap.HIT < underCap.HIT * 0.25, "spell hit tapered sharply above 17% cap")
end)

-- ============================================================================
-- 4. TOOLTIP, OPTIONS, AND SLASH TESTS
-- ============================================================================

test("Tooltip hook renders upgrade line, Shift breakdown, and skips ShoppingTooltip", function()
  freshAddon(function()
    mock.playerClass = "WARRIOR"
    mock.playerLevel = 60
    mock.traitTrees = {
      { treeID = 1, nodes = {} },
      { treeID = 2, nodes = { { id = 1, ranks = 31, name = "Bloodthirst" } } },
      { treeID = 3, nodes = {} },
    }
  end)

  local oldHelm = "|Hitem:7001|h[Old Helm]|h"
  local newHelm = "|Hitem:7002|h[Lionheart]|h"
  addItem(oldHelm, { id = 7001, name = "Old Helm", equipLoc = "INVTYPE_HEAD", classID = 4, subClassID = 4, stats = { ITEM_MOD_STRENGTH_SHORT = 10 } })
  addItem(newHelm, { id = 7002, name = "Lionheart", equipLoc = "INVTYPE_HEAD", classID = 4, subClassID = 4, stats = { ITEM_MOD_STRENGTH_SHORT = 18 } })
  mock.equipped[1] = oldHelm

  -- ShoppingTooltip must be skipped
  local shopTip = mock.makeTooltip("ShoppingTooltip1", newHelm)
  mock.triggerTooltip(shopTip, { hyperlink = newHelm })
  eq(#shopTip.addedLines, 0, "ShoppingTooltip ignored")

  -- Normal GameTooltip with Shift held
  mock.shiftDown = true
  local tip = mock.makeTooltip("GameTooltip", newHelm)
  mock.triggerTooltip(tip, { hyperlink = newHelm })
  eq(#tip.addedLines, 3, "spacer + upgrade line + Shift breakdown line")
  truthy(tip.addedLines[2].left:find("Fury", 1, true), "header shows Fury")
  truthy(tip.addedLines[2].right:find("+80.0%% Upgrade"), "shows +80.0% Upgrade")
  truthy(tip.addedLines[3].right:find("+8 Str", 1, true), "Shift breakdown shows +8 Str")

  -- Already equipped tooltip suppresses upgrade line when showScore=false
  mock.shiftDown = false
  local eqTip = mock.makeTooltip("GameTooltip", oldHelm, "CharacterHeadSlot")
  mock.triggerTooltip(eqTip, { hyperlink = oldHelm })
  eq(#eqTip.addedLines, 0, "equipped slot suppressed when showScore=false")
end)

test("Settings registration and slash commands work cleanly", function()
  local ns = freshAddon(function()
    mock.playerClass = "WARLOCK"
    mock.playerLevel = 60
  end)
  eq(#mock.settingsCategories, 1, "one Settings category registered")
  eq(mock.settingsCategories[1].name, "Upgrade?", "category title")
  truthy(mock.settingsRegistered.UPGRADE_ENABLED, "enabled setting registered")
  truthy(mock.settingsRegistered.UPGRADE_SPEC_OVERRIDE, "spec dropdown registered")

  ns.HandleSlash("")
  eq(mock.openedCategoryID, 1, "/upg opens options out of combat")

  mock.printed = {}
  ns.HandleSlash("status")
  truthy(#mock.printed >= 2, "/upg status prints summary")

  mock.printed = {}
  ns.HandleSlash("weights")
  truthy(#mock.printed >= 2, "/upg weights prints weights")
end)
