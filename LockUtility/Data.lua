local _, ns = ...

local Data = {}

Data.SOUL_SHARD_ID = 6265
Data.RITUAL_OF_SUMMONING_SPELL = 698

-- Ordered highest rank first so picking the best known spell/item is a simple loop.
Data.SOULSTONE_SPELLS = {
  { spellID = 20757, itemID = 16896, rank = "Major" },
  { spellID = 20756, itemID = 16895, rank = "Greater" },
  { spellID = 20755, itemID = 16893, rank = "Normal" },
  { spellID = 20752, itemID = 16892, rank = "Lesser" },
  { spellID = 693, itemID = 5232, rank = "Minor" },
}

Data.SOULSTONE_ITEMS = {
  { itemID = 16896, rank = "Major" },
  { itemID = 16895, rank = "Greater" },
  { itemID = 16893, rank = "Normal" },
  { itemID = 16892, rank = "Lesser" },
  { itemID = 5232, rank = "Minor" },
}

Data.SOULSTONE_BUFF_IDS = {
  [20707] = true, -- Minor Soulstone Resurrection
  [20762] = true, -- Lesser Soulstone Resurrection
  [20763] = true, -- Soulstone Resurrection
  [20764] = true, -- Greater Soulstone Resurrection
  [20765] = true, -- Major Soulstone Resurrection
}

Data.HEALTHSTONE_SPELLS = {
  { spellID = 11730, rank = "Major" },
  { spellID = 11729, rank = "Greater" },
  { spellID = 5699, rank = "Normal" },
  { spellID = 6202, rank = "Lesser" },
  { spellID = 6201, rank = "Minor" },
}

-- All 15 Forever Healthstone items (base + 2 Improved Healthstone talent variants per rank).
Data.HEALTHSTONE_ITEMS = {
  { itemID = 19013, rank = "Major" },
  { itemID = 19012, rank = "Major" },
  { itemID = 9421, rank = "Major" },
  { itemID = 19011, rank = "Greater" },
  { itemID = 19010, rank = "Greater" },
  { itemID = 5510, rank = "Greater" },
  { itemID = 19009, rank = "Normal" },
  { itemID = 19008, rank = "Normal" },
  { itemID = 5509, rank = "Normal" },
  { itemID = 19007, rank = "Lesser" },
  { itemID = 19006, rank = "Lesser" },
  { itemID = 5511, rank = "Lesser" },
  { itemID = 19005, rank = "Minor" },
  { itemID = 19004, rank = "Minor" },
  { itemID = 5512, rank = "Minor" },
}

Data.SUMMON_PATTERNS = {
  "^%s*123%s*$",
  "^%s*123[%s!%.%?]",
  "[%s]123%s*$",
  "%f[%a]summon%f[%A]",
  "%f[%a]summ%f[%A]",
  "%f[%a]sum%s+pls%f[%A]",
  "%f[%a]sum%s+please%f[%A]",
  "^%s*sum%s*$",
  "^%s*pls%s+sum",
}

function Data.IsSummonRequest(text)
  if type(text) ~= "string" then
    return false
  end
  local lower = strlower(strtrim(text))
  if lower == "" then
    return false
  end
  for _, pat in ipairs(Data.SUMMON_PATTERNS) do
    if lower:find(pat) then
      return true
    end
  end
  return false
end

function Data.StripRealm(name)
  if type(name) ~= "string" then
    return nil
  end
  local short = name:match("^([^%-]+)")
  return short or name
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
