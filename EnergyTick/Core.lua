local addonName, ns = ...

local TICK_DURATION = 2.0
local SPEND_GUARD_WINDOW = 0.14
local POWER_TYPE_MANA = (Enum and Enum.PowerType and Enum.PowerType.Mana) or 0
local POWER_TYPE_ENERGY = (Enum and Enum.PowerType and Enum.PowerType.Energy) or 3

local DEFAULT_DB = {
  enabled = true,
  combatOnly = false,
  showCountdown = true,
  showShiftZone = true,
  shiftWaitSeconds = 0.40,
  showManaBar = true,
  showManaText = true,
  manaHeight = 12,
  locked = false,
  width = 220,
  height = 14,
  opacity = 0.92,
  scale = 1.0,
  point = nil,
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
  if type(EnergyTickDB) ~= "table" then
    EnergyTickDB = {}
  end
  local db = EnergyTickDB
  local boolKeys = {
    "enabled",
    "combatOnly",
    "showCountdown",
    "showShiftZone",
    "showManaBar",
    "showManaText",
    "locked",
  }
  for _, k in ipairs(boolKeys) do
    if type(db[k]) ~= "boolean" then
      db[k] = DEFAULT_DB[k]
    end
  end
  db.shiftWaitSeconds = clampNumber(db.shiftWaitSeconds, 0.10, 0.80, DEFAULT_DB.shiftWaitSeconds)
  db.manaHeight = clampNumber(db.manaHeight, 6, 32, DEFAULT_DB.manaHeight)
  db.width = clampNumber(db.width, 100, 420, DEFAULT_DB.width)
  db.height = clampNumber(db.height, 6, 36, DEFAULT_DB.height)
  db.opacity = clampNumber(db.opacity, 0.20, 1.0, DEFAULT_DB.opacity)
  db.scale = clampNumber(db.scale, 0.50, 2.0, DEFAULT_DB.scale)
  ns.db = db
  return db
end

ns.DEFAULT_DB = DEFAULT_DB
ns.TICK_DURATION = TICK_DURATION
ns.POWER_TYPE_MANA = POWER_TYPE_MANA
ns.isSecret = isSecret
ns.initDB = initDB

local lastTickTime = 0
local lastSpendTime = -10
local tickSynced = false
local testEndTime = nil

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

local function isEnergyActive()
  if testEndTime and GetTime() < testEndTime then
    return true
  end
  local cls = getPlayerClass()
  if cls ~= "DRUID" and cls ~= "ROGUE" then
    return false
  end
  if UnitPowerType then
    local pType, pToken = UnitPowerType("player")
    if safeNumber(pType) == POWER_TYPE_ENERGY or safeString(pToken) == "ENERGY" then
      return true
    end
    return false
  end
  return cls == "ROGUE"
end

local function isShapeshiftedDruid()
  if getPlayerClass() ~= "DRUID" then
    return false
  end
  if GetShapeshiftForm then
    local form = safeNumber(GetShapeshiftForm())
    if form and form > 0 then
      return true
    end
  end
  if UnitPowerType then
    local pType, pToken = UnitPowerType("player")
    local numType = safeNumber(pType)
    local strToken = safeString(pToken)
    if (numType ~= nil and numType ~= POWER_TYPE_MANA) or (strToken ~= nil and strToken ~= "MANA") then
      return true
    end
  end
  return false
end

local function isTestActive()
  if testEndTime then
    if GetTime() < testEndTime then
      return true
    end
    testEndTime = nil
  end
  return false
end

function ns.IsDruid()
  return getPlayerClass() == "DRUID"
end

function ns.ShouldShowEnergy()
  if isTestActive() then
    return true, true
  end
  if not (ns.db and ns.db.enabled) then
    return false, false
  end
  if not isEnergyActive() then
    return false, false
  end
  if ns.db.combatOnly and not isInCombat() then
    return false, false
  end
  return true, false
end

function ns.ShouldShowMana()
  if isTestActive() then
    return ns.db ~= nil and ns.db.showManaBar == true, true
  end
  if not (ns.db and ns.db.enabled and ns.db.showManaBar) then
    return false, false
  end
  if not isShapeshiftedDruid() then
    return false, false
  end
  if ns.db.combatOnly and not isInCombat() then
    return false, false
  end
  return true, false
end

function ns.ShouldShow()
  local showEnergy, isTest = ns.ShouldShowEnergy()
  local showMana, isTestMana = ns.ShouldShowMana()
  return showEnergy or showMana, isTest or isTestMana
end

-- Returns elapsed (0..2.0), remaining (0..2.0), progress (0..1.0), synced (bool).
function ns.GetTickProgress(now)
  now = now or GetTime()
  if lastTickTime <= 0 then
    lastTickTime = now
  end
  local elapsed = (now - lastTickTime) % TICK_DURATION
  local remaining = TICK_DURATION - elapsed
  return elapsed, remaining, elapsed / TICK_DURATION, tickSynced
end

function ns.RecordEnergyUpdate(now)
  now = now or GetTime()
  -- Ignore updates caused immediately by spending energy on an ability cast.
  if (now - lastSpendTime) < SPEND_GUARD_WINDOW then
    return false
  end
  -- If already synced recently within the same tick, keep the cleaner server cadence unless drifted.
  if tickSynced then
    local elapsed = (now - lastTickTime) % TICK_DURATION
    local distFromBoundary = math.min(elapsed, TICK_DURATION - elapsed)
    if distFromBoundary > 0.25 and (now - lastTickTime) < 0.75 then
      return false
    end
  end
  lastTickTime = now
  tickSynced = true
  if ns.Display and ns.Display.PulseTick then
    ns.Display.PulseTick()
  end
  return true
end

function ns.RecordSpellSpend(now)
  lastSpendTime = now or GetTime()
end

function ns.Evaluate()
  if not ns.db then
    return
  end
  local showEnergy, isTestEnergy = ns.ShouldShowEnergy()
  local showMana, isTestMana = ns.ShouldShowMana()
  if ns.Display and ns.Display.SetVisible then
    ns.Display.SetVisible(showEnergy, showMana, isTestEnergy or isTestMana)
  end
end

function ns.StartTest(durationSeconds)
  durationSeconds = durationSeconds or 12
  if testEndTime and GetTime() < testEndTime then
    testEndTime = nil
  else
    testEndTime = GetTime() + durationSeconds
    lastTickTime = GetTime()
    tickSynced = true
  end
  ns.Evaluate()
end

function ns.StopTest()
  testEndTime = nil
  ns.Evaluate()
end

function ns.ResetPosition()
  if ns.db then
    ns.db.point = nil
  end
  if ns.Display and ns.Display.ApplySettings then
    ns.Display.ApplySettings()
  end
end

-- Event driver
local eventFrame = CreateFrame("Frame")
eventFrame:RegisterEvent("ADDON_LOADED")
eventFrame:RegisterEvent("PLAYER_ENTERING_WORLD")
eventFrame:RegisterEvent("UPDATE_SHAPESHIFT_FORM")
eventFrame:RegisterEvent("PLAYER_REGEN_DISABLED")
eventFrame:RegisterEvent("PLAYER_REGEN_ENABLED")

local playerUnitEvents = {
  "UNIT_POWER_UPDATE",
  "UNIT_MAXPOWER",
  "UNIT_DISPLAYPOWER",
  "UNIT_SPELLCAST_SUCCEEDED",
}
for _, ev in ipairs(playerUnitEvents) do
  if eventFrame.RegisterUnitEvent then
    eventFrame:RegisterUnitEvent(ev, "player")
  else
    eventFrame:RegisterEvent(ev)
  end
end

eventFrame:SetScript("OnEvent", function(_, event, arg1, arg2)
  if event == "ADDON_LOADED" then
    if arg1 ~= addonName then
      return
    end
    initDB()
    if ns.RegisterOptions then
      ns.RegisterOptions()
    end
    if ns.Display then
      ns.Display.ApplySettings()
    end
    ns.Evaluate()
    return
  end

  if not ns.db then
    return
  end

  if event == "UNIT_SPELLCAST_SUCCEEDED" then
    if arg1 == "player" then
      ns.RecordSpellSpend()
    end
    return
  end

  if event == "UNIT_POWER_UPDATE" then
    if arg1 == "player" then
      local powerToken = safeString(arg2)
      if powerToken == "ENERGY" then
        ns.RecordEnergyUpdate()
      elseif powerToken == "MANA" or powerToken == nil then
        if ns.Display and ns.Display.UpdateMana then
          ns.Display.UpdateMana()
        end
      end
    end
    return
  end

  if event == "UNIT_MAXPOWER" then
    if arg1 == "player" and ns.Display and ns.Display.UpdateMana then
      ns.Display.UpdateMana()
    end
    return
  end

  if event == "UNIT_DISPLAYPOWER" or event == "UPDATE_SHAPESHIFT_FORM" then
    if isEnergyActive() and not tickSynced then
      lastTickTime = GetTime()
    end
    ns.Evaluate()
    return
  end

  ns.Evaluate()
end)

-- Slash commands: /energytick and /et
SLASH_ENERGYTICK1 = "/energytick"
SLASH_ENERGYTICK2 = "/et"

SlashCmdList.ENERGYTICK = function(msg)
  local cmd = strlower(strtrim(msg or ""))
  if cmd == "test" or cmd == "preview" then
    ns.StartTest(12)
  elseif cmd == "stop" then
    ns.StopTest()
  elseif cmd == "lock" then
    if ns.db then
      ns.db.locked = not ns.db.locked
      print("|cffffd13bEnergyTick:|r Position " .. (ns.db.locked and "locked." or "unlocked (drag bar to move)."))
    end
  elseif cmd == "reset" then
    ns.ResetPosition()
    print("|cffffd13bEnergyTick:|r Position reset.")
  elseif cmd == "" or cmd == "options" or cmd == "config" then
    if ns.OpenOptions then
      ns.OpenOptions()
    end
  else
    print("|cffffd13bEnergyTick:|r /et [test | stop | lock | reset | options]")
  end
end
