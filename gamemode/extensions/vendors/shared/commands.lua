--- Staff entry point into the vendor editor, for servers where the context menu is unavailable.
---@realm shared

marauth.command:Add("vendoredit", {
    displayName = "Edit Vendor",
    description = "Open the editor for the vendor you are looking at.",
    category    = "Admin",
    privilege   = MARAUTH_PRIV_VENDOR_EDIT,
    bAllowConsole = false,
    OnRun = function(definition, caller)
        local entity = caller:GetEyeTrace().Entity

        if ( !IsValid(entity) or entity:GetClass() != "marauth_vendor" ) then return "You are not looking at a vendor." end
        if ( caller:GetPos():DistToSqr(entity:GetPos()) > MARAUTH_VENDOR_EDIT_RANGE * MARAUTH_VENDOR_EDIT_RANGE ) then return "That vendor is too far away." end

        marauth.vendor:Open(caller, entity, true)
    end,
})
