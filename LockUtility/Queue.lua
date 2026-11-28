local _, ns = ...

local Queue = {}

local entries = {} -- ordered list of { name, unit, reason, addedAt }
local dismissed = {} -- [lowerName] = true until re-requested in chat

local function isSecret(value)
  return issecretvalue ~= nil and issecretvalue(value)
end

local function safeBool(value)
  if isSecret(value) then
    return false
  end
  return value == true or value == 1
end

local function safeString(value)
  if value == nil or isSecret(value) or type(value) ~= "string" then
    return nil
  end
  return value
end

local function safeNumber(value)
  if value == nil or isSecret(value) or type(value) ~= "number" or value ~= value then
    return nil
  end
  return value
end

function Queue.GetGroupUnits()
  local units = {}
  if IsInRaid and safeBool(IsInRaid()) then
    local n = (GetNumGroupMembers and safeNumber(GetNumGroupMembers())) or 0
    for i = 1, n do
      units[#units + 1] = "raid" .. i
    end
  elseif IsInGroup and safeBool(IsInGroup()) then
    units[#units + 1] = "player"
    local n = (GetNumSubgroupMembers and safeNumber(GetNumSubgroupMembers())) or 0
    for i = 1, n do
      units[#units + 1] = "party" .. i
    end
  else
    units[#units + 1] = "player"
  end
  return units
end

local function findUnitByName(shortName)
  if not shortName then
    return nil, nil
  end
  local targetLower = strlower(shortName)
  for _, unit in ipairs(Queue.GetGroupUnits()) do
    if UnitExists and safeBool(UnitExists(unit)) then
      local name = UnitName and safeString(UnitName(unit))
      if name and strlower(ns.Data.StripRealm(name)) == targetLower then
        return unit, ns.Data.StripRealm(name)
      end
    end
  end
  return nil, nil
end

local function indexOf(shortName)
  local targetLower = strlower(shortName)
  for i, entry in ipairs(entries) do
    if strlower(entry.name) == targetLower then
      return i
    end
  end
  return nil
end

local function getPlayerZone()
  local zone = GetRealZoneText and safeString(GetRealZoneText())
  if zone and zone ~= "" then
    return zone
  end
  return GetZoneText and safeString(GetZoneText()) or ""
end

function Queue.Add(rawName, reason, isTestMode)
  local shortName = ns.Data.StripRealm(rawName)
  if not shortName or shortName == "" then
    return false
  end
  local playerName = UnitName and safeString(UnitName("player"))
  if playerName and strlower(ns.Data.StripRealm(playerName)) == strlower(shortName) then
    return false
  end
  local unit, exactName = findUnitByName(shortName)
  if not unit and not isTestMode then
    return false
  end
  shortName = exactName or shortName
  dismissed[strlower(shortName)] = nil

  local idx = indexOf(shortName)
  if idx then
    entries[idx].unit = unit or entries[idx].unit
    if reason == "chat" then
      entries[idx].reason = "chat"
    end
    return false
  end

  entries[#entries + 1] = {
    name = shortName,
    unit = unit or "party1",
    reason = reason or "chat",
    addedAt = GetTime(),
  }
  return true
end

function Queue.Remove(shortName, markDismissed)
  if not shortName then
    return false
  end
  local idx = indexOf(shortName)
  if idx then
    table.remove(entries, idx)
  end
  if markDismissed then
    dismissed[strlower(shortName)] = true
  end
  return idx ~= nil
end

function Queue.Clear()
  entries = {}
  dismissed = {}
end

function Queue.SetSample(list)
  entries = list or {}
  dismissed = {}
end

function Queue.List()
  return entries
end

function Queue.SyncWithRoster(isTestMode)
  if isTestMode then
    return
  end
  local inGroup = (IsInGroup and safeBool(IsInGroup())) or (IsInRaid and safeBool(IsInRaid()))
  if not inGroup then
    entries = {}
    dismissed = {}
    return
  end

  local playerName = UnitName and safeString(UnitName("player"))
  local playerShort = playerName and strlower(ns.Data.StripRealm(playerName)) or ""
  local playerZone = getPlayerZone()

  local present = {}
  for _, unit in ipairs(Queue.GetGroupUnits()) do
    if UnitExists and safeBool(UnitExists(unit)) then
      local name = UnitName and safeString(UnitName(unit))
      if name then
        present[strlower(ns.Data.StripRealm(name))] = unit
      end
    end
  end

  for i = #entries, 1, -1 do
    local entry = entries[i]
    local unit = present[strlower(entry.name)]
    if not unit then
      table.remove(entries, i)
    else
      entry.unit = unit
      local online = not UnitIsConnected or safeBool(UnitIsConnected(unit))
      if not online then
        table.remove(entries, i)
      elseif entry.reason == "zone" and UnitInRange and safeBool(UnitInRange(unit)) then
        table.remove(entries, i)
      end
    end
  end

  if not (ns.db and ns.db.autoOutOfZone and playerZone ~= "") then
    return
  end

  if IsInRaid and safeBool(IsInRaid()) and GetRaidRosterInfo then
    local n = (GetNumGroupMembers and safeNumber(GetNumGroupMembers())) or 0
    for i = 1, n do
      local rName, _, _, _, _, _, zone, online = GetRaidRosterInfo(i)
      rName = safeString(rName)
      zone = safeString(zone)
      if rName and online and zone and zone ~= "" and zone ~= playerZone then
        local short = ns.Data.StripRealm(rName)
        local key = strlower(short)
        if key ~= playerShort and not dismissed[key] and not indexOf(short) then
          entries[#entries + 1] = {
            name = short,
            unit = "raid" .. i,
            reason = "zone",
            addedAt = GetTime(),
          }
        end
      end
    end
  elseif C_Map and C_Map.GetBestMapForUnit then
    local myMap = safeNumber(C_Map.GetBestMapForUnit("player"))
    if myMap then
      for _, unit in ipairs(Queue.GetGroupUnits()) do
        if unit ~= "player" and UnitExists and safeBool(UnitExists(unit)) then
          local online = not UnitIsConnected or safeBool(UnitIsConnected(unit))
          local uMap = safeNumber(C_Map.GetBestMapForUnit(unit))
          local name = UnitName and safeString(UnitName(unit))
          if online and name and uMap and uMap ~= myMap then
            local short = ns.Data.StripRealm(name)
            local key = strlower(short)
            if key ~= playerShort and not dismissed[key] and not indexOf(short) then
              entries[#entries + 1] = {
                name = short,
                unit = unit,
                reason = "zone",
                addedAt = GetTime(),
              }
            end
          end
        end
      end
    end
  end
end

ns.Queue = Queue
