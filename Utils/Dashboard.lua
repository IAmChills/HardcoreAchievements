local ADDON_NAME = ...
local DASHBOARD = {}
local DashboardFrame -- Main dashboard frame (standalone window)
local ICON_SIZE = 60
local ICON_PADDING = 12
local GRID_COLS = 7  -- Number of columns in the grid
local GRID_COLS_FOREVER = 10 -- Wider Forever embed can fit more icons per row

local addonName, addon = ...
local UnitClass = UnitClass
local UnitLevel = UnitLevel
local GetLocale = GetLocale
local time = time
local GetTime = GetTime
local GetExpansionLevel = GetExpansionLevel
local IsShiftKeyDown = IsShiftKeyDown
local ChatEdit_GetActiveWindow = ChatEdit_GetActiveWindow
local ChatFrame_OpenChat = ChatFrame_OpenChat
local CloseDropDownMenus = CloseDropDownMenus
local CreateFrame = CreateFrame
local C_PartyInfo = C_PartyInfo
local GameTooltip = GameTooltip
local GetGuildInfo = GetGuildInfo
local GetRealmName = GetRealmName
local InviteUnit = InviteUnit
local IsInGroup = IsInGroup
local IsInRaid = IsInRaid
local ToggleDropDownMenu = ToggleDropDownMenu
local UIDropDownMenu_AddButton = UIDropDownMenu_AddButton
local UIDropDownMenu_CreateInfo = UIDropDownMenu_CreateInfo
local UIDropDownMenu_Initialize = UIDropDownMenu_Initialize
local UnitFactionGroup = UnitFactionGroup
local UnitIsGroupAssistant = UnitIsGroupAssistant
local UnitIsGroupLeader = UnitIsGroupLeader
local UnitName = UnitName
local hooksecurefunc = hooksecurefunc
local UpdateMultiplierText = (addon and addon.UpdateMultiplierText)
local RefreshAllAchievementPoints = (addon and addon.RefreshAllAchievementPoints)
local ShowAchievementTooltip = (addon and addon.ShowAchievementTooltip)
local GetAchievementBracket = (addon and addon.GetAchievementBracket)
local AchievementTracker = (addon and addon.AchievementTracker)
local GetCharDB = (addon and addon.GetCharDB)
local IsRowOutleveledGlobal = (addon and addon.IsRowOutleveled)
local IsSelfFound = (addon and addon.IsSelfFound)
local SetStatusTextOnRow = (addon and addon.SetStatusTextOnRow)
local table_insert = table.insert
local table_sort = table.sort
local string_format = string.format

-- Left-side tab panel (placeholder UI for future category tabs)
local TAB_PANEL_WIDTH = 150
local TAB_BUTTON_HEIGHT = 34
local TAB_BUTTON_GAP = 5
local TAB_HEADER_HEIGHT = (TAB_BUTTON_HEIGHT * 2) + TAB_BUTTON_GAP + 16
local TAB_HEADER_GAP = 6
-- Distance from the frame top to the tab header and the main list. Both must agree, or the tab column
-- and the achievement list start at different heights.
local DASHBOARD_HEADER_INSET = 150
-- Forever embed: extra space under the points/name header so lists clear the filter dropdown.
local FOREVER_CONTENT_EXTRA_INSET = 19
local EMBEDDED_HEADER_INSET = 95
local TAB_BUTTON_TEXTURE = "Interface\\AddOns\\HardcoreAchievements\\Images\\dropdown.png"
local TAB_TEXT_COLOR = { 0.922, 0.871, 0.761 }
local TAB_TEXT_FONT = "GameFontHighlightSmall"
local CHECKBOX_TEXTURE_NORMAL = "Interface\\AddOns\\HardcoreAchievements\\Images\\box.png"
local CHECKBOX_TEXTURE_ACTIVE = "Interface\\AddOns\\HardcoreAchievements\\Images\\box_active.png"
local SETTINGS_ICON_TEXTURE = "Interface\\AddOns\\HardcoreAchievements\\Images\\icon_gear.png"
local LEADERBOARD_ROW_HEIGHT = 24
local LEADERBOARD_HEADER_HEIGHT = 24
local LEADERBOARD_COL_INSET = 4
local LEADERBOARD_OFFLINE_COLOR = { 0.65, 0.65, 0.65 }
local LEADERBOARD_GUILD_BRIGHT_GREEN = { 0.25, 1, 0.25 }
local LEADERBOARD_DEAD_COLOR = { 0.95, 0.26, 0.21 }
local LEADERBOARD_WHITE = "|cffffffff"

local function GetPlayerClassColor()
    local _, class = UnitClass("player")
    if class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[class] then
        local color = RAID_CLASS_COLORS[class]
        return color.r, color.g, color.b
    end
    return 1, 1, 1
end

local function ApplyDropdownBorder(frame)
    if not frame then
        return
    end

    local background = frame.__HCABackground
    if not background then
        background = frame:CreateTexture(nil, "BACKGROUND")
        frame.__HCABackground = background
    end

    local border = frame.__HCAThinBorder
    if not border then
        border = CreateFrame("Frame", nil, frame)
        frame.__HCAThinBorder = border
        border:SetAllPoints(frame)

        border.top = border:CreateTexture(nil, "OVERLAY")
        border.top:SetPoint("TOPLEFT", 10, 0)
        border.top:SetPoint("TOPRIGHT", -11, 0)
        border.top:SetHeight(1)

        border.bottom = border:CreateTexture(nil, "OVERLAY")
        border.bottom:SetPoint("BOTTOMLEFT", 10, 0)
        border.bottom:SetPoint("BOTTOMRIGHT", -11, 0)
        border.bottom:SetHeight(1)

        border.left = border:CreateTexture(nil, "OVERLAY")
        border.left:SetPoint("TOPLEFT", 10, 0)
        border.left:SetPoint("BOTTOMLEFT", -12, 0)
        border.left:SetWidth(1)

        border.right = border:CreateTexture(nil, "OVERLAY")
        border.right:SetPoint("TOPRIGHT", -11, 0)
        border.right:SetPoint("BOTTOMRIGHT", -11, 0)
        border.right:SetWidth(1)
    end

    local existingBackground = frame.__HCABackground
    local existingBorder = frame.__HCAThinBorder

    local regions = { frame:GetRegions() }
    for _, region in ipairs(regions) do
        if region and region:IsObjectType("Texture") then
            if region ~= existingBackground
                and (not existingBorder or (region ~= existingBorder.top and region ~= existingBorder.bottom and region ~= existingBorder.left and region ~= existingBorder.right)) then
                region:SetTexture(nil)
                region:SetAlpha(0)
            end
        end
    end

    background:ClearAllPoints()
    background:SetPoint("TOPLEFT", frame, "TOPLEFT", 10, -1)
    background:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -10, 1)
    background:SetColorTexture(0, 0, 0, 0.96)
    background:Show()

    border:SetFrameLevel(frame:GetFrameLevel() + 1)
    border.top:SetColorTexture(0.4, 0.4, 0.4, 1)
    border.bottom:SetColorTexture(0.4, 0.4, 0.4, 1)
    border.left:SetColorTexture(0.4, 0.4, 0.4, 1)
    border.right:SetColorTexture(0.4, 0.4, 0.4, 1)
    border:Show()
end

-- Status filters are now stored in database via FilterDropdown.GetStatusFilterStates()

local POINTS_FONT_PATH = "Interface\\AddOns\\HardcoreAchievements\\Fonts\\friz-quadrata-regular.ttf"

-- Minimal scrollbar styling: a thin class-colored line (thumb) with no bulky UI.
-- Classic/TBC: UIPanelScrollFrameTemplate already wires scrolling. This only restyles
-- that Slider into a thin class-colored thumb. Forever skips it (Track / SetScrollPercentage).
local function ApplyClassLineScrollbar(scrollFrame, xInset)
  local bar = scrollFrame and scrollFrame.ScrollBar
  if not bar or bar.SetScrollPercentage or bar.Track then
    return
  end

  xInset = tonumber(xInset) or 2
  bar:ClearAllPoints()
  bar:SetPoint("TOPLEFT", scrollFrame, "TOPRIGHT", -xInset, -16)
  bar:SetPoint("BOTTOMLEFT", scrollFrame, "BOTTOMRIGHT", -xInset, 16)
  bar:SetWidth(6)
  bar:SetAlpha(0.9)

  if bar._hcaClassLine then
    return
  end
  bar._hcaClassLine = true

  local function hideButton(btn)
    if not btn then return end
    btn:Hide()
    btn:EnableMouse(false)
    btn:SetScript("OnShow", btn.Hide)
  end
  hideButton(bar.ScrollUpButton or bar.UpButton)
  hideButton(bar.ScrollDownButton or bar.DownButton)

  local thumb = bar.GetThumbTexture and bar:GetThumbTexture()
  local regions = { bar:GetRegions() }
  for i = 1, #regions do
    local region = regions[i]
    if region and region ~= thumb and region.IsObjectType and region:IsObjectType("Texture") then
      region:SetTexture(nil)
      region:SetAlpha(0)
    end
  end

  if thumb then
    local r, g, b = GetPlayerClassColor()
    thumb:SetTexture("Interface\\Buttons\\WHITE8x8")
    thumb:SetTexCoord(0, 1, 0, 1)
    thumb:SetVertexColor(r, g, b)
    thumb:SetAlpha(0.95)
    thumb:SetWidth(2)
  end
end

-- Forever list is still a classic UIPanel ScrollFrame, not WowScrollBoxList.
-- ScrollUtil.InitScrollFrameWithScrollBar is the Blizzard helper for that pairing.
local function HideClassicScrollBar(scroll)
  if not scroll then
    return
  end
  local oldBar = scroll._hcaClassicScrollBar or scroll.ScrollBar
  if not oldBar or oldBar == DashboardFrame._hcaRetailScrollBar then
    return
  end
  oldBar:Hide()
  oldBar:SetAlpha(0)
  oldBar:EnableMouse(false)
  oldBar:SetScript("OnShow", oldBar.Hide)
  if oldBar.SetWidth then
    oldBar:SetWidth(1)
  end
  if oldBar.ScrollUpButton then oldBar.ScrollUpButton:Hide() end
  if oldBar.ScrollDownButton then oldBar.ScrollDownButton:Hide() end
  if oldBar.ThumbTexture then oldBar.ThumbTexture:Hide() end
  scroll._hcaClassicScrollBar = oldBar
end

local function ApplyForeverRetailScrollBar()
  if not DashboardFrame or not DashboardFrame._hcaLegacyEmbedded or not DashboardFrame.Scroll then
    return
  end
  if not (ScrollUtil and ScrollUtil.InitScrollFrameWithScrollBar) then
    return
  end

  local scroll = DashboardFrame.Scroll
  HideClassicScrollBar(scroll)

  local bar = DashboardFrame._hcaRetailScrollBar
  if not bar then
    local ok, created = pcall(CreateFrame, "EventFrame", nil, DashboardFrame, "MinimalScrollBar")
    if not ok or not created then
      return
    end
    bar = created
    if CallbackRegistryMixin and type(CallbackRegistryMixin.OnLoad) == "function" and not bar.executingEvents then
      pcall(CallbackRegistryMixin.OnLoad, bar)
    end
    if type(bar.OnLoad) == "function" then
      pcall(bar.OnLoad, bar)
    end
    DashboardFrame._hcaRetailScrollBar = bar
  end

  bar:SetParent(DashboardFrame)
  bar:ClearAllPoints()
  bar:SetPoint("TOPRIGHT", scroll, "TOPRIGHT", 10, -2)
  bar:SetPoint("BOTTOMRIGHT", scroll, "BOTTOMRIGHT", 10, 2)
  bar:SetFrameStrata(scroll:GetFrameStrata() or "MEDIUM")
  bar:SetFrameLevel((scroll:GetFrameLevel() or 1) + 20)
  bar:Show()

  if not scroll._hcaRetailScrollHooks then
    scroll._hcaRetailScrollHooks = true
    ScrollUtil.InitScrollFrameWithScrollBar(scroll, bar)
  end
end

-- Map class tokens to their icon variants
local classIconTextures = {
  WARRIOR   = "Interface\\AddOns\\HardcoreAchievements\\Images\\Class_WARRIOR.png",
  PALADIN   = "Interface\\AddOns\\HardcoreAchievements\\Images\\Class_PALADIN.png",
  HUNTER    = "Interface\\AddOns\\HardcoreAchievements\\Images\\Class_HUNTER.png",
  ROGUE     = "Interface\\AddOns\\HardcoreAchievements\\Images\\Class_ROGUE.png",
  PRIEST    = "Interface\\AddOns\\HardcoreAchievements\\Images\\Class_PRIEST.png",
  SHAMAN    = "Interface\\AddOns\\HardcoreAchievements\\Images\\Class_SHAMAN.png",
  MAGE      = "Interface\\AddOns\\HardcoreAchievements\\Images\\Class_MAGE.png",
  WARLOCK   = "Interface\\AddOns\\HardcoreAchievements\\Images\\Class_WARLOCK.png",
  DRUID     = "Interface\\AddOns\\HardcoreAchievements\\Images\\Class_DRUID.png",
}

local function GetClassIconTexture(classToken)
  if classToken and classIconTextures[classToken] then
    return classIconTextures[classToken]
  end

  return "Interface\\AddOns\\HardcoreAchievements\\Images\\class_icon.png"
end

-- Map class tokens to their background textures
local CLASS_BACKGROUND_MAP = {
  WARRIOR = "Interface\\AddOns\\HardcoreAchievements\\Images\\bg_warrior.png",
  PALADIN = "Interface\\AddOns\\HardcoreAchievements\\Images\\bg_pally.png",
  HUNTER = "Interface\\AddOns\\HardcoreAchievements\\Images\\bg_hunter.png",
  ROGUE = "Interface\\AddOns\\HardcoreAchievements\\Images\\bg_rogue.png",
  PRIEST = "Interface\\AddOns\\HardcoreAchievements\\Images\\bg_priest.png",
  SHAMAN = "Interface\\AddOns\\HardcoreAchievements\\Images\\bg_shaman.png",
  MAGE = "Interface\\AddOns\\HardcoreAchievements\\Images\\bg_mage.png",
  WARLOCK = "Interface\\AddOns\\HardcoreAchievements\\Images\\bg_warlock.png",
  DRUID = "Interface\\AddOns\\HardcoreAchievements\\Images\\bg_druid.png",
}

local CLASS_BACKGROUND_ASPECT_RATIO = 1200 / 700

local function GetClassBackgroundTexture()
  local _, classFileName = UnitClass("player")
  if classFileName and CLASS_BACKGROUND_MAP[classFileName] then
    return CLASS_BACKGROUND_MAP[classFileName]
  end
  return "Interface\\DialogFrame\\UI-DialogBox-Background"
end

local function UpdateDashboardClassBackground()
  if not DashboardFrame or not DashboardFrame.ClassBackground then
    return
  end

  if DashboardFrame._hcaLegacyEmbedded then
    DashboardFrame.ClassBackground:Hide()
    if DashboardFrame.SetBackdrop then
      DashboardFrame:SetBackdrop(nil)
    end
    return
  end

  local texturePath = GetClassBackgroundTexture()
  DashboardFrame.ClassBackground:SetTexture(texturePath)
  DashboardFrame.ClassBackground:SetTexCoord(0, 1, 0, 1)
  
  local frameHeight = DashboardFrame:GetHeight()
  DashboardFrame.ClassBackground:ClearAllPoints()
  DashboardFrame.ClassBackground:SetPoint("CENTER", DashboardFrame, "CENTER", 0, 0)
  DashboardFrame.ClassBackground:SetSize(frameHeight * CLASS_BACKGROUND_ASPECT_RATIO, frameHeight)
  
  -- Update backdrop border
  if DashboardFrame.SetBackdrop then
    DashboardFrame:SetBackdrop({
      edgeFile = "Interface\\Buttons\\WHITE8x8",
      tile = false,
      edgeSize = 2,
      insets = { left = 0, right = 0, top = 0, bottom = 0 },
    })
    DashboardFrame:SetBackdropBorderColor(0, 0, 0, 1)
  end
end

local function UpdateDashboardClassIcon()
  if not DashboardFrame or not DashboardFrame.ClassIcon then
    return
  end

  local _, classToken = UnitClass("player")
  local texture = GetClassIconTexture(classToken)

  DashboardFrame.ClassIcon:SetTexture(texture)
end

-- Helper function to strip color codes from text (for shadow text)
local function StripColorCodes(text)
    if not text or type(text) ~= "string" then return text end
    -- Remove |cAARRGGBB color start codes and |r color end codes
    return text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
end

-- Helper function to check if modern rows is enabled
local function IsModernRowsEnabled()
    if type(GetCharDB) == "function" then
        local _, cdb = GetCharDB()
        if cdb then
            cdb.settings = cdb.settings or {}
            if cdb.settings.modernRows == nil then
                cdb.settings.modernRows = true
                return true
            end
            return cdb.settings.modernRows == true
        end
    end
    return false
end

local function UpdateLayoutCheckboxes(useModernRows)
    if DashboardFrame and DashboardFrame.LayoutListCheckbox then
        DashboardFrame.LayoutListCheckbox:SetChecked(useModernRows)
    end
    if DashboardFrame and DashboardFrame.LayoutGridCheckbox then
        DashboardFrame.LayoutGridCheckbox:SetChecked(not useModernRows)
    end
end

-- Use FilterDropdown for checkbox filtering logic
local FilterDropdown = (addon and addon.FilterDropdown)
local function ShouldShowByCheckboxFilter(def, isCompleted, checkboxIndex, variationType)
    if FilterDropdown and FilterDropdown.ShouldShowByCheckboxFilter then
        return FilterDropdown.ShouldShowByCheckboxFilter(def, isCompleted, checkboxIndex, variationType)
    end
    return true -- Fallback to showing if FilterDropdown not available
end

-- Solo/Duo/Trio dungeon variations: hidden unless their dashboard filter is checked.
-- Dedicated dungeon_solo/duo/trio tabs skip this gate (tab already scopes the category).
local function ShouldShowDashboardDungeonVariation(def, isCompleted)
    if not def or not def.isVariation then
        return true
    end
    local key = (DashboardFrame and DashboardFrame.SelectedTabKey) or "all"
    if key == "dungeon_solo" or key == "dungeon_duo" or key == "dungeon_trio" then
        return true
    end
    return ShouldShowByCheckboxFilter(def, isCompleted, nil, def.variationType)
end

local function GetDashboardStatusFilters()
    if FilterDropdown and FilterDropdown.GetStatusFilterStatesFromDropdown and DashboardFrame and DashboardFrame.filterDropdown then
        local states = FilterDropdown:GetStatusFilterStatesFromDropdown(DashboardFrame.filterDropdown)
        if type(states) == "table" then
            return states[1] ~= false, states[2] ~= false, states[3] ~= false
        end
    end
    if FilterDropdown and FilterDropdown.GetStatusFilterStates then
        local states = FilterDropdown.GetStatusFilterStates()
        if type(states) == "table" then
            return states[1] ~= false, states[2] ~= false, states[3] ~= false
        end
    end
    return true, true, true
end

local function ShouldShowDashboardStatusFilterDropdown()
    local key = (DashboardFrame and DashboardFrame.SelectedTabKey) or "summary"
    return key ~= "summary" and key ~= "leaderboard" and key ~= "log"
end

local function UpdateDashboardStatusFilterVisibility()
    if not DashboardFrame or not DashboardFrame.filterDropdown then
        return
    end
    if ShouldShowDashboardStatusFilterDropdown() then
        DashboardFrame.filterDropdown:Show()
    else
        DashboardFrame.filterDropdown:Hide()
    end
end

-- Category filtering via new left-side tabs (DashboardFrame.SelectedTabKey)
local function ShouldShowBySelectedTab(def)
  if not def then return true end
  local key = (DashboardFrame and DashboardFrame.SelectedTabKey) or "all"

  if key == "all" then return true end
  if key == "quest" then return def.isQuest == true end
  if key == "dungeon" then return def.isDungeon == true and def.isVariation ~= true end
  if key == "heroic_dungeon" then return def.isHeroicDungeon == true end
  if key == "raid" then return def.isRaid == true end
  if key == "profession" then return def.isProfession == true end
  if key == "meta" then return def.isMeta == true end
  if key == "reputation" then return def.isReputation == true end
  if key == "exploration" then return def.isExploration == true end
  if key == "gear_sets" then return def.isDungeonSet == true end
  if key == "dungeon_solo" then return def.isVariation == true and def.variationType == "Solo" end
  if key == "dungeon_duo" then return def.isVariation == true and def.variationType == "Duo" end
  if key == "dungeon_trio" then return def.isVariation == true and def.variationType == "Trio" end
  if key == "ridiculous" then return def.isRidiculous == true end
  if key == "secret" then return def.isSecret == true end
  if key == "guild" then return def.isGuildFirst == true end
  if key == "log" then return false end
  if key == "leaderboard" then return false end

  return true
end

local function DefMatchesTabKey(def, key)
  if not def then return false end
  key = key or "all"
  if key == "all" then return true end
  if key == "quest" then return def.isQuest == true end
  if key == "dungeon" then return def.isDungeon == true and def.isVariation ~= true end
  if key == "heroic_dungeon" then return def.isHeroicDungeon == true end
  if key == "raid" then return def.isRaid == true end
  if key == "profession" then return def.isProfession == true end
  if key == "meta" then return def.isMeta == true end
  if key == "reputation" then return def.isReputation == true end
  if key == "exploration" then return def.isExploration == true end
  if key == "gear_sets" then return def.isDungeonSet == true end
  if key == "dungeon_solo" then return def.isVariation == true and def.variationType == "Solo" end
  if key == "dungeon_duo" then return def.isVariation == true and def.variationType == "Duo" end
  if key == "dungeon_trio" then return def.isVariation == true and def.variationType == "Trio" end
  if key == "ridiculous" then return def.isRidiculous == true end
  if key == "secret" then return def.isSecret == true end
  if key == "guild" then return def.isGuildFirst == true end
  if key == "log" then return false end
  if key == "leaderboard" then return false end
  return false
end

local function ApplyCustomCheckboxTextures(checkbox)
    if not checkbox then return end

    checkbox:SetNormalTexture(CHECKBOX_TEXTURE_NORMAL)
    checkbox:SetPushedTexture(CHECKBOX_TEXTURE_NORMAL)
    checkbox:SetHighlightTexture(CHECKBOX_TEXTURE_NORMAL, "ADD")
    checkbox:SetCheckedTexture(CHECKBOX_TEXTURE_ACTIVE)
    checkbox:SetDisabledCheckedTexture(CHECKBOX_TEXTURE_ACTIVE)

    local r, g, b = GetPlayerClassColor()
    local checked = checkbox:GetCheckedTexture()
    if checked then
        checked:SetVertexColor(r, g, b)
    end
    local disabledChecked = checkbox:GetDisabledCheckedTexture()
    if disabledChecked then
        disabledChecked:SetVertexColor(r, g, b)
    end
end

local function SetModernRowsEnabled(enabled)
    if type(GetCharDB) == "function" then
        local _, cdb = GetCharDB()
        if cdb then
            cdb.settings = cdb.settings or {}
            cdb.settings.modernRows = enabled and true or false
        end
    end

    UpdateLayoutCheckboxes(enabled)

    local opts = addon and addon.OptionsPanel
    if opts and opts.modernRows then
        opts.modernRows:SetChecked(enabled)
    end

    if DASHBOARD and DASHBOARD.Rebuild then
        DASHBOARD:Rebuild()
    end
end

if addon then addon.SetModernRowsEnabled = SetModernRowsEnabled end

local function EmbedHasVisibleText(value)
    if type(value) ~= "string" then
        return false
    end
    return value:match("%S") ~= nil
end

local function UpdateDashboardRowTextLayout(row)
    if not row or not row.Icon or not row.Title or not row.Sub then
        return
    end

    local hasSubText = EmbedHasVisibleText(row.Sub:GetText())
    local compact = row._hcaCompactDashboard == true

    row.Title:ClearAllPoints()
    row.Sub:ClearAllPoints()
    if row.TitleShadow then
        row.TitleShadow:ClearAllPoints()
    end

    if hasSubText then
        local text = row.Sub:GetText()
        local extraLines = 0
        if text and text ~= "" then
            local _, newlines = text:gsub("\n", "")
            extraLines = math.max(0, newlines)
        end
        local yOffset = (compact and 8 or 12) + (extraLines * (compact and 4 or 5))
        row.Title:SetPoint("TOPLEFT", row.Icon, "RIGHT", (compact and 6 or 8), yOffset)
        row.Sub:SetPoint("TOPLEFT", row.Title, "BOTTOMLEFT", 0, -2)
        row.Sub:Show()
    else
        row.Title:SetPoint("LEFT", row.Icon, "RIGHT", (compact and 6 or 8), 0)
        row.Sub:SetPoint("TOPLEFT", row.Title, "BOTTOMLEFT", 0, -2)
        row.Sub:Hide()
    end

    if row.TitleShadow then
        row.TitleShadow:SetPoint("LEFT", row.Title, "LEFT", 1, -1)
    end
end

local function HookDashboardSubTextUpdates(row)
    if not row or not row.Sub or row.Sub._hcaSetTextWrapped then
        return
    end

    local fontString = row.Sub
    local originalSetText = fontString.SetText
    local originalSetFormattedText = fontString.SetFormattedText

    fontString.SetText = function(self, text, ...)
        originalSetText(self, text, ...)
        UpdateDashboardRowTextLayout(row)
    end

    fontString.SetFormattedText = function(self, ...)
        originalSetFormattedText(self, ...)
        UpdateDashboardRowTextLayout(row)
    end

    fontString._hcaSetTextWrapped = true
end

-- Helper function to check if row is outleveled
-- Use the global function from HardcoreAchievements.lua if available, otherwise fallback to local logic
local function IsRowOutleveled(row)
  if IsRowOutleveledGlobal and type(IsRowOutleveledGlobal) == "function" then
    return IsRowOutleveledGlobal(row)
  end
  -- Fallback to basic check if delegate not available
  if not row or row.completed then return false end
  if not row.maxLevel then return false end
  
  local lvl = UnitLevel("player") or 1
  return lvl > row.maxLevel
end

-- List rows are pooled/reused; IsRowOutleveled is cached by row object identity.
-- Always evaluate against the bound source achievement (model/character row), never the pool frame.
local function IsDashboardRowOutleveled(row)
  if not row then return false end
  return IsRowOutleveled(row.sourceRow or row)
end

local function IsDashboardRecentTab()
  return DashboardFrame and DashboardFrame.SelectedTabKey == "summary"
end

local function ApplyDashboardRecentCompactLayout(row)
  if not row then return end

  local compact = IsDashboardRecentTab()
  row._hcaCompactDashboard = compact and true or false

  if compact then
    row:SetHeight(52)
    if row.Icon then row.Icon:SetSize(32, 32); row.Icon:SetPoint("LEFT", row, "LEFT", 10, -1) end
    if row.IconFrameGold then row.IconFrameGold:SetSize(33, 33) end
    if row.IconFrame then row.IconFrame:SetSize(33, 33) end
    if row.IconOverlay then row.IconOverlay:SetSize(18, 18) end

    if row.PointsFrame then
      row.PointsFrame:SetSize(42, 42)
      row.PointsFrame:SetPoint("RIGHT", row, "RIGHT", -12, -1)
      if row.PointsFrame.Texture then
        row.PointsFrame.Texture:SetAllPoints(row.PointsFrame)
      end
      if row.PointsFrame.VariationOverlay then
        row.PointsFrame.VariationOverlay:SetSize(44, 39)
        row.PointsFrame.VariationOverlay:SetPoint("CENTER", row.PointsFrame, "CENTER", -7, 1)
      end
    end
    if row.Points then
      if row.Points.SetFontObject then
        row.Points:SetFontObject("GameFontNormalSmall")
      end
    end
    if row.NoPointsIcon then
      row.NoPointsIcon:SetSize(14, 18)
    end
    if row.Sub then
      row.Sub:SetWidth(240)
    end
  else
    -- Restore default list row sizes
    row:SetHeight(60)
    if row.Icon then row.Icon:SetSize(41, 41); row.Icon:SetPoint("LEFT", row, "LEFT", 10, -2) end
    if row.IconFrameGold then row.IconFrameGold:SetSize(42, 42) end
    if row.IconFrame then row.IconFrame:SetSize(42, 42) end
    if row.IconOverlay then row.IconOverlay:SetSize(24, 24) end

    if row.PointsFrame then
      row.PointsFrame:SetSize(56, 56)
      row.PointsFrame:SetPoint("RIGHT", row, "RIGHT", -15, -2)
      if row.PointsFrame.Texture then
        row.PointsFrame.Texture:SetAllPoints(row.PointsFrame)
      end
      if row.PointsFrame.VariationOverlay then
        row.PointsFrame.VariationOverlay:SetSize(58, 51)
        row.PointsFrame.VariationOverlay:SetPoint("CENTER", row.PointsFrame, "CENTER", -8, 1)
      end
    end
    if row.Points then
      if row.Points.SetFontObject then
        row.Points:SetFontObject("GameFontNormal")
      end
    end
    if row.NoPointsIcon then
      row.NoPointsIcon:SetSize(16, 20)
    end
    if row.Sub then
      row.Sub:SetWidth(265)
    end
  end

  if row.UpdateTextLayout then
    row:UpdateTextLayout()
  else
    UpdateDashboardRowTextLayout(row)
  end
end

-- Helper function to update status text using centralized logic (same as character panel)
local function UpdateStatusTextDashboard(row)
    if not row or not row.Sub or type(SetStatusTextOnRow) ~= "function" then return end
    local rowId = row.achId or row.id
    if not rowId then return end
    local params = (addon and addon.GetStatusParamsForAchievement) and addon.GetStatusParamsForAchievement(rowId, row.sourceRow or row)
    if not params then return end
    SetStatusTextOnRow(row, params)
    if params.isOutleveled and addon and addon.GetProgress then
        local p = addon.GetProgress(rowId)
        if p then p.soloKill = nil p.soloQuest = nil end
    end
end

-- Helper functions for modern rows (similar to character panel)
local function UpdateRowBorderColorDashboard(row)
    if not row or not row.Border then return end
    
    if row.completed then
        row.Border:SetVertexColor(0.6, 0.9, 0.6)
        if row.Background then
            row.Background:SetVertexColor(0.1, 1.0, 0.1)
            row.Background:SetAlpha(1)
        end
    elseif IsDashboardRowOutleveled(row) then
        row.Border:SetVertexColor(0.957, 0.263, 0.212)
        if row.Background then
            row.Background:SetVertexColor(1.0, 0.1, 0.1)
            row.Background:SetAlpha(1)
        end
    else
        row.Border:SetVertexColor(0.8, 0.8, 0.8)
        if row.Background then
            row.Background:SetVertexColor(1, 1, 1)
            row.Background:SetAlpha(1)
        end
    end
end

local function PositionRowBorderDashboard(row)
    if not row or not row.Border or not row:IsShown() then 
        if row and row.Border then row.Border:Hide() end
        if row and row.Background then row.Background:Hide() end
        return 
    end
    
    -- Get row width for full-width border
    local rowWidth = row:GetWidth() or 310
    local rowHeight = row:GetHeight() or 64
    row.Border:ClearAllPoints()
    row.Border:SetPoint("TOPLEFT", row, "TOPLEFT", -4, 0)
    row.Border:SetSize(rowWidth + 8, rowHeight + 4) -- Full width + padding, slight extra height
    row.Border:Show()
    
    if row.Background then
        row.Background:ClearAllPoints()
        row.Background:SetPoint("TOPLEFT", row, "TOPLEFT", -4, 0)
        row.Background:SetSize(rowWidth + 8, rowHeight + 4)
        row.Background:Show()
    end

    if row.highlight then
        row.highlight:ClearAllPoints()
        row.highlight:SetPoint("TOPLEFT", row, "TOPLEFT", -4, 0)
        row.highlight:SetPoint("BOTTOMRIGHT", row, "BOTTOMRIGHT", 3, -1)
    end
end

local function UpdatePointsDisplayDashboard(row)
    if not row or not row.PointsFrame then return end
    
    -- Show/hide variation overlay based on achievement state
    if row.PointsFrame.VariationOverlay and row._def then
        if row._def.isVariation or row._def.isHeroicDungeon then
            if row.completed then
                -- Completed: use gold texture
                row.PointsFrame.VariationOverlay:SetTexture("Interface\\AddOns\\HardcoreAchievements\\Images\\dragon_gold.png")
                row.PointsFrame.VariationOverlay:Show()
            elseif IsDashboardRowOutleveled(row) then
                -- Failed/overleveled: use failed texture
                row.PointsFrame.VariationOverlay:SetTexture("Interface\\AddOns\\HardcoreAchievements\\Images\\dragon_failed.png")
                row.PointsFrame.VariationOverlay:Show()
            else
                -- Available (not completed, not failed): use disabled texture
                row.PointsFrame.VariationOverlay:SetTexture("Interface\\AddOns\\HardcoreAchievements\\Images\\dragon_disabled.png")
                row.PointsFrame.VariationOverlay:Show()
            end
        else
            -- No variation or heroic: hide overlay
            row.PointsFrame.VariationOverlay:Hide()
        end
    end
    
    if row.completed then
        if row.Points then row.Points:SetAlpha(0) end
        local p = tonumber(row.points) or 0
        if p == 0 then
            -- 0-point achievements: show shield icon, hide checkmark
            if row.NoPointsIcon then
                if row.NoPointsIcon.SetDesaturated then
                    row.NoPointsIcon:SetDesaturated(false)
                end
                row.NoPointsIcon:Show()
            end
            if row.PointsFrame.Checkmark then
                row.PointsFrame.Checkmark:Hide()
            end
        else
            -- Non-zero points: show checkmark, hide shield icon
            if row.NoPointsIcon then
                row.NoPointsIcon:Hide()
            end
            if row.PointsFrame.Checkmark then
                row.PointsFrame.Checkmark:SetTexture("Interface\\AddOns\\HardcoreAchievements\\Images\\ReadyCheck-Ready.png")
                row.PointsFrame.Checkmark:Show()
            end
        end
        if row.PointsFrame.Texture then
            row.PointsFrame.Texture:SetTexture("Interface\\AddOns\\HardcoreAchievements\\Images\\ring_gold.png")
        end
        if row.IconOverlay then row.IconOverlay:Hide() end
        if row.Sub then row.Sub:SetTextColor(1, 1, 1) end
        if row.Title then row.Title:SetTextColor(1, 0.82, 0) end
    elseif IsDashboardRowOutleveled(row) then
        if row.Points then row.Points:SetAlpha(0) end
        local p = tonumber(row.points) or 0
        if p == 0 then
            -- 0-point achievements: show shield icon, hide X checkmark
            if row.NoPointsIcon then
                if row.NoPointsIcon.SetDesaturated then
                    row.NoPointsIcon:SetDesaturated(true)
                end
                row.NoPointsIcon:Show()
            end
            if row.PointsFrame.Checkmark then
                row.PointsFrame.Checkmark:Hide()
            end
        else
            -- Non-zero points: show X checkmark, hide shield icon
            if row.NoPointsIcon then
                row.NoPointsIcon:Hide()
            end
            if row.PointsFrame.Checkmark then
                row.PointsFrame.Checkmark:SetTexture("Interface\\AddOns\\HardcoreAchievements\\Images\\ReadyCheck-NotReady.png")
                row.PointsFrame.Checkmark:Show()
            end
        end
        if row.PointsFrame.Texture then
            row.PointsFrame.Texture:SetTexture("Interface\\AddOns\\HardcoreAchievements\\Images\\ring_failed.png")
        end
        if row.IconOverlay then
            row.IconOverlay:SetTexture("Interface\\AddOns\\HardcoreAchievements\\Images\\ReadyCheck-NotReady.png")
            row.IconOverlay:SetDrawLayer("OVERLAY", 2)
            row.IconOverlay:Show()
        end
        if row.Sub then row.Sub:SetTextColor(0.5, 0.5, 0.5) end
        if row.Title then row.Title:SetTextColor(0.957, 0.263, 0.212) end
    else
        if row.Points then row.Points:SetAlpha(1) end
        if row.PointsFrame.Checkmark then row.PointsFrame.Checkmark:Hide() end
        if row.PointsFrame.Texture then
            row.PointsFrame.Texture:SetTexture("Interface\\AddOns\\HardcoreAchievements\\Images\\ring_disabled.png")
        end
        if row.IconOverlay then row.IconOverlay:Hide() end
        if row.Sub then row.Sub:SetTextColor(0.5, 0.5, 0.5) end
        if row.Title then row.Title:SetTextColor(1, 1, 1) end

        -- 0-point achievements: show a shield icon instead of the text "0" (UI-only; row.points remains numeric).
        if row.NoPointsIcon and row.Points then
            local p = tonumber(row.points)
            if p == nil and row.Points.GetText then
                p = tonumber(row.Points:GetText())
            end
            p = p or 0
            if p == 0 then
                row.Points:SetAlpha(0)
                if row.NoPointsIcon.SetDesaturated then
                    row.NoPointsIcon:SetDesaturated(true)
                end
                row.NoPointsIcon:Show()
            else
                row.NoPointsIcon:Hide()
            end
        end
    end
end

local function ApplyOutleveledStyleDashboard(row)
    if not row then return end
    
    -- Desaturate icon + match grid failed red tint
    if row.Icon and row.Icon.SetDesaturated then
        if row.completed then
            row.Icon:SetDesaturated(false)
            if row.Icon.SetVertexColor then
                row.Icon:SetVertexColor(1.0, 1.0, 1.0)
            end
        elseif IsDashboardRowOutleveled(row) then
            row.Icon:SetDesaturated(true)
            if row.Icon.SetVertexColor then
                row.Icon:SetVertexColor(0.85, 0.45, 0.45)
            end
        else
            row.Icon:SetDesaturated(true)
            if row.Icon.SetVertexColor then
                row.Icon:SetVertexColor(1.0, 1.0, 1.0)
            end
        end
    end
    
    -- Don't set status text here - it will be handled by UpdateStatusTextDashboard
    -- This ensures the status text is always correctly associated with the row's achievement
    
    -- Show/hide appropriate IconFrame based on state
    if row.completed then
        -- Completed: show gold frame
        if row.IconFrameGold then row.IconFrameGold:Show() end
        if row.IconFrame then row.IconFrame:Hide() end
    else
        -- Available/failed: show silver frame
        if row.IconFrameGold then row.IconFrameGold:Hide() end
        if row.IconFrame then row.IconFrame:Show() end
    end
    
end

-- Format timestamp (same as character panel)
local function FormatTimestampDashboard(timestamp)
    if not timestamp then return "" end
    
    local dateInfo = date("*t", timestamp)
    local locale = GetLocale()
    
    if locale == "enUS" then
        return string_format("%02d/%02d/%02d", dateInfo.month, dateInfo.day, dateInfo.year % 100)
    else
        return string_format("%02d/%02d/%02d", dateInfo.day, dateInfo.month, dateInfo.year % 100)
    end
end

-- ---------- Filter Functions ----------
-- (IsRowOutleveled moved above to be available for helper functions)

-- Function to apply the current filter (similar to main file)
local function ApplyFilter()
  if DASHBOARD and DASHBOARD.Rebuild then
    DASHBOARD:Rebuild()
  end
end

-- ---------- Source ----------
local function GetSourceRows()
  -- Prefer the data model so Dashboard can work without building Character Panel row frames.
  local model = addon and addon.AchievementRowModel
  if type(model) == "table" and #model > 0 then
    return model
  end
  -- Fallback: if UI rows exist, use them.
  if AchievementPanel and type(AchievementPanel.achievements) == "table" and #AchievementPanel.achievements > 0 then
    return AchievementPanel.achievements
  end
end

-- Use centralized display logic (SharedUtils); for frames we use source.completed
local function getDisplayValues(srow)
  local fn = addon and addon.GetAchievementDisplayValues
  if fn then
    return fn(srow, { useSourceCompletion = true })
  end
  local iconTex = (srow.Icon and srow.Icon.GetTexture and srow.Icon:GetTexture()) or srow.icon or 136116
  local title = (srow.Title and srow.Title.GetText and srow.Title:GetText()) or srow.title or (srow.id or "")
  local tooltip = srow.tooltip or ""
  local points = srow.points or 0
  return iconTex, title, tooltip, points
end

local function ReadRowData(src)
  if not src then return end
  
  -- Extract only the data we need directly from the source row
  local useSecret = (src.isSecretAchievement and not src.completed)
  local iconTex = nil
  if src.Icon and src.Icon.GetTexture then
    iconTex = src.Icon:GetTexture()
  elseif useSecret then
    iconTex = src.secretIcon or 134400
  else
    iconTex = src.icon or nil
  end
  
  return {
    id = src.id or src.achId,
    achId = src.achId or src.id,
    iconTex = iconTex,
      completed = not not src.completed,
    maxLevel = tonumber(src.maxLevel) or nil,
      requiredKills = src.requiredKills,
    outleveled = IsRowOutleveled(src),
    hiddenUntilComplete = not not src.hiddenUntilComplete,
    -- Profession milestones can "overwrite" previous tiers via addon.Profession
    hiddenByProfession = not not src.hiddenByProfession,
  }
end

-- Dashboard tab: show only N most recent completed achievements
local function GetMostRecentCompletedSet(srcRows, maxCount)
  local set, order = {}, {}
  if not srcRows or type(srcRows) ~= "table" then return set, order end

  local _, cdb = nil, nil
  if type(GetCharDB) == "function" then
    _, cdb = GetCharDB()
  end
  if not (cdb and cdb.achievements) then return set, order end

  local tmp = {}
  for _, srow in ipairs(srcRows) do
    if srow and srow.completed then
      local key = tostring(srow.achId or srow.id or "")
      if key ~= "" then
        local rec = cdb.achievements[key]
        local ts = rec and rec.completedAt
        if ts then
          table_insert(tmp, { key = key, ts = tonumber(ts) or 0 })
        end
      end
    end
  end

  table_sort(tmp, function(a, b) return (a.ts or 0) > (b.ts or 0) end)
  local n = math.min(tonumber(maxCount) or 0, #tmp)
  for i = 1, n do
    set[tmp[i].key] = true
    order[tmp[i].key] = i
  end
  return set, order
end

local LEADERBOARD_COLS = {
  { key = "name", title = "Player Name", width = (addon.IsForeverClient and addon.IsForeverClient()) and 150 or 100, align = "CENTER" },
  { key = "level", title = "Lvl", width = 25, align = "CENTER" },
  { key = "class", title = "Class", width = 84, align = "CENTER" },
  { key = "faction", title = "Faction", width = 50, align = "CENTER" },
  { key = "selfFound", title = "Self Found", width = 60, align = "CENTER" },
  { key = "achievements", title = "Achievements", width = 120, align = "CENTER" },
  { key = "updated", title = "Updated", width = 60, align = "CENTER" },
}
if addon.IsForeverClient and addon.IsForeverClient() then
  -- Forever rows store the ruleset in row.realm.
  table.insert(LEADERBOARD_COLS, 5, { key = "realm", title = "Ruleset", width = 75, align = "CENTER" })
  -- Presence heartbeat / last activity age (after Updated = last data publish).
  table.insert(LEADERBOARD_COLS, { key = "lastOnline", title = "Online", width = 70, align = "CENTER" })
end

local LB_COL = {}
for i, col in ipairs(LEADERBOARD_COLS) do
  LB_COL[col.key] = i
end

local leaderboardSortState = {
  key = nil,
  asc = false,
}

local function ResetLeaderboardSortStateToDefault()
  leaderboardSortState.key = nil
  leaderboardSortState.asc = false
end

local leaderboardContextMenu
local leaderboardContextTarget
local leaderboardContextRow

local function IsLeaderboardTab()
  return DashboardFrame and DashboardFrame.SelectedTabKey == "leaderboard"
end

local function HexToRgbDashboard(hex)
  local r = tonumber(hex:sub(1, 2), 16)
  local g = tonumber(hex:sub(3, 4), 16)
  local b = tonumber(hex:sub(5, 6), 16)
  return r, g, b
end

local function RgbToHexDashboard(r, g, b)
  return string_format("%02x%02x%02x", math.floor(r + 0.5), math.floor(g + 0.5), math.floor(b + 0.5))
end

local function InterpolateLeaderboardColor(color1, color2, t)
  t = math.max(0, math.min(1, t))
  local r1, g1, b1 = HexToRgbDashboard(color1)
  local r2, g2, b2 = HexToRgbDashboard(color2)
  return RgbToHexDashboard(r1 + (r2 - r1) * t, g1 + (g2 - g1) * t, b1 + (b2 - b1) * t)
end

local function GetLeaderboardAchievementColor(completed, total)
  if not total or total == 0 then
    return "9d9d9d"
  end
  local percentage = (completed or 0) / total * 100
  if percentage == 0 then
    return "9d9d9d"
  elseif percentage > 0 and percentage < 20 then
    return InterpolateLeaderboardColor("9d9d9d", "ffffff", percentage / 20)
  elseif percentage >= 20 and percentage < 40 then
    return InterpolateLeaderboardColor("ffffff", "1eff00", (percentage - 20) / 20)
  elseif percentage >= 40 and percentage < 60 then
    return InterpolateLeaderboardColor("1eff00", "0070dd", (percentage - 40) / 20)
  elseif percentage >= 60 and percentage < 80 then
    return InterpolateLeaderboardColor("0070dd", "a335ee", (percentage - 60) / 20)
  end
  return InterpolateLeaderboardColor("a335ee", "ff8000", (percentage - 80) / 20)
end

local function GetLeaderboardFactionTextures(faction)
  if faction == "Horde" then
    return "Interface\\Timer\\Horde-Logo.PNG", "Interface\\Timer\\HordeGlow-Logo.PNG"
  elseif faction == "Alliance" then
    return "Interface\\Timer\\Alliance-Logo.PNG", "Interface\\Timer\\AllianceGlow-Logo.PNG"
  end
  return nil, nil
end

-- Images\\Icons\\Achievement_Character_<race>_<Male|Female>.PNG — race id from UnitRace arg3; sex UnitSex 2=male / 3=female.
local LEADERBOARD_RACE_PORTRAIT_TOKEN = {
  [1] = "Human",
  [2] = "Orc",
  [3] = "Dwarf",
  [4] = "Nightelf",
  [5] = "Undead",
  [6] = "Tauren",
  [7] = "Gnome",
  [8] = "Troll",
  [10] = "Bloodelf",
  [11] = "Draenei",
  [95] = "Skyborne", -- High Order Skyborne (Alliance)
  [96] = "Skyborne", -- Windshaper Skyborne (Horde)
}

local function LeaderboardClassCellWithPortrait(classText, raceId, sex)
  local rid = tonumber(raceId)
  local sx = tonumber(sex)
  if not sx or (sx ~= 2 and sx ~= 3) then
    sx = 2
  end
  local token = rid and LEADERBOARD_RACE_PORTRAIT_TOKEN[rid]
  if not token then
    return tostring(classText or "")
  end
  local gender = (sx == 3) and "Female" or "Male"
  local path = "Interface\\AddOns\\HardcoreAchievements\\Images\\Icons\\Achievement_Character_" .. token .. "_" .. gender .. ".PNG"
  return string_format("|T%s:16:16:0:-1|t %s", path, tostring(classText or ""))
end

local function GetLeaderboardLocalCharacterKey()
    local lb = addon and addon.Leaderboard
    if lb and lb.GetLeaderboardRowKey then
        return lb.GetLeaderboardRowKey()
    end
    local name = (addon.GetPlayerFullName and addon.GetPlayerFullName()) or UnitName("player")
    local realm = (addon.GetPlayerRealmLabel and addon.GetPlayerRealmLabel()) or GetRealmName()
    if not name or name == "" then
        return nil
    end
    return (realm and realm ~= "" and (name .. "-" .. realm)) or name
end

local function GetLeaderboardTooltipLine(key, value)
  return key .. ": " .. LEADERBOARD_WHITE .. tostring(value or "") .. "|r"
end

-- Compare synced row.guild to the viewer's current guild only (highlight guildmates).
-- Cached once per leaderboard rebuild — GetGuildInfo("player") is you, not the remote row's data.
local function IsLeaderboardGuildMember(rowData, viewerGuildCached)
    viewerGuildCached = viewerGuildCached or ""
    local rowGuild = (type(rowData.guild) == "string" and rowData.guild ~= "") and rowData.guild or ""
    if viewerGuildCached == "" or rowGuild == "" then
        return false
    end
    return rowGuild == viewerGuildCached
end

-- Whispers and invites only reach online players on the same realm (Forever: ruleset) and faction.
local function CanLeaderboardWhisper(name, rowData)
  if not name or name == "" or name == UnitName("player") then
    return false
  end
  if addon.GetPlayerFullName and name == addon.GetPlayerFullName() then
    return false
  end
  if not rowData or rowData.online ~= true then
    return false
  end
  local myRealm = (addon.GetPlayerRealmLabel and addon.GetPlayerRealmLabel()) or GetRealmName() or ""
  if (rowData.realm or "") ~= myRealm then
    return false
  end
  if (rowData.faction or "") ~= (UnitFactionGroup("player") or "") then
    return false
  end
  return true
end

local function CanLeaderboardDirectInvite()
  return not IsInGroup() or UnitIsGroupLeader("player") or (IsInRaid() and UnitIsGroupAssistant("player"))
end

-- Forever lets non-leaders suggest an invite (the leader is prompted), via the same InviteUnit call.
local function CanLeaderboardInvite(name, rowData)
  if not CanLeaderboardWhisper(name, rowData) then
    return false
  end
  return CanLeaderboardDirectInvite() or (addon.IsForeverClient and addon.IsForeverClient())
end

local function EnsureLeaderboardContextMenu()
  if leaderboardContextMenu then
    return
  end
  leaderboardContextMenu = CreateFrame("Frame", "HCADashboardLeaderboardContextMenu", UIParent, "UIDropDownMenuTemplate")
  UIDropDownMenu_Initialize(leaderboardContextMenu, function(_, level)
    if (level or 1) ~= 1 then return end

    local info = UIDropDownMenu_CreateInfo()
    info.text = leaderboardContextTarget or "Player"
    info.isTitle = true
    info.notCheckable = true
    UIDropDownMenu_AddButton(info, level)

    info = UIDropDownMenu_CreateInfo()
    info.text = "Whisper"
    info.notCheckable = true
    info.disabled = not CanLeaderboardWhisper(leaderboardContextTarget, leaderboardContextRow)
    info.func = function()
      if leaderboardContextTarget and ChatFrame_OpenChat then
        ChatFrame_OpenChat("/w " .. leaderboardContextTarget .. " ")
      end
      CloseDropDownMenus()
    end
    UIDropDownMenu_AddButton(info, level)

    info = UIDropDownMenu_CreateInfo()
    info.text = "Invite to Group"
    info.notCheckable = true
    info.disabled = not CanLeaderboardInvite(leaderboardContextTarget, leaderboardContextRow)
    info.func = function()
      if leaderboardContextTarget then
        if C_PartyInfo and C_PartyInfo.InviteUnit then
          C_PartyInfo.InviteUnit(leaderboardContextTarget)
        else
          InviteUnit(leaderboardContextTarget)
        end
      end
      CloseDropDownMenus()
    end
    UIDropDownMenu_AddButton(info, level)

    info = UIDropDownMenu_CreateInfo()
    info.text = "Cancel"
    info.notCheckable = true
    UIDropDownMenu_AddButton(info, level)
  end, "MENU")
end

local function SetLeaderboardCell(row, index, text, color)
  local cell = row and row.cells and row.cells[index]
  if not cell then return end
  text = text or ""
  row._hcaLbCellText = row._hcaLbCellText or {}
  row._hcaLbCellColor = row._hcaLbCellColor or {}
  local colorKey = color and string_format("%.3f:%.3f:%.3f", color[1] or 1, color[2] or 1, color[3] or 1) or "1:1:1"
  if row._hcaLbCellText[index] ~= text then
    row._hcaLbCellText[index] = text
    cell:SetText(text)
  end
  if row._hcaLbCellColor[index] ~= colorKey then
    row._hcaLbCellColor[index] = colorKey
    if color then
      cell:SetTextColor(color[1], color[2], color[3])
    else
      cell:SetTextColor(1, 1, 1)
    end
  end
end

local function ClearLeaderboardRowRenderCache(row)
  if not row then return end
  row._hcaLbCellText = nil
  row._hcaLbCellColor = nil
  row._hcaLbFaction = nil
  row._hcaLbAlpha = nil
end

local function RefreshDashboardLeaderboardTimes()
  if not DashboardFrame or not DashboardFrame:IsShown() or not IsLeaderboardTab() then
    return false
  end
  if not DASHBOARD or not DASHBOARD.leaderboardRows then
    return false
  end
  if leaderboardSortState.key == nil
      or leaderboardSortState.key == "updated"
      or leaderboardSortState.key == "lastOnline" then
    return false
  end

  local lb = addon and addon.Leaderboard
  -- Skip prune on this hot time-only refresh path; prune has its own cooldown and is not needed for "last seen" text updates.
  local data = lb and lb.Data and lb.Data.GetRows and lb.Data:GetRows(leaderboardSortState, { skipPrune = true }) or {}
  for i, rowData in ipairs(data) do
    local row = DASHBOARD.leaderboardRows[i]
    if not row or not row:IsShown() or row.rowData ~= rowData then
      return false
    end
    local isOffline = not rowData.online
    if row.isOffline ~= isOffline then
      return false
    end
    local cellColor = isOffline and LEADERBOARD_OFFLINE_COLOR or nil
    SetLeaderboardCell(row, LB_COL.updated, rowData.lastSeenText or "?", cellColor)
    if LB_COL.lastOnline then
      SetLeaderboardCell(row, LB_COL.lastOnline, rowData.lastOnlineText or "?", cellColor)
    end
  end
  return true
end

local function UpdateLeaderboardHeaderText()
  if not DashboardFrame or not DashboardFrame.LeaderboardHeaders then return end
  for i, col in ipairs(LEADERBOARD_COLS) do
    local button = DashboardFrame.LeaderboardHeaders[i]
    if button and button.Text then
      button.Text:SetText(col.title)
      button.Text:SetTextColor(1, 1, 1)
    end
  end
end

local function UpdateLeaderboardScopeCaption()
  if not DashboardFrame or not DashboardFrame.LeaderboardScopeText then return end
  local lb = addon and addon.Leaderboard
  local label = (lb and lb.Data and lb.Data.GetScopeLabel and lb.Data:GetScopeLabel()) or "World"
  DashboardFrame.LeaderboardScopeText:SetText("Scope: " .. label)
end

local function UpdateLeaderboardRankCaption()
  if not DashboardFrame or not DashboardFrame.LeaderboardRankText then return end
  local lbData = addon and addon.Leaderboard and addon.Leaderboard.Data
  local rankLbl = lbData and lbData.GetPointsRankLabel and lbData:GetPointsRankLabel()
  DashboardFrame.LeaderboardRankText:SetText("Rank: " .. (rankLbl or "—"))
end

-- Heavy: scan + sort. Trailing debounce so LibP2P bursts don't rerun dozens of times per second.
local leaderboardRankCaptionDefer = CreateFrame("Frame")
leaderboardRankCaptionDefer:Hide()
local leaderboardRankCaptionDeferDeadline
leaderboardRankCaptionDefer:SetScript("OnUpdate", function(self)
  local deadline = leaderboardRankCaptionDeferDeadline
  if not deadline then
    self:Hide()
    return
  end
  if (GetTime() or 0) < deadline then
    return
  end
  self:Hide()
  leaderboardRankCaptionDeferDeadline = nil
  if DashboardFrame and DashboardFrame:IsShown() and IsLeaderboardTab() then
    UpdateLeaderboardRankCaption()
  end
end)

local function QueueLeaderboardRankCaptionUpdate()
  if not DashboardFrame then
    return
  end
  leaderboardRankCaptionDeferDeadline = (GetTime() or 0) + 0.35
  if not leaderboardRankCaptionDefer:IsShown() then
    leaderboardRankCaptionDefer:Show()
  end
end

local function LayoutLeaderboardColumns(parent, cells, width)
  local gap = 6
  local totalFixed = 0
  for _, col in ipairs(LEADERBOARD_COLS) do
    totalFixed = totalFixed + col.width
  end
  totalFixed = totalFixed + ((#LEADERBOARD_COLS - 1) * gap)
  local scale = math.min(1, (width or totalFixed) / totalFixed)
  local x = 0
  for i, col in ipairs(LEADERBOARD_COLS) do
    local cell = cells[i]
    local colWidth = math.floor(col.width * scale)
    cell:ClearAllPoints()
    cell:SetPoint("LEFT", parent, "LEFT", x, 0)
    cell:SetSize(colWidth, parent:GetHeight() or LEADERBOARD_ROW_HEIGHT)
    if cell.SetJustifyH then
      cell:SetJustifyH(col.align or "CENTER")
    elseif cell.Text and cell.Text.SetJustifyH then
      cell.Text:SetJustifyH(col.align or "CENTER")
    end
    x = x + colWidth + gap
  end
end

local function EnsureDashboardLeaderboardUI()
  if not DashboardFrame or not DashboardFrame.Scroll or not DashboardFrame.Content then return end
  if DashboardFrame.LeaderboardHeader then return end

  EnsureLeaderboardContextMenu()

  local scopeText = DashboardFrame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  scopeText:SetPoint("BOTTOM", DashboardFrame.Scroll, "TOP", 0, 5)
  scopeText:SetJustifyH("CENTER")
  scopeText:SetTextColor(0.922, 0.871, 0.761)
  scopeText:Hide()
  DashboardFrame.LeaderboardScopeText = scopeText

  -- Search box: top-right, same vertical line as scope label, right-aligned to scroll/table.
  -- InputBoxTemplate borders inset the usable text area (~8px each side), so width must
  -- leave room for the placeholder string including its literal "...".
  local searchBox = CreateFrame("EditBox", nil, DashboardFrame, "InputBoxTemplate")
  searchBox:SetAutoFocus(false)
  searchBox:SetWidth(170)
  searchBox:SetHeight(22)
  searchBox:SetPoint("BOTTOMRIGHT", DashboardFrame.Scroll, "TOPRIGHT", 0, 0)

  -- Placeholder (light gray hint text) shown only when empty and not focused.
  -- Anchor both sides with template insets so the string cannot paint over the right border.
  local searchPlaceholder = searchBox:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
  searchPlaceholder:SetPoint("LEFT", searchBox, "LEFT", 2, 0)
  searchPlaceholder:SetPoint("RIGHT", searchBox, "RIGHT", -2, 0)
  searchPlaceholder:SetJustifyH("LEFT")
  searchPlaceholder:SetWordWrap(false)
  searchPlaceholder:SetText("Search name, class, level...")
  searchPlaceholder:Hide()
  searchBox.placeholder = searchPlaceholder

  local function UpdateSearchPlaceholder()
    if not searchBox:IsShown() then
      searchPlaceholder:Hide()
      return
    end
    local hasText = (searchBox:GetText() or "") ~= ""
    local hasFocus = searchBox:HasFocus()
    if hasText or hasFocus then
      searchPlaceholder:Hide()
    else
      searchPlaceholder:Show()
    end
  end
  searchBox.UpdatePlaceholder = UpdateSearchPlaceholder

  searchBox:SetScript("OnTextChanged", function(self)
    local term = self:GetText() or ""
    if addon and addon.Leaderboard and addon.Leaderboard.SetSearchTerm then
      addon.Leaderboard:SetSearchTerm(term)
    end
    UpdateSearchPlaceholder()
  end)
  searchBox:SetScript("OnEscapePressed", function(self)
    self:SetText("")
    self:ClearFocus()
    if addon and addon.Leaderboard and addon.Leaderboard.SetSearchTerm then
      addon.Leaderboard:SetSearchTerm("")
    end
    UpdateSearchPlaceholder()
  end)
  searchBox:SetScript("OnEnterPressed", function(self)
    self:ClearFocus()
  end)
  searchBox:SetScript("OnEditFocusGained", function(self)
    if self.placeholder then self.placeholder:Hide() end
  end)
  searchBox:SetScript("OnEditFocusLost", function(self)
    UpdateSearchPlaceholder()
  end)

  searchBox:Hide()
  DashboardFrame.LeaderboardSearchBox = searchBox

  local header = CreateFrame("Frame", nil, DashboardFrame)
  header:SetPoint("TOPLEFT", DashboardFrame.Scroll, "TOPLEFT", LEADERBOARD_COL_INSET, -1)
  header:SetHeight(LEADERBOARD_HEADER_HEIGHT)
  header:SetFrameLevel((DashboardFrame.Scroll:GetFrameLevel() or 1) + 20)
  header:Hide()
  DashboardFrame.LeaderboardHeader = header
  DashboardFrame.LeaderboardHeaders = {}

  local bg = header:CreateTexture(nil, "BACKGROUND")
  bg:SetAllPoints(header)
  bg:SetColorTexture(0, 0, 0, 1)
  header.Background = bg

  for i, col in ipairs(LEADERBOARD_COLS) do
    local button = CreateFrame("Button", nil, header)
    button:SetHeight(LEADERBOARD_HEADER_HEIGHT)
    button.Text = button:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    button.Text:SetAllPoints(button)
    button.Text:SetJustifyH(col.align or "CENTER")
    button.Text:SetTextColor(1, 1, 1)
    button:SetScript("OnClick", function()
      CloseDropDownMenus()
      if leaderboardSortState.key == col.key then
        leaderboardSortState.asc = not leaderboardSortState.asc
      else
        leaderboardSortState.key = col.key
        leaderboardSortState.asc = col.key == "name" or col.key == "class" or col.key == "faction" or col.key == "realm"
      end
      UpdateLeaderboardHeaderText()
      if DASHBOARD and DASHBOARD.Rebuild then
        DASHBOARD:Rebuild()
      end
    end)
    DashboardFrame.LeaderboardHeaders[i] = button
  end
end

local function EnsureDashboardLeaderboardRankText()
  if not DashboardFrame or not DashboardFrame.Scroll then return end
  if DashboardFrame.LeaderboardRankText then return end
  local rankText = DashboardFrame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  rankText:SetPoint("BOTTOMLEFT", DashboardFrame.Scroll, "TOPLEFT", 4, 5)
  rankText:SetJustifyH("LEFT")
  rankText:SetTextColor(0.922, 0.871, 0.761)
  rankText:Hide()
  DashboardFrame.LeaderboardRankText = rankText
end

local function CreateDashboardLeaderboardRow(parent)
  local row = CreateFrame("Button", nil, parent)
  row:SetHeight(LEADERBOARD_ROW_HEIGHT)
  row:RegisterForClicks("AnyUp")
  row.cells = {}

  row.Background = row:CreateTexture(nil, "BACKGROUND")
  row.Background:SetAllPoints(row)
  row.Background:SetColorTexture(0, 0, 0, 0.25)

  row.Highlight = row:CreateTexture(nil, "BACKGROUND", nil, 1)
  row.Highlight:SetAllPoints(row)
  row.Highlight:SetColorTexture(1, 1, 1, 0.10)
  row.Highlight:Hide()

  for i, col in ipairs(LEADERBOARD_COLS) do
    local cell = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    cell:SetJustifyH(col.align or "CENTER")
    cell:SetJustifyV("MIDDLE")
    row.cells[i] = cell
  end

  row.FactionGlow = row:CreateTexture(nil, "ARTWORK")
  row.FactionGlow:SetSize(26, 26)
  row.FactionGlow:Hide()

  row.FactionLogo = row:CreateTexture(nil, "OVERLAY")
  row.FactionLogo:SetSize(25, 25)
  row.FactionLogo:Hide()

  row:SetScript("OnEnter", function(self)
    if self.isOffline then
      self.Highlight:SetColorTexture(0.60, 0.60, 0.60, 0.25)
    else
      self.Highlight:SetColorTexture(1, 1, 1, 0.25)
    end
    self.Highlight:Show()
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:ClearLines()
    GameTooltip:SetText(self.tooltipTitle or "Player", 1, 1, 1)
    if self.tooltipLines then
      for i = 1, #self.tooltipLines do
        GameTooltip:AddLine(self.tooltipLines[i])
      end
    end
    GameTooltip:Show()
  end)
  row:SetScript("OnLeave", function(self)
    self.Highlight:Hide()
    GameTooltip:Hide()
  end)
  row:SetScript("OnMouseUp", function(self, button)
    if button == "RightButton" and self.playerName then
      leaderboardContextTarget = self.playerName
      leaderboardContextRow = self.rowData
      ToggleDropDownMenu(1, nil, leaderboardContextMenu, "cursor", 3, -3)
    elseif button == "LeftButton" then
      CloseDropDownMenus()
      if IsShiftKeyDown() and self.playerName then
        local editBox = ChatEdit_GetActiveWindow()
        if editBox and editBox:IsVisible() then
          editBox:Insert(self.playerName)
        end
      end
    end
  end)

  return row
end

local function HideLeaderboardUI()
  if DashboardFrame and DashboardFrame.LeaderboardScopeText then
    DashboardFrame.LeaderboardScopeText:Hide()
  end
  if DashboardFrame and DashboardFrame.LeaderboardRankText then
    DashboardFrame.LeaderboardRankText:Hide()
  end
  if DashboardFrame and DashboardFrame.LeaderboardHeader then
    DashboardFrame.LeaderboardHeader:Hide()
  end
  if DashboardFrame and DashboardFrame.LeaderboardSearchBox then
    if DashboardFrame.LeaderboardSearchBox.placeholder then
      DashboardFrame.LeaderboardSearchBox.placeholder:Hide()
    end
    DashboardFrame.LeaderboardSearchBox:Hide()
  end
  -- Option A: clear any pending dirty updates when leaving the tab
  if addon and addon.Leaderboard and addon.Leaderboard.ClearDirty then
    addon.Leaderboard:ClearDirty()
  end
  if addon and addon.Leaderboard and addon.Leaderboard.OnLeaderboardHidden then
    addon.Leaderboard:OnLeaderboardHidden()
  end
  if DASHBOARD then
    DASHBOARD.leaderboardRowByKey = nil
  end
  if DASHBOARD and DASHBOARD.leaderboardRows then
    for _, row in ipairs(DASHBOARD.leaderboardRows) do
      row:Hide()
      if row.FactionGlow then row.FactionGlow:Hide() end
      if row.FactionLogo then row.FactionLogo:Hide() end
    end
  end
end

local function HideAchievementDashboardContent()
  if DASHBOARD.icons then
    for _, icon in ipairs(DASHBOARD.icons) do icon:Hide() end
  end
  if DASHBOARD.rows then
    for _, row in ipairs(DASHBOARD.rows) do
      row:Hide()
      if row.Border then row.Border:Hide() end
      if row.Background then row.Background:Hide() end
    end
  end
  if DashboardFrame then
    if DashboardFrame.SummaryRecentHeaderText then DashboardFrame.SummaryRecentHeaderText:Hide() end
    if DashboardFrame.ProgressContainer then DashboardFrame.ProgressContainer:Hide() end
    if DashboardFrame.ProgressHeaderText then DashboardFrame.ProgressHeaderText:Hide() end
    if DashboardFrame.LogPanel then DashboardFrame.LogPanel:Hide() end
  end
end

local function UpdateLeaderboardPlayersText(dataOrCount)
  if not DashboardFrame or not DashboardFrame.UseCharacterPanelLabel then return end
  if IsLeaderboardTab() then
    local displayed = 0
    local total = 0
    if type(dataOrCount) == "table" then
      displayed = #dataOrCount
      total = dataOrCount.totalUntruncated or displayed
    else
      displayed = tonumber(dataOrCount) or 0
      total = displayed
    end

    local label
    if total > displayed then
      label = string_format("Top %d of %d", displayed, total)
    else
      label = string_format("Players: %d", displayed)
    end
    DashboardFrame.UseCharacterPanelLabel:SetText(label)

    if DashboardFrame.UseCharacterPanelCheckbox then
      DashboardFrame.UseCharacterPanelCheckbox:Hide()
    end
  end
end

local SetDashboardFooterControlsForLeaderboard

-- =============================================================================
-- BindLeaderboardRowData: shared data-binding logic for a single leaderboard row.
-- Used by both the full rebuild path and the Option A incremental UpdateLeaderboardRow.
-- Does NOT handle positioning, width, or layout (those stay in the full rebuild).
-- =============================================================================
local function BindLeaderboardRowData(row, rowData, localCharacterKey, viewerGuildCached, lb)
  if not row or not rowData then return end

  local isOffline = not rowData.online
  local isGuildMember = IsLeaderboardGuildMember(rowData, viewerGuildCached)
  local cellColor = isOffline and LEADERBOARD_OFFLINE_COLOR or nil
  local nameColor = cellColor

  row.rowData = rowData
  row.playerName = rowData.name
  row.isOffline = isOffline
  local alpha = isOffline and 0.75 or 1
  if row._hcaLbAlpha ~= alpha then
    row._hcaLbAlpha = alpha
    row:SetAlpha(alpha)
  end

  row.tooltipTitle = rowData.name
  row.tooltipLines = {}
  if rowData.guild ~= "" then
    row.tooltipLines[#row.tooltipLines + 1] = GetLeaderboardTooltipLine("Guild", rowData.guild)
  end
  if rowData.realm ~= "" then
    local realmLabel = (addon.IsForeverClient and addon.IsForeverClient()) and "Ruleset" or "Realm"
    row.tooltipLines[#row.tooltipLines + 1] = GetLeaderboardTooltipLine(realmLabel, rowData.realm)
  end
  local ver = rowData.version
  if (not ver or ver == "" or ver == "0.0.0") and localCharacterKey and rowData.key == localCharacterKey then
    ver = (lb and lb.GetAddOnVersionString and lb.GetAddOnVersionString()) or "?"
  elseif not ver or ver == "" or ver == "0.0.0" then
    ver = "?"
  end
  row.tooltipLines[#row.tooltipLines + 1] = " "
  row.tooltipLines[#row.tooltipLines + 1] = GetLeaderboardTooltipLine("Version", ver)

  local name = rowData.name
  if rowData.dead then
    name = "|TInterface\\TargetingFrame\\UI-RaidTargetingIcon_8:12:12:0:0|t " .. name
    nameColor = LEADERBOARD_DEAD_COLOR
  elseif isOffline then
    nameColor = LEADERBOARD_OFFLINE_COLOR
  elseif localCharacterKey and rowData.key == localCharacterKey then
    local r, g, b = GetPlayerClassColor()
    nameColor = { r, g, b }
  elseif isGuildMember then
    nameColor = LEADERBOARD_GUILD_BRIGHT_GREEN
  end

  SetLeaderboardCell(row, LB_COL.name, name, nameColor)
  SetLeaderboardCell(row, LB_COL.level, tostring(rowData.level or 0), cellColor)

  -- Use pre-computed portrait string from the model when available.
  local classPortrait = rowData._displayClassPortrait
  if not classPortrait then
    classPortrait = LeaderboardClassCellWithPortrait(
      lb and lb.GetEnglishClassName and lb.GetEnglishClassName(rowData.classId, rowData.class) or rowData.class,
      rowData.raceId,
      rowData.sex
    )
  end
  SetLeaderboardCell(row, LB_COL.class, classPortrait, cellColor)
  SetLeaderboardCell(row, LB_COL.faction, "", cellColor)

  local factionLogo, factionGlow = GetLeaderboardFactionTextures(rowData.faction)
  local fs = rowData.faction or ""
  if factionLogo and factionGlow then
    if fs ~= row._hcaLbFaction then
      row._hcaLbFaction = fs
      row.FactionGlow:SetTexture(factionGlow)
      row.FactionLogo:SetTexture(factionLogo)
    end
    row.FactionGlow:Show()
    row.FactionLogo:Show()
  else
    row._hcaLbFaction = fs
    row.FactionGlow:Hide()
    row.FactionLogo:Hide()
  end

  if LB_COL.realm then
    SetLeaderboardCell(row, LB_COL.realm, rowData.realm or "", cellColor)
  end
  SetLeaderboardCell(row, LB_COL.selfFound, rowData.selfFound and "|TInterface\\RAIDFRAME\\ReadyCheck-Ready.blp:16:16:0:0|t" or "", cellColor)

  -- Use cached color code from the model row when present.
  local colorCode = rowData._displayAchievementColor or GetLeaderboardAchievementColor(rowData.completed, rowData.total)
  local achievementText
  if isOffline then
    achievementText = string_format("%d pts [%d/%d]", rowData.points or 0, rowData.completed or 0, rowData.total or 0)
  else
    achievementText = string_format("%d pts |cff%s[%d/%d]|r", rowData.points or 0, colorCode, rowData.completed or 0, rowData.total or 0)
  end
  SetLeaderboardCell(row, LB_COL.achievements, achievementText, cellColor)
  SetLeaderboardCell(row, LB_COL.updated, rowData.lastSeenText or "?", cellColor)
  if LB_COL.lastOnline then
    SetLeaderboardCell(row, LB_COL.lastOnline, rowData.lastOnlineText or "?", cellColor)
  end

  row:Show()
end

-- =============================================================================
-- Option A incremental update helpers
-- =============================================================================
local function UpdateLeaderboardRow(playerKey)
  if not playerKey then return false end
  local map = DASHBOARD.leaderboardRowByKey
  local row = map and map[playerKey]
  if not row or not row:IsShown() then return false end

  local lb = addon and addon.Leaderboard
  -- Prefer a dedicated lookup if added to Data later; fallback to scanning cached base rows.
  local data = nil
  if lb and lb.Data and lb.Data.GetRowByKey then
    data = lb.Data:GetRowByKey(playerKey)
  end

  if not data then
    return false -- Row no longer matches current filter/scope → need full rebuild
  end

  local oldData = row.rowData
  if oldData then
    local sortKey = leaderboardSortState.key
    if sortKey == nil then
      if oldData.online ~= data.online
          or oldData.points ~= data.points
          or oldData.completed ~= data.completed
          or oldData.level ~= data.level
          or oldData.name ~= data.name then
        return false
      end
    elseif sortKey == "achievements" then
      if oldData.points ~= data.points then return false end
    elseif sortKey == "updated" then
      if oldData.updatedAt ~= data.updatedAt or oldData.online ~= data.online then return false end
    elseif sortKey == "lastOnline" then
      if oldData.seenAt ~= data.seenAt or oldData.online ~= data.online then return false end
    elseif sortKey == "level" then
      if oldData.level ~= data.level then return false end
    elseif sortKey == "name" then
      if oldData.name ~= data.name then return false end
    elseif sortKey == "class" then
      if oldData.class ~= data.class or oldData.classId ~= data.classId then return false end
    elseif sortKey == "faction" then
      if oldData.faction ~= data.faction then return false end
    elseif sortKey == "realm" then
      if oldData.realm ~= data.realm then return false end
    elseif sortKey == "selfFound" then
      if oldData.selfFound ~= data.selfFound then return false end
    elseif sortKey == "version" then
      if oldData.version ~= data.version then return false end
    end
  end

  local localCharacterKey = GetLeaderboardLocalCharacterKey()
  local viewerGuildCached = select(1, GetGuildInfo("player"))
  viewerGuildCached = (type(viewerGuildCached) == "string" and viewerGuildCached ~= "") and viewerGuildCached or ""

  BindLeaderboardRowData(row, data, localCharacterKey, viewerGuildCached, lb)
  return true
end

function DASHBOARD.ApplyPendingLeaderboardUpdates()
  local lb = addon and addon.Leaderboard
  if not lb or not lb.HasDirty or not lb:HasDirty() then return end

  local dirtyCount = lb.GetDirtyCount and lb:GetDirtyCount() or 0
  -- Safety valve: too many dirty rows or no reverse map → full rebuild
  if dirtyCount > 50 or not DASHBOARD.leaderboardRowByKey then
    if lb.ClearDirty then lb:ClearDirty() end
    if addon.RefreshDashboard then addon.RefreshDashboard(true) end
    return
  end

  local anyFailed = false
  for key in lb:IterateDirty() do
    if not UpdateLeaderboardRow(key) then
      anyFailed = true
      break
    end
  end

  if lb.ClearDirty then lb:ClearDirty() end

  if anyFailed then
    if addon.RefreshDashboard then addon.RefreshDashboard(true) end
  else
    QueueLeaderboardRankCaptionUpdate()
  end
end

local function BuildDashboardLeaderboardRows()
  if not DashboardFrame or not DashboardFrame.Content then return end
  EnsureDashboardLeaderboardUI()
  EnsureDashboardLeaderboardRankText()
  HideAchievementDashboardContent()

  if DashboardFrame.ScrollBackground then
    DashboardFrame.ScrollBackground:Show()
  end
  if DashboardFrame.Scroll then
    if DashboardFrame.Scroll.ScrollBar then DashboardFrame.Scroll.ScrollBar:Show() end
    if DashboardFrame.Scroll.EnableMouseWheel then DashboardFrame.Scroll:EnableMouseWheel(true) end
  end
  if DashboardFrame.LeaderboardHeader then
    DashboardFrame.LeaderboardHeader:Show()
  end
  if DashboardFrame.LeaderboardScopeText then
    DashboardFrame.LeaderboardScopeText:Show()
  end
  if DashboardFrame.LeaderboardSearchBox then
    DashboardFrame.LeaderboardSearchBox:Show()
    if DashboardFrame.LeaderboardSearchBox.UpdatePlaceholder then
      DashboardFrame.LeaderboardSearchBox:UpdatePlaceholder()
    elseif DashboardFrame.LeaderboardSearchBox.placeholder then
      -- Fallback: initial state when empty
      local sb = DashboardFrame.LeaderboardSearchBox
      if (sb:GetText() or "") == "" and not sb:HasFocus() then
        sb.placeholder:Show()
      end
    end
  end
  if DashboardFrame.LeaderboardRankText then
    DashboardFrame.LeaderboardRankText:Show()
  end

  local lb = addon and addon.Leaderboard
  local data = lb and lb.Data and lb.Data.GetRows and lb.Data:GetRows(leaderboardSortState) or {}
  DASHBOARD.leaderboardRows = DASHBOARD.leaderboardRows or {}

  local container = DashboardFrame.Content
  local inset = LEADERBOARD_COL_INSET
  local width = math.max((container:GetWidth() or 1) - inset - 2, 1)
  if DashboardFrame.LeaderboardHeader then
    if DashboardFrame._hcaLbHdrColW ~= width then
      DashboardFrame._hcaLbHdrColW = width
      DashboardFrame.LeaderboardHeader:SetWidth(width)
      LayoutLeaderboardColumns(DashboardFrame.LeaderboardHeader, DashboardFrame.LeaderboardHeaders, width)
    end
  end
  UpdateLeaderboardHeaderText()
  UpdateLeaderboardScopeCaption()
  QueueLeaderboardRankCaptionUpdate()

  local localCharacterKey = GetLeaderboardLocalCharacterKey()
  -- One call per rebuild: guild name from DB for each row; this is only for comparing to YOUR guild for name colour.
  local viewerGuildCached = select(1, GetGuildInfo("player"))
  viewerGuildCached = (type(viewerGuildCached) == "string" and viewerGuildCached ~= "") and viewerGuildCached or ""

  -- Build the reverse map for Option A incremental updates (key -> row frame).
  DASHBOARD.leaderboardRowByKey = {}

  for i, rowData in ipairs(data) do
    local row = DASHBOARD.leaderboardRows[i]
    if not row then
      row = CreateDashboardLeaderboardRow(container)
      DASHBOARD.leaderboardRows[i] = row
    end

    local y = -((i - 1) * (LEADERBOARD_ROW_HEIGHT + 3)) - LEADERBOARD_HEADER_HEIGHT - 8
    if row._hcaLbIndex ~= i or row._hcaLbAnchorY ~= y or row._hcaLbAnchorInset ~= inset then
      row._hcaLbIndex = i
      row._hcaLbAnchorY = y
      row._hcaLbAnchorInset = inset
      row:ClearAllPoints()
      row:SetPoint("TOPLEFT", container, "TOPLEFT", inset, y)
    end
    if row._hcaLbWidth ~= width then
      row._hcaLbWidth = width
      row:SetWidth(width)
    end
    if row._hcaLbLayW ~= width then
      row._hcaLbLayW = width
      LayoutLeaderboardColumns(row, row.cells, width)
      row.FactionGlow:ClearAllPoints()
      row.FactionGlow:SetPoint("CENTER", row.cells[LB_COL.faction], "CENTER")
      row.FactionLogo:ClearAllPoints()
      row.FactionLogo:SetPoint("CENTER", row.cells[LB_COL.faction], "CENTER")
    end

    -- Populate reverse map for dirty-row updates (Option A)
    if rowData and rowData.key then
      DASHBOARD.leaderboardRowByKey[rowData.key] = row
    end

    BindLeaderboardRowData(row, rowData, localCharacterKey, viewerGuildCached, lb)
  end

  for i = #data + 1, #DASHBOARD.leaderboardRows do
    local row = DASHBOARD.leaderboardRows[i]
    row:Hide()
    ClearLeaderboardRowRenderCache(row)
    if row.FactionGlow then row.FactionGlow:Hide() end
    if row.FactionLogo then row.FactionLogo:Hide() end
  end

  container:SetHeight(math.max((#data * (LEADERBOARD_ROW_HEIGHT + 3)) + LEADERBOARD_HEADER_HEIGHT + 18, 1))
  if DashboardFrame.Scroll then
    DashboardFrame.Scroll:UpdateScrollChildRect()
  end
  SetDashboardFooterControlsForLeaderboard(true, #data)
  UpdateLeaderboardPlayersText(data)
end

SetDashboardFooterControlsForLeaderboard = function(enabled, playerCount)
  if not DashboardFrame then return end

  local list = DashboardFrame.LayoutListCheckbox
  local grid = DashboardFrame.LayoutGridCheckbox
  local solo = DashboardFrame.SoloModeCheckbox
  local deadScope = DashboardFrame.LeaderboardScopeDeadCheckbox

  if enabled then
    if DashboardFrame.LayoutLabel then
      DashboardFrame.LayoutLabel:SetText("Restrict To:")
    end

    local lb = addon and addon.Leaderboard
    local scope = lb and lb.GetScope and lb:GetScope() or {}

    if DashboardFrame._hcaLeaderboardFooterMode then
      local function syncScopeChecked(checkbox, key)
        if checkbox then
          checkbox:SetChecked(scope[key] and true or false)
        end
      end
      syncScopeChecked(list, "guild")
      syncScopeChecked(grid, "realm")
      syncScopeChecked(solo, "faction")
      if deadScope then
        deadScope:Show()
        syncScopeChecked(deadScope, "dead")
      end
      if DashboardFrame.UseCharacterPanelCheckbox then
        DashboardFrame.UseCharacterPanelCheckbox:Hide()
      end
      if DashboardFrame.UseCharacterPanelLabel then
        DashboardFrame.UseCharacterPanelLabel:SetText(string_format("Players: %d", tonumber(playerCount) or 0))
        DashboardFrame.UseCharacterPanelLabel:Show()
      end
      return
    end

    local function setupScopeCheckbox(checkbox, label, key)
      if not checkbox then return end
      checkbox:Enable()
      checkbox:SetChecked(scope[key] and true or false)
      checkbox:SetScript("OnClick", function(self)
        if lb and lb.SetScopeValue then
          lb:SetScopeValue(key, self:GetChecked())
        end
      end)
      if checkbox.text then
        checkbox.text:SetText(label)
        checkbox.text:SetTextColor(0.922, 0.871, 0.761, 1)
      elseif checkbox.Text then
        checkbox.Text:SetText(label)
        checkbox.Text:SetTextColor(0.922, 0.871, 0.761, 1)
      end
    end

    setupScopeCheckbox(list, "Guild", "guild")
    setupScopeCheckbox(grid, (addon.IsForeverClient and addon.IsForeverClient()) and "Ruleset" or "Realm", "realm")
    setupScopeCheckbox(solo, "Faction", "faction")
    if deadScope then
      deadScope:Show()
      setupScopeCheckbox(deadScope, "Dead", "dead")
    end

    DashboardFrame._hcaLeaderboardFooterMode = true

    if DashboardFrame.UseCharacterPanelCheckbox then
      DashboardFrame.UseCharacterPanelCheckbox:Hide()
    end
    if DashboardFrame.UseCharacterPanelLabel then
      DashboardFrame.UseCharacterPanelLabel:SetText(string_format("Players: %d", tonumber(playerCount) or 0))
      DashboardFrame.UseCharacterPanelLabel:Show()
    end
    return
  end

  DashboardFrame._hcaLeaderboardFooterMode = nil
  if DashboardFrame.LayoutLabel then
    DashboardFrame.LayoutLabel:SetText("Layout:")
  end
  if deadScope then
    deadScope:Hide()
  end
  if list then
    list.text:SetText("List")
    list.text:SetTextColor(0.922, 0.871, 0.761, 1)
    list:SetScript("OnClick", function(self)
      if not self:GetChecked() then
        self:SetChecked(true)
        return
      end
      SetModernRowsEnabled(true)
    end)
  end
  if grid then
    grid.text:SetText("Grid")
    grid.text:SetTextColor(0.922, 0.871, 0.761, 1)
    grid:SetScript("OnClick", function(self)
      if not self:GetChecked() then
        self:SetChecked(true)
        return
      end
      SetModernRowsEnabled(false)
    end)
  end
  if solo then
    solo:SetScript("OnClick", function(self)
      if self:IsEnabled() then
        local isChecked = self:GetChecked()
        if type(GetCharDB) == "function" then
          local _, cdb = GetCharDB()
          if cdb and cdb.settings then
            cdb.settings.soloAchievements = isChecked
            RefreshAllAchievementPoints()
            if DASHBOARD and DASHBOARD.rows then
              for _, row in ipairs(DASHBOARD.rows) do
                if row:IsShown() then
                  UpdateStatusTextDashboard(row)
                end
              end
            end
          end
        end
      end
    end)
  end
  UpdateLayoutCheckboxes(IsModernRowsEnabled())

  if DashboardFrame._hcaLegacyEmbedded then
    if DashboardFrame.UseCharacterPanelCheckbox then
      DashboardFrame.UseCharacterPanelCheckbox:Hide()
      DashboardFrame.UseCharacterPanelCheckbox:EnableMouse(false)
    end
    if DashboardFrame.UseCharacterPanelLabel then
      DashboardFrame.UseCharacterPanelLabel:Hide()
    end
    return
  end

  if DashboardFrame.UseCharacterPanelCheckbox then
    DashboardFrame.UseCharacterPanelCheckbox:Show()
    if addon and addon.GetSetting then
      DashboardFrame.UseCharacterPanelCheckbox:SetChecked(addon.GetSetting("useCharacterPanel", true))
    end
  end
  if DashboardFrame.UseCharacterPanelLabel then
    DashboardFrame.UseCharacterPanelLabel:SetText("Show Achievements on the Character Info Panel")
    DashboardFrame.UseCharacterPanelLabel:Show()
  end
end

-- ---------- Icon Factory ----------
local function CreateDashboardIcon(parent)
  local icon = CreateFrame("Button", nil, parent)
  icon:SetSize(ICON_SIZE, ICON_SIZE)
  icon:RegisterForClicks("AnyUp")

  -- Create a clipper so we can oversize the icon texture without it bleeding past the frame textures.
  -- (Mask textures aren't consistently available across Classic-era builds.)
  icon.IconClip = CreateFrame("Frame", nil, icon)
  icon.IconClip:SetSize(ICON_SIZE, ICON_SIZE)
  icon.IconClip:SetPoint("CENTER", icon, "CENTER", 0, 0)
  icon.IconClip:SetClipsChildren(true)

  -- Create the achievement icon (intentionally oversized; clipped by IconClip)
  icon.Icon = icon.IconClip:CreateTexture(nil, "ARTWORK")
  icon.Icon:SetSize(ICON_SIZE + 4, ICON_SIZE + 4)
  icon.Icon:SetPoint("CENTER", icon.IconClip, "CENTER", 0, 0)
  icon.Icon:SetTexCoord(0, 1, 0, 1)

  -- Create status frames that match the list view styling
  -- Important: attach these to IconClip so they always render ABOVE the icon (same frame),
  -- avoiding cases where the child frame's ARTWORK can appear above the parent's OVERLAY.
  icon.FrameGold = icon.IconClip:CreateTexture(nil, "OVERLAY", nil, 1)
  icon.FrameGold:SetSize(ICON_SIZE, ICON_SIZE)
  icon.FrameGold:SetPoint("CENTER", icon.IconClip, "CENTER", 0, 0)
  icon.FrameGold:SetTexture("Interface\\AddOns\\HardcoreAchievements\\Images\\frame_gold.png")
  icon.FrameGold:SetTexCoord(0, 1, 0, 1)
  icon.FrameGold:Hide()

  icon.FrameSilver = icon.IconClip:CreateTexture(nil, "OVERLAY", nil, 1)
  icon.FrameSilver:SetSize(ICON_SIZE, ICON_SIZE)
  icon.FrameSilver:SetPoint("CENTER", icon.IconClip, "CENTER", 0, 0)
  icon.FrameSilver:SetTexture("Interface\\AddOns\\HardcoreAchievements\\Images\\frame_silver.png")
  icon.FrameSilver:SetTexCoord(0, 1, 0, 1)
  icon.FrameSilver:Show()
  
  -- Status overlays (green check / red X)
  icon.StatusCheck = icon.IconClip:CreateTexture(nil, "OVERLAY", nil, 2)
  icon.StatusCheck:SetSize(ICON_SIZE - 32, ICON_SIZE - 32)
  icon.StatusCheck:SetPoint("CENTER", icon.IconClip, "CENTER", 0, 0)
  icon.StatusCheck:SetTexture("Interface\\AddOns\\HardcoreAchievements\\Images\\ReadyCheck-Ready.png")
  icon.StatusCheck:SetTexCoord(0, 1, 0, 1)
  icon.StatusCheck:Hide()

  icon.StatusFail = icon.IconClip:CreateTexture(nil, "OVERLAY", nil, 2)
  icon.StatusFail:SetSize(ICON_SIZE - 32, ICON_SIZE - 32)
  icon.StatusFail:SetPoint("CENTER", icon.IconClip, "CENTER", 0, 0)
  icon.StatusFail:SetTexture("Interface\\AddOns\\HardcoreAchievements\\Images\\ReadyCheck-NotReady.png")
  icon.StatusFail:SetTexCoord(0, 1, 0, 1)
  icon.StatusFail:Hide()

  -- Create SSF mode border as a purple/blue glow circle around the icon
  icon.SSFBorder = icon:CreateTexture(nil, "BACKGROUND")
  icon.SSFBorder:SetSize(ICON_SIZE + 4, ICON_SIZE + 4) -- Slightly larger than other borders
  icon.SSFBorder:SetPoint("CENTER", icon, "CENTER", 0, 0)
  icon.SSFBorder:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask")
  icon.SSFBorder:SetTexCoord(0, 1, 0, 1)
  icon.SSFBorder:SetVertexColor(0.5, 0.3, 0.9, 0.6) -- Purple glow
  icon.SSFBorder:Hide()

  -- Highlight glow on hover
  icon.Highlight = icon:CreateTexture(nil, "HIGHLIGHT")
  icon.Highlight:SetTexture("Interface\\AddOns\\HardcoreAchievements\\Images\\grid_texture.png")
  icon.Highlight:SetPoint("CENTER", icon, "CENTER", 0, 0)
  icon.Highlight:SetSize(ICON_SIZE, ICON_SIZE)
  icon.Highlight:SetVertexColor(1, 1, 1, 1)
  icon.Highlight:SetBlendMode("ADD")
  icon.Highlight:Hide()

  icon:SetScript("OnEnter", function(self)
    if self.Highlight then
      self.Highlight:Show()
    end
    -- Use centralized tooltip function with source row directly
    if ShowAchievementTooltip and self.sourceRow then
      ShowAchievementTooltip(self, self.sourceRow)
    end
  end)
  
  -- Shift click to link achievement bracket into chat or track/untrack (matches CreateAchievementRow behavior)
  icon:SetScript("OnMouseUp", function(self, button)
    if button == "LeftButton" and IsShiftKeyDown() and self.achId then
      local editBox = ChatEdit_GetActiveWindow()
      
      -- Check if chat edit box is active/visible
      if editBox and editBox:IsVisible() then
        -- Chat edit box is active: link achievement (original behavior)
        local bracket = GetAchievementBracket and GetAchievementBracket(self.achId) or string_format("[HCA:(%s)]", tostring(self.achId))
        local currentText = editBox:GetText() or ""
        if currentText == "" then
          editBox:SetText(bracket)
        else
          editBox:SetText(currentText .. " " .. bracket)
        end
        editBox:SetFocus()
      else
        -- Chat edit box is NOT active: track/untrack achievement
        if not AchievementTracker then
          print("|cffff0000[Hardcore Achievements]|r Achievement tracker not available. Please reload your UI (/reload).")
          return
        end
        
        local achId = self.achId
        if not achId then
          return
        end
        
        -- Get title from source row if available
        local title = nil
        if self.sourceRow and self.sourceRow.Title and self.sourceRow.Title.GetText then
          title = self.sourceRow.Title:GetText()
        elseif self.sourceRow and self.sourceRow.title then
          title = self.sourceRow.title
        end
        
        -- Strip color codes from title if present
        if title then
          title = title:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
        else
          title = tostring(achId)
        end
        
        local isTracked = AchievementTracker:IsTracked(achId)
        
        if isTracked then
          AchievementTracker:UntrackAchievement(achId)
        else
          AchievementTracker:TrackAchievement(achId, title)
        end
      end
    end
  end)
  icon:SetScript("OnLeave", function(self)
    GameTooltip:Hide()
    if self.Highlight then
      self.Highlight:Hide()
    end
  end)

  icon:SetScript("OnHide", function(self)
    if self.Highlight then
      self.Highlight:Hide()
    end
  end)

  return icon
end

-- ---------- Layout ----------
local function GetGridCols()
  if DashboardFrame and DashboardFrame._hcaLegacyEmbedded then
    return GRID_COLS_FOREVER
  end
  return GRID_COLS
end

local function ApplyForeverScrollInset()
  if not DashboardFrame or not DashboardFrame._hcaLegacyEmbedded or not DashboardFrame.Scroll then
    return
  end
  local headerInset = DashboardFrame._hcaLegacyHeaderHeight or EMBEDDED_HEADER_INSET
  DashboardFrame.Scroll:ClearAllPoints()
  DashboardFrame.Scroll:SetPoint("TOPLEFT", DashboardFrame, "TOPLEFT", 8 + TAB_PANEL_WIDTH, -(headerInset + FOREVER_CONTENT_EXTRA_INSET))
  DashboardFrame.Scroll:SetPoint("BOTTOMRIGHT", DashboardFrame, "BOTTOMRIGHT", -20, 24)
end

local function LayoutIcons(container, icons)
  if not container or not icons then return end
  
  -- Only layout visible icons
  local visibleIcons = {}
  for i, icon in ipairs(icons) do
    if icon:IsShown() then
      table_insert(visibleIcons, icon)
    end
  end
  
  local cols = GetGridCols()
  local totalIcons = #visibleIcons
  local rows = math.ceil(totalIcons / cols)
  local startX = ICON_PADDING
  local startY = -ICON_PADDING
  
  for i, icon in ipairs(visibleIcons) do
    local col = ((i - 1) % cols)
    local row = math.floor((i - 1) / cols)
    
    local x = startX + col * (ICON_SIZE + ICON_PADDING)
    local y = startY - row * (ICON_SIZE + ICON_PADDING)
    
    icon:ClearAllPoints()
    icon:SetPoint("TOPLEFT", container, "TOPLEFT", x, y)
  end

  local neededH = rows * (ICON_SIZE + ICON_PADDING) + ICON_PADDING
  container:SetHeight(math.max(neededH, 1))
end

-- ---------- Build Classic Grid ----------
function DASHBOARD:BuildClassicGrid(srcRows)
  -- Hide all existing rows if any (including their borders)
  if self.rows then 
    for _, row in ipairs(self.rows) do 
      row:Hide()
      if row.Border then row.Border:Hide() end
      if row.Background then row.Background:Hide() end
    end 
  end
  
  self.icons = self.icons or {}
  
  -- First, hide all existing icons
  for i = 1, #self.icons do
    self.icons[i]:Hide()
  end
  
  local isDashboardView = DashboardFrame and DashboardFrame.SelectedTabKey == "summary"
  local recentSet = nil
  if isDashboardView then
    recentSet = GetMostRecentCompletedSet(srcRows, 4)
  end

  -- Collect rows that should show in the grid (same filter as below)
  local visibleForGrid = {}
  for _, srow in ipairs(srcRows) do
      local data = ReadRowData(srow)
      local shouldShow = false
      local isCompleted = data.completed == true
      local isFailed = false
      if IsRowOutleveled and type(IsRowOutleveled) == "function" then
        isFailed = IsRowOutleveled(srow)
      else
        isFailed = data.outleveled or false
      end
      local isAvailable = not isCompleted and not isFailed
      local showCompleted, showAvailable, showFailed = true, true, true
      if not isDashboardView then
        showCompleted, showAvailable, showFailed = GetDashboardStatusFilters()
      end
      if (isCompleted and showCompleted) or (isAvailable and showAvailable) or (isFailed and showFailed) then
        shouldShow = true
      end
      if data.hiddenUntilComplete and not data.completed then shouldShow = false end
      if data.hiddenByProfession then shouldShow = false end
      if isDashboardView then
        local key = tostring(srow.achId or srow.id or "")
        shouldShow = (data.completed == true) and recentSet and recentSet[key] == true
      else
        if srow._def and not ShouldShowBySelectedTab(srow._def) then shouldShow = false end
      end
      if shouldShow and srow._def and not ShouldShowDashboardDungeonVariation(srow._def, isCompleted) then
        shouldShow = false
      end
      if shouldShow then
        table_insert(visibleForGrid, srow)
      end
  end

  -- Sort by level (ascending) to match list view and character frame ordering.
  -- Profession tab only: keep incomplete rows first, completed at the bottom.
  local isProfessionTab = DashboardFrame and DashboardFrame.SelectedTabKey == "profession"
  local isExplorationTab = DashboardFrame and DashboardFrame.SelectedTabKey == "exploration"
  table_sort(visibleForGrid, function(a, b)
    if isProfessionTab then
      local aCompleted = not not a.completed
      local bCompleted = not not b.completed
      if aCompleted ~= bCompleted then
        return not aCompleted
      end
    end
    local aFailed = IsRowOutleveled and type(IsRowOutleveled) == "function" and IsRowOutleveled(a)
    local bFailed = IsRowOutleveled and type(IsRowOutleveled) == "function" and IsRowOutleveled(b)
    if aFailed ~= bFailed then
      return not aFailed
    end
    -- Exploration tab only: pin continent metas above per-zone Explore rows.
    if isExplorationTab then
      local aContinent = a._def and a._def.isContinentExploration
      local bContinent = b._def and b._def.isContinentExploration
      if (not not aContinent) ~= (not not bContinent) then
        return aContinent and true or false
      end
    end
    local la = (a.maxLevel ~= nil) and a.maxLevel or 9999
    local lb = (b.maxLevel ~= nil) and b.maxLevel or 9999
    if la ~= lb then return la < lb end
    local at = (a.Title and a.Title.GetText and a.Title:GetText()) or (a.id or "")
    local bt = (b.Title and b.Title.GetText and b.Title:GetText()) or (b.id or "")
    return tostring(at) < tostring(bt)
  end)

  local needed = 0
  for _, srow in ipairs(visibleForGrid) do
      local data = ReadRowData(srow)
      local shouldShow = true

      needed = needed + 1
        local icon = self.icons[needed]
        if not icon then
          icon = CreateDashboardIcon(self.Content)
          self.icons[needed] = icon
        end

        icon.id        = data.id
        icon.achId     = data.achId or data.id  -- Store achId for tooltip lookup
        icon.completed = data.completed
        icon.requiredKills = data.requiredKills  -- Store requiredKills for dungeon achievements
        
        -- Store reference to source row for tooltip function (it can extract data directly from row)
        icon.sourceRow = srow

        local iconTexture = data.iconTex or 136116
        icon.Icon:SetTexture(iconTexture)
        icon.Icon:SetTexCoord(0, 1, 0, 1)

        if icon.Mask then
          if icon.Icon.RemoveMaskTexture then
            icon.Icon:RemoveMaskTexture(icon.Mask)
          end
          icon.Mask:Hide()
          icon.Mask:SetParent(nil)
          icon.Mask = nil
        end

        -- Set icon appearance based on status
        local isFailed = false
        if IsRowOutleveled and type(IsRowOutleveled) == "function" then
          isFailed = IsRowOutleveled(srow)
        else
          isFailed = data.outleveled or false
        end

        if data.completed then
          -- Completed: full color
          icon.Icon:SetDesaturated(false)
          icon.Icon:SetAlpha(1.0)
          icon.Icon:SetVertexColor(1.0, 1.0, 1.0)
        elseif isFailed then
          -- Failed: red tint, not desaturated
          icon.Icon:SetDesaturated(true)
          icon.Icon:SetAlpha(1.0)
          icon.Icon:SetVertexColor(0.85, 0.45, 0.45)
        else
          -- Incomplete and available: desaturated
          icon.Icon:SetDesaturated(true)
          icon.Icon:SetAlpha(1.0)
          icon.Icon:SetVertexColor(1.0, 1.0, 1.0)
        end

        -- Set completion border
        icon.StatusCheck:Hide()
        icon.StatusFail:Hide()

        if data.completed then
          icon.StatusCheck:Show()
        elseif isFailed then
          icon.StatusFail:Show()
        end

        if icon.achId then
          if icon.FrameGold then icon.FrameGold:Hide() end
          if icon.FrameSilver then icon.FrameSilver:Hide() end
          if data.completed then
            if icon.FrameGold then icon.FrameGold:Show() end
          else
            if icon.FrameSilver then icon.FrameSilver:Show() end
          end
        end

        -- Show the icon
        icon:Show()
  end

  LayoutIcons(self.Content, self.icons)
end

-- ---------- Create/Update Modern Row ----------
local function CreateDashboardModernRow(parent, srow)
    if not parent or not srow then return nil end
    
    local ROW_SIDE_INSET = 8 -- add a little breathing room on both sides in list view
    local SCROLL_GUTTER = 0  -- keep a small gutter for the scrollbar

    local row = CreateFrame("Frame", nil, parent)
    -- Get container width and set row to full width minus 5px for scrollbar spacing, taller
    local containerWidth = (parent:GetWidth() or 310) - (ROW_SIDE_INSET * 2) - SCROLL_GUTTER
    row:SetSize(containerWidth, 60)
    row:SetClipsChildren(false)
    
    -- Extract data from source row (use secret placeholders for incomplete secret achievements)
    local iconTex, title, tooltip, points = getDisplayValues(srow)
    local zone = srow.zone or ""
    local achId = srow.achId or srow.id
    local level = srow.maxLevel or 0
    local def = srow._def or (addon and addon.AchievementDefs and addon.AchievementDefs[achId])
    
    -- icon
    row.Icon = row:CreateTexture(nil, "ARTWORK")
    row.Icon:SetSize(41, 41)
    row.Icon:SetPoint("LEFT", row, "LEFT", 10, -2)
    row.Icon:SetTexture(iconTex)
    row.Icon:SetTexCoord(0.025, 0.975, 0.025, 0.975)
    
    -- IconFrame overlays (gold for completed, disabled for failed, silver for available)
    -- Gold frame (completed)
    row.IconFrameGold = row:CreateTexture(nil, "OVERLAY", nil, 7)
    row.IconFrameGold:SetSize(42, 42)
    row.IconFrameGold:SetPoint("CENTER", row.Icon, "CENTER", 0, 0)
    row.IconFrameGold:SetTexture("Interface\\AddOns\\HardcoreAchievements\\Images\\frame_gold.png")
    row.IconFrameGold:SetDrawLayer("OVERLAY", 1)
    row.IconFrameGold:Hide()
    
    -- Silver frame (available/disabled) - default
    row.IconFrame = row:CreateTexture(nil, "OVERLAY", nil, 7)
    row.IconFrame:SetSize(42, 42)
    row.IconFrame:SetPoint("CENTER", row.Icon, "CENTER", 0, 0)
    row.IconFrame:SetTexture("Interface\\AddOns\\HardcoreAchievements\\Images\\frame_silver.png")
    row.IconFrame:SetDrawLayer("OVERLAY", 1)
    row.IconFrame:Show()
    
    -- Icon overlay (for failed state - red X); draw above silver/gold frames
    row.IconOverlay = row:CreateTexture(nil, "OVERLAY")
    row.IconOverlay:SetSize(24, 24) -- Increased from 20x20 to 24x24 to match scale
    row.IconOverlay:SetPoint("CENTER", row.Icon, "CENTER", 0, 0)
    row.IconOverlay:SetDrawLayer("OVERLAY", 2)
    row.IconOverlay:Hide()
    
    -- title
    row.Title = row:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    row.Title:SetText(title)
    row.Title:SetTextColor(1, 1, 1)
    
    -- title drop shadow (strip color codes so shadow is always black)
    row.TitleShadow = row:CreateFontString(nil, "BACKGROUND", "GameFontNormal")
    row.TitleShadow:SetText(StripColorCodes(title))
    row.TitleShadow:SetTextColor(0, 0, 0, 0.5)
    row.TitleShadow:SetDrawLayer("BACKGROUND", 0)
    
    -- subtitle / progress
    row.Sub = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    row.Sub:SetPoint("TOPLEFT", row.Title, "BOTTOMLEFT", 0, -2)
    row.Sub:SetWidth(265)
    row.Sub:SetJustifyH("LEFT")
    row.Sub:SetJustifyV("TOP")
    row.Sub:SetWordWrap(true)
    row.Sub:SetTextColor(0.5, 0.5, 0.5)
    do
        local defaultSub = srow._defaultSubText
        if defaultSub == nil then
            -- Incomplete secret achievements: hide level/subtext (match character frame behavior)
            if srow.isSecretAchievement and not srow.completed then
                defaultSub = ""
            elseif level and level > 0 then
                defaultSub = (LEVEL or "Level") .. " " .. level
            else
                defaultSub = ""
            end
        end
        row.Sub:SetText(defaultSub)
        row._defaultSubText = defaultSub
    end
    HookDashboardSubTextUpdates(row)
    row.UpdateTextLayout = UpdateDashboardRowTextLayout
    UpdateDashboardRowTextLayout(row)
    
    -- Circular frame for points (increased size)
    row.PointsFrame = CreateFrame("Frame", nil, row)
    row.PointsFrame:SetSize(56, 56) -- Increased from 48x48 to 56x56
    row.PointsFrame:SetPoint("RIGHT", row, "RIGHT", -15, -2)
    
    row.PointsFrame.Texture = row.PointsFrame:CreateTexture(nil, "BACKGROUND")
    row.PointsFrame.Texture:SetTexture("Interface\\AddOns\\HardcoreAchievements\\Images\\ring_disabled.png")
    row.PointsFrame.Texture:SetAllPoints(row.PointsFrame)
    
    -- Variation overlay texture (solo/duo/trio) - appears on top of ring texture
    row.PointsFrame.VariationOverlay = row.PointsFrame:CreateTexture(nil, "OVERLAY", nil, 1)
    -- Set size (width, height) and position (x, y offsets from center)
    row.PointsFrame.VariationOverlay:SetSize(58, 51)  -- Width, Height (matches PointsFrame size)
    row.PointsFrame.VariationOverlay:SetPoint("CENTER", row.PointsFrame, "CENTER", -8, 1)  -- X offset, Y offset
    row.PointsFrame.VariationOverlay:SetAlpha(1)
    row.PointsFrame.VariationOverlay:Hide()
    
    row.Points = row.PointsFrame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    row.Points:SetPoint("CENTER", row.PointsFrame, "CENTER", 0, 0)
    row.Points:SetText(tostring(points))
    row.Points:SetTextColor(1, 1, 1)

    -- 0-point shield icon (UI-only; toggle via UpdatePointsDisplayDashboard)
    row.NoPointsIcon = row.PointsFrame:CreateTexture(nil, "OVERLAY", nil, 2)
    row.NoPointsIcon:SetTexture("Interface\\AddOns\\HardcoreAchievements\\Images\\noPoints.png")
    row.NoPointsIcon:SetSize(16, 20)
    row.NoPointsIcon:SetPoint("CENTER", row.PointsFrame, "CENTER", 0, 0)
    row.NoPointsIcon:Hide()
    
    row.PointsFrame.Checkmark = row.PointsFrame:CreateTexture(nil, "OVERLAY")
    row.PointsFrame.Checkmark:SetSize(20, 20) -- Increased from 16x16 to 20x20 to match scale
    row.PointsFrame.Checkmark:SetPoint("CENTER", row.PointsFrame, "CENTER", 0, 0)
    row.PointsFrame.Checkmark:Hide()
    
    -- timestamp
    row.TS = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    row.TS:SetPoint("RIGHT", row.PointsFrame, "LEFT", -10, 0)
    row.TS:SetJustifyH("RIGHT")
    row.TS:SetJustifyV("TOP")
    row.TS:SetText("")
    row.TS:SetTextColor(1, 1, 1, 0.5)
    
    -- border texture (child of DashboardFrame.Scroll for clipping)
    if not DashboardFrame.BorderClip then
        -- Create border clipping frame if it doesn't exist
        DashboardFrame.BorderClip = CreateFrame("Frame", nil, DashboardFrame)
        DashboardFrame.BorderClip:SetPoint("TOPLEFT", DashboardFrame.Scroll, "TOPLEFT", -10, 2)
        DashboardFrame.BorderClip:SetPoint("BOTTOMRIGHT", DashboardFrame.Scroll, "BOTTOMRIGHT", 10, -2)
        DashboardFrame.BorderClip:SetClipsChildren(true)
    end
    
    row.Background = DashboardFrame.BorderClip:CreateTexture(nil, "BACKGROUND")
    row.Background:SetDrawLayer("BACKGROUND", 0)
    row.Background:SetTexture("Interface\\AddOns\\HardcoreAchievements\\Images\\row_texture.png")
    row.Background:SetVertexColor(1, 1, 1)
    row.Background:SetAlpha(1)
    row.Background:Hide()
    
    row.Border = DashboardFrame.BorderClip:CreateTexture(nil, "BACKGROUND")
    row.Border:SetDrawLayer("BACKGROUND", 1)
    row.Border:SetTexture("Interface\\AddOns\\HardcoreAchievements\\Images\\row-border.png")
    row.Border:SetSize(256, 32)
    row.Border:SetAlpha(0.5)
    row.Border:Hide()
    
    -- highlight/tooltip
    row:EnableMouse(true)
    row.highlight = DashboardFrame.BorderClip:CreateTexture(nil, "BACKGROUND", nil, 0)
    row.highlight:SetPoint("TOPLEFT", row, "TOPLEFT", -4, 0)
    row.highlight:SetPoint("BOTTOMRIGHT", row, "BOTTOMRIGHT", 3, -1)
    row.highlight:SetTexture("Interface\\AddOns\\HardcoreAchievements\\Images\\row_texture.png")
    row.highlight:SetVertexColor(1, 1, 1, 0.75)
    row.highlight:SetBlendMode("ADD")
    row.highlight:Hide()
    
    row:SetScript("OnEnter", function(self)
        if self.highlight then
            self.highlight:SetVertexColor(1, 1, 1, 0.75)
        end
        self.highlight:Show()
        if ShowAchievementTooltip then
            ShowAchievementTooltip(self, self.sourceRow or self)
        end
    end)
    
    row:SetScript("OnLeave", function(self)
        self.highlight:Hide()
        GameTooltip:Hide()
    end)
    
    row:SetScript("OnMouseUp", function(self, button)
        if button == "LeftButton" and IsShiftKeyDown() and self.achId then
            local editBox = ChatEdit_GetActiveWindow()
            
            -- Check if chat edit box is active/visible
            if editBox and editBox:IsVisible() then
                -- Chat edit box is active: link achievement (original behavior)
                local bracket = GetAchievementBracket and GetAchievementBracket(self.achId) or string_format("[HCA:(%s)]", tostring(self.achId))
                local currentText = editBox:GetText() or ""
                if currentText == "" then
                    editBox:SetText(bracket)
                else
                    editBox:SetText(currentText .. " " .. bracket)
                end
                editBox:SetFocus()
            else
                -- Chat edit box is NOT active: track/untrack achievement
                if not AchievementTracker then
                    print("|cffff0000[Hardcore Achievements]|r Achievement tracker not available. Please reload your UI (/reload).")
                    return
                end
                
                local achId = self.achId or self.id
                if not achId then
                    return
                end
                
                -- Get title from row Title or source row
                local title = nil
                if self.Title and self.Title.GetText then
                    title = self.Title:GetText()
                elseif self.sourceRow and self.sourceRow.Title and self.sourceRow.Title.GetText then
                    title = self.sourceRow.Title:GetText()
                elseif self.sourceRow and self.sourceRow.title then
                    title = self.sourceRow.title
                end
                
                -- Strip color codes from title if present
                if title then
                    title = title:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
                else
                    title = tostring(achId)
                end
                
                local isTracked = AchievementTracker:IsTracked(achId)
                
                if isTracked then
                    AchievementTracker:UntrackAchievement(achId)
                else
                    AchievementTracker:TrackAchievement(achId, title)
                end
            end
        end
    end)
    
    -- Store reference to source row
    row._achId = achId
    row._title = title
    row._def = def or (srow and srow._def) or (addon and addon.AchievementDefs and addon.AchievementDefs[achId])
    row._tooltip = tooltip
    row._zone = zone
    row.sourceRow = srow
    row.requiredKills = srow.requiredKills
    row.requiredAchievements = srow.requiredAchievements
    row.requiredQuestId = srow.requiredQuestId or (def and def.requiredQuestId)
    
    -- Store data
    row.achId = achId
    row.id = achId
    row.originalPoints = points
    row.points = points
    row.completed = srow.completed or false
    row.maxLevel = level > 0 and level or nil
    row.tooltip = tooltip
    row.zone = zone
    -- Store trackers from source row first (used for allowSoloDouble default)
    row.killTracker = srow.killTracker
    row.questTracker = srow.questTracker
    if def and def.allowSoloDouble ~= nil then
        row.allowSoloDouble = def.allowSoloDouble and true or false
    elseif srow.allowSoloDouble ~= nil then
        row.allowSoloDouble = srow.allowSoloDouble and true or false
    else
        -- Match CreateAchievementRow: kill-tracked achievements solo-double by default
        row.allowSoloDouble = (row.killTracker ~= nil) and true or false
    end
    row.isSecretAchievement = (def and (def.secret or def.isSecretAchievement)) or (srow.isSecretAchievement)
    
    -- Apply styling
    UpdateRowBorderColorDashboard(row)
    UpdatePointsDisplayDashboard(row)
    ApplyOutleveledStyleDashboard(row)
    PositionRowBorderDashboard(row)
    
    -- Update status text using centralized logic
    UpdateStatusTextDashboard(row)
    
    return row
end

local function UpdateDashboardModernRow(row, srow)
    if not row or not srow then return end
    
    -- Update data from source row (use secret placeholders for incomplete secret achievements)
    local iconTex, title, tooltip, points = getDisplayValues(srow)
    local level = srow.maxLevel or 0
    local achId = srow.achId or srow.id
    local def = srow._def or (addon and addon.AchievementDefs and addon.AchievementDefs[achId])
    
    if row.Icon then row.Icon:SetTexture(iconTex) end
    if row.Title then row.Title:SetText(title) end
    if row.TitleShadow then row.TitleShadow:SetText(StripColorCodes(title)) end
    if row.Points then row.Points:SetText(tostring(points)) end
    
    -- Update stored data
    row.achId = achId
    row.id = achId
    row.points = points
    row.completed = srow.completed or false
    row.maxLevel = level > 0 and level or nil
    row.sourceRow = srow
    row._def = def
    row.requiredAchievements = srow.requiredAchievements
    row.requiredKills = srow.requiredKills
    row.requiredQuestId = srow.requiredQuestId or (def and def.requiredQuestId)
    row.tooltip = tooltip or srow.tooltip or srow._tooltip or ""
    row._tooltip = row.tooltip
    row.zone = srow.zone or srow._zone
    row._zone = row.zone
    row._title = title
    row.isSecretAchievement = (def and (def.secret or def.isSecretAchievement)) or (srow.isSecretAchievement)
    
    -- Update default sub text to ensure it matches the current achievement
    if level and level > 0 then
        row._defaultSubText = (LEVEL or "Level") .. " " .. level
    else
        row._defaultSubText = ""
    end
    
    if not row.Background and DashboardFrame then
        if not DashboardFrame.BorderClip then
            DashboardFrame.BorderClip = CreateFrame("Frame", nil, DashboardFrame)
            DashboardFrame.BorderClip:SetPoint("TOPLEFT", DashboardFrame.Scroll, "TOPLEFT", -10, 2)
            DashboardFrame.BorderClip:SetPoint("BOTTOMRIGHT", DashboardFrame.Scroll, "BOTTOMRIGHT", 10, -2)
            DashboardFrame.BorderClip:SetClipsChildren(true)
        end
        row.Background = DashboardFrame.BorderClip:CreateTexture(nil, "BACKGROUND")
        row.Background:SetDrawLayer("BACKGROUND", 0)
        row.Background:SetTexture("Interface\\AddOns\\HardcoreAchievements\\Images\\row_texture.png")
        row.Background:SetVertexColor(1, 1, 1)
        row.Background:SetAlpha(1)
        row.Background:Hide()
    end
    
    -- Store trackers from source row
    row.killTracker = srow.killTracker
    row.questTracker = srow.questTracker
    if def and def.allowSoloDouble ~= nil then
        row.allowSoloDouble = def.allowSoloDouble and true or false
    elseif srow.allowSoloDouble ~= nil then
        row.allowSoloDouble = srow.allowSoloDouble and true or false
    else
        row.allowSoloDouble = (row.killTracker ~= nil) and true or false
    end
    
    -- Update timestamp display based on completion or failure state
    if row.TS then
        if row.completed and type(GetCharDB) == "function" then
            local _, cdb = GetCharDB()
            local achKey = tostring(achId or "")
            if achKey ~= "" and cdb and cdb.achievements and cdb.achievements[achKey] then
                local timestamp = cdb.achievements[achKey].completedAt
                if timestamp then
                    row.TS:SetText(FormatTimestampDashboard(timestamp))
                else
                    row.TS:SetText(FormatTimestampDashboard(time()))
                end
            else
                row.TS:SetText(FormatTimestampDashboard(time()))
            end
        elseif IsDashboardRowOutleveled(row) then
            local failedAt = nil
            if addon and addon.GetFailureTimestamp then
                failedAt = addon.GetFailureTimestamp(tostring(achId or ""))
            end
            if not failedAt and addon and addon.EnsureFailureTimestamp then
                failedAt = addon.EnsureFailureTimestamp(tostring(achId or ""))
            end
            failedAt = failedAt or time()
            row.TS:SetText(FormatTimestampDashboard(failedAt))
        else
            row.TS:SetText("")
        end
    end

    -- Dashboard tab uses a compact row layout
    ApplyDashboardRecentCompactLayout(row)
    
    -- Apply styling
    UpdateRowBorderColorDashboard(row)
    UpdatePointsDisplayDashboard(row)
    ApplyOutleveledStyleDashboard(row)
    PositionRowBorderDashboard(row)
    
    -- Update status text using centralized logic
    UpdateStatusTextDashboard(row)
end

-- Layout modern rows vertically
local function LayoutModernRows(container, rows)
    if not container or not rows then return end
    
    -- Get container width for full-width rows (minus 5px for scrollbar spacing)
    local isDashboardView = DashboardFrame and DashboardFrame.SelectedTabKey == "summary"
    local ROW_SIDE_INSET = isDashboardView and 16 or 8
    local SCROLL_GUTTER = 0
    local containerWidth = (container:GetWidth() or 310) - (ROW_SIDE_INSET * 2) - SCROLL_GUTTER
    
    local visibleRows = {}
    for i, row in ipairs(rows) do
        if row:IsShown() then
            table_insert(visibleRows, row)
        else
            -- Hide border for hidden rows
            if row.Border then
                row.Border:Hide()
            end
            if row.Background then
                row.Background:Hide()
            end
        end
    end
    
    local totalHeight = 0
    local rowSpacing = isDashboardView and 4 or 6 -- tighter spacing on Summary
    for i, row in ipairs(visibleRows) do
        -- Set row to full width minus 5px for scrollbar spacing
        row:SetWidth(containerWidth)
        
        if i == 1 then
            row:SetPoint("TOPLEFT", container, "TOPLEFT", ROW_SIDE_INSET, 0)
        else
            row:SetPoint("TOPLEFT", visibleRows[i-1], "BOTTOMLEFT", 0, -rowSpacing)
        end
        PositionRowBorderDashboard(row)
        totalHeight = totalHeight + (row:GetHeight() + rowSpacing)
    end
    
    container:SetHeight(math.max(totalHeight + 16, 1))
    if DashboardFrame and DashboardFrame.Scroll then
        DashboardFrame.Scroll:UpdateScrollChildRect()
    end
end

local function EnsureSummaryRecentHeader()
  if not DashboardFrame or not DashboardFrame.Scroll then return end
  if DashboardFrame.SummaryRecentHeaderText then return end

  local title = DashboardFrame:CreateFontString(nil, "OVERLAY", "GameFontHighlightLarge")
  title:SetText("Recent Achievements")
  title:SetTextColor(0.922, 0.871, 0.761)
  title:Hide()
  DashboardFrame.SummaryRecentHeaderText = title
end

local function EnsureDashboardProgressOverviewUI()
  if not DashboardFrame or not DashboardFrame.Content then return end
  if DashboardFrame.ProgressContainer then return end

  local header = DashboardFrame.Content:CreateFontString(nil, "OVERLAY", "GameFontHighlightLarge")
  header:SetText("Progress Overview")
  header:SetTextColor(0.922, 0.871, 0.761)
  header:SetJustifyH("CENTER")
  header:Hide()
  DashboardFrame.ProgressHeaderText = header

  local container = CreateFrame("Frame", nil, DashboardFrame.Content)
  container:SetSize(1, 1)
  container:Hide()
  DashboardFrame.ProgressContainer = container

  container.NoteText = container:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  container.NoteText:SetJustifyH("LEFT")
  container.NoteText:SetJustifyV("TOP")
  container.NoteText:SetWordWrap(true)
  container.NoteText:SetTextColor(0.75, 0.75, 0.75, 1)
  container.NoteText:SetText("Only core achievements are counted towards the total. Any extra achievements earned outside of this will be added to the total count. Meta achievements are what are considered core.")
  container.NoteText:Hide()

  local function CreateProgressBar(parent)
    local bar = CreateFrame("StatusBar", nil, parent)
    bar:SetStatusBarTexture("Interface\\TARGETINGFRAME\\UI-StatusBar")
    bar:SetMinMaxValues(0, 1)
    bar:SetValue(0)
    bar:SetHeight(18)

    local bg = bar:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints(bar)
    bg:SetColorTexture(0, 0, 0, 0.55)
    bar.BG = bg

    -- 1px border outline
    do
      local backdropTemplate = BackdropTemplateMixin and "BackdropTemplate" or nil
      local border = CreateFrame("Frame", nil, bar, backdropTemplate)
      border:SetAllPoints(bar)
      border:SetFrameLevel((bar:GetFrameLevel() or 1) + 2)
      if border.SetBackdrop then
        border:SetBackdrop({
          edgeFile = "Interface\\Buttons\\WHITE8X8",
          edgeSize = 1,
        })
        border:SetBackdropBorderColor(0.282, 0.275, 0.259, 0.9)
        border:SetBackdropColor(0, 0, 0, 0)
      else
        local t = border:CreateTexture(nil, "BORDER")
        t:SetAllPoints(border)
        t:SetColorTexture(0.282, 0.275, 0.259, 0.9)
        t:SetAlpha(0.9)
        border._fallbackFill = t
      end
      bar.Border = border
    end

    local left = bar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    left:SetPoint("LEFT", bar, "LEFT", 8, 0)
    left:SetJustifyH("LEFT")
    left:SetTextColor(1, 1, 1)
    bar.LeftText = left

    local right = bar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    right:SetPoint("RIGHT", bar, "RIGHT", -8, 0)
    right:SetJustifyH("RIGHT")
    right:SetTextColor(1, 1, 1)
    bar.RightText = right

    return bar
  end

  DashboardFrame.ProgressBars = {
    all = CreateProgressBar(container),
    quest = CreateProgressBar(container),
    dungeon = CreateProgressBar(container),
    heroic_dungeon = CreateProgressBar(container),
    raid = CreateProgressBar(container),
    profession = CreateProgressBar(container),
    meta = CreateProgressBar(container),
    reputation = CreateProgressBar(container),
    exploration = CreateProgressBar(container),
    gear_sets = CreateProgressBar(container),
    dungeon_solo = CreateProgressBar(container),
    dungeon_duo = CreateProgressBar(container),
    dungeon_trio = CreateProgressBar(container),
    ridiculous = CreateProgressBar(container),
    secret = CreateProgressBar(container),
    guild = CreateProgressBar(container),
  }
end

local function IsSummaryDataReady(srcRows)
  if not srcRows or type(srcRows) ~= "table" or #srcRows == 0 then
    return false
  end
  -- Ensure rows have defs attached (registration/restoration finished)
  local hasAnyDef = false
  for i = 1, math.min(#srcRows, 50) do
    if srcRows[i] and srcRows[i]._def then
      hasAnyDef = true
      break
    end
  end
  if not hasAnyDef then return false end
  if type(GetCharDB) ~= "function" then
    return false
  end
  -- cdb is nil until the player GUID resolves, which is the genuine "not ready yet" case. Its
  -- achievements table being empty is not: a new character has no records and never will until it earns
  -- one, so requiring a key here left the summary permanently blank on a fresh character.
  local _, cdb = GetCharDB()
  if not (cdb and cdb.achievements) then
    return false
  end
  return true
end

local function ScheduleSummaryRefresh(srcRows)
  if not DashboardFrame or not DashboardFrame.Scroll then return end
  if IsSummaryDataReady(srcRows) then return end
  DashboardFrame._hcaSummaryRefreshPending = true
end

-- Expansion level won't change mid-session; cache once.
local isTBC = GetExpansionLevel and GetExpansionLevel() > 0

local function GetCategoryCountsFromRows(key, srcRows, achievements)
  local total, completed = 0, 0
  if not srcRows or type(srcRows) ~= "table" then return completed, total end
  achievements = achievements or {}

  for _, row in ipairs(srcRows) do
    local def = row and row._def
    if def and DefMatchesTabKey(def, key) then
      total = total + 1
      local achId = tostring(row.achId or row.id or (def and def.achId) or "")
      local rec = (achId ~= "" and achievements) and achievements[achId] or nil
      if (rec and rec.completed == true) or (row and row.completed == true) then
        completed = completed + 1
      end
    end
  end

  return completed, total
end

local function UpdateDashboardProgressOverview(srcRows)
  if not DashboardFrame or not DashboardFrame.Content then return end
  EnsureDashboardProgressOverviewUI()
  if not DashboardFrame.ProgressContainer or not DashboardFrame.ProgressHeaderText or not DashboardFrame.ProgressBars then return end
  if not srcRows or type(srcRows) ~= "table" or #srcRows == 0 then
    DashboardFrame.ProgressContainer:Hide()
    DashboardFrame.ProgressHeaderText:Hide()
    return
  end
  local _, cdb = nil, nil
  if type(GetCharDB) == "function" then
    _, cdb = GetCharDB()
  end
  -- No records is the normal state for a new character, not a sign that anything is missing, so the
  -- bars render at zero instead of the overview staying hidden until the first achievement lands.
  local achievements = (cdb and cdb.achievements) or {}

  local classR, classG, classB = GetPlayerClassColor()

  local function GetCoreAchievementCountsFallback(rows)
    local completed, total = 0, 0
    if not rows then return completed, total end

    for _, row in ipairs(rows) do
      if row then
        local hiddenByProfession = row.hiddenByProfession and not row.completed
        local hiddenUntilComplete = row.hiddenUntilComplete and not row.completed

        local isVariation = row._def and row._def.isVariation
        local isDungeonSet = row._def and row._def.isDungeonSet
        local isReputation = row._def and row._def.isReputation
        local isExploration = row._def and row._def.isExploration
        local isRidiculous = row._def and row._def.isRidiculous
        local isSecret = row._def and row._def.isSecret
        -- Only one player per guild can win each guild first, so unclaimed ones stay out of totals.
        local isGuildFirst = row._def and row._def.isGuildFirst
        local excludeFromCount = row._def and row._def.excludeFromCount

        local shouldCount =
          not hiddenByProfession
          and not hiddenUntilComplete
          and not excludeFromCount
          and (not isVariation or row.completed)
          and (not isDungeonSet or row.completed)
          and (not isReputation or row.completed)
          and (not isExploration or row.completed)
          and (not isRidiculous or row.completed)
          and (not isSecret or row.completed)
          and (not isGuildFirst or row.completed)

        if shouldCount then
          total = total + 1
          if row.completed then
            completed = completed + 1
          end
        end
      end
    end

    return completed, total
  end

  local function SetBar(key, label)
    local bar = DashboardFrame.ProgressBars[key]
    if not bar then return end

    local c, t
    if key == "all" then
      -- Match addon-wide "core + completed misc" counts (same logic as points summary).
      if addon and addon.AchievementCount then
        c, t = addon.AchievementCount()
      else
        c, t = GetCoreAchievementCountsFallback(srcRows)
      end
    elseif key == "profession" then
      -- Only count profession achievements for professions the player actually has.
      -- (Profession rows exist for all professions; addon.Profession hides irrelevant ones.)
      -- Resolve at update time: ProfessionTracker may load after Dashboard.
      local completed, total = 0, 0
      local hasSkillFn = addon and addon.Profession and addon.Profession.PlayerHasSkill
      for _, row in ipairs(srcRows) do
        local def = row and row._def
        if def and def.isProfession == true then
          local achId = tostring(row.achId or row.id or def.achId or "")
          local rec = (achId ~= "" and achievements) and achievements[achId] or nil
          local isCompleted = (rec and rec.completed == true) or (row and row.completed == true)

          local skillID = def.requireProfessionSkillID
          local hasSkill = false
          if type(hasSkillFn) == "function" and skillID then
            hasSkill = hasSkillFn(skillID) == true
          end

          if hasSkill or isCompleted then
            total = total + 1
            if isCompleted then
              completed = completed + 1
            end
          end
        end
      end
      c, t = completed, total
    else
      c, t = GetCategoryCountsFromRows(key, srcRows, achievements)
    end
    bar:SetMinMaxValues(0, math.max(t, 1))
    bar:SetValue(math.min(c, t))
    bar:SetStatusBarColor(classR, classG, classB, 0.85)
    if bar.LeftText then bar.LeftText:SetText(label) end
    if bar.RightText then bar.RightText:SetText(string_format("%d/%d", c, t)) end
    bar:Show()
  end

  -- Hide heroic dungeon bar if not in TBC
  if not isTBC and DashboardFrame.ProgressBars.heroic_dungeon then
    DashboardFrame.ProgressBars.heroic_dungeon:Hide()
  end

  -- Layout / anchoring
  local header = DashboardFrame.ProgressHeaderText
  local container = DashboardFrame.ProgressContainer

  header:ClearAllPoints()
  container:ClearAllPoints()

  -- Anchor under the last visible recent row (or under the recent header if no rows are visible)
  local lastShownRow = nil
  if DASHBOARD and DASHBOARD.rows then
    for i = #DASHBOARD.rows, 1, -1 do
      if DASHBOARD.rows[i] and DASHBOARD.rows[i]:IsShown() then
        lastShownRow = DASHBOARD.rows[i]
        break
      end
    end
  end

  if lastShownRow then
    header:SetPoint("TOP", lastShownRow, "BOTTOM", 0, -12)
  else
    header:SetPoint("TOP", DashboardFrame.Content, "TOP", 0, 0)
  end
  -- give the header a consistent width to center within
  header:SetPoint("LEFT", DashboardFrame.Content, "LEFT", 16, 0)
  header:SetPoint("RIGHT", DashboardFrame.Content, "RIGHT", -16, 0)
  header:Show()

  container:SetPoint("TOPLEFT", header, "BOTTOMLEFT", 0, -6)
  container:SetPoint("TOPRIGHT", DashboardFrame.Content, "TOPRIGHT", -16, 0)
  container:Show()

  local BAR_H = 22
  local BAR_GAP = 6
  local COL_GAP = 10

  local allBar = DashboardFrame.ProgressBars.all
  allBar:ClearAllPoints()
  allBar:SetHeight(BAR_H)
  allBar:SetPoint("TOPLEFT", container, "TOPLEFT", 0, 0)
  allBar:SetPoint("TOPRIGHT", container, "TOPRIGHT", 0, 0)

  -- Columns under the All bar
  local leftKeys, rightKeys
  if isTBC then
    leftKeys = { "quest", "dungeon", "heroic_dungeon", "raid" }
    rightKeys = { "profession", "reputation", "exploration", "secret" }
  else
    leftKeys = { "quest", "dungeon", "profession", "raid" }
    rightKeys = { "reputation", "exploration", "secret" }
  end

  local function LayoutColumn(keys, side)
    for i, key in ipairs(keys) do
      local bar = DashboardFrame.ProgressBars[key]
      if bar and bar:IsShown() then
        bar:ClearAllPoints()
        bar:SetHeight(BAR_H)
        local y = - (BAR_H + BAR_GAP) * (i - 1) - (BAR_H + 10)
        if side == "left" then
          bar:SetPoint("TOPLEFT", container, "TOPLEFT", 0, y)
          bar:SetPoint("TOPRIGHT", container, "TOP", -(COL_GAP * 0.5), y)
        else
          bar:SetPoint("TOPLEFT", container, "TOP", (COL_GAP * 0.5), y)
          bar:SetPoint("TOPRIGHT", container, "TOPRIGHT", 0, y)
        end
      end
    end
  end

  SetBar("all", "Achievements Earned")
  SetBar("quest", "Quests")
  SetBar("dungeon", "Dungeon")
  if isTBC then
    SetBar("heroic_dungeon", "Heroic Dungeon")
  end
  SetBar("raid", "Raid")
  SetBar("profession", "Profession")
  SetBar("meta", "Meta")
  SetBar("reputation", "Reputation")
  SetBar("exploration", "Exploration")
  SetBar("gear_sets", "Gear Sets")
  SetBar("dungeon_solo", "Dungeon Solo")
  SetBar("dungeon_duo", "Dungeon Duo")
  SetBar("dungeon_trio", "Dungeon Trio")
  SetBar("ridiculous", "Ridiculous")
  SetBar("secret", "Secret")
  SetBar("guild", "Guild")

  LayoutColumn(leftKeys, "left")
  LayoutColumn(rightKeys, "right")

  -- Size container so scroll child includes it
  local maxBars = math.max(#leftKeys, #rightKeys)
  local columnsHeight = (BAR_H * maxBars) + (BAR_GAP * (maxBars - 1))
  local barsH = BAR_H + 10 + columnsHeight

  -- Note text under the bars
  local noteTopPad = 8
  local noteBottomPad = 10
  local note = container.NoteText
  if note then
    note:ClearAllPoints()
    note:SetPoint("TOPLEFT", container, "TOPLEFT", 0, -(barsH + noteTopPad))
    note:SetPoint("TOPRIGHT", container, "TOPRIGHT", 0, -(barsH + noteTopPad))
    note:Show()
  end

  local noteH = (note and note.GetStringHeight and note:GetStringHeight()) or 0
  if noteH <= 0 then noteH = 30 end

  container:SetHeight(barsH + noteTopPad + noteH + noteBottomPad)
end

-- ---------- Build Modern Rows ----------
function DASHBOARD:BuildModernRows(srcRows)
  -- Hide all existing icons if any
  if self.icons then for _, icon in ipairs(self.icons) do icon:Hide() end end
  
  self.rows = self.rows or {}
  
  -- First, hide all existing rows and their borders
  for i = 1, #self.rows do
    self.rows[i]:Hide()
    if self.rows[i].Border then
      self.rows[i].Border:Hide()
    end
    if self.rows[i].Background then
      self.rows[i].Background:Hide()
    end
  end
  
  local visibleRows = {}

  local isDashboardView = DashboardFrame and DashboardFrame.SelectedTabKey == "summary"
  local recentSet, recentOrder = nil, nil
  if isDashboardView then
    -- If data isn't fully restored yet, schedule a refresh and avoid rendering 0/0 progress.
    ScheduleSummaryRefresh(srcRows)
    recentSet, recentOrder = GetMostRecentCompletedSet(srcRows, 4)
  end

  -- Summary "Recent Achievements" header is only shown if there are any recent rows to show.
  if isDashboardView then
    EnsureSummaryRecentHeader()
    if DashboardFrame and DashboardFrame.SummaryRecentHeaderText then
      DashboardFrame.SummaryRecentHeaderText:Hide()
    end
  elseif DashboardFrame and DashboardFrame.SummaryRecentHeaderText then
    DashboardFrame.SummaryRecentHeaderText:Hide()
  end
  
  -- Filter and collect visible rows
  for _, srow in ipairs(srcRows) do
      local data = ReadRowData(srow)
      
      -- Apply filter logic based on status filter checkboxes
      local shouldShow = false
      
      local isCompleted = data.completed == true
      local isFailed = false
      if IsRowOutleveled and type(IsRowOutleveled) == "function" then
        isFailed = IsRowOutleveled(srow)
      else
        isFailed = data.outleveled or false
      end
      local isAvailable = not isCompleted and not isFailed

      -- Status filters apply on category tabs only; Summary recent list ignores them.
      local showCompleted, showAvailable, showFailed = true, true, true
      if not isDashboardView then
        showCompleted, showAvailable, showFailed = GetDashboardStatusFilters()
      end
      
      -- Show based on status filter checkboxes
      if (isCompleted and showCompleted) or (isAvailable and showAvailable) or (isFailed and showFailed) then
        shouldShow = true
      end
      if data.hiddenUntilComplete and not data.completed then
        shouldShow = false
      end
      if data.hiddenByProfession then
        shouldShow = false
      end
      
      if isDashboardView then
        local key = tostring(srow.achId or srow.id or "")
        shouldShow = (data.completed == true) and recentSet and recentSet[key] == true
      else
        -- Category filter is now driven by the selected tab.
        if srow._def and not ShouldShowBySelectedTab(srow._def) then
          shouldShow = false
        end
      end
      if shouldShow and srow._def and not ShouldShowDashboardDungeonVariation(srow._def, isCompleted) then
        shouldShow = false
      end
      
      if shouldShow then
        table_insert(visibleRows, srow)
      end
  end

  ApplyForeverScrollInset()
  if isDashboardView and DashboardFrame and DashboardFrame.SummaryRecentHeaderText and DashboardFrame.Scroll then
    if #visibleRows > 0 then
      DashboardFrame.SummaryRecentHeaderText:ClearAllPoints()
      -- Place header above the right panel, without taking scroll space
      DashboardFrame.SummaryRecentHeaderText:SetPoint("BOTTOM", DashboardFrame.Scroll, "TOP", 0, 8)
      DashboardFrame.SummaryRecentHeaderText:Show()
    else
      DashboardFrame.SummaryRecentHeaderText:Hide()
    end
  end
  
  -- Sort rows (failed to bottom, maintaining level order).
  -- Profession tab only: incomplete first, completed at the bottom.
  local isProfessionTab = DashboardFrame and DashboardFrame.SelectedTabKey == "profession"
  local isExplorationTab = DashboardFrame and DashboardFrame.SelectedTabKey == "exploration"
  local _, cdb = nil, nil
  if type(GetCharDB) == "function" then
    _, cdb = GetCharDB()
  end

  table_sort(visibleRows, function(a, b)
    if isProfessionTab then
      local aCompleted = not not a.completed
      local bCompleted = not not b.completed
      if aCompleted ~= bCompleted then
        return not aCompleted
      end
    end

    local aFailed = IsRowOutleveled(a)
    local bFailed = IsRowOutleveled(b)
    if aFailed ~= bFailed then
      return not aFailed -- non-failed first, failed last
    end

    -- Dashboard tab: these are "recent completions", keep most-recent ordering.
    if isDashboardView then
      local aId = tostring(a.achId or a.id or "")
      local bId = tostring(b.achId or b.id or "")
      local aRec = (aId ~= "" and cdb and cdb.achievements) and cdb.achievements[aId] or nil
      local bRec = (bId ~= "" and cdb and cdb.achievements) and cdb.achievements[bId] or nil
      local aTimestamp = (aRec and aRec.completedAt) or 0
      local bTimestamp = (bRec and bRec.completedAt) or 0
      if aTimestamp ~= bTimestamp then
        return aTimestamp > bTimestamp
      end
    end

    -- Exploration tab only: pin continent metas above per-zone Explore rows.
    if isExplorationTab then
      local aContinent = a._def and a._def.isContinentExploration
      local bContinent = b._def and b._def.isContinentExploration
      if (not not aContinent) ~= (not not bContinent) then
        return aContinent and true or false
      end
    end

    -- Other tabs: order by "appearance" (level), regardless of completion status.
    local la = (a.maxLevel ~= nil) and a.maxLevel or 9999
    local lb = (b.maxLevel ~= nil) and b.maxLevel or 9999
    if la ~= lb then return la < lb end

    local at = (a.Title and a.Title.GetText and a.Title:GetText()) or (a.id or "")
    local bt = (b.Title and b.Title.GetText and b.Title:GetText()) or (b.id or "")
    return tostring(at) < tostring(bt)
  end)
  
  -- Create or update rows
  for i, srow in ipairs(visibleRows) do
    local row = self.rows[i]
    if not row then
      row = CreateDashboardModernRow(self.Content, srow)
      self.rows[i] = row
    end
    
    -- Ensure row data (including timestamp) is refreshed
    UpdateDashboardModernRow(row, srow)
    
    -- Position row
    local rowSpacing = 6 -- Reduced spacing (was 8)
    if i == 1 then
      row:SetPoint("TOPLEFT", self.Content, "TOPLEFT", 0, 0)
    else
      row:SetPoint("TOPLEFT", self.rows[i-1], "BOTTOMLEFT", 0, -rowSpacing)
    end
    
    row:Show()
  end
  
  -- Hide any remaining rows that weren't used and their borders
  for i = #visibleRows + 1, #self.rows do
    if self.rows[i] then
      self.rows[i]:Hide()
      if self.rows[i].Border then
        self.rows[i].Border:Hide()
      end
      if self.rows[i].Background then
        self.rows[i].Background:Hide()
      end
    end
  end
  
  -- Layout rows (calculate total height)
  LayoutModernRows(self.Content, self.rows)

  if isDashboardView then
    UpdateDashboardProgressOverview(srcRows)

    -- Content height must match the visible recent rows + progress overview.
    -- This used to multiply one row by 4, which left a tall empty scroll for 1–2 recents.
    local rowsH = 0
    local visibleCount = 0
    local lastShownRow = nil
    local summaryRowSpacing = 4
    for i = 1, #self.rows do
      local row = self.rows[i]
      if row and row:IsShown() then
        visibleCount = visibleCount + 1
        lastShownRow = row
      end
    end
    if visibleCount > 0 then
      rowsH = visibleCount * (lastShownRow:GetHeight() or 0) + (visibleCount - 1) * summaryRowSpacing
    end

    local progH = 0
    if DashboardFrame and DashboardFrame.ProgressContainer and DashboardFrame.ProgressContainer:IsShown() then
      local headerH = (DashboardFrame.ProgressHeaderText and DashboardFrame.ProgressHeaderText.GetStringHeight and DashboardFrame.ProgressHeaderText:GetStringHeight()) or 20
      local gapAbove = lastShownRow and 12 or 0
      local gapHeaderToBars = 6
      progH = gapAbove + headerH + gapHeaderToBars + (DashboardFrame.ProgressContainer:GetHeight() or 0)
    end

    self.Content:SetHeight(math.max(rowsH + progH + 8, 1))
    if DashboardFrame and DashboardFrame.Scroll then
      -- Summary can be scrollable (recent rows + progress overview). Only disable scroll input
      -- if there is genuinely no scroll range.
      DashboardFrame.Scroll:UpdateScrollChildRect()
      local maxV = DashboardFrame.Scroll:GetVerticalScrollRange() or 0
      local curV = DashboardFrame.Scroll:GetVerticalScroll() or 0
      if curV > maxV then
        DashboardFrame.Scroll:SetVerticalScroll(maxV)
        curV = maxV
      end
      local sb = DashboardFrame.Scroll.ScrollBar
      if maxV <= 0 then
        if sb then sb:Hide() end
        if DashboardFrame.Scroll.EnableMouseWheel then
          DashboardFrame.Scroll:EnableMouseWheel(false)
        end
        DashboardFrame.Scroll:SetVerticalScroll(0)
        if sb and sb.SetValue then sb:SetValue(0) end
      else
        if sb then sb:Show() end
        if DashboardFrame.Scroll.EnableMouseWheel then
          DashboardFrame.Scroll:EnableMouseWheel(true)
        end
        if sb and sb.SetValue then sb:SetValue(curV) end
      end
    end
  else
    if DashboardFrame and DashboardFrame.ProgressContainer then
      DashboardFrame.ProgressContainer:Hide()
    end
    if DashboardFrame and DashboardFrame.ProgressHeaderText then
      DashboardFrame.ProgressHeaderText:Hide()
    end
    -- Restore scrolling for normal tabs
    if DashboardFrame and DashboardFrame.Scroll then
      if DashboardFrame.Scroll.ScrollBar then
        DashboardFrame.Scroll.ScrollBar:Show()
      end
      if DashboardFrame.Scroll.EnableMouseWheel then
        DashboardFrame.Scroll:EnableMouseWheel(true)
      end
    end
  end
end

-- Keep content width synced to the scroll frame so text aligns and doesn't bunch up
local function SyncContentWidth()
  if not DashboardFrame or not DashboardFrame.Scroll or not DashboardFrame.Content then return end
  local scrollWidth = DashboardFrame.Scroll:GetWidth() or 0
  local w = math.max(scrollWidth, 1)
  DashboardFrame.Content:SetWidth(w)

  local horizontalPadding = math.max((scrollWidth - w) * 0.5, 0)
  DashboardFrame.Content:ClearAllPoints()
  if (DashboardFrame and (DashboardFrame.SelectedTabKey == "summary" or DashboardFrame.SelectedTabKey == "leaderboard")) or IsModernRowsEnabled() then
    DashboardFrame.Content:SetPoint("TOPLEFT", DashboardFrame.Scroll, "TOPLEFT", horizontalPadding, 0)
    DashboardFrame.Content:SetPoint("TOPRIGHT", DashboardFrame.Scroll, "TOPRIGHT", -horizontalPadding, 0)
  else
    DashboardFrame.Content:SetPoint("TOPLEFT", DashboardFrame.Scroll, "TOPLEFT", 0, 0)
    DashboardFrame.Content:SetPoint("TOPRIGHT", DashboardFrame.Scroll, "TOPRIGHT", 0, 0)
  end
end

-- Function to update multiplier text
-- Use centralized UpdateMultiplierText function from GetUHCPreset.lua
local function UpdateDashboardMultiplierText()
  if DashboardFrame and DashboardFrame.MultiplierText and UpdateMultiplierText then
    UpdateMultiplierText(DashboardFrame.MultiplierText, {0.922, 0.871, 0.761})
  end
end

-- Function to update total points text
local function UpdateTotalPointsText()
  if not DashboardFrame or not DashboardFrame.TotalPointsText then return end
  
  local totalPoints = 0
  if addon and addon.GetTotalPoints then
    totalPoints = addon.GetTotalPoints()
  end
  
  -- Update the number text and its shadow
  local pointsStr = tostring(totalPoints)
  DashboardFrame.TotalPointsText:SetText(pointsStr)
  if DashboardFrame.TotalPointsTextShadow then
    DashboardFrame.TotalPointsTextShadow:SetText(pointsStr)
  end
  if totalPoints > 0 then
    DashboardFrame.TotalPointsText:SetTextColor(0.922, 0.871, 0.761)
    DashboardFrame.PointsLabelText:SetTextColor(0.922, 0.871, 0.761)
  else
    DashboardFrame.TotalPointsText:SetTextColor(1, 1, 1)
    DashboardFrame.PointsLabelText:SetTextColor(1, 1, 1)
  end

  if DashboardFrame.CountsText then
    local completed, totalCount
    if addon and addon.AchievementCount then
      completed, totalCount = addon.AchievementCount()
    end
    if completed and totalCount then
      DashboardFrame.CountsText:SetText(string_format(" (%d/%d)", completed or 0, totalCount or 0))
    else
      DashboardFrame.CountsText:SetText("")
    end
  end

end

-- Embedded troubleshooting log (main scroll area; same read-only pattern as Options backup panel).
-- Declared before DASHBOARD:Rebuild so Rebuild sees these locals (not as globals).
local function CreateDashboardLogPanel()
  if not DashboardFrame or not DashboardFrame.Scroll then return end
  if DashboardFrame.LogPanel then return end

  local panel = CreateFrame("Frame", nil, DashboardFrame)
  panel:SetPoint("TOPLEFT", DashboardFrame.Scroll, "TOPLEFT", 0, 0)
  panel:SetPoint("BOTTOMRIGHT", DashboardFrame.Scroll, "BOTTOMRIGHT", 0, 0)
  panel:SetFrameStrata(DashboardFrame.Scroll:GetFrameStrata())
  panel:SetFrameLevel((DashboardFrame.Scroll:GetFrameLevel() or 0) + 10)
  panel:EnableMouse(true)
  panel:Hide()

  local header = panel:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  header:SetPoint("TOPLEFT", panel, "TOPLEFT", 10, -10)
  header:SetPoint("TOPRIGHT", panel, "TOPRIGHT", -28, -10)
  header:SetJustifyH("LEFT")
  header:SetJustifyV("TOP")
  header:SetWordWrap(true)
  header:SetText("") --placeholder

  local scroll = CreateFrame("ScrollFrame", nil, panel, "UIPanelScrollFrameTemplate")
  scroll:SetPoint("TOPLEFT", panel, "TOPLEFT", 10, -10)
  scroll:SetPoint("BOTTOMRIGHT", panel, "BOTTOMRIGHT", -6, 8)

  local eb = CreateFrame("EditBox", nil, scroll)
  eb:SetMultiLine(true)
  eb:SetFontObject("GameFontHighlightSmall")
  eb:SetWidth(520)
  eb:SetHeight(1200)
  eb:SetAutoFocus(false)
  eb:SetScript("OnEscapePressed", function(self)
    self:ClearFocus()
  end)
  eb:SetScript("OnEditFocusGained", function(self)
    self:HighlightText()
  end)
  eb:SetScript("OnChar", function(self)
    if self.originalText then
      self:SetText(self.originalText)
    end
  end)

  scroll:SetScrollChild(eb)
  ApplyClassLineScrollbar(scroll, 2)

  function panel:Refresh()
    local text = (addon and addon.EventLogGetText) and addon.EventLogGetText() or ""
    eb:SetText(text)
    eb.originalText = text
    local w = (scroll.GetWidth and scroll:GetWidth()) or 520
    eb:SetWidth(math.max(200, w - 28))
    scroll:UpdateScrollChildRect()
  end

  DashboardFrame.LogPanel = panel
end

local function EnsureDashboardLogPanel()
  if DashboardFrame and not DashboardFrame.LogPanel then
    CreateDashboardLogPanel()
  end
end

-- ---------- Rebuild ----------
function DASHBOARD:Rebuild()
  if not DashboardFrame or not DashboardFrame.Content then return end
  if not self.Content then self.Content = DashboardFrame.Content end

  SyncContentWidth()

  local isLeaderboardTab = DashboardFrame and DashboardFrame.SelectedTabKey == "leaderboard"
  if isLeaderboardTab then
    ApplyForeverScrollInset()
    BuildDashboardLeaderboardRows()
    UpdateDashboardMultiplierText()
    UpdateTotalPointsText()
    return
  else
    HideLeaderboardUI()
    SetDashboardFooterControlsForLeaderboard(false)
  end

  local isLogTab = DashboardFrame and DashboardFrame.SelectedTabKey == "log"
  if isLogTab then
    EnsureDashboardLogPanel()
    if self.icons then for _, icon in ipairs(self.icons) do icon:Hide() end end
    if self.rows then
      for i = 1, #self.rows do
        local row = self.rows[i]
        row:Hide()
        if row.Border then row.Border:Hide() end
        if row.Background then row.Background:Hide() end
      end
    end
    if DashboardFrame.SummaryRecentHeaderText then
      DashboardFrame.SummaryRecentHeaderText:Hide()
    end
    if DashboardFrame.ProgressContainer then
      DashboardFrame.ProgressContainer:Hide()
    end
    if DashboardFrame.ProgressHeaderText then
      DashboardFrame.ProgressHeaderText:Hide()
    end
    if DashboardFrame.Scroll then
      if DashboardFrame.Scroll.ScrollBar then
        DashboardFrame.Scroll.ScrollBar:Show()
      end
      if DashboardFrame.Scroll.EnableMouseWheel then
        DashboardFrame.Scroll:EnableMouseWheel(true)
      end
    end
    if DashboardFrame.ScrollBackground then
      DashboardFrame.ScrollBackground:Show()
    end
    if DashboardFrame.Content then
      DashboardFrame.Content:SetHeight(1)
      if DashboardFrame.Scroll then
        DashboardFrame.Scroll:SetVerticalScroll(0)
        DashboardFrame.Scroll:UpdateScrollChildRect()
      end
    end
    if DashboardFrame.LogPanel then
      DashboardFrame.LogPanel:Show()
      if DashboardFrame.LogPanel.Refresh then
        DashboardFrame.LogPanel:Refresh()
      end
    end
    UpdateDashboardMultiplierText()
    UpdateTotalPointsText()
    return
  end

  if DashboardFrame and DashboardFrame.LogPanel then
    DashboardFrame.LogPanel:Hide()
  end

  local srcRows = GetSourceRows()
  if not srcRows then
    if self.icons then for _, icon in ipairs(self.icons) do icon:Hide() end end
    if self.rows then for _, row in ipairs(self.rows) do row:Hide() end end
    return
  end

  -- Ensure Summary-only UI doesn't leak into other tabs (especially when switching from grid Summary).
  local isSummaryTab = DashboardFrame and DashboardFrame.SelectedTabKey == "summary"
  if not isSummaryTab then
    if DashboardFrame.SummaryRecentHeaderText then
      DashboardFrame.SummaryRecentHeaderText:Hide()
    end
    if DashboardFrame.ProgressContainer then
      DashboardFrame.ProgressContainer:Hide()
    end
    if DashboardFrame.ProgressHeaderText then
      DashboardFrame.ProgressHeaderText:Hide()
    end
    -- Restore scrolling visuals/interaction for normal tabs.
    if DashboardFrame.Scroll then
      if DashboardFrame.Scroll.ScrollBar then
        DashboardFrame.Scroll.ScrollBar:Show()
      end
      if DashboardFrame.Scroll.EnableMouseWheel then
        DashboardFrame.Scroll:EnableMouseWheel(true)
      end
    end
  end

  -- Check if modern rows is enabled
  local useModernRows = IsModernRowsEnabled()
  -- Summary view always needs the list builder (it renders recent rows + progress overview).
  if isSummaryTab then
    useModernRows = true
  end

  if DashboardFrame and DashboardFrame.ScrollBackground then
    if useModernRows then
      DashboardFrame.ScrollBackground:Hide()
    else
      DashboardFrame.ScrollBackground:Show()
    end
  end
  
  if useModernRows then
    -- Modern rows mode: build rows similar to character panel
    self:BuildModernRows(srcRows)
  else
    -- Classic grid mode: build icons (existing behavior)
    self:BuildClassicGrid(srcRows)
  end

  UpdateDashboardMultiplierText()
  UpdateTotalPointsText()
  
  -- Update status text for all visible rows after rebuild
  if useModernRows and self.rows then
    for _, row in ipairs(self.rows) do
      if row:IsShown() then
        UpdateStatusTextDashboard(row)
      end
    end
  end
  
  if DashboardFrame and DashboardFrame.SoloModeCheckbox then
    if type(GetCharDB) == "function" then
      local isChecked = (addon.IsSoloModeEnabled and addon.IsSoloModeEnabled()) or false
      DashboardFrame.SoloModeCheckbox:SetChecked(isChecked)
      
      local isHardcoreActive = C_GameRules and C_GameRules.IsHardcoreActive and C_GameRules.IsHardcoreActive() or false
      if not isHardcoreActive then
        -- In Hardcore mode, checkbox is always enabled (Self-Found not available)
        DashboardFrame.SoloModeCheckbox:Enable()
        DashboardFrame.SoloModeCheckbox.Text:SetTextColor(0.922, 0.871, 0.761, 1)
        DashboardFrame.SoloModeCheckbox.Text:SetText("Solo")
        DashboardFrame.SoloModeCheckbox.tooltip = "|cffffffffSolo|r \nToggling this option on will display the total points you will receive if you complete this achievement solo (no help from nearby players)."
      else
        -- In Non-Hardcore mode, checkbox is only enabled if Self-Found is active
        if IsSelfFound() then
          DashboardFrame.SoloModeCheckbox:Enable()
          DashboardFrame.SoloModeCheckbox.Text:SetTextColor(0.922, 0.871, 0.761, 1)
          DashboardFrame.SoloModeCheckbox.Text:SetText("SSF")
          DashboardFrame.SoloModeCheckbox.tooltip = "|cffffffffSolo Self Found|r \nToggling this option on will display the total points you will receive if you complete this achievement solo (no help from nearby players)."
        else
          DashboardFrame.SoloModeCheckbox:Disable()
          DashboardFrame.SoloModeCheckbox.Text:SetTextColor(0.5, 0.5, 0.5, 1)
          DashboardFrame.SoloModeCheckbox.Text:SetText("SSF")
          --DashboardFrame.SoloModeCheckbox.tooltip = "Require solo play (no group members nearby) to complete achievements. Doubles achievement points. |cffff0000(Requires Self-Found buff to enable)|r"
        end
      end
    end
  end
end

-- ---------- Build Dashboard Frame ----------
local function BuildDashboardFrame()
  if DashboardFrame and DashboardFrame.Scroll and DashboardFrame.Content and DashboardFrame._initialized then return true end
  
  -- Create standalone dashboard frame (matching UltraHardcore style).
  -- On Forever this is later reparented into LegacySystemFrame's achievements page.
  if not DashboardFrame then
    local backdropTemplate = BackdropTemplateMixin and "BackdropTemplate" or nil
    local host = addon.GetLegacyDashboardHost and addon.GetLegacyDashboardHost()
    DashboardFrame = CreateFrame("Frame", "HardcoreAchievementsDashboard", host or UIParent, backdropTemplate)
    if not host then
      tinsert(UISpecialFrames, "HardcoreAchievementsDashboard")
    end
    if addon then addon.DashboardFrame = DashboardFrame end
    DashboardFrame:SetSize(700, 640) -- +150px to make room for left-side tab panel
    DashboardFrame:SetPoint("CENTER", UIParent, "CENTER", 0, 30)
    DashboardFrame:SetMovable(true)
    DashboardFrame:EnableMouse(true)
    DashboardFrame:RegisterForDrag("LeftButton")
    DashboardFrame:SetScript("OnDragStart", function(self)
      self:StartMoving()
    end)
    DashboardFrame:SetScript("OnDragStop", function(self)
      self:StopMovingOrSizing()
    end)
    DashboardFrame:SetFrameStrata("DIALOG")
    DashboardFrame:SetFrameLevel(15)
    DashboardFrame:SetClipsChildren(true)

    DashboardFrame:SetScript("OnHide", function()
      ResetLeaderboardSortStateToDefault()
    end)

    -- Class-based background texture (matching UltraHardcore style)
    DashboardFrame.ClassBackground = DashboardFrame:CreateTexture(nil, "BACKGROUND")
    DashboardFrame.ClassBackground:SetPoint("CENTER", DashboardFrame, "CENTER", 0, 0)
    DashboardFrame.ClassBackground:SetTexCoord(0, 1, 0, 1)
    UpdateDashboardClassBackground()
    
    -- Title bar (matching UltraHardcore style)
    local titleBar = CreateFrame("Frame", nil, DashboardFrame, backdropTemplate)
    titleBar:SetHeight(40)
    titleBar:SetPoint("TOPLEFT", DashboardFrame, "TOPLEFT", 0, 0)
    titleBar:SetPoint("TOPRIGHT", DashboardFrame, "TOPRIGHT", 0, 0)
    titleBar:SetFrameStrata("DIALOG")
    titleBar:SetFrameLevel(50)
    titleBar:SetBackdrop({
      edgeFile = "Interface\\Buttons\\WHITE8x8",
      tile = false,
      edgeSize = 2,
      insets = { left = 0, right = 0, top = 0, bottom = 0 },
    })
    titleBar:SetBackdropBorderColor(0, 0, 0, 1)
    titleBar:SetBackdropColor(0, 0, 0, 0.95)
    DashboardFrame.TitleBar = titleBar
    
    -- Title bar background texture (use header.png if available, otherwise solid color)
    local titleBarBackground = titleBar:CreateTexture(nil, "BACKGROUND")
    titleBarBackground:SetAllPoints()
    local headerTexture = "Interface\\AddOns\\HardcoreAchievements\\Images\\header.png"
    -- Check if texture exists, otherwise use solid color
    titleBarBackground:SetTexture(headerTexture)
    titleBarBackground:SetTexCoord(0, 1, 0, 1)
    -- If texture doesn't exist, it will show as missing - we can use a fallback
    DashboardFrame.TitleBarBackground = titleBarBackground
    
    -- Logo in top left corner of title bar
    local logoSize = 28
    local titleBarLogo = titleBar:CreateTexture(nil, "OVERLAY")
    titleBarLogo:SetSize(logoSize, logoSize)
    titleBarLogo:SetPoint("LEFT", titleBar, "LEFT", 5, 0)
    titleBarLogo:SetTexture("Interface\\AddOns\\HardcoreAchievements\\Images\\HardcoreAchievementsButton.png")
    titleBarLogo:SetTexCoord(0, 1, 0, 1)

    -- Title text
    DashboardFrame.TitleText = titleBar:CreateFontString(nil, "OVERLAY", "GameFontHighlightHuge")
    DashboardFrame.TitleText:SetPoint("CENTER", titleBar, "CENTER", 0, 0)
    DashboardFrame.TitleText:SetText("Hardcore Achievements Dashboard")
    DashboardFrame.TitleText:SetFont(POINTS_FONT_PATH, 20)
    DashboardFrame.TitleText:SetTextColor(0.922, 0.871, 0.761)
    DashboardFrame.TitleText:Show()
    
    -- Close button (matching UltraHardcore style)
    local closeButton = CreateFrame("Button", nil, titleBar, "UIPanelCloseButton")
    closeButton:SetPoint("RIGHT", titleBar, "RIGHT", -15, 0)
    closeButton:SetSize(12, 12)
    closeButton:SetScript("OnClick", function()
      DashboardFrame:Hide()
    end)
    local closeButtonTexture = "Interface\\AddOns\\HardcoreAchievements\\Images\\header-x.png"
    closeButton:SetNormalTexture(closeButtonTexture)
    closeButton:SetPushedTexture(closeButtonTexture)
    closeButton:SetHighlightTexture("Interface\\Buttons\\UI-Panel-MinimizeButton-Highlight", "ADD")
    local closeButtonTex = closeButton:GetNormalTexture()
    if closeButtonTex then
      closeButtonTex:SetTexCoord(0, 1, 0, 1)
    end
    local closeButtonPushed = closeButton:GetPushedTexture()
    if closeButtonPushed then
      closeButtonPushed:SetTexCoord(0, 1, 0, 1)
    end
    DashboardFrame.CloseButton = closeButton
    
    -- Divider frame (below title bar)
    local dividerFrame = CreateFrame("Frame", nil, DashboardFrame)
    dividerFrame:SetHeight(24)
    -- Slight overscan past the title bar edges (matches prior +10px behavior at 620->630)
    dividerFrame:SetPoint("TOPLEFT", titleBar, "BOTTOMLEFT", -5, 5)
    dividerFrame:SetPoint("TOPRIGHT", titleBar, "BOTTOMRIGHT", 5, 5)
    dividerFrame:SetFrameStrata("DIALOG")
    dividerFrame:SetFrameLevel(50)
    local dividerTexture = dividerFrame:CreateTexture(nil, "ARTWORK")
    dividerTexture:SetAllPoints()
    local dividerTexturePath = "Interface\\AddOns\\HardcoreAchievements\\Images\\divider.png"
    dividerTexture:SetTexture(dividerTexturePath)
    dividerTexture:SetTexCoord(0, 1, 0, 1)
    DashboardFrame.DividerFrame = dividerFrame
  end

  -- Left-side Tab Scroll (placeholder for future tab system)
  if not DashboardFrame.TabScroll then
    -- Frozen header row (outside the scroll) so the special Dashboard tab is always visible
    local backdropTemplate = BackdropTemplateMixin and "BackdropTemplate" or nil
    DashboardFrame.TabHeader = CreateFrame("Frame", nil, DashboardFrame, backdropTemplate)
    -- One header height for every version. This used to drop to -180 outside TBC, which left a 30px
    -- gap under the points block and dragged ClassIcon down with it, since ClassIcon anchors to the
    -- scroll frame's top edge.
    DashboardFrame.TabHeader:SetPoint("TOPLEFT", DashboardFrame, "TOPLEFT", 8, -DASHBOARD_HEADER_INSET)
    DashboardFrame.TabHeader:SetWidth(TAB_PANEL_WIDTH)
    DashboardFrame.TabHeader:SetHeight(TAB_HEADER_HEIGHT)
    DashboardFrame.TabHeader:SetFrameStrata("DIALOG")

    if DashboardFrame.TabHeader.SetBackdrop then
      DashboardFrame.TabHeader:SetBackdrop({
        bgFile = "Interface\\Buttons\\WHITE8X8",
        edgeFile = "Interface\\Buttons\\WHITE8X8",
        edgeSize = 1,
      })
      DashboardFrame.TabHeader:SetBackdropColor(0, 0, 0, 0.45)
      DashboardFrame.TabHeader:SetBackdropBorderColor(0.282, 0.275, 0.259)
    else
      local fill = DashboardFrame.TabHeader:CreateTexture(nil, "BACKGROUND")
      fill:SetAllPoints()
      fill:SetColorTexture(0, 0, 0, 0.45)
      DashboardFrame.TabHeader.Fill = fill
    end

    DashboardFrame.DashboardTopTab = CreateFrame("Button", nil, DashboardFrame.TabHeader)
    DashboardFrame.DashboardTopTab:SetSize(TAB_PANEL_WIDTH - 16, TAB_BUTTON_HEIGHT)
    DashboardFrame.DashboardTopTab:SetPoint("TOPLEFT", DashboardFrame.TabHeader, "TOPLEFT", 8, -8)

    do
      local btn = DashboardFrame.DashboardTopTab
      local tex = btn:CreateTexture(nil, "ARTWORK")
      tex:SetAllPoints(btn)
      tex:SetTexture(TAB_BUTTON_TEXTURE)
      tex:SetTexCoord(0, 1, 0, 1)
      tex:SetAlpha(0.65)
      btn.Texture = tex

      local hl = btn:CreateTexture(nil, "HIGHLIGHT")
      hl:SetAllPoints(btn)
      hl:SetTexture(TAB_BUTTON_TEXTURE)
      hl:SetBlendMode("ADD")
      hl:SetAlpha(0.20)
      btn.Highlight = hl

      local label = btn:CreateFontString(nil, "OVERLAY", TAB_TEXT_FONT)
      label:SetPoint("CENTER", btn, "CENTER", 0, 0)
      label:SetJustifyH("CENTER")
      label:SetTextColor(TAB_TEXT_COLOR[1], TAB_TEXT_COLOR[2], TAB_TEXT_COLOR[3])
      label:SetText("Summary")
      btn.Text = label

      btn:SetScript("OnClick", function()
        if DashboardFrame.SetSelectedTab then
          DashboardFrame.SetSelectedTab("summary")
        else
          DashboardFrame.SelectedTabKey = "summary"
          if ApplyFilter then ApplyFilter() end
        end
      end)
    end

    DashboardFrame.LeaderboardTopTab = CreateFrame("Button", nil, DashboardFrame.TabHeader)
    DashboardFrame.LeaderboardTopTab:SetSize(TAB_PANEL_WIDTH - 16, TAB_BUTTON_HEIGHT)
    DashboardFrame.LeaderboardTopTab:SetPoint("TOPLEFT", DashboardFrame.DashboardTopTab, "BOTTOMLEFT", 0, -TAB_BUTTON_GAP)

    do
      local btn = DashboardFrame.LeaderboardTopTab
      local tex = btn:CreateTexture(nil, "ARTWORK")
      tex:SetAllPoints(btn)
      tex:SetTexture(TAB_BUTTON_TEXTURE)
      tex:SetTexCoord(0, 1, 0, 1)
      tex:SetAlpha(0.65)
      btn.Texture = tex

      local hl = btn:CreateTexture(nil, "HIGHLIGHT")
      hl:SetAllPoints(btn)
      hl:SetTexture(TAB_BUTTON_TEXTURE)
      hl:SetBlendMode("ADD")
      hl:SetAlpha(0.20)
      btn.Highlight = hl

      local label = btn:CreateFontString(nil, "OVERLAY", TAB_TEXT_FONT)
      label:SetPoint("CENTER", btn, "CENTER", 0, 0)
      label:SetJustifyH("CENTER")
      label:SetTextColor(TAB_TEXT_COLOR[1], TAB_TEXT_COLOR[2], TAB_TEXT_COLOR[3])
      label:SetText("Leaderboard")
      btn.Text = label

      btn:SetScript("OnClick", function()
        if DashboardFrame.SetSelectedTab then
          DashboardFrame.SetSelectedTab("leaderboard")
        else
          DashboardFrame.SelectedTabKey = "leaderboard"
          if ApplyFilter then ApplyFilter() end
        end
      end)
    end

    DashboardFrame.TabScroll = CreateFrame("ScrollFrame", nil, DashboardFrame, "UIPanelScrollFrameTemplate")
    DashboardFrame.TabScroll:SetPoint("TOPLEFT", DashboardFrame.TabHeader, "BOTTOMLEFT", 0, -TAB_HEADER_GAP)
    DashboardFrame.TabScroll:SetPoint("BOTTOMLEFT", DashboardFrame, "BOTTOMLEFT", 8, 24)
    DashboardFrame.TabScroll:SetWidth(TAB_PANEL_WIDTH)

    -- Hide the scroll bar but keep it functional
    if DashboardFrame.TabScroll.ScrollBar then
      -- Keep visible (thin line style) so users have a subtle scroll indicator
    end

    DashboardFrame.TabContent = CreateFrame("Frame", nil, DashboardFrame.TabScroll)
    DashboardFrame.TabContent:SetSize(TAB_PANEL_WIDTH, 1)
    DashboardFrame.TabScroll:SetScrollChild(DashboardFrame.TabContent)

    -- Mouse wheel scrolling for the tab list (scrollbar is hidden)
    DashboardFrame.TabScroll:EnableMouseWheel(true)
    DashboardFrame.TabScroll:SetScript("OnMouseWheel", function(self, delta)
      local step = 36
      local cur = self:GetVerticalScroll() or 0
      local maxV = self:GetVerticalScrollRange() or 0
      local newV = math.min(maxV, math.max(0, cur - delta * step))
      self:SetVerticalScroll(newV)
      local sb = self.ScrollBar or (self:GetName() and _G[self:GetName() .. "ScrollBar"])
      if sb then sb:SetValue(newV) end
    end)

    -- Panel fill (background only). Border is a separate frame above scroll content.
    do
      local backdropTemplate = BackdropTemplateMixin and "BackdropTemplate" or nil
      local bg = CreateFrame("Frame", nil, DashboardFrame, backdropTemplate)
      bg:SetPoint("TOPLEFT", DashboardFrame.TabScroll, "TOPLEFT", 0, 0)
      bg:SetPoint("BOTTOMRIGHT", DashboardFrame.TabScroll, "BOTTOMRIGHT", 0, 0)
      bg:SetFrameStrata(DashboardFrame.TabScroll:GetFrameStrata())
      local lvl = DashboardFrame.TabScroll:GetFrameLevel() or 1
      bg:SetFrameLevel(lvl > 0 and (lvl - 1) or 0)
      bg:EnableMouse(false)
      if bg.SetBackdrop then
        bg:SetBackdrop({
          bgFile = "Interface\\Buttons\\WHITE8X8",
        })
        bg:SetBackdropColor(0, 0, 0, 0.45)
      else
        local fill = bg:CreateTexture(nil, "BACKGROUND")
        fill:SetAllPoints()
        fill:SetColorTexture(0, 0, 0, 0.45)
        bg.Fill = fill
      end
      DashboardFrame.TabScrollBackground = bg
    end

    -- Border above scrolling content, so tabs visually "cut off" behind the frame border.
    if not DashboardFrame.TabScrollBorder then
      local backdropTemplate = BackdropTemplateMixin and "BackdropTemplate" or nil
      local border = CreateFrame("Frame", nil, DashboardFrame, backdropTemplate)
      border:SetAllPoints(DashboardFrame.TabScroll)
      border:SetFrameStrata(DashboardFrame.TabScroll:GetFrameStrata())
      border:SetFrameLevel(17)
      border:EnableMouse(false)

      if border.SetBackdrop then
        border:SetBackdrop({
          edgeFile = "Interface\\Buttons\\WHITE8X8",
          tile = false,
          edgeSize = 1,
          insets = { left = 0, right = 0, top = 0, bottom = 0 },
        })
        border:SetBackdropColor(0, 0, 0, 0) -- no fill, border only
        border:SetBackdropBorderColor(0.282, 0.275, 0.259)
      end

      DashboardFrame.TabScrollBorder = border
    end

    -- Category tabs. Dungeon nests Solo/Duo/Trio behind a right-aligned +/- expander.
    local DUNGEON_CHILD_KEYS = {
      dungeon_solo = true,
      dungeon_duo = true,
      dungeon_trio = true,
    }

    local function IsDungeonVariationsExpanded()
      if DashboardFrame._dungeonVariationsExpanded ~= nil then
        return DashboardFrame._dungeonVariationsExpanded and true or false
      end
      if type(GetCharDB) == "function" then
        local _, cdb = GetCharDB()
        if cdb and cdb.settings and cdb.settings.dashboardDungeonVariationsExpanded ~= nil then
          DashboardFrame._dungeonVariationsExpanded = cdb.settings.dashboardDungeonVariationsExpanded and true or false
          return DashboardFrame._dungeonVariationsExpanded
        end
      end
      DashboardFrame._dungeonVariationsExpanded = false
      return false
    end

    local function SetDungeonVariationsExpanded(expanded)
      expanded = expanded and true or false
      DashboardFrame._dungeonVariationsExpanded = expanded
      if type(GetCharDB) == "function" then
        local _, cdb = GetCharDB()
        if cdb then
          cdb.settings = cdb.settings or {}
          cdb.settings.dashboardDungeonVariationsExpanded = expanded
        end
      end
    end

    local tabDefs = {
      { key = "all", label = "All" },
      { key = "quest", label = "Quests" },
      {
        key = "dungeon",
        label = "Dungeon",
        children = {
          { key = "dungeon_solo", label = "Solo" },
          { key = "dungeon_duo", label = "Duo" },
          { key = "dungeon_trio", label = "Trio" },
        },
      },
    }
    if isTBC then
      table_insert(tabDefs, { key = "heroic_dungeon", label = "Heroic Dungeon" })
    end
    local more = {
      { key = "raid", label = "Raid" },
      { key = "profession", label = "Profession" },
      { key = "meta", label = "Meta" },
      { key = "reputation", label = "Reputation" },
      { key = "exploration", label = "Exploration" },
      { key = "gear_sets", label = "Gear Sets" },
      { key = "ridiculous", label = "Ridiculous" },
      { key = "secret", label = "Secret" },
      { key = "guild", label = "Guild" },
      { key = "log", label = "Logs" },
    }
    for _, t in ipairs(more) do table_insert(tabDefs, t) end
    DashboardFrame._categoryTabDefs = tabDefs

    DashboardFrame.TabButtons = DashboardFrame.TabButtons or {}
    DashboardFrame.TabButtonsByKey = DashboardFrame.TabButtonsByKey or {}

    local CHILD_TAB_INDENT = 14
    local CHILD_TAB_TEXT_COLOR = { 0.70, 0.68, 0.60 }
    local CHILD_TAB_TEXTURE_COLOR = { 0.70, 0.74, 0.86 }

    local function ApplyTabVisual(btn, selected)
      if not btn then return end
      local classR, classG, classB = GetPlayerClassColor()
      local isChild = btn._isChildTab and true or false
      if btn.Texture then
        if selected then
          btn.Texture:SetAlpha(isChild and 0.88 or 1.0)
          btn.Texture:SetVertexColor(classR, classG, classB)
        elseif isChild then
          btn.Texture:SetAlpha(0.40)
          btn.Texture:SetVertexColor(CHILD_TAB_TEXTURE_COLOR[1], CHILD_TAB_TEXTURE_COLOR[2], CHILD_TAB_TEXTURE_COLOR[3])
        else
          btn.Texture:SetAlpha(0.65)
          btn.Texture:SetVertexColor(1, 1, 1)
        end
      end
      if btn.Text then
        if selected then
          btn.Text:SetTextColor(classR, classG, classB)
        elseif isChild then
          btn.Text:SetTextColor(CHILD_TAB_TEXT_COLOR[1], CHILD_TAB_TEXT_COLOR[2], CHILD_TAB_TEXT_COLOR[3])
        else
          btn.Text:SetTextColor(TAB_TEXT_COLOR[1], TAB_TEXT_COLOR[2], TAB_TEXT_COLOR[3])
        end
      end
      if btn.ChildAccent then
        if isChild then
          if selected then
            btn.ChildAccent:SetColorTexture(classR, classG, classB, 0.85)
          else
            btn.ChildAccent:SetColorTexture(0.55, 0.58, 0.68, 0.75)
          end
          btn.ChildAccent:Show()
        else
          btn.ChildAccent:Hide()
        end
      end
      if btn.ExpandButton and btn.ExpandButton.Text then
        local er, eg, eb = classR, classG, classB
        if not selected then
          er, eg, eb = TAB_TEXT_COLOR[1], TAB_TEXT_COLOR[2], TAB_TEXT_COLOR[3]
        end
        btn.ExpandButton.Text:SetTextColor(er, eg, eb)
      end
    end

    local function EnsureTabButton(index)
      local btn = DashboardFrame.TabButtons[index]
      if btn then
        return btn
      end
      btn = CreateFrame("Button", nil, DashboardFrame.TabContent)
      btn:SetSize(TAB_PANEL_WIDTH - 16, TAB_BUTTON_HEIGHT)

      local tex = btn:CreateTexture(nil, "ARTWORK")
      tex:SetAllPoints(btn)
      tex:SetTexture(TAB_BUTTON_TEXTURE)
      tex:SetTexCoord(0, 1, 0, 1)
      tex:SetAlpha(0.65)
      btn.Texture = tex

      local hl = btn:CreateTexture(nil, "HIGHLIGHT")
      hl:SetAllPoints(btn)
      hl:SetTexture(TAB_BUTTON_TEXTURE)
      hl:SetBlendMode("ADD")
      hl:SetAlpha(0.20)
      btn.Highlight = hl

      local label = btn:CreateFontString(nil, "OVERLAY", TAB_TEXT_FONT)
      label:SetPoint("LEFT", btn, "LEFT", 10, 0)
      label:SetJustifyH("LEFT")
      label:SetTextColor(TAB_TEXT_COLOR[1], TAB_TEXT_COLOR[2], TAB_TEXT_COLOR[3])
      btn.Text = label

      DashboardFrame.TabButtons[index] = btn
      return btn
    end

    local function EnsureDungeonExpandButton(btn)
      if btn.ExpandButton then
        return btn.ExpandButton
      end
      local expand = CreateFrame("Button", nil, btn)
      expand:SetSize(22, TAB_BUTTON_HEIGHT)
      expand:SetPoint("RIGHT", btn, "RIGHT", -4, 0)
      expand:SetFrameLevel((btn:GetFrameLevel() or 1) + 2)
      local expandText = expand:CreateFontString(nil, "OVERLAY", TAB_TEXT_FONT)
      expandText:SetPoint("CENTER", expand, "CENTER", 0, 0)
      expandText:SetJustifyH("CENTER")
      expand.Text = expandText
      expand:SetScript("OnClick", function()
        local nextState = not IsDungeonVariationsExpanded()
        SetDungeonVariationsExpanded(nextState)
        -- Collapsing while on a nested variation: fall back to parent Dungeon tab.
        if not nextState then
          local selected = DashboardFrame.SelectedTabKey
          if selected and DUNGEON_CHILD_KEYS[selected] and DashboardFrame.SetSelectedTab then
            DashboardFrame.SetSelectedTab("dungeon")
          end
        end
        if DashboardFrame.LayoutCategoryTabs then
          DashboardFrame.LayoutCategoryTabs()
        end
      end)
      btn.ExpandButton = expand
      if btn.Text then
        btn.Text:ClearAllPoints()
        btn.Text:SetPoint("LEFT", btn, "LEFT", 10, 0)
        btn.Text:SetPoint("RIGHT", expand, "LEFT", -2, 0)
      end
      return expand
    end

    local function BuildVisibleTabList()
      local visible = {}
      local expanded = IsDungeonVariationsExpanded()
      for _, tab in ipairs(DashboardFrame._categoryTabDefs or {}) do
        table_insert(visible, {
          key = tab.key,
          label = tab.label,
          isChild = false,
          hasChildren = tab.children and true or false,
        })
        if tab.children and expanded then
          for _, child in ipairs(tab.children) do
            table_insert(visible, {
              key = child.key,
              label = child.label,
              isChild = true,
              hasChildren = false,
            })
          end
        end
      end
      return visible
    end

    local function LayoutCategoryTabs()
      for _, btn in ipairs(DashboardFrame.TabButtons) do
        btn:Hide()
        if btn.ExpandButton then
          btn.ExpandButton:Hide()
        end
        if btn.ChildAccent then
          btn.ChildAccent:Hide()
        end
      end
      wipe(DashboardFrame.TabButtonsByKey)

      local visible = BuildVisibleTabList()
      local totalH = 0
      local y = -8
      for i, tab in ipairs(visible) do
        local btn = EnsureTabButton(i)
        local isChild = tab.isChild and true or false
        local x = isChild and (8 + CHILD_TAB_INDENT) or 8
        local w = isChild and (TAB_PANEL_WIDTH - 16 - CHILD_TAB_INDENT) or (TAB_PANEL_WIDTH - 16)
        btn._tabKey = tab.key
        btn._tabLabel = tab.label
        btn._isChildTab = isChild
        btn:SetSize(w, isChild and (TAB_BUTTON_HEIGHT - 2) or TAB_BUTTON_HEIGHT)

        if isChild then
          if not btn.ChildAccent then
            local accent = btn:CreateTexture(nil, "OVERLAY")
            accent:SetWidth(2)
            accent:SetPoint("TOPLEFT", btn, "TOPLEFT", 0, -5)
            accent:SetPoint("BOTTOMLEFT", btn, "BOTTOMLEFT", 0, 5)
            accent:SetColorTexture(0.55, 0.58, 0.68, 0.75)
            btn.ChildAccent = accent
          end
          btn.ChildAccent:Show()
        elseif btn.ChildAccent then
          btn.ChildAccent:Hide()
        end

        if btn.Text then
          btn.Text:SetText(tab.label)
          btn.Text:ClearAllPoints()
          btn.Text:SetPoint("LEFT", btn, "LEFT", isChild and 12 or 10, 0)
          btn.Text:SetPoint("RIGHT", btn, "RIGHT", -8, 0)
        end
        btn:SetScript("OnClick", function()
          if DashboardFrame.SetSelectedTab then
            DashboardFrame.SetSelectedTab(tab.key)
          end
        end)

        if tab.hasChildren then
          local expand = EnsureDungeonExpandButton(btn)
          expand:Show()
          if expand.Text then
            expand.Text:SetText(IsDungeonVariationsExpanded() and "-" or "+")
          end
          if btn.Text then
            btn.Text:ClearAllPoints()
            btn.Text:SetPoint("LEFT", btn, "LEFT", 10, 0)
            btn.Text:SetPoint("RIGHT", expand, "LEFT", -2, 0)
          end
        elseif btn.ExpandButton then
          btn.ExpandButton:Hide()
        end

        btn:ClearAllPoints()
        btn:SetPoint("TOPLEFT", DashboardFrame.TabContent, "TOPLEFT", x, y)
        btn:Show()
        DashboardFrame.TabButtonsByKey[tab.key] = btn
        y = y - (isChild and (TAB_BUTTON_HEIGHT - 2) or TAB_BUTTON_HEIGHT) - TAB_BUTTON_GAP
        totalH = -y + 8
      end

      DashboardFrame.TabContent:SetHeight(math.max(totalH, 1))

      local selected = DashboardFrame.SelectedTabKey
      for _, btn in ipairs(DashboardFrame.TabButtons) do
        if btn:IsShown() then
          ApplyTabVisual(btn, btn._tabKey == selected)
        end
      end
    end
    DashboardFrame.LayoutCategoryTabs = LayoutCategoryTabs

    local function SetSelectedTab(key)
      if DUNGEON_CHILD_KEYS[key] and not IsDungeonVariationsExpanded() then
        SetDungeonVariationsExpanded(true)
        LayoutCategoryTabs()
      end
      DashboardFrame.SelectedTabKey = key
      for _, btn in ipairs(DashboardFrame.TabButtons) do
        if btn:IsShown() then
          ApplyTabVisual(btn, btn._tabKey == key)
        end
      end
      if DashboardFrame.DashboardTopTab then
        ApplyTabVisual(DashboardFrame.DashboardTopTab, key == "summary")
      end
      if DashboardFrame.LeaderboardTopTab then
        ApplyTabVisual(DashboardFrame.LeaderboardTopTab, key == "leaderboard")
      end
      UpdateDashboardStatusFilterVisibility()
      if ApplyFilter then
        ApplyFilter()
      end
    end
    DashboardFrame.SetSelectedTab = SetSelectedTab

    LayoutCategoryTabs()

    if not DashboardFrame.SelectedTabKey then
      DashboardFrame.SelectedTabKey = "summary"
    end
    SetSelectedTab(DashboardFrame.SelectedTabKey)

    ApplyClassLineScrollbar(DashboardFrame.TabScroll, 3)
  end

  -- Only create Scroll and Content if they don't already exist
  if not DashboardFrame.Scroll then
    DashboardFrame.Scroll = CreateFrame("ScrollFrame", nil, DashboardFrame, "UIPanelScrollFrameTemplate")
    -- Shift main list right to make space for tab panel
    DashboardFrame.Scroll:SetPoint("TOPLEFT", DashboardFrame, "TOPLEFT", 8 + TAB_PANEL_WIDTH, -DASHBOARD_HEADER_INSET)
    -- Reduced right inset: scrollbar is now a thin line
    DashboardFrame.Scroll:SetPoint("BOTTOMRIGHT", DashboardFrame, "BOTTOMRIGHT", -10, 24)

    -- Apply minimal scrollbar styling to main list
    ApplyClassLineScrollbar(DashboardFrame.Scroll, 2)

    -- Mouse wheel scrolling for the main list (Summary + tabs).
    DashboardFrame.Scroll:EnableMouseWheel(true)
    DashboardFrame.Scroll:SetScript("OnMouseWheel", function(self, delta)
      local step = 48
      local cur = self:GetVerticalScroll() or 0
      local maxV = self:GetVerticalScrollRange() or 0
      local newV = math.min(maxV, math.max(0, cur - delta * step))
      self:SetVerticalScroll(newV)
      local sb = self.ScrollBar or (self:GetName() and _G[self:GetName() .. "ScrollBar"])
      if sb then sb:SetValue(newV) end
    end)
  end
  
  if not DashboardFrame.Content then
    DashboardFrame.Content = CreateFrame("Frame", nil, DashboardFrame.Scroll)
    DashboardFrame.Content:SetSize(1, 1)
    DashboardFrame.Scroll:SetScrollChild(DashboardFrame.Content)
  end

  CreateDashboardLogPanel()

  if not DashboardFrame.ScrollBackground then
    local backdropTemplate = BackdropTemplateMixin and "BackdropTemplate" or nil
    local background = CreateFrame("Frame", nil, DashboardFrame, backdropTemplate)
    background:SetPoint("TOPLEFT", DashboardFrame.Scroll, "TOPLEFT", 0, 0)
    background:SetPoint("BOTTOMRIGHT", DashboardFrame.Scroll, "BOTTOMRIGHT", -4, 0)
    background:SetFrameStrata(DashboardFrame.Scroll:GetFrameStrata())
    local scrollLevel = DashboardFrame.Scroll:GetFrameLevel() or 1
    background:SetFrameLevel(scrollLevel > 0 and (scrollLevel - 1) or 0)
    background:EnableMouse(false)

    if background.SetBackdrop then
      background:SetBackdrop({
        bgFile = "Interface\\Buttons\\WHITE8X8",
        edgeFile = "Interface\\Buttons\\WHITE8X8",
        edgeSize = 1,
      })
      background:SetBackdropColor(0, 0, 0, 0.45)
      background:SetBackdropBorderColor(0.282, 0.275, 0.259)
    else
      local fill = background:CreateTexture(nil, "BACKGROUND")
      fill:SetAllPoints()
      fill:SetColorTexture(0, 0, 0, 0.45)
      background.Fill = fill
    end

    background:Hide()
    DashboardFrame.ScrollBackground = background
  end

  if not DashboardFrame.BlurOverlayFrame then
    DashboardFrame.BlurOverlayFrame = CreateFrame("Frame", nil, DashboardFrame)
    DashboardFrame.BlurOverlayFrame:SetFrameStrata("DIALOG")
    DashboardFrame.BlurOverlayFrame:SetFrameLevel(18)
    DashboardFrame.BlurOverlayFrame:SetAllPoints(DashboardFrame)
  end

  if not DashboardFrame.BlurOverlay then
    DashboardFrame.BlurOverlay = DashboardFrame.BlurOverlayFrame:CreateTexture(nil, "OVERLAY")
    DashboardFrame.BlurOverlay:SetTexture("Interface\\AddOns\\HardcoreAchievements\\Images\\blur.png")
    DashboardFrame.BlurOverlay:SetBlendMode("BLEND")
    DashboardFrame.BlurOverlay:SetTexCoord(0, 1, 0, 1)
    DashboardFrame.BlurOverlay:SetPoint("BOTTOMLEFT", DashboardFrame.BlurOverlayFrame, "BOTTOMLEFT", 2, 2)
    DashboardFrame.BlurOverlay:SetPoint("BOTTOMRIGHT", DashboardFrame.BlurOverlayFrame, "BOTTOMRIGHT", -2, 2)
  end

  if not DashboardFrame.UIOverlayFrame then
    DashboardFrame.UIOverlayFrame = CreateFrame("Frame", nil, DashboardFrame.BlurOverlayFrame)
    DashboardFrame.UIOverlayFrame:SetAllPoints(DashboardFrame)
    DashboardFrame.UIOverlayFrame:SetFrameStrata("DIALOG")
    DashboardFrame.UIOverlayFrame:SetFrameLevel(19)
  end

  -- DashboardTopTab is now a frozen row above the left tab list (outside the scroll frame)

  -- Class icon (centered over background, with drop shadow)
  if not DashboardFrame.ClassIcon then
    DashboardFrame.ClassIcon = DashboardFrame:CreateTexture(nil, "OVERLAY")
    DashboardFrame.ClassIcon:SetPoint("BOTTOMRIGHT", DashboardFrame.Scroll, "TOPRIGHT", -6, 30)
    DashboardFrame.ClassIcon:SetTexCoord(0, 1, 0, 1)
    DashboardFrame.ClassIcon:SetSize(60, 60)
  end

  UpdateDashboardClassIcon()
  UpdateDashboardClassBackground()

  -- Status-only Filters dropdown (Completed / Available / Failed), under the class icon.
  if not DashboardFrame.filterDropdown and FilterDropdown and FilterDropdown.CreateDropdown and FilterDropdown.InitializeDropdown then
    local dropdownParent = DashboardFrame.UIOverlayFrame or DashboardFrame
    -- +18 offsets UIDropDownMenuTemplate's empty right padding so the visible control lines up.
    DashboardFrame.filterDropdown = FilterDropdown:CreateDropdown(
      dropdownParent, "TOPRIGHT", DashboardFrame.Scroll, 13, 25, 60, "TOPRIGHT"
    )
    FilterDropdown:InitializeDropdown(DashboardFrame.filterDropdown, {
      statusOnly = true,
      includeVariationFilters = true,
      onStatusFilterChange = function()
        if ApplyFilter then ApplyFilter() end
      end,
      onCheckboxChange = function()
        if ApplyFilter then ApplyFilter() end
      end,
    })
    UpdateDashboardStatusFilterVisibility()
  end

  -- Points number text (with drop shadow) - positioned below title bar/divider
  if not DashboardFrame.TotalPointsText then
    DashboardFrame.TotalPointsText = DashboardFrame:CreateFontString(nil, "OVERLAY", "GameFontHighlightLarge")
    DashboardFrame.TotalPointsText:SetPoint("TOPLEFT", DashboardFrame, "TOPLEFT", 12, -58)
    DashboardFrame.TotalPointsText:SetText("0") -- Will be updated by UpdateTotalPointsText
    DashboardFrame.TotalPointsText:SetTextColor(0.922, 0.871, 0.761)
    DashboardFrame.TotalPointsText:SetFont(POINTS_FONT_PATH, 42)
  end

  -- Points number drop shadow
  if not DashboardFrame.TotalPointsTextShadow then
    DashboardFrame.TotalPointsTextShadow = DashboardFrame:CreateFontString(nil, "BACKGROUND", "GameFontHighlightLarge")
    DashboardFrame.TotalPointsTextShadow:SetPoint("CENTER", DashboardFrame.TotalPointsText, "CENTER", 1, -1)
    DashboardFrame.TotalPointsTextShadow:SetText("0")
    DashboardFrame.TotalPointsTextShadow:SetTextColor(0, 0, 0, 0.5)
    DashboardFrame.TotalPointsTextShadow:SetDrawLayer("BACKGROUND", 0)
    DashboardFrame.TotalPointsTextShadow:SetFont(POINTS_FONT_PATH, 42)
  end

  -- " pts" text (smaller, positioned after the number)
  if not DashboardFrame.PointsLabelText then
    DashboardFrame.PointsLabelText = DashboardFrame:CreateFontString(nil, "OVERLAY", "GameFontHighlightLarge")
    -- Position it to the right of the points number
    DashboardFrame.PointsLabelText:SetPoint("LEFT", DashboardFrame.TotalPointsText, "RIGHT", 2, 0)
    DashboardFrame.PointsLabelText:SetText(" pts")
    DashboardFrame.PointsLabelText:SetTextColor(0.922, 0.871, 0.761)
    DashboardFrame.PointsLabelText:SetFont(POINTS_FONT_PATH, 32)
  end

  -- Player name text (centered above the points background)
  if not DashboardFrame.PlayerNameText then
    DashboardFrame.PlayerNameText = DashboardFrame:CreateFontString(nil, "OVERLAY", "GameFontHighlightHuge")
    DashboardFrame.PlayerNameText:SetPoint("TOPLEFT", DashboardFrame.TotalPointsText, "BOTTOMLEFT", 0, -5)
    DashboardFrame.PlayerNameText:SetJustifyH("LEFT")
    DashboardFrame.PlayerNameText:SetText(GetUnitName('player')) -- Will be updated by UpdatePlayerNameText
    --DashboardFrame.PlayerNameText:SetTextColor(0.42, 0.396, 0.345)
    DashboardFrame.PlayerNameText:SetTextColor(GetPlayerClassColor())
  end


  -- Multiplier text (below the points background)
  if not DashboardFrame.MultiplierText then
    DashboardFrame.MultiplierText = DashboardFrame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    DashboardFrame.MultiplierText:SetPoint("BOTTOMLEFT", DashboardFrame.TabHeader, "TOPLEFT", 4, 5) -- Positioned below with spacing
    DashboardFrame.MultiplierText:SetText("") -- Will be set by UpdateMultiplierText
    DashboardFrame.MultiplierText:SetJustifyH("LEFT")
    DashboardFrame.MultiplierText:Show() -- Ensure it's visible
  end
  
  -- Initialize multiplier text after it's created
  UpdateDashboardMultiplierText()

  -- Settings button (cogwheel icon) in bottom left of frame
  if not DashboardFrame.SettingsButton then
    local parent = DashboardFrame.UIOverlayFrame or DashboardFrame
    DashboardFrame.SettingsButton = CreateFrame("Button", nil, parent)
    DashboardFrame.SettingsButton:SetSize(10, 10)
    DashboardFrame.SettingsButton:SetPoint("BOTTOMLEFT", DashboardFrame, "BOTTOMLEFT", 10, 7)
    DashboardFrame.SettingsButton:SetFrameLevel(19)
    
    -- Create cogwheel icon texture (using a simple circular button style)
    DashboardFrame.SettingsButton.Icon = DashboardFrame.SettingsButton:CreateTexture(nil, "ARTWORK")
    DashboardFrame.SettingsButton.Icon:SetAllPoints(DashboardFrame.SettingsButton)
    -- Use addon-provided gear icon texture
    DashboardFrame.SettingsButton.Icon:SetTexture(SETTINGS_ICON_TEXTURE)
    DashboardFrame.SettingsButton.Icon:SetVertexColor(GetPlayerClassColor())
    
    -- Click handler to open Options panel
    DashboardFrame.SettingsButton:SetScript("OnClick", function(self)
      if addon and addon.FlushBroadcastQueue then
        addon.FlushBroadcastQueue()
      end
      if addon and addon.OpenOptionsPanel then
        addon.OpenOptionsPanel()
      end
    end)
    
    -- Tooltip
    DashboardFrame.SettingsButton:SetScript("OnEnter", function(self)
      GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
      GameTooltip:SetText("Open Options", nil, nil, nil, nil, true)
      GameTooltip:Show()
    end)
    
    DashboardFrame.SettingsButton:SetScript("OnLeave", function(self)
      GameTooltip:Hide()
    end)
  end

  if not DashboardFrame.LayoutLabel then
    local parent = DashboardFrame.UIOverlayFrame or DashboardFrame
    DashboardFrame.LayoutLabel = parent:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    DashboardFrame.LayoutLabel:SetPoint("LEFT", DashboardFrame.SettingsButton, "RIGHT", 25, 2)
    DashboardFrame.LayoutLabel:SetText("Layout:")
    DashboardFrame.LayoutLabel:SetTextColor(0.922, 0.871, 0.761)
    DashboardFrame.LayoutLabel:SetDrawLayer("OVERLAY", 7)
  end

  if not DashboardFrame.LayoutListCheckbox then
    local parent = DashboardFrame.UIOverlayFrame or DashboardFrame
    DashboardFrame.LayoutListCheckbox = CreateFrame("CheckButton", nil, parent, "UICheckButtonTemplate")
    DashboardFrame.LayoutListCheckbox:SetPoint("LEFT", DashboardFrame.LayoutLabel, "RIGHT", 6, 0)
    DashboardFrame.LayoutListCheckbox:SetSize(10, 10)
    DashboardFrame.LayoutListCheckbox:SetFrameLevel(19)
    DashboardFrame.LayoutListCheckbox.text:SetText("List")
    DashboardFrame.LayoutListCheckbox.text:SetTextColor(0.922, 0.871, 0.761)
    DashboardFrame.LayoutListCheckbox.text:ClearAllPoints()
    DashboardFrame.LayoutListCheckbox.text:SetPoint("LEFT", DashboardFrame.LayoutListCheckbox, "RIGHT", 5, 0)
    ApplyCustomCheckboxTextures(DashboardFrame.LayoutListCheckbox)
    DashboardFrame.LayoutListCheckbox:SetScript("OnClick", function(self)
      if not self:GetChecked() then
        self:SetChecked(true)
        return
      end
      SetModernRowsEnabled(true)
    end)
  end

  if not DashboardFrame.LayoutGridCheckbox then
    local parent = DashboardFrame.UIOverlayFrame or DashboardFrame
    DashboardFrame.LayoutGridCheckbox = CreateFrame("CheckButton", nil, parent, "UICheckButtonTemplate")
    DashboardFrame.LayoutGridCheckbox:SetPoint("LEFT", DashboardFrame.LayoutListCheckbox.text, "RIGHT", 6, 0)
    DashboardFrame.LayoutGridCheckbox:SetSize(10, 10)
    DashboardFrame.LayoutGridCheckbox:SetFrameLevel(19)
    DashboardFrame.LayoutGridCheckbox.text:SetText("Grid")
    DashboardFrame.LayoutGridCheckbox.text:SetTextColor(0.922, 0.871, 0.761)
    DashboardFrame.LayoutGridCheckbox.text:ClearAllPoints()
    DashboardFrame.LayoutGridCheckbox.text:SetPoint("LEFT", DashboardFrame.LayoutGridCheckbox, "RIGHT", 5, 0)
    ApplyCustomCheckboxTextures(DashboardFrame.LayoutGridCheckbox)
    DashboardFrame.LayoutGridCheckbox:SetScript("OnClick", function(self)
      if not self:GetChecked() then
        self:SetChecked(true)
        return
      end
      SetModernRowsEnabled(false)
    end)
  end

  UpdateLayoutCheckboxes(IsModernRowsEnabled())

  -- Solo mode checkbox
  if not DashboardFrame.SoloModeCheckbox then
    local parent = DashboardFrame.UIOverlayFrame or DashboardFrame
    DashboardFrame.SoloModeCheckbox = CreateFrame("CheckButton", nil, parent, "UICheckButtonTemplate")
    DashboardFrame.SoloModeCheckbox:SetPoint("LEFT", DashboardFrame.LayoutGridCheckbox.text, "RIGHT", 6, 0)
    DashboardFrame.SoloModeCheckbox:SetSize(10, 10)
    DashboardFrame.SoloModeCheckbox:SetFrameLevel(19)
    -- In TBC, use "Solo" instead of "SSF"
    local isHardcoreActive = C_GameRules and C_GameRules.IsHardcoreActive and C_GameRules.IsHardcoreActive() or false
    if not isHardcoreActive then
      DashboardFrame.SoloModeCheckbox.Text:SetText("Solo")
    else
      DashboardFrame.SoloModeCheckbox.Text:SetText("SSF")
    end
    DashboardFrame.SoloModeCheckbox.Text:SetTextColor(0.922, 0.871, 0.761)
    DashboardFrame.SoloModeCheckbox.Text:ClearAllPoints()
    DashboardFrame.SoloModeCheckbox.Text:SetPoint("LEFT", DashboardFrame.SoloModeCheckbox, "RIGHT", 5, 0)
    ApplyCustomCheckboxTextures(DashboardFrame.SoloModeCheckbox)
    DashboardFrame.SoloModeCheckbox:SetScript("OnClick", function(self)
      if self:IsEnabled() then
        local isChecked = self:GetChecked()
        if type(GetCharDB) == "function" then
          local _, cdb = GetCharDB()
          if cdb and cdb.settings then
            cdb.settings.soloAchievements = isChecked
            -- Refresh all achievement points immediately
            RefreshAllAchievementPoints()
            -- Update status text for all embed rows after solo mode toggle
            if DASHBOARD and DASHBOARD.rows then
              for _, row in ipairs(DASHBOARD.rows) do
                if row:IsShown() then
                  UpdateStatusTextDashboard(row)
                end
              end
            end
          end
        end
      end
    end)
    DashboardFrame.SoloModeCheckbox:SetScript("OnEnter", function(self)
      if self.tooltip then
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(self.tooltip, nil, nil, nil, nil, true)
        GameTooltip:Show()
      end
    end)
    DashboardFrame.SoloModeCheckbox:SetScript("OnLeave", function(self)
      GameTooltip:Hide()
    end)
  end

  if not DashboardFrame.LeaderboardScopeDeadCheckbox then
    local parent = DashboardFrame.UIOverlayFrame or DashboardFrame
    DashboardFrame.LeaderboardScopeDeadCheckbox = CreateFrame("CheckButton", nil, parent, "UICheckButtonTemplate")
    DashboardFrame.LeaderboardScopeDeadCheckbox:SetPoint("LEFT", DashboardFrame.SoloModeCheckbox.Text, "RIGHT", 6, 0)
    DashboardFrame.LeaderboardScopeDeadCheckbox:SetSize(10, 10)
    DashboardFrame.LeaderboardScopeDeadCheckbox:SetFrameLevel(19)
    DashboardFrame.LeaderboardScopeDeadCheckbox.text:SetText("Dead")
    DashboardFrame.LeaderboardScopeDeadCheckbox.text:SetTextColor(0.922, 0.871, 0.761)
    DashboardFrame.LeaderboardScopeDeadCheckbox.text:ClearAllPoints()
    DashboardFrame.LeaderboardScopeDeadCheckbox.text:SetPoint("LEFT", DashboardFrame.LeaderboardScopeDeadCheckbox, "RIGHT", 5, 0)
    ApplyCustomCheckboxTextures(DashboardFrame.LeaderboardScopeDeadCheckbox)
    DashboardFrame.LeaderboardScopeDeadCheckbox:Hide()
  end

  -- Status Filters dropdown lives under the class icon

  DASHBOARD.Content = DashboardFrame.Content
  SyncContentWidth()

  -- Add checkbox to control Character Panel visibility
  if not DashboardFrame.UseCharacterPanelCheckbox then
    -- Add label for the checkbox
    local labelParent = DashboardFrame.UIOverlayFrame or DashboardFrame
    DashboardFrame.UseCharacterPanelLabel = labelParent:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    DashboardFrame.UseCharacterPanelLabel:SetPoint("RIGHT", DashboardFrame.Scroll, "BOTTOMRIGHT", 0, -10)
    DashboardFrame.UseCharacterPanelLabel:SetText("Show Achievements on the Character Info Panel")
    DashboardFrame.UseCharacterPanelLabel:SetTextColor(0.922, 0.871, 0.761)
    DashboardFrame.UseCharacterPanelLabel:SetDrawLayer("OVERLAY", 10)

    -- Add checkbox to control Character Panel usage
    DashboardFrame.UseCharacterPanelCheckbox = CreateFrame("CheckButton", nil, DashboardFrame, "UICheckButtonTemplate")
    DashboardFrame.UseCharacterPanelCheckbox:SetPoint("RIGHT", DashboardFrame.UseCharacterPanelLabel, "LEFT", -8, 0)
    DashboardFrame.UseCharacterPanelCheckbox:SetSize(10, 10)
    DashboardFrame.UseCharacterPanelCheckbox:SetFrameLevel(19)
    ApplyCustomCheckboxTextures(DashboardFrame.UseCharacterPanelCheckbox)
    
    -- Initialize checkbox state
    local useCharacterPanel = (addon and addon.GetSetting) and addon.GetSetting("useCharacterPanel", true) or true
    DashboardFrame.UseCharacterPanelCheckbox:SetChecked(useCharacterPanel)
    
    -- Handle checkbox changes
    DashboardFrame.UseCharacterPanelCheckbox:SetScript("OnClick", function(self)
      local isChecked = self:GetChecked()
      if addon and addon.SetUseCharacterPanel then
        addon.SetUseCharacterPanel(isChecked)
      end
    end)
  end

  -- Apply saved state on initialization
  if addon and addon.UpdateCharacterPanelTabVisibility then
    addon.UpdateCharacterPanelTabVisibility()
  end

  -- Only hook once to prevent duplicate scripts
  if not DashboardFrame._hooked then
    DashboardFrame:HookScript("OnShow", function()
      if not DASHBOARD.Content or DASHBOARD.Content ~= DashboardFrame.Content then
        DASHBOARD.Content = DashboardFrame.Content
      end
      SyncContentWidth()
      if not IsLeaderboardTab() then
        ApplyFilter()
      end
      UpdateDashboardMultiplierText() -- Update multiplier text when frame is shown
      -- Sync UseCharacterPanel checkbox with current setting (in case it was changed elsewhere)
      if DashboardFrame._hcaLegacyEmbedded then
        if DashboardFrame.UseCharacterPanelCheckbox then
          DashboardFrame.UseCharacterPanelCheckbox:Hide()
          DashboardFrame.UseCharacterPanelCheckbox:EnableMouse(false)
        end
        if DashboardFrame.UseCharacterPanelLabel then
          DashboardFrame.UseCharacterPanelLabel:Hide()
        end
      elseif DashboardFrame.UseCharacterPanelCheckbox and (addon and addon.GetSetting) then
        local useCharacterPanel = addon.GetSetting("useCharacterPanel", true)
        DashboardFrame.UseCharacterPanelCheckbox:SetChecked(useCharacterPanel)
      end
    end)

    if DashboardFrame.Scroll then
      DashboardFrame.Scroll:SetScript("OnSizeChanged", function(self)
        self:UpdateScrollChildRect()
        local oldWidth = DashboardFrame and DashboardFrame.Content and DashboardFrame.Content:GetWidth()
        SyncContentWidth()
        if IsLeaderboardTab() then
          local newWidth = DashboardFrame and DashboardFrame.Content and DashboardFrame.Content:GetWidth()
          if oldWidth ~= newWidth and DASHBOARD and DASHBOARD.Rebuild then
            DASHBOARD:Rebuild()
          end
        else
          ApplyFilter()
        end
      end)
    end
    
    -- Update background if frame size changes
    DashboardFrame:SetScript("OnSizeChanged", function(self)
      UpdateDashboardClassBackground()
    end)
    
    DashboardFrame._hooked = true
  end

  DashboardFrame._initialized = true
  return true
end

-- Pause background dashboard rebuilds while the achievement leaderboard tab is open (avoid list/scroll jitter).
local function PauseDashboardRebuildWhileLeaderboardTabVisible()
  return DashboardFrame and DashboardFrame:IsShown() and DashboardFrame.SelectedTabKey == "leaderboard"
end

-- Hook source signals for updates
local function HookSourceSignals()
  if DASHBOARD._hooked then return end
  local function RequestRebuild()
    C_Timer.After(0, function()
      if not DashboardFrame or not DashboardFrame:IsShown() then return end
      if PauseDashboardRebuildWhileLeaderboardTabVisible() then
        return
      end

      -- If we were waiting for summary data, clear the pending flag once it becomes available.
      if DashboardFrame._hcaSummaryRefreshPending and DashboardFrame.SelectedTabKey == "summary" then
        local rowsNow = GetSourceRows()
        if IsSummaryDataReady(rowsNow) then
          DashboardFrame._hcaSummaryRefreshPending = false
        end
      end

      if DASHBOARD.Rebuild then
        DASHBOARD:Rebuild()
      else
        ApplyFilter()
      end
    end)
  end
  if addon and addon.CheckPendingCompletions and type(addon.CheckPendingCompletions) == "function" then
    hooksecurefunc(addon, "CheckPendingCompletions", function()
      RequestRebuild()
    end)
  end
  if addon and addon.UpdateTotalPoints and type(addon.UpdateTotalPoints) == "function" then
    hooksecurefunc(addon, "UpdateTotalPoints", function()
      RequestRebuild()
    end)
  end
  DASHBOARD._hooked = true
end

-- Apply tab selection + scroll after dashboard Show/Rebuild (used for /hca log and any deferred open).
local function FinishDashboardOpenToTab(tabKey)
  if not tabKey or not (DashboardFrame and DashboardFrame:IsShown()) then
    return
  end
  if DashboardFrame.SetSelectedTab then
    DashboardFrame.SetSelectedTab(tabKey)
  end
  if tabKey == "log" and DashboardFrame.TabScroll then
    local ts = DashboardFrame.TabScroll
    local maxS = (ts.GetVerticalScrollRange and ts:GetVerticalScrollRange()) or 0
    if maxS > 0 and ts.SetVerticalScroll then
      ts:SetVerticalScroll(maxS)
    end
  end
  if tabKey == "log" and addon and addon.RefreshDashboardEventLog then
    addon.RefreshDashboardEventLog()
  end
end

local DASHBOARD_ACHIEVEMENT_TAB_KEYS = {
  "quest",
  "dungeon",
  "heroic_dungeon",
  "raid",
  "profession",
  "meta",
  "reputation",
  "exploration",
  "gear_sets",
  "dungeon_solo",
  "dungeon_duo",
  "dungeon_trio",
  "ridiculous",
  "secret",
  "guild",
  "all",
}

local function GetDashboardTabKeyForAchievement(achId)
  if not achId then
    return "all"
  end

  local achKey = tostring(achId)
  local srcRows = GetSourceRows()
  if not srcRows then
    return "all"
  end

  local matchedDef = nil
  for _, srow in ipairs(srcRows) do
    local rowAchId = tostring(srow and (srow.achId or srow.id) or "")
    if rowAchId == achKey then
      matchedDef = srow._def or (addon and addon.AchievementDefs and addon.AchievementDefs[achKey]) or nil
      break
    end
  end

  if not matchedDef then
    matchedDef = addon and addon.AchievementDefs and addon.AchievementDefs[achKey]
  end

  if not matchedDef then
    return "all"
  end

  for _, key in ipairs(DASHBOARD_ACHIEVEMENT_TAB_KEYS) do
    if DefMatchesTabKey(matchedDef, key) then
      return key
    end
  end

  return "all"
end

local function RemoveFromSpecialFrames(frame)
  if not frame or not UISpecialFrames then
    return
  end
  local name = frame:GetName()
  if not name then
    return
  end
  for i = #UISpecialFrames, 1, -1 do
    if UISpecialFrames[i] == name then
      table.remove(UISpecialFrames, i)
    end
  end
end

local function MatchHostStrata(frame, host)
  if not frame or not host then
    return
  end
  if frame.SetFrameStrata then
    frame:SetFrameStrata(host:GetFrameStrata() or "MEDIUM")
  end
end

local function ResolveArtRegion(obj)
  if not obj then
    return nil
  end
  if obj.GetObjectType and obj:GetObjectType() == "Texture" then
    return obj
  end
  if obj.Center and obj.Center.GetObjectType and obj.Center:GetObjectType() == "Texture" then
    return obj.Center
  end
  if obj.Background and obj.Background ~= obj then
    local nested = ResolveArtRegion(obj.Background)
    if nested then
      return nested
    end
  end
  if obj.GetRegions then
    local regions = { obj:GetRegions() }
    for i = 1, #regions do
      local region = regions[i]
      if region and region.IsObjectType and region:IsObjectType("Texture") then
        local atlas = region.GetAtlas and region:GetAtlas()
        local tex = region.GetTexture and region:GetTexture()
        if (type(atlas) == "string" and atlas ~= "") or tex then
          return region
        end
      end
    end
  end
  return nil
end

local function ApplyArtLook(dst, src)
  if not dst or not src then
    return false
  end
  local atlas = src.GetAtlas and src:GetAtlas()
  if type(atlas) == "string" and atlas ~= "" then
    pcall(dst.SetAtlas, dst, atlas)
  else
    local tex = src.GetTexture and src:GetTexture()
    if not tex then
      return false
    end
    dst:SetTexture(tex)
    if src.GetTexCoord then
      pcall(function()
        dst:SetTexCoord(src:GetTexCoord())
      end)
    end
  end
  if src.GetVertexColor then
    pcall(function()
      dst:SetVertexColor(src:GetVertexColor())
    end)
  end
  if src.GetBlendMode and dst.SetBlendMode then
    pcall(function()
      dst:SetBlendMode(src:GetBlendMode())
    end)
  end
  if src.GetHorizTile and dst.SetHorizTile then
    pcall(dst.SetHorizTile, dst, src:GetHorizTile())
  end
  if src.GetVertTile and dst.SetVertTile then
    pcall(dst.SetVertTile, dst, src:GetVertTile())
  end
  return true
end

local function EnsureEmbedTexture(key, layer, sublevel)
  local tex = DashboardFrame[key]
  if not tex then
    tex = DashboardFrame:CreateTexture(nil, layer or "BACKGROUND", nil, sublevel or 0)
    DashboardFrame[key] = tex
  end
  return tex
end

local function HideEmbeddedPanelFill(frame)
  if not frame then
    return
  end
  if frame.SetBackdropColor then
    frame:SetBackdropColor(0, 0, 0, 0)
  end
  if frame.SetBackdropBorderColor then
    frame:SetBackdropBorderColor(0, 0, 0, 0)
  end
  if frame.Fill then
    frame.Fill:Hide()
  end
  frame:Hide()
end

local function ApplyLegacyEmbeddedSkin()
  if not DashboardFrame or not DashboardFrame._hcaLegacyEmbedded then
    return
  end

  local headerH = EMBEDDED_HEADER_INSET
  DashboardFrame._hcaLegacyHeaderHeight = headerH

  if DashboardFrame.BlurOverlay then
    DashboardFrame.BlurOverlay:SetVertexColor(0.55, 0.38, 0.22)
  end

  local bodyBg = EnsureEmbedTexture("LegacyBodyBackground", "BACKGROUND", 1)
  bodyBg:ClearAllPoints()
  bodyBg:SetPoint("TOPLEFT", DashboardFrame, "TOPLEFT", 0, -20)
  bodyBg:SetPoint("BOTTOMRIGHT", DashboardFrame, "BOTTOMRIGHT", 0, 0)
  bodyBg:SetAtlas("Legacy-Challenge-BG")
  bodyBg:Show()

  local vDiv = EnsureEmbedTexture("LegacyVerticalDivider", "ARTWORK", 0)
  local vW = 12
  local splitX = 8 + TAB_PANEL_WIDTH - (vW / 2)
  vDiv:ClearAllPoints()
  vDiv:SetPoint("TOPLEFT", DashboardFrame, "TOPLEFT", splitX, -80)
  vDiv:SetPoint("BOTTOMLEFT", DashboardFrame, "BOTTOMLEFT", splitX, 24)
  vDiv:SetWidth(vW)
  vDiv:SetAtlas("Legacy-Tree-Frame-divider-Vertical")
  vDiv:Show()

  if DashboardFrame.TabHeader and DashboardFrame.TabHeader.SetBackdropColor then
    DashboardFrame.TabHeader:SetBackdropColor(0, 0, 0, 0)
    DashboardFrame.TabHeader:SetBackdropBorderColor(0, 0, 0, 0)
  end
  if DashboardFrame.TabHeader and DashboardFrame.TabHeader.Fill then
    DashboardFrame.TabHeader.Fill:Hide()
  end
  HideEmbeddedPanelFill(DashboardFrame.TabScrollBackground)
  HideEmbeddedPanelFill(DashboardFrame.TabScrollBorder)
  if DashboardFrame.ScrollBackground then
    DashboardFrame.ScrollBackground:Hide()
  end
end

function DASHBOARD.ApplyHostLayout()
  local host = addon.GetLegacyDashboardHost and addon.GetLegacyDashboardHost()
  if not host then
    return false
  end
  if not DashboardFrame then
    BuildDashboardFrame()
  end
  if not DashboardFrame then
    return false
  end

  DashboardFrame._hcaLegacyEmbedded = true
  DashboardFrame:SetParent(host)
  DashboardFrame:ClearAllPoints()
  DashboardFrame:SetAllPoints(host)
  DashboardFrame:SetMovable(false)
  DashboardFrame:EnableMouse(true)
  DashboardFrame:RegisterForDrag()
  DashboardFrame:SetScript("OnDragStart", nil)
  DashboardFrame:SetScript("OnDragStop", nil)
  DashboardFrame:SetFrameStrata(host:GetFrameStrata() or "MEDIUM")
  DashboardFrame:SetFrameLevel((host:GetFrameLevel() or 1) + 5)
  RemoveFromSpecialFrames(DashboardFrame)

  if DashboardFrame.SetBackdrop then
    DashboardFrame:SetBackdrop(nil)
  end

  if DashboardFrame.TitleBar then
    DashboardFrame.TitleBar:Hide()
    DashboardFrame.TitleBar:EnableMouse(false)
  end
  if DashboardFrame.CloseButton then DashboardFrame.CloseButton:Hide() end
  if DashboardFrame.DividerFrame then DashboardFrame.DividerFrame:Hide() end
  if DashboardFrame.ClassBackground then DashboardFrame.ClassBackground:Hide() end
  if DashboardFrame.UseCharacterPanelCheckbox then
    DashboardFrame.UseCharacterPanelCheckbox:Hide()
    DashboardFrame.UseCharacterPanelCheckbox:EnableMouse(false)
  end
  if DashboardFrame.UseCharacterPanelLabel then
    DashboardFrame.UseCharacterPanelLabel:Hide()
  end

  MatchHostStrata(DashboardFrame.TitleBar, host)
  MatchHostStrata(DashboardFrame.DividerFrame, host)
  MatchHostStrata(DashboardFrame.TabHeader, host)
  MatchHostStrata(DashboardFrame.TabScroll, host)
  MatchHostStrata(DashboardFrame.BlurOverlayFrame, host)
  MatchHostStrata(DashboardFrame.UIOverlayFrame, host)

  local headerH = EMBEDDED_HEADER_INSET
  DashboardFrame._hcaLegacyHeaderHeight = headerH

  if DashboardFrame.TotalPointsText then
    DashboardFrame.TotalPointsText:ClearAllPoints()
    DashboardFrame.TotalPointsText:SetPoint("TOP", DashboardFrame, "TOP", -15, -26)
  end
  if DashboardFrame.PlayerNameText then
    DashboardFrame.PlayerNameText:ClearAllPoints()
    DashboardFrame.PlayerNameText:SetPoint("TOPLEFT", DashboardFrame, "TOPLEFT", 60, -35)
  end
  if DashboardFrame.MultiplierText then
    DashboardFrame.MultiplierText:ClearAllPoints()
    DashboardFrame.MultiplierText:SetPoint("TOPLEFT", DashboardFrame.PlayerNameText, "BOTTOMLEFT", 1, -6)
  end
  if DashboardFrame.ClassIcon then
    DashboardFrame.ClassIcon:ClearAllPoints()
    DashboardFrame.ClassIcon:SetPoint("TOPRIGHT", DashboardFrame, "TOPRIGHT", -16, -28)
    DashboardFrame.ClassIcon:SetSize(52, 52)
  end
  if DashboardFrame.TabHeader then
    DashboardFrame.TabHeader:ClearAllPoints()
    DashboardFrame.TabHeader:SetPoint("TOPLEFT", DashboardFrame, "TOPLEFT", 8, -headerH)
    DashboardFrame.TabHeader:SetWidth(TAB_PANEL_WIDTH)
  end
  if DashboardFrame.TabScroll then
    DashboardFrame.TabScroll:SetWidth(TAB_PANEL_WIDTH)
  end
  ApplyForeverScrollInset()

  ApplyLegacyEmbeddedSkin()
  ApplyForeverRetailScrollBar()
  return true
end

-- Show/Hide Dashboard functions
function DASHBOARD:Show()
  if addon.ShowLegacyAchievementsPage and not addon._hcaEmbeddingDashboard then
    if addon.ShowLegacyAchievementsPage() then
      return
    end
  end
  if not DashboardFrame then
    BuildDashboardFrame()
  end
  local openToTab = nil
  if addon and addon._hcaOpenDashboardTabKey then
    openToTab = addon._hcaOpenDashboardTabKey
    addon._hcaOpenDashboardTabKey = nil
  end
  if openToTab and DashboardFrame then
    DashboardFrame.SelectedTabKey = openToTab
  end
  if DashboardFrame then
    DashboardFrame:Show()
    HookSourceSignals()
    if self.Rebuild then
      self:Rebuild()
    end
    if openToTab then
      FinishDashboardOpenToTab(openToTab)
      if C_Timer and C_Timer.After then
        local k = openToTab
        C_Timer.After(0, function()
          FinishDashboardOpenToTab(k)
        end)
      end
    end
    -- If Summary is selected, ensure we refresh after DB/defs restoration finishes.
    if DashboardFrame.SelectedTabKey == "summary" then
      ScheduleSummaryRefresh(GetSourceRows())
    end
  end
end

function DASHBOARD:Hide()
  if addon.HasLegacyChallengesHost and addon.HasLegacyChallengesHost() and addon.HideLegacyAchievementsPage
      and not addon._hcaEmbeddingDashboard then
    if addon.HideLegacyHostFrame then
      addon.HideLegacyHostFrame()
    end
    addon.HideLegacyAchievementsPage()
    return
  end
  if DashboardFrame then
    DashboardFrame:Hide()
  end
end

function DASHBOARD:Toggle()
  if addon.FlushBroadcastQueue then
    addon.FlushBroadcastQueue()
  end
  if addon.ToggleLegacyAchievementsPage then
    if addon.ToggleLegacyAchievementsPage() then
      return
    end
  end
  if DashboardFrame and DashboardFrame:IsShown() then
    self:Hide()
  else
    self:Show()
  end
end

local function ShowDashboard()
  DASHBOARD:Show()
end

-- Initialize on load
local f = CreateFrame("Frame")
f:RegisterEvent("PLAYER_LOGIN")
f:RegisterEvent("ADDON_LOADED")
f:SetScript("OnEvent", function(self, event, addonName)
  if event == "ADDON_LOADED" and addonName == ADDON_NAME then
    HookSourceSignals()
    -- Dashboard starts hidden, user can open with /hca dashboard or similar command
  elseif event == "PLAYER_LOGIN" then
    HookSourceSignals()
  end
end)

if addon then
  addon.Dashboard = DASHBOARD
  addon.ShowDashboard = ShowDashboard
  function addon.OpenDashboardToAchievement(achId)
    if not achId then
      ShowDashboard()
      return
    end
    addon._hcaOpenDashboardTabKey = GetDashboardTabKeyForAchievement(achId)
    ShowDashboard()
  end
  function addon.RefreshDashboard(force)
    if not (DashboardFrame and DashboardFrame:IsShown() and DASHBOARD and DASHBOARD.Rebuild) then
      return
    end
    if force == "leaderboardTimes" then
      if RefreshDashboardLeaderboardTimes() then
        return
      end
      force = true
    end
    if force ~= true and PauseDashboardRebuildWhileLeaderboardTabVisible() then
      return
    end
    DASHBOARD:Rebuild()
  end
  function addon.RefreshDashboardEventLog()
    local p = DashboardFrame and DashboardFrame.LogPanel
    if p and p.Refresh then
      p:Refresh()
    end
  end
end
