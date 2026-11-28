local _, ns = ...

local category = nil

local function formatPercent(value)
  return string.format("%d%%", math.floor(value * 100 + 0.5))
end

local function formatCount(value)
  return string.format("%d", math.floor(value + 0.5))
end

local function formatMinutes(value)
  local v = math.floor(value + 0.5)
  return v == 0 and "Off" or string.format("%dm", v)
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

  category = Settings.RegisterVerticalLayoutCategory("LockUtility")

  local function onRefresh()
    if ns.Panel and ns.Panel.ApplySettings then
      ns.Panel.ApplySettings()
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

  addCheckbox("LOCKUTILITY_ENABLED", "enabled", "Enable LockUtility", "Enable the Warlock summon queue and Forever stone tracker.")
  addCheckbox("LOCKUTILITY_AUTO_ZONE", "autoOutOfZone", "Auto-queue out-of-zone members", "Automatically list online group members who are in another zone.")
  addCheckbox("LOCKUTILITY_ANNOUNCE", "announceSummon", "Announce summons in chat", "Post a party or raid message when casting Ritual of Summoning.")
  addCheckbox("LOCKUTILITY_SOUND", "soundEnabled", "Alert sound", "Play a sound on summon requests and expiring Soulstones.")
  addCheckbox("LOCKUTILITY_LOCKED", "locked", "Lock panel position", "Prevent dragging the LockUtility panel.")

  if Settings.CreateDropdown and Settings.CreateControlTextContainer then
    local modeSetting = Settings.RegisterAddOnSetting(
      category,
      "LOCKUTILITY_SHOW_MODE",
      "showMode",
      db,
      Settings.VarType.String,
      "Panel visibility",
      ns.DEFAULT_DB.showMode
    )
    modeSetting:SetValueChangedCallback(onRefresh)
    local function getModeOptions()
      local container = Settings.CreateControlTextContainer()
      container:Add("always", "Always (Warlock)")
      container:Add("group", "In party or raid")
      container:Add("needed", "Only when needed")
      container:Add("manual", "Manual (/lu show)")
      return container:GetData()
    end
    Settings.CreateDropdown(category, modeSetting, getModeOptions, "Control when the LockUtility panel appears automatically.")
  end

  addSlider(
    category,
    "LOCKUTILITY_LOW_SHARDS",
    "lowShardThreshold",
    db,
    "Low shard threshold",
    ns.DEFAULT_DB.lowShardThreshold,
    0,
    20,
    1,
    formatCount,
    "Highlight your Soul Shard count in red at or below this number.",
    onRefresh
  )

  addSlider(
    category,
    "LOCKUTILITY_SS_WARN",
    "ssWarnMinutes",
    db,
    "Soulstone expiry warning",
    ns.DEFAULT_DB.ssWarnMinutes,
    0,
    10,
    1,
    formatMinutes,
    "Warn when your active Soulstone buff drops below this many minutes (0 disables).",
    onRefresh
  )

  addSlider(
    category,
    "LOCKUTILITY_SCALE",
    "scale",
    db,
    "Panel scale",
    ns.DEFAULT_DB.scale,
    0.60,
    1.80,
    0.05,
    formatPercent,
    "Size multiplier for the LockUtility panel.",
    onRefresh
  )

  Settings.RegisterAddOnCategory(category)
end

function ns.OpenOptions()
  if InCombatLockdown and InCombatLockdown() then
    print("|cff9482c9LockUtility:|r Cannot open options during combat. Use /lu toggle.")
    return
  end
  if category and Settings and Settings.OpenToCategory then
    Settings.OpenToCategory(category:GetID())
  else
    print("|cff9482c9LockUtility:|r Use /lu test to preview.")
  end
end
