--- Shared door logic: what counts as a door, resolving a door to its master, reading the replicated settings, and who may lock it.
---@realm shared

local DOORS = marauth.doors

-- Most parent links followed from one door, so a damaged save cannot loop forever.
local MAX_PARENT_DEPTH = 8

--- Whether an entity is a door this addon handles.
---@realm shared
---@param entity Entity
---@return boolean
function DOORS:IsDoor(entity)
    return IsValid(entity) and MARAUTH_DOORS_CLASSES[entity:GetClass()] == true
end

--- Returns the door whose settings and keys a door shares: the door at the end of its parent links, or the door itself when it has none.
---@realm shared
---@param door Entity
---@return Entity master
function DOORS:GetMaster(door)
    for _ = 1, MAX_PARENT_DEPTH do
        local index = door:GetSyncVar(MARAUTH_DOORS_VAR_PARENT)
        if ( !isnumber(index) ) then break end

        local parent = Entity(index)
        if ( !self:IsDoor(parent) ) then break end

        door = parent
    end

    return door
end

--- Returns a door's MapCreationID, or -1 when it is not part of the map. The server replicates it, so a shared hook gets the same answer on both sides.
---@realm shared
---@param door Entity
---@return number
function DOORS:GetMapID(door)
    return tonumber(door:GetSyncVar(MARAUTH_DOORS_VAR_MAP_ID)) or -1
end

--- Returns the door under the player's crosshair within reach, or nil.
---@realm shared
---@param client Player
---@return Entity|nil door
function DOORS:GetAimedDoor(client)
    if ( !IsValid(client) or !client:Alive() ) then return end

    local origin = client:GetShootPos()
    local trace = util.TraceLine({
        start = origin,
        endpos = origin + client:GetAimVector() * MARAUTH_DOORS_REACH,
        filter = client,
    })

    if ( self:IsDoor(trace.Entity) ) then return trace.Entity end
end

--- Returns the faction ids a door belongs to. Empty for a door no faction holds.
---@realm shared
---@param door Entity
---@return string[]
function DOORS:GetFactions(door)
    local factions = self:GetMaster(door):GetSyncVar(MARAUTH_DOORS_VAR_FACTIONS)

    return istable(factions) and factions or {}
end

--- Returns the class ids a door belongs to. Empty for a door no class holds.
---@realm shared
---@param door Entity
---@return string[]
function DOORS:GetClasses(door)
    local classes = self:GetMaster(door):GetSyncVar(MARAUTH_DOORS_VAR_CLASSES)

    return istable(classes) and classes or {}
end

--- Whether a faction or class holds the door, which keeps it off the market.
---@realm shared
---@param door Entity
---@return boolean
function DOORS:IsRoleDoor(door)
    return #self:GetFactions(door) > 0 or #self:GetClasses(door) > 0
end

--- Returns the door's title, or nil when it has none.
---@realm shared
---@param door Entity
---@return string|nil
function DOORS:GetTitle(door)
    local title = self:GetMaster(door):GetSyncVar(MARAUTH_DOORS_VAR_TITLE)
    if ( isstring(title) and title != "" ) then return title end
end

--- Whether the door may be bought at all, owned or not.
---@realm shared
---@param door Entity
---@return boolean
function DOORS:IsOwnable(door)
    local master = self:GetMaster(door)
    if ( self:IsRoleDoor(master) or self:IsDisabled(master) ) then return false end

    return master:GetSyncVar(MARAUTH_DOORS_VAR_OWNABLE, MARAUTH_DOORS_DEFAULT_OWNABLE) == true
end

--- Whether the door takes part in the door system at all: staff made it ownable, or it belongs to a faction or class. Every other door is a plain map door with no keys and no lock prompt.
---@realm shared
---@param door Entity
---@return boolean
function DOORS:IsManaged(door)
    local master = self:GetMaster(door)
    if ( self:IsRoleDoor(master) ) then return true end

    return master:GetSyncVar(MARAUTH_DOORS_VAR_OWNABLE, MARAUTH_DOORS_DEFAULT_OWNABLE) == true or self:IsOwned(master)
end

--- Whether a character owns the door.
---@realm shared
---@param door Entity
---@return boolean
function DOORS:IsOwned(door)
    return self:GetMaster(door):GetSyncVar(MARAUTH_DOORS_VAR_OWNED) == true
end

--- Whether the door is up for sale right now.
---@realm shared
---@param door Entity
---@return boolean
function DOORS:IsBuyable(door)
    return self:IsOwnable(door) and !self:IsOwned(door)
end

--- Returns what the door costs.
---@realm shared
---@param door Entity
---@return number
function DOORS:GetPrice(door)
    return tonumber(self:GetMaster(door):GetSyncVar(MARAUTH_DOORS_VAR_PRICE)) or MARAUTH_DOORS_PRICE
end

--- Formats an amount of the currency doors are bought with.
---@realm shared
---@param amount number
---@return string
function DOORS:FormatPrice(amount)
    return marauth.currency:Format(amount, true, MARAUTH_DOORS_CURRENCY)
end

--- Whether the door is disabled, which stops anyone using it.
---@realm shared
---@param door Entity
---@return boolean
function DOORS:IsDisabled(door)
    return self:GetMaster(door):GetSyncVar(MARAUTH_DOORS_VAR_DISABLED) == true
end

--- Whether the door is hidden, which stops it showing a nameplate.
---@realm shared
---@param door Entity
---@return boolean
function DOORS:IsHidden(door)
    return self:GetMaster(door):GetSyncVar(MARAUTH_DOORS_VAR_HIDDEN) == true
end

--- Whether the door is locked. The server tracks the engine's lock state into a SyncVar, since clients cannot read it.
---@realm shared
---@param door Entity
---@return boolean
function DOORS:IsLocked(door)
    local bLocked = door:GetSyncVar(MARAUTH_DOORS_VAR_LOCKED)
    if ( bLocked != nil ) then return bLocked == true end

    return door:IsLocked()
end

--- Returns the key level a faction or class gives a character on the door: guest for a member, so they can lock it but not hand out keys.
---@realm shared
---@param character table
---@param door Entity
---@return number level
function DOORS:GetRoleAccess(character, door)
    local faction = character:GetFactionTable()
    if ( istable(faction) and table.HasValue(self:GetFactions(door), faction.id) ) then
        return MARAUTH_DOOR_ACCESS_GUEST
    end

    local class = character:GetClassTable()
    if ( istable(class) and table.HasValue(self:GetClasses(door), class.id) ) then
        return MARAUTH_DOOR_ACCESS_GUEST
    end

    return MARAUTH_DOOR_ACCESS_NONE
end

--- Returns the key level a player's active character holds on the door, counting faction and class membership. The server reads its own records; a client reads the levels the server sent for its character.
---@realm shared
---@param client Player
---@param door Entity
---@return number level
function DOORS:GetAccess(client, door)
    if ( !self:IsDoor(door) ) then return MARAUTH_DOOR_ACCESS_NONE end

    local character = client:GetCharacter()
    if ( !istable(character) ) then return MARAUTH_DOOR_ACCESS_NONE end

    local master = self:GetMaster(door)

    return math.max(self:GetKeyLevel(character, master), self:GetRoleAccess(character, master))
end

--- Returns the key level the character was given on a master door.
---@realm shared
---@param character table
---@param master Entity
---@return number level
function DOORS:GetKeyLevel(character, master)
    if ( SERVER ) then
        local record = self.data[master]
        local entry = record and record.access[character:GetID()]

        return entry and entry.level or MARAUTH_DOOR_ACCESS_NONE
    end

    return self.keys[master:EntIndex()] or MARAUTH_DOOR_ACCESS_NONE
end

--- Whether a player has the bypass privilege.
---@realm shared
---@param client Player
---@return boolean
function DOORS:CanBypass(client)
    return client:HasPrivilege(MARAUTH_DOORS_PRIV_BYPASS) == true
end

--- Whether a player may lock and unlock the door. Only doors the system manages have keys; staff with the bypass privilege can still lock any door. Fires `CanPlayerLockDoor(client, door)`: return false to refuse, true to allow it on any door, even a plain map door nobody holds keys to, or nothing to leave it to the keys. Hook it in a shared file, since the client asks the same question to show the lock prompt.
---@realm shared
---@param client Player
---@param door Entity
---@return boolean
function DOORS:CanLock(client, door)
    if ( !self:IsDoor(door) or self:IsDisabled(door) ) then return false end

    local result = hook.Run("CanPlayerLockDoor", client, door)
    if ( result != nil ) then return result == true end

    if ( self:CanBypass(client) ) then return true end

    return self:IsManaged(door) and self:GetAccess(client, door) >= MARAUTH_DOOR_ACCESS_GUEST
end
