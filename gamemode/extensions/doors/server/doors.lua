--- Server side of doors: ownership and keys, buying and selling, locking, saved staff settings, and the door menu's payload.
---@realm server

local DOORS = marauth.doors

-- Shortest time between two menu requests from one player.
local REQUEST_INTERVAL = 0.2

DOORS.nextRequest = DOORS.nextRequest or {}

--- Returns the master door and every door that shares it: its children and the other half of each double door.
---@realm server
---@param door Entity
---@return Entity[] group The master first.
function DOORS:GetGroup(door)
    local master = self:GetMaster(door)
    local group = { master }

    for i = 1, #self.list do
        local entity = self.list[i]
        if ( IsValid(entity) and entity != master and self:GetMaster(entity) == master ) then
            group[#group + 1] = entity
        end
    end

    return group
end

--- Returns the online player whose active character has this id, or nil.
---@realm server
---@param characterID number
---@return Player|nil
function DOORS:GetPlayerByCharacterID(characterID)
    for _, client in player.Iterator() do
        local character = client:GetCharacter()
        if ( istable(character) and character:GetID() == characterID ) then return client end
    end
end

--- Returns the ownership record of a master door, creating an empty one when asked to.
---@realm server
---@param master Entity
---@param bCreate? boolean
---@return table|nil record
function DOORS:GetRecord(master, bCreate)
    local record = self.data[master]
    if ( !record and bCreate ) then
        record = { access = {} }
        self.data[master] = record
    end

    return record
end

--- Returns how many doors a character owns.
---@realm server
---@param characterID number
---@return number
function DOORS:CountOwned(characterID)
    local count = 0

    for master, record in pairs(self.data) do
        if ( IsValid(master) and record.ownerID == characterID ) then
            count = count + 1
        end
    end

    return count
end

--- Gives a character a key level on a door, or takes their keys away with `MARAUTH_DOOR_ACCESS_NONE`. Tells the character's player, so their prompts know. Fires `OnDoorAccessChanged(master, characterID, level)`.
---@realm server
---@param door Entity
---@param characterID number
---@param level number
---@param name? string How the character is listed in the door menu.
function DOORS:SetAccess(door, characterID, level, name)
    local master = self:GetMaster(door)
    local record = self:GetRecord(master, level > MARAUTH_DOOR_ACCESS_NONE)
    if ( !record ) then return end

    if ( level > MARAUTH_DOOR_ACCESS_NONE ) then
        local entry = record.access[characterID]
        record.access[characterID] = { level = level, name = name or ( entry and entry.name ) or "Unknown" }
    else
        record.access[characterID] = nil
    end

    local target = self:GetPlayerByCharacterID(characterID)
    if ( IsValid(target) ) then
        net.Start("marauth.doors.access")
            net.WriteUInt(master:EntIndex(), 16)
            net.WriteUInt(level, 8)
        net.Send(target)
    end

    hook.Run("OnDoorAccessChanged", master, characterID, level)
end

--- Locks or unlocks a door and everything sharing it, without sound, hooks or saving.
---@realm server
---@param door Entity
---@param bLocked boolean
---@return Entity[] group The master first.
function DOORS:ApplyLock(door, bLocked)
    local group = self:GetGroup(door)

    for i = 1, #group do
        group[i]:Fire(bLocked and "Lock" or "Unlock")
        group[i]:SetSyncVar(MARAUTH_DOORS_VAR_LOCKED, bLocked)
    end

    return group
end

--- Saves a master door's locked state, when `MARAUTH_DOORS_SAVE_LOCKS` is on. Unlocked is the default, so it clears the setting.
---@realm server
---@param master Entity
---@param bLocked boolean
function DOORS:SaveLock(master, bLocked)
    if ( !MARAUTH_DOORS_SAVE_LOCKS ) then return end

    self:Store(master, "locked", bLocked or nil)
end

--- Locks every door whose saved settings say it was left locked. Run after `Setup` when the map has spawned or been cleaned up. A door on the market is skipped, since ownership does not survive a restart and nobody would hold its keys.
---@realm server
function DOORS:RestoreLocks()
    if ( !MARAUTH_DOORS_SAVE_LOCKS ) then return end

    for id, settings in pairs(self.config) do
        if ( settings.locked != true ) then continue end

        local door = ents.GetMapCreatedEntity(id)
        if ( !self:IsDoor(door) ) then continue end

        local master = self:GetMaster(door)
        if ( self:IsBuyable(master) ) then continue end

        self:ApplyLock(master, true)
    end
end

--- Locks or unlocks a door and everything sharing it, plays the latch and saves the state. Fires `OnDoorLockChanged(master, bLocked, client)`.
---@realm server
---@param door Entity
---@param bLocked boolean
---@param client? Player Who turned the key, if anyone.
function DOORS:SetLocked(door, bLocked, client)
    local group = self:ApplyLock(door, bLocked)

    door:EmitSound(bLocked and MARAUTH_DOORS_SOUND_LOCK or MARAUTH_DOORS_SOUND_UNLOCK, 70)

    self:SaveLock(group[1], bLocked)

    hook.Run("OnDoorLockChanged", group[1], bLocked, client)
end

--- Starts turning the key in the door the player is looking at, which takes `MARAUTH_DOORS_LOCK_TIME` of staying put and keeping the door in sight.
---@realm server
---@param client Player
---@param door Entity
function DOORS:BeginToggleLock(client, door)
    local bLock = !self:IsLocked(door)

    marauth.interaction:Begin(client, {
        duration = MARAUTH_DOORS_LOCK_TIME,
        label = bLock and "Locking..." or "Unlocking...",
        cancelOnMovement = true,
        ctx = { door = door, bLock = bLock },
        onCheck = function(actor, ctx)
            local aimed = self:GetAimedDoor(actor)

            return IsValid(ctx.door) and IsValid(aimed) and self:GetMaster(aimed) == self:GetMaster(ctx.door) and self:CanLock(actor, ctx.door)
        end,
        onComplete = function(actor, ctx)
            if ( !IsValid(ctx.door) or !self:CanLock(actor, ctx.door) ) then return end

            self:SetLocked(ctx.door, ctx.bLock, actor)
        end,
    })
end

--- Hands a door to a character as its owner.
---@realm server
---@param door Entity
---@param client Player
---@param paid? number What they paid, which selling the door is worked out from. Defaults to its price.
function DOORS:SetOwner(door, client, paid)
    local master = self:GetMaster(door)
    local character = client:GetCharacter()

    local record = self:GetRecord(master, true)
    record.ownerID = character:GetID()
    record.paid = paid or self:GetPrice(master)

    master:SetSyncVar(MARAUTH_DOORS_VAR_OWNED, true)
    self:SetAccess(master, character:GetID(), MARAUTH_DOOR_ACCESS_OWNER, character:GetName())
end

--- Puts a door back on the market: every key is taken back, an owner's title gives way to the staff title, and the door is unlocked so it is never left shut with nobody to open it. Fires `OnDoorReleased(master, ownerID)`.
---@realm server
---@param door Entity
function DOORS:Release(door)
    local master = self:GetMaster(door)
    local record = self.data[master]
    if ( !record ) then return end

    for characterID in pairs(table.Copy(record.access)) do
        self:SetAccess(master, characterID, MARAUTH_DOOR_ACCESS_NONE)
    end

    self.data[master] = nil

    master:SetSyncVar(MARAUTH_DOORS_VAR_OWNED, false)
    self:Apply(master)
    self:SetLocked(master, false)

    hook.Run("OnDoorReleased", master, record.ownerID)
end

--- Releases every door a character owns, when the character leaves the server.
---@realm server
---@param characterID number
function DOORS:ReleaseCharacter(characterID)
    for master, record in pairs(table.Copy(self.data)) do
        if ( !IsValid(master) ) then
            self.data[master] = nil
        elseif ( record.ownerID == characterID ) then
            self:Release(master)
        end
    end
end

--- Returns why a player cannot buy the door, or nil when they can. Fires `CanPlayerBuyDoor(client, door)`; return false or a string to refuse.
---@realm server
---@param client Player
---@param door Entity
---@return string|nil reason
function DOORS:GetBuyBlockReason(client, door)
    local character = client:GetCharacter()
    if ( !istable(character) ) then return "You have no character." end
    if ( !self:IsOwnable(door) ) then return "This door cannot be bought." end
    if ( self:IsOwned(door) ) then return "Someone already owns this door." end

    if ( MARAUTH_DOORS_MAX_OWNED > 0 and self:CountOwned(character:GetID()) >= MARAUTH_DOORS_MAX_OWNED ) then
        return "You cannot own more than " .. MARAUTH_DOORS_MAX_OWNED .. " doors."
    end

    if ( !character:HasCurrency(self:GetPrice(door), MARAUTH_DOORS_CURRENCY) ) then
        return "You need " .. self:FormatPrice(self:GetPrice(door)) .. " to buy this door."
    end

    local reason = hook.Run("CanPlayerBuyDoor", client, door)
    if ( reason == false ) then return "You cannot buy this door." end
    if ( isstring(reason) ) then return reason end
end

--- Buys the door for the player's character. Fires `OnPlayerBoughtDoor(client, master, price)`.
---@realm server
---@param client Player
---@param door Entity
---@return boolean bBought
---@return string message
function DOORS:Buy(client, door)
    local reason = self:GetBuyBlockReason(client, door)
    if ( reason ) then return false, reason end

    local master = self:GetMaster(door)
    local price = self:GetPrice(master)
    if ( !client:GetCharacter():TakeCurrency(price, MARAUTH_DOORS_CURRENCY, "door purchase") ) then
        return false, "The payment did not go through."
    end

    self:SetOwner(master, client, price)
    hook.Run("OnPlayerBoughtDoor", client, master, price)

    return true, "You bought this door for " .. self:FormatPrice(price) .. "."
end

--- Returns what selling the door pays its owner back, worked out from what they paid so a later price change cannot be cashed in.
---@realm server
---@param door Entity
---@return number
function DOORS:GetSellPrice(door)
    local record = self:GetRecord(self:GetMaster(door))

    return math.floor(( record and record.paid or self:GetPrice(door) ) * MARAUTH_DOORS_SELL_RATIO)
end

--- Sells the player's door back. Fires `OnPlayerSoldDoor(client, master, refund)`.
---@realm server
---@param client Player
---@param door Entity
---@return boolean bSold
---@return string message
function DOORS:Sell(client, door)
    local master = self:GetMaster(door)
    local character = client:GetCharacter()
    if ( !istable(character) or self:GetKeyLevel(character, master) < MARAUTH_DOOR_ACCESS_OWNER ) then
        return false, "You do not own this door."
    end

    local refund = self:GetSellPrice(master)
    if ( refund > 0 and !character:GiveCurrency(refund, MARAUTH_DOORS_CURRENCY, "door sale") ) then
        return false, "The payment did not go through."
    end

    self:Release(master)

    hook.Run("OnPlayerSoldDoor", client, master, refund)

    return true, "You sold this door for " .. self:FormatPrice(refund) .. "."
end

--- Whether a player may give a character a key level on the door. A holder may only hand out levels below their own, and only to someone who holds less than them.
---@realm server
---@param client Player
---@param door Entity
---@param characterID number
---@param level number
---@return boolean
function DOORS:CanSetAccess(client, door, characterID, level)
    local character = client:GetCharacter()
    if ( !istable(character) or character:GetID() == characterID ) then return false end
    if ( level < MARAUTH_DOOR_ACCESS_NONE or level > MARAUTH_DOOR_ACCESS_TENANT ) then return false end

    local master = self:GetMaster(door)
    local actorLevel = self:GetKeyLevel(character, master)
    if ( actorLevel < MARAUTH_DOOR_ACCESS_TENANT or level >= actorLevel ) then return false end

    local record = self.data[master]
    local entry = record and record.access[characterID]
    if ( entry and entry.level >= actorLevel ) then return false end

    return true
end

--- Returns the characters near a door that the player could hand keys to, listed by how the player knows them.
---@realm server
---@param client Player
---@param door Entity
---@return table[] nearby `{ id, name }` rows.
function DOORS:GetNearby(client, door)
    local nearby = {}
    local origin = door:WorldSpaceCenter()
    local range = MARAUTH_DOORS_SHARE_RANGE * MARAUTH_DOORS_SHARE_RANGE

    for _, target in player.Iterator() do
        if ( target == client or !target:Alive() ) then continue end

        local character = target:GetCharacter()
        if ( !istable(character) or target:GetPos():DistToSqr(origin) > range ) then continue end

        nearby[#nearby + 1] = { id = character:GetID(), name = target:GetDisplayName(client, "world") }
    end

    table.sort(nearby, function(a, b) return a.name < b.name end)

    return nearby
end

--- Builds what the door menu shows the player: the door's state, the keys they can manage and the characters near the door.
---@realm server
---@param client Player
---@param door Entity
---@return table payload
function DOORS:BuildMenu(client, door)
    local master = self:GetMaster(door)
    local level = self:GetAccess(client, master)
    local payload = {
        door = door:EntIndex(),
        title = self:GetTitle(master),
        price = self:GetPrice(master),
        sellPrice = self:GetSellPrice(master),
        level = level,
        bBuyable = self:IsBuyable(master),
        entries = {},
        nearby = {},
    }

    if ( level < MARAUTH_DOOR_ACCESS_TENANT ) then return payload end

    local record = self.data[master]
    local listed = {}
    for characterID, entry in pairs(record and record.access or {}) do
        listed[characterID] = true
        payload.entries[#payload.entries + 1] = {
            id = characterID,
            name = entry.name,
            level = entry.level,
            bOnline = IsValid(self:GetPlayerByCharacterID(characterID)),
        }
    end

    table.sort(payload.entries, function(a, b)
        if ( a.level == b.level ) then return a.name < b.name end

        return a.level > b.level
    end)

    for _, row in ipairs(self:GetNearby(client, door)) do
        if ( !listed[row.id] ) then
            payload.nearby[#payload.nearby + 1] = row
        end
    end

    return payload
end

--- Whether the door menu has anything to show a player: the door is for sale, or they hold tenant keys or better.
---@realm server
---@param client Player
---@param door Entity
---@return boolean
function DOORS:CanOpenMenu(client, door)
    if ( !istable(client:GetCharacter()) ) then return false end

    return self:IsBuyable(door) or self:GetAccess(client, door) >= MARAUTH_DOOR_ACCESS_TENANT
end

--- Opens or refreshes the door menu for a player.
---@realm server
---@param client Player
---@param door Entity
function DOORS:OpenMenu(client, door)
    net.Start("marauth.doors.menu")
        net.WriteTable(self:BuildMenu(client, door))
    net.Send(client)
end

--- Whether a player's menu request may go ahead: not sent too fast, and still close enough to the door.
---@realm server
---@param client Player
---@param door Entity
---@return boolean
function DOORS:AcceptRequest(client, door)
    if ( ( self.nextRequest[client] or 0 ) > CurTime() ) then return false end

    self.nextRequest[client] = CurTime() + REQUEST_INTERVAL

    if ( !self:IsDoor(door) or !client:Alive() or !istable(client:GetCharacter()) ) then return false end

    local origin = client:GetShootPos()
    local reach = MARAUTH_DOORS_REACH * 2

    return origin:DistToSqr(door:NearestPoint(origin)) <= reach * reach
end

--- Returns the saved settings of a door, or nil when it has none.
---@realm server
---@param door Entity
---@return table|nil settings
function DOORS:GetConfig(door)
    return self.config[door:MapCreationID()]
end

--- Returns this map's door settings file.
---@realm server
---@return string path DATA-relative path.
function DOORS:GetDataPath()
    return marauth.util:BuildDataPath("doors", { scope = "map" })
end

--- Reads the map's door settings from disk. The engine turns numeric JSON keys into numbers, so settings are kept under the numeric id. A file that cannot be read is renamed and kept, so the next save does not overwrite it.
---@realm server
function DOORS:Load()
    self.config = {}

    local path = self:GetDataPath()
    if ( !file.Exists(path, "DATA") ) then return end

    local data = marauth.util:ReadJSON(path, true)
    if ( !istable(data) ) then
        local backup = string.StripExtension(path) .. ".broken_" .. os.time() .. ".json"
        file.Rename(path, backup)
        marauth.util:PrintWarning("[Doors] Could not read " .. path .. ", kept it as " .. backup)
        return
    end

    for key, settings in pairs(data) do
        local id = tonumber(key)
        if ( id and id >= 0 and istable(settings) ) then
            self.config[id] = settings
        end
    end
end

--- Saves one setting of a door and writes the map's file. Doors that are not part of the map have no lasting id, so nothing is saved for them.
---@realm server
---@param door Entity
---@param key string
---@param value any nil clears the setting.
---@return boolean bChanged
function DOORS:Store(door, key, value)
    local id = door:MapCreationID()
    if ( id < 0 ) then return false end

    local settings = self.config[id] or {}
    if ( settings[key] == value ) then return false end

    settings[key] = value
    self.config[id] = next(settings) != nil and settings or nil

    if ( !marauth.util:WriteJSON(self:GetDataPath(), self.config) ) then
        marauth.util:PrintWarning("[Doors] Could not write " .. self:GetDataPath())
    end

    return true
end

--- Sets a door SyncVar only when the value changed, so a refresh does not resend the whole map.
---@param door Entity
---@param var string
---@param value any Lists hold ids and are compared by content.
local function setVar(door, var, value)
    local current = door:GetSyncVar(var)
    if ( current == value ) then return end
    if ( istable(current) and istable(value) and table.concat(current, "\n") == table.concat(value, "\n") ) then return end

    door:SetSyncVar(var, value)
end

--- Returns a saved list of role ids, or nil when there is nothing in it.
---@param list any
---@return string[]|nil
local function getSavedList(list)
    if ( istable(list) and #list > 0 ) then return list end
end

--- Replicates a door's saved settings to clients. An owned door keeps its owner's title.
---@realm server
---@param door Entity
function DOORS:Apply(door)
    local settings = self:GetConfig(door) or {}
    local record = self:GetRecord(door)

    local ownable = settings.ownable
    if ( ownable == nil ) then ownable = MARAUTH_DOORS_DEFAULT_OWNABLE end

    setVar(door, MARAUTH_DOORS_VAR_TITLE, record and record.title or settings.title)
    setVar(door, MARAUTH_DOORS_VAR_OWNABLE, ownable == true)
    setVar(door, MARAUTH_DOORS_VAR_PRICE, tonumber(settings.price))
    setVar(door, MARAUTH_DOORS_VAR_FACTIONS, getSavedList(settings.factions))
    setVar(door, MARAUTH_DOORS_VAR_CLASSES, getSavedList(settings.classes))
    setVar(door, MARAUTH_DOORS_VAR_DISABLED, settings.disabled == true or nil)
    setVar(door, MARAUTH_DOORS_VAR_HIDDEN, settings.hidden == true or nil)
    setVar(door, MARAUTH_DOORS_VAR_MAP_ID, door:MapCreationID())
end

--- Changes one saved setting of a door and replicates the result.
---@realm server
---@param door Entity
---@param key string
---@param value any nil clears the setting.
function DOORS:Configure(door, key, value)
    if ( self:Store(door, key, value) ) then
        self:Apply(door)
    end
end

--- Makes a door share the owner, keys and lock of another. Whoever owned the door on its own loses it.
---@realm server
---@param door Entity
---@param parent Entity
function DOORS:SetParent(door, parent)
    local master = self:GetMaster(door)
    if ( master == door or master == self.partners[door] ) then
        self:Release(master)
    end

    self:Store(door, "parent", parent:MapCreationID())
    self:LinkDoors()
end

--- Unlinks a door from the parent staff gave it. Either half of a double door will do.
---@realm server
---@param door Entity
---@return boolean bCleared False when it had no parent.
function DOORS:ClearParent(door)
    local bCleared = self:Store(door, "parent", nil)

    local partner = self.partners[door]
    if ( IsValid(partner) and self:Store(partner, "parent", nil) ) then bCleared = true end

    if ( bCleared ) then self:LinkDoors() end

    return bCleared
end

--- Works out every door's parent and replicates it: the one staff gave it, or else the other half of its double door, so one key, one owner and one lock cover both. A link that would lead back to the door itself is left out.
---@realm server
function DOORS:LinkDoors()
    local parents = {}

    local function link(door, parent)
        local root = parent
        while ( parents[root] ) do root = parents[root] end

        if ( root != door ) then parents[door] = parent end
    end

    for i = 1, #self.list do
        local door = self.list[i]
        local settings = IsValid(door) and self:GetConfig(door)
        local parentID = settings and tonumber(settings.parent)
        local parent = parentID and ents.GetMapCreatedEntity(parentID)

        if ( self:IsDoor(parent) ) then link(door, parent) end
    end

    for child, parent in pairs(self.partners) do
        if ( !IsValid(child) or !IsValid(parent) or child:EntIndex() < parent:EntIndex() ) then continue end

        -- The half staff linked elsewhere leads, so both halves follow it.
        if ( parents[child] ) then child, parent = parent, child end
        if ( !parents[child] ) then link(child, parent) end
    end

    for i = 1, #self.list do
        local door = self.list[i]
        if ( IsValid(door) ) then
            setVar(door, MARAUTH_DOORS_VAR_PARENT, parents[door] and parents[door]:EntIndex() or nil)
        end
    end
end

--- Collects the map's doors, loads their settings and replicates them along with every door's current lock state. Run when the map has spawned, after a cleanup and on a Lua refresh.
---@realm server
function DOORS:Setup()
    self.list = {}
    self.partners = {}
    self:Load()

    for _, entity in ents.Iterator() do
        if ( self:IsDoor(entity) ) then
            self.list[#self.list + 1] = entity

            local partner = entity:GetDoorPartner()
            if ( self:IsDoor(partner) and partner != entity ) then
                self.partners[entity] = partner
                self.partners[partner] = entity
            end
        end
    end

    for i = 1, #self.list do
        local door = self.list[i]

        self:Apply(door)
        setVar(door, MARAUTH_DOORS_VAR_LOCKED, door:IsLocked())
        setVar(door, MARAUTH_DOORS_VAR_OWNED, self.data[door] and true or nil)
    end

    self:LinkDoors()
    self.bReady = true
end

--- Sends a player every key level their new character holds.
---@realm server
---@param client Player
---@param character table
function DOORS:SendKeys(client, character)
    local keys = {}
    local characterID = character:GetID()

    for master, record in pairs(self.data) do
        local entry = IsValid(master) and record.access[characterID]
        if ( entry ) then
            keys[master:EntIndex()] = entry.level
        end
    end

    net.Start("marauth.doors.keys")
        net.WriteTable(keys)
    net.Send(client)
end

net.Receive("marauth.doors.buy", function(len, client)
    local door = Entity(net.ReadUInt(16))
    if ( !DOORS:AcceptRequest(client, door) ) then return end

    local bBought, message = DOORS:Buy(client, door)
    client:Notify(message, bBought and MARAUTH_TYPE_SUCCESS or MARAUTH_TYPE_ALERT)

    DOORS:OpenMenu(client, door)
end)

net.Receive("marauth.doors.sell", function(len, client)
    local door = Entity(net.ReadUInt(16))
    if ( !DOORS:AcceptRequest(client, door) ) then return end

    local bSold, message = DOORS:Sell(client, door)
    client:Notify(message, bSold and MARAUTH_TYPE_SUCCESS or MARAUTH_TYPE_ALERT)

    DOORS:OpenMenu(client, door)
end)

net.Receive("marauth.doors.setAccess", function(len, client)
    local door = Entity(net.ReadUInt(16))
    local characterID = net.ReadUInt(32)
    local level = net.ReadUInt(8)

    if ( !DOORS:AcceptRequest(client, door) or !DOORS:CanSetAccess(client, door, characterID, level) ) then return end

    local master = DOORS:GetMaster(door)
    local record = DOORS.data[master]
    local name

    if ( !( record and record.access[characterID] ) ) then
        if ( level == MARAUTH_DOOR_ACCESS_NONE ) then return end

        for _, row in ipairs(DOORS:GetNearby(client, door)) do
            if ( row.id == characterID ) then
                name = row.name
                break
            end
        end

        if ( !name ) then
            client:Notify("They need to be near the door.", MARAUTH_TYPE_ALERT)
            return
        end
    end

    DOORS:SetAccess(master, characterID, level, name)
    DOORS:OpenMenu(client, door)
end)
