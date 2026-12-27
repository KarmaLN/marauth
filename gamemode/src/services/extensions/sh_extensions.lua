---@class marauth.extensions
--- Loads `marauth/gamemode/extensions/`, a second framework addons folder for our own addons. It takes the same layouts as `addons/` and loads right after it, before the schema. This file is ours, not upstream's: it lives in its own service folder and wraps `marauth.addon:Include` from outside, so syncing the framework never touches it.
marauth.extensions = marauth.extensions or {}

local ADDONS_PATH = "marauth/gamemode/addons"
local EXTENSIONS_PATH = "marauth/gamemode/extensions"

-- Follows the framework's own addons sweep with the extensions sweep. Boot and every Lua refresh both go through that call, so extensions get hot reloading as well.
local function IncludeWithExtensions(self, path)
    marauth.extensions.baseInclude(self, path)

    if ( path != ADDONS_PATH ) then return end

    marauth.extensions.baseInclude(self, EXTENSIONS_PATH)
    marauth.util:MarkPhase("framework.extensions")
end

--- Wraps `marauth.addon:Include` so the extensions folder loads with the framework addons. Safe to call repeatedly: it only wraps again when a refresh has replaced the function.
---@realm shared
function marauth.extensions:Install()
    if ( marauth.addon.Include == self.include ) then return end

    self.baseInclude = marauth.addon.Include
    self.include = IncludeWithExtensions
    marauth.addon.Include = IncludeWithExtensions
end

marauth.extensions:Install()

-- A refresh that re-runs only `sh_addon.lua` puts the unwrapped function back. This runs before the debounced reload walk.
hook.Add("OnReloaded", "marauth.extensions.install", function()
    marauth.extensions:Install()
end)
