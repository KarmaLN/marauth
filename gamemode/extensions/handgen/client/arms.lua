local KEEP_BONES = { "clavicle", "upperarm", "forearm", "hand", "finger", "wrist", "ulna", "bicep", "elbow" }
local VECTOR_ONE = Vector(1, 1, 1)
local VECTOR_ZERO = Vector(0, 0, 0)
local LEFT_ANCHOR = "ValveBiped.Bip01_L_UpperArm"
local RIGHT_ANCHOR = "ValveBiped.Bip01_R_UpperArm"

--- Returns whether a playermodel bone belongs to the arms and stays visible.
---@realm client
---@param boneName string The bone name.
---@return boolean bKeep
local function IsArmBone(boneName)
    boneName = string.lower(boneName or "")

    for _, part in ipairs(KEEP_BONES) do
        if ( string.find(boneName, part, 1, true) ) then return true end
    end

    return false
end

--- Returns -1 for a left-side bone, 1 for a right-side bone and 0 for a centre bone.
---@realm client
---@param boneName string The bone name.
---@return number side
local function GetBoneSide(boneName)
    boneName = string.lower(boneName or "")

    if ( string.find(boneName, "_l_", 1, true) or string.find(boneName, "left", 1, true) ) then return -1 end
    if ( string.find(boneName, "_r_", 1, true) or string.find(boneName, "right", 1, true) ) then return 1 end

    return 0
end

--- Returns the world position of a view model bone, or nil when the view model does not have it.
---@realm client
---@param viewModel Entity The view model.
---@param boneName string The bone name.
---@return Vector|nil position
local function GetViewModelBonePos(viewModel, boneName)
    local bone = viewModel:LookupBone(boneName)
    if ( !bone ) then return end

    local matrix = viewModel:GetBoneMatrix(bone)

    return matrix and matrix:GetTranslation()
end

--- Places every bone of the arms entity: arm bones the view model has are copied from it, arm bones it lacks follow their parent with their original offset, and every other bone is collapsed to zero size at the shoulder on its side so no body mesh is stretched across the view. Bones the engine is not setting up this frame (no readable matrix) are skipped, and a write the engine refuses is ignored, because the engine marks some bones unwriteable depending on LOD and bone mask.
---@realm client
---@param arms Entity The arms entity.
---@param boneCount number The number of bones to place.
local function BuildArmBones(arms, boneCount)
    local viewModel = arms.playermodelHandsViewModel
    if ( !IsValid(viewModel) ) then return end

    local leftPos = GetViewModelBonePos(viewModel, LEFT_ANCHOR)
    local rightPos = GetViewModelBonePos(viewModel, RIGHT_ANCHOR)
    local fallbackPos = viewModel:GetPos()
    leftPos = leftPos or rightPos or fallbackPos
    rightPos = rightPos or leftPos
    local centrePos = ( leftPos + rightPos ) * 0.5

    local original = {}
    local placed = {}

    for i = 0, boneCount - 1 do
        original[i] = arms:GetBoneMatrix(i)
    end

    for i = 0, boneCount - 1 do
        if ( !original[i] ) then continue end

        local boneName = arms:GetBoneName(i)
        local matrix

        if ( IsArmBone(boneName) ) then
            local vmBone = viewModel:LookupBone(boneName)
            if ( vmBone ) then
                matrix = viewModel:GetBoneMatrix(vmBone)
            else
                local parent = arms:GetBoneParent(i)
                if ( parent >= 0 and placed[parent] and original[parent] and original[i] ) then
                    matrix = placed[parent] * ( original[parent]:GetInverseTR() * original[i] )
                end
            end
        end

        if ( !matrix ) then
            local side = GetBoneSide(boneName)
            matrix = Matrix()
            matrix:SetTranslation(side < 0 and leftPos or ( side > 0 and rightPos or centrePos ))
            matrix:SetScale(VECTOR_ZERO)
        else
            placed[i] = matrix
        end

        pcall(arms.SetBoneMatrix, arms, i, matrix)
    end
end

--- Returns whether the playermodel's own arms should replace the hands for this player right now.
---@realm client
---@param client Player The local player.
---@return boolean bUseMesh
function marauth.playermodelHands:ShouldUseMesh(client)
    if ( !MARAUTH_CONFIG_PLAYERMODEL_HANDS_MESH ) then return false end

    local mode = marauth.option:Get("playermodelHands.mode", "auto")
    if ( mode == "off" ) then return false end
    if ( mode == "always" ) then return true end
    if ( self:GetRegisteredHands(client) ) then return false end
    if ( MARAUTH_CONFIG_PLAYERMODEL_HANDS_BEAT_ROLES ) then return true end

    local hands = client:GetHands()

    return !IsValid(hands) or self:IsDefaultHandsModel(hands:GetModel())
end

--- Returns whether the held weapon draws c_ style hands that can carry the playermodel's arms.
---@realm client
---@param weapon Weapon The active weapon.
---@param viewModel Entity The view model being drawn.
---@return boolean bWantsHands
function marauth.playermodelHands:WeaponWantsHands(weapon, viewModel)
    if ( !IsValid(weapon) or !IsValid(viewModel) ) then return false end
    if ( weapon:IsScripted() and !weapon.UseHands ) then return false end

    return viewModel:LookupBone("ValveBiped.Bip01_R_Hand") != nil
end

--- Builds or refreshes the copy of the player's model whose arms follow the view model, matching skin, bodygroups and player color.
---@realm client
---@param client Player The local player.
---@param viewModel Entity The view model the arms follow.
---@return Entity|nil arms The arms entity, or nil when it could not be created.
function marauth.playermodelHands:GetArms(client, viewModel)
    local model = client:GetModel()
    local arms = self.armsEntity

    if ( !IsValid(arms) ) then
        arms = ClientsideModel(model, RENDERGROUP_VIEWMODEL)
        if ( !IsValid(arms) ) then return end

        arms:SetNoDraw(true)
        arms:AddCallback("BuildBonePositions", BuildArmBones)
        self.armsEntity = arms
    end

    if ( arms:GetModel() != model ) then
        arms:SetModel(model)
    end

    arms.playermodelHandsViewModel = viewModel
    arms:SetPos(viewModel:GetPos())
    arms:SetAngles(viewModel:GetAngles())
    arms:SetSkin(client:GetSkin())

    for i = 0, client:GetNumBodyGroups() - 1 do
        arms:SetBodygroup(i, client:GetBodygroup(i))
    end

    arms.GetPlayerColor = function()
        return IsValid(client) and client:GetPlayerColor() or VECTOR_ONE
    end

    return arms
end

--- Removes the arms entity, used on shutdown and reload.
---@realm client
function marauth.playermodelHands:RemoveArms()
    if ( IsValid(self.armsEntity) ) then
        self.armsEntity:Remove()
    end

    self.armsEntity = nil
end

marauth.playermodelHands:RemoveArms()
