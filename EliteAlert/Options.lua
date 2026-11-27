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

  category = Settings.RegisterVerticalLayoutCategory("EliteAlert")

  local function onStateChange()
    if ns.EvaluateTarget then
      ns.EvaluateTarget()
    end
  end

  local function onVisualChange()
    if ns.Display and ns.Display.ApplySettings then
      ns.Display.ApplySettings()
    end
  end

  local enabledSetting = Settings.RegisterAddOnSetting(
    category,
    "ELITEALERT_ENABLED",
    "enabled",
    db,
    Settings.VarType.Boolean,
    "Enable EliteAlert",
    ns.DEFAULT_DB.enabled
  )
  enabledSetting:SetValueChangedCallback(onStateChange)
  Settings.CreateCheckbox(
    category,
    enabledSetting,
    "Show the golden winged skull overlay when targeting an Elite or Boss creature."
  )

  local dungeonSetting = Settings.RegisterAddOnSetting(
    category,
    "ELITEALERT_DISABLE_IN_DUNGEONS",
    "disableInDungeons",
    db,
    Settings.VarType.Boolean,
    "Disable in dungeons and raids",
    ns.DEFAULT_DB.disableInDungeons
  )
  dungeonSetting:SetValueChangedCallback(onStateChange)
  Settings.CreateCheckbox(
    category,
    dungeonSetting,
    "Hide EliteAlert while inside 5-player dungeons, raids, or scenarios."
  )

  addSlider(
    category,
    "ELITEALERT_OPACITY",
    "opacity",
    db,
    "Overlay opacity",
    ns.DEFAULT_DB.opacity,
    0.10,
    1.0,
    0.05,
    formatPercent,
    "Opacity of the Elite/Boss alert overlay (default 80%).",
    onVisualChange
  )

  addSlider(
    category,
    "ELITEALERT_SCALE",
    "scale",
    db,
    "Overlay scale",
    ns.DEFAULT_DB.scale,
    0.50,
    2.0,
    0.10,
    formatPercent,
    "Size multiplier for the Elite/Boss alert overlay.",
    onVisualChange
  )

  Settings.RegisterAddOnCategory(category)
end

function ns.OpenOptions()
  if InCombatLockdown and InCombatLockdown() then
    print("|cffffd13bEliteAlert:|r Cannot open options during combat. Use /ea test to preview.")
    return
  end
  if category and Settings and Settings.OpenToCategory then
    Settings.OpenToCategory(category:GetID())
  else
    print("|cffffd13bEliteAlert:|r Use /ea test to preview.")
  end
end
