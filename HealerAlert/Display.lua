local _, ns = ...

local Display = {}

local DEFAULT_FONT = STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF"
local ICON_SIZE = 44
local BADGE_WIDTH = 64
local BADGE_HEIGHT = 64
local BADGE_GAP = 8

local SEVERITY_COLORS = {
  danger = { 1.0, 0.18, 0.14 },
  warning = { 1.0, 0.66, 0.12 },
}

local rootFrame = nil
local badges = {}
local activeAlerts = {}
local pulseElapsed = 0

local function applyPositionAndScale()
  if not rootFrame or not ns.db then
    return
  end
  rootFrame:SetScale(ns.db.scale or 1.0)
  rootFrame:ClearAllPoints()
  local p = ns.db.point
  if type(p) == "table" and p.point and p.relPoint then
    rootFrame:SetPoint(p.point, UIParent, p.relPoint, p.x or 0, p.y or 0)
  else
    rootFrame:SetPoint("CENTER", UIParent, "CENTER", 0, 150)
  end
end

local function onUpdate(_, elapsed)
  if #activeAlerts == 0 then
    rootFrame:SetScript("OnUpdate", nil)
    rootFrame:Hide()
    return
  end
  pulseElapsed = pulseElapsed + elapsed
  local wave = 0.5 + 0.5 * math.cos(pulseElapsed * 4.2)
  local borderAlpha = 0.45 + 0.55 * wave

  for i = 1, #activeAlerts do
    local b = badges[i]
    local a = activeAlerts[i]
    if b and a and b.border then
      local c = SEVERITY_COLORS[a.severity] or SEVERITY_COLORS.warning
      b.border:SetColorTexture(c[1], c[2], c[3], borderAlpha)
    end
  end
end

local function ensureRootFrame()
  if rootFrame then
    return rootFrame
  end

  rootFrame = CreateFrame("Frame", "HealerAlertFrame", UIParent)
  rootFrame:SetSize(BADGE_WIDTH, BADGE_HEIGHT)
  rootFrame:SetFrameStrata("HIGH")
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
  rootFrame:Hide()

  applyPositionAndScale()
  return rootFrame
end

local function getOrCreateBadge(index)
  if badges[index] then
    return badges[index]
  end

  local parent = ensureRootFrame()
  local f = CreateFrame("Frame", nil, parent)
  f:SetSize(BADGE_WIDTH, BADGE_HEIGHT)
  f:EnableMouse(true)
  f:RegisterForDrag("LeftButton")
  f:SetScript("OnDragStart", function()
    if rootFrame and ns.db and not ns.db.locked then
      rootFrame:StartMoving()
    end
  end)
  f:SetScript("OnDragStop", function()
    if rootFrame then
      rootFrame:StopMovingOrSizing()
      if ns.db and rootFrame.GetPoint then
        local point, _, relPoint, x, y = rootFrame:GetPoint()
        ns.db.point = { point = point, relPoint = relPoint, x = x, y = y }
      end
    end
  end)

  local border = f:CreateTexture(nil, "BACKGROUND")
  border:SetSize(ICON_SIZE + 6, ICON_SIZE + 6)
  border:SetPoint("TOP", f, "TOP", 0, 0)
  border:SetColorTexture(1.0, 0.18, 0.14, 0.9)

  local icon = f:CreateTexture(nil, "ARTWORK")
  icon:SetSize(ICON_SIZE, ICON_SIZE)
  icon:SetPoint("CENTER", border, "CENTER", 0, 0)
  if icon.SetTexCoord then
    icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
  end

  local label = f:CreateFontString(nil, "OVERLAY")
  label:SetPoint("CENTER", icon, "CENTER", 0, 0)
  label:SetJustifyH("CENTER")
  label:SetFont(DEFAULT_FONT, 11, "THICKOUTLINE")
  label:SetShadowOffset(1, -1)
  label:SetShadowColor(0, 0, 0, 0.95)
  label:SetTextColor(1.0, 0.95, 0.85, 1.0)

  local sublabel = f:CreateFontString(nil, "OVERLAY")
  sublabel:SetPoint("TOP", border, "BOTTOM", 0, -2)
  sublabel:SetJustifyH("CENTER")
  sublabel:SetFont(DEFAULT_FONT, 10, "OUTLINE")
  sublabel:SetShadowOffset(1, -1)
  sublabel:SetShadowColor(0, 0, 0, 0.95)
  sublabel:SetTextColor(1.0, 1.0, 1.0, 1.0)

  f:SetScript("OnEnter", function(self)
    local a = self.alertData
    if not (a and GameTooltip and GameTooltip.SetOwner) then
      return
    end
    GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
    GameTooltip:SetText(a.tooltipTitle or a.label or "HealerAlert", 1, 0.82, 0)
    if a.tooltipBody then
      GameTooltip:AddLine(a.tooltipBody, 1, 1, 1, true)
    end
    if ns.db and not ns.db.locked then
      GameTooltip:AddLine("Drag to move. /ha lock to lock.", 0.65, 0.65, 0.65)
    end
    GameTooltip:Show()
  end)
  f:SetScript("OnLeave", function()
    if GameTooltip and GameTooltip.Hide then
      GameTooltip:Hide()
    end
  end)

  local entry = {
    frame = f,
    border = border,
    icon = icon,
    label = label,
    sublabel = sublabel,
  }
  badges[index] = entry
  return entry
end

function Display.ApplySettings()
  applyPositionAndScale()
end

function Display.UpdateAlerts(alerts)
  activeAlerts = alerts or {}
  local f = ensureRootFrame()

  if #activeAlerts == 0 then
    for i = 1, #badges do
      badges[i].frame:Hide()
    end
    f:SetScript("OnUpdate", nil)
    f:Hide()
    return
  end

  applyPositionAndScale()

  local count = #activeAlerts
  local totalW = count * BADGE_WIDTH + math.max(0, count - 1) * BADGE_GAP
  f:SetSize(totalW, BADGE_HEIGHT)

  for i = 1, count do
    local a = activeAlerts[i]
    local b = getOrCreateBadge(i)
    b.frame.alertData = a
    b.frame:ClearAllPoints()
    b.frame:SetPoint("LEFT", f, "LEFT", (i - 1) * (BADGE_WIDTH + BADGE_GAP), 0)
    b.icon:SetTexture(a.icon)
    b.label:SetText(a.label or "")
    b.sublabel:SetText(a.sublabel or "")
    local c = SEVERITY_COLORS[a.severity] or SEVERITY_COLORS.warning
    b.border:SetColorTexture(c[1], c[2], c[3], 0.9)
    b.frame:Show()
  end

  for i = count + 1, #badges do
    badges[i].frame.alertData = nil
    badges[i].frame:Hide()
  end

  pulseElapsed = 0
  f:SetScript("OnUpdate", onUpdate)
  f:Show()
end

function Display.GetFrame()
  return rootFrame
end

function Display.GetActiveAlerts()
  return activeAlerts
end

ns.Display = Display
