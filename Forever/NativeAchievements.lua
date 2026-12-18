-- Shared Forever Legacy-achievement queries.
-- Exploration, raids, and later catalogs use these instead of calling the API themselves.
-- completed (GetAchievementInfo arg 4) can be account-wide; wasEarnedByMe (arg 13) is this character.
-- Criteria completed (GetAchievementCriteriaInfo arg 3) is this character.

local addonName, addon = ...
if not addon then return end

local NativeTrackedAchievementIds = {}

local function TrackNativeAchievementId(nativeAchievementId)
    local id = tonumber(nativeAchievementId)
    if id then
        NativeTrackedAchievementIds[id] = true
    end
end

local function IsNativeAchievementEarnedByMe(nativeAchievementId)
    if not nativeAchievementId or type(GetAchievementInfo) ~= "function" then
        return false
    end
    local _, _, _, completed, _, _, _, _, _, _, _, _, wasEarnedByMe = GetAchievementInfo(nativeAchievementId)
    return completed == true and wasEarnedByMe == true
end

-- Criteria in achievement order. Callers that want a different order sort their own copy.
local function GetNativeAchievementCriteriaDetails(achievementId)
    achievementId = tonumber(achievementId)
    if not achievementId or type(GetAchievementNumCriteria) ~= "function" or type(GetAchievementCriteriaInfo) ~= "function" then
        return nil
    end
    local okNum, numCriteria = pcall(GetAchievementNumCriteria, achievementId)
    if not okNum or type(numCriteria) ~= "number" or numCriteria < 1 then
        return nil
    end
    local details = {}
    for i = 1, numCriteria do
        local ok, criteriaString, _, completed = pcall(GetAchievementCriteriaInfo, achievementId, i)
        if ok and type(criteriaString) == "string" and criteriaString ~= "" then
            details[#details + 1] = {
                name = criteriaString,
                discovered = completed == true,
            }
        end
    end
    if #details == 0 then
        return nil
    end
    return details
end

local function IsNativeAchievementCriteriaCompleted(achievementId, criteriaName)
    if type(criteriaName) ~= "string" or criteriaName == "" then
        return false
    end
    local details = GetNativeAchievementCriteriaDetails(achievementId)
    if not details then
        return false
    end
    for i = 1, #details do
        if details[i].name == criteriaName then
            return details[i].discovered == true
        end
    end
    return false
end

addon.TrackNativeAchievementId = TrackNativeAchievementId
addon.IsNativeAchievementEarnedByMe = IsNativeAchievementEarnedByMe
addon.GetNativeAchievementCriteriaDetails = GetNativeAchievementCriteriaDetails
addon.IsNativeAchievementCriteriaCompleted = IsNativeAchievementCriteriaCompleted

-- ACHIEVEMENT_EARNED is filtered to registered native IDs.
-- CRITERIA_UPDATE stays unfiltered; other Legacy criteria are rare, and the pass is debounced.
local criteriaRefreshPending = false
local criteriaRefreshFrame = CreateFrame("Frame")
criteriaRefreshFrame:RegisterEvent("CRITERIA_UPDATE")
criteriaRefreshFrame:RegisterEvent("ACHIEVEMENT_EARNED")
criteriaRefreshFrame:SetScript("OnEvent", function(_, event, arg1)
    if event == "ACHIEVEMENT_EARNED" and not NativeTrackedAchievementIds[tonumber(arg1)] then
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
