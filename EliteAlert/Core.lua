local addonName, ns = ...

local DEFAULT_DB = {
  enabled = true,
  disableInDungeons = true,
  opacity = 0.80,
  scale = 1.0,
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
  if type(EliteAlertDB) ~= "table" then
    EliteAlertDB = {}
  end
  local db = EliteAlertDB
  if type(db.enabled) ~= "boolean" then
    db.enabled = DEFAULT_DB.enabled
  end
  if type(db.disableInDungeons) ~= "boolean" then
    db.disableInDungeons = DEFAULT_DB.disableInDungeons
  end
  db.opacity = clampNumber(db.opacity, 0.10, 1.0, DEFAULT_DB.opacity)
  db.scale = clampNumber(db.scale, 0.50, 2.0, DEFAULT_DB.scale)
  ns.db = db
  return db
end

ns.DEFAULT_DB = DEFAULT_DB
ns.initDB = initDB

-- Preview state for /elitealert test [boss]
local testEndTime = nil
local testKind = "elite"

local function isSuppressedByDungeon()
  if not (ns.db and ns.db.disableInDungeons and IsInInstance) then
    return false
  end
  local inInstance, instanceType = IsInInstance()
  return inInstance and (instanceType == "party" or instanceType == "raid" or instanceType == "scenario")
end

local function isInCombat()
  if InCombatLockdown and InCombatLockdown() then
    return true
  end
  if UnitAffectingCombat and safeBool(UnitAffectingCombat("player")) then
    return true
  end
  return false
end

-- Returns { active = bool, kind = "elite"|"rareelite"|"worldboss"|nil, isTest = bool, hideAt = number|nil }
local function queryTargetState()
  if isInCombat() then
    testEndTime = nil
    return { active = false, kind = nil, isTest = false }
  end

  if testEndTime then
    if GetTime() < testEndTime then
      return { active = true, kind = testKind, isTest = true, hideAt = testEndTime }
    end
    testEndTime = nil
  end

  if not (ns.db and ns.db.enabled) or isSuppressedByDungeon() then
    return { active = false, kind = nil, isTest = false }
  end

  if not (UnitExists and safeBool(UnitExists("target"))) then
    return { active = false, kind = nil, isTest = false }
  end

  if UnitIsPlayer and safeBool(UnitIsPlayer("target")) then
    return { active = false, kind = nil, isTest = false }
  end

  if UnitIsDeadOrGhost and safeBool(UnitIsDeadOrGhost("target")) then
    return { active = false, kind = nil, isTest = false }
  end

  if UnitCanAttack and not safeBool(UnitCanAttack("player", "target")) then
    return { active = false, kind = nil, isTest = false }
  end

  local classification = UnitClassification and safeString(UnitClassification("target")) or nil
  if classification == "elite" or classification == "rareelite" or classification == "worldboss" then
    return {
      active = true,
      kind = classification,
      isTest = false,
    }
  end

  return { active = false, kind = nil, isTest = false }
end

local function evaluateTarget()
  if not ns.db then
    return
  end
  local state = queryTargetState()
  if ns.Display then
    ns.Display.UpdateState(state)
  end
  return state
end

function ns.StartTest(kind, durationSeconds)
  durationSeconds = durationSeconds or 10
  if testEndTime and (not kind or kind == testKind) then
    testEndTime = nil
  else
    testKind = (kind == "worldboss" or kind == "boss") and "worldboss" or "elite"
    testEndTime = GetTime() + durationSeconds
  end
  evaluateTarget()
end

function ns.StopTest()
  testEndTime = nil
  evaluateTarget()
end

ns.QueryTargetState = queryTargetState
ns.EvaluateTarget = evaluateTarget

-- Event driver
local eventFrame = CreateFrame("Frame")
eventFrame:RegisterEvent("ADDON_LOADED")
eventFrame:RegisterEvent("PLAYER_ENTERING_WORLD")
eventFrame:RegisterEvent("PLAYER_TARGET_CHANGED")
eventFrame:RegisterEvent("ZONE_CHANGED_NEW_AREA")
eventFrame:RegisterEvent("PLAYER_REGEN_DISABLED")
eventFrame:RegisterEvent("PLAYER_REGEN_ENABLED")

local targetUnitEvents = {
  "UNIT_CLASSIFICATION_CHANGED",
  "UNIT_FLAGS",
  "UNIT_HEALTH",
  "UNIT_FACTION",
}
for _, ev in ipairs(targetUnitEvents) do
  if eventFrame.RegisterUnitEvent then
    eventFrame:RegisterUnitEvent(ev, "target")
  else
    eventFrame:RegisterEvent(ev)
  end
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
    if ns.Display then
      ns.Display.ApplySettings()
    end
    evaluateTarget()
  elseif
    event == "UNIT_CLASSIFICATION_CHANGED"
    or event == "UNIT_FLAGS"
    or event == "UNIT_HEALTH"
    or event == "UNIT_FACTION"
  then
    if arg1 == "target" then
      evaluateTarget()
    end
  else
    evaluateTarget()
  end
end)

-- Slash commands: /elitealert and /ea
SLASH_ELITEALERT1 = "/elitealert"
SLASH_ELITEALERT2 = "/ea"

SlashCmdList.ELITEALERT = function(msg)
  local cmd = strlower(strtrim(msg or ""))
  if cmd == "test" or cmd == "preview" then
    ns.StartTest("elite", 10)
  elseif cmd == "boss" or cmd == "testboss" then
    ns.StartTest("worldboss", 10)
  elseif cmd == "stop" then
    ns.StopTest()
  elseif cmd == "" or cmd == "options" or cmd == "config" then
    if ns.OpenOptions then
      ns.OpenOptions()
    end
  else
    print("|cffffd13bEliteAlert:|r /ea [test | boss | stop | options]")
  end
end
