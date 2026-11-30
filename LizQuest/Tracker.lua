local _, ns = ...

local Tracker = {}

local HEADER_HEIGHT = 30
local MAX_BODY_HEIGHT = 520
local ROW_PAD_X = 10
local ROW_GAP = 4
local OBJ_INDENT = 16
local DEFAULT_FONT = STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF"

local PALETTE = {
  open = {
    headerBg = { 0.13, 0.11, 0.08 }, border = { 0.84, 0.68, 0.32, 0.42 },
    divider = { 0.84, 0.68, 0.32, 0.48 }, title = { 1.00, 0.82, 0.35 }, pillBg = { 1.00, 0.82, 0.35, 0.18 },
  },
  dungeon = {
    headerBg = { 0.09, 0.14, 0.21 }, border = { 0.42, 0.66, 0.91, 0.48 },
    divider = { 0.42, 0.66, 0.91, 0.52 }, title = { 0.55, 0.77, 1.00 }, pillBg = { 0.42, 0.66, 0.91, 0.22 },
  },
  bodyBg = { 0.04, 0.05, 0.07 },
  questTitle = { 1.00, 0.82, 0.00 }, questPinned = { 0.96, 0.82, 0.48 },
  questComplete = { 0.34, 0.88, 0.45 }, questFailed = { 1.00, 0.35, 0.35 },
  objNormal = { 0.95, 0.96, 0.97 }, objDone = { 0.50, 0.89, 0.58 },
  muted = { 0.55, 0.59, 0.65 }, originText = { 0.78, 0.82, 0.88 },
}

local rootFrame, headerFrame, headerBgTex, headerDividerTex
local headerTitleFS, countBgTex, countFS, collapseFS
local scrollFrame, contentFrame, emptyFS, pinnedDividerFrame
local rowPool = {}
local objPool = {}
local lastData = nil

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

local function makeHeaderButton(parent, alpha, fontSize, onClick, tipFn)
  local btn = CreateFrame("Button", nil, parent)
  btn:SetSize(18, 18)
  local bg = btn:CreateTexture(nil, "BACKGROUND")
  bg:SetAllPoints()
  bg:SetColorTexture(1, 1, 1, alpha)
  local fs = btn:CreateFontString(nil, "OVERLAY")
  fs:SetPoint("CENTER", btn, "CENTER", 0, 0)
  setFont(fs, fontSize, "")
  btn:SetScript("OnClick", onClick)
  btn:SetScript("OnEnter", function(self)
    if GameTooltip then
      GameTooltip:SetOwner(self, "ANCHOR_TOP")
      GameTooltip:SetText(tipFn())
      GameTooltip:Show()
    end
  end)
  btn:SetScript("OnLeave", function()
    if GameTooltip then GameTooltip:Hide() end
  end)
  return btn, fs
end

local function getObjectiveFS(index)
  local fs = objPool[index]
  if not fs then
    fs = contentFrame:CreateFontString(nil, "OVERLAY")
    fs:SetJustifyH("LEFT")
    fs:SetWordWrap(true)
    objPool[index] = fs
  end
  return fs
end

local function getQuestRow(index)
  local row = rowPool[index]
  if row then
    return row
  end
  row = CreateFrame("Button", nil, contentFrame)
  row:RegisterForClicks("LeftButtonUp", "RightButtonUp")

    local hl = row:CreateTexture(nil, "BACKGROUND")
    hl:SetAllPoints()
    hl:SetColorTexture(1.0, 0.82, 0.35, 0.11)
    hl:Hide()
    row.highlight = hl

    local completeBar = row:CreateTexture(nil, "ARTWORK")
    completeBar:SetWidth(2.5)
    completeBar:SetPoint("TOPLEFT", row, "TOPLEFT", 2, -2)
    completeBar:SetPoint("BOTTOMLEFT", row, "BOTTOMLEFT", 2, 2)
    completeBar:SetColorTexture(0.32, 0.85, 0.42, 1.0)
    completeBar:Hide()
    row.completeBar = completeBar

    local levelBg = row:CreateTexture(nil, "ARTWORK")
    levelBg:SetPoint("TOPLEFT", row, "TOPLEFT", ROW_PAD_X, -2)
    levelBg:Hide()
    row.levelBg = levelBg

    local levelFS = row:CreateFontString(nil, "OVERLAY")
    levelFS:SetPoint("CENTER", levelBg, "CENTER", 0, 0)
    levelFS:SetJustifyH("CENTER")
    levelFS:SetWordWrap(false)
    levelFS:Hide()
    row.levelFS = levelFS

    local titleFS = row:CreateFontString(nil, "OVERLAY")
    titleFS:SetJustifyH("LEFT")
    titleFS:SetWordWrap(true)
    row.titleFS = titleFS

    local badgeBg = row:CreateTexture(nil, "ARTWORK")
    badgeBg:SetPoint("TOPRIGHT", row, "TOPRIGHT", -8, -2)
    badgeBg:Hide()
    row.badgeBg = badgeBg

    local badgeFS = row:CreateFontString(nil, "OVERLAY")
    badgeFS:SetPoint("CENTER", badgeBg, "CENTER", 0, 0)
    badgeFS:SetJustifyH("CENTER")
    badgeFS:Hide()
    row.badgeFS = badgeFS

    local timerFS = row:CreateFontString(nil, "OVERLAY")
    timerFS:SetJustifyH("LEFT")
    timerFS:SetWordWrap(false)
    timerFS:Hide()
    row.timerFS = timerFS

  local highlightFn = function(self) self.highlight:Show() end
  local unhighlightFn = function(self) self.highlight:Hide() end
  row:SetScript("OnEnter", highlightFn)
  row:SetScript("OnLeave", unhighlightFn)
  row:SetScript("OnClick", function(self, button)
    local q = self.questData
    if not q then return end
    if button == "RightButton" then
      ns.Actions.OpenQuestContextMenu(self, q)
    elseif IsShiftKeyDown and IsShiftKeyDown() then
      ns.Actions.LinkQuestInChat(q)
    elseif ns.QuestModal and ns.QuestModal.Toggle then
      ns.QuestModal.Toggle(q)
    else
      ns.Actions.OpenQuestInLog(q.questID, q)
    end
  end)

  rowPool[index] = row
  return row
end

Tracker.ApplyBlizzardTrackerState = ns.Actions.ApplyBlizzardTrackerState
Tracker.UpdateItemCooldowns = ns.Actions.UpdateItemCooldowns
Tracker.UpdateTimers = ns.Actions.UpdateQuestTimers

function Tracker.OnCombatStart()
  if ns.QuestModal and ns.QuestModal.UpdateCombatState then ns.QuestModal.UpdateCombatState() end
end

function Tracker.OnCombatEnd()
  if ns.QuestModal and ns.QuestModal.UpdateCombatState then ns.QuestModal.UpdateCombatState() end
  local needBlizz, needItems = ns.Actions.HasPendingCombatWork()
  if needBlizz then ns.Actions.ApplyBlizzardTrackerState() end
  if needItems and lastData then Tracker.Render(lastData) end
end

function Tracker.ApplyPosition()
  if not (rootFrame and ns.db) then
    return
  end
  rootFrame:ClearAllPoints()
  local pos = ns.db.position
  if type(pos) == "table" and pos.point and type(pos.x) == "number" and type(pos.y) == "number" then
    rootFrame:SetPoint(pos.point, UIParent, pos.relPoint or pos.point, pos.x, pos.y)
  else
    rootFrame:SetPoint("TOPRIGHT", UIParent, "TOPRIGHT", -60, -210)
  end
  if ns.Actions and ns.Actions.RepositionSecureItemButtons then
    ns.Actions.RepositionSecureItemButtons()
  end
end

function Tracker.EnsureFrame()
  if rootFrame then
    return rootFrame
  end

  rootFrame = CreateFrame("Frame", "LizQuestTrackerFrame", UIParent)
  rootFrame:SetFrameStrata("MEDIUM")
  rootFrame:SetClampedToScreen(true)
  rootFrame:SetMovable(true)
  rootFrame:SetSize(264, 120)

  local bodyBg = rootFrame:CreateTexture(nil, "BACKGROUND")
  bodyBg:SetAllPoints()
  rootFrame.bodyBg = bodyBg
  rootFrame.border = ns.Actions.MakeBorder(rootFrame)

  headerFrame = CreateFrame("Frame", nil, rootFrame)
  headerFrame:SetHeight(HEADER_HEIGHT)
  headerFrame:SetPoint("TOPLEFT", rootFrame, "TOPLEFT", 0, 0)
  headerFrame:SetPoint("TOPRIGHT", rootFrame, "TOPRIGHT", 0, 0)
  headerFrame:EnableMouse(true)
  headerFrame:RegisterForDrag("LeftButton")
  headerFrame:SetScript("OnDragStart", function()
    if ns.db and not ns.db.locked then
      if ns.Actions and ns.Actions.HideSecureItemButtonsTemporarily then
        ns.Actions.HideSecureItemButtonsTemporarily()
      end
      rootFrame:StartMoving()
    end
  end)
  headerFrame:SetScript("OnDragStop", function()
    rootFrame:StopMovingOrSizing()
    if ns.db and rootFrame.GetPoint then
      local point, _, relPoint, x, y = rootFrame:GetPoint(1)
      if point and type(x) == "number" and type(y) == "number" then
        ns.db.position = { point = point, relPoint = relPoint or point, x = math.floor(x + 0.5), y = math.floor(y + 0.5) }
      end
    end
    if ns.Actions and ns.Actions.RepositionSecureItemButtons then
      ns.Actions.RepositionSecureItemButtons()
    end
  end)

  headerBgTex = headerFrame:CreateTexture(nil, "BACKGROUND")
  headerBgTex:SetAllPoints()

  headerDividerTex = headerFrame:CreateTexture(nil, "ARTWORK")
  headerDividerTex:SetHeight(1)
  headerDividerTex:SetPoint("BOTTOMLEFT", headerFrame, "BOTTOMLEFT", 0, 0)
  headerDividerTex:SetPoint("BOTTOMRIGHT", headerFrame, "BOTTOMRIGHT", 0, 0)

  headerTitleFS = headerFrame:CreateFontString(nil, "OVERLAY")
  headerTitleFS:SetPoint("LEFT", headerFrame, "LEFT", 10, 0)
  headerTitleFS:SetJustifyH("LEFT")

  countBgTex = headerFrame:CreateTexture(nil, "ARTWORK")
  countBgTex:SetSize(22, 16)
  countBgTex:SetPoint("LEFT", headerTitleFS, "RIGHT", 6, 0)

  countFS = headerFrame:CreateFontString(nil, "OVERLAY")
  countFS:SetPoint("CENTER", countBgTex, "CENTER", 0, 0)
  setFont(countFS, 10, "")

  local collapseBtn
  collapseBtn, collapseFS = makeHeaderButton(headerFrame, 0.09, 13, function()
    if ns.db then
      ns.db.collapsed = not ns.db.collapsed
      Tracker.Render(lastData)
    end
  end, function()
    return (ns.db and ns.db.collapsed) and ns.L.TIP_EXPAND or ns.L.TIP_COLLAPSE
  end)
  collapseBtn:SetPoint("RIGHT", headerFrame, "RIGHT", -6, 0)

  local optionsBtn, oFS = makeHeaderButton(headerFrame, 0.06, 11, function()
    if ns.OpenOptions then
      ns.OpenOptions()
    end
  end, function()
    return ns.L.TIP_OPTIONS
  end)
  optionsBtn:SetPoint("RIGHT", collapseBtn, "LEFT", -4, 0)
  oFS:SetText("=")
  oFS:SetTextColor(0.84, 0.68, 0.32, 1)

  scrollFrame = CreateFrame("ScrollFrame", nil, rootFrame)
  scrollFrame:SetPoint("TOPLEFT", headerFrame, "BOTTOMLEFT", 0, -2)
  scrollFrame:SetPoint("BOTTOMRIGHT", rootFrame, "BOTTOMRIGHT", 0, 4)
  scrollFrame:EnableMouseWheel(true)
  scrollFrame:SetScript("OnMouseWheel", function(self, delta)
    if not (self.GetVerticalScroll and self.SetVerticalScroll and self.GetVerticalScrollRange) then
      return
    end
    local current = self:GetVerticalScroll() or 0
    local maxScroll = self:GetVerticalScrollRange() or 0
    self:SetVerticalScroll(math.max(0, math.min(maxScroll, current - delta * 24)))
    if ns.Actions and ns.Actions.RepositionSecureItemButtons then
      ns.Actions.RepositionSecureItemButtons()
    end
  end)

  contentFrame = CreateFrame("Frame", nil, scrollFrame)
  contentFrame:SetSize(264, 1)
  if scrollFrame.SetScrollChild then
    scrollFrame:SetScrollChild(contentFrame)
  end

  emptyFS = contentFrame:CreateFontString(nil, "OVERLAY")
  emptyFS:SetPoint("TOPLEFT", contentFrame, "TOPLEFT", ROW_PAD_X, -8)
  emptyFS:SetPoint("TOPRIGHT", contentFrame, "TOPRIGHT", -ROW_PAD_X, -8)
  emptyFS:SetJustifyH("LEFT")
  emptyFS:SetWordWrap(true)
  emptyFS:Hide()

  pinnedDividerFrame = CreateFrame("Frame", nil, contentFrame)
  pinnedDividerFrame:SetHeight(16)
  local pLeft = pinnedDividerFrame:CreateTexture(nil, "ARTWORK")
  pLeft:SetHeight(1)
  pLeft:SetColorTexture(1.0, 0.82, 0.35, 0.25)
  pLeft:SetPoint("LEFT", pinnedDividerFrame, "LEFT", 10, 0)
  local pLabel = pinnedDividerFrame:CreateFontString(nil, "OVERLAY")
  pLabel:SetPoint("CENTER", pinnedDividerFrame, "CENTER", 0, 0)
  setFont(pLabel, 9, "")
  pLabel:SetText(ns.L.PINNED_DIVIDER)
  pLabel:SetTextColor(0.78, 0.66, 0.37, 1)
  pLeft:SetPoint("RIGHT", pLabel, "LEFT", -6, 0)
  local pRight = pinnedDividerFrame:CreateTexture(nil, "ARTWORK")
  pRight:SetHeight(1)
  pRight:SetColorTexture(1.0, 0.82, 0.35, 0.25)
  pRight:SetPoint("LEFT", pLabel, "RIGHT", 6, 0)
  pRight:SetPoint("RIGHT", pinnedDividerFrame, "RIGHT", -10, 0)
  pinnedDividerFrame:Hide()

  ns.Actions.EnsureSecureItemPool()
  Tracker.ApplyPosition()
  return rootFrame
end

local function renderQuestGroup(quests, yOffset, width, fontSize, isTransparent, state)
  local titleSize = fontSize + 1
  local lineHeight = math.floor(fontSize * 1.42 + 0.5)
  local titleHeight = math.floor(titleSize * 1.42 + 0.5)

  for _, quest in ipairs(quests) do
    state.rowIdx = state.rowIdx + 1
    local row = getQuestRow(state.rowIdx)
    row.questData = quest
    row:ClearAllPoints()
    row:SetPoint("TOPLEFT", contentFrame, "TOPLEFT", 0, -yOffset)
    row:SetWidth(width)

    local badgeW = 0
    if quest.isComplete then
      row.completeBar:Show()
      row.badgeBg:SetSize(16, 16)
      row.badgeBg:SetColorTexture(1.0, 0.82, 0.35, 0.24)
      row.badgeBg:Show()
      setFont(row.badgeFS, math.max(10, fontSize - 1), "")
      row.badgeFS:SetText("?")
      row.badgeFS:SetTextColor(1.0, 0.82, 0.35, 1)
      row.badgeFS:Show()
      badgeW = 24
    else
      row.completeBar:Hide()
      if ns.db and ns.db.showOriginTags and quest.originTag then
        setFont(row.badgeFS, math.max(9, fontSize - 2), "")
        row.badgeFS:SetText(quest.originTag)
        local textW = (row.badgeFS.GetStringWidth and row.badgeFS:GetStringWidth()) or (#quest.originTag * 6)
        local pillW = math.max(26, math.floor(textW + 10))
        row.badgeBg:SetSize(pillW, 15)
        row.badgeBg:SetColorTexture(isTransparent and 0 or 1, isTransparent and 0 or 1, isTransparent and 0 or 1, isTransparent and 0.45 or 0.10)
        row.badgeBg:Show()
        row.badgeFS:SetTextColor(PALETTE.originText[1], PALETTE.originText[2], PALETTE.originText[3], 1)
        row.badgeFS:Show()
        badgeW = pillW + 8
      else
        row.badgeBg:Hide()
        row.badgeFS:Hide()
      end
    end

    local levelW, levelH = 0, 0
    local levelText = (not ns.db or ns.db.showQuestLevels ~= false)
      and ns.QuestDetails
      and ns.QuestDetails.FormatLevelText(quest.level, quest.isElite)
      or nil
    if levelText then
      local levelFontSize = math.max(9, fontSize - 2)
      setFont(row.levelFS, levelFontSize, "")
      row.levelFS:SetText(levelText)
      local textW = (row.levelFS.GetStringWidth and row.levelFS:GetStringWidth()) or (#levelText * 6)
      local pillW = math.max(20, math.floor(textW + 8))
      levelH = math.max(15, levelFontSize + 5)
      local lr, lg, lb = ns.QuestDetails.GetLevelColor(quest.level)
      row.levelBg:SetSize(pillW, levelH)
      row.levelBg:SetColorTexture(isTransparent and 0 or lr, isTransparent and 0 or lg, isTransparent and 0 or lb, isTransparent and 0.45 or 0.16)
      row.levelBg:Show()
      row.levelFS:SetTextColor(lr, lg, lb, 1)
      row.levelFS:Show()
      levelW = pillW + 6
    else
      row.levelBg:Hide()
      row.levelFS:Hide()
    end

    local titlePrefix = quest.isPinned and "* " or ""
    setFont(row.titleFS, titleSize, "")
    row.titleFS:ClearAllPoints()
    row.titleFS:SetPoint("TOPLEFT", row, "TOPLEFT", ROW_PAD_X + levelW, -2)
    row.titleFS:SetPoint("TOPRIGHT", row, "TOPRIGHT", -(ROW_PAD_X + badgeW), -2)
    if row.titleFS.SetWidth then
      row.titleFS:SetWidth(math.max(40, width - ROW_PAD_X * 2 - levelW - badgeW))
    end
    row.titleFS:SetText(titlePrefix .. (quest.title or ""))

    local tc = PALETTE.questTitle
    if quest.isFailed then
      tc = PALETTE.questFailed
    elseif quest.isComplete then
      tc = PALETTE.questComplete
    elseif quest.isPinned then
      tc = PALETTE.questPinned
    end
    row.titleFS:SetTextColor(tc[1], tc[2], tc[3], 1)

    local measuredTitleH = (row.titleFS.GetStringHeight and row.titleFS:GetStringHeight()) or 0
    local innerY = math.max(titleHeight, measuredTitleH, levelH) + 3

    if quest.timer then
      setFont(row.timerFS, fontSize, "")
      row.timerFS:ClearAllPoints()
      row.timerFS:SetPoint("TOPLEFT", row, "TOPLEFT", ROW_PAD_X + OBJ_INDENT, -innerY)
      row.timerFS:SetPoint("TOPRIGHT", row, "TOPRIGHT", -ROW_PAD_X, -innerY)
      local now = GetTime and GetTime() or 0
      local remaining = math.max(0, quest.timer.remaining - math.max(0, now - (quest.timer.sampledAt or now)))
      ns.Actions.ApplyTimerDisplay(row, remaining, quest.timer.totalTime, true)
      row.timerFS:Show()
      local th = (row.timerFS.GetStringHeight and row.timerFS:GetStringHeight()) or 0
      innerY = innerY + math.max(lineHeight, th) + 1
      state.timedRows[#state.timedRows + 1] = row
    else
      row.timerFS:Hide()
      row._lqTimerSec = nil
      row._lqTimerColor = nil
    end

    local objWidth = math.max(40, width - ROW_PAD_X * 2 - OBJ_INDENT)
    local lines = quest.isComplete and { { text = ns.L.READY_TO_TURN_IN, finished = true } } or quest.objectives
    for _, obj in ipairs(lines) do
      state.objIdx = state.objIdx + 1
      local ofs = getObjectiveFS(state.objIdx)
      setFont(ofs, fontSize, "")
      ofs:ClearAllPoints()
      ofs:SetPoint("TOPLEFT", row, "TOPLEFT", ROW_PAD_X + OBJ_INDENT, -innerY)
      ofs:SetPoint("TOPRIGHT", row, "TOPRIGHT", -ROW_PAD_X, -innerY)
      if ofs.SetWidth then
        ofs:SetWidth(objWidth)
      end
      if obj.finished then
        ofs:SetText("+ " .. obj.text)
        ofs:SetTextColor(PALETTE.objDone[1], PALETTE.objDone[2], PALETTE.objDone[3], 1)
      else
        ofs:SetText("- " .. obj.text)
        ofs:SetTextColor(PALETTE.objNormal[1], PALETTE.objNormal[2], PALETTE.objNormal[3], 1)
      end
      ofs:Show()
      local oh = (ofs.GetStringHeight and ofs:GetStringHeight()) or 0
      innerY = innerY + math.max(lineHeight, oh) + 1
    end

    local rowH = innerY + 4
    row:SetHeight(rowH)
    row:Show()

    if quest.specialItem and #state.itemBindings < ns.Actions.MAX_SECURE_ITEMS then
      state.itemBindings[#state.itemBindings + 1] = { row = row, item = quest.specialItem, yOffset = yOffset }
    end

    yOffset = yOffset + rowH + ROW_GAP
  end

  return yOffset
end

function Tracker.Render(data)
  lastData = data
  if not ns.db then
    return
  end
  local frame = Tracker.EnsureFrame()
  local db = ns.db

  if not data then
    frame:Hide()
    ns.Actions.SyncQuestTimers(frame, {})
    return
  end

  local totalCount = #data.activeQuests + #data.pinnedQuests
  if db.autoHideEmpty and totalCount == 0 then
    frame:Hide()
    ns.Actions.SyncQuestTimers(frame, {})
    ns.Actions.UpdateSecureItemButtons(frame, {}, scrollFrame)
    return
  end

  frame:Show()

  local width = db.width or 264
  local fontSize = db.fontSize or 12
  local opacity = db.bgOpacity or 0.55
  local isTransparent = opacity <= 0.01
  local theme = data.location.isDungeon and PALETTE.dungeon or PALETTE.open

  frame:SetWidth(width)
  contentFrame:SetWidth(width)

  if isTransparent then
    frame.bodyBg:SetColorTexture(0, 0, 0, 0)
    frame.border:SetColor(0, 0, 0, 0)
    headerBgTex:SetColorTexture(0, 0, 0, 0)
    headerDividerTex:SetColorTexture(theme.title[1], theme.title[2], theme.title[3], 0.55)
  else
    frame.bodyBg:SetColorTexture(PALETTE.bodyBg[1], PALETTE.bodyBg[2], PALETTE.bodyBg[3], opacity)
    frame.border:SetColor(theme.border[1], theme.border[2], theme.border[3], theme.border[4])
    headerBgTex:SetColorTexture(theme.headerBg[1], theme.headerBg[2], theme.headerBg[3], math.min(0.94, opacity + 0.30))
    headerDividerTex:SetColorTexture(theme.divider[1], theme.divider[2], theme.divider[3], theme.divider[4])
  end

  setFont(headerTitleFS, fontSize + 1, "")
  headerTitleFS:SetText(data.location.displayName or ns.L.UNKNOWN_ZONE)
  headerTitleFS:SetTextColor(theme.title[1], theme.title[2], theme.title[3], 1)

  countBgTex:SetColorTexture(theme.pillBg[1], theme.pillBg[2], theme.pillBg[3], theme.pillBg[4])
  countFS:SetText(tostring(totalCount))
  countFS:SetTextColor(theme.title[1], theme.title[2], theme.title[3], 1)
  collapseFS:SetText(db.collapsed and "+" or "-")

  if db.collapsed then
    scrollFrame:Hide()
    frame:SetHeight(HEADER_HEIGHT)
    ns.Actions.SyncQuestTimers(frame, {})
    ns.Actions.UpdateSecureItemButtons(frame, {}, scrollFrame)
    return
  end

  scrollFrame:Show()

  local state = { rowIdx = 0, objIdx = 0, itemBindings = {}, timedRows = {} }
  local yOffset = 6

  if totalCount == 0 then
    pinnedDividerFrame:Hide()
    setFont(emptyFS, math.max(10, fontSize - 1), "")
    emptyFS:SetText(string.format(ns.L.NO_ACTIVE_QUESTS, data.location.displayName or ns.L.UNKNOWN_ZONE))
    emptyFS:SetTextColor(PALETTE.muted[1], PALETTE.muted[2], PALETTE.muted[3], 1)
    emptyFS:Show()
    yOffset = 30
  else
    emptyFS:Hide()
    yOffset = renderQuestGroup(data.activeQuests, yOffset, width, fontSize, isTransparent, state)
    if #data.pinnedQuests > 0 then
      pinnedDividerFrame:ClearAllPoints()
      pinnedDividerFrame:SetPoint("TOPLEFT", contentFrame, "TOPLEFT", 0, -yOffset)
      pinnedDividerFrame:SetWidth(width)
      pinnedDividerFrame:Show()
      yOffset = renderQuestGroup(data.pinnedQuests, yOffset + 18, width, fontSize, isTransparent, state)
    else
      pinnedDividerFrame:Hide()
    end
  end

  for i = state.rowIdx + 1, #rowPool do
    rowPool[i]:Hide()
    rowPool[i].questData = nil
    rowPool[i].highlight:Hide()
    rowPool[i].levelBg:Hide()
    rowPool[i].levelFS:Hide()
    rowPool[i].timerFS:Hide()
    rowPool[i]._lqTimerSec = nil
    rowPool[i]._lqTimerColor = nil
  end
  for i = state.objIdx + 1, #objPool do
    objPool[i]:Hide()
  end

  ns.Actions.SyncQuestTimers(frame, state.timedRows)

  local bodyH = math.max(26, yOffset + 4)
  contentFrame:SetHeight(bodyH)
  frame:SetHeight(HEADER_HEIGHT + math.min(MAX_BODY_HEIGHT, bodyH) + 4)
  ns.Actions.UpdateSecureItemButtons(frame, state.itemBindings, scrollFrame)
  if ns.QuestModal and ns.QuestModal.RefreshIfOpen then
    ns.QuestModal.RefreshIfOpen()
  end
end

function Tracker.Rerender()
  if lastData then
    Tracker.Render(lastData)
  end
end

Tracker.FormatTimer = ns.Actions.FormatTimer
Tracker.PALETTE = PALETTE
ns.Tracker = Tracker
