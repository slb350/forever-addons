local _, ns = ...

local Display = {}

local CREST_TEXTURE = "Interface\\AddOns\\EliteAlert\\Media\\EliteCrest.tga"
local DEFAULT_FONT = STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF"
local BASE_SIZE = 320

local frame = nil
local crestTex = nil
local labelFS = nil
local currentState = nil

local function onTestUpdate()
  if not currentState or not currentState.active then
    frame:SetScript("OnUpdate", nil)
    frame:Hide()
    return
  end
  if currentState.hideAt and GetTime() >= currentState.hideAt then
    frame:SetScript("OnUpdate", nil)
    ns.EvaluateTarget()
  end
end

local function ensureFrame()
  if frame then
    return frame
  end

  frame = CreateFrame("Frame", "EliteAlertFrame", UIParent)
  frame:SetFrameStrata("HIGH")
  frame:SetSize(BASE_SIZE, BASE_SIZE + 44)
  frame:SetPoint("CENTER", UIParent, "CENTER", 0, 40)
  frame:EnableMouse(false)
  frame:Hide()

  crestTex = frame:CreateTexture(nil, "ARTWORK")
  crestTex:SetSize(BASE_SIZE, BASE_SIZE)
  crestTex:SetPoint("TOP", frame, "TOP", 0, 0)
  crestTex:SetTexture(CREST_TEXTURE)

  labelFS = frame:CreateFontString(nil, "OVERLAY")
  labelFS:SetPoint("TOP", crestTex, "BOTTOM", 0, 14)
  labelFS:SetJustifyH("CENTER")
  labelFS:SetFont(DEFAULT_FONT, 38, "THICKOUTLINE")
  labelFS:SetShadowOffset(2, -2)
  labelFS:SetShadowColor(0, 0, 0, 1)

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

  if not state or not state.active then
    f:SetScript("OnUpdate", nil)
    f:Hide()
    return
  end

  Display.ApplySettings()

  local text
  if state.kind == "worldboss" then
    text = state.isTest and "BOSS (TEST)" or "BOSS"
    labelFS:SetTextColor(1.0, 0.22, 0.22, 1.0)
  elseif state.kind == "rareelite" then
    text = state.isTest and "RARE ELITE (TEST)" or "RARE ELITE"
    labelFS:SetTextColor(1.0, 0.82, 0.30, 1.0)
  else
    text = state.isTest and "ELITE (TEST)" or "ELITE"
    labelFS:SetTextColor(1.0, 0.82, 0.30, 1.0)
  end
  labelFS:SetText(text)

  if state.hideAt then
    f:SetScript("OnUpdate", onTestUpdate)
  else
    f:SetScript("OnUpdate", nil)
  end

  f:Show()
end

function Display.GetFrame()
  return frame
end

function Display.GetText()
  return labelFS and labelFS:GetText() or ""
end

ns.Display = Display
