--- Items module, server side: writing the live dropped items to disk and putting them back.
---@realm server

local PERSIST = marauth.persistence
local ITEMS = PERSIST.items

local DROP_CLASS = "marauth_base_item"
local SAVE_TIMER = "marauth.persistence.items.save"

--- Returns the per-map JSON path drops are saved to.
---@realm server
---@return string
function ITEMS:GetDataPath()
    return marauth.util:BuildDataPath("item_persistence", { scope = "map" })
end

--- Returns every carried row of a drop with its newest data: the live row when the server still has it, otherwise the drop's own mirror.
---@param entity Entity
---@return table[] rows `{ id, data }`
local function collectRows(entity)
    local rows = {}

    for _, carried in ipairs(entity:GetItemRows()) do
        local id = tonumber(carried.id) or 0
        local row = id > 0 and marauth.item.row:Get(id) or nil
        local data = istable(row) and istable(row.data) and row.data or carried.data

        rows[#rows + 1] = { id = id, data = istable(data) and table.Copy(data) or {} }
    end

    return rows
end

--- Whether crafting is holding a drop. It keeps its own journal of the items it leaves at a bench and puts them back itself, so saving them here too would bring them back twice.
---@param entity Entity|nil
---@param rows table[]
---@return boolean bReserved
local function isReserved(entity, rows)
    if ( entity and entity.bCraftingStaged ) then return true end

    for _, row in ipairs(rows) do
        local data = istable(row.data) and row.data or {}
        if ( data["transaction.inventory"] or data["transaction.worldDrop"] ) then return true end
    end

    return false
end

--- Writes every dropped item on the map to the save. Skipped until the previous save has been restored, and while a cleanup or shutdown is removing them, so the save keeps what was there before.
---@realm server
function ITEMS:Save()
    timer.Remove(SAVE_TIMER)

    if ( !self.bRestored or self.bRestoring or PERSIST.bCleaningUp or PERSIST.bShuttingDown ) then return end

    local drops = {}

    for _, saved in ipairs(self.unknown or {}) do
        drops[#drops + 1] = saved
    end

    for _, entity in ents.Iterator() do
        if ( entity:GetClass() != DROP_CLASS or entity.bPickupPending or entity:IsMarkedForDeletion() ) then continue end

        local class = entity:GetClass2()
        if ( class == "" or !marauth.item:Get(class) ) then continue end

        local rows = collectRows(entity)
        if ( isReserved(entity, rows) ) then continue end

        local pos, ang = entity:GetPos(), entity:GetAngles()
        local physics = entity:GetPhysicsObject()

        drops[#drops + 1] = {
            class = class,
            rows = rows,
            pos = { pos.x, pos.y, pos.z },
            ang = { ang.p, ang.y, ang.r },
            frozen = IsValid(physics) and !physics:IsMotionEnabled() or nil,
            owner = entity.itemDropOwnerID,
        }
    end

    if ( !marauth.util:WriteJSON(self:GetDataPath(), { drops = drops }) ) then
        marauth.util:PrintWarning("[persistence] Could not write " .. self:GetDataPath())
    end
end

--- Saves a moment from now, so several changes in a row write once.
---@realm server
function ITEMS:QueueSave()
    if ( !self.bRestored or self.bRestoring or PERSIST.bCleaningUp or PERSIST.bShuttingDown ) then return end

    timer.Create(SAVE_TIMER, MARAUTH_CONFIG_PERSIST_DEBOUNCE, 1, function()
        ITEMS:Save()
    end)
end

--- Takes the framework's one-hour expiry off a drop when items are set to stay until picked up.
---@realm server
---@param entity Entity
function ITEMS:KeepForever(entity)
    if ( MARAUTH_CONFIG_PERSIST_ITEM_NO_EXPIRY and IsValid(entity) and entity.itemExpiryTimer ) then
        timer.Remove(entity.itemExpiryTimer)
    end
end

--- Spawns one saved drop with its rows, data, owner and placement.
---@param saved table
---@return Entity|nil
local function spawnDrop(saved)
    local class = saved.class
    local rows = istable(saved.rows) and saved.rows or {}
    local first = rows[1]

    if ( !isstring(class) or !marauth.item:Get(class) or !istable(first) ) then return end

    local pos, ang = saved.pos or {}, saved.ang or {}
    local entity = ents.Create(DROP_CLASS)
    if ( !IsValid(entity) ) then return end

    entity:SetPos(Vector(tonumber(pos[1]) or 0, tonumber(pos[2]) or 0, tonumber(pos[3]) or 0))
    entity:SetAngles(Angle(tonumber(ang[1]) or 0, tonumber(ang[2]) or 0, tonumber(ang[3]) or 0))
    entity:Spawn()
    entity:Activate()
    entity:SetItem(class, tonumber(first.id) or 0, first.data, rows)

    local physics = entity:GetPhysicsObject()
    if ( IsValid(physics) ) then
        if ( MARAUTH_CONFIG_PERSIST_FREEZE_ITEMS or saved.frozen ) then
            physics:EnableMotion(false)
        else
            physics:Wake()
        end
    end

    if ( isstring(saved.owner) ) then
        entity.itemDropOwnerID = saved.owner
        marauth.item.world:TrackDrop(entity)
    end

    if ( !MARAUTH_CONFIG_PERSIST_ITEM_NO_EXPIRY ) then
        entity.itemExpiryTimer = "marauth.item.world.expire." .. entity:EntIndex()

        entity:CallOnRemove("marauth.item.world.expire", function(removed)
            timer.Remove(removed.itemExpiryTimer)
        end)

        timer.Create(entity.itemExpiryTimer, 3600, 1, function()
            marauth.item.world:Expire(entity)
        end)
    end

    return entity
end

-- Most rows asked for in one database query, which has a limit on its number of parameters.
local HYDRATE_BATCH = 500

-- Seconds before asking the database again after it failed to answer.
local RETRY_DELAY = 10

--- Loads the rows the server does not already hold. Rows it holds are left alone: they are newer than the database, whose writes are deferred.
---@param idList number[]
---@param callback function function(bSuccess)
local function hydrateMissing(idList, callback)
    local missing = {}
    for _, id in ipairs(idList) do
        if ( !marauth.item.row:Get(id) ) then missing[#missing + 1] = id end
    end

    local function LoadFrom(first)
        if ( first > #missing ) then
            callback(true)
            return
        end

        local batch = {}
        for index = first, math.min(first + HYDRATE_BATCH - 1, #missing) do
            batch[#batch + 1] = missing[index]
        end

        marauth.item.row:HydrateMany(batch, function(bSuccess)
            if ( !bSuccess ) then
                callback(false)
                return
            end

            LoadFrom(first + HYDRATE_BATCH)
        end)
    end

    LoadFrom(1)
end

--- Works out which rows of a saved drop still lie on the ground, each with its newest data. A row that belongs to an inventory now was picked up after the last save. A row the database no longer has is restored from the saved copy and gets a new id when picked up, because its old id may be given to another item.
---@param drop table
---@return table[] rows
---@return number skipped
local function resolveRows(drop)
    local rows, skipped = {}, 0

    for _, row in ipairs(istable(drop.rows) and drop.rows or {}) do
        local id = tonumber(row.id) or 0
        local live = id > 0 and marauth.item.row:Get(id) or nil

        if ( !live ) then
            rows[#rows + 1] = { id = 0, data = istable(row.data) and row.data or {} }
        elseif ( ( tonumber(live.invID) or 0 ) != 0 or live.class != drop.class ) then
            skipped = skipped + 1
        else
            rows[#rows + 1] = { id = id, data = istable(live.data) and live.data or {} }
        end
    end

    return rows, skipped
end

--- Puts the saved drops back on the map. Every row is looked up first, so an item someone picked up after the last save, before a crash, is not duplicated. Nothing is saved until this has finished, so a database that does not answer never costs the save; it is asked again instead.
---@realm server
function ITEMS:Restore()
    local attempt = ( self.restoreAttempt or 0 ) + 1
    self.restoreAttempt = attempt
    self.bRestoring = true

    local data = PERSIST:ReadSave(self:GetDataPath())
    local saved = istable(data.drops) and data.drops or {}

    local idList = {}
    for _, drop in ipairs(saved) do
        for _, row in ipairs(istable(drop.rows) and drop.rows or {}) do
            local id = tonumber(row.id) or 0
            if ( id > 0 ) then idList[#idList + 1] = id end
        end
    end

    hydrateMissing(idList, function(bSuccess)
        -- A later restore, such as one after a map cleanup, has taken over.
        if ( ITEMS.restoreAttempt != attempt or PERSIST.bCleaningUp or PERSIST.bShuttingDown ) then return end

        if ( !bSuccess ) then
            marauth.util:PrintWarning("[persistence] The database did not return the dropped items. Trying again in " .. RETRY_DELAY .. " seconds.")

            timer.Simple(RETRY_DELAY, function()
                if ( ITEMS.restoreAttempt == attempt ) then ITEMS:Restore() end
            end)

            return
        end

        -- Items dropped while the database was answering are already on the map.
        local onMap = {}
        for _, entity in ipairs(ents.FindByClass(DROP_CLASS)) do
            for _, row in ipairs(entity:IsMarkedForDeletion() and {} or entity:GetItemRows()) do
                onMap[tonumber(row.id) or 0] = true
            end
        end

        onMap[0] = nil

        local restored, skipped = 0, 0
        ITEMS.unknown = {}

        for _, drop in ipairs(saved) do
            -- Kept for later: the item may only be missing because its file is being worked on.
            if ( !isstring(drop.class) or !marauth.item:Get(drop.class) ) then
                ITEMS.unknown[#ITEMS.unknown + 1] = drop
                continue
            end

            local rows, held = resolveRows(drop)
            skipped = skipped + held

            if ( !rows[1] or onMap[rows[1].id] or isReserved(nil, rows) ) then continue end

            drop.rows = rows

            if ( spawnDrop(drop) ) then
                restored = restored + 1
            end
        end

        ITEMS.bRestoring = false
        ITEMS.bRestored = true

        if ( restored > 0 or skipped > 0 ) then
            marauth.util:Print("[persistence] Restored " .. restored .. " dropped item(s)" .. ( skipped > 0 and ( ", left out " .. skipped .. " row(s) that are held by someone now" ) or "" ) .. ".")
        end

        if ( ITEMS.unknown[1] ) then
            marauth.util:PrintWarning("[persistence] Kept " .. #ITEMS.unknown .. " saved drop(s) whose item is not registered. They come back when it is.")
        end

        ITEMS:Save()
    end)
end

--- Drops the save after a map cleanup that is meant to clear the ground.
---@realm server
function ITEMS:Forget()
    self.restoreAttempt = ( self.restoreAttempt or 0 ) + 1
    self.bRestoring = false
    self.bRestored = true
    self.unknown = {}
    self:Save()
end

--- Deletes dropped items for good, their rows included: all of them, or those within a radius of a point.
---@realm server
---@param origin Vector|nil
---@param radius number|nil
---@return number count
function ITEMS:Clear(origin, radius)
    if ( !origin ) then self.unknown = {} end

    local count = 0
    local radiusSqr = radius and radius * radius

    for _, entity in ents.Iterator() do
        if ( entity:GetClass() != DROP_CLASS or entity.bPickupPending ) then continue end
        if ( origin and entity:GetPos():DistToSqr(origin) > radiusSqr ) then continue end

        local class = entity:GetClass2()
        for _, carried in ipairs(entity:GetItemRows()) do
            local row = marauth.item.row:Get(carried.id)
            if ( row and row.class == class and ( tonumber(row.invID) or 0 ) == 0 ) then
                marauth.item.row:Delete(carried.id)
            end
        end

        SafeRemoveEntity(entity)
        count = count + 1
    end

    self:QueueSave()

    return count
end
