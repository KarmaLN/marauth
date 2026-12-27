--- Buying from and selling to vendors. Every check the menu shows is repeated here, and every step that can fail runs before the step that would be hard to undo: money is taken before an item is given, and an item is taken before money is paid, with a refund if the second half fails.
---@realm server

local VENDOR = marauth.vendor

--- Runs the checks every trade shares: a live vendor in range, an active character, the access list and the `CanPlayerTradeVendor` hook.
---@realm server
---@param client Player
---@param entity Entity
---@param itemID any
---@param bSelling boolean
---@return table|nil record
---@return table|nil character
---@return table|nil entry
---@return string|nil reason
function VENDOR:PrepareTrade(client, entity, itemID, bSelling)
    local bValid, reason = self:ValidateTarget(client, entity, MARAUTH_VENDOR_RANGE)
    if ( !bValid ) then return nil, nil, nil, reason end

    local character = client:GetCharacter()
    if ( !istable(character) or !client:Alive() ) then return nil, nil, nil, "You can't trade right now." end

    local record = self:GetRecord(entity)

    if ( !self:IsAllowed(record.config, character) and !self:CanEdit(client) ) then
        return nil, nil, nil, record.config.name .. " won't trade with you."
    end

    if ( !isstring(itemID) or !self:IsValidItem(itemID) ) then return nil, nil, nil, "Unknown item." end

    local entry = record.config.items[itemID]

    if ( bSelling and !self:IsSellable(entry) ) then return nil, nil, nil, record.config.name .. " isn't buying that." end
    if ( !bSelling and !self:IsBuyable(entry) ) then return nil, nil, nil, record.config.name .. " doesn't sell that." end

    local bAllowed, refusal = hook.Run("CanPlayerTradeVendor", client, entity, itemID, bSelling)
    if ( bAllowed == false ) then
        return nil, nil, nil, isstring(refusal) and refusal or "You can't trade that right now."
    end

    return record, character, entry
end

--- Buys one of an item from a vendor.
---@realm server
---@param client Player
---@param entity Entity
---@param itemID string
---@return boolean bSuccess
---@return string|nil reason
function VENDOR:Buy(client, entity, itemID)
    local record, character, entry, reason = self:PrepareTrade(client, entity, itemID, false)
    if ( !record ) then return false, reason end

    if ( entry.maxStock and ( entry.stock or 0 ) < 1 ) then return false, record.config.name .. " is out of that." end
    if ( !client:HasSpaceFor(itemID, 1) ) then return false, "You don't have room for that." end

    local price = self:GetBuyPrice(record.config, itemID)

    if ( price > 0 ) then
        if ( !character:HasCurrency(price) ) then return false, "You can't afford that." end
        if ( !character:TakeCurrency(price, nil, "vendor purchase") ) then return false, "The payment didn't go through." end
    end

    local bGiven = client:GiveItem(itemID, 1)

    if ( !bGiven ) then
        if ( price > 0 ) then character:GiveCurrency(price, nil, "vendor refund") end

        return false, "You don't have room for that."
    end

    if ( entry.maxStock ) then
        entry.stock = math.max(0, ( entry.stock or 0 ) - 1)
    end

    if ( record.config.money != nil ) then
        record.config.money = math.min(record.config.money + price, MARAUTH_VENDOR_PRICE_MAX)
    end

    self:QueueSave()
    self:Refresh(entity)

    hook.Run("OnPlayerTradedVendor", client, entity, itemID, false, price)
    marauth.util:PrintDebug("[Vendors] " .. client:SteamName() .. " bought " .. itemID .. " for " .. price .. " from " .. tostring(entity.vendorID))

    return true, "You bought " .. self:GetItemName(itemID) .. ( price > 0 and ( " for " .. self:FormatMoney(price) ) or "" ) .. "."
end

--- Sells one of an item to a vendor.
---@realm server
---@param client Player
---@param entity Entity
---@param itemID string
---@return boolean bSuccess
---@return string|nil reason
function VENDOR:Sell(client, entity, itemID)
    local record, character, entry, reason = self:PrepareTrade(client, entity, itemID, true)
    if ( !record ) then return false, reason end

    if ( client:CountItem(itemID) < 1 ) then return false, "You don't have any to sell." end
    if ( entry.maxStock and ( entry.stock or 0 ) >= entry.maxStock ) then return false, record.config.name .. " doesn't need any more of that." end

    local price = self:GetSellPrice(record.config, itemID)

    if ( record.config.money != nil and record.config.money < price ) then
        return false, record.config.name .. " can't afford that."
    end

    if ( !client:TakeItem(itemID, 1) ) then return false, "You don't have any to sell." end

    if ( price > 0 and !character:GiveCurrency(price, nil, "vendor sale") ) then
        client:GiveItem(itemID, 1)

        return false, "The payment didn't go through."
    end

    if ( entry.maxStock ) then
        entry.stock = math.min(entry.maxStock, ( entry.stock or 0 ) + 1)
    end

    if ( record.config.money != nil ) then
        record.config.money = math.max(0, record.config.money - price)
    end

    self:QueueSave()
    self:Refresh(entity)

    hook.Run("OnPlayerTradedVendor", client, entity, itemID, true, price)
    marauth.util:PrintDebug("[Vendors] " .. client:SteamName() .. " sold " .. itemID .. " for " .. price .. " to " .. tostring(entity.vendorID))

    return true, "You sold " .. self:GetItemName(itemID) .. ( price > 0 and ( " for " .. self:FormatMoney(price) ) or "" ) .. "."
end

--- Receives a purchase request and tells the player how it went.
---@realm server
---@param client Player
---@param entity Entity
---@param itemID string
local function HandleBuy(client, entity, itemID)
    local bSuccess, message = VENDOR:Buy(client, entity, itemID)

    if ( isstring(message) ) then
        client:Notify(message, bSuccess and MARAUTH_TYPE_SUCCESS or MARAUTH_TYPE_ALERT, 3)
    end
end

--- Receives a sale request and tells the player how it went.
---@realm server
---@param client Player
---@param entity Entity
---@param itemID string
local function HandleSell(client, entity, itemID)
    local bSuccess, message = VENDOR:Sell(client, entity, itemID)

    if ( isstring(message) ) then
        client:Notify(message, bSuccess and MARAUTH_TYPE_SUCCESS or MARAUTH_TYPE_ALERT, 3)
    end
end

net.Receive("marauth.vendor.buy", function(len, client)
    local entity = net.ReadEntity()
    local itemID = net.ReadString()

    HandleBuy(client, entity, itemID)
end)

net.Receive("marauth.vendor.sell", function(len, client)
    local entity = net.ReadEntity()
    local itemID = net.ReadString()

    HandleSell(client, entity, itemID)
end)
