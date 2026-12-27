--- Door chat commands. Each acts on the door the caller is looking at.
---@realm shared

marauth.addon:Require("privileges")

local DOORS = marauth.doors

local NOT_MAP_DOOR = "Only doors that are part of the map can be set up."

--- Returns the door the caller is looking at, or nil and the reason to print.
---@param caller Player
---@return Entity|nil door
---@return string|nil reason
local function getDoor(caller)
    if ( !IsValid(caller) ) then return nil, "Run this in game while looking at a door." end

    local door = DOORS:GetAimedDoor(caller)
    if ( !door ) then return nil, "You are not looking at a door." end

    return door
end

--- Trims a typed title. Returns nil for an empty one, and false with the reason when it is too long.
---@param title? string
---@return string|nil|false title
---@return string|nil reason
local function cleanTitle(title)
    title = string.Trim(title or "")
    if ( title == "" ) then return nil end

    if ( ( utf8.len(title) or #title ) > MARAUTH_DOORS_TITLE_LENGTH ) then
        return false, "Titles can be at most " .. MARAUTH_DOORS_TITLE_LENGTH .. " characters long."
    end

    return title
end

--- Registers a staff command that changes one door's saved setup.
---@param name string
---@param data table Command fields; `OnDoor(def, caller, door, ...)` does the work.
local function addStaffCommand(name, data)
    data.category = "Doors"
    data.privilege = MARAUTH_DOORS_PRIV_MANAGE
    data.bAdminOnly = true
    data.bAllowConsole = false
    data.OnRun = function(def, caller, ...)
        local door, reason = getDoor(caller)
        if ( !door ) then return reason end
        if ( door:MapCreationID() < 0 ) then return NOT_MAP_DOOR end

        return def.OnDoor(def, caller, DOORS:GetMaster(door), ...)
    end

    marauth.command:Add(name, data)
end

--- Adds a role id to a door's list, or takes it off when already there, and returns the new list.
---@param list string[]
---@param id string
---@return string[]|nil list
---@return boolean bAdded
local function toggleID(list, id)
    list = table.Copy(list)

    for i = 1, #list do
        if ( list[i] == id ) then
            table.remove(list, i)
            return #list > 0 and list or nil, false
        end
    end

    list[#list + 1] = id

    return list, true
end

--- Returns a faction or class's display name, resolving a language phrase.
---@param definition table
---@return string
local function getRoleName(definition)
    return tostring(marauth.language:Translate(definition.name) or definition.id)
end

--- Finds a registered faction or class by id or name.
---@param registry table `marauth.faction` or `marauth.class`.
---@param needle string
---@return table|nil
local function findRole(registry, needle)
    local found = registry:Get(needle)
    if ( istable(found) ) then return found end

    local lower = string.lower(needle)
    for i = 1, #registry.indices do
        local definition = registry.indices[i]
        if ( string.lower(getRoleName(definition)) == lower ) then return definition end
    end
end

marauth.command:Add("doorbuy", {
    displayName = "Buy Door",
    description = "Buy the door you are looking at.",
    category = "Doors",
    bAllowConsole = false,
    OnRun = function(def, caller)
        local door, reason = getDoor(caller)
        if ( !door ) then return reason end

        local _, message = DOORS:Buy(caller, door)

        return message
    end,
})

marauth.command:Add("doorsell", {
    displayName = "Sell Door",
    description = "Sell the door you are looking at for part of what it cost.",
    category = "Doors",
    bAllowConsole = false,
    OnRun = function(def, caller)
        local door, reason = getDoor(caller)
        if ( !door ) then return reason end

        local _, message = DOORS:Sell(caller, door)

        return message
    end,
})

marauth.command:Add("doorsettitle", {
    displayName = "Set Door Title",
    description = "Name the door you own. Staff set the title the door keeps when nobody owns it. Leave it empty to clear it.",
    category = "Doors",
    bAllowConsole = false,
    arguments = {
        { name = "title", type = MARAUTH_TYPE.text, optional = true },
    },
    OnRun = function(def, caller, title)
        local door, reason = getDoor(caller)
        if ( !door ) then return reason end

        title, reason = cleanTitle(title)
        if ( title == false ) then return reason end

        local master = DOORS:GetMaster(door)
        local character = caller:GetCharacter()

        if ( istable(character) and DOORS:GetKeyLevel(character, master) >= MARAUTH_DOOR_ACCESS_OWNER ) then
            DOORS:GetRecord(master, true).title = title
            DOORS:Apply(master)

            return title and "You named this door \"" .. title .. "\"." or "You cleared this door's name."
        end

        if ( caller:HasPrivilege(MARAUTH_DOORS_PRIV_MANAGE) ) then
            if ( master:MapCreationID() < 0 ) then return NOT_MAP_DOOR end

            DOORS:Configure(master, "title", title)

            return title and "Set this door's title to \"" .. title .. "\"." or "Cleared this door's title."
        end

        return "You do not own this door."
    end,
})

addStaffCommand("doorsetownable", {
    displayName = "Set Door Ownable",
    description = "Let characters buy the door you are looking at.",
    OnDoor = function(def, caller, door)
        DOORS:Configure(door, "ownable", true)

        return "This door can now be bought."
    end,
})

addStaffCommand("doorsetunownable", {
    displayName = "Set Door Unownable",
    description = "Stop characters buying the door you are looking at, optionally giving it a title. Its current owner loses it.",
    arguments = {
        { name = "title", type = MARAUTH_TYPE.text, optional = true },
    },
    OnDoor = function(def, caller, door, title)
        local reason
        title, reason = cleanTitle(title)
        if ( title == false ) then return reason end

        DOORS:Release(door)
        DOORS:Configure(door, "ownable", false)
        if ( title ) then DOORS:Configure(door, "title", title) end

        return "This door can no longer be bought."
    end,
})

addStaffCommand("doorsetprice", {
    displayName = "Set Door Price",
    description = "Set what the door you are looking at costs. Leave it empty to use the default price.",
    arguments = {
        { name = "price", type = MARAUTH_TYPE.number, min = 0, max = 1000000, decimals = 0, optional = true },
    },
    OnDoor = function(def, caller, door, price)
        DOORS:Configure(door, "price", price)

        return "This door now costs " .. DOORS:FormatPrice(DOORS:GetPrice(door)) .. "."
    end,
})

addStaffCommand("doorsetfaction", {
    displayName = "Set Door Faction",
    description = "Add a faction to the door you are looking at, or take it off when it is already there. Run it without a faction to clear them all. Faction doors cannot be bought, and members may lock them.",
    arguments = {
        { name = "faction", type = MARAUTH_TYPE.text, optional = true },
    },
    OnDoor = function(def, caller, door, needle)
        if ( !isstring(needle) or needle == "" ) then
            DOORS:Configure(door, "factions", nil)

            return "This door no longer belongs to any faction."
        end

        local faction = findRole(marauth.faction, needle)
        if ( !faction ) then return "There is no faction called \"" .. needle .. "\"." end

        DOORS:Release(door)

        local list, bAdded = toggleID(DOORS:GetFactions(door), faction.id)
        DOORS:Configure(door, "factions", list)

        return ( bAdded and "This door now belongs to " or "This door no longer belongs to " ) .. getRoleName(faction) .. "."
    end,
})

addStaffCommand("doorsetclass", {
    displayName = "Set Door Class",
    description = "Add a class to the door you are looking at, or take it off when it is already there. Run it without a class to clear them all. Class doors cannot be bought, and members may lock them.",
    arguments = {
        { name = "class", type = MARAUTH_TYPE.text, optional = true },
    },
    OnDoor = function(def, caller, door, needle)
        if ( !isstring(needle) or needle == "" ) then
            DOORS:Configure(door, "classes", nil)

            return "This door no longer belongs to any class."
        end

        local class = findRole(marauth.class, needle)
        if ( !class ) then return "There is no class called \"" .. needle .. "\"." end

        DOORS:Release(door)

        local list, bAdded = toggleID(DOORS:GetClasses(door), class.id)
        DOORS:Configure(door, "classes", list)

        return ( bAdded and "This door now belongs to " or "This door no longer belongs to " ) .. getRoleName(class) .. "."
    end,
})

addStaffCommand("doorsetdisabled", {
    displayName = "Set Door Disabled",
    description = "Stop anyone using the door you are looking at, or allow it again.",
    arguments = {
        { name = "disabled", type = MARAUTH_TYPE.bool },
    },
    OnDoor = function(def, caller, door, bDisabled)
        if ( bDisabled ) then DOORS:Release(door) end

        DOORS:Configure(door, "disabled", bDisabled or nil)

        return bDisabled and "This door is now disabled." or "This door is no longer disabled."
    end,
})

addStaffCommand("doorsethidden", {
    displayName = "Set Door Hidden",
    description = "Hide the nameplate of the door you are looking at, or show it again.",
    arguments = {
        { name = "hidden", type = MARAUTH_TYPE.bool },
    },
    OnDoor = function(def, caller, door, bHidden)
        DOORS:Configure(door, "hidden", bHidden or nil)

        return bHidden and "This door is now hidden." or "This door is no longer hidden."
    end,
})

addStaffCommand("doorsetparent", {
    displayName = "Set Door Parent",
    description = "Pick the door you are looking at as the parent for /doorsetchild.",
    OnDoor = function(def, caller, door)
        DOORS.pendingParent[caller] = door

        return "Now look at each door that should share this one and run /doorsetchild."
    end,
})

addStaffCommand("doorsetchild", {
    displayName = "Set Door Child",
    description = "Make the door you are looking at share the owner, keys and lock of the door picked with /doorsetparent.",
    OnDoor = function(def, caller, door)
        local parent = DOORS.pendingParent[caller]
        if ( !DOORS:IsDoor(parent) ) then return "Pick a parent door with /doorsetparent first." end

        parent = DOORS:GetMaster(parent)

        local aimed = DOORS:GetAimedDoor(caller)
        if ( aimed == parent ) then return "A door cannot be its own child." end

        DOORS:SetParent(aimed, parent)

        return "This door now shares its parent's owner, keys and lock."
    end,
})

addStaffCommand("doorremovechild", {
    displayName = "Remove Door Child",
    description = "Unlink the door you are looking at from its parent.",
    OnDoor = function(def, caller, door)
        if ( !DOORS:ClearParent(DOORS:GetAimedDoor(caller)) ) then return "This door has no parent." end

        return "This door no longer has a parent."
    end,
})
