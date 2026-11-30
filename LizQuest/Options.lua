local _, ns = ...

local category = nil

local function formatPercent(value)
  return string.format("%d%%", math.floor(value * 100 + 0.5))
end

local function formatPoints(value)
  return string.format("%d pt", math.floor(value + 0.5))
end

local function formatPixels(value)
  return string.format("%d px", math.floor(value + 0.5))
end

local function addCheckbox(cat, variable, key, db, label, defaultVal, tooltip, onChange)
  local setting = Settings.RegisterAddOnSetting(
    cat,
    variable,
    key,
    db,
    Settings.VarType.Boolean,
    label,
    defaultVal
  )
  setting:SetValueChangedCallback(onChange)
  Settings.CreateCheckbox(cat, setting, tooltip)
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
  local L = ns.L
  local D = ns.DEFAULT_DB

  category = Settings.RegisterVerticalLayoutCategory(L.ADDON_NAME)

  local function onRefresh()
    if ns.RefreshNow then
      ns.RefreshNow()
    end
  end

  local function onRerender()
    if ns.Tracker and ns.Tracker.Rerender then
      ns.Tracker.Rerender()
    elseif ns.RefreshNow then
      ns.RefreshNow()
    end
  end

  local function onReplaceChange()
    if ns.Tracker and ns.Tracker.ApplyBlizzardTrackerState then
      ns.Tracker.ApplyBlizzardTrackerState()
    end
    onRerender()
  end

  local function onNoOp() end

  addCheckbox(
    category,
    "LIZQUEST_REPLACE_DEFAULT",
    "replaceDefault",
    db,
    L.OPT_REPLACE_DEFAULT,
    D.replaceDefault,
    L.OPT_REPLACE_DEFAULT_TIP,
    onReplaceChange
  )

  addCheckbox(
    category,
    "LIZQUEST_SYNC_WATCHES",
    "syncQuestWatches",
    db,
    L.OPT_SYNC_WATCHES,
    D.syncQuestWatches,
    L.OPT_SYNC_WATCHES_TIP,
    onRefresh
  )

  addCheckbox(
    category,
    "LIZQUEST_AUTO_HIDE_EMPTY",
    "autoHideEmpty",
    db,
    L.OPT_AUTO_HIDE_EMPTY,
    D.autoHideEmpty,
    L.OPT_AUTO_HIDE_EMPTY_TIP,
    onRerender
  )

  addCheckbox(
    category,
    "LIZQUEST_SHOW_LEVELS",
    "showQuestLevels",
    db,
    L.OPT_SHOW_LEVELS,
    D.showQuestLevels,
    L.OPT_SHOW_LEVELS_TIP,
    onRerender
  )

  addCheckbox(
    category,
    "LIZQUEST_SHOW_ORIGIN",
    "showOriginTags",
    db,
    L.OPT_SHOW_ORIGIN,
    D.showOriginTags,
    L.OPT_SHOW_ORIGIN_TIP,
    onRerender
  )

  addCheckbox(
    category,
    "LIZQUEST_SHOW_ITEMS",
    "showQuestItems",
    db,
    L.OPT_SHOW_ITEMS,
    D.showQuestItems,
    L.OPT_SHOW_ITEMS_TIP,
    onRerender
  )

  addCheckbox(
    category,
    "LIZQUEST_LOCKED",
    "locked",
    db,
    L.OPT_LOCK_POSITION,
    D.locked,
    L.OPT_LOCK_POSITION_TIP,
    onNoOp
  )

  addSlider(
    category,
    "LIZQUEST_BG_OPACITY",
    "bgOpacity",
    db,
    L.OPT_BG_OPACITY,
    D.bgOpacity,
    0.0,
    1.0,
    0.05,
    formatPercent,
    L.OPT_BG_OPACITY_TIP,
    onRerender
  )

  addSlider(
    category,
    "LIZQUEST_FONT_SIZE",
    "fontSize",
    db,
    L.OPT_FONT_SIZE,
    D.fontSize,
    10,
    18,
    1,
    formatPoints,
    L.OPT_FONT_SIZE_TIP,
    onRerender
  )

  addSlider(
    category,
    "LIZQUEST_WIDTH",
    "width",
    db,
    L.OPT_WIDTH,
    D.width,
    220,
    360,
    8,
    formatPixels,
    L.OPT_WIDTH_TIP,
    onRerender
  )

  Settings.RegisterAddOnCategory(category)
end

function ns.OpenOptions()
  if InCombatLockdown and InCombatLockdown() then
    print(ns.L.MSG_COMBAT_OPTIONS)
    return
  end
  if category and Settings and Settings.OpenToCategory then
    Settings.OpenToCategory(category:GetID())
  else
    print(ns.L.MSG_SLASH_HELP)
  end
end
