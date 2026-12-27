--- Sends the World Editor what it needs to outline 3D text.
---@realm server

local ADDON = ADDON

--- Gives the World Editor the text and size it works out a text's bounds from.
---@realm server
---@param record table
---@param projection table
function ADDON:MarauthBuilderProjectRecord(record, projection)
    if ( record.class != MARAUTH_WORLD_TEXT_CLASS ) then return end

    local values = record.dupe and record.dupe.DT or {}
    projection.dupe = { DT = { WorldText = values.WorldText, WorldTextSize = values.WorldTextSize } }
end
