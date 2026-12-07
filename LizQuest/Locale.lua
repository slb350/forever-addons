local _, ns = ...

local L = {
  ADDON_NAME = "LizQuest",
  NO_ACTIVE_QUESTS = "No active quests in %s",
  READY_TO_TURN_IN = "Ready to turn in",
  TIME_LEFT = "Time left: %s",
  PINNED_DIVIDER = "PINNED",
  UNKNOWN_ZONE = "Current Zone",
  -- Context menu
  MENU_QUEST_INFO = "View Quest Info",
  MENU_OPEN_LOG = "Open in Quest Log",
  MENU_SUPER_TRACK = "Super-Track on Map",
  MENU_STOP_SUPER_TRACK = "Stop Super-Tracking",
  MENU_PIN = "Pin Across Zones",
  MENU_UNPIN = "Unpin Quest",
  MENU_SHARE = "Share Quest",
  MENU_ABANDON = "Abandon Quest",
  -- Default Quest Log integration
  QUESTLOG_MENU_PIN = "Pin in LizQuest",
  QUESTLOG_MENU_UNPIN = "Unpin from LizQuest",
  QUESTLOG_BTN_PIN = "Pin Quest",
  QUESTLOG_BTN_UNPIN = "Unpin Quest",
  TIP_QUESTLOG_PIN = "Pin this quest across all zones in LizQuest.",
  TIP_QUESTLOG_UNPIN = "Pinned in LizQuest. Click to unpin.",
  -- Quest info modal
  MODAL_OBJECTIVES = "Objectives",
  MODAL_DESCRIPTION = "Description",
  MODAL_COMPLETION = "Turn-In",
  MODAL_REWARDS = "Rewards",
  MODAL_CHOOSE_ONE = "Choose one of:",
  MODAL_RECEIVE = "You will receive:",
  MODAL_REQUIRED_MONEY = "Required money: %s",
  MODAL_LEVEL = "Level %d",
  MODAL_SUGGESTED_GROUP = "Group (%d)",
  MODAL_FAILED = "Quest failed",
  MODAL_NO_DESCRIPTION = "No additional quest text available.",
  MODAL_BTN_PIN = "Pin",
  MODAL_BTN_UNPIN = "Unpin",
  MODAL_BTN_LINK = "Link",
  MODAL_BTN_SHARE = "Share",
  MODAL_BTN_LOG = "Quest Log",
  MODAL_BTN_LOG_COMBAT = "Log (Combat)",
  MODAL_XP = "%s XP",
  -- Tooltips
  TIP_COLLAPSE = "Collapse tracker",
  TIP_EXPAND = "Expand tracker",
  TIP_OPTIONS = "Open LizQuest options",
  TIP_DRAG = "Drag to move tracker",
  TIP_QUEST_HINT = "Left-click: Quest Info  |  Shift-click: Link  |  Right-click: Menu",
  -- Options
  OPT_REPLACE_DEFAULT = "Replace Blizzard default quest tracker",
  OPT_REPLACE_DEFAULT_TIP = "Hide Blizzard's default Objective Tracker while LizQuest is active.",
  OPT_SYNC_WATCHES = "Untrack out-of-zone quests in Quest Log",
  OPT_SYNC_WATCHES_TIP = "Automatically track active-zone and pinned quests and untrack all others in your Quest Log.",
  OPT_AUTO_HIDE_EMPTY = "Auto-hide tracker when zone has no quests",
  OPT_AUTO_HIDE_EMPTY_TIP = "Hide the overlay completely when you have no active or pinned quests in your current zone or dungeon.",
  OPT_SHOW_LEVELS = "Show quest levels",
  OPT_SHOW_LEVELS_TIP = "Display a difficulty-colored level badge beside each quest title.",
  OPT_SHOW_ORIGIN = "Show origin zone tag on cross-zone quests",
  OPT_SHOW_ORIGIN_TIP = "Display a small zone tag (for example, Westfall) on quests filed under another Quest Log zone.",
  OPT_SHOW_ITEMS = "Show usable quest item buttons",
  OPT_SHOW_ITEMS_TIP = "Show clickable quest item icons beside quests that have a usable item.",
  OPT_LOCK_POSITION = "Lock tracker position",
  OPT_LOCK_POSITION_TIP = "Prevent dragging the tracker header until unlocked.",
  OPT_BG_OPACITY = "Background opacity",
  OPT_BG_OPACITY_TIP = "Opacity of the tracker backdrop. Set to 0% for a fully transparent overlay.",
  OPT_FONT_SIZE = "Text size",
  OPT_FONT_SIZE_TIP = "Base font size for quest objectives (titles scale slightly larger).",
  OPT_WIDTH = "Tracker width",
  OPT_WIDTH_TIP = "Width of the quest tracker overlay in pixels.",
  -- Messages
  MSG_COMBAT_OPTIONS = "|cffffd25aLizQuest:|r Cannot open options during combat.",
  MSG_COMBAT_QUEST_LOG = "|cffffd25aLizQuest:|r Blizzard Quest Log cannot be opened during combat.",
  MSG_POSITION_RESET = "|cffffd25aLizQuest:|r Tracker position reset.",
  MSG_LOCKED = "|cffffd25aLizQuest:|r Tracker position locked.",
  MSG_UNLOCKED = "|cffffd25aLizQuest:|r Tracker position unlocked.",
  MSG_PINS_CLEARED = "|cffffd25aLizQuest:|r Cleared all pinned quests.",
  MSG_SLASH_HELP = "|cffffd25aLizQuest:|r /lq [options | toggle | lock | reset | unpinall]",
}

-- Placeholder for future locale overrides while preserving complete English fallback.
local locale = GetLocale and GetLocale() or "enUS"
if locale ~= "enUS" and locale ~= "enGB" then
  -- Future translations merge into L here.
  ns.localeFallback = true
end

ns.L = L
