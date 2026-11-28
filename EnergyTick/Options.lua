local _, ns = ...

local category = nil

local function formatPercent(value)
  return string.format("%d%%", math.floor(value * 100 + 0.5))
end

local function formatPx(value)
  return string.format("%dpx", math.floor(value + 0.5))
end

local function formatSeconds(value)
  return string.format("%.2fs", value)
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

  category = Settings.RegisterVerticalLayoutCategory("EnergyTick")

  local function onChange()
    if ns.Display and ns.Display.ApplySettings then
      ns.Display.ApplySettings()
    end
    if ns.Evaluate then
      ns.Evaluate()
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
    setting:SetValueChangedCallback(onChange)
    Settings.CreateCheckbox(category, setting, tooltip)
  end

  addCheckbox("ENERGYTICK_ENABLED", "enabled", "Enable EnergyTick", "Show a 2-second Energy tick spark bar while in Cat Form or on Rogue, and a Druid mana bar while shapeshifted.")
  addCheckbox("ENERGYTICK_COMBAT_ONLY", "combatOnly", "Show in combat only", "Hide the Energy tick and shapeshift mana bars outside of combat.")
  addCheckbox("ENERGYTICK_COUNTDOWN", "showCountdown", "Show countdown text", "Display seconds until the next Energy tick on the bar.")
  addCheckbox("ENERGYTICK_SHIFT_ZONE", "showShiftZone", "Highlight powershift wait zone", "Shade the end of the bar red so you avoid powershifting right before an Energy tick.")
  addCheckbox("ENERGYTICK_MANA_BAR", "showManaBar", "Show mana bar when shapeshifted", "Show your Druid mana bar underneath while in any shapeshift form (Cat, Bear, Travel, Aquatic, or Moonkin).")
  addCheckbox("ENERGYTICK_MANA_TEXT", "showManaText", "Show mana text", "Display current and maximum mana values on the shapeshift mana bar.")
  addCheckbox("ENERGYTICK_LOCKED", "locked", "Lock bar position", "Prevent dragging the EnergyTick bar.")

  addSlider(
    category,
    "ENERGYTICK_WAIT_SEC",
    "shiftWaitSeconds",
    db,
    "Wait zone window",
    ns.DEFAULT_DB.shiftWaitSeconds,
    0.10,
    0.80,
    0.05,
    formatSeconds,
    "How many seconds before a tick to highlight as the 'wait for tick' powershift zone.",
    onChange
  )

  addSlider(
    category,
    "ENERGYTICK_WIDTH",
    "width",
    db,
    "Bar width",
    ns.DEFAULT_DB.width,
    100,
    420,
    10,
    formatPx,
    "Width of the Energy tick bar.",
    onChange
  )

  addSlider(
    category,
    "ENERGYTICK_HEIGHT",
    "height",
    db,
    "Bar height",
    ns.DEFAULT_DB.height,
    6,
    36,
    2,
    formatPx,
    "Height of the Energy tick bar.",
    onChange
  )

  addSlider(
    category,
    "ENERGYTICK_MANA_HEIGHT",
    "manaHeight",
    db,
    "Mana bar height",
    ns.DEFAULT_DB.manaHeight,
    6,
    32,
    2,
    formatPx,
    "Height of the Druid shapeshift mana bar.",
    onChange
  )

  addSlider(
    category,
    "ENERGYTICK_OPACITY",
    "opacity",
    db,
    "Bar opacity",
    ns.DEFAULT_DB.opacity,
    0.20,
    1.0,
    0.05,
    formatPercent,
    "Opacity of the EnergyTick bar.",
    onChange
  )

  addSlider(
    category,
    "ENERGYTICK_SCALE",
    "scale",
    db,
    "Bar scale",
    ns.DEFAULT_DB.scale,
    0.50,
    2.0,
    0.10,
    formatPercent,
    "Scale multiplier for the EnergyTick bar.",
    onChange
  )

  Settings.RegisterAddOnCategory(category)
end

function ns.OpenOptions()
  if InCombatLockdown and InCombatLockdown() then
    print("|cffffd13bEnergyTick:|r Cannot open options during combat. Use /et test to preview.")
    return
  end
  if category and Settings and Settings.OpenToCategory then
    Settings.OpenToCategory(category:GetID())
  else
    print("|cffffd13bEnergyTick:|r Use /et test to preview.")
  end
end
