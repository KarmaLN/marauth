--- Restyles `marauth.scoreboard`: every player in one list with their usergroup after the name, a ping meter, this schema's own links, and a card with the hovered player's character and current stats. Opening, closing, the held-key checks and the refresh timer are still the framework's own.
---@realm client

-- The card is in this file, not one of its own, so the scoreboard can never load without it.

local kit = marauth.kit

local function scale(units)
    return math.Round(ScreenScale(units))
end

-- Hover card ---------------------------------------------------------------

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
local CARD_BACKGROUND = Color(16, 18, 21, 225)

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

--- Card beside the scoreboard (`marauth.misc.scoreboardCard`) for the hovered player: name, faction, the lines registered for the nameplate (rank, unit and class in this schema, see `TOOLTIPS.md`), and a dial for each current stat, like the ones in the character menu.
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
    marauth.render.Draw(0, 0, 0, width, height, CARD_BACKGROUND)
    kit.Frame(width, height, MARAUTH_COLOR_WHITE_20)
    marauth.render.Draw(0, 0, 0, scale(0.7), height, self.accent)

    self:PaintIdentity()

    if ( self.dials ) then self:PaintDials(width) end
end

vgui.Register("marauth.misc.scoreboardCard", PANEL, "EditablePanel")

-- Scoreboard ---------------------------------------------------------------

-- Sizes in `ScreenScale` units, where the screen is 640 wide.
local BOARD_WIDTH = 236
local HEADER_HEIGHT = 34
local FOOTER_HEIGHT = 14
local ROW_HEIGHT = 17
local ROW_GAP = 1
local MARGIN = 8

local PING_GOOD = 80
local PING_FAIR = 150

local BACKGROUND = Color(16, 18, 21, 215)

-- Labels reuse the framework's phrases, so they are already translated.
local MENU_OPTIONS = {
    { "@scoreboard.menu.copy_steam_name", function(client) SetClipboardText(client:SteamName()) end },
    { "@scoreboard.menu.copy_character_name", function(client)
        local character = client:GetCharacter()
        if ( character ) then SetClipboardText(character.name) end
    end },
    { "@scoreboard.menu.copy_steamid", function(client) SetClipboardText(client:SteamID()) end },
    { "@scoreboard.menu.copy_steamid64", function(client) SetClipboardText(client:SteamID64()) end },
    { "@scoreboard.menu.open_profile", function(client) gui.OpenURL("https://steamcommunity.com/profiles/" .. client:SteamID64()) end },
}

--- Returns the ping's colour and how many of the three bars it fills.
---@param ping number
---@return Color color
---@return number bars
local function getPingLevel(ping)
    if ( ping < PING_GOOD ) then return MARAUTH_COLOR_SUCCESS, 3 end
    if ( ping < PING_FAIR ) then return MARAUTH_COLOR_WARNING, 2 end

    return MARAUTH_COLOR_ERROR, 1
end

local function openRowMenu(board, client)
    if ( board.bHiding or !IsValid(client) ) then return end

    local menu = DermaMenu(false, board)
    board.contextMenu = menu

    hook.Run("PlayerScoreboardOptions", client, menu)

    for _, option in ipairs(MENU_OPTIONS) do
        menu:AddOption(marauth.language:Translate(option[1]), function()
            if ( IsValid(client) ) then option[2](client) end
        end)
    end

    menu:AddSpacer()
    menu:AddOption(marauth.language:Translate("@scoreboard.menu.cancel"))
    menu:Open()
end

--- Adds the avatar, which turns into the character's model icon while staff hold Alt.
local function addPortrait(board, row, client)
    local inset = scale(2)
    local portrait = vgui.Create("EditablePanel", row)
    portrait:Dock(LEFT)
    portrait:DockMargin(scale(4), inset, scale(4), inset)
    portrait:SetWide(row:GetTall() - inset * 2)
    portrait:SetMouseInputEnabled(false)

    local avatar = vgui.Create("AvatarImage", portrait)
    avatar:Dock(FILL)
    avatar:SetPlayer(client, 64)
    avatar:SetMouseInputEnabled(false)

    local modelIcon = vgui.Create("ModelImage", portrait)
    modelIcon:Dock(FILL)
    modelIcon:SetMouseInputEnabled(false)
    modelIcon:SetVisible(false)

    local iconModel, iconSkin

    portrait.Think = function()
        if ( !IsValid(client) ) then return end

        local bShowCharacters = board.bShowCharacters == true
        if ( bShowCharacters ) then
            local model, skin = client:GetModel(), client:GetSkin()
            if ( model != iconModel or skin != iconSkin ) then
                iconModel, iconSkin = model, skin
                modelIcon:SetModel(model, skin)
            end
        end

        if ( modelIcon:IsVisible() != bShowCharacters ) then
            modelIcon:SetVisible(bShowCharacters)
            avatar:SetVisible(!bShowCharacters)
        end
    end
end

local function addFlag(row, client)
    local code = client:GetSyncVar("countryCode", "")
    local material = Material(code != "" and "flags16/" .. code .. ".png" or "../html/img/unk_flag.png", "smooth mips")
    local wide, tall = scale(8), scale(5.5)

    local flag = vgui.Create("EditablePanel", row)
    flag:Dock(LEFT)
    flag:DockMargin(0, 0, scale(4), 0)
    flag:SetWide(wide)
    flag:SetMouseInputEnabled(false)

    flag.Paint = function(_, _, height)
        marauth.render.DrawMaterial(0, 0, math.floor(( height - tall ) / 2), wide, tall, MARAUTH_COLOR_WHITE, material)
    end
end

--- Draws the ping meter and number, right-aligned, and returns the x where they begin.
local function drawPing(client, width, height)
    if ( client:IsBot() ) then
        local text = marauth.language:Get("scoreboard.bot")
        draw.SimpleText(text, "marauth.kit.small", width, height / 2, MARAUTH_COLOR_WHITE_40, TEXT_ALIGN_RIGHT, TEXT_ALIGN_CENTER)

        return width - kit.TextSize(text, "marauth.kit.small")
    end

    local ping = client:Ping()
    local color, filled = getPingLevel(ping)
    local barWide, gap = scale(1), scale(0.7)
    local x = width - scale(17)
    local bottom = math.floor(height / 2 + scale(2.5))

    for i = 1, 3 do
        local tall = scale(1 + i * 1.3)
        marauth.render.Draw(0, x + ( i - 1 ) * ( barWide + gap ), bottom - tall, barWide, tall, i <= filled and color or MARAUTH_COLOR_WHITE_10)
    end

    draw.SimpleText(ping, "marauth.kit.small", width, height / 2, MARAUTH_COLOR_WHITE_60, TEXT_ALIGN_RIGHT, TEXT_ALIGN_CENTER)

    return x
end

local function install()
    local PANEL = vgui.GetControlTable("marauth.scoreboard")
    if ( !PANEL ) then return end

    PANEL.BaseInit = PANEL.BaseInit or PANEL.Init
    PANEL.BaseOnRemove = PANEL.BaseOnRemove or PANEL.OnRemove

    function PANEL:Init()
        self:BaseInit()

        -- The framework opens at a third of the screen. Its slide starts on the next frame, so it picks this width up.
        self.panelW = scale(BOARD_WIDTH)
        self:SetWide(self.panelW)
        self:SetPos(-self.panelW, 0)

        -- An older scoreboard makes a card of its own, which would be left on screen.
        if ( IsValid(self.card) ) then self.card:Remove() end

        self.card = vgui.Create("marauth.misc.scoreboardCard")
        self.card:SetBoard(self)
    end

    function PANEL:OnRemove()
        if ( IsValid(self.card) ) then self.card:Remove() end

        self:BaseOnRemove()
    end

    function PANEL:BuildHeader()
        local header = vgui.Create("EditablePanel", self)
        header:Dock(TOP)
        header:SetTall(scale(HEADER_HEIGHT))

        header.Paint = function(_, width, height)
            local margin, logo = scale(MARGIN), scale(20)
            local x = margin + logo + scale(6)
            local count = player.GetCount() .. " / " .. game.MaxPlayers()
            local countWide = kit.TextSize(count, "marauth.kit.title")
            local name = kit.Ellipsize(GetHostName(), "marauth.kit.title", width - x - countWide - margin - scale(8))

            marauth.render.DrawMaterial(0, margin, math.floor(( height - logo ) / 2), logo, logo, MARAUTH_COLOR_WHITE, MARAUTH_MATERIAL_LOGO)
            draw.SimpleText(name, "marauth.kit.title", x, height / 2, MARAUTH_COLOR_WHITE, TEXT_ALIGN_LEFT, TEXT_ALIGN_BOTTOM)
            draw.SimpleText(game.GetMap(), "marauth.kit.small", x, height / 2, MARAUTH_COLOR_WHITE_50, TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)

            draw.SimpleText(count, "marauth.kit.title", width - margin, height / 2, MARAUTH_COLOR_WHITE, TEXT_ALIGN_RIGHT, TEXT_ALIGN_BOTTOM)
            draw.SimpleText(marauth.language:Get("miscscoreboard.players"), "marauth.kit.small", width - margin, height / 2, MARAUTH_COLOR_WHITE_50, TEXT_ALIGN_RIGHT, TEXT_ALIGN_TOP)

            marauth.render.Draw(0, margin, height - 1, width - margin * 2, 1, MARAUTH_COLOR_WHITE_20)
        end
    end

    function PANEL:BuildFooter()
        local version = istable(SCHEMA) and SCHEMA.version or nil
        if ( version == nil or version == "" ) then
            version = GAMEMODE.Version or marauth.language:Get("scoreboard.unknown")
        end

        local footer = vgui.Create("EditablePanel", self)
        footer:Dock(BOTTOM)
        footer:SetTall(scale(FOOTER_HEIGHT))
        footer:DockPadding(scale(MARGIN), 0, scale(MARGIN), 0)

        footer.Paint = function(_, width, height)
            marauth.render.Draw(0, scale(MARGIN), 0, width - scale(MARGIN) * 2, 1, MARAUTH_COLOR_WHITE_10)
            draw.SimpleText(marauth.language:Get("scoreboard.version", tostring(version)), "marauth.kit.meta", scale(MARGIN), height / 2, MARAUTH_COLOR_WHITE_40, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
        end

        -- Docked right, so the last one added sits furthest left.
        self:AddLink(footer, marauth.language:Get("miscscoreboard.content"), MARAUTH_CONFIG_LINK_WORKSHOP)
        self:AddLink(footer, "Discord", MARAUTH_CONFIG_LINK_DISCORD)
    end

    --- Adds a text link to the footer, or nothing when the schema sets no address for it.
    function PANEL:AddLink(footer, text, url)
        if ( !isstring(url) or url == "" ) then return end

        local link = vgui.Create("EditablePanel", footer)
        link:Dock(RIGHT)
        link:DockMargin(scale(7), 0, 0, 0)
        link:SetWide(math.ceil(( kit.TextSize(text, "marauth.kit.small") )))
        link:SetCursor("hand")

        link.Paint = function(panel, width, height)
            local alpha = Lerp(kit.Hover(panel, panel:IsHovered()), 120, 255)
            draw.SimpleText(text, "marauth.kit.small", 0, height / 2, Color(255, 255, 255, alpha), TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
        end

        link.OnMousePressed = function() gui.OpenURL(url) end
    end

    function PANEL:BuildList()
        self.scroll = vgui.Create("DScrollPanel", self)
        self.scroll:Dock(FILL)
        self.scroll:DockMargin(scale(MARGIN), scale(3), scale(MARGIN), scale(3))

        local bar = self.scroll:GetVBar()
        bar:SetWide(scale(1.5))
        bar:SetHideButtons(true)
        bar.Paint = function() end
        bar.btnGrip.Paint = function(_, width, height)
            marauth.render.Draw(0, 0, 0, width, height, MARAUTH_COLOR_WHITE_20)
        end
    end

    --- Rebuilds the list: highest usergroup first, then by name.
    function PANEL:RefreshPlayers()
        if ( !IsValid(self.scroll) ) then return end

        self.scroll:Clear()

        local entries = {}
        for _, client in ipairs(player.GetAll()) do
            local group = marauth.usergroup:GetOrDefault(client:GetUserGroup())
            local bGroup = istable(group)

            entries[#entries + 1] = {
                client = client,
                id = bGroup and group.uniqueID or "",
                immunity = bGroup and group:GetImmunity() or 0,
                group = bGroup and marauth.language:Translate(group.name) or marauth.language:Get("scoreboard.group.user"),
                color = bGroup and group:GetColor() or MARAUTH_COLOR_WHITE,
                name = string.lower(client:SteamName()),
            }
        end

        table.sort(entries, function(a, b)
            if ( a.immunity != b.immunity ) then return a.immunity > b.immunity end
            if ( a.id != b.id ) then return a.id < b.id end

            return a.name < b.name
        end)

        for _, entry in ipairs(entries) do
            self:AddRow(entry.client, entry.group, entry.color)
        end
    end

    function PANEL:AddRow(client, group, accent)
        local row = vgui.Create("EditablePanel", self.scroll)
        row:Dock(TOP)
        row:DockMargin(0, 0, 0, scale(ROW_GAP))
        row:SetTall(scale(ROW_HEIGHT))
        row:SetMouseInputEnabled(true)
        row:SetCursor("hand")
        row.client = client

        row.OnMousePressed = function() openRowMenu(self, client) end
        row.OnCursorEntered = function() self.hoveredRow = row end
        row.OnCursorExited = function()
            if ( self.hoveredRow == row ) then self.hoveredRow = nil end
        end

        row.Think = function()
            if ( !IsValid(client) ) then row:Remove() end
        end

        row.Paint = function(_, width, height)
            local hover = kit.Hover(row, self.hoveredRow == row)

            marauth.render.Draw(0, 0, 0, width, height, Color(255, 255, 255, client == marauth.client and 16 or 7))
            kit.Wash(width, height, hover, 18)
            marauth.render.Draw(0, 0, 0, scale(0.7), height, ColorAlpha(accent, 110 + 145 * hover))
        end

        addPortrait(self, row, client)
        addFlag(row, client)

        local content = vgui.Create("EditablePanel", row)
        content:Dock(FILL)
        content:DockMargin(0, 0, scale(4), 0)
        content:SetMouseInputEnabled(false)

        local groupColor = marauth.scoreboardCard.Readable(accent)
        local shownName, shownWide, fittedName, groupX

        content.Paint = function(_, width, height)
            if ( !IsValid(client) ) then return end

            local right = drawPing(client, width, height) - scale(6)
            local name = client:SteamName()

            if ( self.bShowCharacters ) then
                local character = client:GetCharacter()
                local faction = istable(character) and character:GetFactionTable()
                local factionName = istable(faction) and marauth.language:Translate(faction.name or faction.id) or marauth.language:Get("scoreboard.faction.none")
                local color = istable(faction) and IsColor(faction.color) and marauth.scoreboardCard.Readable(faction.color) or MARAUTH_COLOR_WHITE_50

                draw.SimpleText(factionName, "marauth.kit.small", right, height / 2, color, TEXT_ALIGN_RIGHT, TEXT_ALIGN_CENTER)

                right = right - kit.TextSize(factionName, "marauth.kit.small") - scale(4)
                name = client:GetApparentName(client) or istable(character) and isstring(character.name) and character.name or name
            end

            if ( name != shownName or right != shownWide ) then
                shownName, shownWide = name, right

                -- A long name is cut short to make room for the usergroup. With the faction in the row as well, the name matters more and the usergroup is left out.
                local gap = scale(4)
                local space = right - gap - kit.TextSize(group, "marauth.kit.small")
                local bGroupFits = !self.bShowCharacters or kit.TextSize(name, "marauth.kit.strong") <= space

                fittedName = kit.Ellipsize(name, "marauth.kit.strong", bGroupFits and space or right)
                groupX = bGroupFits and kit.TextSize(fittedName, "marauth.kit.strong") + gap or nil
            end

            draw.SimpleText(fittedName, "marauth.kit.strong", 0, height / 2, MARAUTH_COLOR_WHITE, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)

            if ( !groupX ) then return end

            draw.SimpleText(group, "marauth.kit.small", groupX, height / 2, groupColor, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
        end
    end

    function PANEL:Paint(width, height)
        marauth.render.DrawBlur(0, 0, width, height)
        marauth.render.Draw(0, 0, 0, width, height, BACKGROUND)
        marauth.render.Draw(0, width - 1, 0, 1, height, MARAUTH_COLOR_WHITE_20)
    end
end

install()

-- A Lua refresh of the scoreboard's file registers the panel again without this.
hook.Add("OnSchemaLoaded", "marauth.scoreboardStyle", install)
