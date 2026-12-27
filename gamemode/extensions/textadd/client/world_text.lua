--- Client side of 3D text: its font, parsing it into markup and drawing it.
---@realm client

local WORLD_TEXT = marauth.worldText

--- Builds the world text font from the current settings. Fixed pixel height on purpose: 3D2D text must be the same size in the world on every resolution, so this font is not run through `marauth.fonts`, which scales by screen height.
---@realm client
function WORLD_TEXT:CreateFont()
    surface.CreateFont(MARAUTH_WORLD_TEXT_FONT, {
        font = MARAUTH_WORLD_TEXT_FONT_FACE,
        size = MARAUTH_WORLD_TEXT_FONT_SIZE,
        extended = true,
        antialias = true,
        weight = 500,
    })
end

WORLD_TEXT:CreateFont()

-- The schema's config loads after this extension, so build the font again once it has, in case the schema changed the face or size.
hook.Add("OnSchemaLoaded", "marauth.worldText.font", function()
    marauth.worldText:CreateFont()
end)

--- Draws one markup run with a one-pixel drop shadow, as Helix does. The markup has already applied the horizontal alignment to `x`; `WORLD_TEXT:Draw` takes care of the vertical one.
---@param text string
---@param font string
---@param x number
---@param y number
---@param color table
---@param alignX number
---@param alignY number
---@param alpha? number
local function DrawShadowedText(text, font, x, y, color, alignX, alignY, alpha)
    alpha = ( alpha or 255 ) * ( ( color.a or 255 ) / 255 )

    surface.SetFont(font)

    surface.SetTextPos(x + 1, y + 1)
    surface.SetTextColor(0, 0, 0, alpha)
    surface.DrawText(text)

    surface.SetTextPos(x, y)
    surface.SetTextColor(color.r or 255, color.g or 255, color.b or 255, alpha)
    surface.DrawText(text)
end

--- Parses text into a drawable markup object. A literal `\n` becomes a line break and the color wraps the whole text, so inline `<color>` tags still win.
---@realm client
---@param text string
---@param color? table `{ r, g, b, a }`
---@return table|nil markup Nil when the markup could not be parsed.
function WORLD_TEXT:GenerateMarkup(text, color)
    local body = ( string.gsub(text, "\\n", "\n") )

    if ( istable(color) ) then
        body = string.format("<color=%d,%d,%d,%d>%s</color>", color.r or 255, color.g or 255, color.b or 255, color.a or 255, body)
    end

    local bOk, object = pcall(marauth.markup.Parse, marauth.markup, "<font=" .. MARAUTH_WORLD_TEXT_FONT .. ">" .. body)
    if ( !bOk or !object ) then return end

    -- A run without a line height would error on every frame it is drawn.
    for _, block in ipairs(object.blocks) do
        if ( block.text and !block.height ) then return end
    end

    object.onDrawText = DrawShadowedText

    return object
end

--- Draws a parsed text centered on a point.
---@realm client
---@param markup table
---@param position Vector
---@param angles Angle
---@param scale number 3D2D scale.
---@param alpha number
function WORLD_TEXT:Draw(markup, position, angles, scale, alpha)
    cam.Start3D2D(position, angles, scale)
        markup:draw(0, markup:GetHeight() * -0.5, TEXT_ALIGN_CENTER, TEXT_ALIGN_TOP, alpha)
    cam.End3D2D()
end

--- Returns how opaque a text is from the current view, with the Helix distance fade.
---@realm client
---@param position Vector
---@param origin Vector
---@return number alpha 0 when it should not be drawn.
function WORLD_TEXT:GetFadeAlpha(position, origin)
    local distance = position:DistToSqr(origin)
    if ( distance > MARAUTH_WORLD_TEXT_DRAW_DISTANCE_SQR ) then return 0 end

    return math.Clamp(( 1 - ( distance - MARAUTH_WORLD_TEXT_FADE_START_SQR ) / MARAUTH_WORLD_TEXT_FADE_RANGE_SQR ) * 255, 0, 255)
end
