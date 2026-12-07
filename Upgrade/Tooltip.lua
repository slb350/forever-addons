local _, ns = ...

local Tooltip = {}
ns.Tooltip = Tooltip

local hooked = false

local COLORS = {
  header = { 0.45, 0.85, 1.00 },
  upgrade = { 0.20, 0.95, 0.35 },
  empty = { 0.20, 0.95, 0.35 },
  sidegrade = { 1.00, 0.82, 0.20 },
  downgrade = { 0.95, 0.38, 0.38 },
  unusable = { 0.62, 0.62, 0.62 },
  unscored = { 0.45, 0.85, 1.00 },
  equipped = { 0.72, 0.72, 0.72 },
  in_set = { 0.45, 0.85, 1.00 },
  best_owned = { 0.35, 0.92, 0.75 },
  detail = { 0.78, 0.78, 0.78 },
}

local function isSecret(v)
  return issecretvalue ~= nil and issecretvalue(v)
end

local function safeString(v)
  if v == nil or isSecret(v) or type(v) ~= "string" then
    return nil
  end
  return v
end

local function isShoppingTooltip(tooltip)
  if not tooltip or not tooltip.GetName then
    return false
  end
  local name = safeString(tooltip:GetName())
  if not name then
    return false
  end
  return name:find("ShoppingTooltip", 1, true) ~= nil
end

local function isCharacterSlotOwner(tooltip)
  if not tooltip or not tooltip.GetOwner then
    return false
  end
  local owner = tooltip:GetOwner()
  if not owner or isSecret(owner) or not owner.GetName then
    return false
  end
  local name = safeString(owner:GetName())
  if not name then
    return false
  end
  return name:match("^Character.+Slot$") ~= nil
end

local function getItemLinkFromTooltip(tooltip, data)
  if tooltip and tooltip.GetItem then
    local _, link = tooltip:GetItem()
    link = safeString(link)
    if link then
      return link
    end
  end
  if data and not isSecret(data) then
    local link = safeString(data.hyperlink)
    if link then
      return link
    end
    if data.id and not isSecret(data.id) and C_Item and C_Item.GetItemInfo then
      local _, infoLink = C_Item.GetItemInfo(data.id)
      infoLink = safeString(infoLink)
      if infoLink then
        return infoLink
      end
    end
  end
  return nil
end

local function formatDeltaItem(entry)
  local label = ns.Weights.STAT_LABELS[entry.key] or entry.key
  local val = entry.diff
  if label:sub(1, 1) == "%" then
    return string.format("%+.1f%s", val, label)
  end
  if math.abs(val - math.floor(val + 0.5)) > 0.05 then
    return string.format("%+.1f %s", val, label)
  end
  return string.format("%+d %s", math.floor(val + (val >= 0 and 0.5 or -0.5)), label)
end

function Tooltip.FormatBreakdown(breakdown)
  if type(breakdown) ~= "table" or #breakdown == 0 then
    return nil
  end
  local parts = {}
  for i = 1, #breakdown do
    parts[i] = formatDeltaItem(breakdown[i])
  end
  return table.concat(parts, ", ")
end

function Tooltip.RenderResult(tooltip, result)
  if not tooltip or not result or not tooltip.AddDoubleLine then
    return false
  end

  local db = ns.db or {}
  local L = ns.L
  local status = result.status

  if status == "unusable" and not db.showUnusable then
    return false
  end
  if status == "downgrade" and db.showDowngrades == false then
    return false
  end
  if status == "equipped" and not db.showScore then
    return false
  end

  local specLabel = result.spec and result.spec.label or ""
  if result.baseTag then
    specLabel = specLabel .. " | " .. result.baseTag
  end
  if result.usableAt40 then
    specLabel = specLabel .. " - " .. L.TIP_UNUSABLE_LEVEL40
  end
  local leftHeader = string.format("%s (%s)", L.ADDON_TITLE, specLabel)

  local rightText = ""
  if status == "upgrade" then
    rightText = string.format(L.TIP_UPGRADE_PCT, result.pctDiff)
  elseif status == "downgrade" then
    rightText = string.format(L.TIP_DOWNGRADE_PCT, result.pctDiff)
  elseif status == "sidegrade" then
    rightText = string.format(L.TIP_SIDEGRADE_PCT, result.pctDiff)
  elseif status == "empty" then
    rightText = L.TIP_EMPTY_SLOT
  elseif status == "equipped" then
    rightText = string.format(L.TIP_SCORE_ONLY, result.score)
  elseif status == "in_set" then
    rightText = L.TIP_IN_SET
  elseif status == "best_owned" then
    if result.equippedScore and result.equippedScore > 0.01 and result.pctDiff > 0.1 then
      rightText = string.format(L.TIP_BEST_OWNED_PCT, result.pctDiff)
    else
      rightText = L.TIP_BEST_OWNED
    end
  elseif status == "unusable" then
    rightText = L.TIP_UNUSABLE
  elseif status == "unscored" then
    rightText = L.TIP_EFFECT_ONLY
  end

  if result.slotNote and (status == "upgrade" or status == "downgrade" or status == "sidegrade" or status == "empty") then
    rightText = rightText .. " " .. string.format(L.TIP_VS_SLOT, result.slotNote)
  end

  if result.hasUnscoredEffect and status ~= "unscored" and status ~= "unusable" then
    rightText = rightText .. L.TIP_EFFECT_SUFFIX
  end

  local hc = COLORS.header
  local rc = COLORS[status] or COLORS.detail
  tooltip:AddLine(" ")
  tooltip:AddDoubleLine(leftHeader, rightText, hc[1], hc[2], hc[3], rc[1], rc[2], rc[3])

  local shiftHeld = (IsShiftKeyDown ~= nil) and IsShiftKeyDown()
  local wantScore = db.showScore and status ~= "equipped" and status ~= "in_set" and status ~= "unusable" and status ~= "unscored"
  local wantBreakdown = (db.shiftBreakdown ~= false) and shiftHeld and status ~= "equipped" and status ~= "in_set" and status ~= "unusable"

  if wantScore or wantBreakdown then
    local scoreText = string.format(L.TIP_SCORE_LINE, result.score, result.equippedScore)
    local deltaText = wantBreakdown and Tooltip.FormatBreakdown(result.breakdown) or nil
    local dc = COLORS.detail
    if deltaText then
      tooltip:AddDoubleLine(scoreText, deltaText, dc[1], dc[2], dc[3], dc[1], dc[2], dc[3])
    elseif wantScore then
      tooltip:AddLine(scoreText, dc[1], dc[2], dc[3])
    end
  end

  return true
end

function Tooltip.OnTooltipItem(tooltip, data)
  if not (ns.db and ns.db.enabled) then
    return
  end
  if not tooltip or isShoppingTooltip(tooltip) then
    return
  end

  local itemLink = getItemLinkFromTooltip(tooltip, data)
  if not itemLink then
    return
  end

  local lines = (data and not isSecret(data) and type(data.lines) == "table") and data.lines or nil
  local isEquipped = isCharacterSlotOwner(tooltip)
  local result = ns.Scorer.Evaluate(itemLink, lines, isEquipped)
  if result then
    Tooltip.RenderResult(tooltip, result)
  end
end

function Tooltip.Init()
  if hooked then
    return
  end
  if TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall and Enum and Enum.TooltipDataType and Enum.TooltipDataType.Item ~= nil then
    TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item, function(tooltip, data)
      Tooltip.OnTooltipItem(tooltip, data)
    end)
    hooked = true
  end
end
