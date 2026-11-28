local _, ns = ...

local category = nil

local function formatPercent(value)
  return string.format("%d%%", math.floor(value * 100 + 0.5))
end

local function formatSeconds(value)
  return string.format("%.1fs", value)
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

  category = Settings.RegisterVerticalLayoutCategory("PetAlert")

  local function onStateChange()
    if ns.Evaluate then
      ns.Evaluate()
    end
  end

  local function onVisualChange()
    if ns.Display and ns.Display.ApplySettings then
      ns.Display.ApplySettings()
    end
  end

  local function addCheckbox(variable, key, label, tooltip)
    local setting = Settings.RegisterAddOnSetting(
      category,
      variable,
      key,
      db,
      Settings.VarType.Boolean,
      label,
      ns.DEFAULT_DB[key]
    )
    setting:SetValueChangedCallback(onStateChange)
    Settings.CreateCheckbox(category, setting, tooltip)
  end

  addCheckbox("PETALERT_ENABLED", "enabled", "Enable PetAlert", "Show a pulsing screen alert when your pet dies, disappears, or sits on Passive.")
  addCheckbox("PETALERT_DEAD", "alertDead", "Alert when pet dies", "Flash a red PET DEAD! warning when your pet is dead.")
  addCheckbox("PETALERT_MISSING", "alertMissing", "Alert when pet is missing", "Flash a NO PET! warning when you have no active pet.")
  addCheckbox("PETALERT_PASSIVE", "alertPassive", "Alert when pet is Passive in combat", "Flash a PET PASSIVE! warning when your pet is set to Passive during combat.")
  addCheckbox("PETALERT_COMBAT_ONLY", "combatOnly", "Only alert in combat", "Suppress PetAlert outside of combat.")
  addCheckbox("PETALERT_IGNORE_SAC", "ignoreDemonicSacrifice", "Ignore with Demonic Sacrifice", "Do not warn about a missing pet while a Warlock Demonic Sacrifice buff is active.")
  addCheckbox("PETALERT_SOUND", "soundEnabled", "Play warning sound", "Play an alert sound while PetAlert is flashing.")

  addSlider(
    category,
    "PETALERT_SOUND_INTERVAL",
    "soundInterval",
    db,
    "Sound repeat interval",
    ns.DEFAULT_DB.soundInterval,
    1.0,
    10.0,
    0.5,
    formatSeconds,
    "Seconds between repeated warning sounds.",
    onVisualChange
  )

  addSlider(
    category,
    "PETALERT_OPACITY",
    "opacity",
    db,
    "Banner opacity",
    ns.DEFAULT_DB.opacity,
    0.20,
    1.0,
    0.05,
    formatPercent,
    "Maximum opacity of the pulsing PetAlert banner.",
    onVisualChange
  )

  addSlider(
    category,
    "PETALERT_SCALE",
    "scale",
    db,
    "Banner scale",
    ns.DEFAULT_DB.scale,
    0.50,
    2.0,
    0.10,
    formatPercent,
    "Size multiplier for the PetAlert banner.",
    onVisualChange
  )

  Settings.RegisterAddOnCategory(category)
end

function ns.OpenOptions()
  if InCombatLockdown and InCombatLockdown() then
    print("|cffff5533PetAlert:|r Cannot open options during combat. Use /pa test to preview.")
    return
  end
  if category and Settings and Settings.OpenToCategory then
    Settings.OpenToCategory(category:GetID())
  else
    print("|cffff5533PetAlert:|r Use /pa test to preview.")
  end
end
