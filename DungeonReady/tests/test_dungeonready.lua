test("scans Forever group buffs by provider class and mana-user scope", function()
  local ns = freshAddon()
  local scan = ns.ScanGroupBuffs()
  falsy(scan.restricted)
  eq(scan.memberCount, 3)

  local byKey = {}
  for _, r in ipairs(scan.rows) do
    byKey[r.key] = r
  end

  truthy(byKey.motw ~= nil, "Druid present -> checks MotW")
  eq(byKey.motw.have, 2)
  eq(byKey.motw.total, 3)
  eq(byKey.motw.missing[1], "Kael")

  truthy(byKey.thorns ~= nil, "Druid present -> checks Thorns on tank")
  truthy(byKey.thorns.ok, "Tank Steve has Thorns")

  truthy(byKey.ai ~= nil, "Mage present -> checks AI on mana users")
  eq(byKey.ai.have, 0)
  eq(byKey.ai.total, 3)

  truthy(byKey.soulstone ~= nil, "Warlock present -> checks Soulstone")
  falsy(byKey.soulstone.ok, "nobody has Soulstone yet")

  falsy(byKey.fort, "no Priest in group -> skips Fort")
end)

test("pauses buff scan and hides panel during combat", function()
  local ns = freshAddon()
  ns.ShowPanel()
  truthy(ns.Display.GetPanelFrame():IsShown())

  mock.inCombat = true
  mock.fireEvent("PLAYER_REGEN_DISABLED")
  falsy(ns.Display.GetPanelFrame():IsShown(), "panel hidden in combat")
  truthy(ns.ScanGroupBuffs().restricted, "aura scan restricted in combat")
end)

test("triggers loud low-durability banner on dungeon entry below threshold", function()
  local ns = freshAddon(function()
    mock.durability[5] = { cur = 20, max = 100 } -- 20% <= 35%
  end)

  mock.inInstance = true
  mock.instanceType = "party"
  mock.instanceName = "Scarlet Monastery"
  mock.instanceID = 189
  mock.fireEvent("ZONE_CHANGED_NEW_AREA")

  truthy(ns.Display.GetBannerFrame():IsShown(), "durability banner shown")
  eq(ns.Display.GetBannerText(), "LOW DURABILITY: 20%")
  eq(#mock.soundsPlayed, 1)

  mock.advance(9)
  falsy(ns.Display.GetBannerFrame():IsShown(), "banner hides after timeout")
end)

test("tracks rolling 5-per-hour lockouts, deduplicates re-entry, and counts after ResetInstances", function()
  local ns = freshAddon()

  mock.inInstance = true
  mock.instanceType = "party"
  mock.instanceName = "Ragefire Chasm"
  mock.instanceID = 389
  mock.fireEvent("ZONE_CHANGED_NEW_AREA")
  eq(ns.Lockouts.GetSummary().used, 1)

  -- Re-entering same instance without ResetInstances does not double-count
  mock.fireEvent("PLAYER_ENTERING_WORLD", false, true)
  eq(ns.Lockouts.GetSummary().used, 1)

  -- ResetInstances starts a fresh run on next entry
  _G.ResetInstances()
  mock.wallTime = mock.wallTime + 300
  mock.fireEvent("ZONE_CHANGED_NEW_AREA")
  eq(ns.Lockouts.GetSummary().used, 2)

  -- Advancing past 1 hour prunes expired entries
  mock.wallTime = mock.wallTime + 3400
  eq(ns.Lockouts.GetSummary().used, 1, "first entry expired after 3600s")
  mock.wallTime = mock.wallTime + 300
  eq(ns.Lockouts.GetSummary().used, 0, "second entry expired after 3600s")
end)

test("opens panel on READY_CHECK and registers Settings options", function()
  local ns = freshAddon()
  eq(#mock.registeredCategories, 1)
  falsy(ns.Display.GetPanelFrame():IsShown())
  mock.fireEvent("READY_CHECK")
  truthy(ns.Display.GetPanelFrame():IsShown())
end)
