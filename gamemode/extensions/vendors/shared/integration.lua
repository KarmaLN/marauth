--- Registers vendors with the World Editor. Deferred to `OnSchemaLoaded` so the schema's config is applied first; a Lua refresh registers straight away.
---@realm shared

local VENDOR = marauth.vendor

--- Adds vendors to the World Editor's catalogue. The layout owns a placed vendor's name, look and position; its items, prices, stock, funds and access are edited in the vendor editor and saved by this addon. Does nothing on a framework without the World Editor.
local function RegisterEditorType()
    local BUILDER = marauth.builder
    if ( !istable(BUILDER) or !isfunction(BUILDER.RegisterEditorType) ) then return end

    if ( SERVER and isfunction(BUILDER.RegisterAdapter) ) then
        BUILDER:RegisterAdapter("marauth_vendor", {
            fields = { "vendorDescription", "vendorGoods" },
            bPreservePhysics = true,
            PostRestore = function(entity, data, record)
                entity:RebuildBody()
                VENDOR:BindPlacement(entity, record)
            end,
        })
    end

    BUILDER:RegisterEditorType("vendor", {
        label = "Vendor",
        classes = { marauth_vendor = true },
        operations = { resize = false },
        catalogue = {
            { id = "vendor", name = MARAUTH_VENDOR_DEFAULT_NAME, class = "marauth_vendor", model = MARAUTH_VENDOR_DEFAULT_MODEL, adminOnly = true },
        },
        fields = {
            { id = "vendorDescription", label = "Description", type = "string", path = "dupe.vendorDescription", maximum = MARAUTH_VENDOR_DESCRIPTION_MAX, default = "" },
        },
        ApplyValues = function(record, result, values)
            -- The World Editor only respawns an object for a new model when the record has duplicator data.
            result.dupe = result.dupe or {}
        end,
        Validate = function(record, client, action)
            if ( !VENDOR:CanEdit(client) ) then return false, "You don't have permission to edit vendors." end

            if ( action != "delete" and #( record.name or "" ) > MARAUTH_VENDOR_NAME_MAX ) then
                return false, "Vendor names are limited to " .. MARAUTH_VENDOR_NAME_MAX .. " characters."
            end

            return true
        end,
    })
end

RegisterEditorType()
hook.Add("OnSchemaLoaded", "marauth.vendor.editor", RegisterEditorType)
