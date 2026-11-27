local _, ns = ...

local Display = {}

local SWORDS_TEXTURE = "Interface\\AddOns\\PvPFlagAlert\\Media\\CrossedSwords.tga"
local DEFAULT_FONT = STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF"
local BASE_SIZE = 320
local RESYNC_INTERVAL = 1.0

local frame = nil
local swordsTex = nil
local labelFS = nil
local timerFS = nil

local currentState = nil
local resyncElapsed = 0

local function ensureFrame()
  if frame then
    return frame
  end

  frame = CreateFrame("Frame", "PvPFlagAlertFrame", UIParent)
  frame:SetFrameStrata("HIGH")
  frame:SetSize(BASE_SIZE, BASE_SIZE + 54)
  frame:SetPoint("CENTER", UIParent, "CENTER", 0, 40)
  frame:EnableMouse(false)
  frame:Hide()

  swordsTex = frame:CreateTexture(nil, "ARTWORK")
  swordsTex:SetSize(BASE_SIZE, BASE_SIZE)
  swordsTex:SetPoint("TOP", frame, "TOP", 0, 0)
  swordsTex:SetTexture(SWORDS_TEXTURE)

  timerFS = frame:CreateFontString(nil, "OVERLAY")
  timerFS:SetPoint("CENTER", swordsTex, "CENTER", 0, -6)
  timerFS:SetJustifyH("CENTER")
  timerFS:SetFont(DEFAULT_FONT, 64, "THICKOUTLINE")
  timerFS:SetShadowOffset(2, -2)
  timerFS:SetShadowColor(0, 0, 0, 1)
  timerFS:SetTextColor(1.0, 0.22, 0.22, 1.0)

  labelFS = frame:CreateFontString(nil, "OVERLAY")
  labelFS:SetPoint("BOTTOM", timerFS, "TOP", 0, 6)
  labelFS:SetJustifyH("CENTER")
  labelFS:SetFont(DEFAULT_FONT, 24, "THICKOUTLINE")
  labelFS:SetShadowOffset(2, -2)
  labelFS:SetShadowColor(0, 0, 0, 1)
  labelFS:SetTextColor(1.0, 0.85, 0.30, 1.0)

  frame:SetScript("OnUpdate", function(_, elapsed)
    if not currentState or not currentState.active then
      frame:Hide()
      return
    end

    if currentState.remainingMs ~= nil then
      currentState.remainingMs = currentState.remainingMs - (elapsed * 1000)
      if currentState.remainingMs <= 0 or (currentState.hideBelowMs and currentState.remainingMs <= currentState.hideBelowMs) then
        ns.EvaluatePvP()
        return
      end
      timerFS:SetText(ns.FormatCountdown(currentState.remainingMs))
    elseif currentState.hideAt and GetTime() >= currentState.hideAt then
      ns.EvaluatePvP()
      return
    end

    -- Periodically re-sync live state in case server refreshes the 5:00 timer.
    resyncElapsed = resyncElapsed + elapsed
    if resyncElapsed >= RESYNC_INTERVAL then
      resyncElapsed = 0
      ns.EvaluatePvP()
    end
  end)

  Display.ApplySettings()
  return frame
end

function Display.ApplySettings()
  if not frame or not ns.db then
    return
  end
  frame:SetAlpha(ns.db.opacity or 0.80)
  frame:SetScale(ns.db.scale or 1.0)
end

function Display.UpdateState(state)
  local f = ensureFrame()
  currentState = state
  resyncElapsed = 0

  if not state or not state.active then
    f:Hide()
    return
  end

  Display.ApplySettings()

  if state.isTest then
    labelFS:ClearAllPoints()
    labelFS:SetPoint("BOTTOM", timerFS, "TOP", 0, 6)
    labelFS:SetText("PVP FLAGGED (TEST)")
  elseif state.isTarget then
    labelFS:ClearAllPoints()
    labelFS:SetPoint("CENTER", swordsTex, "CENTER", 0, 0)
    labelFS:SetText(state.ffa and "TARGET FFA PVP" or "TARGET PVP FLAGGED")
  elseif state.ffa then
    labelFS:ClearAllPoints()
    labelFS:SetPoint("BOTTOM", timerFS, "TOP", 0, 6)
    labelFS:SetText("FFA PVP FLAGGED")
  else
    labelFS:ClearAllPoints()
    labelFS:SetPoint("BOTTOM", timerFS, "TOP", 0, 6)
    labelFS:SetText("PVP FLAGGED")
  end

  if state.isTarget then
    timerFS:SetText("")
  elseif state.remainingMs ~= nil then
    timerFS:SetFont(DEFAULT_FONT, 64, "THICKOUTLINE")
    timerFS:SetText(ns.FormatCountdown(state.remainingMs))
    timerFS:SetTextColor(1.0, 0.22, 0.22, 1.0)
  else
    timerFS:SetFont(DEFAULT_FONT, 40, "THICKOUTLINE")
    timerFS:SetText("ACTIVE")
    timerFS:SetTextColor(1.0, 0.28, 0.22, 1.0)
  end

  f:Show()
end

function Display.GetFrame()
  return frame
end

function Display.GetTexts()
  return labelFS and labelFS:GetText() or "", timerFS and timerFS:GetText() or ""
end

ns.Display = Display
