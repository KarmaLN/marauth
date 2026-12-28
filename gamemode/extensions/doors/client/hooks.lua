local ADDON = ADDON
local DOORS = marauth.doors

--- Shows the "Open Door" prompt on every kind of door, red with "(Locked)" while it is locked. A disabled door, or one a shared `CanPlayerUseDoor(client, door)` hook refuses, gets no prompt.
---@realm client
---@param entity Entity
---@return string|nil bind
---@return string|nil phrase
---@return Color|nil color
function ADDON:GetEntityUseText(entity)
    if ( !DOORS:IsDoor(entity) ) then return end
    if ( DOORS:IsDisabled(entity) ) then return "+use", nil end
    if ( hook.Run("CanPlayerUseDoor", marauth.client, entity) == false ) then return "+use", nil end

    local bLocked = DOORS:IsLocked(entity)

    return "+use", bLocked and "Open Door (Locked)" or "Open Door", bLocked and MARAUTH_COLOR_DOOR_LOCKED or MARAUTH_COLOR_WHITE
end

--- Adds "ALT + E to Unlock" (or Lock) under the door prompt for anyone holding keys to the door, whatever weapon they have out. Plain map doors, neither ownable nor held by a faction or class, only show it when a `CanPlayerLockDoor` hook allows the player, not to every member of staff who could lock them.
---@realm client
---@param entity Entity
---@return string|nil bind
---@return string|nil phrase
function ADDON:GetEntityUseHint(entity)
    if ( !DOORS:IsDoor(entity) or !DOORS:CanLock(marauth.client, entity) ) then return end
    if ( !DOORS:IsManaged(entity) and hook.Run("CanPlayerLockDoor", marauth.client, entity) != true ) then return end

    local useKey = input.LookupBinding("+use", true)
    if ( !useKey ) then return end

    return "+walk", "+ " .. string.upper(useKey) .. ( DOORS:IsLocked(entity) and " to Unlock" or " to Lock" )
end

--- Gives a door a nameplate with its title and who holds it. Hidden doors and doors with nothing to say get none.
---@realm client
---@param entity Entity
---@return table|nil nameplate
function ADDON:GetEntityNameplate(entity)
    if ( !DOORS:IsDoor(entity) or DOORS:IsHidden(entity) ) then return end

    local name = DOORS:GetDisplayTitle(entity)
    if ( !name ) then return end

    local position = entity:WorldSpaceCenter()
    position.z = position.z + 20

    return {
        name = name,
        subtitle = DOORS:GetStatusText(entity),
        color = MARAUTH_COLOR_WHITE,
        subtitleColor = MARAUTH_COLOR_WHITE_70,
        position = position,
    }
end

--- Drops the open door menu on a Lua refresh, so it is rebuilt from the new panel code.
---@realm client
function ADDON:OnReloaded()
    if ( IsValid(DOORS.menu) ) then DOORS.menu:Remove() end
end
