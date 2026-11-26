local _, ns = ...

local KLAXON_FILE = "Interface\\AddOns\\BreathAlert\\Media\\klaxon.mp3"
local KLAXON_INTERVAL = 2.0
local FLASH_FREQUENCY = 2.4

local alertFrame = CreateFrame("Frame", "BreathAlertFrame", UIParent)
alertFrame:SetSize(760, 180)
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

local isAlerting = false
local isTestMode = false
local testEndTime = 0
local flashElapsed = 0
local klaxonElapsed = 0
local activeSoundHandle = nil

local function stopKlaxon()
  if activeSoundHandle and StopSound then
    StopSound(activeSoundHandle)
  end
  activeSoundHandle = nil
end

local function playKlaxon()
  local db = ns.db
  if not db or not db.soundEnabled then
    return
  end
  local channel = db.soundChannel or "Master"
  local played, handle
  if PlaySoundFile then
    played, handle = PlaySoundFile(KLAXON_FILE, channel)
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

local function updateText(remaining)
  if remaining <= 0 then
    titleText:SetText("DROWNING!")
    countdownText:SetText("0s")
  else
    titleText:SetText("BREATH LOW!")
    countdownText:SetText(string.format("%ds", math.ceil(remaining)))
  end
end

function ns.ApplyAlertSettings()
  local db = ns.db
  if not db then
    return
  end
  alertFrame:SetScale(db.scale or 1.0)
  if not db.soundEnabled then
    stopKlaxon()
  end
end

function ns.IsAlerting()
  return isAlerting
end

function ns.StartAlert(initialRemaining)
  isTestMode = false
  if not isAlerting then
    isAlerting = true
    flashElapsed = 0
    klaxonElapsed = 0
    ns.ApplyAlertSettings()
    alertFrame:SetAlpha(1)
    alertFrame:Show()
    playKlaxon()
  end
  updateText(initialRemaining or 0)
end

function ns.StartTestAlert(durationSeconds)
  local dur = durationSeconds or 5
  isTestMode = true
  testEndTime = GetTime() + dur
  isAlerting = true
  flashElapsed = 0
  klaxonElapsed = 0
  ns.ApplyAlertSettings()
  alertFrame:SetAlpha(1)
  alertFrame:Show()
  updateText(dur)
  playKlaxon()
end

function ns.StopAlert(includeTest)
  if isTestMode and not includeTest then
    return
  end
  isAlerting = false
  isTestMode = false
  testEndTime = 0
  flashElapsed = 0
  klaxonElapsed = 0
  stopKlaxon()
  alertFrame:Hide()
end

alertFrame:SetScript("OnUpdate", function(_, elapsed)
  if not isAlerting then
    alertFrame:Hide()
    return
  end

  local remaining
  if isTestMode then
    remaining = testEndTime - GetTime()
    if remaining <= 0 then
      ns.StopAlert(true)
      return
    end
  else
    remaining = ns.GetRemainingBreathSeconds()
    local threshold = (ns.db and ns.db.threshold) or ns.DEFAULT_DB.threshold
    if not remaining or remaining > threshold then
      ns.StopAlert(false)
      if remaining then
        ns.EvaluateBreathState()
      end
      return
    end
  end

  updateText(remaining)

  flashElapsed = flashElapsed + elapsed
  local wave = 0.5 + 0.5 * math.cos(flashElapsed * FLASH_FREQUENCY * 2 * math.pi)
  alertFrame:SetAlpha(0.25 + 0.75 * wave)
  titleText:SetTextColor(1, 0.05 + 0.15 * wave, 0.05, 1)

  klaxonElapsed = klaxonElapsed + elapsed
  if klaxonElapsed >= KLAXON_INTERVAL then
    klaxonElapsed = klaxonElapsed - KLAXON_INTERVAL
    playKlaxon()
  end
end)
