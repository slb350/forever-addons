-- Minimal WoW Forever API mock for HealerAlert LuaJIT unit tests.
local mock = {}
_G.mock = mock

local SECRET_TAG = {}
function mock.secret(val)
  return setmetatable({ _v = val }, SECRET_TAG)
end

local function isSecret(v)
  return type(v) == "table" and getmetatable(v) == SECRET_TAG
end

local function makeWidget(kind)
  local w = {
    _kind = kind,
    _shown = true,
    _alpha = 1,
    _scale = 1,
    _width = 0,
    _height = 0,
    _text = "",
    _texture = nil,
    _color = nil,
    _points = {},
    _scripts = {},
    _events = {},
  }
  function w:SetSize(width, height)
    self._width = width
    self._height = height
  end
  function w:SetWidth(width)
    self._width = width
  end
  function w:SetHeight(height)
    self._height = height
  end
  function w:SetPoint(...)
    self._points[#self._points + 1] = { ... }
  end
  function w:ClearAllPoints()
    self._points = {}
  end
  function w:GetPoint()
    local p = self._points[1]
    if p then
      return p[1], p[2], p[3], p[4], p[5]
    end
    return "CENTER", UIParent, "CENTER", 0, 0
  end
  function w:SetFrameStrata(s)
    self._strata = s
  end
  function w:SetClampedToScreen(v)
    self._clamped = v
  end
  function w:SetMovable(v)
    self._movable = v
  end
  function w:EnableMouse(v)
    self._mouse = v
  end
  function w:RegisterForDrag(...)
    self._drag = { ... }
  end
  function w:StartMoving()
    self._moving = true
  end
  function w:StopMovingOrSizing()
    self._moving = false
  end
  function w:SetScale(s)
    self._scale = s
  end
  function w:SetAlpha(a)
    self._alpha = a
  end
  function w:Show()
    self._shown = true
  end
  function w:Hide()
    self._shown = false
  end
  function w:IsShown()
    return self._shown
  end
  function w:SetScript(name, fn)
    self._scripts[name] = fn
  end
  function w:GetScript(name)
    return self._scripts[name]
  end
  function w:RegisterEvent(ev)
    self._events[ev] = true
  end
  function w:UnregisterEvent(ev)
    self._events[ev] = nil
  end
  function w:SetColorTexture(r, g, b, a)
    self._color = { r, g, b, a }
  end
  function w:SetTexture(tex)
    self._texture = tex
  end
  function w:SetTexCoord(...)
    self._texCoord = { ... }
  end
  function w:SetFont(...)
    self._font = { ... }
  end
  function w:SetJustifyH(j)
    self._justifyH = j
  end
  function w:SetShadowOffset(...)
    self._shadowOffset = { ... }
  end
  function w:SetShadowColor(...)
    self._shadowColor = { ... }
  end
  function w:SetTextColor(...)
    self._textColor = { ... }
  end
  function w:SetText(t)
    self._text = t
  end
  function w:GetText()
    return self._text
  end
  function w.CreateTexture()
    return makeWidget("Texture")
  end
  function w.CreateFontString()
    return makeWidget("FontString")
  end
  return w
end

function mock.reset()
  mock.now = 100
  mock.inCombat = false
  mock.inGroup = false
  mock.inRaid = false
  mock.units = {}
  mock.power = { cur = 1000, max = 1000 }
  mock.chatSent = {}
  mock.chatBlocked = false
  mock.canSendChat = true
  mock.sounds = {}
  mock.prints = {}
  mock.frames = {}
  mock.inspectRequests = {}
  mock.inspectFrameOpen = false
  mock.traitsData = nil
  mock.classicTalents = nil
  mock.damageMeterAvailable = true
  mock.damageMeterSession = nil
  mock.damageMeterSources = {}
  mock.aurasSecret = false
  mock.secretAuraUnits = {}
  mock.throwAuraUnits = {}
  mock.auraQueryLog = {}
  mock.timers = {}
  mock.settings = {}
  mock.spellNames = {
    [25780] = "Righteous Fury",
    [20925] = "Holy Shield",
    [20927] = "Holy Shield",
    [20928] = "Holy Shield",
    [2565] = "Shield Block",
  }
  mock.spellTextures = {
    [25780] = 135962,
    [20925] = 135880,
    [2565] = 132110,
  }
  mock.items = {
    [1001] = "INVTYPE_SHIELD",
    [1002] = "INVTYPE_2HWEAPON",
  }

  _G.HealerAlertDB = nil
  _G.SlashCmdList = {}
  _G.UIParent = makeWidget("UIParent")
  _G.STANDARD_TEXT_FONT = "Fonts\\FRIZQT__.TTF"
  _G.InspectFrame = {
    IsShown = function()
      return mock.inspectFrameOpen
    end,
  }
  _G.GameTooltip = {
    SetOwner = function() end,
    SetText = function() end,
    AddLine = function() end,
    Show = function() end,
    Hide = function() end,
  }

  _G.Enum = {
    PowerType = { Mana = 0 },
    DamageMeterSessionType = { Overall = 0, Current = 1, Expired = 2 },
    DamageMeterType = { DamageDone = 0 },
  }
  _G.Constants = {
    TraitConsts = { INSPECT_TRAIT_CONFIG_ID = -1 },
  }
  _G.SOUNDKIT = {
    READY_CHECK = 8960,
  }

  _G.issecretvalue = isSecret
  _G.strlower = string.lower
  _G.strtrim = function(s)
    return (s:gsub("^%s+", ""):gsub("%s+$", ""))
  end
  _G.print = function(...)
    local parts = {}
    for i = 1, select("#", ...) do
      parts[i] = tostring(select(i, ...))
    end
    mock.prints[#mock.prints + 1] = table.concat(parts, " ")
  end
  _G.GetTime = function()
    return mock.now
  end
  _G.CreateFrame = function(kind, name)
    local f = makeWidget(kind)
    f._name = name
    mock.frames[#mock.frames + 1] = f
    return f
  end
  _G.InCombatLockdown = function()
    return mock.inCombat
  end
  _G.UnitAffectingCombat = function()
    return mock.inCombat
  end
  _G.IsInGroup = function()
    return mock.inGroup
  end
  _G.IsInRaid = function()
    return mock.inRaid
  end
  _G.GetNumSubgroupMembers = function()
    local c = 0
    for u in pairs(mock.units) do
      if u:match("^party%d+$") then
        c = c + 1
      end
    end
    return c
  end
  _G.GetNumGroupMembers = function()
    local c = 0
    for u in pairs(mock.units) do
      if u:match("^raid%d+$") then
        c = c + 1
      end
    end
    return c
  end

  _G.UnitExists = function(u)
    return mock.units[u] ~= nil
  end
  _G.UnitName = function(u)
    return mock.units[u] and mock.units[u].name or nil
  end
  _G.UnitClass = function(u)
    local info = mock.units[u]
    if not info then
      return nil, nil
    end
    return info.class, info.class
  end
  _G.UnitGUID = function(u)
    return mock.units[u] and mock.units[u].guid or nil
  end
  _G.UnitLevel = function(u)
    return mock.units[u] and mock.units[u].level or 60
  end
  _G.UnitIsConnected = function(u)
    local info = mock.units[u]
    if not info then
      return false
    end
    return info.online ~= false
  end
  _G.UnitIsDeadOrGhost = function(u)
    return mock.units[u] and mock.units[u].dead == true or false
  end
  _G.UnitGroupRolesAssigned = function(u)
    return mock.units[u] and mock.units[u].role or "NONE"
  end
  _G.GetPartyAssignment = function(assign, u)
    return mock.units[u] and mock.units[u].assignment == assign or false
  end
  _G.UnitPower = function()
    return mock.power.cur
  end
  _G.UnitPowerMax = function()
    return mock.power.max
  end
  _G.GetInventoryItemID = function(u, slot)
    local info = mock.units[u]
    if not info or not info.items then
      return nil
    end
    return info.items[slot]
  end
  _G.CanInspect = function(u)
    local info = mock.units[u]
    return info ~= nil and info.canInspect ~= false
  end
  _G.NotifyInspect = function(u)
    mock.inspectRequests[#mock.inspectRequests + 1] = u
  end
  _G.ClearInspectPlayer = function() end

  _G.GetNumTalentTabs = function(isInspect)
    if isInspect and mock.classicTalents then
      return #mock.classicTalents
    end
    return 0
  end
  _G.GetTalentTabInfo = function(tab, isInspect)
    if isInspect and mock.classicTalents and mock.classicTalents[tab] then
      local t = mock.classicTalents[tab]
      return t.name, nil, t.points
    end
    return nil, nil, 0
  end
  _G.GetNumTalents = function(tab, isInspect)
    if isInspect and mock.classicTalents and mock.classicTalents[tab] then
      return #(mock.classicTalents[tab].talents or {})
    end
    return 0
  end
  _G.GetTalentInfo = function(tab, idx, isInspect)
    if isInspect and mock.classicTalents and mock.classicTalents[tab] and mock.classicTalents[tab].talents then
      local tal = mock.classicTalents[tab].talents[idx]
      if tal then
        return tal.name, nil, 1, 1, tal.rank, tal.maxRank or 1
      end
    end
    return nil
  end

  _G.C_SocialRestrictions = {
    CanSendChat = function()
      return mock.canSendChat
    end,
  }
  _G.C_ChatInfo = {
    SendChatMessage = function(msg, chatType)
      if mock.chatBlocked then
        error("SendChatMessage restricted")
      end
      mock.chatSent[#mock.chatSent + 1] = { msg = msg, chatType = chatType }
    end,
  }
  _G.SendChatMessage = _G.C_ChatInfo.SendChatMessage

  _G.C_Secrets = {
    ShouldAurasBeSecret = function()
      return mock.aurasSecret == true
    end,
    ShouldUnitAuraIndexBeSecret = function(u)
      return mock.secretAuraUnits[u] == true
    end,
  }
  _G.C_UnitAuras = {
    GetAuraDataByIndex = function(u, idx)
      mock.auraQueryLog[#mock.auraQueryLog + 1] = u
      if mock.throwAuraUnits[u] then
        error("GetAuraDataByIndex(): Auras cannot be accessed when secret while tainted by 'HealerAlert'")
      end
      local info = mock.units[u]
      if not info or not info.buffs then
        return nil
      end
      return info.buffs[idx]
    end,
  }
  _G.C_Spell = {
    GetSpellName = function(sid)
      return mock.spellNames[sid]
    end,
    GetSpellTexture = function(sid)
      return mock.spellTextures[sid]
    end,
  }
  _G.C_Item = {
    GetItemInfoInstant = function(itemID)
      return itemID, nil, nil, mock.items[itemID]
    end,
  }
  _G.C_Traits = {
    HasValidInspectData = function()
      return mock.traitsData ~= nil
    end,
    GetConfigInfo = function()
      return mock.traitsData and mock.traitsData.config or nil
    end,
    GetTreeNodes = function(treeID)
      return mock.traitsData and mock.traitsData.treeNodes and mock.traitsData.treeNodes[treeID] or nil
    end,
    GetNodeInfo = function(_, nodeID)
      return mock.traitsData and mock.traitsData.nodes and mock.traitsData.nodes[nodeID] or nil
    end,
    GetEntryInfo = function(_, entryID)
      return mock.traitsData and mock.traitsData.entries and mock.traitsData.entries[entryID] or nil
    end,
    GetDefinitionInfo = function(defID)
      return mock.traitsData and mock.traitsData.defs and mock.traitsData.defs[defID] or nil
    end,
  }
  _G.C_DamageMeter = {
    IsDamageMeterAvailable = function()
      return mock.damageMeterAvailable, ""
    end,
    GetCombatSessionFromType = function()
      return mock.damageMeterSession
    end,
    GetCombatSessionSourceFromType = function(_, _, guid)
      return mock.damageMeterSources[guid]
    end,
  }
  _G.C_Timer = {
    After = function(delay, fn)
      mock.timers[#mock.timers + 1] = { at = mock.now + delay, fn = fn }
    end,
  }
  _G.PlaySound = function(kit, ch)
    mock.sounds[#mock.sounds + 1] = { kit = kit, channel = ch }
  end

  _G.MinimalSliderWithSteppersMixin = { Label = { Right = 1 } }
  _G.Settings = {
    VarType = { Boolean = "boolean", Number = "number" },
    RegisterVerticalLayoutCategory = function(name)
      return {
        _name = name,
        _id = 99,
        GetID = function(self)
          return self._id
        end,
      }
    end,
    RegisterAddOnSetting = function(_, variable, key, db)
      local s = { variable = variable, key = key, db = db }
      function s:SetValueChangedCallback(cb)
        self.cb = cb
      end
      mock.settings[#mock.settings + 1] = s
      return s
    end,
    CreateCheckbox = function() end,
    CreateSliderOptions = function()
      return { SetLabelFormatter = function() end }
    end,
    CreateSlider = function() end,
    RegisterAddOnCategory = function() end,
    OpenToCategory = function() end,
  }
end

function mock.fireEvent(ev, ...)
  for _, f in ipairs(mock.frames) do
    if f._events[ev] and f._scripts.OnEvent then
      f._scripts.OnEvent(f, ev, ...)
    end
  end
end

function mock.flushTimers()
  local remaining = {}
  local toRun = {}
  for _, t in ipairs(mock.timers) do
    if mock.now >= t.at then
      toRun[#toRun + 1] = t.fn
    else
      remaining[#remaining + 1] = t
    end
  end
  mock.timers = remaining
  for _, fn in ipairs(toRun) do
    fn()
  end
end

return mock
