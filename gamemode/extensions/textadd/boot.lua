local ADDON = ADDON

ADDON.name = "Textadd"
ADDON.description = "Staff-placed 3D text in the style of the Helix 3D Text plugin: /textadd puts text where you are looking with an optional size and color, /textremove clears it in a radius, and everything is saved per map. 3D Text can also be placed and edited in the World Editor."
ADDON.author = "KarmaLN"

---@class marauth.worldText
--- 3D text drawn flat against the surface a member of staff was looking at. The server owns every record and saves them to a per-map JSON file; clients receive a projection of each record and build a markup object to draw it.
---@field stored table<number, table> Server: saved records keyed by id, each `{ id, pos, ang, text, scale, color }`.
---@field list table<number, table> Client: drawable entries keyed by id, each a record plus its parsed `markup`.
---@field entities table<Entity, boolean> Texts placed in the World Editor. The builder layout owns and saves those, not `stored`.
marauth.worldText = marauth.worldText or {}
marauth.worldText.stored = marauth.worldText.stored or {}
marauth.worldText.list = marauth.worldText.list or {}
marauth.worldText.entities = marauth.worldText.entities or {}

--- Longest text a single entry may hold, markup tags included.
MARAUTH_WORLD_TEXT_MAX_LENGTH = 500

--- Size argument bounds. The 3D2D scale is the size times `MARAUTH_WORLD_TEXT_SCALE_FACTOR`, as in Helix.
MARAUTH_WORLD_TEXT_SIZE_DEFAULT = 1
MARAUTH_WORLD_TEXT_SIZE_MIN = 0.01
MARAUTH_WORLD_TEXT_SIZE_MAX = 50
MARAUTH_WORLD_TEXT_SCALE_FACTOR = 0.1

--- Default and largest radius of /textremove. Measured from the point the player is looking at and from their own feet and eyes, to the nearest edge of each text.
MARAUTH_WORLD_TEXT_REMOVE_RADIUS = 32
MARAUTH_WORLD_TEXT_REMOVE_RADIUS_MAX = 4096

--- Squared distance from the viewer beyond which text is not drawn, and the squared distances that shape the fade. Same curve as Helix: fully opaque within 256 units, gone a little past 900.
MARAUTH_WORLD_TEXT_DRAW_DISTANCE_SQR = 1048576
MARAUTH_WORLD_TEXT_FADE_START_SQR = 65536
MARAUTH_WORLD_TEXT_FADE_RANGE_SQR = 768432

--- Font face and pixel height the text is rendered with before the 3D2D scale shrinks it.
MARAUTH_WORLD_TEXT_FONT = "marauth.worldText"
MARAUTH_WORLD_TEXT_FONT_FACE = "DIN Pro Medium"
MARAUTH_WORLD_TEXT_FONT_SIZE = 128

--- Average character width as a share of the font height, used to estimate how wide a text is drawn without measuring the font.
MARAUTH_WORLD_TEXT_CHAR_WIDTH = 0.6

--- Named colors accepted by the color argument, on top of `r,g,b[,a]` and `#rrggbb[aa]`.
MARAUTH_WORLD_TEXT_COLORS = {
    white = { 255, 255, 255 },
    black = { 0, 0, 0 },
    gray = { 150, 150, 150 },
    grey = { 150, 150, 150 },
    red = { 220, 40, 40 },
    green = { 60, 200, 60 },
    blue = { 50, 110, 230 },
    yellow = { 240, 220, 50 },
    orange = { 245, 145, 30 },
    purple = { 150, 70, 210 },
    pink = { 240, 110, 180 },
    cyan = { 40, 210, 220 },
    brown = { 140, 90, 50 },
}

--- File key under the map's data folder: `marauth/<project>/maps/<map>/world_text.json`.
MARAUTH_WORLD_TEXT_DATA_KEY = "world_text"
MARAUTH_WORLD_TEXT_DATA_VERSION = 1

--- Entity class of a text placed in the World Editor.
MARAUTH_WORLD_TEXT_CLASS = "marauth_world_text"

--- Privilege that adds and removes world text.
MARAUTH_PRIV_WORLD_TEXT = MARAUTH_PRIV_WORLD_TEXT or "worldText.edit"
