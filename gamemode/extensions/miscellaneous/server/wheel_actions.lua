--- Runs a custom wheel action's `OnRun` when a player picks it. The framework has already checked that the player is alive, on their feet and allowed to use it (`CanPlayerSeeAction`, `CanSee`, `CanPlayerPlayAction`).
---@realm server

local ACTIONS = marauth.wheelActions
if ( !ACTIONS ) then return end

--- Runs a custom action for a player.
---@param client Player
---@param item table
---@return string|nil error Message shown to the player.
local function run(client, item)
    local now = CurTime()
    if ( ( client.wheelActionNext or 0 ) > now ) then return end

    client.wheelActionNext = now + MARAUTH_WHEEL_ACTIONS_COOLDOWN

    local bAllowed, reason = ACTIONS:CanRun(client, item)
    if ( !bAllowed ) then return reason end

    if ( item.OnRun ) then return item.OnRun(client) end
end

hook.Add("OnSchemaLoaded", "marauth.wheelActions.play", function()
    ACTIONS:Wrap("PlayGesture", function(base)
        return function(wheel, client, sequence)
            if ( istable(sequence) ) then return run(client, sequence) end

            return base(wheel, client, sequence)
        end
    end)
end)
