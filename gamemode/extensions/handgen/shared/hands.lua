local DEFAULT_HANDS_MODEL = "models/weapons/c_arms_citizen.mdl"
local DEFAULT_HANDS_BODY = "100000000"

--- Returns the c_arms registered for the player's current model, or nil when the model only has the generic citizen fallback.
---@realm shared
---@param client Player The player whose model is checked.
---@return table|nil info The `{ model, skin, body, matchBodySkin }` table from player_manager.
function marauth.playermodelHands:GetRegisteredHands(client)
    if ( !IsValid(client) ) then return end

    local modelName = player_manager.TranslateToPlayerModelName(client:GetModel())
    local info = player_manager.TranslatePlayerHands(modelName)
    if ( !istable(info) or !isstring(info.model) or info.model == "" ) then return end
    if ( info.model == DEFAULT_HANDS_MODEL and info.body == DEFAULT_HANDS_BODY ) then return end

    return info
end

--- Returns whether a hands model is the generic citizen fallback.
---@realm shared
---@param model string The hands model path.
---@return boolean bDefault
function marauth.playermodelHands:IsDefaultHandsModel(model)
    return string.lower(model or "") == DEFAULT_HANDS_MODEL
end
