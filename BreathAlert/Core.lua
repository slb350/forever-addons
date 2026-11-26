local addonName, ns = ...

local DEFAULT_DB = {
  enabled = true,
  threshold = 10,
  soundEnabled = true,
  buffEnabled = true,
  buffThreshold = 10,
  buffSoundEnabled = true,
  soundChannel = "Master",
  scale = 1.0,
}

local VALID_CHANNELS = {
  Master = true,
  SFX = true,
  Dialog = true,
}

-- Known Vanilla/Classic/Forever water breathing buff spell IDs.
local WATER_BREATHING_SPELL_IDS = {
  [131] = true,   -- Water Breathing (Shaman)
  [5697] = true,  -- Unending Breath (Warlock)
  [7178] = true,  -- Water Breathing (Elixir of Water Breathing)
  [22808] = true, -- Water Breathing (Elixir of Greater Water Breathing variant)
  [22809] = true, -- Greater Water Breathing (Elixir of Greater Water Breathing)
}

-- Case-insensitive English buff name fallback for any custom/quest water breathing buff.
local WATER_BREATHING_NAMES = {
  ["water breathing"] = true,
  ["greater water breathing"] = true,
  ["unending breath"] = true,
  ["underwater breathing"] = true,
}

local AURA_SCAN_LIMIT = 40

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
  if type(db.buffEnabled) ~= "boolean" then
    db.buffEnabled = DEFAULT_DB.buffEnabled
  end
  db.buffThreshold = math.floor(clampNumber(db.buffThreshold, 3, 60, DEFAULT_DB.buffThreshold) + 0.5)
  if type(db.buffSoundEnabled) ~= "boolean" then
    db.buffSoundEnabled = DEFAULT_DB.buffSoundEnabled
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
local pendingBreathTimer = nil

-- Water breathing buff expiration timestamp (GetTime() units), or nil when none / permanent.
local buffExpirationTime = nil
local pendingBuffTimer = nil

local function cancelPendingBreathTimer()
  if pendingBreathTimer then
    pendingBreathTimer:Cancel()
    pendingBreathTimer = nil
  end
end

local function cancelPendingBuffTimer()
  if pendingBuffTimer then
    pendingBuffTimer:Cancel()
    pendingBuffTimer = nil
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

-- Returns remaining seconds on the longest active timed water breathing buff, or nil.
function ns.GetRemainingBuffSeconds()
  if not buffExpirationTime then
    return nil
  end
  if UnitIsDeadOrGhost and UnitIsDeadOrGhost("player") then
    return nil
  end
  local remaining = buffExpirationTime - GetTime()
  if remaining <= 0 then
    return nil
  end
  return remaining
end

local function isWaterBreathingAura(aura)
  if not aura or isSecret(aura) then
    return false
  end
  local spellId = aura.spellId
  if spellId ~= nil and not isSecret(spellId) and WATER_BREATHING_SPELL_IDS[spellId] then
    return true
  end
  local name = aura.name
  if type(name) == "string" and not isSecret(name) and WATER_BREATHING_NAMES[strlower(name)] then
    return true
  end
  return false
end

local function scanWaterBreathingBuffs()
  buffExpirationTime = nil
  if UnitIsDeadOrGhost and UnitIsDeadOrGhost("player") then
    return
  end
  if not (C_UnitAuras and C_UnitAuras.GetAuraDataByIndex) then
    return
  end

  local now = GetTime()
  local bestExpiration = nil
  for i = 1, AURA_SCAN_LIMIT do
    local ok, aura = pcall(C_UnitAuras.GetAuraDataByIndex, "player", i, "HELPFUL")
    if not ok or not aura then
      break
    end
    if isWaterBreathingAura(aura) then
      local duration = aura.duration
      local expiration = aura.expirationTime
      if not isSecret(duration) and not isSecret(expiration) and type(duration) == "number" and type(expiration) == "number" then
        -- Permanent/untimed water breathing aura covers the player indefinitely.
        if duration == 0 or expiration == 0 then
          buffExpirationTime = nil
          return
        end
        if expiration > now and (not bestExpiration or expiration > bestExpiration) then
          bestExpiration = expiration
        end
      end
    end
  end
  buffExpirationTime = bestExpiration
end

function ns.EvaluateAlerts()
  cancelPendingBreathTimer()
  cancelPendingBuffTimer()

  local db = ns.db
  if not db or not db.enabled then
    if ns.StopAlert then
      ns.StopAlert(false)
    end
    return
  end

  -- Priority 1: Critical low breath (red + klaxon).
  local breathRemaining = ns.GetRemainingBreathSeconds()
  local breathThreshold = db.threshold or DEFAULT_DB.threshold
  if breathRemaining then
    if breathRemaining <= breathThreshold then
      if ns.StartAlert then
        ns.StartAlert("breath", breathRemaining)
      end
      return
    end
    local waitSeconds = breathRemaining - breathThreshold
    if waitSeconds < 0.05 then
      waitSeconds = 0.05
    end
    pendingBreathTimer = C_Timer.NewTimer(waitSeconds, function()
      pendingBreathTimer = nil
      ns.EvaluateAlerts()
    end)
  end

  -- Priority 2: Expiring water breathing buff (orange + voice).
  if db.buffEnabled then
    local buffRemaining = ns.GetRemainingBuffSeconds()
    local buffThreshold = db.buffThreshold or DEFAULT_DB.buffThreshold
    if buffRemaining then
      if buffRemaining <= buffThreshold then
        if ns.StartAlert then
          ns.StartAlert("buff", buffRemaining)
        end
        return
      end
      local waitSeconds = buffRemaining - buffThreshold
      if waitSeconds < 0.05 then
        waitSeconds = 0.05
      end
      pendingBuffTimer = C_Timer.NewTimer(waitSeconds, function()
        pendingBuffTimer = nil
        ns.EvaluateAlerts()
      end)
    end
  end

  if ns.StopAlert then
    ns.StopAlert(false)
  end
end

-- Backwards-compatible alias for options/tests.
ns.EvaluateBreathState = ns.EvaluateAlerts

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
  ns.EvaluateAlerts()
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
  ns.EvaluateAlerts()
end

local function onMirrorTimerStop(timer)
  if isSecret(timer) then
    return
  end
  if timer ~= "BREATH" then
    return
  end
  breathState = nil
  ns.EvaluateAlerts()
end

local function resyncMirrorTimers()
  breathState = nil
  if GetMirrorTimerInfo then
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
        if type(current) == "number" and type(scale) == "number" then
          breathState = {
            value = current,
            maxValue = type(maxValue) == "number" and maxValue or current,
            scale = scale,
            paused = isPausedValue(paused),
            updatedAt = GetTime(),
          }
        end
        break
      end
    end
  end
  scanWaterBreathingBuffs()
  ns.EvaluateAlerts()
end

local eventFrame = CreateFrame("Frame")
eventFrame:RegisterEvent("ADDON_LOADED")
eventFrame:RegisterEvent("PLAYER_ENTERING_WORLD")
eventFrame:RegisterEvent("PLAYER_DEAD")
eventFrame:RegisterEvent("MIRROR_TIMER_START")
eventFrame:RegisterEvent("MIRROR_TIMER_PAUSE")
eventFrame:RegisterEvent("MIRROR_TIMER_STOP")
if eventFrame.RegisterUnitEvent then
  eventFrame:RegisterUnitEvent("UNIT_AURA", "player")
else
  eventFrame:RegisterEvent("UNIT_AURA")
end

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
    buffExpirationTime = nil
    ns.EvaluateAlerts()
  elseif event == "MIRROR_TIMER_START" then
    onMirrorTimerStart(a1, a2, a3, a4, a5)
  elseif event == "MIRROR_TIMER_PAUSE" then
    onMirrorTimerPause(a1, a2)
  elseif event == "MIRROR_TIMER_STOP" then
    onMirrorTimerStop(a1)
  elseif event == "UNIT_AURA" then
    if a1 == "player" then
      scanWaterBreathingBuffs()
      ns.EvaluateAlerts()
    end
  end
end)

SLASH_BREATHALERT1 = "/breathalert"
SLASH_BREATHALERT2 = "/ba"

SlashCmdList.BREATHALERT = function(msg)
  local cmd = strlower(strtrim(msg or ""))
  if cmd == "test" then
    if ns.StartTestAlert then
      ns.StartTestAlert("breath", 5)
    end
  elseif cmd == "testbuff" or cmd == "buff" then
    if ns.StartTestAlert then
      ns.StartTestAlert("buff", 5)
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
