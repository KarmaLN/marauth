--- Card beside the scoreboard (`marauth.scoreboard.card`) for the hovered player: name, faction, the lines registered for the nameplate (rank, unit and class in this schema, see `TOOLTIPS.md`), and a dial for each current stat, like the ones in the character menu.
---@realm client

local kit = marauth.kit

---@class marauth.scoreboardCard
---@field stats table<Player, table> Last stats the server sent for each player.
marauth.scoreboardCard = marauth.scoreboardCard or {}
marauth.scoreboardCard.stats = marauth.scoreboardCard.stats or setmetatable({}, { __mode = "k" })

local CARD = marauth.scoreboardCard

-- Seconds between requests while a player stays hovered, and the shortest gap when moving between players.
local REFRESH_INTERVAL = 0.5
local REQUEST_GAP = 0.2

-- Sizes in `ScreenScale` units.
local CARD_WIDTH = 176
local PADDING = 8
local PORTRAIT_SIZE = 34
local DIAL_SIZE = 20

-- Share of a stat below which its dial turns red.
local LOW_FRACTION = 0.25

local COLOR_ARMOR = Color(110, 120, 135)
local BACKGROUND = Color(16, 18, 21, 225)

local function scale(units)
    return math.Round(ScreenScale(units))
end

--- Lightens a colour that is too dark to read on the card, such as a dark green faction or unit.
---@param color Color
---@return Color
function CARD.Readable(color)
    local light = color.r * 0.299 + color.g * 0.587 + color.b * 0.114
    if ( light >= 130 ) then return color end

    local amount = ( 130 - light ) / ( 255 - light )

    return Color(Lerp(amount, color.r, 255), Lerp(amount, color.g, 255), Lerp(amount, color.b, 255))
end

net.Receive("marauth.scoreboard.stats", function()
    local client = net.ReadEntity()
    local stats = {
        characterID = net.ReadUInt(32),
        model = net.ReadString(),
        skin = net.ReadUInt(8),
        health = net.ReadUInt(16),
        maxHealth = net.ReadUInt(16),
        armor = net.ReadUInt(16),
        maxArmor = net.ReadUInt(16),
        needs = {},
    }

    for i = 1, net.ReadUInt(8) do
        stats.needs[i] = { id = net.ReadString(), level = net.ReadUInt(16) }
    end

    if ( IsValid(client) ) then CARD.stats[client] = stats end
end)

--- Turns stats into dials. Without stats, health and armour are shown empty until the server answers.
---@param stats table|nil
---@return table dials List of `{ glyph, caption, color, fraction, text }`.
local function buildDials(stats)
    local dials = {
        { glyph = "heart", caption = marauth.language:Get("inventory.dial.health"), color = MARAUTH_COLOR_HEALTH, value = stats and stats.health, max = stats and stats.maxHealth },
        { glyph = "shield", caption = marauth.language:Get("miscscoreboard.armour"), color = COLOR_ARMOR, value = stats and stats.armor, max = stats and stats.maxArmor },
    }

    for i = 1, #( stats and stats.needs or {} ) do
        local need = marauth.needs:Get(stats.needs[i].id)
        if ( need ) then
            dials[#dials + 1] = { glyph = need.icon or "circle-dashed", caption = marauth.language:Translate(need.name), color = need.color, value = stats.needs[i].level, max = need.max, bPercent = true }
        end
    end

    for i = 1, #dials do
        local dial = dials[i]
        dial.caption = kit.Spaced(dial.caption)
        dial.color = kit.Lift(dial.color, 1.7)
        dial.fraction = dial.value and math.Clamp(dial.value / math.max(dial.max, 1), 0, 1) or 0

        if ( !dial.value ) then
            dial.text = "-"
        elseif ( dial.bPercent ) then
            dial.text = math.Round(dial.fraction * 100) .. "%"
        else
            dial.text = dial.value .. " / " .. dial.max

            -- No armour is normal, so only health and needs warn.
            if ( dial.glyph == "shield" ) then dial.bCalm = true end
        end
    end

    return dials
end

local PANEL = {}

function PANEL:Init()
    self:SetDrawOnTop(true)
    self:SetMouseInputEnabled(false)
    self:SetKeyboardInputEnabled(false)
    self:SetWide(scale(CARD_WIDTH))
    self:SetAlpha(0)

    self.fade = 0
    self.nextRequest = 0
    self.nextBuild = 0
    self.shownFractions = {}

    self.portrait = vgui.Create("ModelImage", self)
    self.portrait:SetPos(scale(PADDING), scale(PADDING))
    self.portrait:SetSize(scale(PORTRAIT_SIZE), scale(PORTRAIT_SIZE))
    self.portrait:SetMouseInputEnabled(false)
    self.portrait:SetVisible(false)
end

---@param board Panel The scoreboard this card belongs to.
function PANEL:SetBoard(board)
    self.board = board
end

--- Asks the server for the player's stats, now and then again while they stay hovered.
function PANEL:RequestStats(client)
    local now = RealTime()
    if ( now < self.nextRequest or !istable(client:GetCharacter()) ) then return end

    self.nextRequest = now + REFRESH_INTERVAL
    self.lastRequest = now

    net.Start("marauth.scoreboard.stats")
        net.WriteEntity(client)
    net.SendToServer()
end

--- Collects everything the card draws and sizes it to fit.
function PANEL:Build(client)
    local character = client:GetCharacter()
    local bCharacter = istable(character)
    local stats = CARD.stats[client]

    -- Stats of a character the player has since switched away from.
    if ( stats and ( !bCharacter or stats.characterID != character:GetID() ) ) then stats = nil end

    local faction = bCharacter and character:GetFactionTable()
    local textWide = self:GetWide() - scale(PADDING) * 2 - scale(PORTRAIT_SIZE) - scale(6)

    self.name = kit.Ellipsize(bCharacter and client:GetDisplayName(marauth.client) or client:SteamName(), "marauth.kit.title", textWide)
    self.lines = bCharacter and marauth.nameplateDetails:Build(client) or {}
    self.dials = bCharacter and buildDials(stats) or nil

    if ( istable(faction) ) then
        self.eyebrow = marauth.language:Translate(faction.name or faction.id)
        self.accent = CARD.Readable(IsColor(faction.color) and faction.color or MARAUTH_COLOR_WHITE)
    else
        self.eyebrow = marauth.language:Get(bCharacter and "scoreboard.faction.none" or "miscscoreboard.nocharacter")
        self.accent = MARAUTH_COLOR_GRAY_LIGHT
    end

    self.eyebrow = kit.Ellipsize(self.eyebrow, "marauth.kit.small", textWide)

    for _, line in ipairs(self.lines) do
        line.color = CARD.Readable(IsColor(line.color) and line.color or MARAUTH_NAMEPLATE_DETAILS_COLOR)
        line.text = kit.Ellipsize(line.text, "marauth.kit.body", textWide - ( line.icon and scale(10) or 0 ))
    end

    if ( stats and stats.model != "" and ( stats.model != self.model or stats.skin != self.skin ) ) then
        self.model, self.skin = stats.model, stats.skin
        self.portrait:SetModel(stats.model, stats.skin)
    end

    self.portrait:SetVisible(stats != nil and stats.model != "")

    local textTall = draw.GetFontHeight("marauth.kit.small") + draw.GetFontHeight("marauth.kit.title") + #self.lines * draw.GetFontHeight("marauth.kit.body")
    self.identityTall = math.max(scale(PORTRAIT_SIZE), textTall)

    local tall = self.identityTall + scale(PADDING) * 2
    if ( self.dials ) then
        tall = tall + scale(PADDING) * 2 + scale(DIAL_SIZE) + scale(3) + draw.GetFontHeight("marauth.kit.small") + draw.GetFontHeight("marauth.kit.meta")
    end

    self:SetTall(math.ceil(tall))
end

function PANEL:Think()
    local board = self.board
    if ( !IsValid(board) ) then
        self:Remove()
        return
    end

    local row = !board.bHiding and !IsValid(board.contextMenu) and board.hoveredRow or nil
    local bShow = IsValid(row) and IsValid(row.client)

    if ( bShow ) then
        local client = row.client

        if ( client != self.client ) then
            self.client = client
            self.nextBuild = 0
            self.nextRequest = ( self.lastRequest or 0 ) + REQUEST_GAP
            self.shownFractions = {}
        end

        self:RequestStats(client)

        if ( RealTime() >= self.nextBuild or CARD.stats[client] != self.builtStats ) then
            self.nextBuild = RealTime() + REFRESH_INTERVAL
            self.builtStats = CARD.stats[client]
            self:Build(client)
        end

        local _, rowY = row:LocalToScreen(0, 0)
        local margin = scale(6)
        local y = rowY + row:GetTall() / 2 - self:GetTall() / 2

        self:SetPos(board:GetX() + board:GetWide() + margin, math.Round(math.Clamp(y, margin, math.max(margin, ScrH() - self:GetTall() - margin))))
    end

    self.fade = kit.Damp(self.fade, bShow and 1 or 0)
    self:SetAlpha(math.Round(self.fade * 255))
end

function PANEL:PaintIdentity()
    local padding, size = scale(PADDING), scale(PORTRAIT_SIZE)
    local x = padding + size + scale(6)
    local y = padding

    marauth.render.Draw(0, padding, padding, size, size, MARAUTH_COLOR_WHITE_05)
    if ( !self.portrait:IsVisible() ) then
        marauth.glyph:DrawCentered("user-round", padding + size / 2, padding + size / 2, size * 0.45, MARAUTH_COLOR_WHITE_30)
    end

    draw.SimpleText(self.eyebrow, "marauth.kit.small", x, y, self.accent)
    y = y + draw.GetFontHeight("marauth.kit.small")

    draw.SimpleText(self.name, "marauth.kit.title", x, y, MARAUTH_COLOR_WHITE)
    y = y + draw.GetFontHeight("marauth.kit.title")

    local lineTall = draw.GetFontHeight("marauth.kit.body")
    for _, line in ipairs(self.lines) do
        local textX = x

        if ( line.icon ) then
            surface.SetDrawColor(255, 255, 255, 255)
            surface.SetMaterial(line.icon)
            surface.DrawTexturedRect(x, y, lineTall, lineTall)
            textX = x + lineTall + scale(1.5)
        end

        draw.SimpleText(line.text, "marauth.kit.body", textX, y, line.color)
        y = y + lineTall
    end
end

function PANEL:PaintDials(width)
    local padding = scale(PADDING)
    local ruleY = padding * 2 + self.identityTall
    local radius = scale(DIAL_SIZE) / 2
    local pitch = ( width - padding * 2 ) / #self.dials
    local thickness = math.max(2, scale(0.9))

    marauth.render.Draw(0, padding, ruleY, width - padding * 2, 1, MARAUTH_COLOR_WHITE_10)

    for i = 1, #self.dials do
        local dial = self.dials[i]
        local cx = math.Round(padding + ( i - 0.5 ) * pitch)
        local cy = ruleY + padding + radius
        local shown = kit.Damp(self.shownFractions[i] or 0, dial.fraction, 10)
        local bLow = dial.value and !dial.bCalm and dial.fraction < LOW_FRACTION
        local color = bLow and MARAUTH_COLOR_ERROR or dial.color
        local textY = cy + radius + scale(3)

        self.shownFractions[i] = shown

        kit.Ring(cx, cy, radius, thickness, MARAUTH_COLOR_WHITE_10)
        kit.Arc(cx, cy, radius, thickness, 270, 360 * shown, color)
        marauth.glyph:DrawCentered(dial.glyph, cx, cy, radius * 0.85, color)

        draw.SimpleText(dial.text, "marauth.kit.small", cx, textY, MARAUTH_COLOR_WHITE, TEXT_ALIGN_CENTER)
        draw.SimpleText(dial.caption, "marauth.kit.meta", cx, textY + draw.GetFontHeight("marauth.kit.small"), MARAUTH_COLOR_WHITE_40, TEXT_ALIGN_CENTER)
    end
end

function PANEL:Paint(width, height)
    if ( !self.name or self.fade <= 0 ) then return end

    marauth.render.DrawBlur(0, 0, width, height)
    marauth.render.Draw(0, 0, 0, width, height, BACKGROUND)
    kit.Frame(width, height, MARAUTH_COLOR_WHITE_20)
    marauth.render.Draw(0, 0, 0, scale(0.7), height, self.accent)

    self:PaintIdentity()

    if ( self.dials ) then self:PaintDials(width) end
end

vgui.Register("marauth.scoreboard.card", PANEL, "EditablePanel")
