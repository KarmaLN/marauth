--- Client side of the vendor service: requests to the server and the routing of server state into the shop and editor panels.
---@realm client

local VENDOR = marauth.vendor

--- Asks the server to buy one of an item.
---@realm client
---@param entity Entity
---@param itemID string
function VENDOR:RequestBuy(entity, itemID)
    if ( !IsValid(entity) or !isstring(itemID) ) then return end

    net.Start("marauth.vendor.buy")
        net.WriteEntity(entity)
        net.WriteString(itemID)
    net.SendToServer()
end

--- Asks the server to sell one of an item.
---@realm client
---@param entity Entity
---@param itemID string
function VENDOR:RequestSell(entity, itemID)
    if ( !IsValid(entity) or !isstring(itemID) ) then return end

    net.Start("marauth.vendor.sell")
        net.WriteEntity(entity)
        net.WriteString(itemID)
    net.SendToServer()
end

--- Asks the server to open the editor on a vendor.
---@realm client
---@param entity Entity
function VENDOR:RequestEdit(entity)
    if ( !IsValid(entity) ) then return end

    net.Start("marauth.vendor.requestEdit")
        net.WriteEntity(entity)
    net.SendToServer()
end

--- Sends one editor change. Numeric sentinels stand in for "unset" because the server expects both values in order: a negative price or funds value means default or unlimited, a stock limit below 1 means unlimited, and mode 0 unlists an item.
---@realm client
---@param entity Entity
---@param key string Field editor name.
---@param a any
---@param b? any
function VENDOR:RequestChange(entity, key, a, b)
    if ( !IsValid(entity) or !isstring(key) ) then return end

    net.Start("marauth.vendor.edit")
        net.WriteEntity(entity)
        net.WriteString(key)
        net.WriteType(a)
        net.WriteType(b)
    net.SendToServer()
end

--- Asks the server to delete a vendor.
---@realm client
---@param entity Entity
function VENDOR:RequestDelete(entity)
    if ( !IsValid(entity) ) then return end

    net.Start("marauth.vendor.delete")
        net.WriteEntity(entity)
    net.SendToServer()
end

--- Tells the server the player has no vendor menu open any more, once neither the shop nor the editor is showing.
---@realm client
function VENDOR:OnPanelClosed()
    if ( IsValid(self.shopPanel) and !self.shopPanel.bClosing ) then return end
    if ( IsValid(self.editorPanel) and !self.editorPanel.bClosing ) then return end

    net.Start("marauth.vendor.close")
    net.SendToServer()
end

--- Closes both vendor panels without telling the server, for when the server closed them.
---@realm client
function VENDOR:CloseMenus()
    if ( IsValid(self.shopPanel) ) then self.shopPanel:Close(true) end
    if ( IsValid(self.editorPanel) ) then self.editorPanel:Close(true) end
end

--- Opens the shop or the editor with the state the server sent.
---@realm client
---@param entity Entity
---@param data table
---@param bEditor boolean
local function HandleOpen(entity, data, bEditor)
    if ( !IsValid(entity) or !istable(data) ) then return end

    if ( bEditor ) then
        if ( !IsValid(VENDOR.editorPanel) or VENDOR.editorPanel.entity != entity ) then
            if ( IsValid(VENDOR.editorPanel) ) then VENDOR.editorPanel:Close(true) end

            VENDOR.editorPanel = vgui.Create("marauth.vendor.editor")
        end

        VENDOR.editorPanel:SetVendor(entity, data)
    else
        if ( IsValid(VENDOR.shopPanel) ) then VENDOR.shopPanel:Close(true) end

        VENDOR.shopPanel = vgui.Create("marauth.vendor.shop")
        VENDOR.shopPanel:SetVendor(entity, data)
    end

    if ( IsValid(VENDOR.shopPanel) and VENDOR.shopPanel.entity == entity ) then
        VENDOR.shopPanel:SetData(data)
    end
end

--- Pushes fresh vendor state into whichever panels are showing that vendor.
---@realm client
---@param entity Entity
---@param data table
---@param bEditor boolean
local function HandleUpdate(entity, data, bEditor)
    if ( !IsValid(entity) or !istable(data) ) then return end

    if ( IsValid(VENDOR.shopPanel) and VENDOR.shopPanel.entity == entity ) then
        VENDOR.shopPanel:SetData(data)
    end

    if ( IsValid(VENDOR.editorPanel) and VENDOR.editorPanel.entity == entity ) then
        if ( bEditor ) then
            VENDOR.editorPanel:SetData(data)
        else
            VENDOR.editorPanel:Close(true)
        end
    end
end

net.Receive("marauth.vendor.open", function()
    local entity = net.ReadEntity()
    local data = net.ReadTable()
    local bEditor = net.ReadBool()

    HandleOpen(entity, data, bEditor)
end)

net.Receive("marauth.vendor.update", function()
    local entity = net.ReadEntity()
    local data = net.ReadTable()
    local bEditor = net.ReadBool()

    HandleUpdate(entity, data, bEditor)
end)

net.Receive("marauth.vendor.close", function()
    VENDOR:CloseMenus()
end)
