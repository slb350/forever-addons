local _, ns = ...

local Actions = {}

local MAX_SECURE_ITEMS = 12
local itemButtons = {}
local lastItemParent = nil
local lastItemScrollFrame = nil
local lastItemBindings = nil
local hookedFrames = {}
local editModeHooked = false
local isApplyingBlizzard = false
local pendingBlizzardToggle = false
local pendingItemRefresh = false
local repositionScheduled = false
local activeTimedRows = {}
local timerRootFrame = nil
local timerAccum = 0
local timerRefreshPending = false

local TIMER_COLORS = {
  normal = { 0.60, 0.86, 1.00 },
  warn = { 1.00, 0.72, 0.25 },
  urgent = { 1.00, 0.35, 0.35 },
}

function Actions.FormatTimer(seconds)
  local s = math.max(0, math.ceil(seconds or 0))
  local hours = math.floor(s / 3600)
  local mins = math.floor((s % 3600) / 60)
  local secs = s % 60
  if hours > 0 then
    return string.format("%d:%02d:%02d", hours, mins, secs)
  end
  return string.format("%d:%02d", mins, secs)
end

function Actions.ApplyTimerDisplay(row, remaining, totalTime, force)
  local displaySec = math.max(0, math.ceil(remaining or 0))
  local colorKey = "normal"
  if remaining <= 30 then
    colorKey = "urgent"
  elseif remaining <= 120 or (totalTime and totalTime > 0 and (remaining / totalTime) <= 0.33) then
    colorKey = "warn"
  end

  if force or row._lqTimerSec ~= displaySec then
    row._lqTimerSec = displaySec
    row.timerFS:SetText(string.format(ns.L.TIME_LEFT, Actions.FormatTimer(displaySec)))
  end
  if force or row._lqTimerColor ~= colorKey then
    row._lqTimerColor = colorKey
    local c = TIMER_COLORS[colorKey]
    row.timerFS:SetTextColor(c[1], c[2], c[3], 1)
  end
end

local function onTimerUpdate(_, elapsed)
  timerAccum = timerAccum + (elapsed or 0)
  if timerAccum < 0.25 then
    return
  end
  timerAccum = 0
  Actions.UpdateQuestTimers()
end

function Actions.SyncQuestTimers(rootFrame, timedRows)
  timerRootFrame = rootFrame
  activeTimedRows = timedRows or {}
  timerRefreshPending = false
  if not rootFrame then
    return
  end
  if #activeTimedRows > 0 and rootFrame:IsShown() and not (ns.db and ns.db.collapsed) then
    rootFrame:SetScript("OnUpdate", onTimerUpdate)
  else
    rootFrame:SetScript("OnUpdate", nil)
    timerAccum = 0
  end
end

function Actions.UpdateQuestTimers()
  if #activeTimedRows == 0 then
    Actions.SyncQuestTimers(timerRootFrame, {})
    return
  end
  local now = GetTime and GetTime() or 0
  local freshTimers, hasFresh = {}, false
  if ns.Matcher and ns.Matcher.GetActiveTimerMap then
    freshTimers, hasFresh = ns.Matcher.GetActiveTimerMap()
  end

  local needRefresh = false
  for _, row in ipairs(activeTimedRows) do
    local q = row.questData
    local t = q and q.timer
    if t and row.timerFS then
      local remaining
      if hasFresh and freshTimers[q.questID] ~= nil then
        t.remaining = freshTimers[q.questID]
        t.sampledAt = now
        remaining = t.remaining
      elseif hasFresh and t.source == "timers" then
        remaining = 0
        needRefresh = true
      else
        local elapsedSinceSample = math.max(0, now - (t.sampledAt or now))
        remaining = math.max(0, t.remaining - elapsedSinceSample)
        if remaining <= 0 and elapsedSinceSample >= (t.remaining + 1) then
          needRefresh = true
        end
      end
      Actions.ApplyTimerDisplay(row, remaining, t.totalTime)
    end
  end

  if needRefresh and not timerRefreshPending then
    timerRefreshPending = true
    if ns.ScheduleRefresh then
      ns.ScheduleRefresh()
    end
  end
end

function Actions.MakeBorder(frame)
  local edges = {}
  local top = frame:CreateTexture(nil, "BORDER")
  top:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, 0)
  top:SetPoint("TOPRIGHT", frame, "TOPRIGHT", 0, 0)
  top:SetHeight(1)

  local bottom = frame:CreateTexture(nil, "BORDER")
  bottom:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", 0, 0)
  bottom:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", 0, 0)
  bottom:SetHeight(1)

  local left = frame:CreateTexture(nil, "BORDER")
  left:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, 0)
  left:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", 0, 0)
  left:SetWidth(1)

  local right = frame:CreateTexture(nil, "BORDER")
  right:SetPoint("TOPRIGHT", frame, "TOPRIGHT", 0, 0)
  right:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", 0, 0)
  right:SetWidth(1)

  function edges.SetColor(_, r, g, b, a)
    top:SetColorTexture(r, g, b, a)
    bottom:SetColorTexture(r, g, b, a)
    left:SetColorTexture(r, g, b, a)
    right:SetColorTexture(r, g, b, a)
  end

  return edges
end

function Actions.OpenQuestInLog(questID, questData)
  if not questID then
    return
  end
  if InCombatLockdown and InCombatLockdown() then
    if ns.QuestModal and ns.QuestModal.Show then
      ns.QuestModal.Show(questData or questID)
    else
      print(ns.L.MSG_COMBAT_QUEST_LOG)
    end
    return
  end
  if QuestMapFrame_OpenToQuestDetails then
    QuestMapFrame_OpenToQuestDetails(questID)
    return
  end
  if C_QuestLog and C_QuestLog.SetSelectedQuest then
    C_QuestLog.SetSelectedQuest(questID)
  end
  if ToggleQuestLog then
    ToggleQuestLog()
  end
end

function Actions.LinkQuestInChat(quest)
  local link = GetQuestLink and GetQuestLink(quest.questID) or nil
  if not link then
    link = string.format("|cffffff00|Hquest:%d:%d|h[%s]|h|r", quest.questID, quest.level or 0, quest.title or "")
  end
  if ChatFrameUtil and ChatFrameUtil.InsertLink then
    ChatFrameUtil.InsertLink(link)
  elseif ChatEdit_InsertLink then
    ChatEdit_InsertLink(link)
  end
end

function Actions.OpenQuestContextMenu(owner, quest)
  if not (MenuUtil and MenuUtil.CreateContextMenu and quest) then
    return
  end
  local L = ns.L
  local qid = quest.questID
  local superID = C_SuperTrack and C_SuperTrack.GetSuperTrackedQuestID and C_SuperTrack.GetSuperTrackedQuestID() or nil
  local isPinned = ns.db and ns.db.pinnedQuests and ns.db.pinnedQuests[qid] == true or false

  MenuUtil.CreateContextMenu(owner, function(_, rootDescription)
    rootDescription:CreateTitle(quest.title or "")
    if ns.QuestModal and ns.QuestModal.Show then
      rootDescription:CreateButton(L.MENU_QUEST_INFO, function()
        ns.QuestModal.Show(quest)
      end)
    end
    rootDescription:CreateButton(L.MENU_OPEN_LOG, function()
      Actions.OpenQuestInLog(qid, quest)
    end)

    if C_SuperTrack and C_SuperTrack.SetSuperTrackedQuestID then
      local superLabel = (superID == qid) and L.MENU_STOP_SUPER_TRACK or L.MENU_SUPER_TRACK
      rootDescription:CreateButton(superLabel, function()
        C_SuperTrack.SetSuperTrackedQuestID((superID == qid) and 0 or qid)
      end)
    end

    rootDescription:CreateButton(isPinned and L.MENU_UNPIN or L.MENU_PIN, function()
      if ns.TogglePinQuest then
        ns.TogglePinQuest(qid)
      end
    end)

    if C_QuestLog and C_QuestLog.IsPushableQuest and C_QuestLog.IsPushableQuest(qid) and IsInGroup and IsInGroup() then
      rootDescription:CreateButton(L.MENU_SHARE, function()
        if C_QuestLog.SetSelectedQuest then
          C_QuestLog.SetSelectedQuest(qid)
        end
        if QuestLogPushQuest then
          QuestLogPushQuest()
        end
      end)
    end

    if C_QuestLog and C_QuestLog.CanAbandonQuest and C_QuestLog.CanAbandonQuest(qid) then
      if rootDescription.CreateDivider then
        rootDescription:CreateDivider()
      end
      rootDescription:CreateButton("|cffff6666" .. L.MENU_ABANDON .. "|r", function()
        if C_QuestLog.SetSelectedQuest then
          C_QuestLog.SetSelectedQuest(qid)
        end
        if C_QuestLog.SetAbandonQuest then
          C_QuestLog.SetAbandonQuest()
        end
        if StaticPopup_Show then
          StaticPopup_Show("ABANDON_QUEST", quest.title or "")
        end
      end)
    end
  end)
end

local function resolveSecureItemValue(link)
  if type(link) == "string" then
    local itemID = link:match("item:(%d+)")
    if itemID then
      return "item:" .. itemID
    end
  end
  return link
end

local function computeItemButtonCoords(binding, parentFrame, scrollFrame)
  local row = binding and binding.row or nil
  local left = row and row.GetLeft and row:GetLeft() or nil
  local top = row and row.GetTop and row:GetTop() or nil

  if not left then
    left = (scrollFrame and scrollFrame.GetLeft and scrollFrame:GetLeft())
      or (parentFrame and parentFrame.GetLeft and parentFrame:GetLeft())
      or nil
  end
  if not top and scrollFrame and scrollFrame.GetTop then
    local sTop = scrollFrame:GetTop()
    if type(sTop) == "number" then
      local scrollOffset = scrollFrame.GetVerticalScroll and scrollFrame:GetVerticalScroll() or 0
      top = sTop - (binding.yOffset or 0) + scrollOffset
    end
  end

  if type(left) ~= "number" or type(top) ~= "number" then
    return nil, nil, false
  end

  if scrollFrame and scrollFrame.GetTop and scrollFrame.GetBottom then
    local sTop = scrollFrame:GetTop()
    local sBottom = scrollFrame:GetBottom()
    if type(sTop) == "number" and type(sBottom) == "number" and sTop > sBottom then
      if top > (sTop + 4) or (top - 28) < (sBottom - 4) then
        return left, top, true
      end
    end
  end

  return left, top, false
end

function Actions.EnsureSecureItemPool()
  if #itemButtons > 0 or (InCombatLockdown and InCombatLockdown()) then
    return
  end
  for i = 1, MAX_SECURE_ITEMS do
    -- Parent to UIParent (never LizQuestTrackerFrame) so protected buttons cannot
    -- impose combat lockdown on the tracker frame or quest rows.
    local btn = CreateFrame("Button", "LizQuestItemButton" .. i, UIParent, "SecureActionButtonTemplate")
    btn:SetFrameStrata("MEDIUM")
    btn:SetSize(28, 28)
    btn:RegisterForClicks("AnyUp")
    btn:Hide()

    local bg = btn:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints()
    bg:SetColorTexture(0.07, 0.09, 0.11, 0.95)

    local icon = btn:CreateTexture(nil, "ARTWORK")
    icon:SetPoint("TOPLEFT", btn, "TOPLEFT", 2, -2)
    icon:SetPoint("BOTTOMRIGHT", btn, "BOTTOMRIGHT", -2, 2)
    icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    btn.icon = icon

    btn.border = Actions.MakeBorder(btn)
    btn.border:SetColor(0.85, 0.68, 0.31, 0.92)

    local cd = CreateFrame("Cooldown", nil, btn, "CooldownFrameTemplate")
    cd:SetPoint("TOPLEFT", btn, "TOPLEFT", 2, -2)
    cd:SetPoint("BOTTOMRIGHT", btn, "BOTTOMRIGHT", -2, 2)
    btn.cooldown = cd

    btn:SetScript("OnEnter", function(self)
      if not GameTooltip then
        return
      end
      GameTooltip:SetOwner(self, "ANCHOR_LEFT")
      if self.questLogIndex and GameTooltip.SetQuestLogSpecialItem then
        GameTooltip:SetQuestLogSpecialItem(self.questLogIndex)
      elseif self.itemLink and GameTooltip.SetHyperlink then
        GameTooltip:SetHyperlink(self.itemLink)
      end
      GameTooltip:Show()
    end)
    btn:SetScript("OnLeave", function()
      if GameTooltip then
        GameTooltip:Hide()
      end
    end)

    itemButtons[i] = btn
  end
end

local function clearItemButton(btn)
  btn.questLogIndex = nil
  btn.itemLink = nil
  btn:SetAttribute("type", nil)
  btn:SetAttribute("item", nil)
  btn:Hide()
end

function Actions.HideSecureItemButtonsTemporarily()
  if InCombatLockdown and InCombatLockdown() then
    return
  end
  for _, btn in ipairs(itemButtons) do
    btn:Hide()
  end
end

function Actions.UpdateSecureItemButtons(parentFrame, itemBindings, scrollFrame)
  lastItemParent = parentFrame or lastItemParent
  lastItemScrollFrame = scrollFrame or lastItemScrollFrame
  lastItemBindings = itemBindings or {}

  if InCombatLockdown and InCombatLockdown() then
    pendingItemRefresh = true
    return
  end
  pendingItemRefresh = false
  Actions.EnsureSecureItemPool()

  local trackerVisible = (not lastItemParent) or (lastItemParent:IsShown() and not (ns.db and ns.db.collapsed))
  local showItems = trackerVisible and ns.db and ns.db.showQuestItems == true
  local needsDeferredLayout = false

  for i = 1, #itemButtons do
    local btn = itemButtons[i]
    local binding = showItems and lastItemBindings[i] or nil
    if binding and binding.item and binding.row then
      local left, top, clipped = computeItemButtonCoords(binding, lastItemParent, lastItemScrollFrame)
      if clipped then
        clearItemButton(btn)
      elseif left and top then
        btn.questLogIndex = binding.item.questLogIndex
        btn.itemLink = binding.item.link
        btn:SetAttribute("type", "item")
        btn:SetAttribute("item", resolveSecureItemValue(binding.item.link))
        if binding.item.icon then
          btn.icon:SetTexture(binding.item.icon)
        end
        btn:ClearAllPoints()
        btn:SetPoint("TOPRIGHT", UIParent, "BOTTOMLEFT", math.floor(left - 6 + 0.5), math.floor(top - 1 + 0.5))
        btn:Show()
        if GetQuestLogSpecialItemCooldown and CooldownFrame_Set and binding.item.questLogIndex then
          local start, duration, enable = GetQuestLogSpecialItemCooldown(binding.item.questLogIndex)
          CooldownFrame_Set(btn.cooldown, start or 0, duration or 0, enable)
        end
      else
        needsDeferredLayout = true
        btn:Hide()
      end
    else
      clearItemButton(btn)
    end
  end

  if needsDeferredLayout and not repositionScheduled and C_Timer and C_Timer.After then
    repositionScheduled = true
    C_Timer.After(0, function()
      repositionScheduled = false
      Actions.RepositionSecureItemButtons()
    end)
  end
end

function Actions.RepositionSecureItemButtons()
  if InCombatLockdown and InCombatLockdown() then
    pendingItemRefresh = true
    return
  end
  if lastItemBindings then
    Actions.UpdateSecureItemButtons(lastItemParent, lastItemBindings, lastItemScrollFrame)
  end
end

function Actions.UpdateItemCooldowns()
  if not (GetQuestLogSpecialItemCooldown and CooldownFrame_Set) then
    return
  end
  for _, btn in ipairs(itemButtons) do
    if btn:IsShown() and btn.questLogIndex then
      local start, duration, enable = GetQuestLogSpecialItemCooldown(btn.questLogIndex)
      CooldownFrame_Set(btn.cooldown, start or 0, duration or 0, enable)
    end
  end
end

local function isEditModeActive()
  return EditModeManagerFrame
    and EditModeManagerFrame.IsEditModeActive
    and EditModeManagerFrame:IsEditModeActive() == true
end

local function getBlizzardTrackers()
  local list = {}
  local seen = {}
  local function add(frame)
    if frame and not seen[frame] then
      seen[frame] = true
      list[#list + 1] = frame
    end
  end

  add(ObjectiveTrackerFrame)
  if ObjectiveTrackerManager and type(ObjectiveTrackerManager.containers) == "table" then
    for container in pairs(ObjectiveTrackerManager.containers) do
      if type(container) == "table" then
        add(container)
      end
    end
  end
  add(WatchFrame)
  add(QuestWatchFrame)
  if QuestTimerFrame then
    local p = QuestTimerFrame.GetParent and QuestTimerFrame:GetParent() or nil
    if p ~= ObjectiveTrackerFrame then
      add(QuestTimerFrame)
    end
  end
  return list
end

local function enforceFrameState(tracker)
  if not tracker or isApplyingBlizzard then
    return
  end
  if InCombatLockdown and InCombatLockdown() then
    pendingBlizzardToggle = true
    return
  end

  local shouldHide = (ns.db and ns.db.replaceDefault == true) and not isEditModeActive()
  local targetAlpha = shouldHide and 0 or 1

  -- Never call SetParent, Hide, Show, or Update on ObjectiveTrackerFrame: it is a
  -- managed EditMode frame whose visibility/layout changes trigger ManageFramePositions()
  -- and taint UIParentRightManagedFrameContainer. Alpha-only suppression keeps it
  -- invisible without tainting layout or managed frames.
  isApplyingBlizzard = true
  if tracker.SetAlpha and ((not tracker.GetAlpha) or tracker:GetAlpha() ~= targetAlpha) then
    tracker:SetAlpha(targetAlpha)
  end
  if tracker.Header and tracker.Header.MinimizeButton and tracker.Header.MinimizeButton.EnableMouse then
    tracker.Header.MinimizeButton:EnableMouse(not shouldHide)
  end
  isApplyingBlizzard = false
end

local function hookBlizzardTracker(tracker)
  if hookedFrames[tracker] then
    return
  end
  hookedFrames[tracker] = true

  if hooksecurefunc and tracker.SetAlpha then
    hooksecurefunc(tracker, "SetAlpha", function(self, alpha)
      if isApplyingBlizzard then
        return
      end
      if ns.db and ns.db.replaceDefault and not isEditModeActive() and alpha and alpha > 0 then
        if InCombatLockdown and InCombatLockdown() then
          pendingBlizzardToggle = true
          return
        end
        isApplyingBlizzard = true
        self:SetAlpha(0)
        isApplyingBlizzard = false
      end
    end)
  end
end

function Actions.ApplyBlizzardTrackerState()
  if not editModeHooked then
    if EditModeManagerFrame and EditModeManagerFrame.HookScript then
      editModeHooked = true
      EditModeManagerFrame:HookScript("OnShow", function()
        if ns.db and ns.db.replaceDefault then
          Actions.ApplyBlizzardTrackerState()
        end
      end)
      EditModeManagerFrame:HookScript("OnHide", function()
        if ns.db and ns.db.replaceDefault then
          Actions.ApplyBlizzardTrackerState()
        end
      end)
    elseif EventRegistry and EventRegistry.RegisterCallback then
      editModeHooked = true
      EventRegistry:RegisterCallback("EditMode.Enter", function()
        if ns.db and ns.db.replaceDefault then
          Actions.ApplyBlizzardTrackerState()
        end
      end)
      EventRegistry:RegisterCallback("EditMode.Exit", function()
        if ns.db and ns.db.replaceDefault then
          Actions.ApplyBlizzardTrackerState()
        end
      end)
    end
  end

  if InCombatLockdown and InCombatLockdown() then
    pendingBlizzardToggle = true
    return
  end
  pendingBlizzardToggle = false

  for _, tracker in ipairs(getBlizzardTrackers()) do
    hookBlizzardTracker(tracker)
    enforceFrameState(tracker)
  end
end

function Actions.HasPendingCombatWork()
  return pendingBlizzardToggle, pendingItemRefresh
end

Actions.MAX_SECURE_ITEMS = MAX_SECURE_ITEMS
ns.Actions = Actions
