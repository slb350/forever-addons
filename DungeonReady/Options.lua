local _, ns = ...

local category = nil

local function formatPercent(value)
  return string.format("%d%%", math.floor(value + 0.5))
end

local function formatScale(value)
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

  category = Settings.RegisterVerticalLayoutCategory("DungeonReady")

  local function onRefresh()
    if ns.Display and ns.Display.ApplySettings then
      ns.Display.ApplySettings()
    end
    if ns.Refresh then
      ns.Refresh()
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
    setting:SetValueChangedCallback(onRefresh)
    Settings.CreateCheckbox(category, setting, tooltip)
  end

  addCheckbox("DUNGEONREADY_ENABLED", "enabled", "Enable DungeonReady", "Enable Forever pre-pull buff check, durability alert, and 5/hr lockout tracking.")
  addCheckbox("DUNGEONREADY_READY_CHECK", "openOnReadyCheck", "Open on Ready Check", "Automatically show the buff readiness panel when a Ready Check starts.")
  addCheckbox("DUNGEONREADY_DUNGEON_OPEN", "openOnDungeonEntry", "Open when entering a dungeon", "Automatically open the readiness panel upon zoning into a 5-player dungeon.")
  addCheckbox("DUNGEONREADY_HIDE_COMBAT", "hideInCombat", "Hide panel in combat", "Hide the readiness panel during combat to keep your screen clean.")
  addCheckbox("DUNGEONREADY_WARN_DUR", "warnLowDurability", "Warn on low durability", "Flash a loud warning banner when entering a dungeon or ready check with low gear durability.")
  addCheckbox("DUNGEONREADY_DUR_SOUND", "durabilitySound", "Play durability alert sound", "Play a warning sound when the low-durability banner fires.")
  addCheckbox("DUNGEONREADY_LOCKOUTS", "trackLockouts", "Track 5-per-hour instance lockouts", "Record 5-player dungeon entries across characters for the rolling 1-hour lockout limit.")
  addCheckbox("DUNGEONREADY_LOCKED", "locked", "Lock panel position", "Prevent dragging the DungeonReady panel.")

  addSlider(
    category,
    "DUNGEONREADY_DUR_THRESHOLD",
    "durabilityThreshold",
    db,
    "Low durability threshold",
    ns.DEFAULT_DB.durabilityThreshold,
    5,
    80,
    5,
    formatPercent,
    "Trigger the low-durability warning when any equipped item is at or below this percentage.",
    onRefresh
  )

  addSlider(
    category,
    "DUNGEONREADY_SCALE",
    "scale",
    db,
    "Panel scale",
    ns.DEFAULT_DB.scale,
    0.60,
    1.80,
    0.05,
    formatScale,
    "Size multiplier for the DungeonReady panel.",
    onRefresh
  )

  Settings.RegisterAddOnCategory(category)
end

function ns.OpenOptions()
  if InCombatLockdown and InCombatLockdown() then
    print("|cff4fb6ffDungeonReady:|r Cannot open options during combat.")
    return
  end
  if category and Settings and Settings.OpenToCategory then
    Settings.OpenToCategory(category:GetID())
  else
    print("|cff4fb6ffDungeonReady:|r Use /dr to toggle or /dr testdur to preview.")
  end
end
