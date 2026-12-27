--- Restyles `marauth.scoreboard`: players grouped under their usergroup, a ping meter, this schema's own links, and a card with the hovered player's character and current stats (`client/vgui/scoreboard_card.lua`). Opening, closing, the held-key checks and the refresh timer are still the framework's own.
---@realm client

local kit = marauth.kit

-- Sizes in `ScreenScale` units, where the screen is 640 wide.
local BOARD_WIDTH = 236
local HEADER_HEIGHT = 34
local FOOTER_HEIGHT = 14
local GROUP_HEIGHT = 14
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

local function scale(units)
    return math.Round(ScreenScale(units))
end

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

        self.card = vgui.Create("marauth.scoreboard.card")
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

    --- Rebuilds the list: highest usergroup first, one heading per usergroup, names in order under it.
    function PANEL:RefreshPlayers()
        if ( !IsValid(self.scroll) ) then return end

        self.scroll:Clear()

        local entries, counts = {}, {}
        for _, client in ipairs(player.GetAll()) do
            local group = marauth.usergroup:GetOrDefault(client:GetUserGroup())
            local bGroup = istable(group)
            local id = bGroup and group.uniqueID or ""

            counts[id] = ( counts[id] or 0 ) + 1
            entries[#entries + 1] = {
                client = client,
                id = id,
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

        local previous
        for _, entry in ipairs(entries) do
            if ( entry.id != previous ) then
                previous = entry.id
                self:AddGroup(entry, counts[entry.id])
            end

            self:AddRow(entry.client, entry.color)
        end
    end

    function PANEL:AddGroup(entry, count)
        local title = kit.Spaced(entry.group)

        local heading = vgui.Create("EditablePanel", self.scroll)
        heading:Dock(TOP)
        heading:SetTall(scale(GROUP_HEIGHT))

        heading.Paint = function(_, width, height)
            local y = height - scale(2)
            draw.SimpleText(title, "marauth.kit.section", 0, y, entry.color, TEXT_ALIGN_LEFT, TEXT_ALIGN_BOTTOM)
            draw.SimpleText(count, "marauth.kit.section", width - scale(4), y, MARAUTH_COLOR_WHITE_40, TEXT_ALIGN_RIGHT, TEXT_ALIGN_BOTTOM)
        end
    end

    function PANEL:AddRow(client, accent)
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

        local shownName, shownWide, fittedName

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
                fittedName = kit.Ellipsize(name, "marauth.kit.strong", right)
            end

            draw.SimpleText(fittedName, "marauth.kit.strong", 0, height / 2, MARAUTH_COLOR_WHITE, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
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
