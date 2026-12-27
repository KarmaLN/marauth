local ADDON = ADDON

---@realm server
function ADDON:InitPostEntity()
    local PERSIST = marauth.persistence

    PERSIST:CheckOldAddons()
    PERSIST.bMapReady = true
    PERSIST:TryStart()
end

---@realm server
function ADDON:OnDatabaseTablesReady()
    local PERSIST = marauth.persistence

    PERSIST.bDatabaseReady = true
    PERSIST:TryStart()
end

---@realm server
function ADDON:PreCleanupMap()
    marauth.persistence:OnPreCleanup()
end

---@realm server
function ADDON:PostCleanupMap()
    marauth.persistence:OnPostCleanup()
end

---@realm server
function ADDON:ShutDown()
    marauth.persistence:OnShutDown()
end

--- Turns storage models spawned from the spawn menu into storage props.
---@realm server
function ADDON:PlayerSpawnedProp(client, model, entity)
    marauth.persistence.storage:OnSpawned(client, entity)
end

--- Notes when the saved containers are in memory, so storage props can open them.
---@realm server
function ADDON:OnStorageRecordsLoaded()
    local STORAGE = marauth.persistence.storage

    STORAGE.bRecordsLoaded = true
    STORAGE:EnsureRecords()
end

--- Tracks which storage prop each container belongs to.
---@realm server
function ADDON:OnStorageBindingAttached(bindingKey, record)
    marauth.persistence.storage:OnRecordAttached(bindingKey, record)
end

--- Follows a World Editor edit to storage props: new names and sizes, and deletions.
---@realm server
function ADDON:OnBuilderCommitted(client, entry)
    marauth.persistence.storage:OnLayoutCommitted(client, entry)
end

--- Follows staff deleting a storage prop's container.
---@realm server
function ADDON:OnStorageRecordDeleted(recordID)
    marauth.persistence.storage:OnRecordDeleted(recordID)
end

--- Saves soon after a new drop appears, and takes its expiry off when items stay until picked up.
---@realm server
function ADDON:OnItemDropped(owner, definition, count, extras, entity)
    local ITEMS = marauth.persistence.items

    ITEMS:KeepForever(entity)
    ITEMS:QueueSave()
end

---@realm server
function ADDON:OnItemPickedUp()
    marauth.persistence.items:QueueSave()
end

--- Forgets a removed storage prop, or saves soon after a drop is removed (expiry, remover tool, /clearitems).
---@realm server
function ADDON:EntityRemoved(entity)
    if ( entity.marauthStoragePropID ) then
        marauth.persistence.storage:OnRemoved(entity)
    elseif ( entity:GetClass() == "marauth_base_item" ) then
        marauth.persistence.items:QueueSave()
    end
end

--- Notes a moved storage prop or item so the next save records where it is now.
---@param entity Entity
local function noteMoved(entity)
    if ( !IsValid(entity) ) then return end

    if ( entity.marauthStoragePropID ) then
        marauth.persistence.storage:MarkDirty()
    elseif ( entity:GetClass() == "marauth_base_item" ) then
        marauth.persistence.items:QueueSave()
    end
end

---@realm server
function ADDON:PhysgunDrop(client, entity)
    noteMoved(entity)
end

---@realm server
function ADDON:PlayerFrozeObject(client, entity)
    noteMoved(entity)
end

---@realm server
function ADDON:PlayerUnfrozeObject(client, entity)
    noteMoved(entity)
end
