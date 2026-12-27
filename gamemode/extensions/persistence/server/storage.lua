--- Storage module, server side: finding each storage prop's container again, sizing it, and placing, saving and respawning the props made from the spawn menu. World Editor props are saved and spawned by the World Editor.
---@realm server

local PERSIST = marauth.persistence
local PROPS = PERSIST.storage

-- Callers waiting for a container that is being loaded or created, keyed by binding key.
local pending = {}

-- Containers being deleted, keyed by record id. The database answers later, and until then the record still looks alive.
local deleting = {}

if ( next(marauth.storage.records) != nil ) then
    PROPS.bRecordsLoaded = true
end

--- Returns the per-map JSON path the props are saved to.
---@return string path
function PROPS:GetDataPath()
    return marauth.util:BuildDataPath("storage_props", { scope = "map" })
end

--- Returns the binding key of a prop id on the current map.
---@param id number
---@return string key
function PROPS:GetKey(id)
    return self.KEY_PREFIX .. game.GetMap() .. "|" .. id
end

--- Version of the in-memory saved table. A Lua refresh that changes the format reloads the file instead of keeping a table in the old shape.
local SAVE_VERSION = 2

--- Reads the saved props once per map; later calls return the cached table. Props are kept by numeric id in memory. The file stores them as a list, and older files keyed by id are read too: GMod's JSON reader turns keys like `"3"` into numbers, so every id is normalised with `tonumber`.
---@return table saved `{ nextID, props = { [id] = entry } }`
function PROPS:EnsureLoaded()
    if ( istable(self.saved) and self.savedMap == game.GetMap() and self.savedVersion == SAVE_VERSION ) then return self.saved end

    local data = PERSIST:ReadSave(self:GetDataPath())
    local props = {}
    local highest = 0

    for key, entry in pairs(istable(data.props) and data.props or {}) do
        if ( !istable(entry) ) then continue end

        local id = tonumber(entry.id) or tonumber(key)
        if ( !id or !isstring(entry.model) ) then continue end

        entry.id = id
        props[id] = entry
        highest = math.max(highest, id)
    end

    self.saved = {
        nextID = math.max(tonumber(data.nextID) or 1, highest + 1),
        props = props,
    }
    self.savedMap = game.GetMap()
    self.savedVersion = SAVE_VERSION

    return self.saved
end

--- Copies the live position, angles and freeze state of every storage prop into the saved table and writes it as a list.
function PROPS:Save()
    local saved = self:EnsureLoaded()

    for id, entity in pairs(self.entities) do
        local entry = saved.props[id]
        if ( !entry or !IsValid(entity) ) then continue end

        local pos, ang = entity:GetPos(), entity:GetAngles()
        local physics = entity:GetPhysicsObject()

        entry.pos = { pos.x, pos.y, pos.z }
        entry.ang = { ang.p, ang.y, ang.r }
        entry.skin = entity:GetSkin()
        entry.frozen = !IsValid(physics) or !physics:IsMotionEnabled()
    end

    local list = {}
    for _, entry in SortedPairs(saved.props) do
        list[#list + 1] = entry
    end

    if ( !marauth.util:WriteJSON(self:GetDataPath(), { nextID = saved.nextID, props = list }) ) then
        marauth.util:PrintWarning("[persistence] Could not write " .. self:GetDataPath())
    end

    self.bDirty = false
end

--- Marks the saved positions as stale so the autosave writes them.
function PROPS:MarkDirty()
    self.bDirty = true
end

--- Makes an entity a storage prop with a given id and binds it to its container key.
---@param entity Entity
---@param id number
---@param typeID string
function PROPS:Track(entity, id, typeID)
    entity.marauthStoragePropID = id
    self.entities[id] = entity

    marauth.storage:BindEntityToKey(entity, self:GetKey(id), typeID)
end

--- Returns the saved container record of a binding key, if one exists, preferring the one the framework already has attached.
---@param bindingKey string
---@return table|nil record
function PROPS:FindRecord(bindingKey)
    local attachedID = marauth.storage.bindingRecord[bindingKey]
    local attached = attachedID and marauth.storage:GetRecord(attachedID)
    if ( attached and !deleting[attachedID] ) then return attached end

    for id, record in pairs(marauth.storage.records) do
        if ( record:GetData().bindingKey == bindingKey and !deleting[id] ) then return record end
    end
end

--- Returns the slots an inventory's items reach across and down, which is the smallest grid that still shows all of them.
---@param inventory table
---@return number width
---@return number height
local function GetUsedSize(inventory)
    local width, height = 0, 0

    for rowID, entry in pairs(inventory.items) do
        width = math.max(width, entry.x + inventory:GetItemWidth(rowID) - 1)
        height = math.max(height, entry.y + inventory:GetItemHeight(rowID) - 1)
    end

    return width, height
end

--- Gives a World Editor storage prop's container the name and grid size of its placement. The grid never becomes smaller than the items inside need.
---@param bindingKey string
---@param record table
---@param inventory table
function PROPS:ApplyPlacement(bindingKey, record, inventory)
    local placed = self.placed[bindingKey]
    if ( !placed ) then return end

    local usedWidth, usedHeight = GetUsedSize(inventory)
    local width, height = math.max(placed.width, usedWidth), math.max(placed.height, usedHeight)

    if ( inventory:GetWidth() != width or inventory:GetHeight() != height ) then
        inventory.width = width
        inventory.height = height
        inventory:InventoryChanged()
    end

    local title = string.upper(placed.name)
    if ( record.data.title != title ) then
        record.data.title = title
        marauth.storage:SaveRecord(record)
    end
end

--- `Resolve` for storage prop types: finds the prop's container saved before the restart, or creates one the first time. The container is attached only once its contents are loaded, so two players opening it at once share one copy. Refuses while the saved containers are still loading, so a fast player cannot open an empty duplicate.
---@param bindingKey string
---@param callback function function(record|nil, refusal|nil)
function PROPS:Resolve(bindingKey, callback)
    if ( !self.bRecordsLoaded ) then
        callback(nil, "This storage is still loading. Try again in a moment.")
        return
    end

    if ( pending[bindingKey] ) then
        table.insert(pending[bindingKey], callback)
        return
    end

    local binding = marauth.storage:GetBinding(bindingKey)
    if ( !binding ) then
        callback(nil)
        return
    end

    pending[bindingKey] = { callback }

    local function Finish(record, refusal)
        local waiting = pending[bindingKey]
        pending[bindingKey] = nil

        -- The prop was deleted while its container was loading.
        if ( record and !marauth.storage:GetBinding(bindingKey) ) then
            record = nil
        end

        if ( record ) then
            marauth.storage:AttachRecordToBinding(record, bindingKey)
        end

        for _, waitingCallback in ipairs(waiting) do
            waitingCallback(record, refusal)
        end
    end

    local function LoadContents(record)
        marauth.storage:LoadInventoryForRecord(record, function(bSuccess, inventory)
            if ( !bSuccess or !istable(inventory) ) then
                Finish(nil, "This storage could not be loaded.")
                return
            end

            self:ApplyPlacement(bindingKey, record, inventory)
            Finish(record)
        end)
    end

    local record = self:FindRecord(bindingKey)
    if ( record ) then
        LoadContents(record)
        return
    end

    marauth.storage:CreateRecord(binding.type, 0, { bindingKey = bindingKey }, function(bSuccess, created)
        if ( !bSuccess or !istable(created) ) then
            Finish(nil, "This storage could not be created.")
            return
        end

        LoadContents(created)
    end)
end

--- Binds a storage prop the World Editor spawned or changed to its container, and applies the name, grid size and model scale authored there. A copy or prefab has a placement id of its own, so it gets an empty container of its own.
---@param entity Entity
---@param placement table World Editor layout record.
function PROPS:BindPlacement(entity, placement)
    local key = self:GetKey(placement.id)
    local config = placement.config or {}
    local name = string.Trim(placement.name or "")

    if ( name == "" ) then
        name = MARAUTH_CONFIG_PERSIST_STORAGE_NAME
    end

    self.placed[key] = {
        id = placement.id,
        entity = entity,
        name = name,
        width = math.Clamp(math.floor(tonumber(config.width) or MARAUTH_CONFIG_PERSIST_STORAGE_WIDTH), 1, MARAUTH_CONFIG_PERSIST_STORAGE_MAX_WIDTH),
        height = math.Clamp(math.floor(tonumber(config.height) or MARAUTH_CONFIG_PERSIST_STORAGE_HEIGHT), 1, MARAUTH_CONFIG_PERSIST_STORAGE_MAX_HEIGHT),
    }

    entity:UpdateBodyScale(placement.frozen != false)
    entity:SetNW2String("marauth.storage.name", name)
    marauth.storage:BindEntityToKey(entity, key, MARAUTH_STORAGE_PROP_TYPE)

    self:Resolve(key, function() end)
end

--- Refuses a World Editor edit that would make a container too small for the items inside it.
---@param placement table Proposed layout record.
---@return boolean bAllowed
---@return string|nil reason
function PROPS:CanResize(placement)
    local record = self:FindRecord(self:GetKey(placement.id))
    if ( !record ) then return true end

    local inventory = marauth.inventory:Get(record:GetInvID())
    if ( !inventory ) then return true end

    local config = placement.config or {}
    local width = tonumber(config.width) or MARAUTH_CONFIG_PERSIST_STORAGE_WIDTH
    local height = tonumber(config.height) or MARAUTH_CONFIG_PERSIST_STORAGE_HEIGHT
    if ( width >= inventory:GetWidth() and height >= inventory:GetHeight() ) then return true end

    if ( inventory.bAtomicExchange ) then
        return false, "Items are being moved in this storage. Try again in a moment."
    end

    local usedWidth, usedHeight = GetUsedSize(inventory)
    if ( width < usedWidth or height < usedHeight ) then
        return false, "The items inside need at least " .. usedWidth .. " by " .. usedHeight .. " slots. Move or take them out first."
    end

    return true
end

--- Closes a container for everyone who has it open, except staff viewing it through `/storageadmin`. A container with no prop has no range to check, so they could keep using it from anywhere.
---@param recordID number
local function CloseViewers(recordID)
    for _, viewer in player.Iterator() do
        local session = marauth.storage.sessions[viewer:SteamID64()]
        if ( session and session.recordID == recordID and !session.admin ) then
            marauth.storage:Close(viewer)
        end
    end
end

--- Closes the container of a World Editor storage prop that left the map without being replaced, such as when its layer is turned off.
---@param entity Entity
function PROPS:OnPlacedRemoved(entity)
    local key = marauth.storage:GetEntityBindingKey(entity)
    if ( !key or PERSIST.bShuttingDown ) then return end

    timer.Simple(0, function()
        local placed = self.placed[key]
        local recordID = marauth.storage.bindingRecord[key]

        if ( recordID and placed and !IsValid(placed.entity) ) then
            CloseViewers(recordID)
        end
    end)
end

--- Lets go of the container of a storage prop that was deleted for good. An empty container is deleted; one with items is kept, unattached, so an undo finds it again and staff can recover it with `/storageadmin`.
---@param key string Binding key of the prop.
---@param label string What to call the prop in the console.
---@param client? Player Who to tell when items were left inside.
function PROPS:ReleaseContainer(key, label, client)
    local record = self:FindRecord(key)

    marauth.storage:DetachRecordFromBinding(key)
    marauth.storage.bindings[key] = nil

    if ( !record ) then return end

    local recordID = record:GetID()

    CloseViewers(recordID)

    marauth.storage:LoadInventoryForRecord(record, function(bSuccess, inventory)
        -- An undo may have put the prop back while the contents were loading.
        if ( !bSuccess or !istable(inventory) or marauth.storage:GetBinding(key) ) then return end

        if ( next(inventory.items) == nil and !inventory.bAtomicExchange ) then
            deleting[recordID] = true

            marauth.storage:DeleteRecord(record, function()
                deleting[recordID] = nil
            end)

            return
        end

        marauth.util:PrintWarning("[persistence] " .. label .. " was removed with items inside. Its container is kept as storage record #" .. recordID .. "; open it with /storageadmin.")

        if ( IsValid(client) ) then
            client:Notify("That storage still had items inside. They are kept as storage record #" .. recordID .. " in /storageadmin.", MARAUTH_TYPE_ALERT)
        end
    end)
end

--- Follows a World Editor edit: applies names, sizes and scales changed without a respawn, and lets go of the containers of deleted storage props.
---@param client Player
---@param entry table Committed layout edit.
function PROPS:OnLayoutCommitted(client, entry)
    for _, change in ipairs(entry.patch) do
        if ( change.collection != "placements" ) then continue end

        local before, after = change.before, change.after

        if ( istable(after) and after.class == MARAUTH_STORAGE_PROP_CLASS ) then
            local entity = marauth.builder.entities[change.id]
            if ( IsValid(entity) and entity:GetClass() == MARAUTH_STORAGE_PROP_CLASS ) then
                self:BindPlacement(entity, after)
            end
        elseif ( after == false and istable(before) and before.class == MARAUTH_STORAGE_PROP_CLASS ) then
            local key = self:GetKey(change.id)

            self.placed[key] = nil
            self:ReleaseContainer(key, "Storage prop \"" .. tostring(before.name) .. "\"", client)
        end
    end
end

--- Spawns every saved storage prop that is not in the world yet.
function PROPS:SpawnSaved()
    local saved = self:EnsureLoaded()
    local count = 0

    for id, entry in pairs(saved.props) do
        if ( IsValid(self.entities[id]) ) then continue end

        local typeID = self:GetModelType(entry.model) or entry.type
        if ( !isstring(typeID) or !marauth.storage:GetType(typeID) ) then
            marauth.util:PrintWarning("[persistence] Prop #" .. id .. " (" .. tostring(entry.model) .. ") has no storage type any more; skipped.")
            continue
        end

        local pos, ang = entry.pos or {}, entry.ang or {}
        local entity = ents.Create("prop_physics")
        if ( !IsValid(entity) ) then continue end

        entity:SetModel(entry.model)
        entity:SetPos(Vector(pos[1] or 0, pos[2] or 0, pos[3] or 0))
        entity:SetAngles(Angle(ang[1] or 0, ang[2] or 0, ang[3] or 0))
        entity:SetSkin(tonumber(entry.skin) or 0)
        entity:Spawn()

        local physics = entity:GetPhysicsObject()
        if ( IsValid(physics) and ( MARAUTH_CONFIG_PERSIST_FREEZE_STORAGE or entry.frozen ) ) then
            physics:EnableMotion(false)
        end

        self:Track(entity, id, typeID)
        count = count + 1
    end

    if ( count > 0 ) then
        marauth.util:Print("[persistence] Respawned " .. count .. " storage prop(s).")
    end

    self:EnsureRecords()
end

--- Turns a freshly spawned prop into a storage prop when its model is registered and the spawner may place them.
---@param client Player
---@param entity Entity
function PROPS:OnSpawned(client, entity)
    if ( !MARAUTH_CONFIG_PERSIST_SPAWNMENU_STORAGE or !IsValid(entity) or entity.marauthStoragePropID ) then return end

    -- In Build Mode the World Editor saves the prop itself, so making it a storage prop too would bring it back twice.
    if ( IsValid(client) and marauth.builder and marauth.builder:IsBuilding(client) ) then return end

    local typeID = self:GetModelType(entity:GetModel())
    if ( !typeID or !marauth.storage:GetType(typeID) ) then return end
    if ( IsValid(client) and !client:HasPrivilege(MARAUTH_PRIV_STORAGE_PROPS_PLACE) ) then return end

    local saved = self:EnsureLoaded()
    local id = saved.nextID
    saved.nextID = id + 1

    saved.props[id] = { id = id, model = string.lower(entity:GetModel()), type = typeID }

    self:Track(entity, id, typeID)
    self:Save()

    if ( self.bRecordsLoaded ) then
        self:Resolve(self:GetKey(id), function() end)
    end

    if ( IsValid(client) ) then
        local typeDef = marauth.storage:GetType(typeID)
        client:Notify("Placed a storage prop: " .. ( typeDef.name or typeID ) .. ". It saves with this map.", MARAUTH_TYPE_SUCCESS)
    end
end

--- Forgets a spawn menu storage prop that was removed for good.
---@param entity Entity
function PROPS:OnRemoved(entity)
    local id = entity.marauthStoragePropID
    if ( !id or PERSIST.bShuttingDown or PERSIST.bCleaningUp ) then return end
    if ( self.entities[id] != entity ) then return end

    self.entities[id] = nil

    local saved = self:EnsureLoaded()
    saved.props[id] = nil
    self:Save()

    self:ReleaseContainer(self:GetKey(id), "Storage prop #" .. id)
end

--- Returns the prop id of a storage prop binding key on the current map, or nil for another map or another kind of key.
---@param key string
---@return number|nil id
function PROPS:GetIDFromKey(key)
    if ( !self:IsPropKey(key) ) then return end

    local prefix = self.KEY_PREFIX .. game.GetMap() .. "|"
    if ( !string.StartsWith(key, prefix) ) then return end

    return tonumber(string.sub(key, #prefix + 1))
end

--- Makes sure every live storage prop has its container, creating missing ones and attaching saved ones, so each prop is listed in `/storageadmin` from the start.
function PROPS:EnsureRecords()
    if ( !self.bRecordsLoaded ) then return end

    for id, entity in pairs(self.entities) do
        if ( IsValid(entity) ) then
            self:Resolve(self:GetKey(id), function() end)
        end
    end

    for key, placed in pairs(self.placed) do
        if ( IsValid(placed.entity) ) then
            self:Resolve(key, function() end)
        end
    end
end

--- Follows a container staff deleted in `/storageadmin`. A spawn menu storage prop is removed with it, so it does not stay behind and come back after a restart. A World Editor one belongs to the layout, so it stays and starts over with an empty container.
---@param recordID number
function PROPS:OnRecordDeleted(recordID)
    local key = self.recordKeys and self.recordKeys[recordID]
    if ( !key ) then return end

    self.recordKeys[recordID] = nil

    local placed = self.placed[key]
    if ( placed ) then
        if ( IsValid(placed.entity) ) then
            self:Resolve(key, function() end)
        end

        return
    end

    local id = self:GetIDFromKey(key)
    local entity = id and self.entities[id]
    if ( IsValid(entity) ) then
        entity:Remove()
    end
end

--- Remembers which storage prop a container belongs to, so deleting the container can remove the prop.
---@param bindingKey string
---@param record table
function PROPS:OnRecordAttached(bindingKey, record)
    if ( !self:IsPropKey(bindingKey) or !istable(record) ) then return end

    self.recordKeys = self.recordKeys or {}
    self.recordKeys[record:GetID()] = bindingKey
end
