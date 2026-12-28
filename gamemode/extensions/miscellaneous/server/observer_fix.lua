--- Makes observer mode start and stop reliably with noclip. The framework starts it from a `PlayerNoClip` listener, but the admin addon's own noclip check listens to the same event and always answers, and the first answer stops the listeners after it. The engine runs listeners in no fixed order, so whenever the check went first, staff got plain noclip and were never put in observer mode. This looks at the move type instead, which no other listener can get in the way of, and does nothing when the framework already did the job.
---@realm server

local CHECK_INTERVAL = 0.1

-- Players already handled since they entered noclip, so leaving observer mode by other means, or being refused, is not undone on the next check.
local handled = setmetatable({}, { __mode = "k" })

--- Starts observer mode for staff who just entered noclip, and ends it for anyone still hidden while walking.
---@realm server
---@param observer marauth.admin.observer
---@param client Player
local function check(observer, client)
    if ( !client:Alive() or client:InVehicle() or marauth.ragdoll:IsRagdolled(client) ) then return end

    local moveType = client:GetMoveType()

    if ( moveType != MOVETYPE_NOCLIP ) then
        handled[client] = nil

        if ( moveType == MOVETYPE_WALK and observer:IsFlagged(client) ) then
            observer:Exit(client)
        end

        return
    end

    if ( handled[client] ) then return end
    handled[client] = true

    if ( observer:IsObserving(client) or !client:HasPrivilege(MARAUTH_PRIV_OBSERVER) ) then return end
    if ( marauth.option:Get(client, "observer.enabled", true) == false ) then return end

    observer:Enter(client)
end

timer.Create("projectcw.observerFix", CHECK_INTERVAL, 0, function()
    local observer = istable(marauth.admin) and marauth.admin.observer
    if ( !istable(observer) or !isfunction(observer.Enter) ) then return end

    for _, client in player.Iterator() do
        check(observer, client)
    end
end)
