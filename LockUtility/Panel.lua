local _, ns = ...

local Panel = {}

local DEFAULT_FONT = STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF"
local PANEL_WIDTH = 250
local MAX_QUEUE_ROWS = 5

local rootFrame = nil
local shardBadgeFS = nil
local ssStatusFS = nil
local ssButton = nil
local hsStatusFS = nil
local hsButton = nil
local queueHeaderFS = nil
local queueEmptyFS = nil
local queueRows = {}
local lastState = nil
local tickerElapsed = 0

local function setFont(fs, size, flags)
  fs:SetFont(DEFAULT_FONT, size, flags or "")
  fs:SetShadowOffset(1, -1)
  fs:SetShadowColor(0, 0, 0, 0.95)
end

local function makeActionButton(parent, width, height)
  local btn = CreateFrame("Button", nil, parent, "SecureActionButtonTemplate")
  btn:SetSize(width, height)
  if btn.RegisterForClicks then
    btn:RegisterForClicks("AnyUp", "AnyDown")
  end
  local bg = btn:CreateTexture(nil, "BACKGROUND")
  bg:SetAllPoints()
  bg:SetColorTexture(0.28, 0.21, 0.42, 0.92)
  btn.bg = bg

  local label = btn:CreateFontString(nil, "OVERLAY")
  label:SetPoint("CENTER", btn, "CENTER", 0, 0)
  label:SetJustifyH("CENTER")
  setFont(label, 11, "OUTLINE")
  label:SetTextColor(0.96, 0.94, 1.0, 1.0)
  btn.label = label
  return btn
end

local function applyPosition()
  if not rootFrame or not ns.db then
    return
  end
  rootFrame:ClearAllPoints()
  local p = ns.db.point
  if type(p) == "table" and p.point and p.relPoint then
    rootFrame:SetPoint(p.point, UIParent, p.relPoint, p.x or 0, p.y or 0)
  else
    rootFrame:SetPoint("RIGHT", UIParent, "RIGHT", -40, 80)
  end
  rootFrame:SetScale(ns.db.scale or 1.0)
end

local function ensureFrame()
  if rootFrame then
    return rootFrame
  end

  rootFrame = CreateFrame("Frame", "LockUtilityFrame", UIParent)
  rootFrame:SetSize(PANEL_WIDTH, 160)
  rootFrame:SetFrameStrata("MEDIUM")
  rootFrame:SetClampedToScreen(true)
  rootFrame:SetMovable(true)
  rootFrame:EnableMouse(true)
  rootFrame:RegisterForDrag("LeftButton")
  rootFrame:SetScript("OnDragStart", function(self)
    if ns.db and not ns.db.locked and not (InCombatLockdown and InCombatLockdown()) then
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

  local bodyBg = rootFrame:CreateTexture(nil, "BACKGROUND")
  bodyBg:SetAllPoints()
  bodyBg:SetColorTexture(0.06, 0.05, 0.09, 0.88)

  local headerBg = rootFrame:CreateTexture(nil, "ARTWORK")
  headerBg:SetPoint("TOPLEFT", rootFrame, "TOPLEFT", 0, 0)
  headerBg:SetPoint("TOPRIGHT", rootFrame, "TOPRIGHT", 0, 0)
  headerBg:SetHeight(24)
  headerBg:SetColorTexture(0.16, 0.11, 0.24, 0.95)

  local titleFS = rootFrame:CreateFontString(nil, "OVERLAY")
  titleFS:SetPoint("LEFT", rootFrame, "TOPLEFT", 8, -12)
  setFont(titleFS, 12, "OUTLINE")
  titleFS:SetTextColor(0.76, 0.62, 1.0, 1.0)
  titleFS:SetText("LockUtility")

  shardBadgeFS = rootFrame:CreateFontString(nil, "OVERLAY")
  shardBadgeFS:SetPoint("RIGHT", rootFrame, "TOPRIGHT", -24, -12)
  setFont(shardBadgeFS, 11, "OUTLINE")

  local closeBtn = CreateFrame("Button", nil, rootFrame)
  closeBtn:SetSize(18, 18)
  closeBtn:SetPoint("RIGHT", rootFrame, "TOPRIGHT", -4, -12)
  local closeFS = closeBtn:CreateFontString(nil, "OVERLAY")
  closeFS:SetPoint("CENTER", closeBtn, "CENTER", 0, 0)
  setFont(closeFS, 12, "OUTLINE")
  closeFS:SetTextColor(0.75, 0.75, 0.80, 1.0)
  closeFS:SetText("x")
  closeBtn:SetScript("OnClick", function()
    ns.HidePanel()
  end)

  -- Soulstone row
  ssStatusFS = rootFrame:CreateFontString(nil, "OVERLAY")
  ssStatusFS:SetPoint("TOPLEFT", rootFrame, "TOPLEFT", 8, -32)
  ssStatusFS:SetJustifyH("LEFT")
  setFont(ssStatusFS, 11)

  ssButton = makeActionButton(rootFrame, 64, 20)
  ssButton:SetPoint("TOPRIGHT", rootFrame, "TOPRIGHT", -8, -28)

  -- Healthstone row
  hsStatusFS = rootFrame:CreateFontString(nil, "OVERLAY")
  hsStatusFS:SetPoint("TOPLEFT", rootFrame, "TOPLEFT", 8, -56)
  hsStatusFS:SetJustifyH("LEFT")
  setFont(hsStatusFS, 11)

  hsButton = makeActionButton(rootFrame, 64, 20)
  hsButton:SetPoint("TOPRIGHT", rootFrame, "TOPRIGHT", -8, -52)

  -- Summon queue header
  queueHeaderFS = rootFrame:CreateFontString(nil, "OVERLAY")
  queueHeaderFS:SetPoint("TOPLEFT", rootFrame, "TOPLEFT", 8, -82)
  setFont(queueHeaderFS, 11, "OUTLINE")
  queueHeaderFS:SetTextColor(0.84, 0.78, 0.96, 1.0)
  queueHeaderFS:SetText("Summon Queue")

  queueEmptyFS = rootFrame:CreateFontString(nil, "OVERLAY")
  queueEmptyFS:SetPoint("TOPLEFT", rootFrame, "TOPLEFT", 8, -100)
  setFont(queueEmptyFS, 11)
  queueEmptyFS:SetTextColor(0.55, 0.57, 0.62, 1.0)
  queueEmptyFS:SetText("No pending summons")

  for i = 1, MAX_QUEUE_ROWS do
    local y = -98 - (i - 1) * 24
    local row = CreateFrame("Frame", nil, rootFrame)
    row:SetSize(PANEL_WIDTH - 16, 22)
    row:SetPoint("TOPLEFT", rootFrame, "TOPLEFT", 8, y)

    local nameFS = row:CreateFontString(nil, "OVERLAY")
    nameFS:SetPoint("LEFT", row, "LEFT", 0, 0)
    nameFS:SetJustifyH("LEFT")
    setFont(nameFS, 11)
    row.nameFS = nameFS

    local summonBtn = makeActionButton(row, 62, 20)
    summonBtn:SetPoint("RIGHT", row, "RIGHT", -22, 0)
    summonBtn.label:SetText("Summon")
    row.summonBtn = summonBtn

    local dismissBtn = CreateFrame("Button", nil, row)
    dismissBtn:SetSize(18, 18)
    dismissBtn:SetPoint("RIGHT", row, "RIGHT", 0, 0)
    local dFS = dismissBtn:CreateFontString(nil, "OVERLAY")
    dFS:SetPoint("CENTER", dismissBtn, "CENTER", 0, 0)
    setFont(dFS, 11, "OUTLINE")
    dFS:SetTextColor(0.80, 0.45, 0.45, 1.0)
    dFS:SetText("x")
    row.dismissBtn = dismissBtn

    row:Hide()
    queueRows[i] = row
  end

  rootFrame:SetScript("OnUpdate", function(_, elapsed)
    tickerElapsed = tickerElapsed + elapsed
    if tickerElapsed < 1.0 then
      return
    end
    tickerElapsed = 0
    if lastState and lastState.visible and lastState.soulstone then
      local ss = lastState.soulstone
      if ss.activeBuff and ss.activeBuff.expirationTime and ss.activeBuff.expirationTime > 0 then
        ns.Refresh()
      elseif ss.cooldown and ss.cooldown > 0 then
        ns.Refresh()
      end
    end
  end)

  applyPosition()
  rootFrame:Hide()
  return rootFrame
end

local function updateSoulstoneRow(state, canMutateSecure)
  local ss = state.soulstone
  if ss.activeBuff then
    local txt = string.format("SS: %s (%s)", ss.activeBuff.holder, ns.Data.FormatDuration(ss.activeBuff.remaining))
    ssStatusFS:SetText(txt)
    if state.ssExpiring then
      ssStatusFS:SetTextColor(1.0, 0.62, 0.18, 1.0)
    else
      ssStatusFS:SetTextColor(0.42, 0.90, 0.55, 1.0)
    end
  elseif ss.cooldown and ss.cooldown > 0 then
    ssStatusFS:SetText("SS CD: " .. ns.Data.FormatDuration(ss.cooldown))
    ssStatusFS:SetTextColor(0.75, 0.78, 0.84, 1.0)
  elseif ss.ownedItem then
    ssStatusFS:SetText("SS: Ready (" .. ss.ownedItem.rank .. ")")
    ssStatusFS:SetTextColor(1.0, 0.82, 0.30, 1.0)
  else
    ssStatusFS:SetText("SS: Missing")
    ssStatusFS:SetTextColor(1.0, 0.35, 0.35, 1.0)
  end

  if ss.ownedItem then
    ssButton.label:SetText("Use SS")
    if canMutateSecure and ssButton.SetAttribute then
      ssButton:SetAttribute("type", "item")
      ssButton:SetAttribute("item", ss.itemName or ("item:" .. ss.ownedItem.itemID))
      ssButton:SetAttribute("spell", nil)
    end
    ssButton:Show()
  elseif ss.canCreate and ss.spellName then
    ssButton.label:SetText("Make SS")
    if canMutateSecure and ssButton.SetAttribute then
      ssButton:SetAttribute("type", "spell")
      ssButton:SetAttribute("spell", ss.spellName)
      ssButton:SetAttribute("item", nil)
    end
    ssButton:Show()
  else
    ssButton:Hide()
  end
end

local function updateHealthstoneRow(state, canMutateSecure)
  local hs = state.healthstone
  if hs.ownedItem then
    hsStatusFS:SetText("HS: Ready (" .. hs.ownedItem.rank .. ")")
    hsStatusFS:SetTextColor(0.42, 0.90, 0.55, 1.0)
  else
    hsStatusFS:SetText("HS: Missing")
    hsStatusFS:SetTextColor(1.0, 0.35, 0.35, 1.0)
  end

  if hs.canCreate and hs.spellName then
    hsButton.label:SetText(hs.ownedItem and "Remake" or "Make HS")
    if canMutateSecure and hsButton.SetAttribute then
      hsButton:SetAttribute("type", "spell")
      hsButton:SetAttribute("spell", hs.spellName)
    end
    hsButton:Show()
  else
    hsButton:Hide()
  end
end

function Panel.ApplySettings()
  applyPosition()
end

function Panel.Update(state)
  local f = ensureFrame()
  lastState = state

  local canMutateSecure = not (InCombatLockdown and InCombatLockdown())

  if not state or not state.visible then
    if canMutateSecure then
      f:Hide()
    end
    return
  end

  shardBadgeFS:SetText(string.format("Shards: %d", state.shards or 0))
  if state.lowShards then
    shardBadgeFS:SetTextColor(1.0, 0.30, 0.30, 1.0)
  else
    shardBadgeFS:SetTextColor(0.84, 0.72, 1.0, 1.0)
  end

  updateSoulstoneRow(state, canMutateSecure)
  updateHealthstoneRow(state, canMutateSecure)

  local queue = state.queue or {}
  local shownCount = math.min(#queue, MAX_QUEUE_ROWS)
  queueHeaderFS:SetText(string.format("Summon Queue (%d)", #queue))

  if shownCount == 0 then
    queueEmptyFS:Show()
  else
    queueEmptyFS:Hide()
  end

  for i = 1, MAX_QUEUE_ROWS do
    local row = queueRows[i]
    local entry = queue[i]
    if entry then
      local tag = entry.reason == "chat" and "[123]" or "[far]"
      row.nameFS:SetText(string.format("%s %s", entry.name, tag))
      if entry.reason == "chat" then
        row.nameFS:SetTextColor(1.0, 0.86, 0.38, 1.0)
      else
        row.nameFS:SetTextColor(0.84, 0.86, 0.92, 1.0)
      end

      if canMutateSecure and row.summonBtn.SetAttribute then
        local spellName = state.summonSpellName or "Ritual of Summoning"
        local macro = string.format("/targetexact %s\n/cast %s", entry.name, spellName)
        row.summonBtn:SetAttribute("type", "macro")
        row.summonBtn:SetAttribute("macrotext", macro)
      end
      row.summonBtn:SetShown(state.knowsSummon == true)

      local targetName = entry.name
      row.dismissBtn:SetScript("OnClick", function()
        ns.RemoveFromSummonQueue(targetName, true)
      end)
      row:Show()
    else
      row:Hide()
    end
  end

  local height = 104 + math.max(1, shownCount) * 24
  if canMutateSecure then
    f:SetHeight(height)
    f:Show()
  end
end

function Panel.GetFrame()
  return rootFrame
end

ns.Panel = Panel
