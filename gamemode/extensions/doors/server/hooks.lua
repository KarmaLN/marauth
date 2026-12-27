local ADDON = ADDON
local DOORS = marauth.doors

--- Locks or unlocks the door in front of the player when they press Use while holding Walk (Alt), whatever weapon they hold. A player without keys gets an ordinary Use.
---@realm server
---@param client Player
---@param key number
function ADDON:KeyPress(client, key)
    if ( key != IN_USE or !client:KeyDown(IN_WALK) ) then return end

    local door = DOORS:GetAimedDoor(client)
    if ( !door or !DOORS:CanLock(client, door) ) then return end

    DOORS:BeginToggleLock(client, door)
end

--- Keeps disabled doors shut to everyone, and keeps Alt + Use from also opening a door the player is locking. Then runs the door hooks: `CanPlayerUseDoor(client, door)` returning false stops the use, and `PlayerUseDoor(client, door)` may return a value to decide it.
---@realm server
---@param client Player
---@param entity Entity
---@return boolean|nil
function ADDON:PlayerUse(client, entity)
    if ( !DOORS:IsDoor(entity) ) then return end
    if ( DOORS:IsDisabled(entity) ) then return false end
    if ( client:KeyDown(IN_WALK) and DOORS:CanLock(client, entity) ) then return false end
    if ( hook.Run("CanPlayerUseDoor", client, entity) == false ) then return false end

    local result = hook.Run("PlayerUseDoor", client, entity)
    if ( result != nil ) then return result end
end

--- Opens the door menu with the team key (F2), for a door the player can buy or holds tenant keys to.
---@realm server
---@param client Player
function ADDON:ShowTeam(client)
    local door = DOORS:GetAimedDoor(client)
    if ( !door or DOORS:IsHidden(door) or DOORS:IsDisabled(door) ) then return end

    if ( !DOORS:CanOpenMenu(client, door) ) then
        if ( DOORS:IsOwnable(door) ) then
            client:Notify("Someone else owns this door.", MARAUTH_TYPE_ALERT)
        end

        return
    end

    DOORS:OpenMenu(client, door)
end

--- Follows lock changes that come from the map, such as a button wired to a door, so prompts never show a stale lock state.
---@realm server
---@param entity Entity
---@param input string
function ADDON:AcceptInput(entity, input)
    if ( !DOORS:IsDoor(entity) ) then return end

    input = string.lower(input)
    if ( input != "lock" and input != "unlock" ) then return end

    timer.Simple(0, function()
        if ( IsValid(entity) and entity:GetSyncVar(MARAUTH_DOORS_VAR_LOCKED) != entity:IsLocked() ) then
            entity:SetSyncVar(MARAUTH_DOORS_VAR_LOCKED, entity:IsLocked())
        end
    end)
end

---@realm server
function ADDON:InitPostEntity()
    DOORS:Setup()
    DOORS:RestoreLocks()
end

--- Map cleanup recreates every door, so ownership goes with them and the settings are applied again.
---@realm server
function ADDON:PostCleanupMap()
    DOORS.data = {}

    net.Start("marauth.doors.keys")
        net.WriteTable({})
    net.Broadcast()

    DOORS:Setup()
    DOORS:RestoreLocks()
end

--- Forgets who owned a door that was destroyed.
---@realm server
---@param entity Entity
function ADDON:EntityRemoved(entity)
    DOORS.data[entity] = nil
end

--- Applies the settings again after a Lua refresh, once the schema's config has been applied over this addon's defaults.
---@realm server
function ADDON:OnReloaded()
    if ( DOORS.bReady ) then DOORS:Setup() end
end

--- Sends a player the keys their character holds, so their prompts and nameplates know what they may do.
---@realm server
---@param client Player
---@param character table
function ADDON:OnCharacterLoaded(client, character)
    DOORS:SendKeys(client, character)
end

--- Releases the doors of a character that is switched away from.
---@realm server
---@param client Player
---@param character table
function ADDON:PreCharacterUnloaded(client, character)
    DOORS:ReleaseCharacter(character:GetID())
end

--- Releases the doors of a character whose player leaves.
---@realm server
---@param client Player
function ADDON:PlayerDisconnected(client)
    DOORS.pendingParent[client] = nil
    DOORS.nextRequest[client] = nil

    local character = client:GetCharacter()
    if ( istable(character) ) then
        DOORS:ReleaseCharacter(character:GetID())
    end
end
