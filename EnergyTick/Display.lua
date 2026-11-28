local _, ns = ...

local Display = {}

local DEFAULT_FONT = STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF"
local SPARK_TEXTURE = "Interface\\CastingBar\\UI-CastingBar-Spark"

local rootFrame = nil
local fillTex = nil
local shiftZoneTex = nil
local sparkTex = nil
local flashTex = nil
local timerFS = nil
local isTestMode = false
local pulseAlpha = 0

local function applyLayout()
  if not rootFrame or not ns.db then
    return
  end
  local w = ns.db.width or 220
  local h = ns.db.height or 14
  rootFrame:SetSize(w, h)
  rootFrame:SetAlpha(ns.db.opacity or 0.92)
  rootFrame:SetScale(ns.db.scale or 1.0)
  rootFrame:ClearAllPoints()
  local p = ns.db.point
  if type(p) == "table" and p.point and p.relPoint then
    rootFrame:SetPoint(p.point, UIParent, p.relPoint, p.x or 0, p.y or 0)
  else
    rootFrame:SetPoint("CENTER", UIParent, "CENTER", 0, -140)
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
end

local function onUpdate(_, elapsed)
  local show, testNow = ns.ShouldShow()
  isTestMode = testNow
  if not show then
    rootFrame:SetScript("OnUpdate", nil)
    rootFrame:Hide()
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
  sparkTex:SetPoint("CENTER", rootFrame, "LEFT", w * progress, 0)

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

  local bg = rootFrame:CreateTexture(nil, "BACKGROUND")
  bg:SetAllPoints()
  bg:SetColorTexture(0.05, 0.05, 0.07, 0.85)

  -- Highlighted end slice ("wait for tick before powershifting")
  shiftZoneTex = rootFrame:CreateTexture(nil, "BORDER")
  shiftZoneTex:SetPoint("TOPRIGHT", rootFrame, "TOPRIGHT", 0, 0)
  shiftZoneTex:SetPoint("BOTTOMRIGHT", rootFrame, "BOTTOMRIGHT", 0, 0)
  shiftZoneTex:SetColorTexture(0.85, 0.22, 0.12, 0.32)

  fillTex = rootFrame:CreateTexture(nil, "ARTWORK")
  fillTex:SetPoint("TOPLEFT", rootFrame, "TOPLEFT", 0, 0)
  fillTex:SetPoint("BOTTOMLEFT", rootFrame, "BOTTOMLEFT", 0, 0)
  fillTex:SetWidth(1)
  fillTex:SetColorTexture(1.0, 0.84, 0.18, 0.90)

  flashTex = rootFrame:CreateTexture(nil, "OVERLAY")
  flashTex:SetAllPoints()
  flashTex:SetColorTexture(1.0, 0.96, 0.65, 0.55)
  flashTex:Hide()

  sparkTex = rootFrame:CreateTexture(nil, "OVERLAY")
  sparkTex:SetTexture(SPARK_TEXTURE)
  if sparkTex.SetBlendMode then
    sparkTex:SetBlendMode("ADD")
  end
  sparkTex:SetPoint("CENTER", rootFrame, "LEFT", 0, 0)

  timerFS = rootFrame:CreateFontString(nil, "OVERLAY")
  timerFS:SetPoint("CENTER", rootFrame, "CENTER", 0, 0)
  timerFS:SetJustifyH("CENTER")
  timerFS:SetFont(DEFAULT_FONT, 11, "OUTLINE")
  timerFS:SetShadowOffset(1, -1)
  timerFS:SetShadowColor(0, 0, 0, 0.95)
  timerFS:SetTextColor(1.0, 1.0, 1.0, 1.0)

  applyLayout()
  rootFrame:Hide()
  return rootFrame
end

function Display.ApplySettings()
  applyLayout()
end

function Display.PulseTick()
  if not flashTex then
    return
  end
  pulseAlpha = 0.55
  flashTex:SetAlpha(pulseAlpha)
  flashTex:Show()
end

function Display.SetVisible(show, testMode)
  local f = ensureFrame()
  isTestMode = testMode == true
  applyLayout()
  if show then
    f:SetScript("OnUpdate", onUpdate)
    f:Show()
    onUpdate(f, 0)
  else
    f:SetScript("OnUpdate", nil)
    f:Hide()
  end
end

function Display.GetFrame()
  return rootFrame
end

function Display.GetText()
  return timerFS and timerFS:GetText() or ""
end

ns.Display = Display
