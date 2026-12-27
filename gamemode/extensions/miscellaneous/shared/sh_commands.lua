

marauth.command:Add("maprestart", {
    displayName = "Restart Map.",
    description = "Restart the current map.",
    category    = "Admin",
    bAdminOnly  = true,
    arguments   = {
        { name = "delay", type = MARAUTH_TYPE.number, min = 1, max = 360, decimals = 0 },
    },
    OnRun = function(def, caller, delay)
        timer.Simple(delay, function()
            RunConsoleCommand("changelevel", game.GetMap())
        end)

        return "Map restarting in " .. delay .. " seconds."
    end,
})

marauth.command:Add("map", {
    displayName = "Change Map.",
    description = "Change the map.",
    category    = "Admin",
    bAdminOnly  = true,
    arguments   = {
        { name = "map", type = MARAUTH_TYPE.string },
        { name = "delay", type = MARAUTH_TYPE.number, min = 1, max = 360, decimals = 0 },
    },
    OnRun = function(def, caller, map, delay)
        if ( !file.Exists("maps/" .. map .. ".bsp", "GAME") ) then
            return "Map '" .. map .. "' does not exist on the server."
        end

        -- Prevent changing to current map
        if ( game.GetMap() == map ) then
            return "You are already on this map."
        end

        timer.Simple(delay, function()
            RunConsoleCommand("changelevel", map)
        end)
        return "Map changing to " .. map .. " in " .. delay .. " seconds."
    end,
})

marauth.command:Add("stopsounds", {
    displayName = "Stop Sounds",
    description = "Stop Sounds for all Players",
    category    = "Admin",
    bAdminOnly  = true,
    OnRun = function(def, caller)
        for _, other in player.Iterator() do
            other:ConCommand("stopsound")
        end
        return
    end,
})

--- Finds a class in a faction by id ("army_medic") or by name ("Medic Trooper"), ignoring case.
---@realm shared
---@param factionIndex number
---@param query string
---@return table|nil classTable
local function FindFactionClass(factionIndex, query)
    query = string.lower(string.Trim(query or ""))
    if ( query == "" ) then return nil end

    local classes = marauth.class:GetByFaction(factionIndex) or {}

    for _, classTable in ipairs(classes) do
        if ( string.lower(tostring(classTable.id)) == query or string.lower(tostring(classTable.name)) == query ) then
            return classTable
        end
    end

    return nil
end

marauth.command:Add("becomeclass", {
    displayName = "Become Class",
    description = "Switch to a class in your faction that you are whitelisted for.",
    category    = "Character",
    arguments   = {
        { name = "class", type = MARAUTH_TYPE.text },
    },
    OnRun = function(def, caller, query)
        if ( !IsValid(caller) ) then return end

        local character = caller:GetCharacter()
        if ( !istable(character) ) then return "You have no character loaded." end
        if ( !caller:Alive() ) then return "You can't change class while dead." end

        local classTable = FindFactionClass(character:GetFaction(), query)
        if ( !classTable ) then
            return "There is no class called '" .. tostring(query) .. "' in your faction."
        end

        if ( character:GetClass() == classTable.index ) then
            return "You are already a " .. classTable.name .. "."
        end

        if ( MARAUTH_BLACKLIST_SCOPE_CLASS and marauth.blacklist and marauth.blacklist:Is(caller, MARAUTH_BLACKLIST_SCOPE_CLASS, classTable.id) ) then
            return "You are blacklisted from " .. classTable.name .. "."
        end

        local bAllowed = marauth.whitelist:CanUseRole(character, "class", classTable)
        if ( !bAllowed ) then
            return "You don't have the whitelist for " .. classTable.name .. "."
        end

        if ( !character:JoinClass(classTable.index) ) then
            return "Couldn't set your class to " .. classTable.name .. "."
        end

        return "You are now a " .. classTable.name .. "."
    end,
})

