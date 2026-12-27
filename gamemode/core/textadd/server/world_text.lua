--- World text persistence and replication. Records are the source of truth: they are read from a per-map JSON file, every change queues a debounced write, and clients are sent the records to draw.
---@realm server

local WORLD_TEXT = marauth.worldText

local SAVE_TIMER = "marauth.worldText.save"
local SAVE_DELAY = 1

-- Text bytes sent per message, and the allowance for the rest of a record. Keeps every message well under the 64 KB net limit.
local SEND_BYTES = 30000
local SEND_RECORD_BYTES = 200

--- Resolves this map's world text file.
---@realm server
---@return string path DATA-relative path.
function WORLD_TEXT:GetDataPath()
    return marauth.util:BuildDataPath(MARAUTH_WORLD_TEXT_DATA_KEY, { scope = "map" })
end

--- Returns an id no text has had since the map loaded, so an old undo entry can never remove a newer text.
---@realm server
---@return number id
function WORLD_TEXT:NewID()
    local id = self.lastID or 0

    for existing in pairs(self.stored) do
        id = math.max(id, existing)
    end

    self.lastID = id + 1

    return self.lastID
end

--- Returns what clients are sent for one record.
---@realm server
---@param record table
---@return table projection
function WORLD_TEXT:Project(record)
    return {
        id = record.id,
        pos = record.pos,
        ang = record.ang,
        text = record.text,
        scale = record.scale,
        color = record.color,
    }
end

--- Returns every record projected for clients.
---@realm server
---@return table projections
function WORLD_TEXT:ProjectAll()
    local projections = {}

    for _, record in SortedPairs(self.stored) do
        projections[#projections + 1] = self:Project(record)
    end

    return projections
end

--- Reads this map's world text file into `stored`, discarding malformed records. A file that cannot be read is renamed and kept, so the next save does not overwrite it.
---@realm server
function WORLD_TEXT:Load()
    self.stored = {}
    self.bLoaded = true

    local path = self:GetDataPath()
    if ( !file.Exists(path, "DATA") ) then return end

    local data = marauth.util:ReadJSON(path, true)
    if ( !istable(data) or !istable(data.texts) ) then
        local backup = string.StripExtension(path) .. ".broken_" .. os.time() .. ".json"
        file.Rename(path, backup)
        marauth.util:PrintWarning("[World Text] Could not read " .. path .. ", kept it as " .. backup)
        return
    end

    local skipped = 0

    for _, entry in ipairs(data.texts) do
        if ( !istable(entry) or !isnumber(entry.id) or !isvector(entry.pos) or !isstring(entry.text) ) then
            skipped = skipped + 1
            continue
        end

        self.stored[entry.id] = {
            id = entry.id,
            pos = entry.pos,
            ang = isangle(entry.ang) and entry.ang or angle_zero,
            text = entry.text,
            scale = isnumber(entry.scale) and entry.scale or self:SizeToScale(),
            color = istable(entry.color) and {
                r = math.Clamp(tonumber(entry.color.r) or 255, 0, 255),
                g = math.Clamp(tonumber(entry.color.g) or 255, 0, 255),
                b = math.Clamp(tonumber(entry.color.b) or 255, 0, 255),
                a = math.Clamp(tonumber(entry.color.a) or 255, 0, 255),
            } or nil,
        }
    end

    if ( skipped > 0 ) then
        marauth.util:PrintWarning("[World Text] Skipped " .. skipped .. " malformed text(s) in " .. path)
    end

    marauth.util:PrintDebug("[World Text] Loaded " .. table.Count(self.stored) .. " text(s) for " .. game.GetMap())
end

--- Writes every record to disk now.
---@realm server
function WORLD_TEXT:SaveNow()
    timer.Remove(SAVE_TIMER)

    if ( !marauth.util:WriteJSON(self:GetDataPath(), { version = MARAUTH_WORLD_TEXT_DATA_VERSION, texts = self:ProjectAll() }) ) then
        marauth.util:PrintWarning("[World Text] Could not write " .. self:GetDataPath())
        return
    end

    self.bDirty = false
end

--- Queues a write shortly from now, so a burst of edits costs one write.
---@realm server
function WORLD_TEXT:QueueSave()
    self.bDirty = true

    timer.Create(SAVE_TIMER, SAVE_DELAY, 1, function()
        WORLD_TEXT:SaveNow()
    end)
end

--- Sends one part of the list.
---@param records table
---@param bFirst boolean Whether the client should clear its list first.
---@param target? Player|table
local function SendRecords(records, bFirst, target)
    local packed = sfs.encode(records)

    net.Start("marauth.worldText.list")
        net.WriteBool(bFirst)
        net.WriteUInt(#packed, 16)
        net.WriteData(packed, #packed)

    if ( target ) then
        net.Send(target)
    else
        net.Broadcast()
    end
end

--- Sends every record to one player, or to everyone when no target is given, split over as many messages as it takes.
---@realm server
---@param target? Player|table
function WORLD_TEXT:SendAll(target)
    local records, bytes, bFirst = {}, 0, true

    for _, record in ipairs(self:ProjectAll()) do
        local size = #record.text + SEND_RECORD_BYTES

        if ( bytes + size > SEND_BYTES and #records > 0 ) then
            SendRecords(records, bFirst, target)
            records, bytes, bFirst = {}, 0, false
        end

        records[#records + 1] = record
        bytes = bytes + size
    end

    SendRecords(records, bFirst, target)
end

--- Adds, replicates and saves a new text. Fires `OnWorldTextAdded(record, client)`.
---@realm server
---@param position Vector
---@param angles Angle
---@param text string
---@param scale number 3D2D scale.
---@param color? table `{ r, g, b, a }`
---@param client? Player Who placed it, for the log.
---@return number id
function WORLD_TEXT:Add(position, angles, text, scale, color, client)
    local record = {
        id = self:NewID(),
        pos = position,
        ang = angles,
        text = text,
        scale = scale,
        color = color,
    }

    self.stored[record.id] = record

    net.Start("marauth.worldText.add")
        net.WriteTable(self:Project(record))
    net.Broadcast()
    self:QueueSave()

    if ( IsValid(client) ) then
        marauth.util:Print("[World Text] " .. client:SteamName() .. " added text " .. record.id .. ": " .. text)
    end

    hook.Run("OnWorldTextAdded", record, client)

    return record.id
end

--- Removes texts by id, replicates and saves. Fires `OnWorldTextRemoved(ids, client)` when anything was removed.
---@realm server
---@param ids table List of ids.
---@param client? Player Who removed them, for the log.
---@return number count How many existed and were removed.
function WORLD_TEXT:Remove(ids, client)
    local removed = {}

    for _, id in ipairs(ids) do
        if ( self.stored[id] ) then
            self.stored[id] = nil
            removed[#removed + 1] = id
        end
    end

    if ( #removed == 0 ) then return 0 end

    net.Start("marauth.worldText.remove")
        net.WriteTable(removed)
    net.Broadcast()
    self:QueueSave()

    if ( IsValid(client) ) then
        marauth.util:Print("[World Text] " .. client:SteamName() .. " removed " .. #removed .. " text(s)")
    end

    hook.Run("OnWorldTextRemoved", removed, client)

    return #removed
end

--- Removes every text whose drawn area is within a radius of any of the given points.
---@realm server
---@param points table List of vectors.
---@param radius number
---@param client? Player
---@return number count
function WORLD_TEXT:RemoveNear(points, radius, client)
    local ids = {}

    for id, record in pairs(self.stored) do
        if ( self:IsWithin(record, points, radius) ) then
            ids[#ids + 1] = id
        end
    end

    return self:Remove(ids, client)
end

--- Whether a text placed in the World Editor is within a radius of any of the given points.
---@realm server
---@param points table List of vectors.
---@param radius number
---@return boolean
function WORLD_TEXT:HasEntityNear(points, radius)
    for entity in pairs(self.entities) do
        if ( IsValid(entity) and self:IsWithin(entity:GetRecord(), points, radius) ) then return true end
    end

    return false
end
