local addonName, ns = ...

local DEFAULT_DB = {
  enabled = true,
  showMode = "group", -- "always" | "group" | "needed" | "manual"
  autoOutOfZone = true,
  announceSummon = true,
  soundEnabled = true,
  lowShardThreshold = 3,
  ssWarnMinutes = 2,
  locked = false,
  scale = 1.0,
  point = nil,
}

local VALID_SHOW_MODES = {
  always = true,
  group = true,
  needed = true,
  manual = true,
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
  if type(LockUtilityDB) ~= "table" then
    LockUtilityDB = {}
  end
  local db = LockUtilityDB
  local boolKeys = { "enabled", "autoOutOfZone", "announceSummon", "soundEnabled", "locked" }
  for _, k in ipairs(boolKeys) do
    if type(db[k]) ~= "boolean" then
      db[k] = DEFAULT_DB[k]
    end
  end
  if not VALID_SHOW_MODES[db.showMode] then
    db.showMode = DEFAULT_DB.showMode
  end
  db.lowShardThreshold = clampNumber(db.lowShardThreshold, 0, 20, DEFAULT_DB.lowShardThreshold)
  db.ssWarnMinutes = clampNumber(db.ssWarnMinutes, 0, 10, DEFAULT_DB.ssWarnMinutes)
  db.scale = clampNumber(db.scale, 0.60, 1.80, DEFAULT_DB.scale)
  ns.db = db
  return db
end

ns.DEFAULT_DB = DEFAULT_DB
ns.initDB = initDB

local manualShown = false
local testMode = false
local lastWarnedSSExpire = false

local function isWarlock()
  if testMode then
    return true
  end
  if not UnitClass then
    return false
  end
  local _, cls = UnitClass("player")
  return safeString(cls) == "WARLOCK"
end

local function isInCombat()
  if InCombatLockdown and InCombatLockdown() then
    return true
  end
  return UnitAffectingCombat ~= nil and safeBool(UnitAffectingCombat("player"))
end

local function isSpellKnown(spellID)
  if C_SpellBook and C_SpellBook.IsSpellKnown then
    return safeBool(C_SpellBook.IsSpellKnown(spellID))
  end
  if IsPlayerSpell then
    return safeBool(IsPlayerSpell(spellID))
  end
  if IsSpellKnown then
    return safeBool(IsSpellKnown(spellID))
  end
  return false
end

local function getItemCount(itemID)
  if C_Item and C_Item.GetItemCount then
    return safeNumber(C_Item.GetItemCount(itemID, false)) or 0
  end
  if GetItemCount then
    return safeNumber(GetItemCount(itemID, false)) or 0
  end
  return 0
end

local function getItemCooldownRemaining(itemID)
  local start, duration, enable
  if C_Container and C_Container.GetItemCooldown then
    start, duration, enable = C_Container.GetItemCooldown(itemID)
  elseif GetItemCooldown then
    start, duration, enable = GetItemCooldown(itemID)
  end
  start = safeNumber(start)
  duration = safeNumber(duration)
  if not start or not duration or duration <= 1.5 or enable == 0 then
    return 0
  end
  local rem = (start + duration) - GetTime()
  return rem > 0 and rem or 0
end

local function getSpellName(spellID, fallback)
  if C_Spell and C_Spell.GetSpellName then
    local name = safeString(C_Spell.GetSpellName(spellID))
    if name and name ~= "" then
      return name
    end
  end
  if GetSpellInfo then
    local name = safeString(GetSpellInfo(spellID))
    if name and name ~= "" then
      return name
    end
  end
  return fallback
end

local function getItemName(itemID, fallback)
  if C_Item and C_Item.GetItemNameByID then
    local name = safeString(C_Item.GetItemNameByID(itemID))
    if name and name ~= "" then
      return name
    end
  end
  if GetItemInfo then
    local name = safeString(GetItemInfo(itemID))
    if name and name ~= "" then
      return name
    end
  end
  return fallback
end

local function playAlertSound()
  if not (ns.db and ns.db.soundEnabled) then
    return
  end
  if PlaySound and SOUNDKIT and SOUNDKIT.READY_CHECK then
    PlaySound(SOUNDKIT.READY_CHECK, "Master")
  end
end

local function findUnitSoulstoneBuff(unit)
  if isInCombat() or not (UnitExists and safeBool(UnitExists(unit))) then
    return nil
  end
  if C_UnitAuras and C_UnitAuras.GetAuraDataByIndex then
    for i = 1, 40 do
      local aura = C_UnitAuras.GetAuraDataByIndex(unit, i, "HELPFUL")
      if not aura then
        break
      end
      if not isSecret(aura) then
        local spellID = safeNumber(aura.spellId)
        if spellID and ns.Data.SOULSTONE_BUFF_IDS[spellID] then
          local exp = safeNumber(aura.expirationTime) or 0
          local rem = exp > 0 and math.max(0, exp - GetTime()) or 0
          local name = UnitName and safeString(UnitName(unit)) or unit
          return {
            unit = unit,
            holder = ns.Data.StripRealm(name),
            spellID = spellID,
            remaining = rem,
            expirationTime = exp,
          }
        end
      end
    end
  end
  return nil
end

local function scanSoulstoneState()
  local ownedItem = nil
  local cooldownRem = 0
  for _, entry in ipairs(ns.Data.SOULSTONE_ITEMS) do
    if getItemCount(entry.itemID) > 0 then
      ownedItem = entry
      cooldownRem = getItemCooldownRemaining(entry.itemID)
      break
    end
  end
  if cooldownRem == 0 then
    for _, entry in ipairs(ns.Data.SOULSTONE_ITEMS) do
      local rem = getItemCooldownRemaining(entry.itemID)
      if rem > cooldownRem then
        cooldownRem = rem
      end
    end
  end

  local bestSpell = nil
  for _, entry in ipairs(ns.Data.SOULSTONE_SPELLS) do
    if isSpellKnown(entry.spellID) then
      bestSpell = entry
      break
    end
  end

  local activeBuff = nil
  if not isInCombat() then
    for _, unit in ipairs(ns.Queue.GetGroupUnits()) do
      local found = findUnitSoulstoneBuff(unit)
      if found then
        activeBuff = found
        break
      end
    end
  end

  return {
    ownedItem = ownedItem,
    bestSpell = bestSpell,
    cooldown = cooldownRem,
    activeBuff = activeBuff,
    canCreate = bestSpell ~= nil,
    spellName = bestSpell and getSpellName(bestSpell.spellID, "Create Soulstone (" .. bestSpell.rank .. ")") or nil,
    itemName = ownedItem and getItemName(ownedItem.itemID, ownedItem.rank .. " Soulstone") or nil,
  }
end

local function scanHealthstoneState()
  local ownedItem = nil
  for _, entry in ipairs(ns.Data.HEALTHSTONE_ITEMS) do
    if getItemCount(entry.itemID) > 0 then
      ownedItem = entry
      break
    end
  end
  local bestSpell = nil
  for _, entry in ipairs(ns.Data.HEALTHSTONE_SPELLS) do
    if isSpellKnown(entry.spellID) then
      bestSpell = entry
      break
    end
  end
  return {
    ownedItem = ownedItem,
    bestSpell = bestSpell,
    canCreate = bestSpell ~= nil,
    spellName = bestSpell and getSpellName(bestSpell.spellID, "Create Healthstone (" .. bestSpell.rank .. ")") or nil,
  }
end

function ns.AddToSummonQueue(rawName, reason, playSound)
  local added = ns.Queue.Add(rawName, reason, testMode)
  if added and playSound then
    playAlertSound()
  end
  return added
end

function ns.RemoveFromSummonQueue(shortName, markDismissed)
  local removed = ns.Queue.Remove(shortName, markDismissed)
  ns.Refresh()
  return removed
end

function ns.ClearSummonQueue()
  ns.Queue.Clear()
  ns.Refresh()
end

function ns.GetQueue()
  return ns.Queue.List()
end

function ns.AnnounceSummon(targetName)
  if not (ns.db and ns.db.announceSummon and targetName and targetName ~= "" and SendChatMessage) then
    return false
  end
  local channel = nil
  if IsInRaid and safeBool(IsInRaid()) then
    channel = "RAID"
  elseif IsInGroup and safeBool(IsInGroup()) then
    channel = "PARTY"
  end
  if not channel then
    return false
  end
  SendChatMessage("Summoning " .. targetName .. " - please click the portal!", channel)
  return true
end

function ns.BuildState()
  local warlock = isWarlock()
  if not (ns.db and ns.db.enabled and warlock) then
    return { visible = false, isWarlock = warlock }
  end

  ns.Queue.SyncWithRoster(testMode)
  local queue = ns.Queue.List()

  local shards = testMode and 2 or getItemCount(ns.Data.SOUL_SHARD_ID)
  local ss = testMode and {
    ownedItem = { itemID = 16896, rank = "Major" },
    bestSpell = { spellID = 20757, itemID = 16896, rank = "Major" },
    cooldown = 0,
    activeBuff = { holder = "Liz", remaining = 95, expirationTime = GetTime() + 95 },
    canCreate = true,
    spellName = "Create Soulstone (Major)",
    itemName = "Major Soulstone",
  } or scanSoulstoneState()

  local hs = testMode and {
    ownedItem = nil,
    bestSpell = { spellID = 11730, rank = "Major" },
    canCreate = true,
    spellName = "Create Healthstone (Major)",
  } or scanHealthstoneState()

  local knowsSummon = testMode or isSpellKnown(ns.Data.RITUAL_OF_SUMMONING_SPELL)
  local inGroup = testMode
    or (IsInGroup ~= nil and safeBool(IsInGroup()))
    or (IsInRaid ~= nil and safeBool(IsInRaid()))
  local lowShards = shards <= (ns.db.lowShardThreshold or 3)

  local ssExpiring = ss.activeBuff ~= nil
    and ns.db.ssWarnMinutes > 0
    and ss.activeBuff.remaining > 0
    and ss.activeBuff.remaining <= (ns.db.ssWarnMinutes * 60)

  if ssExpiring and not lastWarnedSSExpire then
    lastWarnedSSExpire = true
    playAlertSound()
  elseif not ssExpiring then
    lastWarnedSSExpire = false
  end

  local needsAttention = (#queue > 0) or (not hs.ownedItem and hs.canCreate) or ssExpiring or lowShards
  local mode = ns.db.showMode
  local visible = false
  if testMode or manualShown then
    visible = true
  elseif mode == "always" then
    visible = true
  elseif mode == "group" then
    visible = inGroup
  elseif mode == "needed" then
    visible = inGroup and needsAttention
  elseif mode == "manual" then
    visible = false
  end

  return {
    visible = visible,
    isWarlock = true,
    isTest = testMode,
    inCombat = isInCombat(),
    inGroup = inGroup,
    shards = shards,
    lowShards = lowShards,
    knowsSummon = knowsSummon,
    summonSpellName = getSpellName(ns.Data.RITUAL_OF_SUMMONING_SPELL, "Ritual of Summoning"),
    soulstone = ss,
    ssExpiring = ssExpiring,
    healthstone = hs,
    queue = queue,
  }
end

function ns.Refresh()
  if not ns.db then
    return nil
  end
  local state = ns.BuildState()
  if ns.Panel and ns.Panel.Update then
    ns.Panel.Update(state)
  end
  return state
end

function ns.TogglePanel()
  manualShown = not manualShown
  testMode = false
  ns.Refresh()
end

function ns.ShowPanel()
  manualShown = true
  ns.Refresh()
end

function ns.HidePanel()
  manualShown = false
  testMode = false
  ns.Refresh()
end

function ns.StartTest()
  testMode = not testMode
  if testMode then
    ns.Queue.SetSample({
      { name = "Liz", unit = "party1", reason = "chat", addedAt = GetTime() },
      { name = "Grom", unit = "party2", reason = "zone", addedAt = GetTime() },
    })
  else
    ns.Queue.Clear()
  end
  ns.Refresh()
end

-- Event driver
local eventFrame = CreateFrame("Frame")
local EVENTS = {
  "ADDON_LOADED",
  "PLAYER_ENTERING_WORLD",
  "BAG_UPDATE_DELAYED",
  "GROUP_ROSTER_UPDATE",
  "ZONE_CHANGED_NEW_AREA",
  "SPELLS_CHANGED",
  "SPELL_UPDATE_COOLDOWN",
  "PLAYER_REGEN_DISABLED",
  "PLAYER_REGEN_ENABLED",
  "CHAT_MSG_PARTY",
  "CHAT_MSG_PARTY_LEADER",
  "CHAT_MSG_RAID",
  "CHAT_MSG_RAID_LEADER",
  "CHAT_MSG_WHISPER",
  "UNIT_AURA",
  "UNIT_SPELLCAST_START",
  "UNIT_SPELLCAST_SUCCEEDED",
}
for _, ev in ipairs(EVENTS) do
  eventFrame:RegisterEvent(ev)
end

local lastSummonTarget = nil

eventFrame:SetScript("OnEvent", function(_, event, arg1, arg2, arg3)
  if event == "ADDON_LOADED" then
    if arg1 ~= addonName then
      return
    end
    initDB()
    if ns.RegisterOptions then
      ns.RegisterOptions()
    end
    ns.Refresh()
    return
  end

  if not ns.db then
    return
  end

  if
    event == "CHAT_MSG_PARTY"
    or event == "CHAT_MSG_PARTY_LEADER"
    or event == "CHAT_MSG_RAID"
    or event == "CHAT_MSG_RAID_LEADER"
    or event == "CHAT_MSG_WHISPER"
  then
    if not isWarlock() or not ns.db.enabled then
      return
    end
    local msg = safeString(arg1)
    local sender = safeString(arg2)
    if msg and sender and ns.Data.IsSummonRequest(msg) then
      if ns.AddToSummonQueue(sender, "chat", true) then
        ns.Refresh()
      end
    end
    return
  end

  if event == "UNIT_SPELLCAST_START" then
    if arg1 == "player" and safeNumber(arg3) == ns.Data.RITUAL_OF_SUMMONING_SPELL then
      local tName = UnitName and safeString(UnitName("target"))
      if tName then
        lastSummonTarget = ns.Data.StripRealm(tName)
        ns.AnnounceSummon(lastSummonTarget)
      end
    end
    return
  end

  if event == "UNIT_SPELLCAST_SUCCEEDED" then
    if arg1 == "player" and safeNumber(arg3) == ns.Data.RITUAL_OF_SUMMONING_SPELL and lastSummonTarget then
      local done = lastSummonTarget
      lastSummonTarget = nil
      ns.RemoveFromSummonQueue(done, true)
    end
    return
  end

  if event == "UNIT_AURA" then
    if not isInCombat() then
      ns.Refresh()
    end
    return
  end

  if event == "PLAYER_REGEN_ENABLED" then
    ns.Refresh()
    return
  end

  ns.Refresh()
end)

-- Slash commands: /lockutility and /lu
SLASH_LOCKUTILITY1 = "/lockutility"
SLASH_LOCKUTILITY2 = "/lu"

SlashCmdList.LOCKUTILITY = function(msg)
  local cmd = strlower(strtrim(msg or ""))
  if cmd == "test" or cmd == "preview" then
    ns.StartTest()
  elseif cmd == "show" then
    ns.ShowPanel()
  elseif cmd == "hide" then
    ns.HidePanel()
  elseif cmd == "toggle" then
    ns.TogglePanel()
  elseif cmd == "clear" then
    ns.ClearSummonQueue()
  elseif cmd == "" or cmd == "options" or cmd == "config" then
    if ns.OpenOptions then
      ns.OpenOptions()
    end
  else
    print("|cff9482c9LockUtility:|r /lu [show | hide | toggle | clear | test | options]")
  end
end
