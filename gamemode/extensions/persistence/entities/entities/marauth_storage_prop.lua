--- A storage container placed in the World Editor, which owns and saves its model, position, name and grid size. Its contents are a framework storage record, bound to it by `marauth.persistence.storage:BindPlacement`.
---@class marauth_storage_prop : ENT
ENT.Type = "anim"
ENT.Base = "base_anim"
ENT.PrintName = "Storage Prop"
ENT.Author = "KarmaLN"
ENT.Category = "Marauth"
ENT.Spawnable = false

if ( CLIENT ) then return end

--- Sets up the prop with the model the World Editor gave it before spawning. The scale is applied afterwards, by `UpdateBodyScale`.
---@realm server
function ENT:Initialize()
    if ( !util.IsValidModel(self:GetModel() or "") ) then
        self:SetModel(MARAUTH_CONFIG_PERSIST_STORAGE_MODEL)
    end

    self:SetModelScale(1, 0)
    self:SetUseType(SIMPLE_USE)
    self:BuildBody()
end

--- Builds the physics body of the current model at its normal size.
---@realm server
function ENT:BuildBody()
    self:PhysicsInit(SOLID_VPHYSICS)

    -- A model without a collision mesh gets a box, so it can still be aimed at and opened.
    if ( !IsValid(self:GetPhysicsObject()) ) then
        self:PhysicsInitBox(self:GetModelBounds())
    end

    self:SetMoveType(MOVETYPE_VPHYSICS)
    self:SetSolid(SOLID_VPHYSICS)
    self.bodyScale = 1
end

--- Matches the physics body to the model scale set in the World Editor, which on its own only changes how the model looks. The body is rebuilt at normal size first, because `Activate` scales whatever body is there.
---@realm server
---@param bFrozen boolean Whether the body stays frozen afterwards.
function ENT:UpdateBodyScale(bFrozen)
    local scale = self:GetModelScale()
    if ( self.bodyScale == scale ) then return end

    self:SetModelScale(1, 0)
    self:BuildBody()
    self:SetModelScale(scale, 0)
    self:Activate()
    self.bodyScale = scale

    local physics = self:GetPhysicsObject()
    if ( IsValid(physics) and bFrozen ) then
        physics:EnableMotion(false)
        physics:Sleep()
    end
end

--- Closes the container for whoever still has it open.
---@realm server
function ENT:OnRemove()
    marauth.persistence.storage:OnPlacedRemoved(self)
end
