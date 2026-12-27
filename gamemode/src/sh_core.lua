--- Core loader. Loads every addon in this schema's `gamemode/core/` folder through the framework's own addon loader. Copy this one file into any Marauth schema's `gamemode/src/` along with the `core/` folder; nothing in it names a schema. Each core addon's settings are overridden from the schema's `src/config/` files, never inside `core/`.
---@realm shared

local CORE_FOLDER = "/gamemode/core"

local bLoadingCore = false
local bCoreChanged = false

-- Notes whether a core addon actually (re)loaded during the walk, so a refresh that touched nothing in core leaves the config alone.
hook.Add("OnAddonLoaded", "marauth.coreLoader.changed", function()
    if ( bLoadingCore ) then
        bCoreChanged = true
    end
end)

-- Walks `gamemode/core/`. `ADDON` is cleared around the walk so each core addon starts from a fresh table.
local function LoadCore()
    local active = ( SCHEMA and SCHEMA.folder ) or engine.ActiveGamemode()
    local outer = ADDON
    ADDON = nil

    bLoadingCore = true
    bCoreChanged = false
    marauth.addon:Include(active .. CORE_FOLDER)
    bLoadingCore = false

    ADDON = outer

    return bCoreChanged, active
end

-- Cold boot: load now. The schema's `src/` runs before `gamemode/addons/`, so core is ready before any addon that builds on it.
if ( !marauth.util:IsReloadPass() ) then
    LoadCore()
end

-- Lua refresh: this file is skipped when it hasn't changed, so walk the core folder again once the schema has reloaded. A core addon that reloaded has just reset its settings to the core defaults, so the schema's config is applied again on top.
hook.Add("OnSchemaLoaded", "marauth.coreLoader.reload", function()
    if ( !marauth.util:IsReloadPass() ) then return end

    local bChanged, active = LoadCore()
    if ( bChanged ) then
        marauth.schema:LoadConfig(active)
    end
end)
