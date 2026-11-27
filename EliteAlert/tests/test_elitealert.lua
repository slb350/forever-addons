-- Unit tests for EliteAlert.

test("hidden when no target or targeting a normal/rare non-elite creature", function()
  local ns = freshAddon()
  local frame = ns.Display.GetFrame()
  truthy(frame, "display frame created")
  falsy(frame:IsShown(), "hidden with no target")
  eq(frame.mouseEnabled, false, "click-through overlay")

  mock.targetExists = true
  mock.targetClassification = "normal"
  mock.fireEvent("PLAYER_TARGET_CHANGED")
  falsy(frame:IsShown(), "hidden for normal mob")

  mock.targetClassification = "rare"
  mock.fireEvent("PLAYER_TARGET_CHANGED")
  falsy(frame:IsShown(), "hidden for non-elite rare mob")
end)

test("shows golden winged skull overlay for Elite, Rare Elite, and Boss creatures", function()
  local ns = freshAddon()
  local frame = ns.Display.GetFrame()

  -- Elite
  mock.targetExists = true
  mock.targetClassification = "elite"
  mock.fireEvent("PLAYER_TARGET_CHANGED")
  truthy(frame:IsShown(), "shown for elite creature")
  eq(frame:GetAlpha(), 0.80, "default opacity is 80%")
  eq(frame.textures[1].texture, "Interface\\AddOns\\EliteAlert\\Media\\EliteCrest.tga", "crest TGA loaded")
  eq(ns.Display.GetText(), "ELITE", "elite label")
  falsy(frame:GetScript("OnUpdate"), "no OnUpdate overhead during normal targeting")

  -- Rare Elite
  mock.targetClassification = "rareelite"
  mock.fireEvent("UNIT_CLASSIFICATION_CHANGED", "target")
  truthy(frame:IsShown(), "shown for rare elite")
  eq(ns.Display.GetText(), "RARE ELITE", "rare elite label")

  -- World Boss
  mock.targetClassification = "worldboss"
  mock.fireEvent("PLAYER_TARGET_CHANGED")
  truthy(frame:IsShown(), "shown for world boss")
  eq(ns.Display.GetText(), "BOSS", "boss label")

  -- Hides when target dies
  mock.targetIsDead = true
  mock.fireEvent("UNIT_HEALTH", "target")
  falsy(frame:IsShown(), "hides once elite/boss dies")
end)

test("ignores friendly elite NPCs and players", function()
  local ns = freshAddon(function()
    mock.targetExists = true
    mock.targetClassification = "elite"
    mock.targetCanAttack = false -- e.g. Stormwind Guard or Flight Master
  end)

  local frame = ns.Display.GetFrame()
  falsy(frame:IsShown(), "hidden for friendly elite NPC")

  -- Player target ignored even if classification mocked
  mock.targetCanAttack = true
  mock.targetIsPlayer = true
  mock.fireEvent("PLAYER_TARGET_CHANGED")
  falsy(frame:IsShown(), "hidden when targeting a player")
end)

test("disabled inside dungeons and raids by default, works in open world", function()
  local ns = freshAddon(function()
    mock.targetExists = true
    mock.targetClassification = "elite"
    mock.inInstance = true
    mock.instanceType = "party"
  end)

  local frame = ns.Display.GetFrame()
  falsy(frame:IsShown(), "disabled in 5-man dungeon by default")

  mock.instanceType = "raid"
  mock.fireEvent("ZONE_CHANGED_NEW_AREA")
  falsy(frame:IsShown(), "disabled in raid by default")

  -- Leaving dungeon re-enables alert
  mock.inInstance = false
  mock.instanceType = "none"
  mock.fireEvent("ZONE_CHANGED_NEW_AREA")
  truthy(frame:IsShown(), "shown in open world")

  -- Turning off disableInDungeons allows it inside dungeons if desired
  mock.inInstance = true
  mock.instanceType = "party"
  ns.db.disableInDungeons = false
  ns.EvaluateTarget()
  truthy(frame:IsShown(), "shown in dungeon when disableInDungeons is false")
end)

test("/ea test and /ea boss preview overlay and auto-hide cleanly", function()
  local ns = freshAddon()
  local frame = ns.Display.GetFrame()
  falsy(frame:IsShown(), "initially hidden")

  _G.SlashCmdList.ELITEALERT("test")
  truthy(frame:IsShown(), "shown during /ea test")
  eq(ns.Display.GetText(), "ELITE (TEST)", "elite test label")

  _G.SlashCmdList.ELITEALERT("boss")
  truthy(frame:IsShown(), "shown during /ea boss")
  eq(ns.Display.GetText(), "BOSS (TEST)", "boss test label")

  mock.advance(11)
  falsy(frame:IsShown(), "preview hides automatically after 10s")
  falsy(frame:GetScript("OnUpdate"), "OnUpdate cleared after preview ends")
end)

test("handles secret values and clamps SavedVariables safely", function()
  local ns = freshAddon(function()
    _G.EliteAlertDB = { opacity = 5.0, scale = 0.1, enabled = "bad", disableInDungeons = "bad" }
    mock.targetExists = true
    mock.targetClassification = mock.secretSentinel
  end)

  eq(ns.db.opacity, 1.0, "opacity clamped to 1.0")
  eq(ns.db.scale, 0.50, "scale clamped to 0.50")
  eq(ns.db.enabled, true, "enabled reset to default")
  eq(ns.db.disableInDungeons, true, "disableInDungeons reset to default")
  falsy(ns.Display.GetFrame():IsShown(), "secret classification ignored safely")
  eq(#mock.registeredCategories, 1, "Settings category registered")
  eq(#mock.settingsControls, 4, "2 checkboxes + 2 sliders registered")
end)

test("hides warning skull in combat and restores when combat ends", function()
  local ns = freshAddon(function()
    mock.targetExists = true
    mock.targetClassification = "elite"
  end)

  local frame = ns.Display.GetFrame()
  truthy(frame:IsShown(), "shown out of combat for elite target")

  -- Entering combat hides the skull immediately
  mock.inCombat = true
  mock.fireEvent("PLAYER_REGEN_DISABLED")
  falsy(frame:IsShown(), "hidden when entering combat")

  -- Swapping to another elite/boss target while in combat keeps it hidden
  mock.targetClassification = "worldboss"
  mock.fireEvent("PLAYER_TARGET_CHANGED")
  falsy(frame:IsShown(), "stays hidden when changing targets in combat")

  -- Leaving combat re-evaluates and shows again if still targeting a live elite/boss
  mock.inCombat = false
  mock.fireEvent("PLAYER_REGEN_ENABLED")
  truthy(frame:IsShown(), "restored after leaving combat")
  eq(ns.Display.GetText(), "BOSS", "shows current target classification after combat")
end)
