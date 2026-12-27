--- Registers 3D text with the World Editor. Deferred to `OnSchemaLoaded` so the schema's config is applied first; a Lua refresh registers straight away.
---@realm shared

local WORLD_TEXT = marauth.worldText

-- A networked string holds at most 511 bytes.
local MAX_NETWORKED_LENGTH = 511

local DEFAULT_TEXT = "New text"

--- Returns a record's text and size, falling back to what a new text starts with.
---@param record table Authored layout record.
---@return string text
---@return number size
local function GetRecordValues(record)
    local values = record.dupe and record.dupe.DT or {}

    return values.WorldText or DEFAULT_TEXT, values.WorldTextSize or MARAUTH_WORLD_TEXT_SIZE_DEFAULT
end

--- Adds 3D text to the World Editor's catalogue with its text, size and color fields. Does nothing on a framework without the World Editor.
local function RegisterEditorType()
    local BUILDER = marauth.builder
    if ( !istable(BUILDER) or !isfunction(BUILDER.RegisterEditorType) ) then return end

    if ( SERVER and isfunction(BUILDER.RegisterAdapter) ) then
        BUILDER:RegisterAdapter(MARAUTH_WORLD_TEXT_CLASS, { dataTables = { "WorldText", "WorldTextSize" }, bPreservePhysics = true })
    end

    BUILDER:RegisterEditorType("world_text", {
        label = "3D Text",
        classes = { [MARAUTH_WORLD_TEXT_CLASS] = true },
        bTransformOnly = true,
        operations = { resize = false },
        catalogue = {
            { id = "text", name = "3D Text", class = MARAUTH_WORLD_TEXT_CLASS, defaults = { worldText = DEFAULT_TEXT } },
        },
        fields = {
            { id = "worldText", label = "Text", type = "string", path = "dupe.DT.WorldText", maximum = math.min(MARAUTH_WORLD_TEXT_MAX_LENGTH, MAX_NETWORKED_LENGTH), default = DEFAULT_TEXT },
            { id = "worldTextSize", label = "Size", type = "number", path = "dupe.DT.WorldTextSize", minimum = MARAUTH_WORLD_TEXT_SIZE_MIN, maximum = MARAUTH_WORLD_TEXT_SIZE_MAX, default = MARAUTH_WORLD_TEXT_SIZE_DEFAULT },
            { id = "worldTextColor", label = "Color", type = "color", path = "appearance.color", default = Color(255, 255, 255) },
        },
        GetPreviewGeometry = function(record)
            local text, size = GetRecordValues(record)
            local halfWidth, halfHeight = WORLD_TEXT:GetHalfExtents(text, WORLD_TEXT:SizeToScale(size))

            return { mins = Vector(-halfWidth, -halfHeight, -0.1), maxs = Vector(halfWidth, halfHeight, 1), parts = {} }
        end,
        Validate = function(record)
            if ( string.Trim(( GetRecordValues(record) )) == "" ) then
                return false, "3D text cannot be blank. Delete it instead."
            end

            return true
        end,
    })
end

RegisterEditorType()
hook.Add("OnSchemaLoaded", "marauth.worldText.editor", RegisterEditorType)
