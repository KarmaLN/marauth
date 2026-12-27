--- Restyles `marauth.inventory.grid`, the panel behind the backpack and opened containers. The framework marks cells only with faint corner ticks; this draws a dark backing, a line round every cell and a lighter fill behind items. An item larger than one cell gets a single box round its whole footprint. Only the look changes: clicks, drags and the drop preview are still the framework's own.
---@realm client

-- Opacity of each part, 0 to 255. Raise these for a stronger grid.
local BACKING_ALPHA = 110
local LINE_ALPHA = 60
local BORDER_ALPHA = 120
local ITEM_ALPHA = 14

--- Splits the grid into the boxes to draw: one for each item footprint, then one for each cell left empty.
---@realm client
---@param inventory table
---@return table boxes List of `{ x, y, width, height, bItem }` in cells, zero-based.
local function buildBoxes(inventory)
    local boxes, covered = {}, {}

    for _, entry in pairs(inventory.items) do
        local x, y = istable(entry) and tonumber(entry.x), istable(entry) and tonumber(entry.y)

        -- Stacked items share a cell, so only the first of a stack adds a box.
        if ( x and y and !covered[x .. "," .. y] ) then
            local definition = marauth.item:Get(entry.class)
            local width = definition and tonumber(definition.width) or 1
            local height = definition and tonumber(definition.height) or 1

            for column = x, x + width - 1 do
                for row = y, y + height - 1 do
                    covered[column .. "," .. row] = true
                end
            end

            boxes[#boxes + 1] = { x = x - 1, y = y - 1, width = width, height = height, bItem = true }
        end
    end

    for column = 1, inventory.width do
        for row = 1, inventory.height do
            if ( !covered[column .. "," .. row] ) then
                boxes[#boxes + 1] = { x = column - 1, y = row - 1, width = 1, height = 1 }
            end
        end
    end

    return boxes
end

local function drawRect(x, y, width, height, shade, alpha)
    marauth.render().Rect(x, y, width, height):Color(shade, shade, shade, alpha):Draw()
end

local function install()
    local PANEL = vgui.GetControlTable("marauth.inventory.grid")
    if ( !PANEL ) then return end

    PANEL.BaseRefresh = PANEL.BaseRefresh or PANEL.Refresh

    function PANEL:Refresh()
        self:BaseRefresh()

        local inventory = self.boundInventory
        self.gridBoxes = istable(inventory) and istable(inventory.items) and buildBoxes(inventory) or nil
    end

    function PANEL:Paint(width, height)
        if ( !self.gridBoxes ) then return end

        local wide, tall = self:GetGridBounds()
        if ( wide <= 0 or tall <= 0 ) then return end

        wide, tall = math.min(math.floor(wide), width), math.min(math.floor(tall), height)

        local slotSize = self:CalcSlotSize()
        local thickness = math.max(1, math.floor(ScreenScale(0.35)))

        drawRect(0, 0, wide, tall, 0, BACKING_ALPHA)

        -- Each box draws only its left and top line, so neighbours never double up. The outer border closes the rest.
        for _, box in ipairs(self.gridBoxes) do
            local x, y = math.floor(box.x * slotSize), math.floor(box.y * slotSize)
            local boxWide = math.floor(( box.x + box.width ) * slotSize) - x
            local boxTall = math.floor(( box.y + box.height ) * slotSize) - y

            if ( box.bItem ) then
                drawRect(x, y, boxWide, boxTall, 255, ITEM_ALPHA)
            end

            if ( box.x > 0 ) then
                drawRect(x, y, thickness, boxTall, 255, LINE_ALPHA)
            end

            if ( box.y > 0 ) then
                -- Starts past the left line so the corner is not drawn twice.
                local inset = box.x > 0 and thickness or 0
                drawRect(x + inset, y, boxWide - inset, thickness, 255, LINE_ALPHA)
            end
        end

        drawRect(0, 0, wide, thickness, 255, BORDER_ALPHA)
        drawRect(0, tall - thickness, wide, thickness, 255, BORDER_ALPHA)
        drawRect(0, thickness, thickness, tall - thickness * 2, 255, BORDER_ALPHA)
        drawRect(wide - thickness, thickness, thickness, tall - thickness * 2, 255, BORDER_ALPHA)
    end
end

install()

-- A Lua refresh of the grid's file registers the panel again without this.
hook.Add("OnSchemaLoaded", "marauth.inventoryGrid", install)
