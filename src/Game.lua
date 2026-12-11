local _, addon = ...

local function fullName(unit)
    local first, last = UnitName(unit)
    if first and last and last ~= "" then
        return first .. " " .. last
    end
    return first
end

local function readParty()
    if not IsInGroup() then
        return {}
    end

    local names = { fullName("player") }
    for index = 1, 4 do
        local unit = "party" .. index
        if UnitExists(unit) then
            names[#names + 1] = fullName(unit)
        end
    end
    return names
end

local roster = addon.newRoster(readParty)
local panel, contents

-- This global is the callback named in PartyAnimal.toc.
function PartyAnimal_OpenRoster()
    if not panel then
        panel = CreateFrame("Frame", nil, UIParent, "BasicFrameTemplateWithInset")
        panel:SetSize(300, 180)
        panel:SetPoint("CENTER")
        panel:SetFrameStrata("DIALOG")
        panel:EnableMouse(true)

        local title = panel:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        title:SetPoint("TOP", 0, -5)
        title:SetText("Party roster")
        contents = panel:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        contents:SetPoint("TOPLEFT", 18, -38)
        contents:SetJustifyH("LEFT")
        panel.CloseButton:SetScript("OnClick", function()
            roster.close()
            panel:Hide()
        end)
    end

    roster.open()
    local view = roster.presentation()
    contents:SetText(view.message or table.concat(view.names, "\n"))
    panel:Show()
end
