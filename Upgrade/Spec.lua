local _, ns = ...

local Spec = {}
ns.Spec = Spec

local cached = nil

local function isSecret(v)
  return issecretvalue ~= nil and issecretvalue(v)
end

local function safeNumber(v)
  if v == nil or isSecret(v) or type(v) ~= "number" then
    return nil
  end
  return v
end

local function safeString(v)
  if v == nil or isSecret(v) or type(v) ~= "string" then
    return nil
  end
  return v
end

-- Talents used to distinguish sub-specs that share a tree (Feral Bear vs Cat)
-- or to classify specs if C_Traits groups are not split into 3 explicit trees.
local FERAL_BEAR_TALENTS = {
  ["thick hide"] = 2,
  ["feral instinct"] = 2,
  ["survival of the fittest"] = 3,
  ["protector of the pack"] = 3,
  ["primal tenacity"] = 2,
  ["frenzied regeneration"] = 3,
  ["brutal impact"] = 1,
  ["lacerate"] = 3,
  ["dire bear form"] = 2,
}

local FERAL_CAT_TALENTS = {
  ["ferocious bite"] = 2,
  ["predatory strikes"] = 1,
  ["blood frenzy"] = 2,
  ["savage fury"] = 2,
  ["sharpened claws"] = 2,
  ["primal fury"] = 1,
  ["king of the jungle"] = 3,
  ["tigers fury"] = 2,
  ["tiger's fury"] = 2,
  ["shredding attacks"] = 2,
  ["improved shred"] = 2,
  ["predatory instincts"] = 3,
}

local TREE_TO_SPEC = {
  WARRIOR = { "arms", "fury", "protection" },
  PALADIN = { "holy", "protection", "retribution" },
  HUNTER = { "beastmastery", "marksmanship", "survival" },
  ROGUE = { "assassination", "combat", "subtlety" },
  PRIEST = { "discipline", "holy", "shadow" },
  SHAMAN = { "elemental", "enhancement", "restoration" },
  MAGE = { "arcane", "fire", "frost" },
  WARLOCK = { "affliction", "demonology", "destruction" },
  DRUID = { "balance", "feral_cat", "restoration" },
}

-- Signature talent names used as secondary classification when group/tree indices are unavailable.
local SPEC_SIGNATURES = {
  WARRIOR = {
    arms = { "mortal strike", "sweeping strikes", "anger management", "deep wounds", "impale", "bloodthrill", "weaponmaster" },
    fury = { "bloodthirst", "flurry", "cruelty", "death wish", "enrage", "dual wield specialization", "rampage" },
    protection = { "shield slam", "shield specialization", "defiance", "last stand", "concussion blow", "toughness", "anticipation", "devastate" },
  },
  PALADIN = {
    holy = { "holy shock", "divine favor", "illumination", "holy power", "divine intellect", "spiritual focus" },
    protection = { "holy shield", "blessing of sanctuary", "redoubt", "shield specialization", "reckoning", "ardent defender", "shieldsworn", "seal of fury" },
    retribution = { "seal of command", "repentance", "vengeance", "conviction", "sanctity aura", "crusader strike", "unsealed wrath", "two-handed weapon specialization" },
  },
  HUNTER = {
    beastmastery = { "bestial wrath", "intimidation", "frenzy", "ferocity", "unleashed fury", "spirit bond" },
    marksmanship = { "trueshot aura", "scatter shot", "mortal shots", "lethal shots", "aimed shot", "barrage", "lone wolf" },
    survival = { "wyvern sting", "counterattack", "lightning reflexes", "killer instinct", "deterrence", "savage strikes" },
  },
  ROGUE = {
    assassination = { "cold blood", "seal fate", "mutilate", "malice", "lethality", "vile poisons", "vigor" },
    combat = { "adrenaline rush", "blade flurry", "weapon expertise", "aggression", "precision", "combat potency", "dual wield specialization" },
    subtlety = { "preparation", "premeditation", "hemorrhage", "serrated blades", "initiative", "ghostly strike", "death mark" },
  },
  PRIEST = {
    discipline = { "power infusion", "inner focus", "divine spirit", "mental agility", "meditation", "mental strength" },
    holy = { "lightwell", "spiritual guidance", "spirit of redemption", "holy specialization", "spiritual healing", "divine fury" },
    shadow = { "shadowform", "vampiric embrace", "mind flay", "shadow weaving", "darkness", "shadow focus", "silence" },
  },
  SHAMAN = {
    elemental = { "elemental mastery", "elemental fury", "call of thunder", "concussion", "convection", "lightning mastery" },
    enhancement = { "stormstrike", "flurry", "thundering strikes", "shamanistic focus", "dual wield", "unleashed rage", "weapon mastery" },
    restoration = { "mana tide totem", "nature's swiftness", "purification", "tidal mastery", "ancestral healing", "restorative totems" },
  },
  MAGE = {
    arcane = { "arcane power", "presence of mind", "arcane mind", "arcane instability", "clearcasting", "arcane concentration" },
    fire = { "combustion", "blast wave", "pyroblast", "ignite", "critical mass", "fire power", "improved fireball" },
    frost = { "ice barrier", "ice block", "cold snap", "shatter", "piercing ice", "winter's chill", "elemental precision" },
  },
  WARLOCK = {
    affliction = { "dark pact", "siphon life", "nightfall", "shadow mastery", "suppression", "improved corruption", "unstable affliction" },
    demonology = { "soul link", "demonic sacrifice", "fel domination", "master demonologist", "demonic embrace", "felguard" },
    destruction = { "conflagrate", "ruin", "shadowburn", "emberstorm", "devastation", "bane", "improved shadow bolt" },
  },
  DRUID = {
    balance = { "moonkin form", "eclipse", "vengeance", "moonfury", "starlight wrath", "nature's grace", "insect swarm" },
    feral_cat = { "feral swiftness", "sharpened claws", "blood frenzy", "savage fury", "faerie fire (feral)", "leader of the pack", "heart of the wild", "predatory strikes" },
    restoration = { "swiftmend", "nature's swiftness", "gift of nature", "improved rejuvenation", "reflection", "tranquil spirit", "tree of life" },
  },
}

local function getSpellName(spellID)
  if not spellID or not (C_Spell and C_Spell.GetSpellInfo) then
    return nil
  end
  local info = C_Spell.GetSpellInfo(spellID)
  if info and not isSecret(info) then
    return safeString(info.name)
  end
  return nil
end

local function getActiveTraitConfigID()
  if C_ClassTalents and C_ClassTalents.GetActiveConfigID then
    local id = safeNumber(C_ClassTalents.GetActiveConfigID())
    if id and id > 0 then
      return id
    end
  end
  if C_SpecializationInfo and C_SpecializationInfo.GetActiveSpecGroup and C_SpecializationInfo.GetCombatConfigIDForSpecGroup then
    local group = safeNumber(C_SpecializationInfo.GetActiveSpecGroup())
    if group then
      local id = safeNumber(C_SpecializationInfo.GetCombatConfigIDForSpecGroup(group))
      if id and id > 0 then
        return id
      end
    end
  end
  if C_Traits and C_Traits.GetConfigsByType and Enum and Enum.TraitConfigType and Enum.TraitConfigType.Combat then
    local ids = C_Traits.GetConfigsByType(Enum.TraitConfigType.Combat)
    if type(ids) == "table" and safeNumber(ids[1]) then
      return ids[1]
    end
  end
  return nil
end

local function resolveGroupOrder(treeID)
  local groupToIndex = {}
  if not (C_Traits and C_Traits.GetGroupDisplayInfoByTreeID) then
    return groupToIndex
  end
  local infos = C_Traits.GetGroupDisplayInfoByTreeID(treeID)
  if type(infos) ~= "table" then
    return groupToIndex
  end
  local ordered = {}
  for idx, info in ipairs(infos) do
    if type(info) == "table" and not isSecret(info) then
      local gid = safeNumber(info.groupID) or safeNumber(info.ID)
      if gid then
        ordered[#ordered + 1] = {
          gid = gid,
          order = safeNumber(info.orderIndex) or safeNumber(info.index) or idx,
        }
      end
    end
  end
  table.sort(ordered, function(a, b)
    if a.order ~= b.order then
      return a.order < b.order
    end
    return a.gid < b.gid
  end)
  for i, entry in ipairs(ordered) do
    if i <= 3 then
      groupToIndex[entry.gid] = i
    end
  end
  return groupToIndex
end

local function readTraitsTalents()
  if not (C_Traits and C_Traits.GetConfigInfo and C_Traits.GetTreeNodes and C_Traits.GetNodeInfo) then
    return nil
  end
  local configID = getActiveTraitConfigID()
  if not configID then
    return nil
  end
  local cfg = C_Traits.GetConfigInfo(configID)
  if not cfg or isSecret(cfg) or type(cfg.treeIDs) ~= "table" or #cfg.treeIDs == 0 then
    return nil
  end

  local treePoints = { 0, 0, 0 }
  local learned = {}
  local totalPoints = 0
  local hasExplicitTreeSplit = (#cfg.treeIDs == 3)

  for treeIdx, treeID in ipairs(cfg.treeIDs) do
    local groupToIndex = hasExplicitTreeSplit and nil or resolveGroupOrder(treeID)
    local nodes = C_Traits.GetTreeNodes(treeID)
    if type(nodes) == "table" then
      for _, nodeID in ipairs(nodes) do
        local node = C_Traits.GetNodeInfo(configID, nodeID)
        if node and not isSecret(node) then
          local ranks = safeNumber(node.ranksPurchased) or safeNumber(node.activeRank) or 0
          if ranks > 0 then
            totalPoints = totalPoints + ranks
            local bucket = nil
            if hasExplicitTreeSplit and treeIdx <= 3 then
              bucket = treeIdx
            elseif groupToIndex and type(node.groupIDs) == "table" then
              for _, gid in ipairs(node.groupIDs) do
                if groupToIndex[gid] then
                  bucket = groupToIndex[gid]
                  break
                end
              end
            end
            if bucket then
              treePoints[bucket] = (treePoints[bucket] or 0) + ranks
            end

            -- Extract talent name for sub-spec detection (e.g. Bear vs Cat) and signature fallback.
            local entryID = nil
            if node.activeEntry and not isSecret(node.activeEntry) then
              entryID = safeNumber(node.activeEntry.entryID)
            elseif type(node.entryIDs) == "table" then
              entryID = safeNumber(node.entryIDs[1])
            end
            if entryID and C_Traits.GetEntryInfo and C_Traits.GetDefinitionInfo then
              local entry = C_Traits.GetEntryInfo(configID, entryID)
              local defID = entry and not isSecret(entry) and safeNumber(entry.definitionID) or nil
              if defID then
                local def = C_Traits.GetDefinitionInfo(defID)
                if def and not isSecret(def) then
                  local name = safeString(def.overrideName)
                  if not name or name == "" then
                    local sid = safeNumber(def.spellID) or safeNumber(def.overriddenSpellID)
                    name = getSpellName(sid)
                  end
                  if name and name ~= "" then
                    local key = strlower and strlower(name) or string.lower(name)
                    learned[key] = (learned[key] or 0) + ranks
                  end
                end
              end
            end
          end
        end
      end
    end
  end

  return {
    source = "C_Traits",
    treePoints = treePoints,
    totalPoints = totalPoints,
    learned = learned,
  }
end

local function readClassicTalents()
  if not (GetNumTalentTabs and GetTalentTabInfo) then
    return nil
  end
  local numTabs = safeNumber(GetNumTalentTabs(false))
  if not numTabs or numTabs <= 0 then
    return nil
  end

  local treePoints = { 0, 0, 0 }
  local learned = {}
  local totalPoints = 0

  for tab = 1, math.min(numTabs, 3) do
    local _, _, spent = GetTalentTabInfo(tab, false)
    local pts = safeNumber(spent) or 0
    local counted = 0
    if GetNumTalents and GetTalentInfo then
      local numTalents = safeNumber(GetNumTalents(tab, false)) or 0
      for i = 1, numTalents do
        local name, _, _, _, rank = GetTalentInfo(tab, i, false)
        name = safeString(name)
        rank = safeNumber(rank) or 0
        if rank > 0 then
          counted = counted + rank
          if name and name ~= "" then
            local key = strlower and strlower(name) or string.lower(name)
            learned[key] = (learned[key] or 0) + rank
          end
        end
      end
    end
    if pts == 0 and counted > 0 then
      pts = counted
    end
    treePoints[tab] = pts
    totalPoints = totalPoints + pts
  end

  return {
    source = "ClassicTalents",
    treePoints = treePoints,
    totalPoints = totalPoints,
    learned = learned,
  }
end

local function classifyFeralSubSpec(learned)
  local bearScore = 0
  local catScore = 0
  for name, ranks in pairs(learned) do
    if FERAL_BEAR_TALENTS[name] then
      bearScore = bearScore + FERAL_BEAR_TALENTS[name] * ranks
    end
    if FERAL_CAT_TALENTS[name] then
      catScore = catScore + FERAL_CAT_TALENTS[name] * ranks
    end
  end
  if bearScore > catScore then
    return "feral_bear"
  end
  return "feral_cat"
end

local function classifyBySignatures(classFile, learned)
  local classSigs = SPEC_SIGNATURES[classFile]
  if not classSigs then
    return nil
  end
  local bestKey = nil
  local bestScore = 0
  for specKey, names in pairs(classSigs) do
    local score = 0
    for _, talentName in ipairs(names) do
      if learned[talentName] then
        score = score + learned[talentName]
      end
    end
    if score > bestScore then
      bestScore = score
      bestKey = specKey
    end
  end
  return bestKey
end

function Spec.Invalidate()
  cached = nil
end

function Spec.Detect()
  local classFile = nil
  if UnitClass then
    local _, cf = UnitClass("player")
    classFile = safeString(cf)
  end
  classFile = classFile or "WARRIOR"
  local level = safeNumber(UnitLevel and UnitLevel("player")) or 1

  local override = (ns.charDb and ns.charDb.specOverride) or (ns.db and ns.db.specOverride) or "auto"
  if override and override ~= "auto" then
    local classSpecs = ns.Weights.SPECS[classFile]
    local spec = classSpecs and classSpecs[override] or nil
    if spec then
      cached = {
        classFile = classFile,
        level = level,
        spec = spec,
        isDefault = false,
        source = "override",
        treePoints = { 0, 0, 0 },
        totalPoints = 0,
      }
      return cached
    end
  end

  local data = readTraitsTalents()
  if not data or data.totalPoints == 0 then
    local classic = readClassicTalents()
    if classic and (not data or classic.totalPoints > data.totalPoints) then
      data = classic
    end
  end

  if not data or data.totalPoints == 0 then
    local defaultSpec = ns.Weights.GetSpec(classFile, nil)
    cached = {
      classFile = classFile,
      level = level,
      spec = defaultSpec,
      isDefault = true,
      source = data and (data.source .. " (0 pts)") or "default",
      treePoints = { 0, 0, 0 },
      totalPoints = 0,
    }
    return cached
  end

  local tp = data.treePoints
  local maxTab = 0
  local maxPts = 0
  for i = 1, 3 do
    if (tp[i] or 0) > maxPts then
      maxPts = tp[i]
      maxTab = i
    end
  end

  local specKey
  if maxPts > 0 then
    local map = TREE_TO_SPEC[classFile]
    specKey = map and map[maxTab] or nil
  else
    specKey = classifyBySignatures(classFile, data.learned)
  end

  if classFile == "DRUID" and specKey == "feral_cat" then
    specKey = classifyFeralSubSpec(data.learned)
  end

  local spec = ns.Weights.GetSpec(classFile, specKey)
  cached = {
    classFile = classFile,
    level = level,
    spec = spec,
    isDefault = (specKey == nil),
    source = data.source,
    treePoints = tp,
    totalPoints = data.totalPoints,
    learned = data.learned,
  }
  return cached
end

function Spec.GetCurrent()
  if not cached then
    return Spec.Detect()
  end
  return cached
end

function Spec.GetMode(level)
  local mode = ns.db and ns.db.weightMode or "auto"
  if mode == "leveling" or mode == "raid" then
    return mode
  end
  local lvl = level or (cached and cached.level) or safeNumber(UnitLevel and UnitLevel("player")) or 1
  return (lvl >= 60) and "raid" or "leveling"
end

-- Reads player's current Hit% and Expertise% safely for optional level-60 cap tapering.
function Spec.GetLiveCaps(spec)
  local hit = 0
  local expertise = 0

  if spec and spec.role == "caster" then
    if GetSpellHitModifier then
      hit = safeNumber(GetSpellHitModifier()) or 0
    end
    if hit == 0 and GetCombatRatingBonus then
      -- CR_HIT_SPELL = 8 (or unified CR_HIT_MELEE = 6)
      hit = safeNumber(GetCombatRatingBonus(8)) or safeNumber(GetCombatRatingBonus(6)) or 0
    end
  else
    if GetHitModifier then
      hit = safeNumber(GetHitModifier()) or 0
    end
    if hit == 0 and GetCombatRatingBonus then
      hit = safeNumber(GetCombatRatingBonus(6)) or 0
    end
  end

  if GetExpertisePercent then
    local mainPct = safeNumber(GetExpertisePercent())
    if mainPct then
      expertise = mainPct
    end
  elseif GetExpertise then
    local mainExp = safeNumber(GetExpertise())
    if mainExp then
      expertise = mainExp * 0.25
    end
  elseif GetCombatRatingBonus then
    expertise = safeNumber(GetCombatRatingBonus(24)) or 0
  end

  return {
    hit = hit,
    expertise = expertise,
  }
end
