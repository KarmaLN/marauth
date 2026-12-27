--- Storage prop registry: the type behind every World Editor storage prop, and the models that are ready-made storage containers with their own name, size and access.
---@realm shared

local PROPS = marauth.persistence.storage

--- Prefix of every storage prop binding key. The rest is the map and the prop id.
PROPS.KEY_PREFIX = "storageprop|"

--- Normalises a model path for lookups.
---@param model string
---@return string
local function normaliseModel(model)
    return string.lower(string.Replace(model, "\\", "/"))
end

--- Registers a ready-made storage model. It is offered in the World Editor with this name and grid size, and spawning it from the spawn menu creates a container with these settings. `def` takes the fields of `marauth.storage:RegisterType`: `name` (shown as `[E] Open <name>`), `title` (header above the grid), `width`, `height`, and optionally `access`, `CanAccess(client, record)`, `CanDeposit` and `CanWithdraw`, which apply to spawn menu props only. Access defaults to everyone; a prop is one container everyone at it shares, so use `CanAccess` rather than private access to limit it.
---
--- ```lua
--- marauth.persistence.storage:Add("models/props_junk/wood_crate001a.mdl", {
---     name = "Supply Crate",
---     width = 6,
---     height = 4,
--- })
--- ```
---@realm shared
---@param model string Model path, any case.
---@param def table Storage settings.
function PROPS:Add(model, def)
    if ( !isstring(model) or model == "" or !istable(def) ) then
        marauth.util:PrintWarning("[persistence] Storage Add needs a model path and a table.")
        return
    end

    model = normaliseModel(model)

    local id = "storageprop_" .. util.CRC(model)

    def.name = isstring(def.name) and def.name or "Storage"
    def.title = isstring(def.title) and def.title or string.upper(def.name)
    def.access = def.access or MARAUTH_STORAGE_ACCESS_SHARED_GLOBAL
    def.model = model
    def.bStorageProp = true

    if ( CLIENT and !isfunction(def.nameplate) ) then
        def.nameplate = function()
            return {}
        end
    end

    if ( SERVER and !isfunction(def.Resolve) ) then
        def.Resolve = function(storage, bindingKey, client, callback)
            PROPS:Resolve(bindingKey, callback)
        end
    end

    marauth.storage:RegisterType(id, def)
    self.models[model] = id
end

--- Returns the storage type id a model becomes, or nil.
---@realm shared
---@param model string|nil
---@return string|nil typeID
function PROPS:GetModelType(model)
    if ( !isstring(model) ) then return end

    return self.models[normaliseModel(model)]
end

--- Whether a binding key belongs to a storage prop.
---@realm shared
---@param key any
---@return boolean
function PROPS:IsPropKey(key)
    return isstring(key) and string.StartsWith(key, self.KEY_PREFIX)
end

--- The one storage type every World Editor storage prop uses. Each prop's own name and grid size come from its placement, so the ones here are only the starting point.
marauth.storage:RegisterType(MARAUTH_STORAGE_PROP_TYPE, {
    name = MARAUTH_CONFIG_PERSIST_STORAGE_NAME,
    title = string.upper(MARAUTH_CONFIG_PERSIST_STORAGE_NAME),
    width = MARAUTH_CONFIG_PERSIST_STORAGE_WIDTH,
    height = MARAUTH_CONFIG_PERSIST_STORAGE_HEIGHT,
    access = MARAUTH_STORAGE_ACCESS_SHARED_GLOBAL,
    bStorageProp = true,
    nameplate = CLIENT and function()
        return {}
    end or nil,
    Resolve = SERVER and function(storage, bindingKey, client, callback)
        PROPS:Resolve(bindingKey, callback)
    end or nil,
})
