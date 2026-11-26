local _, ns = ...

local category = nil

local function formatSeconds(value)
  return string.format("%ds", value)
end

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

  category = Settings.RegisterVerticalLayoutCategory("BreathAlert")

  local function onStateChange()
    if ns.EvaluateAlerts then
      ns.EvaluateAlerts()
    end
  end

  local function onVisualOrSoundChange()
    if ns.ApplyAlertSettings then
      ns.ApplyAlertSettings()
    end
  end

  local enabledSetting = Settings.RegisterAddOnSetting(
    category,
    "BREATHALERT_ENABLED",
    "enabled",
    db,
    Settings.VarType.Boolean,
    "Enable BreathAlert",
    ns.DEFAULT_DB.enabled
  )
  enabledSetting:SetValueChangedCallback(onStateChange)
  Settings.CreateCheckbox(
    category,
    enabledSetting,
    "Flash a large warning when underwater breath or a water breathing buff is about to run out."
  )

  addSlider(
    category,
    "BREATHALERT_THRESHOLD",
    "threshold",
    db,
    "Low breath threshold (seconds)",
    ns.DEFAULT_DB.threshold,
    3,
    30,
    1,
    formatSeconds,
    "Seconds of breath remaining when the red flashing warning and klaxon start.",
    onStateChange
  )

  local soundSetting = Settings.RegisterAddOnSetting(
    category,
    "BREATHALERT_SOUND_ENABLED",
    "soundEnabled",
    db,
    Settings.VarType.Boolean,
    "Play klaxon for low breath",
    ns.DEFAULT_DB.soundEnabled
  )
  soundSetting:SetValueChangedCallback(onVisualOrSoundChange)
  Settings.CreateCheckbox(
    category,
    soundSetting,
    "Play a repeating submarine klaxon while underwater breath is critically low."
  )

  local buffEnabledSetting = Settings.RegisterAddOnSetting(
    category,
    "BREATHALERT_BUFF_ENABLED",
    "buffEnabled",
    db,
    Settings.VarType.Boolean,
    "Warn on expiring water breathing buff",
    ns.DEFAULT_DB.buffEnabled
  )
  buffEnabledSetting:SetValueChangedCallback(onStateChange)
  Settings.CreateCheckbox(
    category,
    buffEnabledSetting,
    "Flash an orange warning when Water Breathing, Unending Breath, or a water breathing elixir is about to expire."
  )

  addSlider(
    category,
    "BREATHALERT_BUFF_THRESHOLD",
    "buffThreshold",
    db,
    "Buff warning threshold (seconds)",
    ns.DEFAULT_DB.buffThreshold,
    3,
    60,
    1,
    formatSeconds,
    "Seconds remaining on a water breathing buff when the orange warning starts.",
    onStateChange
  )

  local buffSoundSetting = Settings.RegisterAddOnSetting(
    category,
    "BREATHALERT_BUFF_SOUND_ENABLED",
    "buffSoundEnabled",
    db,
    Settings.VarType.Boolean,
    "Play voice alert for expiring buff",
    ns.DEFAULT_DB.buffSoundEnabled
  )
  buffSoundSetting:SetValueChangedCallback(onVisualOrSoundChange)
  Settings.CreateCheckbox(
    category,
    buffSoundSetting,
    "Play the voice alert when a water breathing buff is about to run out."
  )

  if Settings.CreateDropdown and Settings.CreateControlTextContainer then
    local channelSetting = Settings.RegisterAddOnSetting(
      category,
      "BREATHALERT_SOUND_CHANNEL",
      "soundChannel",
      db,
      Settings.VarType.String,
      "Sound channel",
      ns.DEFAULT_DB.soundChannel
    )
    local function getChannelOptions()
      local container = Settings.CreateControlTextContainer()
      container:Add("Master", "Master", "Plays even if sound effects are turned down.")
      container:Add("SFX", "Sound Effects", "Uses your Sound Effects volume.")
      container:Add("Dialog", "Dialog", "Uses your Dialog volume.")
      return container:GetData()
    end
    Settings.CreateDropdown(
      category,
      channelSetting,
      getChannelOptions,
      "Audio channel used for alert sounds."
    )
  end

  addSlider(
    category,
    "BREATHALERT_SCALE",
    "scale",
    db,
    "Warning text scale",
    ns.DEFAULT_DB.scale,
    0.5,
    2.0,
    0.1,
    formatPercent,
    "Size multiplier for the flashing warning text.",
    onVisualOrSoundChange
  )

  Settings.RegisterAddOnCategory(category)
end

function ns.OpenOptions()
  if InCombatLockdown and InCombatLockdown() then
    print("|cffff3333BreathAlert:|r Cannot open options during combat. Use /ba test or /ba testbuff to preview.")
    return
  end
  if category and Settings and Settings.OpenToCategory then
    Settings.OpenToCategory(category:GetID())
  else
    print("|cffff3333BreathAlert:|r Use /ba test or /ba testbuff to preview alerts.")
  end
end
