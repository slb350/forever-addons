local _, ns = ...

local Lockouts = {}

local MAX_PER_HOUR = 5
local WINDOW_SECONDS = 3600

local activeRunInstanceID = nil

local function getWallTime()
  return time and time() or 0
end

local function getStore()
  if not ns.db then
    return {}
  end
  if type(ns.db.lockouts) ~= "table" then
    ns.db.lockouts = {}
  end
  return ns.db.lockouts
end

function Lockouts.Prune(now)
  now = now or getWallTime()
  local list = getStore()
  local kept = {}
  for _, entry in ipairs(list) do
    if type(entry) == "table" and type(entry.enteredAt) == "number" and (now - entry.enteredAt) < WINDOW_SECONDS then
      kept[#kept + 1] = entry
    end
  end
  if ns.db then
    ns.db.lockouts = kept
  end
  return kept
end

function Lockouts.OnResetInstances()
  activeRunInstanceID = nil
end

-- Records a 5-player dungeon entry if it is a new instance run (not re-entering the current active one).
function Lockouts.RecordDungeonEntry(instanceID, instanceName, now)
  if not (ns.db and ns.db.trackLockouts) then
    return false
  end
  if not instanceID or instanceID == 0 then
    return false
  end
  now = now or getWallTime()
  local list = Lockouts.Prune(now)

  if activeRunInstanceID == instanceID then
    return false
  end

  activeRunInstanceID = instanceID
  list[#list + 1] = {
    instanceID = instanceID,
    name = instanceName or "Dungeon",
    enteredAt = now,
  }
  ns.db.lockouts = list
  return true
end

function Lockouts.ClearActiveIfOutside(inDungeon)
  if not inDungeon then
    -- Keep activeRunInstanceID when walking out to vendor/corpse-run; ResetInstances or entering another dungeon starts a new lockout.
    return
  end
end

function Lockouts.GetSummary(now)
  now = now or getWallTime()
  local list = Lockouts.Prune(now)
  local used = #list
  local nextFreeIn = 0
  if used > 0 then
    local oldest = list[1].enteredAt
    for i = 2, used do
      if list[i].enteredAt < oldest then
        oldest = list[i].enteredAt
      end
    end
    nextFreeIn = math.max(0, (oldest + WINDOW_SECONDS) - now)
  end
  return {
    used = used,
    max = MAX_PER_HOUR,
    remaining = math.max(0, MAX_PER_HOUR - used),
    atRisk = used >= (MAX_PER_HOUR - 1),
    locked = used >= MAX_PER_HOUR,
    nextFreeIn = nextFreeIn,
    entries = list,
  }
end

function Lockouts.ClearAll()
  activeRunInstanceID = nil
  if ns.db then
    ns.db.lockouts = {}
  end
end

if hooksecurefunc and _G.ResetInstances then
  hooksecurefunc("ResetInstances", function()
    Lockouts.OnResetInstances()
  end)
end

ns.Lockouts = Lockouts
