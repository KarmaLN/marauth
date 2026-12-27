--- /textadd and /textremove, matching the Helix 3D Text plugin's commands.
---@realm shared

local WORLD_TEXT = marauth.worldText

marauth.command:Add("textadd", {
    displayName = "Add 3D Text",
    description = "Place text on the surface you are looking at. Quote text with spaces. Size defaults to 1; color is a name, r,g,b[,a] or #hex. Use \\n for a new line and <color=r,g,b> tags inline.",
    category = "Admin",
    privilege = MARAUTH_PRIV_WORLD_TEXT,
    bAllowConsole = false,
    arguments = {
        { name = "text", type = MARAUTH_TYPE.string },
        { name = "size", type = MARAUTH_TYPE.number, optional = true, default = MARAUTH_WORLD_TEXT_SIZE_DEFAULT, min = MARAUTH_WORLD_TEXT_SIZE_MIN, max = MARAUTH_WORLD_TEXT_SIZE_MAX },
        { name = "color", type = MARAUTH_TYPE.string, optional = true },
    },
    OnRun = function(definition, caller, text, size, colorText)
        text = string.Trim(text or "")
        if ( text == "" ) then return "You need to give some text." end
        if ( #text > MARAUTH_WORLD_TEXT_MAX_LENGTH ) then return "That text is too long (" .. MARAUTH_WORLD_TEXT_MAX_LENGTH .. " characters at most)." end

        local color
        if ( colorText ) then
            color = WORLD_TEXT:ParseColor(colorText)
            if ( !color ) then return "'" .. colorText .. "' is not a color. Use a name, r,g,b[,a] or #rrggbb." end
        end

        local position, angles = WORLD_TEXT:GetPlacement(caller:GetEyeTrace())
        if ( !position ) then return "Look at a surface to put the text on." end

        local id = WORLD_TEXT:Add(position, angles, text, WORLD_TEXT:SizeToScale(size), color, caller)

        if ( undo ) then
            undo.Create("marauth.worldText")
                undo.SetPlayer(caller)
                undo.SetCustomUndoText("Undone 3D Text")
                undo.AddFunction(function()
                    return WORLD_TEXT:Remove({ id }, caller) > 0
                end)
            undo.Finish()
        end

        return "You have added 3D text.", "placed 3D text"
    end,
})

marauth.command:Add("textremove", {
    displayName = "Remove 3D Text",
    description = "Remove all 3D text within a radius of where you are looking or where you are standing. Measured to the edge of the text, so a small radius works when you are on it. Text placed in the World Editor is deleted there.",
    category = "Admin",
    privilege = MARAUTH_PRIV_WORLD_TEXT,
    bAllowConsole = false,
    arguments = {
        { name = "radius", type = MARAUTH_TYPE.number, optional = true, default = MARAUTH_WORLD_TEXT_REMOVE_RADIUS, min = 1, max = MARAUTH_WORLD_TEXT_REMOVE_RADIUS_MAX },
    },
    OnRun = function(definition, caller, radius)
        radius = radius or MARAUTH_WORLD_TEXT_REMOVE_RADIUS

        local points = WORLD_TEXT:GetRemoveOrigins(caller, caller:GetEyeTrace())
        local count = WORLD_TEXT:RemoveNear(points, radius, caller)

        if ( count == 0 ) then
            if ( WORLD_TEXT:HasEntityNear(points, radius) ) then
                return "That text was placed in the World Editor. Delete it there."
            end

            return "There is no 3D text within " .. radius .. " units."
        end

        return "You have removed " .. count .. " 3D text(s).", "removed " .. count .. " 3D text(s)"
    end,
})
