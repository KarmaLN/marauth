--- Settings for the scoreboard in this extension. The look is in `client/scoreboard.lua`, the card shown while hovering a player in `client/vgui/scoreboard_card.lua`, and the stats it asks for in `server/scoreboard.lua`.
---@realm shared

--- Whether everyone may see other players' needs (hunger, thirst and rest) on the card. The framework keeps needs private, so by default only the player themselves and staff with the scoreboard characters privilege see them. Health and armour are shown to everyone either way. Change it in the schema's `src/config/`, not here.
MARAUTH_SCOREBOARD_NEEDS_PUBLIC = false
