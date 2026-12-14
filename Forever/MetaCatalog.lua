-- Meta achievement definitions
-- Note: MetaCommon should be loaded before this file (via .toc) and exports via addon.MetaCommon

local addonName, addon = ...
local table_insert = table.insert

---------------------------------------
-- Helper Functions
---------------------------------------

-- Get player faction to filter faction-specific achievements
local function GetPlayerFaction()
    -- Prefer localized name so it matches FACTION_ALLIANCE / FACTION_HORDE globals.
    local factionTag, factionLocalized = UnitFactionGroup("player")
    return factionLocalized or factionTag
end

---------------------------------------
-- Achievement Lists
---------------------------------------

-- The Diplomat - requires all quest-related achievements (excludes class-gated).
-- Pre-ordered by Catalog level, lowest to highest. Shared quests appear on both lists.
local QUEST_ALLIANCE_ORDERED = {
  "Rageclaw", "Vagash", "Hogger", "Grawmug", "AbsentMindedProspector",
  "Fangore", "Foulborne", "Nekrosh", "Morbent", "Eliza",
  "MorLadim", "ForsakenCourier", "Fuzzle", "GalensEscape", "GetMeOutOfHere", "OmbassaAlliance",
  "ThogrunAlliance", "Kurzen", "Dunston", "KingBangalash", "LordShalzaru",
  "OttoFalcon", "Mokk", "MalletZF", "Mukla", "OOX",
  "KimJaelIndeed", "DragonkinMenace", "Hakkar", "StonesThatBindUs", "MatterOfTime",
  "ShadowLordFeldan", "SummoningThePrincess", "GorishiHiveQueen", "OverseerMaltorius", "MercutioFilthgorger",
  "HighChiefWinterfall", "Deathclasp"
}

local QUEST_HORDE_ORDERED = {
  "Dargol", "Arrachea", "Gazzuz", "Fizzle", "Goggeroc",
  "Kromzar", "Ataeric", "TheHunt", "Gizmo", "Grenka",
  "Ironhill", "Fuzzle", "GalensEscape", "GetMeOutOfHere", "Jomjom", "ThogrunHorde",
  "OmbassaHorde", "KingBangalash", "Mugthol", "BloodmasterRing", "Mokk",
  "Hatetalon", "MalletZF", "Mukla", "OOX", "KimJaelIndeed",
  "Kromgrul", "Hakkar", "StonesThatBindUs", "MatterOfTime", "ShadowLordFeldan",
  "SummoningThePrincess", "GorishiHiveQueen", "OverseerMaltorius", "MercutioFilthgorger", "HighChiefWinterfall",
  "Deathclasp"
}

---------------------------------------
-- Achievement List Builders
---------------------------------------

-- Classic Dungeon Master - requires all dungeon achievements (any variation counts)
-- RFC and ROL are Horde-only, STOCK and HOT are Alliance-only
local function GetClassicDungeonMasterAchievements()
    local playerFaction = GetPlayerFaction()
    local requiredAchievements = {
        "VC", "WC", "SFK", "BFD", "ESW", "COD", "RFK", "GNOM", "TDC", "SM", "RFD", "KDS", "ULD", 
        "ZF", "MARA", "AP", "ST", "BMH", "BRD", "LBRS", "SHT", "UBRS", "STRAT", "DM", "SCHOLO"
    }
    
    -- Add faction-specific dungeons
    if playerFaction == FACTION_HORDE then
        table_insert(requiredAchievements, 1, "RFC")  -- Add at the beginning
        table_insert(requiredAchievements, 3, "ROL")  -- Add after VC
    elseif playerFaction == FACTION_ALLIANCE then
        table_insert(requiredAchievements, 1, "HOT")  -- Add at the beginning
        table_insert(requiredAchievements, 6, "STOCK")  -- Add after BFD
    end
    
    return requiredAchievements
end

local function GetQuestMasterAchievements()
    local playerFaction = GetPlayerFaction()
    
    if playerFaction == FACTION_ALLIANCE then
        return QUEST_ALLIANCE_ORDERED
    elseif playerFaction == FACTION_HORDE then
        return QUEST_HORDE_ORDERED
    end
    return {}
end

-- Core Reputation Master - requires all 4 core faction reputation achievements
local function GetCoreReputationMasterAchievements()
    local playerFaction = GetPlayerFaction()
    if playerFaction == FACTION_ALLIANCE then
        return {
            "Stormwind", "Darnassus", "Ironforge", "Gnomeregan Exiles"
        }
    elseif playerFaction == FACTION_HORDE then
        return {
            "Orgrimmar", "Thunder Bluff", "Undercity", "Darkspear Trolls"
        }
    end
    return {}
end

-- Raid Master - requires all raid achievements
local function GetRaidMasterAchievements()
    return {
        --"MC", "ONY", "BWL", "ZG", "AQ20", "AQ40", "NAXX"
        "ONY", "HYJAL", "BARROW"
    }
end

-- Secondary Profession Master - requires First Aid, Fishing, Cooking to 300
local function GetSecondaryProfessionMasterAchievements()
    return {
        "Profession_FirstAid_300",  -- Artisan First Aid
        "Profession_Fishing_300",   -- Artisan Fishing
        "Profession_Cooking_300"    -- Artisan Cooking
    }
end

---------------------------------------
-- Build Achievement Lists
---------------------------------------
local classicDungeons = GetClassicDungeonMasterAchievements()
local coreRepAchievements = GetCoreReputationMasterAchievements()
local raidAchievements = GetRaidMasterAchievements()
local secondaryProfAchievements = GetSecondaryProfessionMasterAchievements()
local continentExplorationAchievements = {"ExploreKalimdor", "ExploreEasternKingdoms"}

-- Explore Azeroth (62053): criteria are Explore Eastern Kingdoms + Explore Kalimdor.
local EXPLORE_AZEROTH_NATIVE_ID = 62053
local IsNativeAchievementEarnedByMe = (addon and addon.IsNativeAchievementEarnedByMe)

if addon and addon.SetZoneNativeExplorationId then
  addon.SetZoneNativeExplorationId("Azeroth", EXPLORE_AZEROTH_NATIVE_ID)
end

---------------------------------------
-- Meta Achievement Definitions
---------------------------------------

local MetaAchievements = {
  {
    achId = "DungeonMeta",
    title = "The Dungeon Master",
    tooltip = "Complete all dungeon achievements (any variation).",
    icon = 255345,
    points = 100,
    requiredAchievements = classicDungeons,
    achievementOrder = classicDungeons,
    acceptAnyVariation = true,
  },
  {
    achId = "QuestMeta",
    title = "The Diplomat",
    tooltip = "Complete all quest-related achievements",
    icon = 311945,
    points = 100,
    requiredAchievements = nil, -- Will be set at registration time after sorting
    achievementOrder = nil -- Will be set at registration time after sorting
  },
  {
    achId = "CoreRepMeta",
    title = "The Ambassador",
    tooltip = "Earn exalted reputation with all home cities",
    icon = 236685,
    points = 100,
    requiredAchievements = coreRepAchievements,
    achievementOrder = coreRepAchievements
  },
  {
    achId = "RaidMeta",
    title = "The Raider",
    tooltip = "Complete all raid achievements",
    icon = 255346,
    points = 100,
    requiredAchievements = raidAchievements,
    achievementOrder = raidAchievements
  },
  {
    achId = "ExplorationMeta",
    title = "The Explorer",
    tooltip = "Complete all continent exploration achievements",
    icon = 237381,
    points = 100,
    -- Tooltip still lists HCA continent achs; completion follows native Explore Azeroth.
    requiredAchievements = continentExplorationAchievements,
    achievementOrder = continentExplorationAchievements,
    nativeAchievementId = EXPLORE_AZEROTH_NATIVE_ID,
    customIsCompleted = function()
      return IsNativeAchievementEarnedByMe and IsNativeAchievementEarnedByMe(EXPLORE_AZEROTH_NATIVE_ID)
    end,
  },
  {
    achId = "SecoProfMeta",
    title = "The Scholar",
    tooltip = "Reach 300 skill in all secondary professions",
    icon = 237570,
    points = 100,
    requiredAchievements = secondaryProfAchievements,
    achievementOrder = secondaryProfAchievements
  },
  {
    achId = "Meta",
    title = "Metalomaniac",
    tooltip = "Complete all meta achievements",
    icon = 255343,
    points = 500,
    requiredAchievements = {"DungeonMeta", "QuestMeta", "CoreRepMeta", "ExplorationMeta", "SecoProfMeta"},
    achievementOrder = {"DungeonMeta", "QuestMeta", "CoreRepMeta", "ExplorationMeta", "SecoProfMeta"}
  }
}

---------------------------------------
-- Registration
---------------------------------------

-- Defer registration until PLAYER_LOGIN to prevent load timeouts
if addon then
  addon.RegistrationQueue = addon.RegistrationQueue or {}
  local queue = addon.RegistrationQueue
  local MetaCommon = addon and addon.MetaCommon
  if MetaCommon and MetaCommon.registerMetaAchievement then
    for _, meta in ipairs(MetaAchievements) do
      table_insert(queue, function()
        if meta.achId == "QuestMeta" then
          local questAchievements = GetQuestMasterAchievements()
          meta.requiredAchievements = questAchievements
          meta.achievementOrder = questAchievements
        end
        MetaCommon.registerMetaAchievement(meta)
      end)
    end
  end
end
