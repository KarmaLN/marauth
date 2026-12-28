--- Reskins Marauth's stamina bar as a plain thin line. Only the drawing is replaced: when the bar shows and how it eases still come from the framework. The colours are Marauth's own `MARAUTH_COLOR_STAMINA` and `MARAUTH_COLOR_STAMINA_EXHAUSTED`, read every frame, so a schema themes the bar by setting those.
---@realm client

-- Sizes in pixels at 1080p.
local WIDTH = 240
local HEIGHT = 7
local BOTTOM = 34 -- Gap between the bar and the bottom of the screen.

local hud = marauth.stamina.hud

--- Replaces the framework's bar. Its own hook calls this every frame.
---@realm client
function hud:Paint()
    self:Update(marauth.client)
    if ( self.alpha < 0.005 ) then return end

    local scale = ScrH() / 1080
    local width, height = math.Round(WIDTH * scale), math.max(2, math.Round(HEIGHT * scale))
    local x, y = math.Round(( ScrW() - width ) * 0.5), math.Round(ScrH() - BOTTOM * scale - height)

    surface.SetDrawColor(0, 0, 0, 127 * self.alpha)
    surface.DrawRect(x, y, width, height)

    local full, exhausted = MARAUTH_COLOR_STAMINA, MARAUTH_COLOR_STAMINA_EXHAUSTED

    surface.SetDrawColor(Lerp(self.exhaust, full.r, exhausted.r), Lerp(self.exhaust, full.g, exhausted.g), Lerp(self.exhaust, full.b, exhausted.b), 255 * self.alpha)
    surface.DrawRect(x, y, math.Round(width * self.fraction), height)
end
