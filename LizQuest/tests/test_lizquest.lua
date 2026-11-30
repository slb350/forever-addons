-- Unit tests for LizQuest.

local function seedWestfallQuestLog()
  mock.questLog = {
    { isHeader = true, title = "Westfall" },
    { isHeader = false, questLogIndex = 2, questID = 22, title = "Goretusk Liver Pie", level = 12 },
    { isHeader = false, questLogIndex = 3, questID = 102, title = "Patrolling Westfall", level = 13 },
    { isHeader = false, questLogIndex = 4, questID = 166, title = "The Defias Brotherhood", level = 22 },
    { isHeader = true, title = "Elwynn Forest" },
    { isHeader = false, questLogIndex = 6, questID = 12, title = "The People's Militia", level = 12 },
    { isHeader = false, questLogIndex = 7, questID = 85, title = "Lost Necklace", level = 6 },
    { isHeader = true, title = "Stormwind City" },
    { isHeader = false, questLogIndex = 9, questID = 167, title = "Oh Brother. . .", level = 20 },
    { isHeader = true, title = "The Deadmines" },
    { isHeader = false, questLogIndex = 11, questID = 2040, title = "Underground Assault", level = 20 },
  }
  for _, q in ipairs(mock.questLog) do
    if not q.isHeader then
      mock.onQuest[q.questID] = true
      mock.titles[q.questID] = q.title
    end
  end
  mock.objectives[22] = {
    { text = "Goretusk Liver: 5/8", finished = false },
    { text = "Salma Saldean's Spice: 1/1", finished = true },
  }
  mock.objectives[12] = {
    { text = "Defias Trapper slain: 9/15", finished = false },
  }
  mock.objectives[166] = {
    { text = "Head of VanCleef: 0/1", finished = false },
  }
  mock.objectives[167] = {
    { text = "Wilder Thistlenettle's Badge: 0/1", finished = false },
  }
  mock.objectives[2040] = {
    { text = "Gnoam Sprecklesprocket's Tool: 0/1", finished = false },
  }
  mock.completed[102] = true
  -- Quest 12 is under Elwynn Forest header, but has an active POI in Westfall (1436)
  mock.mapPOIs[1436] = {
    { questID = 22, mapID = 1436 },
    { questID = 12, mapID = 1436 },
  }
end

test("open world matches in-zone header and cross-zone POIs only", function()
  local ns = freshAddon(seedWestfallQuestLog)
  local data = ns.Matcher.CollectQuests(ns.db.pinnedQuests)

  eq(data.location.displayName, "Westfall", "zone display name")
  falsy(data.location.isDungeon, "not dungeon")
  eq(#data.activeQuests, 4, "3 Westfall header quests + 1 cross-zone POI quest")

  truthy(data.allMatchedIDs[22], "Westfall quest 22 matched")
  truthy(data.allMatchedIDs[102], "Westfall quest 102 matched")
  truthy(data.allMatchedIDs[166], "Westfall quest 166 matched")
  truthy(data.allMatchedIDs[12], "Elwynn quest with Westfall POI matched")
  falsy(data.allMatchedIDs[85], "Elwynn quest without Westfall POI excluded")
  falsy(data.allMatchedIDs[167], "Stormwind quest excluded in Westfall")
  falsy(data.allMatchedIDs[2040], "Deadmines quest excluded in Westfall")

  -- Cross-zone quest carries shortened origin tag
  local q12 = nil
  for _, q in ipairs(data.activeQuests) do
    if q.questID == 12 then
      q12 = q
    end
  end
  truthy(q12, "found quest 12")
  eq(q12.originTag, "Elwynn", "shortened origin tag")
  eq(q12.matchReason, "map_poi", "matched via map POI")
end)

test("micro-map cave falls back to parent zone map and quests", function()
  local ns = freshAddon(function()
    seedWestfallQuestLog()
    mock.playerMapID = 9001 -- Jangolode Mine (Micro map inside Westfall 1436)
    mock.realZoneText = "Westfall"
  end)

  local data = ns.Matcher.CollectQuests(ns.db.pinnedQuests)
  eq(data.location.displayName, "Westfall", "uses parent zone display name")
  truthy(data.allMatchedIDs[22], "Westfall quest stays active inside cave")
  truthy(data.allMatchedIDs[12], "cross-zone Westfall POI stays active inside cave")
end)

test("dungeon matches header quests and cross-zone Vanilla dungeon table quests", function()
  local ns = freshAddon(function()
    seedWestfallQuestLog()
    mock.inInstance = true
    mock.instanceType = "party"
    mock.instanceID = 36
    mock.instanceName = "The Deadmines"
    mock.realZoneText = "The Deadmines"
    mock.playerMapID = nil -- Forever has no dungeon maps!
  end)

  local data = ns.Matcher.CollectQuests(ns.db.pinnedQuests)
  truthy(data.location.isDungeon, "detected dungeon")
  eq(data.location.displayName, "The Deadmines", "dungeon name")
  eq(#data.activeQuests, 3, "Underground Assault + Defias Brotherhood + Oh Brother")

  truthy(data.allMatchedIDs[2040], "Deadmines header quest matched")
  truthy(data.allMatchedIDs[166], "Westfall cross-zone dungeon quest matched via table")
  truthy(data.allMatchedIDs[167], "Stormwind cross-zone dungeon quest matched via table")
  falsy(data.allMatchedIDs[22], "regular Westfall quest excluded inside Deadmines")
  falsy(data.allMatchedIDs[85], "Elwynn quest excluded inside Deadmines")

  local origins = {}
  for _, q in ipairs(data.activeQuests) do
    origins[q.questID] = q.originTag
  end
  eq(origins[2040], nil, "native Deadmines quest has no origin tag")
  eq(origins[166], "Westfall", "Defias Brotherhood shows Westfall origin")
  eq(origins[167], "Stormwind", "Oh Brother shows Stormwind origin")
end)

test("collapsed quest log header quest still matches via map POI", function()
  local ns = freshAddon(function()
    -- Only Westfall is expanded in quest log; quest 777 is under a collapsed header
    mock.questLog = {
      { isHeader = true, title = "Westfall" },
      { isHeader = false, questLogIndex = 2, questID = 22, title = "Goretusk Liver Pie", level = 12 },
    }
    mock.onQuest[22] = true
    mock.onQuest[777] = true
    mock.titles[777] = "Hidden Breadcrumb"
    mock.mapPOIs[1436] = { { questID = 777, mapID = 1436 } }
  end)

  local data = ns.Matcher.CollectQuests(ns.db.pinnedQuests)
  truthy(data.allMatchedIDs[777], "collapsed-header quest found via GetQuestsOnMap")
end)

test("syncs quest watches to untrack out-of-zone quests without infinite recursion", function()
  local ns = freshAddon(function()
    seedWestfallQuestLog()
    -- Pre-watch an out-of-zone quest (85) and an in-zone quest (22)
    mock.setWatched({ 85, 22 })
  end)

  falsy(mock.watchedSet[85], "out-of-zone quest 85 untracked")
  truthy(mock.watchedSet[22], "in-zone quest 22 tracked")
  truthy(mock.watchedSet[12], "cross-zone POI quest 12 tracked")
  truthy(mock.watchedSet[102], "in-zone complete quest 102 tracked")

  -- Move into Deadmines: Westfall normal quests should untrack, Deadmines quests track
  mock.inInstance = true
  mock.instanceType = "party"
  mock.instanceID = 36
  mock.instanceName = "The Deadmines"
  mock.realZoneText = "The Deadmines"
  mock.playerMapID = nil
  mock.fireEvent("ZONE_CHANGED_NEW_AREA")
  mock.flushTimers()

  falsy(mock.watchedSet[22], "Westfall quest 22 untracked inside Deadmines")
  falsy(mock.watchedSet[12], "Elwynn/Westfall quest 12 untracked inside Deadmines")
  truthy(mock.watchedSet[166], "Deadmines cross-zone quest 166 tracked")
  truthy(mock.watchedSet[167], "Deadmines cross-zone quest 167 tracked")
  truthy(mock.watchedSet[2040], "Deadmines quest 2040 tracked")
  truthy(ns.db ~= nil, "db still valid")
end)

test("manual pinning keeps out-of-zone quest visible and tracked until unpinned or turned in", function()
  local ns = freshAddon(seedWestfallQuestLog)

  ns.TogglePinQuest(85)
  truthy(ns.db.pinnedQuests[85], "quest 85 pinned")
  truthy(mock.watchedSet[85], "pinned quest 85 stays watched")

  local data = ns.Matcher.CollectQuests(ns.db.pinnedQuests)
  eq(#data.pinnedQuests, 1, "one out-of-zone pinned quest")
  eq(data.pinnedQuests[1].questID, 85, "quest 85 in pinned section")
  eq(data.pinnedQuests[1].originTag, "Elwynn", "pinned quest shows origin")

  -- Turning in quest 85 automatically clears the pin
  mock.onQuest[85] = false
  mock.fireEvent("QUEST_TURNED_IN", 85)
  mock.flushTimers()
  falsy(ns.db.pinnedQuests[85], "pin cleared on turn-in")
end)

test("replaces default Blizzard ObjectiveTrackerFrame via alpha without tainting parent or visibility", function()
  local ns = freshAddon(seedWestfallQuestLog)

  eq(_G.ObjectiveTrackerFrame:GetParent(), _G.UIParentRightManagedFrameContainer, "managed parent untouched")
  eq(_G.ObjectiveTrackerFrame:GetAlpha(), 0, "Blizzard tracker alpha zeroed while replaced")
  falsy(_G.ObjectiveTrackerFrame.Header.MinimizeButton.mouseEnabled, "header minimize button mouse disabled")

  -- Blizzard Show(), SetShown(true), Update(), SetAlpha(1), and Manager:Init() all keep alpha 0 without reparenting
  _G.ObjectiveTrackerFrame:Show()
  eq(_G.ObjectiveTrackerFrame:GetAlpha(), 0, "Show() keeps alpha 0")

  _G.ObjectiveTrackerFrame:SetShown(true)
  eq(_G.ObjectiveTrackerFrame:GetAlpha(), 0, "SetShown(true) keeps alpha 0")

  _G.ObjectiveTrackerFrame:Update()
  eq(_G.ObjectiveTrackerFrame:GetAlpha(), 0, "Update() keeps alpha 0")

  _G.ObjectiveTrackerFrame:SetAlpha(1)
  eq(_G.ObjectiveTrackerFrame:GetAlpha(), 0, "SetAlpha(1) forced back to 0 out of combat")

  _G.ObjectiveTrackerManager:Init()
  eq(_G.ObjectiveTrackerFrame:GetAlpha(), 0, "Manager:Init() keeps alpha 0")

  -- During combat, SetAlpha(1) is deferred rather than mutating Blizzard tracker in combat lockdown
  mock.inCombat = true
  _G.ObjectiveTrackerFrame:SetAlpha(1)
  eq(_G.ObjectiveTrackerFrame:GetAlpha(), 1, "does not mutate ObjectiveTrackerFrame during combat")

  mock.inCombat = false
  mock.fireEvent("PLAYER_REGEN_ENABLED")
  eq(_G.ObjectiveTrackerFrame:GetAlpha(), 0, "alpha re-zeroed once combat ends")

  -- Turning off replaceDefault restores Blizzard tracker alpha and mouse cleanly
  ns.db.replaceDefault = false
  ns.Tracker.ApplyBlizzardTrackerState()
  eq(_G.ObjectiveTrackerFrame:GetParent(), _G.UIParentRightManagedFrameContainer, "managed parent still intact")
  eq(_G.ObjectiveTrackerFrame:GetAlpha(), 1, "alpha restored to 1 when disabled")
  truthy(_G.ObjectiveTrackerFrame.Header.MinimizeButton.mouseEnabled, "header minimize button mouse restored")
end)

test("usable quest item button binds secure attributes out of combat and defers in combat", function()
  local ns = freshAddon(function()
    seedWestfallQuestLog()
    mock.specialItems[2] = {
      link = "|cff0070dd|Hitem:4942|h[Goretusk Spice]|h|r",
      icon = 134000,
      charges = 1,
      showWhenComplete = false,
    }
  end)

  local itemBtn = mock.namedFrames["LizQuestItemButton1"]
  truthy(itemBtn, "secure item button created")
  eq(itemBtn:GetParent(), _G.UIParent, "secure button parented to UIParent, not LizQuestTrackerFrame")
  eq(itemBtn.point and itemBtn.point[2], _G.UIParent, "secure button anchored to UIParent, not quest row")
  eq(#itemBtn.clickButtons, 1, "secure button registers single click direction")
  eq(itemBtn.clickButtons[1], "AnyUp", "secure button registers AnyUp only")
  truthy(itemBtn:IsShown(), "item button shown for quest 22")
  eq(itemBtn:GetAttribute("type"), "item", "type attribute is item")
  eq(itemBtn:GetAttribute("item"), "item:4942", "item attribute uses canonical item:<id>")

  -- Refresh during combat must not throw on SecureActionButtonTemplate:SetAttribute or lock tracker rows
  mock.inCombat = true
  mock.specialItems[2] = nil
  ns.RefreshNow()
  truthy(itemBtn:IsShown(), "secure button untouched during combat")

  -- Leaving combat flushes the deferred secure update and clears stale attributes
  mock.inCombat = false
  mock.fireEvent("PLAYER_REGEN_ENABLED")
  falsy(itemBtn:IsShown(), "secure button hidden once combat ends")
  eq(itemBtn:GetAttribute("type"), nil, "type attribute cleared when hidden")
  eq(itemBtn:GetAttribute("item"), nil, "item attribute cleared when hidden")
end)

test("empty zone auto-hide and collapsed header states", function()
  local ns = freshAddon(function()
    mock.questLog = {}
    mock.playerMapID = 1455
    mock.realZoneText = "Ironforge"
  end)

  local frame = mock.namedFrames["LizQuestTrackerFrame"]
  truthy(frame:IsShown(), "visible when autoHideEmpty is false")

  ns.db.autoHideEmpty = true
  ns.RefreshNow()
  falsy(frame:IsShown(), "hidden when autoHideEmpty is true and zone has 0 quests")

  -- Collapsed state via slash command
  ns.db.autoHideEmpty = false
  ns.RefreshNow()
  truthy(frame:IsShown(), "shown again")
  _G.SlashCmdList.LIZQUEST("toggle")
  truthy(ns.db.collapsed, "collapsed toggled via /lq toggle")
  eq(frame:GetHeight(), 30, "collapsed frame shrinks to header height")
end)

test("quest click actions: left opens modal, shift links chat, right opens context menu", function()
  local ns = freshAddon(function()
    seedWestfallQuestLog()
    mock.inGroup = true
    mock.pushable[22] = true
  end)

  -- Find first quest row button (has questData set)
  local row = nil
  for _, f in ipairs(mock.frames) do
    if f.questData and f.questData.questID == 22 then
      row = f
      break
    end
  end
  truthy(row, "rendered quest 22 row")

  -- Left click -> Toggle Quest Info modal
  row.scripts.OnClick(row, "LeftButton")
  truthy(ns.QuestModal.IsShown(), "left-click opens Quest Info modal")
  eq(ns.QuestModal.GetCurrentQuestID(), 22, "modal shows quest 22")
  row.scripts.OnClick(row, "LeftButton")
  falsy(ns.QuestModal.IsShown(), "second left-click on same quest toggles modal closed")

  -- Shift + Left click -> Link in chat
  mock.shiftDown = true
  row.scripts.OnClick(row, "LeftButton")
  mock.shiftDown = false
  eq(#mock.chatLinks, 1, "shift-click links quest in chat")

  -- Right click -> MenuUtil context menu
  row.scripts.OnClick(row, "RightButton")
  truthy(mock.lastMenu and #mock.lastMenu >= 6, "context menu populated with Quest Info and Quest Log")

  -- Trigger "Open in Quest Log" from context menu (out of combat)
  local logBtn = nil
  local pinBtn = nil
  for _, item in ipairs(mock.lastMenu) do
    if item.kind == "button" and item.text == ns.L.MENU_OPEN_LOG then
      logBtn = item
    elseif item.kind == "button" and item.text == ns.L.MENU_PIN then
      pinBtn = item
    end
  end
  truthy(logBtn, "Open in Quest Log button present in menu")
  logBtn.fn()
  eq(mock.openedQuestLogIDs[1], 22, "menu Open in Quest Log opens Blizzard Quest Log out of combat")

  truthy(pinBtn, "Pin button present in menu")
  pinBtn.fn()
  truthy(ns.db.pinnedQuests[22], "menu Pin action pinned quest 22")
end)

test("options registration and SavedVariables clamping", function()
  local ns = freshAddon(function()
    _G.LizQuestDB = {
      bgOpacity = 99,
      fontSize = 2,
      width = 9999,
      replaceDefault = "bad",
    }
  end)

  eq(ns.db.bgOpacity, 1.0, "bgOpacity clamped to 1.0")
  eq(ns.db.fontSize, 10, "fontSize clamped to 10")
  eq(ns.db.width, 360, "width clamped to 360")
  eq(ns.db.replaceDefault, true, "invalid boolean reset to default")
  eq(#mock.registeredCategories, 1, "Settings category registered")
  eq(mock.settingsCategories[1].name, "LizQuest", "Settings category named LizQuest")
  eq(#mock.settingsControls, 10, "7 checkboxes + 3 sliders registered")
end)

local function findQuestRow(questID)
  for _, f in ipairs(mock.frames) do
    if f.questData and f.questData.questID == questID and f:IsShown() then
      return f
    end
  end
  return nil
end

test("timed quests display live countdown from C_QuestLog.GetQuestTimers and tick via OnUpdate", function()
  local ns = freshAddon(function()
    seedWestfallQuestLog()
    -- In-zone quest 22 has 900s (15:00) left; completed quest 102 also has a 90s turn-in timer.
    mock.questTimers = {
      { questID = 22, questTimer = 900 },
      { questID = 102, questTimer = 90 },
    }
  end)

  local frame = mock.namedFrames["LizQuestTrackerFrame"]
  truthy(frame:GetScript("OnUpdate"), "OnUpdate active while timed quests are displayed")

  local row22 = findQuestRow(22)
  local row102 = findQuestRow(102)
  local row166 = findQuestRow(166)
  truthy(row22 and row22.timerFS:IsShown(), "quest 22 shows timer")
  eq(row22.timerFS:GetText(), "Time left: 15:00", "formats MM:SS timer")
  truthy(row102 and row102.timerFS:IsShown(), "completed timed delivery quest 102 still shows timer")
  eq(row102.timerFS:GetText(), "Time left: 1:30", "formats 90s timer")
  truthy(row166 and not row166.timerFS:IsShown(), "untimed quest hides timer")

  -- Advance timer into urgent range (<= 30s) and tick OnUpdate
  mock.now = mock.now + 70
  mock.questTimers = {
    { questID = 22, questTimer = 830 },
    { questID = 102, questTimer = 20 },
  }
  frame:GetScript("OnUpdate")(frame, 0.3)

  eq(row22.timerFS:GetText(), "Time left: 13:50", "quest 22 timer updated")
  eq(row102.timerFS:GetText(), "Time left: 0:20", "quest 102 timer updated to 0:20")
  eq(row102.timerFS.r, 1.00, "urgent timer red channel")
  eq(row102.timerFS.g, 0.35, "urgent timer green channel")

  -- When all timers expire/clear from GetQuestTimers, OnUpdate triggers refresh and stops ticking
  mock.questTimers = {}
  frame:GetScript("OnUpdate")(frame, 0.3)
  mock.flushTimers()

  falsy(row22.timerFS:IsShown(), "quest 22 timer hidden after timer clears")
  falsy(frame:GetScript("OnUpdate"), "OnUpdate cleared when no timed quests remain")
  eq(ns.Tracker.FormatTimer(3661), "1:01:01", "formats H:MM:SS for timers >= 1 hour")
end)

test("out-of-zone timed quests stay visible and watched even across zones or collapsed headers", function()
  local ns = freshAddon(function()
    seedWestfallQuestLog()
    -- Quest 85 is in Elwynn Forest (out of Westfall); quest 777 is under a collapsed header.
    mock.onQuest[777] = true
    mock.titles[777] = "Keg Delivery"
    mock.questTimers = {
      { questID = 85, questTimer = 425 },
      { questID = 777, questTimer = 180 },
    }
  end)

  local data = ns.Matcher.CollectQuests(ns.db.pinnedQuests)
  truthy(data.allMatchedIDs[85], "out-of-zone timed quest 85 matched")
  truthy(data.allMatchedIDs[777], "collapsed-header timed quest 777 matched")
  truthy(mock.watchedSet[85], "out-of-zone timed quest 85 stays watched")
  truthy(mock.watchedSet[777], "collapsed-header timed quest 777 stays watched")

  local row85 = findQuestRow(85)
  truthy(row85 and row85.timerFS:IsShown(), "out-of-zone timed quest renders timer")
  eq(row85.timerFS:GetText(), "Time left: 7:05", "out-of-zone timer text")
  eq(row85.questData.originTag, "Elwynn", "keeps origin tag on cross-zone timed quest")
end)

test("GetTimeAllowed fallback, failed quests, collapsed tracker, and secret values are handled safely", function()
  local ns = freshAddon(function()
    seedWestfallQuestLog()
    -- Quest 22 uses GetTimeAllowed fallback (not in GetQuestTimers)
    mock.timeAllowed[22] = { total = 300, elapsed = 210 } -- 90s remaining (30% left -> warn)
    -- Quest 166 is failed despite having a stale timer entry
    mock.failed[166] = true
    mock.questTimers = {
      { questID = 166, questTimer = 5 },
      { questID = mock.secretSentinel, questTimer = mock.secretSentinel },
    }
  end)

  local row22 = findQuestRow(22)
  local row166 = findQuestRow(166)
  truthy(row22 and row22.timerFS:IsShown(), "GetTimeAllowed fallback displays timer")
  eq(row22.timerFS:GetText(), "Time left: 1:30", "computes total - elapsed")
  eq(row22.timerFS.r, 1.00, "warn color red channel")
  eq(row22.timerFS.g, 0.72, "warn color green channel")
  truthy(row166 and not row166.timerFS:IsShown(), "failed quest does not display timer")

  -- Fallback timer counts down smoothly with GetTime()
  local frame = mock.namedFrames["LizQuestTrackerFrame"]
  mock.now = mock.now + 10
  frame:GetScript("OnUpdate")(frame, 0.3)
  eq(row22.timerFS:GetText(), "Time left: 1:20", "GetTimeAllowed timer counts down via GetTime")

  -- Collapsing the tracker stops OnUpdate
  ns.db.collapsed = true
  ns.RefreshNow()
  falsy(frame:GetScript("OnUpdate"), "OnUpdate stopped while collapsed")
end)

test("quest level badges show difficulty colors, elite +, collapsed-header fallback, option toggle, and level-up refresh", function()
  local ns = freshAddon(function()
    seedWestfallQuestLog()
    mock.playerLevel = 15
    -- Quest 166 (level 22) is elite/group; quest 777 is under a collapsed header with GetQuestDifficultyLevel
    mock.questTags[166] = { tagName = "Group", isElite = true }
    mock.onQuest[777] = true
    mock.titles[777] = "Hidden Breadcrumb"
    mock.difficultyLevels[777] = 18
    mock.mapPOIs[1436][#mock.mapPOIs[1436] + 1] = { questID = 777, mapID = 1436 }
  end)

  local row22 = findQuestRow(22)
  local row102 = findQuestRow(102)
  local row166 = findQuestRow(166)
  local row777 = findQuestRow(777)

  truthy(row22 and row22.levelFS:IsShown() and row22.levelBg:IsShown(), "quest 22 shows level pill")
  eq(row22.levelFS:GetText(), "12", "quest 22 level text")
  eq(row22.levelFS.g, 0.82, "level 12 at player 15 uses green difficulty color")

  truthy(row102 and row102.levelFS:IsShown(), "quest 102 shows level pill")
  eq(row102.levelFS:GetText(), "13", "quest 102 level text")
  eq(row102.levelFS.r, 1.00, "level 13 at player 15 uses yellow difficulty color")
  eq(row102.levelFS.g, 0.88, "level 13 at player 15 uses yellow green-channel")

  truthy(row166 and row166.levelFS:IsShown(), "quest 166 shows elite level pill")
  eq(row166.levelFS:GetText(), "22+", "elite quest appends + to level badge")
  eq(row166.levelFS.r, 1.00, "level 22 at player 15 uses red difficulty color")
  eq(row166.levelFS.g, 0.25, "level 22 at player 15 uses red green-channel")

  truthy(row777 and row777.levelFS:IsShown(), "collapsed-header quest 777 resolves level via GetQuestDifficultyLevel")
  eq(row777.levelFS:GetText(), "18", "collapsed-header quest 777 level text")
  eq(row777.levelFS.g, 0.50, "level 18 at player 15 uses orange difficulty color")

  -- Ding to level 25 -> quest 12/13 turn gray, quest 22 turns green on PLAYER_LEVEL_UP
  mock.playerLevel = 25
  mock.fireEvent("PLAYER_LEVEL_UP", 25)
  mock.flushTimers()
  eq(row22.levelFS.r, 0.58, "level 12 turns gray at player 25")
  eq(row166.levelFS.g, 0.82, "level 22 turns green at player 25")

  -- Uses Blizzard GetQuestDifficultyColor when available
  mock.difficultyColorFn = function()
    return { r = 0.25, g = 0.75, b = 0.25 }
  end
  ns.RefreshNow()
  eq(row22.levelFS.r, 0.25, "honors GetQuestDifficultyColor red")
  eq(row22.levelFS.g, 0.75, "honors GetQuestDifficultyColor green")
  mock.difficultyColorFn = nil

  -- Disabling showQuestLevels hides all level pills
  ns.db.showQuestLevels = false
  ns.RefreshNow()
  falsy(row22.levelFS:IsShown(), "levelFS hidden when showQuestLevels is false")
  falsy(row22.levelBg:IsShown(), "levelBg hidden when showQuestLevels is false")
end)
