local ADDON = ADDON

--- Supplies the Use prompt text for vendors.
---@realm client
---@param entity Entity Entity the player is looking at.
---@return string|nil key Use-key hint, or nil to skip.
---@return string|nil text Prompt shown beside the key.
function ADDON:GetEntityUseText(entity)
    if ( !IsValid(entity) or entity:GetClass() != "marauth_vendor" ) then return end

    return "+use", "Trade with " .. entity:GetVendorName()
end

--- Follows the World Editor's selection with the vendor button.
---@realm client
function ADDON:MarauthBuilderEditorSelectionChanged()
    marauth.vendor:UpdatePlacementButton()
end

--- A vendor that was just placed is selected before its record arrives, so the button is checked again when the layout updates.
---@realm client
function ADDON:OnBuilderSessionUpdated()
    marauth.vendor:UpdatePlacementButton()
end
