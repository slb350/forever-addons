local _, ns = ...

local Display = {}

local DEFAULT_FONT = STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF"

local MODE_CONFIG = {
  dead = {
    title = "PET DEAD!",
    subtitle = "RESUMMON YOUR DEMON",
    baseColor = { 1.0, 0.10, 0.10 },
    pulseColor = { 1.0, 0.32, 0.12 },
    freq = 2.4,
    soundKey = "RAID_WARNING",
  },
  missing = {
    title = "NO PET!",
    subtitle = "SUMMON YOUR PET",
    baseColor = { 1.0, 0.36, 0.08 },
    pulseColor = { 1.0, 0.62, 0.14 },
    freq = 2.0,
    soundKey = "RAID_WARNING",
  },
  passive = {
    title = "PET PASSIVE!",
    subtitle = "SEND PET TO ATTACK",
    baseColor = { 1.0, 0.72, 0.12 },
    pulseColor = { 1.0, 0.90, 0.35 },
    freq = 1.6,
    soundKey = "ALARM_CLOCK_WARNING_3",
  },
}

local frame = nil
local titleFS = nil
local subFS = nil
local currentState = nil
local flashElapsed = 0
local soundElapsed = 0
local lastMode = nil

local function playSoundForMode(mode)
  local db = ns.db
  if not (db and db.soundEnabled and PlaySound and SOUNDKIT) then
    return
  end
  local cfg = MODE_CONFIG[mode]
  local kit = (cfg and SOUNDKIT[cfg.soundKey]) or SOUNDKIT.RAID_WARNING
  if kit then
    PlaySound(kit, db.soundChannel or "Master")
  end
end

local function applyColors(mode, wave)
  local cfg = MODE_CONFIG[mode] or MODE_CONFIG.dead
  local b, p = cfg.baseColor, cfg.pulseColor
  local r = b[1] + (p[1] - b[1]) * wave
  local g = b[2] + (p[2] - b[2]) * wave
  local bl = b[3] + (p[3] - b[3]) * wave
  titleFS:SetTextColor(r, g, bl, 1.0)
  subFS:SetTextColor(p[1], p[2], p[3], 0.95)
end

local function onUpdate(_, elapsed)
  if not currentState or not currentState.active then
    frame:SetScript("OnUpdate", nil)
    frame:Hide()
    return
  end
  if currentState.hideAt and GetTime() >= currentState.hideAt then
    frame:SetScript("OnUpdate", nil)
    ns.Evaluate()
    return
  end

  local cfg = MODE_CONFIG[currentState.mode] or MODE_CONFIG.dead
  flashElapsed = flashElapsed + elapsed
  local wave = 0.5 + 0.5 * math.cos(flashElapsed * cfg.freq * 2 * math.pi)
  local maxAlpha = (ns.db and ns.db.opacity) or 0.90
  frame:SetAlpha(maxAlpha * (0.35 + 0.65 * wave))
  applyColors(currentState.mode, wave)

  local interval = (ns.db and ns.db.soundInterval) or 3.0
  soundElapsed = soundElapsed + elapsed
  if soundElapsed >= interval then
    soundElapsed = 0
    playSoundForMode(currentState.mode)
  end
end

local function ensureFrame()
  if frame then
    return frame
  end

  frame = CreateFrame("Frame", "PetAlertFrame", UIParent)
  frame:SetSize(720, 130)
  frame:SetPoint("CENTER", UIParent, "CENTER", 0, 175)
  frame:SetFrameStrata("FULLSCREEN_DIALOG")
  frame:EnableMouse(false)
  frame:Hide()

  titleFS = frame:CreateFontString(nil, "OVERLAY")
  titleFS:SetPoint("TOP", frame, "TOP", 0, 0)
  titleFS:SetJustifyH("CENTER")
  titleFS:SetFont(DEFAULT_FONT, 58, "THICKOUTLINE")
  titleFS:SetShadowOffset(3, -3)
  titleFS:SetShadowColor(0, 0, 0, 0.95)

  subFS = frame:CreateFontString(nil, "OVERLAY")
  subFS:SetPoint("TOP", titleFS, "BOTTOM", 0, -4)
  subFS:SetJustifyH("CENTER")
  subFS:SetFont(DEFAULT_FONT, 24, "THICKOUTLINE")
  subFS:SetShadowOffset(2, -2)
  subFS:SetShadowColor(0, 0, 0, 0.95)

  Display.ApplySettings()
  return frame
end

function Display.ApplySettings()
  if not frame or not ns.db then
    return
  end
  frame:SetScale(ns.db.scale or 1.0)
  frame:SetAlpha(ns.db.opacity or 0.90)
end

function Display.UpdateState(state)
  local f = ensureFrame()
  currentState = state

  if not state or not state.active then
    lastMode = nil
    flashElapsed = 0
    soundElapsed = 0
    f:SetScript("OnUpdate", nil)
    f:Hide()
    return
  end

  Display.ApplySettings()

  local cfg = MODE_CONFIG[state.mode] or MODE_CONFIG.dead
  local suffix = state.isTest and " (TEST)" or ""
  titleFS:SetText(cfg.title .. suffix)
  subFS:SetText(cfg.subtitle)

  if lastMode ~= state.mode then
    lastMode = state.mode
    flashElapsed = 0
    soundElapsed = 0
    applyColors(state.mode, 1.0)
    playSoundForMode(state.mode)
  end

  f:SetScript("OnUpdate", onUpdate)
  f:Show()
end

function Display.GetFrame()
  return frame
end

function Display.GetText()
  return titleFS and titleFS:GetText() or ""
end

ns.Display = Display
