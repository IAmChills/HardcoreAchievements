local addonName, addon = ...
local CreateFrame = CreateFrame
local C_Timer = C_Timer
local pairs = pairs
local tonumber = tonumber
local type = type
local table_insert = table.insert
local table_sort = table.sort

-- Forever uses C_SkillInfo.*; Classic GetNumSkillLines/GetSkillLineInfo are nil here.
local function GetSkillLineCount()
    if C_SkillInfo and C_SkillInfo.GetNumSkillLines then
        return C_SkillInfo.GetNumSkillLines() or 0
    end
    if GetNumSkillLines then
        return GetNumSkillLines() or 0
    end
    return 0
end

-- Returns skillName, isHeader, skillRank, skillMaxRank, skillLineID (or nils).
local function GetSkillLineAt(index)
    if C_SkillInfo and C_SkillInfo.GetSkillLineInfo then
        local info = C_SkillInfo.GetSkillLineInfo(index)
        if type(info) ~= "table" then
            return nil
        end
        return info.name, info.isHeader == true, info.rank or 0, info.maxRank or 0, tonumber(info.skillID)
    end
    if GetSkillLineInfo then
        local skillName, isHeader, _, skillRank, _, _, skillMaxRank, _, _, _, _, _, _, _, _, _, _, skillLineID = GetSkillLineInfo(index)
        return skillName, isHeader and true or false, skillRank or 0, skillMaxRank or 0, tonumber(skillLineID)
    end
    return nil
end

local ProfessionTracker = {}

-- =========================================================
-- Profession data
-- =========================================================

local ProfessionList = {
    { key = "Alchemy",       skillID = 171, name = "Alchemy",       icon = 136240 },
    { key = "Blacksmithing", skillID = 164, name = "Blacksmithing", icon = 136241 },
    { key = "Enchanting",    skillID = 333, name = "Enchanting",    icon = 136244 },
    { key = "Engineering",   skillID = 202, name = "Engineering",   icon = 136243 },
    { key = "Herbalism",     skillID = 182, name = "Herbalism",     icon = 136246 },
    { key = "Leatherworking",skillID = 165, name = "Leatherworking",icon = 133611 },
    { key = "Mining",        skillID = 186, name = "Mining",        icon = 134708 },
    { key = "Skinning",      skillID = 393, name = "Skinning",      icon = 134366 },
    { key = "Tailoring",     skillID = 197, name = "Tailoring",     icon = 136249 },
    { key = "Cooking",       skillID = 185, name = "Cooking",       icon = 133971, secondary = true },
    { key = "Fishing",       skillID = 356, name = "Fishing",       icon = 136245, secondary = true },
    { key = "FirstAid",      skillID = 129, name = "First Aid",     icon = 135966, secondary = true },
    { key = "Lockpicking",   skillID = 633, name = "Lockpicking",   icon = 134237, secondary = true, class = "ROGUE" },
    { key = "Comprehension", skillID = 3012, name = "Comprehension", icon = 8188276, secondary = true, class = "MAGE" },
 -- { key = "Poisons",       skillID = 40,  name = "Poisons",       icon = 132273, secondary = true },
 -- { key = "Riding",        skillID = 762, name = "Riding",        icon = 132261, secondary = true },
}

local ProfessionByID = {}
local ProfessionNameToID = {}

-- GetSkillLineInfo (Classic) returns localized skillName.
-- Localized labels: Data/Localizations.lua (addon.ProfessionNames).
local function BuildProfessionNameLookup()
    local names = (addon and addon.ProfessionNames) or {}
    local locale = (GetLocale and GetLocale()) or "enUS"
    local forLocale = names[locale]
    local enUS = names.enUS or {}

    local function nameForSkill(skillID)
        if forLocale and forLocale[skillID] then
            return forLocale[skillID]
        end
        if enUS[skillID] then
            return enUS[skillID]
        end
        return nil
    end

    for _, entry in ipairs(ProfessionList) do
        entry.shortKey = entry.key or (entry.name:gsub("%s+", ""))
        ProfessionByID[entry.skillID] = entry
        ProfessionNameToID[entry.name] = entry.skillID
        local locName = nameForSkill(entry.skillID) or entry.name
        if type(locName) == "string" and locName ~= "" then
            ProfessionNameToID[locName] = entry.skillID
        end
    end
end

BuildProfessionNameLookup()

-- =========================================================
-- Internal state
-- =========================================================

local ProfessionState = {}    -- [skillID] = { rank, maxRank, known, localizedName }
local ProfessionRows = {}     -- [skillID] = { rows... }

local function GetCharacterDB()
    local getter = addon and addon.GetCharDB
    if type(getter) == "function" then
        local _, cdb = getter()
        return cdb
    end
    return nil
end

local function EnsureState(skillID)
    local state = ProfessionState[skillID]
    if not state then
        state = { rank = 0, maxRank = 0, known = false }
        ProfessionState[skillID] = state
    end
    return state
end

---------------------------------------
-- Helper functions
---------------------------------------

-- Calculate if a profession is "known" based on rank/maxRank
local function CalculateKnownState(rank, maxRank)
    return (rank or 0) > 0 or (maxRank or 0) > 0
end

-- Get required rank from achievement definition
local function GetRequiredRank(def)
    return (def and (def.requiredProfessionRank or def.requiredRank)) or 0
end

-- Initialize profession hiddenUntilComplete flag if not already set
local function InitializeProfessionHiddenUntilComplete(row)
    if row._professionHiddenUntilComplete == nil then
        row._professionHiddenUntilComplete = row.hiddenUntilComplete
    end
end

-- =========================================================
-- Public helpers
-- =========================================================

local function GetProfessionList()
    return ProfessionList
end

local function GetSkillRank(skillID)
    local state = ProfessionState[skillID]
    return state and state.rank or 0
end

local function PlayerHasSkill(skillID)
    local state = ProfessionState[skillID]
    return state and state.known or false
end

local function IsRowCompleted(row, cdb)
    if row.completed then
        return true
    end
    local id = row.id or row.achId
    if not id then
        return false
    end
    if cdb and cdb.achievements then
        local rec = cdb.achievements[id]
        if rec and rec.completed then
            return true
        end
    end
    return false
end

local function ApplyFilterIfAvailable()
    local apply = addon and addon.ApplyFilter
    if type(apply) == "function" then
        apply()
        return
    end

    local panel = addon and addon.AchievementPanel
    if panel and panel.achievements then
        for _, row in ipairs(panel.achievements) do
            if row and row.Hide and row.Show then
                if row.hiddenByProfession or (row.hiddenUntilComplete and not row.completed) then
                    row:Hide()
                else
                    row:Show()
                end
            end
        end
    end
end

local function UpdateProfessionRowVisibility(skillID)
    local rows = ProfessionRows[skillID]
    if not rows or #rows == 0 then
        return
    end

    table_sort(rows, function(a, b)
        local defA = a and a._def or {}
        local defB = b and b._def or {}
        local rankA = GetRequiredRank(defA)
        local rankB = GetRequiredRank(defB)
        if rankA == rankB then
            local idA = defA.achId or a.id or ""
            local idB = defB.achId or b.id or ""
            return idA < idB
        end
        return rankA < rankB
    end)

    local state = EnsureState(skillID)
    local cdb = GetCharacterDB()
    local hasKnown = state and state.known

    local nextRowAssigned = false
    local filterNeedsRefresh = false

    for _, row in ipairs(rows) do
        if row and row._def then
            InitializeProfessionHiddenUntilComplete(row)

            local completed = IsRowCompleted(row, cdb)
            local shouldShow = false

            if completed then
                -- Keep every completed tier visible (including after the profession is dropped).
                shouldShow = true
            elseif hasKnown then
                -- Show only the next incomplete tier for a learned profession.
                if not nextRowAssigned then
                    shouldShow = true
                    nextRowAssigned = true
                else
                    shouldShow = false
                end
            else
                -- Unlearned and not completed: hide.
                shouldShow = false
            end

            if shouldShow then
                if row.hiddenByProfession then
                    row.hiddenByProfession = nil
                    filterNeedsRefresh = true
                end
                if row.hiddenUntilComplete and not completed then
                    row.hiddenUntilComplete = false
                    filterNeedsRefresh = true
                end
            else
                if not row.hiddenByProfession then
                    row.hiddenByProfession = true
                    filterNeedsRefresh = true
                end
                local desiredHiddenUntilComplete = row._professionHiddenUntilComplete
                if desiredHiddenUntilComplete == nil then
                    desiredHiddenUntilComplete = row._def.hiddenUntilComplete == true
                end
                if row.hiddenUntilComplete ~= desiredHiddenUntilComplete then
                    row.hiddenUntilComplete = desiredHiddenUntilComplete
                    filterNeedsRefresh = true
                end
            end
        end
    end

    if filterNeedsRefresh then
        ApplyFilterIfAvailable()
    end
end

local function UpdateAllProfessionRowVisibility()
    for skillID, _ in pairs(ProfessionRows) do
        UpdateProfessionRowVisibility(skillID)
    end
end

local function GetCompletionFunction(completeAchievement)
    if type(completeAchievement) == "function" then
        return completeAchievement
    end
    -- Default to MarkRowCompleted (guarded) for restoration paths.
    -- Live gameplay callers should pass CompleteAchievementWithToast explicitly.
    return (addon and addon.MarkRowCompleted) or (addon and addon.CompleteAchievementWithToast)
end

local function EvaluateCompletions(skillID, completeAchievement)
    local rows = ProfessionRows[skillID]
    if not rows then return end

    local cdb = GetCharacterDB()
    if not cdb then
        return
    end

    local complete = GetCompletionFunction(completeAchievement)
    local anyCompleted = false
    for _, row in ipairs(rows) do
        local completionFn = row.customIsCompleted
        if complete and not IsRowCompleted(row, cdb) and type(completionFn) == "function" then
            local ok, result = pcall(completionFn)
            if ok and result == true then
                anyCompleted = complete(row) or anyCompleted
            end
        end
    end

    if anyCompleted and addon and type(addon.RefreshOutleveledAll) == "function" then
        addon.RefreshOutleveledAll()
    end
end

local function RegisterRow(row, def)
    if not row or not def then return end
    local skillID = def.requireProfessionSkillID
    if not skillID then return end

    local achId = row.id or row.achId or def.achId
    ProfessionRows[skillID] = ProfessionRows[skillID] or {}
    if achId then
        for _, existing in ipairs(ProfessionRows[skillID]) do
            if existing and (existing.id == achId or existing.achId == achId) then
                -- Already tracking this achievement (prefer the first/model registration).
                row._professionSkillID = skillID
                return
            end
        end
    end
    table_insert(ProfessionRows[skillID], row)

    row._professionSkillID = skillID
    InitializeProfessionHiddenUntilComplete(row)
    row.hiddenByProfession = true

    UpdateProfessionRowVisibility(skillID)
end

local function NotifyRowCompleted(row)
    if not row then return end
    local def = row._def
    local skillID = (def and def.requireProfessionSkillID) or row._professionSkillID
    if not skillID then return end

    UpdateProfessionRowVisibility(skillID)
end

-- =========================================================
-- Skill scanning
-- =========================================================

local function NotifySkillChanged(skillID, newRank, oldRank, localizedName, completeAchievement)
    local state = EnsureState(skillID)
    state.rank = newRank or state.rank or 0
    state.known = CalculateKnownState(state.rank, state.maxRank)
    if localizedName and localizedName ~= "" then
        state.localizedName = localizedName
    end

    EvaluateCompletions(skillID, completeAchievement)
    UpdateProfessionRowVisibility(skillID)
end

local function ScanSkills(completeAchievement)
    local numLines = GetSkillLineCount()
    if numLines <= 0 then
        return
    end

    local seen = {}
    for index = 1, numLines do
        local skillName, isHeader, skillRank, skillMaxRank, skillLineID = GetSkillLineAt(index)
        if skillName and not isHeader then
            local skillID = skillLineID or ProfessionNameToID[skillName]

            if skillID and ProfessionByID[skillID] then
                seen[skillID] = true
                local state = EnsureState(skillID)
                local oldRank = state.rank or 0
                local oldKnown = state.known

                state.rank = skillRank or 0
                state.maxRank = skillMaxRank or 0
                state.known = CalculateKnownState(state.rank, state.maxRank)

                if skillName ~= "" then
                    state.localizedName = skillName
                end

                if state.known ~= oldKnown or state.rank ~= oldRank then
                    NotifySkillChanged(skillID, state.rank, oldRank, state.localizedName, completeAchievement)
                end
            end
        end
    end

    -- Handle unlearned professions
    for skillID, state in pairs(ProfessionState) do
        if not seen[skillID] and (state.known or (state.rank and state.rank ~= 0)) then
            local oldRank = state.rank or 0
            state.rank = 0
            state.maxRank = 0
            state.known = false
            NotifySkillChanged(skillID, 0, oldRank, nil, completeAchievement)
        end
    end

    UpdateAllProfessionRowVisibility()
end

local function HandleConsoleSkillMessage(message, completeAchievement)
    if type(message) ~= "string" then
        return false
    end

    local skillID, oldRank, newRank = message:match("Skill%s+(%d+)%s+increased%s+from%s+(%d+)%s+to%s+(%d+)")
    if not skillID then
        return false
    end

    skillID = tonumber(skillID)
    oldRank = tonumber(oldRank) or 0
    newRank = tonumber(newRank) or oldRank

    local state = EnsureState(skillID)
    state.rank = newRank
    state.known = true

    NotifySkillChanged(skillID, newRank, oldRank, nil, completeAchievement)
    return true
end

-- =========================================================
-- Event handling
-- =========================================================

local _skillScanPending = false
local eventFrame = CreateFrame("Frame")
eventFrame:RegisterEvent("PLAYER_LOGIN")
eventFrame:RegisterEvent("SKILL_LINES_CHANGED")
eventFrame:RegisterEvent("CHAT_MSG_SKILL")
eventFrame:RegisterEvent("CONSOLE_MESSAGE")
eventFrame:SetScript("OnEvent", function(_, event, ...)
    if event == "PLAYER_LOGIN" then
        -- Delay initial scan slightly to ensure skills are loaded
        C_Timer.After(1, ScanSkills)
    elseif event == "SKILL_LINES_CHANGED" or event == "CHAT_MSG_SKILL" then
        -- Debounce: both events fire in bursts on profession skill-ups.
        if not _skillScanPending then
            _skillScanPending = true
            C_Timer.After(0.1, function()
                _skillScanPending = false
                ScanSkills(addon and addon.CompleteAchievementWithToast)
            end)
        end
    elseif event == "CONSOLE_MESSAGE" then
        local message = ...
        local completeAchievement = addon and addon.CompleteAchievementWithToast
        if not HandleConsoleSkillMessage(message, completeAchievement) then
            if not _skillScanPending then
                _skillScanPending = true
                C_Timer.After(0.1, function()
                    _skillScanPending = false
                    ScanSkills(completeAchievement)
                end)
            end
        end
    end
end)

local function RefreshAll()
    ScanSkills()
    for skillID, state in pairs(ProfessionState) do
        if state.known then
            EvaluateCompletions(skillID)
        end
    end
    UpdateAllProfessionRowVisibility()
end

ProfessionTracker.GetProfessionList = GetProfessionList
ProfessionTracker.GetSkillRank = GetSkillRank
ProfessionTracker.PlayerHasSkill = PlayerHasSkill
ProfessionTracker.RegisterRow = RegisterRow
ProfessionTracker.NotifyRowCompleted = NotifyRowCompleted
ProfessionTracker.RefreshAll = RefreshAll

if addon then
    addon.Profession = ProfessionTracker
    addon.ProfessionList = ProfessionList
end