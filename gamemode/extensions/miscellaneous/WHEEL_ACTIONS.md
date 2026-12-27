# Wheel actions

Adds your own entries to the action wheel (hold G). The framework's wheel only plays gestures and emotes. This adds:

- **Custom slices**, which run your own functions, such as Heal.
- **The Act slice**, a list of gestures and emotes for your own models. You scroll through it on the wheel or play one with `/act <name>`.

This extension declares no entries itself. This schema's are in `starwarsrp/gamemode/src/sh_wheel_actions.lua`. Add new ones there, inside its `RegisterWheelActions` hook. They appear in the order you add them, and edits show up after a Lua refresh.

Ids must be unique. An id that is already on the wheel is refused with an error in the console.

## Add a custom slice

```lua
hook.Add("RegisterWheelActions", "my.actions", function(ACTIONS)
    ACTIONS:AddSlice("call_medic", {
        name = "Call Medic",
        tag = "Medical",
        color = Color(200, 60, 60),
        CanRun = function(client)
            if ( client:Health() >= client:GetMaxHealth() ) then return false, "You aren't hurt." end
        end,
        OnRun = function(client)
            client:Say("Medic!")
        end,
    })
end)
```

| Field | Runs on | Meaning |
| --- | --- | --- |
| `name` | | Text on the wheel. |
| `tag` | | Small label in the middle of the wheel. Default `"Action"`. Don't use lowercase `gesture`, `emote`, `pose` or `stance`, which the wheel treats as its own kinds. |
| `color` | | Tints the slice and its label. |
| `CanSee(client)` | both | Return `false` to leave the action off this player's wheel. |
| `CanRun(client)` | both | Checked when the action is picked. Return `false` and a reason to refuse it. The player sees the reason. |
| `OnRun(client)` | server | Does the action. Return a string to show it to the player as an alert. |
| `OnClient(client)` | client | Runs on the player's own machine, for menus and requests. |

Put anything that matters in `OnRun`. A cheating player can skip `OnClient` and every client-side check, so whatever `OnClient` asks the server for must be checked there too.

The framework refuses every action while the player is dead, ragdolled or in a vehicle. Its `CanPlayerSeeAction(client, item)` and `CanPlayerPlayAction(client, item)` hooks also work on custom actions: return `false` to block one.

## Add an act

```lua
ACTIONS:AddAct("salute", { name = "Salute", sequences = "gesture_salute" })
ACTIONS:AddAct("sit", { name = "Sit", sequences = "sit_zen", kind = MARAUTH_ACTIONWHEEL_KIND_EMOTE, bLoop = true })
```

| Field | Meaning |
| --- | --- |
| `name` | Text on the wheel. `/act` accepts it as well as the id. |
| `sequences` | A sequence name, or a list of them. The first one the model has is played. |
| `kind` | `MARAUTH_ACTIONWHEEL_KIND_GESTURE` (default) plays over whatever the player is doing. `MARAUTH_ACTIONWHEEL_KIND_EMOTE` takes over the whole body. |
| `bLoop` | Holds an emote until the player moves, jumps or uses `/act stop`. |
| `classes` | Limits it to some animation classes, for example `{ player = true }`. |

An act is left out for models that don't have its sequence. Don't use `stop` as an id, because `/act stop` ends a looping act.

`/act` on its own lists the acts your model has.

## Settings

Set this in the schema's `src/config/`, not in the extension.

| Setting | Default | Meaning |
| --- | --- | --- |
| `MARAUTH_WHEEL_ACTIONS_COOLDOWN` | `0.5` | Seconds between two custom actions from one player |

## Files

- `shared/wheel_actions.lua`: adding entries, and `/act`
- `server/wheel_actions.lua`: running a picked action
- `client/wheel_actions.lua`: `OnClient` and slice colours

This wraps four methods of the framework's `marauth.actionwheel`: `ResolveSequence`, `PlayGesture`, `DrawSegment` and `DrawCenter`. Check those first if the wheel breaks after a framework update.
