local ADDON, _ = ...
local VERSION = GetAddOnMetadata(ADDON, "Version") or "Unknown"

----------------------
-- SavedVariables
----------------------
ThatQuestDB = ThatQuestDB or {
  minimap = { x = nil, y = nil },
}

------------------
-- small helpers 
------------------
local function trim(s) return (s and s:match("^%s*(.-)%s*$")) or s end

-- return quest name
local function GetQuestNameByID(questID)
  -- try quest log (works if it's in quest log)
  for i = 1, GetNumQuestLogEntries() do
    local title, _, _, _, _, _, _, id = GetQuestLogTitle(i)
    if id == questID then return title end
  end
  if QuestUtils_GetQuestName then
    local n = QuestUtils_GetQuestName(questID)
    if n and n ~= "" then return n end
  end
  return nil
end

-- search logic
local function ResolveQuestIDFromName(name)
    if not name or name == "" then return nil end
    name = name:lower()

    -- first try current quest log (exact match)
    for i = 1, GetNumQuestLogEntries() do
        local title, _, _, _, _, _, _, id = GetQuestLogTitle(i)
        if title and title:lower() == name then
            return id
        end
    end

    -- then try local completed quests scan (check IDs up to a limit)
    local MAX_ID = 100000
    for questID = 1, MAX_ID do
        if IsQuestFlaggedCompleted(questID) then
            local title = QuestUtils_GetQuestName and QuestUtils_GetQuestName(questID)
            if title and title ~= "" and title:lower() == name then
                return questID
            end
        end
    end

    return nil
end


-- parse wowhead quest link
local function ParseQuestID(input)
  if not input or input == "" then return nil end
  input = trim(input)
  local n = tonumber(input)
  if n then return n end
  local fromUrl = tonumber(string.match(input, "quest=(%d+)"))
  return fromUrl
end

-----------------
-- Main Frame
-----------------
local frame = CreateFrame("Frame", "ThatQuestFrame", UIParent, "BasicFrameTemplateWithInset")
frame:SetSize(360, 180)
frame:SetPoint("CENTER")
frame:SetClampedToScreen(true)
frame:SetMovable(true)
frame:EnableMouse(true)
frame:RegisterForDrag("LeftButton")
frame:SetScript("OnDragStart", frame.StartMoving)
frame:SetScript("OnDragStop", frame.StopMovingOrSizing)
frame:Hide()

frame.title = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
frame.title:SetPoint("TOP", 0, -5)
frame.title:SetText("That Quest?")

-- input
local input = CreateFrame("EditBox", nil, frame, "InputBoxTemplate")
input:SetSize(230, 24)
input:SetPoint("TOPLEFT", 18, -42)
input:SetAutoFocus(false)
input:SetTextInsets(6, 6, 3, 3)
input:SetScript("OnEscapePressed", input.ClearFocus)
input:SetScript("OnEnterPressed", function() frame.searchButton:Click() end)
input:SetScript("OnEnter", function(self)
  GameTooltip:SetOwner(self, "ANCHOR_TOP")
  GameTooltip:AddLine("Enter quest ID, exact name, or Wowhead link.", 1, 1, 1)
  GameTooltip:Show()
end)
input:SetScript("OnLeave", GameTooltip_Hide)

-- search button
local searchBtn = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
searchBtn:SetSize(90, 24)
searchBtn:SetPoint("LEFT", input, "RIGHT", 8, 0)
searchBtn:SetText("Search")
searchBtn:SetScript("OnEnter", function(self)
  GameTooltip:SetOwner(self, "ANCHOR_TOP")
  GameTooltip:AddLine("Check if this quest is completed on this character.", 1, 1, 1)
  GameTooltip:Show()
end)
searchBtn:SetScript("OnLeave", GameTooltip_Hide)

-- result text
local resultFS = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightLarge")
resultFS:SetPoint("BOTTOM", 0, 36)
resultFS:SetText("")

-- use the built-in close button; add tooltip only
frame.CloseButton:SetScript("OnEnter", function(self)
  GameTooltip:SetOwner(self, "ANCHOR_TOP")
  GameTooltip:AddLine("Close window.", 1, 1, 1)
  GameTooltip:Show()
end)
frame.CloseButton:SetScript("OnLeave", GameTooltip_Hide)

-- button click
searchBtn:SetScript("OnClick", function()
    local text = trim(input:GetText() or "")
    if text == "" then
        resultFS:SetText("|cffff2020Please enter a quest name, ID, or URL.|r")
        return
    end

    -- if user typed quest ID or wowhead URL
    local questID = ParseQuestID(text)
    if questID then
        local completed = IsQuestFlaggedCompleted(questID)
        local name = GetQuestNameByID(questID) or ("Quest ID " .. questID)
        resultFS:SetText(completed and "|cff20ff20 Completed:|r " .. name or "|cffff2020 Not completed:|r " .. name)
        return
    end

    -- otherwise, attempt name-based search
    resultFS:SetText("|cffffff00Searching by quest name, please wait...|r")

    C_Timer.After(0.1, function()
        local foundID = ResolveQuestIDFromName(text)
        if not foundID then
            resultFS:SetText("|cffff2020Quest not found.|r\n|cffffff00Tip: Try searching by quest ID or Wowhead link.|r")
            return
        end

        local completed = IsQuestFlaggedCompleted(foundID)
        local name = GetQuestNameByID(foundID) or ("Quest ID " .. foundID)
        resultFS:SetText(completed and "|cff20ff20 Completed:|r " .. name or "|cffff2020 Not completed:|r " .. name)
    end)
end)


-- expose for skinning
frame.input, frame.searchButton, frame.resultFS = input, searchBtn, resultFS

----------------------------
-- elvui skin integration
----------------------------
local function ApplyElvUISkin()
  if ElvUI and ElvUI[1] and ElvUI[1].GetModule then
    local E = ElvUI[1]
    local S = E:GetModule("Skins", true)
    if S then
      if S.HandleFrame then S:HandleFrame(frame) end
      if S.HandleEditBox then S:HandleEditBox(frame.input) end
      if S.HandleButton then S:HandleButton(frame.searchButton) end
      if S.HandleCloseButton and frame.CloseButton then S:HandleCloseButton(frame.CloseButton) end
    end
  end
end

if IsAddOnLoaded("ElvUI") then
  ApplyElvUISkin()
else
  local w = CreateFrame("Frame")
  w:RegisterEvent("ADDON_LOADED")
  w:SetScript("OnEvent", function(_, _, addon)
    if addon == "ElvUI" then ApplyElvUISkin() end
  end)
end

------------------------
-- toggle helper
------------------------
local function ToggleMain() if frame:IsShown() then frame:Hide() else frame:Show() end end

-------------------------------------------------
-- MINIMAP BUTTON
-------------------------------------------------
ThatQuestMiniDB = ThatQuestMiniDB or { x = 0, y = 0 }

-- button frame
local btn = CreateFrame("Button", "ThatQuestMinimapButton", Minimap)
btn:SetWidth(33)
btn:SetHeight(33)
btn:SetFrameStrata("MEDIUM")
btn:SetFrameLevel(8)
btn:SetMovable(true)
btn:RegisterForDrag("LeftButton")
btn:SetUserPlaced(true)
btn:EnableMouse(true)

-- icon texture
local icon = btn:CreateTexture(nil, "BACKGROUND")
icon:SetTexture("Interface\\AddOns\\ThatQuest\\icon.tga")
icon:SetTexCoord(0, 1, 0, 1)
icon:SetWidth(20)
icon:SetHeight(20)
icon:SetPoint("CENTER", btn, "CENTER", 0, 0)

-- gray border
local border = btn:CreateTexture(nil, "OVERLAY")
border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
border:SetWidth(56)
border:SetHeight(56)
border:SetPoint("TOPLEFT", btn, "TOPLEFT", 0, 0)
border:SetDesaturated(true)
border:SetVertexColor(0.8, 0.8, 0.8)

-- highlight effect
btn:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")
local hl = btn:GetHighlightTexture()
hl:ClearAllPoints()
hl:SetPoint("CENTER", btn, "CENTER", 0, 0)
hl:SetWidth(36)
hl:SetHeight(36)

 -- dragging (shift + MLB)
btn:SetScript("OnDragStart", function(self)
    if IsShiftKeyDown() then
        self:StartMoving()
    end
end)

btn:SetScript("OnDragStop", function(self)
    self:StopMovingOrSizing()
    local point, _, _, x, y = self:GetPoint(1)
    ThatQuestMiniDB.x, ThatQuestMiniDB.y = x, y
end)

-- tooltip + click
btn:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_LEFT")
    GameTooltip:AddLine("|cffffff00That Quest?|r")
    GameTooltip:AddLine("Shift + Left-Drag to move", 0.8, 0.8, 0.8)
    GameTooltip:AddLine("Left-click: Toggle main window", 1, 1, 1)
    GameTooltip:Show()
end)
btn:SetScript("OnLeave", function() GameTooltip:Hide() end)

btn:SetScript("OnClick", function()
    if ThatQuestFrame and ThatQuestFrame:IsShown() then
        ThatQuestFrame:Hide()
    elseif ThatQuestFrame then
        ThatQuestFrame:Show()
    else
        print("|cffffff00[ThatQuest]|r UI toggle not found.")
    end
end)

-- position restore
local function RestorePosition()
    btn:ClearAllPoints()
    btn:SetPoint("TOPLEFT", Minimap, "BOTTOMLEFT",
        ThatQuestMiniDB.x or 0,
        ThatQuestMiniDB.y or 0)
end
RestorePosition()


-------------------------------------------------
-- world map integration
-------------------------------------------------
local function GetQuestNameByID_safe(qid)
    for i = 1, GetNumQuestLogEntries() do
        local title, _, _, _, _, _, _, id = GetQuestLogTitle(i)
        if id == qid then return title end
    end
    if QuestUtils_GetQuestName then
        local n = QuestUtils_GetQuestName(qid)
        if n and n ~= "" then return n end
    end
    return "Quest ID " .. qid
end

-- simple copy popup (forced to because client doesn't allow direct clipboard copy)
local function ShowCopyBox(text)
    if not ThatQuestCopyBox then
        local f = CreateFrame("Frame", "ThatQuestCopyBox", UIParent, "DialogBoxFrame")
        f:SetPoint("CENTER")
        f:SetSize(420, 130)
        f:SetFrameStrata("DIALOG")
        f:SetClampedToScreen(true)

        -- text description
        f.text = f:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        f.text:SetPoint("TOP", 0, -16)
        f.text:SetText("Press Ctrl+C to copy, then ESC or OK to close.")

        -- editable field
        f.edit = CreateFrame("EditBox", nil, f, "InputBoxTemplate")
        f.edit:SetMultiLine(false)
        f.edit:SetSize(380, 24)
        f.edit:SetPoint("CENTER", 0, -10)
        f.edit:SetAutoFocus(true)
        f.edit:SetScript("OnEscapePressed", function() f:Hide() end)

        -- use built-in OK and Cancel from DialogBoxFrame template
        local ok     = _G["ThatQuestCopyBoxButton1"]
        local cancel = _G["ThatQuestCopyBoxButton2"]

        if ok then
            ok:ClearAllPoints()
            ok:SetPoint("BOTTOM", 0, 12)
            ok:SetScript("OnClick", function() f:Hide() end)
            ok:SetText("OK")
        end

        if cancel then
            cancel:Hide()
            cancel:Disable()
        end

        ThatQuestCopyBox = f
    end

    -- show & update text
    ThatQuestCopyBox:Show()
    ThatQuestCopyBox.edit:SetText(text or "")
    ThatQuestCopyBox.edit:HighlightText()
    ThatQuestCopyBox.edit:SetFocus()
end



-- update handler: triggered by world map refresh
hooksecurefunc("QuestMapFrame_UpdateAll", function()
    local qid

    -- current quest detail is stored here
    if QuestMapFrame and QuestMapFrame.DetailsFrame and QuestMapFrame.DetailsFrame.questID then
        qid = QuestMapFrame.DetailsFrame.questID
    end

    if not qid or qid == 0 then
        if ThatQuestWowheadButton then ThatQuestWowheadButton:Hide() end
        return
    end

    -- create the button
    if not ThatQuestWowheadButton then
        local btn = CreateFrame("Button", "ThatQuestWowheadButton", WorldMapFrame.BorderFrame or WorldMapFrame, "UIPanelButtonTemplate")
        btn:SetSize(110, 20)
        btn:SetPoint("TOP", WorldMapFrame, "TOP", 135, -3)
        btn:SetText("Wowhead Link")

        -- orange edge glow
        local glow = btn:CreateTexture(nil, "BACKGROUND", nil, -1)
        glow:SetTexture("Interface\\Buttons\\UI-ActionButton-Border")
        glow:SetBlendMode("ADD")
        glow:SetVertexColor(1, 0.6, 0.1)
        glow:SetAlpha(0.8)
        glow:SetSize(160, 40)
        glow:SetPoint("CENTER", btn, "CENTER", 0, 0)


        btn:SetScript("OnEnter", function()
            GameTooltip:SetOwner(btn, "ANCHOR_TOP")
            GameTooltip:AddLine("Left-click: Copy Wowhead link", 1, 1, 1)
            GameTooltip:Show()
        end)
        btn:SetScript("OnLeave", GameTooltip_Hide)

        btn:SetScript("OnClick", function()
            local questID = btn.questID
            if not questID then return end
            local qName = GetQuestNameByID_safe(questID)
            local url = ("https://www.wowhead.com/quest=%d"):format(questID)
            ShowCopyBox(url)
            print("|cff00ff00ThatQuest:|r Link ready to copy for |cffffff00" .. qName .. "|r")
        end)

        -- elvui skin
        if ElvUI and ElvUI[1] and ElvUI[1].GetModule then
            local E, S = ElvUI[1], ElvUI[1]:GetModule("Skins", true)
            if S and S.HandleButton then S:HandleButton(btn) end
        end

        ThatQuestWowheadButton = btn
    end

    -- update quest reference and show
    ThatQuestWowheadButton.questID = qid
    ThatQuestWowheadButton:Show()
end)



-------------------------------------------------
-- SLASH COMMANDS
-------------------------------------------------
SLASH_THATQUEST1 = "/thatquest"
SLASH_THATQUEST2 = "/tq"
SlashCmdList["THATQUEST"] = function(msg)
    msg = (msg or ""):lower()

    if msg == "ver" or msg == "version" then
        local ver = GetAddOnMetadata("ThatQuest", "Version") or "Unknown"
        print("|cff00ff00That Quest?|r version " .. ver)
        return
    end

    if ThatQuestFrame then
        if ThatQuestFrame:IsShown() then
            ThatQuestFrame:Hide()
        else
            ThatQuestFrame:Show()
        end
    else
        print("|cffff0000[ThatQuest]|r UI not found.")
    end
end

-------------------------------------------------
-- LOAD MESSAGE + MINIMAP RESTORE
-------------------------------------------------
local init = CreateFrame("Frame")
init:RegisterEvent("ADDON_LOADED")
init:SetScript("OnEvent", function(_, _, name)
    if name == ADDON then
        if RestorePosition then
            RestorePosition()
        end
        print("|cff00ff00That Quest?|r loaded. Use |cffffff00/tq|r to toggle.")
    end
end)

