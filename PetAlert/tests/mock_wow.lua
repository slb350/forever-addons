-- Mock WoW Forever API for PetAlert LuaJIT tests.
local mock = {}
_G.mock = mock

_G.strlower = string.lower
_G.strtrim = function(s) return (s:gsub("^%s+", ""):gsub("%s+$", "")) end
_G.STANDARD_TEXT_FONT = "Fonts\\FRIZQT__.TTF"
_G.SOUNDKIT = { RAID_WARNING = 8959, ALARM_CLOCK_WARNING_3 = 12867 }
_G.NUM_PET_ACTION_SLOTS = 10
_G.UIParent = {}

function _G.GetTime() return mock.now end
function _G.UnitClass(unit) return unit == "player" and mock.playerClassName or "Warrior", unit == "player" and mock.playerClass or "WARRIOR" end
function _G.UnitExists(unit) return unit == "pet" and mock.petExists or (unit == "player") end
function _G.UnitIsDead(unit) return unit == "pet" and mock.petDead or (unit == "player" and mock.playerDead) end
function _G.UnitIsDeadOrGhost(unit) return unit == "pet" and mock.petDead or (unit == "player" and mock.playerDead) end
function _G.UnitAffectingCombat(unit) return unit == "player" and mock.inCombat or false end
function _G.InCombatLockdown() return mock.inCombat end
function _G.IsMounted() return mock.mounted end
function _G.UnitOnTaxi(unit) return unit == "player" and mock.onTaxi or false end
function _G.GetPetActionInfo(slot)
  local a = mock.petActions[slot]
  if not a then return nil end
  return a.name, nil, nil, a.active
end
function _G.PlaySound(id, channel)
  mock.soundsPlayed[#mock.soundsPlayed + 1] = { id = id, channel = channel }
  return true, 1
end
function _G.issecretvalue(v) return v == mock.secretSentinel end

_G.C_SpellBook = {
  IsSpellKnown = function(spellID) return mock.knownSpells[spellID] == true end,
}

_G.C_UnitAuras = {
  GetPlayerAuraBySpellID = function(spellID)
    return mock.playerAuras[spellID]
  end,
}

local function makeFontString()
  local fs = { text = "" }
  function fs:SetFont(...) self.fontArgs = { ... } end
  function fs:SetPoint(...) self.point = { ... } end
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
  function frame:SetFrameStrata(s) self.strata = s end
  function frame:EnableMouse(e) self.mouseEnabled = e end
  function frame:Show() self.shown = true end
  function frame:Hide() self.shown = false end
  function frame:IsShown() return self.shown end
  function frame:SetAlpha(a) self.alpha = a end
  function frame:GetAlpha() return self.alpha end
  function frame:SetScale(s) self.scale = s end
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
  mock.playerClass = "WARLOCK"
  mock.playerClassName = "Warlock"
  mock.playerDead = false
  mock.petExists = true
  mock.petDead = false
  mock.inCombat = false
  mock.mounted = false
  mock.onTaxi = false
  mock.knownSpells = { [688] = true }
  mock.playerAuras = {}
  mock.petActions = { [10] = { name = "PET_MODE_PASSIVE", active = false } }
  mock.soundsPlayed = {}
  mock.secretSentinel = {}
  mock.settingsCategories = {}
  mock.settingsRegistered = {}
  mock.settingsControls = {}
  mock.registeredCategories = {}
  mock.openedCategoryIds = {}
  _G.PetAlertDB = nil
  _G.SlashCmdList = {}
end

mock.reset()
