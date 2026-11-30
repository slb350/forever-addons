-- Mock WoW Forever API for running PvPFlagAlert tests under LuaJIT.
local mock = {}
_G.mock = mock

_G.strlower = string.lower
_G.strtrim = function(s) return (s:gsub("^%s+", ""):gsub("%s+$", "")) end
_G.STANDARD_TEXT_FONT = "Fonts\\FRIZQT__.TTF"

function _G.GetTime() return mock.now end
function _G.UnitExists(unit)
  if unit == "player" then return true end
  if unit == "target" then return mock.targetExists end
  return false
end
function _G.UnitIsUnit(a, b)
  if (a == "target" and b == "player") or (a == "player" and b == "target") then
    return mock.targetIsSelf
  end
  return a == b
end
function _G.UnitIsPlayer(unit)
  if unit == "player" then return true end
  if unit == "target" then
    if mock.targetExists then return mock.targetIsPlayer end
    return false
  end
  return false
end
function _G.UnitCanAttack(a, b)
  if a == "player" and b == "target" then
    if mock.targetExists then return mock.targetCanAttack end
    return false
  end
  return false
end
function _G.UnitIsPVP(unit)
  if unit == "player" then return mock.isPvP end
  if unit == "target" then
    if mock.targetExists then return mock.targetIsPvP end
    return false
  end
  return false
end
function _G.UnitIsPVPFreeForAll(unit)
  if unit == "player" then return mock.isFFA end
  if unit == "target" then
    if mock.targetExists then return mock.targetIsFFA end
    return false
  end
  return false
end
function _G.IsPVPTimerRunning() return mock.pvpTimerRunning end
function _G.GetPVPTimer() return mock.pvpTimerMs end
function _G.IsInInstance() return mock.inInstance, mock.instanceType end
function _G.InCombatLockdown() return mock.inCombat end
function _G.issecretvalue(v) return v == mock.secretSentinel end
function _G.canaccessvalue(v) return v ~= mock.secretSentinel and v ~= mock.inaccessibleSentinel end

local function makeTexture()
  local tex = { shown = true }
  function tex:SetSize(w, h) self.width, self.height = w, h end
  function tex:SetPoint(...) self.point = { ... } end
  function tex:SetTexture(t) self.texture = t end
  return tex
end

local function makeFontString()
  local fs = { text = "" }
  function fs:SetFont(...) self.fontArgs = { ... } end
  function fs:SetPoint(...) self.point = { ... } end
  function fs:ClearAllPoints() self.point = nil end
  function fs:SetJustifyH(j) self.justifyH = j end
  function fs:SetShadowOffset(x, y) self.shadowOffset = { x, y } end
  function fs:SetShadowColor(r, g, b, a) self.shadowColor = { r, g, b, a } end
  function fs:SetTextColor(r, g, b, a) self.color = { r, g, b, a } end
  function fs:SetText(t) self.text = t end
  function fs:GetText() return self.text end
  return fs
end

function _G.CreateFrame(frameType, name, parent)
  local frame = {
    frameType = frameType,
    name = name,
    parent = parent,
    events = {},
    scripts = {},
    textures = {},
    fontStrings = {},
    shown = true,
    alpha = 1,
    scale = 1,
  }
  function frame:RegisterEvent(e) self.events[e] = true end
  function frame:RegisterUnitEvent(e, ...)
    self.events[e] = true
    self.unitEvents = self.unitEvents or {}
    self.unitEvents[e] = { ... }
  end
  function frame:SetScript(kind, fn) self.scripts[kind] = fn end
  function frame:SetSize(w, h) self.width, self.height = w, h end
  function frame:SetPoint(...) self.point = { ... } end
  function frame:SetFrameStrata(s) self.strata = s end
  function frame:EnableMouse(e) self.mouseEnabled = e end
  function frame:Show() self.shown = true end
  function frame:Hide() self.shown = false end
  function frame:IsShown() return self.shown end
  function frame:SetAlpha(a) self.alpha = a end
  function frame:GetAlpha() return self.alpha end
  function frame:SetScale(s) self.scale = s end
  function frame:GetScale() return self.scale end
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

function mock.advance(seconds)
  mock.now = mock.now + seconds
  for _, frame in ipairs(mock.frames) do
    if frame.shown and frame.scripts.OnUpdate then
      frame.scripts.OnUpdate(frame, seconds)
    end
  end
end

function mock.reset()
  mock.now = 100
  mock.frames = {}
  mock.namedFrames = {}
  mock.isPvP = false
  mock.isFFA = false
  mock.targetExists = false
  mock.targetIsSelf = false
  mock.targetIsPlayer = false
  mock.targetCanAttack = true
  mock.targetIsPvP = false
  mock.targetIsFFA = false
  mock.pvpTimerRunning = false
  mock.pvpTimerMs = 301000
  mock.inInstance = false
  mock.instanceType = "none"
  mock.inCombat = false
  mock.secretSentinel = {}
  mock.inaccessibleSentinel = {}
  mock.settingsCategories = {}
  mock.settingsRegistered = {}
  mock.settingsControls = {}
  mock.registeredCategories = {}
  mock.openedCategoryIds = {}
  _G.PvPFlagAlertDB = nil
  _G.SlashCmdList = {}
end

mock.reset()
