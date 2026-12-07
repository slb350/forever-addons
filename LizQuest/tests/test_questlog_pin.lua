-- Unit tests for pinning/unpinning quests from Blizzard's default Quest Log.

local function setupDefaultQuestLog()
  mock.realZoneText = "Elwynn Forest"
  mock.zoneText = "Elwynn Forest"
  mock.playerMapID = 1429

  mock.questLog = {
    { isHeader = true, title = "Elwynn Forest" },
    { isHeader = false, questLogIndex = 2, questID = 7, title = "Kobold Camp Cleanup", level = 3 },
    { isHeader = true, title = "Westfall" },
    { isHeader = false, questLogIndex = 4, questID = 12, title = "The People's Militia", level = 12 },
    { isHeader = false, questLogIndex = 5, questID = 166, title = "The Defias Brotherhood", level = 18 },
  }
  for _, q in ipairs(mock.questLog) do
    if not q.isHeader then
      mock.onQuest[q.questID] = true
      mock.titles[q.questID] = q.title
    end
  end
  mock.objectives[7] = { { text = "Kobold Vermin slain: 2/10", finished = false } }
  mock.objectives[12] = { { text = "Defias Trapper slain: 0/15", finished = false } }
  mock.objectives[166] = { { text = "Head of VanCleef: 0/1", finished = false } }

  local sounds = {}
  mock.playedSounds = sounds
  _G.SOUNDKIT = {
    IG_MAINMENU_OPTION_CHECKBOX_ON = 856,
    IG_MAINMENU_OPTION_CHECKBOX_OFF = 857,
  }
  _G.PlaySound = function(kit)
    sounds[#sounds + 1] = kit
  end

  local activeTitleFrames = {}
  local layoutCalls = 0
  mock.questLogLayoutCalls = function()
    return layoutCalls
  end

  local scrollFrame = _G.CreateFrame("ScrollFrame", "QuestScrollFrame", _G.UIParent)
  scrollFrame.Contents = _G.CreateFrame("Frame", nil, scrollFrame)
  function scrollFrame.Contents.Layout()
    layoutCalls = layoutCalls + 1
  end
  scrollFrame.titleFramePool = {
    EnumerateActive = function()
      local i = 0
      return function()
        i = i + 1
        return activeTitleFrames[i]
      end
    end,
  }

  local function makeTitleButton(questID, opts)
    opts = opts or {}
    local btn = _G.CreateFrame("Button", nil, scrollFrame.Contents)
    btn.questID = questID
    btn:SetHeight(24)
    btn.Checkbox = _G.CreateFrame("Frame", nil, btn)
    btn.Checkbox:SetFrameLevel(4)
    btn.TagTexture = btn:CreateTexture()
    btn.TagTexture:Hide()
    btn.StorylineTexture = btn:CreateTexture()
    btn.StorylineTexture:Hide()
    btn.TagText = btn:CreateFontString()
    if opts.tagText then
      btn.TagText:SetText(opts.tagText)
      btn.TagText:Show()
    else
      btn.TagText:Hide()
    end
    btn.Text = btn:CreateFontString()
    btn.Text:SetText(mock.titles[questID] or "")
    if opts.wrapOnReanchor then
      local origSetPoint = btn.Text.SetPoint
      btn.Text.mockHeight = 14
      function btn.Text:SetPoint(...)
        origSetPoint(self, ...)
        self.mockHeight = 28
      end
    end
    return btn
  end

  local titleByID = {}
  mock.questLogTitleButtons = titleByID

  _G.QuestLogQuests_Update = function()
    activeTitleFrames = {}
    for k in pairs(titleByID) do
      titleByID[k] = nil
    end
    for _, q in ipairs(mock.questLog) do
      if not q.isHeader then
        local opts = {}
        if q.questID == 166 then
          opts.tagText = "(Dungeon)"
        elseif q.questID == 12 then
          opts.wrapOnReanchor = true
        end
        local b = makeTitleButton(q.questID, opts)
        activeTitleFrames[#activeTitleFrames + 1] = b
        titleByID[q.questID] = b
      end
    end
  end

  local qmf = _G.CreateFrame("Frame", "QuestMapFrame", _G.UIParent)
  qmf.DetailsFrame = _G.CreateFrame("Frame", nil, qmf)
  qmf.DetailsFrame.BackFrame = _G.CreateFrame("Frame", nil, qmf.DetailsFrame)
  qmf.DetailsFrame.BackFrame.BackButton = _G.CreateFrame("Button", nil, qmf.DetailsFrame.BackFrame)
  qmf.DetailsFrame.BackFrame.AccountCompletedNotice = _G.CreateFrame("Frame", nil, qmf.DetailsFrame.BackFrame)
  qmf.DetailsFrame.BackFrame.AccountCompletedNotice:Hide()
  qmf.DetailsFrame:Hide()

  _G.QuestMapFrame_ShowQuestDetails = function(questID)
    _G.C_QuestLog.SetSelectedQuest(questID)
    qmf.DetailsFrame.questID = questID
    qmf.DetailsFrame:Show()
    _G.QuestMapFrame_UpdateQuestDetailsButtons()
  end

  _G.QuestMapFrame_UpdateQuestDetailsButtons = function() end

  local popup = _G.CreateFrame("Frame", "QuestLogPopupDetailFrame", _G.UIParent)
  popup.ShowMapButton = _G.CreateFrame("Button", nil, popup)
  popup:Hide()
  function popup:ShowQuest(questID)
    self.questID = questID
    _G.C_QuestLog.SetSelectedQuest(questID)
    self:Show()
    _G.QuestMapFrame_UpdateQuestDetailsButtons()
  end
end

local function findMenuButton(text)
  for _, item in ipairs(mock.lastMenu or {}) do
    if item.kind == "button" and item.text == text then
      return item
    end
  end
  return nil
end

test("right-clicking a quest in default Quest Log pins and unpins out-of-zone quest, ignoring waypoints", function()
  local ns = freshAddon(setupDefaultQuestLog)
  _G.QuestLogQuests_Update()

  -- Initially quest 12 (Westfall) is NOT pinned and NOT watched while player is in Elwynn Forest
  falsy(ns.db.pinnedQuests[12], "quest 12 not pinned initially")
  falsy(mock.watchedSet[12], "quest 12 not watched initially")
  truthy(mock.watchedSet[7], "active Elwynn quest 7 is watched")

  -- Open Blizzard's quest row context menu for out-of-zone quest 12
  local row12 = mock.questLogTitleButtons[12]
  _G.MenuUtil.CreateContextMenu(row12, function(_, rootDescription)
    rootDescription:SetTag("MENU_QUEST_MAP_LOG_TITLE")
    rootDescription:CreateButton("Track", function() end)
  end)

  local pinEntry = findMenuButton(ns.L.QUESTLOG_MENU_PIN)
  truthy(pinEntry, "context menu contains Pin in LizQuest button")
  pinEntry.fn()

  truthy(ns.db.pinnedQuests[12], "clicking menu entry pins quest 12")
  truthy(mock.watchedSet[12], "pinned quest 12 is now watched")

  -- Re-opening context menu now offers Unpin from LizQuest
  _G.MenuUtil.CreateContextMenu(row12, function(_, rootDescription)
    rootDescription:SetTag("MENU_QUEST_MAP_LOG_TITLE")
    rootDescription:CreateButton("Untrack", function() end)
  end)
  local unpinEntry = findMenuButton(ns.L.QUESTLOG_MENU_UNPIN)
  truthy(unpinEntry, "context menu switches to Unpin from LizQuest")
  unpinEntry.fn()

  falsy(ns.db.pinnedQuests[12], "clicking Unpin removes pin")
  falsy(mock.watchedSet[12], "unpinned out-of-zone quest is untracked")

  -- Waypoint menu shares MENU_QUEST_MAP_LOG_TITLE tag without questID; must not add pin option
  local fakeWaypoint = _G.CreateFrame("Button", nil, _G.UIParent)
  _G.MenuUtil.CreateContextMenu(fakeWaypoint, function(_, rootDescription)
    rootDescription:SetTag("MENU_QUEST_MAP_LOG_TITLE")
    rootDescription:CreateButton("Remove", function() end)
  end)
  falsy(findMenuButton(ns.L.QUESTLOG_MENU_PIN), "waypoint context menu has no LizQuest pin button")
  falsy(findMenuButton(ns.L.QUESTLOG_MENU_UNPIN), "waypoint context menu has no LizQuest unpin button")
end)

test("default Quest Log list rows show 1-click pin buttons, adjust height on wrap, and stay synced", function()
  local ns = freshAddon(setupDefaultQuestLog)
  _G.QuestLogQuests_Update()

  local row12 = mock.questLogTitleButtons[12]
  local row166 = mock.questLogTitleButtons[166]
  local pin12 = ns.QuestLogHook.GetRowPinButton(row12)
  local pin166 = ns.QuestLogHook.GetRowPinButton(row166)

  truthy(pin12 and pin12:IsShown(), "row 12 has visible pin button")
  truthy(pin166 and pin166:IsShown(), "row 166 has visible pin button")
  eq(pin12.frameLevel, 6, "pin button renders above Checkbox hit rect")
  eq(pin12.icon.atlas, "Waypoint-MapPin-Untracked", "unpinned row uses untracked pin atlas")
  eq(pin12.icon.desaturated, true, "unpinned row pin is desaturated")

  -- Row 166 has (Dungeon) TagText: TagText re-anchored left of pin button so they never overlap
  eq(row166.TagText.point[2], pin166, "TagText anchored to pin button LEFT")
  -- Row 12 wrapped when narrowed: height increased by 14px and Contents:Layout() ran
  eq(row12:GetHeight(), 38, "wrapped title row height expanded cleanly")
  truthy(mock.questLogLayoutCalls() >= 1, "VerticalLayoutFrame relaid out after wrap")

  -- Clicking row 12 pin button pins quest 12 and updates icon + tooltip
  pin12.scripts.OnEnter(pin12)
  eq(mock.lastTooltipLines[2], ns.L.TIP_QUESTLOG_PIN, "hover tooltip prompts to pin")
  pin12.scripts.OnClick(pin12, "LeftButton")

  truthy(ns.db.pinnedQuests[12], "row pin click pins quest 12")
  eq(pin12.icon.atlas, "Waypoint-MapPin-Tracked", "pinned row switches to tracked pin atlas")
  eq(pin12.icon.desaturated, false, "pinned row pin is full color")
  eq(mock.lastTooltipLines[2], ns.L.TIP_QUESTLOG_UNPIN, "tooltip updates live after click")

  -- Clearing pins via /lq unpinall updates the row pin icon back to unpinned
  ns.ClearPinnedQuests()
  eq(pin12.icon.atlas, "Waypoint-MapPin-Untracked", "clearing pins resets Quest Log row pin icon")
  eq(pin12.icon.desaturated, true, "clearing pins desaturates row pin icon")
end)

test("default Quest Log DetailsFrame and PopupDetailFrame show synced Pin Quest buttons", function()
  local ns = freshAddon(setupDefaultQuestLog)

  -- Open out-of-zone quest 166 in QuestMapFrame.DetailsFrame
  _G.QuestMapFrame_ShowQuestDetails(166)
  local detailsBtn = mock.namedFrames["LizQuestLogDetailsPinButton"]
  truthy(detailsBtn and detailsBtn:IsShown(), "details Pin button shown")
  eq(detailsBtn:GetText(), ns.L.QUESTLOG_BTN_PIN, "details button says Pin Quest")

  -- Clicking details button pins quest 166 and flips label to Unpin Quest
  detailsBtn.scripts.OnClick(detailsBtn, "LeftButton")
  truthy(ns.db.pinnedQuests[166], "details button pins quest 166")
  eq(detailsBtn:GetText(), ns.L.QUESTLOG_BTN_UNPIN, "details button updates to Unpin Quest")

  -- If AccountCompletedNotice is shown, button anchors right of BackButton to avoid overlap
  _G.QuestMapFrame.DetailsFrame.BackFrame.AccountCompletedNotice:Show()
  _G.QuestMapFrame_UpdateQuestDetailsButtons()
  eq(detailsBtn.point[2], _G.QuestMapFrame.DetailsFrame.BackFrame.BackButton, "shifts beside BackButton when notice shown")

  -- Popup detail frame also shows Unpin Quest for quest 166, and toggles cleanly
  _G.QuestLogPopupDetailFrame:ShowQuest(166)
  local popupBtn = mock.namedFrames["LizQuestPopupDetailsPinButton"]
  truthy(popupBtn and popupBtn:IsShown(), "popup Pin button shown")
  eq(popupBtn:GetText(), ns.L.QUESTLOG_BTN_UNPIN, "popup button reflects pinned state")

  -- Popup context menu also includes Unpin from LizQuest
  _G.MenuUtil.CreateContextMenu(_G.QuestLogPopupDetailFrame, function(_, rootDescription)
    rootDescription:SetTag("MENU_QUEST_LOG_POPUP_DETAIL_FRAME")
    rootDescription:CreateButton("Untrack", function() end)
  end)
  truthy(findMenuButton(ns.L.QUESTLOG_MENU_UNPIN), "popup context menu shows Unpin from LizQuest")

  -- Clicking popup button unpins quest 166 and updates both popup and details buttons
  popupBtn.scripts.OnClick(popupBtn, "LeftButton")
  falsy(ns.db.pinnedQuests[166], "popup button unpins quest 166")
  eq(popupBtn:GetText(), ns.L.QUESTLOG_BTN_PIN, "popup button returns to Pin Quest")
  eq(detailsBtn:GetText(), ns.L.QUESTLOG_BTN_PIN, "details button stays in sync")

  -- Pinning works safely even if Quest Log was open when entering combat
  mock.inCombat = true
  detailsBtn.scripts.OnClick(detailsBtn, "LeftButton")
  truthy(ns.db.pinnedQuests[166], "can pin from Quest Log during combat without error")
  eq(detailsBtn:GetText(), ns.L.QUESTLOG_BTN_UNPIN, "button label updates during combat")
end)
