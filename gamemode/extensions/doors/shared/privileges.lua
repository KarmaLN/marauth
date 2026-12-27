--- Registers the door privileges into the usergroup layer.
---@realm shared

marauth.usergroup:RegisterPrivilege(MARAUTH_DOORS_PRIV_MANAGE, {
    name = "Manage Doors",
    description = "Set door titles, prices, factions, classes and parents, and mark doors ownable, unownable, disabled or hidden.",
    category = MARAUTH_PRIV_CATEGORY_WORLD,
    minAccess = "admin",
})

marauth.usergroup:RegisterPrivilege(MARAUTH_DOORS_PRIV_BYPASS, {
    name = "Lock Any Door",
    description = "Lock and unlock any door with Alt + Use without holding its keys.",
    category = MARAUTH_PRIV_CATEGORY_WORLD,
    minAccess = "superadmin",
})
