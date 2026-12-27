--- `/clearitems [radius]`: deletes dropped items for good, all of them on the map or those within a radius of you.
---@realm shared

marauth.command:Add("clearitems", {
    displayName = "Clear Dropped Items",
    description = "Delete dropped items for good: every one on the map, or only those within a radius of you.",
    category = "Administration",
    privilege = MARAUTH_PRIV_ITEM_PERSIST_CLEAR,
    arguments = {
        { name = "radius", type = MARAUTH_TYPE.number, min = 0, max = 100000, optional = true },
    },
    OnRun = function(def, client, radius)
        local origin = ( IsValid(client) and tonumber(radius) and tonumber(radius) > 0 ) and client:GetPos() or nil
        local count = marauth.persistence.items:Clear(origin, tonumber(radius))

        return "Cleared " .. count .. " dropped item(s)" .. ( origin and ( " within " .. math.floor(radius) .. " units" ) or "" ) .. "."
    end,
})
