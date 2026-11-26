test("starts_hidden_and_registers_settings_on_load", function()
  local ns = freshAddon()
  local frame = mock.namedFrames.BreathAlertFrame
  truthy(frame, "BreathAlertFrame created")
  falsy(frame:IsShown(), "hidden at load")
  falsy(ns.IsAlerting(), "not alerting at load")
  eq(ns.db.threshold, 10, "default threshold 10s")
  eq(ns.db.buffThreshold, 10, "default buff threshold 10s")
  eq(ns.db.soundEnabled, true, "sound enabled by default")
  eq(ns.db.buffEnabled, true, "buff warning enabled by default")
  eq(ns.db.buffSoundEnabled, true, "buff voice enabled by default")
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
  eq(ns.GetAlertMode(), "breath", "mode is breath")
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

test("falls_back_to_raid_warning_sound_if_mp3_fails", function()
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
  eq(ns.GetAlertMode(), "breath", "test mode is breath")
  truthy(frame:IsShown(), "frame visible in test mode")
  eq(#mock.soundFileCalls, 1, "klaxon played in test mode")

  mock.advance(5.1)
  falsy(ns.IsAlerting(), "test mode stops after 5s")
  falsy(frame:IsShown(), "frame hidden after test ends")
end)

test("warns_orange_with_voice_when_water_breathing_buff_hits_10s", function()
  local ns = freshAddon()
  local frame = mock.namedFrames.BreathAlertFrame

  -- Warlock Unending Breath (5697) with 25s remaining
  mock.playerBuffs[1] = {
    spellId = 5697,
    name = "Unending Breath",
    duration = 600,
    expirationTime = mock.now + 25,
  }
  mock.fireEvent("UNIT_AURA", "player")
  falsy(ns.IsAlerting(), "quiet at 25s remaining")

  -- Advance 15s -> 10s left, triggers orange warning + voice
  mock.advance(15)
  truthy(ns.IsAlerting(), "alerting at 10s buff remaining")
  eq(ns.GetAlertMode(), "buff", "mode is buff")
  truthy(frame:IsShown(), "frame shown for buff")
  eq(frame.fontStrings[1]:GetText(), "WATER BREATHING!", "buff warning title")
  eq(frame.fontStrings[2]:GetText(), "10s", "buff countdown")
  eq(#mock.soundFileCalls, 1, "voice alert played once")
  truthy(mock.soundFileCalls[1].path:find("buff_expiring%.mp3") ~= nil, "played buff_expiring.mp3")
  truthy(frame.fontStrings[1].g > 0.4, "title color is orange (high green channel)")

  -- Advance 3s -> voice should NOT repeat yet (5s interval)
  mock.advance(3)
  eq(#mock.soundFileCalls, 1, "voice does not spam before 5s")
  eq(frame.fontStrings[2]:GetText(), "7s", "buff countdown updates to 7s")

  -- Advance 2s -> 5s elapsed, voice repeats once
  mock.advance(2)
  eq(#mock.soundFileCalls, 2, "voice repeats after 5s")

  -- Player refreshes buff -> alert hides and audio stops immediately
  mock.playerBuffs[1].expirationTime = mock.now + 600
  mock.fireEvent("UNIT_AURA", "player")
  falsy(ns.IsAlerting(), "stops alerting after buff refresh")
  falsy(frame:IsShown(), "frame hides after buff refresh")
  truthy(#mock.stopSoundCalls >= 1, "voice handle stopped on refresh")
end)

test("matches_shaman_elixirs_and_name_fallback_and_uses_longest_buff", function()
  local ns = freshAddon()

  -- Shaman Water Breathing (131) expiring in 5s, BUT Elixir of Water Breathing (7178) has 120s left
  mock.playerBuffs[1] = {
    spellId = 131,
    name = "Water Breathing",
    duration = 600,
    expirationTime = mock.now + 5,
  }
  mock.playerBuffs[2] = {
    spellId = 7178,
    name = "Water Breathing",
    duration = 1800,
    expirationTime = mock.now + 120,
  }
  mock.fireEvent("UNIT_AURA", "player")
  falsy(ns.IsAlerting(), "longest active water breathing buff suppresses warning")

  -- Remove elixir, keep custom unknown spellId matched by name with 8s left
  mock.playerBuffs = {
    {
      spellId = 999999,
      name = "Underwater Breathing",
      duration = 300,
      expirationTime = mock.now + 8,
    },
  }
  mock.fireEvent("UNIT_AURA", "player")
  truthy(ns.IsAlerting(), "name fallback triggers buff warning")
  eq(ns.GetAlertMode(), "buff", "mode is buff")
end)

test("red_breath_alert_takes_priority_over_orange_buff_alert", function()
  local ns = freshAddon()

  mock.playerBuffs[1] = {
    spellId = 22809,
    name = "Greater Water Breathing",
    duration = 3600,
    expirationTime = mock.now + 8,
  }
  mock.fireEvent("UNIT_AURA", "player")
  eq(ns.GetAlertMode(), "buff", "starts in orange buff mode")

  mock.mirrorProgress.BREATH = 7000
  mock.fireEvent("MIRROR_TIMER_START", "BREATH", 7000, 180000, -1, 0, "Breath")
  eq(ns.GetAlertMode(), "breath", "switches to red breath mode")
  truthy(mock.soundFileCalls[#mock.soundFileCalls].path:find("klaxon%.mp3") ~= nil, "switches audio to klaxon")
end)

test("slash_testbuff_previews_orange_warning_and_voice", function()
  local ns = freshAddon()
  local frame = mock.namedFrames.BreathAlertFrame

  SlashCmdList.BREATHALERT("testbuff")
  truthy(ns.IsAlerting(), "testbuff active")
  eq(ns.GetAlertMode(), "buff", "testbuff uses buff mode")
  eq(frame.fontStrings[1]:GetText(), "WATER BREATHING!", "testbuff title")
  truthy(mock.soundFileCalls[1].path:find("buff_expiring%.mp3") ~= nil, "testbuff plays voice clip")

  mock.advance(5.1)
  falsy(ns.IsAlerting(), "testbuff auto-stops after 5s")
end)
