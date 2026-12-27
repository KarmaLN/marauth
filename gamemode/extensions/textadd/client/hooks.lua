--- Drawing 3D text and laying it against surfaces in the World Editor.
---@realm client

local ADDON = ADDON
local WORLD_TEXT = marauth.worldText

--- Draws every text near the view, fading with distance.
---@realm client
---@param bDrawingDepth boolean
---@param bDrawingSkybox boolean
function ADDON:PostDrawTranslucentRenderables(bDrawingDepth, bDrawingSkybox)
    if ( bDrawingDepth or bDrawingSkybox ) then return end

    -- The view rather than the player, so the World Editor's camera sees the texts near it.
    local origin = EyePos()

    for entity in pairs(WORLD_TEXT.entities) do
        if ( !IsValid(entity) or entity:IsDormant() ) then continue end

        local position = entity:GetPos()
        local alpha = WORLD_TEXT:GetFadeAlpha(position, origin)
        if ( alpha <= 0 ) then continue end

        local markup = entity:GetMarkup()
        if ( !markup ) then continue end

        WORLD_TEXT:Draw(markup, position, entity:GetAngles(), entity:GetTextScale(), alpha)
    end
end

--- Lays 3D text flat against the surface under the cursor while it is being placed in the World Editor.
---@realm client
---@param view Panel
---@param origin Vector
---@param direction Vector
---@param draft? table
---@return Vector|nil position
---@return Angle|nil angles
---@return boolean|nil bAttached
function ADDON:MarauthBuilderGetPlacementPoint(view, origin, direction, draft)
    if ( view.kind != "perspective" or !draft or !draft.bPlacement ) then return end

    local record = draft.records and draft.records[1]
    if ( !record or record.class != MARAUTH_WORLD_TEXT_CLASS ) then return end

    local position, angles = WORLD_TEXT:GetPlacement(util.TraceLine({
        start = origin,
        endpos = origin + direction * 32768,
        mask = MASK_SOLID,
        filter = marauth.builder.editor.IsSurfaceEntity,
    }))
    if ( !position ) then return end

    return position, angles, true
end
