-- readParty returns the names of the whole party (player first), or
-- an empty list when solo. A nil presentation means the panel is closed.
local function newRoster(readParty, discovery)
    local presentation
    local roster = {}

    function roster.open()
        local party = readParty()
        if #party == 0 then
            presentation = { message = "You are not in a party." }
        else
            local names = {}
            for index = 2, #party do
                names[#names + 1] = party[index]
            end
            presentation = { names = names }
        end
        if discovery then
            discovery.start(party)
        end
    end

    function roster.close()
        presentation = nil
    end

    function roster.presentation()
        if presentation and presentation.names then
            local indicators = {}
            for _, name in ipairs(presentation.names) do
                indicators[name] = discovery and discovery.hasReply(name) and "Green" or "Gray"
            end
            presentation.indicators = indicators
        end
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
