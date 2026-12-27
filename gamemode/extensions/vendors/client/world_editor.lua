--- The "Edit items and access" button shown in the World Editor's properties while one vendor is selected.
---@realm client

local VENDOR = marauth.vendor

--- Returns the World Editor's record of the selected vendor, or nil unless exactly one vendor is selected.
---@realm client
---@return table|nil record
function VENDOR:GetSelectedPlacement()
    local EDITOR = marauth.builder.editor
    local targets = EDITOR:GetTargets()
    if ( #targets != 1 ) then return end

    local record = EDITOR:GetRecord(targets[1].collection, targets[1].id)
    if ( !record or record.class != "marauth_vendor" ) then return end

    return record
end

--- Shows or hides the button to match the current selection.
---@realm client
function VENDOR:UpdatePlacementButton()
    local EDITOR = marauth.builder and marauth.builder.editor
    local inspector = EDITOR and IsValid(EDITOR.frame) and EDITOR.frame.inspector
    if ( !IsValid(inspector) ) then return end

    local bVisible = self:CanEdit(marauth.client) and self:GetSelectedPlacement() != nil
    local button = inspector.vendorButton

    if ( !IsValid(button) ) then
        if ( !bVisible ) then return end

        button = inspector:Add("marauth.builder.editor.action")
        button:Dock(TOP)
        button:SetZPos(1)
        button:SetGlyph("properties")
        button:SetAction("Edit items and access")
        button:SetCallback(function()
            local record = self:GetSelectedPlacement()
            local entity = record and Entity(record.entity or 0)

            if ( !IsValid(entity) or entity:GetClass() != "marauth_vendor" ) then
                EDITOR:SetStatus("Move the camera closer to this vendor first.", false)
                return
            end

            self:RequestEdit(entity)
        end)

        inspector.vendorButton = button
    end

    button:SetVisible(bVisible)
    inspector:InvalidateLayout()
end
