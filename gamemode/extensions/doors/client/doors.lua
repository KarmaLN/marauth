--- Client side of doors: the keys the local character holds, and opening the door menu the server sends.
---@realm client

local DOORS = marauth.doors

--- Returns the text shown under a door's name: the ownership line, followed by any lines other addons add through `AddDoorStatusLines(master, lines)`, which appends to `lines` and returns nothing.
---@realm client
---@param door Entity
---@return string|nil subtitle
function DOORS:GetStatusText(door)
    local master = self:GetMaster(door)
    local lines = {}

    local ownership = self:GetOwnershipText(master)
    if ( ownership ) then lines[1] = ownership end

    hook.Run("AddDoorStatusLines", master, lines)

    if ( lines[1] ) then return table.concat(lines, " | ") end
end

--- Returns who holds a door, or what it costs and the key that buys it.
---@realm client
---@param door Entity
---@return string|nil
function DOORS:GetOwnershipText(door)
    local master = self:GetMaster(door)
    local menuKey = string.upper(input.LookupBinding("gm_showteam", true) or "F2")

    if ( self:IsRoleDoor(master) ) then
        local names = {}

        for _, id in ipairs(self:GetFactions(master)) do
            local faction = marauth.faction:Get(id)
            names[#names + 1] = istable(faction) and marauth.language:Translate(faction.name) or id
        end

        for _, id in ipairs(self:GetClasses(master)) do
            local class = marauth.class:Get(id)
            names[#names + 1] = istable(class) and marauth.language:Translate(class.name) or id
        end

        return table.concat(names, ", ")
    end

    if ( self:IsOwned(master) ) then
        local level = self:GetAccess(marauth.client, master)
        if ( level >= MARAUTH_DOOR_ACCESS_OWNER ) then return "You own this door - " .. menuKey .. " to manage" end
        if ( level >= MARAUTH_DOOR_ACCESS_TENANT ) then return "You rent this door - " .. menuKey .. " to manage" end
        if ( level >= MARAUTH_DOOR_ACCESS_GUEST ) then return "You have a key" end

        return "Owned"
    end

    if ( self:IsBuyable(master) ) then
        return self:FormatPrice(self:GetPrice(master)) .. " - " .. menuKey .. " to buy"
    end
end

--- Returns the name a door's nameplate shows, or nil when the door has nothing worth a nameplate.
---@realm client
---@param door Entity
---@return string|nil name
function DOORS:GetDisplayTitle(door)
    local master = self:GetMaster(door)
    local title = self:GetTitle(master)
    if ( title ) then return title end

    if ( self:IsRoleDoor(master) ) then return "Door" end
    if ( self:IsOwned(master) ) then return "Owned Door" end
    if ( self:IsBuyable(master) ) then return "Door for Sale" end

    -- Lets other addons name a door that would otherwise have no nameplate.
    return hook.Run("GetDoorFallbackTitle", master)
end

net.Receive("marauth.doors.keys", function()
    DOORS.keys = {}

    for index, level in pairs(net.ReadTable()) do
        DOORS.keys[tonumber(index)] = tonumber(level)
    end
end)

net.Receive("marauth.doors.access", function()
    local index = net.ReadUInt(16)
    local level = net.ReadUInt(8)

    DOORS.keys[index] = level > MARAUTH_DOOR_ACCESS_NONE and level or nil
end)

net.Receive("marauth.doors.menu", function()
    local payload = net.ReadTable()

    if ( IsValid(DOORS.menu) ) then
        DOORS.menu:SetPayload(payload)
        return
    end

    DOORS.menu = vgui.Create("marauth.doors.menu")
    DOORS.menu:SetPayload(payload)
end)
