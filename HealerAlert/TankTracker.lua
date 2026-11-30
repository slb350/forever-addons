local _, ns = ...

local TankTracker = {}

-- Per-GUID tracked tank state for the current group session.
-- records[guid] = {
--   guid, unit, name, class, level,
--   seenRighteousFury = bool,
--   seenDefensiveStance = bool,
--   rfMissing = bool,
--   rfLastCheckedReadable = bool,
--   fights = { { duration, used, casts, meterConfirmed, readable, restricted } ... },
-- }
local records = {}
local manualTanks = {} -- [lowerShortName] = true | false (true=force tank, false=ignore)

-- Active combat tracking
local inFight = false
local fightStartTime = 0
local currentFight = nil -- { startTime, casts = {[guid]=n}, auraInstances = {[guid]={[inst]=true}}, liveReadable = bool, liveRestricted = bool }

local function isInCombat()
  if InCombatLockdown and InCombatLockdown() then
    return true
  end
  return UnitAffectingCombat ~= nil and ns.Data.SafeBool(UnitAffectingCombat("player"))
end

function TankTracker.GetGroupUnits()
  return ns.Data.GetGroupUnits()
end

local function ensureRecord(guid, unit, name, cls, level)
  local rec = records[guid]
  if not rec then
    rec = {
      guid = guid,
      unit = unit,
      name = name,
      class = cls,
      level = level,
      seenRighteousFury = false,
      seenDefensiveStance = false,
      rfMissing = false,
      rfLastCheckedReadable = false,
      fights = {},
    }
    records[guid] = rec
  else
    rec.unit = unit
    rec.name = name or rec.name
    rec.class = cls or rec.class
    if level and level > 0 then
      rec.level = level
    end
  end
  return rec
end

local isAssignedTank = ns.Data.IsAssignedTank

-- Determines whether a group member should be treated as a tracked tank.
function TankTracker.IsTrackedTank(rec, unit, hasAssignedTankInGroup)
  if not rec or (rec.class ~= "PALADIN" and rec.class ~= "WARRIOR") then
    return false
  end

  local key = strlower(rec.name or "")
  if manualTanks[key] == true then
    return true
  end
  if manualTanks[key] == false then
    return false
  end

  if unit and isAssignedTank(unit) then
    return true
  end

  local insp = ns.Inspect and ns.Inspect.GetInfo(rec.guid) or nil
  if rec.class == "PALADIN" then
    if rec.seenRighteousFury then
      return true
    end
    if insp and (insp.hasHolyShield == true or insp.isProt == true) then
      return true
    end
    return false
  end

  -- Warrior tank heuristics: Prot spec, seen Defensive Stance, or wearing a shield (when not overridden)
  if rec.class == "WARRIOR" then
    if rec.seenDefensiveStance then
      return true
    end
    if insp and (insp.isProt == true or (insp.hasShield == true and not hasAssignedTankInGroup)) then
      return true
    end
    return false
  end

  return false
end

function TankTracker.SetManualTank(name, isTank)
  local short = ns.Data.StripRealm(name or "")
  local key = strlower(short)
  if key == "" then
    return false
  end
  manualTanks[key] = isTank
  return true
end

function TankTracker.ClearManualTank(name)
  local short = ns.Data.StripRealm(name or "")
  local key = strlower(short)
  if key == "" then
    return false
  end
  manualTanks[key] = nil
  return true
end

function TankTracker.ResetHistory()
  for _, rec in pairs(records) do
    rec.fights = {}
  end
end

function TankTracker.ClearGroupState()
  records = {}
  inFight = false
  currentFight = nil
end

local function recordLiveUse(guid, abilityKey, instanceKey)
  if not currentFight or not guid then
    return
  end
  currentFight.unitReadable[guid] = true
  if instanceKey then
    currentFight.auraInstances[guid] = currentFight.auraInstances[guid] or {}
    if currentFight.auraInstances[guid][instanceKey] then
      return
    end
    currentFight.auraInstances[guid][instanceKey] = true
  end
  local perGuid = currentFight.casts[guid]
  if not perGuid then
    perGuid = { holyShield = 0, shieldBlock = 0 }
    currentFight.casts[guid] = perGuid
  end
  perGuid[abilityKey] = (perGuid[abilityKey] or 0) + 1
end

function TankTracker.OnCombatStart(now)
  inFight = true
  fightStartTime = now or GetTime()
  currentFight = {
    startTime = fightStartTime,
    casts = {},
    auraInstances = {},
    unitReadable = {},
    unitRestricted = {},
  }
end

function TankTracker.OnUnitSpellcastSucceeded(unit, spellID)
  if not ns.Data.IsGroupUnit(unit) or not (UnitExists and ns.Data.SafeBool(UnitExists(unit))) then
    return false
  end
  local guid = UnitGUID and ns.Data.SafeString(UnitGUID(unit))
  local cls = ns.Data.GetUnitClass(unit)
  if not guid or (cls ~= "PALADIN" and cls ~= "WARRIOR") then
    return false
  end

  if ns.Data.IsSecret(spellID) then
    if currentFight then
      currentFight.unitRestricted[guid] = true
    end
    return false
  end

  local sid = ns.Data.SafeNumber(spellID)
  if not sid then
    return false
  end

  local name = UnitName and ns.Data.SafeString(UnitName(unit)) or unit
  local level = UnitLevel and ns.Data.SafeNumber(UnitLevel(unit)) or 0
  local rec = ensureRecord(guid, unit, ns.Data.StripRealm(name), cls, level)

  if cls == "PALADIN" and ns.Data.IsRighteousFurySpell(sid, nil) then
    rec.seenRighteousFury = true
    rec.rfMissing = false
    return true
  end

  if cls == "WARRIOR" and sid == ns.Data.DEFENSIVE_STANCE_SPELL_ID then
    rec.seenDefensiveStance = true
  end

  if inFight and currentFight then
    currentFight.unitReadable[guid] = true
    if cls == "PALADIN" and ns.Data.IsHolyShieldSpell(sid, nil) then
      recordLiveUse(guid, "holyShield", nil)
      return true
    elseif cls == "WARRIOR" and ns.Data.IsShieldBlockSpell(sid, nil) then
      recordLiveUse(guid, "shieldBlock", nil)
      return true
    end
  end

  return false
end

function TankTracker.OnUnitAura(unit)
  if not ns.Data.IsGroupUnit(unit) or not (UnitExists and ns.Data.SafeBool(UnitExists(unit))) then
    return false
  end
  local cls = ns.Data.GetUnitClass(unit)
  local guid = UnitGUID and ns.Data.SafeString(UnitGUID(unit))
  if not guid or (cls ~= "PALADIN" and cls ~= "WARRIOR") then
    return false
  end
  local name = UnitName and ns.Data.SafeString(UnitName(unit)) or unit
  local level = UnitLevel and ns.Data.SafeNumber(UnitLevel(unit)) or 0
  local rec = ensureRecord(guid, unit, ns.Data.StripRealm(name), cls, level)

  local hasRF, hasHS, hasSB, readable, restricted, instances = ns.Data.ScanUnitBuffs(unit)
  if restricted and currentFight then
    currentFight.unitRestricted[guid] = true
  end
  if not readable then
    return false
  end

  if inFight and currentFight and not restricted then
    currentFight.unitReadable[guid] = true
  end

  if cls == "PALADIN" then
    rec.rfLastCheckedReadable = true
    if hasRF then
      rec.seenRighteousFury = true
      rec.rfMissing = false
    else
      rec.rfMissing = true
    end
    if inFight and currentFight and hasHS then
      for instKey in pairs(instances) do
        if instKey:sub(1, 3) == "hs:" then
          recordLiveUse(guid, "holyShield", instKey)
        end
      end
    end
  elseif cls == "WARRIOR" then
    if inFight and currentFight and hasSB then
      for instKey in pairs(instances) do
        if instKey:sub(1, 3) == "sb:" then
          recordLiveUse(guid, "shieldBlock", instKey)
        end
      end
    end
  end

  return true
end

function TankTracker.OnCombatEnd(now, db)
  if not inFight or not currentFight then
    inFight = false
    currentFight = nil
    return false
  end

  now = now or GetTime()
  local duration = now - (currentFight.startTime or fightStartTime)
  local fight = currentFight
  inFight = false
  currentFight = nil

  local minDur = (db and db.minFightDuration) or 5
  local maxWindow = (db and db.fightWindow) or 5
  if duration < minDur then
    return false
  end

  local units = TankTracker.GetGroupUnits()
  local hasAssigned = false
  for _, u in ipairs(units) do
    if UnitExists and ns.Data.SafeBool(UnitExists(u)) and isAssignedTank(u) then
      hasAssigned = true
      break
    end
  end

  local recordedAny = false
  for _, u in ipairs(units) do
    if UnitExists and ns.Data.SafeBool(UnitExists(u)) then
      local online = not UnitIsConnected or ns.Data.SafeBool(UnitIsConnected(u))
      local dead = UnitIsDeadOrGhost ~= nil and ns.Data.SafeBool(UnitIsDeadOrGhost(u))
      local cls = ns.Data.GetUnitClass(u)
      local guid = UnitGUID and ns.Data.SafeString(UnitGUID(u))
      if online and guid and (cls == "PALADIN" or cls == "WARRIOR") then
        local name = UnitName and ns.Data.SafeString(UnitName(u)) or u
        local level = UnitLevel and ns.Data.SafeNumber(UnitLevel(u)) or 0
        local rec = ensureRecord(guid, u, ns.Data.StripRealm(name), cls, level)

        if TankTracker.IsTrackedTank(rec, u, hasAssigned) and not dead then
          local casts = fight.casts[guid] or {}
          local uReadable = fight.unitReadable[guid] == true
          local uRestricted = fight.unitRestricted[guid] == true
          if cls == "PALADIN" then
            local liveCasts = casts.holyShield or 0
            local meterUsed, meterAvailable = ns.Data.CheckDamageMeterHolyShield(guid, rec.name, isInCombat())
            local used = (liveCasts > 0) or meterUsed
            local readable = used or uReadable or meterAvailable
            rec.fights[#rec.fights + 1] = {
              duration = duration,
              used = used,
              casts = liveCasts,
              meterConfirmed = meterUsed,
              readable = readable,
              restricted = (not readable) and uRestricted,
            }
          else
            local liveCasts = casts.shieldBlock or 0
            local used = liveCasts > 0
            rec.fights[#rec.fights + 1] = {
              duration = duration,
              used = used,
              casts = liveCasts,
              meterConfirmed = false,
              readable = used or (uReadable and not uRestricted),
              restricted = (not used) and uRestricted,
            }
          end

          while #rec.fights > maxWindow do
            table.remove(rec.fights, 1)
          end
          recordedAny = true
        end
      end
    end
  end

  return recordedAny
end

-- Re-checks the most recent fight against C_DamageMeter if meter data arrived slightly after PLAYER_REGEN_ENABLED.
function TankTracker.RefreshLatestFromDamageMeter()
  if isInCombat() then
    return false
  end
  local updated = false
  for guid, rec in pairs(records) do
    if rec.class == "PALADIN" and #rec.fights > 0 then
      local last = rec.fights[#rec.fights]
      if last and not last.used then
        local meterUsed, meterAvailable = ns.Data.CheckDamageMeterHolyShield(guid, rec.name, false)
        if meterUsed then
          last.used = true
          last.meterConfirmed = true
          last.readable = true
          last.restricted = false
          updated = true
        elseif meterAvailable and not last.readable then
          last.readable = true
          last.restricted = false
          updated = true
        end
      end
    end
  end
  return updated
end

local function summarizeFights(fights, warnAfter)
  local readableTotal = 0
  local usedTotal = 0
  local restrictedTotal = 0
  local consecutiveMissed = 0

  for _, f in ipairs(fights) do
    if f.readable then
      readableTotal = readableTotal + 1
      if f.used then
        usedTotal = usedTotal + 1
      end
    elseif f.restricted then
      restrictedTotal = restrictedTotal + 1
    end
  end

  for i = #fights, 1, -1 do
    local f = fights[i]
    if f.readable then
      if f.used then
        break
      else
        consecutiveMissed = consecutiveMissed + 1
      end
    end
  end

  local warn = consecutiveMissed >= warnAfter
  return {
    total = #fights,
    readableTotal = readableTotal,
    usedTotal = usedTotal,
    restrictedTotal = restrictedTotal,
    consecutiveMissed = consecutiveMissed,
    warn = warn,
  }
end

-- Scans the current group and returns structured alerts + summary for UI and /ha status.
function TankTracker.Scan(db)
  local units = TankTracker.GetGroupUnits()
  local inCombat = isInCombat()
  local activeGUIDs = {}
  local hasAssigned = false

  for _, u in ipairs(units) do
    if UnitExists and ns.Data.SafeBool(UnitExists(u)) and isAssignedTank(u) then
      hasAssigned = true
      break
    end
  end

  -- Trigger throttled out-of-combat inspect for Paladins & Warriors
  if not inCombat and ns.Inspect then
    ns.Inspect.RequestNext(units)
  end

  local alerts = {}
  local tanks = {}
  local warnAfter = (db and db.warnAfterFights) or 3

  for _, u in ipairs(units) do
    if UnitExists and ns.Data.SafeBool(UnitExists(u)) then
      local cls = ns.Data.GetUnitClass(u)
      local guid = UnitGUID and ns.Data.SafeString(UnitGUID(u))
      if guid and (cls == "PALADIN" or cls == "WARRIOR") then
        activeGUIDs[guid] = true
        local online = not UnitIsConnected or ns.Data.SafeBool(UnitIsConnected(u))
        local dead = UnitIsDeadOrGhost ~= nil and ns.Data.SafeBool(UnitIsDeadOrGhost(u))
        local name = UnitName and ns.Data.SafeString(UnitName(u)) or u
        local level = UnitLevel and ns.Data.SafeNumber(UnitLevel(u)) or 0
        local rec = ensureRecord(guid, u, ns.Data.StripRealm(name), cls, level)

        -- Update Righteous Fury state when buffs are readable
        if cls == "PALADIN" and online and not dead then
          local hasRF, _, _, readable = ns.Data.ScanUnitBuffs(u)
          if readable then
            rec.rfLastCheckedReadable = true
            if hasRF then
              rec.seenRighteousFury = true
              rec.rfMissing = false
            else
              rec.rfMissing = true
            end
          end
        end

        if TankTracker.IsTrackedTank(rec, u, hasAssigned) then
          local insp = ns.Inspect and ns.Inspect.GetInfo(guid) or nil
          local fightSummary = summarizeFights(rec.fights, warnAfter)

          local tankEntry = {
            guid = guid,
            unit = u,
            name = rec.name,
            class = cls,
            level = rec.level,
            online = online,
            dead = dead,
            rfMissing = (cls == "PALADIN") and online and not dead and rec.rfLastCheckedReadable and rec.rfMissing or false,
            hasHolyShield = insp and insp.hasHolyShield or nil,
            hasShield = insp and insp.hasShield or nil,
            fights = fightSummary,
            status = "ok",
          }

          if cls == "PALADIN" then
            if db and db.warnRighteousFury and tankEntry.rfMissing then
              alerts[#alerts + 1] = {
                key = "rf:" .. guid,
                kind = "righteousFury",
                name = rec.name,
                label = "NO RF",
                sublabel = rec.name,
                icon = ns.Data.GetSpellTexture(ns.Data.RIGHTEOUS_FURY_SPELL_ID, ns.Data.ICONS.righteousFury),
                severity = "danger",
                tooltipTitle = "Missing Righteous Fury",
                tooltipBody = rec.name .. " does not have Righteous Fury active.",
              }
            end

            if db and db.trackHolyShield then
              if insp and insp.hasHolyShield == false then
                tankEntry.status = "not_talented"
              elseif rec.level > 0 and rec.level < ns.Data.MIN_HOLY_SHIELD_LEVEL then
                tankEntry.status = "low_level"
              elseif insp == nil or insp.hasHolyShield == nil then
                tankEntry.status = "uninspected"
              elseif fightSummary.readableTotal == 0 and fightSummary.restrictedTotal > 0 then
                tankEntry.status = "restricted"
              elseif fightSummary.warn then
                tankEntry.status = "warn"
                alerts[#alerts + 1] = {
                  key = "hs:" .. guid,
                  kind = "holyShield",
                  name = rec.name,
                  label = string.format("HS %d/%d", fightSummary.usedTotal, fightSummary.readableTotal),
                  sublabel = rec.name,
                  icon = ns.Data.GetSpellTexture(ns.Data.HOLY_SHIELD_ICON_SPELL_ID, ns.Data.ICONS.holyShield),
                  severity = "warning",
                  tooltipTitle = "Holy Shield Not Used",
                  tooltipBody = string.format(
                    "%s is talented into Holy Shield, but 0 uses were detected in the last %d fights (%d/%d recent fights).",
                    rec.name,
                    fightSummary.consecutiveMissed,
                    fightSummary.usedTotal,
                    fightSummary.readableTotal
                  ),
                }
              end
            end
          elseif cls == "WARRIOR" then
            if db and db.trackShieldBlock then
              if rec.level > 0 and rec.level < ns.Data.MIN_SHIELD_BLOCK_LEVEL then
                tankEntry.status = "low_level"
              elseif insp and insp.hasShield == false then
                tankEntry.status = "no_shield"
              elseif fightSummary.readableTotal == 0 and fightSummary.restrictedTotal > 0 then
                tankEntry.status = "restricted"
              elseif fightSummary.warn then
                tankEntry.status = "warn"
                alerts[#alerts + 1] = {
                  key = "sb:" .. guid,
                  kind = "shieldBlock",
                  name = rec.name,
                  label = string.format("SB %d/%d", fightSummary.usedTotal, fightSummary.readableTotal),
                  sublabel = rec.name,
                  icon = ns.Data.GetSpellTexture(ns.Data.SHIELD_BLOCK_SPELL_ID, ns.Data.ICONS.shieldBlock),
                  severity = "warning",
                  tooltipTitle = "Shield Block Not Used",
                  tooltipBody = string.format(
                    "%s has 0 Shield Block uses detected in the last %d fights (%d/%d recent fights).",
                    rec.name,
                    fightSummary.consecutiveMissed,
                    fightSummary.usedTotal,
                    fightSummary.readableTotal
                  ),
                }
              end
            end
          end

          tanks[#tanks + 1] = tankEntry
        end
      end
    end
  end

  -- Prune stale records for players who left the group
  for guid in pairs(records) do
    if not activeGUIDs[guid] then
      records[guid] = nil
    end
  end

  return {
    alerts = alerts,
    tanks = tanks,
    inCombat = inCombat,
  }
end

function TankTracker.GetRecord(guid)
  return records[guid]
end

ns.TankTracker = TankTracker
