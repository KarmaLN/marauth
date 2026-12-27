AddCSLuaFile("shared.lua")
AddCSLuaFile("cl_init.lua")
include("shared.lua")

--- Spawnmenu placement. Refuses players without the vendor privilege, then creates and saves a fresh vendor facing the player. In Build Mode the vendor is placed through the World Editor, which registers its own undo.
---@realm server
---@param client Player
---@param trace table
---@param class string
---@return Entity|nil entity
function ENT:SpawnFunction(client, trace, class)
    if ( !trace.Hit ) then return end

    if ( !marauth.vendor:CanEdit(client) ) then
        client:Notify("You don't have permission to place vendors.", MARAUTH_TYPE_ALERT)
        return
    end

    local angles = client:EyeAngles()
    angles.pitch = 0
    angles.roll = 0
    angles.yaw = angles.yaw + 180

    if ( marauth.vendor:IsBuilding(client) ) then
        local bPlaced, reason = marauth.builder:CreateEditorObject(client, { catalogId = "type:vendor:vendor", pos = trace.HitPos, ang = angles })
        if ( !bPlaced ) then marauth.builder:Respond(client, false, reason) end

        return
    end

    return marauth.vendor:Create(trace.HitPos, angles, client)
end

--- Configures the default model, a frozen bounding-box body and the idle animation.
---@realm server
function ENT:Initialize()
    self:SetModel(MARAUTH_VENDOR_DEFAULT_MODEL)
    self:SetUseType(SIMPLE_USE)
    self:DrawShadow(true)
    self:RebuildBody()
end

--- Rebuilds the physics body for the current model and plays an idle sequence the model has.
---@realm server
function ENT:RebuildBody()
    self:SetMoveType(MOVETYPE_NONE)
    self:SetSolid(SOLID_BBOX)
    self:PhysicsInit(SOLID_BBOX)
    self:SetCollisionGroup(COLLISION_GROUP_NONE)

    local physics = self:GetPhysicsObject()
    if ( IsValid(physics) ) then
        physics:EnableMotion(false)
        physics:Sleep()
    end

    for _, name in ipairs(self.IdleSequences) do
        local sequence = self:LookupSequence(name)

        if ( isnumber(sequence) and sequence >= 0 ) then
            self:ResetSequence(sequence)
            self:SetPlaybackRate(1)
            return
        end
    end

    self:ResetSequence(0)
end

--- Applies a sanitised configuration to the live entity: model, skin and the replicated name and description.
---@realm server
---@param config table
function ENT:ApplyConfig(config)
    if ( !istable(config) ) then return end

    if ( isstring(config.model) and util.IsValidModel(config.model) and self:GetModel() != config.model ) then
        self:SetModel(config.model)
        self:RebuildBody()
    end

    self:SetSkin(math.Clamp(config.skin or 0, 0, math.max(0, self:SkinCount() - 1)))
    self:SetSyncVar("vendor.name", config.name or MARAUTH_VENDOR_DEFAULT_NAME)
    self:SetSyncVar("vendor.description", config.description or "")
end

--- Keeps the entity ticking so the idle animation advances.
---@realm server
---@return boolean
function ENT:Think()
    self:NextThink(CurTime() + 0.2)
    return true
end

--- Routes a player's use to the vendor service.
---@realm server
---@param activator Entity
---@param caller Entity
function ENT:Use(activator, caller)
    if ( !IsValid(activator) or !activator:IsPlayer() ) then return end

    marauth.vendor:HandleUse(activator, self)
end

--- Tells the vendor service this entity is gone, which deletes the saved vendor unless the map is cleaning up or shutting down.
---@realm server
function ENT:OnRemove()
    marauth.vendor:OnEntityRemoved(self)
end
