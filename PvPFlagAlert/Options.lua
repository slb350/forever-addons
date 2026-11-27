local _, ns = ...

local category = nil

local function formatPercent(value)
  return string.format("%d%%", math.floor(value * 100 + 0.5))
end

local function addSlider(cat, variable, key, db, label, defaultVal, minVal, maxVal, step, formatter, tooltip, onChange)
  if not (Settings.CreateSlider and Settings.CreateSliderOptions) then
    return
  end
  local setting = Settings.RegisterAddOnSetting(
    cat,
    variable,
    key,
    db,
    Settings.VarType.Number,
    label,
    defaultVal
  )
  setting:SetValueChangedCallback(onChange)
  local opts = Settings.CreateSliderOptions(minVal, maxVal, step)
  if opts.SetLabelFormatter and MinimalSliderWithSteppersMixin and MinimalSliderWithSteppersMixin.Label then
    opts:SetLabelFormatter(MinimalSliderWithSteppersMixin.Label.Right, formatter)
  end
  Settings.CreateSlider(cat, setting, opts, tooltip)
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

  category = Settings.RegisterVerticalLayoutCategory("PvPFlagAlert")

  local function onStateChange()
    if ns.EvaluatePvP then
      ns.EvaluatePvP()
    end
  end

  local function onVisualChange()
    if ns.Display and ns.Display.ApplySettings then
      ns.Display.ApplySettings()
    end
  end

  local enabledSetting = Settings.RegisterAddOnSetting(
    category,
    "PVPFLAGALERT_ENABLED",
    "enabled",
    db,
    Settings.VarType.Boolean,
    "Enable PvPFlagAlert",
    ns.DEFAULT_DB.enabled
  )
  enabledSetting:SetValueChangedCallback(onStateChange)
  Settings.CreateCheckbox(
    category,
    enabledSetting,
    "Show giant crossed swords with a countdown timer for the first 10 seconds and last 10 seconds of your PvP flag."
  )

  local targetSetting = Settings.RegisterAddOnSetting(
    category,
    "PVPFLAGALERT_WARN_PVP_TARGET",
    "warnOnPvPTarget",
    db,
    Settings.VarType.Boolean,
    "Warn when targeting a PvP-flagged unit",
    ns.DEFAULT_DB.warnOnPvPTarget
  )
  targetSetting:SetValueChangedCallback(onStateChange)
  Settings.CreateCheckbox(
    category,
    targetSetting,
    "Show crossed swords (with no countdown) when targeting a PvP-flagged player or NPC."
  )

  local hideBGSetting = Settings.RegisterAddOnSetting(
    category,
    "PVPFLAGALERT_HIDE_PVP_INSTANCES",
    "hideInPvPInstances",
    db,
    Settings.VarType.Boolean,
    "Hide in Battlegrounds and Arenas",
    ns.DEFAULT_DB.hideInPvPInstances
  )
  hideBGSetting:SetValueChangedCallback(onStateChange)
  Settings.CreateCheckbox(
    category,
    hideBGSetting,
    "Hide the overlay inside Battlegrounds and Arenas."
  )

  addSlider(
    category,
    "PVPFLAGALERT_OPACITY",
    "opacity",
    db,
    "Overlay opacity",
    ns.DEFAULT_DB.opacity,
    0.10,
    1.0,
    0.05,
    formatPercent,
    "Opacity of the crossed swords and countdown timer (default 80%).",
    onVisualChange
  )

  addSlider(
    category,
    "PVPFLAGALERT_SCALE",
    "scale",
    db,
    "Overlay scale",
    ns.DEFAULT_DB.scale,
    0.50,
    2.0,
    0.10,
    formatPercent,
    "Size multiplier for the crossed swords overlay.",
    onVisualChange
  )

  Settings.RegisterAddOnCategory(category)
end

function ns.OpenOptions()
  if InCombatLockdown and InCombatLockdown() then
    print("|cffff4444PvPFlagAlert:|r Cannot open options during combat. Use /pvpflag test to preview.")
    return
  end
  if category and Settings and Settings.OpenToCategory then
    Settings.OpenToCategory(category:GetID())
  else
    print("|cffff4444PvPFlagAlert:|r Use /pvpflag test to preview.")
  end
end
