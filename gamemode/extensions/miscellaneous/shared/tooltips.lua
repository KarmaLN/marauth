---@class marauth.nameplateDetails
--- Extra lines drawn under the framework's player nameplate. This provides the registry and the drawing only; the lines are registered elsewhere, in this schema from `src/hooks/cl_tooltips.lua`. How to add one: `TOOLTIPS.md` in this extension.
marauth.nameplateDetails = marauth.nameplateDetails or {}

--- Registered lines, keyed by id. Kept across Lua refreshes so a refresh replaces lines instead of dropping them.
marauth.nameplateDetails.registry = marauth.nameplateDetails.registry or {}

--- Seconds between rebuilding the lines of the player being looked at.
MARAUTH_NAMEPLATE_DETAILS_INTERVAL = 0.25

--- Gap between the subtitle and the first line, and between lines, in `ScreenScale` units.
MARAUTH_NAMEPLATE_DETAILS_SPACING = 1

--- Default line colour, and a dimmer one for secondary lines. A line that returns no colour uses the default.
MARAUTH_NAMEPLATE_DETAILS_COLOR = Color(220, 220, 220)
MARAUTH_NAMEPLATE_DETAILS_MUTED = Color(170, 170, 170)

marauth.option:Add("nameplate.details", "boolean", true, { networked = false, category = "Interface", name = "Nameplate Details", description = "Shows extra lines under the name of the player you look at." })
