local _, ns = ...

local QuestDetails = {}

local function isSecret(value)
  return issecretvalue ~= nil and issecretvalue(value)
end

local function safeString(value)
  if value == nil or isSecret(value) or type(value) ~= "string" then
    return nil
  end
  local trimmed = strtrim(value)
  return trimmed ~= "" and trimmed or nil
end

local function safeNumber(value)
  if value == nil or isSecret(value) or type(value) ~= "number" or value ~= value then
    return nil
  end
  return value
end

local FALLBACK_LEVEL_COLOR = { 0.88, 0.80, 0.56 }

local function getGreenRange(playerLevel)
  if playerLevel <= 5 then
    return 5
  elseif playerLevel <= 39 then
    return 5 + math.floor(playerLevel / 10) + 1
  elseif playerLevel <= 59 then
    return 5 + math.floor(playerLevel / 5)
  end
  return 14
end

function QuestDetails.GetLevelColor(level)
  local lvl = safeNumber(level)
  if not lvl or lvl <= 0 then
    return FALLBACK_LEVEL_COLOR[1], FALLBACK_LEVEL_COLOR[2], FALLBACK_LEVEL_COLOR[3]
  end
  if GetQuestDifficultyColor then
    local ok, color = pcall(GetQuestDifficultyColor, lvl)
    if ok and type(color) == "table" then
      local r, g, b = safeNumber(color.r), safeNumber(color.g), safeNumber(color.b)
      if r and g and b then
        return r, g, b
      end
    end
  end
  local playerLevel = UnitLevel and safeNumber(UnitLevel("player")) or nil
  if not playerLevel or playerLevel <= 0 then
    return FALLBACK_LEVEL_COLOR[1], FALLBACK_LEVEL_COLOR[2], FALLBACK_LEVEL_COLOR[3]
  end
  local diff = lvl - playerLevel
  if diff >= 5 then
    return 1.00, 0.25, 0.25
  elseif diff >= 3 then
    return 1.00, 0.50, 0.25
  elseif diff >= -2 then
    return 1.00, 0.88, 0.15
  elseif diff >= -getGreenRange(playerLevel) then
    return 0.30, 0.82, 0.35
  end
  return 0.58, 0.62, 0.68
end

function QuestDetails.FormatLevelText(level, isElite)
  local lvl = safeNumber(level)
  if not lvl or lvl <= 0 then
    return nil
  end
  local s = tostring(math.floor(lvl + 0.5))
  return isElite and (s .. "+") or s
end

function QuestDetails.FormatNumber(n)
  local s = tostring(math.floor((n or 0) + 0.5))
  local out = s:reverse():gsub("(%d%d%d)", "%1,"):reverse()
  return (out:gsub("^,", ""))
end

function QuestDetails.FormatMoney(copper)
  local c = math.max(0, math.floor(copper or 0))
  local gold = math.floor(c / 10000)
  local silver = math.floor((c % 10000) / 100)
  local rem = c % 100
  local parts = {}
  if gold > 0 then
    parts[#parts + 1] = string.format("|cffffd700%dg|r", gold)
  end
  if silver > 0 or gold > 0 then
    parts[#parts + 1] = string.format("|cffc7c7cf%ds|r", silver)
  end
  parts[#parts + 1] = string.format("|cffeda55f%dc|r", rem)
  return table.concat(parts, " ")
end

local function readRewardList(kind, countFn, infoFn, questID, countArg2)
  local out = {}
  if not (countFn and infoFn) then
    return out
  end
  local okN, n = pcall(countFn, questID, countArg2)
  n = okN and safeNumber(n) or 0
  for i = 1, n do
    local ok, name, texture, numItems, quality, _, itemID = pcall(infoFn, i, kind == "reward" and questID or nil)
    local cleanName = ok and safeString(name) or nil
    if cleanName then
      out[#out + 1] = {
        kind = kind,
        index = i,
        name = cleanName,
        texture = texture,
        count = safeNumber(numItems) or 1,
        quality = safeNumber(quality) or 1,
        itemID = safeNumber(itemID),
      }
    end
  end
  return out
end

function QuestDetails.Collect(questOrID)
  local seed = type(questOrID) == "table" and questOrID or nil
  local questID = seed and seed.questID or (type(questOrID) == "number" and questOrID or nil)
  if not questID then
    return nil
  end

  local logIndex = (seed and seed.questLogIndex)
    or (C_QuestLog and C_QuestLog.GetLogIndexForQuestID and C_QuestLog.GetLogIndexForQuestID(questID))
    or nil
  local info = (logIndex and C_QuestLog and C_QuestLog.GetInfo) and C_QuestLog.GetInfo(logIndex) or nil

  local title = (info and safeString(info.title))
    or (seed and safeString(seed.title))
    or (C_QuestLog and C_QuestLog.GetTitleForQuestID and safeString(C_QuestLog.GetTitleForQuestID(questID)))
    or ("Quest #" .. tostring(questID))

  local level = (info and safeNumber(info.level)) or (seed and safeNumber(seed.level)) or 0
  if level <= 0 and C_QuestLog and C_QuestLog.GetQuestDifficultyLevel then
    local ok, diffLevel = pcall(C_QuestLog.GetQuestDifficultyLevel, questID)
    if ok then
      level = safeNumber(diffLevel) or 0
    end
  end
  local headerTitle = seed and safeString(seed.headerTitle) or nil
  if not headerTitle and C_QuestLog and C_QuestLog.GetHeaderIndexForQuest and C_QuestLog.GetInfo then
    local hIdx = C_QuestLog.GetHeaderIndexForQuest(questID)
    if hIdx then
      local hInfo = C_QuestLog.GetInfo(hIdx)
      headerTitle = hInfo and safeString(hInfo.title) or nil
    end
  end

  local isComplete = (C_QuestLog and C_QuestLog.IsComplete and C_QuestLog.IsComplete(questID) == true)
    or (seed and seed.isComplete == true)
    or false
  local isFailed = (C_QuestLog and C_QuestLog.IsFailed and C_QuestLog.IsFailed(questID) == true)
    or (seed and seed.isFailed == true)
    or false
  local isPinned = (ns.db and ns.db.pinnedQuests and ns.db.pinnedQuests[questID] == true) or false

  local tagName, isElite = nil, false
  if C_QuestLog and C_QuestLog.GetQuestTagInfo then
    local ok, tagInfo = pcall(C_QuestLog.GetQuestTagInfo, questID)
    if ok and type(tagInfo) == "table" then
      tagName = safeString(tagInfo.tagName)
      isElite = tagInfo.isElite == true
    end
  end

  local suggestedGroup = 0
  if C_QuestLog and C_QuestLog.GetSuggestedGroupSize then
    local ok, g = pcall(C_QuestLog.GetSuggestedGroupSize, questID)
    suggestedGroup = ok and safeNumber(g) or 0
  elseif info and safeNumber(info.suggestedGroup) then
    suggestedGroup = info.suggestedGroup
  end

  local prevSelected = C_QuestLog and C_QuestLog.GetSelectedQuest and C_QuestLog.GetSelectedQuest() or nil
  local selectedSwitched = false
  if prevSelected ~= questID and C_QuestLog and C_QuestLog.SetSelectedQuest then
    selectedSwitched = pcall(C_QuestLog.SetSelectedQuest, questID) == true
  end

  local description, objectiveSummary = nil, nil
  if GetQuestLogQuestText then
    local ok, desc, objText = pcall(GetQuestLogQuestText)
    if ok then
      description = safeString(desc)
      objectiveSummary = safeString(objText)
    end
  end

  local completionText = nil
  if isComplete and GetQuestLogCompletionText then
    local ok, comp = pcall(GetQuestLogCompletionText, logIndex)
    if ok then
      completionText = safeString(comp)
    end
  end

  local xp, money, requiredMoney = 0, 0, 0
  if GetQuestLogRewardXP then
    local ok, val = pcall(GetQuestLogRewardXP, questID)
    xp = ok and safeNumber(val) or 0
  end
  if GetQuestLogRewardMoney then
    local ok, val = pcall(GetQuestLogRewardMoney, questID)
    money = ok and safeNumber(val) or 0
  end
  if C_QuestLog and C_QuestLog.GetRequiredMoney then
    local ok, val = pcall(C_QuestLog.GetRequiredMoney, questID)
    requiredMoney = ok and safeNumber(val) or 0
  end

  local choices = readRewardList("choice", GetNumQuestLogChoices, GetQuestLogChoiceInfo, questID, false)
  local rewards = readRewardList("reward", GetNumQuestLogRewards, GetQuestLogRewardInfo, questID, nil)

  if selectedSwitched and prevSelected and prevSelected > 0 and prevSelected ~= questID and C_QuestLog.SetSelectedQuest then
    pcall(C_QuestLog.SetSelectedQuest, prevSelected)
  end

  local objectives = {}
  if C_QuestLog and C_QuestLog.GetQuestObjectives then
    local ok, raw = pcall(C_QuestLog.GetQuestObjectives, questID)
    if ok and type(raw) == "table" then
      for _, obj in ipairs(raw) do
        local text = obj and safeString(obj.text)
        if text then
          objectives[#objectives + 1] = { text = text, finished = obj.finished == true }
        end
      end
    end
  end
  if #objectives == 0 and seed and type(seed.objectives) == "table" then
    for _, obj in ipairs(seed.objectives) do
      if obj and safeString(obj.text) then
        objectives[#objectives + 1] = { text = obj.text, finished = obj.finished == true }
      end
    end
  end

  local waypointText = nil
  if C_QuestLog and C_QuestLog.GetNextWaypointText then
    local ok, wp = pcall(C_QuestLog.GetNextWaypointText, questID)
    if ok then
      waypointText = safeString(wp)
    end
  end

  local timerRemaining = nil
  if not isFailed then
    if ns.Matcher and ns.Matcher.GetActiveTimerMap then
      local tMap = ns.Matcher.GetActiveTimerMap()
      if tMap and type(tMap[questID]) == "number" then
        timerRemaining = tMap[questID]
      end
    end
    if timerRemaining == nil and seed and seed.timer then
      local now = GetTime and GetTime() or 0
      timerRemaining = math.max(0, seed.timer.remaining - math.max(0, now - (seed.timer.sampledAt or now)))
    end
  end

  local canShare = C_QuestLog and C_QuestLog.IsPushableQuest and C_QuestLog.IsPushableQuest(questID) == true
    and IsInGroup and IsInGroup() == true

  return {
    questID = questID,
    questLogIndex = logIndex,
    title = title,
    level = level,
    headerTitle = headerTitle,
    tagName = tagName,
    isElite = isElite,
    suggestedGroup = suggestedGroup,
    isComplete = isComplete,
    isFailed = isFailed,
    isPinned = isPinned,
    timerRemaining = timerRemaining,
    objectiveSummary = objectiveSummary,
    objectives = objectives,
    waypointText = waypointText,
    requiredMoney = requiredMoney,
    description = description,
    completionText = completionText,
    xp = xp,
    money = money,
    choices = choices,
    rewards = rewards,
    canShare = canShare,
  }
end

ns.QuestDetails = QuestDetails
