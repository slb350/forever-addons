local addonName, ns = ...

local DEFAULT_DB = {
  enabled = true,
  alertDead = true,
  alertMissing = true,
  alertPassive = true,
  combatOnly = true,
  ignoreDemonicSacrifice = true,
  soundEnabled = true,
  soundInterval = 3.0,
  soundChannel = "Master",
  opacity = 0.90,
  scale = 1.0,
}

-- Classes with permanent combat pets in WoW Forever.
local PET_CLASSES = {
  WARLOCK = true,
  HUNTER = true,
}

-- At least one pet summon spell must be known before warning about missing pet.
local PET_SUMMON_SPELLS = {
  WARLOCK = { 688, 697, 712, 691 }, -- Imp, Voidwalker, Succubus, Felhunter
  HUNTER = { 883 }, -- Call Pet
}

-- Forever Demonic Sacrifice buff IDs (Touch of Shadow, Burning Wish, Fel Energy, Fel Stamina).
local DEMONIC_SACRIFICE_BUFFS = {
  [18788] = true,
  [18789] = true,
  [18790] = true,
  [18791] = true,
  [18792] = true,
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
  if type(PetAlertDB) ~= "table" then
    PetAlertDB = {}
  end
  local db = PetAlertDB
  local boolKeys = {
    "enabled",
    "alertDead",
    "alertMissing",
    "alertPassive",
    "combatOnly",
    "ignoreDemonicSacrifice",
    "soundEnabled",
  }
  for _, k in ipairs(boolKeys) do
    if type(db[k]) ~= "boolean" then
      db[k] = DEFAULT_DB[k]
    end
  end
  db.soundInterval = clampNumber(db.soundInterval, 1.0, 10.0, DEFAULT_DB.soundInterval)
  if type(db.soundChannel) ~= "string" or db.soundChannel == "" then
    db.soundChannel = DEFAULT_DB.soundChannel
  end
  db.opacity = clampNumber(db.opacity, 0.20, 1.0, DEFAULT_DB.opacity)
  db.scale = clampNumber(db.scale, 0.50, 2.0, DEFAULT_DB.scale)
  ns.db = db
  return db
end

ns.DEFAULT_DB = DEFAULT_DB
ns.initDB = initDB

local testEndTime = nil
local testMode = nil
local cachedHasSacrifice = false
local dismountGraceUntil = 0

local function getPlayerClass()
  if not UnitClass then
    return nil
  end
  local _, cls = UnitClass("player")
  return safeString(cls)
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

local function knowsAnyPetSpell(cls)
  local list = PET_SUMMON_SPELLS[cls]
  if not list then
    return false
  end
  for _, spellID in ipairs(list) do
    if isSpellKnown(spellID) then
      return true
    end
  end
  return false
end

local function refreshSacrificeCache()
  if isInCombat() then
    return
  end
  local found = false
  if C_UnitAuras and C_UnitAuras.GetPlayerAuraBySpellID then
    for spellID in pairs(DEMONIC_SACRIFICE_BUFFS) do
      local aura = C_UnitAuras.GetPlayerAuraBySpellID(spellID)
      if aura and not isSecret(aura) then
        found = true
        break
      end
    end
  elseif C_UnitAuras and C_UnitAuras.GetAuraDataByIndex then
    for i = 1, 40 do
      local aura = C_UnitAuras.GetAuraDataByIndex("player", i, "HELPFUL")
      if not aura then
        break
      end
      if not isSecret(aura) then
        local sid = safeNumber(aura.spellId)
        if sid and DEMONIC_SACRIFICE_BUFFS[sid] then
          found = true
          break
        end
      end
    end
  end
  cachedHasSacrifice = found
end

local function isPetPassive()
  if not GetPetActionInfo then
    return false
  end
  local maxSlots = NUM_PET_ACTION_SLOTS or 10
  for i = 1, maxSlots do
    local name, _, _, isActive = GetPetActionInfo(i)
    local safeName = safeString(name)
    if safeName == "PET_MODE_PASSIVE" and safeBool(isActive) then
      return true
    end
  end
  return false
end

-- Returns { active = bool, mode = "dead"|"missing"|"passive"|nil, isTest = bool, hideAt = number|nil }
function ns.QueryState()
  if testEndTime then
    if GetTime() < testEndTime then
      return { active = true, mode = testMode or "dead", isTest = true, hideAt = testEndTime }
    end
    testEndTime = nil
    testMode = nil
  end

  if not (ns.db and ns.db.enabled) then
    return { active = false }
  end

  local cls = getPlayerClass()
  if not PET_CLASSES[cls] then
    return { active = false }
  end

  if UnitIsDeadOrGhost and safeBool(UnitIsDeadOrGhost("player")) then
    return { active = false }
  end
  if IsMounted and safeBool(IsMounted()) then
    return { active = false }
  end
  if UnitOnTaxi and safeBool(UnitOnTaxi("player")) then
    return { active = false }
  end
  if GetTime() < dismountGraceUntil then
    return { active = false }
  end

  local inCombat = isInCombat()
  if ns.db.combatOnly and not inCombat then
    return { active = false }
  end

  local rawHasPet = UnitExists ~= nil and UnitExists("pet") or false
  if isSecret(rawHasPet) then
    return { active = false }
  end
  local hasPet = safeBool(rawHasPet)
  if hasPet then
    local petDead = (UnitIsDeadOrGhost ~= nil and safeBool(UnitIsDeadOrGhost("pet")))
      or (UnitIsDead ~= nil and safeBool(UnitIsDead("pet")))
    if petDead then
      if ns.db.alertDead then
        return { active = true, mode = "dead", isTest = false }
      end
      return { active = false }
    end

    if inCombat and ns.db.alertPassive and isPetPassive() then
      return { active = true, mode = "passive", isTest = false }
    end

    return { active = false }
  end

  -- No pet exists.
  if not ns.db.alertMissing then
    return { active = false }
  end
  if not knowsAnyPetSpell(cls) then
    return { active = false }
  end
  if cls == "WARLOCK" and ns.db.ignoreDemonicSacrifice and cachedHasSacrifice then
    return { active = false }
  end

  return { active = true, mode = "missing", isTest = false }
end

function ns.Evaluate()
  if not ns.db then
    return nil
  end
  local state = ns.QueryState()
  if ns.Display and ns.Display.UpdateState then
    ns.Display.UpdateState(state)
  end
  return state
end

function ns.StartTest(mode, durationSeconds)
  local valid = { dead = true, missing = true, passive = true }
  local chosen = valid[mode] and mode or "dead"
  durationSeconds = durationSeconds or 8
  if testEndTime and chosen == testMode then
    testEndTime = nil
    testMode = nil
  else
    testMode = chosen
    testEndTime = GetTime() + durationSeconds
  end
  ns.Evaluate()
end

function ns.StopTest()
  testEndTime = nil
  testMode = nil
  ns.Evaluate()
end

-- Event driver
local eventFrame = CreateFrame("Frame")
local EVENTS = {
  "ADDON_LOADED",
  "PLAYER_ENTERING_WORLD",
  "PLAYER_REGEN_DISABLED",
  "PLAYER_REGEN_ENABLED",
  "PLAYER_MOUNT_DISPLAY_CHANGED",
  "PLAYER_DEAD",
  "PLAYER_ALIVE",
  "PLAYER_UNGHOST",
  "UNIT_PET",
  "PET_BAR_UPDATE",
  "SPELLS_CHANGED",
}
for _, ev in ipairs(EVENTS) do
  eventFrame:RegisterEvent(ev)
end

local petUnitEvents = { "UNIT_FLAGS", "UNIT_HEALTH" }
for _, ev in ipairs(petUnitEvents) do
  if eventFrame.RegisterUnitEvent then
    eventFrame:RegisterUnitEvent(ev, "pet")
  else
    eventFrame:RegisterEvent(ev)
  end
end

if eventFrame.RegisterUnitEvent then
  eventFrame:RegisterUnitEvent("UNIT_AURA", "player")
else
  eventFrame:RegisterEvent("UNIT_AURA")
end

local wasMounted = false

eventFrame:SetScript("OnEvent", function(_, event, arg1)
  if event == "ADDON_LOADED" then
    if arg1 ~= addonName then
      return
    end
    initDB()
    if ns.RegisterOptions then
      ns.RegisterOptions()
    end
    refreshSacrificeCache()
    if ns.Display then
      ns.Display.ApplySettings()
    end
    ns.Evaluate()
    return
  end

  if not ns.db then
    return
  end

  if event == "UNIT_AURA" then
    if arg1 == "player" then
      refreshSacrificeCache()
      ns.Evaluate()
    end
    return
  end

  if event == "PLAYER_MOUNT_DISPLAY_CHANGED" then
    local mounted = IsMounted ~= nil and safeBool(IsMounted())
    if wasMounted and not mounted then
      -- Mounting auto-dismisses pets and dismounting resummons them after a short beat.
      dismountGraceUntil = GetTime() + 2.0
    end
    wasMounted = mounted
    ns.Evaluate()
    return
  end

  if event == "UNIT_FLAGS" or event == "UNIT_HEALTH" then
    if arg1 ~= "pet" then
      return
    end
  end

  if event == "PLAYER_ENTERING_WORLD" or event == "PLAYER_REGEN_ENABLED" then
    refreshSacrificeCache()
  end

  ns.Evaluate()
end)

-- Slash commands: /petalert and /pa
SLASH_PETALERT1 = "/petalert"
SLASH_PETALERT2 = "/pa"

SlashCmdList.PETALERT = function(msg)
  local cmd = strlower(strtrim(msg or ""))
  if cmd == "test" or cmd == "dead" then
    ns.StartTest("dead", 8)
  elseif cmd == "missing" then
    ns.StartTest("missing", 8)
  elseif cmd == "passive" then
    ns.StartTest("passive", 8)
  elseif cmd == "stop" then
    ns.StopTest()
  elseif cmd == "" or cmd == "options" or cmd == "config" then
    if ns.OpenOptions then
      ns.OpenOptions()
    end
  else
    print("|cffff5533PetAlert:|r /pa [test | dead | missing | passive | stop | options]")
  end
end
