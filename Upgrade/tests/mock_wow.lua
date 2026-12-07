-- Minimal WoW Forever (1.60.1) API mock for Upgrade? LuaJIT unit tests.
local mock = {}
_G.mock = mock

function mock.reset()
  mock.frames = {}
  mock.printed = {}
  mock.tooltipPostCalls = {}
  mock.settingsCategories = {}
  mock.settingsRegistered = {}
  mock.openedCategoryID = nil

  mock.playerClass = "WARRIOR"
  mock.playerLevel = 60
  mock.inCombat = false
  mock.shiftDown = false

  mock.hitModifier = 0
  mock.spellHitModifier = 0
  mock.expertisePct = 0

  mock.traitConfigID = 100
  mock.traitTrees = {} -- { [treeID] = { nodes = { ... }, groups = { ... } } }
  mock.classicTalents = nil -- { { spent = 31, talents = { { name="...", rank=1 } } }, ... }

  mock.items = {} -- [itemLink] = { id, name, ilvl, minLvl, equipLoc, classID, subClassID, stats, lines }
  mock.equipped = {} -- [slotID] = itemLink
  mock.bags = {} -- [bagID] = { [slot] = itemLink }
  mock.equipmentSets = {} -- [setID] = { name = "...", itemIDs = { [slotID] = itemID } }
  mock.lastMenuItems = nil
  mock.spells = {} -- [spellID] = name

  _G.UpgradeDB = nil
  _G.UpgradeCharDB = nil
  _G.SlashCmdList = {}
  _G.UIParent = {}

  _G.Enum = {
    TooltipDataType = { Item = 0 },
    TraitConfigType = { Combat = 1 },
  }
  _G.Constants = {}

  _G.strlower = string.lower
  _G.strtrim = function(s)
    return (s:gsub("^%s*(.-)%s*$", "%1"))
  end

  _G.print = function(...)
    local parts = {}
    for i = 1, select("#", ...) do
      parts[i] = tostring(select(i, ...))
    end
    mock.printed[#mock.printed + 1] = table.concat(parts, " ")
  end

  _G.issecretvalue = function(v)
    return type(v) == "table" and v.__secret == true
  end

  _G.UnitClass = function()
    return mock.playerClass, mock.playerClass
  end

  _G.UnitLevel = function()
    return mock.playerLevel
  end

  _G.InCombatLockdown = function()
    return mock.inCombat
  end

  _G.IsShiftKeyDown = function()
    return mock.shiftDown
  end

  _G.GetHitModifier = function()
    return mock.hitModifier
  end

  _G.GetSpellHitModifier = function()
    return mock.spellHitModifier
  end

  _G.GetExpertisePercent = function()
    return mock.expertisePct
  end

  _G.GetInventoryItemLink = function(_, slotID)
    return mock.equipped[slotID]
  end

  _G.CreateFrame = function(_, name)
    local f = { name = name, events = {}, scripts = {}, shown = true, width = 100, height = 24 }
    function f:RegisterEvent(ev) self.events[ev] = true end
    function f:UnregisterEvent(ev) self.events[ev] = nil end
    function f:SetScript(evName, fn) self.scripts[evName] = fn end
    function f:SetSize(w, h) self.width = w; self.height = h end
    function f:SetWidth(w) self.width = w end
    function f:SetHeight(h) self.height = h end
    f.SetFrameStrata = function() end
    f.SetClampedToScreen = function() end
    f.EnableMouse = function() end
    f.SetMovable = function() end
    f.RegisterForClicks = function() end
    f.RegisterForDrag = function() end
    function f:SetPoint(p, _, rp, x, y) self.point = { p, rp, x, y } end
    function f:GetPoint()
      if self.point then return self.point[1], nil, self.point[2], self.point[3], self.point[4] end
    end
    function f:Show() self.shown = true end
    function f:Hide() self.shown = false end
    function f:IsShown() return self.shown end
    f.StartMoving = function() end
    f.StopMovingOrSizing = function() end
    f.CreateTexture = function()
      return {
        SetAllPoints = function() end,
        SetColorTexture = function() end,
        SetPoint = function() end,
        SetWidth = function() end,
        SetHeight = function() end,
      }
    end
    f.CreateFontString = function()
      local fs = { text = "" }
      fs.SetPoint = function() end
      function fs:SetText(t) self.text = t end
      function fs:GetText() return self.text end
      fs.SetTextColor = function() end
      function fs:GetStringWidth() return #self.text * 6 end
      return fs
    end
    mock.frames[#mock.frames + 1] = f
    return f
  end

  _G.C_Container = {
    GetContainerNumSlots = function(bag)
      local b = mock.bags[bag]
      return b and #b or 0
    end,
    GetContainerItemLink = function(bag, slot)
      local b = mock.bags[bag]
      return b and b[slot] or nil
    end,
  }

  _G.C_EquipmentSet = {
    GetEquipmentSetIDs = function()
      local ids = {}
      for id in pairs(mock.equipmentSets) do
        ids[#ids + 1] = id
      end
      table.sort(ids)
      return ids
    end,
    GetEquipmentSetInfo = function(setID)
      local s = mock.equipmentSets[setID]
      if not s then return nil end
      return s.name, 12345, setID, false, 1, 0, 1, 0, 0
    end,
    GetItemIDs = function(setID)
      local s = mock.equipmentSets[setID]
      return s and s.itemIDs or nil
    end,
  }

  _G.MenuUtil = {
    CreateContextMenu = function(_, generator)
      local entries = {}
      local desc = {}
      desc.CreateTitle = function(_, text) entries[#entries + 1] = { kind = "title", text = text } end
      desc.CreateDivider = function() entries[#entries + 1] = { kind = "divider" } end
      desc.CreateRadio = function(_, text, isSel, onClick)
        entries[#entries + 1] = { kind = "radio", text = text, isSelected = isSel, onClick = onClick }
      end
      desc.CreateCheckbox = function(_, text, isSel, onClick)
        entries[#entries + 1] = { kind = "checkbox", text = text, isSelected = isSel, onClick = onClick }
      end
      desc.CreateButton = function(_, text, onClick)
        entries[#entries + 1] = { kind = "button", text = text, onClick = onClick }
      end
      generator(nil, desc)
      mock.lastMenuItems = entries
    end,
  }

  _G.C_Spell = {
    GetSpellInfo = function(spellID)
      local name = mock.spells[spellID]
      if name then
        return { name = name }
      end
      return nil
    end,
  }

  _G.C_ClassTalents = {
    GetActiveConfigID = function()
      return mock.traitConfigID
    end,
  }

  _G.C_SpecializationInfo = {
    GetActiveSpecGroup = function() return 1 end,
    GetCombatConfigIDForSpecGroup = function() return mock.traitConfigID end,
  }

  _G.C_Traits = {
    GetConfigInfo = function(configID)
      if configID ~= mock.traitConfigID then
        return nil
      end
      local treeIDs = {}
      for i, t in ipairs(mock.traitTrees) do
        treeIDs[i] = t.treeID or i
      end
      return { treeIDs = treeIDs }
    end,
    GetGroupDisplayInfoByTreeID = function(treeID)
      for i, t in ipairs(mock.traitTrees) do
        if (t.treeID or i) == treeID then
          return t.groups
        end
      end
      return nil
    end,
    GetTreeNodes = function(treeID)
      for i, t in ipairs(mock.traitTrees) do
        if (t.treeID or i) == treeID then
          local ids = {}
          for _, n in ipairs(t.nodes or {}) do
            ids[#ids + 1] = n.id
          end
          return ids
        end
      end
      return {}
    end,
    GetNodeInfo = function(_, nodeID)
      for _, t in ipairs(mock.traitTrees) do
        for _, n in ipairs(t.nodes or {}) do
          if n.id == nodeID then
            return {
              ranksPurchased = n.ranks or 0,
              activeRank = n.ranks or 0,
              groupIDs = n.groupIDs,
              activeEntry = n.name and { entryID = nodeID } or nil,
            }
          end
        end
      end
      return nil
    end,
    GetEntryInfo = function(_, entryID)
      return { definitionID = entryID }
    end,
    GetDefinitionInfo = function(defID)
      for _, t in ipairs(mock.traitTrees) do
        for _, n in ipairs(t.nodes or {}) do
          if n.id == defID then
            return { overrideName = n.name, spellID = n.spellID }
          end
        end
      end
      return nil
    end,
  }

  _G.GetNumTalentTabs = function()
    return mock.classicTalents and #mock.classicTalents or 0
  end
  _G.GetTalentTabInfo = function(tab)
    local t = mock.classicTalents and mock.classicTalents[tab]
    if not t then return nil end
    return t.name or ("Tab" .. tab), nil, t.spent or 0
  end
  _G.GetNumTalents = function(tab)
    local t = mock.classicTalents and mock.classicTalents[tab]
    return (t and t.talents) and #t.talents or 0
  end
  _G.GetTalentInfo = function(tab, idx)
    local t = mock.classicTalents and mock.classicTalents[tab]
    local tal = t and t.talents and t.talents[idx]
    if not tal then return nil end
    return tal.name, nil, 1, 1, tal.rank or 0
  end

  _G.C_Item = {
    GetItemInfoInstant = function(link)
      local it = mock.items[link]
      if not it then return nil end
      return it.id, "Type", "SubType", it.equipLoc, 12345, it.classID, it.subClassID
    end,
    GetItemInfo = function(link)
      local it = mock.items[link]
      if not it then return nil end
      return it.name, link, it.quality or 3, it.ilvl or 60, it.minLvl or 1, "Type", "SubType", 1, it.equipLoc, 12345, 0, it.classID, it.subClassID
    end,
    GetItemStats = function(link)
      local it = mock.items[link]
      return it and it.stats or nil
    end,
  }

  _G.C_TooltipInfo = {
    GetHyperlink = function(link)
      local it = mock.items[link]
      if not it or not it.lines then return nil end
      return { lines = it.lines }
    end,
  }

  _G.TooltipDataProcessor = {
    AddTooltipPostCall = function(dataType, fn)
      mock.tooltipPostCalls[dataType] = mock.tooltipPostCalls[dataType] or {}
      local list = mock.tooltipPostCalls[dataType]
      list[#list + 1] = fn
    end,
  }

  _G.MinimalSliderWithSteppersMixin = { Label = { Right = 1 } }
  _G.Settings = {
    VarType = { Boolean = "boolean", String = "string", Number = "number" },
    RegisterVerticalLayoutCategory = function(name)
      local id = #mock.settingsCategories + 1
      local cat = { name = name, id = id, GetID = function(self) return self.id end }
      mock.settingsCategories[id] = cat
      return cat
    end,
    RegisterAddOnSetting = function(_, variable, key, tbl, _, _, defaultVal)
      if tbl[key] == nil then
        tbl[key] = defaultVal
      end
      local s = {
        variable = variable,
        key = key,
        tbl = tbl,
        SetValueChangedCallback = function(self, cb) self.cb = cb end,
      }
      mock.settingsRegistered[variable] = s
      return s
    end,
    CreateCheckbox = function() end,
    CreateDropdown = function() end,
    CreateControlTextContainer = function()
      local items = {}
      return {
        Add = function(_, val, label) items[#items + 1] = { value = val, label = label } end,
        GetData = function() return items end,
      }
    end,
    CreateSliderOptions = function(minV, maxV, step)
      return { minV = minV, maxV = maxV, step = step, SetLabelFormatter = function() end }
    end,
    CreateSlider = function() end,
    RegisterAddOnCategory = function() end,
    OpenToCategory = function(id) mock.openedCategoryID = id end,
  }
end

function mock.fireEvent(event, ...)
  for _, f in ipairs(mock.frames) do
    if f.events[event] and f.scripts.OnEvent then
      f.scripts.OnEvent(f, event, ...)
    end
  end
end

function mock.makeTooltip(name, itemLink, ownerName)
  local tip = {
    name = name or "GameTooltip",
    itemLink = itemLink,
    ownerName = ownerName,
    addedLines = {},
  }
  function tip:GetName() return self.name end
  function tip:GetItem() return "Item", self.itemLink end
  function tip:GetOwner()
    if not self.ownerName then return nil end
    return { GetName = function() return self.ownerName end }
  end
  function tip:AddLine(text)
    self.addedLines[#self.addedLines + 1] = { left = text }
  end
  function tip:AddDoubleLine(left, right)
    self.addedLines[#self.addedLines + 1] = { left = left, right = right }
  end
  return tip
end

function mock.triggerTooltip(tip, data)
  local list = mock.tooltipPostCalls[0] or {}
  for _, fn in ipairs(list) do
    fn(tip, data)
  end
end
