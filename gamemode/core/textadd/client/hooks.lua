--- Drawing world text, the /textadd ghost and the /textremove radius lines, and following the chat entry for those previews.
---@realm client

local ADDON = ADDON
local WORLD_TEXT = marauth.worldText

local REMOVE_COLOR = Color(200, 30, 30)

--- Draws every text near the view, from /textadd and from the World Editor, plus the /textadd ghost where the player is looking.
---@realm client
---@param bDrawingDepth boolean
---@param bDrawingSkybox boolean
function ADDON:PostDrawTranslucentRenderables(bDrawingDepth, bDrawingSkybox)
    if ( bDrawingDepth or bDrawingSkybox ) then return end

    local client = marauth.client
    if ( !IsValid(client) ) then return end

    local preview = WORLD_TEXT.preview
    if ( preview and preview.markup ) then
        local position, angles = WORLD_TEXT:GetPlacement(client:GetEyeTraceNoCursor())

        if ( position ) then
            WORLD_TEXT:Draw(preview.markup, position, angles, preview.scale, 255)
        end
    end

    -- The view rather than the player, so the World Editor's camera sees the texts near it.
    local origin = EyePos()

    for _, entry in pairs(WORLD_TEXT.list) do
        if ( !entry.markup ) then continue end

        local alpha = WORLD_TEXT:GetFadeAlpha(entry.pos, origin)
        if ( alpha <= 0 ) then continue end

        WORLD_TEXT:Draw(entry.markup, entry.pos, entry.ang, entry.scale, alpha)
    end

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

--- While /textremove is typed, draws a line from the crosshair to every text it would remove and the count under the crosshair.
---@realm client
function ADDON:HUDPaint()
    local radius = WORLD_TEXT.removeRadius
    if ( !radius ) then return end

    local client = marauth.client
    if ( !IsValid(client) ) then return end

    local points = WORLD_TEXT:GetRemoveOrigins(client, client:GetEyeTraceNoCursor())
    local centerX, centerY = ScrW() * 0.5, ScrH() * 0.5
    local count = 0

    surface.SetDrawColor(REMOVE_COLOR)

    for _, entry in pairs(WORLD_TEXT.list) do
        if ( !WORLD_TEXT:IsWithin(entry, points, radius) ) then continue end

        local screen = entry.pos:ToScreen()
        if ( screen.visible ) then
            surface.DrawLine(centerX, centerY, screen.x, screen.y)
        end

        count = count + 1
    end

    if ( count == 0 ) then return end

    draw.SimpleText(tostring(count), "marauth.ui.header", centerX, centerY + 16, REMOVE_COLOR, TEXT_ALIGN_CENTER, TEXT_ALIGN_TOP)
end

--- Follows the chat entry for the previews.
---@realm client
---@param text string
function ADDON:ChatTextChanged(text)
    WORLD_TEXT:UpdateChatPreview(text)
end

--- Clears the previews when chat opens.
---@realm client
function ADDON:StartChat()
    WORLD_TEXT:ClearChatPreview()
end

--- Clears the previews when chat closes.
---@realm client
function ADDON:FinishChat()
    WORLD_TEXT:ClearChatPreview()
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
