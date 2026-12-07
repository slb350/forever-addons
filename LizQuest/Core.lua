local addonName, ns = ...

local DEFAULT_DB = {
  replaceDefault = true,
  syncQuestWatches = true,
  autoHideEmpty = false,
  showQuestLevels = true,
  showOriginTags = true,
  showQuestItems = true,
  locked = false,
  collapsed = false,
  bgOpacity = 0.55,
  fontSize = 12,
  width = 264,
  position = nil,
  pinnedQuests = {},
}

local function clampNumber(v, minVal, maxVal, fallback)
  if type(v) ~= "number" or v ~= v then
    return fallback
  end
  if v < minVal then
    return minVal
  end
  if v > maxVal then
    return maxVal
  end
  return v
end

local function initDB()
  if type(LizQuestDB) ~= "table" then
    LizQuestDB = {}
  end
  local db = LizQuestDB

  local boolKeys = {
    "replaceDefault",
    "syncQuestWatches",
    "autoHideEmpty",
    "showQuestLevels",
    "showOriginTags",
    "showQuestItems",
    "locked",
    "collapsed",
  }
  for _, key in ipairs(boolKeys) do
    if type(db[key]) ~= "boolean" then
      db[key] = DEFAULT_DB[key]
    end
  end

  db.bgOpacity = clampNumber(db.bgOpacity, 0.0, 1.0, DEFAULT_DB.bgOpacity)
  db.fontSize = math.floor(clampNumber(db.fontSize, 10, 18, DEFAULT_DB.fontSize) + 0.5)
  db.width = math.floor(clampNumber(db.width, 220, 360, DEFAULT_DB.width) + 0.5)

  if type(db.pinnedQuests) ~= "table" then
    db.pinnedQuests = {}
  end

  ns.db = db
  return db
end

ns.DEFAULT_DB = DEFAULT_DB
ns.initDB = initDB

local isSyncingWatches = false
local pendingWatchSync = false
local refreshScheduled = false

local function runWatchSync(data)
  local toRemove = {}
  local numWatches = C_QuestLog.GetNumQuestWatches() or 0
  for i = 1, numWatches do
    local qid = C_QuestLog.GetQuestIDForQuestWatchIndex(i)
    if type(qid) == "number" and not data.allMatchedIDs[qid] then
      toRemove[#toRemove + 1] = qid
    end
  end

  if C_QuestLog.RemoveQuestWatch then
    for _, qid in ipairs(toRemove) do
      pcall(C_QuestLog.RemoveQuestWatch, qid)
    end
  end

  if C_QuestLog.AddQuestWatch then
    local maxWatches = (Constants and Constants.QuestWatchConsts and Constants.QuestWatchConsts.MAX_QUEST_WATCHES)
      or (QuestWatchConsts and QuestWatchConsts.MAX_QUEST_WATCHES)
      or 25
    local ordered = {}
    for _, q in ipairs(data.activeQuests) do
      ordered[#ordered + 1] = q.questID
    end
    for _, q in ipairs(data.pinnedQuests) do
      ordered[#ordered + 1] = q.questID
    end

    local currentCount = C_QuestLog.GetNumQuestWatches() or 0
    for _, qid in ipairs(ordered) do
      if currentCount >= maxWatches then
        break
      end
      local watchType = C_QuestLog.GetQuestWatchType and C_QuestLog.GetQuestWatchType(qid) or nil
      if watchType == nil then
        local ok, added = pcall(C_QuestLog.AddQuestWatch, qid)
        if ok and added then
          currentCount = currentCount + 1
        end
      end
    end
  end
end

-- Sync WoW's quest watch list so active-zone and pinned quests are tracked and all others untracked.
local function syncQuestWatches(data)
  if not (ns.db and ns.db.syncQuestWatches and data) then
    pendingWatchSync = false
    return
  end
  if not (C_QuestLog and C_QuestLog.GetNumQuestWatches and C_QuestLog.GetQuestIDForQuestWatchIndex) then
    return
  end
  if InCombatLockdown and InCombatLockdown() then
    pendingWatchSync = true
    return
  end

  pendingWatchSync = false
  isSyncingWatches = true
  pcall(runWatchSync, data)
  isSyncingWatches = false
end

local function pruneStalePins()
  if not (ns.db and ns.db.pinnedQuests and C_QuestLog and C_QuestLog.IsOnQuest) then
    return
  end
  -- Only prune when the quest log has loaded at least once.
  local numEntries = C_QuestLog.GetNumQuestLogEntries and C_QuestLog.GetNumQuestLogEntries() or 0
  if numEntries <= 0 then
    return
  end
  for qid in pairs(ns.db.pinnedQuests) do
    if not C_QuestLog.IsOnQuest(qid) then
      ns.db.pinnedQuests[qid] = nil
    end
  end
end

local function refreshNow()
  refreshScheduled = false
  if not ns.db then
    return
  end
  pruneStalePins()
  local data = ns.Matcher.CollectQuests(ns.db.pinnedQuests)
  syncQuestWatches(data)
  ns.Tracker.Render(data)
  if ns.QuestLogHook and ns.QuestLogHook.Refresh then
    ns.QuestLogHook.Refresh()
  end
  return data
end

local function scheduleRefresh()
  if refreshScheduled then
    return
  end
  refreshScheduled = true
  if C_Timer and C_Timer.After then
    C_Timer.After(0.1, refreshNow)
  elseif C_Timer and C_Timer.NewTimer then
    C_Timer.NewTimer(0.1, refreshNow)
  else
    refreshNow()
  end
end

function ns.TogglePinQuest(questID)
  if not (ns.db and type(questID) == "number") then
    return
  end
  if ns.db.pinnedQuests[questID] then
    ns.db.pinnedQuests[questID] = nil
  else
    ns.db.pinnedQuests[questID] = true
  end
  refreshNow()
end

function ns.ClearPinnedQuests()
  if not ns.db then
    return
  end
  for qid in pairs(ns.db.pinnedQuests) do
    ns.db.pinnedQuests[qid] = nil
  end
  refreshNow()
end

function ns.ResetPosition()
  if not ns.db then
    return
  end
  ns.db.position = nil
  if ns.Tracker and ns.Tracker.ApplyPosition then
    ns.Tracker.ApplyPosition()
  end
end

ns.RefreshNow = refreshNow
ns.ScheduleRefresh = scheduleRefresh

-- Event driver
local eventFrame = CreateFrame("Frame")
eventFrame:RegisterEvent("ADDON_LOADED")
eventFrame:RegisterEvent("VARIABLES_LOADED")
eventFrame:RegisterEvent("PLAYER_ENTERING_WORLD")
eventFrame:RegisterEvent("ZONE_CHANGED")
eventFrame:RegisterEvent("ZONE_CHANGED_INDOORS")
eventFrame:RegisterEvent("ZONE_CHANGED_NEW_AREA")
eventFrame:RegisterEvent("QUEST_LOG_UPDATE")
eventFrame:RegisterEvent("QUEST_ACCEPTED")
eventFrame:RegisterEvent("QUEST_REMOVED")
eventFrame:RegisterEvent("QUEST_TURNED_IN")
eventFrame:RegisterEvent("QUEST_POI_UPDATE")
eventFrame:RegisterEvent("QUEST_WATCH_UPDATE")
eventFrame:RegisterEvent("QUEST_WATCH_LIST_CHANGED")
eventFrame:RegisterEvent("BAG_UPDATE_COOLDOWN")
eventFrame:RegisterEvent("PLAYER_LEVEL_UP")
eventFrame:RegisterEvent("PLAYER_REGEN_DISABLED")
eventFrame:RegisterEvent("PLAYER_REGEN_ENABLED")
pcall(eventFrame.RegisterEvent, eventFrame, "EDIT_MODE_LAYOUTS_UPDATED")

local function applyBlizzardDeferred()
  if ns.Tracker and ns.Tracker.ApplyBlizzardTrackerState then
    ns.Tracker.ApplyBlizzardTrackerState()
    if C_Timer and C_Timer.After then
      C_Timer.After(0, ns.Tracker.ApplyBlizzardTrackerState)
    end
  end
end

eventFrame:SetScript("OnEvent", function(_, event, arg1)
  if event == "ADDON_LOADED" then
    if arg1 == "Blizzard_ObjectiveTracker" then
      if ns.db then
        applyBlizzardDeferred()
      end
      return
    end
    if arg1 == "Blizzard_UIPanels_Game" then
      if ns.db and ns.QuestLogHook and ns.QuestLogHook.Init then
        ns.QuestLogHook.Init()
      end
      return
    end
    if arg1 ~= addonName then
      return
    end
    initDB()
    if ns.RegisterOptions then
      ns.RegisterOptions()
    end
    if ns.Tracker then
      ns.Tracker.EnsureFrame()
      applyBlizzardDeferred()
    end
    if ns.QuestLogHook and ns.QuestLogHook.Init then
      ns.QuestLogHook.Init()
    end
    scheduleRefresh()
  elseif event == "PLAYER_ENTERING_WORLD" or event == "VARIABLES_LOADED" then
    applyBlizzardDeferred()
    scheduleRefresh()
  elseif event == "EDIT_MODE_LAYOUTS_UPDATED" then
    applyBlizzardDeferred()
  elseif event == "QUEST_WATCH_LIST_CHANGED" then
    if not isSyncingWatches then
      scheduleRefresh()
    end
  elseif event == "QUEST_REMOVED" or event == "QUEST_TURNED_IN" then
    if ns.db and type(arg1) == "number" then
      ns.db.pinnedQuests[arg1] = nil
    end
    if ns.QuestModal and ns.QuestModal.RefreshIfOpen then
      ns.QuestModal.RefreshIfOpen(arg1)
    end
    scheduleRefresh()
  elseif event == "BAG_UPDATE_COOLDOWN" then
    if ns.Tracker and ns.Tracker.UpdateItemCooldowns then
      ns.Tracker.UpdateItemCooldowns()
    end
  elseif event == "PLAYER_REGEN_DISABLED" then
    if ns.Tracker and ns.Tracker.OnCombatStart then
      ns.Tracker.OnCombatStart()
    end
  elseif event == "PLAYER_REGEN_ENABLED" then
    if ns.Tracker and ns.Tracker.OnCombatEnd then
      ns.Tracker.OnCombatEnd()
    end
    if pendingWatchSync then
      pendingWatchSync = false
      refreshNow()
    end
  else
    scheduleRefresh()
  end
end)

-- Slash commands: /lq and /lizquest
SLASH_LIZQUEST1 = "/lq"
SLASH_LIZQUEST2 = "/lizquest"

SlashCmdList.LIZQUEST = function(msg)
  local cmd = strlower(strtrim(msg or ""))
  if cmd == "" or cmd == "options" or cmd == "config" then
    if ns.OpenOptions then
      ns.OpenOptions()
    end
  elseif cmd == "toggle" then
    if ns.db then
      ns.db.collapsed = not ns.db.collapsed
      refreshNow()
    end
  elseif cmd == "lock" then
    if ns.db then
      ns.db.locked = not ns.db.locked
      print(ns.db.locked and ns.L.MSG_LOCKED or ns.L.MSG_UNLOCKED)
    end
  elseif cmd == "reset" then
    ns.ResetPosition()
    print(ns.L.MSG_POSITION_RESET)
  elseif cmd == "unpinall" then
    ns.ClearPinnedQuests()
    print(ns.L.MSG_PINS_CLEARED)
  else
    print(ns.L.MSG_SLASH_HELP)
  end
end
