--- Registry and drawing for the lines under the player nameplate. The layout mirrors `marauth.nameplate:Draw`, so the lines start under the faction subtitle and share its fade. This file draws no lines of its own.
---
--- Add a line from any client (`cl_`) file, in the schema or in any addon. Registering through the hook works no matter which file loads first:
--- ```lua
--- hook.Add("RegisterNameplateLines", "my.addon", function(details)
---     details:AddLine("restrained", {
---         order = 400, -- lower draws higher up
---         Build = function(entity, character)
---             if ( !entity:IsRestrained() ) then return end -- return nothing to skip the line
---
---             return "Restrained", Color(220, 80, 80) -- text, colour (optional), icon path or IMaterial (optional)
---         end
---     })
--- end)
--- ```
--- A file that is sure to load after this one may call `marauth.nameplateDetails:AddLine(...)` directly. `PopulateNameplateDetails(entity, character, lines)` still runs after the registered lines, for edits to the finished list.
---@realm client

local ADDON = ADDON
local DETAILS = marauth.nameplateDetails

local FONT = "marauth.nameplate.faction"

local materials = {}
local cached = { entity = NULL, lines = {}, nextBuild = 0 }
local drawColor = Color(255, 255, 255)
local sorted = nil
local bRegistered = false

--- Returns a cached material for an icon path, or nil for a missing icon. Lines may pass either a path or an `IMaterial`.
---@realm client
---@param path string|IMaterial|nil
---@return IMaterial|nil
function DETAILS:GetMaterial(path)
    if ( type(path) == "IMaterial" ) then return path end
    if ( !isstring(path) or path == "" ) then return nil end

    local material = materials[path]
    if ( material == nil ) then
        material = Material(path, "smooth mips")
        if ( material:IsError() ) then material = false end
        materials[path] = material
    end

    return material or nil
end

--- Registers a line, or replaces the line with the same id.
---@realm client
---@param id string Unique id of the line.
---@param data table `{ order = number, Build = function(entity, character) return text, color, icon end }`. `order` defaults to 1000.
function DETAILS:AddLine(id, data)
    if ( !isstring(id) or !istable(data) or !isfunction(data.Build) ) then
        marauth.util:PrintError("nameplateDetails:AddLine needs a string id and a table with a Build function.")
        return
    end

    data.id = id
    data.order = tonumber(data.order) or 1000

    self.registry[id] = data
    sorted = nil
    cached.nextBuild = 0
end

--- Removes a registered line.
---@realm client
---@param id string
function DETAILS:RemoveLine(id)
    self.registry[id] = nil
    sorted = nil
    cached.nextBuild = 0
end

--- Returns a registered line by id.
---@realm client
---@param id string
---@return table|nil
function DETAILS:GetLine(id)
    return self.registry[id]
end

--- Asks every file for its lines again on the next build, through `RegisterNameplateLines(details)`.
---@realm client
function DETAILS:Invalidate()
    bRegistered = false
    sorted = nil
    cached.nextBuild = 0
end

--- Fires `RegisterNameplateLines` once, the first time lines are needed, so files that loaded before this one still get to register.
---@realm client
function DETAILS:Register()
    if ( bRegistered ) then return end
    bRegistered = true

    hook.Run("RegisterNameplateLines", self)
end

--- Returns the registered lines sorted by order, then id.
---@realm client
---@return table
function DETAILS:GetSorted()
    self:Register()

    if ( !sorted ) then
        sorted = {}

        for _, data in pairs(self.registry) do
            sorted[#sorted + 1] = data
        end

        table.sort(sorted, function(a, b)
            if ( a.order != b.order ) then return a.order < b.order end
            return a.id < b.id
        end)
    end

    return sorted
end

--- Builds the detail lines for a player. Each line is `{ text, color, icon }`; `PopulateNameplateDetails(entity, character, lines)` can add, change or remove lines afterwards.
---@realm client
---@param entity Player
---@return table lines
function DETAILS:Build(entity)
    local lines = {}
    local character = entity:GetCharacter()
    if ( !character ) then return lines end

    local registered = self:GetSorted()
    for i = 1, #registered do
        local data = registered[i]
        local bOk, text, color, icon = pcall(data.Build, entity, character)

        if ( !bOk ) then
            marauth.util:PrintError("Nameplate line \"" .. data.id .. "\" errored: " .. tostring(text))
        elseif ( text != nil and text != false and text != "" ) then
            lines[#lines + 1] = { id = data.id, text = tostring(text), color = color, icon = self:GetMaterial(icon) }
        end
    end

    hook.Run("PopulateNameplateDetails", entity, character, lines)

    return lines
end

--- Returns the lines of the player on the plate, rebuilt every `MARAUTH_NAMEPLATE_DETAILS_INTERVAL` seconds or at once when the plate moves to someone else.
---@realm client
---@param entity Player
---@return table lines
function DETAILS:GetLines(entity)
    local now = RealTime()
    if ( cached.entity != entity or now >= cached.nextBuild ) then
        cached.entity = entity
        cached.lines = self:Build(entity)
        cached.nextBuild = now + MARAUTH_NAMEPLATE_DETAILS_INTERVAL
    end

    return cached.lines
end

--- Whether the lines should be drawn for the current plate. Fires `ShouldDrawNameplateDetails(entity)`; return false to hide them.
---@realm client
---@param cache table `MARAUTH_NAMEPLATE_CACHE`.
---@return boolean
function DETAILS:ShouldDraw(cache)
    if ( !marauth.option:Get("nameplate.details", true) ) then return false end
    if ( cache.alpha <= 0 or !cache.name ) then return false end

    local entity = cache.entity
    if ( !IsValid(entity) or !entity:IsPlayer() or entity == marauth.client ) then return false end

    return hook.Run("ShouldDrawNameplateDetails", entity) != false
end

--- Draws the lines under the nameplate in 3D2D, using the framework's anchor, angle, scale and fade.
---@realm client
function DETAILS:Draw()
    if ( !IsValid(marauth.client) or !marauth.nameplate ) then return end

    local cache = MARAUTH_NAMEPLATE_CACHE
    if ( !istable(cache) or !self:ShouldDraw(cache) ) then return end

    local entity = cache.entity
    local lines = self:GetLines(entity)
    if ( !lines[1] ) then return end

    local position = marauth.nameplate:GetDrawPosition(entity)
    local angle = Angle(0, EyeAngles().y, 0)

    angle:RotateAroundAxis(angle:Forward(), 90)
    angle:RotateAroundAxis(angle:Right(), 90)

    local alpha = 255 * cache.alpha
    local iconSize = ScreenScale(24)
    local spacing = ScreenScale(MARAUTH_NAMEPLATE_DETAILS_SPACING)
    local x = ScreenScale(32)
    local y = iconSize / 2

    if ( cache.icon ) then
        x = x + iconSize + ScreenScale(4)
    end

    if ( cache.subtitle ) then
        surface.SetFont("marauth.nameplate.faction")
        local _, subtitleHeight = surface.GetTextSize(cache.subtitle)
        y = y + subtitleHeight
    end

    surface.SetFont(FONT)
    local _, lineHeight = surface.GetTextSize("Ag")

    cam.IgnoreZ(true)
    cam.Start3D2D(position, angle, 0.0625)
        for i = 1, #lines do
            local line = lines[i]
            local color = IsColor(line.color) and line.color or MARAUTH_NAMEPLATE_DETAILS_COLOR
            local textX = x

            y = y + spacing

            if ( line.icon ) then
                surface.SetDrawColor(255, 255, 255, alpha)
                surface.SetMaterial(line.icon)
                surface.DrawTexturedRect(textX, y, lineHeight, lineHeight)

                textX = textX + lineHeight + ScreenScale(2)
            end

            drawColor.r, drawColor.g, drawColor.b, drawColor.a = color.r, color.g, color.b, alpha
            draw.SimpleText(tostring(line.text or ""), FONT, textX, y, drawColor, TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)

            y = y + lineHeight
        end
    cam.End3D2D()
    cam.IgnoreZ(false)
end

--- Draws the detail lines after the world, the same pass the framework draws its nameplate in.
---@realm client
function ADDON:PostDrawTranslucentRenderables(bDepth, bSky, bSky3D)
    if ( bSky or bSky3D ) then return end

    DETAILS:Draw()
end

--- A Lua refresh may have changed a file that registers lines, so ask every file for its lines again before the next draw.
---@realm client
function ADDON:OnReloaded()
    DETAILS:Invalidate()
end
