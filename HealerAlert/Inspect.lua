local _, ns = ...

local Inspect = {}

local INSPECT_CACHE_TTL = 180 -- seconds before re-inspecting a group member
local INSPECT_THROTTLE = 2.0 -- minimum seconds between NotifyInspect calls
local INSPECT_TIMEOUT = 4.0 -- seconds before considering a pending request timed out

-- cache[guid] = {
--   class = "PALADIN" | "WARRIOR",
--   hasHolyShield = bool | nil,
--   isProt = bool,
--   protPoints = number,
--   hasShield = bool | nil,
--   talentsReadable = bool,
--   inspectedAt = number,
-- }
local cache = {}
local pendingGUID = nil
local pendingUnit = nil
local pendingAt = 0
local lastRequestAt = 0

local function isInCombat()
  if InCombatLockdown and InCombatLockdown() then
    return true
  end
  return UnitAffectingCombat ~= nil and ns.Data.SafeBool(UnitAffectingCombat("player"))
end

local function isBlizzardInspectOpen()
  return InspectFrame ~= nil and InspectFrame.IsShown ~= nil and ns.Data.SafeBool(InspectFrame:IsShown())
end

local function readTraitsInspect(classFile)
  if not (C_Traits and C_Traits.HasValidInspectData and C_Traits.GetConfigInfo and C_Traits.GetTreeNodes and C_Traits.GetNodeInfo) then
    return nil
  end
  if not ns.Data.SafeBool(C_Traits.HasValidInspectData()) then
    return nil
  end

  local configID = (Constants and Constants.TraitConsts and Constants.TraitConsts.INSPECT_TRAIT_CONFIG_ID) or -1
  local cfg = C_Traits.GetConfigInfo(configID)
  if not cfg or ns.Data.IsSecret(cfg) or type(cfg.treeIDs) ~= "table" then
    return nil
  end

  local hasHolyShield = false
  local protMatches = 0
  local totalRanks = 0
  local protMap = classFile == "PALADIN" and ns.Data.PROT_PALADIN_TALENT_IDS or ns.Data.PROT_WARRIOR_TALENT_IDS

  for _, treeID in ipairs(cfg.treeIDs) do
    local nodes = C_Traits.GetTreeNodes(treeID)
    if type(nodes) == "table" then
      for _, nodeID in ipairs(nodes) do
        local node = C_Traits.GetNodeInfo(configID, nodeID)
        if node and not ns.Data.IsSecret(node) then
          local ranks = ns.Data.SafeNumber(node.ranksPurchased) or ns.Data.SafeNumber(node.activeRank) or 0
          if ranks > 0 then
            totalRanks = totalRanks + ranks
            local entryID = nil
            if node.activeEntry and not ns.Data.IsSecret(node.activeEntry) then
              entryID = ns.Data.SafeNumber(node.activeEntry.entryID)
            elseif type(node.entryIDs) == "table" then
              entryID = ns.Data.SafeNumber(node.entryIDs[1])
            end
            if entryID and C_Traits.GetEntryInfo and C_Traits.GetDefinitionInfo then
              local entry = C_Traits.GetEntryInfo(configID, entryID)
              local defID = entry and not ns.Data.IsSecret(entry) and ns.Data.SafeNumber(entry.definitionID) or nil
              if defID then
                local def = C_Traits.GetDefinitionInfo(defID)
                if def and not ns.Data.IsSecret(def) then
                  local sid = ns.Data.SafeNumber(def.spellID) or ns.Data.SafeNumber(def.overriddenSpellID)
                  local overrideName = ns.Data.SafeString(def.overrideName)
                  if classFile == "PALADIN" and ns.Data.IsHolyShieldSpell(sid, overrideName) then
                    hasHolyShield = true
                  end
                  if sid and protMap and protMap[sid] then
                    protMatches = protMatches + ranks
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
    hasHolyShield = hasHolyShield,
    protPoints = protMatches,
    isProt = hasHolyShield or (protMatches >= 8 and protMatches * 2 >= totalRanks) or protMatches >= 11,
    talentsReadable = totalRanks > 0 or hasHolyShield,
  }
end

local function readClassicTalentsInspect(classFile)
  if not (GetNumTalentTabs and GetNumTalents and GetTalentInfo) then
    return nil
  end
  local numTabs = ns.Data.SafeNumber(GetNumTalentTabs(true))
  if not numTabs or numTabs <= 0 then
    return nil
  end

  local hasHolyShield = false
  local tabPoints = {}
  local maxTab = 0
  local maxPoints = 0
  local totalPoints = 0

  for tab = 1, numTabs do
    local pts = 0
    if GetTalentTabInfo then
      local _, _, spent = GetTalentTabInfo(tab, true)
      pts = ns.Data.SafeNumber(spent) or 0
    end
    local numTalents = ns.Data.SafeNumber(GetNumTalents(tab, true)) or 0
    local counted = 0
    for i = 1, numTalents do
      local name, _, _, _, rank = GetTalentInfo(tab, i, true)
      name = ns.Data.SafeString(name)
      rank = ns.Data.SafeNumber(rank) or 0
      counted = counted + rank
      if classFile == "PALADIN" and rank > 0 and ns.Data.IsHolyShieldSpell(nil, name) then
        hasHolyShield = true
      end
    end
    if pts == 0 and counted > 0 then
      pts = counted
    end
    tabPoints[tab] = pts
    totalPoints = totalPoints + pts
    if pts > maxPoints then
      maxPoints = pts
      maxTab = tab
    end
  end

  -- In Vanilla: Paladin Protection = tab 2, Warrior Protection = tab 3.
  local protTab = (classFile == "PALADIN") and 2 or 3
  local protPoints = tabPoints[protTab] or 0
  local isProt = hasHolyShield or (protPoints >= 11 and maxTab == protTab)

  return {
    hasHolyShield = hasHolyShield,
    protPoints = protPoints,
    isProt = isProt,
    talentsReadable = totalPoints > 0 or numTabs > 0,
  }
end

function Inspect.GetInfo(guid)
  if not guid then
    return nil
  end
  return cache[guid]
end

function Inspect.NeedsInspect(guid, now)
  if not guid then
    return false
  end
  local entry = cache[guid]
  if not entry then
    return true
  end
  now = now or GetTime()
  return (now - (entry.inspectedAt or 0)) >= INSPECT_CACHE_TTL
end

function Inspect.RequestNext(units)
  if isInCombat() or isBlizzardInspectOpen() or not NotifyInspect then
    return false
  end
  local now = GetTime()
  if pendingGUID and (now - pendingAt) < INSPECT_TIMEOUT then
    return false
  end
  if (now - lastRequestAt) < INSPECT_THROTTLE then
    return false
  end

  for _, unit in ipairs(units) do
    if unit ~= "player" and UnitExists and ns.Data.SafeBool(UnitExists(unit)) then
      local online = not UnitIsConnected or ns.Data.SafeBool(UnitIsConnected(unit))
      if online then
        local cls = ns.Data.GetUnitClass(unit)
        if cls == "PALADIN" or cls == "WARRIOR" then
          local guid = UnitGUID and ns.Data.SafeString(UnitGUID(unit))
          if guid and Inspect.NeedsInspect(guid, now) then
            local canInsp = not CanInspect or ns.Data.SafeBool(CanInspect(unit, false))
            if canInsp then
              pendingGUID = guid
              pendingUnit = unit
              pendingAt = now
              lastRequestAt = now
              NotifyInspect(unit)
              return true
            end
          end
        end
      end
    end
  end
  return false
end

function Inspect.OnInspectReady(guid, groupUnits)
  guid = ns.Data.SafeString(guid)
  if not guid then
    return false
  end

  local unit = nil
  if pendingGUID == guid and pendingUnit and UnitGUID and ns.Data.SafeString(UnitGUID(pendingUnit)) == guid then
    unit = pendingUnit
  elseif type(groupUnits) == "table" then
    for _, u in ipairs(groupUnits) do
      if UnitGUID and ns.Data.SafeString(UnitGUID(u)) == guid then
        unit = u
        break
      end
    end
  end

  if pendingGUID == guid then
    pendingGUID = nil
    pendingUnit = nil
  end

  if not unit then
    return false
  end

  local cls = ns.Data.GetUnitClass(unit)
  if cls ~= "PALADIN" and cls ~= "WARRIOR" then
    return false
  end

  local parsed = readTraitsInspect(cls)
  if not parsed or not parsed.talentsReadable then
    local classicParsed = readClassicTalentsInspect(cls)
    if classicParsed and classicParsed.talentsReadable then
      parsed = classicParsed
    end
  end

  local hasShield = ns.Data.CheckUnitHasShield(unit)
  local prev = cache[guid]
  local resolvedHolyShield = prev and prev.hasHolyShield or nil
  if parsed and parsed.talentsReadable then
    resolvedHolyShield = parsed.hasHolyShield
  end
  local resolvedShield = prev and prev.hasShield or nil
  if hasShield ~= nil then
    resolvedShield = hasShield
  end
  local entry = {
    class = cls,
    hasHolyShield = resolvedHolyShield,
    isProt = (parsed and parsed.isProt) or (prev and prev.isProt) or false,
    protPoints = (parsed and parsed.protPoints) or (prev and prev.protPoints) or 0,
    hasShield = resolvedShield,
    talentsReadable = (parsed ~= nil and parsed.talentsReadable) or (prev and prev.talentsReadable) or false,
    inspectedAt = GetTime(),
  }
  cache[guid] = entry

  if not isBlizzardInspectOpen() and ClearInspectPlayer then
    ClearInspectPlayer()
  end
  return true
end

function Inspect.ClearCache()
  cache = {}
  pendingGUID = nil
  pendingUnit = nil
  pendingAt = 0
  lastRequestAt = 0
end

ns.Inspect = Inspect
