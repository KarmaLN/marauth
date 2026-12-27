--- Registers the world text privilege into the usergroup layer.
---@realm shared

marauth.usergroup:RegisterPrivilege(MARAUTH_PRIV_WORLD_TEXT, {
    name = "Edit 3D Text",
    category = MARAUTH_PRIV_CATEGORY_WORLD,
    description = "Place 3D text in the world with /textadd and remove it with /textremove.",
})
