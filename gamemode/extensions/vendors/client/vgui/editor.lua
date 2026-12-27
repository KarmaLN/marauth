--- The vendor editor: identity, trade settings and access on the left; every registered item on the right, with the selected item's mode, price and stock underneath. Each field sends its change when Enter is pressed or focus leaves it, and the server's reply refreshes every field that is not being typed in.
---@realm client

local kit = marauth.kit
local VENDOR = marauth.vendor

local ROW_LIMIT = 250

local MODE_CHOICES = {
    { id = 0, name = "Off", description = "Not listed at this vendor." },
    { id = MARAUTH_VENDOR_MODE_BUY, name = "Buy", description = "Players can buy this from the vendor." },
    { id = MARAUTH_VENDOR_MODE_SELL, name = "Sell", description = "Players can sell this to the vendor." },
    { id = MARAUTH_VENDOR_MODE_BOTH, name = "Both", description = "Players can buy and sell this." },
}

local MODE_LABELS = {
    [MARAUTH_VENDOR_MODE_BUY] = "Buy",
    [MARAUTH_VENDOR_MODE_SELL] = "Sell",
    [MARAUTH_VENDOR_MODE_BOTH] = "Buy & sell",
}

local DTEXTENTRY = baseclass.Get("DTextEntry")

--- Parses a typed number, returning nil for an empty or non-numeric field.
---@param text string
---@return number|nil value
local function ParseNumber(text)
    text = string.Trim(tostring(text or ""))
    if ( text == "" ) then return nil end

    return tonumber(text)
end

--- Makes a text entry call `onCommit(value)` when Enter is pressed or focus leaves it, once per distinct value until the server next refreshes the field.
---@param entry Panel A `DTextEntry`.
---@param onCommit fun(value: string)
local function BindCommit(entry, onCommit)
    local function Commit(this)
        local value = this:GetValue()
        if ( value == this.vendorLastCommit ) then return end

        this.vendorLastCommit = value
        onCommit(value)
    end

    entry.OnEnter = function(this)
        Commit(this)
    end

    entry.OnLoseFocus = function(this)
        Commit(this)
        DTEXTENTRY.OnLoseFocus(this)
    end
end

--- Sets an entry's text unless the user is typing in it.
---@param entry Panel
---@param text string
local function SetEntryText(entry, text)
    if ( !IsValid(entry) or entry:HasFocus() ) then return end

    entry.vendorLastCommit = nil

    if ( entry:GetValue() == text ) then return end

    entry:SetText(text)
end

---@class marauth.vendor.editor : EditablePanel
--- Controller docked inside a kit modal. `marauth.vendor.editorPanel` points at it while it is open.
local PANEL = {}

function PANEL:Init()
    self.entity = nil
    self.data = nil
    self.selectedItem = nil
    self.filter = "all"
    self.query = ""
    self.rows = {}

    self.modal = kit.Modal("Edit vendor", math.min(ScreenScale(460), ScrW() * 0.95), math.min(ScreenScale(300), ScrH() * 0.92))
    self.modal.OnClose = function()
        if ( self.bClosing ) then return end

        self.bClosing = true
        VENDOR:OnPanelClosed()
    end

    self:SetParent(self.modal)
    self:Dock(FILL)

    self.allItems = self:CollectItems()

    self.left = self:Add("marauth.scroller.vertical")
    self.right = self:Add("EditablePanel")

    self:BuildItems(self.right)
end

--- Splits the editor into a settings column and a wider items column.
---@realm client
---@param width number
---@param height number
function PANEL:PerformLayout(width, height)
    local gap = ScreenScale(8)
    local leftWide = math.floor(( width - gap ) * 0.42)

    self.left:SetPos(0, 0)
    self.left:SetSize(leftWide, height)
    self.right:SetPos(leftWide + gap, 0)
    self.right:SetSize(width - leftWide - gap, height)
end

--- Returns every item a vendor can list, sorted by display name.
---@realm client
---@return table items Array of `{ id, name, search }`.
function PANEL:CollectItems()
    local items = {}

    for itemID in pairs(marauth.item:GetAll()) do
        if ( !VENDOR:IsValidItem(itemID) ) then continue end

        local name = VENDOR:GetItemName(itemID)
        items[#items + 1] = { id = itemID, name = name, search = string.lower(name .. " " .. itemID) }
    end

    table.sort(items, function(a, b)
        return a.name < b.name
    end)

    return items
end

--- Sends one change for this editor's vendor.
---@realm client
---@param key string
---@param a any
---@param b? any
function PANEL:Change(key, a, b)
    VENDOR:RequestChange(self.entity, key, a, b)
end

--- Builds the name, description, model and skin fields.
---@realm client
---@param parent Panel
function PANEL:BuildIdentity(parent)
    self.nameEntry = kit.Field(parent, "Name", MARAUTH_VENDOR_DEFAULT_NAME)
    BindCommit(self.nameEntry, function(value)
        if ( self.data and string.Trim(value) != self.data.name ) then self:Change("name", value) end
    end)

    self.descriptionEntry = kit.Field(parent, "Description", "Shown under the name")
    BindCommit(self.descriptionEntry, function(value)
        if ( self.data and string.Trim(value) != ( self.data.description or "" ) ) then self:Change("description", value) end
    end)

    self.modelEntry = kit.Field(parent, "Model", MARAUTH_VENDOR_DEFAULT_MODEL, "Path of a model installed on the server, ending in .mdl.")
    BindCommit(self.modelEntry, function(value)
        if ( self.data and string.lower(string.Trim(value)) != self.data.model ) then self:Change("model", value) end
    end)

    local modelActions = kit.Actions(parent)
    kit.Action(modelActions, "Use my model", function()
        self:Change("model", marauth.client:GetModel())
    end, { tip = "Use my model", tipBody = "Copies the model your character is wearing." })

    self.skinEntry = kit.Field(parent, "Skin", "0")
    BindCommit(self.skinEntry, function(value)
        local skin = ParseNumber(value)
        if ( self.data and skin and skin != self.data.skin ) then self:Change("skin", skin) end
    end)
end

--- Builds the identity, trade, access and delete sections. The World Editor owns the identity and deletion of a vendor placed there, so those are left out.
---@realm client
---@param parent Panel
---@param bWorldEditor boolean
function PANEL:BuildGeneral(parent, bWorldEditor)
    kit.Section(parent, "Identity", { index = false })

    if ( bWorldEditor ) then
        kit.Body(parent, "This vendor was placed in the World Editor. Change its name, description, model and skin there, or delete it there.", MARAUTH_COLOR_WHITE_50, "marauth.kit.small")
    else
        self:BuildIdentity(parent)
    end

    kit.Section(parent, "Trade", { index = false })

    self.scaleEntry = kit.Field(parent, "Sell ratio", tostring(MARAUTH_VENDOR_DEFAULT_SELL_SCALE), "How much of the price players get back when they sell, from 0 to 1. 0.5 pays half.")
    BindCommit(self.scaleEntry, function(value)
        local scale = ParseNumber(value)
        if ( self.data and scale and scale != self.data.sellScale ) then self:Change("sellScale", scale) end
    end)

    local fundsRow = parent:Add("Panel")
    fundsRow:Dock(TOP)
    fundsRow:DockMargin(0, ScreenScale(2), 0, ScreenScale(2))
    fundsRow:SetTall(ScreenScale(8))

    local fundsLabel = fundsRow:Add("marauth.kit.text")
    fundsLabel:Dock(FILL)
    fundsLabel:SetWrap(false)
    fundsLabel:SetAutoStretchVertical(false)
    fundsLabel:SetFont("marauth.kit.small")
    fundsLabel:SetTextColor(MARAUTH_COLOR_WHITE_70)
    fundsLabel:SetText("Limited funds")
    kit.Tip(fundsLabel, "Limited funds", "When on, buying adds to the vendor's funds and selling is refused once they run out.")

    self.fundsToggle = fundsRow:Add("marauth.kit.toggle")
    self.fundsToggle:Dock(RIGHT)
    self.fundsToggle.OnValueChanged = function(_, bValue)
        self:Change("money", bValue and ( ParseNumber(self.fundsEntry:GetValue()) or 0 ) or -1)
    end

    self.fundsEntry = kit.Field(parent, "Funds", "Unlimited")
    BindCommit(self.fundsEntry, function(value)
        local amount = ParseNumber(value)
        if ( self.data and self.data.money != nil and amount and amount != self.data.money ) then self:Change("money", math.max(0, amount)) end
    end)

    kit.Section(parent, "Access", { index = false })
    kit.Body(parent, "Tick factions or classes to restrict trading to them. With nothing ticked, everyone may trade.", MARAUTH_COLOR_WHITE_50, "marauth.kit.small")

    kit.Caption(parent, "Factions")
    self:BuildAccessChips(parent, marauth.faction:GetAll(), "faction", "factions")

    kit.Caption(parent, "Classes")
    self:BuildAccessChips(parent, marauth.class:GetAll(), "class", "classes")

    if ( bWorldEditor ) then return end

    kit.Section(parent, "Vendor", { index = false })

    local dangerActions = kit.Actions(parent)
    kit.Action(dangerActions, "Delete vendor", function()
        kit.Confirm("Delete vendor", "This removes the vendor and its items, prices and stock from the map. It cannot be undone.", "Delete", MARAUTH_COLOR_ERROR, function()
            VENDOR:RequestDelete(self.entity)
        end)
    end, { accent = MARAUTH_COLOR_ERROR })
end

--- Builds a wrapping set of chips that tick factions or classes on the access list.
---@realm client
---@param parent Panel
---@param definitions table Array of faction or class tables.
---@param key string Edit name, `faction` or `class`.
---@param dataKey string Field of the projection holding the ticked ids.
function PANEL:BuildAccessChips(parent, definitions, key, dataKey)
    local layout = parent:Add("DIconLayout")
    layout:Dock(TOP)
    layout:DockMargin(0, ScreenScale(1), 0, ScreenScale(4))
    layout:SetSpaceX(ScreenScale(2))
    layout:SetSpaceY(ScreenScale(2))

    local count = 0

    for _, definition in ipairs(definitions or {}) do
        if ( !istable(definition) or !isstring(definition.id) ) then continue end

        local id = definition.id
        local label = definition.name or id

        if ( key == "class" ) then
            local faction = marauth.faction:GetByIndex(definition.faction)
            if ( istable(faction) ) then label = label .. " (" .. ( faction.name or faction.id ) .. ")" end
        end

        local chip = layout:Add("marauth.kit.choice")
        chip:SetChoice(label, IsColor(definition.color) and definition.color or nil)

        chip.Think = function(this)
            this:SetSelected(self.data != nil and istable(self.data[dataKey]) and self.data[dataKey][id] == true)
        end

        chip.DoClick = function(this)
            self:Change(key, id, !this:GetSelected())
        end

        count = count + 1
    end

    if ( count == 0 ) then
        kit.Body(parent, "None registered.", MARAUTH_COLOR_WHITE_30, "marauth.kit.small")
    end
end

--- Builds the search, filter, item list and the selected item's controls.
---@realm client
---@param parent Panel
function PANEL:BuildItems(parent)
    kit.Section(parent, "Items", { index = false })

    kit.Search(parent, "Search items", function(query)
        self.query = string.lower(query)
        self:RebuildList()
    end)

    kit.ChoiceRow(parent, {
        { id = "all", name = "All items" },
        { id = "listed", name = "Listed here" },
    }, {
        getSelected = function()
            return self.filter
        end,
        setSelected = function(id)
            if ( self.filter == id ) then return end

            self.filter = id
            self:RebuildList()
        end,
    })

    self.detail = parent:Add("EditablePanel")
    self.detail:Dock(BOTTOM)
    self.detail:DockMargin(0, ScreenScale(4), 0, 0)
    self.detail:SetTall(ScreenScale(66))
    self.detail.Paint = function(_, width)
        kit.Rule(0, 0, width, MARAUTH_COLOR_WHITE_10)
    end

    self.list = parent:Add("marauth.scroller.vertical")
    self.list:Dock(FILL)

    self:BuildDetail(self.detail)
end

--- Builds the selected item's mode chips and its price and stock fields.
---@realm client
---@param parent Panel
function PANEL:BuildDetail(parent)
    parent:DockPadding(0, ScreenScale(4), 0, 0)

    self.detailTitle = parent:Add("marauth.kit.text")
    self.detailTitle:Dock(TOP)
    self.detailTitle:SetWrap(false)
    self.detailTitle:SetAutoStretchVertical(false)
    self.detailTitle:SetTall(ScreenScale(10))
    self.detailTitle:SetFont("marauth.kit.strong")
    self.detailTitle:SetTextColor(MARAUTH_COLOR_WHITE)
    self.detailTitle:SetText("Select an item to list it")

    self.modeRow = kit.ChoiceRow(parent, MODE_CHOICES, {
        getSelected = function()
            local entry = self:GetSelectedEntry()
            return entry and entry.mode or 0
        end,
        setSelected = function(mode)
            if ( !self.selectedItem ) then return end

            self:Change("itemMode", self.selectedItem, mode)
        end,
    })

    local fields = parent:Add("Panel")
    fields:Dock(TOP)
    fields:SetTall(ScreenScale(24))

    local columns = {}
    for i = 1, 3 do
        columns[i] = fields:Add("Panel")
    end

    fields.PerformLayout = function(_, width, height)
        local gap = ScreenScale(4)
        local third = math.floor(( width - gap * 2 ) / 3)

        for i = 1, 3 do
            columns[i]:SetPos(( third + gap ) * ( i - 1 ), 0)
            columns[i]:SetSize(third, height)
        end
    end

    self.priceEntry = kit.Field(columns[1], "Price", "Default", "Leave empty to use the item's own price.")
    BindCommit(self.priceEntry, function(value)
        local entry = self:GetSelectedEntry()
        if ( !entry ) then return end

        local price = ParseNumber(value)
        if ( price == nil and entry.price != nil ) then
            self:Change("itemPrice", self.selectedItem, -1)
        elseif ( price != nil and price != entry.price ) then
            self:Change("itemPrice", self.selectedItem, math.max(0, price))
        end
    end)

    self.maxStockEntry = kit.Field(columns[2], "Stock limit", "Unlimited", "Leave empty for unlimited stock.")
    BindCommit(self.maxStockEntry, function(value)
        local entry = self:GetSelectedEntry()
        if ( !entry ) then return end

        local maxStock = ParseNumber(value)
        if ( maxStock == nil and entry.maxStock != nil ) then
            self:Change("itemMaxStock", self.selectedItem, 0)
        elseif ( maxStock != nil and maxStock != entry.maxStock ) then
            self:Change("itemMaxStock", self.selectedItem, maxStock)
        end
    end)

    self.stockEntry = kit.Field(columns[3], "In stock", "—", "How many the vendor holds now. Buying takes one, selling adds one.")
    BindCommit(self.stockEntry, function(value)
        local entry = self:GetSelectedEntry()
        if ( !entry or !entry.maxStock ) then return end

        local stock = ParseNumber(value)
        if ( stock != nil and stock != entry.stock ) then self:Change("itemStock", self.selectedItem, stock) end
    end)

    self:RefreshDetail()
end

--- Returns the vendor entry of the selected item, or nil when it is not listed.
---@realm client
---@return table|nil entry
function PANEL:GetSelectedEntry()
    if ( !self.selectedItem or !self.data or !istable(self.data.items) ) then return end

    return self.data.items[self.selectedItem]
end

--- Binds the editor to a vendor entity and its first state.
---@realm client
---@param entity Entity
---@param data table
function PANEL:SetVendor(entity, data)
    self.entity = entity
    self:SetData(data)
end

--- Applies a new vendor state to every field that is not being typed in, then refreshes the item list and the selected item.
---@realm client
---@param data table
function PANEL:SetData(data)
    if ( !istable(data) ) then return end

    if ( !self.data ) then
        self:BuildGeneral(self.left, data.bWorldEditor == true)
    end

    local bListedChanged = !self.data or table.Count(self.data.items or {}) != table.Count(data.items or {})
    self.data = data

    SetEntryText(self.nameEntry, data.name or "")
    SetEntryText(self.descriptionEntry, data.description or "")
    SetEntryText(self.modelEntry, data.model or "")
    SetEntryText(self.skinEntry, tostring(data.skin or 0))
    SetEntryText(self.scaleEntry, tostring(data.sellScale or MARAUTH_VENDOR_DEFAULT_SELL_SCALE))

    self.fundsToggle:SetValue(data.money != nil, true)
    self.fundsEntry:SetEnabled(data.money != nil)
    SetEntryText(self.fundsEntry, data.money != nil and tostring(data.money) or "")

    if ( bListedChanged and self.filter == "listed" ) then
        self:RebuildList()
    elseif ( table.IsEmpty(self.rows) ) then
        self:RebuildList()
    else
        self:RefreshRows()
    end

    self:RefreshDetail()
end

--- Builds the text shown under an item's name in the list.
---@realm client
---@param itemID string
---@return string|nil secondary
---@return string|nil meta
function PANEL:DescribeItem(itemID)
    local entry = self.data and self.data.items and self.data.items[itemID]
    if ( !entry ) then return nil, nil end

    local parts = { VENDOR:FormatMoney(entry.buyPrice or 0) }

    if ( entry.mode != MARAUTH_VENDOR_MODE_BUY ) then
        parts[#parts + 1] = "pays " .. VENDOR:FormatMoney(entry.sellPrice or 0)
    end

    if ( entry.maxStock ) then
        parts[#parts + 1] = ( entry.stock or 0 ) .. "/" .. entry.maxStock
    end

    return table.concat(parts, "  ·  "), MODE_LABELS[entry.mode]
end

--- Rebuilds the item list for the current search and filter.
---@realm client
function PANEL:RebuildList()
    if ( !IsValid(self.list) ) then return end

    self.list:Clear()
    self.rows = {}

    local shown = 0
    local matched = 0

    for _, item in ipairs(self.allItems) do
        if ( self.query != "" and !string.find(item.search, self.query, 1, true) ) then continue end
        if ( self.filter == "listed" and !( self.data and self.data.items and self.data.items[item.id] ) ) then continue end

        matched = matched + 1
        if ( shown >= ROW_LIMIT ) then continue end

        local itemID = item.id
        local secondary, meta = self:DescribeItem(itemID)
        local row = kit.Row(self.list, item.name, secondary, {
            meta = meta,
            accent = meta and MARAUTH_COLOR_WHITE or MARAUTH_COLOR_WHITE_60,
            bSelected = itemID == self.selectedItem,
            onClick = function()
                self:SelectItem(itemID)
            end,
        })

        self.rows[itemID] = row
        shown = shown + 1
    end

    if ( matched == 0 ) then
        local body = "Nothing matches that search."

        if ( #self.allItems == 0 ) then
            body = "No sellable items were found (" .. table.Count(marauth.item:GetAll()) .. " registered, " .. table.Count(marauth.item.bases) .. " of them bases)."
        elseif ( self.filter == "listed" ) then
            body = "Nothing is listed yet. Pick an item under All items and give it a mode."
        end

        local empty = kit.Empty(self.list, "No items", body)
        empty:SetTall(ScreenScale(40))
    elseif ( matched > shown ) then
        kit.Body(self.list, "Showing " .. shown .. " of " .. matched .. ". Search to narrow the list.", MARAUTH_COLOR_WHITE_30, "marauth.kit.small")
    end
end

--- Updates the text of the rows already in the list without rebuilding it.
---@realm client
function PANEL:RefreshRows()
    for itemID, row in pairs(self.rows) do
        if ( !IsValid(row) ) then continue end

        local secondary, meta = self:DescribeItem(itemID)
        row:SetInfo(VENDOR:GetItemName(itemID), secondary, meta and MARAUTH_COLOR_WHITE or MARAUTH_COLOR_WHITE_60)
        row:SetMeta(meta)
        row:SetSelected(itemID == self.selectedItem)
    end
end

--- Selects an item for the detail controls below the list.
---@realm client
---@param itemID string
function PANEL:SelectItem(itemID)
    self.priceEntry:KillFocus()
    self.maxStockEntry:KillFocus()
    self.stockEntry:KillFocus()

    self.selectedItem = itemID

    for id, row in pairs(self.rows) do
        if ( IsValid(row) ) then row:SetSelected(id == itemID) end
    end

    self:RefreshDetail()
end

--- Shows the selected item's current settings in the detail controls. Fields being typed in are left alone.
---@realm client
function PANEL:RefreshDetail()
    local itemID = self.selectedItem
    local entry = self:GetSelectedEntry()
    local bListed = entry != nil

    self.modeRow:SetVisible(itemID != nil)
    self.priceEntry:SetEnabled(bListed)
    self.maxStockEntry:SetEnabled(bListed)
    self.stockEntry:SetEnabled(bListed and entry.maxStock != nil)

    if ( !itemID ) then
        self.detailTitle:SetText("Select an item to list it")
        return
    end

    self.detailTitle:SetText(VENDOR:GetItemName(itemID) .. "  ·  " .. itemID)

    local definition = marauth.item:Get(itemID)
    local defaultPrice = istable(definition) and VENDOR:IsFinite(definition.price) and definition.price > 0 and math.floor(definition.price) or 0
    self.priceEntry:SetPlaceholderText("Default " .. VENDOR:FormatMoney(defaultPrice))

    SetEntryText(self.priceEntry, bListed and entry.price != nil and tostring(entry.price) or "")
    SetEntryText(self.maxStockEntry, bListed and entry.maxStock != nil and tostring(entry.maxStock) or "")
    SetEntryText(self.stockEntry, bListed and entry.maxStock != nil and tostring(entry.stock or 0) or "")
end

--- Closes the editor when the vendor disappears or Escape is pressed.
---@realm client
function PANEL:Think()
    if ( self.bClosing ) then return end

    if ( kit.TakeEscape() ) then
        self:Close()
        return
    end

    if ( !IsValid(self.entity) ) then
        self:Close(true)
    end
end

--- Closes the editor's dialog.
---@realm client
---@param bSilent? boolean Skip telling the server, for closes the server asked for.
function PANEL:Close(bSilent)
    if ( self.bClosing ) then return end

    self.bClosing = true

    if ( IsValid(self.modal) ) then
        self.modal:Close()
    end

    if ( !bSilent ) then
        VENDOR:OnPanelClosed()
    end
end

vgui.Register("marauth.vendor.editor", PANEL, "EditablePanel")
