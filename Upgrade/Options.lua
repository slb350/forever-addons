local _, ns = ...

local category = nil

local function formatPercent(value)
  return string.format("%.1f%%", value)
end

function ns.RegisterOptions()
  if category then
    return
  end
  if not (Settings and Settings.RegisterVerticalLayoutCategory and Settings.RegisterAddOnSetting and Settings.CreateCheckbox and Settings.RegisterAddOnCategory) then
    return
  end

  local db = ns.db
  if not db then
    return
  end

  local L = ns.L
  category = Settings.RegisterVerticalLayoutCategory(L.ADDON_TITLE)

  local function onSpecOptionChange()
    if ns.Spec and ns.Spec.Invalidate then
      ns.Spec.Invalidate()
    end
    if ns.Menu and ns.Menu.Refresh then
      ns.Menu.Refresh()
    end
  end

  local function onMenuOptionChange()
    if ns.Menu and ns.Menu.ApplySettings then
      ns.Menu.ApplySettings()
    end
  end

  local function addCheckbox(variable, key, label, tooltip, onChange)
    local setting = Settings.RegisterAddOnSetting(
      category,
      variable,
      key,
      db,
      Settings.VarType.Boolean,
      label,
      ns.DEFAULT_DB[key]
    )
    if onChange then
      setting:SetValueChangedCallback(onChange)
    end
    Settings.CreateCheckbox(category, setting, tooltip)
  end

  addCheckbox("UPGRADE_ENABLED", "enabled", L.OPT_ENABLED, L.OPT_ENABLED_TIP, onMenuOptionChange)
  addCheckbox("UPGRADE_SHOW_MENU", "showMenu", L.OPT_SHOW_MENU, L.OPT_SHOW_MENU_TIP, onMenuOptionChange)
  addCheckbox("UPGRADE_LOCK_MENU", "menuLocked", L.OPT_LOCK_MENU, L.OPT_LOCK_MENU_TIP)

  if Settings.CreateDropdown and Settings.CreateControlTextContainer and ns.charDb then
    local specSetting = Settings.RegisterAddOnSetting(
      category,
      "UPGRADE_SPEC_OVERRIDE",
      "specOverride",
      ns.charDb,
      Settings.VarType.String,
      L.OPT_SPEC_OVERRIDE,
      ns.DEFAULT_CHAR_DB.specOverride
    )
    specSetting:SetValueChangedCallback(onSpecOptionChange)
    local function getSpecOptions()
      local c = Settings.CreateControlTextContainer()
      c:Add("auto", L.SPEC_AUTO)
      local classFile = nil
      if UnitClass then
        local _, cf = UnitClass("player")
        classFile = cf
      end
      if classFile and ns.Weights then
        local specs = ns.Weights.GetClassSpecs(classFile)
        for _, spec in ipairs(specs) do
          c:Add(spec.key, spec.label)
        end
      end
      return c:GetData()
    end
    Settings.CreateDropdown(category, specSetting, getSpecOptions, L.OPT_SPEC_OVERRIDE_TIP)

    local compareSetting = Settings.RegisterAddOnSetting(
      category,
      "UPGRADE_COMPARE_SOURCE",
      "compareSource",
      ns.charDb,
      Settings.VarType.String,
      L.OPT_COMPARE_SOURCE,
      ns.DEFAULT_CHAR_DB.compareSource
    )
    compareSetting:SetValueChangedCallback(onSpecOptionChange)
    local function getCompareOptions()
      local c = Settings.CreateControlTextContainer()
      c:Add("smart", L.COMPARE_SMART)
      c:Add("equipped", L.COMPARE_EQUIPPED)
      c:Add("owned", L.COMPARE_OWNED)
      c:Add("saved", "Saved Spec Set")
      return c:GetData()
    end
    Settings.CreateDropdown(category, compareSetting, getCompareOptions, L.OPT_COMPARE_SOURCE_TIP)

    local modeSetting = Settings.RegisterAddOnSetting(
      category,
      "UPGRADE_WEIGHT_MODE",
      "weightMode",
      db,
      Settings.VarType.String,
      L.OPT_WEIGHT_MODE,
      ns.DEFAULT_DB.weightMode
    )
    local function getModeOptions()
      local c = Settings.CreateControlTextContainer()
      c:Add("auto", L.MODE_AUTO)
      c:Add("leveling", L.MODE_LEVELING)
      c:Add("raid", L.MODE_RAID)
      return c:GetData()
    end
    Settings.CreateDropdown(category, modeSetting, getModeOptions, L.OPT_WEIGHT_MODE_TIP)
  end

  addCheckbox("UPGRADE_SHOW_DOWNGRADES", "showDowngrades", L.OPT_SHOW_DOWNGRADES, L.OPT_SHOW_DOWNGRADES_TIP)
  addCheckbox("UPGRADE_SHOW_SCORE", "showScore", L.OPT_SHOW_SCORE, L.OPT_SHOW_SCORE_TIP)
  addCheckbox("UPGRADE_SHIFT_BREAKDOWN", "shiftBreakdown", L.OPT_SHIFT_BREAKDOWN, L.OPT_SHIFT_BREAKDOWN_TIP)
  addCheckbox("UPGRADE_SHOW_UNUSABLE", "showUnusable", L.OPT_SHOW_UNUSABLE, L.OPT_SHOW_UNUSABLE_TIP)
  addCheckbox("UPGRADE_RESPECT_CAPS", "respectCaps", L.OPT_RESPECT_CAPS, L.OPT_RESPECT_CAPS_TIP)
  addCheckbox("UPGRADE_IGNORE_ENCHANTS", "ignoreEnchants", L.OPT_IGNORE_ENCHANTS, L.OPT_IGNORE_ENCHANTS_TIP)

  if Settings.CreateSlider and Settings.CreateSliderOptions then
    local thresholdSetting = Settings.RegisterAddOnSetting(
      category,
      "UPGRADE_SIDEGRADE_THRESHOLD",
      "sidegradeThreshold",
      db,
      Settings.VarType.Number,
      L.OPT_SIDEGRADE_PCT,
      ns.DEFAULT_DB.sidegradeThreshold
    )
    local opts = Settings.CreateSliderOptions(0.0, 5.0, 0.5)
    if opts.SetLabelFormatter and MinimalSliderWithSteppersMixin and MinimalSliderWithSteppersMixin.Label then
      opts:SetLabelFormatter(MinimalSliderWithSteppersMixin.Label.Right, formatPercent)
    end
    Settings.CreateSlider(category, thresholdSetting, opts, L.OPT_SIDEGRADE_PCT_TIP)
  end

  Settings.RegisterAddOnCategory(category)
end

function ns.OpenOptions()
  if InCombatLockdown and InCombatLockdown() then
    print(ns.L.PREFIX .. ns.L.MSG_COMBAT_OPTIONS)
    return
  end
  if category and Settings and Settings.OpenToCategory then
    Settings.OpenToCategory(category:GetID())
  else
    print(ns.L.PREFIX .. ns.L.MSG_OPTIONS_UNAVAILABLE)
  end
end
