---------------------------------------
-- Achievement Definitions (Quest/Milestone catalog for Forever)
---------------------------------------
local addonName, addon = ...
local UnitLevel = UnitLevel
local UnitClass = UnitClass
local UnitFactionGroup = UnitFactionGroup
local GetItemCount = GetItemCount
local UnitRace = UnitRace
local table_insert = table.insert
local string_format = string.format

local ClassColor = (addon and addon.GetClassColor())

local Achievements = {

--{ achId="Test",  title="Test",  level=8, tooltip="Kill " .. ClassColor .. "whatever", icon=134400, points=00, requiredQuestId=nil, targetNpcId=3098, zone="Somewhere" },
--{ achId="Test2", title="Easy Quest Test", level=2, tooltip="Orc starter quest", icon=134400, points=10, requiredQuestId=4641, targetNpcId=3098, faction="Horde", zone="Durotar" },
--{ achId="Test3", title="Kill + Quest", level=2, tooltip="Kill a boar and complete the orc starter quest", icon=134400, points=10, requiredQuestId=4641, targetNpcId=3098, faction="Horde", zone="Durotar" },
--{ achId="Test4", title="Kill 3 Boars", level=2, tooltip="Kill 3 boars", icon=134400, points=10, requiredQuestId=nil, requiredKills = { [3098] = 3, }, faction="Horde", zone="Durotar" },

-- Alliance
{
    achId = "Rageclaw",
    title = "Claw of the Wilds",
    level = 9,
    tooltip = "Complete " .. ClassColor .. "Druid of the Claw|r before level 10",
    icon = 134297,
    points = 10,
    requiredQuestId = 2561,
    targetNpcId = 7318,
    faction = FACTION_ALLIANCE,
    zone = "Teldrassil"
}, {
    achId = "Vagash",
    title = "The Alpha's End",
    level = 10,
    tooltip = "Complete " .. ClassColor .. "Protecting the Herd|r before level 11",
    icon = 132189,
    points = 10,
    requiredQuestId = 314,
    targetNpcId = 1388,
    faction = FACTION_ALLIANCE,
    zone = "Dun Morogh"
}, {
    achId = "Hogger",
    title = "Hogger? Never Heard of Her",
    level = 11,
    tooltip = "Complete " .. ClassColor .. "Wanted: 'Hogger'|r before level 12",
    icon = 134163,
    points = 10,
    requiredQuestId = 176,
    targetNpcId = 448,
    faction = FACTION_ALLIANCE,
    zone = "Elwynn Forest"
}, {
    achId = "Grawmug",
    title = "Defender of Dun Algaz",
    level = 16,
    tooltip = "Complete " .. ClassColor .. "In Defense of the King's Land Pt. 4|r before level 17",
    icon = 236421,
    points = 10,
    requiredQuestId = 217,
    targetNpcId = 1205,
    faction = FACTION_ALLIANCE,
    zone = "Loch Modan"
}, {
    achId = "AbsentMindedProspector",
    title = "Absent-Minded Savior",
    level = 19,
    tooltip = "Complete " .. ClassColor .. "Absent Minded Prospector Pt. 1|r before level 20",
    icon = 236444,
    points = 10,
    allowSoloDouble = true,
    requiredQuestId = 731,
    targetNpcId = nil,
    faction = FACTION_ALLIANCE,
    zone = "Darkshore"
}, {
    achId = "Fangore",
    title = "Lieutenant’s Downfall",
    level = 23,
    tooltip = "Complete " .. ClassColor .. "Wanted: Lieutenant Fangore|r before level 24",
    icon = 134296,
    points = 10,
    requiredQuestId = 180,
    targetNpcId = 703,
    faction = FACTION_ALLIANCE,
    zone = "Redridge Mountains"
}, {
    achId = "Foulborne",
    title = "Summoner’s Bane",
    level = 23,
    tooltip = "Complete " .. ClassColor .. "Mage Summoner|r before level 24",
    icon = 134173,
    points = 10,
    requiredQuestId = 1017,
    targetNpcId = 3986,
    faction = FACTION_ALLIANCE,
    zone = "Ashenvale"
}, {
    achId = "Nekrosh",
    title = "Nek’rosh No More",
    level = 31,
    tooltip = "Complete " .. ClassColor .. "Defeat Nek'rosh|r before level 32",
    icon = 134170,
    points = 10,
    requiredQuestId = 474,
    targetNpcId = 2091,
    faction = FACTION_ALLIANCE,
    zone = "Wetlands"
}, {
    achId = "Morbent",
    title = "Morbent Has Fallen",
    level = 32,
    tooltip = "Complete " .. ClassColor .. "Morbent Fel|r before level 33",
    icon = 236225,
    points = 10,
    requiredQuestId = 55,
    targetNpcId = 1200,
    faction = FACTION_ALLIANCE,
    zone = "Duskwood"
}, {
    achId = "Eliza",
    title = "The Alchemist's Wife",
    level = 33,
    tooltip = "Complete " .. ClassColor .. "Bride of the Embalmer|r before level 34",
    icon = 236399,
    points = 10,
    requiredQuestId = 253,
    targetNpcId = 314,
    faction = FACTION_ALLIANCE,
    zone = "Duskwood"
}, {
    achId = "MorLadim",
    title = "Mor’Ladim’s Rest",
    level = 33,
    tooltip = "Complete " .. ClassColor .. "Mor'Ladim|r before level 34",
    icon = 3601559,
    points = 10,
    allowSoloDouble = true,
    requiredQuestId = 228,
    targetNpcId = 522,
    faction = FACTION_ALLIANCE,
    zone = "Duskwood"
}, {
    achId = "ForsakenCourier",
    title = "Courier of Death",
    level = 33,
    tooltip = "Complete " .. ClassColor .. "Hints of a New Plague Pt. 2|r before level 34",
    icon = 133470,
    points = 10,
    requiredQuestId = 658,
    targetNpcId = 2714,
    faction = FACTION_ALLIANCE,
    zone = "Arathi Highlands"
}, {
--     achId = "StinkysEscapeA",
--     title = "Stinky Situation",
--     level = 33,
--     tooltip = "Complete " .. ClassColor .. "Stinky’s Escape|r before level 34",
--     icon = 236758,
--     points = 10,
--     allowSoloDouble = false,
--     requiredQuestId = 1222,
--     targetNpcId = nil,
--     faction = FACTION_ALLIANCE,
--     zone = "Dustwallow Marsh"
-- }, {
    achId = "ThogrunAlliance",
    title = "Tremors Beneath",
    level = 39,
    tooltip = "Complete " .. ClassColor .. "Tremors of the Earth Pt. 1|r before level 41",
    icon = 254093,
    points = 10,
    requiredQuestId = 732,
    targetNpcId = 2944,
    faction = FACTION_ALLIANCE,
    zone = "Badlands"
}, {
    achId = "OmbassaAlliance",
    title = "Ombass-tict",
    level = 39,
    tooltip = "Complete " .. ClassColor .. "King of the Wild Plains|r before level 40",
    icon = 3849784,
    points = 10,
    allowSoloDouble = true,
    requiredQuestId = 95986,
    targetNpcId = 263315,
    faction = FACTION_ALLIANCE,
    zone = "Riverglades"
}, {
    achId = "Kurzen",
    title = "Kurzen's Fall",
    level = 40,
    tooltip = "Complete " .. ClassColor .. "Colonel Kurzen|r before level 41",
    icon = 1505950,
    points = 10,
    requiredQuestId = 202,
    targetNpcId = 813,
    faction = FACTION_ALLIANCE,
    zone = "Stanglethorn Vale"
}, {
    achId = "Dunston",
    title = "Chew Bubblegum And Kick Ass", -- or "Watchu Talkin' Bout, Willis?"
    level = 41,
    tooltip = "Complete " .. ClassColor .. "Dunston Checks Out|r before level 42. And forget about the bubblegum",
    icon = 7349175,
    points = 10,
    allowSoloDouble = false,
    requiredQuestId = 94927,
    targetNpcId = nil,
    faction = FACTION_ALLIANCE,
    zone = "Riverglades"
}, {
    achId = "LordShalzaru",
    title = "Lord of the Depths",
    level = 43,
    tooltip = "Complete " .. ClassColor .. "Against Lord Shalzaru|r before level 44",
    icon = 136098,
    points = 10,
    requiredQuestId = 2870,
    targetNpcId = 8136,
    faction = FACTION_ALLIANCE,
    zone = "Feralas"
}, {
    achId = "OttoFalcon",
    title = "Bring Me Their Heads!",
    level = 44,
    tooltip = "Complete " .. ClassColor .. "Wanted! Otto and Falconcrest|r before level 45",
    icon = 134166,
    points = 10,
    requiredQuestId = 685,
    targetNpcId = {2599, 2597},
    faction = FACTION_ALLIANCE,
    zone = "Arathi Highlands"
}, {
    achId = "DragonkinMenace",
    title = "Wrath of the Dragonkin",
    level = 53,
    tooltip = "Complete " .. ClassColor .. "Dragonkin Menace|r before level 54",
    icon = 236734,
    points = 10,
    requiredQuestId = 4182,
    requiredKills = {
        [7047] = 15,  -- Black Broodling x15
        [7040] = 10,  -- Black Dragonspawn x10
        [7044] = 1,   -- Black Drake x1
        [7041] = 4,   -- Black Wyrmkin x4
    },
    faction = FACTION_ALLIANCE,
    zone = "Burning Steppes"
},

-- Horde (new)
{
    achId = "Dargol",
    title = "Crypt Commander",
    level = 11,
    tooltip = "Complete " .. ClassColor .. "The Family Crypt|r before level 12",
    icon = 236458,
    points = 10,
    requiredQuestId = 408,
    targetNpcId = 1658,
    faction = FACTION_HORDE,
    zone = "Tirisfal Glades"
}, {
    achId = "Arrachea",
    title = "Spirit of the Earthmother",
    level = 11,
    tooltip = "Complete " .. ClassColor .. "Rites of the Earthmother|r before level 12",
    icon = 132243,
    points = 10,
    requiredQuestId = 776,
    targetNpcId = 3058,
    faction = FACTION_HORDE,
    zone = "Thunder Bluff"
}, {
    achId = "Gazzuz",
    title = "Slayer of Gazz’uz",
    level = 12,
    tooltip = "Complete " .. ClassColor .. "Burning Shadows (Gazz'uz)|r before level 13",
    icon = 134085,
    points = 10,
    requiredQuestId = 832,
    targetNpcId = 3204,
    allowKillsBeforeQuest = true,
    faction = FACTION_HORDE,
    zone = "Orgrimmar"
}, {
    achId = "Fizzle",
    title = "Fo' Rizzle My Fizzle!",
    level = 12,
    tooltip = "Complete " .. ClassColor .. "Dark Storms|r before level 13",
    icon = 236290,
    points = 10,
    requiredQuestId = 806,
    targetNpcId = 3203,
    faction = FACTION_HORDE,
    zone = "Durotar"
}, {
    achId = "Goggeroc",
    title = "Stone and Soil",
    level = 20,
    tooltip = "Complete " .. ClassColor .. "Earthen Arise|r before level 21",
    icon = 236831,
    points = 10,
    requiredQuestId = 6481,
    targetNpcId = 11920,
    faction = FACTION_HORDE,
    zone = "Stonetalon Mountains"
}, {
    achId = "Kromzar",
    title = "Counterattack!",
    level = 20,
    tooltip = "Complete " .. ClassColor .. "Counterattack!|r before level 21",
    icon = 132484,
    points = 10,
    requiredQuestId = 4021,
    targetNpcId = 9456,
    faction = FACTION_HORDE,
    zone = "The Barrens"
}, {
    achId = "Ataeric",
    title = "Thread of the Weaver",
    level = 20,
    tooltip = "Complete " .. ClassColor .. "The Weaver|r before level 21",
    icon = 135144,
    points = 10,
    requiredQuestId = 480,
    targetNpcId = 2120,
    faction = FACTION_HORDE,
    zone = "Silverpine Forest"
}, {
    achId = "TheHunt",
    title = "The Great Hunt",
    level = 26,
    tooltip = "Complete " .. ClassColor .. "The Hunt Completed|r by slaying " .. ClassColor .. "Sharptalon|r, " .. ClassColor .. "Shadumbra|r, and " .. ClassColor .. "Ursangous|r before level 27",
    icon = 1036119,
    points = 10,
    requiredQuestId = 247,
    requiredKills = {
      [12676] = 1, -- Sharptalon
      [12677] = 1, -- Shadumbra
      [12678] = 1, -- Ursangous
    },
    faction = FACTION_HORDE,
    zone = "Ashenvale"
}, {
    achId = "Gizmo",
    title = "Flux-Hypercapacitor",
    level = 28,
    tooltip = "Complete " .. ClassColor .. "Hypercapacitor Gizmo|r before level 29",
    icon = 133236,
    points = 10,
    requiredQuestId = 5151,
    targetNpcId = 10992,
    faction = FACTION_HORDE,
    zone = "Thousand Needles"
}, {
    achId = "Grenka",
    title = "What's in the Box!?",
    level = 30,
    tooltip = "Complete " .. ClassColor .. "Test of Endurance|r before level 31",
    icon = 1518638,
    points = 10,
    requiredQuestId = 1150,
    targetNpcId = 4490,
    faction = FACTION_HORDE,
    zone = "Thousand Needles"
}, {
    achId = "Ironhill",
    title = "Hillsbrad Commander",
    level = 33,
    tooltip = "Complete " .. ClassColor .. "Battle of Hillsbrad Pt. 6|r before level 34",
    icon = 254103,
    points = 10,
    requiredQuestId = 541,
    targetNpcId = 2304,
    faction = FACTION_HORDE,
    zone = "Hillsbrad Foothills"
}, {
    -- achId = "StinkysEscapeH",
    -- title = "Stinky Situation",
    -- level = 33,
    -- tooltip = "Complete " .. ClassColor .. "Stinky’s Escape|r before level 34",
    -- icon = 236758,
    -- points = 10,
    -- allowSoloDouble = true,
    -- requiredQuestId = 1270,
    -- targetNpcId = nil,
    -- faction = FACTION_HORDE,
    -- zone = "Dustwallow Marsh"
-- }, {
    achId = "Jomjom",
    title = "No More Stinky Cave",
    level = 40,
    tooltip = "Complete " .. ClassColor .. "Jom-jom's Escape|r before level 41",
    icon = 6236289,
    points = 10,
    allowSoloDouble = false,
    requiredQuestId = 94556,
    targetNpcId = nil,
    faction = FACTION_HORDE,
    zone = "Badlands"
}, {
    achId = "ThogrunHorde",
    title = "Sign of the Earth",
    level = 40,
    tooltip = "Complete " .. ClassColor .. "Broken Alliances Pt. 1|r before level 41",
    icon = 254093,
    points = 10,
    requiredQuestId = 782,
    targetNpcId = 2944,
    faction = FACTION_HORDE,
    zone = "Badlands"
}, {
--     achId = "NothingButTruth",
--     title = "Truth Seeker",
--     level = 40,
--     tooltip = "Complete " .. ClassColor .. "Nothing but the Truth Pt. 4|r before level 41",
--     icon = 132800,
--     points = 10,
--     requiredQuestId = 1383,
--     targetNpcId = nil,
--     faction = FACTION_HORDE,
--     zone = "Duskwood"
-- }, {
    achId = "OmbassaHorde",
    title = "Ombass-tict",
    level = 40,
    tooltip = "Complete " .. ClassColor .. "King of the Wild Plains|r before level 41",
    icon = 3849784,
    points = 10,
    allowSoloDouble = true,
    requiredQuestId = 96105,
    targetNpcId = 263315,
    faction = FACTION_HORDE,
    zone = "Riverglades"
}, {
    achId = "Mugthol",
    title = "Crowned",
    level = 42,
    tooltip = "Complete " .. ClassColor .. "The Crown of Will Pt. 4|r before level 43",
    icon = 132768,
    points = 10,
    requiredQuestId = 520,
    targetNpcId = 2257,
    faction = FACTION_HORDE,
    zone = "Hillsbrad Foothills"
}, {
    achId = "BloodmasterRing",
    title = string_format("%s the Bloodmaster", addon.GetPlayerShowcaseName()),
    level = 43,
    tooltip = "Complete " .. ClassColor .. "Bloodmaster's Ring Pt. 11|r before level 44",
    icon = 132334,
    points = 10,
    -- Title is player-specific (includes the completing player's name). Opt-in so chat links
    -- and tooltips can show the sender/completer name for all viewers.
    linkUsesSenderTitle = true,
    -- Tooltip title fallback when the visible link text isn't available in the hyperlink handler.
    linkTitle = function(senderName)
        return string_format("%s the Bloodmaster", addon.GetPlayerShowcaseName(senderName))
    end,
    allowSoloDouble = true,
    requiredQuestId = 95063,
    targetNpcId = 257059,
    faction = FACTION_HORDE,
    zone = "Riverglades"
}, {
    achId = "Hatetalon",
    title = "Dark Heart of the Wild",
    level = 48,
    tooltip = "Complete " .. ClassColor .. "Dark Heart|r before level 49",
    icon = 134131,
    points = 10,
    requiredQuestId = 3062,
    targetNpcId = 8075,
    faction = FACTION_HORDE,
    zone = "Feralas"
}, {
    achId = "Kromgrul",
    title = "Crushing the Grul",
    level = 51,
    tooltip = "Complete " .. ClassColor .. "Krom'Grul|r before level 52",
    icon = 236695,
    points = 10,
    requiredQuestId = 3822,
    targetNpcId = 8977,
    faction = FACTION_HORDE,
    zone = "Burning Steppes"
},

-- Neutral (no faction)
{
    achId = "Level10",
    title = "This Isn't Too Bad...",
    level = 10,
    tooltip = "Reach level 10 without dying",
    icon = "Interface\\AddOns\\HardcoreAchievements\\Images\\Icons\\milestone_square_10.png",
    points = 10,
    customIsCompleted = function(newLevel) return (newLevel or UnitLevel("player") or 1) >= 10 end,
    staticPoints = true,
}, {
    achId = "Level20",
    title = "Roaring Twenties",
    level = 20,
    tooltip = "Reach level 20 without dying",
    icon = "Interface\\AddOns\\HardcoreAchievements\\Images\\Icons\\milestone_square_20.png",
    points = 20,
    customIsCompleted = function(newLevel) return (newLevel or UnitLevel("player") or 1) >= 20 end,
    staticPoints = true,
}, {
    achId = "Level30",
    title = "Thirty and Flirty",
    level = 30,
    tooltip = "Reach level 30 without dying",
    icon = "Interface\\AddOns\\HardcoreAchievements\\Images\\Icons\\milestone_square_30.png",
    points = 30,
    customIsCompleted = function(newLevel) return (newLevel or UnitLevel("player") or 1) >= 30 end,
    staticPoints = true,
}, {
    achId = "Level40",
    title = "Over the Hill",
    level = 40,
    tooltip = "Reach level 40 without dying",
    icon = "Interface\\AddOns\\HardcoreAchievements\\Images\\Icons\\milestone_square_40.png",
    points = 40,
    customIsCompleted = function(newLevel) return (newLevel or UnitLevel("player") or 1) >= 40 end,
    staticPoints = true,
}, {
    achId = "Level50",
    title = "Lock In",
    level = 50,
    tooltip = "Reach level 50 without dying",
    icon = "Interface\\AddOns\\HardcoreAchievements\\Images\\Icons\\milestone_square_50.png",
    points = 50,
    customIsCompleted = function(newLevel) return (newLevel or UnitLevel("player") or 1) >= 50 end,
    staticPoints = true,
}, {
    achId = "Level60",
    title = "Locked In and Dialed",
    level = 60,
    tooltip = "Reach level 60 without dying",
    icon = "Interface\\AddOns\\HardcoreAchievements\\Images\\Icons\\milestone_square_60.png",
    points = 60,
    customIsCompleted = function(newLevel) return (newLevel or UnitLevel("player") or 1) >= 60 end,
    staticPoints = true,
    -- Forever Legacy level-60 milestones are per-class.
    nativeAchievementIdByClass = {
        DRUID = 61504,
        HUNTER = 61993,
        MAGE = 61996,
        PALADIN = 61999,
        PRIEST = 62002,
        ROGUE = 62005,
        SHAMAN = 62008,
        WARLOCK = 62011,
        WARRIOR = 61501,
    },
}, {
    achId = "Fuzzle",
    title = "What the !@#$ Fuzzle?",
    level = 37,
    tooltip = "Complete " .. ClassColor .. "Biting the Hand Pt. 2|r before level 38",
    icon = 4562569,
    points = 10,
    allowSoloDouble = true,
    requiredQuestId = 94963,
    targetNpcId = 259158,
    zone = "Riverglades"
}, {
    achId = "GalensEscape",
    title = "Galen's Freedom",
    level = 38,
    tooltip = "Complete " .. ClassColor .. "Galen's Escape|r before level 39",
    icon = 236845,
    points = 10,
    allowSoloDouble = false,
    requiredQuestId = 1393,
    targetNpcId = nil,
    zone = "Swamp of Sorrows"
}, {
    achId = "GetMeOutOfHere",
    title = "Outta Here!",
    level = 39,
    tooltip = "Complete " .. ClassColor .. "Get Me Out of Here!|r before level 42",
    icon = 2011135,
    points = 10,
    allowSoloDouble = false,
    requiredQuestId = 6132,
    targetNpcId = nil,
    zone = "Desolace"
}, {
    achId = "KingBangalash",
    title = "King of the Jungle",
    level = 42,
    tooltip = "Complete " .. ClassColor .. "Big Game Hunter|r before level 43",
    icon = 134176,
    points = 10,
    requiredQuestId = 208,
    targetNpcId = 731,
    zone = "Stranglethorn Vale"
}, 
-- {
--     achId = "CuergosGold",
--     title = "Cuergo’s Fortune",
--     level = 45,
--     tooltip = "Complete " .. ClassColor .. "Cuergo’s Gold|r before level 46",
--     icon = 237387,
--     points = 10,
--     allowSoloDouble = true,
--     requiredQuestId = 2882,
--     targetNpcId = nil,
--     zone = "Tanaris"
-- },
{
    achId = "Mokk",
    title = "This Isn't Worth It",
    level = 47,
    tooltip = "Complete " .. ClassColor .. "Stranglethorn Fever|r before level 48",
    icon = 134338,
    points = 10,
    requiredQuestId = 348,
    targetNpcId = 1514,
    zone = "Stranglethorn Vale"
}, {
    achId = "MalletZF",
    title = string_format("%s the Keeper", addon.GetPlayerShowcaseName()),
    level = 49,
    tooltip = "Obtain the " .. ClassColor .. "Mallet of Zul'Farrak|r before level 50",
    icon = 134559,
    points = 10,
    -- Title is player-specific (includes the completing player's name). Opt-in so chat links
    -- and tooltips can show the sender/completer name for all viewers.
    linkUsesSenderTitle = true,
    -- Tooltip title fallback when the visible link text isn't available in the hyperlink handler.
    linkTitle = function(senderName)
        return string_format("%s the Keeper", addon.GetPlayerShowcaseName(senderName))
    end,
    allowSoloDouble = true,
    customIsCompleted = function() return false end,
    customItem = function(level) return level <= 49 and GetItemCount(9240, true) > 0 end,
    zone = "Hinterlands"
}, {
    achId = "Mukla",
    title = "Kong of the Jungle",
    level = 50,
    tooltip = "Complete " .. ClassColor .. "Message in a Bottle Pt. 2|r before level 51",
    icon = 132159,
    points = 10,
    requiredQuestId = 630,
    targetNpcId = 1559,
    zone = "Stranglethorn Vale"
}, {
    achId = "OOX",
    title = "Oox I Did It Again",
    level = 50,
    tooltip = "Complete " .. ClassColor .. "An OOX of Your Own|r before level 51",
    icon = 133883,
    points = 10,
    allowSoloDouble = false,
    requiredQuestId = 3721,
    targetNpcId = nil,
    zone = "Stranglethorn Vale"
}, {
    achId = "KimJaelIndeed",
    title = "Booty Bay Genius",
    level = 51,
    tooltip = "Complete " .. ClassColor .. "Kim’Jael Indeed!|r before level 52",
    icon = 236714,
    points = 10,
    allowSoloDouble = true,
    requiredQuestId = 3601,
    targetNpcId = nil,
    zone = "Azshara"
}, {
    achId = "Hakkar",
    title = "Spirits, Tablets, and Eggs, Oh My!",
    level = 53,
    tooltip = "Complete " .. ClassColor .. "The God Hakkar|r before level 54",
    icon = 132209,
    points = 10,
    allowSoloDouble = false,
    requiredQuestId = 3528,
    targetNpcId = nil,
    zone = "Tanaris"
}, {
    achId = "StonesThatBindUs",
    title = "Stonebound Savior",
    level = 54,
    tooltip = "Complete " .. ClassColor .. "The Stones That Bind Us|r before level 55",
    icon = 135241,
    points = 10,
    allowSoloDouble = true,
    requiredQuestId = 2681,
    targetNpcId = nil,
    zone = "Blasted Lands"
}, {
    achId = "GorishiHiveQueen",
    title = "Queen’s Gambit",
    level = 54,
    tooltip = "Complete " .. ClassColor .. "Pawn Captures Queen|r before level 55",
    icon = 134340,
    points = 10,
    requiredQuestId = 4507,
    targetNpcId = 10041,
    zone = "Un'Goro Crater"
}, {
    achId = "ShadowLordFeldan",
    title = "Shadow’s End",
    level = 55,
    tooltip = "Complete " .. ClassColor .. "A Final Blow|r before level 56",
    icon = 236763,
    points = 10,
    requiredQuestId = 5242,
    targetNpcId = 9517,
    zone = "Felwood"
}, {
    achId = "SummoningThePrincess",
    title = "Shards of Myzrael",
    level = 55,
    tooltip = "Complete " .. ClassColor .. "Summoning the Princess|r before level 56",
    icon = 3528446,
    points = 10,
    requiredQuestId = 656,
    targetNpcId = 2755,
    zone = "Badlands"
}, {
    achId = "MatterOfTime",
    title = "A Matter of Time",
    level = 55,
    tooltip = "Complete " .. ClassColor .. "A Matter of Time|r before level 56",
    icon = 133879,
    points = 10,
    requiredQuestId = 4971,
    requiredKills = {
        [10717] = 15,  -- Temporal Parasite x15
    },
    zone = "Western Plaguelands"
}, {
    achId = "OverseerMaltorius",
    title = "Master of the Forge",
    level = 56,
    tooltip = "Complete " .. ClassColor .. "WANTED: Overseer Maltorius|r before level 57",
    icon = 134159,
    points = 10,
    requiredQuestId = 7701,
    targetNpcId = 14621,
    zone = "Searing Gorge"
}, {
    achId = "MercutioFilthgorger",
    title = "Mercutio’s Memory",
    level = 57,
    tooltip = "Complete " .. ClassColor .. "Of Forgotten Memories|r before level 58",
    icon = 133038,
    points = 10,
    requiredQuestId = 5781,
    targetNpcId = 11886,
    zone = "Eastern Plaguelands"
}, {
    achId = "HighChiefWinterfall",
    title = "Winter is Coming",
    level = 59,
    tooltip = "Complete " .. ClassColor .. "High Chief Winterfall|r before level 60",
    icon = 236696,
    points = 10,
    requiredQuestId = 5121,
    targetNpcId = 10738,
    zone = "Winterspring"
}, {
    achId = "Deathclasp",
    title = "Deathclasp Down",
    level = 59,
    tooltip = "Complete " .. ClassColor .. "Wanted: Deathclasp, Terror of the Sands|r before level 60",
    icon = 133708,
    points = 10,
    requiredQuestId = 8283,
    targetNpcId = 15196,
    zone = "Silithus"
},

-- Rogue
{
    achId = "Gallywix",
    title = "Get Gallywix or Die Tryin |cfffff468[Rogue]|r",
    level = 23,
    tooltip = "Complete " .. ClassColor .. "Mission: Possible But Not Probable|r before level 24",
    icon = 236281,
    points = 10,
    requiredQuestId = 2478,
    targetNpcId = 7288,
    faction = FACTION_HORDE,
    class = "ROGUE",
    zone = "Barrens"
}, {
    achId = "DefiasMask",
    title = "One of Us! |cfffff468[Rogue]|r",
    level = nil,
    tooltip = "Equip a " .. ClassColor .. "Red Defias Mask|r and join the ranks of the Defias Brotherhood",
    icon = 133694,
    points = 0,
    customIsCompleted = function() return false end,
    customItem = function() return GetItemCount(7997, true) > 0 end,
    class = "ROGUE",
    staticPoints = true,
},

-- Mage
{
    achId = "AlchemistShopH",
    title = "Back to Brill! |cff3FC7EB[Mage]|r",
    level = 18,
    tooltip = "Complete " .. ClassColor .. "Investigate the Alchemist Shop|r before level 19",
    icon = 135734,
    points = 10,
    allowSoloDouble = true,
    requiredQuestId = 1960,
    targetNpcId = nil,
    faction = FACTION_HORDE,
    class = "MAGE",
    zone = "Undercity"
}, {
    achId = "AlchemistShopA",
    title = "Back to Elwynn! |cff3FC7EB[Mage]|r",
    level = 18,
    tooltip = "Complete " .. ClassColor .. "Investigate the Blue Recluse|r before level 19",
    icon = 135734,
    points = 10,
    allowSoloDouble = true,
    requiredQuestId = 1920,
    targetNpcId = nil,
    faction = FACTION_ALLIANCE,
    class = "MAGE",
    zone = "Stormwind City"
}, 

-- Warrior
{
    achId = "Whirlwind",
    title = "Cyclonian's Collapse |cffc69b6d[Warrior]|r",
    level = 38,
    tooltip = "Complete " .. ClassColor .. "The Summoning|r before level 39",
    icon = 134131,
    points = 10,
    requiredQuestId = 1713,
    targetNpcId = 6239,
    class = "WARRIOR",
    zone = "Alterac Mountains"
},
}

local function IsEligible(def)
  -- Faction: FACTION_ALLIANCE / FACTION_HORDE (localized) or english "Alliance"/"Horde"
  if def.faction and addon.PlayerFactionMatches and not addon.PlayerFactionMatches(def.faction) then
    return false
  elseif def.faction and not addon.PlayerFactionMatches then
    local factionTag, factionLocalized = UnitFactionGroup("player")
    if def.faction ~= factionTag and def.faction ~= factionLocalized then
      return false
    end
  end

  -- Race: allow either raceFile or localized race name in the def
  if def.race then
    local raceName, raceFile = UnitRace("player")
    if def.race ~= raceFile and def.race ~= raceName then
      return false
    end
  end

  -- Class: use class file tokens ("MAGE","WARRIOR",...)
  if def.class then
    local _, classFile = UnitClass("player")
    if classFile ~= def.class then
      return false
    end
  end

  return true
end

---------------------------------------
-- Registration Logic
---------------------------------------

for _, def in ipairs(Achievements) do
  if IsEligible(def) then
    if def.customKill then
      if addon and addon.RegisterCustomAchievement then
        addon.RegisterCustomAchievement(def.achId, def.customKill, def.customIsCompleted or function() return false end)
      end
    elseif def.customIsCompleted then
      if addon and addon.RegisterCustomAchievement then
        addon.RegisterCustomAchievement(def.achId, nil, def.customIsCompleted)
      end
    else
      if addon and addon.registerQuestAchievement then
        addon.registerQuestAchievement{
          achId           = def.achId,
          requiredQuestId = def.requiredQuestId,
          targetNpcId     = def.targetNpcId,
          requiredKills   = def.requiredKills,
          maxLevel        = def.level,
          faction         = def.faction,
          race            = def.race,
          class           = def.class,
          allowKillsBeforeQuest = def.allowKillsBeforeQuest,
        }
      end
    end
  end
end

-- Export to addon for internal use (e.g. RefreshAllAchievementPoints)
if addon then
  addon.CatalogAchievements = Achievements
end

---------------------------------------
-- Helper Functions
---------------------------------------

-- Get kill tracker function for an achievement definition
local function GetKillTracker(def)
    if def.customKill then
        return def.customKill
    end
    if (def.targetNpcId or def.requiredKills) and addon and addon.GetAchievementFunction then
        return addon.GetAchievementFunction(def.achId, "Kill")
    end
    return nil
end

-- Get quest tracker function for an achievement definition
local function GetQuestTracker(def)
    if def.requiredQuestId and addon.GetAchievementFunction then
        return addon.GetAchievementFunction(def.achId, "Quest")
    end
    return nil
end

---------------------------------------
-- Deferred Registration Queue
---------------------------------------

-- Defer registration until PLAYER_LOGIN so IsEligible (UnitFactionGroup/UnitRace/UnitClass) is valid
if addon then
  addon.RegistrationQueue = addon.RegistrationQueue or {}
  local queue = addon.RegistrationQueue
  local RegisterAchievementDef = addon.RegisterAchievementDef

  for _, def in ipairs(Achievements) do
    def.isQuest = true
    table_insert(queue, function()
      if not IsEligible(def) then return end
      local killFn = GetKillTracker(def)
      local questFn = GetQuestTracker(def)
      if RegisterAchievementDef then
        RegisterAchievementDef(def)
      end
      local CreateAchievementRow = addon.CreateAchievementRow
      local AchievementPanel = addon.AchievementPanel
      if CreateAchievementRow and AchievementPanel then
        CreateAchievementRow(
          AchievementPanel,
          def.achId,
          def.title,
          def.tooltip,
          def.icon,
          def.level,
          def.points or 0,
          killFn,
          questFn,
          def.staticPoints,
          def.zone,
          def
        )
      end
    end)
  end
end
