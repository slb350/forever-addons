-- Unit tests for HealerAlert.

local function setupPartyWithPaladinTank(buffs)
  mock.inGroup = true
  mock.inRaid = false
  mock.units.player = { name = "Healer", class = "PRIEST", guid = "Player-1", level = 60, role = "HEALER" }
  mock.units.party1 = {
    name = "Uther-Realm",
    class = "PALADIN",
    guid = "Player-2",
    level = 60,
    role = "TANK",
    buffs = buffs or {},
    items = { [17] = 1001 },
  }
end

local function setupPartyWithWarriorTank(hasShield)
  mock.inGroup = true
  mock.inRaid = false
  mock.units.player = { name = "Healer", class = "PRIEST", guid = "Player-1", level = 60, role = "HEALER" }
  mock.units.party1 = {
    name = "Grom",
    class = "WARRIOR",
    guid = "Player-3",
    level = 60,
    role = "TANK",
    buffs = {},
    items = { [17] = hasShield == false and 1002 or 1001 },
  }
end

local function runFight(duration, inFightFn)
  mock.inCombat = true
  mock.fireEvent("PLAYER_REGEN_DISABLED")
  if inFightFn then
    inFightFn()
  end
  mock.now = mock.now + duration
  mock.inCombat = false
  mock.fireEvent("PLAYER_REGEN_ENABLED")
end

test("sends exact party warning when healer drops under 20% mana", function()
  freshAddon(function()
    setupPartyWithPaladinTank({ { spellId = 25780 } })
    mock.power = { cur = 500, max = 1000 }
  end)

  mock.power.cur = 190 -- 19%
  mock.fireEvent("UNIT_POWER_UPDATE", "player", "MANA")

  eq(#mock.chatSent, 1, "should send one party message")
  eq(mock.chatSent[1].chatType, "PARTY", "should use PARTY channel")
  eq(mock.chatSent[1].msg, "Healer warning, under 20% mana. Low mana.", "exact message")
end)

test("low mana warning respects hysteresis and cooldown without spamming", function()
  freshAddon(function()
    setupPartyWithPaladinTank({ { spellId = 25780 } })
    mock.power = { cur = 500, max = 1000 }
  end)

  mock.power.cur = 180
  mock.fireEvent("UNIT_POWER_UPDATE", "player", "MANA")
  eq(#mock.chatSent, 1, "first warn")

  -- Still low on next tick: must not spam
  mock.power.cur = 150
  mock.fireEvent("UNIT_POWER_UPDATE", "player", "MANA")
  eq(#mock.chatSent, 1, "no repeat while still low")

  -- Drinks to 25% (below 30% reset) and drops again: still armed
  mock.now = mock.now + 40
  mock.power.cur = 250
  mock.fireEvent("UNIT_POWER_UPDATE", "player", "MANA")
  mock.power.cur = 170
  mock.fireEvent("UNIT_POWER_UPDATE", "player", "MANA")
  eq(#mock.chatSent, 1, "hysteresis prevents re-warn below 30%")

  -- Drinks to 35% (>= 30% reset) and drops after cooldown: warns again
  mock.power.cur = 350
  mock.fireEvent("UNIT_POWER_UPDATE", "player", "MANA")
  mock.power.cur = 160
  mock.fireEvent("UNIT_POWER_UPDATE", "player", "MANA")
  eq(#mock.chatSent, 2, "warns again after recovery + cooldown")
end)

test("low mana does not fire solo, for non-healers, or when UnitPower is secret", function()
  freshAddon(function()
    mock.inGroup = false
    mock.units.player = { name = "Healer", class = "PRIEST", guid = "Player-1" }
    mock.power = { cur = 100, max = 1000 }
  end)
  mock.fireEvent("UNIT_POWER_UPDATE", "player", "MANA")
  eq(#mock.chatSent, 0, "no warn when solo")

  -- Mage with healerClassesOnly = true
  freshAddon(function()
    mock.inGroup = true
    mock.units.player = { name = "Jaina", class = "MAGE", guid = "Player-1" }
    mock.power = { cur = 100, max = 1000 }
  end)
  mock.fireEvent("UNIT_POWER_UPDATE", "player", "MANA")
  eq(#mock.chatSent, 0, "no warn for mage when healerClassesOnly")

  -- Secret mana value does not error or warn
  freshAddon(function()
    setupPartyWithPaladinTank({ { spellId = 25780 } })
    mock.power = { cur = mock.secret(100), max = mock.secret(1000) }
  end)
  mock.fireEvent("UNIT_POWER_UPDATE", "player", "MANA")
  eq(#mock.chatSent, 0, "no warn when secret")
end)

test("low mana falls back to personal icon without error if party chat is blocked", function()
  local ns = freshAddon(function()
    setupPartyWithPaladinTank({ { spellId = 25780 } })
    mock.chatBlocked = true
    mock.power = { cur = 500, max = 1000 }
  end)

  mock.power.cur = 150
  mock.fireEvent("UNIT_POWER_UPDATE", "player", "MANA")

  eq(#mock.chatSent, 0, "chat blocked")
  local alerts = ns.Display.GetActiveAlerts()
  eq(#alerts, 1, "shows fallback personal alert icon")
  eq(alerts[1].kind, "lowMana", "lowMana fallback kind")
end)

test("paladin tank missing Righteous Fury shows personal icon and never sends party chat", function()
  local ns = freshAddon(function()
    setupPartyWithPaladinTank({})
  end)

  eq(#mock.chatSent, 0, "must NOT send party chat for Righteous Fury")
  local alerts = ns.Display.GetActiveAlerts()
  eq(#alerts, 1, "one RF alert shown")
  eq(alerts[1].kind, "righteousFury", "RF alert kind")
  eq(alerts[1].label, "NO RF", "NO RF label")
  eq(alerts[1].sublabel, "Uther", "realm stripped name")
  truthy(ns.Display.GetFrame():IsShown(), "icon frame visible")

  -- Paladin turns on Righteous Fury -> icon disappears
  mock.units.party1.buffs = { { spellId = 25780, auraInstanceID = 1 } }
  mock.fireEvent("UNIT_AURA", "party1")
  eq(#ns.Display.GetActiveAlerts(), 0, "alert cleared when RF applied")
  falsy(ns.Display.GetFrame():IsShown(), "icon frame hidden when clear")
end)

test("C_Traits inspect detects Prot Paladin Holy Shield talent and tracks usage via C_DamageMeter even when combat casts are secret", function()
  local ns = freshAddon(function()
    setupPartyWithPaladinTank({ { spellId = 25780 } })
    mock.units.party1.role = "NONE" -- verify inspect identifies Prot Paladin even without role!
    mock.traitsData = {
      config = { treeIDs = { 10 } },
      treeNodes = { [10] = { 101 } },
      nodes = { [101] = { ranksPurchased = 1, activeEntry = { entryID = 201 } } },
      entries = { [201] = { definitionID = 301 } },
      defs = { [301] = { spellID = 20925 } },
    }
  end)

  eq(#mock.inspectRequests, 1, "auto-requested inspect for paladin")
  mock.fireEvent("INSPECT_READY", "Player-2")

  local info = ns.Inspect.GetInfo("Player-2")
  truthy(info and info.hasHolyShield, "detected Holy Shield talent via C_Traits")
  truthy(info and info.isProt, "marked as Prot Paladin")

  -- Run 3 fights where combat events are secret, and C_DamageMeter shows Paladin did damage WITHOUT Holy Shield
  mock.damageMeterSession = {
    combatSources = { { sourceGUID = "Player-2", name = "Uther" } },
  }
  mock.damageMeterSources["Player-2"] = {
    combatSpells = { { spellID = 26573, totalAmount = 1200 } }, -- Consecration only
  }

  for _ = 1, 3 do
    runFight(12, function()
      mock.fireEvent("UNIT_SPELLCAST_SUCCEEDED", "party1", "cast1", mock.secret(26573))
    end)
  end

  local alerts = ns.Display.GetActiveAlerts()
  eq(#alerts, 1, "warns after 3 fights with 0 Holy Shield")
  eq(alerts[1].kind, "holyShield", "Holy Shield alert kind")
  eq(alerts[1].label, "HS 0/3", "shows 0/3 fights")

  -- 4th fight: C_DamageMeter confirms Holy Shield damage -> warning clears!
  mock.damageMeterSources["Player-2"] = {
    combatSpells = { { spellID = 20928, totalAmount = 640 } },
  }
  runFight(12, function()
    mock.fireEvent("UNIT_SPELLCAST_SUCCEEDED", "party1", "cast2", mock.secret(20928))
  end)

  eq(#ns.Display.GetActiveAlerts(), 0, "Holy Shield warning clears once used")
end)

test("Classic GetTalentInfo fallback detects non-Holy-Shield Paladin and suppresses Holy Shield warning", function()
  local ns = freshAddon(function()
    setupPartyWithPaladinTank({ { spellId = 25780 } })
    mock.traitsData = nil
    mock.classicTalents = {
      { name = "Holy", points = 31, talents = { { name = "Holy Shock", rank = 1 } } },
      { name = "Protection", points = 20, talents = { { name = "Holy Shield", rank = 0 } } },
      { name = "Retribution", points = 0, talents = {} },
    }
  end)

  mock.fireEvent("INSPECT_READY", "Player-2")
  local info = ns.Inspect.GetInfo("Player-2")
  eq(info.hasHolyShield, false, "detected Paladin does NOT have Holy Shield")

  mock.damageMeterSession = { combatSources = { { sourceGUID = "Player-2", name = "Uther" } } }
  mock.damageMeterSources["Player-2"] = { combatSpells = { { spellID = 26573, totalAmount = 500 } } }
  for _ = 1, 4 do
    runFight(10)
  end

  eq(#ns.Display.GetActiveAlerts(), 0, "must not warn Holy Shield when not talented")
end)

test("Warrior Shield Block warns after 3 missed fights when combat events are readable and clears on use", function()
  local ns = freshAddon(function()
    setupPartyWithWarriorTank(true)
  end)
  mock.fireEvent("INSPECT_READY", "Player-3")

  -- 3 fights with readable casts (Sunder Armor 7386) and 0 Shield Block
  for _ = 1, 3 do
    runFight(10, function()
      mock.fireEvent("UNIT_SPELLCAST_SUCCEEDED", "party1", "c1", 7386)
    end)
  end

  local alerts = ns.Display.GetActiveAlerts()
  eq(#alerts, 1, "warns after 3 fights with 0 Shield Block")
  eq(alerts[1].kind, "shieldBlock", "Shield Block alert kind")
  eq(alerts[1].label, "SB 0/3", "SB 0/3 label")

  -- 4th fight uses Shield Block (2565) -> alert clears
  runFight(10, function()
    mock.fireEvent("UNIT_SPELLCAST_SUCCEEDED", "party1", "c2", 2565)
  end)
  eq(#ns.Display.GetActiveAlerts(), 0, "Shield Block alert clears after use")
end)

test("Warrior Shield Block does NOT falsely warn when combat events are secret/restricted", function()
  local ns = freshAddon(function()
    setupPartyWithWarriorTank(true)
  end)
  mock.fireEvent("INSPECT_READY", "Player-3")

  for _ = 1, 4 do
    runFight(12, function()
      mock.fireEvent("UNIT_SPELLCAST_SUCCEEDED", "party1", "c1", mock.secret(2565))
    end)
  end

  eq(#ns.Display.GetActiveAlerts(), 0, "no false Shield Block warning when restricted")
  local scan = ns.Evaluate()
  eq(scan.tanks[1].status, "restricted", "status honestly reports restricted")
end)

test("Warrior without a shield equipped does not trigger Shield Block warning", function()
  local ns = freshAddon(function()
    setupPartyWithWarriorTank(false)
  end)
  mock.fireEvent("INSPECT_READY", "Player-3")

  for _ = 1, 4 do
    runFight(10, function()
      mock.fireEvent("UNIT_SPELLCAST_SUCCEEDED", "party1", "c1", 7386)
    end)
  end

  eq(#ns.Display.GetActiveAlerts(), 0, "no Shield Block alert without shield")
end)

test("slash commands toggle test preview and manual tank override", function()
  local ns = freshAddon(function()
    setupPartyWithPaladinTank({})
    mock.units.party1.role = "NONE"
  end)

  -- Not yet recognized as tank without role/inspect/RF
  eq(#ns.Display.GetActiveAlerts(), 0, "unidentified paladin ignored")

  SlashCmdList.HEALERALERT("tank Uther")
  eq(#ns.Display.GetActiveAlerts(), 1, "manual tank triggers RF check")

  SlashCmdList.HEALERALERT("ignore Uther")
  eq(#ns.Display.GetActiveAlerts(), 0, "ignore suppresses tracking")

  SlashCmdList.HEALERALERT("test")
  eq(#ns.Display.GetActiveAlerts(), 3, "test mode shows all 3 preview icons")

  SlashCmdList.HEALERALERT("stop")
  eq(#ns.Display.GetActiveAlerts(), 0, "stop clears test mode")
end)

test("ignores nameplate/non-group units and handles secret auras without throwing", function()
  local ns = freshAddon(function()
    setupPartyWithPaladinTank({ { spellId = 25780 } })
    mock.units.nameplate1 = { name = "Scarlet Defender", class = "PALADIN", guid = "Creature-1", level = 35 }
    mock.throwAuraUnits.nameplate1 = true
  end)

  mock.auraQueryLog = {}
  mock.fireEvent("UNIT_AURA", "nameplate1")
  mock.fireEvent("UNIT_SPELLCAST_SUCCEEDED", "nameplate1", "c1", 25780)
  eq(#mock.auraQueryLog, 0, "never queries GetAuraDataByIndex for nameplate1")
  eq(ns.TankTracker.GetRecord("Creature-1"), nil, "never creates tank record for nameplate mob")

  -- Global C_Secrets.ShouldAurasBeSecret skips GetAuraDataByIndex cleanly
  mock.aurasSecret = true
  mock.throwAuraUnits.party1 = true
  local _, _, _, readable, restricted = ns.Data.ScanUnitBuffs("party1")
  falsy(readable, "unreadable when ShouldAurasBeSecret is true")
  truthy(restricted, "marked restricted when ShouldAurasBeSecret is true")
  eq(#mock.auraQueryLog, 0, "never called GetAuraDataByIndex when ShouldAurasBeSecret is true")

  -- Per-unit ShouldUnitAuraIndexBeSecret skips GetAuraDataByIndex cleanly
  mock.aurasSecret = false
  mock.secretAuraUnits.party1 = true
  _, _, _, readable, restricted = ns.Data.ScanUnitBuffs("party1")
  falsy(readable, "unreadable when unit aura index is secret")
  truthy(restricted, "marked restricted when unit aura index is secret")
  eq(#mock.auraQueryLog, 0, "never called GetAuraDataByIndex when index is secret")

  -- Fallback pcall prevents unhandled Lua error if GetAuraDataByIndex still throws
  mock.secretAuraUnits.party1 = false
  _, _, _, readable, restricted = ns.Data.ScanUnitBuffs("party1")
  falsy(readable, "unreadable if GetAuraDataByIndex throws")
  truthy(restricted, "marked restricted if GetAuraDataByIndex throws")
end)
