local KEEP_BONES = { "pelvis", "thigh", "calf", "knee", "shin", "ankle", "foot", "toe", "leg" }
local VECTOR_ONE = Vector(1, 1, 1)
local VECTOR_ZERO = Vector(0, 0, 0)
local VIEW_TOLERANCE_SQR = 48 * 48

--- Returns whether a playermodel bone belongs to the lower body and stays visible.
---@realm client
---@param boneName string The bone name.
---@return boolean bKeep
local function IsLegBone(boneName)
    boneName = string.lower(boneName or "")

    for _, part in ipairs(KEEP_BONES) do
        if ( string.find(boneName, part, 1, true) ) then return true end
    end

    return false
end

local ANCHOR_BONES = { "ValveBiped.Bip01_Spine", "ValveBiped.Bip01_Pelvis" }

--- Records which bones of the legs entity are collapsed, and the waist bone they are all gathered at, once per model.
---@realm client
---@param legs Entity The legs entity.
local function CacheHiddenBones(legs)
    local count = legs:GetBoneCount()
    if ( !count or count <= 0 ) then return end

    local hidden = {}

    for i = 0, count - 1 do
        if ( !IsLegBone(legs:GetBoneName(i)) ) then
            hidden[i] = true
        end
    end

    local anchor
    for _, name in ipairs(ANCHOR_BONES) do
        anchor = legs:LookupBone(name)
        if ( anchor ) then break end
    end

    legs.playermodelHandsHidden = hidden
    legs.playermodelHandsAnchor = anchor
end

--- Collapses every bone that is not part of the legs (spine, head, both whole arms down to the fingers, and anything else) to zero size at one shared point at the waist. Gathering them at a single point matters: collapsing each bone where it stands leaves a triangle spread between two bones as a thin shard, which is what hanging hands looked like beside the hips. Bones the engine is not setting up this frame are skipped.
---@realm client
---@param legs Entity The legs entity.
---@param boneCount number The number of bones to place.
local function BuildLegBones(legs, boneCount)
    local hidden = legs.playermodelHandsHidden
    if ( !hidden ) then return end

    local anchorMatrix = legs.playermodelHandsAnchor and legs:GetBoneMatrix(legs.playermodelHandsAnchor)
    local anchorPos = anchorMatrix and anchorMatrix:GetTranslation() or legs:GetPos()

    for i = 0, boneCount - 1 do
        if ( !hidden[i] ) then continue end

        -- A bone with no matrix is not being set up this frame (LOD or bone mask), and the engine refuses writes to it with an error pcall cannot silence, so it is left alone.
        if ( !legs:GetBoneMatrix(i) ) then continue end

        local matrix = Matrix()
        matrix:SetTranslation(anchorPos)
        matrix:SetScale(VECTOR_ZERO)
        pcall(legs.SetBoneMatrix, legs, i, matrix)
    end
end

--- Returns whether the local player's own legs should be drawn under the first-person view right now. Third person, vehicles, noclip, spectating, death, a hidden player and a borrowed view all hide them.
---@realm client
---@param client Player The local player.
---@return boolean bDraw
function marauth.playermodelHands:ShouldDrawLegs(client)
    if ( !MARAUTH_CONFIG_PLAYERMODEL_HANDS_LEGS ) then return false end
    if ( !marauth.option:Get("playermodelHands.legs", true) ) then return false end
    if ( !IsValid(client) or !client:Alive() ) then return false end
    if ( client:ShouldDrawLocalPlayer() ) then return false end
    if ( client:InVehicle() ) then return false end
    if ( client:GetObserverMode() != OBS_MODE_NONE ) then return false end
    if ( client:GetMoveType() == MOVETYPE_NOCLIP ) then return false end
    if ( client:GetNoDraw() ) then return false end
    if ( GetViewEntity() != client ) then return false end

    return true
end

--- Returns whether the view being rendered is the player's own eyes, so mirrors, water reflections and cameras elsewhere do not get a pair of floating legs.
---@realm client
---@param client Player The local player.
---@return boolean bOwnView
function marauth.playermodelHands:IsOwnView(client)
    return EyePos():DistToSqr(client:EyePos()) <= VIEW_TOLERANCE_SQR
end

--- Builds or refreshes the copy of the player's model whose legs are drawn in first person, matching skin, bodygroups, materials, color, the playing animation and its pose parameters, and placing it a little behind the eyes so the torso stays out of view.
---@realm client
---@param client Player The local player.
---@return Entity|nil legs The legs entity, or nil when it could not be created.
function marauth.playermodelHands:GetLegs(client)
    local model = client:GetModel()
    local legs = self.legsEntity

    if ( !IsValid(legs) ) then
        legs = ClientsideModel(model, RENDERGROUP_OPAQUE)
        if ( !IsValid(legs) ) then return end

        legs:SetNoDraw(true)
        legs:AddCallback("BuildBonePositions", BuildLegBones)
        self.legsEntity = legs
    end

    if ( legs:GetModel() != model ) then
        legs:SetModel(model)
        legs.playermodelHandsHidden = nil
    end

    if ( !legs.playermodelHandsHidden ) then
        CacheHiddenBones(legs)
    end

    legs:SetSkin(client:GetSkin())

    for i = 0, client:GetNumBodyGroups() - 1 do
        legs:SetBodygroup(i, client:GetBodygroup(i))
    end

    legs:SetMaterial(client:GetMaterial())

    for i = 0, #client:GetMaterials() - 1 do
        legs:SetSubMaterial(i, client:GetSubMaterial(i))
    end

    legs:SetColor(client:GetColor())
    legs:SetRenderMode(client:GetRenderMode())

    legs.GetPlayerColor = function()
        return IsValid(client) and client:GetPlayerColor() or VECTOR_ONE
    end

    legs:SetSequence(client:GetSequence())
    legs:SetCycle(client:GetCycle())

    -- The client reads pose parameters back normalised to 0-1, so they are mapped onto the copy's real range.
    for i = 0, client:GetNumPoseParameters() - 1 do
        local name = client:GetPoseParameterName(i)
        local min, max = legs:GetPoseParameterRange(i)

        if ( name and min and max ) then
            legs:SetPoseParameter(name, math.Remap(client:GetPoseParameter(name), 0, 1, min, max))
        end
    end

    local angles = Angle(0, client:EyeAngles().y, 0)
    local offset = tonumber(MARAUTH_CONFIG_PLAYERMODEL_HANDS_LEGS_OFFSET) or 24

    legs:SetPos(client:GetPos() - angles:Forward() * offset)
    legs:SetAngles(angles)
    legs:InvalidateBoneCache()

    return legs
end

--- Removes the legs entity, used on shutdown and reload.
---@realm client
function marauth.playermodelHands:RemoveLegs()
    if ( IsValid(self.legsEntity) ) then
        self.legsEntity:Remove()
    end

    self.legsEntity = nil
end

marauth.playermodelHands:RemoveLegs()
