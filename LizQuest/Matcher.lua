local _, ns = ...

local Matcher = {}

local SHORT_ORIGIN_NAMES = {
  ["stormwind city"] = "Stormwind",
  ["elwynn forest"] = "Elwynn",
  ["eastern plaguelands"] = "E. Plaguelands",
  ["western plaguelands"] = "W. Plaguelands",
  ["stranglethorn vale"] = "Stranglethorn",
  ["hillsbrad foothills"] = "Hillsbrad",
  ["arathi highlands"] = "Arathi",
  ["alterac mountains"] = "Alterac",
  ["silverpine forest"] = "Silverpine",
  ["tirisfal glades"] = "Tirisfal",
  ["redridge mountains"] = "Redridge",
  ["burning steppes"] = "B. Steppes",
  ["searing gorge"] = "Searing Gorge",
  ["blasted lands"] = "Blasted Lands",
  ["swamp of sorrows"] = "Swamp of Sorrows",
  ["the hinterlands"] = "Hinterlands",
  ["stonetalon mountains"] = "Stonetalon",
  ["thousand needles"] = "1K Needles",
  ["dustwallow marsh"] = "Dustwallow",
  ["un'goro crater"] = "Un'Goro",
  ["winterspring"] = "Winterspring",
  ["thunder bluff"] = "Thunder Bluff",
  ["the barrens"] = "Barrens",
  ["the deadmines"] = "Deadmines",
  ["the stockade"] = "Stockade",
  ["the temple of atal'hakkar"] = "Sunken Temple",
  ["scarlet monastery"] = "Scarlet Mon.",
  ["blackrock depths"] = "BRD",
  ["blackrock spire"] = "BRS",
  ["blackfathom deeps"] = "BFD",
  ["wailing caverns"] = "Wailing Cav.",
  ["shadowfang keep"] = "SFK",
  ["razorfen kraul"] = "RFK",
  ["razorfen downs"] = "RFD",
  ["ragefire chasm"] = "RFC",
}

local function isSecret(value)
  return issecretvalue ~= nil and issecretvalue(value)
end

local function safeString(value)
  if value == nil or isSecret(value) or type(value) ~= "string" then
    return nil
  end
  return value
end

local function safeNumber(value)
  if value == nil or isSecret(value) or type(value) ~= "number" or value ~= value then
    return nil
  end
  return value
end

local function normalizeZoneName(name)
  local s = safeString(name)
  if not s then
    return nil
  end
  s = strlower(strtrim(s))
  if s == "" then
    return nil
  end
  s = s:gsub("^the%s+", "")
  return s
end

function Matcher.ShortenOrigin(headerTitle)
  local s = safeString(headerTitle)
  if not s or strtrim(s) == "" then
    return nil
  end
  local trimmed = strtrim(s)
  local lower = strlower(trimmed)
  if SHORT_ORIGIN_NAMES[lower] then
    return SHORT_ORIGIN_NAMES[lower]
  end
  if #trimmed > 14 then
    return trimmed:sub(1, 13) .. "."
  end
  return trimmed
end

local function addNameVariant(set, name)
  local norm = normalizeZoneName(name)
  if norm then
    set[norm] = true
  end
end

-- Build a snapshot of the player's current open-world zone or dungeon/raid instance.
function Matcher.GetCurrentLocation()
  local loc = {
    isDungeon = false,
    instanceID = nil,
    displayName = nil,
    mapIDs = {},
    nameSet = {},
  }

  local inInstance, instanceType = false, "none"
  if IsInInstance then
    inInstance, instanceType = IsInInstance()
  end

  if inInstance and (instanceType == "party" or instanceType == "raid") then
    loc.isDungeon = true
    local instanceName, instanceID
    if GetInstanceInfo then
      local name, _, _, _, _, _, _, id = GetInstanceInfo()
      instanceName = safeString(name)
      if type(id) == "number" then
        instanceID = id
      end
    end
    local zoneText = GetRealZoneText and safeString(GetRealZoneText()) or nil
    local fallbackZone = GetZoneText and safeString(GetZoneText()) or nil

    local resolvedID = ns.DungeonData and ns.DungeonData.ResolveInstanceID(instanceID, instanceName or zoneText) or instanceID
    local dungeonDisplay = ns.DungeonData and resolvedID and ns.DungeonData.GetDungeonName(resolvedID) or nil
    loc.instanceID = resolvedID
    loc.displayName = instanceName
      or dungeonDisplay
      or zoneText
      or fallbackZone
      or ns.L.UNKNOWN_ZONE

    addNameVariant(loc.nameSet, instanceName)
    addNameVariant(loc.nameSet, dungeonDisplay)
    if not instanceName and not dungeonDisplay then
      addNameVariant(loc.nameSet, zoneText)
      addNameVariant(loc.nameSet, fallbackZone)
    end
  end

  local bestMapID = C_Map and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player") or nil
  if type(bestMapID) == "number" and bestMapID > 0 then
    loc.mapIDs[#loc.mapIDs + 1] = bestMapID
    local mapInfo = C_Map.GetMapInfo and C_Map.GetMapInfo(bestMapID) or nil
    if mapInfo then
      local mapName = safeString(mapInfo.name)
      local microType = Enum and Enum.UIMapType and Enum.UIMapType.Micro or 5
      local zoneType = Enum and Enum.UIMapType and Enum.UIMapType.Zone or 3

      -- If player is in a cave/building micro-map, include the parent Zone map too.
      if mapInfo.mapType == microType and type(mapInfo.parentMapID) == "number" and mapInfo.parentMapID > 0 then
        local parentInfo = C_Map.GetMapInfo(mapInfo.parentMapID)
        if parentInfo and parentInfo.mapType == zoneType then
          loc.mapIDs[#loc.mapIDs + 1] = mapInfo.parentMapID
          local parentName = safeString(parentInfo.name)
          if not loc.isDungeon and parentName and parentName ~= "" then
            loc.displayName = parentName
          end
          addNameVariant(loc.nameSet, parentName)
        end
      end

      if not loc.isDungeon then
        if not loc.displayName and mapName and mapName ~= "" then
          loc.displayName = mapName
        end
        addNameVariant(loc.nameSet, mapName)
      end
    end
  end

  if not loc.isDungeon then
    local realZone = GetRealZoneText and safeString(GetRealZoneText()) or nil
    local zoneText = GetZoneText and safeString(GetZoneText()) or nil
    addNameVariant(loc.nameSet, realZone)
    addNameVariant(loc.nameSet, zoneText)
    if not loc.displayName or loc.displayName == "" then
      loc.displayName = (realZone and realZone ~= "" and realZone)
        or (zoneText and zoneText ~= "" and zoneText)
        or ns.L.UNKNOWN_ZONE
    end
  end

  return loc
end

local function collectOnMapQuestIDs(mapIDs)
  local onMap = {}
  if not (C_QuestLog and C_QuestLog.GetQuestsOnMap) then
    return onMap
  end
  for _, mapID in ipairs(mapIDs) do
    local ok, pois = pcall(C_QuestLog.GetQuestsOnMap, mapID)
    if ok and type(pois) == "table" then
      for _, poi in ipairs(pois) do
        if poi and type(poi.questID) == "number" and poi.questID > 0 then
          onMap[poi.questID] = true
        end
      end
    end
  end
  return onMap
end

local function hasWaypointOnMaps(questID, mapIDs)
  if not (C_QuestLog and C_QuestLog.GetNextWaypointForMap) then
    return false
  end
  for _, mapID in ipairs(mapIDs) do
    local ok, x, y = pcall(C_QuestLog.GetNextWaypointForMap, questID, mapID)
    if ok and type(x) == "number" and type(y) == "number" then
      return true
    end
  end
  return false
end

local function objectivesMentionZone(objectives, nameSet)
  if type(objectives) ~= "table" then
    return false
  end
  for _, obj in ipairs(objectives) do
    local text = safeString(obj and obj.text)
    if text then
      local lower = strlower(text)
      for normName in pairs(nameSet) do
        if #normName >= 4 and lower:find(normName, 1, true) then
          return true
        end
      end
    end
  end
  return false
end

local function readQuestObjectives(questID)
  local list = {}
  if not (C_QuestLog and C_QuestLog.GetQuestObjectives) then
    return list
  end
  local ok, raw = pcall(C_QuestLog.GetQuestObjectives, questID)
  if not ok or type(raw) ~= "table" then
    return list
  end
  for _, obj in ipairs(raw) do
    if obj then
      local text = safeString(obj.text)
      if text and text ~= "" then
        list[#list + 1] = {
          text = text,
          finished = obj.finished == true,
          numFulfilled = type(obj.numFulfilled) == "number" and obj.numFulfilled or 0,
          numRequired = type(obj.numRequired) == "number" and obj.numRequired or 0,
        }
      end
    end
  end
  return list
end

local function readSpecialItem(questLogIndex, isComplete)
  if not (questLogIndex and GetQuestLogSpecialItemInfo) then
    return nil
  end
  local ok, link, icon, charges, showWhenComplete = pcall(GetQuestLogSpecialItemInfo, questLogIndex)
  if not ok or not link then
    return nil
  end
  if isComplete and not showWhenComplete then
    return nil
  end
  return {
    link = link,
    icon = icon,
    charges = charges,
    questLogIndex = questLogIndex,
  }
end

-- Query Forever's active quest timers table: { [questID] = remainingSeconds }, okFlag.
function Matcher.GetActiveTimerMap()
  local timers = {}
  if not (C_QuestLog and C_QuestLog.GetQuestTimers) then
    return timers, false
  end
  local ok, raw = pcall(C_QuestLog.GetQuestTimers)
  if not ok or type(raw) ~= "table" then
    return timers, false
  end
  for _, info in ipairs(raw) do
    if type(info) == "table" then
      local qid = safeNumber(info.questID)
      local remaining = safeNumber(info.questTimer)
      if qid and qid > 0 and remaining and remaining >= 0 then
        timers[qid] = remaining
      end
    end
  end
  return timers, true
end

local function readQuestTimer(questID, timerMap, now, isFailed)
  if isFailed then
    return nil
  end
  local remainingFromList = timerMap and timerMap[questID] or nil
  local totalTime = nil
  local fallbackRemaining = nil

  if C_QuestLog and C_QuestLog.GetTimeAllowed then
    local ok, total, elapsed = pcall(C_QuestLog.GetTimeAllowed, questID)
    if ok then
      total = safeNumber(total)
      elapsed = safeNumber(elapsed)
      if total and total > 0 then
        totalTime = total
        if elapsed and elapsed >= 0 and elapsed < total then
          fallbackRemaining = total - elapsed
        end
      end
    end
  end

  if remainingFromList ~= nil then
    return {
      remaining = remainingFromList,
      totalTime = totalTime,
      sampledAt = now,
      source = "timers",
    }
  end
  if fallbackRemaining ~= nil then
    return {
      remaining = fallbackRemaining,
      totalTime = totalTime,
      sampledAt = now,
      source = "allowed",
    }
  end
  return nil
end

local function resolveQuestLevel(questID, info)
  local level = info and (safeNumber(info.level) or safeNumber(info.difficultyLevel)) or nil
  if level and level > 0 then
    return level
  end
  if C_QuestLog and C_QuestLog.GetQuestDifficultyLevel then
    local ok, diffLevel = pcall(C_QuestLog.GetQuestDifficultyLevel, questID)
    if ok then
      local n = safeNumber(diffLevel)
      if n and n > 0 then
        return n
      end
    end
  end
  return 0
end

local function isQuestElite(questID, info)
  if info and (safeNumber(info.suggestedGroup) or 0) > 1 then
    return true
  end
  if C_QuestLog and C_QuestLog.GetQuestTagInfo then
    local ok, tagInfo = pcall(C_QuestLog.GetQuestTagInfo, questID)
    if ok and type(tagInfo) == "table" and tagInfo.isElite == true then
      return true
    end
  end
  if C_QuestLog and C_QuestLog.GetSuggestedGroupSize then
    local ok, g = pcall(C_QuestLog.GetSuggestedGroupSize, questID)
    if ok and (safeNumber(g) or 0) > 1 then
      return true
    end
  end
  return false
end

local function buildQuestEntry(questID, logIndex, title, info, headerTitle, loc, isPinned, matchReason, timer, isFailed, preloadedObjectives)
  local isComplete = C_QuestLog.IsComplete and C_QuestLog.IsComplete(questID) == true or false
  local failed = isFailed
  if failed == nil then
    failed = C_QuestLog.IsFailed and C_QuestLog.IsFailed(questID) == true or false
  end
  local objectives = preloadedObjectives or readQuestObjectives(questID)
  local normHeader = normalizeZoneName(headerTitle)
  local headerMatchesZone = normHeader ~= nil and loc.nameSet[normHeader] == true
  local originTag = nil
  if not headerMatchesZone and headerTitle then
    originTag = Matcher.ShortenOrigin(headerTitle)
  end

  return {
    questID = questID,
    questLogIndex = logIndex,
    title = title or ("Quest #" .. tostring(questID)),
    level = resolveQuestLevel(questID, info),
    isElite = isQuestElite(questID, info),
    headerTitle = headerTitle,
    originTag = originTag,
    isComplete = isComplete,
    isFailed = failed,
    isPinned = isPinned == true,
    matchReason = matchReason,
    objectives = objectives,
    specialItem = readSpecialItem(logIndex, isComplete),
    timer = failed and nil or timer,
  }
end

-- Returns { location = loc, activeQuests = {...}, pinnedQuests = {...}, allMatchedIDs = { [id]=true } }
function Matcher.CollectQuests(pinnedSet)
  pinnedSet = pinnedSet or {}
  local now = GetTime and GetTime() or 0
  local loc = Matcher.GetCurrentLocation()
  local onMap = collectOnMapQuestIDs(loc.mapIDs)
  local timerMap = Matcher.GetActiveTimerMap()

  local activeQuests = {}
  local pinnedQuests = {}
  local allMatchedIDs = {}
  local seenQuestIDs = {}

  if C_QuestLog and C_QuestLog.GetNumQuestLogEntries and C_QuestLog.GetInfo then
    local numEntries = C_QuestLog.GetNumQuestLogEntries() or 0
    local currentHeader = nil

    for i = 1, numEntries do
      local info = C_QuestLog.GetInfo(i)
      if info then
        if info.isHeader then
          currentHeader = safeString(info.title)
        elseif type(info.questID) == "number" and info.questID > 0 and not info.isHidden and not info.isInternalOnly then
          local qid = info.questID
          seenQuestIDs[qid] = true

          local isPinned = pinnedSet[qid] == true
          local isFailed = C_QuestLog.IsFailed and C_QuestLog.IsFailed(qid) == true or false
          local timer = readQuestTimer(qid, timerMap, now, isFailed)
          local normHeader = normalizeZoneName(currentHeader)
          local headerMatches = normHeader ~= nil and loc.nameSet[normHeader] == true
          local matchReason = nil
          local preloadedObjectives = nil

          if loc.isDungeon then
            if headerMatches then
              matchReason = "dungeon_header"
            elseif ns.DungeonData and ns.DungeonData.IsQuestInDungeon(qid, loc.instanceID, loc.displayName) then
              matchReason = "dungeon_table"
            elseif onMap[qid] then
              matchReason = "map_poi"
            else
              local objs = readQuestObjectives(qid)
              if objectivesMentionZone(objs, loc.nameSet) then
                matchReason = "dungeon_objective"
                preloadedObjectives = objs
              end
            end
          else
            if headerMatches then
              matchReason = "zone_header"
            elseif onMap[qid] then
              matchReason = "map_poi"
            elseif hasWaypointOnMaps(qid, loc.mapIDs) then
              matchReason = "waypoint"
            end
          end

          if not matchReason and timer then
            matchReason = "timed"
          end

          if matchReason then
            local entry = buildQuestEntry(
              qid,
              info.questLogIndex or i,
              safeString(info.title),
              info,
              currentHeader,
              loc,
              isPinned,
              matchReason,
              timer,
              isFailed,
              preloadedObjectives
            )
            activeQuests[#activeQuests + 1] = entry
            allMatchedIDs[qid] = true
          elseif isPinned then
            local entry = buildQuestEntry(
              qid,
              info.questLogIndex or i,
              safeString(info.title),
              info,
              currentHeader,
              loc,
              true,
              "pinned",
              timer,
              isFailed,
              preloadedObjectives
            )
            pinnedQuests[#pinnedQuests + 1] = entry
            allMatchedIDs[qid] = true
          end
        end
      end
    end
  end

  -- Catch quests returned by GetQuestsOnMap, active timers, or pinned whose Quest Log header is collapsed.
  local extraIDs = {}
  for qid in pairs(onMap) do
    if not seenQuestIDs[qid] and C_QuestLog and C_QuestLog.IsOnQuest and C_QuestLog.IsOnQuest(qid) then
      extraIDs[#extraIDs + 1] = { id = qid, reason = "map_poi" }
      seenQuestIDs[qid] = true
    end
  end
  for qid in pairs(timerMap) do
    local isFailed = C_QuestLog and C_QuestLog.IsFailed and C_QuestLog.IsFailed(qid) == true or false
    if not seenQuestIDs[qid] and not isFailed and C_QuestLog and C_QuestLog.IsOnQuest and C_QuestLog.IsOnQuest(qid) then
      extraIDs[#extraIDs + 1] = { id = qid, reason = "timed" }
      seenQuestIDs[qid] = true
    end
  end
  for qid in pairs(pinnedSet) do
    if not seenQuestIDs[qid] and C_QuestLog and C_QuestLog.IsOnQuest and C_QuestLog.IsOnQuest(qid) then
      extraIDs[#extraIDs + 1] = { id = qid, reason = "pinned" }
      seenQuestIDs[qid] = true
    end
  end

  table.sort(extraIDs, function(a, b)
    return a.id < b.id
  end)

  for _, item in ipairs(extraIDs) do
    local qid = item.id
    local logIdx = C_QuestLog.GetLogIndexForQuestID and C_QuestLog.GetLogIndexForQuestID(qid) or nil
    local qInfo = (logIdx and C_QuestLog.GetInfo) and C_QuestLog.GetInfo(logIdx) or nil
    local title = (qInfo and safeString(qInfo.title))
      or (C_QuestLog.GetTitleForQuestID and safeString(C_QuestLog.GetTitleForQuestID(qid)))
      or nil
    local headerTitle = nil
    if C_QuestLog.GetHeaderIndexForQuest and C_QuestLog.GetInfo then
      local hIdx = C_QuestLog.GetHeaderIndexForQuest(qid)
      if hIdx then
        local hInfo = C_QuestLog.GetInfo(hIdx)
        if hInfo then
          headerTitle = safeString(hInfo.title)
        end
      end
    end
    local isFailed = C_QuestLog.IsFailed and C_QuestLog.IsFailed(qid) == true or false
    local timer = readQuestTimer(qid, timerMap, now, isFailed)
    local entry = buildQuestEntry(qid, logIdx, title, qInfo, headerTitle, loc, pinnedSet[qid] == true, item.reason, timer, isFailed)
    if item.reason == "pinned" then
      pinnedQuests[#pinnedQuests + 1] = entry
    else
      activeQuests[#activeQuests + 1] = entry
    end
    allMatchedIDs[qid] = true
  end

  return {
    location = loc,
    activeQuests = activeQuests,
    pinnedQuests = pinnedQuests,
    allMatchedIDs = allMatchedIDs,
  }
end

Matcher.normalizeZoneName = normalizeZoneName
ns.Matcher = Matcher
