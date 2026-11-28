-- Mock WoW Forever API for DungeonReady LuaJIT tests.
local mock = {}
_G.mock = mock

_G.strlower = string.lower
_G.strtrim = function(s) return (s:gsub("^%s+", ""):gsub("%s+$", "")) end
_G.STANDARD_TEXT_FONT = "Fonts\\FRIZQT__.TTF"
_G.SOUNDKIT = { RAID_WARNING = 8959 }
_G.UIParent = {}

function _G.GetTime() return mock.now end
function _G.time() return mock.wallTime end
function _G.IsInInstance() return mock.inInstance, mock.instanceType end
function _G.GetInstanceInfo()
  return mock.instanceName, mock.instanceType, 1, "Normal", 5, 0, false, mock.instanceID
end
function _G.IsInGroup() return mock.inGroup end
function _G.IsInRaid() return mock.inRaid end
function _G.GetNumGroupMembers() return mock.numGroup end
function _G.GetNumSubgroupMembers() return mock.numSubgroup end
function _G.UnitExists(unit) return mock.units[unit] ~= nil end
function _G.UnitName(unit) return mock.units[unit] and mock.units[unit].name or nil end
function _G.UnitClass(unit)
  local u = mock.units[unit]
  return u and u.class or "Druid", u and u.class or "DRUID"
end
function _G.UnitIsConnected(unit) return mock.units[unit] and mock.units[unit].online ~= false or false end
function _G.UnitIsDeadOrGhost(unit) return mock.units[unit] and mock.units[unit].dead == true or false end
function _G.UnitGroupRolesAssigned(unit) return mock.units[unit] and mock.units[unit].role or "NONE" end
function _G.UnitAffectingCombat(unit) return unit == "player" and mock.inCombat or false end
function _G.InCombatLockdown() return mock.inCombat end
function _G.GetInventoryItemDurability(slotID)
  local d = mock.durability[slotID]
  if not d then return nil, nil end
  return d.cur, d.max
end
function _G.PlaySound(id, channel)
  mock.soundsPlayed[#mock.soundsPlayed + 1] = { id = id, channel = channel }
  return true, 1
end
function _G.issecretvalue(v) return v == mock.secretSentinel end

_G.ResetInstances = function()
  mock.resetCalls = mock.resetCalls + 1
end

function _G.hooksecurefunc(name, fn)
  local orig = _G[name]
  _G[name] = function(...)
    if orig then orig(...) end
    fn(...)
  end
end

_G.C_UnitAuras = {
  GetAuraDataByIndex = function(unit, index, filter)
    if filter ~= "HELPFUL" then return nil end
    local u = mock.units[unit]
    return u and u.auras and u.auras[index] or nil
  end,
}

local function makeTexture()
  local tex = { shown = true }
  function tex.SetAllPoints() end
  function tex:SetPoint(...) self.point = { ... } end
  function tex:SetHeight(h) self.height = h end
  function tex:SetColorTexture(r, g, b, a) self.color = { r, g, b, a } end
  return tex
end

local function makeFontString()
  local fs = { text = "", shown = true }
  function fs:SetFont(...) self.fontArgs = { ... } end
  function fs:SetPoint(...) self.point = { ... } end
  function fs:ClearAllPoints() self.point = nil end
  function fs:SetWidth(w) self.width = w end
  function fs:SetJustifyH(j) self.justifyH = j end
  function fs:SetShadowOffset(x, y) self.shadowOffset = { x, y } end
  function fs:SetShadowColor(r, g, b, a) self.shadowColor = { r, g, b, a } end
  function fs:SetTextColor(r, g, b, a) self.color = { r, g, b, a } end
  function fs:SetText(t) self.text = t end
  function fs:GetText() return self.text end
  function fs:Show() self.shown = true end
  function fs:Hide() self.shown = false end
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
  function frame:SetScript(kind, fn) self.scripts[kind] = fn end
  function frame:GetScript(kind) return self.scripts[kind] end
  function frame:SetSize(w, h) self.width, self.height = w, h end
  function frame:SetHeight(h) self.height = h end
  function frame:SetPoint(...) self.point = { ... } end
  function frame:ClearAllPoints() self.point = nil end
  function frame.GetPoint() return "CENTER", UIParent, "CENTER", 0, 60 end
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
  mock.wallTime = mock.wallTime + seconds
  for _, frame in ipairs(mock.frames) do
    if frame.shown and frame.scripts.OnUpdate then
      frame.scripts.OnUpdate(frame, seconds)
    end
  end
end

function mock.reset()
  mock.now = 100
  mock.wallTime = 1700000000
  mock.frames = {}
  mock.namedFrames = {}
  mock.inInstance = false
  mock.instanceType = "none"
  mock.instanceName = "Elwynn Forest"
  mock.instanceID = 0
  mock.inGroup = true
  mock.inRaid = false
  mock.numGroup = 3
  mock.numSubgroup = 2
  mock.inCombat = false
  mock.resetCalls = 0
  mock.units = {
    player = { name = "Steve", class = "DRUID", role = "TANK", online = true, auras = { { spellId = 9885 }, { spellId = 9910 } } },
    party1 = { name = "Liz", class = "WARLOCK", role = "DAMAGER", online = true, auras = { { spellId = 9885 } } },
    party2 = { name = "Kael", class = "MAGE", role = "DAMAGER", online = true, auras = {} },
  }
  mock.durability = {
    [1] = { cur = 60, max = 60 },
    [5] = { cur = 80, max = 100 },
  }
  mock.soundsPlayed = {}
  mock.secretSentinel = {}
  mock.settingsCategories = {}
  mock.settingsRegistered = {}
  mock.settingsControls = {}
  mock.registeredCategories = {}
  mock.openedCategoryIds = {}
  _G.DungeonReadyDB = nil
  _G.SlashCmdList = {}
  _G.ResetInstances = function()
    mock.resetCalls = mock.resetCalls + 1
  end
end

mock.reset()
