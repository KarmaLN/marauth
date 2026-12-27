# Tooltips

Extra lines under the nameplate you see when you look at another player. The framework's nameplate only has room for a name and one subtitle (the faction). This adds as many lines as you register, and they fade in and out with the plate.

This extension draws the lines but registers none itself. This schema's lines (rank, unit, class) are in `starwarsrp/gamemode/src/hooks/cl_tooltips.lua`. Add new ones there.

It only covers players. Items, doors and other entities use the framework's own nameplate (`ENT:GetNameplate` or `ENT.Nameplate`).

## Add a line

```lua
hook.Add("RegisterNameplateLines", "my.lines", function(details)
    details:AddLine("restrained", {
        order = 400,
        Build = function(entity, character)
            if ( !entity:IsRestrained() ) then return end

            return "Restrained", Color(220, 80, 80)
        end
    })
end)
```

- The id (`"restrained"`) is unique. Using an existing id replaces that line.
- `order` sorts the lines, lowest at the top. This schema uses 100 for rank, 200 for unit and 300 for class. Without it a line gets 1000.
- `Build` returns the text, then optionally a colour and an icon (a material path or an `IMaterial`). Return nothing to skip the line for that player.
- `Build` runs on the client, so it can only read data that is networked to other players. It runs again every 0.25 seconds while you look at someone.

## Change or hide lines

| What | How |
| --- | --- |
| Remove a line | `marauth.nameplateDetails:RemoveLine("class")` |
| Edit the finished list | `PopulateNameplateDetails(entity, character, lines)` hook. Each line is `{ id, text, color, icon }`. `icon` must be an `IMaterial` here. |
| Hide all lines for a player | Return `false` from the `ShouldDrawNameplateDetails(entity)` hook. |

Players can turn the lines off with the Nameplate Details option, under Interface.

## Settings

Set these in the schema's `src/config/`, for example by uncommenting them in `sh_core_settings.lua`. Don't edit them in the extension.

| Setting | Default | Meaning |
| --- | --- | --- |
| `MARAUTH_NAMEPLATE_DETAILS_INTERVAL` | `0.25` | Seconds between rebuilding the lines |
| `MARAUTH_NAMEPLATE_DETAILS_SPACING` | `1` | Gap between lines, in `ScreenScale` units |
| `MARAUTH_NAMEPLATE_DETAILS_COLOR` | `Color(220, 220, 220)` | Colour of a line that returns none |
| `MARAUTH_NAMEPLATE_DETAILS_MUTED` | `Color(170, 170, 170)` | Dimmer colour, used by the class line |

## Files

- `shared/tooltips.lua`: default settings and the player option
- `client/tooltips.lua`: line registry, drawing and hooks
