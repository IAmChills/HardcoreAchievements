-- Inspect achievements on demand. Replies contain completion records; titles, icons
-- and secret placeholders come from the viewer's catalog.

local AceComm = LibStub("AceComm-3.0")
local LibSerialize = LibStub("LibSerialize")
local LibDeflate = LibStub("LibDeflate", true)

local INSPECTION_COMM_PREFIX = "HCA_Inspect" -- AceComm prefix for inspection requests
local INSPECTION_RESPONSE_PREFIX = "HCA_InspectResp" -- AceComm prefix for inspection responses
local INSPECTION_DATA_PREFIX = "HCA_InspectData" -- AceComm prefix for achievement data

local addonName, addon = ...
local isForever = addon.IsForeverClient()
local UnitIsPlayer = UnitIsPlayer
local UnitIsUnit = UnitIsUnit
local CreateFrame = CreateFrame
local C_Timer = C_Timer
local wipe = wipe
local hooksecurefunc = hooksecurefunc
local IsShiftKeyDown = IsShiftKeyDown
local GetChatEditBox = (ChatFrameUtil and ChatFrameUtil.GetActiveWindow) or ChatEdit_GetActiveWindow
local string_format = string.format

-- Cache for inspection data to avoid repeated requests
local inspectionCache = {}
local CACHE_DURATION = 300 -- 5 minutes

local inspectionAchievementPanel = nil
local inspectionAchievementTab = nil
local pendingRequest
local requestSerial = 0
local HANDSHAKE_TIMEOUT = 6
local DATA_TIMEOUT = 30
local ROW_HEIGHT = 42

-- Inspect can originate from a party frame or a mouseover, not necessarily "target".
-- GetUnitName includes Forever surnames and, on Classic, a remote realm. Match AceComm's sender.
local function GetInspectedPlayer()
    local unit = InspectFrame.GetInspectUnit and InspectFrame:GetInspectUnit() or InspectFrame.unit
    if not unit or not UnitIsPlayer(unit) or UnitIsUnit(unit, "player") then return end
    local name = GetUnitName(unit, true)
    local guid = UnitGUID(unit)
    if addon.IsSecretValue(name) or addon.IsSecretValue(guid) or not name or name == "" or not guid then return end
    return Ambiguate(name, "none"), guid
end

local function SerializeInspectionPayload(payload)
    local serialized = LibSerialize:SerializeEx({errorOnUnserializableType = false}, payload)
    local compressed = LibDeflate and LibDeflate:CompressDeflate(serialized)
    return compressed and LibDeflate:EncodeForWoWAddonChannel(compressed)
end

local function DecodeInspectionPayload(message)
    local decoded = LibDeflate:DecodeForWoWAddonChannel(message)
    local decompressed = decoded and LibDeflate:DecompressDeflate(decoded)
    if not decompressed then return false end
    return LibSerialize:Deserialize(decompressed)
end

-- Requests and acknowledgements carry just the request ID. Only the data needs compression.
local function SendInspectionMessage(prefix, targetName, message)
    if not message or addon.IsForeverChatRestricted() then return false end
    return pcall(AceComm.SendCommMessage, AceComm, prefix, message, "WHISPER", targetName)
end

local function ClearInspectionAchievementRows(statusText, statusColor)
    local panel = inspectionAchievementPanel
    for _, row in ipairs(panel.achievements) do
        if GameTooltip:IsOwned(row) then GameTooltip:Hide() end
        row:Hide()
        row.highlight:Hide()
    end
    wipe(panel.achievements)
    panel.Scroll:SetVerticalScroll(0)
    panel.Content:SetHeight(panel.Scroll:GetHeight())
    panel.Scroll:UpdateScrollChildRect()
    panel.StatusText:SetText(statusText or "")
    panel.StatusText:SetTextColor(unpack(statusColor or {1, 1, 0}))
    panel.StatusText:SetShown(statusText ~= nil)
    panel.TotalPoints:SetText("")
    panel.CountsText:SetText("")
end

local function CancelInspectionRequest()
    if pendingRequest and pendingRequest.timer then pendingRequest.timer:Cancel() end
    pendingRequest = nil
end

local function StartInspectionTimeout(request, delay, message)
    if request.timer then request.timer:Cancel() end
    request.timer = C_Timer.NewTimer(delay, function()
        if pendingRequest ~= request then return end
        pendingRequest = nil
        ClearInspectionAchievementRows(message, {1, 0.5, 0.5})
    end)
end

-- The viewer may not be eligible for the inspected player's class/faction achievements.
-- Look up original definitions, not the viewer's (possibly hidden) UI rows.
local catalogById
local function GetAchievementDefinition(id)
    local def = (addon.AchievementDefs and addon.AchievementDefs[id])
        or (addon.GuildFirst_DefById and addon.GuildFirst_DefById[id])
    if def then return def end
    if not catalogById then
        catalogById = {}
        for _, catalog in ipairs({ addon.CatalogAchievements or {}, addon.Secrets or {} }) do
            for _, entry in ipairs(catalog) do
                catalogById[tostring(entry.achId)] = entry
            end
        end
        for _, row in ipairs(addon.GetAchievementRows()) do
            catalogById[tostring(row.achId or row.id)] = row._def or row
        end
    end
    return catalogById[id]
end

-- Setup the inspection achievement panel UI
local function SetupInspectionAchievementPanel()
    if not inspectionAchievementPanel then return end
    
    inspectionAchievementPanel.achievements = {}
    inspectionAchievementPanel.rowPool = {}

    -- Total points display
    inspectionAchievementPanel.TotalPoints = inspectionAchievementPanel:CreateFontString(nil, "OVERLAY", "GameFontHighlightLarge")
    inspectionAchievementPanel.TotalPoints:SetPoint("TOP", inspectionAchievementPanel, "TOP", 5, isForever and -7 or -30)
    inspectionAchievementPanel.TotalPoints:SetText("0 pts")
    inspectionAchievementPanel.TotalPoints:SetTextColor(0.6, 0.9, 0.6)
    
    inspectionAchievementPanel.CountsText = inspectionAchievementPanel:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    inspectionAchievementPanel.CountsText:SetPoint("CENTER", inspectionAchievementPanel.TotalPoints, "CENTER", 0, -15)
    inspectionAchievementPanel.CountsText:SetText("(0/0)")
    inspectionAchievementPanel.CountsText:SetTextColor(0.8, 0.8, 0.8)
    
    -- Status text (loading, error, etc.)
    inspectionAchievementPanel.StatusText = inspectionAchievementPanel:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    inspectionAchievementPanel.StatusText:SetPoint("CENTER", inspectionAchievementPanel, "CENTER", -10, 0)
    inspectionAchievementPanel.StatusText:SetText("Requesting achievement data...")
    inspectionAchievementPanel.StatusText:SetTextColor(1, 1, 0)
    inspectionAchievementPanel.StatusText:SetJustifyH("CENTER")
    inspectionAchievementPanel.StatusText:SetJustifyV("MIDDLE")
    inspectionAchievementPanel.StatusText:SetWordWrap(true)
    
    -- Forever uses a bare ScrollFrame so the classic slider is never created.
    local template = not isForever and "UIPanelScrollFrameTemplate" or nil
    local scroll = CreateFrame("ScrollFrame", "$parentScroll", inspectionAchievementPanel, template)
    inspectionAchievementPanel.Scroll = scroll
    scroll:SetPoint("TOPLEFT", 10, isForever and -42 or -65)
    scroll:SetPoint("BOTTOMRIGHT", isForever and -24 or -35, 10)
    scroll:EnableMouseWheel(true)
    
    -- Content frame
    inspectionAchievementPanel.Content = CreateFrame("Frame", nil, inspectionAchievementPanel.Scroll)
    inspectionAchievementPanel.Content:SetPoint("TOPLEFT")
    inspectionAchievementPanel.Content:SetSize(1, 1)
    inspectionAchievementPanel.Scroll:SetScrollChild(inspectionAchievementPanel.Content)
    
    inspectionAchievementPanel.Content:SetWidth(inspectionAchievementPanel.Scroll:GetWidth())
    if inspectionAchievementPanel.StatusText then
        inspectionAchievementPanel.StatusText:SetWidth(math.max((inspectionAchievementPanel.Scroll:GetWidth() or 0) - 20, 200))
    end
    inspectionAchievementPanel.Scroll:HookScript("OnSizeChanged", function(self)
        inspectionAchievementPanel.Content:SetWidth(self:GetWidth())
        self:UpdateScrollChildRect()
        if inspectionAchievementPanel.StatusText then
            inspectionAchievementPanel.StatusText:SetWidth(math.max((self:GetWidth() or 0) - 20, 200))
        end
    end)
    
    if isForever then
        local bar = CreateFrame("EventFrame", nil, inspectionAchievementPanel, "MinimalScrollBar")
        bar:SetPoint("TOPRIGHT", scroll, "TOPRIGHT", 14, -2)
        bar:SetPoint("BOTTOMRIGHT", scroll, "BOTTOMRIGHT", 14, 2)
        ScrollUtil.InitScrollFrameWithScrollBar(scroll, bar)
        scroll:SetPanExtent(ROW_HEIGHT + 2)
        return
    end

    -- Classic Era and TBC use the template's slider and four-piece frame art.
    scroll:SetScript("OnMouseWheel", function(self, delta)
        local step = 36
        local cur = self:GetVerticalScroll()
        local maxV = self:GetVerticalScrollRange() or 0
        local newV = math.min(maxV, math.max(0, cur - delta * step))
        self:SetVerticalScroll(newV)
        
        local sb = self.ScrollBar or (self:GetName() and _G[self:GetName().."ScrollBar"])
        if sb then sb:SetValue(newV) end
    end)
    
    local TL = inspectionAchievementPanel:CreateTexture(nil, "BACKGROUND", nil, 0)
    TL:SetTexture("Interface\\PaperDollInfoFrame\\UI-Character-General-TopLeft")
    TL:SetPoint("TOPLEFT", -13, 13)
    TL:SetSize(258, 258)
    
    local TR = inspectionAchievementPanel:CreateTexture(nil, "BACKGROUND", nil, 0)
    TR:SetTexture("Interface\\PaperDollInfoFrame\\UI-Character-General-TopRight")
    TR:SetPoint("TOPLEFT", TL, "TOPRIGHT", 0, 0)
    TR:SetPoint("RIGHT", inspectionAchievementPanel, "RIGHT", 32, -1)
    TR:SetHeight(258)
    
    local BL = inspectionAchievementPanel:CreateTexture(nil, "BACKGROUND", nil, 0)
    BL:SetTexture("Interface\\PaperDollInfoFrame\\UI-Character-General-BottomLeft")
    BL:SetPoint("TOPLEFT", TL, "BOTTOMLEFT", 0, 0)
    BL:SetPoint("BOTTOMLEFT", inspectionAchievementPanel, "BOTTOMLEFT", 2, -75)
    BL:SetWidth(258)
    
    local BR = inspectionAchievementPanel:CreateTexture(nil, "BACKGROUND", nil, 0)
    BR:SetTexture("Interface\\PaperDollInfoFrame\\UI-Character-General-BottomRight")
    BR:SetPoint("TOPLEFT", BL, "TOPRIGHT", 0, 0)
    BR:SetPoint("LEFT", TR, "LEFT", 0, 0)
    BR:SetPoint("BOTTOMRIGHT", inspectionAchievementPanel, "BOTTOMRIGHT", 32, -75)
    
end

local function OnInspectionAchievementPanelShow()
    CancelInspectionRequest()
    local name, guid = GetInspectedPlayer()
    inspectionAchievementPanel.guid = guid
    if not name then
        ClearInspectionAchievementRows("Unable to identify the inspected player.")
        return
    end
    local now = GetTime()
    for key, entry in pairs(inspectionCache) do
        if now >= entry.expires then inspectionCache[key] = nil end
    end
    if inspectionCache[guid] then
        addon.DisplayAchievementData(inspectionCache[guid].data, name)
        return
    end
    if addon.IsForeverChatRestricted() then
        ClearInspectionAchievementRows("Addon whispers are restricted. Try again when chat is available.")
        return
    end
    ClearInspectionAchievementRows("Checking for Hardcore Achievements on " .. name .. "...")
    requestSerial = requestSerial + 1
    pendingRequest = { name = name, guid = guid, id = tostring(requestSerial) }
    StartInspectionTimeout(pendingRequest, HANDSHAKE_TIMEOUT,
        "No response from " .. name .. ". They may not have Hardcore Achievements.")
    if not SendInspectionMessage(INSPECTION_COMM_PREFIX, name, pendingRequest.id) then
        CancelInspectionRequest()
        ClearInspectionAchievementRows("Could not send an achievement request to " .. name .. ".")
    end
end

local function SelectInspectionSideTab()
    for _, tab in ipairs(InspectFrame.ModeTabs.Tabs) do
        tab:SetChecked(false)
    end
    inspectionAchievementTab:SetChecked(true)
end

local function ShowInspectionAchievementTab()
    if isForever then
        SelectInspectionSideTab()
        -- The Guild tab reserves a footer. Use the same inset height as Character and PvP.
        ButtonFrameTemplate_HideButtonBar(InspectFrame)
    else
        PlaySound(SOUNDKIT.IG_CHARACTER_INFO_TAB)
        for i = 1, InspectFrame.numTabs do
            local tab = _G["InspectFrameTab" .. i]
            if tab then PanelTemplates_DeselectTab(tab) end
        end
        PanelTemplates_SelectTab(inspectionAchievementTab)
    end
    -- Leave Blizzard's selected ID pointing to a real subframe for InspectSwitchTabs.
    for _, name in ipairs(INSPECTFRAME_SUBFRAMES) do
        if _G[name] then _G[name]:Hide() end
    end
    inspectionAchievementPanel:Show()
end

local function SetupInspectionSideTab(tabName)
    local strip = InspectFrame.ModeTabs
    local tab = CreateFrame("Frame", tabName, strip, "InspectFrameModeSideTabTemplate")
    inspectionAchievementTab = tab
    tab.tooltipText = ACHIEVEMENTS
    tab.Icon:SetTexture("Interface\\AddOns\\HardcoreAchievements\\Images\\HardcoreAchievementsTab.png")
    tab:SetChecked(false)
    tab:SetCustomOnMouseUpHandler(function(_, button, inside)
        if button == "LeftButton" and inside then ShowInspectionAchievementTab() end
    end)

    -- Guild visibility is set after INSPECT_READY, sometimes with Inspect already open.
    local function Layout()
        local last
        for _, nativeTab in ipairs(strip.Tabs) do
            if nativeTab:IsShown() then last = nativeTab end
        end
        tab:ClearAllPoints()
        tab:SetPoint("TOPLEFT", last or strip, last and "BOTTOMLEFT" or "TOPLEFT")
        if inspectionAchievementPanel:IsShown() then
            SelectInspectionSideTab()
            local _, guid = GetInspectedPlayer()
            if guid ~= inspectionAchievementPanel.guid then OnInspectionAchievementPanelShow() end
        end
    end
    hooksecurefunc(InspectFrame, "UpdateTabs", Layout)
    InspectFrame:HookScript("OnShow", Layout)
    Layout()
end

local function SetupInspectionBottomTab(tabName)
    local tabID = InspectFrame.numTabs + 1
    inspectionAchievementTab = addon.CreatePanelTab(tabName, InspectFrame, ACHIEVEMENTS)
    -- PanelTemplates_* looks up tabs as _G[InspectFrame:GetName().."Tab"..i] (e.g. InspectFrameTab3), not by our unique global name.
    _G["InspectFrameTab" .. tabID] = inspectionAchievementTab
    local prevTab = _G["InspectFrameTab" .. (tabID - 1)]
    if prevTab then
        inspectionAchievementTab:SetPoint("LEFT", prevTab, "RIGHT", -16, 0)
    end
    InspectFrame.numTabs = tabID
    PanelTemplates_SetNumTabs(InspectFrame, tabID)

    inspectionAchievementTab:SetScript("OnClick", ShowInspectionAchievementTab)
end

local function SetupInspectionTab()
    if not InspectFrame or inspectionAchievementPanel then return end
    inspectionAchievementPanel = CreateFrame("Frame", "InspectAchievementPanel", InspectFrame)
    inspectionAchievementPanel:Hide()
    inspectionAchievementPanel:EnableMouse(true)
    inspectionAchievementPanel:SetAllPoints(isForever and (InspectFrame.Inset or InspectFrameInset) or InspectFrame)
    inspectionAchievementPanel:SetScript("OnShow", OnInspectionAchievementPanelShow)
    inspectionAchievementPanel:SetScript("OnHide", CancelInspectionRequest)
    SetupInspectionAchievementPanel()

    local tabName = addonName .. "InspectAchievementTab"
    if isForever then
        SetupInspectionSideTab(tabName)
    else
        SetupInspectionBottomTab(tabName)
    end

    local function CloseAchievements()
        if not inspectionAchievementPanel:IsShown() then return end
        inspectionAchievementPanel:Hide()
        if isForever then
            inspectionAchievementTab:SetChecked(false)
        else
            PanelTemplates_DeselectTab(inspectionAchievementTab)
        end
    end
    hooksecurefunc("InspectSwitchTabs", CloseAchievements)
    InspectFrame:HookScript("OnHide", CloseAchievements)
end

-- Use the same eligible rows and totals as the character panel and leaderboard.
-- Saved records alone include failed/obsolete entries and omit unattempted achievements.
local function SendAchievementData(targetName, requestId)
    local _, charDB = addon.GetCharDB()
    local records = charDB and charDB.achievements or {}
    local stats = addon.GetCachedAchievementStats()
    local completed = {}
    for _, row in ipairs(addon.GetAchievementRows()) do
        local id = row.id or row.achId
        local def = row._def or row.def
        if id and row.completed and not (def and def.excludeFromCount) then
            local key = tostring(id)
            local record = records[key] or {}
            completed[key] = {
                completedAt = record.completedAt,
                points = row.points or record.points, level = record.level, wasSolo = record.wasSolo,
            }
        end
    end
    local message = SerializeInspectionPayload({
        requestId = requestId, completed = completed, totalPoints = stats.points,
        completedCount = stats.completed, totalCount = stats.total,
    })
    SendInspectionMessage(INSPECTION_DATA_PREFIX, targetName, message)
end

local function OnInspectionRequest(_, requestId, distribution, sender)
    if distribution ~= "WHISPER" or addon.IsForeverChatRestricted() or not sender or sender == "" then return end
    if not requestId:match("^%d+$") then return end
    if SendInspectionMessage(INSPECTION_RESPONSE_PREFIX, sender, requestId) then
        SendAchievementData(sender, requestId)
    end
end

-- Data can arrive before the acknowledgement. Both must match the active inspection.
local function OnInspectionReply(prefix, message, distribution, sender)
    local request = pendingRequest
    if not request or distribution ~= "WHISPER" or addon.IsForeverChatRestricted() or sender ~= request.name then return end
    local name, guid = GetInspectedPlayer()
    if guid ~= request.guid or name ~= sender or not inspectionAchievementPanel:IsVisible() then return end
    if prefix == INSPECTION_RESPONSE_PREFIX then
        if message == request.id and not request.receiving then
            request.receiving = true
            ClearInspectionAchievementRows("Receiving achievement data from " .. sender .. "...", {0.6, 0.9, 0.6})
            StartInspectionTimeout(request, DATA_TIMEOUT, "Timed out receiving achievement data from " .. sender .. ".")
        end
        return
    end
    local ok, success, data = pcall(DecodeInspectionPayload, message)
    if not ok or not success or type(data) ~= "table" or data.requestId ~= request.id then return end
    if type(data.completed) ~= "table" or type(data.totalPoints) ~= "number"
        or type(data.completedCount) ~= "number" or type(data.totalCount) ~= "number" then return end
    CancelInspectionRequest()
    inspectionCache[guid] = { data = data, expires = GetTime() + CACHE_DURATION }
    addon.DisplayAchievementData(data, name)
end

-- Inspection only displays completions. Keep the artwork and scripts on reusable rows.
local function CreateInspectionAchievementRow(parent, index)
    local row = CreateFrame("Frame", nil, parent)
    local y = -(index - 1) * (ROW_HEIGHT + 2)
    row:SetPoint("TOPLEFT", parent, "TOPLEFT", 0, y)
    row:SetPoint("TOPRIGHT", parent, "TOPRIGHT", 0, y)
    row:SetHeight(ROW_HEIGHT)

    local background = row:CreateTexture(nil, "BACKGROUND")
    background:SetAllPoints()
    background:SetTexture("Interface\\AddOns\\HardcoreAchievements\\Images\\row_texture.png")
    background:SetVertexColor(0.1, 1, 0.1)
    local border = row:CreateTexture(nil, "BORDER")
    border:SetAllPoints()
    border:SetTexture("Interface\\AddOns\\HardcoreAchievements\\Images\\row-border.png")
    border:SetVertexColor(0.6, 0.9, 0.6, 0.5)

    row.Icon = row:CreateTexture(nil, "ARTWORK")
    row.Icon:SetSize(30, 30)
    row.Icon:SetPoint("LEFT", 6, 0)
    local iconFrame = row:CreateTexture(nil, "OVERLAY")
    iconFrame:SetSize(33, 33)
    iconFrame:SetPoint("CENTER", row.Icon)
    iconFrame:SetTexture("Interface\\AddOns\\HardcoreAchievements\\Images\\frame_gold.png")

    local ring = row:CreateTexture(nil, "ARTWORK")
    ring:SetSize(42, 42)
    ring:SetPoint("RIGHT", -2, 0)
    ring:SetTexture("Interface\\AddOns\\HardcoreAchievements\\Images\\ring_gold.png")
    local check = row:CreateTexture(nil, "OVERLAY")
    check:SetSize(10, 10)
    check:SetPoint("CENTER", ring)
    check:SetTexture("Interface\\AddOns\\HardcoreAchievements\\Images\\ReadyCheck-Ready.png")

    row.TS = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    row.TS:SetPoint("RIGHT", ring, "LEFT", -2, 0)
    row.Title = row:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    row.Title:SetJustifyH("LEFT")
    row.Title:SetWordWrap(false)
    row.Sub = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    row.Sub:SetPoint("TOPLEFT", row.Title, "BOTTOMLEFT", 0, -1)
    row.Sub:SetPoint("TOPRIGHT", row.Title, "BOTTOMRIGHT", 0, -1)
    row.Sub:SetJustifyH("LEFT")
    row.Sub:SetWordWrap(false)

    row:EnableMouse(true)
    row.highlight = row:CreateTexture(nil, "HIGHLIGHT")
    row.highlight:SetAllPoints(row)
    row.highlight:SetColorTexture(1, 1, 1, 0.10)
    row.highlight:Hide()
    
    row:SetScript("OnEnter", function(self)
        self.highlight:Show()
        -- The normal achievement tooltip reads progress and solo bonuses from the viewer's DB.
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(self.Title:GetText(), 1, 0.82, 0, true)
        if self.tooltip ~= "" then GameTooltip:AddLine(self.tooltip, 1, 1, 1, true) end
        if self.maxLevel > 0 then GameTooltip:AddLine(LEVEL .. " " .. self.maxLevel) end
        if self.Sub:GetText() then
            GameTooltip:AddLine(self.Sub:GetText(), 0.6, 0.9, 0.6, true)
        end
        GameTooltip:AddDoubleLine(string_format("%d pts", self.points), self.TS:GetText() or "")
        GameTooltip:Show()
    end)
    
    row:SetScript("OnLeave", function(self)
        self.highlight:Hide()
        GameTooltip:Hide()
    end)
    
    row:SetScript("OnMouseUp", function(self, button)
        if button ~= "LeftButton" or not IsShiftKeyDown() or not GetChatEditBox then return end
        local editBox = GetChatEditBox()
        if editBox and editBox:IsVisible() and self.achId then
            editBox:Insert(self.bracket or addon.GetAchievementBracket(self.achId))
        end
    end)
    return row
end

local function BindInspectionRow(row, entry)
    row.achId, row.bracket = entry.achId, entry.bracket
    row.tooltip, row.points, row.maxLevel = entry.tooltip, entry.points, entry.maxLevel
    row.Icon:SetTexture(entry.icon)
    local timestamp = tonumber(entry.record.completedAt)
    row.TS:SetText(timestamp and timestamp > 0 and timestamp <= time() + 86400 and addon.FormatTimestamp(timestamp) or "")
    local level = tonumber(entry.record.level)
    local subtitle = level and level > 0 and string_format(ACHIEVEMENT_COMPLETED_AT_LEVEL or "Completed at level %d", level) or ""
    if entry.record.wasSolo then subtitle = subtitle .. (subtitle ~= "" and " · " or "") .. "|cff40ccaaSolo|r" end
    local offset = subtitle ~= "" and 6 or 0
    row.Title:ClearAllPoints()
    row.Title:SetPoint("LEFT", row.Icon, "RIGHT", 8, offset)
    row.Title:SetPoint("RIGHT", row.TS, "LEFT", -5, offset)
    row.Title:SetText(entry.title)
    row.Sub:SetText(subtitle)
    row:Show()
end

local function DisplayAchievementData(data, name)
    local panel = inspectionAchievementPanel
    local _, charDB = addon.GetCharDB()
    local records = charDB and charDB.achievements or {}
    local entries = {}
    for id, record in pairs(data.completed) do
        if type(id) == "string" and type(record) == "table" then
            local def = GetAchievementDefinition(id)
            local earned = records[id] and records[id].completed
            local icon, title, tooltip, basePoints = addon.GetAchievementDisplayValues(def, {
                useSourceCompletion = false, viewerCompleted = earned,
            })
            local hidden = def and (def.secret or def.isSecretAchievement or def.secretTitle) and not def.isGuildFirst and not earned
            local bracket
            if def and not hidden then
                if def.linkUsesSenderTitle and def.linkTitle then
                    title = def.linkTitle(name, panel.guid)
                    bracket = string_format("[HCA: %s (%s)]", title, id)
                end
                if def.linkTooltip then tooltip = def.linkTooltip(name, panel.guid) end
            end
            entries[#entries + 1] = {
                achId = def and id, record = record, icon = icon, title = tostring(title),
                tooltip = tooltip, points = hidden and basePoints or tonumber(record.points) or basePoints, bracket = bracket,
                maxLevel = def and tonumber(def.level or def.maxLevel) or 0,
                isLevel = id:match("^Level%d+$") ~= nil,
            }
        end
    end
    table.sort(entries, function(a, b)
        if a.maxLevel ~= b.maxLevel then return a.maxLevel < b.maxLevel end
        if a.isLevel ~= b.isLevel then return not a.isLevel end
        return a.title < b.title
    end)

    ClearInspectionAchievementRows(#entries == 0 and "No completed achievements to display yet." or nil, {0.9, 0.9, 0.9})
    panel.TotalPoints:SetText(string_format("%d pts", data.totalPoints))
    panel.CountsText:SetText(string_format("(%d/%d)", data.completedCount, data.totalCount))
    for i, entry in ipairs(entries) do
        local row = panel.rowPool[i] or CreateInspectionAchievementRow(panel.Content, i)
        panel.rowPool[i] = row
        panel.achievements[i] = row
        BindInspectionRow(row, entry)
    end
    panel.Content:SetHeight(math.max(#entries * (ROW_HEIGHT + 2), panel.Scroll:GetHeight()))
    panel.Scroll:UpdateScrollChildRect()
end

local initFrame = CreateFrame("Frame")
initFrame:RegisterEvent("PLAYER_LOGIN")
initFrame:SetScript("OnEvent", function(self, event, loaded)
    if event == "PLAYER_LOGIN" then
        AceComm:RegisterComm(INSPECTION_COMM_PREFIX, OnInspectionRequest)
        AceComm:RegisterComm(INSPECTION_RESPONSE_PREFIX, OnInspectionReply)
        AceComm:RegisterComm(INSPECTION_DATA_PREFIX, OnInspectionReply)
        if not InspectFrame then
            self:RegisterEvent("ADDON_LOADED")
            return
        end
    elseif loaded ~= "Blizzard_InspectUI" then
        return
    end
    SetupInspectionTab()
    self:UnregisterAllEvents()
end)

addon.SetupInspectionTab = SetupInspectionTab
addon.SendAchievementData = SendAchievementData
addon.DisplayAchievementData = DisplayAchievementData
