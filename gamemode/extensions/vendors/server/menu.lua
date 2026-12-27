--- Opening and refreshing vendor menus. The server remembers which vendor each player is looking at, so a trade or an edit can push the new state to every open menu on that vendor at once.
---@realm server

local VENDOR = marauth.vendor

--- Checks that a client-named entity is a live vendor within range of the player.
---@realm server
---@param client Player
---@param entity any
---@param range? number Leave out to accept any distance.
---@return boolean bValid
---@return string|nil reason
function VENDOR:ValidateTarget(client, entity, range)
    if ( !IsValid(client) ) then return false end

    if ( !isentity(entity) or !IsValid(entity) or entity:GetClass() != "marauth_vendor" or !self:GetRecord(entity) ) then
        return false, "That isn't a vendor."
    end

    if ( range and client:GetPos():DistToSqr(entity:GetPos()) > range * range ) then
        return false, "You're too far away."
    end

    return true
end

--- Checks that a player may edit a vendor from where they are. Distance does not matter in Build Mode, where the World Editor's camera leaves the character behind.
---@realm server
---@param client Player
---@param entity any
---@return boolean bValid
---@return string|nil reason
function VENDOR:ValidateEdit(client, entity)
    if ( !self:CanEdit(client) ) then return false, "You don't have permission to edit vendors." end

    return self:ValidateTarget(client, entity, !self:IsBuilding(client) and MARAUTH_VENDOR_EDIT_RANGE or nil)
end

--- Sends one player the current state of a vendor.
---@param message string Network string.
---@param client Player
---@param entity Entity
---@param record table
---@param bEditor boolean
local function SendState(message, client, entity, record, bEditor)
    local projection = VENDOR:Project(record.config, bEditor)
    projection.bWorldEditor = record.bWorldEditor

    net.Start(message)
        net.WriteEntity(entity)
        net.WriteTable(projection)
        net.WriteBool(bEditor)
    net.Send(client)
end

--- Opens a vendor's shop or editor on one player and remembers it as that player's open vendor.
---@realm server
---@param client Player
---@param entity Entity
---@param bEditor boolean Open the editor rather than the shop. Checked against the vendor privilege.
function VENDOR:Open(client, entity, bEditor)
    local record = self:GetRecord(entity)
    if ( !IsValid(client) or !record ) then return end

    bEditor = bEditor == true and self:CanEdit(client)

    self.viewers[client] = { entity = entity, bEditor = bEditor }
    SendState("marauth.vendor.open", client, entity, record, bEditor)
end

--- Sends the current state of a vendor to every player with a menu open on it.
---@realm server
---@param entity Entity
function VENDOR:Refresh(entity)
    local record = self:GetRecord(entity)
    if ( !record ) then return end

    for client, view in pairs(self.viewers) do
        if ( !IsValid(client) ) then
            self.viewers[client] = nil
            continue
        end

        if ( view.entity != entity ) then continue end

        local bEditor = view.bEditor and self:CanEdit(client)
        view.bEditor = bEditor

        SendState("marauth.vendor.update", client, entity, record, bEditor)
    end
end

--- Closes every open menu on a vendor, used when it is deleted or removed.
---@realm server
---@param entity Entity
function VENDOR:CloseViewers(entity)
    for client, view in pairs(self.viewers) do
        if ( view.entity != entity ) then continue end

        self.viewers[client] = nil

        if ( IsValid(client) ) then
            net.Start("marauth.vendor.close")
            net.Send(client)
        end
    end
end

--- Handles a player pressing Use on a vendor: checks range, character and access, then opens the shop. Staff with the vendor privilege skip the access list.
---@realm server
---@param client Player
---@param entity Entity
function VENDOR:HandleUse(client, entity)
    local bValid, reason = self:ValidateTarget(client, entity, MARAUTH_VENDOR_RANGE)
    if ( !bValid ) then
        if ( reason ) then client:Notify(reason, MARAUTH_TYPE_ALERT) end
        return
    end

    local character = client:GetCharacter()
    if ( !istable(character) ) then return end

    local record = self:GetRecord(entity)

    if ( !self:IsAllowed(record.config, character) and !self:CanEdit(client) ) then
        client:Notify(record.config.name .. " won't trade with you.", MARAUTH_TYPE_ALERT)
        return
    end

    local bAllowed, refusal = hook.Run("CanPlayerUseVendor", client, entity)
    if ( bAllowed == false ) then
        client:Notify(isstring(refusal) and refusal or "You can't trade right now.", MARAUTH_TYPE_ALERT)
        return
    end

    self:Open(client, entity, false)
end

--- Forgets a player's open vendor when their menus close.
---@realm server
---@param client Player
local function HandleClose(client)
    VENDOR.viewers[client] = nil
end

--- Opens the editor for a member of staff who asked for it through the context menu or the shop's edit button.
---@realm server
---@param client Player
---@param entity Entity
local function HandleRequestEdit(client, entity)
    if ( !VENDOR:CanEdit(client) ) then return end

    local bValid, reason = VENDOR:ValidateEdit(client, entity)
    if ( !bValid ) then
        if ( reason ) then client:Notify(reason, MARAUTH_TYPE_ALERT) end
        return
    end

    VENDOR:Open(client, entity, true)
end

net.Receive("marauth.vendor.close", function(len, client)
    HandleClose(client)
end)

net.Receive("marauth.vendor.requestEdit", function(len, client)
    HandleRequestEdit(client, net.ReadEntity())
end)
