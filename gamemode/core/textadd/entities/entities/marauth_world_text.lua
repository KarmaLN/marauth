--- A 3D text placed in the World Editor, which owns and saves it. It is invisible and not solid: the client draws its text beside the /textadd ones, in the addon's `PostDrawTranslucentRenderables`. The cube model exists only so the engine transmits the entity.
---@class marauth_world_text : ENT
ENT.Type = "anim"
ENT.Base = "base_anim"
ENT.PrintName = "3D Text"
ENT.Author = "KarmaLN"
ENT.Category = "Marauth"
ENT.Spawnable = false

--- Declares the authored text and size. The color is the entity's own.
---@realm shared
function ENT:SetupDataTables()
    self:NetworkVar("String", 0, "WorldText")
    self:NetworkVar("Float", 0, "WorldTextSize")
end

--- Joins the realm's text list and, on the server, sets the entity up as a non-solid marker. The World Editor restores the authored values after this.
---@realm shared
function ENT:Initialize()
    marauth.worldText.entities[self] = true

    if ( CLIENT ) then return end

    self:SetModel("models/hunter/blocks/cube025x025x025.mdl")
    self:SetSolid(SOLID_NONE)
    self:SetMoveType(MOVETYPE_NONE)
    self:DrawShadow(false)
    self:SetWorldTextSize(MARAUTH_WORLD_TEXT_SIZE_DEFAULT)
end

--- Leaves the realm's text list. A client's full update calls this for entities that stay.
---@realm shared
---@param bFullUpdate? boolean
function ENT:OnRemove(bFullUpdate)
    if ( bFullUpdate ) then return end

    marauth.worldText.entities[self] = nil
end

--- Returns the 3D2D scale the text is drawn at.
---@realm shared
---@return number scale
function ENT:GetTextScale()
    return marauth.worldText:SizeToScale(self:GetWorldTextSize())
end

--- Returns the text in the shape of a /textadd record, for distance checks.
---@realm shared
---@return table record
function ENT:GetRecord()
    return { pos = self:GetPos(), ang = self:GetAngles(), text = self:GetWorldText(), scale = self:GetTextScale() }
end

if ( CLIENT ) then
    --- The marker itself is invisible.
    ---@realm client
    function ENT:Draw()
    end

    --- Returns the parsed text, parsing it again only when the text or color changed.
    ---@realm client
    ---@return table|nil markup
    function ENT:GetMarkup()
        local text, color = self:GetWorldText(), self:GetColor()
        local last = self.markupColor

        if ( self.markupText != text or last.r != color.r or last.g != color.g or last.b != color.b or last.a != color.a ) then
            self.markupText = text
            self.markupColor = color
            self.markup = text != "" and marauth.worldText:GenerateMarkup(text, color) or nil
        end

        return self.markup
    end
end
