--- Shared world text helpers: parsing the size and color arguments and placing text against the surface under the crosshair.
---@realm shared

local WORLD_TEXT = marauth.worldText

--- Turns a size argument into the 3D2D scale it draws at.
---@realm shared
---@param size? number Size as typed; defaults to `MARAUTH_WORLD_TEXT_SIZE_DEFAULT`.
---@return number scale
function WORLD_TEXT:SizeToScale(size)
    size = tonumber(size) or MARAUTH_WORLD_TEXT_SIZE_DEFAULT
    if ( size != size ) then size = MARAUTH_WORLD_TEXT_SIZE_DEFAULT end

    size = math.Clamp(size, MARAUTH_WORLD_TEXT_SIZE_MIN, MARAUTH_WORLD_TEXT_SIZE_MAX)

    return size * MARAUTH_WORLD_TEXT_SCALE_FACTOR
end

--- Parses a color argument: a name from `MARAUTH_WORLD_TEXT_COLORS`, `r,g,b`, `r,g,b,a`, `#rrggbb` or `#rrggbbaa`.
---@realm shared
---@param value? string
---@return table|nil color Plain `{ r, g, b, a }` table, or nil when the value is not a color.
function WORLD_TEXT:ParseColor(value)
    if ( !isstring(value) ) then return end

    value = string.lower(string.Trim(value))
    if ( value == "" ) then return end

    local named = MARAUTH_WORLD_TEXT_COLORS[value]
    if ( named ) then
        return { r = named[1], g = named[2], b = named[3], a = 255 }
    end

    local hex = string.match(value, "^#?(%x%x%x%x%x%x%x?%x?)$")
    if ( hex and ( #hex == 6 or #hex == 8 ) ) then
        return {
            r = tonumber(string.sub(hex, 1, 2), 16),
            g = tonumber(string.sub(hex, 3, 4), 16),
            b = tonumber(string.sub(hex, 5, 6), 16),
            a = #hex == 8 and tonumber(string.sub(hex, 7, 8), 16) or 255,
        }
    end

    local r, g, b, a = string.match(value, "^(%d+),(%d+),(%d+),?(%d*)$")
    if ( !r ) then return end

    return {
        r = math.Clamp(tonumber(r), 0, 255),
        g = math.Clamp(tonumber(g), 0, 255),
        b = math.Clamp(tonumber(b), 0, 255),
        a = a != "" and math.Clamp(tonumber(a), 0, 255) or 255,
    }
end

--- Returns where text placed from a trace sits and how it faces: flat on the hit surface, reading upright, nudged off the surface so it does not z-fight.
---@realm shared
---@param trace table Trace result.
---@return Vector|nil position Nil when the trace found no surface to put text on.
---@return Angle|nil angles
function WORLD_TEXT:GetPlacement(trace)
    if ( !trace.Hit or trace.HitSky or trace.HitNormal:IsZero() ) then return end

    local angles = trace.HitNormal:Angle()
    angles:RotateAroundAxis(angles:Up(), 90)
    angles:RotateAroundAxis(angles:Forward(), 90)

    return trace.HitPos + angles:Up() * 0.1, angles
end

--- Rough half width and half height of a text in world units, so distance checks can measure to the edge of the text instead of its center. Estimated from the character count, so the server (which cannot measure fonts) and the client agree.
---@realm shared
---@param text string
---@param scale number 3D2D scale.
---@return number halfWidth
---@return number halfHeight
function WORLD_TEXT:GetHalfExtents(text, scale)
    local body = string.gsub(text, "<[^>]*>", "")
    body = string.gsub(body, "\\n", "\n")

    local lines, longest = 0, 0
    for line in string.gmatch(body .. "\n", "(.-)\n") do
        lines = lines + 1
        longest = math.max(longest, utf8.len(line) or #line)
    end

    local halfPixel = MARAUTH_WORLD_TEXT_FONT_SIZE * scale * 0.5

    return longest * MARAUTH_WORLD_TEXT_CHAR_WIDTH * halfPixel, lines * halfPixel
end

--- Distance from a point to the nearest part of a text's drawn rectangle, 0 when the point is on the text.
---@realm shared
---@param record table `{ pos, ang, text, scale }`
---@param point Vector
---@return number distance
function WORLD_TEXT:DistanceTo(record, point)
    local offset = point - record.pos
    local halfWidth, halfHeight = self:GetHalfExtents(record.text, record.scale)

    local x = math.max(0, math.abs(offset:Dot(record.ang:Forward())) - halfWidth)
    local y = math.max(0, math.abs(offset:Dot(record.ang:Right())) - halfHeight)
    local z = offset:Dot(record.ang:Up())

    return math.sqrt(x * x + y * y + z * z)
end

--- The points /textremove measures from: where the player is looking, and their own feet and eyes, so standing next to a text catches it even while looking elsewhere.
---@realm shared
---@param client Player
---@param trace table Eye trace result.
---@return table points
function WORLD_TEXT:GetRemoveOrigins(client, trace)
    return { trace.HitPos, client:GetPos(), client:EyePos() }
end

--- Whether a text is within a radius of any of the given points.
---@realm shared
---@param record table
---@param points table List of vectors.
---@param radius number
---@return boolean
function WORLD_TEXT:IsWithin(record, points, radius)
    for _, point in ipairs(points) do
        if ( self:DistanceTo(record, point) <= radius ) then return true end
    end

    return false
end

--- Splits a partly typed argument tail into tokens the way the command parser does, keeping an unclosed quote as one token so the preview follows the text while it is typed.
---@realm shared
---@param raw string
---@return table tokens
function WORLD_TEXT:Tokenize(raw)
    local tokens = {}
    local current = ""
    local bQuoted = false

    for i = 1, #raw do
        local char = string.sub(raw, i, i)

        if ( char == "\"" ) then
            bQuoted = !bQuoted
        elseif ( char == " " and !bQuoted ) then
            if ( current != "" ) then
                tokens[#tokens + 1] = current
                current = ""
            end
        else
            current = current .. char
        end
    end

    if ( current != "" ) then
        tokens[#tokens + 1] = current
    end

    return tokens
end
