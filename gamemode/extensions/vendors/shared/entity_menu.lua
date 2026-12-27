--- Adds "Edit vendor" to the Use menu while the walk key is held, so staff can open the editor with Alt + E without taking plain Use away from the shop.
---@realm shared

if ( !marauth.entityMenu ) then return end

marauth.entityMenu:RegisterAction("vendor.edit", {
    Label = "Edit vendor",
    description = "Change this vendor's look, items, prices, stock, funds and who may trade with it.",
    order = 10,
    modifier = IN_WALK,
    Supports = function(client, target)
        return IsValid(target) and target:GetClass() == "marauth_vendor"
    end,
    CanRun = function(client, target)
        return marauth.vendor:CanEdit(client)
    end,
    OnRun = function(client, target)
        marauth.vendor:Open(client, target, true)
    end,
})
