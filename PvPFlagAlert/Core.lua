local addonName, ns = ...

local DEFAULT_DB = {
  enabled = true,
  warnOnPvPTarget = true,
  opacity = 0.80,
  scale = 1.0,
  hideInPvPInstances = false,
}

-- GetPVPTimer() returns 301000 ms (5m01s) when PvP is permanently on (/pvp or PvP zone),
-- and counts down from 300000 ms (5m00s) to 0 when dropping off.
local PERMANENT_TIMER_SENTINEL_MS = 301000
local FULL_PVP_TIMER_MS = 300000
local ALERT_WINDOW_SEC = 10
local ALERT_WINDOW_MS = ALERT_WINDOW_SEC * 1000
local FIRST_WINDOW_MIN_MS = FULL_PVP_TIMER_MS - ALERT_WINDOW_MS
local WATCH_INTERVAL_SEC = 0.5

local function isSecret(value)
  return issecretvalue ~= nil and issecretvalue(value)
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
  if type(PvPFlagAlertDB) ~= "table" then
    PvPFlagAlertDB = {}
  end
  local db = PvPFlagAlertDB
  if type(db.enabled) ~= "boolean" then
    db.enabled = DEFAULT_DB.enabled
  end
  if type(db.warnOnPvPTarget) ~= "boolean" then
    db.warnOnPvPTarget = DEFAULT_DB.warnOnPvPTarget
  end
  db.opacity = clampNumber(db.opacity, 0.10, 1.0, DEFAULT_DB.opacity)
  db.scale = clampNumber(db.scale, 0.50, 2.0, DEFAULT_DB.scale)
  if type(db.hideInPvPInstances) ~= "boolean" then
    db.hideInPvPInstances = DEFAULT_DB.hideInPvPInstances
  end
  ns.db = db
  return db
end

ns.DEFAULT_DB = DEFAULT_DB
ns.initDB = initDB

-- State:
-- testEndTime: GetTime() timestamp when /pvpflag test preview ends, or nil.
-- wasSelfFlagged: tracks unflagged -> permanently flagged transitions for the initial 10s alert.
-- permanentAlertUntil: GetTime() timestamp when a permanent-flag alert hides, or nil.
local testEndTime = nil
local wasSelfFlagged = false
local permanentAlertUntil = nil
local watchElapsed = 0
local eventFrame = CreateFrame("Frame")

local function isSuppressedByInstance()
  if not (ns.db and ns.db.hideInPvPInstances and IsInInstance) then
    return false
  end
  local inInstance, instanceType = IsInInstance()
  return inInstance and (instanceType == "pvp" or instanceType == "arena")
end

-- Returns { active = bool, ffa = bool, remainingMs = number|nil, isTest = bool, isTarget = bool,
--           selfFlagged = bool, hideBelowMs = number|nil, hideAt = number|nil }
local function queryPvPState()
  local now = GetTime()

  if testEndTime then
    local remaining = (testEndTime - now) * 1000
    if remaining > 0 then
      return { active = true, ffa = false, remainingMs = remaining, isTest = true, isTarget = false, selfFlagged = false }
    end
    testEndTime = nil
  end

  if not (ns.db and ns.db.enabled) or isSuppressedByInstance() then
    wasSelfFlagged = false
    permanentAlertUntil = nil
    return { active = false, ffa = false, remainingMs = nil, isTest = false, isTarget = false, selfFlagged = false }
  end

  local rawPvP = UnitIsPVP and UnitIsPVP("player") or false
  local rawFFA = UnitIsPVPFreeForAll and UnitIsPVPFreeForAll("player") or false
  local isPvP = (not isSecret(rawPvP)) and (rawPvP == true or rawPvP == 1)
  local isFFA = (not isSecret(rawFFA)) and (rawFFA == true or rawFFA == 1)

  local timerRunning = false
  if IsPVPTimerRunning then
    local rawRunning = IsPVPTimerRunning()
    if not isSecret(rawRunning) then
      timerRunning = rawRunning == true or rawRunning == 1
    end
  end

  local remainingMs = nil
  if timerRunning and GetPVPTimer then
    local rawMs = GetPVPTimer()
    if not isSecret(rawMs) and type(rawMs) == "number" and rawMs > 0 and rawMs < PERMANENT_TIMER_SENTINEL_MS then
      remainingMs = rawMs
    end
  end

  local selfFlagged = isPvP or isFFA or remainingMs ~= nil
  if selfFlagged then
    if remainingMs ~= nil then
      wasSelfFlagged = true
      permanentAlertUntil = nil
      if remainingMs > FIRST_WINDOW_MIN_MS then
        return {
          active = true,
          ffa = isFFA,
          remainingMs = remainingMs,
          isTest = false,
          isTarget = false,
          selfFlagged = true,
          hideBelowMs = FIRST_WINDOW_MIN_MS,
        }
      elseif remainingMs <= ALERT_WINDOW_MS then
        return {
          active = true,
          ffa = isFFA,
          remainingMs = remainingMs,
          isTest = false,
          isTarget = false,
          selfFlagged = true,
        }
      end
    else
      if not wasSelfFlagged then
        wasSelfFlagged = true
        permanentAlertUntil = now + ALERT_WINDOW_SEC
      end
      if permanentAlertUntil and now < permanentAlertUntil then
        return {
          active = true,
          ffa = isFFA,
          remainingMs = nil,
          isTest = false,
          isTarget = false,
          selfFlagged = true,
          hideAt = permanentAlertUntil,
        }
      end
    end
  else
    wasSelfFlagged = false
    permanentAlertUntil = nil
  end

  if ns.db.warnOnPvPTarget and UnitExists and UnitExists("target") then
    local rawIsSelf = UnitIsUnit and UnitIsUnit("target", "player") or false
    local isSelf = (not isSecret(rawIsSelf)) and (rawIsSelf == true or rawIsSelf == 1)
    if not isSelf then
      local rawTargetPvP = UnitIsPVP and UnitIsPVP("target") or false
      local rawTargetFFA = UnitIsPVPFreeForAll and UnitIsPVPFreeForAll("target") or false
      local targetPvP = (not isSecret(rawTargetPvP)) and (rawTargetPvP == true or rawTargetPvP == 1)
      local targetFFA = (not isSecret(rawTargetFFA)) and (rawTargetFFA == true or rawTargetFFA == 1)
      if targetPvP or targetFFA then
        local rawIsPlayer = UnitIsPlayer and UnitIsPlayer("target") or false
        local rawCanAttack = UnitCanAttack and UnitCanAttack("player", "target") or false
        local targetIsPlayer = (not isSecret(rawIsPlayer)) and (rawIsPlayer == true or rawIsPlayer == 1)
        local targetCanAttack = (not isSecret(rawCanAttack)) and (rawCanAttack == true or rawCanAttack == 1)
        -- Skip friendly NPCs (vendors, flight masters, town guards); still warn on PvP players and attackable NPCs.
        if targetIsPlayer or targetCanAttack then
          return {
            active = true,
            ffa = targetFFA,
            remainingMs = nil,
            isTest = false,
            isTarget = true,
            selfFlagged = selfFlagged,
          }
        end
      end
    end
  end

  return { active = false, ffa = false, remainingMs = nil, isTest = false, isTarget = false, selfFlagged = selfFlagged }
end

local function formatCountdown(remainingMs)
  if type(remainingMs) ~= "number" or remainingMs <= 0 then
    return "0:00"
  end
  local totalSec = math.ceil(remainingMs / 1000)
  local mins = math.floor(totalSec / 60)
  local secs = totalSec % 60
  return string.format("%d:%02d", mins, secs)
end

local evaluatePvP

local function onBackgroundWatch(_, elapsed)
  watchElapsed = watchElapsed + (elapsed or 0)
  if watchElapsed < WATCH_INTERVAL_SEC then
    return
  end
  watchElapsed = 0
  evaluatePvP()
end

local function updateBackgroundWatcher(state)
  -- While self-flagged and the overlay is hidden during the middle of the 5m timer,
  -- poll periodically so the overlay wakes up automatically for the final 10s.
  if state and state.selfFlagged and not state.active then
    eventFrame:SetScript("OnUpdate", onBackgroundWatch)
  else
    eventFrame:SetScript("OnUpdate", nil)
    watchElapsed = 0
  end
end

evaluatePvP = function()
  if not ns.db then
    return
  end
  local state = queryPvPState()
  if ns.Display then
    ns.Display.UpdateState(state)
  end
  updateBackgroundWatcher(state)
  return state
end

function ns.StartTest(durationSeconds)
  durationSeconds = durationSeconds or 15
  if testEndTime then
    testEndTime = nil
  else
    testEndTime = GetTime() + durationSeconds
  end
  evaluatePvP()
end

function ns.StopTest()
  testEndTime = nil
  evaluatePvP()
end

ns.QueryPvPState = queryPvPState
ns.FormatCountdown = formatCountdown
ns.EvaluatePvP = evaluatePvP

-- Event driver
eventFrame:RegisterEvent("ADDON_LOADED")
eventFrame:RegisterEvent("PLAYER_ENTERING_WORLD")
eventFrame:RegisterEvent("PLAYER_PVP_FLAG_CHANGED")
eventFrame:RegisterEvent("PVP_TIMER_UPDATE")
eventFrame:RegisterEvent("PLAYER_TARGET_CHANGED")
eventFrame:RegisterEvent("ZONE_CHANGED_NEW_AREA")
if eventFrame.RegisterUnitEvent then
  eventFrame:RegisterUnitEvent("UNIT_FACTION", "player", "target")
else
  eventFrame:RegisterEvent("UNIT_FACTION")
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
    evaluatePvP()
  elseif event == "UNIT_FACTION" then
    if arg1 == "player" or arg1 == "target" then
      evaluatePvP()
    end
  else
    evaluatePvP()
  end
end)

-- Slash commands: /pvpflag and /pfa
SLASH_PVPFLAGALERT1 = "/pvpflag"
SLASH_PVPFLAGALERT2 = "/pfa"

SlashCmdList.PVPFLAGALERT = function(msg)
  local cmd = strlower(strtrim(msg or ""))
  if cmd == "test" or cmd == "preview" then
    ns.StartTest(15)
  elseif cmd == "stop" then
    ns.StopTest()
  elseif cmd == "" or cmd == "options" or cmd == "config" then
    if ns.OpenOptions then
      ns.OpenOptions()
    end
  else
    print("|cffff4444PvPFlagAlert:|r /pvpflag [test | stop | options]")
  end
end
