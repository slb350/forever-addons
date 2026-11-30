local _, ns = ...

local QuestModal = {}

local MODAL_WIDTH = 368
local MODAL_HEIGHT = 430
local HEADER_HEIGHT = 48
local FOOTER_HEIGHT = 34
local PAD_X = 14
local DEFAULT_FONT = STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF"

local QUALITY_COLORS = {
  [0] = { 0.62, 0.62, 0.62 },
  [1] = { 1.00, 1.00, 1.00 },
  [2] = { 0.12, 1.00, 0.00 },
  [3] = { 0.00, 0.44, 0.87 },
  [4] = { 0.64, 0.21, 0.93 },
  [5] = { 1.00, 0.50, 0.00 },
}

local modalFrame, headerFrame, titleFS, metaFS
local scrollFrame, contentFrame
local footerFrame, pinBtn, linkBtn, shareBtn, logBtn
local textPool = {}
local rewardPool = {}
local currentQuestID = nil
local lastQuestSeed = nil

local function setFont(fs, size, flags)
  local f = flags or ""
  if fs._lqFontSize == size and fs._lqFontFlags == f then
    return
  end
  fs._lqFontSize = size
  fs._lqFontFlags = f
  fs:SetFont(DEFAULT_FONT, size, f)
  fs:SetShadowOffset(1, -1)
  fs:SetShadowColor(0, 0, 0, 0.95)
end

local function getQualityColor(quality)
  local colorFn = (C_Item and C_Item.GetItemQualityColor) or GetItemQualityColor
  if colorFn and type(quality) == "number" then
    local ok, r, g, b = pcall(colorFn, quality)
    if ok and type(r) == "number" and type(g) == "number" and type(b) == "number" then
      return r, g, b
    end
  end
  local c = QUALITY_COLORS[quality] or QUALITY_COLORS[1]
  return c[1], c[2], c[3]
end

local function makeFooterButton(parent, width, label, onClick)
  local btn = CreateFrame("Button", nil, parent)
  btn:SetSize(width, 22)

  local bg = btn:CreateTexture(nil, "BACKGROUND")
  bg:SetAllPoints()
  bg:SetColorTexture(1, 1, 1, 0.08)
  btn.bg = bg

  local hl = btn:CreateTexture(nil, "HIGHLIGHT")
  hl:SetAllPoints()
  hl:SetColorTexture(1.0, 0.82, 0.35, 0.16)

  btn.border = ns.Actions.MakeBorder(btn)
  btn.border:SetColor(0.84, 0.68, 0.32, 0.35)

  local fs = btn:CreateFontString(nil, "OVERLAY")
  fs:SetPoint("CENTER", btn, "CENTER", 0, 0)
  setFont(fs, 11, "")
  fs:SetText(label)
  fs:SetTextColor(0.95, 0.96, 0.97, 1)
  btn.labelFS = fs

  btn:SetScript("OnClick", onClick)
  return btn
end

local function getTextFS(index)
  local fs = textPool[index]
  if not fs then
    fs = contentFrame:CreateFontString(nil, "OVERLAY")
    fs:SetJustifyH("LEFT")
    fs:SetWordWrap(true)
    textPool[index] = fs
  end
  return fs
end

local function getRewardRow(index)
  local row = rewardPool[index]
  if not row then
    row = CreateFrame("Button", nil, contentFrame)
    row:SetHeight(24)

    local bg = row:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints()
    bg:SetColorTexture(1, 1, 1, 0.04)

    local icon = row:CreateTexture(nil, "ARTWORK")
    icon:SetSize(20, 20)
    icon:SetPoint("LEFT", row, "LEFT", 4, 0)
    icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    row.icon = icon

    local nameFS = row:CreateFontString(nil, "OVERLAY")
    nameFS:SetPoint("LEFT", icon, "RIGHT", 8, 0)
    nameFS:SetPoint("RIGHT", row, "RIGHT", -6, 0)
    nameFS:SetJustifyH("LEFT")
    nameFS:SetWordWrap(false)
    setFont(nameFS, 11, "")
    row.nameFS = nameFS

    row:SetScript("OnEnter", function(self)
      if not (GameTooltip and self.rewardData) then
        return
      end
      GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
      local rd = self.rewardData
      if rd.itemID and GameTooltip.SetItemByID then
        GameTooltip:SetItemByID(rd.itemID)
      elseif rd.kind and rd.index and GameTooltip.SetQuestLogItem then
        GameTooltip:SetQuestLogItem(rd.kind, rd.index, currentQuestID)
      else
        GameTooltip:SetText(rd.name or "")
      end
      GameTooltip:Show()
    end)
    row:SetScript("OnLeave", function()
      if GameTooltip then
        GameTooltip:Hide()
      end
    end)

    rewardPool[index] = row
  end
  return row
end

function QuestModal.UpdateCombatState()
  if not logBtn then
    return
  end
  local inCombat = InCombatLockdown and InCombatLockdown() == true
  if inCombat then
    logBtn.labelFS:SetText(ns.L.MODAL_BTN_LOG_COMBAT)
    logBtn.labelFS:SetTextColor(0.55, 0.59, 0.65, 1)
    logBtn.bg:SetColorTexture(1, 1, 1, 0.03)
  else
    logBtn.labelFS:SetText(ns.L.MODAL_BTN_LOG)
    logBtn.labelFS:SetTextColor(1.0, 0.85, 0.42, 1)
    logBtn.bg:SetColorTexture(1, 1, 1, 0.08)
  end
end

function QuestModal.EnsureFrame()
  if modalFrame then
    return modalFrame
  end

  modalFrame = CreateFrame("Frame", "LizQuestDetailFrame", UIParent)
  modalFrame:SetFrameStrata("DIALOG")
  modalFrame:SetClampedToScreen(true)
  modalFrame:SetMovable(true)
  modalFrame:EnableMouse(true)
  modalFrame:SetSize(MODAL_WIDTH, MODAL_HEIGHT)
  modalFrame:SetPoint("CENTER", UIParent, "CENTER", 0, 30)
  modalFrame:Hide()

  local bg = modalFrame:CreateTexture(nil, "BACKGROUND")
  bg:SetAllPoints()
  bg:SetColorTexture(0.05, 0.06, 0.09, 0.95)
  modalFrame.bg = bg

  modalFrame.border = ns.Actions.MakeBorder(modalFrame)
  modalFrame.border:SetColor(0.84, 0.68, 0.32, 0.65)

  headerFrame = CreateFrame("Frame", nil, modalFrame)
  headerFrame:SetHeight(HEADER_HEIGHT)
  headerFrame:SetPoint("TOPLEFT", modalFrame, "TOPLEFT", 0, 0)
  headerFrame:SetPoint("TOPRIGHT", modalFrame, "TOPRIGHT", 0, 0)
  headerFrame:EnableMouse(true)
  headerFrame:RegisterForDrag("LeftButton")
  headerFrame:SetScript("OnDragStart", function()
    modalFrame:StartMoving()
  end)
  headerFrame:SetScript("OnDragStop", function()
    modalFrame:StopMovingOrSizing()
  end)

  local headerBgTex = headerFrame:CreateTexture(nil, "BACKGROUND")
  headerBgTex:SetAllPoints()
  headerBgTex:SetColorTexture(0.13, 0.11, 0.08, 0.98)

  local headerDividerTex = headerFrame:CreateTexture(nil, "ARTWORK")
  headerDividerTex:SetHeight(1)
  headerDividerTex:SetPoint("BOTTOMLEFT", headerFrame, "BOTTOMLEFT", 0, 0)
  headerDividerTex:SetPoint("BOTTOMRIGHT", headerFrame, "BOTTOMRIGHT", 0, 0)
  headerDividerTex:SetColorTexture(0.84, 0.68, 0.32, 0.55)

  local closeBtn = CreateFrame("Button", nil, headerFrame)
  closeBtn:SetSize(22, 22)
  closeBtn:SetPoint("TOPRIGHT", headerFrame, "TOPRIGHT", -8, -8)
  local closeBg = closeBtn:CreateTexture(nil, "BACKGROUND")
  closeBg:SetAllPoints()
  closeBg:SetColorTexture(1, 1, 1, 0.08)
  local closeFS = closeBtn:CreateFontString(nil, "OVERLAY")
  closeFS:SetPoint("CENTER", closeBtn, "CENTER", 0, 0)
  setFont(closeFS, 12, "")
  closeFS:SetText("X")
  closeFS:SetTextColor(0.95, 0.82, 0.50, 1)
  closeBtn:SetScript("OnClick", function()
    QuestModal.Hide()
  end)
  modalFrame.closeBtn = closeBtn

  titleFS = headerFrame:CreateFontString(nil, "OVERLAY")
  titleFS:SetPoint("TOPLEFT", headerFrame, "TOPLEFT", PAD_X, -8)
  titleFS:SetPoint("TOPRIGHT", closeBtn, "TOPLEFT", -8, -8)
  titleFS:SetJustifyH("LEFT")
  titleFS:SetWordWrap(false)
  setFont(titleFS, 14, "")

  metaFS = headerFrame:CreateFontString(nil, "OVERLAY")
  metaFS:SetPoint("TOPLEFT", titleFS, "BOTTOMLEFT", 0, -3)
  metaFS:SetPoint("TOPRIGHT", closeBtn, "TOPLEFT", -8, -3)
  metaFS:SetJustifyH("LEFT")
  metaFS:SetWordWrap(false)
  setFont(metaFS, 10, "")
  metaFS:SetTextColor(0.76, 0.80, 0.86, 1)

  footerFrame = CreateFrame("Frame", nil, modalFrame)
  footerFrame:SetHeight(FOOTER_HEIGHT)
  footerFrame:SetPoint("BOTTOMLEFT", modalFrame, "BOTTOMLEFT", 0, 0)
  footerFrame:SetPoint("BOTTOMRIGHT", modalFrame, "BOTTOMRIGHT", 0, 0)

  local footerDiv = footerFrame:CreateTexture(nil, "ARTWORK")
  footerDiv:SetHeight(1)
  footerDiv:SetPoint("TOPLEFT", footerFrame, "TOPLEFT", 0, 0)
  footerDiv:SetPoint("TOPRIGHT", footerFrame, "TOPRIGHT", 0, 0)
  footerDiv:SetColorTexture(0.84, 0.68, 0.32, 0.35)

  pinBtn = makeFooterButton(footerFrame, 66, ns.L.MODAL_BTN_PIN, function()
    if currentQuestID and ns.TogglePinQuest then
      ns.TogglePinQuest(currentQuestID)
      QuestModal.RefreshIfOpen()
    end
  end)
  pinBtn:SetPoint("LEFT", footerFrame, "LEFT", 10, 0)

  linkBtn = makeFooterButton(footerFrame, 58, ns.L.MODAL_BTN_LINK, function()
    if currentQuestID then
      local details = ns.QuestDetails.Collect(lastQuestSeed or currentQuestID)
      if details and ns.Actions and ns.Actions.LinkQuestInChat then
        ns.Actions.LinkQuestInChat(details)
      end
    end
  end)
  linkBtn:SetPoint("LEFT", pinBtn, "RIGHT", 6, 0)

  shareBtn = makeFooterButton(footerFrame, 60, ns.L.MODAL_BTN_SHARE, function()
    if currentQuestID and C_QuestLog and C_QuestLog.SetSelectedQuest then
      pcall(C_QuestLog.SetSelectedQuest, currentQuestID)
      if QuestLogPushQuest then
        pcall(QuestLogPushQuest)
      end
    end
  end)
  shareBtn:SetPoint("LEFT", linkBtn, "RIGHT", 6, 0)
  shareBtn:Hide()

  logBtn = makeFooterButton(footerFrame, 96, ns.L.MODAL_BTN_LOG, function()
    if not currentQuestID then
      return
    end
    if InCombatLockdown and InCombatLockdown() then
      print(ns.L.MSG_COMBAT_QUEST_LOG)
      return
    end
    if ns.Actions and ns.Actions.OpenQuestInLog then
      ns.Actions.OpenQuestInLog(currentQuestID)
    end
  end)
  logBtn:SetPoint("RIGHT", footerFrame, "RIGHT", -10, 0)

  modalFrame.pinBtn = pinBtn
  modalFrame.linkBtn = linkBtn
  modalFrame.shareBtn = shareBtn
  modalFrame.logBtn = logBtn

  scrollFrame = CreateFrame("ScrollFrame", nil, modalFrame)
  scrollFrame:SetPoint("TOPLEFT", headerFrame, "BOTTOMLEFT", 0, -4)
  scrollFrame:SetPoint("BOTTOMRIGHT", footerFrame, "TOPRIGHT", 0, 4)
  scrollFrame:EnableMouseWheel(true)
  scrollFrame:SetScript("OnMouseWheel", function(self, delta)
    if not (self.GetVerticalScroll and self.SetVerticalScroll and self.GetVerticalScrollRange) then
      return
    end
    local current = self:GetVerticalScroll() or 0
    local maxScroll = self:GetVerticalScrollRange() or 0
    self:SetVerticalScroll(math.max(0, math.min(maxScroll, current - delta * 28)))
  end)

  contentFrame = CreateFrame("Frame", nil, scrollFrame)
  contentFrame:SetSize(MODAL_WIDTH, 1)
  if scrollFrame.SetScrollChild then
    scrollFrame:SetScrollChild(contentFrame)
  end

  QuestModal.UpdateCombatState()
  return modalFrame
end

local function addTextBlock(state, text, size, r, g, b, indent, extraGap)
  state.textIdx = state.textIdx + 1
  local fs = getTextFS(state.textIdx)
  setFont(fs, size, "")
  fs:ClearAllPoints()
  fs:SetPoint("TOPLEFT", contentFrame, "TOPLEFT", PAD_X + (indent or 0), -state.y)
  fs:SetPoint("TOPRIGHT", contentFrame, "TOPRIGHT", -PAD_X, -state.y)
  if fs.SetWidth then
    fs:SetWidth(math.max(60, MODAL_WIDTH - PAD_X * 2 - (indent or 0)))
  end
  fs:SetText(text)
  fs:SetTextColor(r, g, b, 1)
  fs:Show()

  local h = (fs.GetStringHeight and fs:GetStringHeight()) or (size + 4)
  local lineMin = math.floor(size * 1.35 + 0.5)
  state.y = state.y + math.max(lineMin, h) + (extraGap or 4)
end

local function addSectionHeading(state, label)
  if state.y > 10 then
    state.y = state.y + 6
  end
  addTextBlock(state, label, 12, 1.00, 0.82, 0.35, 0, 4)
end

local function addRewardRows(state, items)
  for _, item in ipairs(items) do
    state.rewardIdx = state.rewardIdx + 1
    local row = getRewardRow(state.rewardIdx)
    row.rewardData = item
    row:ClearAllPoints()
    row:SetPoint("TOPLEFT", contentFrame, "TOPLEFT", PAD_X, -state.y)
    row:SetPoint("TOPRIGHT", contentFrame, "TOPRIGHT", -PAD_X, -state.y)
    if item.texture then
      row.icon:SetTexture(item.texture)
    end
    local r, g, b = getQualityColor(item.quality)
    local label = item.count and item.count > 1 and string.format("%s x%d", item.name, item.count) or item.name
    row.nameFS:SetText(label)
    row.nameFS:SetTextColor(r, g, b, 1)
    row:Show()
    state.y = state.y + 27
  end
end

local function renderDetails(details)
  local frame = QuestModal.EnsureFrame()
  local L = ns.L

  titleFS:SetText(details.title or "")
  if details.isFailed then
    titleFS:SetTextColor(1.00, 0.35, 0.35, 1)
  elseif details.isComplete then
    titleFS:SetTextColor(0.34, 0.88, 0.45, 1)
  else
    titleFS:SetTextColor(1.00, 0.82, 0.35, 1)
  end

  local metaParts = {}
  if details.level and details.level > 0 then
    local lr, lg, lb = ns.QuestDetails.GetLevelColor(details.level)
    local hex = string.format("%02x%02x%02x", math.floor(lr * 255 + 0.5), math.floor(lg * 255 + 0.5), math.floor(lb * 255 + 0.5))
    metaParts[#metaParts + 1] = string.format("|cff%s%s|r", hex, string.format(L.MODAL_LEVEL, details.level))
  end
  if details.headerTitle then
    metaParts[#metaParts + 1] = details.headerTitle
  end
  if details.tagName then
    metaParts[#metaParts + 1] = details.tagName
  elseif details.isElite then
    metaParts[#metaParts + 1] = "Elite"
  end
  if details.suggestedGroup and details.suggestedGroup > 1 then
    metaParts[#metaParts + 1] = string.format(L.MODAL_SUGGESTED_GROUP, details.suggestedGroup)
  end
  metaFS:SetText(table.concat(metaParts, "  |  "))

  local state = { y = 8, textIdx = 0, rewardIdx = 0 }

  if details.isComplete then
    addTextBlock(state, L.READY_TO_TURN_IN, 12, 0.34, 0.88, 0.45, 0, 4)
  elseif details.isFailed then
    addTextBlock(state, L.MODAL_FAILED, 12, 1.00, 0.35, 0.35, 0, 4)
  end

  if details.timerRemaining ~= nil then
    local formatted = ns.Actions and ns.Actions.FormatTimer and ns.Actions.FormatTimer(details.timerRemaining)
      or tostring(math.ceil(details.timerRemaining))
    addTextBlock(state, string.format(L.TIME_LEFT, formatted), 12, 0.60, 0.86, 1.00, 0, 6)
  end

  addSectionHeading(state, L.MODAL_OBJECTIVES)
  if details.objectiveSummary then
    addTextBlock(state, details.objectiveSummary, 12, 0.94, 0.95, 0.97, 0, 6)
  end
  for _, obj in ipairs(details.objectives) do
    if obj.finished then
      addTextBlock(state, "+ " .. obj.text, 12, 0.50, 0.89, 0.58, 8, 3)
    else
      addTextBlock(state, "- " .. obj.text, 12, 0.95, 0.96, 0.97, 8, 3)
    end
  end
  if details.requiredMoney and details.requiredMoney > 0 then
    addTextBlock(state, string.format(L.MODAL_REQUIRED_MONEY, ns.QuestDetails.FormatMoney(details.requiredMoney)), 11, 1.00, 0.86, 0.45, 8, 4)
  end
  if details.waypointText then
    addTextBlock(state, details.waypointText, 11, 0.65, 0.84, 1.00, 8, 4)
  end

  if details.completionText then
    addSectionHeading(state, L.MODAL_COMPLETION)
    addTextBlock(state, details.completionText, 12, 0.88, 0.92, 0.96, 0, 6)
  end

  addSectionHeading(state, L.MODAL_DESCRIPTION)
  addTextBlock(state, details.description or L.MODAL_NO_DESCRIPTION, 12, 0.86, 0.88, 0.91, 0, 6)

  local hasRewards = (details.xp and details.xp > 0)
    or (details.money and details.money > 0)
    or #details.choices > 0
    or #details.rewards > 0
  if hasRewards then
    addSectionHeading(state, L.MODAL_REWARDS)
    local summary = {}
    if details.xp and details.xp > 0 then
      summary[#summary + 1] = string.format(L.MODAL_XP, ns.QuestDetails.FormatNumber(details.xp))
    end
    if details.money and details.money > 0 then
      summary[#summary + 1] = ns.QuestDetails.FormatMoney(details.money)
    end
    if #summary > 0 then
      addTextBlock(state, table.concat(summary, "   |   "), 12, 0.95, 0.92, 0.80, 0, 6)
    end
    if #details.choices > 0 then
      addTextBlock(state, L.MODAL_CHOOSE_ONE, 11, 0.78, 0.82, 0.88, 0, 4)
      addRewardRows(state, details.choices)
    end
    if #details.rewards > 0 then
      addTextBlock(state, L.MODAL_RECEIVE, 11, 0.78, 0.82, 0.88, 0, 4)
      addRewardRows(state, details.rewards)
    end
  end

  for i = state.textIdx + 1, #textPool do
    textPool[i]:Hide()
  end
  for i = state.rewardIdx + 1, #rewardPool do
    rewardPool[i]:Hide()
    rewardPool[i].rewardData = nil
  end

  pinBtn.labelFS:SetText(details.isPinned and L.MODAL_BTN_UNPIN or L.MODAL_BTN_PIN)
  if details.canShare then
    shareBtn:Show()
  else
    shareBtn:Hide()
  end
  QuestModal.UpdateCombatState()

  contentFrame:SetHeight(math.max(40, state.y + 10))
  if scrollFrame.SetVerticalScroll then
    scrollFrame:SetVerticalScroll(0)
  end

  frame.currentDetails = details
  frame:Show()
end

function QuestModal.Show(questOrID)
  local details = ns.QuestDetails.Collect(questOrID)
  if not details then
    return false
  end
  currentQuestID = details.questID
  lastQuestSeed = type(questOrID) == "table" and questOrID or nil
  renderDetails(details)
  return true
end

function QuestModal.Toggle(questOrID)
  local qid = type(questOrID) == "table" and questOrID.questID or questOrID
  if modalFrame and modalFrame:IsShown() and currentQuestID == qid then
    QuestModal.Hide()
    return false
  end
  return QuestModal.Show(questOrID)
end

function QuestModal.Hide()
  currentQuestID = nil
  lastQuestSeed = nil
  if modalFrame then
    modalFrame:Hide()
  end
end

function QuestModal.IsShown()
  return modalFrame ~= nil and modalFrame:IsShown() == true
end

function QuestModal.GetCurrentQuestID()
  return currentQuestID
end

function QuestModal.RefreshIfOpen(questRemovedID)
  if not (modalFrame and modalFrame:IsShown() and currentQuestID) then
    return
  end
  if questRemovedID and questRemovedID == currentQuestID then
    QuestModal.Hide()
    return
  end
  if C_QuestLog and C_QuestLog.IsOnQuest and not C_QuestLog.IsOnQuest(currentQuestID) then
    QuestModal.Hide()
    return
  end
  local details = ns.QuestDetails.Collect(lastQuestSeed or currentQuestID)
  if details then
    renderDetails(details)
  end
end

QuestModal.CollectDetails = ns.QuestDetails.Collect
QuestModal.FormatMoney = ns.QuestDetails.FormatMoney
ns.QuestModal = QuestModal
