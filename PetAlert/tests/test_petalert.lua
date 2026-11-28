test("silent out of combat by default even when pet is missing", function()
  local ns = freshAddon(function()
    mock.petExists = false
    mock.inCombat = false
  end)
  falsy(ns.Display.GetFrame():IsShown())
end)

test("alerts PET DEAD in combat when demon dies and plays sound", function()
  local ns = freshAddon()
  mock.inCombat = true
  mock.petDead = true
  mock.fireEvent("UNIT_HEALTH", "pet")
  truthy(ns.Display.GetFrame():IsShown())
  eq(ns.Display.GetText(), "PET DEAD!")
  eq(#mock.soundsPlayed, 1)

  -- Repeats sound after soundInterval
  mock.advance(3.1)
  eq(#mock.soundsPlayed, 2)
end)

test("alerts NO PET in combat when demon disappears", function()
  local ns = freshAddon()
  mock.inCombat = true
  mock.petExists = false
  mock.fireEvent("UNIT_PET", "player")
  truthy(ns.Display.GetFrame():IsShown())
  eq(ns.Display.GetText(), "NO PET!")
end)

test("respects Warlock Demonic Sacrifice buff so no false missing-pet spam", function()
  local ns = freshAddon(function()
    mock.petExists = false
    mock.playerAuras = { [18789] = { spellId = 18789 } } -- Burning Wish / Sac Imp
  end)
  mock.inCombat = true
  mock.fireEvent("PLAYER_REGEN_DISABLED")
  falsy(ns.Display.GetFrame():IsShown(), "suppressed while Demonic Sacrifice is cached")
end)

test("alerts PET PASSIVE in combat when pet stance is passive", function()
  local ns = freshAddon()
  mock.inCombat = true
  mock.petActions[10] = { name = "PET_MODE_PASSIVE", active = true }
  mock.fireEvent("PET_BAR_UPDATE")
  truthy(ns.Display.GetFrame():IsShown())
  eq(ns.Display.GetText(), "PET PASSIVE!")
end)

test("ignores non-pet classes like Druid", function()
  local ns = freshAddon(function()
    mock.playerClass = "DRUID"
    mock.petExists = false
    mock.inCombat = true
  end)
  falsy(ns.Display.GetFrame():IsShown())
end)

test("gracefully suppresses for 2s right after dismounting", function()
  local ns = freshAddon(function()
    mock.mounted = true
    mock.petExists = false
  end)
  mock.fireEvent("PLAYER_MOUNT_DISPLAY_CHANGED")
  mock.mounted = false
  mock.inCombat = true
  mock.fireEvent("PLAYER_MOUNT_DISPLAY_CHANGED")
  falsy(ns.Display.GetFrame():IsShown(), "grace window after dismount")
  mock.advance(2.5)
  ns.Evaluate()
  truthy(ns.Display.GetFrame():IsShown(), "alerts once grace window expires")
end)

test("handles secret values safely and supports /pa test preview", function()
  local ns = freshAddon()
  mock.inCombat = true
  mock.petExists = mock.secretSentinel
  ns.Evaluate()
  SlashCmdList.PETALERT("passive")
  truthy(ns.Display.GetFrame():IsShown())
  eq(ns.Display.GetText(), "PET PASSIVE! (TEST)")
  mock.advance(9)
  falsy(ns.Display.GetFrame():IsShown(), "test auto-hides after duration")
end)
