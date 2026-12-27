--- Registers storage props with the World Editor. Deferred to `OnSchemaLoaded` so the schema's config and storage models are applied first; a Lua refresh registers straight away.
---@realm shared

local PROPS = marauth.persistence.storage

--- Builds one catalogue entry.
---@param id string
---@param name string
---@param model string
---@param width number
---@param height number
---@return table entry
local function CatalogueEntry(id, name, model, width, height)
    return {
        id = id,
        name = name,
        class = MARAUTH_STORAGE_PROP_CLASS,
        model = model,
        record = {
            frozen = true,
            appearance = { skin = 0, scale = 1 },
            config = { width = width, height = height },
        },
    }
end

--- Lists what the World Editor offers: a plain storage prop, then every model registered with `marauth.persistence.storage:Add`.
---@return table[] catalogue
local function BuildCatalogue()
    local catalogue = {
        CatalogueEntry("storage", "Storage Prop", MARAUTH_CONFIG_PERSIST_STORAGE_MODEL, MARAUTH_CONFIG_PERSIST_STORAGE_WIDTH, MARAUTH_CONFIG_PERSIST_STORAGE_HEIGHT),
    }

    for model, typeID in SortedPairs(PROPS.models) do
        local typeDef = marauth.storage:GetType(typeID)
        if ( !typeDef ) then continue end

        local width = math.Clamp(math.floor(typeDef.width), 1, MARAUTH_CONFIG_PERSIST_STORAGE_MAX_WIDTH)
        local height = math.Clamp(math.floor(typeDef.height), 1, MARAUTH_CONFIG_PERSIST_STORAGE_MAX_HEIGHT)

        catalogue[#catalogue + 1] = CatalogueEntry(typeID, "Storage: " .. typeDef.name, model, width, height)
    end

    return catalogue
end

--- Adds storage props to the World Editor's catalogue. The layout owns a placed prop's model, position, name and grid size; its contents live in the framework's storage. Does nothing on a framework without the World Editor.
local function RegisterEditorType()
    local BUILDER = marauth.builder
    if ( !istable(BUILDER) or !isfunction(BUILDER.RegisterEditorType) ) then return end

    if ( SERVER and isfunction(BUILDER.RegisterAdapter) ) then
        BUILDER:RegisterAdapter(MARAUTH_STORAGE_PROP_CLASS, {
            bPreservePhysics = true,
            PostRestore = function(entity, data, record)
                PROPS:BindPlacement(entity, record)
            end,
        })
    end

    BUILDER:RegisterEditorType("storage_prop", {
        label = "Storage Prop",
        classes = { [MARAUTH_STORAGE_PROP_CLASS] = true },
        catalogue = BuildCatalogue,
        fields = {
            { id = "storageWidth", label = "Slots across", type = "number", path = "config.width", category = "Storage", minimum = 1, maximum = MARAUTH_CONFIG_PERSIST_STORAGE_MAX_WIDTH, integer = true, default = MARAUTH_CONFIG_PERSIST_STORAGE_WIDTH },
            { id = "storageHeight", label = "Slots down", type = "number", path = "config.height", category = "Storage", minimum = 1, maximum = MARAUTH_CONFIG_PERSIST_STORAGE_MAX_HEIGHT, integer = true, default = MARAUTH_CONFIG_PERSIST_STORAGE_HEIGHT },
        },
        ApplyValues = function(record, result, values)
            -- The World Editor only respawns an object for a new model when the record has duplicator data.
            result.dupe = result.dupe or {}
        end,
        Validate = function(record, client, action, values, previous)
            if ( !client:HasPrivilege(MARAUTH_PRIV_STORAGE_PROPS_PLACE) ) then
                return false, "You don't have permission to edit storage props."
            end

            if ( SERVER and action != "delete" and previous ) then
                return PROPS:CanResize(record)
            end

            return true
        end,
    })
end

RegisterEditorType()
hook.Add("OnSchemaLoaded", "marauth.persistence.editor", RegisterEditorType)
