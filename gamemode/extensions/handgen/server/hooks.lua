local ADDON = ADDON

--- Gives the player their model's own c_arms ahead of the framework's faction and class hands, when the model registers any.
---@realm server
---@param client Player The player whose hands are being configured.
---@param hands Entity The player's gmod_hands entity.
---@return boolean|nil bHandled True when this addon set the hands.
function ADDON:PlayerSetHandsModel(client, hands)
    if ( !MARAUTH_CONFIG_PLAYERMODEL_HANDS_BEAT_ROLES ) then return end
    if ( !IsValid(client) or !IsValid(hands) ) then return end

    local info = marauth.playermodelHands:GetRegisteredHands(client)
    if ( !info ) then return end

    marauth.playermodelHands:Apply(client, hands, info)

    return true
end
