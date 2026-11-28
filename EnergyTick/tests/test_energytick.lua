test("hidden in caster form, shows energy+mana in Cat Form and mana-only in Bear Form", function()
  local ns = freshAddon()
  falsy(ns.Display.GetFrame():IsShown(), "hidden while Druid is in caster/mana form")

  mock.shapeshiftForm = 3
  mock.powerType = 3
  mock.powerToken = "ENERGY"
  mock.fireEvent("UPDATE_SHAPESHIFT_FORM")
  truthy(ns.Display.GetFrame():IsShown(), "container shown in Cat Form")
  truthy(ns.Display.GetEnergyFrame():IsShown(), "energy bar shown in Cat Form")
  truthy(ns.Display.GetManaBar():IsShown(), "mana bar shown in Cat Form")
  eq(ns.Display.GetManaText(), "1800 / 2400", "mana text shows live Druid mana")

  mock.shapeshiftForm = 1
  mock.powerType = 1
  mock.powerToken = "RAGE"
  mock.fireEvent("UNIT_DISPLAYPOWER", "player")
  truthy(ns.Display.GetFrame():IsShown(), "container stays shown for mana bar in Bear Form")
  falsy(ns.Display.GetEnergyFrame():IsShown(), "energy bar hidden in Bear Form")
  truthy(ns.Display.GetManaBar():IsShown(), "mana bar shown in Bear Form")
  falsy(ns.Display.GetFrame():GetScript("OnUpdate"), "no OnUpdate loop when only mana bar is visible")

  mock.shapeshiftForm = 0
  mock.powerType = 0
  mock.powerToken = "MANA"
  mock.fireEvent("UPDATE_SHAPESHIFT_FORM")
  falsy(ns.Display.GetFrame():IsShown(), "hidden again in caster form")
end)

test("shows mana bar in Travel/Moonkin forms and hides when showManaBar is disabled", function()
  local ns = freshAddon()
  mock.shapeshiftForm = 4
  mock.powerType = 0
  mock.powerToken = "MANA"
  mock.fireEvent("UPDATE_SHAPESHIFT_FORM")
  truthy(ns.Display.GetFrame():IsShown(), "shown in Travel Form")
  falsy(ns.Display.GetEnergyFrame():IsShown(), "energy bar hidden in Travel Form")
  truthy(ns.Display.GetManaBar():IsShown(), "mana bar shown in Travel Form")

  ns.db.showManaBar = false
  ns.Evaluate()
  falsy(ns.Display.GetFrame():IsShown(), "hidden when showManaBar is disabled in Travel Form")

  mock.shapeshiftForm = 3
  mock.powerType = 3
  mock.powerToken = "ENERGY"
  mock.fireEvent("UPDATE_SHAPESHIFT_FORM")
  truthy(ns.Display.GetFrame():IsShown(), "shown in Cat Form")
  truthy(ns.Display.GetEnergyFrame():IsShown(), "energy bar shown in Cat Form")
  falsy(ns.Display.GetManaBar():IsShown(), "mana bar stays hidden when disabled")
end)

test("updates mana bar on UNIT_POWER_UPDATE and UNIT_MAXPOWER including secret values", function()
  local ns = freshAddon(function()
    mock.shapeshiftForm = 3
    mock.powerType = 3
    mock.powerToken = "ENERGY"
    mock.mana = 1200
    mock.manaMax = 2400
  end)

  eq(ns.Display.GetManaBar():GetValue(), 1200)
  eq(ns.Display.GetManaText(), "1200 / 2400")

  mock.mana = 1450
  mock.fireEvent("UNIT_POWER_UPDATE", "player", "MANA")
  eq(ns.Display.GetManaBar():GetValue(), 1450)
  eq(ns.Display.GetManaText(), "1450 / 2400")

  mock.manaMax = 2800
  mock.fireEvent("UNIT_MAXPOWER", "player", "MANA")
  local _, maxVal = ns.Display.GetManaBar():GetMinMaxValues()
  eq(maxVal, 2800)
  eq(ns.Display.GetManaText(), "1450 / 2800")

  -- Secret values pass directly to StatusBar and SetFormattedText without arithmetic or errors
  mock.mana = mock.secretSentinel
  mock.manaMax = mock.secretSentinel
  mock.fireEvent("UNIT_POWER_UPDATE", "player", "MANA")
  eq(ns.Display.GetManaBar():GetValue(), mock.secretSentinel)
  eq(ns.Display.GetManaText(), "<secret>")
end)

test("never shows Druid mana bar on stealthed Rogue", function()
  local ns = freshAddon(function()
    mock.playerClass = "ROGUE"
    mock.playerClassName = "Rogue"
    mock.shapeshiftForm = 1
    mock.powerType = 3
    mock.powerToken = "ENERGY"
  end)

  truthy(ns.Display.GetFrame():IsShown(), "container shown for Rogue")
  truthy(ns.Display.GetEnergyFrame():IsShown(), "energy bar shown for Rogue")
  falsy(ns.Display.GetManaBar():IsShown(), "mana bar never shown for Rogue even in Stealth")
end)

test("syncs 2-second energy tick phase and ignores immediate spell-spend updates", function()
  local ns = freshAddon(function()
    mock.shapeshiftForm = 3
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

test("respects combatOnly toggle for both energy and mana bars", function()
  local ns = freshAddon(function()
    mock.shapeshiftForm = 1
    mock.powerType = 1
    mock.powerToken = "RAGE"
  end)
  ns.db.combatOnly = true
  ns.Evaluate()
  falsy(ns.Display.GetFrame():IsShown(), "hidden OOC in Bear Form when combatOnly is enabled")

  mock.inCombat = true
  mock.fireEvent("PLAYER_REGEN_DISABLED")
  truthy(ns.Display.GetFrame():IsShown(), "shown on entering combat")
  truthy(ns.Display.GetManaBar():IsShown(), "mana bar shown in combat")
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
  truthy(ns.Display.GetEnergyFrame():IsShown())
  truthy(ns.Display.GetManaBar():IsShown(), "preview also displays mana bar")
  truthy(ns.Display.GetText():find("TEST"), "countdown shows TEST label")
  eq(ns.Display.GetManaText(), "680 / 1000", "non-Druid preview uses sample mana values")
  mock.advance(13)
  falsy(ns.Display.GetFrame():IsShown(), "preview ends after duration")
end)
