local _, ns = ...

local KLAXON_FILE = "Interface\\AddOns\\BreathAlert\\Media\\klaxon.mp3"
local BUFF_VOICE_FILE = "Interface\\AddOns\\BreathAlert\\Media\\buff_expiring.mp3"

local MODE_CONFIG = {
  breath = {
    soundFile = KLAXON_FILE,
    soundKey = "soundEnabled",
    soundInterval = 2.0,
    flashFrequency = 2.4,
    title = "BREATH LOW!",
    zeroTitle = "DROWNING!",
    baseColor = { 1.0, 0.08, 0.08 },
    pulseColor = { 1.0, 0.22, 0.08 },
    countdownColor = { 1.0, 0.2, 0.1 },
  },
  buff = {
    soundFile = BUFF_VOICE_FILE,
    soundKey = "buffSoundEnabled",
    soundInterval = 5.0,
    flashFrequency = 1.8,
    title = "WATER BREATHING!",
    zeroTitle = "WATER BREATHING!",
    baseColor = { 1.0, 0.45, 0.0 },
    pulseColor = { 1.0, 0.72, 0.12 },
    countdownColor = { 1.0, 0.62, 0.12 },
  },
}

local alertFrame = CreateFrame("Frame", "BreathAlertFrame", UIParent)
alertFrame:SetSize(820, 180)
alertFrame:SetPoint("CENTER", UIParent, "CENTER", 0, 150)
alertFrame:SetFrameStrata("FULLSCREEN_DIALOG")
alertFrame:EnableMouse(false)
alertFrame:Hide()

local titleText = alertFrame:CreateFontString(nil, "OVERLAY")
titleText:SetFont("Fonts\\FRIZQT__.TTF", 64, "THICKOUTLINE")
titleText:SetPoint("TOP", alertFrame, "TOP", 0, 0)
titleText:SetJustifyH("CENTER")
titleText:SetShadowOffset(3, -3)
titleText:SetShadowColor(0, 0, 0, 0.95)
titleText:SetTextColor(1, 0.08, 0.08, 1)
titleText:SetText("BREATH LOW!")

local countdownText = alertFrame:CreateFontString(nil, "OVERLAY")
countdownText:SetFont("Fonts\\FRIZQT__.TTF", 52, "THICKOUTLINE")
countdownText:SetPoint("TOP", titleText, "BOTTOM", 0, -6)
countdownText:SetJustifyH("CENTER")
countdownText:SetShadowOffset(3, -3)
countdownText:SetShadowColor(0, 0, 0, 0.95)
countdownText:SetTextColor(1, 0.2, 0.1, 1)
countdownText:SetText("")

local activeMode = nil
local isTestMode = false
local testEndTime = 0
local flashElapsed = 0
local soundElapsed = 0
local activeSoundHandle = nil

local function stopActiveSound()
  if activeSoundHandle and StopSound then
    StopSound(activeSoundHandle)
  end
  activeSoundHandle = nil
end

local function playModeSound(mode)
  local cfg = MODE_CONFIG[mode]
  local db = ns.db
  if not cfg or not db or not db[cfg.soundKey] then
    return
  end
  stopActiveSound()
  local channel = db.soundChannel or "Master"
  local played, handle
  if PlaySoundFile then
    played, handle = PlaySoundFile(cfg.soundFile, channel)
  end
  if played then
    activeSoundHandle = handle
    return
  end
  if PlaySound and SOUNDKIT and SOUNDKIT.RAID_WARNING then
    played, handle = PlaySound(SOUNDKIT.RAID_WARNING, channel)
    if played then
      activeSoundHandle = handle
    end
  end
end

local function applyModeColors(mode, wave)
  local cfg = MODE_CONFIG[mode]
  if not cfg then
    return
  end
  local b = cfg.baseColor
  local p = cfg.pulseColor
  local r = b[1] + (p[1] - b[1]) * wave
  local g = b[2] + (p[2] - b[2]) * wave
  local bl = b[3] + (p[3] - b[3]) * wave
  titleText:SetTextColor(r, g, bl, 1)
  local c = cfg.countdownColor
  countdownText:SetTextColor(c[1], c[2], c[3], 1)
end

local function updateText(mode, remaining)
  local cfg = MODE_CONFIG[mode] or MODE_CONFIG.breath
  if remaining <= 0 then
    titleText:SetText(cfg.zeroTitle)
    countdownText:SetText("0s")
  else
    titleText:SetText(cfg.title)
    countdownText:SetText(string.format("%ds", math.ceil(remaining)))
  end
end

function ns.ApplyAlertSettings()
  local db = ns.db
  if not db then
    return
  end
  alertFrame:SetScale(db.scale or 1.0)
  if activeMode then
    local cfg = MODE_CONFIG[activeMode]
    if cfg and not db[cfg.soundKey] then
      stopActiveSound()
    end
  end
end

function ns.IsAlerting()
  return activeMode ~= nil
end

function ns.GetAlertMode()
  return activeMode
end

function ns.StartAlert(mode, initialRemaining)
  if type(mode) ~= "string" then
    initialRemaining = mode
    mode = "breath"
  end
  if not MODE_CONFIG[mode] then
    return
  end
  isTestMode = false
  if activeMode ~= mode then
    stopActiveSound()
    activeMode = mode
    flashElapsed = 0
    soundElapsed = 0
    ns.ApplyAlertSettings()
    applyModeColors(mode, 1)
    alertFrame:SetAlpha(1)
    alertFrame:Show()
    playModeSound(mode)
  end
  updateText(mode, initialRemaining or 0)
end

function ns.StartTestAlert(mode, durationSeconds)
  if type(mode) == "number" then
    durationSeconds = mode
    mode = "breath"
  end
  mode = MODE_CONFIG[mode] and mode or "breath"
  local dur = durationSeconds or 5
  stopActiveSound()
  isTestMode = true
  testEndTime = GetTime() + dur
  activeMode = mode
  flashElapsed = 0
  soundElapsed = 0
  ns.ApplyAlertSettings()
  applyModeColors(mode, 1)
  alertFrame:SetAlpha(1)
  alertFrame:Show()
  updateText(mode, dur)
  playModeSound(mode)
end

function ns.StopAlert(includeTest)
  if isTestMode and not includeTest then
    return
  end
  activeMode = nil
  isTestMode = false
  testEndTime = 0
  flashElapsed = 0
  soundElapsed = 0
  stopActiveSound()
  alertFrame:Hide()
end

alertFrame:SetScript("OnUpdate", function(_, elapsed)
  if not activeMode then
    alertFrame:Hide()
    return
  end

  local mode = activeMode
  local cfg = MODE_CONFIG[mode]
  local remaining

  if isTestMode then
    remaining = testEndTime - GetTime()
    if remaining <= 0 then
      ns.StopAlert(true)
      return
    end
  elseif mode == "breath" then
    remaining = ns.GetRemainingBreathSeconds()
    local threshold = (ns.db and ns.db.threshold) or ns.DEFAULT_DB.threshold
    if not remaining or remaining > threshold then
      ns.StopAlert(false)
      ns.EvaluateAlerts()
      return
    end
  elseif mode == "buff" then
    remaining = ns.GetRemainingBuffSeconds()
    local threshold = (ns.db and ns.db.buffThreshold) or ns.DEFAULT_DB.buffThreshold
    if not remaining or remaining > threshold then
      ns.StopAlert(false)
      ns.EvaluateAlerts()
      return
    end
  end

  updateText(mode, remaining)

  flashElapsed = flashElapsed + elapsed
  local wave = 0.5 + 0.5 * math.cos(flashElapsed * cfg.flashFrequency * 2 * math.pi)
  alertFrame:SetAlpha(0.25 + 0.75 * wave)
  applyModeColors(mode, wave)

  soundElapsed = soundElapsed + elapsed
  if soundElapsed >= cfg.soundInterval then
    soundElapsed = 0
    playModeSound(mode)
  end
end)
