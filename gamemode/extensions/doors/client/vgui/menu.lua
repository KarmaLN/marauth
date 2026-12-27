--- The door menu opened with the team key (F2): buy or sell the door, and hand out or take back its keys. Every button sends a request the server checks again; the server answers with a fresh payload that rebuilds the menu.
---@realm client

local DOORS = marauth.doors

marauth.fonts:Create("marauth.doors.title", "DIN Pro Bold", 10)
marauth.fonts:Create("marauth.doors.heading", "DIN Pro Bold", 6)
marauth.fonts:Create("marauth.doors.body", "DIN Pro Regular", 7)
marauth.fonts:Create("marauth.doors.button", "DIN Pro Medium", 6)

--- How far past the menu reach the player may wander before the menu closes on its own, as a multiple of `MARAUTH_DOORS_REACH`. Read when used, so a schema config that changes the reach applies here too.
local CLOSE_DISTANCE_SCALE = 2.5

--- Paints a boxed button in the use prompt's style: a thin outline that brightens under the cursor.
---@param button Panel
---@param width number
---@param height number
---@return boolean
local function paintButton(button, width, height)
    local bHovered = button:IsHovered() and button:IsEnabled()
    local color = button.accent or MARAUTH_COLOR_WHITE

    surface.SetDrawColor(bHovered and MARAUTH_COLOR_WHITE_10 or MARAUTH_COLOR_BLACK_40)
    surface.DrawRect(0, 0, width, height)

    surface.SetDrawColor(bHovered and color or MARAUTH_COLOR_WHITE_30)
    surface.DrawOutlinedRect(0, 0, width, height, 1)

    draw.SimpleText(button.label or "", "marauth.doors.button", width * 0.5, height * 0.5, bHovered and color or MARAUTH_COLOR_WHITE_80, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)

    return true
end

--- Creates a boxed button. The caption lives in `label` rather than the DLabel text, which `paintButton` draws in its place.
---@param parent Panel
---@param text string
---@return Panel button
local function createButton(parent, text)
    local button = parent:Add("DButton")
    button:SetText("")
    button.label = text
    button.Paint = paintButton

    return button
end

local PANEL = {}

function PANEL:Init()
    self:SetSize(ScreenScale(200), ScreenScale(230))
    self:Center()
    self:MakePopup()
    self:SetKeyboardInputEnabled(false)
    self:DockPadding(ScreenScale(8), ScreenScale(30), ScreenScale(8), ScreenScale(8))

    self.close = createButton(self, "Close")
    self.close:SetSize(ScreenScale(40), ScreenScale(12))
    self.close.DoClick = function() self:Remove() end

    self.scroller = self:Add("DScrollPanel")
    self.scroller:Dock(FILL)
    self.scroller:GetVBar():SetWide(ScreenScale(2))
    self.scroller:GetVBar().Paint = nil
    self.scroller:GetVBar().btnUp.Paint = nil
    self.scroller:GetVBar().btnDown.Paint = nil
    self.scroller:GetVBar().btnGrip.Paint = function(_, width, height)
        surface.SetDrawColor(MARAUTH_COLOR_WHITE_30)
        surface.DrawRect(0, 0, width, height)
    end

    self.footer = self:Add("DLabel")
    self.footer:Dock(BOTTOM)
    self.footer:DockMargin(0, ScreenScale(4), 0, 0)
    self.footer:SetFont("marauth.doors.button")
    self.footer:SetTextColor(MARAUTH_COLOR_WHITE_50)
    self.footer:SetContentAlignment(5)
    self.footer:SetTall(ScreenScale(10))
end

function PANEL:PerformLayout(width)
    self.close:SetPos(width - self.close:GetWide() - ScreenScale(8), ScreenScale(8))
end

--- Rebuilds the menu from a server payload.
---@param payload table
function PANEL:SetPayload(payload)
    self.payload = payload
    self.door = Entity(tonumber(payload.door) or 0)
    self.bConfirmSell = false

    local character = LocalPlayer():GetCharacter()
    self.characterID = istable(character) and character:GetID() or 0

    local walkKey = string.upper(input.LookupBinding("+walk", true) or "ALT")
    local useKey = string.upper(input.LookupBinding("+use", true) or "E")
    self.footer:SetText(payload.level >= MARAUTH_DOOR_ACCESS_GUEST and ( "Hold " .. walkKey .. " and press " .. useKey .. " on the door to lock it" ) or "")

    self:Rebuild()
end

--- Adds a letterspaced section heading.
---@param text string
function PANEL:AddHeading(text)
    local label = self.scroller:Add("DLabel")
    label:Dock(TOP)
    label:DockMargin(0, ScreenScale(6), 0, ScreenScale(2))
    label:SetFont("marauth.doors.heading")
    label:SetTextColor(MARAUTH_COLOR_WHITE_50)
    label:SetText(string.upper(text))
    label:SizeToContentsY()
end

--- Adds a line of body text.
---@param text string
---@param color? Color
function PANEL:AddText(text, color)
    local label = self.scroller:Add("DLabel")
    label:Dock(TOP)
    label:SetFont("marauth.doors.body")
    label:SetTextColor(color or MARAUTH_COLOR_WHITE_80)
    label:SetText(text)
    label:SetWrap(true)
    label:SetAutoStretchVertical(true)
end

--- Adds a full-width button.
---@param text string
---@param callback function
---@param accent? Color
---@return Panel button
function PANEL:AddButton(text, callback, accent)
    local button = createButton(self.scroller, text)
    button:Dock(TOP)
    button:DockMargin(0, ScreenScale(3), 0, 0)
    button:SetTall(ScreenScale(14))
    button.accent = accent
    button.DoClick = callback

    return button
end

--- Adds a row naming a character, with small buttons on its right.
---@param name string
---@param detail? string
---@param actions table[] `{ text, level }` pairs; each sets the character's key level.
---@param characterID number
function PANEL:AddRow(name, detail, actions, characterID)
    local row = self.scroller:Add("DPanel")
    row:Dock(TOP)
    row:DockMargin(0, ScreenScale(2), 0, 0)
    row:SetTall(ScreenScale(16))
    row.Paint = function(_, width, height)
        surface.SetDrawColor(MARAUTH_COLOR_WHITE_05)
        surface.DrawRect(0, 0, width, height)

        draw.SimpleText(name, "marauth.doors.body", ScreenScale(4), height * 0.5, MARAUTH_COLOR_WHITE, TEXT_ALIGN_LEFT, detail and TEXT_ALIGN_BOTTOM or TEXT_ALIGN_CENTER)

        if ( detail ) then
            draw.SimpleText(detail, "marauth.doors.button", ScreenScale(4), height * 0.5, MARAUTH_COLOR_WHITE_50, TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)
        end
    end

    for i = #actions, 1, -1 do
        local action = actions[i]
        local button = createButton(row, action.text)
        button:Dock(RIGHT)
        button:DockMargin(ScreenScale(2), ScreenScale(2), ScreenScale(2), ScreenScale(2))
        button.accent = action.accent
        surface.SetFont("marauth.doors.button")
        button:SetWide(surface.GetTextSize(action.text) + ScreenScale(8))
        button.DoClick = function()
            net.Start("marauth.doors.setAccess")
                net.WriteUInt(self.payload.door, 16)
                net.WriteUInt(characterID, 32)
                net.WriteUInt(action.level, 8)
            net.SendToServer()
        end
    end
end

--- Lays out the door's state, its actions and its keys.
function PANEL:Rebuild()
    self.scroller:Clear()

    local payload = self.payload
    local level = payload.level

    if ( payload.bBuyable ) then
        self:AddText("Nobody owns this door. Buying it gives you its keys until your character leaves.")
        self:AddButton("Buy for " .. DOORS:FormatPrice(payload.price), function()
            net.Start("marauth.doors.buy")
                net.WriteUInt(payload.door, 16)
            net.SendToServer()
        end, MARAUTH_COLOR_SUCCESS)

        return
    end

    -- The door went to someone else, or the player's keys were taken.
    if ( level < MARAUTH_DOOR_ACCESS_TENANT ) then
        self:Remove()
        return
    end

    self:AddText("Your keys: " .. ( MARAUTH_DOOR_ACCESS_NAMES[level] or "None" ))

    if ( level >= MARAUTH_DOOR_ACCESS_OWNER ) then
        local sell
        sell = self:AddButton("Sell for " .. DOORS:FormatPrice(payload.sellPrice), function()
            if ( !self.bConfirmSell ) then
                self.bConfirmSell = true
                sell.label = "Click again to sell"
                return
            end

            net.Start("marauth.doors.sell")
                net.WriteUInt(payload.door, 16)
            net.SendToServer()
        end, MARAUTH_COLOR_ERROR)
    end

    self:AddHeading("Keys")

    for _, entry in ipairs(payload.entries) do
        local actions = {}
        local bManageable = entry.id != self.characterID and entry.level < level

        if ( bManageable and level >= MARAUTH_DOOR_ACCESS_OWNER ) then
            if ( entry.level == MARAUTH_DOOR_ACCESS_GUEST ) then
                actions[#actions + 1] = { text = "Make tenant", level = MARAUTH_DOOR_ACCESS_TENANT }
            else
                actions[#actions + 1] = { text = "Make guest", level = MARAUTH_DOOR_ACCESS_GUEST }
            end
        end

        if ( bManageable ) then
            actions[#actions + 1] = { text = "Take keys", level = MARAUTH_DOOR_ACCESS_NONE, accent = MARAUTH_COLOR_ERROR }
        end

        local detail = MARAUTH_DOOR_ACCESS_NAMES[entry.level] .. ( entry.bOnline and "" or " - away" )
        self:AddRow(entry.name, entry.id == self.characterID and ( detail .. " - you" ) or detail, actions, entry.id)
    end

    self:AddHeading("Nearby")

    if ( #payload.nearby == 0 ) then
        self:AddText("Nobody is standing near the door.", MARAUTH_COLOR_WHITE_50)
        return
    end

    for _, row in ipairs(payload.nearby) do
        local actions = {
            { text = "Give key", level = MARAUTH_DOOR_ACCESS_GUEST },
        }

        if ( level >= MARAUTH_DOOR_ACCESS_OWNER ) then
            actions[#actions + 1] = { text = "Make tenant", level = MARAUTH_DOOR_ACCESS_TENANT }
        end

        self:AddRow(row.name, nil, actions, row.id)
    end
end

--- Closes the menu once the door is gone or the player has walked away from it.
function PANEL:Think()
    local client = LocalPlayer()
    if ( !IsValid(self.door) or !client:Alive() or gui.IsGameUIVisible() ) then
        self:Remove()
        return
    end

    local origin = client:GetShootPos()
    local closeDistance = MARAUTH_DOORS_REACH * CLOSE_DISTANCE_SCALE
    if ( origin:DistToSqr(self.door:NearestPoint(origin)) > closeDistance * closeDistance ) then
        self:Remove()
    end
end

function PANEL:Paint(width, height)
    surface.SetDrawColor(MARAUTH_COLOR_BLACK_90)
    surface.DrawRect(0, 0, width, height)

    surface.SetDrawColor(MARAUTH_COLOR_WHITE_20)
    surface.DrawOutlinedRect(0, 0, width, height, 1)

    local payload = self.payload
    local title = payload and DOORS:IsDoor(self.door) and ( payload.title or DOORS:GetDisplayTitle(self.door) ) or "Door"

    draw.SimpleText(string.upper(title or "Door"), "marauth.doors.title", ScreenScale(8), ScreenScale(14), MARAUTH_COLOR_WHITE, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)

    surface.SetDrawColor(MARAUTH_COLOR_WHITE_10)
    surface.DrawRect(ScreenScale(8), ScreenScale(24), width - ScreenScale(16), 1)
end

function PANEL:OnRemove()
    if ( DOORS.menu == self ) then DOORS.menu = nil end
end

vgui.Register("marauth.doors.menu", PANEL, "EditablePanel")
