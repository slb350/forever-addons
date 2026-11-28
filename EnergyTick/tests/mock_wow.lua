-- Mock WoW Forever API for EnergyTick LuaJIT tests.
local mock = {}
_G.mock = mock

_G.strlower = string.lower
_G.strtrim = function(s) return (s:gsub("^%s+", ""):gsub("%s+$", "")) end
_G.STANDARD_TEXT_FONT = "Fonts\\FRIZQT__.TTF"
_G.Enum = { PowerType = { Mana = 0, Rage = 1, Energy = 3 } }
_G.UIParent = {}

function _G.GetTime() return mock.now end
function _G.UnitClass(unit) return unit == "player" and mock.playerClassName or "Druid", unit == "player" and mock.playerClass or "DRUID" end
function _G.UnitPowerType(unit)
  if unit ~= "player" then return 0, "MANA" end
  return mock.powerType, mock.powerToken
end
function _G.UnitPower(unit, powerType)
  if unit ~= "player" then return 0 end
  if powerType == 0 then
    return mock.mana
  end
  return mock.power
end
function _G.UnitPowerMax(unit, powerType)
  if unit ~= "player" then return 0 end
  if powerType == 0 then
    return mock.manaMax
  end
  return mock.powerMax
end
function _G.GetShapeshiftForm()
  return mock.shapeshiftForm
end
function _G.UnitAffectingCombat(unit) return unit == "player" and mock.inCombat or false end
function _G.InCombatLockdown() return mock.inCombat end
function _G.issecretvalue(v) return v == mock.secretSentinel end

local function makeTexture()
  local tex = { shown = true, alpha = 1, width = 1, height = 1 }
  function tex.SetAllPoints() end
  function tex:SetPoint(...) self.point = { ... } end
  function tex:ClearAllPoints() self.point = nil end
  function tex:SetSize(w, h) self.width, self.height = w, h end
  function tex:SetWidth(w) self.width = w end
  function tex:SetColorTexture(r, g, b, a) self.color = { r, g, b, a } end
  function tex:SetTexture(t) self.texture = t end
  function tex:SetBlendMode(m) self.blendMode = m end
  function tex:SetAlpha(a) self.alpha = a end
  function tex:Show() self.shown = true end
  function tex:Hide() self.shown = false end
  return tex
end

local function makeFontString()
  local fs = { text = "", shown = true }
  function fs:SetFont(...) self.fontArgs = { ... } end
  function fs:SetPoint(...) self.point = { ... } end
  function fs:SetJustifyH(j) self.justifyH = j end
  function fs:SetShadowOffset(x, y) self.shadowOffset = { x, y } end
  function fs:SetShadowColor(r, g, b, a) self.shadowColor = { r, g, b, a } end
  function fs:SetTextColor(r, g, b, a) self.color = { r, g, b, a } end
  function fs:SetText(t) self.text = t end
  function fs:SetFormattedText(fmt, ...)
    local args = { ... }
    for i = 1, #args do
      if args[i] == mock.secretSentinel then
        self.text = "<secret>"
        self.formattedArgs = args
        return
      end
    end
    self.text = string.format(fmt, ...)
    self.formattedArgs = args
  end
  function fs:GetText() return self.text end
  function fs:SetShown(v) self.shown = v and true or false end
  function fs:IsShown() return self.shown end
  return fs
end

function _G.CreateFrame(frameType, name, parent)
  local frame = {
    frameType = frameType,
    name = name,
    parent = parent,
    events = {},
    scripts = {},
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
  function frame:GetScript(kind) return self.scripts[kind] end
  function frame:SetSize(w, h) self.width, self.height = w, h end
  function frame:SetPoint(...) self.point = { ... } end
  function frame:ClearAllPoints() self.point = nil end
  function frame.GetPoint() return "CENTER", UIParent, "CENTER", 0, -140 end
  function frame:SetFrameStrata(s) self.strata = s end
  function frame:SetClampedToScreen(v) self.clamped = v end
  function frame:SetMovable(v) self.movable = v end
  function frame:EnableMouse(v) self.mouseEnabled = v end
  function frame:RegisterForDrag(...) self.dragButtons = { ... } end
  function frame:StartMoving() self.moving = true end
  function frame:StopMovingOrSizing() self.moving = false end
  function frame:Show() self.shown = true end
  function frame:Hide() self.shown = false end
  function frame:IsShown() return self.shown end
  function frame:SetAlpha(a) self.alpha = a end
  function frame:SetScale(s) self.scale = s end
  function frame:SetStatusBarTexture(t) self.statusBarTexture = t end
  function frame:SetStatusBarColor(r, g, b, a) self.statusBarColor = { r, g, b, a } end
  function frame:SetMinMaxValues(minVal, maxVal) self.minValue, self.maxValue = minVal, maxVal end
  function frame:GetMinMaxValues() return self.minValue, self.maxValue end
  function frame:SetValue(v) self.value = v end
  function frame:GetValue() return self.value end
  function frame.CreateTexture() return makeTexture() end
  function frame.CreateFontString() return makeFontString() end

  mock.frames[#mock.frames + 1] = frame
  if name then
    mock.namedFrames[name] = frame
    _G[name] = frame
  end
  return frame
end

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
  mock.playerClass = "DRUID"
  mock.playerClassName = "Druid"
  mock.powerType = 0
  mock.powerToken = "MANA"
  mock.power = 100
  mock.powerMax = 100
  mock.mana = 1800
  mock.manaMax = 2400
  mock.shapeshiftForm = 0
  mock.inCombat = false
  mock.secretSentinel = {}
  mock.settingsCategories = {}
  mock.settingsRegistered = {}
  mock.settingsControls = {}
  mock.registeredCategories = {}
  mock.openedCategoryIds = {}
  _G.EnergyTickDB = nil
  _G.SlashCmdList = {}
end

mock.reset()
