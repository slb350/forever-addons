-- Unit tests for PvPFlagAlert.

test("hidden when PvP flag is off", function()
  local ns = freshAddon()
  local frame = ns.Display.GetFrame()
  truthy(frame, "display frame created")
  falsy(frame:IsShown(), "hidden when not flagged")
  eq(frame.mouseEnabled, false, "click-through overlay")
end)

test("shows giant crossed swords at 80% opacity with live countdown when PvP timer runs", function()
  local ns = freshAddon(function()
    mock.isPvP = true
    mock.pvpTimerRunning = true
    mock.pvpTimerMs = 285000 -- 4:45
  end)

  local frame = ns.Display.GetFrame()
  truthy(frame:IsShown(), "shown when PvP flagged")
  eq(frame:GetAlpha(), 0.80, "default opacity is 80%")
  eq(frame.textures[1].texture, "Interface\\AddOns\\PvPFlagAlert\\Media\\CrossedSwords.tga", "crossed swords TGA loaded")

  local label, timer = ns.Display.GetTexts()
  eq(label, "PVP FLAGGED", "label text")
  eq(timer, "4:45", "initial countdown formatted M:SS")

  -- Advance 0.5s (below 1s resync): countdown decrements smoothly
  mock.advance(0.5)
  local _, timer2 = ns.Display.GetTexts()
  eq(timer2, "4:45", "ceil(284.5s) still 4:45")

  -- Simulate timer ticking down to 5 seconds left
  mock.pvpTimerMs = 5000
  mock.fireEvent("PVP_TIMER_UPDATE")
  local _, timer3 = ns.Display.GetTexts()
  eq(timer3, "0:05", "countdown updates on PVP_TIMER_UPDATE")

  -- Flag expires
  mock.isPvP = false
  mock.pvpTimerRunning = false
  mock.pvpTimerMs = 301000
  mock.fireEvent("PLAYER_PVP_FLAG_CHANGED", false)
  falsy(frame:IsShown(), "hides when PvP flag drops")
end)

test("shows ACTIVE when PvP flag is permanent (301000 sentinel)", function()
  local ns = freshAddon(function()
    mock.isPvP = true
    mock.pvpTimerRunning = false
    mock.pvpTimerMs = 301000
  end)

  local frame = ns.Display.GetFrame()
  truthy(frame:IsShown(), "shown for permanent PvP flag")
  local label, timer = ns.Display.GetTexts()
  eq(label, "PVP FLAGGED", "label")
  eq(timer, "ACTIVE", "shows ACTIVE when no countdown timer")
end)

test("shows FFA PVP label for Free-For-All PvP zones", function()
  local ns = freshAddon(function()
    mock.isFFA = true
    mock.pvpTimerRunning = false
  end)

  local label = ns.Display.GetTexts()
  eq(label, "FFA PVP FLAGGED", "FFA label")
end)

test("optionally hides in Battlegrounds and Arenas", function()
  local ns = freshAddon(function()
    mock.isPvP = true
    mock.inInstance = true
    mock.instanceType = "pvp"
  end)

  local frame = ns.Display.GetFrame()
  truthy(frame:IsShown(), "shown by default in BG")

  ns.db.hideInPvPInstances = true
  ns.EvaluatePvP()
  falsy(frame:IsShown(), "hidden in BG when hideInPvPInstances is true")
end)

test("/pvpflag test previews countdown and stops cleanly", function()
  local ns = freshAddon()
  local frame = ns.Display.GetFrame()
  falsy(frame:IsShown(), "initially hidden")

  _G.SlashCmdList.PVPFLAGALERT("test")
  truthy(frame:IsShown(), "shown during test preview")
  local label, timer = ns.Display.GetTexts()
  eq(label, "PVP FLAGGED (TEST)", "test label")
  eq(timer, "0:15", "15s preview countdown")

  mock.advance(16)
  falsy(frame:IsShown(), "preview hides automatically when timer finishes")
end)

test("handles secret values and clamps SavedVariables safely", function()
  local ns = freshAddon(function()
    _G.PvPFlagAlertDB = { opacity = 5.0, scale = 0.1, enabled = "invalid" }
    mock.isPvP = mock.secretSentinel
    mock.pvpTimerMs = mock.secretSentinel
  end)

  eq(ns.db.opacity, 1.0, "opacity clamped to 1.0")
  eq(ns.db.scale, 0.50, "scale clamped to 0.50")
  eq(ns.db.enabled, true, "enabled reset to default")
  falsy(ns.Display.GetFrame():IsShown(), "secret values treated safely without error")
  eq(#mock.registeredCategories, 1, "Settings category registered")
  eq(#mock.settingsControls, 4, "2 checkboxes + 2 sliders registered")
end)
