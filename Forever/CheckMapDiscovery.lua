-- CheckMapDiscovery.lua (Forever)
-- Explore progress comes from native Legacy criteria via SetZoneNativeExplorationId.
-- Fog/coords are only kept for leftovers without a native explore achievement.

local addonName, addon = ...
local C_MapExplorationInfo = C_MapExplorationInfo
local table_insert = table.insert
local table_sort = table.sort
local string_format = string.format

-- zoneName -> nativeAchievementId, and id -> true for earn events
local ZoneNativeAchievementIds = {}
local NativeExplorationAchievementIds = {}

-- Fog fallback only (no native explore ID).
local ZoneMapIDs = {
    ["Zephra's Isle"] = 2521,
}

local LocationMap = {
    ["Zephra's Isle"] = {
        ["Valanaar"] = {x = 0.62, y = 0.77},
        ["Overlook Standing Stones"] = {x = 0.48, y = 0.69},
        ["Windfield Orchard"] = {x = 0.47, y = 0.82},
        ["Gustberry Lowlands"] = {x = 0.63, y = 0.67},
        ["Falaath Village"] = {x = 0.50, y = 0.56},
        ["Shen'dar Village"] = {x = 0.46, y = 0.44},
        ["Shen'dar Highlands"] = {x = 0.37, y = 0.51},
        ["Windsong Standing Stones"] = {x = 0.46, y = 0.39},
        ["West Pylong Watchtower"] = {x = 0.40, y = 0.63},
        ["East Pylong Watchtower"] = {x = 0.69, y = 0.67},
        ["Thendal Village"] = {x = 0.42, y = 0.22},
        ["Shrine of Akir"] = {x = 0.61, y = 0.51},
        ["Rohashi Spires"] = {x = 0.71, y = 0.50}, -- may not be available as it's floating spires through a portal
        ["Shadowgale Forest"] = {x = 0.59, y = 0.38},
        ["Ruins of Bana'Aethal"] = {x = 0.59, y = 0.30},
        ["Windsong Lake"] = {x = 0.52, y = 0.47},
        ["Fairweather Stables"] = {x = 0.54, y = 0.81},
    },
}

local function SetZoneNativeExplorationId(zoneName, nativeAchievementId)
    local id = tonumber(nativeAchievementId)
    if type(zoneName) ~= "string" or zoneName == "" or not id then
        return
    end
    ZoneNativeAchievementIds[zoneName] = id
    NativeExplorationAchievementIds[id] = true
end

-- completed (4) can be account-wide; wasEarnedByMe (13) is this character.
local function IsNativeAchievementEarnedByMe(nativeAchievementId)
    if not nativeAchievementId or type(GetAchievementInfo) ~= "function" then
        return false
    end
    local _, _, _, completed, _, _, _, _, _, _, _, _, wasEarnedByMe = GetAchievementInfo(nativeAchievementId)
    return completed == true and wasEarnedByMe == true
end

local function ResolveZoneName(zone)
    if type(zone) == "string" then
        return zone, ZoneMapIDs[zone], nil
    end
    if type(zone) == "number" then
        for name, id in pairs(ZoneMapIDs) do
            if id == zone then
                return name, zone, nil
            end
        end
        -- Native zones are registered by name only; mapID lookup is fog-fallback only.
        return nil, zone, "Unknown mapID: " .. tostring(zone)
    end
    return nil, nil, "Zone must be a string (zone name) or number (mapID)"
end

local function GetNativeExplorationDetails(achievementId, zoneName)
    if type(GetAchievementNumCriteria) ~= "function" or type(GetAchievementCriteriaInfo) ~= "function" then
        return nil, "Achievement criteria API not available", 0, 0, zoneName, achievementId
    end

    local okNum, numCriteria = pcall(GetAchievementNumCriteria, achievementId)
    if not okNum or type(numCriteria) ~= "number" or numCriteria < 1 then
        return nil, "No criteria for achievement: " .. tostring(achievementId), 0, 0, zoneName, achievementId
    end

    local details = {}
    local discoveredCount = 0
    for i = 1, numCriteria do
        local ok, criteriaString, _, completed = pcall(GetAchievementCriteriaInfo, achievementId, i)
        if ok and criteriaString then
            local isDone = completed == true
            if isDone then
                discoveredCount = discoveredCount + 1
            end
            table_insert(details, {
                name = criteriaString,
                discovered = isDone,
            })
        end
    end

    table_sort(details, function(a, b)
        return tostring(a.name or "") < tostring(b.name or "")
    end)

    return details, nil, discoveredCount, #details, zoneName, achievementId
end

local function IsExploredAtPosition(mapID, x, y)
    if not C_MapExplorationInfo or not C_MapExplorationInfo.GetExploredAreaIDsAtPosition or not CreateVector2D then
        return false
    end
    local exploredAreaIDs = C_MapExplorationInfo.GetExploredAreaIDsAtPosition(mapID, CreateVector2D(x, y))
    if exploredAreaIDs and type(exploredAreaIDs) == "table" then
        for _ in pairs(exploredAreaIDs) do
            return true
        end
    end
    return false
end

local function GetFogDiscoveryDetails(zoneName, mapID)
    local locations = LocationMap[zoneName]
    if not locations then
        return nil, "No locations defined for zone: " .. tostring(zoneName), 0, 0, zoneName, mapID
    end
    if not mapID then
        return nil, "Could not determine mapID for zone: " .. tostring(zoneName), 0, 0, zoneName, nil
    end
    if not C_MapExplorationInfo or not C_MapExplorationInfo.GetExploredAreaIDsAtPosition then
        return nil, "Map exploration API not available", 0, 0, zoneName, mapID
    end
    if not CreateVector2D then
        return nil, "CreateVector2D function not available", 0, 0, zoneName, mapID
    end

    local details = {}
    local discoveredCount = 0
    for locationName, coords in pairs(locations) do
        local discovered = IsExploredAtPosition(mapID, coords.x, coords.y)
        if discovered then
            discoveredCount = discoveredCount + 1
        end
        table_insert(details, {
            name = locationName,
            discovered = discovered,
            x = coords.x,
            y = coords.y,
        })
    end

    table_sort(details, function(a, b)
        return tostring(a.name or "") < tostring(b.name or "")
    end)

    return details, nil, discoveredCount, #details, zoneName, mapID
end

local function GetZoneDiscoveryDetails(zone)
    local zoneName, mapID, resolveErr = ResolveZoneName(zone)
    if not zoneName then
        return nil, resolveErr or "Unknown zone", 0, 0, nil, mapID
    end

    local nativeId = ZoneNativeAchievementIds[zoneName]
    if nativeId then
        return GetNativeExplorationDetails(nativeId, zoneName)
    end

    return GetFogDiscoveryDetails(zoneName, mapID or ZoneMapIDs[zoneName])
end

local function CheckZoneDiscovery(zone, threshold)
    threshold = threshold or 1.0

    local details, err, discoveredCount, totalCount, zoneName, mapID = GetZoneDiscoveryDetails(zone)
    if err then
        return false, err, discoveredCount, totalCount
    end
    if totalCount == 0 then
        return false, "No locations defined for zone: " .. tostring(zoneName), 0, 0
    end

    local percentage = discoveredCount / totalCount
    local isDiscovered = percentage >= threshold
    local message = nil
    if not isDiscovered then
        message = string_format(
            "Zone %s: %d/%d locations discovered (%.1f%%, need %.1f%%)",
            tostring(zoneName or mapID),
            discoveredCount,
            totalCount,
            percentage * 100,
            threshold * 100
        )
    end
    return isDiscovered, message, discoveredCount, totalCount
end

-- Character-scoped criteria completed (arg 3) for a named subzone on a native explore ach.
local function IsNativeExplorationCriteriaCompleted(achievementId, criteriaName)
    achievementId = tonumber(achievementId)
    if not achievementId or type(criteriaName) ~= "string" or criteriaName == "" then
        return false
    end
    if type(GetAchievementNumCriteria) ~= "function" or type(GetAchievementCriteriaInfo) ~= "function" then
        return false
    end
    local okNum, numCriteria = pcall(GetAchievementNumCriteria, achievementId)
    if not okNum or type(numCriteria) ~= "number" then
        return false
    end
    for i = 1, numCriteria do
        local ok, criteriaString, _, completed = pcall(GetAchievementCriteriaInfo, achievementId, i)
        if ok and criteriaString == criteriaName then
            return completed == true
        end
    end
    return false
end

addon.CheckZoneDiscovery = CheckZoneDiscovery
addon.GetZoneDiscoveryDetails = GetZoneDiscoveryDetails
addon.SetZoneNativeExplorationId = SetZoneNativeExplorationId
addon.IsNativeExplorationCriteriaCompleted = IsNativeExplorationCriteriaCompleted
addon.IsNativeAchievementEarnedByMe = IsNativeAchievementEarnedByMe

-- Native explore progress: debounced completion pass only.
-- ACHIEVEMENT_EARNED is filtered to registered explore IDs.
-- CRITERIA_UPDATE is unfiltered (other Legacy criteria are rare); still debounced.
-- No unconditional RefreshAllAchievementPoints — EvaluateCustomCompletions refreshes when something completes.
local criteriaRefreshPending = false
local criteriaRefreshFrame = CreateFrame("Frame")
criteriaRefreshFrame:RegisterEvent("CRITERIA_UPDATE")
criteriaRefreshFrame:RegisterEvent("ACHIEVEMENT_EARNED")
criteriaRefreshFrame:SetScript("OnEvent", function(_, event, arg1)
    if event == "ACHIEVEMENT_EARNED" and not NativeExplorationAchievementIds[tonumber(arg1)] then
        return
    end
    if criteriaRefreshPending then
        return
    end
    criteriaRefreshPending = true
    C_Timer.After(0.5, function()
        criteriaRefreshPending = false
        if addon and type(addon.EvaluateCustomCompletions) == "function" then
            addon.EvaluateCustomCompletions()
        end
    end)
end)
