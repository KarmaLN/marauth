--- Answers the scoreboard card's request for a player's current stats. They come from the server because a client only has up-to-date health for players near it, and is never sent anyone else's needs.
---@realm server

--- Whether `viewer` may see `target`'s needs.
---@param viewer Player
---@param target Player
---@return boolean
local function canSeeNeeds(viewer, target)
    return viewer == target or MARAUTH_SCOREBOARD_NEEDS_PUBLIC == true or viewer:HasPrivilege(MARAUTH_PRIV_SCOREBOARD_CHARACTERS)
end

local function writeAmount(value)
    net.WriteUInt(math.Clamp(math.Round(tonumber(value) or 0), 0, 65535), 16)
end

net.Receive("marauth.scoreboard.stats", function(length, viewer)
    local target = net.ReadEntity()
    if ( !IsValid(target) or !target:IsPlayer() ) then return end

    local character = target:GetCharacter()
    if ( !istable(character) ) then return end

    local needs = {}
    if ( canSeeNeeds(viewer, target) and !marauth.needs:IsIgnored(character) ) then
        needs = marauth.needs:GetAll()
    end

    net.Start("marauth.scoreboard.stats")
        net.WriteEntity(target)
        net.WriteUInt(character:GetID(), 32)
        net.WriteString(target:GetModel() or "")
        net.WriteUInt(target:GetSkin() or 0, 8)
        writeAmount(target:Alive() and target:Health() or 0)
        writeAmount(target:GetMaxHealth())
        writeAmount(target:Armor())
        writeAmount(target:GetMaxArmor())
        net.WriteUInt(#needs, 8)

        for i = 1, #needs do
            net.WriteString(needs[i].id)
            writeAmount(marauth.needs:GetLevel(character, needs[i].id))
        end
    net.Send(viewer)
end)
