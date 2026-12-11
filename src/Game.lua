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

-- Keep qualified senders intact: a character on another realm can share a name.
local function peerName(sender)
    if not sender or not IsInGroup() then
        return
    end
    local match, counts = nil, {}
    for index = 0, 4 do
        local unit = index == 0 and "player" or "party" .. index
        if UnitExists(unit) then
            local display = fullName(unit)
            local name, realm = UnitFullName(unit)
            if display then
                counts[display] = (counts[display] or 0) + 1
                if not realm or realm == "" then
                    realm = GetNormalizedRealmName()
                end
                if sender == display or sender == name or
                    (name and realm and sender == name .. "-" .. realm) then
                    if index == 0 or match then
                        return
                    end
                    match = display
                end
            end
        end
    end
    if match and counts[match] == 1 then
        return match
    end
end

local prefix = "PartyAnimal"
local discovery = addon.newDiscovery(readParty, function(payload)
    C_ChatInfo.SendAddonMessage(prefix, payload, "PARTY")
end)
local roster = addon.newRoster(readParty, discovery)
local panel, soloMessage
local nameRows = {}
local lights = {}

local function render(view)
    soloMessage:SetText(view.message or "")
    for index, row in ipairs(nameRows) do
        local name = view.names and view.names[index]
        row:SetText(name or "")
        local light = lights[index]
        if name then
            light:SetTexture("Interface\\Common\\Indicator-" .. view.indicators[name])
        end
        light:SetShown(name ~= nil)
    end
end

local events = CreateFrame("Frame")
C_ChatInfo.RegisterAddonMessagePrefix(prefix)
events:RegisterEvent("CHAT_MSG_ADDON")
events:SetScript("OnEvent", function(_, _, receivedPrefix, payload, channel, sender)
    if receivedPrefix ~= prefix or channel ~= "PARTY" then
        return
    end
    local peer = peerName(sender)
    if peer and discovery.receive(channel, peer, payload) then
        local view = roster.presentation()
        if view then
            render(view)
        end
    end
end)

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
        soloMessage = panel:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        soloMessage:SetPoint("TOPLEFT", 18, -38)

        local indicatorSpace = 20
        for index = 1, 4 do
            local row = panel:CreateFontString(nil, "OVERLAY", "GameFontNormal")
            row:SetPoint("TOPLEFT", 18 + indicatorSpace, -38 - (index - 1) * 22)
            nameRows[index] = row
            local light = panel:CreateTexture(nil, "ARTWORK")
            light:SetSize(16, 16)
            light:SetPoint("RIGHT", row, "LEFT", -4, 0)
            lights[index] = light
        end
        panel.CloseButton:SetScript("OnClick", function()
            roster.close()
            panel:Hide()
        end)
    end

    roster.open()
    render(roster.presentation())
    panel:Show()
end
