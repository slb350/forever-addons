local _, ns = ...

local Scorer = {}
ns.Scorer = Scorer

local EQUIP_LOC_SLOTS = {
  INVTYPE_HEAD = { 1 },
  INVTYPE_NECK = { 2 },
  INVTYPE_SHOULDER = { 3 },
  INVTYPE_CHEST = { 5 },
  INVTYPE_ROBE = { 5 },
  INVTYPE_WAIST = { 6 },
  INVTYPE_LEGS = { 7 },
  INVTYPE_FEET = { 8 },
  INVTYPE_WRIST = { 9 },
  INVTYPE_HAND = { 10 },
  INVTYPE_FINGER = { 11, 12 },
  INVTYPE_TRINKET = { 13, 14 },
  INVTYPE_CLOAK = { 15 },
  INVTYPE_WEAPON = { 16, 17 },
  INVTYPE_SHIELD = { 17 },
  INVTYPE_2HWEAPON = { 16 },
  INVTYPE_WEAPONMAINHAND = { 16 },
  INVTYPE_WEAPONOFFHAND = { 17 },
  INVTYPE_HOLDABLE = { 17 },
  INVTYPE_RANGED = { 18 },
  INVTYPE_RANGEDRIGHT = { 18 },
  INVTYPE_THROWN = { 18 },
  INVTYPE_RELIC = { 18 },
}

local CLASS_DISPLAY_NAME = {
  WARRIOR = "warrior", PALADIN = "paladin", HUNTER = "hunter",
  ROGUE = "rogue", PRIEST = "priest", SHAMAN = "shaman",
  MAGE = "mage", WARLOCK = "warlock", DRUID = "druid",
}

local ITEM_CLASS_WEAPON = 2
local ITEM_CLASS_ARMOR = 4
local ARMOR_SHIELD = 6
local ARMOR_LIBRAM = 7
local ARMOR_IDOL = 8
local ARMOR_TOTEM = 9

function Scorer.CheckUsability(item, classFile, level)
  if not item then
    return false, false
  end

  if item.classRestriction then
    local expected = CLASS_DISPLAY_NAME[classFile]
    local lowerRestr = strlower and strlower(item.classRestriction) or string.lower(item.classRestriction)
    if expected and not lowerRestr:find(expected, 1, true) then
      return false, false
    end
  end

  local prof = ns.Weights.CLASS_PROFICIENCY[classFile]
  if not prof then
    return true, false
  end

  if item.classID == ITEM_CLASS_ARMOR then
    local sc = item.subClassID or 0
    if sc == 0 or sc == 5 then
      return true, false
    elseif sc == ARMOR_SHIELD then
      return prof.shield == true, false
    elseif sc == ARMOR_LIBRAM or sc == ARMOR_IDOL or sc == ARMOR_TOTEM then
      return prof.relic == sc, false
    elseif sc >= 1 and sc <= 4 then
      if sc > prof.maxArmor then
        return false, false
      end
      if (level or 60) < 40 and sc > prof.pre40Armor then
        return true, true
      end
      return true, false
    end
  elseif item.classID == ITEM_CLASS_WEAPON then
    local sc = item.subClassID or -1
    if sc == 20 then
      return false, false
    end
    return prof.weapons[sc] == true, false
  end

  return true, false
end

function Scorer.ScoreItem(item, spec, effWeights, slotRole)
  if not item or not item.stats or not effWeights then
    return 0, {}
  end

  local stats = item.stats
  local total = 0
  local contribs = {}

  local function addContrib(key, val, weight)
    if not val or val == 0 or not weight or weight == 0 then
      return
    end
    local pts = val * weight
    total = total + pts
    contribs[key] = (contribs[key] or 0) + pts
  end

  local sp = stats.SP or 0
  local heal = stats.HEAL or 0
  if spec and spec.role == "healer" then
    local effectiveHeal = math.max(heal, sp)
    addContrib("HEAL", effectiveHeal, effWeights.HEAL or effWeights.SP or 0)
  else
    if sp > 0 then
      addContrib("SP", sp, effWeights.SP or 0)
    elseif heal > 0 then
      addContrib("SP", heal * 0.33, effWeights.SP or 0)
    end
  end

  for statKey, val in pairs(stats) do
    if statKey ~= "SP" and statKey ~= "HEAL" and val ~= 0 then
      local w = effWeights[statKey]
      if w and w ~= 0 then
        if statKey == "DPS" then
          if slotRole == "oh" then
            w = w * (spec and spec.ohDpsMult or 0.5)
          end
          addContrib(statKey, val, w)
        elseif statKey == "SPEED" then
          if slotRole ~= "oh" and spec and spec.prefersSlowMH and (stats.DPS or 0) > 0 then
            addContrib(statKey, val - 2.6, w)
          end
        else
          addContrib(statKey, val, w)
        end
      end
    end
  end

  return total, contribs
end

local function parseBaselineSlot(baseKind, baseExtraID, slotID, ignoreEnchants)
  local link = ns.GearSet.GetSlotLink(baseKind, baseExtraID, slotID)
  if not link then
    return nil
  end
  return ns.Parser.ParseItem(link, nil, ignoreEnchants)
end

local function buildTopDeltas(item, equippedItems, effWeights, spec)
  local deltas = {}
  local allKeys = {}

  local function collect(it, sign)
    if not it or not it.stats then return end
    for k, v in pairs(it.stats) do
      if v ~= 0 and k ~= "SPEED" then
        allKeys[k] = (allKeys[k] or 0) + v * sign
      end
    end
  end

  collect(item, 1)
  for _, eq in ipairs(equippedItems) do
    collect(eq, -1)
  end

  for k, diff in pairs(allKeys) do
    if math.abs(diff) >= 0.05 then
      local w = effWeights[k] or 0
      if k == "HEAL" and spec and spec.role ~= "healer" then
        w = (effWeights.SP or 0) * 0.33
      end
      local impact = math.abs(diff * w)
      if impact > 0.05 then
        deltas[#deltas + 1] = { key = k, diff = diff, impact = impact }
      end
    end
  end

  table.sort(deltas, function(a, b)
    return a.impact > b.impact
  end)

  local top = {}
  for i = 1, math.min(#deltas, 3) do
    top[i] = deltas[i]
  end
  return top
end

-- Evaluates hovered item against Best Owned (Equipped + Bags) for the chosen spec.
local function evaluateOwnedBaseline(item, spec, specState, effWeights, ignoreEnchants)
  local loc = item.equipLoc
  local L = ns.L
  local classFile = specState.classFile
  local level = specState.level

  local role = (loc == "INVTYPE_WEAPONOFFHAND") and "oh"
    or ((loc == "INVTYPE_2HWEAPON" or loc == "INVTYPE_WEAPON" or loc == "INVTYPE_WEAPONMAINHAND") and "mh")
    or nil
  local hoveredScore = Scorer.ScoreItem(item, spec, effWeights, role)

  -- Dual slots: compare against #2 owned (or detect if already in top 2)
  if loc == "INVTYPE_FINGER" or loc == "INVTYPE_TRINKET" then
    local ranked = ns.GearSet.RankOwnedForEquipLoc(loc, spec, classFile, level, effWeights, ignoreEnchants)
    for idx = 1, math.min(#ranked, 2) do
      if ranked[idx].link == item.itemLink then
        local runnerUp = ranked[3]
        local eqScore = runnerUp and runnerUp.score or 0
        local eqItems = runnerUp and { runnerUp.item } or {}
        return hoveredScore, eqScore, eqItems, nil, false, false, true
      end
    end
    local target = ranked[2]
    if not target then
      return hoveredScore, 0, {}, nil, true, false, false
    end
    local note = (target.source == "bag") and L.SLOT_BAG or L.SLOT_EQUIPPED
    return hoveredScore, target.score, { target.item }, note, false, false, false
  end

  -- 2H weapon: compare against max(best owned 2H, best owned 1H + best owned OH)
  if loc == "INVTYPE_2HWEAPON" then
    local twoHs = ns.GearSet.RankOwnedForEquipLoc("INVTYPE_2HWEAPON", spec, classFile, level, effWeights, ignoreEnchants, "mh")
    local oneHs = ns.GearSet.RankOwnedForEquipLoc("INVTYPE_WEAPONMAINHAND", spec, classFile, level, effWeights, ignoreEnchants, "mh")
    local ohs = ns.GearSet.RankOwnedForEquipLoc("INVTYPE_SHIELD", spec, classFile, level, effWeights, ignoreEnchants, "oh")

    local best2H = twoHs[1]
    local comboScore = (oneHs[1] and oneHs[1].score or 0) + (ohs[1] and ohs[1].score or 0)

    if best2H and best2H.link == item.itemLink and best2H.score >= comboScore then
      local altScore = math.max(twoHs[2] and twoHs[2].score or 0, comboScore)
      local altItems = {}
      if twoHs[2] and twoHs[2].score >= comboScore then
        altItems = { twoHs[2].item }
      else
        if oneHs[1] then altItems[#altItems + 1] = oneHs[1].item end
        if ohs[1] then altItems[#altItems + 1] = ohs[1].item end
      end
      return hoveredScore, altScore, altItems, nil, false, false, true
    end

    if best2H and best2H.score >= comboScore then
      local note = (best2H.source == "bag") and L.SLOT_BAG or L.SLOT_EQUIPPED
      return hoveredScore, best2H.score, { best2H.item }, note, false, false, false
    elseif comboScore > 0 then
      local items = {}
      if oneHs[1] then items[#items + 1] = oneHs[1].item end
      if ohs[1] then items[#items + 1] = ohs[1].item end
      return hoveredScore, comboScore, items, L.SLOT_BOTH_HANDS, false, false, false
    end
    return hoveredScore, 0, {}, nil, true, false, false
  end

  -- Standard single slot or 1H / OH
  local ranked = ns.GearSet.RankOwnedForEquipLoc(loc, spec, classFile, level, effWeights, ignoreEnchants, role)
  local best = ranked[1]
  if not best then
    return hoveredScore, 0, {}, nil, true, false, false
  end

  if best.link == item.itemLink then
    local runnerUp = ranked[2]
    local eqScore = runnerUp and runnerUp.score or 0
    local eqItems = runnerUp and { runnerUp.item } or {}
    return hoveredScore, eqScore, eqItems, nil, false, false, true
  end

  local note = (best.source == "bag") and L.SLOT_BAG or L.SLOT_EQUIPPED
  return hoveredScore, best.score, { best.item }, note, false, false, false
end

function Scorer.Evaluate(itemLink, tooltipLines, isEquippedTooltip)
  local db = ns.db or {}
  local ignoreEnchants = db.ignoreEnchants ~= false
  local item = ns.Parser.ParseItem(itemLink, tooltipLines, ignoreEnchants)
  if not item then
    return nil
  end

  local slots = EQUIP_LOC_SLOTS[item.equipLoc]
  if not slots then
    return nil
  end

  local specState = ns.Spec.GetCurrent()
  local spec = specState.spec
  if not spec then
    return nil
  end

  local usable, usableAt40 = Scorer.CheckUsability(item, specState.classFile, specState.level)
  if not usable then
    return {
      status = "unusable",
      spec = spec,
      specState = specState,
      item = item,
    }
  end

  local mode = ns.Spec.GetMode(specState.level)
  local liveCaps = (mode == "raid" and db.respectCaps ~= false) and ns.Spec.GetLiveCaps(spec) or nil
  local effWeights = ns.Weights.GetEffectiveWeights(spec, mode, liveCaps, db.respectCaps ~= false)
  local L = ns.L

  local baseKind, baseTag, baseExtraID = ns.GearSet.ResolveBaseline(specState)

  local hoveredScore
  local equippedScore = 0
  local equippedItems = {}
  local slotNote = nil
  local isEmptySlot = false
  local isSameEquipped = false
  local isBestOwned = false

  if baseKind == "owned" then
    hoveredScore, equippedScore, equippedItems, slotNote, isEmptySlot, isSameEquipped, isBestOwned =
      evaluateOwnedBaseline(item, spec, specState, effWeights, ignoreEnchants)
  else
    local checkEquippedOwner = isEquippedTooltip and (baseKind == "equipped")
    local loc = item.equipLoc

    if loc == "INVTYPE_FINGER" or loc == "INVTYPE_TRINKET" then
      local s1, s2 = slots[1], slots[2]
      local eq1 = parseBaselineSlot(baseKind, baseExtraID, s1, ignoreEnchants)
      local eq2 = parseBaselineSlot(baseKind, baseExtraID, s2, ignoreEnchants)
      hoveredScore = Scorer.ScoreItem(item, spec, effWeights)

      if checkEquippedOwner then
        isSameEquipped = true
        equippedScore = hoveredScore
      elseif not eq1 then
        isEmptySlot = true
        slotNote = (loc == "INVTYPE_FINGER") and L.SLOT_RING_1 or L.SLOT_TRINKET_1
      elseif not eq2 then
        isEmptySlot = true
        slotNote = (loc == "INVTYPE_FINGER") and L.SLOT_RING_2 or L.SLOT_TRINKET_2
      else
        local sc1 = Scorer.ScoreItem(eq1, spec, effWeights)
        local sc2 = Scorer.ScoreItem(eq2, spec, effWeights)
        if sc1 <= sc2 then
          equippedScore = sc1
          equippedItems = { eq1 }
          slotNote = (loc == "INVTYPE_FINGER") and L.SLOT_RING_1 or L.SLOT_TRINKET_1
          isSameEquipped = (eq1.itemLink == item.itemLink)
        else
          equippedScore = sc2
          equippedItems = { eq2 }
          slotNote = (loc == "INVTYPE_FINGER") and L.SLOT_RING_2 or L.SLOT_TRINKET_2
          isSameEquipped = (eq2.itemLink == item.itemLink)
        end
      end
    elseif loc == "INVTYPE_2HWEAPON" then
      local mh = parseBaselineSlot(baseKind, baseExtraID, 16, ignoreEnchants)
      local oh = parseBaselineSlot(baseKind, baseExtraID, 17, ignoreEnchants)
      hoveredScore = Scorer.ScoreItem(item, spec, effWeights, "mh")

      if checkEquippedOwner or (mh and mh.itemLink == item.itemLink) then
        isSameEquipped = true
        equippedScore = hoveredScore
      elseif not mh and not oh then
        isEmptySlot = true
      else
        if mh then
          equippedScore = equippedScore + Scorer.ScoreItem(mh, spec, effWeights, "mh")
          equippedItems[#equippedItems + 1] = mh
        end
        if oh then
          equippedScore = equippedScore + Scorer.ScoreItem(oh, spec, effWeights, "oh")
          equippedItems[#equippedItems + 1] = oh
          slotNote = L.SLOT_BOTH_HANDS
        end
      end
    elseif loc == "INVTYPE_WEAPON" then
      local mh = parseBaselineSlot(baseKind, baseExtraID, 16, ignoreEnchants)
      local oh = parseBaselineSlot(baseKind, baseExtraID, 17, ignoreEnchants)
      local mhScore = Scorer.ScoreItem(item, spec, effWeights, "mh")

      if checkEquippedOwner then
        isSameEquipped = true
        hoveredScore = mhScore
        equippedScore = mhScore
      elseif mh and mh.equipLoc == "INVTYPE_2HWEAPON" then
        hoveredScore = mhScore
        equippedScore = Scorer.ScoreItem(mh, spec, effWeights, "mh")
        equippedItems = { mh }
        slotNote = L.SLOT_TWO_HAND
      elseif spec.dualWield then
        local ohScore = Scorer.ScoreItem(item, spec, effWeights, "oh")
        if not mh then
          hoveredScore = mhScore
          isEmptySlot = true
          slotNote = L.SLOT_MAIN_HAND
        elseif not oh then
          hoveredScore = ohScore
          isEmptySlot = true
          slotNote = L.SLOT_OFF_HAND
        else
          local eqMhScore = Scorer.ScoreItem(mh, spec, effWeights, "mh")
          local eqOhScore = Scorer.ScoreItem(oh, spec, effWeights, "oh")
          if (mhScore - eqMhScore) >= (ohScore - eqOhScore) then
            hoveredScore = mhScore
            equippedScore = eqMhScore
            equippedItems = { mh }
            slotNote = L.SLOT_MAIN_HAND
            isSameEquipped = (mh.itemLink == item.itemLink)
          else
            hoveredScore = ohScore
            equippedScore = eqOhScore
            equippedItems = { oh }
            slotNote = L.SLOT_OFF_HAND
            isSameEquipped = (oh.itemLink == item.itemLink)
          end
        end
      else
        hoveredScore = mhScore
        if not mh then
          isEmptySlot = true
        else
          equippedScore = Scorer.ScoreItem(mh, spec, effWeights, "mh")
          equippedItems = { mh }
          isSameEquipped = (mh.itemLink == item.itemLink)
        end
      end
    elseif loc == "INVTYPE_WEAPONOFFHAND" or loc == "INVTYPE_SHIELD" or loc == "INVTYPE_HOLDABLE" then
      local mh = parseBaselineSlot(baseKind, baseExtraID, 16, ignoreEnchants)
      local oh = parseBaselineSlot(baseKind, baseExtraID, 17, ignoreEnchants)
      local role = (loc == "INVTYPE_WEAPONOFFHAND") and "oh" or nil
      hoveredScore = Scorer.ScoreItem(item, spec, effWeights, role)

      if checkEquippedOwner or (oh and oh.itemLink == item.itemLink) then
        isSameEquipped = true
        equippedScore = hoveredScore
      elseif mh and mh.equipLoc == "INVTYPE_2HWEAPON" then
        equippedScore = Scorer.ScoreItem(mh, spec, effWeights, "mh")
        equippedItems = { mh }
        slotNote = L.SLOT_TWO_HAND
      elseif not oh then
        isEmptySlot = true
      else
        equippedScore = Scorer.ScoreItem(oh, spec, effWeights, role)
        equippedItems = { oh }
      end
    else
      local slotID = slots[1]
      local eq = parseBaselineSlot(baseKind, baseExtraID, slotID, ignoreEnchants)
      local role = (slotID == 16) and "mh" or nil
      hoveredScore = Scorer.ScoreItem(item, spec, effWeights, role)

      if checkEquippedOwner or (eq and eq.itemLink == item.itemLink) then
        isSameEquipped = true
        equippedScore = hoveredScore
      elseif not eq then
        isEmptySlot = true
      else
        equippedScore = Scorer.ScoreItem(eq, spec, effWeights, role)
        equippedItems = { eq }
        if slotID == 16 and eq.equipLoc == "INVTYPE_2HWEAPON" then
          slotNote = L.SLOT_TWO_HAND
        end
      end
    end
  end

  local status
  local pctDiff = 0
  local delta = hoveredScore - equippedScore
  local threshold = db.sidegradeThreshold or 1.0

  if isBestOwned then
    status = "best_owned"
    if equippedScore > 0.01 then
      pctDiff = (delta / equippedScore) * 100
    end
  elseif isSameEquipped then
    status = (baseKind == "saved" or baseKind == "eqset") and "in_set" or "equipped"
  elseif hoveredScore <= 0.01 and item.hasUnscoredEffect then
    status = "unscored"
  elseif isEmptySlot then
    status = (hoveredScore > 0.01) and "empty" or "sidegrade"
  elseif equippedScore <= 0.01 then
    if hoveredScore > 0.01 then
      status = "upgrade"
      pctDiff = 100
    else
      status = "sidegrade"
      pctDiff = 0
    end
  else
    pctDiff = (delta / equippedScore) * 100
    if pctDiff > threshold then
      status = "upgrade"
    elseif pctDiff < -threshold then
      status = "downgrade"
    else
      status = "sidegrade"
    end
  end

  local breakdown = nil
  if status ~= "equipped" and status ~= "in_set" then
    breakdown = buildTopDeltas(item, equippedItems, effWeights, spec)
  end

  return {
    status = status,
    pctDiff = pctDiff,
    score = hoveredScore,
    equippedScore = equippedScore,
    delta = delta,
    spec = spec,
    specState = specState,
    mode = mode,
    baseKind = baseKind,
    baseTag = baseTag,
    slotNote = slotNote,
    usableAt40 = usableAt40,
    hasUnscoredEffect = item.hasUnscoredEffect,
    breakdown = breakdown,
    item = item,
  }
end
