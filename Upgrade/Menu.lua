local _, ns = ...

local Menu = {}
ns.Menu = Menu

local pill = nil

local function makeBorder(frame)
  local edges = {}
  local function edge()
    local t = frame:CreateTexture(nil, "BORDER")
    t:SetColorTexture(0.35, 0.72, 0.90, 0.75)
    edges[#edges + 1] = t
    return t
  end

  local top = edge()
  top:SetPoint("TOPLEFT", 0, 0)
  top:SetPoint("TOPRIGHT", 0, 0)
  top:SetHeight(1)

  local bottom = edge()
  bottom:SetPoint("BOTTOMLEFT", 0, 0)
  bottom:SetPoint("BOTTOMRIGHT", 0, 0)
  bottom:SetHeight(1)

  local left = edge()
  left:SetPoint("TOPLEFT", 0, -1)
  left:SetPoint("BOTTOMLEFT", 0, 1)
  left:SetWidth(1)

  local right = edge()
  right:SetPoint("TOPRIGHT", 0, -1)
  right:SetPoint("BOTTOMRIGHT", 0, 1)
  right:SetWidth(1)

  frame.borderEdges = edges
end

local function setBorderColor(frame, r, g, b, a)
  if not frame or not frame.borderEdges then
    return
  end
  for _, tex in ipairs(frame.borderEdges) do
    tex:SetColorTexture(r, g, b, a)
  end
end

function Menu.SetSpecOverride(specKey)
  if not ns.charDb then
    return
  end
  if specKey ~= "auto" then
    ns.charDb.lastOffSpec = specKey
  end
  ns.charDb.specOverride = specKey
  ns.Spec.Invalidate()
  ns.Spec.Detect()
  Menu.Refresh()
end

function Menu.SetCompareSource(sourceKey)
  if not ns.charDb then
    return
  end
  ns.charDb.compareSource = sourceKey
  Menu.Refresh()
end

function Menu.QuickToggleSpec()
  if not ns.charDb then
    return
  end
  local current = ns.charDb.specOverride or "auto"
  if current ~= "auto" then
    ns.charDb.lastOffSpec = current
    Menu.SetSpecOverride("auto")
    return
  end

  local target = ns.charDb.lastOffSpec
  if not target then
    local state = ns.Spec.GetCurrent()
    local specs = ns.Weights.GetClassSpecs(state.classFile)
    for _, s in ipairs(specs) do
      if not state.spec or s.key ~= state.spec.key then
        target = s.key
        break
      end
    end
  end
  if target then
    Menu.SetSpecOverride(target)
  end
end

function Menu.OpenContextMenu(owner)
  if not (MenuUtil and MenuUtil.CreateContextMenu) then
    if ns.OpenOptions then
      ns.OpenOptions()
    end
    return
  end

  local L = ns.L
  local state = ns.Spec.GetCurrent()
  local classFile = state.classFile
  local activeSpec = state.spec
  local specs = ns.Weights.GetClassSpecs(classFile)
  local currentCompare = (ns.charDb and ns.charDb.compareSource) or "smart"

  -- Compute auto-detected spec label for display in the Auto radio item.
  local savedOverride = ns.charDb and ns.charDb.specOverride
  local autoLabel = L.SPEC_AUTO
  if savedOverride and savedOverride ~= "auto" and ns.charDb then
    ns.charDb.specOverride = "auto"
    ns.Spec.Invalidate()
    local autoState = ns.Spec.Detect()
    ns.charDb.specOverride = savedOverride
    ns.Spec.Invalidate()
    ns.Spec.Detect()
    if autoState and autoState.spec then
      autoLabel = string.format(L.MENU_AUTO_SPEC, autoState.spec.label)
    end
  elseif activeSpec then
    autoLabel = string.format(L.MENU_AUTO_SPEC, activeSpec.label)
  end

  MenuUtil.CreateContextMenu(owner, function(_, rootDescription)
    rootDescription:CreateTitle(L.MENU_TITLE_SPEC)

    rootDescription:CreateRadio(
      autoLabel,
      function() return ((ns.charDb and ns.charDb.specOverride) or "auto") == "auto" end,
      function() Menu.SetSpecOverride("auto") end
    )

    for _, spec in ipairs(specs) do
      local key = spec.key
      local label = spec.label
      local _, snapCount = ns.GearSet.GetSnapshot(key)
      if snapCount then
        label = string.format("%s (%s)", label, L.SRC_SAVED_SHORT)
      end
      rootDescription:CreateRadio(
        label,
        function() return ((ns.charDb and ns.charDb.specOverride) or "auto") == key end,
        function() Menu.SetSpecOverride(key) end
      )
    end

    rootDescription:CreateDivider()
    rootDescription:CreateTitle(L.MENU_TITLE_COMPARE)

    rootDescription:CreateRadio(
      L.COMPARE_SMART,
      function() return currentCompare == "smart" end,
      function() Menu.SetCompareSource("smart") end
    )
    rootDescription:CreateRadio(
      L.COMPARE_EQUIPPED,
      function() return currentCompare == "equipped" end,
      function() Menu.SetCompareSource("equipped") end
    )
    rootDescription:CreateRadio(
      L.COMPARE_OWNED,
      function() return currentCompare == "owned" end,
      function() Menu.SetCompareSource("owned") end
    )

    if activeSpec then
      local _, snapCount = ns.GearSet.GetSnapshot(activeSpec.key)
      local savedLabel = snapCount
        and string.format(L.COMPARE_SAVED_COUNT, activeSpec.label, snapCount)
        or string.format(L.COMPARE_SAVED_NONE, activeSpec.label)
      rootDescription:CreateRadio(
        savedLabel,
        function() return currentCompare == "saved" end,
        function() Menu.SetCompareSource("saved") end
      )
    end

    local eqSets = ns.GearSet.GetBlizzardSets()
    for _, eqSet in ipairs(eqSets) do
      local sourceKey = "eqset:" .. tostring(eqSet.id)
      rootDescription:CreateRadio(
        string.format(L.COMPARE_EQSET, eqSet.name),
        function() return currentCompare == sourceKey end,
        function() Menu.SetCompareSource(sourceKey) end
      )
    end

    rootDescription:CreateDivider()

    if activeSpec then
      local specKey = activeSpec.key
      local specName = activeSpec.label
      rootDescription:CreateButton(string.format(L.MENU_SAVE_SET, specName), function()
        local count = ns.GearSet.SaveSnapshot(specKey)
        print(L.PREFIX .. string.format(L.MSG_SET_SAVED, count, specName))
        Menu.Refresh()
      end)

      if ns.GearSet.GetSnapshot(specKey) then
        rootDescription:CreateButton(string.format(L.MENU_CLEAR_SET, specName), function()
          ns.GearSet.ClearSnapshot(specKey)
          print(L.PREFIX .. string.format(L.MSG_SET_CLEARED, specName))
          Menu.Refresh()
        end)
      end
    end

    rootDescription:CreateDivider()

    rootDescription:CreateCheckbox(
      L.MENU_LOCK_PILL,
      function() return ns.db and ns.db.menuLocked == true end,
      function()
        if ns.db then
          ns.db.menuLocked = not ns.db.menuLocked
        end
      end
    )

    rootDescription:CreateButton(L.MENU_HIDE_PILL, function()
      if ns.db then
        ns.db.showMenu = false
      end
      Menu.ApplySettings()
    end)

    rootDescription:CreateButton(L.MENU_OPTIONS, function()
      if ns.OpenOptions then
        ns.OpenOptions()
      end
    end)
  end)
end

function Menu.Refresh()
  if not pill or not pill.label then
    return
  end
  local state = ns.Spec.GetCurrent()
  local specLabel = state.spec and state.spec.label or "?"
  local _, baseTag = ns.GearSet.ResolveBaseline(state)
  local isManual = (state.source == "override")

  local text
  if baseTag then
    text = string.format("%s: %s [%s]", ns.L.ADDON_TITLE, specLabel, baseTag)
  else
    text = string.format("%s: %s", ns.L.ADDON_TITLE, specLabel)
  end
  pill.label:SetText(text)

  if isManual then
    pill.label:SetTextColor(1.0, 0.85, 0.25)
    setBorderColor(pill, 0.95, 0.75, 0.20, 0.90)
  else
    pill.label:SetTextColor(0.85, 0.95, 1.0)
    setBorderColor(pill, 0.35, 0.72, 0.90, 0.75)
  end

  local w = (pill.label.GetStringWidth and pill.label:GetStringWidth() or 120) + 20
  pill:SetWidth(math.max(116, math.floor(w + 0.5)))
end

function Menu.ApplySettings()
  if not pill then
    return
  end
  local db = ns.db or {}
  if db.enabled and db.showMenu ~= false then
    pill:Show()
  else
    pill:Hide()
  end
  Menu.Refresh()
end

function Menu.Init()
  if pill or not (CreateFrame and UIParent) then
    return
  end

  pill = CreateFrame("Button", "UpgradeQuickMenuButton", UIParent)
  pill:SetSize(150, 24)
  pill:SetFrameStrata("MEDIUM")
  pill:SetClampedToScreen(true)
  pill:EnableMouse(true)
  pill:SetMovable(true)
  pill:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  pill:RegisterForDrag("LeftButton")

  local pos = ns.db and ns.db.menuPos
  if type(pos) == "table" and pos.point then
    pill:SetPoint(pos.point, UIParent, pos.relPoint or pos.point, pos.x or 0, pos.y or 0)
  else
    pill:SetPoint("TOP", UIParent, "TOP", 0, -90)
  end

  local bg = pill:CreateTexture(nil, "BACKGROUND")
  bg:SetAllPoints(true)
  bg:SetColorTexture(0.06, 0.08, 0.12, 0.86)
  pill.bg = bg

  makeBorder(pill)

  local label = pill:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  label:SetPoint("CENTER", 0, 0)
  pill.label = label

  pill:SetScript("OnDragStart", function(self)
    if ns.db and ns.db.menuLocked then
      return
    end
    self:StartMoving()
  end)

  pill:SetScript("OnDragStop", function(self)
    self:StopMovingOrSizing()
    if ns.db and self.GetPoint then
      local point, _, relPoint, x, y = self:GetPoint(1)
      if point then
        ns.db.menuPos = { point = point, relPoint = relPoint, x = x, y = y }
      end
    end
  end)

  pill:SetScript("OnClick", function(self, button)
    if button == "RightButton" then
      Menu.QuickToggleSpec()
    else
      Menu.OpenContextMenu(self)
    end
  end)

  pill:SetScript("OnEnter", function(self)
    if self.bg then
      self.bg:SetColorTexture(0.11, 0.15, 0.22, 0.94)
    end
    if GameTooltip and GameTooltip.SetOwner then
      GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
      GameTooltip:SetText(ns.L.ADDON_TITLE, 0.45, 0.85, 1.0)
      GameTooltip:AddLine(ns.L.PILL_TIP_LEFT, 1, 1, 1)
      GameTooltip:AddLine(ns.L.PILL_TIP_RIGHT, 0.85, 0.85, 0.85)
      GameTooltip:AddLine(ns.L.PILL_TIP_DRAG, 0.65, 0.65, 0.65)
      GameTooltip:Show()
    end
  end)

  pill:SetScript("OnLeave", function(self)
    if self.bg then
      self.bg:SetColorTexture(0.06, 0.08, 0.12, 0.86)
    end
    if GameTooltip and GameTooltip.Hide then
      GameTooltip:Hide()
    end
  end)

  Menu.ApplySettings()
end

function Menu.GetFrame()
  return pill
end
