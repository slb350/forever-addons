local _, ns = ...

local Parser = {}
ns.Parser = Parser

local function isSecret(v)
  return issecretvalue ~= nil and issecretvalue(v)
end

local function safeString(v)
  if v == nil or isSecret(v) or type(v) ~= "string" then
    return nil
  end
  return v
end

local function safeNumber(v)
  if v == nil or isSecret(v) or type(v) ~= "number" then
    return nil
  end
  return v
end

-- Maps C_Item.GetItemStats keys -> canonical stat key + whether value is a level-60 rating.
local STAT_KEY_MAP = {
  ITEM_MOD_STRENGTH_SHORT = { key = "STR" },
  ITEM_MOD_AGILITY_SHORT = { key = "AGI" },
  ITEM_MOD_STAMINA_SHORT = { key = "STA" },
  ITEM_MOD_INTELLECT_SHORT = { key = "INT" },
  ITEM_MOD_SPIRIT_SHORT = { key = "SPI" },
  ITEM_MOD_ATTACK_POWER_SHORT = { key = "AP" },
  ITEM_MOD_RANGED_ATTACK_POWER_SHORT = { key = "RAP" },
  ITEM_MOD_FERAL_ATTACK_POWER_SHORT = { key = "FERAL_AP" },
  ITEM_MOD_SPELL_POWER_SHORT = { key = "SP" },
  ITEM_MOD_SPELL_DAMAGE_DONE_SHORT = { key = "SP" },
  ITEM_MOD_SPELL_HEALING_DONE_SHORT = { key = "HEAL" },
  ITEM_MOD_MANA_REGENERATION_SHORT = { key = "MP5" },
  ITEM_MOD_HEALTH_REGEN_SHORT = { key = "HP5" },
  ITEM_MOD_SPELL_PENETRATION_SHORT = { key = "SPELL_PEN" },
  ITEM_MOD_ARMOR_PENETRATION_RATING_SHORT = { key = "ARMOR_PEN" },
  ITEM_MOD_BLOCK_VALUE_SHORT = { key = "BLOCK_VALUE" },
  ITEM_MOD_EXTRA_ARMOR_SHORT = { key = "EXTRA_ARMOR" },
  RESISTANCE0_NAME = { key = "ARMOR" },
  ITEM_MOD_DAMAGE_PER_SECOND_SHORT = { key = "DPS" },

  -- Rating keys (converted to % at 60 only if tooltip didn't supply %)
  ITEM_MOD_HIT_RATING_SHORT = { key = "HIT", rating = true },
  ITEM_MOD_HIT_MELEE_RATING_SHORT = { key = "HIT", rating = true },
  ITEM_MOD_HIT_RANGED_RATING_SHORT = { key = "HIT", rating = true },
  ITEM_MOD_HIT_SPELL_RATING_SHORT = { key = "HIT", rating = true },
  ITEM_MOD_CRIT_RATING_SHORT = { key = "CRIT", rating = true },
  ITEM_MOD_CRIT_MELEE_RATING_SHORT = { key = "CRIT", rating = true },
  ITEM_MOD_CRIT_RANGED_RATING_SHORT = { key = "CRIT", rating = true },
  ITEM_MOD_CRIT_SPELL_RATING_SHORT = { key = "CRIT", rating = true },
  ITEM_MOD_HASTE_RATING_SHORT = { key = "HASTE", rating = true },
  ITEM_MOD_HASTE_MELEE_RATING_SHORT = { key = "HASTE", rating = true },
  ITEM_MOD_HASTE_RANGED_RATING_SHORT = { key = "HASTE", rating = true },
  ITEM_MOD_HASTE_SPELL_RATING_SHORT = { key = "HASTE", rating = true },
  ITEM_MOD_EXPERTISE_RATING_SHORT = { key = "EXPERTISE", rating = true },
  ITEM_MOD_DODGE_RATING_SHORT = { key = "DODGE", rating = true },
  ITEM_MOD_PARRY_RATING_SHORT = { key = "PARRY", rating = true },
  ITEM_MOD_BLOCK_RATING_SHORT = { key = "BLOCK", rating = true },
  ITEM_MOD_DEFENSE_SKILL_RATING_SHORT = { key = "DEFENSE", rating = true },
}

local SCHOOL_KEY = {
  fire = "FIRE_SP",
  frost = "FROST_SP",
  arcane = "ARCANE_SP",
  shadow = "SHADOW_SP",
  nature = "NATURE_SP",
  holy = "HOLY_SP",
}

local RANGED_EQUIP_LOCS = {
  INVTYPE_RANGED = true,
  INVTYPE_RANGEDRIGHT = true,
  INVTYPE_THROWN = true,
}

local LINE_TYPE_ENCHANT = 15
local LINE_TYPE_ON_USE = 44
local LINE_TYPE_ON_EQUIP = 45
local LINE_TYPE_ON_PROC = 46
local LINE_TYPE_FLAVOR = 37
local LINE_TYPE_SELL = 11
local LINE_TYPE_BINDING = 20
local LINE_TYPE_NAME = 22

local function addStat(tbl, key, amount)
  if not amount or amount == 0 then
    return
  end
  tbl[key] = (tbl[key] or 0) + amount
end

local function parseNumber(s)
  if not s then
    return nil
  end
  local cleaned = s:gsub(",", "")
  return tonumber(cleaned)
end

-- Parses one tooltip text string into stats. Returns true if the line contributed a recognized stat.
local function parseLineText(rawText, equipLoc, stats)
  local text = safeString(rawText)
  if not text or text == "" then
    return false
  end
  local lower = strlower and strlower(text) or string.lower(text)
  local matched = false

  -- Weapon speed: "Speed 3.40"
  local speed = lower:match("^speed%s+(%d+%.?%d*)")
  if speed then
    stats.SPEED = parseNumber(speed)
    return true
  end

  -- Weapon DPS: "(42.5 damage per second)"
  local dps = lower:match("%((%d+%.?%d*)%s+damage per second%)")
  if dps then
    local val = parseNumber(dps)
    if RANGED_EQUIP_LOCS[equipLoc] then
      stats.RANGED_DPS = val
    else
      stats.DPS = val
    end
    return true
  end

  -- Base Armor: "340 Armor"
  local baseArmor = lower:match("^(%d[%d,]*)%s+armor$")
  if baseArmor then
    addStat(stats, "ARMOR", parseNumber(baseArmor))
    return true
  end

  -- Shield block value line: "42 Block"
  local shieldBlock = lower:match("^(%d[%d,]*)%s+block$")
  if shieldBlock then
    addStat(stats, "BLOCK_VALUE", parseNumber(shieldBlock))
    return true
  end

  -- Primary & simple +X lines: "+12 Strength", "+150 Armor", "+2.0% Hit", etc.
  local plusPct, pctLabel = lower:match("^%+(%d+%.?%d*)%%%s+(.+)$")
  if plusPct and pctLabel then
    local val = parseNumber(plusPct)
    if pctLabel:find("hit") then
      addStat(stats, "HIT", val)
      return true
    elseif pctLabel:find("crit") then
      addStat(stats, "CRIT", val)
      return true
    elseif pctLabel:find("haste") then
      addStat(stats, "HASTE", val)
      return true
    elseif pctLabel:find("expertise") then
      addStat(stats, "EXPERTISE", val)
      return true
    elseif pctLabel:find("dodge") then
      addStat(stats, "DODGE", val)
      return true
    elseif pctLabel:find("parry") then
      addStat(stats, "PARRY", val)
      return true
    elseif pctLabel:find("block") then
      addStat(stats, "BLOCK", val)
      return true
    end
  end

  local plusNum, statLabel = lower:match("^%+(%d[%d,]*)%s+(.+)$")
  if plusNum and statLabel then
    local val = parseNumber(plusNum)
    if statLabel == "strength" then
      addStat(stats, "STR", val); return true
    elseif statLabel == "agility" then
      addStat(stats, "AGI", val); return true
    elseif statLabel == "stamina" then
      addStat(stats, "STA", val); return true
    elseif statLabel == "intellect" then
      addStat(stats, "INT", val); return true
    elseif statLabel == "spirit" then
      addStat(stats, "SPI", val); return true
    elseif statLabel == "armor" then
      addStat(stats, "EXTRA_ARMOR", val); return true
    elseif statLabel:find("ranged attack power") then
      addStat(stats, "RAP", val); return true
    elseif statLabel:find("attack power in cat") then
      addStat(stats, "FERAL_AP", val); return true
    elseif statLabel == "attack power" then
      addStat(stats, "AP", val); return true
    elseif statLabel == "spell power" or statLabel == "spell damage and healing" or statLabel == "damage and healing spells" then
      addStat(stats, "SP", val); return true
    elseif statLabel == "healing" or statLabel == "healing spells" or statLabel == "healing power" then
      addStat(stats, "HEAL", val); return true
    elseif statLabel == "defense" then
      addStat(stats, "DEFENSE", val); return true
    elseif statLabel:find("hit rating") then
      addStat(stats, "HIT", val / ns.Weights.RATING_PER_PERCENT.HIT); return true
    elseif statLabel:find("crit") and statLabel:find("rating") then
      addStat(stats, "CRIT", val / ns.Weights.RATING_PER_PERCENT.CRIT); return true
    elseif statLabel:find("haste rating") then
      addStat(stats, "HASTE", val / ns.Weights.RATING_PER_PERCENT.HASTE); return true
    elseif statLabel:find("expertise rating") then
      addStat(stats, "EXPERTISE", val / ns.Weights.RATING_PER_PERCENT.EXPERTISE); return true
    elseif statLabel:find("armor penetration") then
      addStat(stats, "ARMOR_PEN", val); return true
    elseif statLabel:find("spell penetration") then
      addStat(stats, "SPELL_PEN", val); return true
    else
      local school = statLabel:match("^(%a+)%s+spell%s+damage")
      if school and SCHOOL_KEY[school] then
        addStat(stats, SCHOOL_KEY[school], val); return true
      end
    end
  end

  -- Equip: lines (strip leading "equip: ")
  local body = lower:match("^equip:%s*(.+)$") or lower

  -- Combined healing + lower spell damage:
  -- "Increases healing done by up to 55 and damage done by up to 18 for all magical spells and effects."
  local healVal, dmgVal = body:match("increases healing done by up to (%d+) and damage done by up to (%d+)")
  if healVal and dmgVal then
    addStat(stats, "HEAL", parseNumber(healVal))
    addStat(stats, "SP", parseNumber(dmgVal))
    return true
  end

  -- Unified spell damage and healing:
  local spVal = body:match("increases damage and healing done by magical spells and effects by up to (%d+)")
    or body:match("increases spell power by (%d+)")
    or body:match("increases spell damage and healing by up to (%d+)")
  if spVal then
    addStat(stats, "SP", parseNumber(spVal))
    return true
  end

  -- Healing only:
  local healOnly = body:match("increases healing done by spells and effects by up to (%d+)")
    or body:match("increases healing done by up to (%d+)")
    or body:match("increases healing power by (%d+)")
  if healOnly then
    addStat(stats, "HEAL", parseNumber(healOnly))
    return true
  end

  -- School spell damage:
  local school, schoolVal = body:match("increases damage done by (%a+) spells and effects by up to (%d+)")
  if school and schoolVal and SCHOOL_KEY[school] then
    addStat(stats, SCHOOL_KEY[school], parseNumber(schoolVal))
    return true
  end

  -- Feral / Ranged / Melee AP:
  local fap = body:match("%+(%d+) attack power in cat")
  if fap then
    addStat(stats, "FERAL_AP", parseNumber(fap))
    return true
  end
  local rap = body:match("increases ranged attack power by (%d+)") or body:match("%+(%d+) ranged attack power")
  if rap then
    addStat(stats, "RAP", parseNumber(rap))
    return true
  end
  local ap = body:match("increases attack power by (%d+)") or body:match("^%+(%d+) attack power")
  if ap then
    addStat(stats, "AP", parseNumber(ap))
    return true
  end

  -- Percent secondaries on Equip lines:
  local hitPct = body:match("hit chance.*by (%d+%.?%d*)%%")
    or body:match("chance to hit.*by (%d+%.?%d*)%%")
  if hitPct then
    addStat(stats, "HIT", parseNumber(hitPct))
    matched = true
  end

  local critPct = body:match("critical strike.*by (%d+%.?%d*)%%")
  if critPct then
    addStat(stats, "CRIT", parseNumber(critPct))
    matched = true
  end

  local hastePct = body:match("haste.*by (%d+%.?%d*)%%")
    or body:match("attack and casting speed by (%d+%.?%d*)%%")
    or body:match("attack speed by (%d+%.?%d*)%%")
    or body:match("casting speed by (%d+%.?%d*)%%")
  if hastePct then
    addStat(stats, "HASTE", parseNumber(hastePct))
    matched = true
  end

  local expPct = body:match("expertise.*by (%d+%.?%d*)%%")
  if expPct then
    addStat(stats, "EXPERTISE", parseNumber(expPct))
    matched = true
  end

  local dodgePct = body:match("chance to dodge.*by (%d+%.?%d*)%%")
  if dodgePct then
    addStat(stats, "DODGE", parseNumber(dodgePct))
    matched = true
  end

  local parryPct = body:match("chance to parry.*by (%d+%.?%d*)%%")
  if parryPct then
    addStat(stats, "PARRY", parseNumber(parryPct))
    matched = true
  end

  local blockPct = body:match("chance to block.*by (%d+%.?%d*)%%")
  if blockPct then
    addStat(stats, "BLOCK", parseNumber(blockPct))
    matched = true
  end

  if matched then
    return true
  end

  -- Rating fallback on Equip lines:
  local hitRat = body:match("hit rating by (%d+)")
  if hitRat then
    addStat(stats, "HIT", parseNumber(hitRat) / ns.Weights.RATING_PER_PERCENT.HIT); return true
  end
  local critRat = body:match("critical strike rating by (%d+)")
  if critRat then
    addStat(stats, "CRIT", parseNumber(critRat) / ns.Weights.RATING_PER_PERCENT.CRIT); return true
  end
  local hasteRat = body:match("haste rating by (%d+)")
  if hasteRat then
    addStat(stats, "HASTE", parseNumber(hasteRat) / ns.Weights.RATING_PER_PERCENT.HASTE); return true
  end
  local expRat = body:match("expertise rating by (%d+)")
  if expRat then
    addStat(stats, "EXPERTISE", parseNumber(expRat) / ns.Weights.RATING_PER_PERCENT.EXPERTISE); return true
  end

  -- MP5 / HP5:
  local mp5 = body:match("restores (%d+) mana per 5 sec")
  if mp5 then
    addStat(stats, "MP5", parseNumber(mp5)); return true
  end
  local hp5 = body:match("restores (%d+) health per 5 sec")
  if hp5 then
    addStat(stats, "HP5", parseNumber(hp5)); return true
  end

  -- Defense / Block Value / Penetration:
  local def = body:match("increased defense %+(%d+)") or body:match("increases defense by (%d+)")
  if def then
    addStat(stats, "DEFENSE", parseNumber(def)); return true
  end
  local bv = body:match("block value of your shield by (%d+)") or body:match("increases block value by (%d+)")
  if bv then
    addStat(stats, "BLOCK_VALUE", parseNumber(bv)); return true
  end
  local spen = body:match("decreases the magical resistances.*by (%d+)") or body:match("increases spell penetration by (%d+)")
  if spen then
    addStat(stats, "SPELL_PEN", parseNumber(spen)); return true
  end
  local apen = body:match("ignore (%d+) of your opponent") or body:match("increases armor penetration by (%d+)")
  if apen then
    addStat(stats, "ARMOR_PEN", parseNumber(apen)); return true
  end

  return false
end

local function fetchTooltipLines(itemLink)
  if not (C_TooltipInfo and C_TooltipInfo.GetHyperlink) then
    return nil
  end
  local data = C_TooltipInfo.GetHyperlink(itemLink)
  if data and not isSecret(data) and type(data.lines) == "table" then
    return data.lines
  end
  return nil
end

-- Parses an itemLink (and optional TooltipData lines) into a normalized item descriptor.
function Parser.ParseItem(itemLink, tooltipLines, ignoreEnchants)
  itemLink = safeString(itemLink)
  if not itemLink then
    return nil
  end

  local itemID, equipLoc, classID, subClassID, itemLevel, itemMinLevel, itemName

  if C_Item and C_Item.GetItemInfoInstant then
    local id, _, _, loc, _, cid, scid = C_Item.GetItemInfoInstant(itemLink)
    itemID = safeNumber(id)
    equipLoc = safeString(loc)
    classID = safeNumber(cid)
    subClassID = safeNumber(scid)
  end

  if C_Item and C_Item.GetItemInfo then
    local name, _, _, ilvl, minLvl, _, _, _, loc, _, _, cid, scid = C_Item.GetItemInfo(itemLink)
    itemName = safeString(name)
    itemLevel = safeNumber(ilvl)
    itemMinLevel = safeNumber(minLvl)
    equipLoc = equipLoc or safeString(loc)
    classID = classID or safeNumber(cid)
    subClassID = subClassID or safeNumber(scid)
  end

  if not equipLoc or equipLoc == "" or equipLoc == "INVTYPE_NON_EQUIP_IGNORE" or equipLoc == "INVTYPE_BAG" or equipLoc == "INVTYPE_TABARD" or equipLoc == "INVTYPE_BODY" then
    return nil
  end

  local stats = {}
  local hasUnscoredEffect = false
  local classRestriction = nil

  local lines = (type(tooltipLines) == "table" and #tooltipLines > 0) and tooltipLines or fetchTooltipLines(itemLink)
  if type(lines) == "table" then
    for _, line in ipairs(lines) do
      if type(line) == "table" and not isSecret(line) then
        local ltype = safeNumber(line.type)
        local skip = false
        if ltype == LINE_TYPE_FLAVOR or ltype == LINE_TYPE_SELL or ltype == LINE_TYPE_BINDING or ltype == LINE_TYPE_NAME then
          skip = true
        elseif ignoreEnchants and ltype == LINE_TYPE_ENCHANT then
          skip = true
        end

        if not skip then
          local left = safeString(line.leftText)
          local right = safeString(line.rightText)

          if left then
            local classesList = left:match("^Classes:%s*(.+)$")
            if classesList then
              classRestriction = classesList
            else
              local leftMatched = parseLineText(left, equipLoc, stats)
              if not leftMatched then
                local lowerLeft = strlower and strlower(left) or string.lower(left)
                if ltype == LINE_TYPE_ON_USE or ltype == LINE_TYPE_ON_PROC
                  or lowerLeft:match("^use:")
                  or lowerLeft:match("^chance on hit:")
                  or (ltype == LINE_TYPE_ON_EQUIP and lowerLeft:match("^equip:"))
                  or (lowerLeft:match("^equip:") and not lowerLeft:find("resistance"))
                then
                  hasUnscoredEffect = true
                end
              end
            end
          end

          if right then
            parseLineText(right, equipLoc, stats)
          end
        end
      end
    end
  end

  -- Merge C_Item.GetItemStats for any stat not already captured by tooltip lines.
  local rawStats = nil
  if C_Item and C_Item.GetItemStats then
    rawStats = C_Item.GetItemStats(itemLink)
  end
  if type(rawStats) == "table" and not isSecret(rawStats) then
    -- Handle Blizzard's duplicated SPELL_DAMAGE_DONE + SPELL_HEALING_DONE cleanly:
    local rawDmg = safeNumber(rawStats.ITEM_MOD_SPELL_DAMAGE_DONE_SHORT) or 0
    local rawHeal = safeNumber(rawStats.ITEM_MOD_SPELL_HEALING_DONE_SHORT) or 0
    if rawDmg > 0 and stats.SP == nil then
      stats.SP = rawDmg
    end
    if rawHeal > 0 and stats.HEAL == nil then
      if rawDmg == 0 or rawHeal > rawDmg then
        stats.HEAL = rawHeal
      end
    end

    for apiKey, rawVal in pairs(rawStats) do
      local val = safeNumber(rawVal)
      local map = STAT_KEY_MAP[apiKey]
      if map and val and val ~= 0 and apiKey ~= "ITEM_MOD_SPELL_DAMAGE_DONE_SHORT" and apiKey ~= "ITEM_MOD_SPELL_HEALING_DONE_SHORT" then
        local destKey = map.key
        if destKey == "DPS" and RANGED_EQUIP_LOCS[equipLoc] then
          destKey = "RANGED_DPS"
        end
        if stats[destKey] == nil then
          if map.rating then
            local denom = ns.Weights.RATING_PER_PERCENT[destKey] or 10
            stats[destKey] = val / denom
          else
            stats[destKey] = val
          end
        end
      end
    end
  end

  return {
    itemID = itemID,
    itemLink = itemLink,
    itemName = itemName,
    itemLevel = itemLevel or 0,
    itemMinLevel = itemMinLevel or 0,
    equipLoc = equipLoc,
    classID = classID,
    subClassID = subClassID,
    stats = stats,
    hasUnscoredEffect = hasUnscoredEffect,
    classRestriction = classRestriction,
  }
end
