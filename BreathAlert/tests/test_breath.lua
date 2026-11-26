test("starts_hidden_and_registers_settings_on_load", function()
  local ns = freshAddon()
  local frame = mock.namedFrames.BreathAlertFrame
  truthy(frame, "BreathAlertFrame created")
  falsy(frame:IsShown(), "hidden at load")
  falsy(ns.IsAlerting(), "not alerting at load")
  eq(ns.db.threshold, 10, "default threshold 10s")
  eq(ns.db.soundEnabled, true, "sound enabled by default")
  eq(#mock.registeredCategories, 1, "registered one Settings category")
end)

test("waits_until_10s_then_flashes_and_plays_klaxon", function()
  local ns = freshAddon()
  local frame = mock.namedFrames.BreathAlertFrame

  -- 30s of breath draining at -1/sec
  mock.mirrorProgress.BREATH = 30000
  mock.fireEvent("MIRROR_TIMER_START", "BREATH", 30000, 180000, -1, 0, "Breath")
  falsy(ns.IsAlerting(), "quiet at 30s")
  falsy(frame:IsShown(), "frame hidden at 30s")
  eq(#mock.soundFileCalls, 0, "no klaxon at 30s")

  -- Advance 19s -> 11s left, still quiet
  mock.mirrorProgress.BREATH = 11000
  mock.advance(19)
  falsy(ns.IsAlerting(), "still quiet at 11s")

  -- Advance 1s -> 10s left, triggers!
  mock.mirrorProgress.BREATH = 10000
  mock.advance(1)
  truthy(ns.IsAlerting(), "alerting at 10s")
  truthy(frame:IsShown(), "frame shown at 10s")
  eq(#mock.soundFileCalls, 1, "klaxon played once on trigger")
  eq(mock.soundFileCalls[1].channel, "Master", "klaxon plays on Master")
  eq(frame.fontStrings[1]:GetText(), "BREATH LOW!", "title text")
  eq(frame.fontStrings[2]:GetText(), "10s", "countdown text")

  -- Advance 2s -> klaxon repeats and countdown updates
  mock.mirrorProgress.BREATH = 8000
  mock.advance(2.0)
  eq(#mock.soundFileCalls, 2, "klaxon repeats after 2s")
  eq(frame.fontStrings[2]:GetText(), "8s", "countdown updates to 8s")
end)

test("stops_immediately_when_surfacing_or_refilling", function()
  local ns = freshAddon()
  local frame = mock.namedFrames.BreathAlertFrame

  mock.mirrorProgress.BREATH = 8000
  mock.fireEvent("MIRROR_TIMER_START", "BREATH", 8000, 180000, -1, 0, "Breath")
  truthy(ns.IsAlerting(), "alerting at 8s")
  eq(#mock.soundFileCalls, 1, "klaxon started")

  -- Player surfaces: Blizzard sends MIRROR_TIMER_START with positive scale (refilling)
  mock.mirrorProgress.BREATH = 8500
  mock.fireEvent("MIRROR_TIMER_START", "BREATH", 8500, 180000, 10, 0, "Breath")
  falsy(ns.IsAlerting(), "stops alerting when refilling")
  falsy(frame:IsShown(), "frame hides when refilling")
  eq(#mock.stopSoundCalls, 1, "active klaxon handle stopped")
end)

test("stops_on_mirror_timer_stop_and_pause_and_death", function()
  local ns = freshAddon()

  -- Pause stops alert
  mock.mirrorProgress.BREATH = 6000
  mock.fireEvent("MIRROR_TIMER_START", "BREATH", 6000, 180000, -1, 0, "Breath")
  truthy(ns.IsAlerting(), "alerting at 6s")
  mock.fireEvent("MIRROR_TIMER_PAUSE", "BREATH", 1)
  falsy(ns.IsAlerting(), "paused stops alert")

  -- Resume restarts alert
  mock.fireEvent("MIRROR_TIMER_PAUSE", "BREATH", 0)
  truthy(ns.IsAlerting(), "unpaused resumes alert")

  -- Stop ends alert
  mock.fireEvent("MIRROR_TIMER_STOP", "BREATH")
  falsy(ns.IsAlerting(), "stop ends alert")

  -- Death ends alert
  mock.mirrorProgress.BREATH = 4000
  mock.fireEvent("MIRROR_TIMER_START", "BREATH", 4000, 180000, -1, 0, "Breath")
  truthy(ns.IsAlerting(), "alerting again")
  mock.isDead = true
  mock.fireEvent("PLAYER_DEAD")
  falsy(ns.IsAlerting(), "death stops alert")
end)

test("ignores_non_breath_timers_like_fatigue", function()
  local ns = freshAddon()
  mock.mirrorProgress.EXHAUSTION = 5000
  mock.fireEvent("MIRROR_TIMER_START", "EXHAUSTION", 5000, 60000, -1, 0, "Fatigue")
  falsy(ns.IsAlerting(), "fatigue does not trigger breath alert")
  eq(#mock.soundFileCalls, 0, "no klaxon on fatigue")
end)

test("resyncs_active_breath_after_reload_underwater", function()
  local ns = freshAddon()
  mock.mirrorTimers[1] = {
    timer = "BREATH",
    value = 7000,
    maxValue = 180000,
    scale = -1,
    paused = 0,
    label = "Breath",
  }
  mock.mirrorProgress.BREATH = 7000
  mock.fireEvent("PLAYER_ENTERING_WORLD")
  truthy(ns.IsAlerting(), "resyncs low breath after reload")
  eq(#mock.soundFileCalls, 1, "plays klaxon after reload resync")
end)

test("falls_back_to_raid_warning_sound_if_ogg_fails", function()
  freshAddon()
  mock.failPlaySoundFile = true
  mock.mirrorProgress.BREATH = 5000
  mock.fireEvent("MIRROR_TIMER_START", "BREATH", 5000, 180000, -1, 0, "Breath")
  eq(#mock.soundFileCalls, 1, "attempted custom klaxon file")
  eq(#mock.soundCalls, 1, "fell back to PlaySound")
  eq(mock.soundCalls[1].kitId, SOUNDKIT.RAID_WARNING, "used RAID_WARNING fallback")
end)

test("slash_test_runs_preview_and_auto_stops", function()
  local ns = freshAddon()
  local frame = mock.namedFrames.BreathAlertFrame

  SlashCmdList.BREATHALERT("test")
  truthy(ns.IsAlerting(), "test mode active")
  truthy(frame:IsShown(), "frame visible in test mode")
  eq(#mock.soundFileCalls, 1, "klaxon played in test mode")

  mock.advance(5.1)
  falsy(ns.IsAlerting(), "test mode stops after 5s")
  falsy(frame:IsShown(), "frame hidden after test ends")
end)
