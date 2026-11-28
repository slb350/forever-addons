-- Mock WoW Forever API for LockUtility LuaJIT tests.
local mock = {}
_G.mock = mock

_G.strlower = string.lower
_G.strtrim = function(s) return (s:gsub("^%s+", ""):gsub("%s+$", "")) end
_G.STANDARD_TEXT_FONT = "Fonts\\FRIZQT__.TTF"
_G.SOUNDKIT = { READY_CHECK = 8960 }
_G.UIParent = {}

function _G.GetTime() return mock.now end
function _G.UnitClass(unit) return unit == "player" and mock.playerClassName or "Warrior", unit == "player" and mock.playerClass or "WARRIOR" end
function _G.UnitName(unit) return mock.units[unit] and mock.units[unit].name or nil end
function _G.UnitExists(unit) return mock.units[unit] ~= nil end
function _G.UnitIsConnected(unit) return mock.units[unit] and mock.units[unit].online ~= false or false end
function _G.UnitInRange(unit) return mock.units[unit] and mock.units[unit].inRange == true or false end
function _G.UnitAffectingCombat(unit) return unit == "player" and mock.inCombat or false end
function _G.InCombatLockdown() return mock.inCombat end
function _G.IsInGroup() return mock.inGroup end
function _G.IsInRaid() return mock.inRaid end
function _G.GetNumGroupMembers() return mock.numGroup end
function _G.GetNumSubgroupMembers() return mock.numSubgroup end
function _G.GetRealZoneText() return mock.playerZone end
function _G.GetZoneText() return mock.playerZone end
function _G.GetRaidRosterInfo(i)
  local r = mock.raidRoster[i]
  if not r then return nil end
  return r.name, 0, 1, 60, "Mage", "MAGE", r.zone, r.online ~= false
end
function _G.SendChatMessage(msg, channel)
  mock.chatSent[#mock.chatSent + 1] = { msg = msg, channel = channel }
end
function _G.PlaySound(id, channel)
  mock.soundsPlayed[#mock.soundsPlayed + 1] = { id = id, channel = channel }
  return true, 1
end
function _G.issecretvalue(v) return v == mock.secretSentinel end

_G.C_Item = {
  GetItemCount = function(itemID) return mock.items[itemID] or 0 end,
  GetItemNameByID = function(itemID) return mock.itemNames[itemID] end,
}

_G.C_Container = {
  GetItemCooldown = function(itemID)
    local cd = mock.itemCooldowns[itemID]
    if not cd then return 0, 0, 1 end
    return cd.start, cd.duration, 1
  end,
}

_G.C_Spell = {
  GetSpellName = function(spellID) return mock.spellNames[spellID] end,
}

_G.C_SpellBook = {
  IsSpellKnown = function(spellID) return mock.knownSpells[spellID] == true end,
}

_G.C_UnitAuras = {
  GetAuraDataByIndex = function(unit, index, filter)
    if filter ~= "HELPFUL" then return nil end
    local u = mock.units[unit]
    return u and u.auras and u.auras[index] or nil
  end,
}

_G.C_Map = {
  GetBestMapForUnit = function(unit)
    local u = mock.units[unit]
    return u and u.mapID or nil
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

function _G.CreateFrame(frameType, name, parent, template)
  local frame = {
    frameType = frameType,
    name = name,
    parent = parent,
    template = template,
    events = {},
    scripts = {},
    attributes = {},
    shown = true,
    scale = 1,
  }
  function frame:RegisterEvent(e) self.events[e] = true end
  function frame:SetScript(kind, fn) self.scripts[kind] = fn end
  function frame:GetScript(kind) return self.scripts[kind] end
  function frame:SetSize(w, h) self.width, self.height = w, h end
  function frame:SetHeight(h) self.height = h end
  function frame:SetPoint(...) self.point = { ... } end
  function frame:ClearAllPoints() self.point = nil end
  function frame.GetPoint() return "RIGHT", UIParent, "RIGHT", -40, 80 end
  function frame:SetFrameStrata(s) self.strata = s end
  function frame:SetClampedToScreen(v) self.clamped = v end
  function frame:SetMovable(v) self.movable = v end
  function frame:EnableMouse(v) self.mouseEnabled = v end
  function frame:RegisterForDrag(...) self.dragButtons = { ... } end
  function frame:RegisterForClicks(...) self.clickTypes = { ... } end
  function frame:StartMoving() self.moving = true end
  function frame:StopMovingOrSizing() self.moving = false end
  function frame:Show() self.shown = true end
  function frame:Hide() self.shown = false end
  function frame:SetShown(v) self.shown = v and true or false end
  function frame:IsShown() return self.shown end
  function frame:SetScale(s) self.scale = s end
  function frame:SetAttribute(k, v)
    if mock.inCombat then
      error("Blocked SetAttribute in combat")
    end
    self.attributes[k] = v
  end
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
  CreateControlTextContainer = function()
    local items = {}
    return {
      Add = function(_, v, l) items[#items + 1] = { value = v, label = l } end,
      GetData = function() return items end,
    }
  end,
  CreateDropdown = function(_, setting, optsFn, tooltip)
    mock.settingsControls[#mock.settingsControls + 1] = { kind = "dropdown", setting = setting, opts = optsFn(), tooltip = tooltip }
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

function mock.reset()
  mock.now = 1000
  mock.frames = {}
  mock.namedFrames = {}
  mock.playerClass = "WARLOCK"
  mock.playerClassName = "Warlock"
  mock.playerZone = "Scarlet Monastery"
  mock.inCombat = false
  mock.inGroup = true
  mock.inRaid = false
  mock.numGroup = 3
  mock.numSubgroup = 2
  mock.raidRoster = {}
  mock.units = {
    player = { name = "Steve", online = true, mapID = 1420, auras = {} },
    party1 = { name = "Liz-Realm", online = true, mapID = 1420, inRange = true, auras = {} },
    party2 = { name = "Grom", online = true, mapID = 1411, inRange = false, auras = {} },
  }
  mock.items = { [6265] = 12 }
  mock.itemNames = { [16896] = "Major Soulstone" }
  mock.itemCooldowns = {}
  mock.spellNames = {
    [698] = "Ritual of Summoning",
    [20757] = "Create Soulstone (Major)",
    [11730] = "Create Healthstone (Major)",
  }
  mock.knownSpells = { [698] = true, [20757] = true, [11730] = true }
  mock.chatSent = {}
  mock.soundsPlayed = {}
  mock.secretSentinel = {}
  mock.settingsCategories = {}
  mock.settingsRegistered = {}
  mock.settingsControls = {}
  mock.registeredCategories = {}
  mock.openedCategoryIds = {}
  _G.LockUtilityDB = nil
  _G.SlashCmdList = {}
end

mock.reset()
