local _, ns = ...

local DungeonData = {}

-- Canonical Vanilla/Forever dungeon and raid instanceIDs -> display names.
-- Used because Forever has no dungeon maps in UiMapAssignment.
local DUNGEON_NAMES = {
  [33] = "Shadowfang Keep",
  [34] = "The Stockade",
  [36] = "The Deadmines",
  [43] = "Wailing Caverns",
  [47] = "Razorfen Kraul",
  [48] = "Blackfathom Deeps",
  [70] = "Uldaman",
  [90] = "Gnomeregan",
  [109] = "The Temple of Atal'Hakkar",
  [129] = "Razorfen Downs",
  [189] = "Scarlet Monastery",
  [209] = "Zul'Farrak",
  [229] = "Blackrock Spire",
  [230] = "Blackrock Depths",
  [289] = "Scholomance",
  [329] = "Stratholme",
  [349] = "Maraudon",
  [389] = "Ragefire Chasm",
  [429] = "Dire Maul",
  -- Classic raids
  [249] = "Onyxia's Lair",
  [309] = "Zul'Gurub",
  [409] = "Molten Core",
  [469] = "Blackwing Lair",
  [509] = "Ruins of Ahn'Qiraj",
  [531] = "Ahn'Qiraj",
  [533] = "Naxxramas",
}

-- Alternate lowercase names / aliases -> instanceID for name-based lookup.
local NAME_TO_INSTANCE_ID = {
  ["shadowfang keep"] = 33,
  ["stockade"] = 34,
  ["the stockade"] = 34,
  ["deadmines"] = 36,
  ["the deadmines"] = 36,
  ["wailing caverns"] = 43,
  ["razorfen kraul"] = 47,
  ["blackfathom deeps"] = 48,
  ["uldaman"] = 70,
  ["gnomeregan"] = 90,
  ["sunken temple"] = 109,
  ["temple of atal'hakkar"] = 109,
  ["the temple of atal'hakkar"] = 109,
  ["razorfen downs"] = 129,
  ["scarlet monastery"] = 189,
  ["zul'farrak"] = 209,
  ["blackrock spire"] = 229,
  ["lower blackrock spire"] = 229,
  ["upper blackrock spire"] = 229,
  ["blackrock depths"] = 230,
  ["scholomance"] = 289,
  ["stratholme"] = 329,
  ["maraudon"] = 349,
  ["ragefire chasm"] = 389,
  ["dire maul"] = 429,
  ["onyxia's lair"] = 249,
  ["zul'gurub"] = 309,
  ["molten core"] = 409,
  ["blackwing lair"] = 469,
  ["ruins of ahn'qiraj"] = 509,
  ["temple of ahn'qiraj"] = 531,
  ["ahn'qiraj"] = 531,
  ["naxxramas"] = 533,
}

-- Vanilla questID -> dungeon instanceID (or table of instanceIDs for multi-dungeon quests).
-- Covers quests filed under outer zones/cities whose objectives live inside dungeons.
local QUEST_TO_DUNGEON = {
  -- Ragefire Chasm (389)
  [5722] = 389, -- Searching for the Lost Satchel
  [5723] = 389, -- Testing an Enemy's Strength
  [5724] = 389, -- Returning the Lost Satchel
  [5725] = 389, -- The Power to Destroy...
  [5726] = 389, -- Hidden Enemies
  [5727] = 389, -- Hidden Enemies
  [5728] = 389, -- Hidden Enemies
  [5729] = 389, -- Hidden Enemies
  [5730] = 389, -- Hidden Enemies
  [5761] = 389, -- Slaying the Beast

  -- The Deadmines (36)
  [166] = 36, -- The Defias Brotherhood
  [167] = 36, -- Oh Brother. . .
  [168] = 36, -- Collecting Memories
  [214] = 36, -- Red Silk Bandanas
  [373] = 36, -- The Unsent Letter
  [2040] = 36, -- Underground Assault
  [1654] = { [36] = true, [33] = true, [48] = true }, -- The Test of Righteousness (multi-dungeon Paladin)

  -- Wailing Caverns (43)
  [914] = 43, -- Leaders of the Fang
  [959] = 43, -- Trouble at the Docks
  [962] = 43, -- Serpentbloom
  [1486] = 43, -- Deviate Hides
  [1487] = 43, -- Deviate Eradication
  [1491] = 43, -- Smart Drinks
  [6981] = 43, -- The Glowing Shard

  -- Shadowfang Keep (33)
  [1013] = 33, -- The Book of Ur
  [1014] = 33, -- Arugal Must Die
  [1098] = 33, -- Deathstalkers in Shadowfang
  [1740] = 33, -- The Orb of Soran'ruk (SFK + BFD)

  -- Blackfathom Deeps (48)
  [971] = 48, -- Knowledge in the Deeps
  [1198] = 48, -- In Search of Thaelrid
  [1199] = 48, -- Twilight Falls
  [1200] = 48, -- Blackfathom Villainy (Alliance)
  [1275] = 48, -- Researching the Corruption
  [6561] = 48, -- Blackfathom Villainy (Horde)
  [6564] = 48, -- Allegiance to the Old Gods
  [6565] = 48, -- Allegiance to the Old Gods
  [6921] = 48, -- Amongst the Ruins
  [6922] = 48, -- Baron Aquanis

  -- The Stockade (34)
  [377] = 34, -- Crime and Punishment
  [378] = 34, -- The Fury Runs Deep
  [386] = 34, -- What Comes Around...
  [387] = 34, -- Quell The Uprising
  [388] = 34, -- The Color of Blood
  [389] = 34, -- Bazil Thredd
  [391] = 34, -- The Stockade Riots

  -- Gnomeregan (90)
  [2841] = 90, -- Rig Wars
  [2842] = 90, -- Chief Engineer Scooty
  [2904] = 90, -- A Fine Mess
  [2922] = 90, -- Save Techbot's Brain!
  [2924] = 90, -- Essential Artificials
  [2926] = 90, -- Gnogaine
  [2928] = 90, -- Gyrodrillmatic Excavationators
  [2929] = 90, -- The Grand Betrayal
  [2930] = 90, -- Data Rescue
  [2945] = 90, -- Grime-Encrusted Ring
  [2951] = 90, -- The Sparklematic 5200!
  [2962] = 90, -- The Only Cure is More Green Glow

  -- Razorfen Kraul (47)
  [1101] = 47, -- The Crone of the Kraul
  [1102] = 47, -- A Vengeful Fate
  [1109] = 47, -- Going, Going, Guano!
  [1142] = 47, -- Mortality Wanes
  [1144] = 47, -- Willix the Importer
  [1221] = 47, -- Blueleaf Tubers
  [6522] = 47, -- An Unholy Alliance

  -- Scarlet Monastery (189)
  [1048] = 189, -- Into The Scarlet Monastery
  [1049] = 189, -- Compendium of the Fallen
  [1050] = 189, -- Mythology of the Titans
  [1051] = 189, -- Vorrel's Revenge
  [1053] = 189, -- In the Name of the Light
  [1113] = 189, -- Hearts of Zeal
  [1951] = 189, -- Rituals of Power

  -- Razorfen Downs (129)
  [3341] = 129, -- Bring the End
  [3523] = 129, -- Scourge of the Downs
  [3525] = 129, -- Extinguishing the Idol
  [3636] = 129, -- Bring the Light
  [6521] = 129, -- An Unholy Alliance
  [6626] = 129, -- A Host of Evil

  -- Uldaman (70)
  [704] = 70, -- Agmond's Fate
  [709] = 70, -- Solution to Doom
  [722] = 70, -- Amulet of Secrets
  [1360] = 70, -- Reclaimed Treasures
  [2200] = 70, -- Back to Uldaman
  [2201] = 70, -- Find the Gems
  [2204] = 70, -- Restoring the Necklace
  [2240] = 70, -- The Hidden Chamber
  [2278] = 70, -- The Platinum Discs
  [2279] = 70, -- The Platinum Discs
  [2280] = 70, -- The Platinum Discs
  [2283] = 70, -- Necklace Recovery
  [2284] = 70, -- Necklace Recovery, Take 2
  [2398] = 70, -- The Lost Dwarves
  [2418] = 70, -- Power Stones
  [2439] = 70, -- The Platinum Discs

  -- Zul'Farrak (209)
  [2768] = 209, -- Divino-matic Rod
  [2770] = 209, -- Gahz'rilla
  [2846] = 209, -- Tiara of the Deep
  [2865] = 209, -- Scarab Shells
  [2936] = 209, -- The Spider God
  [2991] = 209, -- Nekrum's Medallion
  [3042] = 209, -- Troll Temper
  [3527] = 209, -- The Prophecy of Mosh'aru

  -- Maraudon (349)
  [7028] = 349, -- Twisted Evils
  [7029] = 349, -- Vyletongue Corruption
  [7041] = 349, -- Vyletongue Corruption (Horde)
  [7044] = 349, -- Legends of Maraudon
  [7064] = 349, -- Corruption of Earth and Seed (Horde)
  [7065] = 349, -- Corruption of Earth and Seed (Alliance)
  [7066] = 349, -- Seed of Life
  [7067] = 349, -- The Pariah's Instructions
  [7070] = 349, -- Shadowshard Fragments

  -- Sunken Temple / The Temple of Atal'Hakkar (109)
  [1445] = 109, -- The Temple of Atal'Hakkar
  [1446] = 109, -- Jammal'an the Prophet
  [1475] = 109, -- Into The Temple of Atal'Hakkar
  [3373] = 109, -- The Essence of Eranikus
  [3445] = 109, -- The Sunken Temple
  [3446] = 109, -- Into the Depths
  [3447] = 109, -- Secret of the Circle
  [3528] = 109, -- The God Hakkar
  [4141] = 109, -- Muigin and Larion / Haze of Evil
  [8410] = 109, -- Forging the Mightstone
  [8417] = 109, -- A Troubled Spirit
  [8418] = 109, -- Voodoo Feathers

  -- Blackrock Depths (230)
  [3802] = 230, -- Dark Iron Legacy
  [3906] = 230, -- Disharmony of Flame
  [3907] = 230, -- Disharmony of Fire
  [3982] = 230, -- What Is Going On?
  [4003] = 230, -- The Royal Rescue
  [4024] = 230, -- A Taste of Flame
  [4063] = 230, -- The Rise of the Machines
  [4081] = 230, -- KILL ON SIGHT: Dark Iron Dwarves
  [4082] = 230, -- KILL ON SIGHT: High Ranking Dark Iron Officials
  [4123] = 230, -- The Heart of the Mountain
  [4126] = 230, -- Hurley Blackbreath
  [4128] = 230, -- Ragnar Thunderbrew
  [4136] = 230, -- Ribbly Screwspigot
  [4201] = 230, -- The Love Potion
  [4242] = 230, -- Abandoned Hope
  [4262] = 230, -- Overmaster Pyron
  [4264] = 230, -- A Crumpled Up Note
  [4282] = 230, -- A Shred of Hope
  [4322] = 230, -- Jail Break!
  [4341] = 230, -- Kharan Mighthammer
  [4342] = 230, -- Kharan's Tale
  [4362] = 230, -- The Fate of the Kingdom
  [7848] = 230, -- Attunement to the Core

  -- Blackrock Spire (229)
  [4701] = 229, -- Put Her Down
  [4729] = 229, -- Kibler's Exotic Pets
  [4742] = 229, -- Seal of Ascension
  [4743] = 229, -- Seal of Ascension
  [4768] = 229, -- The Darkstone Tablet
  [4862] = 229, -- En-Ay-Es-Tee-Why
  [4866] = 229, -- Mother's Milk
  [4867] = 229, -- Urok Doomhowl
  [4903] = 229, -- Warlord's Command
  [4974] = 229, -- For The Horde!
  [4982] = 229, -- Bijou's Belongings
  [5001] = 229, -- Bijou's Belongings
  [5089] = 229, -- General Drakkisath's Command
  [5102] = 229, -- General Drakkisath's Demise
  [7761] = 229, -- Blackhand's Command

  -- Dire Maul (429)
  [5518] = 429, -- The Gordok Ogre Suit
  [5525] = 429, -- Free Knot!
  [5526] = 429, -- Shards of the Felvine
  [5527] = 429, -- A Reliquary of Purity
  [7441] = 429, -- Pusillin and the Elder Azj'Tordin
  [7461] = 429, -- The Madness Within
  [7462] = 429, -- The Treasure of the Shen'dralar
  [7463] = 429, -- Arcane Refreshment
  [7482] = 429, -- Elven Legends
  [7488] = 429, -- Lethtendris's Web (Alliance)
  [7489] = 429, -- Lethtendris's Web (Horde)
  [7490] = 429, -- Victory for the Horde / Feathers

  -- Stratholme (329)
  [5122] = 329, -- The Medallion of Faith
  [5125] = 329, -- Aurius' Reckoning
  [5212] = 329, -- The Flesh Does Not Lie
  [5214] = 329, -- The Great Fras Siabi
  [5243] = 329, -- Houses of the Holy
  [5251] = 329, -- The Archivist
  [5263] = 329, -- Above and Beyond
  [5264] = 329, -- Lord Maxwell Tyrosus
  [5282] = 329, -- The Restless Souls
  [5848] = 329, -- Of Love and Family
  [8945] = 329, -- Dead Man's Plea

  -- Scholomance (289)
  [4771] = 289, -- Dawn's Gambit
  [5341] = 289, -- Barov Family Fortune (Alliance)
  [5343] = 289, -- Barov Family Fortune (Horde)
  [5382] = 289, -- Doctor Theolen Krastinov, the Butcher
  [5384] = 289, -- Kirtonos the Herald
  [5385] = 289, -- The Remains of Trey Lightforge
  [5465] = 289, -- Soulbound Keepsake
  [5466] = 289, -- The Lich, Ras Frostwhisper
  [5529] = 289, -- Plagued Hatchlings
  [5533] = 289, -- Scholomance
  [5582] = 289, -- Healthy Dragon Scale
  [7631] = 289, -- Dreadsteed of Xoroth / Imp Delivery
}

local function normalizeName(name)
  if type(name) ~= "string" then
    return nil
  end
  local s = strlower(strtrim(name))
  if s == "" then
    return nil
  end
  return s
end

function DungeonData.ResolveInstanceID(instanceID, instanceName)
  if type(instanceID) == "number" and DUNGEON_NAMES[instanceID] then
    return instanceID
  end
  local norm = normalizeName(instanceName)
  if norm and NAME_TO_INSTANCE_ID[norm] then
    return NAME_TO_INSTANCE_ID[norm]
  end
  return instanceID
end

function DungeonData.GetDungeonName(instanceID)
  return DUNGEON_NAMES[instanceID]
end

function DungeonData.IsQuestInDungeon(questID, instanceID, instanceName)
  local mapped = QUEST_TO_DUNGEON[questID]
  if not mapped then
    return false
  end
  local resolvedID = DungeonData.ResolveInstanceID(instanceID, instanceName)
  if type(mapped) == "number" then
    return mapped == resolvedID
  end
  if type(mapped) == "table" and resolvedID then
    return mapped[resolvedID] == true
  end
  return false
end

DungeonData.DUNGEON_NAMES = DUNGEON_NAMES
DungeonData.QUEST_TO_DUNGEON = QUEST_TO_DUNGEON

ns.DungeonData = DungeonData
