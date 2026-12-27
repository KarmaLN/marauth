DEFINE_BASECLASS("marauth.create.step")

--- The faction step (`marauth.create.step.faction`): the first screen of character creation, listing every faction the player may pick. The faction decides the models offered on the steps after it.
---@class marauth.create.step.faction : marauth.create.step
local PANEL = {}

PANEL.framing = "body"

--- Builds the header. The rows are built in `Refresh`, since what the player may pick can change while the menu is open.
---@realm client
function PANEL:Build()
    self.section = self:AddSection(marauth.language:Get("factionselect.title"))
    self.rows = {}
end

--- Replaces the rows with one per faction.
---@realm client
---@param factions table Factions to list.
function PANEL:BuildRows(factions)
    for i = 1, #self.rows do
        self.rows[i]:SetVisible(false)
        self.rows[i]:Remove()
    end

    self.rows = {}
    self.factions = factions
    self.section:SetBody(factions[1] == nil and marauth.language:Get("factionselect.none") or nil)

    for i = 1, #factions do
        local faction = factions[i]

        local row = vgui.Create("marauth.factionselect.row", self)
        row:Dock(TOP)
        row:DockMargin(0, 0, 0, ScreenScale(2))
        row:SetFaction(faction)
        row.DoClick = function() self:Pick(faction) end

        self.rows[i] = row
    end
end

--- Rebuilds the list when the available factions changed and marks the selected one.
---@realm client
function PANEL:Refresh()
    local session = self:GetSession()
    if ( !istable(session) ) then return end

    local factions = marauth.factionSelect:GetAvailable(marauth.client)
    if ( !marauth.create:SameList(self.factions, factions) ) then
        self:BuildRows(factions)
    end

    for i = 1, #self.rows do
        self.rows[i]:SetSelected(factions[i].index == session.faction)
    end

    self:InvalidateLayout()
end

--- Puts the character in a faction. The creator then updates the models and later steps to match.
---@realm client
---@param faction table The chosen faction.
function PANEL:Pick(faction)
    self:Commit(function(session)
        session.faction = faction.index
    end)
end

--- Holds the player here until a faction they may use is selected.
---@realm client
---@return boolean bValid, string|nil reason
function PANEL:Validate()
    if ( marauth.factionSelect:CanCreate(marauth.client, marauth.faction:GetByIndex(self:GetSession().faction)) ) then return true end

    return false, "@factionselect.required"
end

vgui.Register("marauth.create.step.faction", PANEL, "marauth.create.step")

marauth.create:RegisterStep({
    id = "faction",
    order = 0,
    panel = "marauth.create.step.faction",
    title = "@factionselect.tab",
})
