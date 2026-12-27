--- Whether a player may create a character in a faction. Locked factions stay locked here even while `MARAUTH_CONFIG_WHITELIST_ENABLED` is off, so a staff faction never opens to everyone by accident.
---@realm shared
---@param client Player
---@param faction table|nil Faction definition.
---@return boolean bAllowed
function marauth.factionSelect:CanCreate(client, faction)
    if ( !IsValid(client) or !istable(faction) ) then return false end
    if ( faction.bCreatable == false ) then return false end
    if ( marauth.blacklist:Is(client, MARAUTH_BLACKLIST_SCOPE_FACTION, faction.id) ) then return false end

    return marauth.usergroup:CanUseRole(client, "faction", faction)
end

--- Returns every faction a player may create a character in, in registration order.
---@realm shared
---@param client Player
---@return table factions
function marauth.factionSelect:GetAvailable(client)
    local results = {}
    local factions = marauth.faction:GetAll()

    for i = 1, #factions do
        if ( self:CanCreate(client, factions[i]) ) then
            results[#results + 1] = factions[i]
        end
    end

    return results
end
