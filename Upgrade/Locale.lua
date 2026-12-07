local _, ns = ...

local L = {
  ADDON_TITLE = "Upgrade?",
  PREFIX = "|cff47d1ffUpgrade?:|r ",

  -- Tooltip lines
  TIP_UPGRADE_PCT = "+%.1f%% Upgrade",
  TIP_DOWNGRADE_PCT = "%.1f%% Downgrade",
  TIP_SIDEGRADE_PCT = "Sidegrade (%+.1f%%)",
  TIP_EMPTY_SLOT = "Upgrade (empty slot)",
  TIP_EQUIPPED = "Equipped",
  TIP_UNUSABLE = "Unusable",
  TIP_UNUSABLE_LEVEL40 = "Usable at 40",
  TIP_EFFECT_ONLY = "Proc/Use item - compare manually",
  TIP_EFFECT_SUFFIX = " (+ effect)",
  TIP_SCORE_LINE = "Score %.1f vs %.1f",
  TIP_SCORE_ONLY = "Score %.1f",
  TIP_VS_SLOT = "vs %s",
  TIP_SHIFT_HINT = "Hold Shift for stat breakdown",

  -- Slot labels for multi-slot comparison
  SLOT_RING_1 = "Ring 1",
  SLOT_RING_2 = "Ring 2",
  SLOT_TRINKET_1 = "Trinket 1",
  SLOT_TRINKET_2 = "Trinket 2",
  SLOT_MAIN_HAND = "Main Hand",
  SLOT_OFF_HAND = "Off Hand",
  SLOT_BOTH_HANDS = "MH + OH",
  SLOT_TWO_HAND = "2H Weapon",

  -- Spec labels
  SPEC_AUTO = "Auto (from talents)",
  SPEC_DEFAULT_SUFFIX = " (default)",

  -- Mode labels
  MODE_AUTO = "Auto (Leveling < 60 / Raid at 60)",
  MODE_LEVELING = "Leveling",
  MODE_RAID = "Level 60 Raid",

  -- Options
  OPT_ENABLED = "Enable Upgrade?",
  OPT_ENABLED_TIP = "Add spec-aware upgrade indicators to hovered item tooltips.",
  OPT_SPEC_OVERRIDE = "Spec profile",
  OPT_SPEC_OVERRIDE_TIP = "Auto-detect your spec from active talents, or force a specific WoW Forever spec.",
  OPT_WEIGHT_MODE = "Weight mode",
  OPT_WEIGHT_MODE_TIP = "Choose whether to use Leveling weights, Level 60 Raid weights, or switch automatically at 60.",
  OPT_SHOW_DOWNGRADES = "Show downgrades",
  OPT_SHOW_DOWNGRADES_TIP = "Also display negative percentages when a hovered item scores lower than equipped gear.",
  OPT_SHOW_SCORE = "Always show score numbers",
  OPT_SHOW_SCORE_TIP = "Display numeric item scores even when not holding Shift.",
  OPT_SHIFT_BREAKDOWN = "Show stat breakdown on Shift",
  OPT_SHIFT_BREAKDOWN_TIP = "Hold Shift while hovering an item to see the top stat differences.",
  OPT_SHOW_UNUSABLE = "Show on unusable gear",
  OPT_SHOW_UNUSABLE_TIP = "Show an Unusable note on armor or weapon types your class cannot wear.",
  OPT_RESPECT_CAPS = "Taper Hit/Expertise above cap (60)",
  OPT_RESPECT_CAPS_TIP = "Reduce Hit and Expertise weight at level 60 once your character exceeds raid caps.",
  OPT_IGNORE_ENCHANTS = "Ignore enchants when comparing",
  OPT_IGNORE_ENCHANTS_TIP = "Compare base item stats so enchants on equipped gear do not skew upgrades.",
  OPT_SIDEGRADE_PCT = "Sidegrade threshold",
  OPT_SIDEGRADE_PCT_TIP = "Differences within this percentage are labeled Sidegrade.",

  -- Slash / status output
  MSG_COMBAT_OPTIONS = "Cannot open options during combat. Use /upg status or /upg weights.",
  MSG_OPTIONS_UNAVAILABLE = "Options panel unavailable. Use /upg status, /upg spec <name|auto>, or /upg weights.",
  MSG_SPEC_SET = "Spec override set to: %s",
  MSG_SPEC_AUTO = "Spec detection set to Auto (from talents).",
  MSG_SPEC_UNKNOWN = "Unknown spec '%s'. Available for %s: auto, %s",
  MSG_USAGE = "Commands: /upg (options), /upg status, /upg spec <auto|name>, /upg weights, /upg test",
  MSG_STATUS_HEADER = "Class: %s (Lvl %d) | Spec: %s [%s] | Mode: %s",
  MSG_STATUS_TREES = "Talent trees: %s | Source: %s",
  MSG_STATUS_CAPS = "Live caps: Hit %.1f%% (cap %d%%) | Expertise %.1f%% (cap %.1f%%)",
  MSG_WEIGHTS_HEADER = "Active weights for %s (%s):",
  MSG_TEST_HEADER = "Equipped item scores for %s (%s):",
  MSG_TEST_EMPTY = "No equipped items found to score.",
}

ns.L = L
