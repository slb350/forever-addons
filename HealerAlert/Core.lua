local addonName, ns = ...

local DEFAULT_DB = {
  enabled = true,
  warnLowMana = true,
  healerClassesOnly = true,
  manaThreshold = 20,
  manaCooldown = 30,
  warnRighteousFury = true,
  trackHolyShield = true,
  trackShieldBlock = true,
  fightWindow = 5,
  warnAfterFights = 3,
  minFightDuration = 5,
  soundEnabled = true,
  locked = false,
  scale = 1.0,
  point = nil,
}

local function clampNumber(v, minVal, maxVal, fallback)
  if type(v) ~= "number" or v ~= v then
    return fallback
  end
  if v < minVal then
    return minVal
  end
  if v > maxVal then
    return maxVal
  end
  return v
end

local function initDB()
  if type(HealerAlertDB) ~= "table" then
    HealerAlertDB = {}
  end
  local db = HealerAlertDB
  local boolKeys = {
    "enabled",
    "warnLowMana",
    "healerClassesOnly",
    "warnRighteousFury",
    "trackHolyShield",
    "trackShieldBlock",
    "soundEnabled",
    "locked",
  }
  for _, k in ipairs(boolKeys) do
    if type(db[k]) ~= "boolean" then
      db[k] = DEFAULT_DB[k]
    end
  end
  db.manaThreshold = math.floor(clampNumber(db.manaThreshold, 5, 50, DEFAULT_DB.manaThreshold) + 0.5)
  db.manaCooldown = math.floor(clampNumber(db.manaCooldown, 5, 120, DEFAULT_DB.manaCooldown) + 0.5)
  db.fightWindow = math.floor(clampNumber(db.fightWindow, 3, 10, DEFAULT_DB.fightWindow) + 0.5)
  db.warnAfterFights = math.floor(clampNumber(db.warnAfterFights, 2, db.fightWindow, DEFAULT_DB.warnAfterFights) + 0.5)
  db.minFightDuration = math.floor(clampNumber(db.minFightDuration, 3, 15, DEFAULT_DB.minFightDuration) + 0.5)
  db.scale = clampNumber(db.scale, 0.60, 1.80, DEFAULT_DB.scale)
  ns.db = db
  return db
end

ns.DEFAULT_DB = DEFAULT_DB
ns.initDB = initDB

-- Low mana state
local manaWarned = false
local lastManaWarnTime = -1000
local manaChatBlockedUntil = 0
local testMode = false
local lastAlertKeys = {}

local function getPlayerClass()
  if not UnitClass then
    return nil
  end
  local _, cls = UnitClass("player")
  return ns.Data.SafeString(cls)
end

local function isInParty()
  if not IsInGroup or not ns.Data.SafeBool(IsInGroup()) then
    return false
  end
  if IsInRaid and ns.Data.SafeBool(IsInRaid()) then
    return false
  end
  return true
end

local function sendPartyChat(msg)
  if C_SocialRestrictions and C_SocialRestrictions.CanSendChat then
    if not ns.Data.SafeBool(C_SocialRestrictions.CanSendChat()) then
      return false
    end
  end
  if C_ChatInfo and C_ChatInfo.SendChatMessage then
    local ok = pcall(C_ChatInfo.SendChatMessage, msg, "PARTY")
    return ok == true
  end
  if SendChatMessage then
    local ok = pcall(SendChatMessage, msg, "PARTY")
    return ok == true
  end
  return false
end

function ns.CheckLowMana()
  local db = ns.db
  if not (db and db.enabled and db.warnLowMana) then
    return false
  end
  if not isInParty() then
    manaWarned = false
    return false
  end
  if db.healerClassesOnly then
    local cls = getPlayerClass()
    if not cls or not ns.Data.HEALER_CLASSES[cls] then
      return false
    end
  end
  if UnitIsDeadOrGhost and ns.Data.SafeBool(UnitIsDeadOrGhost("player")) then
    return false
  end
  if not (UnitPower and UnitPowerMax) then
    return false
  end

  local cur = ns.Data.SafeNumber(UnitPower("player", ns.Data.POWER_TYPE_MANA))
  local max = ns.Data.SafeNumber(UnitPowerMax("player", ns.Data.POWER_TYPE_MANA))
  if not cur or not max or max <= 0 then
    return false
  end

  local pct = (cur / max) * 100
  local threshold = db.manaThreshold or 20
  local resetPct = math.min(threshold + 10, 95)

  if pct >= resetPct then
    manaWarned = false
    return false
  end

  if pct < threshold and not manaWarned then
    local now = GetTime()
    local cooldown = db.manaCooldown or 30
    if (now - lastManaWarnTime) < cooldown then
      return false
    end
    manaWarned = true
    lastManaWarnTime = now
    local msg = ns.Data.FormatManaWarning(threshold)
    local sent = sendPartyChat(msg)
    if not sent then
      manaChatBlockedUntil = now + 8
      ns.Evaluate()
    end
    return sent
  end

  return false
end

local function buildTestAlerts()
  return {
    {
      key = "test:rf",
      kind = "righteousFury",
      name = "Uther",
      label = "NO RF",
      sublabel = "Uther",
      icon = ns.Data.GetSpellTexture(ns.Data.RIGHTEOUS_FURY_SPELL_ID, ns.Data.ICONS.righteousFury),
      severity = "danger",
      tooltipTitle = "Missing Righteous Fury (TEST)",
      tooltipBody = "Uther does not have Righteous Fury active.",
    },
    {
      key = "test:hs",
      kind = "holyShield",
      name = "Uther",
      label = "HS 0/3",
      sublabel = "Uther",
      icon = ns.Data.GetSpellTexture(ns.Data.HOLY_SHIELD_ICON_SPELL_ID, ns.Data.ICONS.holyShield),
      severity = "warning",
      tooltipTitle = "Holy Shield Not Used (TEST)",
      tooltipBody = "Uther is talented into Holy Shield, but 0 uses were detected in the last 3 fights.",
    },
    {
      key = "test:sb",
      kind = "shieldBlock",
      name = "Grom",
      label = "SB 0/3",
      sublabel = "Grom",
      icon = ns.Data.GetSpellTexture(ns.Data.SHIELD_BLOCK_SPELL_ID, ns.Data.ICONS.shieldBlock),
      severity = "warning",
      tooltipTitle = "Shield Block Not Used (TEST)",
      tooltipBody = "Grom has 0 Shield Block uses detected in the last 3 fights.",
    },
  }
end

local function playAlertSoundIfNew(alerts)
  if not (ns.db and ns.db.soundEnabled and PlaySound and SOUNDKIT) then
    lastAlertKeys = {}
    for _, a in ipairs(alerts) do
      lastAlertKeys[a.key] = true
    end
    return
  end

  local nextKeys = {}
  local hasNew = false
  for _, a in ipairs(alerts) do
    nextKeys[a.key] = true
    if not lastAlertKeys[a.key] then
      hasNew = true
    end
  end
  lastAlertKeys = nextKeys

  if hasNew and SOUNDKIT.READY_CHECK then
    PlaySound(SOUNDKIT.READY_CHECK, "Master")
  end
end

function ns.Evaluate()
  if not ns.db then
    return nil
  end

  if testMode then
    local alerts = buildTestAlerts()
    if ns.Display and ns.Display.UpdateAlerts then
      ns.Display.UpdateAlerts(alerts, true)
    end
    return { alerts = alerts, tanks = {}, isTest = true }
  end

  if not ns.db.enabled then
    lastAlertKeys = {}
    if ns.Display and ns.Display.UpdateAlerts then
      ns.Display.UpdateAlerts({}, false)
    end
    return { alerts = {}, tanks = {}, isTest = false }
  end

  local scan = ns.TankTracker.Scan(ns.db)
  local alerts = scan.alerts

  if manaChatBlockedUntil > GetTime() then
    alerts[#alerts + 1] = {
      key = "mana:blocked",
      kind = "lowMana",
      name = "You",
      label = "LOW MANA",
      sublabel = "Chat blocked",
      icon = ns.Data.ICONS.lowMana,
      severity = "danger",
      tooltipTitle = "Low Mana (Party Chat Blocked)",
      tooltipBody = "Mana dropped under threshold, but WoW blocked automatic party chat.",
    }
  end

  playAlertSoundIfNew(alerts)
  if ns.Display and ns.Display.UpdateAlerts then
    ns.Display.UpdateAlerts(alerts, false)
  end
  return scan
end

function ns.PrintStatus()
  local scan = ns.Evaluate()
  local tanks = (scan and scan.tanks) or {}
  if #tanks == 0 then
    print("|cff47d1ffHealerAlert:|r No Paladin or Warrior tanks detected in your group. Use /ha tank <name> to track one.")
    return
  end
  print("|cff47d1ffHealerAlert:|r Tracked tanks:")
  for _, t in ipairs(tanks) do
    if t.class == "PALADIN" then
      local rfStr = t.rfMissing and "MISSING RF" or "RF OK"
      local hsTalent = t.hasHolyShield == true and "Yes" or (t.hasHolyShield == false and "No" or "Pending inspect")
      local usageStr
      if t.status == "restricted" then
        usageStr = "Hidden by combat restrictions"
      elseif t.fights.readableTotal == 0 then
        usageStr = "No fights yet"
      else
        usageStr = string.format("%d/%d fights", t.fights.usedTotal, t.fights.readableTotal)
      end
      print(string.format("  %s (Paladin) - %s | Holy Shield talent: %s | Usage: %s", t.name, rfStr, hsTalent, usageStr))
    else
      local shieldStr = t.hasShield == true and "Shield" or (t.hasShield == false and "No shield" or "Pending inspect")
      local usageStr
      if t.status == "restricted" then
        usageStr = "Hidden by combat restrictions"
      elseif t.fights.readableTotal == 0 then
        usageStr = "No fights yet"
      else
        usageStr = string.format("%d/%d fights", t.fights.usedTotal, t.fights.readableTotal)
      end
      print(string.format("  %s (Warrior) - %s | Shield Block usage: %s", t.name, shieldStr, usageStr))
    end
  end
end

function ns.ToggleTest()
  testMode = not testMode
  ns.Evaluate()
end

function ns.StopTest()
  testMode = false
  ns.Evaluate()
end

function ns.ResetPosition()
  if ns.db then
    ns.db.point = nil
  end
  if ns.Display and ns.Display.ApplySettings then
    ns.Display.ApplySettings()
  end
end

-- Event driver
local eventFrame = CreateFrame("Frame")
local EVENTS = {
  "ADDON_LOADED",
  "PLAYER_ENTERING_WORLD",
  "GROUP_ROSTER_UPDATE",
  "PLAYER_REGEN_DISABLED",
  "PLAYER_REGEN_ENABLED",
  "UNIT_POWER_UPDATE",
  "UNIT_MAXPOWER",
  "UNIT_AURA",
  "UNIT_SPELLCAST_SUCCEEDED",
  "INSPECT_READY",
  "DAMAGE_METER_COMBAT_SESSION_UPDATED",
  "DAMAGE_METER_CURRENT_SESSION_UPDATED",
}
for _, ev in ipairs(EVENTS) do
  eventFrame:RegisterEvent(ev)
end

eventFrame:SetScript("OnEvent", function(_, event, arg1, arg2, arg3)
  if event == "ADDON_LOADED" then
    if arg1 ~= addonName then
      return
    end
    initDB()
    if ns.RegisterOptions then
      ns.RegisterOptions()
    end
    if ns.Display and ns.Display.ApplySettings then
      ns.Display.ApplySettings()
    end
    ns.Evaluate()
    return
  end

  if not ns.db then
    return
  end

  if event == "UNIT_POWER_UPDATE" then
    if arg1 == "player" then
      local token = ns.Data.SafeString(arg2)
      if token == "MANA" or token == nil then
        ns.CheckLowMana()
      end
    end
    return
  end

  if event == "UNIT_MAXPOWER" then
    if arg1 == "player" then
      ns.CheckLowMana()
    end
    return
  end

  if event == "PLAYER_REGEN_DISABLED" then
    ns.TankTracker.OnCombatStart()
    return
  end

  if event == "PLAYER_REGEN_ENABLED" then
    ns.TankTracker.OnCombatEnd(GetTime(), ns.db)
    ns.CheckLowMana()
    ns.Evaluate()
    if C_Timer and C_Timer.After then
      C_Timer.After(0.6, function()
        if ns.TankTracker.RefreshLatestFromDamageMeter() then
          ns.Evaluate()
        end
      end)
    end
    return
  end

  if event == "UNIT_SPELLCAST_SUCCEEDED" then
    if ns.Data.IsGroupUnit(arg1) and ns.TankTracker.OnUnitSpellcastSucceeded(arg1, arg3) then
      ns.Evaluate()
    end
    return
  end

  if event == "UNIT_AURA" then
    if ns.Data.IsGroupUnit(arg1) and ns.TankTracker.OnUnitAura(arg1) then
      ns.Evaluate()
    end
    return
  end

  if event == "INSPECT_READY" then
    if ns.Inspect.OnInspectReady(arg1, ns.TankTracker.GetGroupUnits()) then
      ns.Evaluate()
    end
    return
  end

  if event == "DAMAGE_METER_COMBAT_SESSION_UPDATED" or event == "DAMAGE_METER_CURRENT_SESSION_UPDATED" then
    if ns.TankTracker.RefreshLatestFromDamageMeter() then
      ns.Evaluate()
    end
    return
  end

  if event == "GROUP_ROSTER_UPDATE" or event == "PLAYER_ENTERING_WORLD" then
    if not (IsInGroup and ns.Data.SafeBool(IsInGroup())) and not (IsInRaid and ns.Data.SafeBool(IsInRaid())) then
      manaWarned = false
      ns.TankTracker.ClearGroupState()
    end
    ns.Evaluate()
    return
  end
end)

-- Slash commands: /healeralert and /ha
SLASH_HEALERALERT1 = "/healeralert"
SLASH_HEALERALERT2 = "/ha"

SlashCmdList.HEALERALERT = function(msg)
  local trimmed = strtrim(msg or "")
  local cmd, rest = trimmed:match("^(%S+)%s*(.*)$")
  cmd = strlower(cmd or "")
  rest = strtrim(rest or "")

  if cmd == "test" or cmd == "preview" then
    ns.ToggleTest()
  elseif cmd == "stop" then
    ns.StopTest()
  elseif cmd == "status" then
    ns.PrintStatus()
  elseif cmd == "tank" and rest ~= "" then
    ns.TankTracker.SetManualTank(rest, true)
    ns.Evaluate()
    print("|cff47d1ffHealerAlert:|r Marked " .. ns.Data.StripRealm(rest) .. " as tank.")
  elseif (cmd == "untank" or cmd == "ignore") and rest ~= "" then
    ns.TankTracker.SetManualTank(rest, false)
    ns.Evaluate()
    print("|cff47d1ffHealerAlert:|r Ignoring " .. ns.Data.StripRealm(rest) .. " as tank.")
  elseif cmd == "resetfights" then
    ns.TankTracker.ResetHistory()
    ns.Evaluate()
    print("|cff47d1ffHealerAlert:|r Cleared fight usage history.")
  elseif cmd == "lock" then
    if ns.db then
      ns.db.locked = not ns.db.locked
      print("|cff47d1ffHealerAlert:|r Icon position " .. (ns.db.locked and "locked." or "unlocked (drag to move)."))
    end
  elseif cmd == "reset" then
    ns.ResetPosition()
    print("|cff47d1ffHealerAlert:|r Icon position reset.")
  elseif cmd == "" or cmd == "options" or cmd == "config" then
    if ns.OpenOptions then
      ns.OpenOptions()
    end
  else
    print("|cff47d1ffHealerAlert:|r /ha [status | test | tank <name> | ignore <name> | resetfights | lock | reset | options]")
  end
end
