--- Vendor persistence. Every vendor on the map is one record in a per-map JSON file. Records are the source of truth: live entities are spawned from them on map start and after a cleanup, and every change to a vendor queues a debounced write. A vendor placed in the World Editor is spawned by the World Editor instead and only keeps its items, prices, stock, funds and access here.
---@realm server

local VENDOR = marauth.vendor

local SAVE_TIMER = "marauth.vendor.save"
local SAVE_DELAY = 1

--- Resolves this map's vendor file.
---@realm server
---@return string path DATA-relative path.
function VENDOR:GetDataPath()
    return marauth.util:BuildDataPath(MARAUTH_VENDOR_DATA_KEY, { scope = "map" })
end

--- Returns a new vendor id that does not collide with a saved one.
---@realm server
---@return string id
function VENDOR:NewID()
    local id

    repeat
        self.serial = ( self.serial or 0 ) + 1
        id = "vendor." .. util.CRC(tostring(SysTime()) .. ":" .. self.serial .. ":" .. math.random())
    until ( !self.stored[id] )

    return id
end

--- Reads this map's vendor file into `stored` the first time it is needed, which is whichever of this addon and the World Editor spawns its vendors first. Malformed records are skipped. A file that cannot be read is renamed and kept, so the next save does not overwrite it.
---@realm server
function VENDOR:Load()
    if ( self.bLoaded ) then return end

    self.stored = {}
    self.bLoaded = true

    local path = self:GetDataPath()
    if ( !file.Exists(path, "DATA") ) then return end

    local data = marauth.util:ReadJSON(path, true)
    if ( !istable(data) or !istable(data.vendors) ) then
        local backup = string.StripExtension(path) .. ".broken_" .. os.time() .. ".json"
        file.Rename(path, backup)
        marauth.util:PrintWarning("[Vendors] Could not read " .. path .. ", kept it as " .. backup)
        return
    end

    local skipped = 0

    for _, entry in ipairs(data.vendors) do
        if ( !istable(entry) or !isstring(entry.id) or ( !entry.bWorldEditor and !isvector(entry.pos) ) ) then
            skipped = skipped + 1
            continue
        end

        self.stored[entry.id] = {
            id           = entry.id,
            bWorldEditor = entry.bWorldEditor == true or nil,
            pos          = entry.pos,
            ang          = isangle(entry.ang) and entry.ang or angle_zero,
            config       = self:SanitizeConfig(entry.config),
        }
    end

    if ( skipped > 0 ) then
        marauth.util:PrintWarning("[Vendors] Skipped " .. skipped .. " malformed vendor(s) in " .. path)
    end

    marauth.util:PrintDebug("[Vendors] Loaded " .. table.Count(self.stored) .. " vendor(s) for " .. game.GetMap())
end

--- Writes every vendor to disk now, refreshing positions from the live entities first so physgun moves are kept.
---@realm server
function VENDOR:SaveNow()
    timer.Remove(SAVE_TIMER)

    local vendors = {}

    for id, record in SortedPairs(self.stored) do
        local entity = self.entities[id]

        if ( IsValid(entity) and !record.bWorldEditor ) then
            record.pos = entity:GetPos()
            record.ang = entity:GetAngles()
        end

        vendors[#vendors + 1] = {
            id           = id,
            bWorldEditor = record.bWorldEditor,
            pos          = record.pos,
            ang          = !record.bWorldEditor and record.ang or nil,
            config       = self:SerializeConfig(record.config),
        }
    end

    if ( !marauth.util:WriteJSON(self:GetDataPath(), { version = MARAUTH_VENDOR_DATA_VERSION, vendors = vendors }) ) then
        marauth.util:PrintWarning("[Vendors] Could not write " .. self:GetDataPath())
        return
    end

    self.bDirty = false
end

--- Queues a write shortly from now, so a burst of edits or trades costs one write.
---@realm server
function VENDOR:QueueSave()
    self.bDirty = true

    timer.Create(SAVE_TIMER, SAVE_DELAY, 1, function()
        VENDOR:SaveNow()
    end)
end

--- Spawns the live entity for one saved record and binds it.
---@realm server
---@param record table
---@return Entity|nil entity
function VENDOR:SpawnRecord(record)
    if ( !istable(record) or !isvector(record.pos) ) then return end

    local entity = ents.Create("marauth_vendor")
    if ( !IsValid(entity) ) then return end

    entity:SetPos(record.pos)
    entity:SetAngles(record.ang or angle_zero)
    entity:Spawn()
    entity:Activate()

    entity.vendorID = record.id
    entity:ApplyConfig(record.config)

    self.entities[record.id] = entity

    return entity
end

--- Respawns every saved vendor except those the World Editor spawns.
---@realm server
function VENDOR:SpawnAll()
    for id, record in pairs(self.stored) do
        if ( record.bWorldEditor ) then continue end

        local previous = self.entities[id]
        self:SpawnRecord(record)

        if ( IsValid(previous) and previous != self.entities[id] ) then
            previous:Remove()
        end
    end
end

--- Binds a vendor the World Editor spawned or changed to its saved goods, and gives it the name and look authored there. A copy or prefab brings its goods along in `vendorGoods`, used until the copy has a record of its own.
---@realm server
---@param entity Entity
---@param placement table World Editor layout record.
function VENDOR:BindPlacement(entity, placement)
    self:Load()

    local data = placement.dupe or {}
    local record = self.stored[placement.id]

    if ( !record ) then
        record = { id = placement.id, bWorldEditor = true, config = self:SanitizeConfig(data.vendorGoods) }
        self.stored[placement.id] = record
        self:QueueSave()
    end

    local config = record.config
    config.name = placement.name or MARAUTH_VENDOR_DEFAULT_NAME
    config.description = data.vendorDescription or ""
    config.model = entity:GetModel()
    config.skin = entity:GetSkin()

    -- The World Editor only saves physgun moves of entities that allow duplication.
    entity.DoNotDuplicate = false
    entity.vendorID = record.id
    self.entities[record.id] = entity

    entity:ApplyConfig(config)
    self:Refresh(entity)
end

--- Creates, spawns and saves a brand new vendor.
---@realm server
---@param pos Vector
---@param ang Angle
---@param client? Player Who placed it, for the log and the entity's creator.
---@return Entity|nil entity
function VENDOR:Create(pos, ang, client)
    local record = {
        id     = self:NewID(),
        pos    = pos,
        ang    = ang or angle_zero,
        config = self:NewConfig(),
    }

    self.stored[record.id] = record

    local entity = self:SpawnRecord(record)
    if ( !IsValid(entity) ) then
        self.stored[record.id] = nil
        return
    end

    if ( IsValid(client) ) then
        entity:SetCreator(client)
        marauth.util:Print("[Vendors] " .. client:SteamName() .. " placed vendor " .. record.id)
    end

    self:QueueSave()
    hook.Run("OnVendorCreated", entity, client)

    return entity
end

--- Deletes a vendor's saved record and its entity.
---@realm server
---@param entity Entity
---@param client? Player Who deleted it, for the log.
function VENDOR:Delete(entity, client)
    if ( !IsValid(entity) ) then return end

    local id = entity.vendorID

    if ( isstring(id) ) then
        self.stored[id] = nil
        self.entities[id] = nil
    end

    if ( IsValid(client) ) then
        marauth.util:Print("[Vendors] " .. client:SteamName() .. " deleted vendor " .. tostring(id))
    end

    hook.Run("OnVendorDeleted", entity, client)

    self:CloseViewers(entity)
    entity:Remove()
    self:QueueSave()
end

--- Handles a vendor entity being removed by anything: the remover tool, an undo, a cleanup or a shutdown. Only the first two delete the saved vendor. The goods of a vendor placed in the World Editor are always kept, so undoing its deletion or restoring a snapshot brings them back.
---@realm server
---@param entity Entity
function VENDOR:OnEntityRemoved(entity)
    local id = entity.vendorID
    if ( !isstring(id) ) then return end

    self:CloseViewers(entity)

    -- Already replaced by a newer entity, or a duplicator copy that was never a vendor of its own.
    if ( self.entities[id] != entity ) then return end

    self.entities[id] = nil

    if ( self.bCleaningUp or self.bShuttingDown ) then return end
    if ( !self.stored[id] or self.stored[id].bWorldEditor ) then return end

    self.stored[id] = nil
    self:QueueSave()

    marauth.util:Print("[Vendors] Vendor " .. id .. " was removed from the world and deleted")
end

--- Returns the saved record behind a live vendor entity.
---@realm server
---@param entity Entity
---@return table|nil record
function VENDOR:GetRecord(entity)
    if ( !IsValid(entity) or !isstring(entity.vendorID) or self.entities[entity.vendorID] != entity ) then return end

    return self.stored[entity.vendorID]
end
