DEFINE_BASECLASS("marauth.button.base")

--- One faction in the list (`marauth.factionselect.row`): its icon, name and description, with a bar in the faction's colour while selected.
---@class marauth.factionselect.row : marauth.button.base
local PANEL = {}

--- Initialises an empty row.
---@realm client
function PANEL:Init()
    self:SetText("")
    self:SetCursor("hand")
    self:SetClickSound(MARAUTH_SOUNDS_UI_ENTER)

    self.lines = {}
end

--- Points the row at a faction.
---@realm client
---@param faction table Faction definition.
function PANEL:SetFaction(faction)
    self.faction = faction
    self.icon = marauth.faction:GetIconMaterial(faction)
    self.color = faction.color or MARAUTH_COLOR_WHITE
    self.title = marauth.language:Translate(faction.name or faction.id)
    self.description = marauth.language:Translate(faction.description or "")

    self:InvalidateLayout()
end

--- Where the text starts, past the icon.
---@realm client
---@return number x
function PANEL:GetTextX()
    return ScreenScale(20)
end

--- Wraps the description to the row's width and sizes the row to fit it.
---@realm client
---@param width number Panel width in pixels.
---@param height number Panel height in pixels.
function PANEL:PerformLayout(width, height)
    local textWide = width - self:GetTextX() - ScreenScale(4)
    if ( textWide <= 0 ) then return end

    self.lines = marauth.kit.WrapText(self.description, "marauth.kit.small", textWide)

    local textTall = draw.GetFontHeight("marauth.kit.strong") + #self.lines * draw.GetFontHeight("marauth.kit.small")
    local tall = math.ceil(math.max(textTall, ScreenScale(10)) + ScreenScale(6))
    if ( tall == height ) then return end

    self:SetTall(tall)
    self:GetParent():InvalidateLayout()
end

--- Draws the row, brighter while hovered or selected.
---@realm client
---@param width number Panel width in pixels.
---@param height number Panel height in pixels.
function PANEL:Paint(width, height)
    if ( !self.faction ) then return end

    local hover = marauth.kit.Hover(self, self:IsHovered())
    local selected = marauth.kit.Damp(self.selectedFrac or 0, self:GetSelected() and 1 or 0)
    local lift = math.max(hover, selected)
    local iconSize = ScreenScale(10)
    local x = self:GetTextX()
    local y = ScreenScale(3)

    self.selectedFrac = selected

    marauth.render.Draw(0, 0, 0, width, height, ColorAlpha(MARAUTH_COLOR_WHITE, 6 + 14 * lift))
    marauth.render.Draw(0, 0, 0, ScreenScale(1), height, ColorAlpha(self.color, 80 + 175 * selected))

    if ( self.icon ) then
        marauth.render.DrawMaterial(0, ScreenScale(5), ( height - iconSize ) / 2, iconSize, iconSize, ColorAlpha(MARAUTH_COLOR_WHITE, 150 + 105 * lift), self.icon)
    end

    draw.SimpleText(self.title, "marauth.kit.strong", x, y, ColorAlpha(MARAUTH_COLOR_WHITE, 170 + 85 * lift))

    y = y + draw.GetFontHeight("marauth.kit.strong")

    for i = 1, #self.lines do
        draw.SimpleText(self.lines[i], "marauth.kit.small", x, y, ColorAlpha(MARAUTH_COLOR_WHITE, 110 + 60 * lift))

        y = y + draw.GetFontHeight("marauth.kit.small")
    end
end

vgui.Register("marauth.factionselect.row", PANEL, "marauth.button.base")
