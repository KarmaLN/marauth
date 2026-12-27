--- Custom entries for the G action wheel, and `/act`. The framework's wheel only plays gestures and emotes; this adds slices that run your own functions, and one Act slice for sequences your own models have. Nothing is declared here: the schema does that from the `RegisterWheelActions` hook. How to add one: `WHEEL_ACTIONS.md` in this extension.
---@realm shared

local WHEEL = marauth.actionwheel
if ( !WHEEL ) then return end

---@class marauth.wheelActions
--- Registry of the schema's wheel entries. Every entry and slice made here carries `bCustom`, which is how a Lua refresh finds and rebuilds them.
---@field actSlice table|nil The Act slice, once an act has been added.
---@field wrapped table<string, table> Wheel methods wrapped by `Wrap`, each `{ base, wrapper }`.
marauth.wheelActions = marauth.wheelActions or {}
marauth.wheelActions.wrapped = marauth.wheelActions.wrapped or {}

local ACTIONS = marauth.wheelActions

--- Seconds a player must wait between two custom actions.
MARAUTH_WHEEL_ACTIONS_COOLDOWN = 0.5

-- Keeps act ids apart from the framework's own `wave` or `salute`.
local ACT_PREFIX = "act_"

--- Replaces a method of the wheel with `build(base)`. Safe to repeat: it always wraps the wheel's own version, never an earlier wrapper, and picks up a version the framework has reloaded.
---@realm shared
---@param name string Method name on `marauth.actionwheel`.
---@param build fun(base: function): function
function ACTIONS:Wrap(name, build)
    local previous = self.wrapped[name]
    local base = previous and WHEEL[name] == previous.wrapper and previous.base or WHEEL[name]
    local wrapper = build(base)

    self.wrapped[name] = { base = base, wrapper = wrapper }
    WHEEL[name] = wrapper
end

--- Returns the lowercase wheel id for a new entry, or nil with an error when the entry is invalid or the id is taken.
---@param prefix string
---@param id string
---@param data table
---@return string|nil itemID
local function claimID(prefix, id, data)
    if ( !isstring(id) or id == "" or !istable(data) ) then
        marauth.util:PrintError("[wheel actions] An entry needs a string id and a table.")
        return
    end

    local itemID = prefix .. string.lower(id)
    if ( WHEEL.items[itemID] ) then
        marauth.util:PrintError("[wheel actions] \"" .. itemID .. "\" is already on the wheel; the second one was not added.")
        return
    end

    return itemID
end

--- Adds a slice that runs your own functions when picked. Call it from `RegisterWheelActions`.
---@realm shared
---@param id string Unique id.
---@param data table `{ name, tag?, color?, CanSee?, CanRun?, OnRun?, OnClient? }`, described in `WHEEL_ACTIONS.md`.
---@return table|nil item
function ACTIONS:AddSlice(id, data)
    local itemID = claimID("", id, data)
    if ( !itemID ) then return end

    local segment = WHEEL:RegisterSegment("action." .. itemID, { name = data.name or id })
    segment.bCustom = true

    data.kind = data.tag or "Action"
    data.bCustom = true
    data.bAction = true

    return WHEEL:Register(segment.id, itemID, data)
end

--- Adds a gesture or emote to the Act slice and to `/act`. It is played by the wheel itself, and left out for models that lack the sequence. Call it from `RegisterWheelActions`.
---@realm shared
---@param id string What `/act` takes.
---@param data table `{ name, sequences, kind?, bLoop?, classes? }`, described in `WHEEL_ACTIONS.md`.
---@return table|nil item
function ACTIONS:AddAct(id, data)
    local itemID = claimID(ACT_PREFIX, id, data)
    if ( !itemID ) then return end

    if ( !self.actSlice ) then
        self.actSlice = WHEEL:RegisterSegment("act", { name = "Act" })
        self.actSlice.bCustom = true
    end

    data.name = data.name or id
    data.actName = string.lower(id)
    data.bCustom = true

    return WHEEL:Register("act", itemID, data)
end

--- Whether a player may see a custom action. An error in `CanSee` hides that one action instead of breaking the whole wheel.
---@param client Player
---@param item table
---@return boolean
local function canSee(client, item)
    if ( !item.CanSee ) then return true end

    local bOk, result = pcall(item.CanSee, client)
    if ( !bOk ) then
        marauth.util:PrintError("[wheel actions] CanSee of \"" .. item.id .. "\" errored: " .. tostring(result))
        return false
    end

    return result != false
end

--- Whether a player may run a custom action right now.
---@realm shared
---@param client Player
---@param item table
---@return boolean bAllowed
---@return string|nil reason
function ACTIONS:CanRun(client, item)
    if ( !item.CanRun ) then return true end

    local bAllowed, reason = item.CanRun(client)
    if ( bAllowed == false ) then return false, reason or "@actionwheel.reason.blocked" end

    return true
end

--- Takes every custom entry off the wheel and asks for them again, so an edited, reordered or deleted one is right after a Lua refresh.
---@realm shared
function ACTIONS:Refresh()
    for i = #WHEEL.segments, 1, -1 do
        if ( WHEEL.segments[i].bCustom ) then
            table.remove(WHEEL.segments, i)
        end
    end

    for id, item in pairs(WHEEL.items) do
        if ( item.bCustom ) then
            WHEEL.items[id] = nil
        end
    end

    self.actSlice = nil

    local bOk, err = xpcall(hook.Run, debug.traceback, "RegisterWheelActions", self)
    if ( !bOk ) then
        marauth.util:PrintError("[wheel actions] RegisterWheelActions errored: " .. tostring(err))
    end
end

-- Runs at boot and at the end of every Lua refresh, once the wheel and the schema are both in place.
hook.Add("OnSchemaLoaded", "marauth.wheelActions", function()
    -- A custom action has no sequence, so it stands in for its own. The wheel only needs to know there is one, and hands it on to `PlayGesture`.
    ACTIONS:Wrap("ResolveSequence", function(base)
        return function(wheel, entity, item)
            if ( !item.bAction ) then return base(wheel, entity, item) end
            if ( canSee(entity, item) ) then return item end
        end
    end)

    ACTIONS:Refresh()
end)

--- Finds an act by its id or its caption, ignoring case and spaces.
---@param acts table[]
---@param query string Already lowercase and without spaces.
---@return table|nil item
local function findAct(acts, query)
    for i = 1, #acts do
        if ( acts[i].actName == query or string.gsub(string.lower(acts[i].name), "%s+", "") == query ) then
            return acts[i]
        end
    end
end

marauth.command:Add("act", {
    displayName = "Act",
    description = "Play an act by name, e.g. /act salute. Run it on its own to list the acts your model has; /act stop ends a looping one.",
    category = "@actionwheel.category.animations",
    bAllowConsole = false,
    arguments = {
        { name = "name", type = MARAUTH_TYPE.text, optional = true },
    },
    OnRun = function(def, caller, name)
        local acts = ACTIONS.actSlice and ACTIONS.actSlice.items or {}
        local query = string.gsub(string.lower(name or ""), "%s+", "")

        if ( query == "stop" ) then
            WHEEL:StopEmote(caller)
            return
        end

        if ( query != "" ) then
            local item = findAct(acts, query)
            if ( !item ) then return "Unknown act \"" .. name .. "\". Run /act to list them." end

            return WHEEL:Play(caller, item.id)
        end

        local names = {}
        for i = 1, #acts do
            if ( WHEEL:ResolveSequence(caller, acts[i]) ) then
                names[#names + 1] = acts[i].actName
            end
        end

        if ( #names == 0 ) then return "Your model has no acts." end

        return "Acts: " .. table.concat(names, ", ")
    end,
})
