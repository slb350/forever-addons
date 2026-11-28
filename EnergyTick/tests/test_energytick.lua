test("hidden in caster form, shown immediately on Cat Form shift", function()
  local ns = freshAddon()
  falsy(ns.Display.GetFrame():IsShown(), "hidden while Druid is in caster/mana form")

  mock.powerType = 3
  mock.powerToken = "ENERGY"
  mock.fireEvent("UPDATE_SHAPESHIFT_FORM")
  truthy(ns.Display.GetFrame():IsShown(), "shown in Cat Form")

  mock.powerType = 1
  mock.powerToken = "RAGE"
  mock.fireEvent("UNIT_DISPLAYPOWER", "player")
  falsy(ns.Display.GetFrame():IsShown(), "hidden in Bear Form")
end)

test("syncs 2-second energy tick phase and ignores immediate spell-spend updates", function()
  local ns = freshAddon(function()
    mock.powerType = 3
    mock.powerToken = "ENERGY"
  end)

  mock.now = 200.0
  mock.fireEvent("UNIT_POWER_UPDATE", "player", "ENERGY")
  local elapsed, remaining, _, synced = ns.GetTickProgress(200.5)
  truthy(synced)
  eq(elapsed, 0.5)
  eq(remaining, 1.5)

  -- Cast Shred at 200.8 and an immediate energy spend update at 200.85 should NOT reset tick phase
  mock.now = 200.8
  mock.fireEvent("UNIT_SPELLCAST_SUCCEEDED", "player", "cast1", 5221)
  mock.now = 200.85
  falsy(ns.RecordEnergyUpdate(200.85), "spend update inside guard window is ignored")
  local elapsedAfter = ns.GetTickProgress(201.0)
  eq(elapsedAfter, 1.0, "tick phase preserved across energy spend")
end)

test("respects combatOnly toggle", function()
  local ns = freshAddon(function()
    mock.powerType = 3
    mock.powerToken = "ENERGY"
  end)
  ns.db.combatOnly = true
  ns.Evaluate()
  falsy(ns.Display.GetFrame():IsShown(), "hidden OOC when combatOnly is enabled")

  mock.inCombat = true
  mock.fireEvent("PLAYER_REGEN_DISABLED")
  truthy(ns.Display.GetFrame():IsShown(), "shown on entering combat")
end)

test("dormant on non-energy classes like Warlock unless in /et test preview", function()
  local ns = freshAddon(function()
    mock.playerClass = "WARLOCK"
    mock.powerType = 0
    mock.powerToken = "MANA"
  end)
  falsy(ns.Display.GetFrame():IsShown())

  SlashCmdList.ENERGYTICK("test")
  truthy(ns.Display.GetFrame():IsShown())
  truthy(ns.Display.GetText():find("TEST"), "countdown shows TEST label")
  mock.advance(13)
  falsy(ns.Display.GetFrame():IsShown(), "preview ends after duration")
end)
