--- World text lifecycle: loading the map's texts, sending them to players as they arrive and flushing to disk on shutdown.
---@realm server

local ADDON = ADDON
local WORLD_TEXT = marauth.worldText

--- Loads this map's texts on first load, and resends them to everyone after a hot reload.
---@realm server
function ADDON:OnLoaded()
    if ( !WORLD_TEXT.bLoaded ) then
        WORLD_TEXT:Load()
    end

    if ( player.GetCount() > 0 ) then
        WORLD_TEXT:SendAll()
    end
end

--- Sends every text to a newly ready client.
---@realm server
---@param client Player
function ADDON:PlayerReady(client)
    if ( !IsValid(client) ) then return end

    WORLD_TEXT:SendAll(client)
end

--- Gives the World Editor the text and size it works out a text's bounds from.
---@realm server
---@param record table
---@param projection table
function ADDON:MarauthBuilderProjectRecord(record, projection)
    if ( record.class != MARAUTH_WORLD_TEXT_CLASS ) then return end

    local values = record.dupe and record.dupe.DT or {}
    projection.dupe = { DT = { WorldText = values.WorldText, WorldTextSize = values.WorldTextSize } }
end

--- Writes pending changes before the server stops.
---@realm server
function ADDON:ShutDown()
    if ( WORLD_TEXT.bDirty ) then
        WORLD_TEXT:SaveNow()
    end
end
