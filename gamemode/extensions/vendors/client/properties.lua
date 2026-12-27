--- Adds "Edit Vendor" to the context menu (hold C and right-click a vendor), as the Helix vendor does.
---@realm client

properties.Add("marauth_vendor_edit", {
    MenuLabel = "Edit Vendor",
    Order = 999,
    MenuIcon = "icon16/user_edit.png",
    Filter = function(self, entity, client)
        return IsValid(entity) and entity:GetClass() == "marauth_vendor" and marauth.vendor:CanEdit(client)
    end,
    Action = function(self, entity)
        marauth.vendor:RequestEdit(entity)
    end,
})
