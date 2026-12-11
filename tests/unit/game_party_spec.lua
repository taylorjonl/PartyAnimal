it("reads one full name per party member from the Forever unit API", function()
    local units = {
        player = { "Vale", "Reed" },
        party1 = { "Ash", "Finch" },
        party3 = { "Rowan" },
    }
    local game = {
        IsInGroup = function() return true end,
        UnitExists = function(unit) return units[unit] ~= nil end,
        UnitName = function(unit) return unpack(units[unit]) end,
    }
    local readParty
    local addon = { newRoster = function(source) readParty = source end }
    local loadGame = assert(loadfile("src/Game.lua"))
    setfenv(loadGame, game)("PartyAnimal", addon)

    assert.are.same({ "Vale Reed", "Ash Finch", "Rowan" }, readParty())
end)
