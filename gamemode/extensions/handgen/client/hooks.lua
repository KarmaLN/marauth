local ADDON = ADDON

--- Hides the normal hands entity while the playermodel's own arms are drawn in its place.
---@realm client
---@return boolean|nil bHide
function ADDON:PreDrawPlayerHands(hands, viewModel, client, weapon)
    if ( client != LocalPlayer() ) then return end

    local handsService = marauth.playermodelHands
    if ( handsService:ShouldUseMesh(client) and handsService:WeaponWantsHands(weapon, viewModel) ) then
        return true
    end
end

--- Draws the playermodel's own arms on the viewmodel.
---@realm client
function ADDON:PostDrawViewModel(viewModel, client, weapon)
    if ( client != LocalPlayer() or !client:Alive() ) then return end

    local handsService = marauth.playermodelHands
    if ( !handsService:ShouldUseMesh(client) ) then return end
    if ( !handsService:WeaponWantsHands(weapon, viewModel) ) then return end

    local arms = handsService:GetArms(client, viewModel)
    if ( IsValid(arms) ) then
        arms:DrawModel()
    end
end

--- Draws the local player's own legs under the first-person view, after the world so walls and floors cover them.
---@realm client
function ADDON:PostDrawOpaqueRenderables(bDrawingDepth, bDrawingSkybox)
    if ( bDrawingDepth or bDrawingSkybox ) then return end

    local client = LocalPlayer()
    local handsService = marauth.playermodelHands
    if ( !handsService:ShouldDrawLegs(client) ) then return end
    if ( !handsService:IsOwnView(client) ) then return end

    local legs = handsService:GetLegs(client)
    if ( IsValid(legs) ) then
        legs:DrawModel()
    end
end

--- Cleans up the arms and legs entities when the client shuts down.
---@realm client
function ADDON:ShutDown()
    marauth.playermodelHands:RemoveArms()
    marauth.playermodelHands:RemoveLegs()
end
