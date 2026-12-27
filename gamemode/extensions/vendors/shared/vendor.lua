--- Shared vendor rules: configuration shape, sanitising, prices, access and the projection sent to clients. Both realms run the same price and access maths so the menu shows exactly what the server will charge.
---@realm shared

local VENDOR = marauth.vendor

--- Whether a value is a finite number, rejecting NaN and the infinities a client could send.
---@realm shared
---@param value any
---@return boolean bFinite
function VENDOR:IsFinite(value)
    return isnumber(value) and value == value and value != math.huge and value != -math.huge
end

--- Whether a value is a valid trade mode constant.
---@realm shared
---@param mode any
---@return boolean bValid
function VENDOR:IsValidMode(mode)
    return mode == MARAUTH_VENDOR_MODE_BUY or mode == MARAUTH_VENDOR_MODE_SELL or mode == MARAUTH_VENDOR_MODE_BOTH
end

--- Whether an item id resolves to a registered, concrete item that a vendor may list. Base items are refused because they are templates, never handed out. They are looked up in the registry's own base list rather than through `isBase`, because every child item inherits `isBase = true` from its base through the metatable.
---@realm shared
---@param itemID any
---@return boolean bValid
function VENDOR:IsValidItem(itemID)
    if ( !isstring(itemID) or itemID == "" ) then return false end

    local definition = marauth.item:Get(itemID)

    return istable(definition) and definition.id == itemID and marauth.item.bases[itemID] == nil
end

--- Whether a player may place, edit and delete vendors.
---@realm shared
---@param client Player
---@return boolean bCanEdit
function VENDOR:CanEdit(client)
    return IsValid(client) and client:IsPlayer() and client:HasPrivilege(MARAUTH_PRIV_VENDOR_EDIT)
end

--- Whether a player is in the framework's Build Mode, where new vendors belong to the World Editor.
---@realm shared
---@param client Player
---@return boolean bBuilding
function VENDOR:IsBuilding(client)
    local BUILDER = marauth.builder

    return istable(BUILDER) and isfunction(BUILDER.RegisterEditorType) and BUILDER:IsBuilding(client)
end

--- Builds a fresh vendor configuration with every field at its default.
---@realm shared
---@return table config
function VENDOR:NewConfig()
    return {
        name        = MARAUTH_VENDOR_DEFAULT_NAME,
        description = "",
        model       = MARAUTH_VENDOR_DEFAULT_MODEL,
        skin        = 0,
        sellScale   = MARAUTH_VENDOR_DEFAULT_SELL_SCALE,
        money       = nil,
        factions    = {},
        classes     = {},
        items       = {},
    }
end

--- Rebuilds one listed item entry from untrusted data, or returns nil when it cannot be listed.
---@realm shared
---@param raw table
---@return table|nil entry `{ mode, price?, stock?, maxStock? }`.
function VENDOR:SanitizeEntry(raw)
    if ( !istable(raw) or !self:IsValidMode(raw.mode) ) then return nil end

    local entry = { mode = raw.mode }

    if ( self:IsFinite(raw.price) and raw.price >= 0 ) then
        entry.price = math.min(math.floor(raw.price), MARAUTH_VENDOR_PRICE_MAX)
    end

    if ( self:IsFinite(raw.maxStock) and raw.maxStock >= 1 ) then
        entry.maxStock = math.min(math.floor(raw.maxStock), MARAUTH_VENDOR_STOCK_MAX)
        entry.stock = self:IsFinite(raw.stock) and math.Clamp(math.floor(raw.stock), 0, entry.maxStock) or entry.maxStock
    end

    return entry
end

--- Rebuilds a configuration from untrusted data such as the saved file, keeping only valid fields. Items that are not registered right now are set aside in `missing` and saved again unchanged, so an item file that fails to load does not wipe them from every vendor.
---@realm shared
---@param raw any
---@return table config
function VENDOR:SanitizeConfig(raw)
    local config = self:NewConfig()
    if ( !istable(raw) ) then return config end

    if ( isstring(raw.name) and string.Trim(raw.name) != "" ) then
        config.name = string.sub(string.Trim(raw.name), 1, MARAUTH_VENDOR_NAME_MAX)
    end

    if ( isstring(raw.description) ) then
        config.description = string.sub(raw.description, 1, MARAUTH_VENDOR_DESCRIPTION_MAX)
    end

    if ( isstring(raw.model) and raw.model != "" and #raw.model <= MARAUTH_VENDOR_MODEL_MAX ) then
        config.model = raw.model
    end

    if ( self:IsFinite(raw.skin) and raw.skin >= 0 ) then
        config.skin = math.floor(raw.skin)
    end

    if ( self:IsFinite(raw.sellScale) ) then
        config.sellScale = math.Clamp(raw.sellScale, 0, 1)
    end

    if ( self:IsFinite(raw.money) and raw.money >= 0 ) then
        config.money = math.min(math.floor(raw.money), MARAUTH_VENDOR_PRICE_MAX)
    end

    for _, id in ipairs(istable(raw.factions) and raw.factions or {}) do
        if ( isstring(id) ) then config.factions[id] = true end
    end

    for _, id in ipairs(istable(raw.classes) and raw.classes or {}) do
        if ( isstring(id) ) then config.classes[id] = true end
    end

    for _, rawEntry in ipairs(istable(raw.items) and raw.items or {}) do
        if ( !istable(rawEntry) or !isstring(rawEntry.id) ) then continue end

        local entry = self:SanitizeEntry(rawEntry)
        if ( !entry ) then continue end

        if ( self:IsValidItem(rawEntry.id) ) then
            config.items[rawEntry.id] = entry
        else
            config.missing = config.missing or {}
            config.missing[rawEntry.id] = entry
        end
    end

    return config
end

--- Flattens a configuration into the saved shape. Item, faction and class keys become arrays, because the engine's JSON decoder turns numeric-looking string keys back into numbers.
---@realm shared
---@param config table
---@return table serialised
function VENDOR:SerializeConfig(config)
    local serialised = {
        name        = config.name,
        description = config.description,
        model       = config.model,
        skin        = config.skin,
        sellScale   = config.sellScale,
        money       = config.money,
        factions    = table.GetKeys(config.factions or {}),
        classes     = table.GetKeys(config.classes or {}),
        items       = {},
    }

    table.sort(serialised.factions)
    table.sort(serialised.classes)

    local entries = table.Copy(config.missing or {})
    for itemID, entry in pairs(config.items or {}) do
        entries[itemID] = entry
    end

    for itemID, entry in SortedPairs(entries) do
        serialised.items[#serialised.items + 1] = {
            id       = itemID,
            mode     = entry.mode,
            price    = entry.price,
            stock    = entry.stock,
            maxStock = entry.maxStock,
        }
    end

    return serialised
end

--- The price a player pays to buy one of an item: the authored price, else the item's own `price` field, else free.
---@realm shared
---@param config table
---@param itemID string
---@return number price
function VENDOR:GetBuyPrice(config, itemID)
    local entry = istable(config.items) and config.items[itemID] or nil
    if ( istable(entry) and isnumber(entry.price) ) then return entry.price end

    local definition = marauth.item:Get(itemID)
    if ( istable(definition) and self:IsFinite(definition.price) and definition.price > 0 ) then
        return math.floor(definition.price)
    end

    return 0
end

--- The amount a player receives for selling one of an item: the buy price scaled by the vendor's sell ratio, rounded down.
---@realm shared
---@param config table
---@param itemID string
---@return number price
function VENDOR:GetSellPrice(config, itemID)
    return math.floor(self:GetBuyPrice(config, itemID) * ( config.sellScale or MARAUTH_VENDOR_DEFAULT_SELL_SCALE ))
end

--- Whether players may buy this entry from the vendor.
---@realm shared
---@param entry table|nil
---@return boolean
function VENDOR:IsBuyable(entry)
    return istable(entry) and ( entry.mode == MARAUTH_VENDOR_MODE_BUY or entry.mode == MARAUTH_VENDOR_MODE_BOTH )
end

--- Whether players may sell this entry to the vendor.
---@realm shared
---@param entry table|nil
---@return boolean
function VENDOR:IsSellable(entry)
    return istable(entry) and ( entry.mode == MARAUTH_VENDOR_MODE_SELL or entry.mode == MARAUTH_VENDOR_MODE_BOTH )
end

--- Whether a character passes the vendor's access list. A vendor with no factions and no classes ticked trades with everyone; otherwise the character's faction or class must be ticked.
---@realm shared
---@param config table
---@param character table|nil
---@return boolean bAllowed
function VENDOR:IsAllowed(config, character)
    if ( !istable(character) ) then return false end

    local factions = config.factions or {}
    local classes = config.classes or {}

    if ( table.IsEmpty(factions) and table.IsEmpty(classes) ) then return true end

    local faction = character:GetFactionTable()
    if ( istable(faction) and factions[faction.id] ) then return true end

    local class = character:GetClassTable()
    if ( istable(class) and classes[class.id] ) then return true end

    return false
end

--- Builds what a client is shown. Shoppers get only listed items with their resolved prices; editors also get appearance and access fields.
---@realm shared
---@param config table
---@param bEditor boolean
---@return table projection
function VENDOR:Project(config, bEditor)
    local projection = {
        name        = config.name,
        description = config.description,
        sellScale   = config.sellScale,
        money       = config.money,
        items       = {},
    }

    for itemID, entry in pairs(config.items or {}) do
        projection.items[itemID] = {
            mode      = entry.mode,
            price     = entry.price,
            stock     = entry.stock,
            maxStock  = entry.maxStock,
            buyPrice  = self:GetBuyPrice(config, itemID),
            sellPrice = self:GetSellPrice(config, itemID),
        }
    end

    if ( bEditor ) then
        projection.model    = config.model
        projection.skin     = config.skin
        projection.factions = table.Copy(config.factions or {})
        projection.classes  = table.Copy(config.classes or {})
    end

    return projection
end

--- Returns the display name of an item id, falling back to the id itself.
---@realm shared
---@param itemID string
---@return string name
function VENDOR:GetItemName(itemID)
    local definition = marauth.item:Get(itemID)
    if ( !istable(definition) ) then return tostring(itemID) end

    return isfunction(definition.GetName) and definition:GetName() or definition.name or itemID
end

--- Formats an amount of the default currency with its symbol.
---@realm shared
---@param amount number
---@return string text
function VENDOR:FormatMoney(amount)
    return marauth.currency:Format(math.floor(amount or 0), true)
end
