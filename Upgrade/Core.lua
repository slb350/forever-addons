local addonName, ns = ...

local DEFAULT_DB = {
  enabled = true,
  showMenu = true,
  menuLocked = false,
  weightMode = "auto",
  showDowngrades = true,
  showScore = false,
  shiftBreakdown = true,
  showUnusable = false,
  respectCaps = true,
  ignoreEnchants = true,
  sidegradeThreshold = 1.0,
}

local DEFAULT_CHAR_DB = {
  specOverride = "auto",
  compareSource = "smart",
  lastOffSpec = nil,
}

ns.DEFAULT_DB = DEFAULT_DB
ns.DEFAULT_CHAR_DB = DEFAULT_CHAR_DB

local function copyDefaults(dst, defaults)
  for k, v in pairs(defaults) do
    if dst[k] == nil then
      dst[k] = v
    end
  end
end

local function printMsg(msg)
  print(ns.L.PREFIX .. msg)
end

local function findSpecByInput(classFile, arg)
  if not arg or arg == "" then
    return nil
  end
  local target = strlower and strlower(arg) or string.lower(arg)
  local specs = ns.Weights.GetClassSpecs(classFile)
  for _, spec in ipairs(specs) do
    local lowerLabel = strlower and strlower(spec.label) or string.lower(spec.label)
    if target == spec.key or target == lowerLabel or spec.key:sub(1, #target) == target then
      return spec
    end
  end
  return nil
end

function ns.PrintStatus()
  local L = ns.L
  local state = ns.Spec.Detect()
  local mode = ns.Spec.GetMode(state.level)
  local specLabel = state.spec and state.spec.label or "Unknown"
  if state.isDefault then
    specLabel = specLabel .. L.SPEC_DEFAULT_SUFFIX
  end
  local baseKind, baseTag = ns.GearSet.ResolveBaseline(state)
  local compareDesc = baseTag and (baseKind .. ":" .. baseTag) or baseKind

  printMsg(string.format(L.MSG_STATUS_HEADER, state.classFile, state.level, specLabel, state.spec and state.spec.key or "?", mode, compareDesc))

  local tp = state.treePoints or { 0, 0, 0 }
  local treeStr = string.format("%d/%d/%d", tp[1] or 0, tp[2] or 0, tp[3] or 0)
  printMsg(string.format(L.MSG_STATUS_TREES, treeStr, state.source or "unknown"))

  if mode == "raid" and state.spec and (state.spec.hitCap or state.spec.expertiseCap) then
    local caps = ns.Spec.GetLiveCaps(state.spec)
    printMsg(string.format(L.MSG_STATUS_CAPS, caps.hit or 0, state.spec.hitCap or 0, caps.expertise or 0, state.spec.expertiseCap or 0))
  end
end

function ns.PrintWeights()
  local L = ns.L
  local state = ns.Spec.GetCurrent()
  local spec = state.spec
  if not spec then
    return
  end
  local mode = ns.Spec.GetMode(state.level)
  local liveCaps = (mode == "raid" and ns.db.respectCaps) and ns.Spec.GetLiveCaps(spec) or nil
  local eff = ns.Weights.GetEffectiveWeights(spec, mode, liveCaps, ns.db.respectCaps)

  local list = {}
  for k, v in pairs(eff) do
    if v and v > 0 then
      list[#list + 1] = { key = k, val = v }
    end
  end
  table.sort(list, function(a, b)
    if a.val ~= b.val then
      return a.val > b.val
    end
    return a.key < b.key
  end)

  printMsg(string.format(L.MSG_WEIGHTS_HEADER, spec.label, mode))
  local parts = {}
  for _, entry in ipairs(list) do
    local label = ns.Weights.STAT_LABELS[entry.key] or entry.key
    parts[#parts + 1] = string.format("%s=%.2f", label, entry.val)
  end
  printMsg(table.concat(parts, ", "))
end

function ns.RunSelfTest()
  local L = ns.L
  local state = ns.Spec.Detect()
  local spec = state.spec
  if not spec then
    return
  end
  local mode = ns.Spec.GetMode(state.level)
  local liveCaps = (mode == "raid" and ns.db.respectCaps) and ns.Spec.GetLiveCaps(spec) or nil
  local eff = ns.Weights.GetEffectiveWeights(spec, mode, liveCaps, ns.db.respectCaps)

  printMsg(string.format(L.MSG_TEST_HEADER, spec.label, mode))
  local found = 0
  local checkSlots = { 1, 2, 3, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18 }
  for _, slotID in ipairs(checkSlots) do
    local link = GetInventoryItemLink and GetInventoryItemLink("player", slotID) or nil
    if link then
      local item = ns.Parser.ParseItem(link, nil, ns.db.ignoreEnchants)
      if item then
        local role = (slotID == 16 and "mh") or (slotID == 17 and "oh") or nil
        local score = ns.Scorer.ScoreItem(item, spec, eff, role)
        printMsg(string.format("  Slot %d: %s -> %.1f", slotID, item.itemName or link, score))
        found = found + 1
      end
    end
  end
  if found == 0 then
    printMsg(L.MSG_TEST_EMPTY)
  end
end

local function handleSpecCommand(arg)
  local L = ns.L
  local state = ns.Spec.GetCurrent()
  local classFile = state.classFile
  local target = strlower and strlower(arg) or string.lower(arg)

  if target == "auto" then
    ns.Menu.SetSpecOverride("auto")
    printMsg(L.MSG_SPEC_AUTO)
    return
  end

  local spec = findSpecByInput(classFile, arg)
  if spec then
    ns.Menu.SetSpecOverride(spec.key)
    printMsg(string.format(L.MSG_SPEC_SET, spec.label))
    return
  end

  local specs = ns.Weights.GetClassSpecs(classFile)
  local names = {}
  for _, s in ipairs(specs) do
    names[#names + 1] = s.key
  end
  printMsg(string.format(L.MSG_SPEC_UNKNOWN, arg, classFile, table.concat(names, ", ")))
end

local function handleSaveOrClear(isSave, arg)
  local L = ns.L
  local state = ns.Spec.GetCurrent()
  local spec = (arg and arg ~= "") and findSpecByInput(state.classFile, arg) or state.spec
  if not spec then
    printMsg(L.MSG_USAGE)
    return
  end
  if isSave then
    local count = ns.GearSet.SaveSnapshot(spec.key)
    printMsg(string.format(L.MSG_SET_SAVED, count, spec.label))
  else
    if ns.GearSet.ClearSnapshot(spec.key) then
      printMsg(string.format(L.MSG_SET_CLEARED, spec.label))
    else
      printMsg(string.format(L.MSG_SET_NONE, spec.label))
    end
  end
  if ns.Menu and ns.Menu.Refresh then
    ns.Menu.Refresh()
  end
end

local function handleCompareCommand(arg)
  local L = ns.L
  local target = strlower and strlower(arg or "") or string.lower(arg or "")
  if target == "smart" or target == "equipped" or target == "owned" or target == "saved" then
    ns.Menu.SetCompareSource(target)
    printMsg(string.format(L.MSG_COMPARE_SET, target))
  else
    printMsg(string.format(L.MSG_COMPARE_UNKNOWN, arg or ""))
  end
end

function ns.ToggleMenu()
  if not ns.db then
    return
  end
  ns.db.showMenu = (ns.db.showMenu == false)
  if ns.Menu and ns.Menu.ApplySettings then
    ns.Menu.ApplySettings()
  end
  printMsg(ns.db.showMenu and ns.L.MSG_MENU_SHOWN or ns.L.MSG_MENU_HIDDEN)
end

function ns.HandleSlash(msg)
  local cleaned = strtrim and strtrim(msg or "") or (msg or ""):match("^%s*(.-)%s*$")
  if cleaned == "" then
    if ns.OpenOptions then
      ns.OpenOptions()
    else
      ns.PrintStatus()
    end
    return
  end

  local cmd, rest = cleaned:match("^(%S+)%s*(.*)$")
  cmd = strlower and strlower(cmd) or string.lower(cmd)

  if cmd == "status" then
    ns.PrintStatus()
  elseif cmd == "weights" then
    ns.PrintWeights()
  elseif cmd == "test" then
    ns.RunSelfTest()
  elseif cmd == "menu" then
    ns.ToggleMenu()
  elseif cmd == "save" then
    handleSaveOrClear(true, rest)
  elseif cmd == "clear" then
    handleSaveOrClear(false, rest)
  elseif cmd == "compare" and rest and rest ~= "" then
    handleCompareCommand(rest)
  elseif cmd == "spec" and rest and rest ~= "" then
    handleSpecCommand(rest)
  else
    printMsg(ns.L.MSG_USAGE)
  end
end

function _G.Upgrade_OnAddonCompartmentClick(_, buttonName)
  if buttonName == "RightButton" then
    if ns.OpenOptions then
      ns.OpenOptions()
    end
  else
    ns.ToggleMenu()
  end
end

local frame = CreateFrame("Frame")
frame:RegisterEvent("ADDON_LOADED")
frame:RegisterEvent("PLAYER_ENTERING_WORLD")
frame:RegisterEvent("PLAYER_LEVEL_UP")
frame:RegisterEvent("PLAYER_TALENT_UPDATE")
frame:RegisterEvent("ACTIVE_TALENT_GROUP_CHANGED")
frame:RegisterEvent("ACTIVE_COMBAT_CONFIG_CHANGED")
frame:RegisterEvent("TRAIT_CONFIG_UPDATED")
frame:RegisterEvent("BAG_UPDATE_DELAYED")
frame:RegisterEvent("PLAYER_EQUIPMENT_CHANGED")

frame:SetScript("OnEvent", function(self, event, arg1)
  if event == "ADDON_LOADED" then
    if arg1 ~= addonName then
      return
    end
    self:UnregisterEvent("ADDON_LOADED")
    if type(UpgradeDB) ~= "table" then
      UpgradeDB = {}
    end
    copyDefaults(UpgradeDB, DEFAULT_DB)
    ns.db = UpgradeDB

    if type(UpgradeCharDB) ~= "table" then
      UpgradeCharDB = {}
    end
    copyDefaults(UpgradeCharDB, DEFAULT_CHAR_DB)
    if type(UpgradeCharDB.savedSets) ~= "table" then
      UpgradeCharDB.savedSets = {}
    end
    ns.charDb = UpgradeCharDB

    if ns.Tooltip and ns.Tooltip.Init then
      ns.Tooltip.Init()
    end
    if ns.Menu and ns.Menu.Init then
      ns.Menu.Init()
    end
    if ns.RegisterOptions then
      ns.RegisterOptions()
    end
    return
  end

  if event == "BAG_UPDATE_DELAYED" or event == "PLAYER_EQUIPMENT_CHANGED" then
    if ns.GearSet and ns.GearSet.Invalidate then
      ns.GearSet.Invalidate()
    end
    return
  end

  if ns.Spec and ns.Spec.Invalidate then
    ns.Spec.Invalidate()
  end
  if ns.GearSet and ns.GearSet.Invalidate then
    ns.GearSet.Invalidate()
  end
  if event == "PLAYER_ENTERING_WORLD" and ns.Spec and ns.Spec.Detect then
    ns.Spec.Detect()
  end
  if ns.Menu and ns.Menu.Refresh then
    ns.Menu.Refresh()
  end
end)

SLASH_UPGRADE1 = "/upg"
SLASH_UPGRADE2 = "/upgrade"
SlashCmdList.UPGRADE = function(msg)
  ns.HandleSlash(msg)
end
