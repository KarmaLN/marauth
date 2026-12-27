--- Server side of the vendor editor. Staff change one field per message; each field has its own validator, and nothing is written unless the validator accepts the value. Every accepted edit is saved and pushed to every open menu on that vendor.
---@realm server

local VENDOR = marauth.vendor

---@type table<string, fun(config: table, entity: Entity, a: any, b: any): boolean, string|nil, boolean|nil>
--- Field editors keyed by the edit name the client sends. Each returns success, a refusal reason, and whether the entity's appearance has to be reapplied.
local EDITORS = {}

--- Fields the World Editor owns on a vendor placed there.
local PLACEMENT_FIELDS = { name = true, description = true, model = true, skin = true }

--- Renames the vendor.
function EDITORS.name(config, entity, value)
    if ( !isstring(value) ) then return false, "Invalid name." end

    value = string.Trim(value)
    if ( value == "" or #value > MARAUTH_VENDOR_NAME_MAX ) then
        return false, "Names must be 1 to " .. MARAUTH_VENDOR_NAME_MAX .. " characters."
    end

    config.name = value

    return true, nil, true
end

--- Changes the nameplate subtitle shown under the vendor's name.
function EDITORS.description(config, entity, value)
    if ( !isstring(value) ) then return false, "Invalid description." end

    value = string.Trim(value)
    if ( #value > MARAUTH_VENDOR_DESCRIPTION_MAX ) then
        return false, "Descriptions are limited to " .. MARAUTH_VENDOR_DESCRIPTION_MAX .. " characters."
    end

    config.description = value

    return true, nil, true
end

--- Changes the vendor's model to an installed `.mdl`, resetting the skin.
function EDITORS.model(config, entity, value)
    if ( !isstring(value) ) then return false, "Invalid model." end

    value = string.lower(string.Trim(value))
    if ( value == "" or #value > MARAUTH_VENDOR_MODEL_MAX or !string.EndsWith(value, ".mdl") or string.find(value, "..", 1, true) ) then
        return false, "Enter a model path ending in .mdl."
    end

    if ( !util.IsValidModel(value) ) then return false, "That model isn't installed on the server." end

    config.model = value
    config.skin = 0

    return true, nil, true
end

--- Picks one of the current model's skins.
function EDITORS.skin(config, entity, value)
    if ( !VENDOR:IsFinite(value) ) then return false, "Invalid skin." end

    local count = math.max(1, entity:SkinCount())
    value = math.floor(value)

    if ( value < 0 or value >= count ) then
        return false, "This model has skins 0 to " .. ( count - 1 ) .. "."
    end

    config.skin = value

    return true, nil, true
end

--- Sets the fraction of the buy price paid to players who sell, from 0 to 1.
function EDITORS.sellScale(config, entity, value)
    if ( !VENDOR:IsFinite(value) or value < 0 or value > 1 ) then
        return false, "The sell ratio must be between 0 and 1."
    end

    config.sellScale = math.Round(value, 2)

    return true
end

--- Sets the vendor's funds; a negative value makes them unlimited.
function EDITORS.money(config, entity, value)
    if ( !VENDOR:IsFinite(value) ) then return false, "Invalid amount." end

    if ( value < 0 ) then
        config.money = nil
        return true
    end

    config.money = math.min(math.floor(value), MARAUTH_VENDOR_PRICE_MAX)

    return true
end

--- Ticks or unticks a faction on the access list.
function EDITORS.faction(config, entity, factionID, bAllowed)
    if ( !isstring(factionID) or !marauth.faction:Get(factionID) ) then return false, "Unknown faction." end

    config.factions[factionID] = bAllowed == true or nil

    return true
end

--- Ticks or unticks a class on the access list.
function EDITORS.class(config, entity, classID, bAllowed)
    if ( !isstring(classID) or !marauth.class:Get(classID) ) then return false, "Unknown class." end

    config.classes[classID] = bAllowed == true or nil

    return true
end

--- Lists an item for buying, selling or both; mode 0 unlists it.
function EDITORS.itemMode(config, entity, itemID, mode)
    if ( !VENDOR:IsValidItem(itemID) ) then return false, "Unknown item." end

    if ( mode == 0 ) then
        config.items[itemID] = nil
        return true
    end

    if ( !VENDOR:IsValidMode(mode) ) then return false, "Invalid trade mode." end

    local entry = config.items[itemID] or {}
    entry.mode = mode
    config.items[itemID] = entry

    return true
end

--- Sets a listed item's buy price; a negative value falls back to the item's own price.
function EDITORS.itemPrice(config, entity, itemID, price)
    local entry = isstring(itemID) and config.items[itemID] or nil
    if ( !entry ) then return false, "List the item before pricing it." end
    if ( !VENDOR:IsFinite(price) ) then return false, "Invalid price." end

    if ( price < 0 ) then
        entry.price = nil
        return true
    end

    entry.price = math.min(math.floor(price), MARAUTH_VENDOR_PRICE_MAX)

    return true
end

--- Sets a listed item's stock limit; below 1 makes its stock unlimited.
function EDITORS.itemMaxStock(config, entity, itemID, maxStock)
    local entry = isstring(itemID) and config.items[itemID] or nil
    if ( !entry ) then return false, "List the item before stocking it." end
    if ( !VENDOR:IsFinite(maxStock) ) then return false, "Invalid stock limit." end

    if ( maxStock < 1 ) then
        entry.maxStock = nil
        entry.stock = nil
        return true
    end

    entry.maxStock = math.min(math.floor(maxStock), MARAUTH_VENDOR_STOCK_MAX)
    entry.stock = math.Clamp(entry.stock or entry.maxStock, 0, entry.maxStock)

    return true
end

--- Sets how many of a limited item the vendor currently holds.
function EDITORS.itemStock(config, entity, itemID, stock)
    local entry = isstring(itemID) and config.items[itemID] or nil
    if ( !entry ) then return false, "List the item before stocking it." end
    if ( !entry.maxStock ) then return false, "Set a stock limit first." end
    if ( !VENDOR:IsFinite(stock) ) then return false, "Invalid stock." end

    entry.stock = math.Clamp(math.floor(stock), 0, entry.maxStock)

    return true
end

--- Applies one editor change to a vendor after checking the privilege, the target and the value.
---@realm server
---@param client Player
---@param entity Entity
---@param key string Field editor name.
---@param a any First value.
---@param b any Second value, for fields keyed by an item, faction or class.
---@return boolean bSuccess
---@return string|nil reason
function VENDOR:Edit(client, entity, key, a, b)
    local bValid, reason = self:ValidateEdit(client, entity)
    if ( !bValid ) then return false, reason end

    local editor = isstring(key) and EDITORS[key] or nil
    if ( !editor ) then return false, "Unknown setting." end

    local record = self:GetRecord(entity)
    if ( record.bWorldEditor and PLACEMENT_FIELDS[key] ) then return false, "This vendor was placed in the World Editor. Change that there." end

    local bAccepted, refusal, bAppearance = editor(record.config, entity, a, b)
    if ( !bAccepted ) then return false, refusal end

    if ( bAppearance ) then
        entity:ApplyConfig(record.config)
    end

    self:QueueSave()
    self:Refresh(entity)

    hook.Run("OnVendorEdited", client, entity, key)
    marauth.util:PrintDebug("[Vendors] " .. client:SteamName() .. " edited " .. key .. " on " .. tostring(entity.vendorID))

    return true
end

--- Receives one editor change and reports refusals back to the editor.
---@realm server
---@param client Player
---@param entity Entity
---@param key string
---@param a any
---@param b any
local function HandleEdit(client, entity, key, a, b)
    if ( !VENDOR:CanEdit(client) ) then return end

    local bSuccess, reason = VENDOR:Edit(client, entity, key, a, b)

    if ( !bSuccess ) then
        client:Notify(reason or "That change was refused.", MARAUTH_TYPE_ALERT, 4)

        if ( VENDOR:GetRecord(entity) ) then
            VENDOR:Refresh(entity)
        end
    end
end

--- Receives a delete request from the editor.
---@realm server
---@param client Player
---@param entity Entity
local function HandleDelete(client, entity)
    if ( !VENDOR:CanEdit(client) ) then return end

    local bValid, reason = VENDOR:ValidateEdit(client, entity)
    if ( bValid and VENDOR:GetRecord(entity).bWorldEditor ) then
        bValid, reason = false, "This vendor was placed in the World Editor. Delete it there."
    end

    if ( !bValid ) then
        if ( reason ) then client:Notify(reason, MARAUTH_TYPE_ALERT) end
        return
    end

    VENDOR:Delete(entity, client)
    client:Notify("Vendor deleted.", MARAUTH_TYPE_SUCCESS, 3)
end

net.Receive("marauth.vendor.edit", function(len, client)
    local entity = net.ReadEntity()
    local key = net.ReadString()
    local a = net.ReadType()
    local b = net.ReadType()

    HandleEdit(client, entity, key, a, b)
end)

net.Receive("marauth.vendor.delete", function(len, client)
    HandleDelete(client, net.ReadEntity())
end)
