local _, ns = ...

local Durability = {}

local function isSecret(value)
  return issecretvalue ~= nil and issecretvalue(value)
end

local function safeNumber(value)
  if value == nil or isSecret(value) or type(value) ~= "number" or value ~= value then
    return nil
  end
  return value
end

-- Scans equipped gear slots and returns { lowestPct, lowestSlot, avgPct, brokenCount, hasGear }.
function Durability.Scan()
  if not GetInventoryItemDurability then
    return { lowestPct = 100, lowestSlot = nil, avgPct = 100, brokenCount = 0, hasGear = false }
  end

  local lowestPct = 100
  local lowestSlot = nil
  local totalCur, totalMax = 0, 0
  local brokenCount = 0
  local hasGear = false

  for _, slot in ipairs(ns.Data.EQUIP_SLOTS) do
    local cur, mx = GetInventoryItemDurability(slot.id)
    cur = safeNumber(cur)
    mx = safeNumber(mx)
    if cur and mx and mx > 0 then
      hasGear = true
      totalCur = totalCur + cur
      totalMax = totalMax + mx
      local pct = math.floor((cur / mx) * 100 + 0.5)
      if cur == 0 then
        brokenCount = brokenCount + 1
      end
      if pct < lowestPct then
        lowestPct = pct
        lowestSlot = slot.name
      end
    end
  end

  local avgPct = totalMax > 0 and math.floor((totalCur / totalMax) * 100 + 0.5) or 100
  return {
    lowestPct = lowestPct,
    lowestSlot = lowestSlot,
    avgPct = avgPct,
    brokenCount = brokenCount,
    hasGear = hasGear,
  }
end

ns.Durability = Durability
