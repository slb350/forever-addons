local _, ns = ...

local GearSet = {}
ns.GearSet = GearSet

local ALL_EQUIP_SLOTS = { 1, 2, 3, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18 }

local bagCache = nil -- { [equipLoc] = { { link=..., bag=..., slot=... }, ... } }
local itemLinkByIDCache = nil -- { [itemID] = itemLink }

local function isSecret(v)
  return issecretvalue ~= nil and issecretvalue(v)
end

local function safeString(v)
  if v == nil or isSecret(v) or type(v) ~= "string" then
    return nil
  end
  return v
end

local function safeNumber(v)
  if v == nil or isSecret(v) or type(v) ~= "number" then
    return nil
  end
  return v
end

function GearSet.Invalidate()
  bagCache = nil
  itemLinkByIDCache = nil
end

local function scanOwnedInventory()
  if bagCache then
    return bagCache, itemLinkByIDCache
  end

  bagCache = {}
  itemLinkByIDCache = {}

  local function indexLink(link, sourceTag, slotID, bagID, bagSlot)
    link = safeString(link)
    if not link then
      return
    end
    local itemID, equipLoc
    if C_Item and C_Item.GetItemInfoInstant then
      local id, _, _, loc = C_Item.GetItemInfoInstant(link)
      itemID = safeNumber(id)
      equipLoc = safeString(loc)
    end
    if itemID and not itemLinkByIDCache[itemID] then
      itemLinkByIDCache[itemID] = link
    end
    if not equipLoc or equipLoc == "" or equipLoc == "INVTYPE_NON_EQUIP_IGNORE" or equipLoc == "INVTYPE_BAG" or equipLoc == "INVTYPE_TABARD" or equipLoc == "INVTYPE_BODY" then
      return
    end
    bagCache[equipLoc] = bagCache[equipLoc] or {}
    local list = bagCache[equipLoc]
    list[#list + 1] = {
      link = link,
      source = sourceTag,
      slotID = slotID,
      bagID = bagID,
      bagSlot = bagSlot,
    }
  end

  if GetInventoryItemLink then
    for _, slotID in ipairs(ALL_EQUIP_SLOTS) do
      indexLink(GetInventoryItemLink("player", slotID), "equipped", slotID, nil, nil)
    end
  end

  if C_Container and C_Container.GetContainerNumSlots and C_Container.GetContainerItemLink then
    for bag = 0, 4 do
      local numSlots = safeNumber(C_Container.GetContainerNumSlots(bag)) or 0
      for slot = 1, numSlots do
        local link = C_Container.GetContainerItemLink(bag, slot)
        if link then
          indexLink(link, "bag", nil, bag, slot)
        end
      end
    end
  end

  return bagCache, itemLinkByIDCache
end

-- Snapshots the player's currently equipped slots into UpgradeCharDB.savedSets[specKey].
function GearSet.SaveSnapshot(specKey)
  if not (ns.charDb and specKey) then
    return 0
  end
  ns.charDb.savedSets = ns.charDb.savedSets or {}
  local snap = {}
  local count = 0
  if GetInventoryItemLink then
    for _, slotID in ipairs(ALL_EQUIP_SLOTS) do
      local link = safeString(GetInventoryItemLink("player", slotID))
      if link then
        snap[slotID] = link
        count = count + 1
      end
    end
  end
  ns.charDb.savedSets[specKey] = snap
  return count
end

function GearSet.ClearSnapshot(specKey)
  if not (ns.charDb and ns.charDb.savedSets and specKey) then
    return false
  end
  if ns.charDb.savedSets[specKey] then
    ns.charDb.savedSets[specKey] = nil
    return true
  end
  return false
end

function GearSet.GetSnapshot(specKey)
  if not (ns.charDb and ns.charDb.savedSets and specKey) then
    return nil
  end
  local snap = ns.charDb.savedSets[specKey]
  if type(snap) ~= "table" then
    return nil
  end
  local count = 0
  for _ in pairs(snap) do
    count = count + 1
  end
  if count == 0 then
    return nil
  end
  return snap, count
end

-- Lists Blizzard Equipment Manager sets if available on Forever.
function GearSet.GetBlizzardSets()
  local sets = {}
  if not (C_EquipmentSet and C_EquipmentSet.GetEquipmentSetIDs and C_EquipmentSet.GetEquipmentSetInfo) then
    return sets
  end
  local ids = C_EquipmentSet.GetEquipmentSetIDs()
  if type(ids) ~= "table" then
    return sets
  end
  for _, setID in ipairs(ids) do
    local name, icon = C_EquipmentSet.GetEquipmentSetInfo(setID)
    name = safeString(name)
    if name then
      sets[#sets + 1] = { id = setID, name = name, icon = icon }
    end
  end
  return sets
end

function GearSet.GetBlizzardSetSlotLink(setID, slotID)
  if not (C_EquipmentSet and C_EquipmentSet.GetItemIDs) then
    return nil
  end
  local itemIDs = C_EquipmentSet.GetItemIDs(setID)
  if type(itemIDs) ~= "table" then
    return nil
  end
  local itemID = safeNumber(itemIDs[slotID])
  if not itemID or itemID <= 0 then
    return nil
  end
  local _, linkByID = scanOwnedInventory()
  if linkByID and linkByID[itemID] then
    return linkByID[itemID]
  end
  if C_Item and C_Item.GetItemInfo then
    local _, link = C_Item.GetItemInfo(itemID)
    return safeString(link)
  end
  return nil
end

-- Resolves the effective comparison mode & label for the active specState.
-- Returns: kind ("equipped" | "owned" | "saved" | "eqset"), tagLabel, extraID
function GearSet.ResolveBaseline(specState)
  local specKey = specState and specState.spec and specState.spec.key or nil
  local pref = (ns.charDb and ns.charDb.compareSource) or "smart"

  if pref == "equipped" then
    return "equipped", nil, nil
  end
  if pref == "owned" then
    return "owned", ns.L.SRC_BAGS_SHORT, nil
  end
  if pref == "saved" then
    if GearSet.GetSnapshot(specKey) then
      return "saved", ns.L.SRC_SAVED_SHORT, specKey
    end
    return "owned", ns.L.SRC_BAGS_SHORT, nil
  end

  local eqSetID = pref:match("^eqset:(%d+)$")
  if eqSetID then
    local numID = tonumber(eqSetID)
    if numID and C_EquipmentSet and C_EquipmentSet.GetEquipmentSetInfo then
      local name = safeString(C_EquipmentSet.GetEquipmentSetInfo(numID))
      if name then
        return "eqset", name, numID
      end
    end
    return "equipped", nil, nil
  end

  -- "smart" mode:
  -- When on Auto (matching active talents), compare against Equipped gear.
  -- When manually viewing an off-spec, use Saved snapshot if present, else Best Owned (Equipped + Bags).
  local isManualSpec = (specState and specState.source == "override")
  if not isManualSpec then
    return "equipped", nil, nil
  end

  if GearSet.GetSnapshot(specKey) then
    return "saved", ns.L.SRC_SAVED_SHORT, specKey
  end
  return "owned", ns.L.SRC_BAGS_SHORT, nil
end

-- Returns an itemLink for a specific equipment slot under "equipped", "saved", or "eqset".
function GearSet.GetSlotLink(kind, extraID, slotID)
  if kind == "saved" then
    local snap = GearSet.GetSnapshot(extraID)
    return snap and snap[slotID] or nil
  elseif kind == "eqset" then
    return GearSet.GetBlizzardSetSlotLink(extraID, slotID)
  end
  return GetInventoryItemLink and safeString(GetInventoryItemLink("player", slotID)) or nil
end

-- EquipLoc groups considered equivalent when searching owned gear (bags + equipped) for a slot.
local OWNED_LOC_GROUPS = {
  INVTYPE_CHEST = { "INVTYPE_CHEST", "INVTYPE_ROBE" },
  INVTYPE_ROBE = { "INVTYPE_CHEST", "INVTYPE_ROBE" },
  INVTYPE_RANGED = { "INVTYPE_RANGED", "INVTYPE_RANGEDRIGHT", "INVTYPE_THROWN", "INVTYPE_RELIC" },
  INVTYPE_RANGEDRIGHT = { "INVTYPE_RANGED", "INVTYPE_RANGEDRIGHT", "INVTYPE_THROWN", "INVTYPE_RELIC" },
  INVTYPE_THROWN = { "INVTYPE_RANGED", "INVTYPE_RANGEDRIGHT", "INVTYPE_THROWN", "INVTYPE_RELIC" },
  INVTYPE_RELIC = { "INVTYPE_RANGED", "INVTYPE_RANGEDRIGHT", "INVTYPE_THROWN", "INVTYPE_RELIC" },
  INVTYPE_SHIELD = { "INVTYPE_SHIELD", "INVTYPE_HOLDABLE", "INVTYPE_WEAPONOFFHAND" },
  INVTYPE_HOLDABLE = { "INVTYPE_SHIELD", "INVTYPE_HOLDABLE", "INVTYPE_WEAPONOFFHAND" },
  INVTYPE_WEAPONOFFHAND = { "INVTYPE_SHIELD", "INVTYPE_HOLDABLE", "INVTYPE_WEAPONOFFHAND", "INVTYPE_WEAPON" },
  INVTYPE_WEAPONMAINHAND = { "INVTYPE_WEAPONMAINHAND", "INVTYPE_WEAPON" },
  INVTYPE_WEAPON = { "INVTYPE_WEAPON", "INVTYPE_WEAPONMAINHAND" },
}

-- Returns all owned candidate entries (equipped + bags) matching equipLoc(s).
function GearSet.GetOwnedCandidates(equipLoc)
  local byLoc = scanOwnedInventory()
  local locs = OWNED_LOC_GROUPS[equipLoc] or { equipLoc }
  local out = {}
  for _, loc in ipairs(locs) do
    local list = byLoc[loc]
    if list then
      for i = 1, #list do
        out[#out + 1] = list[i]
      end
    end
  end
  return out
end

-- Finds the best owned (equipped + bags) parsed items for a slot/equipLoc under a spec.
-- Returns ranked list of { item = parsedItem, score = number, source = "equipped"|"bag", link = string }
-- sorted descending by score.
function GearSet.RankOwnedForEquipLoc(equipLoc, spec, classFile, level, effWeights, ignoreEnchants, slotRole)
  local candidates = GearSet.GetOwnedCandidates(equipLoc)
  local ranked = {}

  for _, entry in ipairs(candidates) do
    local parsed = ns.Parser.ParseItem(entry.link, nil, ignoreEnchants)
    if parsed then
      local usable = ns.Scorer.CheckUsability(parsed, classFile, level)
      if usable then
        local sc = ns.Scorer.ScoreItem(parsed, spec, effWeights, slotRole)
        ranked[#ranked + 1] = {
          item = parsed,
          score = sc,
          source = entry.source,
          link = entry.link,
          slotID = entry.slotID,
          bagID = entry.bagID,
          bagSlot = entry.bagSlot,
        }
      end
    end
  end

  table.sort(ranked, function(a, b)
    if a.score ~= b.score then
      return a.score > b.score
    end
    return (a.source == "equipped" and b.source ~= "equipped")
  end)

  return ranked
end
