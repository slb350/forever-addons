local _, ns = ...

local Data = {}

Data.MANA_CLASSES = {
  DRUID = true,
  HUNTER = true,
  MAGE = true,
  PALADIN = true,
  PRIEST = true,
  SHAMAN = true,
  WARLOCK = true,
}

local function toSet(list)
  local s = {}
  for _, id in ipairs(list) do
    s[id] = true
  end
  return s
end

-- Verified WoW Forever 1.60.1 buff families (single + group ranks).
Data.BUFF_FAMILIES = {
  {
    key = "motw",
    label = "Mark of the Wild",
    short = "MotW",
    providerClass = "DRUID",
    scope = "all",
    ids = toSet({
      1126, 5232, 5234, 5286, 5287, 6756, 8907, 8908, 9884, 9885,
      16878, 24752, 364163, 1291335, 1310503, 21849, 21850,
    }),
  },
  {
    key = "fort",
    label = "Power Word: Fortitude",
    short = "Fort",
    providerClass = "PRIEST",
    scope = "all",
    ids = toSet({
      1243, 1244, 1245, 2791, 10937, 10938, 10939, 10940,
      13864, 23947, 23948, 21562, 21564, 450086,
    }),
  },
  {
    key = "ai",
    label = "Arcane Intellect",
    short = "AI",
    providerClass = "MAGE",
    scope = "mana",
    ids = toSet({
      1459, 1460, 1461, 10156, 10157, 13326, 16876, 364161, 23028,
    }),
  },
  {
    key = "spirit",
    label = "Divine Spirit",
    short = "Spirit",
    providerClass = "PRIEST",
    scope = "mana",
    ids = toSet({
      14752, 14818, 14819, 16875, 27841, 27681,
    }),
  },
  {
    key = "thorns",
    label = "Thorns (Tank)",
    short = "Thorns",
    providerClass = "DRUID",
    scope = "tank",
    ids = toSet({
      467, 782, 1075, 8914, 9756, 9910, 15438, 16877, 21335, 21337,
      22128, 22351, 22696, 25640, 25777, 438294, 438326,
      1213813, 1213816, 1213834, 1236308, 1291338, 1312955,
    }),
  },
  {
    key = "soulstone",
    label = "Soulstone",
    short = "SS",
    providerClass = "WARLOCK",
    scope = "anyOne",
    ids = toSet({
      20707, 20762, 20763, 20764, 20765,
    }),
  },
  {
    key = "blessing",
    label = "Paladin Blessing",
    short = "Bless",
    providerClass = "PALADIN",
    scope = "all",
    ids = toSet({
      -- Might, Wisdom, Kings, Salvation (single + greater)
      19740, 19834, 19835, 19836, 19837, 19838, 25291, 25782, 25916,
      19742, 19850, 19852, 19853, 19854, 25290, 25894, 25918,
      20217, 1213408, 25898,
      1038, 1912, 25895,
    }),
  },
}

Data.EQUIP_SLOTS = {
  { id = 1, name = "Head" },
  { id = 3, name = "Shoulder" },
  { id = 5, name = "Chest" },
  { id = 6, name = "Waist" },
  { id = 7, name = "Legs" },
  { id = 8, name = "Feet" },
  { id = 9, name = "Wrist" },
  { id = 10, name = "Hands" },
  { id = 16, name = "Main Hand" },
  { id = 17, name = "Off Hand" },
  { id = 18, name = "Ranged" },
}

function Data.StripRealm(name)
  if type(name) ~= "string" then
    return nil
  end
  return name:match("^([^%-]+)") or name
end

function Data.FormatDuration(seconds)
  if type(seconds) ~= "number" or seconds <= 0 then
    return "0s"
  end
  local total = math.ceil(seconds)
  local mins = math.floor(total / 60)
  local secs = total % 60
  if mins > 0 then
    return string.format("%dm %02ds", mins, secs)
  end
  return string.format("%ds", secs)
end

ns.Data = Data
