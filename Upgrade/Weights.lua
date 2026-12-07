local _, ns = ...

local Weights = {}
ns.Weights = Weights

-- Canonical WoW Forever stat keys:
-- Primary: STR, AGI, STA, INT, SPI
-- Power: AP, RAP, FERAL_AP, SP, HEAL, FIRE_SP, FROST_SP, ARCANE_SP, SHADOW_SP, NATURE_SP, HOLY_SP
-- Percent secondaries (1.0 = 1%): HIT, CRIT, HASTE, EXPERTISE, DODGE, PARRY, BLOCK
-- Other: DEFENSE, BLOCK_VALUE, ARMOR, EXTRA_ARMOR, MP5, HP5, SPELL_PEN, ARMOR_PEN, DPS, RANGED_DPS, SPEED

Weights.STAT_LABELS = {
  STR = "Str", AGI = "Agi", STA = "Sta", INT = "Int", SPI = "Spi",
  AP = "AP", RAP = "RAP", FERAL_AP = "Feral AP", SP = "SP", HEAL = "Heal",
  FIRE_SP = "Fire SP", FROST_SP = "Frost SP", ARCANE_SP = "Arcane SP",
  SHADOW_SP = "Shadow SP", NATURE_SP = "Nature SP", HOLY_SP = "Holy SP",
  HIT = "% Hit", CRIT = "% Crit", HASTE = "% Haste", EXPERTISE = "% Exp",
  DODGE = "% Dodge", PARRY = "% Parry", BLOCK = "% Block",
  DEFENSE = "Def", BLOCK_VALUE = "Block Val", ARMOR = "Armor", EXTRA_ARMOR = "Bonus Armor",
  MP5 = "MP5", HP5 = "HP5", SPELL_PEN = "Spell Pen", ARMOR_PEN = "Armor Pen",
  DPS = "DPS", RANGED_DPS = "Ranged DPS", SPEED = "Speed",
}

-- Level-60 Forever hidden rating -> 1% conversion denominators (used only if tooltip % absent).
Weights.RATING_PER_PERCENT = {
  HIT = 10, HASTE = 10, EXPERTISE = 10, CRIT = 14,
  DODGE = 12, PARRY = 15, BLOCK = 5, DEFENSE = 1.5,
}

-- Armor subclasses (Enum.ItemArmorSubclass): 1=Cloth, 2=Leather, 3=Mail, 4=Plate, 6=Shield, 7=Libram, 8=Idol, 9=Totem
-- Weapon subclasses (Enum.ItemWeaponSubclass):
-- 0=Axe1H, 1=Axe2H, 2=Bow, 3=Gun, 4=Mace1H, 5=Mace2H, 6=Polearm, 7=Sword1H, 8=Sword2H,
-- 10=Staff, 13=Fist, 15=Dagger, 16=Thrown, 18=Crossbow, 19=Wand
Weights.CLASS_PROFICIENCY = {
  WARRIOR = {
    maxArmor = 4, pre40Armor = 3, shield = true, dualWield = true,
    weapons = { [0]=true, [1]=true, [2]=true, [3]=true, [4]=true, [5]=true, [6]=true, [7]=true, [8]=true, [10]=true, [13]=true, [15]=true, [16]=true, [18]=true },
  },
  PALADIN = {
    maxArmor = 4, pre40Armor = 3, shield = true, relic = 7, dualWield = false,
    weapons = { [0]=true, [1]=true, [4]=true, [5]=true, [6]=true, [7]=true, [8]=true },
  },
  HUNTER = {
    maxArmor = 3, pre40Armor = 2, shield = false, dualWield = true,
    weapons = { [0]=true, [1]=true, [2]=true, [3]=true, [6]=true, [7]=true, [8]=true, [10]=true, [13]=true, [15]=true, [16]=true, [18]=true },
  },
  ROGUE = {
    maxArmor = 2, pre40Armor = 2, shield = false, dualWield = true,
    weapons = { [2]=true, [3]=true, [4]=true, [7]=true, [13]=true, [15]=true, [16]=true, [18]=true },
  },
  PRIEST = {
    maxArmor = 1, pre40Armor = 1, shield = false, dualWield = false,
    weapons = { [4]=true, [10]=true, [15]=true, [19]=true },
  },
  SHAMAN = {
    maxArmor = 3, pre40Armor = 2, shield = true, relic = 9, dualWield = true,
    weapons = { [0]=true, [1]=true, [4]=true, [5]=true, [10]=true, [13]=true, [15]=true },
  },
  MAGE = {
    maxArmor = 1, pre40Armor = 1, shield = false, dualWield = false,
    weapons = { [7]=true, [10]=true, [15]=true, [19]=true },
  },
  WARLOCK = {
    maxArmor = 1, pre40Armor = 1, shield = false, dualWield = false,
    weapons = { [7]=true, [10]=true, [15]=true, [19]=true },
  },
  DRUID = {
    maxArmor = 2, pre40Armor = 2, shield = false, relic = 8, dualWield = false,
    weapons = { [4]=true, [5]=true, [6]=true, [10]=true, [13]=true, [15]=true },
  },
}

-- Default spec when character has 0 talent points (levels 1-9 or freshly reset).
Weights.DEFAULT_SPEC = {
  WARRIOR = "arms", PALADIN = "retribution", HUNTER = "beastmastery",
  ROGUE = "combat", PRIEST = "shadow", SHAMAN = "enhancement",
  MAGE = "frost", WARLOCK = "affliction", DRUID = "feral_cat",
}

-- Leveling overlays applied on top of raid weights when level < 60 (or Leveling mode).
local LEVELING_ROLE_MODS = {
  melee = { STA = 1.15, SPI = 0.25, ARMOR = 0.04, HP5 = 0.6, HIT_MULT = 0.45, EXPERTISE_MULT = 0.45, DPS_MULT = 1.15 },
  ranged = { STA = 0.9, INT = 0.45, SPI = 0.3, ARMOR = 0.02, HIT_MULT = 0.45, RANGED_DPS_MULT = 1.2 },
  caster = { STA = 0.85, INT = 0.95, SPI = 0.75, MP5 = 1.1, ARMOR = 0.015, HIT_MULT = 0.35 },
  healer = { STA = 0.85, INT = 1.0, SPI = 0.9, SP = 0.85, HEAL = 1.0, MP5 = 1.5, HIT_MULT = 0.25 },
  tank = { STA = 2.6, ARMOR = 0.14, EXTRA_ARMOR = 0.22, STR = 1.4, AGI = 1.1, HIT_MULT = 0.55, EXPERTISE_MULT = 0.55, DEFENSE_MULT = 0.6 },
}

-- All WoW Forever specs by class (normalized around 1.0 = 1 AP / 1 SP / 1 Heal).
Weights.SPECS = {
  WARRIOR = {
    arms = {
      key = "arms", label = "Arms", tree = 1, role = "melee", hitCap = 8, expertiseCap = 6.5, prefersSlowMH = true,
      weights = { DPS = 7.5, SPEED = 4.0, HIT = 26, EXPERTISE = 22, CRIT = 21, HASTE = 13, STR = 2.35, AGI = 1.25, AP = 1.0, ARMOR_PEN = 1.2, STA = 0.35, ARMOR = 0.01 },
    },
    fury = {
      key = "fury", label = "Fury", tree = 2, role = "melee", dualWield = true, ohDpsMult = 0.55, hitCap = 8, expertiseCap = 6.5,
      weights = { DPS = 7.2, SPEED = 2.0, HIT = 28, EXPERTISE = 23, CRIT = 22, HASTE = 15, STR = 2.3, AGI = 1.35, AP = 1.0, ARMOR_PEN = 1.25, STA = 0.3, ARMOR = 0.01 },
    },
    protection = {
      key = "protection", label = "Protection", tree = 3, role = "tank", usesShield = true, hitCap = 8, expertiseCap = 6.5,
      weights = { DPS = 3.2, STA = 2.6, DEFENSE = 2.5, ARMOR = 0.12, EXTRA_ARMOR = 0.22, DODGE = 16, PARRY = 15, BLOCK = 10, BLOCK_VALUE = 0.9, HIT = 20, EXPERTISE = 18, STR = 1.4, AGI = 1.45, AP = 0.55, CRIT = 9, HASTE = 6 },
    },
  },

  PALADIN = {
    holy = {
      key = "holy", label = "Holy", tree = 1, role = "healer", usesShield = true,
      weights = { HEAL = 1.0, SP = 0.95, HOLY_SP = 0.95, INT = 0.85, CRIT = 14, HASTE = 11, MP5 = 1.75, SPI = 0.45, STA = 0.35, ARMOR = 0.01 },
    },
    protection = {
      key = "protection", label = "Protection", tree = 2, role = "tank", usesShield = true, hitCap = 8, expertiseCap = 6.5,
      weights = { DPS = 2.4, STA = 2.6, DEFENSE = 2.4, ARMOR = 0.12, EXTRA_ARMOR = 0.22, DODGE = 15, PARRY = 14, BLOCK = 11, BLOCK_VALUE = 0.95, SP = 1.35, HOLY_SP = 1.2, HEAL = 0.45, HIT = 18, EXPERTISE = 15, STR = 1.05, AGI = 1.1, INT = 0.5, MP5 = 0.8, CRIT = 8 },
    },
    retribution = {
      key = "retribution", label = "Retribution", tree = 3, role = "melee", hitCap = 8, expertiseCap = 6.5, prefersSlowMH = true,
      weights = { DPS = 7.0, SPEED = 4.5, HIT = 26, EXPERTISE = 21, CRIT = 20, HASTE = 14, STR = 2.3, AGI = 1.2, AP = 1.0, SP = 0.65, HOLY_SP = 0.55, HEAL = 0.2, INT = 0.35, MP5 = 0.35, STA = 0.35, ARMOR = 0.01 },
    },
  },

  HUNTER = {
    beastmastery = {
      key = "beastmastery", label = "Beast Mastery", tree = 1, role = "ranged", hitCap = 8,
      weights = { RANGED_DPS = 6.5, DPS = 0.6, HIT = 26, CRIT = 20, HASTE = 15, AGI = 2.35, RAP = 1.0, AP = 0.9, INT = 0.4, MP5 = 0.4, STA = 0.3, ARMOR = 0.005 },
    },
    marksmanship = {
      key = "marksmanship", label = "Marksmanship", tree = 2, role = "ranged", hitCap = 8,
      weights = { RANGED_DPS = 7.2, DPS = 0.5, HIT = 27, CRIT = 22, HASTE = 14, AGI = 2.45, RAP = 1.05, AP = 0.95, ARMOR_PEN = 1.1, INT = 0.4, MP5 = 0.35, STA = 0.25 },
    },
    survival = {
      key = "survival", label = "Survival", tree = 3, role = "ranged", hitCap = 8,
      weights = { RANGED_DPS = 6.6, DPS = 1.2, HIT = 26, CRIT = 21, HASTE = 14, AGI = 2.6, RAP = 1.0, AP = 0.95, INT = 0.35, STA = 0.45, MP5 = 0.35 },
    },
  },

  ROGUE = {
    assassination = {
      key = "assassination", label = "Assassination", tree = 1, role = "melee", dualWield = true, ohDpsMult = 0.5, hitCap = 8, expertiseCap = 6.5,
      weights = { DPS = 6.8, HIT = 27, EXPERTISE = 22, CRIT = 21, HASTE = 16, AGI = 2.15, STR = 1.05, AP = 1.0, ARMOR_PEN = 1.1, STA = 0.25 },
    },
    combat = {
      key = "combat", label = "Combat", tree = 2, role = "melee", dualWield = true, ohDpsMult = 0.55, prefersSlowMH = true, hitCap = 8, expertiseCap = 6.5,
      weights = { DPS = 7.4, SPEED = 2.5, HIT = 28, EXPERTISE = 24, CRIT = 20, HASTE = 16, AGI = 2.1, STR = 1.1, AP = 1.0, ARMOR_PEN = 1.25, STA = 0.25 },
    },
    subtlety = {
      key = "subtlety", label = "Subtlety", tree = 3, role = "melee", dualWield = true, ohDpsMult = 0.45, hitCap = 8, expertiseCap = 6.5,
      weights = { DPS = 7.0, SPEED = 2.0, HIT = 26, EXPERTISE = 21, CRIT = 21, HASTE = 14, AGI = 2.3, STR = 1.05, AP = 1.0, STA = 0.35 },
    },
  },

  PRIEST = {
    discipline = {
      key = "discipline", label = "Discipline", tree = 1, role = "healer",
      weights = { HEAL = 1.0, SP = 0.95, HOLY_SP = 0.5, INT = 0.75, SPI = 0.7, MP5 = 1.7, CRIT = 11, HASTE = 11, STA = 0.35 },
    },
    holy = {
      key = "holy", label = "Holy", tree = 2, role = "healer",
      weights = { HEAL = 1.05, SP = 0.95, HOLY_SP = 0.45, INT = 0.7, SPI = 0.85, MP5 = 1.75, CRIT = 11, HASTE = 11, STA = 0.35 },
    },
    shadow = {
      key = "shadow", label = "Shadow", tree = 3, role = "caster", hitCap = 17,
      weights = { SP = 1.0, SHADOW_SP = 1.0, HEAL = 0.33, HIT = 14, CRIT = 9.5, HASTE = 9.0, SPELL_PEN = 0.25, INT = 0.4, SPI = 0.35, MP5 = 0.65, STA = 0.3 },
    },
  },

  SHAMAN = {
    elemental = {
      key = "elemental", label = "Elemental", tree = 1, role = "caster", usesShield = true, hitCap = 17,
      weights = { SP = 1.0, NATURE_SP = 0.85, FIRE_SP = 0.25, HEAL = 0.33, HIT = 14.5, CRIT = 11.5, HASTE = 9.5, SPELL_PEN = 0.25, INT = 0.45, MP5 = 0.65, SPI = 0.15, STA = 0.3 },
    },
    enhancement = {
      key = "enhancement", label = "Enhancement", tree = 2, role = "melee", dualWield = true, ohDpsMult = 0.55, prefersSlowMH = true, hitCap = 8, expertiseCap = 6.5,
      weights = { DPS = 6.8, SPEED = 3.0, HIT = 26, EXPERTISE = 21, CRIT = 19, HASTE = 14, STR = 2.0, AGI = 1.85, AP = 1.0, SP = 0.6, NATURE_SP = 0.35, HEAL = 0.2, INT = 0.35, MP5 = 0.35, STA = 0.35 },
    },
    restoration = {
      key = "restoration", label = "Restoration", tree = 3, role = "healer", usesShield = true,
      weights = { HEAL = 1.05, SP = 0.95, INT = 0.75, MP5 = 1.9, CRIT = 11, HASTE = 11.5, SPI = 0.35, STA = 0.35 },
    },
  },

  MAGE = {
    arcane = {
      key = "arcane", label = "Arcane", tree = 1, role = "caster", hitCap = 17,
      weights = { SP = 1.0, ARCANE_SP = 0.95, HEAL = 0.33, HIT = 14, CRIT = 10.5, HASTE = 10, SPELL_PEN = 0.25, INT = 0.6, MP5 = 0.7, SPI = 0.25, STA = 0.25 },
    },
    fire = {
      key = "fire", label = "Fire", tree = 2, role = "caster", hitCap = 17,
      weights = { SP = 1.0, FIRE_SP = 1.0, HEAL = 0.33, HIT = 14.5, CRIT = 12, HASTE = 9.5, SPELL_PEN = 0.25, INT = 0.45, MP5 = 0.45, SPI = 0.2, STA = 0.25 },
    },
    frost = {
      key = "frost", label = "Frost", tree = 3, role = "caster", hitCap = 17,
      weights = { SP = 1.0, FROST_SP = 1.0, HEAL = 0.33, HIT = 14.5, CRIT = 10, HASTE = 10, SPELL_PEN = 0.25, INT = 0.45, MP5 = 0.45, SPI = 0.2, STA = 0.25 },
    },
  },

  WARLOCK = {
    affliction = {
      key = "affliction", label = "Affliction", tree = 1, role = "caster", hitCap = 17,
      weights = { SP = 1.0, SHADOW_SP = 0.95, HEAL = 0.33, HIT = 14, CRIT = 9.5, HASTE = 10, SPELL_PEN = 0.25, INT = 0.35, STA = 0.4, SPI = 0.25, MP5 = 0.35 },
    },
    demonology = {
      key = "demonology", label = "Demonology", tree = 2, role = "caster", hitCap = 17,
      weights = { SP = 1.0, SHADOW_SP = 0.7, FIRE_SP = 0.45, HEAL = 0.33, HIT = 14.5, CRIT = 10, HASTE = 9.5, SPELL_PEN = 0.25, INT = 0.4, STA = 0.5, SPI = 0.25, MP5 = 0.35 },
    },
    destruction = {
      key = "destruction", label = "Destruction", tree = 3, role = "caster", hitCap = 17,
      weights = { SP = 1.0, FIRE_SP = 0.85, SHADOW_SP = 0.65, HEAL = 0.33, HIT = 14.5, CRIT = 11.5, HASTE = 9.5, SPELL_PEN = 0.25, INT = 0.4, STA = 0.35, SPI = 0.2, MP5 = 0.35 },
    },
  },

  DRUID = {
    balance = {
      key = "balance", label = "Balance", tree = 1, role = "caster", hitCap = 17,
      weights = { SP = 1.0, ARCANE_SP = 0.55, NATURE_SP = 0.55, HEAL = 0.33, HIT = 14.5, CRIT = 11.5, HASTE = 9.5, SPELL_PEN = 0.25, INT = 0.5, MP5 = 0.7, SPI = 0.25, STA = 0.3 },
    },
    feral_cat = {
      key = "feral_cat", label = "Feral (Cat)", tree = 2, role = "melee", hitCap = 8, expertiseCap = 6.5,
      weights = { DPS = 6.2, FERAL_AP = 1.0, HIT = 26, EXPERTISE = 22, CRIT = 20, HASTE = 13, STR = 2.25, AGI = 2.15, AP = 1.0, ARMOR_PEN = 1.1, STA = 0.35 },
    },
    feral_bear = {
      key = "feral_bear", label = "Feral (Bear)", tree = 2, role = "tank", hitCap = 8, expertiseCap = 6.5,
      weights = { DPS = 3.8, FERAL_AP = 0.6, STA = 2.9, ARMOR = 0.16, EXTRA_ARMOR = 0.32, AGI = 2.1, DODGE = 18, DEFENSE = 2.0, HIT = 19, EXPERTISE = 17, STR = 1.3, AP = 0.55, CRIT = 9, HASTE = 6 },
    },
    restoration = {
      key = "restoration", label = "Restoration", tree = 3, role = "healer",
      weights = { HEAL = 1.05, SP = 0.95, INT = 0.7, SPI = 0.85, MP5 = 1.75, CRIT = 10, HASTE = 11.5, STA = 0.35 },
    },
  },
}

function Weights.GetClassSpecs(classFile)
  local map = Weights.SPECS[classFile]
  if not map then
    return {}
  end
  local list = {}
  for _, spec in pairs(map) do
    list[#list + 1] = spec
  end
  table.sort(list, function(a, b)
    if a.tree ~= b.tree then
      return a.tree < b.tree
    end
    return a.key < b.key
  end)
  return list
end

function Weights.GetSpec(classFile, specKey)
  local map = Weights.SPECS[classFile]
  if not map then
    return nil
  end
  if specKey and map[specKey] then
    return map[specKey]
  end
  local defaultKey = Weights.DEFAULT_SPEC[classFile]
  return defaultKey and map[defaultKey] or nil
end

function Weights.GetEffectiveWeights(spec, mode, liveCaps, respectCaps)
  if not spec or not spec.weights then
    return {}
  end

  local out = {}
  for k, v in pairs(spec.weights) do
    out[k] = v
  end

  if mode == "leveling" then
    local mods = LEVELING_ROLE_MODS[spec.role]
    if mods then
      for stat, val in pairs(mods) do
        if stat == "HIT_MULT" then
          if out.HIT then out.HIT = out.HIT * val end
        elseif stat == "EXPERTISE_MULT" then
          if out.EXPERTISE then out.EXPERTISE = out.EXPERTISE * val end
        elseif stat == "DEFENSE_MULT" then
          if out.DEFENSE then out.DEFENSE = out.DEFENSE * val end
        elseif stat == "DPS_MULT" then
          if out.DPS then out.DPS = out.DPS * val end
        elseif stat == "RANGED_DPS_MULT" then
          if out.RANGED_DPS then out.RANGED_DPS = out.RANGED_DPS * val end
        else
          out[stat] = math.max(out[stat] or 0, val)
        end
      end
    end
  elseif mode == "raid" and respectCaps and liveCaps then
    if spec.hitCap and out.HIT and liveCaps.hit and liveCaps.hit >= spec.hitCap then
      local mult = spec.dualWield and 0.45 or 0.15
      out.HIT = out.HIT * mult
    end
    if spec.expertiseCap and out.EXPERTISE and liveCaps.expertise and liveCaps.expertise >= spec.expertiseCap then
      local mult = (spec.role == "tank") and 0.55 or 0.15
      out.EXPERTISE = out.EXPERTISE * mult
    end
  end

  return out
end
