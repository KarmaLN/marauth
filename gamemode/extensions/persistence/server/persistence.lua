--- The shared lifecycle of both persistence modules: when they start, the autosave, the cleanup and shutdown guards, and reading a save file safely.
---@realm server

local PERSIST = marauth.persistence

local AUTOSAVE_TIMER = "marauth.persistence.autosave"

--- Reads a save file. One that exists but cannot be read is renamed and kept, so the next save does not overwrite it.
---@realm server
---@param path string DATA-relative path.
---@return table data Empty when there is nothing to read.
function PERSIST:ReadSave(path)
    if ( !file.Exists(path, "DATA") ) then return {} end

    -- Without the second argument the reader gives up on a file with more than 15,000 keys.
    local data = marauth.util:ReadJSON(path, true)
    if ( data ) then return data end

    local backup = string.StripExtension(path) .. ".broken_" .. os.time() .. ".json"
    file.Rename(path, backup)
    marauth.util:PrintWarning("[persistence] Could not read " .. path .. ", kept it as " .. backup)

    return {}
end

--- Saves both modules now.
---@realm server
function PERSIST:SaveAll()
    self.storage:Save()
    self.items:Save()
end

--- Starts both modules once the map is up and the database is ready, whichever comes last: storage props are respawned and dropped items restored, then the autosave begins.
---@realm server
function PERSIST:TryStart()
    if ( self.bStarted or !self.bMapReady or !self.bDatabaseReady ) then return end

    self.bStarted = true
    self.bCleaningUp = false

    self.storage:SpawnSaved()
    self.items:Restore()

    timer.Create(AUTOSAVE_TIMER, MARAUTH_CONFIG_PERSIST_AUTOSAVE, 0, function()
        if ( PERSIST.bShuttingDown or PERSIST.bCleaningUp ) then return end

        if ( PERSIST.storage.bDirty ) then
            PERSIST.storage:Save()
        end

        PERSIST.items:Save()
    end)
end

--- Saves both modules before a map cleanup and keeps the removals it causes out of the saves.
---@realm server
function PERSIST:OnPreCleanup()
    if ( !self.bStarted ) then return end

    self:SaveAll()
    self.bCleaningUp = true
end

--- Puts spawn menu storage props back after a map cleanup, and dropped items too unless cleanups are meant to clear them. The World Editor puts its own storage props back.
---@realm server
function PERSIST:OnPostCleanup()
    if ( !self.bStarted ) then return end

    self.bCleaningUp = false

    self.storage.entities = {}
    self.storage:SpawnSaved()

    if ( MARAUTH_CONFIG_PERSIST_RESTORE_ITEMS_ON_CLEANUP ) then
        self.items:Restore()
    else
        self.items:Forget()
    end
end

--- Saves both modules one last time on shutdown or map change, then keeps the removals out of the saves.
---@realm server
function PERSIST:OnShutDown()
    if ( self.bStarted ) then
        self:SaveAll()
    end

    self.bShuttingDown = true
end

--- Warns when an old copy of this extension is still installed in the schema: both together spawn every prop and item twice.
---@realm server
function PERSIST:CheckOldAddons()
    local folder = engine.ActiveGamemode() .. "/gamemode/addons/"

    for _, name in ipairs({ "storage_props", "item_persistence" }) do
        if ( file.Exists(folder .. name .. "/boot.lua", "LUA") ) then
            marauth.util:PrintError("[persistence] The old \"" .. name .. "\" addon is still installed. Delete addons/" .. name .. ": the persistence extension replaces it, and both together spawn everything twice.")
        end
    end
end

if ( marauth.database.bTablesReady ) then
    PERSIST.bDatabaseReady = true
end
