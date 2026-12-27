--- The vendor shop: what the vendor sells on the left, what it buys on the right, the player's and the vendor's funds above. Rows read the player's money and inventory live, so buttons lock the moment a trade becomes impossible.
---@realm client

local kit = marauth.kit
local VENDOR = marauth.vendor

local FALLBACK_MODEL = "models/props_junk/cardboard_box004a.mdl"

--- Sorts listed item ids by display name.
---@param items table<string, table>
---@param filter fun(entry: table): boolean
---@return table ids
local function SortedIDs(items, filter)
    local ids = {}

    for itemID, entry in pairs(items or {}) do
        if ( filter(entry) and VENDOR:IsValidItem(itemID) ) then
            ids[#ids + 1] = itemID
        end
    end

    table.sort(ids, function(a, b)
        return VENDOR:GetItemName(a) < VENDOR:GetItemName(b)
    end)

    return ids
end

---@class marauth.vendor.shop.row : EditablePanel
--- One item in the shop: its model, name, price and stock, and a buy or sell button.
local ROW = {}

function ROW:Init()
    self:Dock(TOP)
    self:DockMargin(0, 0, 0, ScreenScale(1))
    self:SetTall(ScreenScale(18))

    self.icon = self:Add("SpawnIcon")
    self.icon:Dock(LEFT)
    self.icon:SetWide(ScreenScale(18))
    self.icon:SetMouseInputEnabled(false)

    self.row = self:Add("marauth.kit.row")
    self.row:Dock(FILL)
    self.row:SetFixedTall(ScreenScale(18))
    self.row:SetInset(ScreenScale(3))

    self.action = kit.Action(self.row, "Buy", function()
        self:Trade()
    end, { wide = ScreenScale(28) })
    self.action:SetTall(ScreenScale(10))
    self.row:AddTrailing(self.action)
end

--- Binds the row to an item of a vendor.
---@realm client
---@param shop Panel The owning shop panel.
---@param itemID string
---@param bSelling boolean True for the vendor's buying column, where the player sells.
function ROW:SetItem(shop, itemID, bSelling)
    self.shop = shop
    self.itemID = itemID
    self.bSelling = bSelling

    local definition = marauth.item:Get(itemID)
    local model = istable(definition) and isstring(definition.model) and definition.model != "" and definition.model or FALLBACK_MODEL

    if ( self.icon:GetModelName() != model ) then
        self.icon:SetModel(model)
    end

    self.action:SetAction(bSelling and "Sell" or "Buy", bSelling and MARAUTH_COLOR_WARNING or nil)

    local description = istable(definition) and ( isfunction(definition.GetDescription) and definition:GetDescription() or definition.description ) or nil
    kit.Tip(self.row, VENDOR:GetItemName(itemID), isstring(description) and description != "" and description or nil)

    self:Refresh()
end

--- Rereads the vendor entry and the player's state, updating the text and locking the button when the trade cannot happen.
---@realm client
function ROW:Refresh()
    local data = self.shop and self.shop.data
    local entry = data and data.items and data.items[self.itemID]
    if ( !entry ) then return end

    local price = self.bSelling and entry.sellPrice or entry.buyPrice
    local parts = { price > 0 and VENDOR:FormatMoney(price) or "Free" }

    if ( entry.maxStock ) then
        parts[#parts + 1] = ( entry.stock or 0 ) .. " / " .. entry.maxStock .. " in stock"
    end

    local owned = marauth.client:CountItem(self.itemID)
    self.row:SetInfo(VENDOR:GetItemName(self.itemID), table.concat(parts, "  ·  "))
    self.row:SetMeta(owned > 0 and ( owned .. " owned" ) or nil)

    self.action:SetLocked(!self:CanTrade(entry, price, owned))
end

--- Whether the trade this row offers could go through right now, from what the client knows. The server checks again.
---@realm client
---@param entry table
---@param price number
---@param owned number
---@return boolean bCan
function ROW:CanTrade(entry, price, owned)
    local character = marauth.client:GetCharacter()
    if ( !istable(character) ) then return false end

    if ( self.bSelling ) then
        if ( owned < 1 ) then return false end
        if ( entry.maxStock and ( entry.stock or 0 ) >= entry.maxStock ) then return false end
        if ( self.shop.data.money != nil and self.shop.data.money < price ) then return false end

        return true
    end

    if ( entry.maxStock and ( entry.stock or 0 ) < 1 ) then return false end
    if ( price > 0 and !character:HasCurrency(price) ) then return false end

    return true
end

--- Sends this row's trade to the server.
---@realm client
function ROW:Trade()
    if ( !IsValid(self.shop) or !IsValid(self.shop.entity) ) then return end

    if ( self.bSelling ) then
        VENDOR:RequestSell(self.shop.entity, self.itemID)
    else
        VENDOR:RequestBuy(self.shop.entity, self.itemID)
    end
end

--- Keeps the row in step with the player's money and inventory between server updates.
---@realm client
function ROW:Think()
    if ( ( self.nextRefresh or 0 ) > RealTime() ) then return end

    self.nextRefresh = RealTime() + 0.25
    self:Refresh()
end

vgui.Register("marauth.vendor.shop.row", ROW, "EditablePanel")

---@class marauth.vendor.shop : EditablePanel
--- Full-screen shop dialog for one vendor.
local PANEL = {}

function PANEL:Init()
    self:SetSize(ScrW(), ScrH())
    self:MakePopup()
    self:SetAlpha(0)
    self:AlphaTo(255, 0.2, 0)

    self.entity = nil
    self.data = nil
    self.signatures = {}

    self:BuildLayout()
end

--- Builds the frame, the header, the funds line and the two item columns.
---@realm client
function PANEL:BuildLayout()
    local padding = ScreenScale(10)

    self.frame = self:Add("EditablePanel")
    self.frame:SetSize(math.min(ScreenScale(420), ScrW() * 0.95), math.min(ScreenScale(270), ScrH() * 0.9))
    self.frame:Center()
    self.frame:DockPadding(padding, padding, padding, padding)
    self.frame.Paint = function(_, width, height)
        marauth.render.DrawBlur(0, 0, width, height)
        marauth.render.Draw(4, 0, 0, width, height, MARAUTH_COLOR_BLACK_90)
        marauth.render.DrawOutlined(4, 0, 0, width, height, MARAUTH_COLOR_WHITE_10, 1)
    end
    self.frame.OnMousePressed = function() end

    local header = self.frame:Add("EditablePanel")
    header:Dock(TOP)
    header:SetTall(ScreenScale(24))

    local actions = header:Add("EditablePanel")
    actions:Dock(RIGHT)
    actions:SetWide(ScreenScale(70))

    local close = actions:Add("marauth.kit.inline")
    close:Dock(RIGHT)
    close:SetAction("Close")
    close:SetCallback(function()
        self:Close()
    end)

    if ( VENDOR:CanEdit(marauth.client) ) then
        local edit = actions:Add("marauth.kit.inline")
        edit:Dock(RIGHT)
        edit:DockMargin(0, 0, ScreenScale(2), 0)
        edit:SetAction("Edit", MARAUTH_COLOR_WARNING)
        edit:SetCallback(function()
            VENDOR:RequestEdit(self.entity)
        end)
    end

    self.title = header:Add("marauth.kit.text")
    self.title:Dock(TOP)
    self.title:SetWrap(false)
    self.title:SetAutoStretchVertical(false)
    self.title:SetFont("marauth.kit.title")
    self.title:SetTextColor(MARAUTH_COLOR_WHITE)
    self.title:SetTall(ScreenScale(12))

    self.description = header:Add("marauth.kit.text")
    self.description:Dock(FILL)
    self.description:SetWrap(false)
    self.description:SetAutoStretchVertical(false)
    self.description:SetFont("marauth.kit.small")
    self.description:SetTextColor(MARAUTH_COLOR_WHITE_50)

    local funds = self.frame:Add("Panel")
    funds:Dock(TOP)
    funds:DockMargin(0, ScreenScale(2), 0, ScreenScale(4))
    funds:SetTall(ScreenScale(10))
    funds.Paint = function(_, width, height)
        self:PaintFunds(width, height)
    end

    local columns = self.frame:Add("EditablePanel")
    columns:Dock(FILL)

    self.sellColumn = self:BuildColumn(columns, "For sale")
    self.buyColumn = self:BuildColumn(columns, "Buying")

    columns.PerformLayout = function(_, width, height)
        local gap = ScreenScale(6)
        local half = math.floor(( width - gap ) / 2)

        self.sellColumn:SetPos(0, 0)
        self.sellColumn:SetSize(half, height)
        self.buyColumn:SetPos(half + gap, 0)
        self.buyColumn:SetSize(width - half - gap, height)
    end
end

--- Builds one captioned, scrolling item column.
---@realm client
---@param parent Panel
---@param caption string
---@return Panel column
function PANEL:BuildColumn(parent, caption)
    local column = parent:Add("EditablePanel")

    column.section = kit.Section(column, caption, { index = false })

    column.list = column:Add("marauth.scroller.vertical")
    column.list:Dock(FILL)

    return column
end

--- Draws the player's funds on the left and the vendor's on the right.
---@realm client
---@param width number
---@param height number
function PANEL:PaintFunds(width, height)
    local character = marauth.client:GetCharacter()
    local own = istable(character) and ( character:GetCurrency() or 0 ) or 0

    draw.SimpleText(kit.Spaced("Your funds"), "marauth.kit.meta", 0, height / 2, MARAUTH_COLOR_WHITE_40, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)

    local labelWide = kit.TextSize(kit.Spaced("Your funds"), "marauth.kit.meta")
    draw.SimpleText(VENDOR:FormatMoney(own), "marauth.kit.strong", labelWide + ScreenScale(4), height / 2, MARAUTH_COLOR_WHITE, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)

    if ( !self.data ) then return end

    local vendorFunds = self.data.money != nil and VENDOR:FormatMoney(self.data.money) or "Unlimited"
    local valueWide = kit.TextSize(vendorFunds, "marauth.kit.strong")

    draw.SimpleText(vendorFunds, "marauth.kit.strong", width, height / 2, MARAUTH_COLOR_WHITE, TEXT_ALIGN_RIGHT, TEXT_ALIGN_CENTER)
    draw.SimpleText(kit.Spaced("Vendor funds"), "marauth.kit.meta", width - valueWide - ScreenScale(4), height / 2, MARAUTH_COLOR_WHITE_40, TEXT_ALIGN_RIGHT, TEXT_ALIGN_CENTER)
end

--- Binds the shop to a vendor entity and its first state.
---@realm client
---@param entity Entity
---@param data table
function PANEL:SetVendor(entity, data)
    self.entity = entity
    self:SetData(data)
end

--- Applies a new vendor state. Columns whose item list is unchanged update their rows in place, so a trade does not reset the scroll position.
---@realm client
---@param data table
function PANEL:SetData(data)
    if ( !istable(data) ) then return end

    self.data = data
    self.title:SetText(data.name or MARAUTH_VENDOR_DEFAULT_NAME)
    self.description:SetText(data.description or "")

    self:FillColumn(self.sellColumn, SortedIDs(data.items, function(entry)
        return VENDOR:IsBuyable(entry)
    end), false)

    self:FillColumn(self.buyColumn, SortedIDs(data.items, function(entry)
        return VENDOR:IsSellable(entry)
    end), true)
end

--- Fills a column with rows for the given items, rebuilding only when the set of items changed.
---@realm client
---@param column Panel
---@param ids table
---@param bSelling boolean
function PANEL:FillColumn(column, ids, bSelling)
    local signature = table.concat(ids, "\n")
    column.section:SetTrailing(#ids .. ( #ids == 1 and " item" or " items" ))

    if ( column.signature == signature and istable(column.rows) ) then
        for _, row in ipairs(column.rows) do
            if ( IsValid(row) ) then row:Refresh() end
        end

        return
    end

    column.signature = signature
    column.rows = {}
    column.list:Clear()

    if ( IsValid(column.empty) ) then column.empty:Remove() end

    if ( #ids == 0 ) then
        column.empty = kit.Empty(column.list, "Nothing here", bSelling and "This vendor isn't buying anything." or "This vendor has nothing for sale.")
        column.empty:SetTall(ScreenScale(40))
        return
    end

    for _, itemID in ipairs(ids) do
        local row = column.list:Add("marauth.vendor.shop.row")
        row:SetItem(self, itemID, bSelling)
        column.rows[#column.rows + 1] = row
    end
end

--- Closes the shop when the vendor disappears, the player walks away, or Escape is pressed.
---@realm client
function PANEL:Think()
    if ( self.bClosing ) then return end

    local editor = VENDOR.editorPanel
    local bEditorOpen = IsValid(editor) and !editor.bClosing

    if ( !bEditorOpen and kit.TakeEscape() ) then
        self:Close()
        return
    end

    local entity = self.entity
    local range = MARAUTH_VENDOR_RANGE * 1.5

    if ( !IsValid(entity) or !IsValid(marauth.client) or marauth.client:GetPos():DistToSqr(entity:GetPos()) > range * range ) then
        self:Close()
    end
end

--- Dims the world behind the frame.
---@realm client
---@param width number
---@param height number
function PANEL:Paint(width, height)
    marauth.render.Draw(0, 0, 0, width, height, MARAUTH_COLOR_BLACK_40)
end

--- Closes the shop on a click outside the frame.
---@realm client
---@param code number
function PANEL:OnMousePressed(code)
    self:Close()
end

--- Closes the shop on Escape when the pause menu does not take it.
---@realm client
---@param code number
function PANEL:OnKeyCodePressed(code)
    if ( code == KEY_ESCAPE ) then self:Close() end
end

--- Fades the shop out and removes it.
---@realm client
---@param bSilent? boolean Skip telling the server, for closes the server asked for.
function PANEL:Close(bSilent)
    if ( self.bClosing ) then return end

    self.bClosing = true
    self:SetMouseInputEnabled(false)
    self:SetKeyboardInputEnabled(false)
    self:AlphaTo(0, 0.2, 0, function()
        if ( IsValid(self) ) then self:Remove() end
    end)

    if ( !bSilent ) then
        VENDOR:OnPanelClosed()
    end
end

vgui.Register("marauth.vendor.shop", PANEL, "EditablePanel")
