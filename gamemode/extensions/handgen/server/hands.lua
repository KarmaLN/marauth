--- Applies the player's registered model hands to their hands entity, copying the player's skin and same-name bodygroups.
---@realm server
---@param client Player The player whose hands are being set.
---@param hands Entity The player's gmod_hands entity.
---@param info table The registered hands info.
function marauth.playermodelHands:Apply(client, hands, info)
    hands:SetModel(info.model)

    local skin = tonumber(info.skin) or 0
    local playerSkin = client:GetSkin()
    if ( playerSkin >= 0 and playerSkin < hands:SkinCount() ) then
        skin = playerSkin
    end

    hands:SetSkin(skin)

    for i = 0, hands:GetNumBodyGroups() - 1 do
        hands:SetBodygroup(i, 0)
    end

    hands:SetBodyGroups(info.body or "0")

    for _, bodygroup in ipairs(hands:GetBodyGroups()) do
        local playerGroup = client:FindBodygroupByName(bodygroup.name)
        if ( playerGroup >= 0 ) then
            local value = client:GetBodygroup(playerGroup)
            if ( value >= 0 and value < bodygroup.num ) then
                hands:SetBodygroup(bodygroup.id, value)
            end
        end
    end
end

--- Re-runs SetupHands for every living player whose model or skin changed since the last check, so hands follow a model swap that happens mid-life.
---@realm server
function marauth.playermodelHands:RefreshChanged()
    for _, client in player.Iterator() do
        if ( !client:Alive() ) then continue end

        local key = client:GetModel() .. "#" .. client:GetSkin()
        if ( client.playermodelHandsKey == key ) then continue end

        client.playermodelHandsKey = key
        client:SetupHands()
    end
end

timer.Create("marauth.playermodelHands.refresh", 1, 0, function()
    marauth.playermodelHands:RefreshChanged()
end)
