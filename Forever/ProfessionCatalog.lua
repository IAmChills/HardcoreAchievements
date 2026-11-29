local addonName, addon = ...
local ProfessionList = (addon and addon.ProfessionList) or {}
local GetSkillRank = (addon and addon.Profession and addon.Profession.GetSkillRank)
local thresholds = { 75, 150, 225, 300 }
local table_insert = table.insert
local string_format = string.format

local rankTitles = {
    [75]  = "Apprentice",
    [150] = "Journeyman",
    [225] = "Expert",
    [300] = "Artisan",
}

local pointsByThreshold = {
    [75]  = 10,
    [150] = 25,
    [225] = 50,
    [300] = 100,
}

-- Forever Legacy trade-skill achievement IDs (Journeyman / Expert / Artisan).
local nativeProfessionIds = {
    Alchemy = { [150] = 62012, [225] = 62013, [300] = 62014 },
    Blacksmithing = { [150] = 62015, [225] = 62016, [300] = 62017 },
    Enchanting = { [150] = 62018, [225] = 62019, [300] = 62020 },
    Engineering = { [150] = 62021, [225] = 62022, [300] = 62023 },
    Leatherworking = { [150] = 62024, [225] = 62025, [300] = 62026 },
    Tailoring = { [150] = 62028, [225] = 62029, [300] = 62030 },
}

local function MakeCompletionFunc(skillID, requiredRank)
    return function()
        return GetSkillRank and GetSkillRank(skillID) >= requiredRank
    end
end

if addon then
  addon.RegistrationQueue = addon.RegistrationQueue or {}
  local queue = addon.RegistrationQueue
  local RegisterAchievementDef = addon.RegisterAchievementDef

  for _, profession in ipairs(ProfessionList) do
    local label = profession.name or "Profession"
    local shortKey = profession.shortKey or profession.key or (label:gsub("%s+", ""))
    for _, threshold in ipairs(thresholds) do
      local achId = string_format("Profession_%s_%d", shortKey, threshold)
      local title = string_format("%s %s", rankTitles[threshold] or ("Rank " .. threshold), label)
      local tooltip = string_format("Reach %d skill in %s", threshold, label)
      local byThreshold = nativeProfessionIds[shortKey]
      local nativeId = byThreshold and byThreshold[threshold]

      local def = {
        achId = achId,
        title = title,
        tooltip = tooltip,
        icon = profession.icon or 136116,
        points = pointsByThreshold[threshold] or 5,
        staticPoints = true,
        allowSoloDouble = false,
        requireProfessionSkillID = profession.skillID,
        requiredProfessionRank = threshold,
        professionLabel = label,
        class = profession.class,
        hiddenUntilComplete = true,
        customIsCompleted = MakeCompletionFunc(profession.skillID, threshold),
        isProfession = true,
        nativeAchievementId = nativeId,
      }

      if addon.RegisterCustomAchievement then
        addon.RegisterCustomAchievement(def.achId, nil, def.customIsCompleted)
      end

      table_insert(queue, function()
        if RegisterAchievementDef then
          RegisterAchievementDef(def)
        end
        local CreateAchievementRow = addon and addon.CreateAchievementRow
        local AchievementPanel = addon and addon.AchievementPanel
        if CreateAchievementRow and AchievementPanel then
          CreateAchievementRow(
            AchievementPanel,
            def.achId,
            def.title,
            def.tooltip,
            def.icon,
            def.level,
            def.points or 0,
            nil,
            nil,
            def.staticPoints,
            def.zone,
            def
          )
        end
      end)
    end
  end
end


