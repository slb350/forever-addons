local _, ns = ...

local Data = {}

Data.POWER_TYPE_MANA = (Enum and Enum.PowerType and Enum.PowerType.Mana) or 0

-- Classes that commonly heal in WoW Forever (Vanilla)
Data.HEALER_CLASSES = {
  PRIEST = true,
  PALADIN = true,
  DRUID = true,
  SHAMAN = true,
}

-- Core tracked spell IDs (Vanilla / Forever 1.60.1)
Data.RIGHTEOUS_FURY_SPELL_ID = 25780
Data.HOLY_SHIELD_ICON_SPELL_ID = 20925
Data.SHIELD_BLOCK_SPELL_ID = 2565
Data.DEFENSIVE_STANCE_SPELL_ID = 71

-- Fallback texture FileDataIDs if C_Spell.GetSpellTexture is unavailable
Data.ICONS = {
  righteousFury = 135962, -- Spell_Holy_SealOfFury
  holyShield = 135880, -- Spell_Holy_BlessingOfProtection / Holy Shield icon fallback
  shieldBlock = 132110, -- Ability_Defend
  lowMana = 132851, -- Spell_Frost_SummonWaterElemental / Mana fallback
}

-- Holy Shield ranks (cast, buff, and damage proc IDs across Vanilla ranks 1-3)
Data.HOLY_SHIELD_IDS = {
  [20925] = true, -- Rank 1
  [20927] = true, -- Rank 2
  [20928] = true, -- Rank 3
  [20955] = true, -- Rank 1 damage proc (if distinct)
  [20957] = true, -- Rank 2 damage proc (if distinct)
  [20959] = true, -- Rank 3 damage proc (if distinct)
}

Data.SHIELD_BLOCK_IDS = {
  [2565] = true,
}

-- Key Protection Paladin talent spell IDs for C_Traits inspection
Data.PROT_PALADIN_TALENT_IDS = {
  [20925] = true, -- Holy Shield
  [20911] = true, -- Blessing of Sanctuary
  [20468] = true, -- Improved Righteous Fury 1
  [20469] = true, -- Improved Righteous Fury 2
  [20470] = true, -- Improved Righteous Fury 3
  [20148] = true, -- Shield Specialization 1
  [20149] = true, -- Shield Specialization 2
  [20150] = true, -- Shield Specialization 3
  [20127] = true, -- Redoubt 1
  [20130] = true, -- Redoubt 2
  [20135] = true, -- Redoubt 3
  [20136] = true, -- Redoubt 4
  [20137] = true, -- Redoubt 5
  [20177] = true, -- Reckoning 1
  [20179] = true, -- Reckoning 2
  [20181] = true, -- Reckoning 3
  [20180] = true, -- Reckoning 4
  [20182] = true, -- Reckoning 5
}

-- Key Protection Warrior talent spell IDs for C_Traits inspection
Data.PROT_WARRIOR_TALENT_IDS = {
  [23922] = true, -- Shield Slam
  [12809] = true, -- Concussion Blow
  [12975] = true, -- Last Stand
  [12303] = true, -- Defiance 1
  [12788] = true, -- Defiance 2
  [12789] = true, -- Defiance 3
  [12791] = true, -- Defiance 4
  [12792] = true, -- Defiance 5
  [12298] = true, -- Shield Specialization 1
  [12724] = true, -- Shield Specialization 2
  [12725] = true, -- Shield Specialization 3
  [12726] = true, -- Shield Specialization 4
  [12727] = true, -- Shield Specialization 5
}

Data.MIN_SHIELD_BLOCK_LEVEL = 16
Data.MIN_HOLY_SHIELD_LEVEL = 40

function Data.IsSecret(value)
  return issecretvalue ~= nil and issecretvalue(value)
end

function Data.SafeBool(value)
  if Data.IsSecret(value) then
    return false
  end
  return value == true or value == 1
end

function Data.SafeString(value)
  if value == nil or Data.IsSecret(value) or type(value) ~= "string" then
    return nil
  end
  return value
end

function Data.SafeNumber(value)
  if value == nil or Data.IsSecret(value) or type(value) ~= "number" or value ~= value then
    return nil
  end
  return value
end

function Data.StripRealm(name)
  if type(name) ~= "string" then
    return ""
  end
  return (name:gsub("%-.+$", ""))
end

function Data.GetSpellName(spellID, fallback)
  if C_Spell and C_Spell.GetSpellName then
    local name = Data.SafeString(C_Spell.GetSpellName(spellID))
    if name and name ~= "" then
      return name
    end
  end
  return fallback
end

function Data.GetSpellTexture(spellID, fallback)
  if C_Spell and C_Spell.GetSpellTexture then
    local tex = C_Spell.GetSpellTexture(spellID)
    if tex ~= nil and not Data.IsSecret(tex) then
      return tex
    end
  end
  return fallback
end

function Data.IsHolyShieldSpell(spellID, spellName)
  local sid = Data.SafeNumber(spellID)
  if sid and Data.HOLY_SHIELD_IDS[sid] then
    return true
  end
  local targetName = Data.GetSpellName(Data.HOLY_SHIELD_ICON_SPELL_ID, "Holy Shield")
  local name = Data.SafeString(spellName)
  if not name and sid then
    name = Data.GetSpellName(sid, nil)
  end
  if name and targetName and strlower(name) == strlower(targetName) then
    return true
  end
  return false
end

function Data.IsShieldBlockSpell(spellID, spellName)
  local sid = Data.SafeNumber(spellID)
  if sid and Data.SHIELD_BLOCK_IDS[sid] then
    return true
  end
  local targetName = Data.GetSpellName(Data.SHIELD_BLOCK_SPELL_ID, "Shield Block")
  local name = Data.SafeString(spellName)
  if not name and sid then
    name = Data.GetSpellName(sid, nil)
  end
  if name and targetName and strlower(name) == strlower(targetName) then
    return true
  end
  return false
end

function Data.IsRighteousFurySpell(spellID, spellName)
  local sid = Data.SafeNumber(spellID)
  if sid == Data.RIGHTEOUS_FURY_SPELL_ID then
    return true
  end
  local targetName = Data.GetSpellName(Data.RIGHTEOUS_FURY_SPELL_ID, "Righteous Fury")
  local name = Data.SafeString(spellName)
  if not name and sid then
    name = Data.GetSpellName(sid, nil)
  end
  if name and targetName and strlower(name) == strlower(targetName) then
    return true
  end
  return false
end

function Data.FormatManaWarning(threshold)
  local pct = math.floor((threshold or 20) + 0.5)
  return string.format("Healer warning, under %d%% mana. Low mana.", pct)
end

-- Checks off-hand slot 17 for a shield after inspect (or on player).
function Data.CheckUnitHasShield(unit)
  if not (GetInventoryItemID and C_Item and C_Item.GetItemInfoInstant) then
    return nil
  end
  local itemID = Data.SafeNumber(GetInventoryItemID(unit, 17))
  if not itemID then
    return false
  end
  local _, _, _, equipLoc = C_Item.GetItemInfoInstant(itemID)
  equipLoc = Data.SafeString(equipLoc)
  if not equipLoc then
    return nil
  end
  return equipLoc == "INVTYPE_SHIELD"
end

function Data.GetUnitClass(unit)
  if not UnitClass then
    return nil
  end
  local _, cls = UnitClass(unit)
  return Data.SafeString(cls)
end

-- Checks Forever's built-in C_DamageMeter out of combat for Holy Shield damage procs.
function Data.CheckDamageMeterHolyShield(guid, shortName, inCombat)
  if inCombat then
    return false, false
  end
  if not (C_DamageMeter and C_DamageMeter.GetCombatSessionFromType and C_DamageMeter.GetCombatSessionSourceFromType) then
    return false, false
  end
  if C_DamageMeter.IsDamageMeterAvailable then
    local avail = C_DamageMeter.IsDamageMeterAvailable()
    if not Data.SafeBool(avail) then
      return false, false
    end
  end

  local sessionType = (Enum and Enum.DamageMeterSessionType and Enum.DamageMeterSessionType.Current) or 1
  local meterType = (Enum and Enum.DamageMeterType and Enum.DamageMeterType.DamageDone) or 0

  local okSession, session = pcall(C_DamageMeter.GetCombatSessionFromType, sessionType, meterType)
  if not okSession or not session or Data.IsSecret(session) or type(session.combatSources) ~= "table" then
    return false, false
  end

  local matchedGUID = nil
  for _, src in ipairs(session.combatSources) do
    if src and not Data.IsSecret(src) then
      local sGUID = Data.SafeString(src.sourceGUID)
      local sName = Data.StripRealm(Data.SafeString(src.name) or "")
      if (sGUID and sGUID == guid) or (shortName and shortName ~= "" and sName == shortName) then
        matchedGUID = sGUID or guid
        break
      end
    end
  end

  if not matchedGUID then
    return false, false
  end

  local okSrc, srcData = pcall(C_DamageMeter.GetCombatSessionSourceFromType, sessionType, meterType, matchedGUID)
  if not okSrc or not srcData or Data.IsSecret(srcData) or type(srcData.combatSpells) ~= "table" then
    return false, false
  end

  for _, sp in ipairs(srcData.combatSpells) do
    if sp and not Data.IsSecret(sp) then
      local sid = Data.SafeNumber(sp.spellID)
      local amt = Data.SafeNumber(sp.totalAmount) or 0
      if sid and amt > 0 and Data.IsHolyShieldSpell(sid, nil) then
        return true, true
      end
    end
  end

  return false, true
end

function Data.IsGroupUnit(unit)
  local u = Data.SafeString(unit)
  if not u then
    return false
  end
  return u == "player" or u:match("^party%d+$") ~= nil or u:match("^raid%d+$") ~= nil
end

-- Scans helpful buffs on unit. Returns (hasRF, hasHolyShield, hasShieldBlock, readable, restricted, activeInstances)
function Data.ScanUnitBuffs(unit)
  if not (C_UnitAuras and C_UnitAuras.GetAuraDataByIndex) then
    return false, false, false, false, false, {}
  end
  if C_Secrets and C_Secrets.ShouldAurasBeSecret and Data.SafeBool(C_Secrets.ShouldAurasBeSecret()) then
    return false, false, false, false, true, {}
  end

  local hasRF, hasHS, hasSB = false, false, false
  local sawAnySecret, sawAnyReadable = false, false
  local instances = {}
  local checkIndexSecret = C_Secrets and C_Secrets.ShouldUnitAuraIndexBeSecret or nil

  for i = 1, 40 do
    if checkIndexSecret and Data.SafeBool(checkIndexSecret(unit, i, "HELPFUL")) then
      sawAnySecret = true
    else
      local ok, aura = pcall(C_UnitAuras.GetAuraDataByIndex, unit, i, "HELPFUL")
      if not ok then
        sawAnySecret = true
        break
      end
      if not aura then
        break
      end
      if Data.IsSecret(aura) then
        sawAnySecret = true
      else
        local sid = Data.SafeNumber(aura.spellId)
        local name = Data.SafeString(aura.name)
        if sid or name then
          sawAnyReadable = true
          local instID = Data.SafeNumber(aura.auraInstanceID) or i
          if Data.IsRighteousFurySpell(sid, name) then
            hasRF = true
          elseif Data.IsHolyShieldSpell(sid, name) then
            hasHS = true
            instances["hs:" .. tostring(instID)] = true
          elseif Data.IsShieldBlockSpell(sid, name) then
            hasSB = true
            instances["sb:" .. tostring(instID)] = true
          end
        elseif Data.IsSecret(aura.spellId) or Data.IsSecret(aura.name) then
          sawAnySecret = true
        end
      end
    end
  end

  local readable = (not sawAnySecret) or sawAnyReadable
  return hasRF, hasHS, hasSB, readable, sawAnySecret, instances
end

function Data.GetGroupUnits()
  local units = {}
  if IsInRaid and Data.SafeBool(IsInRaid()) then
    local n = (GetNumGroupMembers and Data.SafeNumber(GetNumGroupMembers())) or 0
    for i = 1, n do
      units[#units + 1] = "raid" .. i
    end
  elseif IsInGroup and Data.SafeBool(IsInGroup()) then
    units[#units + 1] = "player"
    local n = (GetNumSubgroupMembers and Data.SafeNumber(GetNumSubgroupMembers())) or 0
    for i = 1, n do
      units[#units + 1] = "party" .. i
    end
  else
    units[#units + 1] = "player"
  end
  return units
end

function Data.IsAssignedTank(unit)
  if UnitGroupRolesAssigned and Data.SafeString(UnitGroupRolesAssigned(unit)) == "TANK" then
    return true
  end
  if GetPartyAssignment and Data.SafeBool(GetPartyAssignment("MAINTANK", unit)) then
    return true
  end
  return false
end

ns.Data = Data
