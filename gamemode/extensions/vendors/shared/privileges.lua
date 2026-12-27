--- Registers the vendor editing privilege into the usergroup layer.
---@realm shared

marauth.usergroup:RegisterPrivilege(MARAUTH_PRIV_VENDOR_EDIT, {
    name = "Edit Vendors",
    category = MARAUTH_PRIV_CATEGORY_WORLD,
    description = "Place vendors from the spawnmenu, change their look, stock, prices, funds and access, and delete them.",
})
