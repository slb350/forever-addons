local _, ns = ...

local Display = {}

local DEFAULT_FONT = STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF"
local PANEL_WIDTH = 290
local MAX_BUFF_ROWS = 8
local MAX_LOCKOUT_ROWS = 5

local panelFrame = nil
local lockoutHeaderFS = nil
local durHeaderFS = nil
local buffRows = {}
local buffEmptyFS = nil
local lockoutSectionFS = nil
local lockoutRows = {}
local lastState = nil
local panelTickElapsed = 0

local bannerFrame = nil
local bannerTitleFS = nil
local bannerSubFS = nil
local bannerFlashElapsed = 0

local function setFont(fs, size, flags)
  fs:SetFont(DEFAULT_FONT, size, flags or "")
  fs:SetShadowOffset(1, -1)
  fs:SetShadowColor(0, 0, 0, 0.95)
end

local function applyPanelLayout()
  if not panelFrame or not ns.db then
    return
  end
  panelFrame:ClearAllPoints()
  local p = ns.db.point
  if type(p) == "table" and p.point and p.relPoint then
    panelFrame:SetPoint(p.point, UIParent, p.relPoint, p.x or 0, p.y or 0)
  else
    panelFrame:SetPoint("CENTER", UIParent, "CENTER", 0, 60)
  end
  panelFrame:SetScale(ns.db.scale or 1.0)
end

local function ensurePanel()
  if panelFrame then
    return panelFrame
  end

  panelFrame = CreateFrame("Frame", "DungeonReadyFrame", UIParent)
  panelFrame:SetSize(PANEL_WIDTH, 200)
  panelFrame:SetFrameStrata("MEDIUM")
  panelFrame:SetClampedToScreen(true)
  panelFrame:SetMovable(true)
  panelFrame:EnableMouse(true)
  panelFrame:RegisterForDrag("LeftButton")
  panelFrame:SetScript("OnDragStart", function(self)
    if ns.db and not ns.db.locked then
      self:StartMoving()
    end
  end)
  panelFrame:SetScript("OnDragStop", function(self)
    self:StopMovingOrSizing()
    if ns.db and self.GetPoint then
      local point, _, relPoint, x, y = self:GetPoint()
      ns.db.point = { point = point, relPoint = relPoint, x = x, y = y }
    end
  end)

  local bodyBg = panelFrame:CreateTexture(nil, "BACKGROUND")
  bodyBg:SetAllPoints()
  bodyBg:SetColorTexture(0.05, 0.07, 0.10, 0.90)

  local headerBg = panelFrame:CreateTexture(nil, "ARTWORK")
  headerBg:SetPoint("TOPLEFT", panelFrame, "TOPLEFT", 0, 0)
  headerBg:SetPoint("TOPRIGHT", panelFrame, "TOPRIGHT", 0, 0)
  headerBg:SetHeight(24)
  headerBg:SetColorTexture(0.10, 0.16, 0.24, 0.96)

  local titleFS = panelFrame:CreateFontString(nil, "OVERLAY")
  titleFS:SetPoint("LEFT", panelFrame, "TOPLEFT", 8, -12)
  setFont(titleFS, 12, "OUTLINE")
  titleFS:SetTextColor(0.55, 0.80, 1.0, 1.0)
  titleFS:SetText("DungeonReady")

  local closeBtn = CreateFrame("Button", nil, panelFrame)
  closeBtn:SetSize(18, 18)
  closeBtn:SetPoint("RIGHT", panelFrame, "TOPRIGHT", -4, -12)
  local closeFS = closeBtn:CreateFontString(nil, "OVERLAY")
  closeFS:SetPoint("CENTER", closeBtn, "CENTER", 0, 0)
  setFont(closeFS, 12, "OUTLINE")
  closeFS:SetTextColor(0.78, 0.82, 0.88, 1.0)
  closeFS:SetText("x")
  closeBtn:SetScript("OnClick", function()
    ns.HidePanel()
  end)

  -- Status summary strip (Durability + Lockouts)
  durHeaderFS = panelFrame:CreateFontString(nil, "OVERLAY")
  durHeaderFS:SetPoint("TOPLEFT", panelFrame, "TOPLEFT", 8, -32)
  durHeaderFS:SetJustifyH("LEFT")
  setFont(durHeaderFS, 11, "OUTLINE")

  lockoutHeaderFS = panelFrame:CreateFontString(nil, "OVERLAY")
  lockoutHeaderFS:SetPoint("TOPRIGHT", panelFrame, "TOPRIGHT", -8, -32)
  lockoutHeaderFS:SetJustifyH("RIGHT")
  setFont(lockoutHeaderFS, 11, "OUTLINE")

  buffEmptyFS = panelFrame:CreateFontString(nil, "OVERLAY")
  buffEmptyFS:SetPoint("TOPLEFT", panelFrame, "TOPLEFT", 8, -54)
  buffEmptyFS:SetJustifyH("LEFT")
  setFont(buffEmptyFS, 11)
  buffEmptyFS:SetTextColor(0.60, 0.65, 0.72, 1.0)
  buffEmptyFS:SetText("No group buff providers detected")

  for i = 1, MAX_BUFF_ROWS do
    local fs = panelFrame:CreateFontString(nil, "OVERLAY")
    fs:SetPoint("TOPLEFT", panelFrame, "TOPLEFT", 8, -54 - (i - 1) * 18)
    fs:SetWidth(PANEL_WIDTH - 16)
    fs:SetJustifyH("LEFT")
    setFont(fs, 11)
    fs:Hide()
    buffRows[i] = fs
  end

  lockoutSectionFS = panelFrame:CreateFontString(nil, "OVERLAY")
  lockoutSectionFS:SetJustifyH("LEFT")
  setFont(lockoutSectionFS, 11, "OUTLINE")
  lockoutSectionFS:SetTextColor(0.70, 0.82, 0.96, 1.0)
  lockoutSectionFS:SetText("Recent Lockouts (1h)")

  for i = 1, MAX_LOCKOUT_ROWS do
    local fs = panelFrame:CreateFontString(nil, "OVERLAY")
    fs:SetWidth(PANEL_WIDTH - 16)
    fs:SetJustifyH("LEFT")
    setFont(fs, 10)
    fs:SetTextColor(0.78, 0.82, 0.88, 1.0)
    fs:Hide()
    lockoutRows[i] = fs
  end

  panelFrame:SetScript("OnUpdate", function(_, elapsed)
    panelTickElapsed = panelTickElapsed + elapsed
    if panelTickElapsed < 1.0 then
      return
    end
    panelTickElapsed = 0
    if lastState and lastState.visible and lastState.lockouts and lastState.lockouts.used > 0 then
      ns.Refresh()
    end
  end)

  applyPanelLayout()
  panelFrame:Hide()
  return panelFrame
end

local function ensureBanner()
  if bannerFrame then
    return bannerFrame
  end

  bannerFrame = CreateFrame("Frame", "DungeonReadyDurabilityBanner", UIParent)
  bannerFrame:SetSize(740, 130)
  bannerFrame:SetPoint("CENTER", UIParent, "CENTER", 0, 165)
  bannerFrame:SetFrameStrata("FULLSCREEN_DIALOG")
  bannerFrame:EnableMouse(false)
  bannerFrame:Hide()

  bannerTitleFS = bannerFrame:CreateFontString(nil, "OVERLAY")
  bannerTitleFS:SetPoint("TOP", bannerFrame, "TOP", 0, 0)
  bannerTitleFS:SetJustifyH("CENTER")
  setFont(bannerTitleFS, 52, "THICKOUTLINE")
  bannerTitleFS:SetTextColor(1.0, 0.18, 0.12, 1.0)

  bannerSubFS = bannerFrame:CreateFontString(nil, "OVERLAY")
  bannerSubFS:SetPoint("TOP", bannerTitleFS, "BOTTOM", 0, -4)
  bannerSubFS:SetJustifyH("CENTER")
  setFont(bannerSubFS, 24, "THICKOUTLINE")
  bannerSubFS:SetTextColor(1.0, 0.72, 0.24, 1.0)

  return bannerFrame
end

local function onBannerUpdate(_, elapsed)
  local info = ns.GetDurabilityBannerState()
  if not info then
    bannerFrame:SetScript("OnUpdate", nil)
    bannerFrame:Hide()
    return
  end
  bannerFlashElapsed = bannerFlashElapsed + elapsed
  local wave = 0.5 + 0.5 * math.cos(bannerFlashElapsed * 2.0 * 2 * math.pi)
  bannerFrame:SetAlpha(0.35 + 0.65 * wave)
end

function Display.UpdateDurabilityBanner(info, endTime)
  local f = ensureBanner()
  if not info or not endTime or GetTime() >= endTime then
    f:SetScript("OnUpdate", nil)
    f:Hide()
    return
  end
  local suffix = info.isTest and " (TEST)" or ""
  if info.brokenCount and info.brokenCount > 0 then
    bannerTitleFS:SetText(string.format("BROKEN GEAR (%d)!%s", info.brokenCount, suffix))
  else
    bannerTitleFS:SetText(string.format("LOW DURABILITY: %d%%%s", info.lowestPct, suffix))
  end
  local slotLabel = info.lowestSlot and ("Lowest: " .. info.lowestSlot .. " - Repair before pulling!") or "Repair before pulling!"
  bannerSubFS:SetText(slotLabel)
  bannerFlashElapsed = 0
  f:SetAlpha(1.0)
  f:SetScript("OnUpdate", onBannerUpdate)
  f:Show()
end

local function formatMissingList(names)
  if #names <= 3 then
    return table.concat(names, ", ")
  end
  return string.format("%s, %s +%d", names[1], names[2], #names - 2)
end

function Display.ApplySettings()
  applyPanelLayout()
end

function Display.UpdatePanel(state)
  local f = ensurePanel()
  lastState = state

  if not state or not state.visible then
    f:Hide()
    return
  end

  local dur = state.durability
  local durLow = dur.hasGear and (dur.lowestPct <= state.durabilityThreshold or dur.brokenCount > 0)
  durHeaderFS:SetText(string.format("Gear: %d%%", dur.lowestPct))
  if durLow then
    durHeaderFS:SetTextColor(1.0, 0.28, 0.24, 1.0)
  else
    durHeaderFS:SetTextColor(0.42, 0.90, 0.55, 1.0)
  end

  local lk = state.lockouts
  local lkText = string.format("Lockouts: %d/%d", lk.used, lk.max)
  if lk.used > 0 then
    lkText = lkText .. " (" .. ns.Data.FormatDuration(lk.nextFreeIn) .. ")"
  end
  lockoutHeaderFS:SetText(lkText)
  if lk.locked then
    lockoutHeaderFS:SetTextColor(1.0, 0.28, 0.24, 1.0)
  elseif lk.atRisk then
    lockoutHeaderFS:SetTextColor(1.0, 0.72, 0.20, 1.0)
  else
    lockoutHeaderFS:SetTextColor(0.76, 0.86, 0.98, 1.0)
  end

  local rows = (state.buffs and state.buffs.rows) or {}
  local shownBuffs = math.min(#rows, MAX_BUFF_ROWS)

  if state.buffs and state.buffs.restricted then
    buffEmptyFS:SetText("In combat - aura scan paused")
    buffEmptyFS:Show()
    shownBuffs = 0
  elseif shownBuffs == 0 then
    buffEmptyFS:SetText("No group buff providers detected")
    buffEmptyFS:Show()
  else
    buffEmptyFS:Hide()
  end

  for i = 1, MAX_BUFF_ROWS do
    local fs = buffRows[i]
    local row = (i <= shownBuffs) and rows[i] or nil
    if row then
      local line
      if row.scope == "anyOne" then
        if row.ok then
          line = string.format("%s: %s", row.short, row.holders[1])
        else
          line = string.format("%s: None!", row.short)
        end
      elseif row.ok then
        line = string.format("%s: %d/%d OK", row.short, row.have, row.total)
      else
        line = string.format("%s: %d/%d (%s)", row.short, row.have, row.total, formatMissingList(row.missing))
      end
      fs:SetText(line)
      if row.ok then
        fs:SetTextColor(0.42, 0.90, 0.55, 1.0)
      else
        fs:SetTextColor(1.0, 0.76, 0.28, 1.0)
      end
      fs:Show()
    else
      fs:Hide()
    end
  end

  local yAfterBuffs = -56 - math.max(1, shownBuffs) * 18 - 8
  local shownLockouts = math.min(#lk.entries, MAX_LOCKOUT_ROWS)
  if shownLockouts > 0 then
    lockoutSectionFS:ClearAllPoints()
    lockoutSectionFS:SetPoint("TOPLEFT", f, "TOPLEFT", 8, yAfterBuffs)
    lockoutSectionFS:Show()
    local now = time and time() or 0
    for i = 1, MAX_LOCKOUT_ROWS do
      local fs = lockoutRows[i]
      local entry = lk.entries[i]
      if entry then
        local rem = math.max(0, (entry.enteredAt + 3600) - now)
        fs:ClearAllPoints()
        fs:SetPoint("TOPLEFT", f, "TOPLEFT", 8, yAfterBuffs - 16 - (i - 1) * 15)
        fs:SetText(string.format("%d. %s (%s)", i, entry.name, ns.Data.FormatDuration(rem)))
        fs:Show()
      else
        fs:Hide()
      end
    end
    f:SetHeight(math.abs(yAfterBuffs) + 22 + shownLockouts * 15)
  else
    lockoutSectionFS:Hide()
    for i = 1, MAX_LOCKOUT_ROWS do
      lockoutRows[i]:Hide()
    end
    f:SetHeight(math.abs(yAfterBuffs) + 8)
  end

  f:Show()
end

function Display.GetPanelFrame()
  return panelFrame
end

function Display.GetBannerFrame()
  return bannerFrame
end

function Display.GetBannerText()
  return bannerTitleFS and bannerTitleFS:GetText() or ""
end

ns.Display = Display
