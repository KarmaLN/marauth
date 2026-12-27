--- Shared 3D text helpers: size, placement against a surface and rough bounds.
---@realm shared

local WORLD_TEXT = marauth.worldText

--- Turns a size into the 3D2D scale it draws at.
---@realm shared
---@param size? number Defaults to `MARAUTH_WORLD_TEXT_SIZE_DEFAULT`.
---@return number scale
function WORLD_TEXT:SizeToScale(size)
    size = tonumber(size) or MARAUTH_WORLD_TEXT_SIZE_DEFAULT
    if ( size != size ) then size = MARAUTH_WORLD_TEXT_SIZE_DEFAULT end

    size = math.Clamp(size, MARAUTH_WORLD_TEXT_SIZE_MIN, MARAUTH_WORLD_TEXT_SIZE_MAX)

    return size * MARAUTH_WORLD_TEXT_SCALE_FACTOR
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

--- Rough half width and half height of a text in world units, for its World Editor bounds. Estimated from the character count, so the server (which cannot measure fonts) and the client agree.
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
