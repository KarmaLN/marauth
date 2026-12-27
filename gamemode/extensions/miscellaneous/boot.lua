local ADDON = ADDON

ADDON.name = "Miscellaneous"
ADDON.description = ""
ADDON.author = "KarmaLN"

---@class marauth.factionSelect
--- Decides which factions a player may create a character in. The creator's list and the server's check both read it, so they always agree.
marauth.factionSelect = marauth.factionSelect or {}

local function DisableRecognition()
    if ( !marauth.recognition ) then return end

    marauth.recognition.Knows = function() return true end
end

local DISABLERS = {
    recognition = DisableRecognition,
}

for _, disable in pairs(DISABLERS) do
    disable()
end

-- Apply again if a framework addon loads after this file, or reloads on a Lua refresh and redefines its functions.
hook.Add("OnAddonLoaded", "projectcw.disableFrameworkAddons", function(addon)
    if ( !istable(addon) ) then return end

    local disable = DISABLERS[addon.uniqueID]
    if ( disable ) then
        disable()
    end
end)
