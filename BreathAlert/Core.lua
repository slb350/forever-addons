local addonName, ns = ...

local DEFAULT_DB = {
  enabled = true,
  threshold = 10,
  soundEnabled = true,
  soundChannel = "Master",
  scale = 1.0,
}

local VALID_CHANNELS = {
  Master = true,
  SFX = true,
  Dialog = true,
}

local function isSecret(value)
  return issecretvalue ~= nil and issecretvalue(value)
end

local function isPausedValue(v)
  return v == true or (type(v) == "number" and v > 0)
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
  if type(BreathAlertDB) ~= "table" then
    BreathAlertDB = {}
  end
  local db = BreathAlertDB
  if type(db.enabled) ~= "boolean" then
    db.enabled = DEFAULT_DB.enabled
  end
  db.threshold = math.floor(clampNumber(db.threshold, 3, 30, DEFAULT_DB.threshold) + 0.5)
  if type(db.soundEnabled) ~= "boolean" then
    db.soundEnabled = DEFAULT_DB.soundEnabled
  end
  if type(db.soundChannel) ~= "string" or not VALID_CHANNELS[db.soundChannel] then
    db.soundChannel = DEFAULT_DB.soundChannel
  end
  db.scale = clampNumber(db.scale, 0.5, 2.0, DEFAULT_DB.scale)
  ns.db = db
  return db
end

ns.DEFAULT_DB = DEFAULT_DB
ns.initDB = initDB

-- Breath state: nil when no active BREATH mirror timer exists.
-- { value = ms, maxValue = ms, scale = ratePerSec, paused = bool, updatedAt = GetTime() }
local breathState = nil
local pendingTimer = nil

local function cancelPendingTimer()
  if pendingTimer then
    pendingTimer:Cancel()
    pendingTimer = nil
  end
end

local function readCurrentMs(state)
  local now = GetTime()
  if GetMirrorTimerProgress then
    local progress = GetMirrorTimerProgress("BREATH")
    if not isSecret(progress) and type(progress) == "number" then
      state.value = progress
      state.updatedAt = now
      return progress
    end
  end
  if not state.paused then
    local dt = now - state.updatedAt
    if dt > 0 then
      state.value = state.value + state.scale * 1000 * dt
      state.updatedAt = now
    end
  end
  return state.value
end

-- Returns remaining seconds if breath is actively draining, or nil otherwise.
function ns.GetRemainingBreathSeconds()
  if not breathState then
    return nil
  end
  if breathState.paused or breathState.scale >= 0 then
    return nil
  end
  if UnitIsDeadOrGhost and UnitIsDeadOrGhost("player") then
    return nil
  end
  local ms = readCurrentMs(breathState)
  if ms < 0 then
    ms = 0
  end
  return ms / 1000 / (-breathState.scale)
end

local function stopLiveAlert()
  cancelPendingTimer()
  if ns.StopAlert then
    ns.StopAlert(false)
  end
end

function ns.EvaluateBreathState()
  cancelPendingTimer()
  local db = ns.db
  if not db or not db.enabled then
    stopLiveAlert()
    return
  end
  local remaining = ns.GetRemainingBreathSeconds()
  if not remaining then
    stopLiveAlert()
    return
  end
  local threshold = db.threshold or DEFAULT_DB.threshold
  if remaining <= threshold then
    if ns.StartAlert then
      ns.StartAlert(remaining)
    end
  else
    if ns.StopAlert then
      ns.StopAlert(false)
    end
    local waitSeconds = remaining - threshold
    if waitSeconds < 0.05 then
      waitSeconds = 0.05
    end
    pendingTimer = C_Timer.NewTimer(waitSeconds, function()
      pendingTimer = nil
      ns.EvaluateBreathState()
    end)
  end
end

local function onMirrorTimerStart(timer, value, maxValue, scale, paused)
  if isSecret(timer) or isSecret(value) or isSecret(maxValue) or isSecret(scale) or isSecret(paused) then
    return
  end
  if timer ~= "BREATH" then
    return
  end
  if type(value) ~= "number" or type(scale) ~= "number" then
    return
  end
  breathState = {
    value = value,
    maxValue = type(maxValue) == "number" and maxValue or value,
    scale = scale,
    paused = isPausedValue(paused),
    updatedAt = GetTime(),
  }
  ns.EvaluateBreathState()
end

local function onMirrorTimerPause(arg1, arg2)
  if isSecret(arg1) or isSecret(arg2) then
    return
  end
  if not breathState then
    return
  end
  -- Retail/Forever passes (timer, paused); tolerate legacy single-arg (paused) too.
  local paused
  if type(arg1) == "string" then
    if arg1 ~= "BREATH" then
      return
    end
    paused = isPausedValue(arg2)
  else
    paused = isPausedValue(arg1)
  end
  readCurrentMs(breathState)
  breathState.paused = paused
  ns.EvaluateBreathState()
end

local function onMirrorTimerStop(timer)
  if isSecret(timer) then
    return
  end
  if timer ~= "BREATH" then
    return
  end
  breathState = nil
  stopLiveAlert()
end

local function resyncMirrorTimers()
  breathState = nil
  stopLiveAlert()
  if not GetMirrorTimerInfo then
    return
  end
  for i = 1, 3 do
    local timer, value, maxValue, scale, paused = GetMirrorTimerInfo(i)
    if not isSecret(timer) and timer == "BREATH" then
      local current = value
      if GetMirrorTimerProgress then
        local progress = GetMirrorTimerProgress("BREATH")
        if not isSecret(progress) and type(progress) == "number" then
          current = progress
        end
      end
      onMirrorTimerStart(timer, current, maxValue, scale, paused)
      return
    end
  end
end

local eventFrame = CreateFrame("Frame")
eventFrame:RegisterEvent("ADDON_LOADED")
eventFrame:RegisterEvent("PLAYER_ENTERING_WORLD")
eventFrame:RegisterEvent("PLAYER_DEAD")
eventFrame:RegisterEvent("MIRROR_TIMER_START")
eventFrame:RegisterEvent("MIRROR_TIMER_PAUSE")
eventFrame:RegisterEvent("MIRROR_TIMER_STOP")

eventFrame:SetScript("OnEvent", function(_, event, a1, a2, a3, a4, a5)
  if event == "ADDON_LOADED" then
    if a1 == addonName then
      initDB()
      if ns.ApplyAlertSettings then
        ns.ApplyAlertSettings()
      end
      if ns.RegisterOptions then
        ns.RegisterOptions()
      end
    end
  elseif event == "PLAYER_ENTERING_WORLD" then
    resyncMirrorTimers()
  elseif event == "PLAYER_DEAD" then
    breathState = nil
    stopLiveAlert()
  elseif event == "MIRROR_TIMER_START" then
    onMirrorTimerStart(a1, a2, a3, a4, a5)
  elseif event == "MIRROR_TIMER_PAUSE" then
    onMirrorTimerPause(a1, a2)
  elseif event == "MIRROR_TIMER_STOP" then
    onMirrorTimerStop(a1)
  end
end)

SLASH_BREATHALERT1 = "/breathalert"
SLASH_BREATHALERT2 = "/ba"

SlashCmdList.BREATHALERT = function(msg)
  local cmd = strlower(strtrim(msg or ""))
  if cmd == "test" then
    if ns.StartTestAlert then
      ns.StartTestAlert(5)
    end
  elseif cmd == "stop" then
    if ns.StopAlert then
      ns.StopAlert(true)
    end
  else
    if ns.OpenOptions then
      ns.OpenOptions()
    end
  end
end
