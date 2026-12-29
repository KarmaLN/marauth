--- Dark greyscale Derma skin for every stock control the framework does not draw itself: the spawnmenu and its spawnlists, the context menu, tool panels, property sheets, menus and plain `DFrame` windows. Adapted from the Parallax Framework's dark skin, see `THIRD_PARTY_NOTICES.md`.
---
--- Panels that set their own skin, such as the World Editor's, keep it. A schema or addon swaps this one out by returning another skin name from its own `ForceDermaSkin`.
---@realm client
 
--- Name the skin is registered under, for `derma.GetNamedSkin` and `Panel:SetSkin`.
MARAUTH_SKIN_NAME = "Marauth"
 
-- Corner radius, in pixels, of panels, tabs and headers.
local RADIUS = 4
 
-- Corner radius, in pixels, of small controls such as scroll grips and arrow buttons.
local RADIUS_SMALL = 2
 
-- Height of a `DFrame` title bar. Derma hardcodes it.
local FRAME_HEADER_HEIGHT = 24
 
-- Pixels an active tab reaches below the top edge of its property sheet. Derma hardcodes it.
local TAB_OVERLAP = 8
 
-- Width of the icon gutter in a menu that draws one.
local MENU_COLUMN_WIDTH = 24
 
-- Corners of each arrow as fractions of its size, listed clockwise because `surface.DrawPoly` culls anything else.
local ARROWS = {
    down = { 0, 0, 1, 0, 0.5, 1 },
    up = { 0.5, 0, 1, 1, 0, 1 },
    right = { 0, 0, 1, 0.5, 0, 1 },
    left = { 1, 0, 1, 1, 0, 0.5 },
}
 
-- Vertices reused by every arrow, so painting one allocates nothing.
local arrowVertices = { { x = 0, y = 0 }, { x = 0, y = 0 }, { x = 0, y = 0 } }
 
local SKIN = {
    PrintName = "Marauth Dark",
    Author = "Parallax Framework, adapted for Marauth",
    DermaVersion = 1,
}
 
SKIN.bg_alt1 = Color(25, 25, 25)
SKIN.bg_alt2 = Color(30, 30, 30)
SKIN.bg_color = Color(30, 30, 30)
SKIN.bg_color_bright = Color(45, 45, 45)
SKIN.bg_color_dark = Color(20, 20, 20)
SKIN.bg_color_sleep = Color(22, 22, 22)
SKIN.category_header_bg = Color(55, 55, 55)
SKIN.category_header_bg_closed = Color(40, 40, 40)
SKIN.frame_border = Color(80, 80, 80)
SKIN.frame_header = Color(70, 70, 70)
SKIN.frame_header_inactive = Color(45, 45, 45)
SKIN.panel_transback = Color(30, 30, 30, 150)
SKIN.tooltip = Color(60, 60, 60, 245)
 
SKIN.control_color = Color(90, 90, 90)
SKIN.control_color_active = Color(130, 130, 130)
SKIN.control_color_bright = Color(160, 160, 160)
SKIN.control_color_dark = Color(60, 60, 60)
SKIN.control_color_highlight = Color(120, 120, 120)
 
SKIN.control_bg_disabled = Color(25, 25, 25)
SKIN.control_border_disabled = Color(60, 60, 60)
SKIN.check_color = Color(220, 220, 220)
SKIN.check_color_disabled = MARAUTH_COLOR_GRAY
SKIN.checkbox_bg = Color(40, 40, 40)
SKIN.checkbox_border = Color(90, 90, 90)
SKIN.progress_color = Color(140, 140, 140)
SKIN.scroll_track = Color(25, 25, 25)
SKIN.selection_color = Color(90, 90, 90, 100)
 
SKIN.window_close = Color(180, 60, 60, 200)
SKIN.window_close_hover = Color(255, 80, 80)
SKIN.window_close_down = Color(220, 50, 50)
SKIN.window_close_disabled = Color(255, 100, 100, 50)
 
SKIN.listview_alt = Color(28, 28, 28)
SKIN.listview_hover = Color(65, 65, 65)
SKIN.listview_selected = MARAUTH_COLOR_GRAY
SKIN.combobox_selected = SKIN.listview_selected
 
SKIN.tab_bg_active = SKIN.bg_color
SKIN.tab_bg_inactive = Color(45, 45, 45)
SKIN.tab_accent = MARAUTH_COLOR_GRAY_LIGHT
 
SKIN.text_bright = MARAUTH_COLOR_WHITE
SKIN.text_dark = Color(180, 180, 180)
SKIN.text_highlight = Color(220, 220, 220)
SKIN.text_normal = Color(240, 240, 240)
 
SKIN.tree_bg_hover = Color(60, 60, 60)
SKIN.tree_bg_normal = Color(30, 30, 30)
SKIN.tree_bg_selected = MARAUTH_COLOR_GRAY
 
SKIN.colButtonBorder = Color(80, 80, 80)
SKIN.colButtonBorderHighlight = Color(140, 140, 140, 150)
SKIN.colButtonBorderShadow = Color(0, 0, 0, 180)
SKIN.colButtonText = Color(245, 245, 245)
SKIN.colButtonTextDisabled = Color(160, 160, 160)
SKIN.colCategoryText = MARAUTH_COLOR_WHITE
SKIN.colCategoryTextInactive = Color(210, 210, 210)
SKIN.colCollapsibleCategory = Color(40, 40, 40, 200)
SKIN.colMenuBG = Color(35, 35, 35, 245)
SKIN.colMenuBorder = Color(80, 80, 80)
SKIN.colMenuColumn = Color(25, 25, 25)
SKIN.colMenuHover = Color(60, 60, 60)
SKIN.colMenuSpacer = Color(70, 70, 70)
SKIN.colNumSliderNotch = Color(100, 100, 100, 150)
SKIN.colNumberWangBG = Color(40, 40, 40)
SKIN.colPropertySheet = Color(40, 40, 40)
SKIN.colTab = SKIN.colPropertySheet
SKIN.colTabInactive = Color(30, 30, 30)
SKIN.colTabShadow = Color(0, 0, 0, 200)
SKIN.colTabText = MARAUTH_COLOR_WHITE
SKIN.colTabTextInactive = Color(220, 220, 220)
SKIN.colTextEntryBG = Color(35, 35, 35)
SKIN.colTextEntryBorder = Color(80, 80, 80)
SKIN.colTextEntryText = Color(245, 245, 245)
SKIN.colTextEntryTextCursor = Color(220, 220, 220)
SKIN.colTextEntryTextHighlight = Color(130, 130, 130)
SKIN.colTextEntryTextPlaceholder = Color(170, 170, 170)
 
SKIN.fontCategoryHeader = "marauth.ui.header"
SKIN.fontFrame = "marauth.ui.body"
SKIN.fontTab = "marauth.ui.body"
 
SKIN.texGradientDown = Material("gui/gradient_down")
SKIN.texGradientUp = Material("gui/gradient_up")
 
-- Derma reads `Colours` for text, so `Button` holds label colours and `ButtonBG` the fills behind them.
SKIN.Colours = {
    Window = {
        TitleActive = MARAUTH_COLOR_WHITE,
        TitleInactive = Color(180, 180, 180),
    },
    Button = {
        Normal = Color(245, 245, 245),
        Hover = MARAUTH_COLOR_WHITE,
        Down = MARAUTH_COLOR_WHITE,
        Disabled = Color(130, 130, 130),
    },
    ButtonBG = {
        Normal = Color(60, 60, 60),
        Hover = Color(80, 80, 80),
        Down = Color(90, 90, 90),
        Disabled = Color(40, 40, 40),
    },
    Tab = {
        Active = {
            Normal = Color(245, 245, 245),
            Hover = MARAUTH_COLOR_WHITE,
            Down = MARAUTH_COLOR_WHITE,
            Disabled = Color(140, 140, 140),
        },
        Inactive = {
            Normal = Color(210, 210, 210),
            Hover = Color(230, 230, 230),
            Down = Color(240, 240, 240),
            Disabled = Color(120, 120, 120),
        },
    },
    Label = {
        Default = Color(240, 240, 240),
        Bright = MARAUTH_COLOR_WHITE,
        Dark = Color(240, 240, 240),
        Highlight = MARAUTH_COLOR_GRAY_LIGHT,
    },
    Tree = {
        Lines = Color(120, 120, 120),
        Normal = Color(220, 220, 220),
        Hover = MARAUTH_COLOR_WHITE,
        Selected = MARAUTH_COLOR_WHITE,
    },
    Properties = {
        Border = Color(70, 70, 70),
        Title = Color(245, 245, 245),
        Line_Normal = Color(35, 35, 35),
        Line_Hover = Color(60, 60, 60),
        Line_Selected = Color(90, 90, 90),
        Column_Normal = Color(35, 35, 35),
        Column_Hover = Color(55, 55, 55),
        Column_Selected = Color(80, 80, 80),
        Column_Disabled = Color(25, 25, 25),
        Label_Normal = Color(245, 245, 245),
        Label_Hover = MARAUTH_COLOR_WHITE,
        Label_Selected = MARAUTH_COLOR_WHITE,
        Label_Disabled = Color(130, 130, 130),
    },
    Category = {
        Header = MARAUTH_COLOR_WHITE,
        Header_Closed = Color(210, 210, 210),
        Line = {
            Text = Color(245, 245, 245),
            Text_Hover = MARAUTH_COLOR_WHITE,
            Text_Selected = MARAUTH_COLOR_WHITE,
            Text_Disabled = Color(130, 130, 130),
            Button = Color(38, 38, 38),
            Button_Hover = Color(60, 60, 60),
            Button_Selected = Color(100, 100, 100),
            Button_Disabled = Color(30, 30, 30),
        },
        LineAlt = {
            Text = Color(245, 245, 245),
            Text_Hover = MARAUTH_COLOR_WHITE,
            Text_Selected = MARAUTH_COLOR_WHITE,
            Text_Disabled = Color(130, 130, 130),
            Button = Color(33, 33, 33),
            Button_Hover = Color(60, 60, 60),
            Button_Selected = Color(100, 100, 100),
            Button_Disabled = Color(28, 28, 28),
        },
    },
    TooltipText = Color(245, 245, 245),
}
 
local function DrawRect(x, y, w, h, color)
    surface.SetDrawColor(color.r, color.g, color.b, color.a)
    surface.DrawRect(x, y, w, h)
end
 
local function DrawBorderedRect(x, y, w, h, color, border)
    DrawRect(x, y, w, h, color)
    surface.SetDrawColor(border.r, border.g, border.b, border.a)
    surface.DrawOutlinedRect(x, y, w, h, 1)
end
 
-- Fills a rounded box, multiplied by `tint` when there is one. Stock Derma tints its light textures the same way, so a near-white background colour chosen for the default skin stays dark here.
local function DrawTintedBox(w, h, color, tint)
    if ( !tint ) then
        marauth.render.Draw(RADIUS, 0, 0, w, h, color)
        return
    end
 
    marauth.render.Rect(0, 0, w, h):Rad(RADIUS):Color(color.r * tint.r / 255, color.g * tint.g / 255, color.b * tint.b / 255, color.a * tint.a / 255):Draw()
end
 
local function DrawArrow(direction, cx, cy, size, color)
    local corners = ARROWS[direction]
    local x = math.floor(cx - size / 2)
    local y = math.floor(cy - size / 2)
 
    for i = 1, 3 do
        local vertex = arrowVertices[i]
        vertex.x = x + corners[i * 2 - 1] * size
        vertex.y = y + corners[i * 2] * size
    end
 
    surface.SetDrawColor(color.r, color.g, color.b, color.a)
    draw.NoTexture()
    surface.DrawPoly(arrowVertices)
end
 
local function DrawCheck(x, y, w, h, color)
    local midX = math.floor(x + w * 0.42)
    local bottom = math.floor(y + h - 4)
    local left = math.floor(x + 3)
    local right = math.floor(x + w - 4)
    local middle = math.floor(y + h / 2)
    local top = math.floor(y + 3)
 
    surface.SetDrawColor(color.r, color.g, color.b, color.a)
 
    for offset = 0, 1 do
        surface.DrawLine(left, middle - offset, midX, bottom - offset)
        surface.DrawLine(midX, bottom - offset, right, top - offset)
    end
end
 
local function DrawRadio(skin, x, y, size, bChecked, bEnabled)
    local cx, cy = x + size / 2, y + size / 2
 
    marauth.render.DrawCircle(cx, cy, size, bEnabled and skin.checkbox_bg or skin.control_bg_disabled)
    marauth.render.DrawCircleOutlined(cx, cy, size, bEnabled and skin.checkbox_border or skin.control_border_disabled, 1)
 
    if ( bChecked ) then
        marauth.render.DrawCircle(cx, cy, math.max(4, size - 8), bEnabled and skin.check_color or skin.check_color_disabled)
    end
end
 
-- The fill for a control in its current state. `bHeld` marks a control that reads as pressed for a reason beyond the mouse, such as a toggled button.
local function GetFace(skin, panel, bHeld)
    local faces = skin.Colours.ButtonBG
 
    if ( bHeld or panel.Depressed ) then return faces.Down end
    if ( !panel:IsEnabled() ) then return faces.Disabled end
    if ( panel.Hovered ) then return faces.Hover end
 
    return faces.Normal
end
 
local function DrawArrowButton(skin, panel, w, h, direction)
    if ( !panel.m_bBackground ) then return end
 
    marauth.render.Draw(RADIUS_SMALL, 0, 0, w, h, GetFace(skin, panel, panel:IsSelected()))
    DrawArrow(direction, w / 2, h / 2, 6, panel:IsEnabled() and skin.text_normal or skin.check_color_disabled)
end
 
function SKIN:PaintPanel(panel, w, h)
    if ( !panel.m_bBackground ) then return end
 
    marauth.render.Draw(RADIUS, 0, 0, w, h, panel.m_bgColor or self.bg_color)
end
 
function SKIN:PaintShadow(_, w, h)
    marauth.render.Draw(RADIUS, 0, 0, w, h, MARAUTH_COLOR_BLACK_30)
end
 
function SKIN:PaintFrame(panel, w, h)
    if ( panel.m_bPaintShadow ) then
        marauth.render.DrawShadows(0, 0, 0, w, h, MARAUTH_COLOR_BLACK_50, 8, 16)
    end
 
    DrawBorderedRect(0, 0, w, h, self.bg_color, self.frame_border)
    DrawRect(1, 1, w - 2, FRAME_HEADER_HEIGHT - 1, panel:HasHierarchicalFocus() and self.frame_header or self.frame_header_inactive)
end
 
function SKIN:PaintButton(panel, w, h)
    if ( !panel.m_bBackground ) then return end
 
    DrawBorderedRect(0, 0, w, h, GetFace(self, panel, panel:IsSelected() or panel:GetToggle()), self.colButtonBorder)
end
 
function SKIN:PaintTree(panel, w, h)
    if ( !panel.m_bBackground ) then return end
 
    DrawTintedBox(w, h, self.tree_bg_normal, panel.m_bgColor)
end
 
function SKIN:PaintCheckBox(panel, w, h)
    local bEnabled = panel:IsEnabled()
 
    DrawBorderedRect(0, 0, w, h, bEnabled and self.checkbox_bg or self.control_bg_disabled, bEnabled and self.checkbox_border or self.control_border_disabled)
 
    if ( panel:GetChecked() ) then
        DrawCheck(0, 0, w, h, bEnabled and self.check_color or self.check_color_disabled)
    end
end
 
function SKIN:PaintRadioButton(panel, w, h)
    DrawRadio(self, 0, 0, math.min(w, h), panel:GetChecked(), panel:IsEnabled())
end
 
function SKIN:PaintExpandButton(panel, w, h)
    DrawArrow(panel:GetExpanded() and "down" or "right", w / 2, h / 2, 8, self.text_normal)
end
 
function SKIN:PaintTextEntry(panel, w, h)
    if ( panel.m_bBackground ) then
        if ( !panel:IsEnabled() ) then
            DrawBorderedRect(0, 0, w, h, self.control_bg_disabled, self.control_border_disabled)
        else
            DrawBorderedRect(0, 0, w, h, self.colTextEntryBG, panel:HasFocus() and self.control_color_active or self.colTextEntryBorder)
        end
    end
 
    local text = panel:GetText()
    local placeholder = panel.GetPlaceholderText and panel:GetPlaceholderText()
    local placeholderColor = panel.GetPlaceholderColor and panel:GetPlaceholderColor()
 
    if ( ( !text or text == "" ) and placeholderColor and isstring(placeholder) and string.Trim(placeholder) != "" ) then
        if ( string.StartsWith(placeholder, "#") ) then
            placeholder = string.sub(placeholder, 2)
        end
 
        panel:SetText(language.GetPhrase(placeholder))
        panel:DrawTextEntryText(placeholderColor, panel:GetHighlightColor(), panel:GetCursorColor())
        panel:SetText(text or "")
 
        return
    end
 
    panel:DrawTextEntryText(panel:GetTextColor(), panel:GetHighlightColor(), panel:GetCursorColor())
end
 
function SKIN:PaintMenu(panel, w, h)
    DrawBorderedRect(0, 0, w, h, self.colMenuBG, self.colMenuBorder)
 
    if ( panel:GetDrawColumn() ) then
        DrawRect(1, 1, MENU_COLUMN_WIDTH, h - 2, self.colMenuColumn)
    end
end
 
function SKIN:PaintMenuSpacer(_, w, h)
    DrawRect(0, 0, w, h, self.colMenuSpacer)
end
 
function SKIN:PaintMenuOption(panel, w, h)
    local bEnabled = panel:IsEnabled()
 
    if ( panel.m_bBackground ) then
        if ( !bEnabled ) then
            DrawRect(0, 0, w, h, MARAUTH_COLOR_BLACK_30)
        elseif ( panel.Hovered or panel.Highlight ) then
            DrawRect(0, 0, w, h, self.colMenuHover)
        end
    end
 
    local y = math.floor(h / 2 - 7)
 
    if ( panel:GetRadio() ) then
        DrawRadio(self, 5, y, 15, panel:GetChecked(), bEnabled)
    elseif ( panel:GetChecked() ) then
        DrawCheck(5, y, 15, 15, bEnabled and self.check_color or self.check_color_disabled)
    end
end
 
function SKIN:PaintMenuRightArrow(_, w, h)
    DrawArrow("right", w / 2, h / 2, 6, self.text_normal)
end
 
function SKIN:PaintPropertySheet(panel, w, h)
    local activeTab = panel:GetActiveTab()
    local offset = IsValid(activeTab) and activeTab:GetTall() - TAB_OVERLAP or 0
 
    DrawBorderedRect(0, offset, w, h - offset, self.bg_color, self.frame_border)
end
 
function SKIN:PaintTab(panel, w, h)
    if ( panel:IsActive() ) then
        self:PaintActiveTab(panel, w, h)
        return
    end
 
    marauth.render.Draw(RADIUS, 0, 0, w, h, self.tab_bg_inactive, marauth.render.NO_BL + marauth.render.NO_BR)
end
 
function SKIN:PaintActiveTab(_, w, h)
    local tall = h - TAB_OVERLAP + 1
 
    marauth.render.Draw(RADIUS, 0, 0, w, tall, self.frame_border, marauth.render.NO_BL + marauth.render.NO_BR)
    marauth.render.Draw(RADIUS, 1, 1, w - 2, tall - 1, self.tab_bg_active, marauth.render.NO_BL + marauth.render.NO_BR)
    DrawRect(RADIUS, 0, w - RADIUS * 2, 1, self.tab_accent)
end
 
function SKIN:PaintWindowCloseButton(panel, w, h)
    if ( !panel.m_bBackground ) then return end
 
    local color = self.window_close
 
    if ( !panel:IsEnabled() ) then
        color = self.window_close_disabled
    elseif ( panel.Depressed or panel:IsSelected() ) then
        color = self.window_close_down
    elseif ( panel.Hovered ) then
        color = self.window_close_hover
    end
 
    marauth.render.Draw(RADIUS_SMALL, 0, 0, w, h, color)
 
    local size = math.floor(math.min(w, h) * 0.6)
    if ( marauth.glyph:DrawCentered("x", w / 2, h / 2, size, MARAUTH_COLOR_WHITE) ) then return end
 
    local left, top = math.floor(( w - size ) / 2), math.floor(( h - size ) / 2)
    surface.SetDrawColor(MARAUTH_COLOR_WHITE)
    surface.DrawLine(left, top, left + size, top + size)
    surface.DrawLine(left + size, top, left, top + size)
end
 
function SKIN:PaintWindowMinimizeButton(panel, w, h)
    if ( !panel.m_bBackground ) then return end
 
    local size = math.floor(math.min(w, h) * 0.5)
 
    marauth.render.Draw(RADIUS_SMALL, 0, 0, w, h, GetFace(self, panel, panel:IsSelected()))
    DrawRect(math.floor(( w - size ) / 2), math.floor(( h + size ) / 2) - 2, size, 2, panel:IsEnabled() and self.text_bright or self.check_color_disabled)
end
 
function SKIN:PaintWindowMaximizeButton(panel, w, h)
    if ( !panel.m_bBackground ) then return end
 
    local size = math.floor(math.min(w, h) * 0.5)
    local color = panel:IsEnabled() and self.text_bright or self.check_color_disabled
 
    marauth.render.Draw(RADIUS_SMALL, 0, 0, w, h, GetFace(self, panel, panel:IsSelected()))
    surface.SetDrawColor(color.r, color.g, color.b, color.a)
    surface.DrawOutlinedRect(math.floor(( w - size ) / 2), math.floor(( h - size ) / 2), size, size, 1)
end
 
function SKIN:PaintVScrollBar(_, w, h)
    marauth.render.Draw(RADIUS_SMALL, 0, 0, w, h, self.scroll_track)
end
 
SKIN.PaintHScrollBar = SKIN.PaintVScrollBar
 
function SKIN:PaintScrollBarGrip(panel, w, h)
    marauth.render.Draw(RADIUS_SMALL, 0, 0, w, h, GetFace(self, panel))
end
 
function SKIN:PaintButtonDown(panel, w, h)
    DrawArrowButton(self, panel, w, h, "down")
end
 
function SKIN:PaintButtonUp(panel, w, h)
    DrawArrowButton(self, panel, w, h, "up")
end
 
function SKIN:PaintButtonLeft(panel, w, h)
    DrawArrowButton(self, panel, w, h, "left")
end
 
function SKIN:PaintButtonRight(panel, w, h)
    DrawArrowButton(self, panel, w, h, "right")
end
 
function SKIN:PaintComboDownArrow(panel, w, h)
    DrawArrow("down", w / 2, h / 2, 8, panel.ComboBox:IsEnabled() and self.text_normal or self.check_color_disabled)
end
 
function SKIN:PaintComboBox(panel, w, h)
    if ( !panel:IsEnabled() ) then
        DrawBorderedRect(0, 0, w, h, self.control_bg_disabled, self.control_border_disabled)
        return
    end
 
    local border = self.colTextEntryBorder
 
    if ( panel.Depressed or panel:IsMenuOpen() ) then
        border = self.control_color_active
    elseif ( panel.Hovered ) then
        border = self.control_color_highlight
    end
 
    DrawBorderedRect(0, 0, w, h, self.colTextEntryBG, border)
end
 
function SKIN:PaintListBox(_, w, h)
    DrawBorderedRect(0, 0, w, h, self.bg_color_dark, self.colTextEntryBorder)
end
 
function SKIN:PaintNumberUp(panel, w, h)
    marauth.render.Draw(RADIUS_SMALL, 0, 0, w, h, GetFace(self, panel))
    DrawArrow("up", w / 2, h / 2, 6, self.text_normal)
end
 
function SKIN:PaintNumberDown(panel, w, h)
    marauth.render.Draw(RADIUS_SMALL, 0, 0, w, h, GetFace(self, panel))
    DrawArrow("down", w / 2, h / 2, 6, self.text_normal)
end
 
function SKIN:PaintTreeNode(panel, _, h)
    if ( !panel.m_bDrawLines ) then return end
 
    DrawRect(9, 0, 1, panel.m_bLastChild and 7 or h, self.Colours.Tree.Lines)
    surface.DrawRect(9, 7, 9, 1)
end
 
function SKIN:PaintTreeNodeButton(panel, _, h)
    if ( !panel.m_bSelected ) then return end
 
    local textWide = panel:GetTextSize()
    marauth.render.Draw(RADIUS_SMALL, 38, 0, textWide + 6, h, self.selection_color)
end
 
function SKIN:PaintSelection(_, w, h)
    DrawRect(0, 0, w, h, self.selection_color)
end
 
function SKIN:PaintSliderKnob(panel, w, h)
    marauth.render.Draw(RADIUS, 0, 0, w, h, self.control_color_active)
    marauth.render.Draw(RADIUS - 1, 1, 1, w - 2, h - 2, GetFace(self, panel))
end
 
function SKIN:PaintNumSlider(panel, w, h)
    local y = math.floor(h / 2) - 1
 
    DrawRect(8, y, w - 15, 1, panel:GetNotchColor())
 
    local notches = panel:GetNotches()
    if ( !notches or notches <= 0 ) then return end
 
    local wide = w - 16
    local space = math.max(2, wide / notches)
 
    for i = 0, math.ceil(wide / space) do
        surface.DrawRect(8 + i * space, y + 4, 1, 5)
    end
end
 
function SKIN:PaintProgress(panel, w, h)
    DrawBorderedRect(0, 0, w, h, self.bg_color_dark, self.frame_border)
 
    local wide = ( w - 4 ) * math.Clamp(panel:GetFraction() or 0, 0, 1)
    if ( wide < 1 ) then return end
 
    marauth.render.Draw(RADIUS_SMALL, 2, 2, wide, h - 4, self.progress_color)
end
 
function SKIN:PaintCollapsibleCategory(panel, w, h)
    local headerTall = panel:GetHeaderHeight()
 
    if ( h <= headerTall ) then
        local bExpanded = panel:GetExpanded()
 
        marauth.render.Draw(RADIUS, 0, 0, w, h, bExpanded and self.category_header_bg or self.category_header_bg_closed)
 
        if ( !bExpanded ) then
            DrawArrow("down", w - 10, h / 2, 8, self.text_normal)
        end
 
        return
    end
 
    marauth.render.Draw(RADIUS, 0, 0, w, headerTall, self.category_header_bg, marauth.render.NO_BL + marauth.render.NO_BR)
    DrawRect(0, headerTall, w, h - headerTall, self.bg_color)
end
 
function SKIN:PaintCategoryList(panel, w, h)
    DrawTintedBox(w, h, self.bg_color, panel:GetBackgroundColor())
    marauth.render.DrawOutlined(RADIUS, 0, 0, w, h, self.frame_border, 1)
end
 
function SKIN:PaintCategoryButton(panel, w, h)
    local colors = panel.AltLine and self.Colours.Category.LineAlt or self.Colours.Category.Line
    local color = colors.Button
 
    if ( !panel:IsEnabled() ) then
        color = colors.Button_Disabled
    elseif ( panel.Depressed or panel.m_bSelected ) then
        color = colors.Button_Selected
    elseif ( panel.Hovered ) then
        color = colors.Button_Hover
    end
 
    DrawRect(0, 0, w, h, color)
end
 
function SKIN:PaintListViewLine(panel, w, h)
    if ( panel:IsSelected() ) then
        DrawRect(0, 0, w, h, self.listview_selected)
    elseif ( panel.Hovered ) then
        DrawRect(0, 0, w, h, self.listview_hover)
    elseif ( panel.m_bAlt ) then
        DrawRect(0, 0, w, h, self.listview_alt)
    end
end
 
function SKIN:PaintListView(panel, w, h)
    if ( !panel.m_bBackground ) then return end
 
    DrawBorderedRect(0, 0, w, h, self.bg_color_dark, self.colTextEntryBorder)
end
 
function SKIN:PaintTooltip(_, w, h)
    DrawBorderedRect(0, 0, w, h, self.tooltip, self.control_color)
end
 
function SKIN:PaintMenuBar(_, w, h)
    DrawRect(0, 0, w, h, self.colMenuBG)
end
 
-- Backdrop of a `DProperties` category's rows.
local function PaintPropertyRows(panel, w, h)
    DrawRect(0, 0, w, h, panel:GetSkin().Colours.Properties.Line_Normal)
end
 
-- Header of a `DProperties` category. Skins without the colour fall back to the shared border colour.
local function PaintPropertyHeader(panel, w, h)
    local skin = panel:GetSkin()
 
    DrawRect(0, 0, w, h, skin.category_header_bg or skin.Colours.Properties.Border)
end
 
-- `DProperties` paints its rows on a hardcoded white backdrop that no skin can reach, so its category builder is wrapped in place. The stock function is kept on the control, which stops a Lua refresh from wrapping the wrapper.
local PROPERTIES = vgui.GetControlTable("DProperties")
 
if ( PROPERTIES and PROPERTIES.GetCategory ) then
    PROPERTIES.marauthGetCategory = PROPERTIES.marauthGetCategory or PROPERTIES.GetCategory
 
    --- Returns a category of the property list, creating it when asked, with its rows and header painted from the skin.
    ---@realm client
    ---@param name string Category name.
    ---@param bCreate? boolean Whether to create the category when it does not exist.
    ---@return Panel|nil category
    function PROPERTIES:GetCategory(name, bCreate)
        local category = PROPERTIES.marauthGetCategory(self, name, bCreate)
        if ( !IsValid(category) ) then return category end
 
        if ( IsValid(category.Container) ) then
            category.Container.Paint = PaintPropertyRows
        end
 
        if ( IsValid(category.Header) ) then
            category.Header.Paint = PaintPropertyHeader
        end
 
        return category
    end
end
 
derma.DefineSkin(MARAUTH_SKIN_NAME, "Dark greyscale controls for the spawnmenu and stock Derma windows", SKIN)
 
--- Makes the framework's skin the default for every Derma panel that does not set its own.
---@realm client
---@return string skinName
function GM:ForceDermaSkin()
    return MARAUTH_SKIN_NAME
end
 
