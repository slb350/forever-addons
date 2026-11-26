local _, ns = ...

local category = nil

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

  local enabledSetting = Settings.RegisterAddOnSetting(
    category,
    "BREATHALERT_ENABLED",
    "enabled",
    db,
    Settings.VarType.Boolean,
    "Enable BreathAlert",
    ns.DEFAULT_DB.enabled
  )
  enabledSetting:SetValueChangedCallback(function()
    if ns.EvaluateBreathState then
      ns.EvaluateBreathState()
    end
  end)
  Settings.CreateCheckbox(
    category,
    enabledSetting,
    "Flash a large red warning when underwater breath drops below the threshold."
  )

  if Settings.CreateSlider and Settings.CreateSliderOptions then
    local thresholdSetting = Settings.RegisterAddOnSetting(
      category,
      "BREATHALERT_THRESHOLD",
      "threshold",
      db,
      Settings.VarType.Number,
      "Warning threshold (seconds)",
      ns.DEFAULT_DB.threshold
    )
    thresholdSetting:SetValueChangedCallback(function()
      if ns.EvaluateBreathState then
        ns.EvaluateBreathState()
      end
    end)
    local thresholdOpts = Settings.CreateSliderOptions(3, 30, 1)
    if thresholdOpts.SetLabelFormatter and MinimalSliderWithSteppersMixin and MinimalSliderWithSteppersMixin.Label then
      thresholdOpts:SetLabelFormatter(MinimalSliderWithSteppersMixin.Label.Right, function(value)
        return string.format("%ds", value)
      end)
    end
    Settings.CreateSlider(
      category,
      thresholdSetting,
      thresholdOpts,
      "Seconds of breath remaining when the flashing warning and klaxon start."
    )
  end

  local soundSetting = Settings.RegisterAddOnSetting(
    category,
    "BREATHALERT_SOUND_ENABLED",
    "soundEnabled",
    db,
    Settings.VarType.Boolean,
    "Play klaxon sound",
    ns.DEFAULT_DB.soundEnabled
  )
  soundSetting:SetValueChangedCallback(function()
    if ns.ApplyAlertSettings then
      ns.ApplyAlertSettings()
    end
  end)
  Settings.CreateCheckbox(
    category,
    soundSetting,
    "Play a repeating submarine klaxon while breath is critically low."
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
      "Audio channel used for the klaxon alarm."
    )
  end

  if Settings.CreateSlider and Settings.CreateSliderOptions then
    local scaleSetting = Settings.RegisterAddOnSetting(
      category,
      "BREATHALERT_SCALE",
      "scale",
      db,
      Settings.VarType.Number,
      "Warning text scale",
      ns.DEFAULT_DB.scale
    )
    scaleSetting:SetValueChangedCallback(function()
      if ns.ApplyAlertSettings then
        ns.ApplyAlertSettings()
      end
    end)
    local scaleOpts = Settings.CreateSliderOptions(0.5, 2.0, 0.1)
    if scaleOpts.SetLabelFormatter and MinimalSliderWithSteppersMixin and MinimalSliderWithSteppersMixin.Label then
      scaleOpts:SetLabelFormatter(MinimalSliderWithSteppersMixin.Label.Right, function(value)
        return string.format("%d%%", math.floor(value * 100 + 0.5))
      end)
    end
    Settings.CreateSlider(
      category,
      scaleSetting,
      scaleOpts,
      "Size multiplier for the flashing red warning text."
    )
  end

  Settings.RegisterAddOnCategory(category)
end

function ns.OpenOptions()
  if InCombatLockdown and InCombatLockdown() then
    print("|cffff3333BreathAlert:|r Cannot open options during combat. Use /ba test to preview.")
    return
  end
  if category and Settings and Settings.OpenToCategory then
    Settings.OpenToCategory(category:GetID())
  else
    print("|cffff3333BreathAlert:|r Use /ba test to preview the warning and klaxon.")
  end
end
