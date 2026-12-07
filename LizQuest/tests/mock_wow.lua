-- Mock WoW Forever API for running LizQuest tests under LuaJIT.
local mock = {}
_G.mock = mock

_G.strlower = string.lower
_G.strtrim = function(s) return (s:gsub("^%s+", ""):gsub("%s+$", "")) end
_G.STANDARD_TEXT_FONT = "Fonts\\FRIZQT__.TTF"
_G.Constants = { QuestWatchConsts = { MAX_QUEST_WATCHES = 25 } }
_G.QuestWatchConsts = _G.Constants.QuestWatchConsts
_G.Enum = { UIMapType = { Cosmic = 0, World = 1, Continent = 2, Zone = 3, Dungeon = 4, Micro = 5, Orphan = 6 } }

function _G.GetLocale() return "enUS" end
function _G.GetTime() return mock.now end
function _G.InCombatLockdown() return mock.inCombat end
function _G.IsInInstance() return mock.inInstance, mock.instanceType end
function _G.GetInstanceInfo() return mock.instanceName, mock.instanceType, 1, "Normal", 5, 0, false, mock.instanceID end
function _G.GetRealZoneText() return mock.realZoneText end
function _G.GetZoneText() return mock.zoneText end
function _G.IsInGroup() return mock.inGroup end
function _G.IsShiftKeyDown() return mock.shiftDown end
function _G.UnitLevel(unit) return unit == "player" and mock.playerLevel or 0 end
function _G.GetQuestDifficultyColor(level)
  if mock.difficultyColorFn then
    return mock.difficultyColorFn(level)
  end
  return nil
end
function _G.issecretvalue(v) return v == mock.secretSentinel end

function _G.hooksecurefunc(tbl, name, hookFn)
  if type(tbl) == "string" then
    hookFn, name, tbl = name, tbl, _G
  end
  local orig = tbl[name]
  tbl[name] = function(...)
    local res = { orig(...) }
    hookFn(...)
    return unpack(res)
  end
end

local function makeTexture()
  local tex = { shown = true, color = { 0, 0, 0, 0 } }
  function tex.SetAllPoints() end
  function tex:SetPoint(...) self.point = { ... } end
  function tex:ClearAllPoints() self.point = nil end
  function tex:SetSize(w, h) self.width, self.height = w, h end
  function tex:SetWidth(w) self.width = w end
  function tex:SetHeight(h) self.height = h end
  function tex:SetColorTexture(r, g, b, a) self.color = { r, g, b, a } end
  function tex:SetTexture(t) self.texture = t end
  function tex:SetAtlas(a) self.atlas = a end
  function tex:SetDesaturated(d) self.desaturated = d end
  function tex:SetBlendMode(m) self.blendMode = m end
  function tex:SetAlpha(a) self.alpha = a end
  function tex:SetTexCoord(...) self.texCoord = { ... } end
  function tex:Show() self.shown = true end
  function tex:Hide() self.shown = false end
  function tex:IsShown() return self.shown end
  return tex
end

local function makeFontString()
  local fs = { text = "", shown = true, r = 1, g = 1, b = 1, a = 1 }
  function fs:SetFont(...) self.fontArgs = { ... } end
  function fs:SetPoint(...) self.point = { ... } end
  function fs:ClearAllPoints() self.point = nil end
  function fs:SetWidth(w) self.width = w end
  function fs:SetJustifyH(j) self.justifyH = j end
  function fs:SetWordWrap(w) self.wordWrap = w end
  function fs:SetShadowOffset(x, y) self.shadowOffset = { x, y } end
  function fs:SetShadowColor(r, g, b, a) self.shadowColor = { r, g, b, a } end
  function fs:SetTextColor(r, g, b, a) self.r, self.g, self.b, self.a = r, g, b, a end
  function fs:SetText(t) self.text = t end
  function fs:GetText() return self.text end
  function fs:GetStringWidth() return #(self.text or "") * 6 end
  function fs:GetStringHeight() return (self.fontArgs and self.fontArgs[2] or 12) + 3 end
  function fs:GetHeight() return self.mockHeight or self:GetStringHeight() end
  function fs:Show() self.shown = true end
  function fs:Hide() self.shown = false end
  function fs:IsShown() return self.shown end
  return fs
end

function _G.CreateFrame(frameType, name, parent, template)
  local frame = {
    frameType = frameType, name = name, parent = parent, template = template,
    events = {}, scripts = {}, attributes = {}, textures = {}, fontStrings = {},
    shown = true, alpha = 1, width = 100, height = 100, scroll = 0, scrollRange = 0,
  }
  function frame:RegisterEvent(event) self.events[event] = true end
  function frame:UnregisterEvent(event) self.events[event] = nil end
  function frame:SetScript(kind, fn) self.scripts[kind] = fn end
  function frame:GetScript(kind) return self.scripts[kind] end
  function frame:HookScript(kind, fn)
    local prev = self.scripts[kind]
    self.scripts[kind] = function(...)
      if prev then prev(...) end
      fn(...)
    end
  end
  function frame:SetSize(w, h) self.width, self.height = w, h end
  function frame:SetWidth(w) self.width = w end
  function frame:SetHeight(h) self.height = h end
  function frame:GetHeight() return self.height end
  function frame:GetLeft() return self.mockLeft or 1000 end
  function frame:GetTop()
    if self.mockTop then return self.mockTop end
    if self.point and self.point[1] == "TOPLEFT" and type(self.point[5]) == "number" then
      return 700 + self.point[5]
    end
    return 700
  end
  function frame:GetBottom() return self.mockBottom or (self:GetTop() - self.height) end
  function frame:SetParent(p)
    if mock.inCombat and self.protectedParent then
      error("Blocked SetParent during combat!")
    end
    self.parent = p
  end
  function frame:GetParent() return self.parent end
  function frame:SetAllPoints(target) self.allPointsTarget = target or self.parent end
  function frame:SetPoint(...) self.point = { ... } end
  function frame:GetPoint()
    if self.point then
      return self.point[1], self.point[2], self.point[3], self.point[4], self.point[5]
    end
    return "TOPRIGHT", _G.UIParent, "TOPRIGHT", -60, -210
  end
  function frame:ClearAllPoints() self.point = nil end
  function frame:SetFrameStrata(s) self.strata = s end
  function frame:SetFrameLevel(l) self.frameLevel = l end
  function frame:GetFrameLevel() return self.frameLevel or 1 end
  function frame:SetText(t) self.text = t end
  function frame:GetText() return self.text end
  function frame:SetClampedToScreen(c) self.clamped = c end
  function frame:SetMovable(m) self.movable = m end
  function frame:StartMoving() self.moving = true end
  function frame:StopMovingOrSizing() self.moving = false end
  function frame:EnableMouse(e) self.mouseEnabled = e end
  function frame:EnableMouseWheel(e) self.wheelEnabled = e end
  function frame:RegisterForDrag(...) self.dragButtons = { ... } end
  function frame:RegisterForClicks(...) self.clickButtons = { ... } end
  function frame:SetAttribute(k, v)
    if mock.inCombat and self.template == "SecureActionButtonTemplate" then
      error("Blocked SetAttribute on SecureActionButtonTemplate during combat!")
    end
    self.attributes[k] = v
  end
  function frame:GetAttribute(k) return self.attributes[k] end
  function frame:SetScrollChild(child) self.scrollChild = child end
  function frame:GetVerticalScroll() return self.scroll end
  function frame:SetVerticalScroll(v) self.scroll = v end
  function frame:GetVerticalScrollRange() return self.scrollRange end
  function frame:Show()
    local wasShown = self.shown
    self.shown = true
    if not wasShown and self.scripts.OnShow then
      self.scripts.OnShow(self)
    end
  end
  function frame:Hide()
    local wasShown = self.shown
    self.shown = false
    if wasShown and self.scripts.OnHide then
      self.scripts.OnHide(self)
    end
  end
  function frame:SetShown(shown) if shown then self:Show() else self:Hide() end end
  function frame:IsShown() return self.shown end
  function frame:IsVisible()
    if not self.shown then return false end
    local p = self.parent
    while p and type(p) == "table" and p.IsShown do
      if not p:IsShown() then return false end
      p = p.parent
    end
    return true
  end
  function frame:SetAlpha(a) self.alpha = a end
  function frame:GetAlpha() return self.alpha end
  function frame:CreateTexture()
    local tex = makeTexture()
    self.textures[#self.textures + 1] = tex
    return tex
  end
  function frame:CreateFontString()
    local fs = makeFontString()
    self.fontStrings[#self.fontStrings + 1] = fs
    return fs
  end

  mock.frames[#mock.frames + 1] = frame
  if name then
    mock.namedFrames[name] = frame
    _G[name] = frame
  end
  return frame
end

_G.UIParent = {}

_G.C_Map = {
  GetBestMapForUnit = function(unit) return unit == "player" and mock.playerMapID or nil end,
  GetMapInfo = function(mapID) return mock.mapInfos[mapID] end,
}

_G.C_QuestLog = {
  GetNumQuestLogEntries = function() return #mock.questLog, #mock.questLog end,
  GetInfo = function(index) return mock.questLog[index] end,
  GetQuestsOnMap = function(mapID) return mock.mapPOIs[mapID] end,
  GetNextWaypointForMap = function(questID, mapID)
    local wp = mock.waypoints[questID]
    if wp and wp.mapID == mapID then return wp.x, wp.y end
    return nil
  end,
  GetQuestObjectives = function(questID) return mock.objectives[questID] or {} end,
  GetQuestTimers = function()
    local out = {}
    for _, t in ipairs(mock.questTimers) do
      out[#out + 1] = { questID = t.questID, questTimer = t.questTimer }
    end
    return out
  end,
  GetTimeAllowed = function(questID)
    local t = mock.timeAllowed[questID]
    if t then
      return t.total, t.elapsed
    end
    return nil
  end,
  IsComplete = function(questID) return mock.completed[questID] == true end,
  IsFailed = function(questID) return mock.failed[questID] == true end,
  IsOnQuest = function(questID) return mock.onQuest[questID] == true end,
  GetLogIndexForQuestID = function(questID)
    for i, entry in ipairs(mock.questLog) do
      if not entry.isHeader and entry.questID == questID then return i end
    end
    return nil
  end,
  GetTitleForQuestID = function(questID) return mock.titles[questID] end,
  GetHeaderIndexForQuest = function(questID) return mock.questHeaderIndex[questID] end,
  GetNumQuestWatches = function() return #mock.watchedOrder end,
  GetQuestIDForQuestWatchIndex = function(idx) return mock.watchedOrder[idx] end,
  GetQuestWatchType = function(questID) return mock.watchedSet[questID] and 0 or nil end,
  AddQuestWatch = function(questID)
    if mock.watchedSet[questID] then return false end
    mock.watchedSet[questID] = true
    mock.watchedOrder[#mock.watchedOrder + 1] = questID
    mock.watchOps[#mock.watchOps + 1] = { op = "add", questID = questID }
    mock.fireEvent("QUEST_WATCH_LIST_CHANGED", questID, true)
    return true
  end,
  RemoveQuestWatch = function(questID)
    if not mock.watchedSet[questID] then return false end
    mock.watchedSet[questID] = nil
    for i, id in ipairs(mock.watchedOrder) do
      if id == questID then table.remove(mock.watchedOrder, i) break end
    end
    mock.watchOps[#mock.watchOps + 1] = { op = "remove", questID = questID }
    mock.fireEvent("QUEST_WATCH_LIST_CHANGED", questID, false)
    return true
  end,
  IsPushableQuest = function(questID) return mock.pushable[questID] == true end,
  CanAbandonQuest = function(questID) return mock.abandonable[questID] ~= false end,
  GetSelectedQuest = function() return mock.selectedQuestID or 0 end,
  SetSelectedQuest = function(questID) mock.selectedQuestID = questID end,
  SetAbandonQuest = function() mock.abandonPrepared = mock.selectedQuestID end,
  GetQuestTagInfo = function(questID) return mock.questTags[questID] end,
  GetSuggestedGroupSize = function(questID) return mock.suggestedGroup[questID] or 0 end,
  GetQuestDifficultyLevel = function(questID) return mock.difficultyLevels[questID] or 0 end,
  GetRequiredMoney = function(questID) return mock.requiredMoney[questID] or 0 end,
  GetNextWaypointText = function(questID) return mock.waypointTexts[questID] end,
}

_G.C_SuperTrack = {
  GetSuperTrackedQuestID = function() return mock.superTrackedID end,
  SetSuperTrackedQuestID = function(qid) mock.superTrackedID = qid end,
}

_G.C_Timer = {
  NewTimer = function(delay, callback)
    local handle = { fireAt = mock.now + delay, callback = callback, cancelled = false }
    function handle:Cancel() self.cancelled = true end
    mock.timers[#mock.timers + 1] = handle
    return handle
  end,
  After = function(delay, callback)
    local handle = { fireAt = mock.now + delay, callback = callback, cancelled = false }
    function handle:Cancel() self.cancelled = true end
    mock.timers[#mock.timers + 1] = handle
    return handle
  end,
}

function _G.GetQuestLogQuestText()
  local qid = mock.selectedQuestID
  local entry = qid and mock.questTexts[qid] or nil
  if entry then
    return entry.description, entry.objectiveSummary
  end
  return nil, nil
end

function _G.GetQuestLogCompletionText(logIndex)
  local info = logIndex and mock.questLog[logIndex] or nil
  local qid = info and info.questID or mock.selectedQuestID
  return qid and mock.completionTexts[qid] or nil
end

function _G.GetQuestLogRewardXP(questID)
  return mock.rewardXP[questID or mock.selectedQuestID] or 0
end

function _G.GetQuestLogRewardMoney(questID)
  return mock.rewardMoney[questID or mock.selectedQuestID] or 0
end

function _G.GetNumQuestLogRewards(questID)
  local list = mock.rewardItems[questID or mock.selectedQuestID]
  return list and #list or 0
end

function _G.GetQuestLogRewardInfo(index, questID)
  local list = mock.rewardItems[questID or mock.selectedQuestID]
  local item = list and list[index]
  if not item then return nil end
  return item.name, item.texture, item.count, item.quality, true, item.itemID
end

function _G.GetNumQuestLogChoices(questID)
  local list = mock.choiceItems[questID or mock.selectedQuestID]
  return list and #list or 0
end

function _G.GetQuestLogChoiceInfo(index)
  local list = mock.choiceItems[mock.selectedQuestID]
  local item = list and list[index]
  if not item then return nil end
  return item.name, item.texture, item.count, item.quality, true, item.itemID
end

function _G.GetQuestLogSpecialItemInfo(logIndex)
  local item = mock.specialItems[logIndex]
  if not item then return nil end
  return item.link, item.icon, item.charges, item.showWhenComplete
end

function _G.GetQuestLogSpecialItemCooldown(logIndex)
  local cd = mock.specialItemCooldowns[logIndex]
  if not cd then return 0, 0, 1 end
  return cd.start, cd.duration, cd.enable
end

function _G.CooldownFrame_Set(frame, start, duration, enable)
  frame.lastCooldown = { start = start, duration = duration, enable = enable }
end

function _G.GetQuestLink(questID)
  return "|cffffff00|Hquest:" .. tostring(questID) .. ":15|h[" .. tostring(mock.titles[questID] or "Quest") .. "]|h|r"
end

function _G.QuestMapFrame_OpenToQuestDetails(questID)
  if mock.inCombat then
    error("ADDON_ACTION_BLOCKED: QuestMapFrame_OpenToQuestDetails during combat!")
  end
  mock.openedQuestLogIDs[#mock.openedQuestLogIDs + 1] = questID
end

function _G.QuestLogPushQuest()
  mock.pushedQuestIDs[#mock.pushedQuestIDs + 1] = mock.selectedQuestID
end

function _G.StaticPopup_Show(which, arg1)
  mock.popups[#mock.popups + 1] = { which = which, arg1 = arg1 }
end

_G.ChatFrameUtil = {
  InsertLink = function(link) mock.chatLinks[#mock.chatLinks + 1] = link end,
}

_G.Menu = {
  ModifyMenu = function(tag, cb)
    mock.menuModifiers[tag] = mock.menuModifiers[tag] or {}
    mock.menuModifiers[tag][#mock.menuModifiers[tag] + 1] = cb
  end,
}

_G.MenuUtil = {
  CreateContextMenu = function(owner, generator)
    local items = {}
    local tag = nil
    local root = {
      SetTag = function(_, t) tag = t end,
      CreateTitle = function(_, text) items[#items + 1] = { kind = "title", text = text } end,
      CreateButton = function(_, text, fn) items[#items + 1] = { kind = "button", text = text, fn = fn } end,
      CreateDivider = function() items[#items + 1] = { kind = "divider" } end,
    }
    generator(owner, root)
    if tag and mock.menuModifiers[tag] then
      for _, cb in ipairs(mock.menuModifiers[tag]) do cb(owner, root) end
    end
    mock.lastMenu = items
  end,
}

_G.GameTooltip = {
  SetOwner = function(_, owner) mock.tooltipOwner = owner end,
  IsOwned = function(_, owner) return mock.tooltipOwner == owner end,
  SetText = function(_, t) mock.lastTooltip = t; mock.lastTooltipLines = { t } end,
  AddLine = function(_, t) mock.lastTooltipLines = mock.lastTooltipLines or {}; mock.lastTooltipLines[#mock.lastTooltipLines + 1] = t end,
  SetQuestLogSpecialItem = function(_, idx) mock.lastTooltip = "specialItem:" .. tostring(idx) end,
  SetHyperlink = function(_, link) mock.lastTooltip = link end,
  Show = function() end,
  Hide = function() mock.tooltipOwner = nil end,
}

_G.Settings = {
  VarType = { Boolean = "boolean", Number = "number", String = "string" },
  RegisterVerticalLayoutCategory = function(name)
    local cat = { name = name, id = #mock.settingsCategories + 1, GetID = function(self) return self.id end }
    mock.settingsCategories[#mock.settingsCategories + 1] = cat
    return cat
  end,
  RegisterAddOnSetting = function(_, variable, key, tbl, varType, label, defaultVal)
    local setting = { variable = variable, key = key, tbl = tbl, varType = varType, label = label, defaultVal = defaultVal, callbacks = {} }
    function setting:SetValueChangedCallback(fn) self.callbacks[#self.callbacks + 1] = fn end
    mock.settingsRegistered[#mock.settingsRegistered + 1] = setting
    return setting
  end,
  CreateCheckbox = function(_, setting, tooltip)
    mock.settingsControls[#mock.settingsControls + 1] = { kind = "checkbox", setting = setting, tooltip = tooltip }
  end,
  CreateSliderOptions = function(minVal, maxVal, step)
    local opts = { minVal = minVal, maxVal = maxVal, step = step }
    function opts.SetLabelFormatter() end
    return opts
  end,
  CreateSlider = function(_, setting, opts, tooltip)
    mock.settingsControls[#mock.settingsControls + 1] = { kind = "slider", setting = setting, opts = opts, tooltip = tooltip }
  end,
  RegisterAddOnCategory = function(cat) mock.registeredCategories[#mock.registeredCategories + 1] = cat end,
  OpenToCategory = function(id) mock.openedCategoryIds[#mock.openedCategoryIds + 1] = id end,
}

_G.SlashCmdList = {}

function mock.fireEvent(event, ...)
  for _, frame in ipairs(mock.frames) do
    if frame.events[event] and frame.scripts.OnEvent then
      frame.scripts.OnEvent(frame, event, ...)
    end
  end
end

function mock.flushTimers()
  for _ = 1, 20 do
    local due = {}
    for _, t in ipairs(mock.timers) do
      if not t.cancelled then
        t.cancelled = true
        due[#due + 1] = t
      end
    end
    if #due == 0 then break end
    for _, t in ipairs(due) do t.callback() end
  end
end

function mock.setWatched(ids)
  mock.watchedOrder = {}
  mock.watchedSet = {}
  for _, id in ipairs(ids) do
    mock.watchedOrder[#mock.watchedOrder + 1] = id
    mock.watchedSet[id] = true
  end
end

function mock.reset()
  mock.now = 100
  mock.frames = {}
  mock.namedFrames = {}
  mock.timers = {}
  mock.inCombat = false
  mock.inInstance = false
  mock.instanceType = "none"
  mock.instanceName = nil
  mock.instanceID = nil
  mock.realZoneText = "Westfall"
  mock.zoneText = "Westfall"
  mock.playerMapID = 1436
  mock.mapInfos = {
    [1429] = { mapID = 1429, name = "Elwynn Forest", mapType = 3, parentMapID = 1415 },
    [1436] = { mapID = 1436, name = "Westfall", mapType = 3, parentMapID = 1415 },
    [1453] = { mapID = 1453, name = "Stormwind City", mapType = 3, parentMapID = 1415 },
    [1455] = { mapID = 1455, name = "Ironforge", mapType = 3, parentMapID = 1415 },
    [9001] = { mapID = 9001, name = "Jangolode Mine", mapType = 5, parentMapID = 1436 },
  }
  mock.questLog = {}
  mock.mapPOIs = {}
  mock.waypoints = {}
  mock.objectives = {}
  mock.questTimers = {}
  mock.timeAllowed = {}
  mock.completed = {}
  mock.failed = {}
  mock.onQuest = {}
  mock.titles = {}
  mock.questHeaderIndex = {}
  mock.watchedOrder = {}
  mock.watchedSet = {}
  mock.watchOps = {}
  mock.pushable = {}
  mock.abandonable = {}
  mock.specialItems = {}
  mock.specialItemCooldowns = {}
  mock.questTexts = {}
  mock.completionTexts = {}
  mock.questTags = {}
  mock.suggestedGroup = {}
  mock.difficultyLevels = {}
  mock.playerLevel = 15
  mock.difficultyColorFn = nil
  mock.requiredMoney = {}
  mock.waypointTexts = {}
  mock.rewardXP = {}
  mock.rewardMoney = {}
  mock.rewardItems = {}
  mock.choiceItems = {}
  mock.inGroup = false
  mock.shiftDown = false
  mock.superTrackedID = 0
  mock.selectedQuestID = nil
  mock.abandonPrepared = nil
  mock.openedQuestLogIDs = {}
  mock.pushedQuestIDs = {}
  mock.popups = {}
  mock.chatLinks = {}
  mock.lastMenu = nil
  mock.menuModifiers = {}
  mock.lastTooltip = nil
  mock.lastTooltipLines = nil
  mock.tooltipOwner = nil
  mock.secretSentinel = {}
  mock.settingsCategories = {}
  mock.settingsRegistered = {}
  mock.settingsControls = {}
  mock.registeredCategories = {}
  mock.openedCategoryIds = {}

  _G.LizQuestDB = nil
  _G.SlashCmdList = {}
  _G.QuestScrollFrame, _G.QuestMapFrame, _G.QuestLogPopupDetailFrame = nil, nil, nil
  _G.QuestLogQuests_Update, _G.QuestMapFrame_ShowQuestDetails, _G.QuestMapFrame_UpdateQuestDetailsButtons = nil, nil, nil
  _G.PlaySound, _G.SOUNDKIT = nil, nil

  _G.UIParentRightManagedFrameContainer = _G.CreateFrame("Frame", "UIParentRightManagedFrameContainer", _G.UIParent)
  _G.ObjectiveTrackerFrame = _G.CreateFrame("Frame", "ObjectiveTrackerFrame", _G.UIParentRightManagedFrameContainer)
  _G.ObjectiveTrackerFrame.shown, _G.ObjectiveTrackerFrame.alpha = true, 1
  _G.ObjectiveTrackerFrame.Header = _G.CreateFrame("Frame", nil, _G.ObjectiveTrackerFrame)
  _G.ObjectiveTrackerFrame.Header.MinimizeButton = _G.CreateFrame("Button", nil, _G.ObjectiveTrackerFrame.Header)
  _G.ObjectiveTrackerFrame.Header.MinimizeButton.mouseEnabled = true
  local rawUpdate = function(self) self.Header:Show(); self:Show() end
  _G.ObjectiveTrackerFrame.Update = rawUpdate
  -- Simulate DirtiableMixin capturing original Update closure before addons load.
  _G.ObjectiveTrackerFrame._dirtyUpdateClosure = function() rawUpdate(_G.ObjectiveTrackerFrame) end
  _G.ObjectiveTrackerManager = {
    containers = { [_G.ObjectiveTrackerFrame] = true },
    Init = function(self) self:AddContainer(_G.ObjectiveTrackerFrame); self:SetModuleContainer({}, _G.ObjectiveTrackerFrame); self:UpdateAll() end,
    AddContainer = function(self, container) self.containers[container] = true end,
    SetModuleContainer = function() end,
    UpdateAll = function() _G.ObjectiveTrackerFrame:Update() end,
  }
  _G.EditModeManagerFrame = _G.CreateFrame("Frame", "EditModeManagerFrame", _G.UIParent)
  _G.EditModeManagerFrame.editModeActive = false
  function _G.EditModeManagerFrame:IsEditModeActive() return self.editModeActive end
  _G.EditModeManagerFrame:Hide()
end

mock.reset()
