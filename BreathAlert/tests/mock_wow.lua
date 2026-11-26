-- Mock WoW Forever API for running BreathAlert tests under LuaJIT.
local mock = {}
_G.mock = mock

_G.strlower = string.lower
_G.strtrim = function(s)
  return (s:gsub("^%s+", ""):gsub("%s+$", ""))
end

local function makeFontString()
  local fs = { text = "", r = 1, g = 1, b = 1, a = 1 }
  function fs:SetFont(...)
    self.fontArgs = { ... }
  end
  function fs:SetPoint(...)
    self.pointArgs = { ... }
  end
  function fs:SetJustifyH(j)
    self.justifyH = j
  end
  function fs:SetShadowOffset(x, y)
    self.shadowOffset = { x, y }
  end
  function fs:SetShadowColor(r, g, b, a)
    self.shadowColor = { r, g, b, a }
  end
  function fs:SetTextColor(r, g, b, a)
    self.r, self.g, self.b, self.a = r, g, b, a
  end
  function fs:SetText(t)
    self.text = t
  end
  function fs:GetText()
    return self.text
  end
  return fs
end

function _G.CreateFrame(frameType, name, parent)
  local frame = {
    frameType = frameType,
    name = name,
    parent = parent,
    events = {},
    scripts = {},
    fontStrings = {},
    shown = true,
    alpha = 1,
    scale = 1,
  }
  function frame:RegisterEvent(event)
    self.events[event] = true
  end
  function frame:RegisterUnitEvent(event, unit)
    self.events[event] = true
    self.unitEvents = self.unitEvents or {}
    self.unitEvents[event] = unit
  end
  function frame:UnregisterEvent(event)
    self.events[event] = nil
  end
  function frame:SetScript(kind, fn)
    self.scripts[kind] = fn
  end
  function frame:GetScript(kind)
    return self.scripts[kind]
  end
  function frame:SetSize(w, h)
    self.width, self.height = w, h
  end
  function frame:SetPoint(...)
    self.point = { ... }
  end
  function frame:SetFrameStrata(strata)
    self.strata = strata
  end
  function frame:EnableMouse(enabled)
    self.mouseEnabled = enabled
  end
  function frame:Show()
    self.shown = true
    self.shownAt = mock.now
  end
  function frame:Hide()
    self.shown = false
  end
  function frame:IsShown()
    return self.shown
  end
  function frame:SetAlpha(a)
    self.alpha = a
  end
  function frame:GetAlpha()
    return self.alpha
  end
  function frame:SetScale(s)
    self.scale = s
  end
  function frame:GetScale()
    return self.scale
  end
  function frame:CreateFontString()
    local fs = makeFontString()
    self.fontStrings[#self.fontStrings + 1] = fs
    return fs
  end
  mock.frames[#mock.frames + 1] = frame
  if name then
    mock.namedFrames[name] = frame
  end
  return frame
end

_G.UIParent = {}

function _G.GetTime()
  return mock.now
end

function _G.GetMirrorTimerInfo(index)
  local entry = mock.mirrorTimers[index]
  if not entry then
    return "UNKNOWN", 0, 0, 0, 0, ""
  end
  return entry.timer, entry.value, entry.maxValue, entry.scale, entry.paused, entry.label
end

function _G.GetMirrorTimerProgress(timer)
  return mock.mirrorProgress[timer]
end

_G.C_UnitAuras = {
  GetAuraDataByIndex = function(unit, index, filter)
    if unit ~= "player" or filter ~= "HELPFUL" then
      return nil
    end
    return mock.playerBuffs[index]
  end,
}

function _G.UnitIsDeadOrGhost()
  return mock.isDead
end

function _G.InCombatLockdown()
  return mock.inCombat
end

function _G.issecretvalue(v)
  return v == mock.secretSentinel
end

_G.C_Timer = {
  NewTimer = function(delay, callback)
    local handle = {
      fireAt = mock.now + delay,
      callback = callback,
      cancelled = false,
    }
    function handle:Cancel()
      self.cancelled = true
    end
    mock.timers[#mock.timers + 1] = handle
    return handle
  end,
}

_G.SOUNDKIT = {
  RAID_WARNING = 8959,
}

function _G.PlaySoundFile(path, channel)
  mock.soundFileCalls[#mock.soundFileCalls + 1] = { path = path, channel = channel }
  if mock.failPlaySoundFile then
    return false, nil
  end
  mock.nextSoundHandle = mock.nextSoundHandle + 1
  return true, mock.nextSoundHandle
end

function _G.PlaySound(kitId, channel)
  mock.soundCalls[#mock.soundCalls + 1] = { kitId = kitId, channel = channel }
  mock.nextSoundHandle = mock.nextSoundHandle + 1
  return true, mock.nextSoundHandle
end

function _G.StopSound(handle)
  mock.stopSoundCalls[#mock.stopSoundCalls + 1] = handle
end

_G.Settings = {
  VarType = { Boolean = "boolean", Number = "number", String = "string" },
  RegisterVerticalLayoutCategory = function(name)
    local cat = {
      name = name,
      id = #mock.settingsCategories + 1,
      GetID = function(self)
        return self.id
      end,
    }
    mock.settingsCategories[#mock.settingsCategories + 1] = cat
    return cat
  end,
  RegisterAddOnSetting = function(_, variable, key, tbl, varType, label, defaultVal)
    local setting = {
      variable = variable,
      key = key,
      tbl = tbl,
      varType = varType,
      label = label,
      defaultVal = defaultVal,
      callbacks = {},
    }
    function setting:SetValueChangedCallback(fn)
      self.callbacks[#self.callbacks + 1] = fn
    end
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
  CreateControlTextContainer = function()
    local items = {}
    return {
      Add = function(_, value, label, tooltip)
        items[#items + 1] = { value = value, label = label, tooltip = tooltip }
      end,
      GetData = function()
        return items
      end,
    }
  end,
  CreateDropdown = function(_, setting, optionsFn, tooltip)
    mock.settingsControls[#mock.settingsControls + 1] = {
      kind = "dropdown",
      setting = setting,
      options = optionsFn(),
      tooltip = tooltip,
    }
  end,
  RegisterAddOnCategory = function(cat)
    mock.registeredCategories[#mock.registeredCategories + 1] = cat
  end,
  OpenToCategory = function(id)
    mock.openedCategoryIds[#mock.openedCategoryIds + 1] = id
  end,
}

_G.SlashCmdList = {}

function mock.fireEvent(event, ...)
  for _, frame in ipairs(mock.frames) do
    if frame.events[event] and frame.scripts.OnEvent then
      frame.scripts.OnEvent(frame, event, ...)
    end
  end
end

function mock.advance(seconds)
  mock.now = mock.now + seconds
  local due = {}
  for _, t in ipairs(mock.timers) do
    if not t.cancelled and t.fireAt <= mock.now then
      t.cancelled = true
      due[#due + 1] = t
    end
  end
  for _, t in ipairs(due) do
    t.callback()
  end
  for _, frame in ipairs(mock.frames) do
    if frame.shown and frame.scripts.OnUpdate then
      local dt = seconds
      if frame.shownAt and (mock.now - frame.shownAt) < dt then
        dt = mock.now - frame.shownAt
      end
      if dt > 0 then
        frame.scripts.OnUpdate(frame, dt)
      end
    end
  end
end

function mock.reset()
  mock.now = 100
  mock.frames = {}
  mock.namedFrames = {}
  mock.timers = {}
  mock.mirrorTimers = {}
  mock.mirrorProgress = {}
  mock.playerBuffs = {}
  mock.isDead = false
  mock.inCombat = false
  mock.secretSentinel = {}
  mock.failPlaySoundFile = false
  mock.nextSoundHandle = 100
  mock.soundFileCalls = {}
  mock.soundCalls = {}
  mock.stopSoundCalls = {}
  mock.settingsCategories = {}
  mock.settingsRegistered = {}
  mock.settingsControls = {}
  mock.registeredCategories = {}
  mock.openedCategoryIds = {}
  _G.BreathAlertDB = nil
  _G.SlashCmdList = {}
end

mock.reset()
