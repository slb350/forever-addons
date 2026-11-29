local _, ns = ...

local category = nil

local function formatPercent(value)
  return string.format("%d%%", math.floor(value + 0.5))
end

local function formatScale(value)
  return string.format("%d%%", math.floor(value * 100 + 0.5))
end

local function formatSeconds(value)
  return string.format("%ds", math.floor(value + 0.5))
end

local function formatFights(value)
  return string.format("%d fights", math.floor(value + 0.5))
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

  category = Settings.RegisterVerticalLayoutCategory("HealerAlert")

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

  addCheckbox("HEALERALERT_ENABLED", "enabled", "Enable HealerAlert", "Enable low-mana party warnings and personal tank alert icons.")
  addCheckbox("HEALERALERT_LOW_MANA", "warnLowMana", "Auto-warn party on low mana", "Send a warning to /p when your mana drops below the threshold.")
  addCheckbox("HEALERALERT_HEALER_ONLY", "healerClassesOnly", "Healer classes only for mana warning", "Only send low-mana /p warnings on Priest, Paladin, Druid, and Shaman characters.")

  addSlider(
    category,
    "HEALERALERT_MANA_THRESHOLD",
    "manaThreshold",
    db,
    "Low mana threshold",
    ns.DEFAULT_DB.manaThreshold,
    5,
    50,
    5,
    formatPercent,
    "Mana percentage below which HealerAlert warns /p.",
    onStateChange
  )

  addSlider(
    category,
    "HEALERALERT_MANA_COOLDOWN",
    "manaCooldown",
    db,
    "Low mana warning cooldown",
    ns.DEFAULT_DB.manaCooldown,
    10,
    120,
    5,
    formatSeconds,
    "Minimum seconds between automatic low-mana /p warnings.",
    onStateChange
  )

  addCheckbox("HEALERALERT_WARN_RF", "warnRighteousFury", "Warn on missing Righteous Fury", "Show a personal icon (not party chat) when a Paladin tank does not have Righteous Fury active.")
  addCheckbox("HEALERALERT_TRACK_HS", "trackHolyShield", "Track Paladin Holy Shield usage", "Inspect Paladin tanks for Holy Shield talent and warn personally if it goes unused across recent fights.")
  addCheckbox("HEALERALERT_TRACK_SB", "trackShieldBlock", "Track Warrior Shield Block usage", "Warn personally when a Warrior tank with a shield does not use Shield Block across recent fights (when combat data is readable).")

  addSlider(
    category,
    "HEALERALERT_WARN_FIGHTS",
    "warnAfterFights",
    db,
    "Warn after missed fights",
    ns.DEFAULT_DB.warnAfterFights,
    2,
    6,
    1,
    formatFights,
    "Consecutive fights with 0 observed uses before showing the Holy Shield or Shield Block reminder icon.",
    onStateChange
  )

  addSlider(
    category,
    "HEALERALERT_MIN_FIGHT",
    "minFightDuration",
    db,
    "Minimum fight duration",
    ns.DEFAULT_DB.minFightDuration,
    3,
    15,
    1,
    formatSeconds,
    "Ignore very short pulls shorter than this duration.",
    onStateChange
  )

  addCheckbox("HEALERALERT_SOUND", "soundEnabled", "Play alert sound", "Play a gentle sound when a new personal tank alert icon appears.")
  addCheckbox("HEALERALERT_LOCKED", "locked", "Lock icon position", "Prevent dragging the HealerAlert icon strip.")

  addSlider(
    category,
    "HEALERALERT_SCALE",
    "scale",
    db,
    "Icon scale",
    ns.DEFAULT_DB.scale,
    0.60,
    1.80,
    0.10,
    formatScale,
    "Size multiplier for the HealerAlert icon strip.",
    onVisualChange
  )

  Settings.RegisterAddOnCategory(category)
end

function ns.OpenOptions()
  if InCombatLockdown and InCombatLockdown() then
    print("|cff47d1ffHealerAlert:|r Cannot open options during combat. Use /ha status or /ha test.")
    return
  end
  if category and Settings and Settings.OpenToCategory then
    Settings.OpenToCategory(category:GetID())
  else
    print("|cff47d1ffHealerAlert:|r Use /ha status or /ha test.")
  end
end
