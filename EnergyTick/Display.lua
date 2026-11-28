local _, ns = ...

local Display = {}

local DEFAULT_FONT = STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF"
local SPARK_TEXTURE = "Interface\\CastingBar\\UI-CastingBar-Spark"
local STATUSBAR_TEXTURE = "Interface\\TargetingFrame\\UI-StatusBar"
local MANA_GAP = 2

local rootFrame = nil
local energyFrame = nil
local fillTex = nil
local shiftZoneTex = nil
local sparkTex = nil
local flashTex = nil
local timerFS = nil
local manaBar = nil
local manaFS = nil
local energyShown = false
local manaShown = false
local isTestMode = false
local pulseAlpha = 0

local function updateMana()
  if not manaBar or not manaShown then
    return
  end
  local usePreview = isTestMode and (not ns.IsDruid or not ns.IsDruid())
  if usePreview or not (UnitPower and UnitPowerMax) then
    manaBar:SetMinMaxValues(0, 1000)
    manaBar:SetValue(680)
    if manaFS and ns.db and ns.db.showManaText then
      manaFS:SetFormattedText("%d / %d", 680, 1000)
    end
    return
  end

  local powerType = ns.POWER_TYPE_MANA or 0
  local curMana = UnitPower("player", powerType)
  local maxMana = UnitPowerMax("player", powerType)
  local secret = ns.isSecret
  if (not secret or not secret(curMana)) and curMana == nil then
    return
  end
  if (not secret or not secret(maxMana)) and maxMana == nil then
    return
  end
  if isTestMode and (not secret or not secret(maxMana)) and maxMana == 0 then
    manaBar:SetMinMaxValues(0, 1000)
    manaBar:SetValue(680)
    if manaFS and ns.db and ns.db.showManaText then
      manaFS:SetFormattedText("%d / %d", 680, 1000)
    end
    return
  end

  manaBar:SetMinMaxValues(0, maxMana)
  manaBar:SetValue(curMana)
  if manaFS and ns.db and ns.db.showManaText then
    manaFS:SetFormattedText("%d / %d", curMana, maxMana)
  end
end

local function applyLayout()
  if not rootFrame or not ns.db then
    return
  end
  local w = ns.db.width or 220
  local h = ns.db.height or 14
  local manaH = ns.db.manaHeight or 12

  local totalH = h
  if energyShown and manaShown then
    totalH = h + MANA_GAP + manaH
  elseif manaShown then
    totalH = manaH
  end

  rootFrame:SetSize(w, totalH)
  rootFrame:SetAlpha(ns.db.opacity or 0.92)
  rootFrame:SetScale(ns.db.scale or 1.0)
  rootFrame:ClearAllPoints()
  local p = ns.db.point
  if type(p) == "table" and p.point and p.relPoint then
    rootFrame:SetPoint(p.point, UIParent, p.relPoint, p.x or 0, p.y or 0)
  else
    rootFrame:SetPoint("CENTER", UIParent, "CENTER", 0, -140)
  end

  if energyFrame then
    energyFrame:ClearAllPoints()
    energyFrame:SetPoint("TOPLEFT", rootFrame, "TOPLEFT", 0, 0)
    energyFrame:SetPoint("TOPRIGHT", rootFrame, "TOPRIGHT", 0, 0)
    energyFrame:SetSize(w, h)
    if energyShown then
      energyFrame:Show()
    else
      energyFrame:Hide()
    end
  end

  if shiftZoneTex then
    if ns.db.showShiftZone then
      local frac = (ns.db.shiftWaitSeconds or 0.40) / ns.TICK_DURATION
      shiftZoneTex:SetWidth(math.max(4, w * frac))
      shiftZoneTex:Show()
    else
      shiftZoneTex:Hide()
    end
  end

  if sparkTex then
    sparkTex:SetSize(14, h * 2.1)
  end

  if timerFS then
    timerFS:SetShown(ns.db.showCountdown == true)
  end

  if manaBar then
    manaBar:ClearAllPoints()
    if energyShown then
      manaBar:SetPoint("TOPLEFT", energyFrame, "BOTTOMLEFT", 0, -MANA_GAP)
      manaBar:SetPoint("TOPRIGHT", energyFrame, "BOTTOMRIGHT", 0, -MANA_GAP)
    else
      manaBar:SetPoint("TOPLEFT", rootFrame, "TOPLEFT", 0, 0)
      manaBar:SetPoint("TOPRIGHT", rootFrame, "TOPRIGHT", 0, 0)
    end
    manaBar:SetSize(w, manaH)
    if manaShown then
      manaBar:Show()
    else
      manaBar:Hide()
    end
  end

  if manaFS then
    local fontSize = math.max(9, math.min(12, manaH - 2))
    manaFS:SetFont(DEFAULT_FONT, fontSize, "OUTLINE")
    manaFS:SetShown(ns.db.showManaText == true)
  end
end

local function onUpdate(_, elapsed)
  local showEnergy, testEnergy = ns.ShouldShowEnergy()
  local showMana, testMana = ns.ShouldShowMana()
  isTestMode = testEnergy or testMana
  if not showEnergy and not showMana then
    energyShown = false
    manaShown = false
    rootFrame:SetScript("OnUpdate", nil)
    rootFrame:Hide()
    return
  end

  if showEnergy ~= energyShown or showMana ~= manaShown then
    energyShown = showEnergy
    manaShown = showMana
    applyLayout()
    updateMana()
  end

  if not showEnergy then
    rootFrame:SetScript("OnUpdate", nil)
    return
  end

  local _, remaining, progress = ns.GetTickProgress()
  local w = (ns.db and ns.db.width) or 220
  local waitWin = (ns.db and ns.db.shiftWaitSeconds) or 0.40
  local inWaitZone = ns.db and ns.db.showShiftZone and (remaining <= waitWin)

  local fillW = math.max(1, w * progress)
  fillTex:SetWidth(fillW)
  if inWaitZone then
    fillTex:SetColorTexture(1.0, 0.42, 0.16, 0.92)
  else
    fillTex:SetColorTexture(1.0, 0.84, 0.18, 0.90)
  end

  sparkTex:ClearAllPoints()
  sparkTex:SetPoint("CENTER", energyFrame, "LEFT", w * progress, 0)

  if pulseAlpha > 0 then
    pulseAlpha = math.max(0, pulseAlpha - elapsed * 3.5)
    flashTex:SetAlpha(pulseAlpha)
    if pulseAlpha <= 0 then
      flashTex:Hide()
    end
  end

  if timerFS and ns.db and ns.db.showCountdown then
    local suffix = isTestMode and " (TEST)" or ""
    timerFS:SetText(string.format("%.1fs%s", remaining, suffix))
  end
end

local function ensureFrame()
  if rootFrame then
    return rootFrame
  end

  rootFrame = CreateFrame("Frame", "EnergyTickFrame", UIParent)
  rootFrame:SetFrameStrata("MEDIUM")
  rootFrame:SetClampedToScreen(true)
  rootFrame:SetMovable(true)
  rootFrame:EnableMouse(true)
  rootFrame:RegisterForDrag("LeftButton")
  rootFrame:SetScript("OnDragStart", function(self)
    if ns.db and not ns.db.locked then
      self:StartMoving()
    end
  end)
  rootFrame:SetScript("OnDragStop", function(self)
    self:StopMovingOrSizing()
    if ns.db and self.GetPoint then
      local point, _, relPoint, x, y = self:GetPoint()
      ns.db.point = { point = point, relPoint = relPoint, x = x, y = y }
    end
  end)

  energyFrame = CreateFrame("Frame", nil, rootFrame)
  if energyFrame.EnableMouse then
    energyFrame:EnableMouse(false)
  end

  local bg = energyFrame:CreateTexture(nil, "BACKGROUND")
  bg:SetAllPoints()
  bg:SetColorTexture(0.05, 0.05, 0.07, 0.85)

  -- Highlighted end slice ("wait for tick before powershifting")
  shiftZoneTex = energyFrame:CreateTexture(nil, "BORDER")
  shiftZoneTex:SetPoint("TOPRIGHT", energyFrame, "TOPRIGHT", 0, 0)
  shiftZoneTex:SetPoint("BOTTOMRIGHT", energyFrame, "BOTTOMRIGHT", 0, 0)
  shiftZoneTex:SetColorTexture(0.85, 0.22, 0.12, 0.32)

  fillTex = energyFrame:CreateTexture(nil, "ARTWORK")
  fillTex:SetPoint("TOPLEFT", energyFrame, "TOPLEFT", 0, 0)
  fillTex:SetPoint("BOTTOMLEFT", energyFrame, "BOTTOMLEFT", 0, 0)
  fillTex:SetWidth(1)
  fillTex:SetColorTexture(1.0, 0.84, 0.18, 0.90)

  flashTex = energyFrame:CreateTexture(nil, "OVERLAY")
  flashTex:SetAllPoints()
  flashTex:SetColorTexture(1.0, 0.96, 0.65, 0.55)
  flashTex:Hide()

  sparkTex = energyFrame:CreateTexture(nil, "OVERLAY")
  sparkTex:SetTexture(SPARK_TEXTURE)
  if sparkTex.SetBlendMode then
    sparkTex:SetBlendMode("ADD")
  end
  sparkTex:SetPoint("CENTER", energyFrame, "LEFT", 0, 0)

  timerFS = energyFrame:CreateFontString(nil, "OVERLAY")
  timerFS:SetPoint("CENTER", energyFrame, "CENTER", 0, 0)
  timerFS:SetJustifyH("CENTER")
  timerFS:SetFont(DEFAULT_FONT, 11, "OUTLINE")
  timerFS:SetShadowOffset(1, -1)
  timerFS:SetShadowColor(0, 0, 0, 0.95)
  timerFS:SetTextColor(1.0, 1.0, 1.0, 1.0)

  manaBar = CreateFrame("StatusBar", nil, rootFrame)
  if manaBar.EnableMouse then
    manaBar:EnableMouse(false)
  end
  manaBar:SetStatusBarTexture(STATUSBAR_TEXTURE)
  manaBar:SetStatusBarColor(0.10, 0.45, 1.0, 0.92)
  manaBar:SetMinMaxValues(0, 1)
  manaBar:SetValue(0)

  local manaBg = manaBar:CreateTexture(nil, "BACKGROUND")
  manaBg:SetAllPoints()
  manaBg:SetColorTexture(0.05, 0.05, 0.07, 0.85)

  manaFS = manaBar:CreateFontString(nil, "OVERLAY")
  manaFS:SetPoint("CENTER", manaBar, "CENTER", 0, 0)
  manaFS:SetJustifyH("CENTER")
  manaFS:SetFont(DEFAULT_FONT, 10, "OUTLINE")
  manaFS:SetShadowOffset(1, -1)
  manaFS:SetShadowColor(0, 0, 0, 0.95)
  manaFS:SetTextColor(1.0, 1.0, 1.0, 1.0)

  applyLayout()
  rootFrame:Hide()
  return rootFrame
end

function Display.ApplySettings()
  applyLayout()
  updateMana()
end

function Display.PulseTick()
  if not flashTex then
    return
  end
  pulseAlpha = 0.55
  flashTex:SetAlpha(pulseAlpha)
  flashTex:Show()
end

function Display.UpdateMana()
  updateMana()
end

function Display.SetVisible(showEnergy, showMana, testMode)
  local f = ensureFrame()
  energyShown = showEnergy == true
  manaShown = showMana == true
  isTestMode = testMode == true
  applyLayout()
  if energyShown or manaShown then
    updateMana()
    if energyShown then
      f:SetScript("OnUpdate", onUpdate)
      f:Show()
      onUpdate(f, 0)
    else
      f:SetScript("OnUpdate", nil)
      f:Show()
    end
  else
    f:SetScript("OnUpdate", nil)
    f:Hide()
  end
end

function Display.GetFrame()
  return rootFrame
end

function Display.GetEnergyFrame()
  return energyFrame
end

function Display.GetManaBar()
  return manaBar
end

function Display.GetText()
  return timerFS and timerFS:GetText() or ""
end

function Display.GetManaText()
  return manaFS and manaFS:GetText() or ""
end

ns.Display = Display
