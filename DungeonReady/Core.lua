local addonName, ns = ...

local DEFAULT_DB = {
  enabled = true,
  openOnReadyCheck = true,
  openOnDungeonEntry = false,
  hideInCombat = true,
  warnLowDurability = true,
  durabilityThreshold = 35,
  durabilitySound = true,
  trackLockouts = true,
  locked = false,
  scale = 1.0,
  point = nil,
  lockouts = {},
}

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

local function clampNumber(v, minVal, maxVal, fallback)
  if type(v) ~= "number" or v ~= v then
    return fallback
  end
  if v < minVal then
    return minVal
  end
  if v > maxVal then
    return maxVal
  end
  return v
end

local function initDB()
  if type(DungeonReadyDB) ~= "table" then
    DungeonReadyDB = {}
  end
  local db = DungeonReadyDB
  local boolKeys = {
    "enabled",
    "openOnReadyCheck",
    "openOnDungeonEntry",
    "hideInCombat",
    "warnLowDurability",
    "durabilitySound",
    "trackLockouts",
    "locked",
  }
  for _, k in ipairs(boolKeys) do
    if type(db[k]) ~= "boolean" then
      db[k] = DEFAULT_DB[k]
    end
  end
  db.durabilityThreshold = clampNumber(db.durabilityThreshold, 5, 80, DEFAULT_DB.durabilityThreshold)
  db.scale = clampNumber(db.scale, 0.60, 1.80, DEFAULT_DB.scale)
  if type(db.lockouts) ~= "table" then
    db.lockouts = {}
  end
  ns.db = db
  return db
end

ns.DEFAULT_DB = DEFAULT_DB
ns.initDB = initDB

local panelOpen = false
local durBannerEndTime = nil
local durBannerInfo = nil
local lastWasInDungeon = false

local function isInCombat()
  if InCombatLockdown and InCombatLockdown() then
    return true
  end
  return UnitAffectingCombat ~= nil and safeBool(UnitAffectingCombat("player"))
end

local function getGroupUnits()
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

local function collectUnitBuffIDs(unit)
  local found = {}
  if not (C_UnitAuras and C_UnitAuras.GetAuraDataByIndex) then
    return found
  end
  for i = 1, 40 do
    local aura = C_UnitAuras.GetAuraDataByIndex(unit, i, "HELPFUL")
    if not aura then
      break
    end
    if not isSecret(aura) then
      local sid = safeNumber(aura.spellId)
      if sid then
        found[sid] = true
      end
    end
  end
  return found
end

local function hasAnyBuff(buffSet, familyIDs)
  for sid in pairs(buffSet) do
    if familyIDs[sid] then
      return true
    end
  end
  return false
end

-- Out-of-combat Forever party/raid buff scan.
function ns.ScanGroupBuffs()
  if isInCombat() then
    return { restricted = true, rows = {}, memberCount = 0 }
  end

  local members = {}
  local providerClasses = {}

  for _, unit in ipairs(getGroupUnits()) do
    if UnitExists and safeBool(UnitExists(unit)) then
      local online = not UnitIsConnected or safeBool(UnitIsConnected(unit))
      local dead = UnitIsDeadOrGhost ~= nil and safeBool(UnitIsDeadOrGhost(unit))
      local name = UnitName and safeString(UnitName(unit)) or unit
      local _, cls = nil, nil
      if UnitClass then
        _, cls = UnitClass(unit)
        cls = safeString(cls)
      end
      local role = UnitGroupRolesAssigned and safeString(UnitGroupRolesAssigned(unit)) or "NONE"
      if cls then
        providerClasses[cls] = true
      end
      members[#members + 1] = {
        unit = unit,
        name = ns.Data.StripRealm(name),
        class = cls,
        role = role,
        online = online,
        dead = dead,
        buffs = (online and not dead) and collectUnitBuffIDs(unit) or {},
      }
    end
  end

  local rows = {}
  for _, fam in ipairs(ns.Data.BUFF_FAMILIES) do
    if providerClasses[fam.providerClass] then
      local eligible = {}
      local missing = {}
      local holders = {}

      for _, m in ipairs(members) do
        if m.online and not m.dead then
          local applies = false
          if fam.scope == "all" or fam.scope == "anyOne" then
            applies = true
          elseif fam.scope == "mana" then
            applies = m.class ~= nil and ns.Data.MANA_CLASSES[m.class] == true
          elseif fam.scope == "tank" then
            applies = (m.role == "TANK")
          end

          if applies then
            eligible[#eligible + 1] = m
            if hasAnyBuff(m.buffs, fam.ids) then
              holders[#holders + 1] = m.name
            else
              missing[#missing + 1] = m.name
            end
          end
        end
      end

      -- If no explicit TANK role is assigned in Vanilla/Forever, fall back to checking player for Thorns.
      if fam.scope == "tank" and #eligible == 0 and #members > 0 then
        local m = members[1]
        if m.online and not m.dead then
          eligible[1] = m
          if hasAnyBuff(m.buffs, fam.ids) then
            holders[1] = m.name
          else
            missing[1] = m.name
          end
        end
      end

      if #eligible > 0 then
        local ok
        if fam.scope == "anyOne" then
          ok = #holders > 0
        else
          ok = #missing == 0
        end
        rows[#rows + 1] = {
          key = fam.key,
          label = fam.label,
          short = fam.short,
          scope = fam.scope,
          have = #holders,
          total = #eligible,
          holders = holders,
          missing = missing,
          ok = ok,
        }
      end
    end
  end

  return {
    restricted = false,
    rows = rows,
    memberCount = #members,
  }
end

function ns.TriggerDurabilityBanner(durInfo, durationSeconds, isTest)
  durBannerInfo = {
    lowestPct = durInfo.lowestPct,
    lowestSlot = durInfo.lowestSlot,
    brokenCount = durInfo.brokenCount or 0,
    isTest = isTest == true,
  }
  durBannerEndTime = GetTime() + (durationSeconds or 8)
  if ns.db and ns.db.durabilitySound and PlaySound and SOUNDKIT and SOUNDKIT.RAID_WARNING then
    PlaySound(SOUNDKIT.RAID_WARNING, "Master")
  end
  if ns.Display and ns.Display.UpdateDurabilityBanner then
    ns.Display.UpdateDurabilityBanner(durBannerInfo, durBannerEndTime)
  end
end

function ns.CheckDurabilityAlert()
  if not (ns.db and ns.db.enabled and ns.db.warnLowDurability) then
    return false
  end
  local info = ns.Durability.Scan()
  if info.hasGear and (info.lowestPct <= ns.db.durabilityThreshold or info.brokenCount > 0) then
    ns.TriggerDurabilityBanner(info, 8, false)
    return true
  end
  return false
end

function ns.GetDurabilityBannerState()
  if durBannerEndTime and GetTime() < durBannerEndTime and durBannerInfo then
    return durBannerInfo, durBannerEndTime
  end
  durBannerEndTime = nil
  durBannerInfo = nil
  return nil, nil
end

function ns.Refresh()
  if not ns.db then
    return nil
  end
  local inCombat = isInCombat()
  local visible = ns.db.enabled and panelOpen and not (ns.db.hideInCombat and inCombat)
  local state = {
    visible = visible,
    inCombat = inCombat,
    buffs = ns.ScanGroupBuffs(),
    durability = ns.Durability.Scan(),
    durabilityThreshold = ns.db.durabilityThreshold,
    lockouts = ns.Lockouts.GetSummary(),
  }
  if ns.Display and ns.Display.UpdatePanel then
    ns.Display.UpdatePanel(state)
  end
  return state
end

function ns.ShowPanel()
  panelOpen = true
  ns.Refresh()
end

function ns.HidePanel()
  panelOpen = false
  ns.Refresh()
end

function ns.TogglePanel()
  panelOpen = not panelOpen
  ns.Refresh()
end

function ns.PrintLockouts()
  local s = ns.Lockouts.GetSummary()
  local nextStr = s.used > 0 and (" (next clears in " .. ns.Data.FormatDuration(s.nextFreeIn) .. ")") or ""
  print(string.format("|cff4fb6ffDungeonReady:|r Lockouts %d/%d%s", s.used, s.max, nextStr))
  for i, e in ipairs(s.entries) do
    local rem = math.max(0, (e.enteredAt + 3600) - (time and time() or 0))
    print(string.format("  %d. %s - expires in %s", i, e.name, ns.Data.FormatDuration(rem)))
  end
end

local function handleZoneCheck()
  if not (ns.db and ns.db.enabled and IsInInstance) then
    return
  end
  local inInstance, instanceType = IsInInstance()
  local isDungeon = safeBool(inInstance) and safeString(instanceType) == "party"
  local isRaid = safeBool(inInstance) and safeString(instanceType) == "raid"

  if isDungeon then
    local instName, _, _, _, _, _, _, instID = nil, nil, nil, nil, nil, nil, nil, nil
    if GetInstanceInfo then
      instName, _, _, _, _, _, _, instID = GetInstanceInfo()
    end
    instName = safeString(instName) or "Dungeon"
    instID = safeNumber(instID)
    if instID then
      ns.Lockouts.RecordDungeonEntry(instID, instName)
    end
    if not lastWasInDungeon then
      ns.CheckDurabilityAlert()
      if ns.db.openOnDungeonEntry and not isInCombat() then
        panelOpen = true
      end
    end
  elseif isRaid and not lastWasInDungeon then
    ns.CheckDurabilityAlert()
  end

  lastWasInDungeon = isDungeon or isRaid
  ns.Refresh()
end

-- Event driver
local eventFrame = CreateFrame("Frame")
local EVENTS = {
  "ADDON_LOADED",
  "PLAYER_ENTERING_WORLD",
  "ZONE_CHANGED_NEW_AREA",
  "READY_CHECK",
  "GROUP_ROSTER_UPDATE",
  "UNIT_AURA",
  "UPDATE_INVENTORY_DURABILITY",
  "PLAYER_REGEN_DISABLED",
  "PLAYER_REGEN_ENABLED",
}
for _, ev in ipairs(EVENTS) do
  eventFrame:RegisterEvent(ev)
end

eventFrame:SetScript("OnEvent", function(_, event, arg1)
  if event == "ADDON_LOADED" then
    if arg1 ~= addonName then
      return
    end
    initDB()
    if ns.RegisterOptions then
      ns.RegisterOptions()
    end
    if ns.Display and ns.Display.ApplySettings then
      ns.Display.ApplySettings()
    end
    ns.Refresh()
    return
  end

  if not ns.db then
    return
  end

  if event == "PLAYER_ENTERING_WORLD" or event == "ZONE_CHANGED_NEW_AREA" then
    handleZoneCheck()
    return
  end

  if event == "READY_CHECK" then
    if ns.db.enabled then
      ns.CheckDurabilityAlert()
      if ns.db.openOnReadyCheck and not isInCombat() then
        panelOpen = true
      end
      ns.Refresh()
    end
    return
  end

  if event == "UNIT_AURA" then
    if not panelOpen or isInCombat() then
      return
    end
    ns.Refresh()
    return
  end

  ns.Refresh()
end)

-- Slash commands: /dungeonready and /dr
SLASH_DUNGEONREADY1 = "/dungeonready"
SLASH_DUNGEONREADY2 = "/dr"

SlashCmdList.DUNGEONREADY = function(msg)
  local cmd = strlower(strtrim(msg or ""))
  if cmd == "" or cmd == "toggle" then
    ns.TogglePanel()
  elseif cmd == "show" then
    ns.ShowPanel()
  elseif cmd == "hide" then
    ns.HidePanel()
  elseif cmd == "lockouts" then
    ns.PrintLockouts()
  elseif cmd == "clearlockouts" then
    ns.Lockouts.ClearAll()
    ns.Refresh()
    print("|cff4fb6ffDungeonReady:|r Lockout history cleared.")
  elseif cmd == "testdur" or cmd == "test" then
    ns.TriggerDurabilityBanner({ lowestPct = 18, lowestSlot = "Chest", brokenCount = 0 }, 8, true)
    ns.ShowPanel()
  elseif cmd == "options" or cmd == "config" then
    if ns.OpenOptions then
      ns.OpenOptions()
    end
  else
    print("|cff4fb6ffDungeonReady:|r /dr [toggle | show | hide | lockouts | clearlockouts | testdur | options]")
  end
end
