local ADDON = ADDON

--- Shows the framework use prompt, `[E] Open <name>`, on storage props, the same prompt doors use.
---@realm client
---@param entity Entity
function ADDON:GetEntityUseText(entity)
    if ( !IsValid(entity) ) then return end

    local key = marauth.storage:GetEntityBindingKey(entity)
    if ( !marauth.persistence.storage:IsPropKey(key) ) then return end

    local typeDef = marauth.storage:GetType(entity:GetNW2String("marauth.storage.type", ""))
    if ( !istable(typeDef) ) then return end

    local name = entity:GetNW2String("marauth.storage.name", "")

    return "+use", "Open " .. ( name != "" and name or typeDef.name or "Storage" ), MARAUTH_COLOR_WHITE
end
