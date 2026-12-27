--- Client side of custom wheel actions: runs `OnClient`, and tints a slice whose action has a `color`. The wheel draws every other slice itself. The layout numbers mirror the wheel's own (`addons/actionwheel/client/actionwheel.lua`), so a tinted slice lines up with its neighbours.
---@realm client

local ACTIONS = marauth.wheelActions
if ( !ACTIONS ) then return end

local ADDON = ADDON

local OUTER_RADIUS = 92
local INNER_RADIUS = 40
local HOVER_PUSH = 3
local SEGMENT_GAP = 1.6
local IDLE_FILL_ALPHA = 150
local HOVER_FILL_ALPHA = 235
local IDLE_TINT = 0.35

local spaced = {}

--- Letterspaces a caption once and caches it, like the wheel does.
---@param text string
---@return string
local function letterSpace(text)
    local cached = spaced[text]
    if ( !cached ) then
        cached = marauth.typography.LetterSpace(text)
        spaced[text] = cached
    end

    return cached
end

--- Draws a ring section with the framework renderer, as the wheel does.
local function drawArc(cx, cy, radius, thickness, startAngle, endAngle, rotation, color)
    marauth.render().Circle(cx, cy, radius * 2):Outline(thickness):Rotation(rotation):StartAngle(startAngle):EndAngle(endAngle):Color(color):Draw()
end

--- Whether black text reads better than white on a colour.
---@param color Color
---@return boolean
local function isLight(color)
    return color.r * 0.299 + color.g * 0.587 + color.b * 0.114 > 150
end

--- Returns the action currently chosen in a slice when it has a colour.
---@param wheel table
---@param segment table
---@return table|nil item
local function getColoredChoice(wheel, segment)
    local item = segment.items[math.Clamp(wheel.choice[segment.id] or 1, 1, #segment.items)]
    if ( item.bAction and IsColor(item.color) ) then return item end
end

--- Draws a coloured slice: a dark tint of the colour at rest that fills to the full colour as it is highlighted.
local function drawColoredSegment(wheel, cx, cy, index, segment, alpha, item)
    local color = item.color
    local step = 360 / #wheel.view
    local center = -90 + ( index - 1 ) * step
    local hover = wheel.hover[index] or 0
    local fade = alpha * wheel:GetReveal(index)

    local outer = ScreenScale(OUTER_RADIUS) + ScreenScale(HOVER_PUSH) * hover
    local inner = ScreenScale(INNER_RADIUS)
    local tint = Lerp(hover, IDLE_TINT, 1)
    local fill = Color(color.r * tint, color.g * tint, color.b * tint, Lerp(hover, IDLE_FILL_ALPHA, HOVER_FILL_ALPHA) * fade)

    drawArc(cx, cy, outer, outer - inner, ( index - 1 ) * step + SEGMENT_GAP * 0.5, index * step - SEGMENT_GAP * 0.5, 90 + step * 0.5, fill)

    local radians = math.rad(center)
    local middle = ( outer + inner ) * 0.5
    local x = cx + math.cos(radians) * middle
    local y = cy + math.sin(radians) * middle

    local captionInk = ( hover > 0.5 and isLight(color) ) and 0 or 255
    local nameColor = hover > 0.5 and Color(captionInk, captionInk, captionInk) or Color(( color.r + 255 ) * 0.5, ( color.g + 255 ) * 0.5, ( color.b + 255 ) * 0.5)

    draw.SimpleText(letterSpace(marauth.language:Translate(segment.name)), "marauth.actionwheel.segment", x, y - ScreenScale(3), Color(captionInk, captionInk, captionInk, Lerp(hover, 230, 255) * fade), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
    draw.SimpleText(marauth.language:Translate(item.name), "marauth.actionwheel.item", x, y + ScreenScale(4), ColorAlpha(nameColor, Lerp(hover, 200, 255) * fade), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
end

--- Redraws the centre tag of a coloured action in its colour, over the wheel's white tag.
local function drawColoredTag(cx, cy, alpha, item)
    local color = item.color
    local tag = letterSpace(item.kind)
    surface.SetFont("marauth.actionwheel.tag")

    local tagWidth, tagHeight = surface.GetTextSize(tag)
    local padding = ScreenScale(2)
    local tagX = cx - tagWidth * 0.5 - padding
    local tagY = cy + ScreenScale(7)
    local ink = isLight(color) and MARAUTH_COLOR_BLACK or MARAUTH_COLOR_WHITE

    marauth.render.Draw(0, tagX, tagY, tagWidth + padding * 2, tagHeight + padding, ColorAlpha(color, 235 * alpha))
    draw.SimpleText(tag, "marauth.actionwheel.tag", cx, tagY + ( tagHeight + padding ) * 0.5, ColorAlpha(ink, 255 * alpha), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
end

hook.Add("OnSchemaLoaded", "marauth.wheelActions.colors", function()
    ACTIONS:Wrap("DrawSegment", function(base)
        return function(wheel, cx, cy, index, segment, alpha)
            local item = getColoredChoice(wheel, segment)
            if ( !item ) then return base(wheel, cx, cy, index, segment, alpha) end

            drawColoredSegment(wheel, cx, cy, index, segment, alpha, item)
        end
    end)

    ACTIONS:Wrap("DrawCenter", function(base)
        return function(wheel, cx, cy, alpha)
            base(wheel, cx, cy, alpha)

            local segment = wheel:GetSelection()
            local item = segment and getColoredChoice(wheel, segment)
            if ( item ) then
                drawColoredTag(cx, cy, alpha, item)
            end
        end
    end)
end)

--- Runs a custom action's `OnClient` when the player picks it. The server checks the same pick and shows any refusal, so a refused one is only skipped here. The wheel can open in a vehicle but the server refuses actions there.
---@realm client
---@param item table|nil The picked wheel item, or nil when the wheel was closed without picking.
function ADDON:OnActionWheelClosed(item)
    if ( !item or !item.bAction or !item.OnClient ) then return end

    local client = marauth.client
    if ( client:InVehicle() or !ACTIONS:CanRun(client, item) ) then return end

    item.OnClient(client)
end
