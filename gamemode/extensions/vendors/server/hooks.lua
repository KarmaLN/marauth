--- Vendor lifecycle: spawning saved vendors on map start and after cleanups, keeping positions after physgun moves, and flushing to disk on shutdown.
---@realm server

local ADDON = ADDON
local VENDOR = marauth.vendor

--- Loads this map's vendors and spawns them once the world exists.
---@realm server
function ADDON:InitPostEntity()
    VENDOR:Load()
    VENDOR:SpawnAll()
end

--- Keeps a map cleanup from deleting the saved vendors it removes.
---@realm server
function ADDON:PreCleanupMap()
    VENDOR.bCleaningUp = true
end

--- Respawns every saved vendor after a map cleanup.
---@realm server
function ADDON:PostCleanupMap()
    VENDOR.bCleaningUp = false
    VENDOR:SpawnAll()
end

--- Writes pending vendor changes before the server stops, without deleting the vendors the shutdown removes.
---@realm server
function ADDON:ShutDown()
    VENDOR.bShuttingDown = true

    if ( VENDOR.bDirty ) then
        VENDOR:SaveNow()
    end
end

--- Saves a vendor's new position after staff move it with the physgun. The World Editor saves its own.
---@realm server
---@param client Player
---@param entity Entity
function ADDON:PhysgunDrop(client, entity)
    if ( !IsValid(entity) or entity:GetClass() != "marauth_vendor" ) then return end

    local physics = entity:GetPhysicsObject()
    if ( IsValid(physics) ) then
        physics:EnableMotion(false)
    end

    local record = VENDOR:GetRecord(entity)
    if ( record and !record.bWorldEditor ) then
        VENDOR:QueueSave()
    end
end

--- Lets only vendor staff pick vendors up with the physgun.
---@realm server
---@param client Player
---@param entity Entity
---@return boolean|nil bAllowed
function ADDON:PhysgunPickup(client, entity)
    if ( !IsValid(entity) or entity:GetClass() != "marauth_vendor" ) then return end
    if ( !VENDOR:CanEdit(client) ) then return false end
end

--- Lets only vendor staff use the toolgun, such as the remover, on vendors.
---@realm server
---@param client Player
---@param trace table
---@return boolean|nil bAllowed
function ADDON:CanTool(client, trace)
    local entity = trace.Entity
    if ( !IsValid(entity) or entity:GetClass() != "marauth_vendor" ) then return end
    if ( !VENDOR:CanEdit(client) ) then return false end
end

--- Lets only vendor staff use context menu properties, such as remove, on vendors.
---@realm server
---@param client Player
---@param property string
---@param entity Entity
---@return boolean|nil bAllowed
function ADDON:CanProperty(client, property, entity)
    if ( !IsValid(entity) or entity:GetClass() != "marauth_vendor" ) then return end
    if ( !VENDOR:CanEdit(client) ) then return false end
end

--- Applies names and looks changed in the World Editor, including by undo, that did not respawn the vendor.
---@realm server
---@param client Player
---@param entry table Committed layout edit.
function ADDON:OnBuilderCommitted(client, entry)
    for _, change in ipairs(entry.patch) do
        local record = change.after
        if ( change.collection != "placements" or !istable(record) or record.class != "marauth_vendor" ) then continue end

        local entity = marauth.builder.entities[change.id]
        if ( IsValid(entity) ) then
            VENDOR:BindPlacement(entity, record)
        end
    end
end

--- Packs a vendor's current goods into what the World Editor is about to copy or save as a prefab. The selection is given edited copies, so the layout itself is untouched.
---@realm server
---@param client Player
---@param action string
---@param selected table List of `{ collection, record }`.
function ADDON:CanPlayerEditBuilderObjects(client, action, selected)
    if ( action != "duplicate" and action != "prefab_save" ) then return end

    for _, item in ipairs(selected) do
        local stored = item.record.class == "marauth_vendor" and VENDOR.stored[item.record.id]
        if ( !stored ) then continue end

        local record = table.Copy(item.record)
        record.dupe = record.dupe or {}
        record.dupe.vendorGoods = VENDOR:SerializeConfig(stored.config)
        item.record = record
    end
end

--- Forgets a disconnecting player's open vendor.
---@realm server
---@param client Player
function ADDON:PlayerDisconnected(client)
    VENDOR.viewers[client] = nil
end
