-- readParty returns the names of the whole party (including the player), or
-- an empty list when solo. A nil presentation means the panel is closed.
local function newRoster(readParty)
    local presentation
    local roster = {}

    function roster.open()
        local party = readParty()
        if #party == 0 then
            presentation = { message = "You are not in a party." }
        else
            local names = {}
            for index, name in ipairs(party) do
                names[index] = name
            end
            presentation = { names = names }
        end
    end

    function roster.close()
        presentation = nil
    end

    function roster.presentation()
        return presentation
    end

    return roster
end

-- WoW supplies a private table to each file in the addon's load order.
local _, addon = ...
if addon then
    addon.newRoster = newRoster
end
return newRoster
