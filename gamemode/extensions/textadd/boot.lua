local ADDON = ADDON

ADDON.name = "Textadd"
ADDON.description = "3D text placed and edited in the World Editor, which saves it with the map layout."
ADDON.author = "KarmaLN"

---@class marauth.worldText
--- 3D text placed in the World Editor. The builder layout owns and saves every text as a `marauth_world_text` entity; clients parse each one into a markup object and draw it.
---@field entities table<Entity, boolean> Every text on the map.
marauth.worldText = marauth.worldText or {}
marauth.worldText.entities = marauth.worldText.entities or {}

--- Longest text allowed, markup tags included. A networked string cannot hold more than 511.
MARAUTH_WORLD_TEXT_MAX_LENGTH = 500

--- Size bounds. The 3D2D scale is the size times `MARAUTH_WORLD_TEXT_SCALE_FACTOR`, as in Helix.
MARAUTH_WORLD_TEXT_SIZE_DEFAULT = 1
MARAUTH_WORLD_TEXT_SIZE_MIN = 0.01
MARAUTH_WORLD_TEXT_SIZE_MAX = 50
MARAUTH_WORLD_TEXT_SCALE_FACTOR = 0.1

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

--- Entity class of a text placed in the World Editor.
MARAUTH_WORLD_TEXT_CLASS = "marauth_world_text"
