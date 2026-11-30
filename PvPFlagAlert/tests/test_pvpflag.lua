-- Unit tests for PvPFlagAlert.

test("hidden when PvP flag is off", function()
  local ns = freshAddon()
  local frame = ns.Display.GetFrame()
  truthy(frame, "display frame created")
  falsy(frame:IsShown(), "hidden when not flagged")
  eq(frame.mouseEnabled, false, "click-through overlay")
end)

test("shows crossed swords during first 10s and last 10s of PvP flag and hides in between", function()
  local ns = freshAddon(function()
    mock.isPvP = true
    mock.pvpTimerRunning = true
    mock.pvpTimerMs = 295000 -- 4:55 (within first 10s of 5:00 flag)
  end)

  local frame = ns.Display.GetFrame()
  truthy(frame:IsShown(), "shown during first 10s of PvP flag")
  eq(frame:GetAlpha(), 0.80, "default opacity is 80%")
  eq(frame.textures[1].texture, "Interface\\AddOns\\PvPFlagAlert\\Media\\CrossedSwords.tga", "crossed swords TGA loaded")

  local label, timer = ns.Display.GetTexts()
  eq(label, "PVP FLAGGED", "label text")
  eq(timer, "4:55", "initial countdown formatted M:SS")

  -- Advance 0.5s (still within first 10s): countdown stays visible
  mock.advance(0.5)
  truthy(frame:IsShown(), "still shown at 4:54.5")
  local _, timer2 = ns.Display.GetTexts()
  eq(timer2, "4:55", "ceil(294.5s) still 4:55")

  -- Crossing below 4:50 (290s) hides the overlay until the final 10s
  mock.pvpTimerMs = 285000 -- 4:45
  mock.advance(5)
  falsy(frame:IsShown(), "hides after first 10s of PvP flag")

  -- Background watcher wakes the overlay back up automatically when entering last 10s
  mock.pvpTimerMs = 9500 -- 0:10
  mock.advance(1.0)
  truthy(frame:IsShown(), "re-appears automatically in last 10s")
  local _, timer3 = ns.Display.GetTexts()
  eq(timer3, "0:10", "countdown shows 0:10 in last 10s")

  -- Simulate timer ticking down to 5 seconds left
  mock.pvpTimerMs = 5000
  mock.fireEvent("PVP_TIMER_UPDATE")
  local _, timer4 = ns.Display.GetTexts()
  eq(timer4, "0:05", "countdown updates on PVP_TIMER_UPDATE")

  -- Flag expires
  mock.isPvP = false
  mock.pvpTimerRunning = false
  mock.pvpTimerMs = 301000
  mock.fireEvent("PLAYER_PVP_FLAG_CHANGED", false)
  falsy(frame:IsShown(), "hides when PvP flag drops")
end)

test("shows ACTIVE for first 10s when PvP flag is permanent (301000 sentinel) then hides", function()
  local ns = freshAddon(function()
    mock.isPvP = true
    mock.pvpTimerRunning = false
    mock.pvpTimerMs = 301000
  end)

  local frame = ns.Display.GetFrame()
  truthy(frame:IsShown(), "shown for first 10s of permanent PvP flag")
  local label, timer = ns.Display.GetTexts()
  eq(label, "PVP FLAGGED", "label")
  eq(timer, "ACTIVE", "shows ACTIVE when no countdown timer")

  -- After 10s, permanent flag overlay hides until flag drops and re-flags or countdown starts
  mock.advance(10.1)
  falsy(frame:IsShown(), "hides after initial 10s of permanent flag")

  -- Turning /pvp off starts 5:00 countdown -> shows again for first 10s of countdown
  mock.pvpTimerRunning = true
  mock.pvpTimerMs = 299000
  mock.fireEvent("PVP_TIMER_UPDATE")
  truthy(frame:IsShown(), "shows again when 5:00 countdown starts")
  local _, cdTimer = ns.Display.GetTexts()
  eq(cdTimer, "4:59", "shows countdown starting at 4:59")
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
  eq(#mock.settingsControls, 5, "3 checkboxes + 2 sliders registered")
end)

test("shows crossed swords with no countdown when targeting a PvP-flagged NPC or PC", function()
  local ns = freshAddon()
  local frame = ns.Display.GetFrame()
  falsy(frame:IsShown(), "hidden with no target")

  -- Target a PvP-flagged unit (NPC or player)
  mock.targetExists = true
  mock.targetIsPvP = true
  mock.fireEvent("PLAYER_TARGET_CHANGED")

  truthy(frame:IsShown(), "shown when targeting PvP-flagged unit")
  eq(frame.textures[1].texture, "Interface\\AddOns\\PvPFlagAlert\\Media\\CrossedSwords.tga", "uses same crossed swords texture")
  local label, timer = ns.Display.GetTexts()
  eq(label, "TARGET PVP FLAGGED", "target PvP label")
  eq(timer, "", "no countdown text shown for target")

  -- Target flags FFA while targeted (UNIT_FACTION)
  mock.targetIsPvP = false
  mock.targetIsFFA = true
  mock.fireEvent("UNIT_FACTION", "target")
  local ffaLabel, ffaTimer = ns.Display.GetTexts()
  eq(ffaLabel, "TARGET FFA PVP", "target FFA label")
  eq(ffaTimer, "", "still no countdown for FFA target")

  -- Target unflags via UNIT_FACTION
  mock.targetIsFFA = false
  mock.fireEvent("UNIT_FACTION", "target")
  falsy(frame:IsShown(), "hides when target is no longer PvP flagged")

  -- Targeting a PvP-flagged unit does not override player's own active PvP window
  mock.targetIsPvP = true
  mock.isPvP = true
  mock.pvpTimerRunning = true
  mock.pvpTimerMs = 296000
  mock.fireEvent("PLAYER_TARGET_CHANGED")
  local selfLabel, selfTimer = ns.Display.GetTexts()
  eq(selfLabel, "PVP FLAGGED", "player own PvP flag takes priority during active window")
  eq(selfTimer, "4:56", "player countdown still shown")

  -- During quiet middle window (4:50 -> 0:10), PvP target warning still shows with no countdown
  mock.pvpTimerMs = 120000
  mock.fireEvent("PVP_TIMER_UPDATE")
  local midLabel, midTimer = ns.Display.GetTexts()
  eq(midLabel, "TARGET PVP FLAGGED", "target warning shows during quiet middle window")
  eq(midTimer, "", "target warning has no countdown")

  -- Player flag drops while still targeting PvP unit -> stays on target alert
  mock.isPvP = false
  mock.pvpTimerRunning = false
  mock.fireEvent("PLAYER_PVP_FLAG_CHANGED", false)
  truthy(frame:IsShown(), "stays shown for PvP target after self flag drops")
  local fallbackLabel, fallbackTimer = ns.Display.GetTexts()
  eq(fallbackLabel, "TARGET PVP FLAGGED", "keeps target alert")
  eq(fallbackTimer, "", "countdown cleared for target alert")

  -- Clearing target hides overlay
  mock.targetExists = false
  mock.fireEvent("PLAYER_TARGET_CHANGED")
  falsy(frame:IsShown(), "hides when target cleared")

  -- Option toggle disables target warning
  mock.targetExists = true
  mock.targetIsPvP = true
  ns.db.warnOnPvPTarget = false
  ns.EvaluatePvP()
  falsy(frame:IsShown(), "hidden when warnOnPvPTarget option is off")
end)

test("ignores friendly PvP-flagged NPCs like vendors and flight masters, but warns on friendly PvP players and hostile PvP NPCs", function()
  local ns = freshAddon(function()
    mock.targetExists = true
    mock.targetIsPvP = true
    mock.targetIsPlayer = false
    mock.targetCanAttack = false -- Friendly vendor / flight master / guard
  end)

  local frame = ns.Display.GetFrame()
  falsy(frame:IsShown(), "friendly PvP-flagged NPC does not trigger alert")

  -- Friendly PvP-flagged player still triggers alert
  mock.targetIsPlayer = true
  mock.fireEvent("PLAYER_TARGET_CHANGED")
  truthy(frame:IsShown(), "friendly PvP-flagged player triggers alert")
  local label, timer = ns.Display.GetTexts()
  eq(label, "TARGET PVP FLAGGED", "friendly PvP player label")
  eq(timer, "", "no countdown for friendly PvP player")

  -- Enemy PvP-flagged NPC (attackable) still triggers alert
  mock.targetIsPlayer = false
  mock.targetCanAttack = true
  mock.fireEvent("PLAYER_TARGET_CHANGED")
  truthy(frame:IsShown(), "hostile/attackable PvP-flagged NPC triggers alert")
end)

test("ignores self-targeting and secret target PvP flags safely", function()
  local ns = freshAddon(function()
    mock.targetExists = true
    mock.targetIsSelf = true
    mock.targetIsPvP = true
  end)

  falsy(ns.Display.GetFrame():IsShown(), "self-target does not trigger target PvP alert")

  mock.targetIsSelf = mock.secretSentinel
  mock.targetIsPvP = true
  mock.fireEvent("PLAYER_TARGET_CHANGED")
  falsy(ns.Display.GetFrame():IsShown(), "secret UnitIsUnit suppresses target alert safely")

  mock.targetIsSelf = false
  mock.targetIsPvP = mock.secretSentinel
  mock.fireEvent("PLAYER_TARGET_CHANGED")
  falsy(ns.Display.GetFrame():IsShown(), "secret target PvP value ignored safely")

  mock.targetIsPvP = mock.inaccessibleSentinel
  mock.fireEvent("PLAYER_TARGET_CHANGED")
  falsy(ns.Display.GetFrame():IsShown(), "inaccessible target PvP value ignored safely")

  mock.targetIsPvP = true
  mock.targetIsPlayer = mock.secretSentinel
  mock.targetCanAttack = mock.secretSentinel
  mock.fireEvent("PLAYER_TARGET_CHANGED")
  falsy(ns.Display.GetFrame():IsShown(), "secret target player/attack values ignored safely")

  mock.targetExists = mock.secretSentinel
  mock.targetIsPlayer = true
  mock.fireEvent("PLAYER_TARGET_CHANGED")
  falsy(ns.Display.GetFrame():IsShown(), "secret UnitExists ignored safely")

  mock.fireEvent("UNIT_FACTION", mock.secretSentinel)
  falsy(ns.Display.GetFrame():IsShown(), "secret UNIT_FACTION unit token ignored safely")
end)
