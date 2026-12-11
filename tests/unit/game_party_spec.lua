local function loadParty(units)
    local sent, roster, onEvent = {}
    local events = {
        RegisterEvent = function(_, event) assert.are.equal("CHAT_MSG_ADDON", event) end,
        SetScript = function(_, script, handler)
            assert.are.equal("OnEvent", script)
            onEvent = handler
        end,
    }
    local game = setmetatable({
        IsInGroup = function() return true end,
        UnitExists = function(unit) return units[unit] ~= nil end,
        UnitName = function(unit) return unpack(units[unit]) end,
        UnitFullName = function(unit) return units[unit][1], units[unit].realm end,
        GetNormalizedRealmName = function() return "Home" end,
        UIParent = {},
        CreateFrame = function(_, _, parent)
            assert.is_nil(parent, "receiving a message must not create the roster panel")
            return events
        end,
        C_ChatInfo = {
            RegisterAddonMessagePrefix = function(prefix) assert.are.equal("PartyAnimal", prefix) end,
            SendAddonMessage = function(prefix, payload, channel)
                assert.are.equal("PartyAnimal", prefix)
                assert.are.equal("PARTY", channel)
                table.insert(sent, payload)
            end,
        },
    }, { __index = _G })
    local addon = {
        newDiscovery = require("Discovery"),
        newRoster = function(...)
            roster = require("Roster")(...)
            return roster
        end,
    }
    local loadGame = assert(loadfile("src/Game.lua"))
    setfenv(loadGame, game)("PartyAnimal", addon)
    local function receive(sender, prefix, channel)
        onEvent(events, "CHAT_MSG_ADDON", prefix or "PartyAnimal", "1:ping:7", channel or "PARTY", sender)
    end
    return roster, receive, sent
end

it("shows only the other party members' full names from the Forever unit API", function()
    local roster = loadParty({ player = { "Vale", "Reed" }, party1 = { "Ash", "Finch" }, party3 = { "Rowan" } })
    roster.open()
    assert.are.same({ "Ash Finch", "Rowan" }, roster.presentation().names)
end)

it("answers only unambiguous current peers on the party prefix and channel before opening", function()
    local units = {
        player = { "Vale", "Reed" },
        party1 = { "Ash", "Finch" },
        party2 = { "Ash", "Fern", realm = "Away" },
        party3 = { "Vale", "Wren" },
    }
    local roster, receive, sent = loadParty(units)
    receive("Ash")
    receive("Vale")
    receive("Vale Reed")
    receive("Stranger")
    receive("Ash-Unknown")
    receive("Ash Finch", "AnotherAddon")
    receive("Ash Finch", nil, "GUILD")
    assert.are.same({}, sent)

    receive("Ash Finch")
    receive("Ash-Home")
    receive("Ash-Away")
    units.party1 = nil
    receive("Ash-Home")
    receive("Ash")
    assert.are.same({
        "1:pong:7:Ash Finch", "1:pong:7:Ash Finch",
        "1:pong:7:Ash Fern", "1:pong:7:Ash Fern",
    }, sent)
    assert.is_nil(roster.presentation())
end)
